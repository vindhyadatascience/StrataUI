using TepWinUI.Core;
using Xunit;

namespace TepWinUI.Core.Tests;

public class TabOrderTests
{
    [Theory]
    [InlineData("a b c d", "a b c d", null, 0)]
    [InlineData("a b c d", "b c d a", "a", 3)]
    [InlineData("a b c d", "d a b c", "d", 0)]
    [InlineData("a b c d", "a c b d", "c", 1)]
    [InlineData("a b c d", "b a d c", null, 0)] // two moves are no drag
    [InlineData("a b c d", "a b c", null, 0)]
    [InlineData("a b", "a x", null, 0)]
    public void Moved_IsTheTabThatWasDragged(string before, string now, string? key, int index)
    {
        var moved = TabOrder.Moved(before.Split(' '), now.Split(' '));
        Assert.Equal(key, moved?.Key);
        Assert.Equal(index, moved?.Index ?? 0);
    }

    [Fact]
    public void WindowTabs_ComeFromTheWire()
    {
        var store = new TepWinUIStore();
        store.ApplyMutationBatchJson("""
        { "mutations": [
          { "op": "create", "handle": 1, "widget": { "kind": "group", "windowTabs": { "canAdd": true, "canMove": false, "selected": "b",
            "tabs": [ { "key": "a", "title": "A", "isClosable": false }, { "key": "b", "title": "B", "isClosable": true } ] } } },
          { "op": "create", "handle": 2, "widget": { "kind": "group" } }
        ] }
        """);
        var tabs = store.Nodes[1].WindowTabs!;
        Assert.Equal(new[] { new TepWinUIWindowTab("a", "A", false), new TepWinUIWindowTab("b", "B", true) }, tabs.Tabs);
        Assert.True(tabs is { Selected: "b", CanAdd: true, CanMove: false });
        Assert.Null(store.Nodes[2].WindowTabs);
    }
}
