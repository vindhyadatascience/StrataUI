using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Automation;
using Microsoft.UI.Xaml.Automation.Peers;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Media;
using TepWinUI.Core;

namespace TepWinUI.Host;

public sealed partial class TepWinUIRenderer
{
    // What this pass has hidden from UI Automation, with each part's own setting, to put back.
    private readonly Dictionary<UIElement, Dictionary<DependencyObject, object>> _automationHidden = new();

    /// <summary>
    /// .accessibilityHidden(true) hides a view and everything inside it from assistive technology,
    /// as in SwiftUI, and so does an opacity of 0: those elements get AccessibilityView.Raw
    /// (strata-637.8).
    /// </summary>
    private void SyncAccessibilityHidden()
    {
        var hidden = new HashSet<UIElement>();
        if (_store.RootHandle is ulong root) CollectHidden(root, inherited: false, hidden, depth: 0);

        foreach (var (element, parts) in _automationHidden.Where(e => !hidden.Contains(e.Key)).ToList())
        {
            foreach (var (part, own) in parts)
            {
                if (own == DependencyProperty.UnsetValue) part.ClearValue(AutomationProperties.AccessibilityViewProperty);
                else part.SetValue(AutomationProperties.AccessibilityViewProperty, own);
            }
            _automationHidden.Remove(element);
        }
        var added = hidden.Where(e => !_automationHidden.ContainsKey(e)).ToList();
        if (added.Count == 0) return;
        foreach (var element in added) _automationHidden[element] = new();
        HidePartsOf(added);
        // A control's own parts (a selector bar's items) are elements of their own to UI
        // Automation, and a new control only has them after its first layout.
        added[0].DispatcherQueue.TryEnqueue(Microsoft.UI.Dispatching.DispatcherQueuePriority.Low, () => HidePartsOf(added));
    }

    private void HidePartsOf(List<UIElement> elements)
    {
        var tracked = new HashSet<DependencyObject>(_elements.Values);
        foreach (var element in elements)
        {
            if (_automationHidden.TryGetValue(element, out var parts)) HideParts(element, element, parts, tracked, depth: 0);
        }
    }

    private static void HideParts(DependencyObject part, UIElement owner, Dictionary<DependencyObject, object> parts, HashSet<DependencyObject> tracked, int depth)
    {
        // A view inside has its own entry.
        if (depth > 64 || (!ReferenceEquals(part, owner) && tracked.Contains(part))) return;
        if (part is UIElement && !parts.ContainsKey(part))
        {
            parts[part] = part.ReadLocalValue(AutomationProperties.AccessibilityViewProperty);
            part.SetValue(AutomationProperties.AccessibilityViewProperty, AccessibilityView.Raw);
        }
        for (int i = 0, count = VisualTreeHelper.GetChildrenCount(part); i < count; i++)
        {
            HideParts(VisualTreeHelper.GetChild(part, i), owner, parts, tracked, depth + 1);
        }
    }

    // The names SyncButtonNames gave, to tell them from an app's own.
    private readonly System.Runtime.CompilerServices.ConditionalWeakTable<UIElement, string> _spokenNames = new();

    /// <summary>
    /// UI Automation names a button by its content only when that is a string. One whose label is
    /// built from views (an icon and a text, a card, a row) is named by the texts in it, as
    /// SwiftUI does, unless it has an .accessibilityLabel.
    /// </summary>
    private void SyncButtonNames()
    {
        foreach (var node in _store.Nodes.Values)
        {
            var isTap = node.Kind == "group" && node.GestureKind == "tap";
            var isToggle = node.Kind == "toggle" && string.IsNullOrEmpty(node.Title);
            if (!(isTap || isToggle || node.Kind is "button" or "navigationLink" or "link" or "menu") || node.SafeChildren.Count == 0) continue;
            if (!TryGetContentElement(node.Handle, out var element)) continue;
            if (element is Grid { Children: [TextBlock, ToggleSwitch toggleSwitch, ..] }) element = toggleSwitch;
            if (element is not (ToggleSwitch or Microsoft.UI.Xaml.Controls.Primitives.ToggleButton or Button or DropDownButton or HyperlinkButton or TepTapGestureHost)) continue;
            var current = AutomationProperties.GetName(element);
            var isOurs = _spokenNames.TryGetValue(element, out var given) && given == current;
            if (current.Length > 0 && !isOurs) continue;
            var words = new List<string>();
            if (isTap && FirstSpokenLabel(node, depth: 0) is { } label) words.Add(label); // its parts are read on their own
            else if (node.Kind != "menu") foreach (var child in node.SafeChildren) CollectSpokenText(child, words, depth: 0);
            else if (string.IsNullOrEmpty(node.Title) && node.SafeChildren.Count >= 2) CollectSpokenText(node.SafeChildren[^1], words, depth: 0); // its label; the rest are its items
            var name = string.Join(", ", words);
            if (name == current) continue;
            if (name.Length == 0) element.ClearValue(AutomationProperties.NameProperty);
            else AutomationProperties.SetName(element, name);
            _spokenNames.AddOrUpdate(element, name);
        }
    }

    /// <summary>The first .accessibilityLabel inside a view.</summary>
    private string? FirstSpokenLabel(TepWinUIWidgetNode view, int depth)
    {
        if (depth > 64) return null;
        foreach (var child in view.SafeChildren)
        {
            if (!_store.Nodes.TryGetValue(child, out var node) || node.AccessibilityHidden || node.Opacity <= 0) continue;
            if (!string.IsNullOrEmpty(node.AutomationName)) return node.AutomationName;
            if (FirstSpokenLabel(node, depth + 1) is { } inner) return inner;
        }
        return null;
    }

    private void CollectSpokenText(ulong handle, List<string> words, int depth)
    {
        if (depth > 64 || !_store.Nodes.TryGetValue(handle, out var node) || node.AccessibilityHidden || node.Opacity <= 0) return;
        if (!string.IsNullOrEmpty(node.AutomationName))
        {
            words.Add(node.AutomationName); // an .accessibilityLabel stands for the view and what is in it
            return;
        }
        if (node.Kind == "text" && !string.IsNullOrWhiteSpace(node.SpokenText)) words.Add(node.SpokenText);
        foreach (var child in node.SafeChildren) CollectSpokenText(child, words, depth + 1);
    }

    private void CollectHidden(ulong handle, bool inherited, HashSet<UIElement> hidden, int depth)
    {
        if (depth > 256 || !_store.Nodes.TryGetValue(handle, out var node)) return;
        var isHidden = inherited || node.AccessibilityHidden || node.Opacity <= 0;
        if (isHidden && _elements.TryGetValue(handle, out var element))
        {
            hidden.Add(element);
            var content = ContentElementOf(handle, element);
            if (!ReferenceEquals(content, element)) hidden.Add(content);
        }
        foreach (var child in node.SafeChildren) CollectHidden(child, isHidden || node.ReadsOnlyItsLabel, hidden, depth + 1);
    }
}
