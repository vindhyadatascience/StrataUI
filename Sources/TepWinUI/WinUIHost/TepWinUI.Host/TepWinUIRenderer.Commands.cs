using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using TepWinUI.Core;

namespace TepWinUI.Host;

public sealed partial class TepWinUIRenderer
{
    private readonly System.Runtime.CompilerServices.ConditionalWeakTable<DropDownButton, object> _hiddenMenuIndicators = new();

    /// <summary>
    /// .menuIndicator(.hidden): collapse the DropDownButton's own chevron (its template's
    /// "ChevronIcon"), for a menu whose label draws its own. Applied again once the template loads.
    /// </summary>
    private void SetMenuIndicatorHidden(DropDownButton button, bool hidden)
    {
        if (hidden) _hiddenMenuIndicators.AddOrUpdate(button, true);
        else _hiddenMenuIndicators.Remove(button);
        if (!ApplyMenuIndicator(button) && hidden)
        {
            void OnLoaded(object sender, RoutedEventArgs e)
            {
                button.Loaded -= OnLoaded;
                ApplyMenuIndicator(button);
            }
            button.Loaded += OnLoaded;
        }
    }

    private bool ApplyMenuIndicator(DropDownButton button)
    {
        var hidden = _hiddenMenuIndicators.TryGetValue(button, out _);
        var found = false;
        foreach (var part in Descendants(button))
        {
            if (part is FrameworkElement { Name: "ChevronIcon" or "ChevronTextBlock" } chevron)
            {
                chevron.Visibility = hidden ? Visibility.Collapsed : Visibility.Visible;
                found = true;
            }
        }
        return found;
    }

    private static IEnumerable<DependencyObject> Descendants(DependencyObject root)
    {
        var count = Microsoft.UI.Xaml.Media.VisualTreeHelper.GetChildrenCount(root);
        for (var i = 0; i < count; i++)
        {
            var child = Microsoft.UI.Xaml.Media.VisualTreeHelper.GetChild(root, i);
            yield return child;
            foreach (var nested in Descendants(child)) yield return nested;
        }
    }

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
            // Not Clear(): MenuBarItem tells the menu that it opens only of single items, which would keep the old ones.
            while (menu.Items.Count > 0) menu.Items.RemoveAt(menu.Items.Count - 1);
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
                  .Append(':').Append(string.Join('+', n.AcceleratorModifiers ?? Array.Empty<string>()))
                  .Append(':').Append(n.FluentIcon).Append(n.FluentGlyph).Append(':').Append(n.ButtonRole).Append(':').Append(n.AutomationName)
                  .Append(':').Append(n.SelectedIndex).Append(':').AppendJoin('\u001f', n.Options ?? Array.Empty<string>()).Append('[');
                Walk(n.SafeChildren, depth + 1);
                sb.Append(']');
            }
        }
        Walk(handles, 0);
        return sb.ToString();
    }

    /// <summary>A button's title, or the text of its label views.</summary>
    private string MenuItemTitle(TepWinUIWidgetNode node)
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

    /// <summary>A menu's own items, and its label when that is a view (the last child).</summary>
    private static (IEnumerable<ulong> Items, ulong? Label) MenuParts(TepWinUIWidgetNode menu)
    {
        var children = menu.SafeChildren;
        return menu.CommandMenuRole is null && string.IsNullOrEmpty(menu.Title) && children.Count >= 2
            ? (children.Take(children.Count - 1), children[^1])
            : (children, null);
    }

    private void AddMenuItems(IList<MenuFlyoutItemBase> items, IEnumerable<ulong> handles, int depth)
    {
        if (depth > 16) return;
        foreach (var handle in handles)
        {
            if (!_store.Nodes.TryGetValue(handle, out var node)) continue;
            var h = handle;
            // A section is set apart by lines: one before it, and one before whatever follows it.
            if (items.Count > 0 && items[^1] is not MenuFlyoutSeparator && (node.Kind == "section" || _endsSection.TryGetValue(items[^1], out _)) && node.Kind != "divider")
            {
                items.Add(new MenuFlyoutSeparator());
            }
            switch (node.Kind)
            {
                case "button":
                case "navigationLink":
                case "link":
                {
                    var item = new MenuFlyoutItem { Text = MenuItemTitle(node), IsEnabled = !node.IsDisabled, Icon = MenuItemIcon(node, 0) };
                    item.Click += (_, _) => _events.SendClick(h); // a link's goes to the view's openURL
                    ApplyKeyboardAccelerator(item, node.AcceleratorKey, node.AcceleratorModifiers);
                    ShowShortcutOnly(item);
                    if (node.ButtonRole == "destructive" && item.IsEnabled) item.Foreground = ThemeBrush("SystemFillColorCriticalBrush");
                    AddMenuItem(items, item, node);
                    break;
                }
                case "toggle":
                {
                    var item = new ToggleMenuFlyoutItem { Text = MenuItemTitle(node), IsChecked = node.IsOn, IsEnabled = !node.IsDisabled, Icon = MenuItemIcon(node, 0) };
                    item.Click += (_, _) => _events.SendBoolChanged(h, item.IsChecked);
                    ApplyKeyboardAccelerator(item, node.AcceleratorKey, node.AcceleratorModifiers);
                    ShowShortcutOnly(item);
                    AddMenuItem(items, item, node);
                    break;
                }
                case "picker":
                {
                    var target = items;
                    if (node.PickerStyle != "inline" && !string.IsNullOrEmpty(node.Title))
                    {
                        var choices = new MenuFlyoutSubItem { Text = node.Title, IsEnabled = !node.IsDisabled };
                        AddMenuItem(items, choices, node);
                        target = choices.Items;
                    }
                    for (var i = 0; i < (node.Options?.Count ?? 0); i++)
                    {
                        var index = i;
                        var choice = new RadioMenuFlyoutItem { Text = node.Options![i], GroupName = $"picker{h}", IsChecked = i == node.SelectedIndex, IsEnabled = !node.IsDisabled };
                        choice.Click += (_, _) => _events.SendSelectionChanged(h, index);
                        target.Add(choice);
                    }
                    break;
                }
                case "divider":
                    if (items.Count > 0 && items[^1] is not MenuFlyoutSeparator) items.Add(new MenuFlyoutSeparator());
                    break;
                case "menu":
                {
                    var (inside, label) = MenuParts(node);
                    var labelNode = label is { } l && _store.Nodes.TryGetValue(l, out var found) ? found : null;
                    var sub = new MenuFlyoutSubItem
                    {
                        Text = labelNode is null ? MenuItemTitle(node) : labelNode.Kind == "text" ? labelNode.Text ?? string.Empty : MenuItemTitle(labelNode),
                        Icon = MenuItemIcon(labelNode ?? node, 0),
                        IsEnabled = !node.IsDisabled,
                    };
                    AddMenuItems(sub.Items, inside, depth + 1);
                    AddMenuItem(items, sub, node);
                    break;
                }
                case "text":
                    items.Add(new MenuFlyoutItem { Text = node.Text ?? string.Empty, IsEnabled = false });
                    break;
                case "section":
                {
                    if (!string.IsNullOrEmpty(node.Title)) items.Add(new MenuFlyoutItem { Text = node.Title, IsEnabled = false });
                    var before = items.Count;
                    AddMenuItems(items, node.SafeChildren, depth + 1);
                    if (items.Count > before) _endsSection.AddOrUpdate(items[^1], this);
                    break;
                }
                case var kind when IsPresentationKind(kind):
                    // The view it is attached to; what it presents shows over the menu's owner.
                    if (_menuBeingFilled is { } owner) _menuPresenters[h] = owner;
                    AddMenuItems(items, node.SafeChildren.Take(1), depth + 1);
                    break;
                default:
                    AddMenuItems(items, node.SafeChildren, depth + 1); // stacks, groups
                    break;
            }
        }
    }

    // Views on menu items aren't in the window: what they present shows from the menu's owner.
    private readonly Dictionary<ulong, FrameworkElement> _menuPresenters = new();
    private FrameworkElement? _menuBeingFilled;

    /// <summary>
    /// The shortcut of an item in a context menu is written in the menu, but the keys don't run it: until the menu
    /// has been open once nobody knows of the item, and it would be odd if they did from then on.
    /// </summary>
    private void ShowShortcutOnly(MenuFlyoutItem item)
    {
        if (_menuBeingFilled is not Grid) return;
        foreach (var accelerator in item.KeyboardAccelerators) accelerator.IsEnabled = false;
    }

    // The last item of each section.
    private readonly System.Runtime.CompilerServices.ConditionalWeakTable<MenuFlyoutItemBase, object> _endsSection = new();

    private static void AddMenuItem(IList<MenuFlyoutItemBase> items, MenuFlyoutItemBase item, TepWinUIWidgetNode node)
    {
        if (!string.IsNullOrEmpty(node.AutomationName)) Microsoft.UI.Xaml.Automation.AutomationProperties.SetName(item, node.AutomationName);
        items.Add(item);
    }

    /// <summary>The symbol of a menu item: its own, or the first in its label.</summary>
    private FontIcon? MenuItemIcon(TepWinUIWidgetNode node, int depth)
    {
        if (!string.IsNullOrEmpty(node.FluentGlyph) || !string.IsNullOrEmpty(node.FluentIcon))
        {
            var icon = new FontIcon();
            SetSymbol(icon, node.FluentIcon, node.FluentGlyph);
            return icon;
        }
        if (depth > 8 || node.Kind == "menu") return null;
        foreach (var child in node.SafeChildren)
        {
            if (_store.Nodes.TryGetValue(child, out var part) && MenuItemIcon(part, depth + 1) is { } found) return found;
        }
        return null;
    }

    // MARK: - Menu and .contextMenu

    private readonly System.Runtime.CompilerServices.ConditionalWeakTable<MenuFlyout, string> _menuSignatures = new();
    // Menus whose children changed since the last pass.
    private readonly HashSet<ulong> _changedMenus = new();

    /// <summary>
    /// Gives each Menu and .contextMenu its flyout: the platform's menu where every view in it has
    /// an item to stand for it, or else a pop-up holding the views themselves.
    /// </summary>
    private void SyncMenus()
    {
        foreach (var node in _store.Nodes.Values)
        {
            var isMenu = node.Kind == "menu" && node.CommandMenuRole is null;
            if (!isMenu && node.Kind is not ("contextMenu" or "swipeActions")) continue;
            if (!TryGetContentElement(node.Handle, out var element) || element is not FrameworkElement owner) continue;
            var changed = _changedMenus.Remove(node.Handle);
            if (isMenu && node.Options is { Count: > 0 }) continue;
            var handles = (isMenu ? MenuParts(node).Items : node.SafeChildren.Skip(1)).ToList();
            var current = isMenu ? (owner as DropDownButton)?.Flyout : owner.ContextFlyout;

            if (handles.Count > 0 && !handles.All(h => HasMenuItem(h, 0)))
            {
                if (changed || current is not Flyout) SetMenuFlyout(owner, isMenu, ViewsFlyout(handles));
                continue;
            }
            if (handles.Count == 0)
            {
                if (current is not null) SetMenuFlyout(owner, isMenu, null);
                continue;
            }
            var signature = MenuSignature(handles);
            var menu = current as MenuFlyout;
            if (menu is not null && _menuSignatures.TryGetValue(menu, out var last) && last == signature) continue;
            if (menu is null)
            {
                menu = new MenuFlyout();
                if (isMenu) menu.Placement = Microsoft.UI.Xaml.Controls.Primitives.FlyoutPlacementMode.BottomEdgeAlignedLeft;
                SetMenuFlyout(owner, isMenu, menu);
            }
            _menuSignatures.AddOrUpdate(menu, signature);
            menu.Items.Clear();
            _menuBeingFilled = owner;
            AddMenuItems(menu.Items, handles, depth: 0);
            _menuBeingFilled = null;
            while (menu.Items.Count > 0 && menu.Items[^1] is MenuFlyoutSeparator) menu.Items.RemoveAt(menu.Items.Count - 1);
            if (!isMenu && menu.Items.Count == 0) SetMenuFlyout(owner, isMenu, null);
        }
        _changedMenus.Clear();
    }

    /// <summary>Holds the content of a .contextMenu or .swipeActions; what is in the menu is made when it first opens.</summary>
    private Grid CreateContextHost(ulong handle)
    {
        var host = new Grid();
        host.ContextRequested += (_, e) =>
        {
            if (e.Handled || !_store.Nodes.TryGetValue(handle, out var node) || !node.FillsWhenOpened) return;
            _events.SendBoolChanged(handle, true); // the items are there when this returns
            // WinUI looked for the menu before this, so the first time it doesn't show it itself.
            if (host.ContextFlyout is not { } menu) return;
            if (e.TryGetPosition(host, out var at)) menu.ShowAt(host, new() { Position = at });
            else menu.ShowAt(host);
            e.Handled = true;
        };
        return host;
    }

    private static void SetMenuFlyout(FrameworkElement owner, bool isMenu, Microsoft.UI.Xaml.Controls.Primitives.FlyoutBase? flyout)
    {
        ReleaseMenuViews(owner);
        if (!isMenu) owner.ContextFlyout = flyout;
        else if (owner is DropDownButton button) button.Flyout = flyout;
    }

    /// <summary>A pop-up owns the views in it even while it is closed, and they can't go elsewhere until it lets go.</summary>
    private static void ReleaseMenuViews(FrameworkElement owner)
    {
        if (((owner as DropDownButton)?.Flyout ?? owner.ContextFlyout) is Flyout { Content: Panel views }) views.Children.Clear();
    }

    private bool HasMenuItem(ulong handle, int depth)
    {
        if (depth > 16 || !_store.Nodes.TryGetValue(handle, out var node)) return true;
        return node.Kind switch
        {
            "button" or "navigationLink" or "link" or "toggle" or "divider" or "text" or "image" or "spacer" => true,
            "picker" => node.Options is { Count: > 0 },
            "menu" => MenuParts(node).Items.All(h => HasMenuItem(h, depth + 1)),
            "group" => node.GestureKind is null && node.SafeChildren.All(h => HasMenuItem(h, depth + 1)),
            "section" or "vStack" or "hStack" => node.SafeChildren.All(h => HasMenuItem(h, depth + 1)),
            var kind when IsPresentationKind(kind) => node.SafeChildren.Take(1).All(h => HasMenuItem(h, depth + 1)),
            _ => false,
        };
    }

    private Flyout ViewsFlyout(IEnumerable<ulong> handles)
    {
        var views = new StackPanel { Orientation = Orientation.Vertical, Spacing = 4, MinWidth = 160 };
        foreach (var handle in handles)
        {
            if (!_elements.TryGetValue(handle, out var view)) continue;
            DetachFromParent(view);
            views.Children.Add(view);
            // Choosing a menu item closes the menu, as in SwiftUI.
            foreach (var button in EnumerateButtons(view))
            {
                button.Click -= HideMenuOnClick;
                button.Click += HideMenuOnClick;
            }
        }
        return new Flyout { Content = views };
    }
}
