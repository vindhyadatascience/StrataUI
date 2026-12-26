using TepWinUI.Core;
using Xunit;

namespace TepWinUI.Core.Tests;

public sealed class ChangedNodesTests
{
    // Two lists, 2 with the rows 3 and 4 (which holds 5), and 6 with the row 7.
    private const string Tree = """
        { "abiVersion": 1, "mutations": [
            { "op": "create", "handle": 1, "widget": { "kind": "vStack" } },
            { "op": "create", "handle": 2, "widget": { "kind": "list" } },
            { "op": "create", "handle": 3, "widget": { "kind": "text", "text": "a" } },
            { "op": "create", "handle": 4, "widget": { "kind": "group" } },
            { "op": "create", "handle": 5, "widget": { "kind": "text", "text": "b" } },
            { "op": "create", "handle": 6, "widget": { "kind": "list" } },
            { "op": "create", "handle": 7, "widget": { "kind": "text", "text": "c" } },
            { "op": "setChildren", "handle": 1, "children": [2, 6] },
            { "op": "setChildren", "handle": 2, "children": [3, 4] },
            { "op": "setChildren", "handle": 4, "children": [5] },
            { "op": "setChildren", "handle": 6, "children": [7] }] }
        """;

    private static (TepWinUIStore Store, ChangedNodes Changed) Shown()
    {
        var store = new TepWinUIStore();
        var changed = new ChangedNodes();
        store.NodeCreated += node => changed.Add(node.Handle);
        store.NodeUpdated += node => changed.Add(node.Handle);
        store.ChildrenChanged += (handle, _) => changed.Add(handle);
        store.ApplyMutationBatchJson(Tree);
        return (store, changed);
    }

    [Fact]
    public void NewNodes_AreChanged_UntilTheBatchIsDone()
    {
        var (store, changed) = Shown();
        Assert.True(changed.Within(2, store.Nodes));
        Assert.False(changed.IsKept(3));
        changed.Clear();
        Assert.False(changed.Within(2, store.Nodes));
        Assert.True(changed.IsKept(5));
        Assert.False(changed.IsKept(7)); // nobody asked about its list
    }

    [Theory]
    [InlineData("""{ "op": "update", "handle": 5, "widget": { "kind": "text", "text": "B" } }""")]
    [InlineData("""{ "op": "setChildren", "handle": 4, "children": [] }""")]
    [InlineData("""{ "op": "update", "handle": 2, "widget": { "kind": "list", "listStyle": "sidebar" } }""")]
    public void AChangeAtAnyDepth_ChangesThatListOnly(string mutation)
    {
        var (store, changed) = Shown();
        changed.Clear();
        store.ApplyMutationBatchJson($$"""{ "abiVersion": 1, "mutations": [{{mutation}}] }""");
        Assert.True(changed.Within(2, store.Nodes));
        Assert.False(changed.Within(6, store.Nodes));
        Assert.True(changed.IsKept(7));
        Assert.False(changed.IsKept(3)); // the whole list is done again
        Assert.True(changed.Within(1, store.Nodes));
    }

    [Fact]
    public void WhatIsKept_DoesNotOutlastTheBatch()
    {
        var (store, changed) = Shown();
        changed.Clear();
        Assert.False(changed.Within(2, store.Nodes));
        changed.Clear();
        Assert.False(changed.IsKept(3));
    }
}
