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
        chrome.Children.Add(new Border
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
        });
        var content = button.Content;
        button.Content = chrome;
        _rowChromes.Add(button, chrome);
        if (content is UIElement view) SetRowChromeContent(chrome, view);
        else if (content is string title) SetButtonTitle(button, title);
        return chrome;
    }

    /// <summary>A button's plain title; in a row's button it goes beside the selection indicator.</summary>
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
            TryGetContentElement(headerNode.Handle, out var headerText) && headerText is TextBlock text)
        {
            text.FontWeight = title.FontWeight;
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
    /// row is highlighted. Runs once per batch, after children have landed.
    /// </summary>
    private void SyncListRows()
    {
        foreach (var node in _store.Nodes.Values)
        {
            if (node.Kind == "form") StyleFormRows(node, depth: 0);
            if (node.Kind != "list") continue;
            if (TryGetContentElement(node.Handle, out var list) && list is ScrollViewer scroller)
            {
                ApplyListStyle(node, ListRowsOf(scroller));
                HoldScroll(scroller, null, node.ScrollAnchorY);
            }
            StyleListRows(node, depth: 0);
        }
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

    private void StyleListRows(TepWinUIWidgetNode container, int depth)
    {
        if (depth > 8) return;
        // A sheet or alert attached to a row wraps it: the row is its first child, the rest is what it presents.
        IEnumerable<ulong> rows = IsPresentationKind(container.Kind) ? container.SafeChildren.Take(1) : container.SafeChildren;
        if (container is { Kind: "section", SectionHasHeaderView: true }) rows = rows.Skip(1); // its header row insets it
        foreach (var childHandle in rows)
        {
            if (!_store.Nodes.TryGetValue(childHandle, out var child) ||
                !_elements.TryGetValue(childHandle, out var element)) continue;
            if (ListRowWrapperKinds.Contains(child.Kind) || IsPresentationKind(child.Kind))
            {
                StyleListRows(child, depth + 1);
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
