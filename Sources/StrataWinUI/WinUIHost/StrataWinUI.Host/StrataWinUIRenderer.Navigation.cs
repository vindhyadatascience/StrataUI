using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Media;
using StrataWinUI.Core;

namespace StrataWinUI.Host;

public sealed partial class StrataWinUIRenderer
{
    private sealed record NavigationHeader(Grid Row, Button Back, TextBlock Title);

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
            Content = new FontIcon { FontFamily = new FontFamily("Segoe Fluent Icons"), Glyph = "\uE72B" },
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
                case "navigationSplitView" when _elements.TryGetValue(node.Handle, out var el) && el is NavigationView nav:
                {
                    // Depth 1: a column that is itself a NavigationStack draws its own title row.
                    var children = node.SafeChildren;
                    var sidebarTitle = children.Count > 0 ? FindNavigationTitle(children[0], 1) : null;
                    nav.PaneHeader = sidebarTitle is null ? null : new TextBlock
                    {
                        Text = sidebarTitle,
                        Style = (Style)Application.Current.Resources["SubtitleTextBlockStyle"],
                        Margin = new Thickness(12, 8, 12, 8),
                    };
                    var detailTitle = children.Count > 1 ? FindNavigationTitle(children[1], 1) : null;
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
