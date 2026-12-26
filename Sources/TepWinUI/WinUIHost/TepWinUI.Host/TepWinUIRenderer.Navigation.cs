using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Media;
using TepWinUI.Core;

namespace TepWinUI.Host;

public sealed partial class TepWinUIRenderer
{
    private sealed record NavigationHeader(Grid Row, Button Back, TextBlock Title);

    // ---- NavigationSplitView columns -------------------------------------------------------

    private const double DefaultContentColumnWidth = 300;
    private readonly Dictionary<NavigationView, Grid> _splitContentHosts = new();
    // The detail's title row in a three-column split (the header would span the content column).
    private readonly Dictionary<NavigationView, TextBlock> _splitDetailTitles = new();
    // The same title when it shares the detail toolbar's row (its leading slot), as a page header.
    private readonly Dictionary<NavigationView, (TextBlock Title, Grid? Bar)> _splitBarTitles = new();
    private readonly System.Runtime.CompilerServices.ConditionalWeakTable<Grid, object?> _toolbarHosts = new();
    // A split view's sidebar column (its node), and whether it shows native navigation items.
    private readonly Dictionary<NavigationView, ulong> _splitSidebars = new();
    private readonly HashSet<NavigationView> _nativeSidebars = new();
    private readonly Dictionary<NavigationView, bool> _splitDetailOnly = new();

    /// <summary>Below this width a native sidebar folds to its icon rail, as NavigationView's Auto mode does.</summary>
    private const double SidebarCompactBelowWidth = 1008;

    private sealed record SidebarRow(ulong Handle, string Title, TepWinUIWidgetNode? Symbol, bool IsSelected, string? Badge, bool IsDisabled = false);
    private sealed record SidebarHeader(string Title);

    /// <summary>
    /// A desktop sidebar of icon-and-title rows (`List(selection:) { Label(...).tag(...) }`,
    /// NavigationLinks) reads as Fluent navigation items: the native selection indicator, hover,
    /// keyboard and compact rail. Sections become item headers, and a number at a row's end its
    /// badge. Any richer row keeps the list.
    /// </summary>
    private List<object>? NativeSidebarEntries(ulong listHandle)
    {
        if (!_store.Nodes.TryGetValue(listHandle, out var list) || list.Kind != "list") return null;
        var entries = new List<object>();

        bool Walk(ulong handle)
        {
            if (!_store.Nodes.TryGetValue(handle, out var node)) return false;
            switch (node.Kind)
            {
                case "navigationLink":
                    if (ReadSidebarRow(node) is not { } row) return false;
                    entries.Add(row);
                    return true;
                case "section":
                    if (!string.IsNullOrEmpty(node.Title)) entries.Add(new SidebarHeader(node.Title));
                    return node.SafeChildren.All(Walk);
                case "group":
                    return node.SafeChildren.All(Walk);
                default:
                    return false;
            }
        }

        return list.SafeChildren.All(Walk) && entries.OfType<SidebarRow>().Any() ? entries : null;
    }

    /// <summary>A row, button or menu with one line of text (or a named symbol) and at most one symbol; null for anything richer.</summary>
    private SidebarRow? ReadSidebarRow(TepWinUIWidgetNode node)
    {
        var texts = new List<string>();
        TepWinUIWidgetNode? symbol = null;
        var badge = node.BadgeText;
        var atEnd = false;

        bool ReadLabel(TepWinUIWidgetNode part)
        {
            switch (part.Kind)
            {
                case "text" when atEnd && !string.IsNullOrEmpty(part.Text):
                    if (badge is not null || !int.TryParse(part.Text, System.Globalization.NumberStyles.AllowThousands,
                            System.Globalization.CultureInfo.CurrentCulture, out var count)) return false;
                    badge = count.ToString(System.Globalization.CultureInfo.InvariantCulture);
                    return true;
                case "text":
                    if (!string.IsNullOrEmpty(part.Text)) texts.Add(part.Text);
                    return true;
                case "image" when part.FluentIcon is not null || part.FluentGlyph is not null:
                    if (symbol is not null) return false;
                    symbol = part;
                    return true;
                case "spacer":
                    atEnd = texts.Count > 0;
                    return true;
                case "hStack" or "group" or "label" or "zStack":
                    return part.SafeChildren.All(child => _store.Nodes.TryGetValue(child, out var c) && ReadLabel(c));
                default:
                    return false;
            }
        }

        var label = node.Kind != "menu" ? node.SafeChildren : MenuParts(node).Label is ulong custom ? new[] { custom } : Array.Empty<ulong>();
        if (!label.All(child => _store.Nodes.TryGetValue(child, out var c) && ReadLabel(c))) return null;
        if (texts.Count == 0 && !string.IsNullOrEmpty(node.Title)) texts.Add(node.Title);
        // A symbol alone still has the name that assistive technologies read.
        if (texts.Count == 0 && symbol is not null && (NonEmpty(node.AutomationName) ?? NonEmpty(node.TooltipText)) is { } name) texts.Add(name);
        return texts.Count == 1
            ? new SidebarRow(node.Handle, texts[0], symbol, node.IsSelected, badge, node.IsDisabled)
            : null;
    }

    /// <summary>
    /// The buttons a sidebar keeps below its list (`List { … }.safeAreaInset(edge: .bottom) { … }`,
    /// a stack of the list and the inset) or in its toolbar, and the list itself; no buttons for a
    /// list alone.
    /// </summary>
    private (ulong List, List<SidebarRow> Footer)? SplitSidebarFooter(ulong sidebar)
    {
        if (!_store.Nodes.TryGetValue(sidebar, out var node)) return null;
        var footer = new List<SidebarRow>();
        if (node.Kind == "list") return (sidebar, footer);
        if (node.Kind == "toolbar")
        {
            var parts = node.SafeChildren.Where(_store.Nodes.ContainsKey).ToLookup(h => _store.Nodes[h].ToolbarPlacement is null);
            if (parts[true].Count() != 1 || SplitSidebarFooter(parts[true].First()) is not { } inner) return null;
            footer.AddRange(inner.Footer);
            // A main action belongs above the rows, where the hosted list has it.
            if (parts[false].Any(h => _store.Nodes[h].ToolbarPlacement == "primaryAction")) return null;
            return parts[false].All(Walk) ? (inner.List, footer) : null;
        }
        if (node.Kind != "vStack" || node.SafeChildren.Count < 2) return null;

        bool Walk(ulong handle)
        {
            if (!_store.Nodes.TryGetValue(handle, out var part)) return false;
            switch (part.Kind)
            {
                case "button":
                case "menu" when part.CommandMenuRole is null && part.Options is not { Count: > 0 }:
                    if (ReadSidebarRow(part) is not { } row) return false;
                    footer.Add(row);
                    return true;
                case "vStack" or "hStack" or "group": // a ToolbarItem is a row
                    return part.SafeChildren.All(Walk);
                case "divider" or "spacer":
                    return true;
                default:
                    return false;
            }
        }

        if (!node.SafeChildren.Skip(1).All(Walk) || footer.Count == 0) return null;
        // The list may have a toolbar of its own inside the inset; those buttons come last.
        if (SplitSidebarFooter(node.SafeChildren[0]) is not { } list) return null;
        footer.AddRange(list.Footer);
        return (list.List, footer);
    }

    private readonly HashSet<ulong> _sidebarFooterClicks = new();

    /// <summary>One click per activation: UI Automation's Select raises ItemInvoked twice for an item that takes no selection.</summary>
    private void ClickSidebarFooter(NavigationViewItem item, ulong row)
    {
        if (!_sidebarFooterClicks.Add(row)) return;
        item.DispatcherQueue.TryEnqueue(() =>
        {
            _sidebarFooterClicks.Remove(row);
            if (TryGetContentElement(row, out var element) && element is DropDownButton menu) menu.Flyout?.ShowAt(item);
            else _events.SendClick(row);
        });
    }

    /// <summary>What a modifier set on the row, or on the one view that the row wraps.</summary>
    private string? OfRow(ulong handle, Func<TepWinUIWidgetNode, string?> value)
    {
        while (_store.Nodes.TryGetValue(handle, out var node))
        {
            if (NonEmpty(value(node)) is { } found) return found;
            if (node.SafeChildren.Count != 1) return null;
            handle = node.SafeChildren[0];
        }
        return null;
    }

    private void ApplySidebarRow(NavigationViewItem item, SidebarRow row)
    {
        if (!Equals(item.Content, row.Title)) item.Content = row.Title;
        Microsoft.UI.Xaml.Automation.AutomationProperties.SetName(item, row.Title);
        SetOptional(item, ToolTipService.ToolTipProperty, OfRow(row.Handle, n => n.TooltipText));
        SetOptional(item, Microsoft.UI.Xaml.Automation.AutomationProperties.HelpTextProperty, OfRow(row.Handle, n => n.AccessibilityHint));
        SetOptional(item, Microsoft.UI.Xaml.Automation.AutomationProperties.AutomationIdProperty, OfRow(row.Handle, n => n.AccessibilityIdentifier));
        if (row.Symbol is { } symbol)
        {
            if (item.Icon is FontIcon icon) SetSymbol(icon, symbol.FluentIcon, symbol.FluentGlyph);
            else item.Icon = SymbolIcon(symbol.FluentIcon, symbol.FluentGlyph);
        }
        else if (item.Icon is not null)
        {
            item.Icon = null;
        }
        var badge = item.InfoBadge is { } b ? (b.Value >= 0 ? b.Value.ToString() : "•") : null;
        var wantedBadge = row.Badge is null ? null : (int.TryParse(row.Badge, out var n) ? n.ToString() : "•");
        if (badge != wantedBadge) item.InfoBadge = row.Badge is null ? null : MakeBadge(row.Badge);
        item.IsEnabled = !row.IsDisabled;
    }

    /// <summary>
    /// The items made for a native sidebar, shown or not. NavigationView goes on using one that was taken out,
    /// and once .NET has collected it, setting the pane's mode or opening it throws. So none is dropped: one that
    /// isn't shown is used for the next new row.
    /// </summary>
    private sealed class SidebarItems
    {
        private readonly List<NavigationViewItem> _rows = new();
        private readonly List<NavigationViewItemHeader> _headers = new();

        public Dictionary<ulong, NavigationViewItem> Rows(IReadOnlyCollection<ulong> handles)
        {
            var known = _rows.Where(i => handles.Contains((ulong)i.Tag)).ToDictionary(i => (ulong)i.Tag);
            var free = new Queue<NavigationViewItem>(_rows.Where(i => !handles.Contains((ulong)i.Tag)));
            foreach (var handle in handles.Where(h => !known.ContainsKey(h)))
            {
                if (!free.TryDequeue(out var item)) _rows.Add(item = new NavigationViewItem());
                item.Tag = handle;
                known[handle] = item;
            }
            return known;
        }

        public NavigationViewItemHeader Header(string title, List<object> shown)
        {
            var free = _headers.Where(h => !shown.Contains(h)).ToList();
            var header = free.FirstOrDefault(h => Equals(h.Content, title)) ?? free.FirstOrDefault();
            if (header is null) _headers.Add(header = new NavigationViewItemHeader());
            if (!Equals(header.Content, title)) header.Content = title;
            return header;
        }
    }

    private readonly Dictionary<NavigationView, SidebarItems> _sidebarItems = new();

    /// <summary>Shows the split's sidebar as navigation items when it can; false keeps the list.</summary>
    private bool ApplyNativeSidebar(NavigationView nav)
    {
        var parts = _splitSidebars.TryGetValue(nav, out var sidebar) ? SplitSidebarFooter(sidebar) : null;
        var entries = parts is { } found ? NativeSidebarEntries(found.List) : null;
        if (entries is null)
        {
            if (_nativeSidebars.Remove(nav))
            {
                nav.MenuItems.Clear();
                nav.FooterMenuItems.Clear();
            }
            return false;
        }
        if (_nativeSidebars.Add(nav) || nav.PaneCustomContent is not null) nav.PaneCustomContent = null;

        if (!_sidebarItems.TryGetValue(nav, out var made)) made = _sidebarItems[nav] = new SidebarItems();
        var items = made.Rows(entries.OfType<SidebarRow>().Concat(parts!.Value.Footer).Select(r => r.Handle).ToHashSet());
        var wanted = new List<object>();
        NavigationViewItem? selected = null;
        foreach (var entry in entries)
        {
            switch (entry)
            {
                case SidebarHeader header:
                    wanted.Add(made.Header(header.Title, wanted));
                    break;
                case SidebarRow row:
                    var item = items[row.Handle];
                    item.SelectsOnInvoked = true;
                    ApplySidebarRow(item, row);
                    if (row.IsSelected) selected = item;
                    wanted.Add(item);
                    break;
            }
        }
        if (!nav.MenuItems.SequenceEqual(wanted))
        {
            nav.MenuItems.Clear();
            foreach (var item in wanted) nav.MenuItems.Add(item);
        }

        // Buttons, not places: a footer item runs its action and never takes the selection.
        var footer = new List<object>();
        foreach (var row in parts.Value.Footer)
        {
            var item = items[row.Handle];
            item.SelectsOnInvoked = false;
            ApplySidebarRow(item, row);
            footer.Add(item);
        }
        if (!nav.FooterMenuItems.SequenceEqual(footer))
        {
            nav.FooterMenuItems.Clear();
            foreach (var item in footer) nav.FooterMenuItems.Add(item);
        }
        _sidebarSelections[nav] = selected;
        ShowSidebarSelection(nav);
        return true;
    }

    // The item that the app has selected in a native sidebar.
    private readonly Dictionary<NavigationView, NavigationViewItem?> _sidebarSelections = new();

    /// <summary>A click selects an item by itself, whether or not the app then does.</summary>
    private void ShowSidebarSelection(NavigationView nav)
    {
        var selected = _sidebarSelections.GetValueOrDefault(nav);
        if (ReferenceEquals(nav.SelectedItem, selected)) return;
        var wasApplying = _isApplyingProperties;
        _isApplyingProperties = true;
        try { nav.SelectedItem = selected; }
        finally { _isApplyingProperties = wasApplying; }
    }

    /// <summary>Keeps native sidebars in step with their rows (selection, titles, badges).</summary>
    private void SyncNativeSidebars()
    {
        foreach (var nav in _splitSidebars.Keys.ToList())
        {
            var wasNative = _nativeSidebars.Contains(nav);
            if (!_changed.Within(_splitSidebars[nav], _store.Nodes))
            {
                if (wasNative) ShowSidebarSelection(nav);
                continue;
            }
            RowPasses = (RowPasses.Lists, RowPasses.Sidebars + 1);
            if (ApplyNativeSidebar(nav))
            {
                // .toolbar(removing: .sidebarToggle) is in the sidebar: the split view itself needn't have changed.
                ApplySplitPaneMode(nav);
                continue;
            }
            if (!wasNative) continue;
            // The rows outgrew navigation items: show the list itself again.
            if (_elements.TryGetValue(_splitSidebars[nav], out var list))
            {
                DetachFromParent(list);
                nav.PaneCustomContent = list;
            }
            ApplySplitPaneMode(nav);
        }
    }

    /// <summary>
    /// The pane beside the detail: closed when the split shows only its detail; a native sidebar
    /// folds to its icon rail on a narrow window (with the toggle to open it); a hosted list stays open.
    /// </summary>
    private void ApplySplitPaneMode(NavigationView nav)
    {
        var detailOnly = _splitDetailOnly.GetValueOrDefault(nav);
        var native = _nativeSidebars.Contains(nav);
        var mode = detailOnly
            ? NavigationViewPaneDisplayMode.LeftMinimal
            : native && nav.ActualWidth > 0 && nav.ActualWidth < SidebarCompactBelowWidth
                ? NavigationViewPaneDisplayMode.LeftCompact
                : NavigationViewPaneDisplayMode.Left;
        var toggles = native && !detailOnly && !RemovesSidebarToggle(nav);
        // A pane that the person folded is folded again when the window is wide or the sidebar is back.
        var couldFold = nav.PaneDisplayMode == NavigationViewPaneDisplayMode.Left && nav.IsPaneToggleButtonVisible;
        if (couldFold) _foldedPanes[nav] = !nav.IsPaneOpen;
        if (nav.PaneDisplayMode != mode) nav.PaneDisplayMode = mode;
        nav.IsPaneToggleButtonVisible = toggles;
        if (mode == NavigationViewPaneDisplayMode.LeftMinimal) nav.IsPaneOpen = false;
        else if (mode == NavigationViewPaneDisplayMode.Left && !toggles) nav.IsPaneOpen = true;
        else if (mode == NavigationViewPaneDisplayMode.Left && !couldFold) nav.IsPaneOpen = !_foldedPanes.GetValueOrDefault(nav);
    }

    private readonly Dictionary<NavigationView, bool> _foldedPanes = new();

    /// <summary>Whether the sidebar has <c>.toolbar(removing: .sidebarToggle)</c>.</summary>
    private bool RemovesSidebarToggle(NavigationView nav)
    {
        var next = _splitSidebars.TryGetValue(nav, out var sidebar) ? sidebar : (ulong?)null;
        while (next is ulong handle && _store.Nodes.TryGetValue(handle, out var node))
        {
            if (node.RemovesSidebarToggle) return true;
            next = node.Kind == "list" ? null : node.SafeChildren.Cast<ulong?>().FirstOrDefault();
        }
        return false;
    }

    /// <summary>
    /// Places a NavigationSplitView's columns from the roles Swift sends ("sidebar+content+detail",
    /// "content+detail", ...): the sidebar in the pane, and a content column beside the detail
    /// (at its <c>.navigationSplitViewColumnWidth</c>, divided from it by a rule). A hidden
    /// sidebar closes the pane; a content column of width 0 takes no space.
    /// </summary>
    private void SetSplitColumns(NavigationView nav, TepWinUIWidgetNode node, string splitColumns, IReadOnlyList<ulong> childHandles)
    {
        var roles = splitColumns.Split('+');
        UIElement? Column(string role)
        {
            var index = Array.IndexOf(roles, role);
            return index >= 0 && index < childHandles.Count && _elements.TryGetValue(childHandles[index], out var el) ? el : null;
        }
        var sidebar = Column("sidebar");
        var content = Column("content");
        var detail = Column("detail");

        var sidebarIndex = Array.IndexOf(roles, "sidebar");
        ulong? sidebarHandle = sidebarIndex >= 0 && sidebarIndex < childHandles.Count ? childHandles[sidebarIndex] : null;
        if (sidebarHandle is ulong listHandle) _splitSidebars[nav] = listHandle;
        else _splitSidebars.Remove(nav);
        if (!ApplyNativeSidebar(nav) && !ReferenceEquals(nav.PaneCustomContent, sidebar))
        {
            if (sidebar is not null) DetachFromParent(sidebar);
            nav.PaneCustomContent = sidebar;
        }
        _splitDetailOnly[nav] = sidebar is null;
        ApplySplitPaneMode(nav);

        if (content is null)
        {
            if (!ReferenceEquals(nav.Content, detail))
            {
                if (detail is not null) DetachFromParent(detail);
                nav.Content = detail;
            }
            return;
        }

        if (!_splitContentHosts.TryGetValue(nav, out var host))
        {
            host = new Grid();
            host.ColumnDefinitions.Add(new ColumnDefinition());
            host.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            host.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            // Room above both columns: a toolbar or search field would touch the pane's edge.
            host.RowDefinitions.Add(new RowDefinition { Height = new GridLength(8) });
            host.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
            host.RowDefinitions.Add(new RowDefinition { Height = new GridLength(1, GridUnitType.Star) });
            var rule = new Border { Width = 1, Background = DividerBrush() };
            Grid.SetColumn(rule, 1);
            Grid.SetRowSpan(rule, 3);
            host.Children.Add(rule);
            var title = new TextBlock
            {
                Style = (Style)Application.Current.Resources["SubtitleTextBlockStyle"],
                Margin = new Thickness(16, 0, 16, 4),
                TextTrimming = TextTrimming.CharacterEllipsis,
                TextWrapping = TextWrapping.NoWrap,
                Visibility = Visibility.Collapsed,
            };
            Grid.SetColumn(title, 2);
            Grid.SetRow(title, 1);
            host.Children.Add(title);
            _splitDetailTitles[nav] = title;
            _splitContentHosts[nav] = host;
        }
        var width = node.ContentColumnWidth ?? DefaultContentColumnWidth;
        host.ColumnDefinitions[0].Width = new GridLength(Math.Max(0, width));
        host.Children[0].Visibility = width > 0 ? Visibility.Visible : Visibility.Collapsed;

        for (var i = host.Children.Count - 1; i >= 2; i--) host.Children.RemoveAt(i); // keep the rule and title
        foreach (var (element, column) in new[] { (content, 0), (detail, 2) })
        {
            if (element is null) continue;
            DetachFromParent(element);
            Grid.SetColumn((FrameworkElement)element, column);
            Grid.SetRow((FrameworkElement)element, column == 0 ? 1 : 2);
            Grid.SetRowSpan((FrameworkElement)element, column == 0 ? 2 : 1);
            host.Children.Add(element);
        }
        if (!ReferenceEquals(nav.Content, host)) nav.Content = host;
    }


    private readonly Dictionary<ulong, NavigationHeader> _navigationHeaders = new();

    /// <summary>The title row of a NavigationStack: back button (when it can pop) and title.</summary>
    private Grid NavigationHeaderFor(ulong stackHandle)
    {
        if (_navigationHeaders.TryGetValue(stackHandle, out var existing))
        {
            (existing.Row.Parent as Panel)?.Children.Remove(existing.Row);
            return existing.Row;
        }
        var back = new Button
        {
            Content = new FontIcon { FontFamily = SegoeIcons, Glyph = "\uE72B" },
            VerticalAlignment = VerticalAlignment.Center,
        };
        Microsoft.UI.Xaml.Automation.AutomationProperties.SetName(back, "Back");
        back.Click += (_, _) => _events.SendClick(stackHandle);
        var title = new TextBlock
        {
            Style = (Style)Application.Current.Resources["SubtitleTextBlockStyle"],
            VerticalAlignment = VerticalAlignment.Center,
            TextTrimming = TextTrimming.CharacterEllipsis,
            TextWrapping = TextWrapping.NoWrap,
        };
        back.Margin = new Thickness(0, 0, 8, 0); // collapses with the button, unlike ColumnSpacing
        var row = new Grid { Margin = new Thickness(16, 0, 16, 8) };
        row.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        row.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        Grid.SetColumn(title, 1);
        row.Children.Add(back);
        row.Children.Add(title);
        _navigationHeaders[stackHandle] = new NavigationHeader(row, back, title);
        return row;
    }

    /// <summary>
    /// .navigationTitle is set on a view inside a NavigationStack / NavigationSplitView column,
    /// not on the container: each container shows the first title in the subtree it displays
    /// (a nested stack shows its own). Runs once per batch.
    /// </summary>
    /// <summary>
    /// Shows a three-column split's detail title: on the detail toolbar's row when that toolbar
    /// has items but nothing leading (the title then leads, its actions trail), else on its own row.
    /// </summary>
    private void PlaceSplitDetailTitle(NavigationView nav, Grid host, TextBlock rowTitle, string? title)
    {
        var (barTitle, shownIn) = _splitBarTitles.GetValueOrDefault(nav);
        if (barTitle is null)
        {
            barTitle = new TextBlock
            {
                Style = (Style)Application.Current.Resources["SubtitleTextBlockStyle"],
                Margin = new Thickness(0, 0, 12, 0), // the bar's own 16 puts it level with a title row
                TextTrimming = TextTrimming.CharacterEllipsis,
                TextWrapping = TextWrapping.NoWrap,
                VerticalAlignment = VerticalAlignment.Center,
            };
        }
        var detail = host.Children.OfType<FrameworkElement>()
            .FirstOrDefault(c => !ReferenceEquals(c, rowTitle) && Grid.GetColumn(c) == 2);
        Grid? shared = null;
        if (title is not null && detail is Grid toolbar && _toolbarHosts.TryGetValue(toolbar, out _) &&
            toolbar.Children[0] is Grid { Visibility: Visibility.Visible } bar && bar.Children[0] is StackPanel slot &&
            slot.Children.All(c => ReferenceEquals(c, barTitle)))
        {
            shared = bar;
        }
        if (!ReferenceEquals(shownIn, shared)) RemoveBarTitle(shownIn, barTitle);
        _splitBarTitles[nav] = (barTitle, shared);
        if (shared is not null)
        {
            barTitle.Text = title;
            ToolTipService.SetToolTip(barTitle, title); // it may be trimmed
            var leading = (StackPanel)shared.Children[0];
            if (!leading.Children.Contains(barTitle)) leading.Children.Add(barTitle);
            SetBarTitled(shared, true);
        }
        rowTitle.Text = title ?? string.Empty;
        rowTitle.Visibility = title is null || shared is not null ? Visibility.Collapsed : Visibility.Visible;
    }

    private static void RemoveBarTitle(Grid? bar, TextBlock title)
    {
        if (bar is not null && ((StackPanel)bar.Children[0]).Children.Remove(title)) SetBarTitled(bar, false);
    }

    private void SyncNavigationTitles()
    {
        foreach (var stale in _navigationHeaders.Keys.Where(h => !_store.Nodes.ContainsKey(h)).ToList())
        {
            _navigationHeaders.Remove(stale);
        }

        var liveSplits = new HashSet<NavigationView>();
        foreach (var node in _store.Nodes.Values)
        {
            if (node.Kind == "navigationSplitView" && TryGetContentElement(node.Handle, out var splitElement) && splitElement is NavigationView liveSplit)
                liveSplits.Add(liveSplit);
            switch (node.Kind)
            {
                case "navigationStack" when _navigationHeaders.TryGetValue(node.Handle, out var header):
                {
                    var title = node.SafeChildren.Select(c => FindNavigationTitle(c, 0)).FirstOrDefault(t => t is not null);
                    header.Title.Text = title ?? string.Empty;
                    header.Back.Visibility = node.CanGoBack ? Visibility.Visible : Visibility.Collapsed;
                    header.Row.Visibility = title is not null || node.CanGoBack ? Visibility.Visible : Visibility.Collapsed;
                    break;
                }
                case "navigationSplitView" when TryGetContentElement(node.Handle, out var el) && el is NavigationView nav:
                {
                    // Depth 1: a column that is itself a NavigationStack draws its own title row.
                    var children = node.SafeChildren;
                    // Columns by role when the split names them: the header belongs to the detail
                    // (a content column beside it is narrower than the header, which spans both).
                    var roles = node.SplitColumns?.Split('+');
                    ulong? ColumnHandle(string role, int fallback)
                    {
                        var index = roles is null ? fallback : Array.IndexOf(roles, role);
                        return index >= 0 && index < children.Count ? children[index] : null;
                    }
                    var sidebarHandle = ColumnHandle("sidebar", 0);
                    var detailHandle = ColumnHandle("detail", 1);
                    var sidebarTitle = sidebarHandle is ulong sidebarColumn ? FindNavigationTitle(sidebarColumn, 1) : null;
                    nav.PaneHeader = sidebarTitle is null ? null : new TextBlock
                    {
                        Text = sidebarTitle,
                        Style = (Style)Application.Current.Resources["SubtitleTextBlockStyle"],
                        Margin = new Thickness(12, 8, 12, 8),
                    };
                    var detailTitle = detailHandle is ulong detailColumn && detailHandle != sidebarHandle ? FindNavigationTitle(detailColumn, 1) : null;
                    if (ReferenceEquals(nav.Content, _splitContentHosts.GetValueOrDefault(nav)) &&
                        _splitDetailTitles.TryGetValue(nav, out var detailTitleRow))
                    {
                        // Three columns: the title heads the detail, not the content column too.
                        PlaceSplitDetailTitle(nav, _splitContentHosts[nav], detailTitleRow, detailTitle);
                        detailTitle = null;
                    }
                    else if (_splitBarTitles.Remove(nav, out var shown))
                    {
                        RemoveBarTitle(shown.Bar, shown.Title); // not three columns now: the title is the header
                    }
                    nav.Header = detailTitle;
                    nav.AlwaysShowHeader = detailTitle is not null;
                    break;
                }
            }
        }

        // A split view that is gone takes its title out of the toolbar row it shared, which can
        // outlive it (a toolbar around the whole split, kept when a sidebar choice swaps it).
        foreach (var gone in _splitBarTitles.Keys.Where(n => !liveSplits.Contains(n)).ToList())
        {
            RemoveBarTitle(_splitBarTitles[gone].Bar, _splitBarTitles[gone].Title);
            _splitBarTitles.Remove(gone);
        }
    }

    private string? FindNavigationTitle(ulong handle, int depth)
    {
        if (depth > 32 || !_store.Nodes.TryGetValue(handle, out var node)) return null;
        // A view kept alive but invisible (a ZStack of screens at opacity 0) shows no title.
        if (node.Opacity <= 0) return null;
        if (!string.IsNullOrEmpty(node.NavigationTitle)) return node.NavigationTitle;
        // A nested stack or split view shows its own title; presentations show theirs in the dialog.
        if (depth > 0 && node.Kind is "navigationStack" or "navigationSplitView" or "tabView") return null;
        foreach (var child in node.SafeChildren)
        {
            if (FindNavigationTitle(child, depth + 1) is { } title) return title;
        }
        return null;
    }
}
