using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using TepWinUI.Core;

namespace TepWinUI.Host;

/// <summary>
/// One toolbar row per column. A view's <c>.toolbar</c> and those of the page inside it make one
/// toolbar in SwiftUI; here the outer one's row also shows the items of the inner ones. They go on
/// the inner side of its own, so what every page shares keeps its place at the edge.
/// </summary>
public sealed partial class TepWinUIRenderer
{
    // The item views each outer toolbar shows for inner ones, and the inner ones that gave them.
    private readonly Dictionary<ulong, List<UIElement>> _borrowedItems = new();
    private readonly HashSet<ulong> _lendingToolbars = new();

    /// <summary>Runs once per batch, before titles are placed in the rows.</summary>
    private void SyncPageToolbars()
    {
        var lending = new Dictionary<ulong, List<ulong>>();
        var inner = new HashSet<ulong>();
        foreach (var node in _store.Nodes.Values)
        {
            if (node.Kind != "toolbar" || !HasRowItems(node)) continue;
            var found = new List<ulong>();
            foreach (var child in node.SafeChildren)
            {
                if (_store.Nodes.TryGetValue(child, out var part) && part.ToolbarPlacement is null) FindPageToolbars(child, found, 0);
            }
            if (found.Count == 0) continue;
            lending[node.Handle] = found;
            inner.UnionWith(found);
        }
        // Only the outermost of a column takes items; a sheet's go to its footer (Sheets.cs).
        foreach (var handle in lending.Keys.Where(h => inner.Contains(h)).ToList()) lending.Remove(handle);
        foreach (var node in _store.Nodes.Values)
        {
            if (!IsPresentationKind(node.Kind)) continue;
            foreach (var root in node.SafeChildren.Skip(1)) RemovePresented(root, lending, 0);
        }

        // What is no longer lent goes: back to its own row, or away with its page.
        foreach (var outer in _borrowedItems.Keys.Where(h => !lending.ContainsKey(h)).ToList())
        {
            foreach (var element in _borrowedItems[outer]) TakeFromRow(ToolbarHostOf(outer), element);
            _borrowedItems.Remove(outer);
        }
        var lenders = lending.Values.SelectMany(l => l).ToHashSet();
        foreach (var handle in _lendingToolbars.Where(h => !lenders.Contains(h)).ToList())
        {
            _lendingToolbars.Remove(handle);
            if (_store.Nodes.TryGetValue(handle, out var node) && ToolbarHostOf(handle) is { } host) SetToolbarChildren(host, node.SafeChildren);
        }

        foreach (var (outer, inners) in lending)
        {
            if (ToolbarHostOf(outer) is not { } host) continue;
            var slots = ((Grid)host.Children[0]).Children.Cast<StackPanel>().ToArray();
            var items = new List<(StackPanel Slot, UIElement Element)>();
            foreach (var handle in inners)
            {
                _lendingToolbars.Add(handle);
                foreach (var child in _store.Nodes[handle].SafeChildren)
                {
                    if (_titleMenus.ContainsKey(child) || !_elements.TryGetValue(child, out var element) || !_store.Nodes.TryGetValue(child, out var item) ||
                        item.ToolbarPlacement is not { } placement) continue;
                    if (SlotFor(placement) is var slot && slot <= ToolbarSlot.Trailing) items.Add((slots[(int)slot], element));
                }
            }
            var kept = items.Select(i => i.Element).ToHashSet();
            foreach (var gone in _borrowedItems.GetValueOrDefault(outer)?.Where(e => !kept.Contains(e)) ?? []) TakeFromRow(host, gone);
            foreach (var handle in inners)
            {
                foreach (var element in kept) TakeFromRow(ToolbarHostOf(handle), element);
            }
            _borrowedItems[outer] = items.Select(i => i.Element).ToList();
            foreach (var slot in slots)
            {
                var mine = slot.Children.Where(c => !kept.Contains(c)).ToList();
                var theirs = items.Where(i => ReferenceEquals(i.Slot, slot)).Select(i => i.Element);
                SyncPanelChildren(slot, (ReferenceEquals(slot, slots[0]) ? mine.Concat(theirs) : theirs.Concat(mine)).ToList());
            }
            foreach (var handle in inners)
            {
                if (ToolbarHostOf(handle) is { } lender) HideEmptyToolbarBar(lender);
            }
        }
    }

    /// <summary>Not DetachFromParent: a row not yet on screen is not reported as its items' parent.</summary>
    private static void TakeFromRow(Grid? host, UIElement element)
    {
        if (host is null) return;
        foreach (var slot in ((Grid)host.Children[0]).Children.Cast<StackPanel>()) slot.Children.Remove(element);
    }

    /// <summary>Takes an item out of the row of an outer toolbar that shows it.</summary>
    private void TakeBack(UIElement element)
    {
        foreach (var (outer, items) in _borrowedItems)
        {
            if (items.Contains(element)) TakeFromRow(ToolbarHostOf(outer), element);
        }
    }

    private Grid? ToolbarHostOf(ulong handle) =>
        TryGetContentElement(handle, out var element) && element is Grid host && _toolbarHosts.TryGetValue(host, out _) ? host : null;

    private bool HasRowItems(TepWinUIWidgetNode toolbar) => toolbar.SafeChildren.Any(c =>
        !_titleMenus.ContainsKey(c) && _store.Nodes.TryGetValue(c, out var item) && item.ToolbarPlacement is { } placement && SlotFor(placement) <= ToolbarSlot.Trailing);

    /// <summary>The toolbars of the page in a column, as FindNavigationTitle finds its title.</summary>
    private void FindPageToolbars(ulong handle, List<ulong> found, int depth)
    {
        if (depth > 32 || !_store.Nodes.TryGetValue(handle, out var node) || node.Opacity <= 0) return;
        if (node.Kind is "navigationStack" or "navigationSplitView" or "tabView" or "list" or "table" or "menu") return;
        if (node.Kind == "toolbar" && HasRowItems(node)) found.Add(handle);
        var children = IsPresentationKind(node.Kind) ? node.SafeChildren.Take(1) : node.SafeChildren;
        foreach (var child in children)
        {
            if (_store.Nodes.TryGetValue(child, out var part) && part.ToolbarPlacement is null) FindPageToolbars(child, found, depth + 1);
        }
    }

    private void RemovePresented(ulong handle, Dictionary<ulong, List<ulong>> lending, int depth)
    {
        if (lending.Count == 0 || depth > 256 || !_store.Nodes.TryGetValue(handle, out var node)) return;
        lending.Remove(handle);
        foreach (var child in node.SafeChildren) RemovePresented(child, lending, depth + 1);
    }
}
