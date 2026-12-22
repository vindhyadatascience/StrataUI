using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Automation;
using Microsoft.UI.Xaml.Automation.Peers;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Media;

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
