using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using TepWinUI.Core;

namespace TepWinUI.Host;

/// <summary><c>.toolbarTitleMenu</c> and <c>.toolbarTitleAlignment</c>: what goes with the title of a page.</summary>
public sealed partial class TepWinUIRenderer
{
    private sealed record TitleParts(ulong? Menu, bool IsCentered);

    private static readonly TitleParts PlainTitle = new(null, false);

    // By the stack or split view that shows the title. Empty in an app that uses neither.
    private readonly Dictionary<ulong, TitleParts> _titleParts = new();
    // The menus that are beside a title, and the toolbars they are from.
    private readonly Dictionary<ulong, ulong> _titleMenus = new();
    // Headers of split views with two columns, for titles that are more than a text.
    private readonly Dictionary<NavigationView, TepTitleRow> _splitTitleRows = new();

    /// <summary>
    /// Runs once per batch, before toolbars share their items: a menu beside a title isn't one of
    /// them. Without a title it stays in the row, so it can still be opened.
    /// </summary>
    private void SyncTitleParts()
    {
        _titleParts.Clear();
        var menus = new Dictionary<ulong, ulong>();
        if (_store.Nodes.Values.Any(n => n.TitleAlignment is not null || n.ToolbarPlacement == "titleMenu"))
        {
            foreach (var node in _store.Nodes.Values)
            {
                ulong? page = node.Kind switch
                {
                    "navigationStack" => node.SafeChildren.Where(c => FindNavigationTitle(c, 0) is not null).Cast<ulong?>().FirstOrDefault(),
                    "navigationSplitView" => DetailColumnOf(node) is { } detail && FindNavigationTitle(detail, 1) is not null ? detail : null,
                    _ => null,
                };
                if (page is not { } root) continue;
                string? alignment = null;
                (ulong Menu, ulong Toolbar)? menu = null;
                FindTitleParts(root, node.Kind == "navigationStack" ? 0 : 1, ref alignment, ref menu);
                if (menu is { } found) menus[found.Menu] = found.Toolbar;
                _titleParts[node.Handle] = new TitleParts(menu?.Menu, alignment == "center");
            }
        }

        var given = _titleMenus.Where(m => !menus.ContainsKey(m.Key)).ToList();
        var taken = menus.Where(m => !_titleMenus.ContainsKey(m.Key)).ToList();
        foreach (var (menu, _) in given) _titleMenus.Remove(menu);
        foreach (var (menu, toolbar) in taken) _titleMenus[menu] = toolbar;
        foreach (var (menu, toolbar) in given)
        {
            if (!_elements.TryGetValue(menu, out var element)) continue;
            foreach (var row in TitleRows()) if (ReferenceEquals(row.Menu, element)) row.SetMenu(null);
            SetPlainMenu(menu, false);
            if (_store.Nodes.TryGetValue(toolbar, out var node) && ToolbarHostOf(toolbar) is { } host) SetToolbarChildren(host, node.SafeChildren);
        }
        foreach (var (menu, toolbar) in taken)
        {
            if (!_elements.TryGetValue(menu, out var element) || ToolbarHostOf(toolbar) is not { } host) continue;
            TakeBack(element);
            TakeFromRow(host, element);
            HideEmptyToolbarBar(host);
        }
    }

    private void FindTitleParts(ulong handle, int depth, ref string? alignment, ref (ulong Menu, ulong Toolbar)? menu)
    {
        if (depth > 32 || !_store.Nodes.TryGetValue(handle, out var node) || node.Opacity <= 0) return;
        alignment ??= node.TitleAlignment;
        if (node.Kind is "navigationSplitView" or "tabView" or "list" or "table" or "menu" || depth > 0 && node.Kind == "navigationStack") return;
        foreach (var child in IsPresentationKind(node.Kind) ? node.SafeChildren.Take(1) : node.SafeChildren)
        {
            if (node.Kind == "toolbar" && _store.Nodes.TryGetValue(child, out var item) && item.ToolbarPlacement is { } placement)
            {
                if (placement == "titleMenu") menu ??= (child, handle);
                continue;
            }
            FindTitleParts(child, depth + 1, ref alignment, ref menu);
        }
    }

    /// <summary>The title of the page that the window shows changed; null if the page has none.</summary>
    public event Action<string?>? PageTitleChanged;
    private string? _pageTitle;

    private void SyncPageTitle()
    {
        var title = _store.RootHandle is { } root ? FindPageTitle(root, 0) : null;
        if (title == _pageTitle) return;
        _pageTitle = title;
        PageTitleChanged?.Invoke(title);
    }

    /// <summary>
    /// The <c>.navigationTitle</c> of what is shown, for the window: unlike the title that heads a page, also one inside
    /// a nested stack, split view (its detail) or tab view (its selected tab). What covers the page doesn't count.
    /// </summary>
    private string? FindPageTitle(ulong handle, int depth)
    {
        if (depth > 64 || !_store.Nodes.TryGetValue(handle, out var node) || node.Opacity <= 0) return null;
        if (!string.IsNullOrEmpty(node.NavigationTitle)) return node.NavigationTitle;
        if (node.Kind == "navigationSplitView")
        {
            foreach (var column in new[] { DetailColumnOf(node), SplitColumn(node, "content", -1) })
            {
                if (column is { } shown && FindPageTitle(shown, depth + 1) is { } title) return title;
            }
            return null;
        }
        // The first child is what a presentation is over, and the page of the selected tab.
        var isFirstOnly = node.Kind is "tabView" or "contextMenu" || PresentationKinds.Contains(node.Kind);
        foreach (var child in isFirstOnly ? node.SafeChildren.Take(1) : node.SafeChildren)
        {
            if (FindPageTitle(child, depth + 1) is { } title) return title;
        }
        return null;
    }

    private static ulong? SplitColumn(TepWinUIWidgetNode split, string role, int fallback)
    {
        // By role when the split names its columns.
        var index = split.SplitColumns is { } roles ? Array.IndexOf(roles.Split('+'), role) : fallback;
        return index >= 0 && index < split.SafeChildren.Count ? split.SafeChildren[index] : null;
    }

    private static ulong? DetailColumnOf(TepWinUIWidgetNode split) =>
        SplitColumn(split, "detail", 1) is { } detail && detail != SplitColumn(split, "sidebar", 0) ? detail : null;

    private IEnumerable<TepTitleRow> TitleRows() =>
        _navigationHeaders.Values.Select(h => h.Title).Concat(_splitTitleRows.Values).Concat(_splitDetailTitles.Values).Concat(_splitBarTitles.Values.Select(t => t.Title));

    /// <summary>Gives a title its menu and its place.</summary>
    private void ApplyTitleParts(TepTitleRow row, TitleParts parts)
    {
        var menu = parts.Menu is { } handle ? _elements.GetValueOrDefault(handle) : null;
        if (menu is not null && !ReferenceEquals(row.Menu, menu))
        {
            foreach (var other in TitleRows()) if (ReferenceEquals(other.Menu, menu)) other.SetMenu(null);
        }
        row.SetMenu(menu);
        if (menu is not null) SetPlainMenu(parts.Menu!.Value, true);
        row.HorizontalAlignment = parts.IsCentered ? HorizontalAlignment.Center : HorizontalAlignment.Left;
    }

    /// <summary>Only an arrow beside the title. Under the mouse it has the background of any button.</summary>
    private void SetPlainMenu(ulong item, bool isPlain)
    {
        while (_store.Nodes.TryGetValue(item, out var node) && node.Kind != "menu" && node.SafeChildren.Count == 1) item = node.SafeChildren[0];
        if (!TryGetContentElement(item, out var element) || element is not DropDownButton button) return;
        if (!isPlain)
        {
            button.ClearValue(Control.BackgroundProperty);
            button.ClearValue(Control.BorderBrushProperty);
            button.ClearValue(Control.PaddingProperty);
        }
        else if (button.ReadLocalValue(Control.BackgroundProperty) == DependencyProperty.UnsetValue)
        {
            button.Background = button.BorderBrush = new Microsoft.UI.Xaml.Media.SolidColorBrush(Microsoft.UI.Colors.Transparent);
            button.Padding = new Thickness(8, 5, 8, 6);
        }
    }

    /// <summary>What a split view shows as its header: a text, unless something goes with it.</summary>
    private object? SplitHeader(NavigationView nav, string? title, TitleParts parts)
    {
        if (title is null || parts == PlainTitle)
        {
            if (_splitTitleRows.Remove(nav, out var old)) old.SetMenu(null);
            return title;
        }
        if (!_splitTitleRows.TryGetValue(nav, out var row)) _splitTitleRows[nav] = row = new TepTitleRow(null);
        row.Title.Text = title;
        ApplyTitleParts(row, parts);
        // The view's own margin is at the start only, so the middle of the header isn't that of the page.
        var room = parts.IsCentered && Application.Current.Resources.TryGetValue("NavigationViewHeaderMargin", out var margin) ? (Thickness)margin : default;
        row.Margin = new Thickness(0, 0, room.Left - room.Right, 0);
        return row;
    }
}
