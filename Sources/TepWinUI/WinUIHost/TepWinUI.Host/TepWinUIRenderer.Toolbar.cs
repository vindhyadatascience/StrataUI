using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using TepWinUI.Core;

namespace TepWinUI.Host;

public sealed partial class TepWinUIRenderer
{
    /// <summary>
    /// A view with .toolbar: a command row above the content (leading | principal | trailing
    /// items, as SwiftUI places them by ToolbarItemPlacement), the content, and a bottom bar for
    /// .bottomBar / .status items (strata-637.20).
    /// </summary>
    private static Grid CreateToolbarHost()
    {
        var host = new Grid();
        host.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
        host.RowDefinitions.Add(new RowDefinition { Height = new GridLength(1, GridUnitType.Star) });
        host.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });

        var bar = new TepToolbarRow { Visibility = Visibility.Collapsed, Margin = new Thickness(16, 0, 16, 8), MinHeight = 32 };
        bar.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        bar.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        bar.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        for (var column = 0; column < 3; column++)
        {
            var slot = new StackPanel
            {
                Orientation = Orientation.Horizontal,
                Spacing = 8,
                VerticalAlignment = VerticalAlignment.Center,
                HorizontalAlignment = column == 1 ? HorizontalAlignment.Center : HorizontalAlignment.Stretch,
            };
            Grid.SetColumn(slot, column);
            bar.Children.Add(slot);
        }
        host.Children.Add(bar);

        // One content view fills the row (a List keeps its scrolling); several stack vertically.
        var content = new Grid();
        Grid.SetRow(content, 1);
        host.Children.Add(content);

        var bottom = new StackPanel
        {
            Orientation = Orientation.Horizontal,
            Spacing = 8,
            Visibility = Visibility.Collapsed,
            HorizontalAlignment = HorizontalAlignment.Center,
            Margin = new Thickness(0, 8, 0, 0),
        };
        Grid.SetRow(bottom, 2);
        host.Children.Add(bottom);
        return host;
    }

    private enum ToolbarSlot { Leading, Principal, Trailing, Bottom, Hidden }

    private static ToolbarSlot SlotFor(string placement) => placement switch
    {
        "navigation" or "navigationBarLeading" or "cancellationAction" => ToolbarSlot.Leading,
        "titleMenu" => ToolbarSlot.Leading, // only without a title to be beside (Titles.cs)
        "principal" => ToolbarSlot.Principal,
        "bottomBar" or "status" => ToolbarSlot.Bottom,
        "keyboard" => ToolbarSlot.Hidden, // shown above an on-screen keyboard: none on desktop
        _ => ToolbarSlot.Trailing, // automatic, primary/secondary/confirmation/destructive, navigationBarTrailing
    };

    /// <summary>Shows a toolbar's command row only while it has items.</summary>
    private static void HideEmptyToolbarBar(Grid host)
    {
        var bar = (Grid)host.Children[0];
        bar.Visibility = bar.Children.Cast<StackPanel>().Any(s => s.Children.Count > 0)
            ? Visibility.Visible : Visibility.Collapsed;
    }

    /// <summary>
    /// A bar whose leading slot is a page's title gives it the room its other items leave, where
    /// a long title is trimmed; it would otherwise push them out of the window.
    /// </summary>
    // Given the bar, not its slot: a row not yet on screen is not reported as its slots' parent,
    // and a window's first content is all built before it is on screen.
    private static void SetBarTitled(Grid bar, bool titled)
    {
        var leading = (StackPanel)bar.Children[0];
        titled = titled && ((StackPanel)bar.Children[1]).Children.Count == 0;
        // A vertical panel offers its child the width it has; a horizontal one, any width.
        leading.Orientation = titled ? Orientation.Vertical : Orientation.Horizontal;
        var star = new GridLength(1, GridUnitType.Star);
        bar.ColumnDefinitions[0].Width = titled ? star : GridLength.Auto;
        bar.ColumnDefinitions[1].Width = titled ? GridLength.Auto : star;
    }

    /// <summary>Splits a toolbar's children into its content and its items, by placement.</summary>
    private void SetToolbarChildren(Grid host, IReadOnlyList<ulong> childHandles)
    {
        var bar = (Grid)host.Children[0];
        var content = (Grid)host.Children[1];
        var bottom = (StackPanel)host.Children[2];
        var slots = bar.Children.Cast<StackPanel>().ToArray();
        foreach (var slot in slots) slot.Children.Clear();
        SetBarTitled(bar, false);
        foreach (var stack in content.Children.OfType<StackPanel>()) stack.Children.Clear();
        content.Children.Clear();
        bottom.Children.Clear();
        var contentElements = new List<UIElement>();

        foreach (var handle in childHandles)
        {
            if (!_elements.TryGetValue(handle, out var element) || _titleMenus.ContainsKey(handle)) continue;
            TakeBack(element);
            DetachFromParent(element); // a sheet shows some of these in its footer
            var placement = _store.Nodes.TryGetValue(handle, out var node) ? node.ToolbarPlacement : null;
            if (placement is null)
            {
                contentElements.Add(element);
                continue;
            }
            switch (SlotFor(placement))
            {
                case ToolbarSlot.Leading: slots[0].Children.Add(element); break;
                case ToolbarSlot.Principal: slots[1].Children.Add(element); break;
                case ToolbarSlot.Trailing: slots[2].Children.Add(element); break;
                case ToolbarSlot.Bottom: bottom.Children.Add(element); break;
            }
        }
        if (contentElements.Count == 1)
        {
            content.Children.Add(contentElements[0]);
        }
        else if (contentElements.Count > 1)
        {
            var stack = new StackPanel { Orientation = Orientation.Vertical };
            foreach (var element in contentElements) stack.Children.Add(element);
            content.Children.Add(stack);
        }
        HideEmptyToolbarBar(host);
        bottom.Visibility = bottom.Children.Count > 0 ? Visibility.Visible : Visibility.Collapsed;
    }
}
