using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Markup;
using TepWinUI.Core;

namespace TepWinUI.Host;

/// <summary>The tabs of a <c>TabView</c>, and in a sidebar the titles and views around them.</summary>
public sealed partial class TepWinUIRenderer
{
    private sealed class TabPane
    {
        /// <summary>One for each tab. The pane also has headers between them.</summary>
        public readonly List<NavigationViewItem> Tabs = new();
        /// <summary>Every item made for a tab. They're used again and never dropped, see SidebarItems.</summary>
        public readonly List<NavigationViewItem> Made = new();
        public string Shown = "";
        /// <summary>In the order of the node's <c>TabParts</c>.</summary>
        public IReadOnlyList<UIElement> Parts = Array.Empty<UIElement>();
        public List<(string Title, UIElement? Actions, NavigationViewItemBase Item)> Headers = new();
        public readonly StackPanel Above = new() { Spacing = 8, Margin = new Thickness(16, 4, 12, 8) };
        public readonly StackPanel Below = new() { Spacing = 8, Margin = new Thickness(16, 8, 12, 12) };
    }

    private readonly Dictionary<NavigationView, TabPane> _tabPanes = new();

    private TabPane TabPaneOf(NavigationView nav)
    {
        if (_tabPanes.TryGetValue(nav, out var pane)) return pane;
        pane = _tabPanes[nav] = new TabPane();
        // A pane that people have folded has room for icons only.
        nav.RegisterPropertyChangedCallback(NavigationView.IsPaneOpenProperty, (_, _) => FoldTabParts(nav));
        return pane;
    }

    /// <summary>The shown page comes first, then the views around the tabs.</summary>
    private void SetTabChildren(NavigationView nav, TepWinUIWidgetNode node, IReadOnlyList<UIElement> children)
    {
        nav.Content = children.FirstOrDefault();
        TabPaneOf(nav).Parts = children.Skip(1).ToList();
        SyncTabPane(nav, node);
    }

    private void SyncTabPane(NavigationView nav, TepWinUIWidgetNode node)
    {
        if (node.Options is not { Count: > 0 } options) return;
        var pane = TabPaneOf(nav);
        var (glyphs, icons) = (node.TabGlyphs, node.TabFluentIcons);
        var wantedTabs = string.Join("\u001F", options) + "|" + string.Join("\u001F", glyphs ?? []) + "|" + string.Join("\u001F", icons ?? []);
        if (pane.Shown != wantedTabs)
        {
            pane.Shown = wantedTabs;
            pane.Tabs.Clear();
            for (var i = 0; i < options.Count; i++)
            {
                if (i == pane.Made.Count) pane.Made.Add(new NavigationViewItem { Tag = i });
                var tab = pane.Made[i];
                tab.Content = options[i];
                var (glyph, icon) = (glyphs?.ElementAtOrDefault(i), icons?.ElementAtOrDefault(i));
                tab.Icon = string.IsNullOrEmpty(glyph) && string.IsNullOrEmpty(icon) ? null : SymbolIcon(icon, glyph);
                pane.Tabs.Add(tab);
            }
        }

        // A tab bar has none of the rest. While the names and the views both change, one is still the old one.
        var isSidebar = nav.PaneDisplayMode == NavigationViewPaneDisplayMode.Left;
        var names = node.TabParts ?? [];
        if (isSidebar && names.Count != pane.Parts.Count && nav.MenuItems.Count > 0) return;
        var parts = new Dictionary<string, UIElement>();
        if (isSidebar && names.Count == pane.Parts.Count)
            for (var i = 0; i < names.Count; i++) parts[names[i]] = pane.Parts[i];

        var headers = new List<(string Title, UIElement? Actions, NavigationViewItemBase Item)>();
        var wanted = new List<object>();
        for (var i = 0; i < pane.Tabs.Count; i++)
        {
            if (isSidebar && node.TabSections?.ElementAtOrDefault(i) is { Length: > 0 } title)
            {
                var actions = parts.GetValueOrDefault($"actions:{i}");
                var known = pane.Headers.FirstOrDefault(h => h.Title == title && ReferenceEquals(h.Actions, actions) && !headers.Contains(h));
                (string Title, UIElement? Actions, NavigationViewItemBase Item) header = known;
                if (header.Item is null)
                {
                    foreach (var old in pane.Headers.Where(h => h.Actions is not null && ReferenceEquals(h.Actions, actions))) ((Grid)old.Item.Content).Children.Clear();
                    header = (title, actions, TabHeader(title, actions));
                }
                headers.Add(header);
                wanted.Add(header.Item);
            }
            wanted.Add(pane.Tabs[i]);
        }
        if (isSidebar) pane.Headers = headers; // a tab bar can be a sidebar again

        var wasApplying = _isApplyingProperties;
        _isApplyingProperties = true; // putting the tabs in place is no choice of the person
        try
        {
            if (!nav.MenuItems.SequenceEqual(wanted))
            {
                nav.MenuItems.Clear();
                foreach (var item in wanted) nav.MenuItems.Add(item);
            }
            if (pane.Tabs.ElementAtOrDefault(node.SelectedIndex) is { } selected && !ReferenceEquals(nav.SelectedItem, selected)) nav.SelectedItem = selected;
        }
        finally { _isApplyingProperties = wasApplying; }

        List<UIElement> Those(params string[] wantedParts) => wantedParts.Where(parts.ContainsKey).Select(name => parts[name]).ToList();
        var (above, below) = (Those("toolbar", "header"), Those("footer", "bottomBar"));
        foreach (var part in above.Where(p => !pane.Above.Children.Contains(p)).Concat(below.Where(p => !pane.Below.Children.Contains(p)))) DetachFromParent(part);
        SyncPanelChildren(pane.Above, above);
        SyncPanelChildren(pane.Below, below);
        nav.PaneCustomContent = above.Count > 0 ? pane.Above : null;
        nav.PaneFooter = below.Count > 0 ? pane.Below : null;
        FoldTabParts(nav);
    }

    private void FoldTabParts(NavigationView nav)
    {
        var pane = TabPaneOf(nav);
        var shown = nav.IsPaneOpen ? Visibility.Visible : Visibility.Collapsed;
        pane.Above.Visibility = pane.Below.Visibility = shown;
        foreach (var header in pane.Headers.Where(h => h.Actions is not null)) header.Item.Visibility = shown;
    }

    // WinUI's own shows only a text.
    private static ControlTemplate? _tabHeaderTemplate;

    /// <summary>The title above a section with its actions beside it. Tabs after a section that are in none have a line above them.</summary>
    private static NavigationViewItemBase TabHeader(string title, UIElement? actions)
    {
        var isUntitled = string.IsNullOrWhiteSpace(title);
        if (actions is null) return isUntitled ? new NavigationViewItemSeparator() : new NavigationViewItemHeader { Content = title };
        DetachFromParent(actions);
        var row = new Grid { ColumnSpacing = 8, Margin = new Thickness(16, 0, 8, 0), MinHeight = 40 };
        row.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        row.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        row.Children.Add(new TextBlock
        {
            Text = title.Trim(),
            Style = (Style)Application.Current.Resources["BodyStrongTextBlockStyle"],
            TextTrimming = TextTrimming.CharacterEllipsis,
            TextWrapping = TextWrapping.NoWrap,
            VerticalAlignment = VerticalAlignment.Center,
        });
        Grid.SetColumn((FrameworkElement)actions, 1);
        row.Children.Add(actions);
        _tabHeaderTemplate ??= (ControlTemplate)XamlReader.Load(
            "<ControlTemplate xmlns='http://schemas.microsoft.com/winfx/2006/xaml/presentation' TargetType='NavigationViewItemHeader'>" +
            "<ContentPresenter Content='{TemplateBinding Content}' HorizontalContentAlignment='Stretch'/></ControlTemplate>");
        // Its style disables it, and the actions with it.
        return new NavigationViewItemHeader { Content = row, Template = _tabHeaderTemplate, IsEnabled = true };
    }
}
