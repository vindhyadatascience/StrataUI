using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Media;
using TepWinUI.Core;

namespace TepWinUI.Host;

public sealed partial class TepWinUIRenderer
{
    // A tappable row's chrome: the Fluent selection indicator (a short accent pill at the leading
    // edge, as ListViewItem draws it) beside the row's own content.
    private readonly System.Runtime.CompilerServices.ConditionalWeakTable<Button, Grid> _rowChromes = new();

    private Grid RowChrome(Button button)
    {
        if (_rowChromes.TryGetValue(button, out var chrome)) return chrome;
        chrome = new Grid();
        chrome.Children.Add(SelectionIndicator());
        var content = button.Content;
        button.Content = chrome;
        _rowChromes.Add(button, chrome);
        if (content is UIElement view) SetRowChromeContent(chrome, view);
        else if (content is string title) SetButtonTitle(button, title);
        return chrome;
    }

    internal static Border SelectionIndicator() => new()
    {
        Width = 3,
        Height = 16,
        CornerRadius = new CornerRadius(1.5),
        Background = ThemeBrush("AccentFillColorDefaultBrush"),
        HorizontalAlignment = HorizontalAlignment.Left,
        VerticalAlignment = VerticalAlignment.Center,
        Margin = new Thickness(-9, 0, 0, 0), // in the row's leading padding
        Visibility = Visibility.Collapsed,
        IsHitTestVisible = false,
    };

    // The rows of selectable lists that are not buttons: what the list has as its child for them.
    private readonly Dictionary<ulong, TepListRow> _listRows = new();

    /// <summary>A button or link in a selectable list does by itself what a click on it does.</summary>
    private bool WantsListRow(TepWinUIWidgetNode node)
    {
        if (node.ListRowIndex is null) return false;
        var view = node;
        while (view.Kind != "section" && (ListRowWrapperKinds.Contains(view.Kind) || IsPresentationKind(view.Kind)) && view.SafeChildren.Count > 0 &&
            _store.Nodes.TryGetValue(view.SafeChildren[0], out var inner)) view = inner;
        return view.Kind is not ("button" or "navigationLink" or "section"); // the rows in a section are rows, not it
    }

    // Where a selection with Shift starts, by list.
    private readonly Dictionary<ulong, int> _rowAnchors = new();

    /// <summary>
    /// As Windows' own lists do: a click selects one row, with Ctrl it adds a row or takes it out,
    /// and with Shift it selects all rows from the last one clicked.
    /// </summary>
    private void ChooseListRow(ulong row, ulong list, bool toggles, bool extends)
    {
        if (!_store.Nodes.TryGetValue(row, out var node) || node.ListRowIndex is not { } index) return;
        if (!_store.Nodes.TryGetValue(list, out var listNode) || !listNode.SelectsSeveral)
        {
            _events.SendSelectionChanged(list, index);
            return;
        }
        if (toggles && !extends)
        {
            _rowAnchors[list] = index;
            _events.SendSelectionChanged(list, index);
            return;
        }
        List<int> chosen = [index];
        if (extends && _rowAnchors.TryGetValue(list, out var anchor))
        {
            chosen = ListRowRange.Between(
                list, anchor, index,
                view => _store.Nodes.TryGetValue(view, out var n) ? n.SafeChildren : [],
                view => _listRows.TryGetValue(view, out var r) && r.List == list && r.IsEnabled &&
                    _store.Nodes.TryGetValue(view, out var n) ? n.ListRowIndex : null);
        }
        else
        {
            _rowAnchors[list] = index;
        }
        _events.SendSelectionChanges(list, [-1, .. chosen]); // each is added or taken out, so none may be selected before
    }

    private UIElement AsListRow(ulong handle, UIElement element)
    {
        var wants = _store.Nodes.TryGetValue(handle, out var node) && WantsListRow(node);
        if (!_listRows.TryGetValue(handle, out var row))
        {
            if (!wants) return element;
            _listRows[handle] = row = new TepListRow();
        }
        if (!wants)
        {
            row.View = null;
            _listRows.Remove(handle);
            return element;
        }
        if (!ReferenceEquals(row.View, element)) DetachFromParent(element);
        row.View = element;
        return row;
    }

    /// <summary>A button's plain title; in a row's button it goes beside the selection indicator.</summary>
    /// <summary>The label of Button("Title", systemImage: "name"): the symbol, the title or both.</summary>
    private sealed class SymbolLabel : StackPanel
    {
        public readonly FontIcon Icon = new() { FontSize = 16 };
        public readonly TextBlock Title = new() { VerticalAlignment = VerticalAlignment.Center };

        public SymbolLabel()
        {
            Orientation = Orientation.Horizontal;
            Children.Add(Icon);
            Children.Add(Title);
        }
    }

    private void ShowButtonLabel(Button button, TepWinUIWidgetNode node)
    {
        if (string.IsNullOrEmpty(node.FluentIcon) && string.IsNullOrEmpty(node.FluentGlyph))
        {
            if (node.Title is not null) SetButtonTitle(button, node.Title);
            return;
        }
        var chrome = _rowChromes.TryGetValue(button, out var row) ? row : null;
        var shown = (chrome is null ? button.Content : chrome.Children.ElementAtOrDefault(1)) as SymbolLabel;
        var label = shown ?? new SymbolLabel();
        SetSymbol(label.Icon, node.FluentIcon, node.FluentGlyph);
        SetOptional(label.Icon, FontIcon.FontSizeProperty, node.FontSize);
        label.Title.Text = node.Title ?? string.Empty;
        label.Title.Visibility = string.IsNullOrEmpty(node.Title) ? Visibility.Collapsed : Visibility.Visible;
        label.Spacing = string.IsNullOrEmpty(node.Title) ? 0 : 8;
        if (shown is null && chrome is not null) SetRowChromeContent(chrome, label);
        else if (shown is null) button.Content = label;
        // A button is named by its string content only.
        if (string.IsNullOrEmpty(node.AutomationName)) SetOptional(button, Microsoft.UI.Xaml.Automation.AutomationProperties.NameProperty, node.Title);
    }

    private void SetButtonTitle(Button button, string title)
    {
        if (!_rowChromes.TryGetValue(button, out var chrome))
        {
            button.Content = title;
            return;
        }
        var label = chrome.Children.Count > 1 ? chrome.Children[1] as TextBlock : null;
        var previous = label?.Text ?? string.Empty;
        if (label is not null) label.Text = title;
        else SetRowChromeContent(chrome, new TextBlock { Text = title });
        // A button is named by its string content, which it no longer has; a name the app set stays.
        var name = Microsoft.UI.Xaml.Automation.AutomationProperties.GetName(button);
        if (name.Length == 0 || name == previous) Microsoft.UI.Xaml.Automation.AutomationProperties.SetName(button, title);
    }

    private static void SetRowChromeContent(Grid chrome, UIElement content)
    {
        if (chrome.Children.Count > 1 && ReferenceEquals(chrome.Children[1], content)) return;
        while (chrome.Children.Count > 1) chrome.Children.RemoveAt(1);
        DetachFromParent(content);
        chrome.Children.Add(content);
    }

    // A List scrolls its rows itself, as in SwiftUI. Inside a ScrollView it is as tall as its rows.
    private static ScrollViewer CreateList() => new() { Content = new StackPanel { Orientation = Orientation.Vertical } };

    private static StackPanel ListRowsOf(ScrollViewer list) => (StackPanel)list.Content;

    // ---- Sections ------------------------------------------------------------------------

    /// <summary>
    /// A Section: a header row, then its rows. The header row holds a disclosure chevron when the
    /// section can collapse, then its header view or title, inset to line up with the rows'
    /// content; clicking the chevron (or the header) flips the section's isExpanded binding.
    /// </summary>
    private StackPanel CreateSection(ulong handle)
    {
        var section = new StackPanel { Orientation = Orientation.Vertical };
        var header = new Grid { Padding = new Thickness(16, 12, 16, 4), Visibility = Visibility.Collapsed };
        header.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        header.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        var chevron = new Button
        {
            Padding = new Thickness(4),
            Margin = new Thickness(-4, 0, 4, 0), // its glyph, not its frame, is level with the rows
            BorderThickness = new Thickness(0),
            Background = new SolidColorBrush(Microsoft.UI.Colors.Transparent),
            VerticalAlignment = VerticalAlignment.Center,
            Visibility = Visibility.Collapsed,
            Content = new FontIcon { FontFamily = SegoeIcons, FontSize = 10, Glyph = "\uE70D" },
        };
        chevron.Click += (_, _) =>
        {
            if (!_isApplyingProperties && _store.Nodes.TryGetValue(handle, out var node))
                _events.SendBoolChanged(handle, !node.IsExpanded);
        };
        header.Children.Add(chevron);
        var title = new TextBlock
        {
            Style = (Style)Application.Current.Resources["BodyStrongTextBlockStyle"],
            VerticalAlignment = VerticalAlignment.Center,
            Visibility = Visibility.Collapsed,
        };
        Grid.SetColumn(title, 1);
        header.Children.Add(title);
        section.Children.Add(header);
        return section;
    }

    private void SyncSectionHeader(StackPanel section, TepWinUIWidgetNode node)
    {
        if (section.Children.Count == 0 || section.Children[0] is not Grid header) return;
        var chevron = (Button)header.Children[0];
        var title = (TextBlock)header.Children[1];
        chevron.Visibility = node.IsCollapsible ? Visibility.Visible : Visibility.Collapsed;
        if (chevron.Content is FontIcon icon) icon.Glyph = node.IsExpanded ? "\uE70D" : "\uE76C"; // ChevronDown / ChevronRight
        var expandName = node.IsExpanded ? "Collapse" : "Expand";
        Microsoft.UI.Xaml.Automation.AutomationProperties.SetName(chevron, $"{expandName} {node.Title}".Trim());
        title.Text = node.Title ?? string.Empty;
        title.Visibility = !node.SectionHasHeaderView && !string.IsNullOrEmpty(node.Title) ? Visibility.Visible : Visibility.Collapsed;
        UpdateSectionHeaderVisibility(header, node);
        // A header given as plain text looks like one given as a title, unless it has its own font.
        if (node.SectionHasHeaderView && node.SafeChildren.Count > 0 &&
            _store.Nodes.TryGetValue(node.SafeChildren[0], out var headerNode) &&
            headerNode is { Kind: "text", FontSize: null, FluentFontWeight: null } &&
            TryGetContentElement(headerNode.Handle, out var headerText))
        {
            if (headerText is TextBlock text) text.FontWeight = title.FontWeight;
            else if (headerText is RichTextBlock pictured) pictured.FontWeight = title.FontWeight;
        }
    }

    private static void UpdateSectionHeaderVisibility(Grid header, TepWinUIWidgetNode node) =>
        header.Visibility = node.IsCollapsible || node.SectionHasHeaderView || !string.IsNullOrEmpty(node.Title)
            ? Visibility.Visible
            : Visibility.Collapsed;

    private void SetSectionChildren(StackPanel section, TepWinUIWidgetNode node, IReadOnlyList<UIElement> childElements)
    {
        if (section.Children.Count == 0 || section.Children[0] is not Grid header) return;
        var rows = childElements;
        while (header.Children.Count > 2) header.Children.RemoveAt(2);
        if (node.SectionHasHeaderView && childElements.Count > 0)
        {
            var headerView = childElements[0];
            DetachFromParent(headerView);
            Grid.SetColumn((FrameworkElement)headerView, 1);
            header.Children.Add(headerView);
            rows = childElements.Skip(1).ToList();
        }
        // The header row stays first; rows that stay keep their focus and scroll position.
        SyncPanelChildren(section, rows.Prepend(header).ToList());
        SyncSectionHeader(section, node);
    }

    // Level with the content of a tappable row: its margin and padding below.
    private static readonly TepWinUIInsets DefaultRowInsets = new(16, 4, 16, 4);
    private static readonly TepWinUIInsets SwitchRowInsets = new(16, 0, 16, 0);

    private sealed record RowInset(Thickness Own, Thickness Applied);
    private readonly System.Runtime.CompilerServices.ConditionalWeakTable<FrameworkElement, RowInset> _rowInsets = new();

    /// <summary>Insets a row that is not a button from the list's edges, on top of its own .padding (its Margin).</summary>
    private void InsetRow(FrameworkElement row, TepWinUIInsets? rowInsets)
    {
        var insets = rowInsets ?? DefaultRowInsets;
        // An update sets the row's own margin again, or leaves what was applied here before.
        var own = _rowInsets.TryGetValue(row, out var last) && row.Margin == last.Applied ? last.Own : row.Margin;
        var applied = new Thickness(own.Left + insets.Left, own.Top + insets.Top, own.Right + insets.Right, own.Bottom + insets.Bottom);
        row.Margin = applied;
        _rowInsets.AddOrUpdate(row, new RowInset(own, applied));
    }

    // Wrappers a List row can sit in (ForEach flattens into its parent).
    private static readonly HashSet<string> ListRowWrapperKinds = new() { "group", "section", "contextMenu", "swipeActions" };

    /// <summary>
    /// SwiftUI List rows span the list's width with leading content; a tappable row
    /// (Button / NavigationLink) is not drawn as a bordered push button, and the selected
    /// row is highlighted. Runs once per batch, after children have landed, for the lists in which
    /// anything changed.
    /// </summary>
    private void SyncListRows()
    {
        foreach (var node in _store.Nodes.Values)
        {
            if (node.Kind is not ("list" or "form") || !_changed.Within(node.Handle, _store.Nodes)) continue;
            RowPasses = (RowPasses.Lists + 1, RowPasses.Sidebars);
            if (node.Kind == "form") StyleFormRows(node, depth: 0);
            if (node.Kind != "list") continue;
            if (TryGetContentElement(node.Handle, out var list) && list is ScrollViewer scroller)
            {
                ApplyListStyle(node, ListRowsOf(scroller));
                HoldScroll(scroller, null, node.ScrollAnchorY, null, node.ScrollSizeAnchorY);
            }
            StyleListRows(node, node.Handle, depth: 0);
        }
    }

    /// <summary>
    /// Goes through all lists and sidebars as if everything had changed, and says what that moved or
    /// colored anew: a row that an update should have reached. For tests.
    /// </summary>
    internal List<string> RowsLeftBehind()
    {
        string Look(UIElement element) => element is not FrameworkElement e ? "" :
            $"{e.HorizontalAlignment} {e.VerticalAlignment} {e.Margin} " + e switch
            {
                Button b => $"{b.Padding} {b.HorizontalContentAlignment} {(b.Background as SolidColorBrush)?.Color}",
                TepListRow r => $"{r.Padding} {r.IsEnabled} {(r.Background as SolidColorBrush)?.Color}",
                NavigationView v => $"{(v.SelectedItem as NavigationViewItem)?.Content} " +
                    string.Join(",", v.MenuItems.Concat(v.FooterMenuItems).OfType<NavigationViewItem>().Select(i => $"{i.Content} {i.IsEnabled} {i.InfoBadge?.Value}")),
                _ => "",
            };
        Dictionary<ulong, string> Looks() => _elements.ToDictionary(e => e.Key,
            e => $"{Look(e.Value)} | {Look(ContentElementOf(e.Key, e.Value))} | {(_listRows.TryGetValue(e.Key, out var row) ? Look(row) : "")}");
        var before = Looks();
        foreach (var node in _store.Nodes.Values) _changed.Add(node.Handle);
        OnBatchApplied();
        return Looks().Where(e => before.TryGetValue(e.Key, out var was) && was != e.Value)
            .Select(e => $"{_store.Nodes.GetValueOrDefault(e.Key)?.Kind} {e.Key}: {before[e.Key]} -> {e.Value}").ToList();
    }

    /// <summary>
    /// A Form's rows are inset from its edges, level with the section headers, and take its
    /// width; its buttons stay buttons, at the leading edge.
    /// </summary>
    private void StyleFormRows(TepWinUIWidgetNode container, int depth)
    {
        if (depth > 8) return;
        IEnumerable<ulong> rows = IsPresentationKind(container.Kind) ? container.SafeChildren.Take(1) : container.SafeChildren;
        if (container is { Kind: "section", SectionHasHeaderView: true }) rows = rows.Skip(1); // its header row insets it
        foreach (var childHandle in rows)
        {
            if (!_store.Nodes.TryGetValue(childHandle, out var child) ||
                !_elements.TryGetValue(childHandle, out var element)) continue;
            if (ListRowWrapperKinds.Contains(child.Kind) || IsPresentationKind(child.Kind))
            {
                StyleFormRows(child, depth + 1);
                continue;
            }
            if (element is not FrameworkElement row) continue;
            var hugs = child.Kind is "button" or "navigationLink" or "menu" && !child.FillMaxWidth;
            row.HorizontalAlignment = hugs ? HorizontalAlignment.Left : HorizontalAlignment.Stretch;
            InsetRow(row, child.ListRowInsets);
        }
    }

    private void StyleListRows(TepWinUIWidgetNode container, ulong list, int depth)
    {
        if (depth > 8) return;
        // What a row is made of, or whether it can be selected, may be known only after it came.
        if (container.SafeChildren.Any(h => _store.Nodes.TryGetValue(h, out var n) && WantsListRow(n) != _listRows.ContainsKey(h)))
        {
            OnChildrenChanged(container.Handle, []);
            OnChildrenChanged(container.Handle, container.SafeChildren);
        }
        // A sheet or alert attached to a row wraps it: the row is its first child, the rest is what it presents.
        IEnumerable<ulong> rows = IsPresentationKind(container.Kind) ? container.SafeChildren.Take(1) : container.SafeChildren;
        if (container is { Kind: "section", SectionHasHeaderView: true }) rows = rows.Skip(1); // its header row insets it
        foreach (var childHandle in rows)
        {
            if (!_store.Nodes.TryGetValue(childHandle, out var child) ||
                !_elements.TryGetValue(childHandle, out var element)) continue;
            var isSelectable = _listRows.TryGetValue(childHandle, out var selectable);
            if (child.ListRowIndex is not null && element is FrameworkElement dragged) SyncDragAndDrop(child, selectable ?? dragged);
            if (isSelectable)
            {
                selectable!.List = list;
                selectable.Chosen = (toggles, extends) => ChooseListRow(childHandle, list, toggles, extends);
                selectable.Show(child.ListRowIsSelected, !child.IsDisabled);
                var insets = child.ListRowInsets ?? DefaultRowInsets;
                var margin = selectable.Margin;
                selectable.Padding = new Thickness(Math.Max(0, insets.Left - margin.Left), Math.Max(0, insets.Top - margin.Top),
                    Math.Max(0, insets.Right - margin.Right), Math.Max(0, insets.Bottom - margin.Bottom));
                if (element is FrameworkElement view) view.HorizontalAlignment = HorizontalAlignment.Stretch;
                if (ContentElementOf(childHandle, element) is FrameworkElement content && !ReferenceEquals(content, element) && !child.FillMaxWidth)
                    content.HorizontalAlignment = HorizontalAlignment.Left;
                continue;
            }
            if (ListRowWrapperKinds.Contains(child.Kind) || IsPresentationKind(child.Kind))
            {
                StyleListRows(child, list, depth + 1);
                continue;
            }
            if (element is not FrameworkElement row) continue;
            // .buttonStyle(.bordered) or .borderedProminent asks for a push button: it stays one, at the leading edge.
            if (child.Kind is "button" or "navigationLink" && child.FluentButtonStyle is "DefaultButtonStyle" or "AccentButtonStyle")
            {
                row.HorizontalAlignment = child.FillMaxWidth ? HorizontalAlignment.Stretch : HorizontalAlignment.Left;
                InsetRow(row, child.ListRowInsets);
                continue;
            }
            row.HorizontalAlignment = HorizontalAlignment.Stretch;
            // A wrapped row (background, badge) keeps its content leading, as rows do.
            if (ContentElementOf(childHandle, row) is FrameworkElement inner && !ReferenceEquals(inner, row) && !child.FillMaxWidth)
                inner.HorizontalAlignment = HorizontalAlignment.Left;
            // A switch is 40 high with the room its template keeps around it, which is inset enough.
            if (row is not Button) InsetRow(row, child.ListRowInsets ?? (child is { Kind: "toggle", ToggleStyle: not ("checkbox" or "button") } ? SwitchRowInsets : null));
            if (row is Button button && child.Kind is "navigationLink" or "button")
            {
                button.HorizontalContentAlignment = HorizontalAlignment.Left;
                button.Padding = new Thickness(12, 8, 12, 8);
                button.Margin = new Thickness(4, 1, 4, 1); // Fluent list items inset their fill from the edges
                button.BorderThickness = new Thickness(0);
                button.CornerRadius = new CornerRadius(4);
                button.Background = child.IsSelected
                    ? ThemeBrush("SubtleFillColorSecondaryBrush")
                    : new SolidColorBrush(Microsoft.UI.Colors.Transparent);
                button.HorizontalContentAlignment = HorizontalAlignment.Stretch;
                var chrome = RowChrome(button);
                chrome.Children[0].Visibility = child.IsSelected ? Visibility.Visible : Visibility.Collapsed;
                if (chrome.Children.Count > 1 && chrome.Children[1] is FrameworkElement rowContent && !child.FillMaxWidth)
                    rowContent.HorizontalAlignment = HorizontalAlignment.Left;
                Microsoft.UI.Xaml.Automation.AutomationProperties.SetItemStatus(button, child.IsSelected ? "selected" : "");
            }
        }
    }
}
