using TepWinUI.Core;
using Xunit;

namespace TepWinUI.Core.Tests;

public sealed class TepWinUIStoreTests
{
    [Fact]
    public void ScrollIntoView_ReportsTheWidgetAndItsAnchor()
    {
        var store = new TepWinUIStore();
        var asked = new List<(ulong, double?, double?)>();
        store.ScrollRequested += (handle, x, y) => asked.Add((handle, x, y));
        store.ApplyMutationBatchJson("""
            { "abiVersion": 1, "mutations": [
                { "op": "scrollIntoView", "handle": 7, "anchorX": 0.5, "anchorY": 1 },
                { "op": "scrollIntoView", "handle": 8 }] }
            """);
        Assert.Equal(new (ulong, double?, double?)[] { (7, 0.5, 1), (8, null, null) }, asked);
    }

    [Fact]
    public void NativeViewData_FollowsTheSwiftView()
    {
        var store = new TepWinUIStore();
        store.ApplyMutationBatchJson("""
            { "abiVersion": 1, "mutations": [
                { "op": "create", "handle": 1, "widget": { "kind": "nativeHost", "nativeViewType": "Place", "nativeViewData": { "name": "Oslo", "zoom": "3" } } },
                { "op": "create", "handle": 2, "widget": { "kind": "nativeHost", "nativeViewType": "Place" } }] }
            """);
        Assert.Equal(new Dictionary<string, string> { ["name"] = "Oslo", ["zoom"] = "3" }, store.Nodes[1].SafeNativeViewData);
        Assert.Empty(store.Nodes[2].SafeNativeViewData);

        store.ApplyMutationBatchJson("""
            { "abiVersion": 1, "mutations": [
                { "op": "update", "handle": 1, "widget": { "kind": "nativeHost", "nativeViewType": "Place" } }] }
            """);
        Assert.Empty(store.Nodes[1].SafeNativeViewData);
    }

    [Fact]
    public void ScrollDisabled_IsRead()
    {
        var store = new TepWinUIStore();
        store.ApplyMutationBatchJson("""
            { "abiVersion": 1, "mutations": [
                { "op": "create", "handle": 1, "widget": { "kind": "scrollView" } },
                { "op": "create", "handle": 2, "widget": { "kind": "scrollView", "scrollDisabled": true } }] }
            """);
        Assert.False(store.Nodes[1].ScrollDisabled);
        Assert.True(store.Nodes[2].ScrollDisabled);
    }

    [Fact]
    public void ABatchWithoutMutationsRaisesNothing()
    {
        var store = new TepWinUIStore();
        int starting = 0, applied = 0;
        store.BatchStarting += () => starting++;
        store.BatchApplied += () => applied++;

        store.ApplyMutationBatchJson("""{ "abiVersion": 1, "mutations": [] }""");
        Assert.Equal((0, 0), (starting, applied));

        store.ApplyMutationBatchJson("""{ "abiVersion": 1, "mutations": [{ "op": "setRoot" }] }""");
        Assert.Equal((1, 1), (starting, applied));
    }

    [Fact]
    public void AppliesCreateSetChildrenSetRootMinimalUpdateAndDestroy()
    {
        var store = new TepWinUIStore();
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
                "nativeControl": "TepWinUI.TepStackPanel(Vertical)",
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

    [Fact]
    public void ParsesNavigationBackTabsGradientsBordersAccessibilityAndCanvasCommands()
    {
        var store = new TepWinUIStore();
        const string batch = """
        {
          "abiVersion": 1,
          "mutations": [
            {
              "op": "create",
              "handle": 10,
              "widget": {
                "kind": "navigationStack",
                "nativeControl": "Microsoft.UI.Xaml.Controls.Frame",
                "canGoBack": true,
                "navigationDepth": 2
              }
            },
            {
              "op": "create",
              "handle": 11,
              "widget": {
                "kind": "tabView",
                "nativeControl": "Microsoft.UI.Xaml.Controls.TabView",
                "options": ["Home", "Settings"],
                "tabGlyphs": ["\uE80F", "\uE713"],
                "tabViewStyle": "sidebarAdaptable",
                "selectedIndex": 1
              }
            },
            {
              "op": "create",
              "handle": 12,
              "widget": {
                "kind": "linearGradient",
                "nativeControl": "Microsoft.UI.Xaml.Media.LinearGradientBrush",
                "borderHex": "#FFFF8C1A",
                "borderWidth": 2.0,
                "accessibilityHint": "Hero banner",
                "accessibilityIdentifier": "hero.gradient",
                "gradientStops": [
                  { "colorHex": "#FF1A73F2", "location": 0.0 },
                  { "colorHex": "#FF994DD9", "location": 1.0 }
                ]
              }
            },
            {
              "op": "create",
              "handle": 13,
              "widget": {
                "kind": "canvas",
                "nativeControl": "Microsoft.UI.Xaml.Controls.Canvas",
                "canvasCommands": [
                  { "drawText": { "text": "Peak", "at": { "x": 10.0, "y": 20.0 }, "fontSize": 12.0 } }
                ]
              }
            }
          ]
        }
        """;

        store.ApplyMutationBatchJson(batch);

        Assert.True(store.Nodes[10].CanGoBack);
        Assert.Equal(2, store.Nodes[10].NavigationDepth);

        Assert.Equal(new[] { "Home", "Settings" }, store.Nodes[11].Options);
        Assert.Equal(2, store.Nodes[11].TabGlyphs?.Count);
        Assert.Equal("sidebarAdaptable", store.Nodes[11].TabViewStyle);
        Assert.Equal(1, store.Nodes[11].SelectedIndex);

        Assert.Equal("#FFFF8C1A", store.Nodes[12].BorderHex);
        Assert.Equal(2.0, store.Nodes[12].BorderWidth);
        Assert.Equal("Hero banner", store.Nodes[12].AccessibilityHint);
        Assert.Equal("hero.gradient", store.Nodes[12].AccessibilityIdentifier);
        Assert.Equal(2, store.Nodes[12].GradientStops?.Count);

        Assert.NotNull(store.Nodes[13].CanvasCommandsJson);
        Assert.Contains("Peak", store.Nodes[13].CanvasCommandsJson);
    }

    [Fact]
    public void ParsesFramesAlignmentsShapesBitmapsAndScrollAxes()
    {
        var store = new TepWinUIStore();
        const string batch = """
        {
          "abiVersion": 1,
          "mutations": [
            {
              "op": "create",
              "handle": 20,
              "widget": {
                "kind": "scrollView",
                "nativeControl": "Microsoft.UI.Xaml.Controls.ScrollViewer",
                "scrollAxes": "horizontal"
              }
            },
            {
              "op": "create",
              "handle": 21,
              "widget": {
                "kind": "text",
                "nativeControl": "Microsoft.UI.Xaml.Controls.TextBlock",
                "text": "Aligned",
                "minWidth": 50.0,
                "fillMaxWidth": true,
                "minHeight": 20.0,
                "maxHeight": 100.0,
                "horizontalAlignment": "trailing",
                "verticalAlignment": "top",
                "textAlignment": "trailing"
              }
            },
            {
              "op": "create",
              "handle": 22,
              "widget": {
                "kind": "shape",
                "nativeControl": "Microsoft.UI.Xaml.Controls.Border",
                "shapeKind": "roundedRectangle",
                "cornerRadius": 12.0,
                "fillHex": "#FF1A73F2",
                "strokeHex": "#FFFF8C1A",
                "strokeWidth": 3.0
              }
            },
            {
              "op": "create",
              "handle": 23,
              "widget": {
                "kind": "image",
                "nativeControl": "Microsoft.UI.Xaml.Controls.Image",
                "imageDataBase64": "iVBORw0KGgo="
              }
            }
          ]
        }
        """;

        store.ApplyMutationBatchJson(batch);

        Assert.Equal("horizontal", store.Nodes[20].ScrollAxes);

        var text = store.Nodes[21];
        Assert.Equal(50.0, text.MinWidth);
        Assert.True(text.FillMaxWidth);
        Assert.Equal(20.0, text.MinHeight);
        Assert.Equal(100.0, text.MaxHeight);
        Assert.Equal("trailing", text.HorizontalAlignment);
        Assert.Equal("top", text.VerticalAlignment);
        Assert.Equal("trailing", text.TextAlignment);

        var shape = store.Nodes[22];
        Assert.Equal("roundedRectangle", shape.ShapeKind);
        Assert.Equal(12.0, shape.CornerRadius);
        Assert.Equal("#FF1A73F2", shape.FillHex);
        Assert.Equal("#FFFF8C1A", shape.StrokeHex);
        Assert.Equal(3.0, shape.StrokeWidth);

        Assert.Equal("iVBORw0KGgo=", store.Nodes[23].ImageDataBase64);
    }

    [Fact]
    public void ParsesTextLineSpacing()
    {
        var store = new TepWinUIStore();
        const string batch = """
        {
          "abiVersion": 1,
          "mutations": [
            {
              "op": "create",
              "handle": 30,
              "widget": {
                "kind": "text",
                "nativeControl": "Microsoft.UI.Xaml.Controls.TextBlock",
                "text": "Spaced Copy",
                "fontSize": 16.0,
                "lineSpacing": 8.0
              }
            }
          ]
        }
        """;

        store.ApplyMutationBatchJson(batch);

        Assert.Equal(8.0, store.Nodes[30].LineSpacing);
    }

    [Fact]
    public void ParsesToggleStylesAndConfirmButtonRole()
    {
        var store = new TepWinUIStore();
        const string batch = """
        {
          "abiVersion": 1,
          "mutations": [
            {
              "op": "create",
              "handle": 31,
              "widget": {
                "kind": "toggle",
                "nativeControl": "Microsoft.UI.Xaml.Controls.CheckBox",
                "title": "Enable Telemetry",
                "isOn": true,
                "toggleStyle": "checkbox"
              }
            },
            {
              "op": "create",
              "handle": 32,
              "widget": {
                "kind": "toggle",
                "nativeControl": "Microsoft.UI.Xaml.Controls.Primitives.ToggleButton",
                "title": "Pinned",
                "isOn": false,
                "toggleStyle": "button"
              }
            },
            {
              "op": "create",
              "handle": 33,
              "widget": {
                "kind": "button",
                "nativeControl": "Microsoft.UI.Xaml.Controls.Button",
                "title": "Confirm",
                "buttonRole": "confirm",
                "fluentButtonStyle": "AccentButtonStyle"
              }
            }
          ]
        }
        """;

        store.ApplyMutationBatchJson(batch);

        Assert.Equal("checkbox", store.Nodes[31].ToggleStyle);
        Assert.Equal("button", store.Nodes[32].ToggleStyle);
        Assert.Equal("confirm", store.Nodes[33].ButtonRole);
        Assert.Equal("AccentButtonStyle", store.Nodes[33].FluentButtonStyle);
    }

    [Fact]
    public void ParsesSplitViewWindowSceneMatchedGeometryAndHostCommands()
    {
        var store = new TepWinUIStore();
        const string batch = """
        {
          "abiVersion": 1,
          "mutations": [
            {
              "op": "create",
              "handle": 40,
              "widget": {
                "kind": "navigationSplitView",
                "nativeControl": "Microsoft.UI.Xaml.Controls.NavigationView",
                "columnVisibility": "detailOnly",
                "sidebarWidth": 300.0
              }
            },
            {
              "op": "create",
              "handle": 41,
              "widget": {
                "kind": "sheet",
                "nativeControl": "Microsoft.UI.Xaml.Controls.ContentDialog",
                "title": "Settings",
                "isPresented": true,
                "windowSceneID": "__tepui_settings__",
                "matchedGeometryID": "ns-1:card"
              }
            }
          ]
        }
        """;

        store.ApplyMutationBatchJson(batch);

        Assert.Equal("detailOnly", store.Nodes[40].ColumnVisibility);
        Assert.Equal(300.0, store.Nodes[40].SidebarWidth);
        Assert.Equal("__tepui_settings__", store.Nodes[41].WindowSceneID);
        Assert.Equal("ns-1:card", store.Nodes[41].MatchedGeometryID);

        var openCmd = System.Text.Json.JsonSerializer.Deserialize<TepWinUIHostCommand>(
            """{"action":"open","id":"inspector","title":"Inspector","sessionID":7,"width":480,"height":360}""");
        Assert.NotNull(openCmd);
        Assert.Equal("open", openCmd!.Action);
        Assert.Equal("inspector", openCmd.Id);
        Assert.Equal(7UL, openCmd.SessionId);
        Assert.Equal(480.0, openCmd.Width);

        var urlCmd = System.Text.Json.JsonSerializer.Deserialize<TepWinUIHostCommand>(
            """{"action":"openURL","url":"https://example.com"}""");
        Assert.Equal("openURL", urlCmd!.Action);
        Assert.Equal("https://example.com", urlCmd.Url);

        var clipCmd = System.Text.Json.JsonSerializer.Deserialize<TepWinUIHostCommand>(
            """{"action":"copyClipboard","clipboardText":"hello"}""");
        Assert.Equal("copyClipboard", clipCmd!.Action);
        Assert.Equal("hello", clipCmd.ClipboardText);
    }

    [Fact]
    public void TextRuns_WithASymbol_AreReadOutWithoutItsStandIn()
    {
        var store = new TepWinUIStore();
        store.ApplyMutationBatchJson("""
        { "mutations": [
          { "op": "create", "handle": 1, "widget": { "kind": "text", "text": "\u2022 Saved", "textRuns": [
            { "text": "\u2022", "fluentIcon": "f:S", "fluentGlyph": "G" }, { "text": " Saved" } ] } },
          { "op": "create", "handle": 2, "widget": { "kind": "text", "text": "\u2022", "textRuns": [
            { "text": "\u2022", "fluentGlyph": "G" } ] } },
          { "op": "create", "handle": 3, "widget": { "kind": "text", "text": "\u2022 plain", "textRuns": [ { "text": "\u2022 " }, { "text": "plain" } ] } }
        ] }
        """);

        var runs = store.Nodes[1].TextRuns!;
        Assert.Equal(("f:S", "G", true), (runs[0].FluentIcon, runs[0].FluentGlyph, runs[0].IsSymbol));
        Assert.False(runs[1].IsSymbol);
        Assert.Equal("Saved", store.Nodes[1].SpokenText);
        Assert.Equal("\u2022", store.Nodes[2].SpokenText);
        Assert.Equal("\u2022 plain", store.Nodes[3].SpokenText);
    }

    [Fact]
    public void TextRuns_KeepTheirOrderAndStyles_AndAreAbsentForOneStyle()
    {
        var store = new TepWinUIStore();
        store.ApplyMutationBatchJson("""
        { "mutations": [
          { "op": "create", "handle": 1, "widget": { "kind": "text", "text": "a bold link", "textRuns": [
            { "text": "a " },
            { "text": "bold ", "fluentFontWeight": "Bold", "isItalic": true, "fontSize": 20, "tracking": 1.5 },
            { "text": "link", "link": "https://example.com", "isUnderlined": true, "backgroundHex": "#FFFFFF00" } ] } },
          { "op": "create", "handle": 2, "widget": { "kind": "text", "text": "plain" } }
        ] }
        """);

        var runs = store.Nodes[1].TextRuns!;
        Assert.Equal(new[] { "a ", "bold ", "link" }, runs.Select(r => r.Text));
        Assert.Equal(new TepWinUITextRun("a "), runs[0]);
        Assert.Equal(new TepWinUITextRun("bold ", 20, "Bold", true, Tracking: 1.5), runs[1]);
        Assert.Equal(new TepWinUITextRun("link", BackgroundHex: "#FFFFFF00", IsUnderlined: true, Link: "https://example.com"), runs[2]);
        Assert.Null(store.Nodes[2].TextRuns);
    }
}
