namespace TepWinUI.Core;

/// <summary>
/// The nodes that a batch changed, for what follows the whole of a list or sidebar: where nothing
/// changed, its native views can stay as they are.
/// </summary>
public sealed class ChangedNodes
{
    private readonly HashSet<ulong> _changed = new();
    private readonly HashSet<ulong> _unchanged = new();

    public void Add(ulong handle) => _changed.Add(handle);

    /// <summary>Whether the node itself was created, updated or given other children.</summary>
    public bool Has(ulong handle) => _changed.Contains(handle);

    /// <summary>
    /// Whether a node or anything in it was created, updated or given other children. If not, all of
    /// them are <see cref="IsKept"/> until <see cref="Clear"/>.
    /// </summary>
    public bool Within(ulong root, IReadOnlyDictionary<ulong, TepWinUIWidgetNode> nodes)
    {
        if (_unchanged.Contains(root) && !_changed.Contains(root)) return false;
        var seen = new List<ulong> { root };
        for (var next = 0; next < seen.Count; next++)
        {
            // A child without a node is one that is gone: its parent is about to hear of it.
            if (_changed.Contains(seen[next]) || !nodes.TryGetValue(seen[next], out var node)) return true;
            seen.AddRange(node.SafeChildren);
        }
        _unchanged.UnionWith(seen);
        return false;
    }

    /// <summary>Whether the node is in something that was found unchanged.</summary>
    public bool IsKept(ulong handle) => _unchanged.Contains(handle);

    public void Clear()
    {
        _changed.Clear();
        _unchanged.Clear();
    }
}
