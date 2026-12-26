using Microsoft.UI.Text;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Automation;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Controls.Primitives;
using Microsoft.UI.Xaml.Input;
using Microsoft.UI.Xaml.Media;
using Microsoft.UI.Xaml.Media.Imaging;
using Microsoft.UI.Xaml.Shapes;
using TepWinUI.Core;
using System.IO;
using System.Text.Json;
using Windows.Foundation;
using Windows.Media.Core;
using Windows.System;
using Windows.UI;
using Windows.UI.Text;

namespace TepWinUI.Host;

/// <summary>
/// Imperative WinUI 3 (`Microsoft.UI.Xaml.Controls`) renderer subscribed to a [TepWinUIStore].
/// Patches only mutated live UIElements while preserving focus, scroll position, and native Fluent animations.
/// </summary>
public sealed partial class TepWinUIRenderer
{
    private readonly TepWinUIStore _store;
    private readonly ITepWinUIEventSink _events;
    private readonly Dictionary<ulong, UIElement> _elements = new();
    private bool _isApplyingProperties;

    public event Action<UIElement?>? RootElementChanged;

    /// <summary>Raised when Swift sends a widget kind this renderer has no WinUI mapping for.</summary>
    public event Action<TepWinUIWidgetNode>? UnsupportedNodeRendered;

    /// <summary>
    /// Factories for <c>TepNativeViewRepresentable</c> types, keyed by the Swift type name sent
    /// as <c>nativeViewType</c>, for this renderer only. Prefer <see cref="TepWinUINativeViews.Register"/>,
    /// which gives a control its data, takes its messages and serves every window.
    /// </summary>
    public Dictionary<string, Func<TepWinUIWidgetNode, UIElement>> NativeViewFactories { get; } = new();

    public TepWinUIRenderer(TepWinUIStore store, ITepWinUIEventSink events)
    {
        _store = store;
        _events = events;

        _store.NodeCreated += OnNodeCreated;
        _store.NodeUpdated += OnNodeUpdated;
        _store.NodeDestroyed += OnNodeDestroyed;
        _store.ChildrenChanged += OnChildrenChanged;
        _store.RootChanged += OnRootChanged;
        _store.ScrollRequested += (handle, x, y) => _pendingScrolls.Add((handle, x, y));
        _store.BatchApplied += OnBatchApplied;
        _store.BatchStarting += OnBatchStarting;
    }

    /// <summary>The element that renders a node, for diagnostics and host-side tooling.</summary>
    public bool TryGetElement(ulong handle, out UIElement? element) => _elements.TryGetValue(handle, out element);

    public UIElement? CurrentRootElement =>
        _store.RootHandle is ulong root && _elements.TryGetValue(root, out var el) ? el : null;

    // What this batch changed, for the passes over whole lists and sidebars.
    private readonly ChangedNodes _changed = new();

    /// <summary>How often the rows of a list or form and the items of a native sidebar were gone through, for tests.</summary>
    internal (int Lists, int Sidebars) RowPasses { get; private set; }

    /// <summary>How often a view's alignment was written, for checks that a batch leaves the others alone.</summary>
    internal int AlignmentWrites { get; private set; }

    private void OnNodeCreated(TepWinUIWidgetNode node)
    {
        _changed.Add(node.Handle);
        var element = CreateNativeElement(node);
        _elements[node.Handle] = element;
        ApplyProperties(node, element);
        SyncDecoration(node, attached: false);
        SyncRatioBox(node, attached: false);
        PrepareInsertionTransition(node);
        SyncRowDrags(node);
        SyncPositioned(node);
        if (node.Kind == "divider") _dividers.Add(node.Handle);
    }

    private void OnNodeUpdated(TepWinUIWidgetNode node)
    {
        _changed.Add(node.Handle);
        if (_elements.TryGetValue(node.Handle, out var element) && IsOtherText(node, ContentElementOf(node.Handle, element)))
        {
            ReplaceElement(node);
        }
        else if (element is not null)
        {
            ApplyProperties(node, ContentElementOf(node.Handle, element));
            SyncDecoration(node, attached: true);
            SyncRatioBox(node, attached: true);
            SyncRowDrags(node);
            SyncPositioned(node);
        }
        _dividersChanged |= node.Kind == "divider";
    }

    private void OnNodeDestroyed(ulong handle)
    {
        _dividers.Remove(handle);
        if (_elements.TryGetValue(handle, out var destroyed) && destroyed is NavigationView nav)
        {
            _adaptiveTabViews.Remove(nav);
            _tabPanes.Remove(nav);
            _splitSidebars.Remove(nav);
            _nativeSidebars.Remove(nav);
            _sidebarSelections.Remove(nav);
            _sidebarItems.Remove(nav);
            _foldedPanes.Remove(nav);
        }
        _elements.Remove(handle);
        _lazyPlaceholders.Remove(handle);
        _decorations.Remove(handle);
        _positioned.Remove(handle);
        _draggedRows.Remove(handle);
        _ratioBoxes.Remove(handle);
        _listRows.Remove(handle);
        _tables.Remove(handle);
        CloseNativeView(handle);
    }

    private void OnChildrenChanged(ulong parentHandle, IReadOnlyList<ulong> childHandles)
    {
        _changed.Add(parentHandle);
        _dividersChanged = true;
        if (!_elements.TryGetValue(parentHandle, out var parentEl) ||
            !_store.Nodes.TryGetValue(parentHandle, out var parentNode))
        {
            return;
        }

        // A decorated container's children go into the container, not its wrapper Border.
        parentEl = ContentElementOf(parentHandle, parentEl);

        var childElements = new List<UIElement>(childHandles.Count);
        foreach (var childId in childHandles)
        {
            if (_elements.TryGetValue(childId, out var childEl))
            {
                childElements.Add(AsListRow(childId, childEl));
            }
        }

        if (parentNode.Kind == "table" && _tables.TryGetValue(parentHandle, out var tableParts))
        {
            SyncPanelChildren(tableParts.Rows, childElements); // rows scroll under the header
            return;
        }

        switch (parentEl)
        {
            case Panel presentationHost when IsPresentationKind(parentNode.Kind):
                SetPresentationChildren(parentHandle, presentationHost, childElements);
                break;

            case Grid unavailable when parentNode.Kind == "contentUnavailable":
                SetContentUnavailableChildren(unavailable, childElements);
                break;

            case Grid commandHost when parentNode.CommandMenuRole == "bar":
                SetCommandMenuHostChildren(commandHost, childHandles);
                break;

            case MenuBarItem:
                break; // its items are built from the child nodes in SyncCommandMenus

            case Grid toolbarHost when parentNode.Kind == "toolbar":
                SetToolbarChildren(toolbarHost, childHandles);
                break;

            case Grid searchHost when parentNode.Kind == "searchBar":
                for (var i = searchHost.Children.Count - 1; i >= 0; i--)
                {
                    if (searchHost.Children[i] is not (AutoSuggestBox or TepSearchButton)) searchHost.Children.RemoveAt(i);
                }
                foreach (var child in childElements)
                {
                    Grid.SetRow((FrameworkElement)child, 1);
                    DetachFromParent(child); // a reconciled child may still sit in its old parent
                    searchHost.Children.Add(child);
                }
                break;

            case StackPanel section when parentNode.Kind == "section":
                SetSectionChildren(section, parentNode, childElements);
                break;

            case Grid groupBox when parentNode.Kind == "groupBox":
                SetGroupBoxChildren(groupBox, childElements);
                break;

            case Grid { Children: [TextBlock, ToggleSwitch, ..] } toggleRow when parentNode.Kind == "toggle":
                SetToggleLabel(toggleRow, childElements);
                break;

            case Grid contextHost when parentNode.Kind is "contextMenu" or "swipeActions":
                ReleaseMenuViews(contextHost);
                SyncPanelChildren(contextHost, childElements.Take(1).ToList());
                _changedMenus.Add(parentNode.Handle); // SyncMenus
                break;

            case TepPageHost pages:
                if (childElements.FirstOrDefault() is { } shownPage && !ReferenceEquals(pages.Page, shownPage)) DetachFromParent(shownPage);
                pages.Page = childElements.FirstOrDefault();
                break;

            case TepInspectorLayout inspector:
                inspector.SetParts(childElements, DetachFromParent);
                break;

            case Panel panel:
            {
                var desired = new List<UIElement>(childElements.Count + 1);
                if (parentNode.Kind == "navigationStack")
                {
                    // Title row (back button + navigation title), filled in by SyncNavigationTitles.
                    desired.Add(NavigationHeaderFor(parentHandle));
                }
                desired.AddRange(childElements);
                SyncPanelChildren(panel, desired);
                break;
            }

            case ScrollViewer list when parentNode.Kind is "list" or "form":
                SyncPanelChildren(ListRowsOf(list), childElements);
                break;

            case ScrollViewer scroller:
                scroller.Content = childElements.FirstOrDefault();
                break;

            case Border border:
                border.Child = childElements.FirstOrDefault();
                break;

            case Expander expander:
                SetExpanderChildren(expander, parentNode, childHandles, childElements);
                break;

            case RefreshContainer refreshContainer:
                refreshContainer.Content = childElements.FirstOrDefault();
                break;

            case NavigationView navView:
                if (parentNode.Kind == "tabView")
                {
                    SetTabChildren(navView, parentNode, childElements);
                }
                else if (parentNode.SplitColumns is { } splitColumns)
                {
                    SetSplitColumns(navView, parentNode, splitColumns, childHandles);
                }
                else if (parentNode.ColumnVisibility == "detailOnly" && childElements.Count == 1)
                {
                    navView.PaneCustomContent = null;
                    navView.Content = childElements[0];
                }
                else
                {
                    if (childElements.Count > 0)
                    {
                        navView.PaneCustomContent = childElements[0];
                    }
                    if (childElements.Count > 1)
                    {
                        navView.Content = childElements[1];
                    }
                }
                break;

            case DropDownButton menuBtn:
            {
                var hasCustomLabel = string.IsNullOrEmpty(parentNode.Title) && childElements.Count >= 2;
                ReleaseMenuViews(menuBtn);
                if (hasCustomLabel) menuBtn.Content = childElements[^1];
                _changedMenus.Add(parentNode.Handle); // SyncMenus
                break;
            }

            case Button rowButton when childElements.Count > 0 && _rowChromes.TryGetValue(rowButton, out var chrome):
                SetRowChromeContent(chrome, childElements[0]);
                break;

            case ContentControl contentControl when childElements.Count > 0:
                contentControl.Content = childElements[0];
                break;
        }
    }

    /// <summary>
    /// Alignment depends on whole subtrees (is a stack greedy because a grandchild is?), so it is
    /// recomputed once per batch, after every create/update/setChildren has landed.
    /// </summary>
    private void OnBatchApplied()
    {
        _greedyMemo.Clear();
        SyncDividers();
        SyncInspectors();
        SyncRatios();
        foreach (var node in _store.Nodes.Values)
        {
            if (node.Kind is "list" or "form") _changed.Within(node.Handle, _store.Nodes);
        }
        foreach (var node in _store.Nodes.Values)
        {
            // In a list where nothing changed, SyncListRows has already given the rows their own places.
            if (node.Children is { Count: > 0 } children && !_changed.IsKept(node.Handle)) ApplyChildAlignment(node, children);
        }
        ApplyRootAlignment();
        SyncWindowToolbar();
        SyncWindowTabs();
        SyncListRows();
        SyncTitleParts();
        SyncPageToolbars();
        SyncNavigationTitles();
        SyncPageTitle();
        SyncNativeSidebars();
        SyncGridsAndTables();
        SyncPresentations();
        SyncAccessibilityHidden();
        SyncButtonNames();
        SyncMenus();
        SyncCommandMenus();
        SyncBadges();
        SyncLazyRowsAfterLayout();
        SyncPositionReports();
        PerformScrolls();
        FinishAnimatedBatch();
        _changed.Clear();
    }

    /// <summary>The width of an inspector is set on what it shows.</summary>
    private void SyncInspectors()
    {
        foreach (var node in _store.Nodes.Values)
        {
            if (node.Kind != "inspector" || !TryGetContentElement(node.Handle, out var element) || element is not TepInspectorLayout inspector) continue;
            inspector.Rule.Background = DividerBrush();
            inspector.SetPanelWidth(node.SafeChildren.Skip(1).Select(c => _store.Nodes.GetValueOrDefault(c)?.SidebarWidth).FirstOrDefault());
        }
    }

    private readonly Dictionary<(ulong, bool), bool> _greedyMemo = new();

    private readonly HashSet<ulong> _dividers = new();
    private readonly HashSet<ulong> _uprightDividers = new();
    private bool _dividersChanged;

    /// <summary>A Divider runs across the stack it is in: upright in a row, as in SwiftUI.</summary>
    private void SyncDividers()
    {
        if (!_dividersChanged) return;
        _dividersChanged = false;
        _uprightDividers.Clear();
        if (_dividers.Count == 0) return;
        foreach (var node in _store.Nodes.Values)
        {
            if (node.Kind == "hStack") FindDividers(node);
        }
        foreach (var handle in _dividers)
        {
            if (!_store.Nodes.TryGetValue(handle, out var node) || !TryGetContentElement(handle, out var element) || element is not Border line) continue;
            var upright = _uprightDividers.Contains(handle);
            if (node.Width is null) line.Width = upright ? 1 : double.NaN;
            if (node.Height is null) line.Height = upright ? double.NaN : 1;
        }

        void FindDividers(TepWinUIWidgetNode parent)
        {
            foreach (var handle in parent.SafeChildren)
            {
                if (!_store.Nodes.TryGetValue(handle, out var child)) continue;
                if (child.Kind == "divider") _uprightDividers.Add(handle);
                else if (child.Kind == "group" || IsPresentationKind(child.Kind)) FindDividers(child); // only wraps it
            }
        }
    }

    // TabViews whose style adapts to width (.automatic / .sidebarAdaptable).
    private readonly HashSet<NavigationView> _adaptiveTabViews = new();
    private const double TabSidebarMinWidth = 720, PreferredTabSidebarMinWidth = 480;

    /// <summary>
    /// An adaptive TabView is a sidebar when there's room and a tab bar when there isn't, as in
    /// SwiftUI. NavigationView's own Auto mode instead collapses to a hamburger below 641px and
    /// lays the content under the toggle (strata-637.21).
    /// </summary>
    private void ApplyAdaptiveTabMode(NavigationView nav, ulong handle)
    {
        if (!_adaptiveTabViews.Contains(nav) || nav.ActualWidth <= 0) return;
        var node = _store.Nodes.GetValueOrDefault(handle);
        var least = node?.PrefersTabSidebar == true ? PreferredTabSidebarMinWidth : TabSidebarMinWidth;
        var mode = nav.ActualWidth >= least ? NavigationViewPaneDisplayMode.Left : NavigationViewPaneDisplayMode.Top;
        nav.IsPaneToggleButtonVisible = mode == NavigationViewPaneDisplayMode.Left;
        if (nav.PaneDisplayMode == mode) return;
        nav.PaneDisplayMode = mode;
        if (node is not null) SyncTabPane(nav, node);
    }

    /// <summary>
    /// .contextMenu: the first child is the view, the rest its menu items, which open in a
    /// flyout on right-click (or Shift+F10 / the Menu key) instead of showing inline.
    /// </summary>
    // A GroupBox as on desktop SwiftUI: its label above a rounded card that holds the content.
    // Row 0 holds the title text (GroupBox("Title")) and any custom label view; row 1 the card.
    private static Grid CreateGroupBox()
    {
        var host = new Grid { RowSpacing = 6 };
        host.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
        host.RowDefinitions.Add(new RowDefinition { Height = new GridLength(1, GridUnitType.Star) });
        var label = new StackPanel { Visibility = Visibility.Collapsed };
        label.Children.Add(new TextBlock
        {
            Style = (Style)Application.Current.Resources["BodyStrongTextBlockStyle"],
            TextTrimming = TextTrimming.CharacterEllipsis,
            Visibility = Visibility.Collapsed,
        });
        var card = new Border
        {
            Background = ThemeBrush("CardBackgroundFillColorDefaultBrush"),
            BorderBrush = ThemeBrush("CardStrokeColorDefaultBrush"),
            BorderThickness = new Thickness(1),
            CornerRadius = new CornerRadius(8),
            Padding = new Thickness(12),
        };
        Grid.SetRow(card, 1);
        host.Children.Add(label);
        host.Children.Add(card);
        return host;
    }

    /// <summary>A Toggle's own label view, before its switch, where a title would be.</summary>
    private static void SetToggleLabel(Grid row, IReadOnlyList<UIElement> childElements)
    {
        if (row.Children.Count < 3) row.Children.Add(new Grid { VerticalAlignment = VerticalAlignment.Center });
        SyncPanelChildren((Grid)row.Children[2], childElements);
    }

    private static void SetGroupBoxChildren(Grid host, IReadOnlyList<UIElement> childElements)
    {
        if (host.Children[0] is not StackPanel label || host.Children[1] is not Border card) return;
        var content = childElements.Count > 0 ? childElements[0] : null;
        if (!ReferenceEquals(card.Child, content))
        {
            if (content is not null) DetachFromParent(content);
            card.Child = content;
        }
        while (label.Children.Count > 1) label.Children.RemoveAt(1);
        if (childElements.Count > 1)
        {
            DetachFromParent(childElements[1]);
            label.Children.Add(childElements[1]);
        }
        UpdateGroupBoxLabelVisibility(label);
    }

    private static void SyncGroupBoxTitle(Grid host, TepWinUIWidgetNode node)
    {
        if (host.Children.Count < 1 || host.Children[0] is not StackPanel label || label.Children[0] is not TextBlock title) return;
        title.Text = node.Title ?? string.Empty;
        title.Visibility = string.IsNullOrEmpty(node.Title) ? Visibility.Collapsed : Visibility.Visible;
        UpdateGroupBoxLabelVisibility(label);
    }

    private static void UpdateGroupBoxLabelVisibility(StackPanel label) =>
        label.Visibility = label.Children.Count > 1 || label.Children[0].Visibility == Visibility.Visible
            ? Visibility.Visible
            : Visibility.Collapsed;

    private static void HideMenuOnClick(object sender, RoutedEventArgs e)
    {
        for (var d = sender as DependencyObject; d is not null; d = VisualTreeHelper.GetParent(d))
        {
            if (d is FlyoutPresenter { Parent: Popup popup })
            {
                popup.IsOpen = false;
                return;
            }
        }
    }

    private static IEnumerable<ButtonBase> EnumerateButtons(UIElement element)
    {
        if (element is ButtonBase b) { yield return b; yield break; }
        if (element is Panel p)
        {
            foreach (var c in p.Children) foreach (var inner in EnumerateButtons(c)) yield return inner;
        }
    }

    // MARK: - SwiftUI stack alignment

    // Views that take all offered width / height in SwiftUI, so they stretch instead of aligning.
    private static readonly HashSet<string> GreedyWidthKinds = new()
    {
        "textField", "textEditor", "secureField", "searchBar", "slider", "scrollView",
        "list", "table", "form", "contentUnavailable", "canvas", "navigationSplitView", "navigationStack", "tabView",
        "toolbar", // its bar spans the column, as the toolbar it stands in for spans the window
        "hSplitView", "vSplitView", "lazyVGrid", "color", "shape",
        "toggle", "disclosureGroup", // a switch row and a Fluent expander span their container
        "linearGradient", "radialGradient", "spacer",
    };

    private static readonly HashSet<string> GreedyHeightKinds = new()
    {
        "textEditor", "scrollView", "list", "table", "form", "contentUnavailable", "canvas", "navigationSplitView",
        "navigationStack", "tabView", "hSplitView", "vSplitView", "lazyHGrid", "toolbar",
        "color", "shape", "linearGradient", "radialGradient", "spacer",
    };

    private static readonly HashSet<string> TransparentContainerKinds = new()
    {
        "vStack", "hStack", "zStack", "group", "section", "grid", "gridRow", "window",
        "groupBox", // its card is as flexible as what is in it
        // A presentation modifier (or .searchable) wraps the view it is attached to and takes its size.
        "searchBar", "alert", "confirmationDialog", "sheet", "popover", "toolbar", "contextMenu", "swipeActions",
    };

    private bool IsGreedy(ulong handle, bool horizontal, int depth = 0)
    {
        if (_greedyMemo.TryGetValue((handle, horizontal), out var known)) return known;
        var result = ComputeGreedy(handle, horizontal, depth);
        _greedyMemo[(handle, horizontal)] = result;
        return result;
    }

    /// <summary>Whether a view has .fixedSize() along an axis, itself or around it without a frame.</summary>
    private bool KeepsLength(ulong handle, bool horizontal, int depth = 0)
    {
        if (depth > 64 || !_store.Nodes.TryGetValue(handle, out var node)) return false;
        if (horizontal ? node.FixedSizeHorizontal : node.FixedSizeVertical) return true;
        return node.Kind == "group" && !(horizontal ? FramesWidth(node) : FramesHeight(node)) &&
               node.SafeChildren.Count == 1 && KeepsLength(node.SafeChildren[0], horizontal, depth + 1);
    }

    private bool ComputeGreedy(ulong handle, bool horizontal, int depth)
    {
        if (depth > 64 || !_store.Nodes.TryGetValue(handle, out var node)) return false;
        if (TakesFittedSize(node, depth)) return FillsFrame(node, horizontal); // only its frame can take more
        if (horizontal ? node.FillMaxWidth : node.FillMaxHeight) return true; // frame(max…: .infinity)
        if (!horizontal && node.MeasuresIdealHeight) return false; // a Layout slot is its content's ideal height
        if ((horizontal ? node.Width : node.Height) is not null) return false; // explicit frame
        return ContentIsGreedy(node, horizontal, depth);
    }

    /// <summary>A bar takes the width there is; a spinner has a size of its own.</summary>
    private static bool IsBar(TepWinUIWidgetNode node) =>
        node.Kind == "gauge" || node.ProgressViewStyle == "linear" || (node.ProgressViewStyle != "circular" && node.HasDoubleValue);

    /// <summary>Whether what a node draws or holds takes all the space it is offered, whatever its frame.</summary>
    private bool ContentIsGreedy(TepWinUIWidgetNode node, bool horizontal, int depth)
    {
        if (node.Kind is "progress" or "gauge") return horizontal && IsBar(node); // or a spinner
        // With its panel, a view with an inspector takes all the room; without it, what the view takes.
        if (node.Kind == "inspector" && node.SafeChildren.Count > 0) return node.SafeChildren.Count > 1 || IsGreedy(node.SafeChildren[0], horizontal, depth + 1);
        if (node.Kind == "divider") return horizontal != _uprightDividers.Contains(node.Handle);
        // A horizontal ScrollView is as tall as its content, as in SwiftUI; only its scrolling axis fills.
        if (node.Kind == "scrollView" && node.ScrollAxes == "horizontal" && !horizontal) return false;
        if ((horizontal ? GreedyWidthKinds : GreedyHeightKinds).Contains(node.Kind)) return true;
        if (node.Kind == "zStack" && node.StackSizedBy is { } sizedBy && node.SafeChildren.Count > 0)
        {
            // .overlay / .background: only the modified view sizes the stack, as in SwiftUI.
            var sizing = sizedBy == "last" ? node.SafeChildren[^1] : node.SafeChildren[0];
            return ChildMakesContainerGreedy(node, sizing, horizontal, depth);
        }
        // A button or menu is as flexible as its label, as in SwiftUI (a full-width label makes a
        // full-width button).
        if (LabelOf(node) is ulong label) return IsGreedy(label, horizontal, depth + 1);
        // What a view presents, or its menu, is not part of its size: only the view itself counts.
        var sizes = IsPresentationKind(node.Kind) || node.Kind is "contextMenu" or "swipeActions"
            ? node.SafeChildren.Take(1) : node.SafeChildren;
        return TransparentContainerKinds.Contains(node.Kind) &&
               sizes.Any(c => ChildMakesContainerGreedy(node, c, horizontal, depth));
    }

    /// <summary>
    /// The most that a greedy view takes of what it is offered: its .frame(maxWidth: 200), or that of
    /// the views stacked across the axis in it. Its other content can still be longer.
    /// </summary>
    private double LongestLength(ulong handle, bool horizontal, int depth = 0)
    {
        if (depth > 64 || !_store.Nodes.TryGetValue(handle, out var node)) return 0;
        var padding = node.Padding is not { } p ? 0 : horizontal ? p.Left + p.Right : p.Top + p.Bottom;
        if ((horizontal ? node.MaxWidth : node.MaxHeight) is double most) return most + padding;
        if ((horizontal ? node.FillMaxWidth : node.FillMaxHeight) || node.SafeChildren.Count == 0) return double.PositiveInfinity;
        if (node.Kind is not ("group" or "zStack") && node.Kind != (horizontal ? "vStack" : "hStack")) return double.PositiveInfinity;
        if (node.StackSizedBy is { } sizedBy)
            return LongestLength(sizedBy == "last" ? node.SafeChildren[^1] : node.SafeChildren[0], horizontal, depth + 1) + padding;
        return node.SafeChildren.Where(c => IsGreedy(c, horizontal)).Select(c => LongestLength(c, horizontal, depth + 1))
            .DefaultIfEmpty(double.PositiveInfinity).Max() + padding;
    }

    /// <summary>The label view of a button, link or custom-label menu (a menu's is its last child).</summary>
    private static ulong? LabelOf(TepWinUIWidgetNode node) => node.Kind switch
    {
        "button" or "navigationLink" or "link" when node.SafeChildren.Count > 0 => node.SafeChildren[0],
        "menu" when string.IsNullOrEmpty(node.Title) && node.SafeChildren.Count >= 2 => node.SafeChildren[^1],
        _ => null,
    };

    /// <summary>
    /// A Spacer only expands along its stack's axis: an HStack with a Spacer is as wide as offered
    /// but no taller; a VStack with a Spacer is as tall as offered but no wider.
    /// </summary>
    private bool ChildMakesContainerGreedy(TepWinUIWidgetNode container, ulong child, bool horizontal, int depth)
    {
        if (container.Kind == "grid" &&
            _store.Nodes.TryGetValue(child, out var gridChild) && gridChild.Kind != "gridRow")
        {
            return false; // a full-width view outside any GridRow (e.g. Divider) spans, not widens
        }
        if (_store.Nodes.TryGetValue(child, out var childNode) && childNode.Kind == "spacer")
        {
            return container.Kind switch
            {
                "hStack" or "gridRow" => horizontal,
                "vStack" => !horizontal,
                _ => true,
            };
        }
        return IsGreedy(child, horizontal, depth + 1);
    }

    /// <summary>
    /// A DisclosureGroup's children: its label view first when it has no title, then its content
    /// (absent while collapsed).
    /// </summary>
    private void SetExpanderChildren(
        Expander expander, TepWinUIWidgetNode node, IReadOnlyList<ulong> childHandles, List<UIElement> children)
    {
        var hasLabel = string.IsNullOrEmpty(node.Title) && children.Count > 0;
        var content = children.Skip(hasLabel ? 1 : 0).FirstOrDefault();
        if (!ReferenceEquals(expander.Content, content)) expander.Content = content;
        if (!hasLabel) return;
        if (children[0] is FrameworkElement label)
        {
            label.HorizontalAlignment = IsGreedy(childHandles[0], horizontal: true) ? HorizontalAlignment.Stretch : HorizontalAlignment.Left;
        }
        if (ReferenceEquals(expander.Header, children[0])) return;
        DetachFromParent(children[0]);
        expander.Header = children[0];
    }

    private static HorizontalAlignment ToHorizontal(string? a) => a switch
    {
        "leading" => HorizontalAlignment.Left,
        "trailing" => HorizontalAlignment.Right,
        _ => HorizontalAlignment.Center, // SwiftUI's default stack alignment is center
    };

    /// <summary>The label a control shows: none when empty or under .labelsHidden().</summary>
    private static string? VisibleLabel(TepWinUIWidgetNode node) =>
        node.LabelsHidden || string.IsNullOrEmpty(node.Title) ? null : node.Title;

    /// <summary>A hidden label still names its control for assistive technologies.</summary>
    private static void NameHiddenLabel(FrameworkElement control, TepWinUIWidgetNode node)
    {
        if (node.LabelsHidden && string.IsNullOrEmpty(node.AutomationName) && !string.IsNullOrEmpty(node.Title))
            AutomationProperties.SetName(control, node.Title);
    }

    // Whether a .frame can make the node larger than its content along an axis.
    private static bool FramesWidth(TepWinUIWidgetNode node) => node.FillMaxWidth || node.Width is not null || node.MinWidth is not null;
    private static bool FramesHeight(TepWinUIWidgetNode node) => node.FillMaxHeight || node.Height is not null || node.MinHeight is not null;

    private static double Fraction(HorizontalAlignment a) => a switch { HorizontalAlignment.Left => 0, HorizontalAlignment.Right => 1, _ => 0.5 };
    private static double Fraction(VerticalAlignment a) => a switch { VerticalAlignment.Top => 0, VerticalAlignment.Bottom => 1, _ => 0.5 };

    private static VerticalAlignment ToVertical(string? a) => a switch
    {
        "top" => VerticalAlignment.Top,
        "bottom" => VerticalAlignment.Bottom,
        _ => VerticalAlignment.Center,
    };

    /// <summary>
    /// How an element with frame(maxWidth: .infinity) takes that width: it stretches, but text
    /// keeps its own size and sits at the frame's alignment (center unless it says otherwise).
    /// </summary>
    private static HorizontalAlignment FillHorizontal(TepWinUIWidgetNode? node, FrameworkElement element) =>
        element is TextBlock or RichTextBlock && node is { FillMaxWidth: true } ? ToHorizontal(node.FrameHorizontalAlignment) : HorizontalAlignment.Stretch;

    private static VerticalAlignment FillVertical(TepWinUIWidgetNode? node, FrameworkElement element) =>
        element is TextBlock or RichTextBlock && node is { FillMaxHeight: true } ? ToVertical(node.FrameVerticalAlignment) : VerticalAlignment.Stretch;

    // Every element is aligned after every batch, nearly always as it is, and writing that takes much longer than reading
    // it. A new one is written to all the same: the style that it gets when it is shown can have another alignment.
    private void Align(FrameworkElement element, HorizontalAlignment alignment, bool isNew)
    {
        if (!isNew && element.HorizontalAlignment == alignment) return;
        element.HorizontalAlignment = alignment;
        AlignmentWrites++;
    }

    private void Align(FrameworkElement element, VerticalAlignment alignment, bool isNew)
    {
        if (!isNew && element.VerticalAlignment == alignment) return;
        element.VerticalAlignment = alignment;
        AlignmentWrites++;
    }

    /// <summary>
    /// Mirrors SwiftUI stack layout: children sit at the stack's alignment on the cross axis
    /// (default center), except views that take all offered space, which stretch.
    /// </summary>
    private void ApplyChildAlignment(TepWinUIWidgetNode parent, IReadOnlyList<ulong> childHandles)
    {
        var hasChanged = _changed.Has(parent.Handle);
        bool IsNew(ulong child) => hasChanged || _changed.Has(child);
        // A button's label is offered the button's size: one that takes all the width (or
        // height) fills the button, as in SwiftUI, instead of sitting centered at its own size.
        if (LabelOf(parent) is ulong labelHandle &&
            TryGetContentElement(parent.Handle, out var labelHostElement) && labelHostElement is ContentControl labelHost)
        {
            labelHost.HorizontalContentAlignment = IsGreedy(labelHandle, horizontal: true) ? HorizontalAlignment.Stretch : HorizontalAlignment.Center;
            labelHost.VerticalContentAlignment = IsGreedy(labelHandle, horizontal: false) ? VerticalAlignment.Stretch : VerticalAlignment.Center;
        }
        var wraps = parent.Kind is "group" or "searchBar" or "contextMenu" or "swipeActions" || IsPresentationKind(parent.Kind); // child fills the wrapper
        // A split view's columns center their content like a window, unless it takes all the space.
        var alignX = parent.Kind is "vStack" or "zStack" or "window" or "navigationSplitView" or "inspector" || wraps;
        var alignY = parent.Kind is "hStack" or "zStack" or "navigationSplitView" or "inspector" || wraps;
        if (parent.Kind == "navigationStack")
        {
            foreach (var childHandle in childHandles)
            {
                if (_elements.TryGetValue(childHandle, out var screen))
                {
                    TepStackLayoutPanel.SetFlexible(screen, IsGreedy(childHandle, horizontal: false));
                    TepStackLayoutPanel.SetFits(screen, Fits(childHandle, horizontal: false));
                }
            }
        }
        if (parent.Kind == "scrollView")
        {
            // Content shorter than the viewport starts at the top (leading edge when scrolling
            // horizontally), as in SwiftUI, unless the app gives it another place (.defaultScrollAnchor);
            // WinUI would center one with a fixed height.
            foreach (var childHandle in childHandles)
            {
                if (!_elements.TryGetValue(childHandle, out var scrolled) || scrolled is not FrameworkElement content) continue;
                if (parent.ScrollAxes is "horizontal" or "both")
                    Align(content, parent.ScrollAlignmentX switch { > 0.75 => HorizontalAlignment.Right, > 0.25 => HorizontalAlignment.Center, _ => HorizontalAlignment.Left }, IsNew(childHandle));
                if (parent.ScrollAxes is not "horizontal")
                    Align(content, parent.ScrollAlignmentY switch { > 0.75 => VerticalAlignment.Bottom, > 0.25 => VerticalAlignment.Center, _ => VerticalAlignment.Top }, IsNew(childHandle));
            }
        }
        if (parent.Kind == "tabView")
        {
            // The views around the tabs of a sidebar begin where the tabs do.
            foreach (var part in childHandles.Skip(1))
                if (_elements.TryGetValue(part, out var around) && around is FrameworkElement view)
                    view.HorizontalAlignment = IsGreedy(part, horizontal: true) ? HorizontalAlignment.Stretch : HorizontalAlignment.Left;
        }
        if (!alignX && !alignY) return;

        if (parent.Kind is "vStack" or "hStack")
        {
            // Main axis: Spacers and views that take all offered length share the leftover space.
            var horizontalStack = parent.Kind == "hStack";
            foreach (var childHandle in childHandles)
            {
                if (!_elements.TryGetValue(childHandle, out var childEl) ||
                    !_store.Nodes.TryGetValue(childHandle, out var childNode)) continue;
                var isSpacer = childNode.Kind == "spacer";
                var greedyAlongAxis = IsGreedy(childHandle, horizontalStack);
                TepStackLayoutPanel.SetFlexible(childEl, isSpacer || greedyAlongAxis);
                TepStackLayoutPanel.SetIsSpacer(childEl, isSpacer);
                TepStackLayoutPanel.SetMaxLength(childEl, greedyAlongAxis && !isSpacer ? LongestLength(childHandle, horizontalStack) : double.PositiveInfinity);
                TepStackLayoutPanel.SetKeepsLength(childEl, KeepsLength(childHandle, horizontalStack));
                TepStackLayoutPanel.SetFits(childEl, !isSpacer && Fits(childHandle, horizontalStack));
                // A flexible child fills its share: a control's own default alignment (a Button's
                // is Left) would otherwise keep it at its natural length inside that share.
                if (greedyAlongAxis && childEl is FrameworkElement flexibleChild)
                {
                    if (horizontalStack) Align(flexibleChild, FillHorizontal(childNode, flexibleChild), IsNew(childHandle));
                    else Align(flexibleChild, FillVertical(childNode, flexibleChild), IsNew(childHandle));
                }
                TepStackLayoutPanel.SetMinLength(childEl, isSpacer ? childNode.MinLength ?? 0 : 0);
            }
        }

        // A group with a frame is that frame's box: along an axis it sizes, a child that does not
        // fill it sits at the frame's alignment.
        HorizontalAlignment? boxX = parent.Kind == "group" && FramesWidth(parent) ? ToHorizontal(parent.FrameHorizontalAlignment) : null;
        VerticalAlignment? boxY = parent.Kind == "group" && FramesHeight(parent) ? ToVertical(parent.FrameVerticalAlignment) : null;
        if (TryGetContentElement(parent.Handle, out var boxElement) && boxElement is TepFrameBox box)
            box.SetPosition(Fraction(boxX ?? HorizontalAlignment.Center), Fraction(boxY ?? VerticalAlignment.Center));

        foreach (var childHandle in childHandles)
        {
            if (!_elements.TryGetValue(childHandle, out var childEl) || childEl is not FrameworkElement fe) continue;
            if (alignX)
            {
                Align(fe, IsGreedy(childHandle, horizontal: true)
                    ? FillHorizontal(_store.Nodes.GetValueOrDefault(childHandle), fe)
                    : wraps ? boxX ?? HorizontalAlignment.Stretch : ToHorizontal(parent.HorizontalAlignment), IsNew(childHandle));
            }
            if (alignY)
            {
                Align(fe, IsGreedy(childHandle, horizontal: false)
                    ? FillVertical(_store.Nodes.GetValueOrDefault(childHandle), fe)
                    : wraps ? boxY ?? VerticalAlignment.Stretch : ToVertical(parent.VerticalAlignment), IsNew(childHandle));
            }
        }

        // The sidebar always fills its column; only the detail column centers its content.
        if (parent.Kind == "navigationSplitView" && childHandles.Count > 0 &&
            _elements.TryGetValue(childHandles[0], out var sidebar) && sidebar is FrameworkElement sidebarFe)
        {
            sidebarFe.HorizontalAlignment = HorizontalAlignment.Stretch;
            sidebarFe.VerticalAlignment = VerticalAlignment.Stretch;
        }
    }

    /// <summary>A SwiftUI window centers its content unless the content takes all the space.</summary>
    private void ApplyRootAlignment()
    {
        if (_store.RootHandle is not ulong root || !_elements.TryGetValue(root, out var el) || el is not FrameworkElement fe) return;
        fe.HorizontalAlignment = IsGreedy(root, horizontal: true) ? HorizontalAlignment.Stretch : HorizontalAlignment.Center;
        fe.VerticalAlignment = IsGreedy(root, horizontal: false) ? VerticalAlignment.Stretch : VerticalAlignment.Center;
    }

    private void OnRootChanged(ulong? rootHandle)
    {
        RootElementChanged?.Invoke(CurrentRootElement);
    }

    /// <summary>
    /// .onGeometryChange, GeometryReader and measured custom layouts: reports each new laid-out
    /// size once layout settles. Sending from inside the layout pass would apply the resulting
    /// batch mid-layout.
    /// </summary>
    private void ReportLaidOutSize(FrameworkElement element, ulong handle)
    {
        element.SetValue(TepModifiedViewPanel.ReportsSizeProperty, true);
        var reported = Size.Empty;
        element.SizeChanged += (_, e) =>
        {
            // A custom Layout gives a child the width it reported here, so a natural width rounds
            // up, with half a point to spare: XAML itself rounds a text to the nearest pixel, and a hair
            // less than its true width makes it wrap or end in "…".
            var isNatural = element is TepIdealHeightHost && double.IsNaN(element.Width);
            var size = new Size(isNatural ? Math.Ceiling(e.NewSize.Width + 0.5) : Math.Round(e.NewSize.Width), Math.Round(e.NewSize.Height));
            if (size == reported) return;
            reported = size;
            HideUntilSized(element, handle);
            QueueSizeReport(element, handle, size);
        };
    }

    private readonly Dictionary<ulong, FrameworkElement> _unsized = new();

    /// <summary>Whether a view is still hidden because the app hasn't had its size.</summary>
    internal bool HasUnsizedViews => _unsized.Count > 0;

    /// <summary>Whether the window is kept off the screen until its content is drawn.</summary>
    internal bool IsWindowCovered { get; set; }
    private int _sizeRounds;
    /// <summary>Whether a step of the drag interrupted the sizes of new views.</summary>
    private bool _dragGoesOn;

    /// <summary>
    /// How often sizes may lead to further ones before the views are shown as they are: readers and
    /// layouts inside one another each take a round, and two that never agree must not stay hidden.
    /// </summary>
    private const int MostSizeRounds = 6;

    /// <summary>
    /// The first content of a reader or custom layout is built for the window's size, as its own
    /// isn't known yet, and may be a different layout altogether. It isn't drawn until the app
    /// has had the real size.
    /// </summary>
    private void HideUntilSized(FrameworkElement element, ulong handle)
    {
        // In a drag the size can be a while coming, and a stretched view is better than none.
        if (_sentSizes.ContainsKey(handle) || _pacer.Delay(_clock.Elapsed) > TimeSpan.Zero) return;
        // The visual, not the element: layout, focus and assistive technology see no change.
        Microsoft.UI.Xaml.Hosting.ElementCompositionPreview.GetElementVisual(element).IsVisible = false;
        _unsized[handle] = element;
    }

    private void ShowSized()
    {
        if (_unsized.Count == 0)
        {
            _dragGoesOn = false;
            return;
        }
        // The sizes just sent changed the content, and what is in it may report in its turn: a
        // view shown before that would have its parts over one another.
        foreach (var element in _unsized.Values.ToList()) element.UpdateLayout();
        QueuePositionReport();
        // In a drag only first sizes go on before it rests; the views don't stay hidden for the others.
        var goesOn = !_dragGoesOn && _sizeFlushQueued && _pendingSizes.Count > 0 && (_firstSizesQueued || _pacer.Delay(_clock.Elapsed) == TimeSpan.Zero);
        _dragGoesOn = false;
        if (goesOn && ++_sizeRounds < MostSizeRounds) return;
        _sizeRounds = 0;
        foreach (var element in _unsized.Values)
        {
            Microsoft.UI.Xaml.Hosting.ElementCompositionPreview.GetElementVisual(element).IsVisible = true;
        }
        _unsized.Clear();
    }

    private void QueueSizeReport(FrameworkElement element, ulong handle, Size size)
    {
        _pendingSizes[handle] = size;
        if (IsFirstSize(handle, size) && _pacer.Delay(_clock.Elapsed) > TimeSpan.Zero) QueueFirstSizes(element.DispatcherQueue);
        QueueFlush(element.DispatcherQueue);
    }

    private void QueueFlush(Microsoft.UI.Dispatching.DispatcherQueue queue)
    {
        if (_sizeFlushQueued) return;
        _sizeFlushQueued = true;
        _flushQueuedAt = _clock.Elapsed;
        _flushHurried = false;
        // Low priority runs after layout and rendering work queued at normal priority, so
        // the sizes a load passes through on its way to settling are mostly overwritten here
        // rather than each sent (and each re-rendering the app) on its own.
        queue.TryEnqueue(SizePriority, FlushSizes);
    }

    /// <summary>
    /// The first content waits for its size (HideUntilSized), and the window for that content, so
    /// it goes before the updates that a new view starts: they can take seconds.
    /// </summary>
    private Microsoft.UI.Dispatching.DispatcherQueuePriority SizePriority => IsWindowCovered
        ? Microsoft.UI.Dispatching.DispatcherQueuePriority.High : Microsoft.UI.Dispatching.DispatcherQueuePriority.Low;

    private readonly ResizePacer _pacer = new();
    private readonly System.Diagnostics.Stopwatch _clock = System.Diagnostics.Stopwatch.StartNew();
    private Microsoft.UI.Dispatching.DispatcherQueueTimer? _sizeTimer;
    private Size? _pendingWindowSize;
    private Size? _sentWindowSize;
    private Action<Size>? _sendWindowSize;

    /// <summary>
    /// Sends the app the window's newest size once the window has been laid out and drawn at it.
    /// Sent from inside the layout pass, every step of a drag would wait for the app.
    /// </summary>
    internal void QueueWindowSize(Microsoft.UI.Dispatching.DispatcherQueue queue, Size size, Action<Size> send)
    {
        _pacer.Resized(_clock.Elapsed);
        if (_pacer.Delay(_clock.Elapsed) > TimeSpan.Zero) HoldRatios();
        _pendingWindowSize = size;
        _sendWindowSize = send;
        if (_firstSizesWait) QueueFirstSizes(queue);
        if (_sizeFlushQueued && !_flushHurried && _pacer.IsOverdue(_flushQueuedAt, _clock.Elapsed))
        {
            _flushHurried = true;
            queue.TryEnqueue(Microsoft.UI.Dispatching.DispatcherQueuePriority.Normal, FlushSizes);
        }
        QueueFlush(queue);
    }

    private bool _firstSizesQueued;
    private bool _firstSizesWait;

    private bool IsFirstSize(ulong handle, Size size) =>
        ResizePacer.IsFirstSize(_sentSizes.TryGetValue(handle, out var sent) ? (sent.Width, sent.Height) : null, size.Width, size.Height);

    private void QueueFirstSizes(Microsoft.UI.Dispatching.DispatcherQueue queue)
    {
        if (_firstSizesQueued) return;
        _firstSizesQueued = true;
        queue.TryEnqueue(SizePriority, SendFirstSizes);
    }

    /// <summary>
    /// The first size a view ever has doesn't wait for a drag to rest (TakesFirstSizes). All that
    /// one layout pass brought go together.
    /// </summary>
    private void SendFirstSizes()
    {
        _firstSizesQueued = false;
        var sizes = PendingFirstSizes();
        _firstSizesWait = sizes.Count > 0 && !_pacer.TakesFirstSizes(_clock.Elapsed);
        if (sizes.Count > 0 && !_firstSizesWait)
        {
            var started = _clock.Elapsed;
            Send(sizes);
            SendSizesOfNewViews(sizes, started);
        }
        ShowSized();
    }

    private List<(ulong Key, double Width, double Height)> PendingFirstSizes() => _pendingSizes
        .Where(p => _store.Nodes.ContainsKey(p.Key) && IsFirstSize(p.Key, p.Value))
        .Select(p => (p.Key, p.Value.Width, p.Value.Height))
        .ToList();

    private void Send(List<(ulong Key, double Width, double Height)> sizes)
    {
        foreach (var (handle, width, height) in sizes)
        {
            _pendingSizes.Remove(handle);
            _sentSizes[handle] = new Size(width, height);
        }
        var started = _clock.Elapsed;
        _events.SendLayoutChanged(sizes, []);
        _pacer.SentFirstSizes(_clock.Elapsed, _clock.Elapsed - started);
    }

    /// <summary>How long new views may hold up a drag that goes on. Past it, a moment with one cut off is better than a window that sticks.</summary>
    private static readonly TimeSpan LongestTurn = TimeSpan.FromMilliseconds(100);

    /// <summary>Whether the person drags on: the mouse has moved with its button down, and the window hasn't followed yet.</summary>
    internal Func<bool> IsStepWaiting { get; set; } = () =>
    {
        const uint mouseMove = 0x0002;
        // The first button, or the second for someone who has them swapped.
        return (GetQueueStatus(mouseMove) >> 16 & mouseMove) != 0 && (GetAsyncKeyState(0x01) < 0 || GetAsyncKeyState(0x02) < 0);
    };

    [System.Runtime.InteropServices.DllImport("user32.dll")]
    private static extern uint GetQueueStatus(uint flags);

    [System.Runtime.InteropServices.DllImport("user32.dll")]
    private static extern short GetAsyncKeyState(int key);

    /// <summary>
    /// The views that the sizes just sent have brought get theirs now, whatever the pacer says: in a drag
    /// the next step comes before their turn in the queue, and they would be seen cut off or empty.
    /// </summary>
    /// <param name="sent">In a drag, the first sizes just sent. Null at rest, when no other size has to wait either.</param>
    /// <returns>Whether there were new views.</returns>
    private bool SendSizesOfNewViews(List<(ulong Key, double Width, double Height)>? sent, TimeSpan started)
    {
        // A view's first size may change what is around it, and so give it a second one.
        var views = sent?.Select(s => s.Key).ToHashSet();
        var areNew = false;
        for (var round = 1; round < MostSizeRounds; round++)
        {
            (CurrentRootElement as FrameworkElement)?.UpdateLayout();
            var sizes = PendingFirstSizes();
            areNew |= sizes.Count > 0;
            // Without new views nothing is hidden, and the others' sizes can take their turn.
            if (!areNew && views is null) return false;
            sizes.AddRange(_pendingSizes
                .Where(p => _store.Nodes.ContainsKey(p.Key) && !IsFirstSize(p.Key, p.Value) && views?.Contains(p.Key) != false
                    && !(_sentSizes.TryGetValue(p.Key, out var known) && known == p.Value))
                .Select(p => (p.Key, p.Value.Width, p.Value.Height)));
            if (sizes.Count == 0) break;
            if (_clock.Elapsed - started > LongestTurn && IsStepWaiting())
            {
                // The rest takes its turns in the queue, with steps of the drag between them.
                _dragGoesOn = true;
                break;
            }
            views?.UnionWith(sizes.Select(s => s.Key));
            Send(sizes);
        }
        return areNew;
    }

    private void FlushSizes()
    {
        var delay = _pacer.Delay(_clock.Elapsed);
        if (delay > TimeSpan.Zero)
        {
            SendFirstSizes();
            // Still queued: it looks again when the drag could be at rest.
            if (_sizeTimer is null)
            {
                _sizeTimer = Microsoft.UI.Dispatching.DispatcherQueue.GetForCurrentThread().CreateTimer();
                _sizeTimer.IsRepeating = false;
                _sizeTimer.Tick += (_, _) => FlushSizes();
            }
            _sizeTimer.Interval = delay;
            _sizeTimer.Start();
            return;
        }
        ReleaseRatios();
        var started = _clock.Elapsed;
        var known = _sentSizes.Keys.ToHashSet();
        var resizedWindow = false;
        if (_pendingWindowSize is { } windowSize && windowSize != _sentWindowSize)
        {
            _sentWindowSize = windowSize;
            _sendWindowSize?.Invoke(windowSize);
            resizedWindow = true;
        }
        _pendingWindowSize = null;
        var isNews = FlushLaidOutSizes() || resizedWindow;
        // A drag that ends where it began says nothing about how long the app takes.
        if (isNews)
        {
            var cost = _clock.Elapsed - started;
            var broughtViews = SendSizesOfNewViews(null, started);
            var newPage = _sentSizes.Keys.Count(view => !known.Contains(view)) * 2 > _sentSizes.Count;
            _pacer.Sent(cost, resizedWindow, broughtViews, newPage);
        }
        ShowSized();
    }

    private readonly Dictionary<ulong, Size> _pendingSizes = new();
    private bool _sizeFlushQueued;
    private bool _flushHurried;
    private TimeSpan _flushQueuedAt;

    private readonly Dictionary<ulong, Size> _sentSizes = new();

    /// <summary>Whether there was a size or a place the app didn't have.</summary>
    private bool FlushLaidOutSizes()
    {
        _sizeFlushQueued = false;
        var positions = MovedViews();
        if (_pendingSizes.Count + positions.Count == 0) return false;
        var sizes = _pendingSizes
            .Where(p => _store.Nodes.ContainsKey(p.Key) && !(_sentSizes.TryGetValue(p.Key, out var sent) && sent == p.Value))
            .Select(p => (p.Key, p.Value.Width, p.Value.Height))
            .ToList();
        _pendingSizes.Clear();
        if (sizes.Count + positions.Count == 0) return false;
        foreach (var gone in _sentSizes.Keys.Where(h => !_store.Nodes.ContainsKey(h)).ToList()) _sentSizes.Remove(gone);
        foreach (var (handle, width, height) in sizes) _sentSizes[handle] = new Size(width, height);
        foreach (var (handle, x, y) in positions) _positioned[handle] = new Point(x, y);
        _events.SendLayoutChanged(sizes, positions);
        return true;
    }

    private UIElement CreateNativeElement(TepWinUIWidgetNode node)
    {
        var handle = node.Handle;
        if (node.CommandMenuRole == "bar") return CreateCommandMenuHost();
        if (node.CommandMenuRole == "menu") return new MenuBarItem();
        switch (node.Kind)
        {
            case "text":
                return node.HasPicturesInText ? new RichTextBlock() : new TextBlock();

            case "button":
            case "navigationLink":
            {
                var btn = new Button();
                btn.Click += (_, _) =>
                {
                    if (!_isApplyingProperties) _events.SendClick(handle);
                };
                TellPresses(btn, handle);
                return btn;
            }

            case "toggle" when node.ToggleStyle == "checkbox":
            {
                var cb = new CheckBox { VerticalAlignment = VerticalAlignment.Center };
                cb.Checked += (_, _) =>
                {
                    if (!_isApplyingProperties) _events.SendBoolChanged(handle, true);
                };
                cb.Unchecked += (_, _) =>
                {
                    if (!_isApplyingProperties) _events.SendBoolChanged(handle, false);
                };
                return cb;
            }

            case "toggle" when node.ToggleStyle == "button":
            {
                var tb = new ToggleButton { VerticalAlignment = VerticalAlignment.Center };
                tb.Checked += (_, _) =>
                {
                    if (!_isApplyingProperties) _events.SendBoolChanged(handle, true);
                };
                tb.Unchecked += (_, _) =>
                {
                    if (!_isApplyingProperties) _events.SendBoolChanged(handle, false);
                };
                return tb;
            }

            case "toggle":
            {
                // SwiftUI's switch Toggle (and a Fluent settings row): label leading, switch trailing,
                // across the row; no header above the switch, no On/Off text (strata-637.10).
                var toggle = new ToggleSwitch
                {
                    OnContent = null,
                    OffContent = null,
                    MinWidth = 0,
                    // The template's room before its On/Off text, which is not shown: without this
                    // the switch stops short of the edge the other rows end at.
                    Margin = new Thickness(0, 0, -12, 0),
                    FocusVisualMargin = new Thickness(-7, -3, 5, -3), // around the switch, not that room
                    HorizontalAlignment = HorizontalAlignment.Right,
                    VerticalAlignment = VerticalAlignment.Center,
                };
                toggle.Toggled += (_, _) =>
                {
                    if (!_isApplyingProperties) _events.SendBoolChanged(handle, toggle.IsOn);
                };
                var row = new Grid { ColumnSpacing = 12 };
                row.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
                row.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
                var label = new TextBlock { VerticalAlignment = VerticalAlignment.Center, TextWrapping = TextWrapping.Wrap };
                row.Children.Add(label);
                Grid.SetColumn(toggle, 1);
                row.Children.Add(toggle);
                return row;
            }

            case "textEditor" when node.ShowsTextRuns:
                return MakeRichEditor(handle);

            case "textField":
            case "textEditor":
            {
                var box = new TextBox();
                RedoWithShift(box);
                if (node.Kind == "textEditor")
                {
                    box.AcceptsReturn = true;
                    box.TextWrapping = TextWrapping.Wrap;
                    ScrollViewer.SetVerticalScrollBarVisibility(box, ScrollBarVisibility.Auto);
                }
                box.TextChanged += (_, _) => ReportText(handle, box, WithNewlines(box.Text));
                box.SelectionChanged += (_, _) => QueueSelectionReport(handle, box);
                box.GotFocus += (_, _) => TellFieldFocus(handle, box, true);
                box.LostFocus += (_, _) => TellFieldFocus(handle, box, false);
                if (node.Kind == "textField")
                {
                    box.KeyDown += (_, e) =>
                    {
                        if (!_isApplyingProperties && e.Key == VirtualKey.Enter)
                        {
                            _events.SendClick(handle);
                        }
                    };
                }
                return box;
            }

            case "secureField":
            {
                var pwd = new PasswordBox();
                pwd.PasswordChanged += (_, _) => ReportText(handle, pwd, pwd.Password);
                pwd.GotFocus += (_, _) => TellFieldFocus(handle, pwd, true);
                pwd.LostFocus += (_, _) => TellFieldFocus(handle, pwd, false);
                return pwd;
            }

            case "slider":
            {
                var slider = new TepSlider(isHeld => _events.SendBoolChanged(handle, isHeld));
                slider.ValueChanged += (_, e) =>
                {
                    if (_isApplyingProperties) return;
                    var allowed = slider.Allowed(e.NewValue);
                    if (allowed != e.NewValue) slider.Value = allowed; // comes back here
                    else _events.SendDoubleChanged(handle, e.NewValue);
                };
                return slider;
            }

            case "stepper":
            {
                var num = new NumberBox { SpinButtonPlacementMode = NumberBoxSpinButtonPlacementMode.Inline };
                RedoWithShift(num);
                num.ValueChanged += (_, e) =>
                {
                    if (!_isApplyingProperties && !double.IsNaN(e.NewValue))
                    {
                        _events.SendDoubleChanged(handle, e.NewValue);
                    }
                };
                return num;
            }

            case "link":
                // Its text, not the edge of its hover area, lines up with the views around it.
                var hyperlink = new HyperlinkButton { Padding = new Thickness(0, 5, 0, 6), BorderThickness = new Thickness(0) };
                // The view decides what a press does (openURL), so there is no NavigateUri.
                hyperlink.Click += (_, _) => { if (!_isApplyingProperties) _events.SendClick(handle); };
                return hyperlink;

            case "image":
                // A point size without data: a raster still being encoded, whose data comes in an update.
                if (node.ImagePointWidth is not null || !string.IsNullOrEmpty(node.ImageDataBase64) || !string.IsNullOrEmpty(node.ImageName) || !string.IsNullOrEmpty(node.UrlString))
                {
                    return new Microsoft.UI.Xaml.Controls.Image { Stretch = Stretch.Uniform };
                }
                return new FontIcon { FontFamily = SegoeIcons };

            case "menu":
                return new DropDownButton();

            case "picker" when node.PickerStyle == "segmented":
                return CreateSegmentedPicker(handle);

            case "picker" when node.PickerStyle == "inline":
                return CreateInlinePicker(handle);

            case "picker":
            {
                var combo = new ComboBox();
                combo.SelectionChanged += (_, _) =>
                {
                    if (!_isApplyingProperties && combo.SelectedIndex >= 0)
                    {
                        _events.SendSelectionChanged(handle, combo.SelectedIndex);
                    }
                };
                return combo;
            }

            case "searchBar":
            {
                // .searchable wraps the view it modifies: the search box above, that view below.
                // Level with a page's title and a list's rows, which it filters.
                var search = new AutoSuggestBox { QueryIcon = new SymbolIcon(Symbol.Find), Margin = new Thickness(16, 0, 16, 0) };
                RedoWithShift(search);
                SetUpSearchField(handle, search);
                search.TextChanged += (_, e) =>
                {
                    if (e.Reason == AutoSuggestionBoxTextChangeReason.UserInput) ReportText(handle, search, search.Text);
                };
                // Return, or a press of the magnifying glass: .onSubmit(of: .search).
                search.QuerySubmitted += (_, _) =>
                {
                    if (_isApplyingProperties) return;
                    // The box's own Text, and TextChanged, come a moment after the typing.
                    ReportText(handle, search, FieldIn(search)?.Text ?? search.Text);
                    _events.SendClick(handle);
                };
                // The box gives the focus on to the field in it, which is no change for the app. These
                // events come a moment later, so what counts is where the focus is then.
                var hadFocus = false;
                void TellFocus()
                {
                    if (_isApplyingProperties || HasFocus(search) == hadFocus) return;
                    hadFocus = !hadFocus;
                    _events.SendFocusChanged(handle, hadFocus);
                }
                search.GotFocus += (_, _) => TellFocus();
                search.LostFocus += (_, _) => TellFocus();
                var host = new Grid { RowSpacing = 8 };
                host.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
                host.RowDefinitions.Add(new RowDefinition { Height = new GridLength(1, GridUnitType.Star) });
                host.Children.Add(search);
                return host;
            }

            case "datePicker":
            {
                var dp = new CalendarDatePicker();
                dp.DateChanged += (_, e) =>
                {
                    if (!_isApplyingProperties && e.NewDate is DateTimeOffset dto)
                    {
                        _events.SendDoubleChanged(handle, dto.ToUnixTimeSeconds());
                    }
                };
                return dp;
            }

            case "colorPicker":
            {
                var cp = new ColorPicker();
                cp.ColorChanged += (_, e) =>
                {
                    if (!_isApplyingProperties)
                    {
                        var c = e.NewColor;
                        var hex = $"#{c.A:X2}{c.R:X2}{c.G:X2}{c.B:X2}";
                        _events.SendTextChanged(handle, hex);
                    }
                };
                return cp;
            }

            case "progress":
                return IsBar(node)
                    ? new ProgressBar()
                    : new ProgressRing { IsActive = true };

            case "gauge":
                return new ProgressBar();

            case "canvas":
                return new Canvas();

            case "webView":
                return new WebView2();

            case "videoPlayer":
                return new MediaPlayerElement
                {
                    AreTransportControlsEnabled = true,
                };

            case "divider":
                return new Border
                {
                    Height = 1,
                    HorizontalAlignment = HorizontalAlignment.Stretch,
                    Background = DividerBrush(),
                };

            case "spacer":
                return new Grid();

            case "color":
            case "shape":
            case "linearGradient":
            case "radialGradient":
                return new Border();

            case "groupBox":
                return CreateGroupBox();

            case "disclosureGroup":
            {
                // Fluent expanders span their container; the content lines up with the header.
                var exp = new Expander
                {
                    HorizontalAlignment = HorizontalAlignment.Stretch,
                    HorizontalContentAlignment = HorizontalAlignment.Stretch,
                };
                exp.Expanding += (_, _) =>
                {
                    if (!_isApplyingProperties) _events.SendBoolChanged(handle, true);
                };
                exp.Collapsed += (_, _) =>
                {
                    if (!_isApplyingProperties) _events.SendBoolChanged(handle, false);
                };
                return exp;
            }

            case "sheet":
            case "popover":
            case "alert":
            case "confirmationDialog":
                // Holds the view the modifier is attached to; the presented content goes into a
                // dialog or flyout (TepWinUIRenderer.Presentations.cs).
                return new Grid();

            case "vStack":
                return new TepStackLayoutPanel { Orientation = Orientation.Vertical };

            case "hStack":
                return new TepStackLayoutPanel { Orientation = Orientation.Horizontal };

            case "grid":
                // Cells of every GridRow are placed here directly (TepWinUIRenderer.Grids.cs).
                return new Grid();

            case "lazyVGrid":
                return new TepLazyGridPanel { Orientation = Orientation.Vertical };

            case "lazyHGrid":
                return new TepLazyGridPanel { Orientation = Orientation.Horizontal };

            case "tableRow":
                return CreateTableRow(handle);

            case "table":
                return CreateTable(handle);

            case "contextMenu":
            case "swipeActions": // a mouse can't swipe: the actions open from a right-click instead
                return CreateContextHost(handle);

            case "section":
                return CreateSection(handle);

            case "list":
                return CreateList();

            case "form":
                // Scrolls like a List; its rows end clear of the edge or of a sheet's buttons.
                var form = CreateList();
                ListRowsOf(form).Padding = new Thickness(0, 0, 0, 12);
                return form;

            case "vSplitView":
                return new StackPanel { Orientation = Orientation.Vertical };

            case "gridRow":
            case "hSplitView":
                return new StackPanel { Orientation = Orientation.Horizontal };

            case "inspector":
                return new TepInspectorLayout();

            case "contentUnavailable":
                return CreateContentUnavailable();

            case "toolbar":
            {
                var toolbarHost = CreateToolbarHost();
                _toolbarHosts.Add(toolbarHost, null);
                return toolbarHost;
            }

            case "scrollView":
                return new ScrollViewer();

            case "navigationSplitView":
                // A desktop NavigationSplitView keeps its sidebar beside the detail; Auto mode would
                // hide it behind a hamburger below 1008px and lay the detail under the toggle.
            {
                var splitNav = new NavigationView
                {
                    PaneDisplayMode = NavigationViewPaneDisplayMode.Left,
                    IsPaneToggleButtonVisible = false,
                    IsPaneOpen = true,
                    OpenPaneLength = 240,
                    IsBackButtonVisible = NavigationViewBackButtonVisible.Collapsed,
                    IsSettingsVisible = false,
                };
                // A native sidebar's item (see ApplyNativeSidebar) clicks the row it stands for.
                splitNav.ItemInvoked += (_, args) =>
                {
                    if (_isApplyingProperties || args.InvokedItemContainer is not NavigationViewItem { Tag: ulong row } item) return;
                    if (item.SelectsOnInvoked) _events.SendClick(row);
                    else ClickSidebarFooter(item, row);
                };
                splitNav.SizeChanged += (_, _) => ApplySplitPaneMode(splitNav);
                return splitNav;
            }

            case "navigationStack":
                // Title row, then the screen; a screen that takes all the space fills the rest.
                return new TepStackLayoutPanel { Orientation = Orientation.Vertical };

            case "tabView" when node.TabViewStyle == "page":
                return new TepPageHost(page =>
                {
                    if (!_isApplyingProperties) _events.SendSelectionChanged(handle, page);
                });

            case "tabView":
            {
                var nav = new NavigationView
                {
                    IsBackButtonVisible = NavigationViewBackButtonVisible.Collapsed,
                    IsSettingsVisible = false,
                    OpenPaneLength = 200,
                };
                nav.SizeChanged += (_, _) => ApplyAdaptiveTabMode(nav, handle);
                nav.SelectionChanged += (_, args) =>
                {
                    if (!_isApplyingProperties &&
                        args.SelectedItem is NavigationViewItem selectedItem &&
                        selectedItem.Tag is int idx)
                    {
                        _events.SendSelectionChanged(handle, idx);
                    }
                };
                return nav;
            }

            case "window":
                return new StackPanel { Orientation = Orientation.Vertical };

            case "zStack":
                // Grid children share one cell, so they overlay back-to-front like a ZStack.
                var zStack = node.StackSizedBy is { } sizedBy ? new TepModifiedViewPanel { IsViewLast = sizedBy == "last" } : new Grid();
                if (node.GestureKind == "geometry") ReportLaidOutSize(zStack, handle); // a measured custom Layout
                return zStack;

            case "group":
            {
                if (node.LazyRows is not null) return CreateLazyRowsPlaceholder(handle);
                // Transparent wrapper: onTapGesture / onLongPressGesture / refreshable / onKeyPress.
                if (node.GestureKind == "tap")
                {
                    var tapHost = new TepTapGestureHost(() =>
                    {
                        if (!_isApplyingProperties) _events.SendClick(handle);
                    });
                    bool Click(object source, Windows.Foundation.Point at, bool isDoubleTap)
                    {
                        if (source is ButtonBase || !tapHost.Completes(isDoubleTap)) return false; // nested buttons handle their own taps
                        if (!_isApplyingProperties) _events.SendTap(handle, at.X, at.Y);
                        return tapHost.Count > 1; // then it is no click for a view around this one
                    }
                    tapHost.Tapped += (_, e) => e.Handled |= Click(e.OriginalSource, e.GetPosition(tapHost), isDoubleTap: false);
                    tapHost.DoubleTapped += (_, e) => e.Handled |= Click(e.OriginalSource, e.GetPosition(tapHost), isDoubleTap: true);
                    return tapHost;
                }
                if (node.GestureKind == "hover")
                {
                    var hoverHost = new Grid { Background = new SolidColorBrush(Microsoft.UI.Colors.Transparent) };
                    void Moved(Microsoft.UI.Xaml.Input.PointerRoutedEventArgs e, bool entered)
                    {
                        // Only .onContinuousHover wants to know where the pointer is.
                        if (_store.Nodes.TryGetValue(handle, out var n) && n.DoubleValue == 1)
                        {
                            var at = e.GetCurrentPoint(hoverHost).Position;
                            _events.SendPointerMoved(handle, at.X, at.Y);
                        }
                        else if (entered) _events.SendHoverChanged(handle, true);
                    }
                    hoverHost.PointerEntered += (_, e) => Moved(e, entered: true);
                    hoverHost.PointerMoved += (_, e) => Moved(e, entered: false);
                    hoverHost.PointerExited += (_, _) => _events.SendHoverChanged(handle, false);
                    return hoverHost;
                }
                if (node.GestureKind == "drag")
                {
                    var dragHost = new Grid
                    {
                        Background = new SolidColorBrush(Microsoft.UI.Colors.Transparent),
                        ManipulationMode = ManipulationModes.TranslateX | ManipulationModes.TranslateY,
                    };
                    double dragStartX = 0, dragStartY = 0;
                    dragHost.ManipulationStarted += (_, e) =>
                    {
                        dragStartX = e.Position.X;
                        dragStartY = e.Position.Y;
                    };
                    dragHost.ManipulationDelta += (_, e) =>
                    {
                        if (!_isApplyingProperties)
                        {
                            _events.SendDrag(
                                handle,
                                "changed",
                                dragStartX,
                                dragStartY,
                                dragStartX + e.Cumulative.Translation.X,
                                dragStartY + e.Cumulative.Translation.Y);
                        }
                    };
                    dragHost.ManipulationCompleted += (_, e) =>
                    {
                        if (!_isApplyingProperties)
                        {
                            _events.SendDrag(
                                handle,
                                "ended",
                                dragStartX,
                                dragStartY,
                                dragStartX + e.Cumulative.Translation.X,
                                dragStartY + e.Cumulative.Translation.Y);
                        }
                    };
                    return dragHost;
                }
                if (node.GestureKind == "windowDrag") return CreateWindowDragHost(handle);
                if (node.GestureKind == "secondaryDrag") return CreateSecondaryDragHost(handle);
                if (node.GestureKind == "scrollWheel") return CreateScrollWheelHost(handle);
                if (node.GestureKind == "magnification")
                {
                    var zoomHost = new Grid
                    {
                        Background = new SolidColorBrush(Microsoft.UI.Colors.Transparent),
                        ManipulationMode = ManipulationModes.Scale,
                    };
                    zoomHost.ManipulationDelta += (_, e) =>
                    {
                        if (!_isApplyingProperties)
                        {
                            _events.SendMagnification(handle, "changed", e.Cumulative.Scale);
                        }
                    };
                    zoomHost.ManipulationCompleted += (_, e) =>
                    {
                        if (!_isApplyingProperties)
                        {
                            _events.SendMagnification(handle, "ended", e.Cumulative.Scale);
                        }
                    };
                    return zoomHost;
                }
                if (node.GestureKind == "longPress")
                {
                    return CreateLongPressHost(handle);
                }
                if (node.GestureKind == "refresh")
                {
                    var refreshHost = new RefreshContainer();
                    refreshHost.RefreshRequested += (_, args) =>
                    {
                        var deferral = args.GetDeferral();
                        try
                        {
                            if (!_isApplyingProperties) _events.SendClick(handle);
                        }
                        finally
                        {
                            deferral.Complete();
                        }
                    };
                    refreshHost.KeyDown += (_, e) =>
                    {
                        if (!_isApplyingProperties && e.Key == VirtualKey.F5)
                        {
                            refreshHost.RequestRefresh();
                            e.Handled = true;
                        }
                    };
                    return refreshHost;
                }
                if (node.GestureKind == "proposal")
                {
                    // ViewThatFits: report the width offered to the view, not the width it takes.
                    var proposalHost = new TepProposalHost();
                    proposalHost.ProposedWidthChanged += width => QueueSizeReport(proposalHost, handle, new Size(width, 0));
                    return proposalHost;
                }
                if (node.GestureKind == "geometry")
                {
                    var geometryHost = node.MeasuresIdealHeight ? new TepIdealHeightHost() : new Grid();
                    ReportLaidOutSize(geometryHost, handle);
                    return geometryHost;
                }
                if (node.GestureKind == "keyPress")
                {
                    var keyHost = new Grid();
                    keyHost.KeyDown += (_, e) =>
                    {
                        if (_isApplyingProperties) return;
                        var wireKey = MapVirtualKeyToWireName(e.Key);
                        if (wireKey is not null)
                        {
                            _events.SendKeyPress(handle, wireKey, CurrentKeyModifierMask());
                        }
                    };
                    return keyHost;
                }
                return new TepFrameBox();
            }

            case "nativeHost":
                if (node.NativeViewType is { } type && NativeViewFactories.TryGetValue(type, out var factory))
                {
                    return factory(node);
                }
                if (node.NativeViewType is { } name && MakeNativeView(node, name) is { } nativeView) return nativeView;
                return UnsupportedPlaceholder(node, $"Native view '{node.NativeViewType ?? "?"}' has no registered WinUI factory");

            default:
                return UnsupportedPlaceholder(node, $"No WinUI mapping for Tep view kind '{node.Kind}'");
        }
    }

    /// <summary>A visible, logged stand-in, so unmapped views can't disappear silently.</summary>
    private UIElement UnsupportedPlaceholder(TepWinUIWidgetNode node, string message)
    {
        System.Diagnostics.Debug.WriteLine($"TepWinUI: {message} (handle {node.Handle})");
        UnsupportedNodeRendered?.Invoke(node);
        var panel = new Grid(); // still a Panel, so any children remain visible
        panel.Children.Add(new Border
        {
            BorderBrush = new SolidColorBrush(Microsoft.UI.Colors.OrangeRed),
            BorderThickness = new Thickness(1),
            Padding = new Thickness(4),
            Child = new TextBlock { Text = message, FontSize = 11, Opacity = 0.8 },
        });
        return panel;
    }

    private void ApplyProperties(TepWinUIWidgetNode node, UIElement element)
    {
        _isApplyingProperties = true;
        try
        {
            // What a wrapper draws, such as the background of a text, fades and moves with the view.
            var whole = _elements.TryGetValue(node.Handle, out var outermost) ? outermost : element;
            PrepareAnimatedChange(node, whole);
            whole.Opacity = node.Opacity;
            // A view at opacity 0 takes no clicks either, as in SwiftUI: they reach what is behind it.
            SetOptional(whole, UIElement.IsHitTestVisibleProperty, node.LazyRows is null && node.AllowsHitTesting && node.Opacity > 0 ? null : false);
            if (node.LazyRows is { } lazyRows) SyncLazyRowsPlaceholder(node.Handle, lazyRows, (FrameworkElement)element);
            if (node.Kind == "groupBox" && element is Grid groupBoxHost) SyncGroupBoxTitle(groupBoxHost, node);
            if (node.Kind == "section" && element is StackPanel sectionPanel) SyncSectionHeader(sectionPanel, node);
            if (node.Kind == "nativeHost") SyncNativeView(node);

            if (element is FrameworkElement fe)
            {
                SetOptional(fe, FrameworkElement.MarginProperty, node.Padding is null ? null : ToThickness(node.Padding));
                var (width, height) = (node.Width, node.Height);
                if (node.AspectRatio is double aspectRatio && aspectRatio > 0 && !WantsRatioBox(node))
                {
                    if (height is null) height = width / aspectRatio;
                    else width ??= height * aspectRatio;
                }
                var room = PaddingAroundFrame(node);
                SetOptional(fe, FrameworkElement.WidthProperty, width + room.Width);
                SetOptional(fe, FrameworkElement.HeightProperty, height + room.Height);
                SetOptional(fe, FrameworkElement.MinWidthProperty, node.MinWidth + room.Width);
                SetOptional(fe, FrameworkElement.MaxWidthProperty, node.MaxWidth + room.Width);
                SetOptional(fe, FrameworkElement.MinHeightProperty, node.MinHeight + room.Height ?? StandardButtonHeight(node, fe));
                SetOptional(fe, FrameworkElement.MaxHeightProperty, node.MaxHeight + room.Height);
                // A node's own HorizontalAlignment/VerticalAlignment describe how a stack aligns its
                // children (ApplyChildAlignment), never the node itself. frame(max…: .infinity) also
                // stretches outside stacks (ScrollView content, Border children), which that pass skips.
                if (node.FillMaxWidth && !node.FixedSizeHorizontal) fe.HorizontalAlignment = FillHorizontal(node, fe);
                if (node.FillMaxHeight && !node.FixedSizeVertical) fe.VerticalAlignment = FillVertical(node, fe);
                if (node.LayoutPriority is double lp && lp > 0 && !node.FixedSizeHorizontal)
                {
                    fe.HorizontalAlignment = HorizontalAlignment.Stretch;
                }
                if (node.IgnoresSafeArea)
                {
                    fe.Margin = new Thickness(0);
                    if (!node.FixedSizeHorizontal) fe.HorizontalAlignment = HorizontalAlignment.Stretch;
                    if (!node.FixedSizeVertical) fe.VerticalAlignment = VerticalAlignment.Stretch;
                }
                if (node.BlurRadius is double blur && blur > 0.01)
                {
                    whole.Opacity = Math.Min(whole.Opacity, Math.Clamp(1.0 - blur * 0.02, 0.35, 0.92));
                }
                if (node.Kind == "navigationSplitView" && element is NavigationView splitNav)
                {
                    SetOptional(splitNav, NavigationView.OpenPaneLengthProperty, node.SidebarWidth is > 0 ? node.SidebarWidth : null);
                    bool detailOnly = node.ColumnVisibility == "detailOnly" ||
                        (node.SplitColumns is { } columns && !columns.StartsWith("sidebar", StringComparison.Ordinal));
                    _splitDetailOnly[splitNav] = detailOnly;
                    ApplySplitPaneMode(splitNav);
                }
                if (node.GlassEffect && element is Border glassBorder)
                {
                    glassBorder.Background ??= new SolidColorBrush(Color.FromArgb(184, 245, 247, 250));
                    glassBorder.BorderBrush ??= new SolidColorBrush(Color.FromArgb(90, 255, 255, 255));
                    if (glassBorder.BorderThickness == new Thickness(0))
                    {
                        glassBorder.BorderThickness = new Thickness(1);
                    }
                    if (glassBorder.CornerRadius == new CornerRadius(0))
                    {
                        glassBorder.CornerRadius = new CornerRadius(16);
                    }
                }
                var transformed = node.RotationDegrees is not null || node.ScaleX is not null || node.ScaleY is not null || node.OffsetX is not null || node.OffsetY is not null;
                SetOptional(whole, UIElement.RenderTransformOriginProperty, transformed ? new Point(node.AnchorX ?? 0.5, node.AnchorY ?? 0.5) : null);
                SetOptional(whole, UIElement.RenderTransformProperty, !transformed ? null : new CompositeTransform
                {
                    Rotation = node.RotationDegrees ?? 0,
                    ScaleX = node.ScaleX ?? 1,
                    ScaleY = node.ScaleY ?? 1,
                    TranslateX = node.OffsetX ?? 0,
                    TranslateY = node.OffsetY ?? 0,
                });
                SetOptional(fe, ToolTipService.ToolTipProperty, NonEmpty(node.TooltipText) ?? TepToolbarRow.CompactTip(fe));
                SetOptional(fe, AutomationProperties.NameProperty, NonEmpty(node.AutomationName));
                SetOptional(fe, AutomationProperties.HelpTextProperty, NonEmpty(node.AccessibilityHint));
                SetOptional(fe, AutomationProperties.AutomationIdProperty, NonEmpty(node.AccessibilityIdentifier));
                // .accessibilityValue: read after the name (e.g. "Volume, 50 percent"). WinUI has no
                // per-element Value outside controls with a value pattern; ItemStatus is what Narrator reads.
                if (!string.IsNullOrEmpty(node.AccessibilityValue)) AutomationProperties.SetItemStatus(fe, node.AccessibilityValue);
                else fe.ClearValue(AutomationProperties.ItemStatusProperty);
                ApplyTint(fe, node.TintHex);
                if (fe is TepTapGestureHost clicked && node.GestureKind == "tap") clicked.Count = Math.Max(1, (int)node.DoubleValue);
                if (fe is TepLongPressHost pressed) pressed.Duration = node.DoubleValue;
                // Of a row it is all that drags and takes drops: SyncRowDrags, and StyleListRows in lists that number them.
                if (node.ListRowIndex is null && !IsDraggedAsRow(node)) SyncDragAndDrop(node, fe);
                SyncClip(node.IsClipped, fe);
                SetOptional(fe, AutomationProperties.HeadingLevelProperty, !node.IsHeading ? null
                    : node.HeadingLevel is >= 1 and <= 6 ? (Microsoft.UI.Xaml.Automation.Peers.AutomationHeadingLevel)node.HeadingLevel.Value
                    : Microsoft.UI.Xaml.Automation.Peers.AutomationHeadingLevel.Level2);
                SetOptional(fe, FrameworkElement.FlowDirectionProperty, node.LayoutDirection is null ? null
                    : node.LayoutDirection == "rightToLeft" ? FlowDirection.RightToLeft : FlowDirection.LeftToRight);
            }

            if (element is Control control)
            {
                SyncEnabled(control, node);
                SyncFocus(control, node.IsFocused);
            }

            if (node.Kind == "contentUnavailable" && element is Grid unavailableHost)
            {
                ApplyContentUnavailable(node, unavailableHost);
            }

            switch (element)
            {
                case TextBlock tb:
                    tb.IsTextSelectionEnabled = node.IsTextSelectable;
                    SetOptional(tb, TextBlock.FontSizeProperty, node.FontSize);
                    SetOptional(tb, TextBlock.FontFamilyProperty, node.FluentFontFamily is string fam ? new FontFamily(fam) : null);
                    // The 1 of Segoe UI Variable is narrower than its other digits.
                    SetOptional(tb, Microsoft.UI.Xaml.Documents.Typography.NumeralAlignmentProperty, node.IsMonospacedDigit ? FontNumeralAlignment.Tabular : null);
                    SetOptional(tb, TextBlock.FontWeightProperty, node.FluentFontWeight is string fw ? ParseFontWeight(fw) : null);
                    tb.FontStyle = node.IsItalic ? FontStyle.Italic : FontStyle.Normal;
                    // SwiftUI Text wraps when width is constrained and truncates with an ellipsis
                    // only past lineLimit; WinUI's TextBlock defaults to a single clipped line.
                    if (node.FixedSizeHorizontal)
                    {
                        tb.TextWrapping = TextWrapping.NoWrap;
                        tb.TextTrimming = TextTrimming.None;
                    }
                    else
                    {
                        tb.TextWrapping = TextWrapping.Wrap;
                        tb.TextTrimming = TextTrimming.CharacterEllipsis;
                    }
                    SetOptional(tb, TextBlock.MaxLinesProperty, node.LineLimit);
                    var spaced = node.LineSpacing is > 0;
                    SetOptional(tb, TextBlock.LineHeightProperty, spaced ? (node.FontSize ?? (tb.FontSize > 0 ? tb.FontSize : 14.0)) + node.LineSpacing : null);
                    SetOptional(tb, TextBlock.LineStackingStrategyProperty, spaced ? LineStackingStrategy.BlockLineHeight : null);
                    // WinUI counts letter spacing in thousandths of the font size.
                    tb.CharacterSpacing = node.Tracking is double tracking && tb.FontSize > 0
                        ? (int)Math.Round(tracking / tb.FontSize * 1000) : 0;
                    SetOptional(tb, TextBlock.TextAlignmentProperty, node.TextAlignment switch
                    {
                        null => null,
                        "center" => TextAlignment.Center,
                        "trailing" => TextAlignment.Right,
                        _ => TextAlignment.Left,
                    });
                    SetOptional(tb, TextBlock.ForegroundProperty, BrushFrom(node.ForegroundHex));
                    ApplyText(tb, node);
                    break;

                case RichTextBlock pictured when node.HasPicturesInText:
                    ApplyPicturedText(pictured, node);
                    break;

                case MenuBarItem menuBarItem:
                    menuBarItem.Title = node.Title ?? string.Empty;
                    break;

                case DropDownButton menuBtn:
                    SetMenuIndicatorHidden(menuBtn, node.MenuIndicatorHidden);
                    ApplyMenuButtonStyle(menuBtn, node);
                    if (!string.IsNullOrEmpty(node.Title) || node.SafeChildren.Count < 2)
                    {
                        menuBtn.Content = node.Title ?? "Menu"; // else slot 1 is a custom label view
                    }
                    if (node.Options is { Count: > 0 } menuItems)
                    {
                        var flyout = new MenuFlyout();
                        for (var i = 0; i < menuItems.Count; i++)
                        {
                            var idx = i;
                            var item = new MenuFlyoutItem { Text = menuItems[i] };
                            item.Click += (_, _) => _events.SendSelectionChanged(node.Handle, idx);
                            flyout.Items.Add(item);
                        }
                        menuBtn.Flyout = flyout;
                    }
                    break;

                case Button btn:
                    if (node.SafeChildren.Count == 0) ShowButtonLabel(btn, node);
                    SetOptional(btn, Control.BackgroundProperty, node is { ButtonRole: "destructive", FluentButtonStyle: "AccentButtonStyle" }
                        ? ThemeBrush("SystemFillColorCriticalBrush") : null);
                    if (node.ButtonRole == "destructive")
                    {
                        // role: .destructive is red: the label, or the fill of a prominent button.
                        var critical = ThemeBrush("SystemFillColorCriticalBrush")!;
                        if (node.FluentButtonStyle == "AccentButtonStyle")
                        {
                            btn.Foreground = new SolidColorBrush(Microsoft.UI.Colors.White);
                        }
                        else
                        {
                            btn.Foreground = critical;
                        }
                    }
                    else if (btn.ReadLocalValue(Control.ForegroundProperty) != DependencyProperty.UnsetValue &&
                             node.ForegroundHex is null)
                    {
                        btn.ClearValue(Control.ForegroundProperty);
                    }
                    object? buttonStyle = null;
                    if (!string.IsNullOrEmpty(node.FluentButtonStyle)) Application.Current?.Resources.TryGetValue(node.FluentButtonStyle, out buttonStyle);
                    SetOptional(btn, FrameworkElement.StyleProperty, buttonStyle as Style);
                    ApplyPlainButtonStyle(btn, node.FluentButtonStyle == PlainButtonStyleKey);
                    if (node.FluentButtonStyle != PlainButtonStyleKey && ButtonPadding(node.ControlSize) is { } sizePadding) btn.Padding = sizePadding;
                    ApplyKeyboardAccelerator(btn, node.AcceleratorKey, node.AcceleratorModifiers);
                    break;

                case CheckBox cb:
                    if (cb.Content is not UIElement) cb.Content = VisibleLabel(node) ?? string.Empty; // else its own label view
                    Microsoft.UI.Xaml.Automation.AutomationProperties.SetName(cb, node.Title ?? string.Empty);
                    cb.IsChecked = node.IsOn;
                    break;

                case ToggleButton tb:
                    if (tb.Content is not UIElement) tb.Content = node.Title ?? string.Empty; // else its own label view
                    Microsoft.UI.Xaml.Automation.AutomationProperties.SetName(tb, node.Title ?? string.Empty);
                    tb.IsChecked = node.IsOn;
                    break;

                case Grid { Children: [TextBlock toggleLabel, ToggleSwitch toggle, ..] } when node.Kind == "toggle":
                    toggleLabel.Text = node.Title ?? string.Empty;
                    toggleLabel.Visibility = VisibleLabel(node) is null ? Visibility.Collapsed : Visibility.Visible;
                    Microsoft.UI.Xaml.Automation.AutomationProperties.SetName(toggle, node.Title ?? string.Empty);
                    toggle.IsOn = node.IsOn;
                    toggle.IsEnabled = !node.IsDisabled; // the row is a Grid, which has no such state
                    SetOptional(toggleLabel, TextBlock.ForegroundProperty, node.IsDisabled ? ThemeBrush("TextFillColorDisabledBrush") : null);
                    break;

                case ToggleSwitch toggle:
                    toggle.Header = VisibleLabel(node);
                    NameHiddenLabel(toggle, node);
                    toggle.IsOn = node.IsOn;
                    break;

                case TepSelectorBar selectorBar:
                    ApplySegmentedPicker(selectorBar, node);
                    break;

                case RadioButtons radios:
                    ApplyInlinePicker(radios, node);
                    break;

                case TextBox textBox:
                    ApplyTextFieldStyle(textBox, node.TextFieldStyle);
                    var newText = TextToShow(textBox, WithNewlines(textBox.Text), node.Text);
                    if (newText is not null)
                    {
                        // The control would put the cursor before the new text: whoever typed at the end goes on there.
                        var (cursor, wasAtEnd) = (textBox.SelectionStart, textBox.SelectionStart >= textBox.Text.Length);
                        textBox.Text = newText;
                        textBox.SelectionStart = wasAtEnd ? textBox.Text.Length : Math.Min(cursor, textBox.Text.Length);
                    }
                    ApplyTextSelection(textBox, node, hasNewText: newText is not null);
                    textBox.PlaceholderText = node.Placeholder ?? string.Empty;
                    break;

                case TepRichEditor editor:
                    ApplyRichEditor(editor, node);
                    break;

                case PasswordBox pwdBox:
                    if (TextToShow(pwdBox, pwdBox.Password, node.Text) is { } secret) pwdBox.Password = secret;
                    pwdBox.PlaceholderText = node.Placeholder ?? string.Empty;
                    break;

                case TepSlider slider:
                    slider.Configure(node.RangeLower, node.RangeUpper, node.StepValue, node.SliderDetails);
                    slider.Value = node.DoubleValue;
                    break;

                case WebView2 webView:
                    ApplyWebView(webView, node);
                    break;

                case MediaPlayerElement videoPlayer:
                    ApplyVideoPlayer(videoPlayer, node);
                    break;

                case NumberBox numBox:
                    numBox.Header = VisibleLabel(node);
                    NameHiddenLabel(numBox, node);
                    numBox.Minimum = node.RangeLower;
                    numBox.Maximum = node.RangeUpper;
                    numBox.SmallChange = node.StepValue > 0 ? node.StepValue : 1.0;
                    numBox.Value = node.DoubleValue;
                    break;

                case HyperlinkButton link:
                    // A label built from views is its content already (SetChildren).
                    if (node.SafeChildren.Count == 0) link.Content = node.Title ?? node.UrlString ?? string.Empty;
                    break;

                case FontIcon icon:
                    SetSymbol(icon, node.FluentIcon, node.FluentGlyph);
                    // Image(systemName:).font(...) sizes the symbol like text, as in SwiftUI.
                    // With no font it goes with body text: 16, Fluent's icon size beside 14-point text.
                    icon.FontSize = node.FontSize ?? 16;
                    if (BrushFrom(node.ForegroundHex) is { } tint) icon.Foreground = tint;
                    else icon.ClearValue(IconElement.ForegroundProperty); // a button's or row's own
                    break;

                case Microsoft.UI.Xaml.Controls.Image img:
                    ApplyImageSource(img, node);
                    if (!node.ImageResizable && node.ImagePointWidth is double pointWidth && node.ImagePointHeight is double pointHeight)
                    {
                        // A raster drawn at a scale above 1 shows at its point size, not one DIP per pixel.
                        img.Stretch = Stretch.Uniform;
                        if (node.Width is null) img.Width = pointWidth;
                        if (node.Height is null) img.Height = pointHeight;
                    }
                    if (!string.IsNullOrEmpty(node.ImageDataBase64) &&
                        !string.Equals(img.Tag as string, node.ImageDataBase64, StringComparison.Ordinal))
                    {
                        try
                        {
                            var bytes = Convert.FromBase64String(node.ImageDataBase64);
                            var bitmap = new BitmapImage();
                            using var ms = new MemoryStream(bytes);
                            bitmap.SetSource(ms.AsRandomAccessStream());
                            img.Source = bitmap;
                            img.Tag = node.ImageDataBase64;
                        }
                        catch
                        {
                            // Ignore malformed image payloads gracefully.
                        }
                    }
                    break;

                case ScrollViewer scroller:
                    if (node.Kind == "list") ListRowsOf(scroller).Spacing = node.Spacing;
                    switch (node.ScrollAxes)
                    {
                        case "horizontal":
                            scroller.HorizontalScrollBarVisibility = ScrollBarVisibility.Auto;
                            scroller.HorizontalScrollMode = ScrollMode.Auto;
                            scroller.VerticalScrollBarVisibility = ScrollBarVisibility.Disabled;
                            scroller.VerticalScrollMode = ScrollMode.Disabled;
                            break;
                        case "both":
                            scroller.HorizontalScrollBarVisibility = ScrollBarVisibility.Auto;
                            scroller.HorizontalScrollMode = ScrollMode.Auto;
                            scroller.VerticalScrollBarVisibility = ScrollBarVisibility.Auto;
                            scroller.VerticalScrollMode = ScrollMode.Auto;
                            break;
                        default:
                            scroller.HorizontalScrollBarVisibility = ScrollBarVisibility.Disabled;
                            scroller.HorizontalScrollMode = ScrollMode.Disabled;
                            scroller.VerticalScrollBarVisibility = ScrollBarVisibility.Auto;
                            scroller.VerticalScrollMode = ScrollMode.Auto;
                            break;
                    }
                    // Windows keeps a finger's drag to the direction it starts in, unless told not to.
                    (scroller.IsHorizontalRailEnabled, scroller.IsVerticalRailEnabled) = (node.ScrollLocksAxis, node.ScrollLocksAxis);
                    SnapScroll(scroller, node);
                    FlashBars(scroller, node.ScrollBarFlashes);
                    HoldScroll(scroller, node.ScrollAnchorX, node.ScrollAnchorY, node.ScrollSizeAnchorX, node.ScrollSizeAnchorY);
                    if (node.ScrollIndicatorsHidden)
                    {
                        // Still scrolls (wheel, touch, keyboard); only the bars are hidden.
                        if (scroller.HorizontalScrollBarVisibility == ScrollBarVisibility.Auto)
                            scroller.HorizontalScrollBarVisibility = ScrollBarVisibility.Hidden;
                        if (scroller.VerticalScrollBarVisibility == ScrollBarVisibility.Auto)
                            scroller.VerticalScrollBarVisibility = ScrollBarVisibility.Hidden;
                    }
                    if (node.ScrollDisabled) DisableScrolling(scroller);
                    break;

                case TepPageHost pages:
                    pages.Update(node.Options?.Count ?? 0, node.SelectedIndex, node.PageDots, ThemeBrush("ControlFillColorSecondaryBrush"));
                    break;

                case NavigationView navView when node.Kind == "tabView":
                {
                    var tabStyle = node.TabViewStyle ?? "automatic";
                    if (tabStyle == "tabBarOnly")
                    {
                        _adaptiveTabViews.Remove(navView);
                        navView.PaneDisplayMode = NavigationViewPaneDisplayMode.Top;
                        navView.IsPaneToggleButtonVisible = false;
                    }
                    else
                    {
                        _adaptiveTabViews.Add(navView);
                        ApplyAdaptiveTabMode(navView, node.Handle);
                    }
                    SyncTabPane(navView, node);
                    break;
                }

                case Expander expander:
                    // With no title the header is the label view (SetExpanderChildren).
                    if (!string.IsNullOrEmpty(node.Title) || expander.Header is not UIElement) expander.Header = node.Title ?? string.Empty;
                    expander.IsExpanded = node.IsExpanded;
                    break;

                case ComboBox combo:
                    combo.Header = VisibleLabel(node);
                    NameHiddenLabel(combo, node);
                    // A new list clears the selection, and with it the text the box is sized for.
                    if (node.Options is not null && !(combo.ItemsSource is IReadOnlyList<string> shown && shown.SequenceEqual(node.Options)))
                    {
                        combo.ItemsSource = node.Options;
                    }
                    if (node.SelectedIndex >= 0 && node.Options is not null && node.SelectedIndex < node.Options.Count)
                    {
                        combo.SelectedIndex = node.SelectedIndex;
                    }
                    break;

                case Grid { Children: [AutoSuggestBox search, ..] } searchHost when node.Kind == "searchBar":
                    var query = TextToShow(search, search.Text, node.Text);
                    if (query is not null) search.Text = query;
                    search.PlaceholderText = node.Placeholder ?? "Search";
                    SyncEnabled(search, node);
                    FollowSearchField(node.Handle, search, hasNewText: query is not null);
                    FoldSearchField(searchHost, search, node);
                    SyncFocus(search, node.IsFocused);
                    break;

                case ProgressBar bar:
                    bar.Minimum = node.RangeLower;
                    bar.Maximum = node.RangeUpper > node.RangeLower ? node.RangeUpper : node.RangeLower + 1.0;
                    bar.Value = node.DoubleValue;
                    break;

                case CalendarDatePicker dp:
                    dp.Header = VisibleLabel(node);
                    NameHiddenLabel(dp, node);
                    if (node.DoubleValue > 0)
                    {
                        dp.Date = DateTimeOffset.FromUnixTimeSeconds((long)node.DoubleValue);
                    }
                    break;

                case Canvas canvas:
                    RenderWinUICanvas(canvas, node.CanvasCommandsJson, node.CanvasColors, isShape: node.IsOpaque is null);
                    break;

                case Border border:
                    if (node.ShapeKind is "circle" or "capsule")
                    {
                        SetCornerRadius(border, double.PositiveInfinity);
                    }
                    else if (node.CornerRadius is double cr)
                    {
                        SetCornerRadius(border, cr);
                    }
                    else if (node.ShapeKind == "roundedRectangle")
                    {
                        SetCornerRadius(border, 8);
                    }
                    else if (_requestedRadii.TryGetValue(border, out _))
                    {
                        SetCornerRadius(border, 0); // it had a radius before
                    }
                    if (node.GradientStops is { Count: >= 2 } stops)
                    {
                        if (node.Kind == "radialGradient")
                        {
                            // SwiftUI: center is a unit point; radii are in points, and the stops
                            // run from startRadius to endRadius.
                            var radial = new RadialGradientBrush();
                            var start = node.RangeLower;
                            var end = node.RangeUpper > start ? node.RangeUpper : start + 1;
                            foreach (var stop in stops)
                            {
                                if (TryParseColor(stop.ColorHex, out var sc))
                                {
                                    radial.GradientStops.Add(new GradientStop { Color = sc, Offset = (start + stop.Location * (end - start)) / end });
                                }
                            }
                            void PlaceRadial()
                            {
                                var w = Math.Max(border.ActualWidth, 1);
                                var h = Math.Max(border.ActualHeight, 1);
                                var center = new Point((node.GradientStartX ?? 0.5), (node.GradientStartY ?? 0.5));
                                radial.Center = center;
                                radial.GradientOrigin = center;
                                radial.RadiusX = end / w;
                                radial.RadiusY = end / h;
                            }
                            PlaceRadial();
                            border.SizeChanged += (_, _) => PlaceRadial();
                            border.Background = radial;
                        }
                        else
                        {
                            var brush = new LinearGradientBrush
                            {
                                StartPoint = new Point(node.GradientStartX ?? 0.5, node.GradientStartY ?? 0),
                                EndPoint = new Point(node.GradientEndX ?? 0.5, node.GradientEndY ?? 1),
                            };
                            foreach (var stop in stops)
                            {
                                if (TryParseColor(stop.ColorHex, out var sc))
                                {
                                    brush.GradientStops.Add(new GradientStop { Color = sc, Offset = stop.Location });
                                }
                            }
                            border.Background = brush;
                        }
                    }
                    else
                    {
                        SetOptional(border, Border.BackgroundProperty, BrushFrom(node.FillHex ?? node.BackgroundHex));
                    }
                    var stroke = BrushFrom(node.StrokeHex ?? node.BorderHex);
                    var strokeWidth = stroke is null ? null : node.StrokeWidth ?? node.BorderWidth;
                    SetOptional(border, Border.BorderBrushProperty, strokeWidth is null ? null : stroke);
                    SetOptional(border, Border.BorderThicknessProperty, strokeWidth is double bw ? new Thickness(bw) : null);
                    break;

                case StackPanel stack:
                    stack.Spacing = node.Spacing;
                    break;

                case TepStackLayoutPanel stackLayout:
                    stackLayout.Spacing = node.Spacing;
                    if (node.Kind is "vStack" or "hStack")
                    {
                        // A frame along the axis places the children by its own alignment (centered
                        // unless it says otherwise); without one the stack hugs them.
                        var vertical = node.Kind == "vStack";
                        var framed = vertical ? FramesHeight(node) : FramesWidth(node);
                        stackLayout.MainPosition = !framed ? 0
                            : vertical ? Fraction(ToVertical(node.FrameVerticalAlignment)) : Fraction(ToHorizontal(node.FrameHorizontalAlignment));
                        stackLayout.CrossPosition = vertical
                            ? Fraction(ToHorizontal(node.HorizontalAlignment)) : Fraction(ToVertical(node.VerticalAlignment));
                        // Across the axis, a frame places the children as one block.
                        stackLayout.CrossFramePosition = !(vertical ? FramesWidth(node) : FramesHeight(node)) ? null
                            : vertical ? Fraction(ToHorizontal(node.FrameHorizontalAlignment)) : Fraction(ToVertical(node.FrameVerticalAlignment));
                    }
                    break;

                case TepLazyGridPanel lazyGrid:
                    lazyGrid.Spacing = node.Spacing;
                    if (node.GridColumnSpecs is { Count: > 0 } specs) lazyGrid.Specs = specs;
                    break;
            }
        }
        finally
        {
            _isApplyingProperties = false;
        }
    }

    private static FontWeight ParseFontWeight(string weight) => weight switch
    {
        "Thin" => FontWeights.Thin,
        "Light" => FontWeights.Light,
        "Medium" => FontWeights.Medium,
        "SemiBold" => FontWeights.SemiBold,
        "Bold" => FontWeights.Bold,
        "ExtraBold" => FontWeights.ExtraBold,
        "Black" => FontWeights.Black,
        _ => FontWeights.Normal,
    };

    /// <summary>
    /// A wire color: <c>#AARRGGBB</c>, or <c>theme:&lt;Key&gt;</c> for a Fluent theme brush
    /// (secondary text, background levels, materials) that follows light/dark, optionally
    /// <c>theme:&lt;Key&gt;@&lt;keep&gt;</c> for the brush at a fraction of its opacity.
    /// </summary>
    private static Brush? BrushFrom(string? spec)
    {
        if (spec is not null && spec.StartsWith("theme:", StringComparison.Ordinal))
        {
            var at = spec.IndexOf('@');
            if (at < 0) return ThemeBrush(spec[6..]);
            var brush = ThemeBrush(spec[6..at]);
            if (!double.TryParse(spec[(at + 1)..], System.Globalization.NumberStyles.Float,
                    System.Globalization.CultureInfo.InvariantCulture, out var keep)) return brush;
            return brush is SolidColorBrush solid
                ? new SolidColorBrush(solid.Color) { Opacity = solid.Opacity * Math.Clamp(keep, 0, 1) }
                : brush;
        }
        return TryParseColor(spec, out var color) ? new SolidColorBrush(color) : null;
    }

    private static bool TryParseColor(string? hex, out Color color)
    {
        color = default;
        if (hex is not null && hex.StartsWith("theme:", StringComparison.Ordinal))
        {
            // Gradient stops need a Color: take the theme brush's current color.
            if (BrushFrom(hex) is SolidColorBrush themed)
            {
                // A translucent theme style ("theme:Key@0.18") carries its fraction as the brush's Opacity.
                color = themed.Color;
                color.A = (byte)Math.Round(color.A * Math.Clamp(themed.Opacity, 0, 1));
                return true;
            }
            return false;
        }
        // "light|dark": a named color that is brighter in Dark Mode.
        if (hex?.IndexOf('|') is int bar and > 0) hex = IsDarkTheme ? hex[(bar + 1)..] : hex[..bar];
        if (string.IsNullOrEmpty(hex) || hex.Length != 9 || hex[0] != '#')
        {
            return false;
        }
        try
        {
            var a = Convert.ToByte(hex.Substring(1, 2), 16);
            var r = Convert.ToByte(hex.Substring(3, 2), 16);
            var g = Convert.ToByte(hex.Substring(5, 2), 16);
            var b = Convert.ToByte(hex.Substring(7, 2), 16);
            color = Color.FromArgb(a, r, g, b);
            return true;
        }
        catch
        {
            return false;
        }
    }

    private static void ApplyWebView(WebView2 webView, TepWinUIWidgetNode node)
    {
        var signature = $"{node.UrlString ?? ""}|{node.WebHTML ?? ""}|{node.WebBaseURL ?? ""}|{node.WebJavaScriptEnabled}";
        if (webView.Tag as string == signature) return;
        webView.Tag = signature;

        if (!string.IsNullOrEmpty(node.WebHTML))
        {
            var html = node.WebHTML;
            _ = webView.EnsureCoreWebView2Async().AsTask().ContinueWith(t =>
            {
                if (t.IsCompletedSuccessfully)
                {
                    webView.DispatcherQueue.TryEnqueue(() =>
                    {
                        if (webView.CoreWebView2 is { } core)
                        {
                            core.Settings.IsScriptEnabled = node.WebJavaScriptEnabled;
                            core.NavigateToString(html);
                        }
                    });
                }
            });
        }
        else if (!string.IsNullOrEmpty(node.UrlString) && Uri.TryCreate(node.UrlString, UriKind.Absolute, out var uri))
        {
            webView.Source = uri;
        }
    }

    private static void ApplyVideoPlayer(MediaPlayerElement player, TepWinUIWidgetNode node)
    {
        var signature = $"{node.UrlString ?? ""}|{node.IsOn}|{node.DoubleValue:F2}";
        if (player.Tag as string == signature) return;
        player.Tag = signature;

        player.AutoPlay = node.IsOn;
        if (!string.IsNullOrEmpty(node.UrlString) && Uri.TryCreate(node.UrlString, UriKind.Absolute, out var uri))
        {
            player.Source = MediaSource.CreateFromUri(uri);
        }
        if (player.MediaPlayer is { } mp)
        {
            mp.Volume = Math.Clamp(node.DoubleValue, 0.0, 1.0);
            if (node.IsOn) mp.Play();
            else mp.Pause();
        }
    }

    private static string? MapVirtualKeyToWireName(VirtualKey key) => key switch
    {
        VirtualKey.Enter => "return",
        VirtualKey.Escape => "escape",
        VirtualKey.Tab => "tab",
        VirtualKey.Space => "space",
        VirtualKey.Back or VirtualKey.Delete => "delete",
        VirtualKey.Up => "upArrow",
        VirtualKey.Down => "downArrow",
        VirtualKey.Left => "leftArrow",
        VirtualKey.Right => "rightArrow",
        VirtualKey.Home => "home",
        VirtualKey.End => "end",
        VirtualKey.PageUp => "pageUp",
        VirtualKey.PageDown => "pageDown",
        >= VirtualKey.A and <= VirtualKey.Z => ((char)('a' + (key - VirtualKey.A))).ToString(),
        >= VirtualKey.Number0 and <= VirtualKey.Number9 => ((char)('0' + (key - VirtualKey.Number0))).ToString(),
        _ => null,
    };

    private static int CurrentKeyModifierMask()
    {
        var mask = 0;
        var down = Windows.UI.Core.CoreVirtualKeyStates.Down;
        if (Microsoft.UI.Input.InputKeyboardSource.GetKeyStateForCurrentThread(VirtualKey.Shift).HasFlag(down)) mask |= 1 << 0;
        if (Microsoft.UI.Input.InputKeyboardSource.GetKeyStateForCurrentThread(VirtualKey.Control).HasFlag(down)) mask |= 1 << 1;
        if (Microsoft.UI.Input.InputKeyboardSource.GetKeyStateForCurrentThread(VirtualKey.Menu).HasFlag(down)) mask |= 1 << 2;
        if (Microsoft.UI.Input.InputKeyboardSource.GetKeyStateForCurrentThread(VirtualKey.LeftWindows).HasFlag(down) ||
            Microsoft.UI.Input.InputKeyboardSource.GetKeyStateForCurrentThread(VirtualKey.RightWindows).HasFlag(down)) mask |= 1 << 3;
        return mask;
    }
}
