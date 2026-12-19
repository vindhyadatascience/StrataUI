using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Automation;
using Microsoft.UI.Xaml.Automation.Peers;

namespace StrataWinUI.Host;

public sealed partial class StrataWinUIRenderer
{
    // Elements this pass has hidden from UI Automation, so showing them again restores them.
    private readonly HashSet<UIElement> _automationHidden = new();

    /// <summary>
    /// .accessibilityHidden(true) hides a view and everything inside it from assistive technology,
    /// as in SwiftUI: those elements get AccessibilityView.Raw (strata-637.8).
    /// </summary>
    private void SyncAccessibilityHidden()
    {
        var hidden = new HashSet<UIElement>();
        if (_store.RootHandle is ulong root) CollectHidden(root, inherited: false, hidden, depth: 0);

        foreach (var element in _automationHidden)
        {
            if (!hidden.Contains(element)) element.ClearValue(AutomationProperties.AccessibilityViewProperty);
        }
        foreach (var element in hidden)
        {
            AutomationProperties.SetAccessibilityView(element, AccessibilityView.Raw);
        }
        _automationHidden.Clear();
        _automationHidden.UnionWith(hidden);
    }

    private void CollectHidden(ulong handle, bool inherited, HashSet<UIElement> hidden, int depth)
    {
        if (depth > 256 || !_store.Nodes.TryGetValue(handle, out var node)) return;
        var isHidden = inherited || node.AccessibilityHidden;
        if (isHidden && _elements.TryGetValue(handle, out var element))
        {
            hidden.Add(element);
            var content = ContentElementOf(handle, element);
            if (!ReferenceEquals(content, element)) hidden.Add(content);
        }
        foreach (var child in node.SafeChildren) CollectHidden(child, isHidden, hidden, depth + 1);
    }
}
