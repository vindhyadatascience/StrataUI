using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using StrataWinUI.Core;

namespace StrataWinUI.Host;

public sealed partial class StrataWinUIRenderer
{
    // Per MenuBarItem: a signature of the items it was last built from, so an unchanged menu
    // (and an open one) isn't rebuilt every batch.
    private readonly Dictionary<MenuBarItem, string> _commandMenuSignatures = new();

    /// <summary>
    /// A window's .commands (strata-637.23): a Grid with a MenuBar in its first row and the
    /// window's content filling the rest.
    /// </summary>
    private static Grid CreateCommandMenuHost()
    {
        var host = new Grid();
        host.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
        host.RowDefinitions.Add(new RowDefinition { Height = new GridLength(1, GridUnitType.Star) });
        host.Children.Add(new MenuBar());
        return host;
    }

    private void SetCommandMenuHostChildren(Grid host, IReadOnlyList<ulong> childHandles)
    {
        var bar = host.Children.OfType<MenuBar>().First();
        bar.Items.Clear();
        for (var i = host.Children.Count - 1; i >= 0; i--)
        {
            if (host.Children[i] is not MenuBar) host.Children.RemoveAt(i);
        }
        foreach (var handle in childHandles)
        {
            if (!_elements.TryGetValue(handle, out var element)) continue;
            if (element is MenuBarItem item) bar.Items.Add(item);
            else
            {
                Grid.SetRow((FrameworkElement)element, 1);
                host.Children.Add(element);
            }
        }
    }

    /// <summary>
    /// Builds each command menu's items from its child views: Button → MenuFlyoutItem (its click
    /// and .keyboardShortcut), Toggle → ToggleMenuFlyoutItem, Divider → separator, Menu →
    /// submenu, Text → a disabled caption. Stacks and groups are flattened. The window content
    /// below the bar is placed like a root view: centered unless it takes the space.
    /// </summary>
    private void SyncCommandMenus()
    {
        foreach (var node in _store.Nodes.Values)
        {
            if (node.CommandMenuRole == "bar" && node.Children is { } children)
            {
                foreach (var child in children)
                {
                    if (_elements.TryGetValue(child, out var el) && el is FrameworkElement fe && el is not MenuBarItem)
                    {
                        fe.HorizontalAlignment = IsGreedy(child, horizontal: true) ? HorizontalAlignment.Stretch : HorizontalAlignment.Center;
                        fe.VerticalAlignment = IsGreedy(child, horizontal: false) ? VerticalAlignment.Stretch : VerticalAlignment.Center;
                    }
                }
            }
            if (node.CommandMenuRole != "menu" || !_elements.TryGetValue(node.Handle, out var element) || element is not MenuBarItem menu) continue;
            var signature = MenuSignature(node.SafeChildren);
            if (_commandMenuSignatures.TryGetValue(menu, out var last) && last == signature) continue;
            _commandMenuSignatures[menu] = signature;
            menu.Items.Clear();
            AddMenuItems(menu.Items, node.SafeChildren, depth: 0);
        }
    }

    private string MenuSignature(IEnumerable<ulong> handles)
    {
        var sb = new System.Text.StringBuilder();
        void Walk(IEnumerable<ulong> hs, int depth)
        {
            if (depth > 16) return;
            foreach (var h in hs)
            {
                if (!_store.Nodes.TryGetValue(h, out var n)) continue;
                sb.Append(h).Append(':').Append(n.Kind).Append(':').Append(MenuItemTitle(n)).Append(':')
                  .Append(n.IsOn).Append(':').Append(n.IsDisabled).Append(':').Append(n.AcceleratorKey)
                  .Append(':').Append(string.Join('+', n.AcceleratorModifiers ?? Array.Empty<string>())).Append('[');
                Walk(n.SafeChildren, depth + 1);
                sb.Append(']');
            }
        }
        Walk(handles, 0);
        return sb.ToString();
    }

    /// <summary>A button's title, or the text of its label views.</summary>
    private string MenuItemTitle(StrataWinUIWidgetNode node)
    {
        if (!string.IsNullOrEmpty(node.Title)) return node.Title!;
        foreach (var child in node.SafeChildren)
        {
            if (_store.Nodes.TryGetValue(child, out var c))
            {
                if (c.Kind == "text" && !string.IsNullOrEmpty(c.Text)) return c.Text!;
                var nested = MenuItemTitle(c);
                if (nested.Length > 0) return nested;
            }
        }
        return string.Empty;
    }

    private void AddMenuItems(IList<MenuFlyoutItemBase> items, IEnumerable<ulong> handles, int depth)
    {
        if (depth > 16) return;
        foreach (var handle in handles)
        {
            if (!_store.Nodes.TryGetValue(handle, out var node)) continue;
            var h = handle;
            switch (node.Kind)
            {
                case "button":
                case "navigationLink":
                {
                    var item = new MenuFlyoutItem { Text = MenuItemTitle(node), IsEnabled = !node.IsDisabled };
                    item.Click += (_, _) => _events.SendClick(h);
                    ApplyKeyboardAccelerator(item, node.AcceleratorKey, node.AcceleratorModifiers);
                    if (!string.IsNullOrEmpty(node.FluentGlyph) || !string.IsNullOrEmpty(node.FluentIcon))
                    {
                        var icon = new FontIcon();
                        SetSymbol(icon, node.FluentIcon, node.FluentGlyph);
                        item.Icon = icon;
                    }
                    items.Add(item);
                    break;
                }
                case "toggle":
                {
                    var item = new ToggleMenuFlyoutItem { Text = node.Title ?? string.Empty, IsChecked = node.IsOn, IsEnabled = !node.IsDisabled };
                    item.Click += (_, _) => _events.SendBoolChanged(h, item.IsChecked);
                    ApplyKeyboardAccelerator(item, node.AcceleratorKey, node.AcceleratorModifiers);
                    items.Add(item);
                    break;
                }
                case "divider":
                    items.Add(new MenuFlyoutSeparator());
                    break;
                case "menu":
                {
                    var sub = new MenuFlyoutSubItem { Text = MenuItemTitle(node) };
                    AddMenuItems(sub.Items, node.SafeChildren, depth + 1);
                    items.Add(sub);
                    break;
                }
                case "text":
                    items.Add(new MenuFlyoutItem { Text = node.Text ?? string.Empty, IsEnabled = false });
                    break;
                default:
                    AddMenuItems(items, node.SafeChildren, depth + 1); // stacks, groups, sections
                    break;
            }
        }
    }
}
