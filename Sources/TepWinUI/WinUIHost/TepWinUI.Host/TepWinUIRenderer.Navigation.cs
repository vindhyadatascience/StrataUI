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
    private readonly Dictionary<NavigationView, TextBlock> _splitBarTitles = new();
    private readonly System.Runtime.CompilerServices.ConditionalWeakTable<Grid, object?> _toolbarHosts = new();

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

        if (!ReferenceEquals(nav.PaneCustomContent, sidebar))
        {
            if (sidebar is not null) DetachFromParent(sidebar);
            nav.PaneCustomContent = sidebar;
        }
        nav.PaneDisplayMode = sidebar is null ? NavigationViewPaneDisplayMode.LeftMinimal : NavigationViewPaneDisplayMode.Left;
        nav.IsPaneOpen = sidebar is not null;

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
            host.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
            host.RowDefinitions.Add(new RowDefinition { Height = new GridLength(1, GridUnitType.Star) });
            var rule = new Border { Width = 1, Background = DividerBrush() };
            Grid.SetColumn(rule, 1);
            Grid.SetRowSpan(rule, 2);
            host.Children.Add(rule);
            var title = new TextBlock
            {
                Style = (Style)Application.Current.Resources["SubtitleTextBlockStyle"],
                Margin = new Thickness(16, 8, 16, 4),
                TextTrimming = TextTrimming.CharacterEllipsis,
                Visibility = Visibility.Collapsed,
            };
            Grid.SetColumn(title, 2);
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
            Grid.SetRow((FrameworkElement)element, column == 0 ? 0 : 1);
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
        };
        back.Margin = new Thickness(0, 0, 8, 0); // collapses with the button, unlike ColumnSpacing
        var row = new Grid { Margin = new Thickness(0, 0, 0, 8) };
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
        if (!_splitBarTitles.TryGetValue(nav, out var barTitle))
        {
            barTitle = new TextBlock
            {
                Style = (Style)Application.Current.Resources["SubtitleTextBlockStyle"],
                Margin = new Thickness(16, 0, 12, 0),
                TextTrimming = TextTrimming.CharacterEllipsis,
                VerticalAlignment = VerticalAlignment.Center,
            };
            _splitBarTitles[nav] = barTitle;
        }
        var detail = host.Children.OfType<FrameworkElement>()
            .FirstOrDefault(c => !ReferenceEquals(c, rowTitle) && Grid.GetColumn(c) == 2);
        StackPanel? leading = null;
        if (detail is Grid toolbar && _toolbarHosts.TryGetValue(toolbar, out _) &&
            toolbar.Children[0] is Grid { Visibility: Visibility.Visible } bar && bar.Children[0] is StackPanel slot &&
            slot.Children.All(c => ReferenceEquals(c, barTitle)))
        {
            leading = slot;
        }
        var shareBar = title is not null && leading is not null;
        if (barTitle.Parent is Panel owner && (!shareBar || !ReferenceEquals(owner, leading))) owner.Children.Remove(barTitle);
        if (shareBar)
        {
            barTitle.Text = title;
            if (barTitle.Parent is null) leading!.Children.Add(barTitle);
        }
        rowTitle.Text = title ?? string.Empty;
        rowTitle.Visibility = title is null || shareBar ? Visibility.Collapsed : Visibility.Visible;
    }

    private void SyncNavigationTitles()
    {
        foreach (var stale in _navigationHeaders.Keys.Where(h => !_store.Nodes.ContainsKey(h)).ToList())
        {
            _navigationHeaders.Remove(stale);
        }

        foreach (var node in _store.Nodes.Values)
        {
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
                    nav.Header = detailTitle;
                    nav.AlwaysShowHeader = detailTitle is not null;
                    break;
                }
            }
        }
    }

    private string? FindNavigationTitle(ulong handle, int depth)
    {
        if (depth > 32 || !_store.Nodes.TryGetValue(handle, out var node)) return null;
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
