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

    [DllImport("StrataApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong strata_demo_create_winui_spacer_session();

    [DllImport("StrataApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong strata_demo_create_winui_presentation_session();

    private static readonly Dictionary<string, Scenario> All = new()
    {
        ["demo"] = new Scenario("demo", strata_demo_create_winui_session, CheckDemoAsync),
        ["layout"] = new Scenario("layout", strata_demo_create_winui_layout_session, CheckLayoutAsync),
        ["showcase"] = new Scenario("showcase", strata_demo_create_winui_showcase_session, CheckShowcaseAsync),
        ["spacer"] = new Scenario("spacer", strata_demo_create_winui_spacer_session, CheckSpacerAsync),
        ["presentation"] = new Scenario("presentation", strata_demo_create_winui_presentation_session, CheckPresentationAsync),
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

        foreach (var tab in new[] { "Controls", "Graphics" })
        {
            await ctx.InvokeButtonAsync(tab);
            await Task.Delay(300);
            await ctx.CaptureAsync(tab.ToLowerInvariant());
            ExpectLaidOut(tab);
        }
        ctx.ExpectText("Shapes & Bitmap");
    }

    /// <summary>
    /// StrataPresentationDemoView: alert, confirmationDialog, sheet and popover show as a
    /// ContentDialog / Flyout (not inline), their buttons run Swift actions, and native dismissal
    /// (Escape, light dismiss) flips the Swift binding back (docs/conformance/presentations.md).
    /// </summary>
    private static async Task CheckPresentationAsync(HarnessContext ctx)
    {
        // present.*: nothing presented is rendered inline in the window.
        foreach (var text in new[] { "Delete item?", "Sheet body", "Popover body", "Choose a color" })
        {
            ctx.Expect(!ctx.HasText(text), $"'{text}' should not be in the window before it is presented");
        }

        // present.alert.actions: title, message, role-mapped buttons; the action runs and dismisses.
        await ctx.InvokeButtonAsync("Show Alert");
        await Task.Delay(500);
        var alert = ctx.OpenDialog();
        ctx.Expect(alert is not null, "alert: a ContentDialog should open");
        if (alert is not null)
        {
            ctx.Expect(alert.Title as string == "Delete item?", $"alert: title should be 'Delete item?' (was '{alert.Title}')");
            ctx.Expect(ctx.PopupHasText("This cannot be undone."), "alert: message should show");
            ctx.Expect(alert.PrimaryButtonText == "Delete" && alert.CloseButtonText == "Cancel",
                $"alert: buttons should be Delete / Cancel (were '{alert.PrimaryButtonText}' / '{alert.CloseButtonText}')");
            ctx.Expect(alert.DefaultButton == ContentDialogButton.None, "alert: a destructive action should not be the default button");
            await ctx.CaptureAsync("alert");
            await ctx.InvokePopupButtonAsync("Delete");
            await Task.Delay(500);
            ctx.ExpectText("Status: deleted");
            ctx.Expect(ctx.OpenDialog() is null, "alert: should close after its action");
        }

        // present.alert.escape: Escape closes the alert without running an action, and it can reopen.
        await ctx.InvokeButtonAsync("Show Alert");
        await Task.Delay(500);
        ctx.OpenDialog()?.Hide();
        await Task.Delay(500);
        ctx.ExpectText("Status: deleted");
        await ctx.InvokeButtonAsync("Show Alert");
        await Task.Delay(500);
        ctx.Expect(ctx.OpenDialog() is not null, "alert: should reopen after an Escape dismissal (binding was reset)");
        await ctx.InvokePopupButtonAsync("Cancel");
        await Task.Delay(500);
        ctx.ExpectText("Status: kept");

        // present.confirmation.many-choices: more than two actions become a column of buttons.
        await ctx.InvokeButtonAsync("Pick Color");
        await Task.Delay(500);
        var dialog = ctx.OpenDialog();
        ctx.Expect(dialog?.Title as string == "Choose a color", "confirmationDialog: should open titled 'Choose a color'");
        ctx.Expect(dialog?.CloseButtonText == "Cancel", "confirmationDialog: Cancel should be the close button");
        await ctx.CaptureAsync("confirmation");
        await ctx.InvokePopupButtonAsync("Green");
        await Task.Delay(500);
        ctx.ExpectText("Status: Green");
        ctx.Expect(ctx.OpenDialog() is null, "confirmationDialog: should close after a choice");

        // present.sheet.dismiss: content shows; dismiss() and Escape both close it and run onDismiss.
        await ctx.InvokeButtonAsync("Show Sheet");
        await Task.Delay(500);
        ctx.Expect(ctx.OpenDialog() is not null && ctx.PopupHasText("Sheet body"), "sheet: should open showing 'Sheet body'");
        await ctx.CaptureAsync("sheet");
        await ctx.InvokePopupButtonAsync("Done");
        await Task.Delay(500);
        ctx.Expect(ctx.OpenDialog() is null, "sheet: dismiss() should close it");
        ctx.ExpectText("Sheet dismissals: 1");
        await ctx.InvokeButtonAsync("Show Sheet");
        await Task.Delay(500);
        ctx.OpenDialog()?.Hide(); // as Escape does
        await Task.Delay(500);
        ctx.ExpectText("Sheet dismissals: 2");

        // present.popover.anchor: a flyout next to its button; light dismiss resets the binding.
        await ctx.InvokeButtonAsync("Show Popover");
        await Task.Delay(500);
        ctx.ExpectText("Popover: open");
        ctx.Expect(ctx.PopupHasText("Popover body") && !ctx.HasText("Popover body"), "popover: body should show in a flyout");
        await ctx.CaptureAsync("popover");
        await ctx.LightDismissAsync();
        ctx.ExpectText("Popover: closed");
    }

    /// <summary>
    /// StrataSpacerDemoView: main-axis layout cases (docs/Conformance.md, layout.*), checked by
    /// measuring where elements actually land in the window.
    /// </summary>
    private static Task CheckSpacerAsync(HarnessContext ctx)
    {
        const double tolerance = 2;
        var root = ctx.Root;
        // .padding(16) is the root's Margin; ActualWidth and these bounds are already inside it.
        var contentRight = root.ActualWidth;

        // layout.spacer.push-trailing: Spacer pushes the trailing text to the row's end.
        if (ctx.BoundsOfText("Leading") is { } leading && ctx.BoundsOfText("Trailing") is { } trailing)
        {
            ctx.Expect(leading.Left < tolerance, $"push-trailing: 'Leading' should start at the row start (x={leading.Left:F0})");
            ctx.Expect(Math.Abs(trailing.Right - contentRight) <= tolerance,
                $"push-trailing: 'Trailing' should end at the row end {contentRight:F0} (right={trailing.Right:F0})");
        }
        else ctx.Expect(false, "push-trailing: texts missing");

        // layout.spacer.center-between: two Spacers center the text.
        if (ctx.BoundsOfText("Centered by spacers") is { } centered)
        {
            var mid = (centered.Left + centered.Right) / 2;
            ctx.Expect(Math.Abs(mid - contentRight / 2) <= tolerance,
                $"center-between: text center {mid:F0} should be the row center {contentRight / 2:F0}");
        }
        else ctx.Expect(false, "center-between: text missing");

        // layout.flexible.textfield-fills-row: the TextField takes the rest of the row.
        if (ctx.Find<TextBox>(_ => true) is { } field && ctx.BoundsOfText("Name") is { } label)
        {
            var b = ctx.BoundsOf(field);
            ctx.Expect(b.Left > label.Right && Math.Abs(b.Right - contentRight) <= tolerance,
                $"textfield-fills-row: field should span from after 'Name' to the row end (x {b.Left:F0}..{b.Right:F0})");
        }
        else ctx.Expect(false, "textfield-fills-row: field missing");

        // layout.flexible.equal-max-width: two maxWidth: .infinity buttons split the row equally.
        var halves = ctx.All().OfType<Button>().Where(x => VisualTreeDump.TextOf(x) is "Half A" or "Half B").ToList();
        if (halves.Count == 2)
        {
            var (a, b) = (ctx.BoundsOf(halves[0]), ctx.BoundsOf(halves[1]));
            ctx.Expect(Math.Abs(a.Width - b.Width) <= tolerance && a.Width + b.Width > contentRight * 0.9,
                $"equal-max-width: buttons should split the row equally (widths {a.Width:F0}, {b.Width:F0} of {contentRight:F0})");
        }
        else ctx.Expect(false, "equal-max-width: buttons missing");

        // layout.spacer.min-length: a cramped 160-wide row keeps the Spacer's 40pt minimum gap,
        // keeps 'B' inside the row, and wraps the long label instead of overflowing.
        if (ctx.BoundsOfText("Cramped label that is wide") is { } cramped && ctx.BoundsOfText("B") is { } bText)
        {
            ctx.Expect(bText.Left - cramped.Right >= 40 - tolerance,
                $"min-length: gap before 'B' should be at least 40 (was {bText.Left - cramped.Right:F0})");
            ctx.Expect(bText.Right - cramped.Left <= 160 + tolerance,
                $"min-length: the row should fit its 160 frame (spans {bText.Right - cramped.Left:F0})");
            ctx.Expect(cramped.Height > bText.Height * 1.5,
                $"min-length: the cramped label should wrap (height {cramped.Height:F0} vs one line {bText.Height:F0})");
        }
        else ctx.Expect(false, "min-length: texts missing");

        // layout.spacer.push-footer: in a 160-tall VStack, the Spacer pushes 'Footer' to the bottom.
        if (ctx.BoundsOfText("Top") is { } top && ctx.BoundsOfText("Footer") is { } footer)
        {
            ctx.Expect(Math.Abs(footer.Bottom - top.Top - 160) <= tolerance,
                $"push-footer: 'Footer' should end 160 below 'Top' starts (was {footer.Bottom - top.Top:F0})");
        }
        else ctx.Expect(false, "push-footer: texts missing");

        return Task.CompletedTask;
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
