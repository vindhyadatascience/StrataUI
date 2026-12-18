using StrataWinUI.Core;
using Xunit;

namespace StrataWinUI.Core.Tests;

public sealed class StrataWinUIStoreTests
{
    [Fact]
    public void AppliesCreateSetChildrenSetRootMinimalUpdateAndDestroy()
    {
        var store = new StrataWinUIStore();
        var createdCount = 0;
        var updatedHandles = new List<ulong>();
        ulong? lastRoot = null;

        store.NodeCreated += _ => createdCount++;
        store.NodeUpdated += node => updatedHandles.Add(node.Handle);
        store.RootChanged += root => lastRoot = root;

        const string initialBatch = """
        {
          "abiVersion": 1,
          "mutations": [
            {
              "op": "create",
              "handle": 1,
              "widget": {
                "kind": "vStack",
                "nativeControl": "StrataWinUI.StrataStackPanel(Vertical)",
                "spacing": 12.0,
                "padding": { "left": 16.0, "top": 16.0, "right": 16.0, "bottom": 16.0 }
              }
            },
            {
              "op": "create",
              "handle": 2,
              "widget": {
                "kind": "text",
                "nativeControl": "Microsoft.UI.Xaml.Controls.TextBlock",
                "text": "Count: 0",
                "fontSize": 28.0,
                "fluentFontWeight": "SemiBold",
                "fluentFontFamily": "Cascadia Mono",
                "foregroundHex": "#FF1A73F2"
              }
            },
            {
              "op": "create",
              "handle": 3,
              "widget": {
                "kind": "button",
                "nativeControl": "Microsoft.UI.Xaml.Controls.Button",
                "title": "Save",
                "fluentGlyph": "\uE710",
                "fluentButtonStyle": "AccentButtonStyle",
                "acceleratorKey": "s",
                "acceleratorModifiers": ["Control"],
                "tooltipText": "Save document",
                "automationName": "Save Button"
              }
            },
            {
              "op": "setChildren",
              "handle": 1,
              "children": [2, 3]
            },
            {
              "op": "setRoot",
              "handle": 1
            }
          ]
        }
        """;

        store.ApplyMutationBatchJson(initialBatch);

        Assert.Equal(3, createdCount);
        Assert.Equal(1UL, store.RootHandle);
        Assert.Equal(1UL, lastRoot);
        Assert.Equal(new ulong[] { 2, 3 }, store.Nodes[1].SafeChildren);

        var textNode = store.Nodes[2];
        Assert.Equal("Count: 0", textNode.Text);
        Assert.Equal("Cascadia Mono", textNode.FluentFontFamily);
        Assert.Equal("SemiBold", textNode.FluentFontWeight);
        Assert.Equal("#FF1A73F2", textNode.ForegroundHex);

        var buttonNode = store.Nodes[3];
        Assert.Equal("AccentButtonStyle", buttonNode.FluentButtonStyle);
        Assert.Equal("s", buttonNode.AcceleratorKey);
        Assert.Equal(new[] { "Control" }, buttonNode.AcceleratorModifiers);
        Assert.Equal("Save document", buttonNode.TooltipText);
        Assert.Equal("Save Button", buttonNode.AutomationName);

        // Apply minimal single-node update -> preserves parent children and fires single update event
        const string updateBatch = """
        {
          "abiVersion": 1,
          "mutations": [
            {
              "op": "update",
              "handle": 2,
              "widget": {
                "kind": "text",
                "nativeControl": "Microsoft.UI.Xaml.Controls.TextBlock",
                "text": "Count: 1"
              }
            }
          ]
        }
        """;

        store.ApplyMutationBatchJson(updateBatch);

        Assert.Single(updatedHandles);
        Assert.Equal(2UL, updatedHandles[0]);
        Assert.Equal("Count: 1", store.Nodes[2].Text);
        Assert.Equal(new ulong[] { 2, 3 }, store.Nodes[1].SafeChildren);

        // Destroy button and clear root
        const string teardownBatch = """
        {
          "abiVersion": 1,
          "mutations": [
            { "op": "destroy", "handle": 3 },
            { "op": "setRoot", "handle": null }
          ]
        }
        """;

        store.ApplyMutationBatchJson(teardownBatch);
        Assert.False(store.Nodes.ContainsKey(3));
        Assert.Null(store.RootHandle);
    }
}
