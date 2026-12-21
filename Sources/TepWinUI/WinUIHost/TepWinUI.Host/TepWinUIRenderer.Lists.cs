using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Media;
using TepWinUI.Core;

namespace TepWinUI.Host;

public sealed partial class TepWinUIRenderer
{
    // Wrappers a List row can sit in (ForEach flattens into its parent).
    private static readonly HashSet<string> ListRowWrapperKinds = new() { "group", "section", "contextMenu", "swipeActions" };

    /// <summary>
    /// SwiftUI List rows span the list's width with leading content; a tappable row
    /// (Button / NavigationLink) is not drawn as a bordered push button, and the selected
    /// row is highlighted. Runs once per batch, after children have landed.
    /// </summary>
    private void SyncListRows()
    {
        foreach (var node in _store.Nodes.Values)
        {
            if (node.Kind != "list") continue;
            if (TryGetContentElement(node.Handle, out var list) && list is Panel panel) ApplyListStyle(node, panel);
            StyleListRows(node, depth: 0);
        }
    }

    private void StyleListRows(TepWinUIWidgetNode container, int depth)
    {
        if (depth > 8) return;
        foreach (var childHandle in container.SafeChildren)
        {
            if (!_store.Nodes.TryGetValue(childHandle, out var child) ||
                !_elements.TryGetValue(childHandle, out var element)) continue;
            if (ListRowWrapperKinds.Contains(child.Kind))
            {
                StyleListRows(child, depth + 1);
                continue;
            }
            if (element is not FrameworkElement row) continue;
            row.HorizontalAlignment = HorizontalAlignment.Stretch;
            // A wrapped row (background, badge) keeps its content leading, as rows do.
            if (ContentElementOf(childHandle, row) is FrameworkElement inner && !ReferenceEquals(inner, row) && !child.FillMaxWidth)
                inner.HorizontalAlignment = HorizontalAlignment.Left;
            if (row is Button button && child.Kind is "navigationLink" or "button")
            {
                button.HorizontalContentAlignment = HorizontalAlignment.Left;
                button.Padding = new Thickness(12, 8, 12, 8);
                button.BorderThickness = new Thickness(0);
                button.CornerRadius = new CornerRadius(4);
                button.Background = child.IsSelected
                    ? ThemeBrush("SubtleFillColorSecondaryBrush")
                    : new SolidColorBrush(Microsoft.UI.Colors.Transparent);
                Microsoft.UI.Xaml.Automation.AutomationProperties.SetItemStatus(button, child.IsSelected ? "selected" : "");
            }
        }
    }
}
