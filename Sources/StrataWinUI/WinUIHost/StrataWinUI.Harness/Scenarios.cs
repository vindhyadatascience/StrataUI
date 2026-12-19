using System.Runtime.InteropServices;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Media;
using Microsoft.UI.Xaml.Controls.Primitives;

namespace StrataWinUI.Harness;

public sealed record Scenario(string Name, Func<ulong> CreateSession, Func<HarnessContext, Task> Check);

/// <summary>Swift sessions the harness can mount, each with the live checks it must pass.</summary>
public static class Scenarios
{
    [DllImport("StrataApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong strata_demo_create_winui_session();

    [DllImport("StrataApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong strata_demo_create_winui_layout_session();

    [DllImport("StrataApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong strata_demo_create_winui_showcase_session();

    private static readonly Dictionary<string, Scenario> All = new()
    {
        ["demo"] = new Scenario("demo", strata_demo_create_winui_session, CheckDemoAsync),
        ["layout"] = new Scenario("layout", strata_demo_create_winui_layout_session, CheckLayoutAsync),
        ["showcase"] = new Scenario("showcase", strata_demo_create_winui_showcase_session, CheckShowcaseAsync),
    };

    public static Scenario Get(string name) =>
        All.TryGetValue(name, out var s)
            ? s
            : throw new ArgumentException($"Unknown scenario '{name}'. Known: {string.Join(", ", All.Keys)}");

    /// <summary>StrataIntegrationDemoView (Examples/StrataNativeDemo).</summary>
    private static async Task CheckDemoAsync(HarnessContext ctx)
    {
        ctx.ExpectText("Count: 0");
        ctx.ExpectText("Increment");
        ctx.ExpectText("Search");
        ctx.Expect(ctx.Find<ComboBox>(_ => true) is { Items.Count: 3 }, "expected a ComboBox with 3 theme options");
        ctx.Expect(ctx.Find<ProgressBar>(_ => true) is { Value: 0 }, "expected a ProgressBar at value 0");

        // Every rendered control should have real size; a 0x0 control is a layout bug.
        foreach (var control in ctx.StrataElements().OfType<Control>())
        {
            ctx.Expect(control.ActualWidth > 0 && control.ActualHeight > 0,
                $"{control.GetType().Name} '{VisualTreeDump.TextOf(control)}' has zero size");
        }

        // SwiftUI VStack default alignment is center; TextField and linear ProgressView stretch.
        ctx.Expect(ctx.TextBlockWith("Count: 0")?.HorizontalAlignment == HorizontalAlignment.Center,
            "Text in a default VStack should be centered");
        ctx.Expect(ctx.Find<Button>(b => VisualTreeDump.TextOf(b) == "Increment")?.HorizontalAlignment == HorizontalAlignment.Center,
            "Button in a default VStack should be centered");
        ctx.Expect(ctx.Find<TextBox>(_ => true)?.HorizontalAlignment == HorizontalAlignment.Stretch,
            "TextField should stretch to the VStack width");
        ctx.Expect(ctx.Root.Margin.Left == 16 && ctx.Root.Margin.Top == 16, ".padding(16) should reach the root element");

        // Click Increment exactly as an assistive technology would; the Swift @State must round-trip.
        await ctx.InvokeButtonAsync("Increment");
        ctx.ExpectText("Count: 1");
        ctx.Expect(ctx.Find<ProgressBar>(_ => true) is { Value: 1 }, "expected ProgressBar to advance to 1 after Increment");
    }

    /// <summary>
    /// StrataShowcaseView (shared with the Android demo app): it must mount with every kind mapped
    /// (unmapped kinds fail the run via UnsupportedNodeRendered) and every control laid out.
    /// </summary>
    private static async Task CheckShowcaseAsync(HarnessContext ctx)
    {
        void ExpectLaidOut(string tab)
        {
            foreach (var control in ctx.StrataElements().OfType<Control>())
            {
                ctx.Expect(control.ActualWidth > 0 && control.ActualHeight > 0,
                    $"[{tab}] {control.GetType().Name} '{VisualTreeDump.TextOf(control)}' has zero size");
            }
        }

        ExpectLaidOut("Overview");
        ctx.ExpectText("Async: Ready"); // .task ran and its @State write re-rendered

        var navView = ctx.Find<NavigationView>(_ => true);
        ctx.Expect(navView is not null, "TabView should render as a Fluent NavigationView");
        ctx.Expect(navView?.PaneDisplayMode == NavigationViewPaneDisplayMode.Auto,
            $"Default Windows TabView should use sidebar-capable Auto mode, got {navView?.PaneDisplayMode}");
        ctx.Expect(navView?.MenuItems.Count == 3, $"Expected 3 showcase tabs, got {navView?.MenuItems.Count}");

        foreach (var tab in new[] { "Controls", "Graphics" })
        {
            await ctx.SelectNavigationItemAsync(tab);
            await Task.Delay(300);
            await ctx.CaptureAsync(tab.ToLowerInvariant());
            ExpectLaidOut(tab);
        }
        ctx.ExpectText("Shapes & Bitmap");
    }

    /// <summary>StrataLayoutDemoView: stack alignment, ZStack, onTapGesture, Menu.</summary>
    private static async Task CheckLayoutAsync(HarnessContext ctx)
    {
        HorizontalAlignment? H(string text) => ctx.StackChildOf(ctx.TextBlockWith(text))?.HorizontalAlignment;
        VerticalAlignment? V(string text) => ctx.StackChildOf(ctx.TextBlockWith(text))?.VerticalAlignment;

        ctx.Expect(H("Centered title") == HorizontalAlignment.Center, "default VStack child should be centered");
        ctx.Expect(H("Leading short") == HorizontalAlignment.Left, "VStack(alignment: .leading) child should be left-aligned");
        ctx.Expect(V("Top") == VerticalAlignment.Top, "HStack(alignment: .top) child should be top-aligned");
        ctx.Expect(H("Front") == HorizontalAlignment.Right && V("Front") == VerticalAlignment.Bottom,
            "ZStack(alignment: .bottomTrailing) child should sit bottom-right");
        ctx.Expect(ctx.TextBlockWith("Back layer text") is not null && ctx.TextBlockWith("Front") is not null,
            "both ZStack layers should be in the tree");

        // onTapGesture through UI Automation (as Narrator would activate it).
        var tapHost = ctx.Find<StrataWinUI.Host.StrataTapGestureHost>(_ => true);
        ctx.Expect(tapHost is not null, "onTapGesture should render a StrataTapGestureHost");
        if (tapHost is not null) await ctx.InvokeAsync(tapHost, "onTapGesture host");
        ctx.ExpectText("Taps: 1");

        // Menu: opens as a drop-down, items run their actions, the menu closes afterwards.
        ctx.Expect(ctx.Find<DropDownButton>(_ => true) is not null, "Menu should render as a DropDownButton");
        if (await ctx.ExpandAsync("Actions"))
        {
            await ctx.InvokePopupButtonAsync("Add 10");
            ctx.ExpectText("Taps: 11");
            ctx.Expect(!VisualTreeHelper.GetOpenPopupsForXamlRoot(ctx.Root.XamlRoot).Any(p => p.IsOpen && p.Child is FlyoutPresenter),
                "menu flyout should close after choosing an item");
        }
    }
}
