using System.Runtime.CompilerServices;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Automation;
using Microsoft.UI.Xaml.Controls;
using TepWinUI.Core;

namespace TepWinUI.Host;

public sealed partial class TepWinUIRenderer
{
    /// <summary>What a context menu lists for an element: a name, the action's place, and its flag.</summary>
    private readonly ConditionalWeakTable<UIElement, List<(string Name, int Index, bool Flag)>> _spokenActions = new();

    /// <summary>
    /// A default .accessibilityAction needs an element that can be pressed. A control has one, and
    /// so has a view with a tap gesture. A text does not even pass on the wish for a context menu,
    /// so a single drawing or text has such an element for any action.
    /// </summary>
    private static bool WantsActionHost(TepWinUIWidgetNode node, UIElement content) =>
        node.AccessibilityActions is { } actions && content is not (Control or TepTapGestureHost) &&
        (actions.Contains("default") || content is not Panel && actions.Any(a => a is not ("focus" or "magicTap")));

    /// <summary>
    /// UI Automation has no place for actions with names. Windows lists what else can be done with
    /// something in its context menu, so they are there when the keyboard or a screen reader asks
    /// for it. A right click shows no more than it does on Apple platforms.
    /// </summary>
    private void SyncAccessibilityActions(TepWinUIWidgetNode node, UIElement content, TepActionHost? host)
    {
        var actions = node.AccessibilityActions ?? [];
        var press = actions.ToList().IndexOf("default");
        Action? run = press < 0 ? null : () => _events.SendAccessibilityAction(node.Handle, press, false);
        if (host is not null) host.Press = run;
        if (content is TepTapGestureHost tap) tap.SpokenAction = run;

        var listed = new List<(string, int, bool)>();
        for (var i = 0; i < actions.Count; i++)
        {
            if (actions[i].StartsWith("named:", StringComparison.Ordinal)) listed.Add((actions[i]["named:".Length..], i, false));
            else if (actions[i] == "escape") listed.Add(("Dismiss", i, false));
            else if (actions[i] == "adjustable") listed.AddRange([("Increase", i, true), ("Decrease", i, false)]);
            else if (actions[i] == "scroll") listed.AddRange([("Scroll forward", i, true), ("Scroll back", i, false)]);
        }
        var element = host ?? content;
        if (!_spokenActions.TryGetValue(element, out _))
        {
            if (listed.Count == 0) return;
            var handle = node.Handle;
            element.ContextRequested += (sender, e) =>
            {
                if (e.TryGetPosition(element, out _) || element.ContextFlyout is not null) return; // the mouse, or the view's own menu
                if (!_spokenActions.TryGetValue(element, out var now) || now.Count == 0) return;
                var menu = new MenuFlyout();
                foreach (var (name, index, flag) in now)
                {
                    var item = new MenuFlyoutItem { Text = name };
                    item.Click += (_, _) => _events.SendAccessibilityAction(handle, index, flag);
                    menu.Items.Add(item);
                }
                menu.ShowAt((FrameworkElement)element);
                e.Handled = true;
            };
        }
        _spokenActions.AddOrUpdate(element, listed);
    }

    /// <summary>The pressable element speaks for the view, so it has the name and the rest, and the view has none.</summary>
    private static void MoveSpeech(TepWinUIWidgetNode node, UIElement content, TepActionHost host)
    {
        void Move(DependencyProperty property, string? value)
        {
            SetOptional(content, property, null);
            SetOptional(host, property, NonEmpty(value));
        }
        Move(AutomationProperties.NameProperty, node.AutomationName);
        Move(AutomationProperties.HelpTextProperty, node.AccessibilityHint);
        Move(AutomationProperties.AutomationIdProperty, node.AccessibilityIdentifier);
        content.ClearValue(AutomationProperties.ItemStatusProperty);
        Move(AutomationProperties.ItemStatusProperty, node.AccessibilityValue);
    }
}
