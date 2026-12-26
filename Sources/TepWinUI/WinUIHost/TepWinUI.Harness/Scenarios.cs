using System.Diagnostics;
using System.Runtime.InteropServices;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Automation.Peers;
using Microsoft.UI.Xaml.Automation.Provider;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Documents;
using Microsoft.UI.Xaml.Media;
using Microsoft.UI.Xaml.Controls.Primitives;
using TepWinUI.Core;
using TepWinUI.Host;
using Windows.ApplicationModel.DataTransfer;

namespace TepWinUI.Harness;

public sealed record Scenario(string Name, Func<ulong> CreateSession, Func<HarnessContext, Task> Check);

/// <summary>Swift sessions the harness can mount, each with the live checks it must pass.</summary>
public static class Scenarios
{
    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_session();

    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_layout_session();

    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_showcase_session();

    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_spacer_session();

    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_presentation_session();

    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_grid_session();

    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_search_session();

    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_split_session();

    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_navigation_session();

    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_theme_session();

    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_unavailable_session();

    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_decor_session();

    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_symbols_session();

    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_toolbar_session();

    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_a11y_session();

    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_commands_session();

    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_styles_session();
    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_motion_session();
    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_table_session();
    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_controls_session();
    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_drawing_session();
    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_gestures_session();
    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_stateflow_session();
    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_containers_session();
    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_scenes_session();
    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_longlists_session();
    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_longtitle_session();
    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_changes_session();
    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_layoutlabels_session();
    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_styledtext_session();
    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_tabsidebar_session();
    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_titlemenu_session();
    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_searchbutton_session();
    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_inspector_session();
    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_textpictures_session();
    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_dialogs_session();

    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_windows_session();

    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_firstwindow_session();

    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_windowvalues_session();

    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_appservices_session();

    [DllImport("kernel32.dll")]
    private static extern uint SetThreadExecutionState(uint state);
    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_resize_session();
    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_form_session();
    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_scrollto_session();
    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_scrollanchors_session();
    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_scrollstops_session();
    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_nativepage_session();
    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_sidebar_session();
    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_vector_session();
    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_pointer_session();
    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_windowtoolbar_session();

    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_files_session();
    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_clipboard_session();
    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_canvas_session();
    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_searchsuggestions_session();
    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_textediting_session();
    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_textsuggestions_session();

    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_undo_session();

    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_aspectratio_session();

    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_spokenactions_session();

    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_scenephase_session();

    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_pages_session();

    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_movingrows_session();

    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_dragitems_session();
    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_rowdrops_session();

    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_sliders_session();

    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_fixedsize_session();

    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_stackframes_session();

    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_paddedframes_session();

    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_overlaysizes_session();
    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_paint_session();
    [DllImport("user32.dll")]
    private static extern bool SetWindowPos(nint window, nint after, int x, int y, int width, int height, uint flags);
    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_short_sections_session();

    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_kept_rows_session();
    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_menus_when_opened_session();
    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_lost_focus_session();
    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_canvas_layers_session();
    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_many_pictures_session();
    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_canvas_pictures_session();
    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_windowtabs_session();

    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_spacerpriority_session();

    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_positions_session();

    [DllImport("TepApp", CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_demo_create_winui_moved_session();

    private static readonly Dictionary<string, Scenario> All = new()
    {
        ["demo"] = new Scenario("demo", tepui_demo_create_winui_session, CheckDemoAsync),
        ["layout"] = new Scenario("layout", tepui_demo_create_winui_layout_session, CheckLayoutAsync),
        ["showcase"] = new Scenario("showcase", tepui_demo_create_winui_showcase_session, CheckShowcaseAsync),
        ["spacer"] = new Scenario("spacer", tepui_demo_create_winui_spacer_session, CheckSpacerAsync),
        ["grid"] = new Scenario("grid", tepui_demo_create_winui_grid_session, CheckGridAsync),
        ["search"] = new Scenario("search", tepui_demo_create_winui_search_session, CheckSearchAsync),
        ["sidebar"] = new Scenario("sidebar", tepui_demo_create_winui_sidebar_session, CheckSidebarAsync),
        ["vector"] = new Scenario("vector", () => { WriteStyledVector(); return tepui_demo_create_winui_vector_session(); }, CheckVectorAsync),
        ["windowtoolbar"] = new Scenario("windowtoolbar", tepui_demo_create_winui_windowtoolbar_session, CheckWindowToolbarAsync),
        ["split"] = new Scenario("split", tepui_demo_create_winui_split_session, CheckSplitAsync),
        ["navigation"] = new Scenario("navigation", tepui_demo_create_winui_navigation_session, CheckNavigationAsync),
        ["theme"] = new Scenario("theme", tepui_demo_create_winui_theme_session, CheckThemeAsync),
        ["unavailable"] = new Scenario("unavailable", tepui_demo_create_winui_unavailable_session, CheckContentUnavailableAsync),
        ["decor"] = new Scenario("decor", tepui_demo_create_winui_decor_session, CheckDecorationsAsync),
        ["symbols"] = new Scenario("symbols", tepui_demo_create_winui_symbols_session, CheckSymbolsAsync),
        ["toolbar"] = new Scenario("toolbar", tepui_demo_create_winui_toolbar_session, CheckToolbarAsync),
        ["a11y"] = new Scenario("a11y", tepui_demo_create_winui_a11y_session, CheckAccessibilityAsync),
        ["commands"] = new Scenario("commands", tepui_demo_create_winui_commands_session, CheckCommandsAsync),
        ["styles"] = new Scenario("styles", () => { WriteSampleImage(); return tepui_demo_create_winui_styles_session(); }, CheckStylesAsync),
        ["table"] = new Scenario("table", tepui_demo_create_winui_table_session, CheckTableAsync),
        ["motion"] = new Scenario("motion", tepui_demo_create_winui_motion_session, CheckMotionAsync),
        ["presentation"] = new Scenario("presentation", tepui_demo_create_winui_presentation_session, CheckPresentationAsync),
        ["controls"] = new Scenario("controls", tepui_demo_create_winui_controls_session, CheckControlsAsync),
        ["pointer"] = new Scenario("pointer", tepui_demo_create_winui_pointer_session, CheckPointerAsync),
        ["drawing"] = new Scenario("drawing", tepui_demo_create_winui_drawing_session, CheckDrawingAsync),
        ["gestures"] = new Scenario("gestures", tepui_demo_create_winui_gestures_session, CheckGesturesAsync),
        ["stateflow"] = new Scenario("stateflow", tepui_demo_create_winui_stateflow_session, CheckStateFlowAsync),
        ["containers"] = new Scenario("containers", tepui_demo_create_winui_containers_session, CheckContainersAsync),
        ["scrollto"] = new Scenario("scrollto", tepui_demo_create_winui_scrollto_session, CheckScrollToAsync),
        ["scrollanchors"] = new Scenario("scrollanchors", tepui_demo_create_winui_scrollanchors_session, CheckScrollAnchorsAsync),
        ["scrollstops"] = new Scenario("scrollstops", tepui_demo_create_winui_scrollstops_session, CheckScrollStopsAsync),
        ["nativepage"] = new Scenario("nativepage", tepui_demo_create_winui_nativepage_session, CheckNativePageAsync),
        ["form"] = new Scenario("form", tepui_demo_create_winui_form_session, CheckFormAsync),
        ["layoutlabels"] = new Scenario("layoutlabels", tepui_demo_create_winui_layoutlabels_session, CheckLayoutLabelsAsync),
        ["windows"] = new Scenario("windows", tepui_demo_create_winui_windows_session, CheckWindowsAsync),
        ["firstwindow"] = new Scenario("firstwindow", tepui_demo_create_winui_firstwindow_session, CheckFirstWindowAsync),
        ["windowvalues"] = new Scenario("windowvalues", tepui_demo_create_winui_windowvalues_session, CheckWindowValuesAsync),
        ["dialogs"] = new Scenario("dialogs", tepui_demo_create_winui_dialogs_session, CheckDialogsAsync),
        ["appservices"] = new Scenario("appservices", tepui_demo_create_winui_appservices_session, CheckAppServicesAsync),
        ["styledtext"] = new Scenario("styledtext", tepui_demo_create_winui_styledtext_session, CheckStyledTextAsync),
        ["tabsidebar"] = new Scenario("tabsidebar", tepui_demo_create_winui_tabsidebar_session, CheckTabSidebarAsync),
        ["titlemenu"] = new Scenario("titlemenu", tepui_demo_create_winui_titlemenu_session, CheckTitleMenuAsync),
        ["searchbutton"] = new Scenario("searchbutton", tepui_demo_create_winui_searchbutton_session, CheckSearchButtonAsync),
        ["inspector"] = new Scenario("inspector", tepui_demo_create_winui_inspector_session, CheckInspectorAsync),
        ["textpictures"] = new Scenario("textpictures", tepui_demo_create_winui_textpictures_session, CheckTextPicturesAsync),
        ["resize"] = new Scenario("resize", tepui_demo_create_winui_resize_session, CheckResizeAsync),
        ["changes"] = new Scenario("changes", tepui_demo_create_winui_changes_session, CheckChangesAsync),
        ["longtitle"] = new Scenario("longtitle", tepui_demo_create_winui_longtitle_session, CheckLongTitleAsync),
        ["longlists"] = new Scenario("longlists", tepui_demo_create_winui_longlists_session, CheckLongListsAsync),
        ["scenes"] = new Scenario("scenes", tepui_demo_create_winui_scenes_session, CheckScenesAsync),
        ["textediting"] = new Scenario("textediting", tepui_demo_create_winui_textediting_session, CheckTextEditingAsync),
        ["textsuggestions"] = new Scenario("textsuggestions", tepui_demo_create_winui_textsuggestions_session, CheckTextSuggestionsAsync),
        ["suggestionkeys"] = new Scenario("suggestionkeys", tepui_demo_create_winui_textsuggestions_session, CheckSuggestionKeysAsync),
        ["searchsuggestions"] = new Scenario("searchsuggestions", tepui_demo_create_winui_searchsuggestions_session, CheckSearchSuggestionsAsync),
        ["undokeys"] = new Scenario("undokeys", tepui_demo_create_winui_undo_session, CheckUndoKeysAsync),
        ["canvas"] = new Scenario("canvas", () => { WriteStyledVector(); return tepui_demo_create_winui_canvas_session(); }, CheckCanvasAsync),
        ["manypictures"] = new Scenario("manypictures", () => { WriteManyPictures(); return tepui_demo_create_winui_many_pictures_session(); }, CheckManyPicturesAsync),
        ["canvaslayers"] = new Scenario("canvaslayers", tepui_demo_create_winui_canvas_layers_session, CheckCanvasLayersAsync),
        ["canvaspictures"] = new Scenario("canvaspictures", () => { WriteStyledVector(); WritePixels(); return tepui_demo_create_winui_canvas_pictures_session(); }, CheckCanvasPicturesAsync),
        ["lostfocus"] = new Scenario("lostfocus", tepui_demo_create_winui_lost_focus_session, CheckLostFocusAsync),
        ["filledmenus"] = new Scenario("filledmenus", tepui_demo_create_winui_menus_when_opened_session, CheckFilledMenusAsync),
        ["shortsections"] = new Scenario("shortsections", tepui_demo_create_winui_short_sections_session, CheckShortSectionsAsync),
        ["keptrows"] = new Scenario("keptrows", tepui_demo_create_winui_kept_rows_session, CheckKeptRowsAsync),
        ["paint"] = new Scenario("paint", tepui_demo_create_winui_paint_session, CheckPaintAsync),
        ["windowtabs"] = new Scenario("windowtabs", tepui_demo_create_winui_windowtabs_session, CheckWindowTabsAsync),
        ["overlaysizes"] = new Scenario("overlaysizes", tepui_demo_create_winui_overlaysizes_session, CheckOverlaySizesAsync),
        ["paddedframes"] = new Scenario("paddedframes", tepui_demo_create_winui_paddedframes_session, CheckPaddedFramesAsync),
        ["stackframes"] = new Scenario("stackframes", tepui_demo_create_winui_stackframes_session, CheckStackFramesAsync),
        ["spokenactions"] = new Scenario("spokenactions", tepui_demo_create_winui_spokenactions_session, CheckSpokenActionsAsync),
        ["sliders"] = new Scenario("sliders", tepui_demo_create_winui_sliders_session, CheckSlidersAsync),
        ["movingrows"] = new Scenario("movingrows", tepui_demo_create_winui_movingrows_session, CheckMovingRowsAsync),
        ["dragitems"] = new Scenario("dragitems", tepui_demo_create_winui_dragitems_session, CheckDragItemsAsync),
        ["rowdrops"] = new Scenario("rowdrops", tepui_demo_create_winui_rowdrops_session, CheckRowDropsAsync),
        ["pages"] = new Scenario("pages", tepui_demo_create_winui_pages_session, CheckPagesAsync),
        ["scenephase"] = new Scenario("scenephase", tepui_demo_create_winui_scenephase_session, CheckScenePhaseAsync),
        ["fixedsize"] = new Scenario("fixedsize", tepui_demo_create_winui_fixedsize_session, CheckFixedSizeAsync),
        ["aspectratio"] = new Scenario("aspectratio", tepui_demo_create_winui_aspectratio_session, CheckAspectRatioAsync),
        ["positions"] = new Scenario("positions", tepui_demo_create_winui_positions_session, CheckPositionsAsync),
        ["moved"] = new Scenario("moved", tepui_demo_create_winui_moved_session, CheckMovedAsync),
        ["spacerpriority"] = new Scenario("spacerpriority", tepui_demo_create_winui_spacerpriority_session, CheckSpacerPriorityAsync),
        ["clipboard"] = new Scenario("clipboard", tepui_demo_create_winui_clipboard_session, CheckClipboardAsync),
        ["files"] = new Scenario("files", tepui_demo_create_winui_files_session, CheckFilesAsync),
    };

    public static Scenario Get(string name) =>
        All.TryGetValue(name, out var s)
            ? s
            : throw new ArgumentException($"Unknown scenario '{name}'. Known: {string.Join(", ", All.Keys)}");

    /// <summary>TepWindowToolbarDemoView: a cover that hides the title bar, over ordinary content.</summary>
    private static async Task CheckWindowToolbarAsync(HarnessContext ctx)
    {
        var frame = (FrameworkElement)ctx.Root.XamlRoot.Content;
        double TopOf(string text)
        {
            var block = ctx.TextBlockWith(text)!;
            return block.TransformToVisual(frame).TransformPoint(new Windows.Foundation.Point(0, 0)).Y;
        }
        double CoverTop() => ctx.TepElements().OfType<FrameworkElement>()
            .Where(e => e.ActualWidth >= frame.ActualWidth - 1 && e.ActualHeight >= frame.ActualHeight - 1)
            .Select(e => e.TransformToVisual(frame).TransformPoint(new Windows.Foundation.Point(0, 0)).Y).DefaultIfEmpty(double.NaN).Min();
        var title = VisualTreeDump.Walk(frame).OfType<TextBlock>().FirstOrDefault(t => t.Text.StartsWith("Tep harness", StringComparison.Ordinal));
        // scenes.icon: the program's icon is beside the title, drawn for this screen's scale.
        var icon = (title?.Parent as Panel)?.Children.OfType<Image>().FirstOrDefault();
        var picture = icon?.Source as Microsoft.UI.Xaml.Media.Imaging.WriteableBitmap;
        ctx.Expect(icon is { ActualWidth: 16, ActualHeight: 16 } && picture?.PixelWidth == (int)Math.Round(16 * ctx.Root.XamlRoot.RasterizationScale),
            $"scenes.icon: the title bar should show the program's icon ({icon?.ActualWidth}x{icon?.ActualHeight}, picture {picture?.PixelWidth})");
        ctx.Expect(picture is not null && System.Runtime.InteropServices.WindowsRuntime.WindowsRuntimeBufferExtensions.ToArray(picture.PixelBuffer) is var pixels
            && pixels.Where((_, i) => i % 4 == 3).Count(a => a > 200) > pixels.Length / 16, "scenes.icon: the icon should not be blank");
        var bar = title is null ? null : VisualTreeHelper.GetParent(VisualTreeHelper.GetParent(title)) as FrameworkElement;
        ctx.Expect(bar is not null, "toolbar.window: the title bar is missing");
        if (bar is null) return;

        // Hidden: no title, and the view that ignores the safe area covers the whole window.
        ctx.Expect(bar.Opacity == 0, "toolbar.window: the title bar should be hidden");
        ctx.Expect(Math.Abs(CoverTop()) <= 1, $"toolbar.window: the cover should reach the window's top edge (top {CoverTop():F0})");
        var before = TopOf("Content");
        ctx.Expect(before >= bar.ActualHeight - 1, $"toolbar.window: other content should stay below the title bar ({before:F0})");
        await ctx.CaptureAsync("hidden");

        // Shown again: the title is back and the content has not moved.
        await ctx.InvokeButtonAsync("Uncover");
        await Task.Delay(600);
        ctx.Expect(bar.Opacity == 1, "toolbar.window: the title bar should come back");
        ctx.Expect(Math.Abs(TopOf("Content") - before) <= 1, $"toolbar.window: the content should not move ({before:F0} to {TopOf("Content"):F0})");
    }

    /// <summary>Assets/tepui-styled.svg: a green picture whose color is in a style sheet.</summary>
    private static void WriteStyledVector()
    {
        var dir = Path.Combine(AppContext.BaseDirectory, "Assets");
        Directory.CreateDirectory(dir);
        File.WriteAllText(Path.Combine(dir, "tepui-styled.svg"),
            """<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 80 60"><style type="text/css">.st0{fill:#20C040;}</style><rect class="st0" width="80" height="60"/></svg>""");
    }

    /// <summary>Assets/tepui-pixels.png: 16 by 16 pixels in the same green.</summary>
    private static void WritePixels()
    {
        var dir = Path.Combine(AppContext.BaseDirectory, "Assets");
        Directory.CreateDirectory(dir);
        File.WriteAllBytes(Path.Combine(dir, "tepui-pixels.png"), Convert.FromBase64String(
            "iVBORw0KGgoAAAANSUhEUgAAABAAAAAQCAIAAACQkWg2AAAAFklEQVR42mNQOOBAEmIY1TCqYfhqAAD82CAQyzuMjwAAAABJRU5ErkJggg=="));
    }

    /// <summary>TepPointerDemoView: with the mouse itself, where the window is in front.</summary>
    private static async Task CheckPointerAsync(HarnessContext ctx)
    {
        await ctx.CaptureAsync("initial");
        var drag = ctx.BoundsOfText("Drag here")!.Value;
        var from = new Windows.Foundation.Point(drag.Left + 5, drag.Top + 5);
        using var mouse = ctx.TakeMouse();
        if (mouse is null) { ctx.Expect(false, "gestures: the harness window is not in the foreground, so the mouse was not used"); return; }

        // On a scaled display the mouse stops at the next pixel, so a point more or less is right.
        void ExpectDragged()
        {
            var said = ctx.Find<TextBlock>(t => t.Text.StartsWith("Drag: ", StringComparison.Ordinal))?.Text ?? "";
            var way = said.StartsWith("Drag: secondary ", StringComparison.Ordinal) ? said["Drag: secondary ".Length..].Split(',').Select(int.Parse).ToArray() : [];
            ctx.Expect(way is [>= 39 and <= 41, >= 9 and <= 11], $"gestures.secondary-drag: a drag by 40,10 with the right button, not '{said}'");
        }
        await mouse.MoveAsync(from);
        await mouse.RightAsync(down: true);
        await mouse.MoveAsync(new(from.X + 20, from.Y + 5));
        ctx.ExpectText("Drag: moving");
        await mouse.MoveAsync(new(from.X + 40, from.Y + 10));
        await mouse.RightAsync(down: false);
        ExpectDragged();
        ctx.Expect(!ctx.PopupHasText("Menu item"), "gestures.secondary-drag: the end of a drag should open no menu");

        await mouse.MoveAsync(from);
        await mouse.RightAsync(down: true);
        await mouse.RightAsync(down: false);
        await Task.Delay(300);
        ctx.Expect(ctx.PopupHasText("Menu item"), "gestures.secondary-drag: a right click should still open the menu");
        ExpectDragged();
        await ctx.LightDismissAsync();

        var wheel = ctx.BoundsOfText("Turn here")!.Value;
        await mouse.MoveAsync(new(wheel.Left + 5, wheel.Top + 5));
        await mouse.WheelAsync(-2);
        ctx.ExpectText("Wheel: 2");
        await mouse.WheelAsync(1);
        ctx.ExpectText("Wheel: 1");

        var scroller = ctx.TepElements().OfType<ScrollViewer>().First(s => s.ScrollableHeight > 0);
        var list = ctx.BoundsOf(scroller);
        await mouse.MoveAsync(new(list.Left + 40, list.Top + 40));
        await mouse.WheelAsync(-2);
        await Task.Delay(300);
        ctx.Expect(scroller.VerticalOffset == 0, $"scroll.disabled: the wheel should do nothing (moved to {scroller.VerticalOffset:F0})");
        await ctx.InvokeButtonAsync("Unlock");
        await mouse.WheelAsync(-2);
        await Task.Delay(500);
        ctx.Expect(scroller.VerticalOffset > 0, "scroll.disabled: the wheel should scroll again");

        // gestures.long-press: the left button stays down in one place.
        var hold = ctx.BoundsOfText("Hold me: 0, let go")!.Value;
        var middle = new Windows.Foundation.Point(hold.Left + 20, hold.Top + hold.Height / 2);
        await mouse.MoveAsync(middle);
        await mouse.LeftAsync(down: true);
        ctx.ExpectText("Hold me: 0, holding");
        await Task.Delay(600);
        ctx.ExpectText("Hold me: 1, holding");
        await mouse.LeftAsync(down: false);
        ctx.ExpectText("Hold me: 1, let go");
        await mouse.LeftAsync(down: true);
        await mouse.MoveAsync(new(middle.X + 30, middle.Y));
        ctx.ExpectText("Hold me: 1, let go");
        await Task.Delay(500);
        await mouse.LeftAsync(down: false);
        await mouse.MoveAsync(middle);
        await mouse.RightAsync(down: true);
        await mouse.RightAsync(down: false);
        ctx.ExpectText("Hold me: 1, let go");

        // styles.button-pressed: a button drawn by the app shows that it is held down.
        var own = ctx.BoundsOfText("is up")!.Value;
        await mouse.MoveAsync(new(own.Left + 5, own.Top + 5));
        await mouse.LeftAsync(down: true);
        ctx.ExpectText("is down");
        await mouse.LeftAsync(down: false);
        ctx.ExpectText("is up");
    }

    private static async Task CheckVectorAsync(HarnessContext ctx)
    {
        // styles.svg-style-sheet: shapes colored by class are drawn in their colors, not in black.
        var image = ctx.Find<Microsoft.UI.Xaml.Controls.Image>(_ => true);
        if (image is null) { ctx.Expect(false, "styles.svg-style-sheet: no image"); return; }
        byte[] pixels = Array.Empty<byte>();
        for (var attempt = 0; attempt < 20; attempt++) // the picture is decoded in the background
        {
            var bitmap = new Microsoft.UI.Xaml.Media.Imaging.RenderTargetBitmap();
            await bitmap.RenderAsync(image);
            pixels = System.Runtime.InteropServices.WindowsRuntime.WindowsRuntimeBufferExtensions.ToArray(await bitmap.GetPixelsAsync());
            var middle = (bitmap.PixelHeight / 2 * bitmap.PixelWidth + bitmap.PixelWidth / 2) * 4;
            pixels = pixels.Length >= middle + 4 ? pixels[middle..(middle + 4)] : Array.Empty<byte>();
            if (pixels.Length == 4 && pixels[3] == 255) break;
            await Task.Delay(100);
        }
        ctx.Expect(pixels is [> 50 and < 80, > 180 and < 205, > 20 and < 45, 255],
            $"styles.svg-style-sheet: the picture should be green (BGRA {string.Join(",", pixels)})");
    }

    /// <summary>TepSidebarFooterDemoView: a sidebar of label rows with buttons below them.</summary>
    private static async Task CheckSidebarAsync(HarnessContext ctx)
    {
        var nav = ctx.Find<NavigationView>(_ => true);
        if (nav is null) { ctx.Expect(false, "split.sidebar-native: no NavigationView"); return; }
        string Names(IList<object> items) => string.Join(",", items.OfType<NavigationViewItem>().Select(i => i.Content as string));

        // split.sidebar-native: label rows are the pane's own items, the chosen one selected.
        ctx.Expect(Names(nav.MenuItems) == "Inbox,Archive", $"split.sidebar-native: the rows should be navigation items, got '{Names(nav.MenuItems)}'");
        ctx.Expect((nav.SelectedItem as NavigationViewItem)?.Content as string == "Inbox", "split.sidebar-native: Inbox should be selected");

        var inbox = nav.MenuItems.OfType<NavigationViewItem>().First();
        ctx.Expect(inbox.InfoBadge?.Value == 12, "split.sidebar-native: the number at the row's end should be its badge");
        ctx.Expect(Equals(ToolTipService.GetToolTip(inbox), "Go to Inbox") && Microsoft.UI.Xaml.Automation.AutomationProperties.GetAutomationId(inbox) == "place.Inbox",
            "split.sidebar-native: a row should keep its help and identifier");

        // split.sidebar-footer: buttons inset below the list are the pane's footer items.
        ctx.Expect(Names(nav.FooterMenuItems) == "Settings,Sync,Options,Add", $"split.sidebar-footer: the buttons should be footer items, got '{Names(nav.FooterMenuItems)}'");
        var footer = nav.FooterMenuItems.OfType<NavigationViewItem>().ToList();
        if (footer.Count != 4) return;
        ctx.Expect(footer[0].Icon is not null, "split.sidebar-footer: Settings should keep its symbol");
        ctx.Expect(footer[0].IsEnabled && !footer[1].IsEnabled, "split.sidebar-footer: only Sync should be disabled");
        var last = ctx.BoundsOf((NavigationViewItem)nav.MenuItems[^1]);
        ctx.Expect(IsShown(footer[0]) && ctx.BoundsOf(footer[0]).Top > last.Bottom, "split.sidebar-footer: Settings should sit below the rows");
        ctx.Expect(ctx.BoundsOf(footer[3]).Bottom > nav.ActualHeight - 60, "split.sidebar-footer: the footer should be at the bottom of the pane");

        var passes = ctx.Renderer!.RowPasses;
        await ctx.SelectNavigationItemAsync("Settings");
        ctx.ExpectText("Settings opened: 1");
        ctx.Expect(ctx.Renderer.RowPasses == passes, $"split.sidebar-native: a change in the detail should leave the sidebar alone ({passes} -> {ctx.Renderer.RowPasses})");
        ctx.Expect((nav.SelectedItem as NavigationViewItem)?.Content as string == "Inbox", "split.sidebar-footer: a button should not take the selection");
        await ctx.SelectNavigationItemAsync("Archive");
        ctx.ExpectText("Place: Archive");

        // split.sidebar-footer: a menu of the sidebar's toolbar opens from its item.
        await ctx.SelectNavigationItemAsync("Options");
        await Task.Delay(400);
        var mute = VisualTreeHelper.GetOpenPopupsForXamlRoot(ctx.Root.XamlRoot).SelectMany(p => VisualTreeDump.Walk(p.Child)).OfType<ToggleMenuFlyoutItem>().FirstOrDefault();
        ctx.Expect(mute?.Text == "Mute", "split.sidebar-footer: Options should open its menu");
        if (mute is not null)
        {
            ((IToggleProvider)new ToggleMenuFlyoutItemAutomationPeer(mute)).Toggle();
            await Task.Delay(300);
            ctx.ExpectText("Muted");
        }
        foreach (var popup in VisualTreeHelper.GetOpenPopupsForXamlRoot(ctx.Root.XamlRoot)) popup.IsOpen = false;

        // split.sidebar-rail: folding leaves the rows' symbols, and the pane stays folded or open
        // as the person left it while the window changes size.
        nav.Width = 1200;
        await Task.Delay(400);
        ctx.Expect(nav.IsPaneToggleButtonVisible && nav.IsPaneOpen && nav.PaneDisplayMode == NavigationViewPaneDisplayMode.Left, "split.sidebar-rail: a wide window should show the whole pane");
        nav.IsPaneOpen = false; // what the pane's own button does
        await Task.Delay(400);
        ctx.Expect(IsShown(inbox) && inbox.ActualWidth is > 0 and < 60, $"split.sidebar-rail: a folded pane should show the symbols, got {inbox.ActualWidth:F0} wide");
        nav.Width = 1150;
        await Task.Delay(400);
        ctx.Expect(!nav.IsPaneOpen, "split.sidebar-rail: a folded pane should stay folded at another width");
        nav.Width = 800;
        await Task.Delay(400);
        ctx.Expect(nav.PaneDisplayMode == NavigationViewPaneDisplayMode.LeftCompact, "split.sidebar-rail: a narrow window should fold the pane");
        nav.Width = 1200;
        await Task.Delay(400);
        ctx.Expect(!nav.IsPaneOpen, "split.sidebar-rail: it should still be folded when the window is wide again");

        // ... and when the app updates or hides its columns.
        await ctx.SelectNavigationItemAsync("Archive");
        ctx.ExpectText("Place: Archive");
        ctx.Expect(!nav.IsPaneOpen, "split.sidebar-rail: a change of the detail should leave the pane folded");
        await ctx.SelectNavigationItemAsync("Inbox");
        await ctx.InvokeButtonAsync("Detail only");
        ctx.Expect(nav.MenuItems.Count == 0 && !nav.IsPaneOpen && !nav.IsPaneToggleButtonVisible, "split.sidebar-rail: .detailOnly should hide the sidebar and its button");
        await ctx.InvokeButtonAsync("Detail only");
        await Task.Delay(400);
        ctx.Expect(Names(nav.MenuItems) == "Inbox,Archive" && nav.IsPaneToggleButtonVisible && !nav.IsPaneOpen, "split.sidebar-rail: the sidebar should come back folded");
        nav.IsPaneOpen = true;
        await Task.Delay(400);

        // split.sidebar-rail: an app with a button of its own takes the platform's away.
        await ctx.InvokeButtonAsync("Own toggle");
        ctx.Expect(!nav.IsPaneToggleButtonVisible && nav.IsPaneOpen, "split.sidebar-rail: .toolbar(removing: .sidebarToggle) should remove the button");
        await ctx.InvokeButtonAsync("Own toggle");
        ctx.Expect(nav.IsPaneToggleButtonVisible, "split.sidebar-rail: the button should come back");
        nav.Width = double.NaN;
        await Task.Delay(400);

        // Only a count is a badge: InfoBadge takes no number below zero.
        await ctx.InvokeButtonAsync("Below zero");
        ctx.Expect(nav.MenuItems.Count == 0 && nav.PaneCustomContent is not null, "split.sidebar-native: a row that ends in -5 should show the list itself");
        await ctx.InvokeButtonAsync("Below zero");
        ctx.Expect(Names(nav.MenuItems) == "Inbox,Archive", "split.sidebar-native: a count should bring the items back");

        // split.sidebar-kept: NavigationView still uses items that were taken out, and throws once they're collected.
        for (var i = 0; i < 12; i++)
        {
            GC.Collect();
            await ctx.InvokeButtonAsync("Toggle previews");
        }
        ctx.Expect(Names(nav.MenuItems) == "Inbox,Archive" && nav.PaneDisplayMode == NavigationViewPaneDisplayMode.LeftCompact, "split.sidebar-kept: the items should be back after each change");

        // A row with more than a label shows the list itself, with its buttons, and back again.
        await ctx.InvokeButtonAsync("Toggle previews");
        ctx.Expect(nav.MenuItems.Count == 0 && nav.FooterMenuItems.Count == 0 && nav.PaneCustomContent is not null,
            "split.sidebar-footer: richer rows should bring back the list, without footer items");
        ctx.Expect(ctx.Find<Button>(b => VisualTreeDump.TextOf(b) == "Settings") is { } hosted && IsShown(hosted),
            "split.sidebar-footer: the hosted list should keep its Settings button");
        await ctx.InvokeButtonAsync("Toggle previews");
        ctx.Expect(Names(nav.FooterMenuItems) == "Settings,Sync,Options,Add" && nav.PaneCustomContent is null, "split.sidebar-footer: label rows should bring the items back");
    }

    /// <summary>TepIntegrationDemoView (Examples/TepNativeDemo).</summary>
    private static async Task CheckDemoAsync(HarnessContext ctx)
    {
        ctx.ExpectText("Count: 0");
        ctx.ExpectText("Increment");
        ctx.ExpectText("Search");
        ctx.Expect(ctx.Find<ComboBox>(_ => true) is { Items.Count: 3 }, "expected a ComboBox with 3 theme options");
        ctx.Expect(ctx.Find<ProgressBar>(_ => true) is { Value: 0 }, "expected a ProgressBar at value 0");

        // Every rendered control should have real size; a 0x0 control is a layout bug.
        foreach (var control in ctx.TepElements().OfType<Control>().Where(IsShown))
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
    /// TepShowcaseView (shared with the Android demo app): it must mount with every kind mapped
    /// (unmapped kinds fail the run via UnsupportedNodeRendered) and every control laid out.
    /// </summary>
    private static async Task CheckShowcaseAsync(HarnessContext ctx)
    {
        void ExpectLaidOut(string tab)
        {
            foreach (var control in ctx.TepElements().OfType<Control>().Where(IsShown))
            {
                ctx.Expect(control.ActualWidth > 0 && control.ActualHeight > 0,
                    $"[{tab}] {control.GetType().Name} '{VisualTreeDump.TextOf(control)}' has zero size");
            }
        }

        ExpectLaidOut("Overview");
        ctx.ExpectText("Async: Ready"); // .task ran and its @State write re-rendered

        var navView = ctx.Find<NavigationView>(_ => true);
        ctx.Expect(navView is not null, "TabView should render as a Fluent NavigationView");
        ctx.Expect(navView?.MenuItems.Count == 3, $"Expected 3 showcase tabs, got {navView?.MenuItems.Count}");
        // tabs.adaptive (strata-637.21): the default (sidebar-adaptable) TabView is a sidebar when
        // the window is wide and a tab bar when narrow; it never collapses behind a hamburger.
        if (navView is not null)
        {
            var wide = navView.ActualWidth >= 720;
            var expected = wide ? NavigationViewPaneDisplayMode.Left : NavigationViewPaneDisplayMode.Top;
            ctx.Expect(navView.PaneDisplayMode == expected,
                $"tabs.adaptive: a {navView.ActualWidth:F0}px-wide TabView should use {expected}, got {navView.PaneDisplayMode}");
            var items = navView.MenuItems.OfType<NavigationViewItem>().ToList();
            ctx.Expect(items.All(i => i.ActualWidth > 0 && IsShown(i)), "tabs.adaptive: every tab should be visible");
            if (ctx.BoundsOfText("Async: Ready") is { } firstLine && items.FirstOrDefault() is { } firstTab)
            {
                var tab = ctx.BoundsOf(firstTab);
                ctx.Expect(wide ? firstLine.Left >= tab.Right : firstLine.Top >= tab.Bottom,
                    "tabs.adaptive: tab content should not overlap the tabs");
            }

            // The other width class: widened past 720px, the same TabView becomes a sidebar.
            navView.Width = wide ? 600 : 900;
            await Task.Delay(400);
            var widened = wide ? NavigationViewPaneDisplayMode.Top : NavigationViewPaneDisplayMode.Left;
            ctx.Expect(navView.PaneDisplayMode == widened,
                $"tabs.adaptive: resized to {navView.Width}px the TabView should switch to {widened}, got {navView.PaneDisplayMode}");
            navView.ClearValue(FrameworkElement.WidthProperty);
            await Task.Delay(400);
        }

        foreach (var tab in new[] { "Controls", "Graphics" })
        {
            await ctx.SelectNavigationItemAsync(tab);
            await Task.Delay(300);
            await ctx.CaptureAsync(tab.ToLowerInvariant());
            ExpectLaidOut(tab);
            if (tab == "Controls") CheckControlsLayout();
        }

        // controls.toggle-row / controls.expander-width (strata-637.10): a switch Toggle is a row,
        // label leading and switch trailing; a DisclosureGroup's Expander spans its container.
        void CheckControlsLayout()
        {
            var toggle = ctx.Find<ToggleSwitch>(s => IsShown(s));
            if (toggle is not null && ctx.BoundsOfText("Enable Feature") is { } label)
            {
                var sw = ctx.BoundsOf(toggle);
                ctx.Expect(label.Right <= sw.Left && Math.Abs((label.Top + label.Bottom) / 2 - (sw.Top + sw.Bottom) / 2) <= 6,
                    $"controls.toggle-row: the label should be left of the switch on the same row (label {label}, switch {sw})");
                ctx.Expect(toggle.Header is null && toggle.OnContent is null && toggle.OffContent is null,
                    "controls.toggle-row: no header above the switch and no On/Off text");
                var expander = ctx.Find<Expander>(e => IsShown(e));
                if (expander is not null)
                {
                    var ex = ctx.BoundsOf(expander);
                    // The switch as drawn: its control has room after it for On/Off text.
                    var drawn = VisualTreeDump.Walk(toggle).OfType<Microsoft.UI.Xaml.Shapes.Rectangle>().FirstOrDefault(r => r.Name == "OuterBorder");
                    var end = drawn is null ? double.NaN : ctx.BoundsOf(drawn).Right;
                    ctx.Expect(Math.Abs(end - ex.Right) <= 2,
                        $"controls.toggle-row: the switch should end at the row's trailing edge, like the expander ({end:F0} vs {ex.Right:F0})");
                    var contentWidth = (navView?.Content as FrameworkElement)?.ActualWidth ?? ctx.BoundsOf(ctx.Root).Width;
                    ctx.Expect(ex.Width >= contentWidth - 80,
                        $"controls.expander-width: the Expander should span the content ({ex.Width:F0} of {contentWidth:F0})");
                }
                else ctx.Expect(false, "controls.expander-width: no Expander on the Controls tab");
            }
            else ctx.Expect(false, "controls.toggle-row: the 'Enable Feature' toggle is missing");
        }
        ctx.ExpectText("Shapes & Bitmap");
    }

    /// <summary>
    /// TepGridDemoView: Grid columns line up, LazyVGrid flexible/adaptive tracks, Table header,
    /// columns, row selection and sorting (docs/conformance/grids.md), checked by position.
    /// </summary>
    private static async Task CheckGridAsync(HarnessContext ctx)
    {
        const double tolerance = 2;
        Windows.Foundation.Rect? At(string text) => ctx.BoundsOfText(text);

        // grid.columns-align: 'Value' and '1' share a column that starts after the longest key.
        if (At("Key") is { } key && At("Value") is { } value && At("A much longer key") is { } longKey && At("1") is { } one)
        {
            ctx.Expect(Math.Abs(value.Left - one.Left) <= tolerance,
                $"columns-align: 'Value' and '1' should start at the same x ({value.Left:F0} vs {one.Left:F0})");
            ctx.Expect(value.Left >= longKey.Right + 12 - tolerance,
                $"columns-align: column 2 should start after the longest key plus spacing ({value.Left:F0} vs {longKey.Right:F0}+12)");
            ctx.Expect(Math.Abs(key.Left - longKey.Left) <= tolerance, "columns-align: column 1 should be leading-aligned");
            ctx.Expect(one.Top > value.Bottom, "columns-align: the second row should be below the first");
            var divider = (ctx.TextBlockWith("Key")?.Parent as Grid)?.Children.OfType<Border>().FirstOrDefault();
            ctx.Expect(divider is { Background: not null } && divider.ActualWidth >= longKey.Right - key.Left - tolerance,
                "columns-align: the Divider should be painted and span the grid's columns");
        }
        else ctx.Expect(false, "columns-align: texts missing");

        // grid.lazy.flexible-3: 7 cells in 3 columns of a 300-wide grid -> 3 rows, cell 4 under cell 1.
        if (At("Cell 1") is { } c1 && At("Cell 2") is { } c2 && At("Cell 3") is { } c3 && At("Cell 4") is { } c4 && At("Cell 7") is { } c7)
        {
            ctx.Expect(Math.Abs(c1.Top - c3.Top) <= tolerance && c2.Left > c1.Right && c3.Left > c2.Right,
                "flexible-3: cells 1-3 should share the first row, left to right");
            ctx.Expect(c4.Top > c1.Bottom && Math.Abs((c4.Left + c4.Right) / 2 - (c1.Left + c1.Right) / 2) <= tolerance,
                "flexible-3: cell 4 should start the second row under cell 1");
            ctx.Expect(c7.Top > c4.Bottom, "flexible-3: cell 7 should be on a third row");
            // Cells are centered in their column (GridItem's default alignment): (300-16)/3 = 94.7 wide.
            ctx.Expect(c1.Left > 20, $"flexible-3: 'Cell 1' should be centered in its 95-wide column, not leading (x={c1.Left:F0})");
            // Equal tracks: centers 100 apart ((300 - 2*8) / 3 + 8 = 102.7).
            var pitch = (c2.Left + c2.Right) / 2 - (c1.Left + c1.Right) / 2;
            ctx.Expect(Math.Abs(pitch - (284.0 / 3 + 8)) <= tolerance, $"flexible-3: column pitch should be ~102.7 (was {pitch:F1})");
        }
        else ctx.Expect(false, "flexible-3: cells missing");

        // grid.lazy.adaptive: minimum 80 in 300 -> 3 columns; tile 4 wraps under tile 1.
        if (At("Tile 1") is { } t1 && At("Tile 3") is { } t3 && At("Tile 4") is { } t4)
        {
            ctx.Expect(Math.Abs(t1.Top - t3.Top) <= tolerance, "adaptive: tiles 1-3 should share the first row");
            ctx.Expect(t4.Top > t1.Bottom, "adaptive: tile 4 should wrap to the second row");
        }
        else ctx.Expect(false, "adaptive: tiles missing");

        // grid.table.columns: a header row, and each cell under its column's header.
        if (At("Name") is { } nameHeader && At("Kind") is { } kindHeader && At("beta.txt") is { } beta && At("Text") is { } text)
        {
            ctx.Expect(Math.Abs(beta.Left - nameHeader.Left) <= tolerance && Math.Abs(text.Left - kindHeader.Left) <= tolerance,
                $"table.columns: cells should line up under their headers (Name {nameHeader.Left:F0}/{beta.Left:F0}, Kind {kindHeader.Left:F0}/{text.Left:F0})");
            ctx.Expect(beta.Top > nameHeader.Bottom, "table.columns: rows should be below the header");
        }
        else ctx.Expect(false, "table.columns: header or cells missing");
        await ctx.CaptureAsync("table");

        // grid.table.select: clicking a row selects it.
        var gammaRow = ctx.TextBlockWith("gamma.mov") is { } gamma
            ? FindAncestor<TepWinUI.Host.TepTapGestureHost>(gamma, _ => true)
            : null;
        if (gammaRow is not null)
        {
            await ctx.InvokeAsync(gammaRow, "table row gamma.mov");
            await Task.Delay(400);
            ctx.ExpectText("Selected: c");
        }
        else ctx.Expect(false, "table.select: row for gamma.mov missing");

        // grid.table.sort: clicking 'Name' sorts ascending (alpha first), again descending (gamma first).
        double TopOf(string t) => At(t)?.Top ?? double.NaN;
        await ctx.InvokeButtonAsync("Name");
        await Task.Delay(400);
        ctx.Expect(TopOf("alpha.png") < TopOf("beta.txt") && TopOf("beta.txt") < TopOf("gamma.mov"),
            "table.sort: first click on Name should sort ascending");
        await ctx.InvokeButtonAsync("Name");
        await Task.Delay(400);
        ctx.Expect(TopOf("gamma.mov") < TopOf("beta.txt") && TopOf("beta.txt") < TopOf("alpha.png"),
            "table.sort: second click on Name should sort descending");
        await ctx.CaptureAsync("table-sorted");
    }

    /// <summary>
    /// TepSearchDemoView: .searchable keeps the view it modifies visible under the search box
    /// (strata-637.13), and typing filters it (docs/conformance/search.md).
    /// </summary>
    private static async Task CheckSearchAsync(HarnessContext ctx)
    {
        var box = ctx.Find<AutoSuggestBox>(_ => true);
        ctx.Expect(box is not null, "search.field: a search box should be shown");
        ctx.Expect(box?.PlaceholderText == "Search fruit", $"search.field: prompt should be 'Search fruit' (was '{box?.PlaceholderText}')");

        // search.content-visible: the modified view (count and rows) renders under the box.
        ctx.ExpectText("Matches: 5");
        ctx.ExpectText("Banana");
        if (box is not null && ctx.BoundsOfText("Matches: 5") is { } count)
        {
            var b = ctx.BoundsOf(box);
            ctx.Expect(b.Bottom <= count.Top + 1, $"search.content-visible: content should sit below the box ({b.Bottom:F0} vs {count.Top:F0})");
            if (ctx.BoundsOfText("Banana") is { } fruitRow)
                ctx.Expect(Math.Abs(b.Left - fruitRow.Left) < 1.5, $"search.field: the box should line up with the rows ({b.Left:F0} vs {fruitRow.Left:F0})");
            ctx.Expect(b.Width >= 200, $"search.field: the box should take the available width (was {b.Width:F0})");
        }
        await ctx.CaptureAsync("initial");

        // search.filter: typing 'ap' leaves Apple, Apricot and Grape.
        var input = box is null ? null : VisualTreeDump.Walk(box).OfType<TextBox>().FirstOrDefault();
        if (input is not null)
        {
            await ctx.SetTextAsync(input, "ap", "search box");
            await Task.Delay(500);
            ctx.ExpectText("Matches: 3");
            ctx.Expect(!ctx.HasText("Banana") && ctx.HasText("Apricot"), "search.filter: rows should be filtered to the query");
            await ctx.CaptureAsync("filtered");

            // search.submit: what Return and the magnifying glass do, right after the typing.
            ctx.Expect(!ctx.HasText("Searched for ap"), "search.submit: typing alone submits nothing");
            input.Text = "gr";
            var glass = VisualTreeDump.Walk(box!).OfType<Button>().FirstOrDefault(b => b.Name == "QueryButton");
            ctx.Expect(glass is not null, "search.submit: the box has no magnifying glass to press");
            if (glass is not null) await ctx.InvokeAsync(glass, "magnifying glass");
            await Task.Delay(500);
            ctx.ExpectText("Searched for gr");
            ctx.ExpectText("Matches: 1");
        }
        else ctx.Expect(false, "search.filter: the box has no text input");
    }

    /// <summary>
    /// TepSplitViewDemoView: a NavigationSplitView sidebar List wrapped in a Group with
    /// .navigationTitle/.toolbar shows its rows, and choosing one drives the detail column
    /// (strata-637.12, docs/conformance/split-view.md).
    /// </summary>
    private static async Task CheckSplitAsync(HarnessContext ctx)
    {
        // split.sidebar-items: all three categories are visible in the sidebar.
        foreach (var name in new[] { "Food", "Drinks", "Desserts" }) ctx.ExpectText(name);
        ctx.ExpectText("Pick a category");
        ctx.Expect(ctx.HasText("Cart (0)"), "split.toolbar: the sidebar's toolbar button should be visible");
        // split.toolbar (strata-637.20): the .primaryAction button sits above the rows, at the sidebar's trailing edge.
        if (ctx.BoundsOfText("Cart (0)") is { } cart && ctx.BoundsOfText("Food") is { } sidebarRow &&
            ctx.BoundsOfText("Pick a category") is { } detailText)
        {
            ctx.Expect(cart.Bottom <= sidebarRow.Top, "split.toolbar: the Cart button should be above the sidebar rows");
            ctx.Expect(cart.Left > sidebarRow.Right && cart.Right <= detailText.Left,
                $"split.toolbar: the Cart button should be at the sidebar's trailing edge ({cart.Left:F0}-{cart.Right:F0})");
        }
        // split.title (strata-637.6): the sidebar's .navigationTitle heads the sidebar.
        if (ctx.BoundsOfText("Menu") is { } menuTitle && ctx.BoundsOfText("Food") is { } firstRow)
        {
            ctx.Expect(menuTitle.Bottom <= firstRow.Top + 1, "split.title: 'Menu' should sit above the sidebar rows");
        }
        else ctx.Expect(false, "split.title: the sidebar title 'Menu' is not shown");
        if (ctx.BoundsOfText("Food") is { } food && ctx.BoundsOfText("Pick a category") is { } detail)
        {
            ctx.Expect(food.Right <= detail.Left, $"split.columns: the sidebar should be left of the detail ({food.Right:F0} vs {detail.Left:F0})");
            var rootBounds = ctx.BoundsOf(ctx.Root);
            ctx.Expect(detail.Top > rootBounds.Height / 4 && detail.Left > food.Right + 40,
                $"split.columns: a non-greedy detail view should be centered in its column (at {detail.Left:F0},{detail.Top:F0})");
        }
        await ctx.CaptureAsync("initial");

        // split.select: choosing 'Drinks' updates the selection binding and the detail column.
        var drinks = ctx.TextBlockWith("Drinks");
        var row = drinks is null ? null
            : (UIElement?)FindAncestor<ListViewItem>(drinks, _ => true) ?? FindAncestor<ButtonBase>(drinks, _ => true);
        if (row is not null)
        {
            if (row is ListViewItem lvi && ItemsControl.ItemsControlFromItemContainer(lvi) is ListViewBase list)
            {
                list.SelectedItem = list.ItemFromContainer(lvi);
                await Task.Delay(150);
            }
            else await ctx.InvokeAsync(row, "sidebar row Drinks");
            await Task.Delay(400);
            ctx.ExpectText("Showing Drinks");

            // split.rows: rows span the sidebar with leading labels; only the selected one is filled.
            Button? RowOf(string label) => ctx.TextBlockWith(label) is { } t ? FindAncestor<Button>(t, _ => true) : null;
            if (RowOf("Food") is { } foodRow && RowOf("Drinks") is { } drinksRow && RowOf("Desserts") is { } dessertsRow)
            {
                var f = ctx.BoundsOf(foodRow); var d = ctx.BoundsOf(dessertsRow);
                ctx.Expect(Math.Abs(f.Width - d.Width) <= 1 && f.Width >= 150,
                    $"split.rows: rows should share the sidebar's width (Food {f.Width:F0}, Desserts {d.Width:F0})");
                foreach (var (label, rowBounds) in new[] { ("Food", f), ("Desserts", d) })
                {
                    var start = ctx.BoundsOfText(label)!.Value.X - rowBounds.X;
                    ctx.Expect(start < 80, $"split.rows: row labels should be leading-aligned ({label} starts {start:F0} into its row)");
                }
                bool Filled(Button b) => b.Background is not SolidColorBrush { Color.A: 0 };
                ctx.Expect(Filled(drinksRow) && !Filled(foodRow) && !Filled(dessertsRow),
                    "split.rows: only the selected row (Drinks) should be highlighted");
            }
            else ctx.Expect(false, "split.rows: sidebar rows are not buttons");
            await ctx.CaptureAsync("selected");

            // split.push: a link in the detail pushes onto that column; Back returns to it as it was.
            await ctx.InvokeButtonAsync("Notes (0)");
            await ctx.InvokeButtonAsync("Open Drinks");
            ctx.ExpectText("Inside Drinks");
            ctx.ExpectText("Drinks page");
            ctx.Expect(!ctx.HasText("Showing Drinks") && ctx.HasText("Desserts"), "split.push: the page should replace the detail only");
            await ctx.CaptureAsync("pushed");
            Button? Back() => ctx.Find<Button>(b => Microsoft.UI.Xaml.Automation.AutomationProperties.GetName(b) == "Back" && b.Visibility == Visibility.Visible);
            if (Back() is { } back) await ctx.InvokeAsync(back, "Back");
            else ctx.Expect(false, "split.push: the pushed page has no Back button");
            ctx.ExpectText("Showing Drinks");
            ctx.Expect(ctx.HasText("Notes (1)"), "split.push: the detail should keep its state under a pushed page");
            await ctx.InvokeButtonAsync("Open Drinks");
            if (RowOf("Food") is { } food2) await ctx.InvokeAsync(food2, "sidebar row Food");
            await Task.Delay(200);
            ctx.Expect(ctx.HasText("Showing Food") && !ctx.HasText("Inside Drinks") && Back() is null,
                "split.push: a new selection should show its detail, without the pushed page");
        }
        else ctx.Expect(false, "split.select: no selectable row for 'Drinks'");
    }

    /// <summary>
    /// TepNavigationDemoView: a NavigationStack shows the shown screen's .navigationTitle,
    /// a back button only after a push, and role: .destructive in the critical color
    /// (strata-637.6, docs/conformance/navigation.md).
    /// </summary>
    private static async Task CheckNavigationAsync(HarnessContext ctx)
    {
        Button? Back() => ctx.Find<Button>(b => Microsoft.UI.Xaml.Automation.AutomationProperties.GetName(b) == "Back");

        // nav.title: the root's title heads the stack, with no back button at the root.
        if (ctx.BoundsOfText("Inbox") is { } title && ctx.BoundsOfText("Inbox root") is { } body)
        {
            ctx.Expect(title.Bottom <= body.Top + 1, "nav.title: 'Inbox' should sit above the content");
            ctx.Expect(Math.Abs(title.Left - ctx.BoundsOf(ctx.Root).Left - 16) <= 2, $"nav.title: the root title should be inset 16 ({title.Left:F0})");
            ctx.Expect(ctx.TextBlockWith("Inbox")!.FontSize > ctx.TextBlockWith("Inbox root")!.FontSize,
                "nav.title: the title should be larger than body text");
        }
        else ctx.Expect(false, "nav.title: the title 'Inbox' is not shown");
        ctx.Expect(Back() is not { Visibility: Visibility.Visible }, "nav.back: no back button at the root");

        // nav.destructive: role: .destructive uses the critical (red) brush.
        var delete = ctx.Find<Button>(b => VisualTreeDump.TextOf(b) == "Delete all");
        var critical = (SolidColorBrush)Application.Current.Resources["SystemFillColorCriticalBrush"];
        ctx.Expect(delete?.Foreground is SolidColorBrush fg && fg.Color == critical.Color,
            "nav.destructive: 'Delete all' should be drawn in the critical color");
        ctx.Expect(delete?.Style != (Style)Application.Current.Resources["AccentButtonStyle"],
            "nav.destructive: a plain destructive button should not use the accent style");
        await ctx.CaptureAsync("root");

        // nav.push: pushing shows the destination's title and a back button; back returns.
        await ctx.InvokeButtonAsync("Open message");
        await Task.Delay(400);
        ctx.ExpectText("Message: Hello");
        ctx.Expect(ctx.HasText("Message") && !ctx.HasText("Inbox"), "nav.push: the title should change to 'Message'");
        var back = Back();
        ctx.Expect(back is { Visibility: Visibility.Visible }, "nav.back: a back button should appear after a push");
        await ctx.CaptureAsync("pushed");
        if (back is not null)
        {
            await ctx.InvokeAsync(back, "back button");
            await Task.Delay(400);
            ctx.ExpectText("Inbox root");
            ctx.ExpectText("Inbox");
        }
    }

    /// <summary>False when the element or an ancestor is collapsed (deliberately not laid out).</summary>
    private static bool IsShown(UIElement element)
    {
        for (DependencyObject? d = element; d is not null; d = VisualTreeHelper.GetParent(d))
        {
            if (d is UIElement { Visibility: Visibility.Collapsed }) return false;
        }
        return true;
    }

    /// <summary>
    /// TepThemeDemoView: hierarchical text, background levels, materials and the separator use
    /// the theme's own brushes, so they stay legible in Dark Mode (strata-637.15,
    /// docs/conformance/theme.md). Checks are relative to the window's actual theme.
    /// </summary>
    private static async Task CheckThemeAsync(HarnessContext ctx)
    {
        var dark = ctx.Root.ActualTheme == ElementTheme.Dark;
        static double Luma(Windows.UI.Color c) => (0.2126 * c.R + 0.7152 * c.G + 0.0722 * c.B) / 255.0;
        Windows.UI.Color? ColorOf(Brush? b) => b switch
        {
            SolidColorBrush s => s.Color,
            Microsoft.UI.Xaml.Media.AcrylicBrush a => a.TintColor,
            _ => null,
        };
        var resources = Application.Current.Resources;
        Brush Theme(string key) => (Brush)resources[key];

        // theme.text-on-accent: white on an app's accent, in both themes, unless the accent is too pale.
        // Each theme goes by its own accent. Only the shown one's: a lookup in the other ends in this one's brushes.
        var (strong, pale) = (Windows.UI.Color.FromArgb(255, 0x7A, 0x3F, 0xC8), Windows.UI.Color.FromArgb(255, 0xFF, 0xE0, 0x66));
        foreach (var isStrong in new[] { true, false })
        {
            var own = new ResourceDictionary();
            own.MergedDictionaries.Add(new XamlControlsResources());
            TepWinUIApplication.ApplyAccent(own, light: isStrong != dark ? strong : pale, dark: isStrong == dark ? strong : pale);
            var text = isStrong ? Microsoft.UI.Colors.White : Microsoft.UI.Colors.Black;
            foreach (var key in new[] { "AccentButtonForeground", "ToggleSwitchKnobFillOn", "CheckBoxCheckGlyphForegroundChecked" })
            {
                var brush = AllDictionaries(own)
                    .Select(d => d.ThemeDictionaries.TryGetValue(dark ? "Default" : "Light", out var t) && ((ResourceDictionary)t).TryGetValue(key, out var b) ? b as Brush : null)
                    .FirstOrDefault(b => b is not null);
                ctx.Expect(ColorOf(brush) == text, $"theme.text-on-accent: {key} on a {(isStrong ? "strong" : "pale")} accent should be {text}, not {ColorOf(brush)}");
            }
        }
        static IEnumerable<ResourceDictionary> AllDictionaries(ResourceDictionary d) => d.MergedDictionaries.SelectMany(AllDictionaries).Prepend(d);

        // theme.secondary-text: .secondary/.tertiary text use the theme's text brushes.
        var secondary = ctx.TextBlockWith("Secondary text");
        var tertiary = ctx.TextBlockWith("Tertiary text");
        ctx.Expect(ReferenceEquals(secondary?.Foreground, Theme("TextFillColorSecondaryBrush")),
            "theme.secondary-text: .secondary should use TextFillColorSecondaryBrush");
        ctx.Expect(ReferenceEquals(tertiary?.Foreground, Theme("TextFillColorTertiaryBrush")),
            "theme.secondary-text: .tertiary should use TextFillColorTertiaryBrush");
        if (ColorOf(secondary?.Foreground) is { } sc)
        {
            ctx.Expect(dark ? Luma(sc) > 0.5 : Luma(sc) < 0.5,
                $"theme.secondary-text: secondary text should contrast with the {(dark ? "dark" : "light")} background (luma {Luma(sc):F2})");
        }

        // theme.backgrounds / material / separator: fills come from theme brushes.
        var fills = ctx.TepElements().OfType<Border>().Where(b => b.Width == 160).ToList();
        ctx.Expect(fills.Count >= 4, $"theme.backgrounds: expected the four 160-wide swatches (found {fills.Count})");
        if (fills.Count >= 4)
        {
            ctx.Expect(ReferenceEquals(fills[0].Background, Theme("SolidBackgroundFillColorTertiaryBrush")),
                "theme.backgrounds: .background should use SolidBackgroundFillColorTertiaryBrush");
            ctx.Expect(ReferenceEquals(fills[1].Background, Theme("SolidBackgroundFillColorSecondaryBrush")),
                "theme.backgrounds: .background.secondary should use SolidBackgroundFillColorSecondaryBrush");
            ctx.Expect(ReferenceEquals(fills[2].Background, Theme("AcrylicInAppFillColorDefaultBrush")),
                "theme.material: .thinMaterial should use the in-app acrylic brush");
            ctx.Expect(ReferenceEquals(fills[3].Background, Theme("DividerStrokeColorDefaultBrush")),
                "theme.separator: .separator should use DividerStrokeColorDefaultBrush");
            if (ColorOf(fills[0].Background) is { } bg)
            {
                ctx.Expect(dark ? Luma(bg) < 0.3 : Luma(bg) > 0.7,
                    $"theme.backgrounds: .background should be {(dark ? "dark" : "light")} (luma {Luma(bg):F2})");
            }
        }
        // theme.named-colors: .blue and the like are the brighter system colors in Dark Mode.
        void NamedColors(bool isDark)
        {
            var text = ColorOf(ctx.TextBlockWith("Blue text")?.Foreground);
            var swatch = ColorOf(ctx.TepElements().OfType<Border>().FirstOrDefault(b => b.Width == 150)?.Background);
            var blue = isDark ? Windows.UI.Color.FromArgb(255, 10, 132, 255) : Windows.UI.Color.FromArgb(255, 26, 115, 242);
            var purple = isDark ? Windows.UI.Color.FromArgb(128, 191, 90, 242) : Windows.UI.Color.FromArgb(128, 153, 77, 217);
            ctx.Expect(text == blue, $"theme.named-colors: .blue text should be {blue} in {(isDark ? "dark" : "light")} (was {text})");
            ctx.Expect(swatch == purple, $"theme.named-colors: a .purple.opacity(0.5) fill should be {purple} in {(isDark ? "dark" : "light")} (was {swatch})");
        }
        NamedColors(dark);
        await ctx.CaptureAsync("theme");

        // theme.switch (strata-637.18): flipping the window between light and dark re-resolves
        // every theme brush the host applied (text, fills, separator, Divider).
        var host = (FrameworkElement)VisualTreeHelper.GetParent(ctx.Root);
        Border? Divider() => ctx.TepElements().OfType<Border>().FirstOrDefault(b => b.Height == 1);
        double? LumaOf(Brush? b) => ColorOf(b) is { } c ? Luma(c) : null;
        var before = (text: LumaOf(secondary?.Foreground), bg: fills.Count >= 4 ? LumaOf(fills[0].Background) : null,
            sep: fills.Count >= 4 ? LumaOf(fills[3].Background) : null, divider: LumaOf(Divider()?.Background));
        host.RequestedTheme = dark ? ElementTheme.Light : ElementTheme.Dark;
        await Task.Delay(500);
        var nowDark = !dark;
        ctx.Expect(ctx.Root.ActualTheme == (nowDark ? ElementTheme.Dark : ElementTheme.Light), "theme.switch: the content should switch theme");
        NamedColors(nowDark);
        var flipped = ctx.TepElements().OfType<Border>().Where(b => b.Width == 160).ToList();
        var after = (text: LumaOf(ctx.TextBlockWith("Secondary text")?.Foreground),
            bg: flipped.Count >= 4 ? LumaOf(flipped[0].Background) : null,
            sep: flipped.Count >= 4 ? LumaOf(flipped[3].Background) : null, divider: LumaOf(Divider()?.Background));
        void Flipped(string what, double? was, double? now, bool lighterWhenDark)
        {
            var ok = was is { } w && now is { } n && (nowDark == lighterWhenDark ? n > w + 0.2 : n < w - 0.2);
            ctx.Expect(ok, $"theme.switch: {what} should follow the switch to {(nowDark ? "dark" : "light")} (luma {was:F2} -> {now:F2})");
        }
        Flipped("secondary text", before.text, after.text, lighterWhenDark: true);
        Flipped(".background", before.bg, after.bg, lighterWhenDark: false);
        ctx.Expect(after.sep is not null && after.sep != before.sep, $"theme.switch: .separator should change ({before.sep:F2} -> {after.sep:F2})");
        ctx.Expect(after.divider is not null && after.divider != before.divider, $"theme.switch: Divider should change ({before.divider:F2} -> {after.divider:F2})");
        await ctx.CaptureAsync("theme-switched");
        host.ClearValue(FrameworkElement.RequestedThemeProperty);
        await Task.Delay(300);
    }

    /// <summary>
    /// TepContentUnavailableDemoView: each ContentUnavailableView shows its symbol, title and
    /// description (or custom views) centered in its share of the window (strata-637.14,
    /// docs/conformance/content-unavailable.md).
    /// </summary>
    private static async Task CheckContentUnavailableAsync(HarnessContext ctx)
    {
        var root = ctx.BoundsOf(ctx.Root);
        double CenterX(Windows.Foundation.Rect r) => (r.Left + r.Right) / 2;

        // unavailable.standard: icon, title and description, centered, in that order.
        if (ctx.BoundsOfText("No Mail") is { } title && ctx.BoundsOfText("New messages appear here.") is { } desc)
        {
            ctx.Expect(Math.Abs(CenterX(title) - CenterX(root)) <= 4 && Math.Abs(CenterX(desc) - CenterX(root)) <= 4,
                $"unavailable.standard: title and description should be centered ({CenterX(title):F0}/{CenterX(desc):F0} vs {CenterX(root):F0})");
            ctx.Expect(desc.Top >= title.Bottom, "unavailable.standard: the description should be below the title");
            ctx.Expect(title.Top > 20, "unavailable.standard: content should be vertically centered in its area, not at the top");
            var icon = ctx.Find<FontIcon>(i => i.FontSize >= 40);
            ctx.Expect(icon?.FontFamily.Source.Contains("FluentSystemIcons-Regular") == true && icon.Glyph != "\uE946",
                $"unavailable.standard: 'tray' should draw from Fluent UI System Icons, got {icon?.FontFamily.Source} U+{(icon?.Glyph is { Length: > 0 } g ? ((int)g[0]).ToString("X4") : "none")}");
            ctx.Expect(icon is not null && ctx.BoundsOf(icon).Bottom <= title.Top + 1,
                "unavailable.standard: the symbol should be drawn above the title");
            ctx.Expect(ReferenceEquals(ctx.TextBlockWith("New messages appear here.")!.Foreground,
                    Application.Current.Resources["TextFillColorSecondaryBrush"]),
                "unavailable.standard: the description should use the secondary text color");
        }
        else ctx.Expect(false, "unavailable.standard: title or description missing");

        // unavailable.custom: label, description and actions views; the action runs.
        ctx.ExpectText("Offline");
        ctx.ExpectText("Retries: 0");
        var offline = ctx.BoundsOfText("Offline");
        var offlineIcon = ctx.TepElements().OfType<FontIcon>().FirstOrDefault(i => i.FontSize >= 40 && offline is { } o
            && ctx.BoundsOf(i).Bottom <= o.Top + 1 && o.Top - ctx.BoundsOf(i).Bottom < 40);
        ctx.Expect(offlineIcon is not null, "unavailable.custom: the label's symbol should be large and above its title");
        ctx.Expect(offlineIcon?.Foreground is SolidColorBrush { Color.A: < 255 },
            "unavailable.custom: the symbol should use the secondary text color");
        await ctx.InvokeButtonAsync("Retry");
        await Task.Delay(400);
        ctx.ExpectText("Retries: 1");

        // unavailable.search: the standard search view names the query.
        ctx.ExpectText("No Results for \u201Czzz\u201D");
        ctx.ExpectText("Check the spelling or try a new search.");
        await ctx.CaptureAsync("unavailable");
    }

    /// <summary>
    /// TepDecorationDemoView: .background/.cornerRadius paint behind text and stacks, and padding
    /// before .background is inside it, after it outside (strata-637.4, docs/conformance/decorations.md).
    /// </summary>
    private static async Task CheckDecorationsAsync(HarnessContext ctx)
    {
        const double tol = 1.5;
        Border? Behind(string text) => ctx.TextBlockWith(text) is { } t ? FindAncestor<Border>(t, b => b.Background is not null) : null;

        // decor.chip: Text.padding(10).background(...).cornerRadius(8): a rounded fill 10px beyond the text.
        if (Behind("Chip") is { } chip && ctx.BoundsOfText("Chip") is { } chipText)
        {
            var b = ctx.BoundsOf(chip);
            ctx.Expect(Math.Abs(chipText.Left - b.Left - 10) <= tol && Math.Abs(b.Bottom - chipText.Bottom - 10) <= tol,
                $"decor.chip: the fill should extend 10px around the text (left {chipText.Left - b.Left:F1}, bottom {b.Bottom - chipText.Bottom:F1})");
            ctx.Expect(chip.CornerRadius.TopLeft == 8, $"decor.chip: corners should be rounded 8 (were {chip.CornerRadius.TopLeft})");
        }
        else ctx.Expect(false, "decor.chip: no background behind 'Chip'");

        // decor.tight: Text.background(...).padding(10): the fill hugs the text; the padding is outside.
        if (Behind("Tight") is { } tight && ctx.BoundsOfText("Tight") is { } tightText)
        {
            var b = ctx.BoundsOf(tight);
            ctx.Expect(Math.Abs(tightText.Left - b.Left) <= tol && Math.Abs(b.Width - tightText.Width) <= tol + 1,
                $"decor.tight: the fill should hug the text ({b.Width:F1} vs {tightText.Width:F1})");
        }
        else ctx.Expect(false, "decor.tight: no background behind 'Tight'");

        // decor.card: a padded VStack with a background and rounded corners.
        if (ctx.TextBlockWith("Card title") is { } title && FindAncestor<Border>(title, p => p.Background is not null) is { } card)
        {
            var b = ctx.BoundsOf(card); var t = ctx.BoundsOfText("Card title")!.Value;
            ctx.Expect(Math.Abs(t.Left - b.Left - 12) <= tol && Math.Abs(t.Top - b.Top - 12) <= tol,
                $"decor.card: content should be inset 12px inside the fill ({t.Left - b.Left:F1}, {t.Top - b.Top:F1})");
            ctx.Expect(card.CornerRadius.TopLeft == 12, "decor.card: corners should be rounded 12");
            ctx.Expect(ctx.BoundsOfText("Card body") is { } body && body.Top > t.Bottom && body.Bottom <= b.Bottom,
                "decor.card: every child of the decorated stack ('Card body') should render inside the card");
        }
        else ctx.Expect(false, "decor.card: the card stack has no background");

        // decor.gradient-direction: LinearGradient runs from startPoint to endPoint; RadialGradient's
        // endRadius is in points.
        var borders = ctx.TepElements().OfType<Border>().ToList();
        var linear = borders.Select(b => b.Background).OfType<LinearGradientBrush>().ToList();
        static bool At(Windows.Foundation.Point p, double x, double y) => Math.Abs(p.X - x) < 0.01 && Math.Abs(p.Y - y) < 0.01;
        ctx.Expect(linear.Any(g => At(g.StartPoint, 0, 0.5) && At(g.EndPoint, 1, 0.5)),
            "decor.gradient-direction: a .leading → .trailing gradient should run left to right");
        ctx.Expect(linear.Any(g => At(g.StartPoint, 0.5, 0) && At(g.EndPoint, 0.5, 1)),
            "decor.gradient-direction: a .top → .bottom gradient should run top to bottom");
        ctx.Expect(borders.Select(b => b.Background).OfType<RadialGradientBrush>().Any(r => Math.Abs(r.RadiusX - 0.5) < 0.01 && At(r.Center, 0.5, 0.5)),
            "decor.gradient-direction: a 40pt RadialGradient with endRadius 20 should reach its edges");

        // decor.shadow: .shadow casts a drop shadow with the given blur, offset and color, shaped
        // like what the view draws.
        var shadows = ctx.TepElements().OfType<Canvas>()
            .Select(c => (canvas: c, visual: Microsoft.UI.Xaml.Hosting.ElementCompositionPreview.GetElementChildVisual(c) as Microsoft.UI.Composition.SpriteVisual))
            .Where(s => s.visual is { IsVisible: true, Shadow: Microsoft.UI.Composition.DropShadow })
            .Select(s => (s.canvas, s.visual, shadow: (Microsoft.UI.Composition.DropShadow)s.visual!.Shadow)).ToList();
        ctx.Expect(shadows.Count == 4, $"decor.shadow: four views have .shadow (found {shadows.Count} shadows)");
        if (ctx.TextBlockWith("Raised") is { } raised && FindAncestor<Border>(raised, b => b.Background is not null) is { } raisedCard)
        {
            var host = VisualTreeHelper.GetParent(raisedCard) as Grid;
            var s = shadows.FirstOrDefault(x => ReferenceEquals(VisualTreeHelper.GetParent(x.canvas), host));
            ctx.Expect(s.shadow is { } sh && sh.BlurRadius == 12 && sh.Offset.Y == 4 && sh.Color.A is > 90 and < 115 && sh.Mask is not null,
                $"decor.shadow: the card's shadow should blur 12 (radius 6), drop 4pt, be 40% black and rounded (blur {s.shadow?.BlurRadius}, y {s.shadow?.Offset.Y}, alpha {s.shadow?.Color.A})");
            ctx.Expect(s.visual is { } v && Math.Abs(v.Size.X - raisedCard.ActualWidth) < 1 && Math.Abs(v.Size.Y - raisedCard.ActualHeight) < 1,
                "decor.shadow: the card's shadow should match the card's size");
            // A card of a set size, centered in a wide host that then narrows, moves without
            // resizing: its shadow should move with it.
            if (host is not null && s.visual is { } moved)
            {
                (raisedCard.Width, raisedCard.HorizontalAlignment) = (raisedCard.ActualWidth, HorizontalAlignment.Center);
                foreach (var hostWidth in new[] { raisedCard.ActualWidth + 200, raisedCard.ActualWidth + 40 })
                {
                    host.Width = hostWidth;
                    await Task.Delay(200);
                    var x = raisedCard.TransformToVisual(host).TransformPoint(new Windows.Foundation.Point(0, 0)).X;
                    ctx.Expect(Math.Abs(moved.Offset.X - x) < 1, $"decor.shadow: the shadow should be under the card at {x:F0} (it is at {moved.Offset.X:F0})");
                }
                host.ClearValue(FrameworkElement.WidthProperty);
                raisedCard.ClearValue(FrameworkElement.WidthProperty);
                raisedCard.HorizontalAlignment = HorizontalAlignment.Stretch;
                await Task.Delay(100);
            }
        }
        else ctx.Expect(false, "decor.shadow: the 'Raised' card has no background");
        if (ctx.TextBlockWith("Glow") is { } glow)
        {
            ctx.Expect(shadows.Any(x => x.shadow.Mask is Microsoft.UI.Composition.CompositionBrush && x.shadow.Offset.X == 2 && x.visual.Size.X == (float)glow.ActualWidth),
                "decor.shadow: the text's shadow follows the text, offset 2pt");
        }
        if (ctx.TepElements().OfType<FrameworkElement>().FirstOrDefault(e => Microsoft.UI.Xaml.Automation.AutomationProperties.GetName(e) == "Pair") is { } pair)
        {
            // Two circles of 20pt, 20pt apart, with a shadow 5pt to the right.
            using var mouse = ctx.TakeMouse();
            if (mouse is null) { ctx.Expect(false, "decor.shadow: the harness window is not in the foreground, so its colors were not read"); return; }
            var end = pair.TransformToVisual(ctx.Root).TransformPoint(new Windows.Foundation.Point(pair.ActualWidth, pair.ActualHeight / 2));
            Task<Windows.UI.Color> ColorAt(double x) => mouse.ColorAtAsync(new Windows.Foundation.Point(end.X + x, end.Y));
            var (between, beside, around) = (await ColorAt(-30), await ColorAt(2.5), await ColorAt(12));
            ctx.Expect(beside.R > 180 && beside.G < 100, $"decor.shadow: a group's views should cast its shadow (#{beside.R:X2}{beside.G:X2}{beside.B:X2} beside the last one)");
            ctx.Expect(Math.Abs(between.R - around.R) < 8 && Math.Abs(between.G - around.G) < 8,
                $"decor.shadow: but not the space between them (#{between.R:X2}{between.G:X2}{between.B:X2} there, #{around.R:X2}{around.G:X2}{around.B:X2} around)");
        }
        else ctx.Expect(false, "decor.shadow: the pair of circles is missing");
        await ctx.CaptureAsync("decor");
    }

    /// <summary>
    /// TepSymbolGalleryDemoView: every mapped SF Symbol draws from the bundled Fluent UI System
    /// Icons fonts, never the placeholder; .fill symbols use the filled font (strata-637.22).
    /// </summary>
    private static async Task CheckSymbolsAsync(HarnessContext ctx)
    {
        var icons = ctx.TepElements().OfType<FontIcon>().Where(IsShown).ToList();
        ctx.Expect(icons.Count >= 20, $"symbols: expected a screenful of icons, found {icons.Count}");
        foreach (var icon in icons)
        {
            var family = icon.FontFamily.Source;
            ctx.Expect(family.Contains("FluentSystemIcons-") && icon.Glyph != "\uE946" && icon.ActualWidth > 0,
                $"symbols: an icon drew from '{family}' U+{(icon.Glyph is { Length: > 0 } g ? ((int)g[0]).ToString("X4") : "none")}");
        }
        await ctx.CaptureAsync("symbols");

        // Scroll to the end: the last realized icons (and .fill ones like star.fill) must also resolve.
        if (ctx.Find<ScrollViewer>(_ => true) is { } scroller)
        {
            scroller.ChangeView(null, scroller.ScrollableHeight, null, disableAnimation: true);
            await Task.Delay(500);
            var filled = ctx.TepElements().OfType<FontIcon>().Where(IsShown)
                .Count(i => i.FontFamily.Source.Contains("FluentSystemIcons-Filled"));
            ctx.Expect(ctx.TextBlockWith("xmark.circle") is not null, "symbols: scrolling should reach the last symbols");
            ctx.Expect(filled > 0, "symbols: .fill symbols near the end (star.fill) should draw from the filled font");
            await ctx.CaptureAsync("symbols-end");
        }
    }

    /// <summary>
    /// TepToolbarDemoView: .toolbar items in a bar above the content, placed by
    /// ToolbarItemPlacement; .bottomBar below it; .keyboard hidden (strata-637.20, docs/conformance/toolbar.md).
    /// </summary>
    private static async Task CheckToolbarAsync(HarnessContext ctx)
    {
        const double tol = 2;
        Windows.Foundation.Rect? At(string text) => ctx.BoundsOfText(text);
        if (At("Lead") is { } lead && At("Principal") is { } principal && At("Add") is { } add && At("Bare") is { } bare &&
            At("Message 0") is { } first && At("Inbox") is { } title)
        {
            // toolbar.bar: every top item is in one row, below the title and above the content.
            foreach (var (name, r) in new[] { ("Lead", lead), ("Principal", principal), ("Add", add), ("Bare", bare) })
            {
                ctx.Expect(r.Top >= title.Bottom - tol && r.Bottom <= first.Top + tol,
                    $"toolbar.bar: '{name}' should be between the title and the content");
            }
            // toolbar.placement: navigation leading, principal centered, actions trailing.
            ctx.Expect(lead.Left < principal.Left && principal.Right < add.Left && principal.Right < bare.Left,
                "toolbar.placement: order should be Lead | Principal | Add, Bare");
            var width = ctx.BoundsOf(ctx.TextBlockWith("Inbox")!.XamlRoot.Content as FrameworkElement ?? ctx.TextBlockWith("Inbox")!).Width;
            ctx.Expect(Math.Abs((principal.Left + principal.Right) / 2 - width / 2) <= 40,
                $"toolbar.placement: the principal item should be centered ({(principal.Left + principal.Right) / 2:F0} of {width:F0})");
            ctx.Expect(Math.Max(add.Right, bare.Right) >= width - 60, "toolbar.placement: actions should be at the trailing edge");
            // toolbar.margins: neither the title nor the items touch the column's edges.
            var column = ctx.BoundsOf(ctx.Root);
            Windows.Foundation.Rect ButtonAround(string text) => ctx.BoundsOf(FindAncestor<Button>(ctx.TextBlockWith(text)!, _ => true)!);
            var (first0, last0) = (ButtonAround("Lead").Left - column.Left, column.Right - Math.Max(ButtonAround("Add").Right, ButtonAround("Bare").Right));
            ctx.Expect(title.Left - column.Left >= 12 && first0 >= 11 && last0 >= 11,
                $"toolbar.margins: the title and items should be inset (title {title.Left - column.Left:F0}, leading {first0:F0}, trailing {last0:F0})");
        }
        else ctx.Expect(false, "toolbar.bar: an item, the title or the content is missing");

        // toolbar.bottom: the bottom bar group is below the content; toolbar.keyboard: not shown.
        if (At("Archive") is { } archive && At("Delete") is { } delete && At("Message 2") is { } last)
        {
            ctx.Expect(archive.Top >= last.Bottom && Math.Abs(archive.Top - delete.Top) <= tol,
                "toolbar.bottom: .bottomBar items should be in a row below the content");
        }
        else ctx.Expect(false, "toolbar.bottom: the bottom bar items are missing");
        ctx.Expect(!ctx.HasText("Done typing"), "toolbar.keyboard: a .keyboard item has no place on desktop");

        // toolbar.compact: with too little room, a button with an icon drops its text; none leave the window.
        if (ctx.TextBlockWith("Share report") is { } shareText && FindAncestor<Button>(shareText, _ => true) is { } share)
        {
            var wide = share.ActualWidth;
            ctx.Root.Width = 300;
            await Task.Delay(300);
            var spoken = Microsoft.UI.Xaml.Automation.Peers.FrameworkElementAutomationPeer.CreatePeerForElement(share)?.GetName();
            var (narrow, bare300) = (ctx.BoundsOf(share), ctx.BoundsOfText("Bare"));
            ctx.Expect(shareText.Visibility == Visibility.Collapsed && narrow.Width is > 24 and < 60, $"toolbar.compact: 'Share report' should shrink to its icon (width {narrow.Width:F0}, was {wide:F0})");
            ctx.Expect(bare300 is { } b && b.Right <= ctx.BoundsOf(ctx.Root).Left + 300 - 11, $"toolbar.compact: the last item should stay inside (ends {bare300?.Right:F0})");
            ctx.Expect(ToolTipService.GetToolTip(share) as string == "Share report" && spoken == "Share report",
                $"toolbar.compact: its text should be its tooltip and its name (tooltip '{ToolTipService.GetToolTip(share)}', name '{spoken}')");
            ctx.Root.ClearValue(FrameworkElement.WidthProperty);
            await Task.Delay(300);
            ctx.Expect(shareText.Visibility == Visibility.Visible && Math.Abs(share.ActualWidth - wide) < 1 && ToolTipService.GetToolTip(share) is null,
                $"toolbar.compact: the text should come back with the room (width {share.ActualWidth:F0}, was {wide:F0})");
        }
        else ctx.Expect(false, "toolbar.compact: the 'Share report' button is missing");

        // toolbar.content: the screen fills the column, so the bottom bar sits at the window's foot.
        var windowHeight = ctx.BoundsOf(ctx.Root).Bottom; // the content's: the window also has a title bar
        if (At("Archive") is { } bottomItem)
        {
            ctx.Expect(bottomItem.Bottom >= windowHeight - 40,
                $"toolbar.content: the bottom bar should be at the bottom of the window ({bottomItem.Bottom:F0} of {windowHeight:F0})");
        }
        await ctx.CaptureAsync("toolbar");
        await ctx.InvokeButtonAsync("Add");
        await Task.Delay(300);
        ctx.ExpectText("Message 3");
    }

    /// <summary>
    /// TepAccessibilityDemoView: .accessibilityValue is read after the name, and
    /// .accessibilityHidden removes a view and its contents from UI Automation's control and
    /// content views (strata-637.8, docs/conformance/accessibility.md).
    /// </summary>
    private static async Task CheckAccessibilityAsync(HarnessContext ctx)
    {
        static Microsoft.UI.Xaml.Automation.Peers.AutomationPeer? Peer(UIElement? e) =>
            e is null ? null : Microsoft.UI.Xaml.Automation.Peers.FrameworkElementAutomationPeer.CreatePeerForElement(e);
        static bool Exposed(UIElement? e) => Peer(e) is { } p && (p.IsControlElement() || p.IsContentElement());

        // a11y.settings: the app hears what is set up, at the start (here from the PC) and when Windows says that it changed.
        var system = TepWinUIApplication.ReadSystemAccessibility();
        var calm = system.HasFlag(TepAccessibilitySettings.ReduceMotion);
        string Shown() => ctx.Find<TextBlock>(t => t.Text.StartsWith("Set up:", StringComparison.Ordinal))?.Text ?? "";
        string Says(TepAccessibilitySettings s) =>
            $"Set up: {s.HasFlag(TepAccessibilitySettings.ScreenReader)} {s.HasFlag(TepAccessibilitySettings.ReduceMotion)} {s.HasFlag(TepAccessibilitySettings.IncreaseContrast)}, at first {calm}".ToLowerInvariant();
        ctx.Expect(Shown().ToLowerInvariant() == Says(system), $"a11y.settings: the app should say '{Says(system)}' ('{Shown()}')");
        try
        {
            foreach (var settings in new[] { TepAccessibilitySettings.ScreenReader | TepAccessibilitySettings.ReduceMotion, TepAccessibilitySettings.IncreaseContrast, TepAccessibilitySettings.None })
            {
                TepWinUIApplication.ReadAccessibility = () => settings;
                NativeInput.SendMessageW(WinRT.Interop.WindowNative.GetWindowHandle(ctx.Window), 0x001A, 0, 0); // WM_SETTINGCHANGE, to this window only
                await Task.Delay(300);
                ctx.Expect(Shown().ToLowerInvariant() == Says(settings), $"a11y.settings: after a change the app should say '{Says(settings)}' ('{Shown()}')");
            }
        }
        finally
        {
            TepWinUIApplication.ReadAccessibility = TepWinUIApplication.ReadSystemAccessibility;
            TepWinUIApplication.SyncAccessibility();
        }

        // a11y.value: the value is exposed with the element and follows state.
        ctx.Expect(Peer(ctx.TextBlockWith("Volume"))?.GetItemStatus() == "50 percent",
            $"a11y.value: 'Volume' should report '50 percent', got '{Peer(ctx.TextBlockWith("Volume"))?.GetItemStatus()}'");
        await ctx.InvokeButtonAsync("Louder");
        await Task.Delay(300);
        ctx.Expect(Peer(ctx.TextBlockWith("Volume"))?.GetItemStatus() == "60 percent",
            "a11y.value: the value should update with state (60 percent)");

        // a11y.button-name: a button whose label is views is named by their text, and the name follows state.
        string[] Names() => ctx.TepElements().OfType<Control>().Where(c => c is Button or DropDownButton).Select(c => Peer(c)?.GetName() ?? "").ToArray();
        var names = Names();
        ctx.Expect(names.Contains("Report, 60 pages"), $"a11y.button-name: an icon and two texts should read 'Report, 60 pages' (names: {string.Join(" | ", names)})");
        ctx.Expect(names.Contains("Remove report") && !names.Contains("X mark"), "a11y.button-name: an .accessibilityLabel should win over the label's text");
        ctx.Expect(names.Contains("Sort"), $"a11y.button-name: a menu should be named by its label, not its items (names: {string.Join(" | ", names)})");
        await ctx.InvokeButtonAsync("Louder");
        await Task.Delay(300);
        ctx.Expect(Names().Contains("Report, 70 pages"), "a11y.button-name: the name should follow the label's text");

        // a11y.tap-name: a view with a tap gesture is a button to UI Automation, so it needs a name too.
        var taps = ctx.TepElements().OfType<TepWinUI.Host.TepTapGestureHost>().Select(t => Peer(t)?.GetName() ?? "").ToArray();
        ctx.Expect(taps.Contains("Open, 70 files"), $"a11y.tap-name: its texts should name it (names: {string.Join(" | ", taps)})");
        ctx.Expect(taps.Contains("Drawing of two bars"), $"a11y.tap-name: the first label should name it, not every label in it (names: {string.Join(" | ", taps)})");

        // a11y.hidden: hidden views and everything inside them are not exposed; others are.
        var star = ctx.TepElements().OfType<FontIcon>().FirstOrDefault();
        ctx.Expect(star is not null && !Exposed(star), "a11y.hidden: the hidden star image should not be exposed");
        ctx.Expect(!Exposed(ctx.TextBlockWith("Decorative A")) && !Exposed(ctx.TextBlockWith("Decorative B")),
            "a11y.hidden: text inside a hidden stack should not be exposed");
        ctx.Expect(Exposed(ctx.TextBlockWith("Announced")) && Exposed(ctx.TextBlockWith("Volume")),
            "a11y.hidden: views that aren't hidden stay exposed");

        // hit.*: a transparent pane, or one that allows no hit testing, lets clicks through.
        bool Hits(string text)
        {
            if (ctx.TextBlockWith(text) is not { } target) return false;
            // Hit testing takes window coordinates; the nearest button to the pointer gets the click.
            var center = target.TransformToVisual(null).TransformPoint(new(target.ActualWidth / 2, target.ActualHeight / 2));
            var hits = Microsoft.UI.Xaml.Media.VisualTreeHelper.FindElementsInHostCoordinates(center, target.XamlRoot.Content).ToList();
            return ReferenceEquals(hits.FirstOrDefault(), target);
        }
        Button? ButtonNamed(string text)
        {
            DependencyObject? at = ctx.TextBlockWith(text);
            while (at is not null and not Button) at = Microsoft.UI.Xaml.Media.VisualTreeHelper.GetParent(at);
            return at as Button;
        }
        SelectorBarItem? Tab() => ctx.Find<SelectorBarItem>(i => i.Text == "First");
        ctx.Expect(Hits("Back pane (0)"), "hit.transparent: clicks should pass through the transparent pane to the one behind");
        ctx.Expect(!Exposed(ButtonNamed("Front pane")), "a11y.transparent: a view at opacity 0 should not be exposed");
        ctx.Expect(Tab() is { } hiddenTab && !Exposed(hiddenTab), "a11y.parts: a hidden selector bar's items should not be exposed");
        ctx.Expect(Hits("Under a tint"), "hit.disallowed: clicks should pass through .allowsHitTesting(false)");
        await ctx.InvokeButtonAsync("Switch panes");
        await Task.Delay(300);
        ctx.Expect(Hits("Front pane"), "hit.transparent: the pane takes clicks again once it shows");
        ctx.Expect(Exposed(ButtonNamed("Front pane")), "a11y.transparent: the pane is exposed again once it shows");
        ctx.Expect(Exposed(Tab()), "a11y.parts: they are exposed again once the pane shows");
        ctx.Expect(ButtonNamed("Back pane (0)") is { } back && !Exposed(back), "a11y.transparent: the pane now hidden should not be exposed");
        await ctx.CaptureAsync("a11y");
    }

    /// <summary>
    /// TepCommandsDemoApp: .commands render as a MenuBar above the window content, with
    /// CommandGroups in their standard menus, and menu items run the Buttons' actions
    /// (strata-637.23, docs/conformance/commands.md).
    /// </summary>
    private static async Task CheckCommandsAsync(HarnessContext ctx)
    {
        var bar = ctx.Find<MenuBar>(_ => true);
        if (bar is null)
        {
            ctx.Expect(false, "commands.menubar: no MenuBar for the window's .commands");
            return;
        }
        var titles = bar.Items.Select(i => i.Title).ToList();
        ctx.Expect(titles.SequenceEqual(new[] { "File", "Edit", "View", "Tools", "Help" }),
            $"commands.menubar: menus should be File, Edit, View, Tools, Help (were {string.Join(", ", titles)})");
        var content = ctx.BoundsOfText("Last command: None");
        ctx.Expect(content is { } c && c.Top >= ctx.BoundsOf(bar).Bottom,
            "commands.menubar: the window content sits below the menu bar");

        MenuFlyoutItemBase? Item(string menu, string text) =>
            bar.Items.FirstOrDefault(i => i.Title == menu)?.Items.FirstOrDefault(i => i switch
            {
                MenuFlyoutItem m => m.Text == text,
                MenuFlyoutSubItem s => s.Text == text,
                _ => false,
            });
        async Task InvokeAsync(MenuFlyoutItem? item, string what)
        {
            if (item is null) { ctx.Expect(false, $"commands: no menu item '{what}'"); return; }
            var peer = Microsoft.UI.Xaml.Automation.Peers.FrameworkElementAutomationPeer.CreatePeerForElement(item);
            if (peer?.GetPattern(Microsoft.UI.Xaml.Automation.Peers.PatternInterface.Invoke) is Microsoft.UI.Xaml.Automation.Provider.IInvokeProvider invoker) invoker.Invoke();
            else if (peer?.GetPattern(Microsoft.UI.Xaml.Automation.Peers.PatternInterface.Toggle) is Microsoft.UI.Xaml.Automation.Provider.IToggleProvider toggler) toggler.Toggle();
            else ctx.Expect(false, $"commands: '{what}' can't be invoked");
            await Task.Delay(300);
        }

        var undo = (Item("Edit", "Undo"), Item("Edit", "Redo"));
        ctx.Expect(undo is ({ IsEnabled: false }, { IsEnabled: false }), "commands.menubar: every menu bar has Undo and Redo, off while there is nothing to undo");

        // commands.invoke: choosing an item runs its Button's action.
        await InvokeAsync(Item("Tools", "Run Tool") as MenuFlyoutItem, "Run Tool");
        ctx.Expect(ctx.TextBlockWith("Last command: Run Tool") is not null, "commands.invoke: Tools ▸ Run Tool should run its action");
        await InvokeAsync(Item("File", "New Item") as MenuFlyoutItem, "New Item");
        ctx.Expect(ctx.TextBlockWith("Last command: New Item") is not null, "commands.invoke: File ▸ New Item (CommandGroup after .newItem) should run its action");
        var more = Item("Tools", "More") as MenuFlyoutSubItem;
        await InvokeAsync(more?.Items.OfType<MenuFlyoutItem>().FirstOrDefault(i => i.Text == "Deep Tool"), "More ▸ Deep Tool");
        ctx.Expect(ctx.TextBlockWith("Last command: Deep Tool") is not null, "commands.invoke: a nested Menu becomes a submenu whose items run");
        await InvokeAsync(Item("Help", "Tep Help") as MenuFlyoutItem, "Tep Help");
        ctx.Expect(ctx.TextBlockWith("Last command: Help") is not null, "commands.invoke: Help ▸ Tep Help should run its action");

        // commands.toggle: a Toggle is a checkable item bound to its state.
        var toggle = bar.Items.FirstOrDefault(i => i.Title == "View")?.Items.OfType<ToggleMenuFlyoutItem>().FirstOrDefault();
        ctx.Expect(toggle is { Text: "Show Sidebar", IsChecked: true }, "commands.toggle: View ▸ Show Sidebar should be a checked item");
        await InvokeAsync(toggle, "Show Sidebar");
        ctx.Expect(ctx.TextBlockWith("Sidebar hidden") is not null, "commands.toggle: unchecking it should update the bound state");

        // commands.shortcut: .keyboardShortcut becomes the item's accelerator (shown in the menu).
        static string Accel(MenuFlyoutItemBase? i) => i?.KeyboardAccelerators.FirstOrDefault() is { } a ? $"{a.Modifiers}+{a.Key}" : "none";
        ctx.Expect(Accel(Item("File", "New Item")) == "Control+N", $"commands.shortcut: New Item should be Ctrl+N (was {Accel(Item("File", "New Item"))})");
        ctx.Expect(Accel(Item("Tools", "Run Tool")) == "Control, Shift+R", $"commands.shortcut: Run Tool should be Ctrl+Shift+R (was {Accel(Item("Tools", "Run Tool"))})");
        ctx.Expect(bar.Items.FirstOrDefault(i => i.Title == "Tools")?.Items.OfType<MenuFlyoutSeparator>().Any() == true,
            "commands.menubar: a Divider in a menu is a separator");

        // commands.open: every menu opens, whatever keys its items have.
        foreach (var menu in bar.Items)
        {
            var peer = Microsoft.UI.Xaml.Automation.Peers.FrameworkElementAutomationPeer.CreatePeerForElement(menu);
            var opener = peer?.GetPattern(Microsoft.UI.Xaml.Automation.Peers.PatternInterface.ExpandCollapse) as Microsoft.UI.Xaml.Automation.Provider.IExpandCollapseProvider;
            opener?.Expand();
            await Task.Delay(500);
            ctx.Expect(opener?.ExpandCollapseState == Microsoft.UI.Xaml.Automation.ExpandCollapseState.Expanded, $"commands.open: {menu.Title} should open");
            // Changing the View menu's toggle above has built that menu again.
            var shown = ctx.AllIncludingPopups().OfType<MenuFlyoutItemBase>().Count();
            ctx.Expect(shown == menu.Items.Count, $"commands.open: {menu.Title} should show its {menu.Items.Count} items, not {shown}");
            opener?.Collapse();
            await Task.Delay(200);
        }
        await ctx.CaptureAsync("commands");
    }

    /// <summary>Assets/tepui-sample.png: 160×80, left half red, right half blue.</summary>
    private static void WriteSampleImage()
    {
        const int w = 160, h = 80;
        var raw = new byte[h * (1 + w * 4)];
        for (var y = 0; y < h; y++)
        {
            var row = y * (1 + w * 4);
            for (var x = 0; x < w; x++)
            {
                var p = row + 1 + x * 4;
                (raw[p], raw[p + 1], raw[p + 2], raw[p + 3]) = x < w / 2 ? ((byte)220, (byte)40, (byte)40, (byte)255) : ((byte)40, (byte)80, (byte)220, (byte)255);
            }
        }
        using var z = new MemoryStream();
        using (var zs = new System.IO.Compression.ZLibStream(z, System.IO.Compression.CompressionLevel.Optimal, leaveOpen: true)) zs.Write(raw);
        static uint Crc(ReadOnlySpan<byte> data)
        {
            var c = 0xFFFFFFFFu;
            foreach (var b in data) { c ^= b; for (var k = 0; k < 8; k++) c = (c & 1) != 0 ? 0xEDB88320u ^ (c >> 1) : c >> 1; }
            return ~c;
        }
        static void Chunk(Stream s, string type, byte[] data)
        {
            var len = new byte[4]; System.Buffers.Binary.BinaryPrimitives.WriteUInt32BigEndian(len, (uint)data.Length); s.Write(len);
            var td = System.Text.Encoding.ASCII.GetBytes(type).Concat(data).ToArray(); s.Write(td);
            var crc = new byte[4]; System.Buffers.Binary.BinaryPrimitives.WriteUInt32BigEndian(crc, Crc(td)); s.Write(crc);
        }
        var ihdr = new byte[13];
        System.Buffers.Binary.BinaryPrimitives.WriteUInt32BigEndian(ihdr, w);
        System.Buffers.Binary.BinaryPrimitives.WriteUInt32BigEndian(ihdr.AsSpan(4), h);
        ihdr[8] = 8; ihdr[9] = 6; // 8-bit RGBA
        var dir = Path.Combine(AppContext.BaseDirectory, "Assets");
        Directory.CreateDirectory(dir);
        using var f = File.Create(Path.Combine(dir, "tepui-sample.png"));
        f.Write(new byte[] { 137, 80, 78, 71, 13, 10, 26, 10 });
        Chunk(f, "IHDR", ihdr);
        Chunk(f, "IDAT", z.ToArray());
        Chunk(f, "IEND", Array.Empty<byte>());
    }

    /// <summary>
    /// TepStylesDemoView: picker, text field and list styles, .tint, .badge and Image content
    /// modes (strata-637.7, docs/conformance/styles.md).
    /// </summary>
    private static async Task CheckTableAsync(HarnessContext ctx)
    {
        IEnumerable<string> RowNames() => ctx.TepElements().OfType<TextBlock>().Select(t => t.Text).Where(t => t.StartsWith("Item "));
        var scroller = ctx.Find<ScrollViewer>(s => s.Content is StackPanel p && p.Children.OfType<TepWinUI.Host.TepTapGestureHost>().Any());

        // table.window: 1,000 rows, of which only a window is materialized; the scroll range is the whole table.
        var materialized = RowNames().Count();
        ctx.Expect(materialized is > 0 and <= 60 && RowNames().Contains("Item 0"),
            $"table.window: only a window of the 1,000 rows should be materialized (found {materialized})");
        ctx.Expect(scroller is not null && scroller.ExtentHeight > 900 * 25,
            $"table.window: the scroll range should cover all 1,000 rows (extent {scroller?.ExtentHeight:F0})");

        // Scrolling to the middle moves the window there.
        if (scroller is not null)
        {
            scroller.ChangeView(null, scroller.ExtentHeight / 2, null, disableAnimation: true);
            for (var i = 0; i < 20 && !RowNames().Contains("Item 500"); i++) await Task.Delay(100);
            ctx.Expect(RowNames().Contains("Item 500") && !RowNames().Contains("Item 0") && RowNames().Count() <= 60,
                $"table.window: scrolling to the middle should materialize rows around 500 (rows {RowNames().FirstOrDefault()}…{RowNames().LastOrDefault()})");
            var item500 = ctx.TextBlockWith("Item 500");
            ctx.Expect(item500 is not null && ctx.BoundsOf(item500) is var b500 && b500.Top >= ctx.BoundsOf(scroller).Top - 1 && b500.Bottom <= ctx.BoundsOf(scroller).Bottom + 1,
                "table.window: the rows materialized for the middle should be the ones in view");
            scroller.ChangeView(null, 0, null, disableAnimation: true);
            for (var i = 0; i < 20 && !RowNames().Contains("Item 0"); i++) await Task.Delay(100);
        }

        // table.keyboard: Down moves the selection one row, End goes to the last row.
        var first = ctx.Find<TepWinUI.Host.TepTapGestureHost>(r => r.Tag is int i && i == 0);
        if (first is not null)
        {
            await ctx.InvokeAsync(first, "row 0");
            ctx.ExpectText("Selected: 0");
            first.Focus(FocusState.Keyboard);
            await Task.Delay(100);
            await ctx.PressKeyAsync(Windows.System.VirtualKey.Down);
            await ctx.PressKeyAsync(Windows.System.VirtualKey.Down);
            await Task.Delay(300);
            ctx.ExpectText("Selected: 2");
            var focused = Microsoft.UI.Xaml.Input.FocusManager.GetFocusedElement(ctx.Root.XamlRoot) as FrameworkElement;
            ctx.Expect(focused is TepWinUI.Host.TepTapGestureHost { Tag: 2 },
                $"table.keyboard: focus should follow the selection to row 2 (focused {focused?.GetType().Name} {focused?.Tag})");
            await ctx.PressKeyAsync(Windows.System.VirtualKey.End);
            for (var i = 0; i < 20 && ctx.TextBlockWith("Selected: 999") is null; i++) await Task.Delay(100);
            ctx.ExpectText("Selected: 999");
            await Task.Delay(500);
            ctx.Expect(RowNames().Contains("Item 999"), "table.keyboard: End should scroll the last row into view");
        }
        else ctx.Expect(false, "table.keyboard: row 0 missing");

        // table.columns: "Kind" starts hidden; the header's column menu shows it.
        var headerKind = ctx.TepElements().OfType<Button>().FirstOrDefault(b => Microsoft.UI.Xaml.Automation.AutomationProperties.GetName(b) == "Kind");
        ctx.Expect(headerKind is null && ctx.TextBlockWith("Odd") is null && ctx.TextBlockWith("Even") is null,
            "table.columns: .defaultVisibility(.hidden) should hide the Kind column");
        var header = ctx.TepElements().OfType<Button>().FirstOrDefault(b => Microsoft.UI.Xaml.Automation.AutomationProperties.GetName(b) == "Name");
        var headerGrid = header is null ? null : VisualTreeHelper.GetParent(header) as Grid;
        var menu = headerGrid?.ContextFlyout as MenuFlyout;
        var items = menu?.Items.OfType<ToggleMenuFlyoutItem>().ToList() ?? new();
        ctx.Expect(items.Select(i => $"{i.Text}:{i.IsChecked}").SequenceEqual(new[] { "Name:True", "Size:True", "Kind:False" }),
            $"table.columns: the header's column menu should list Name, Size (shown) and Kind (hidden) (was [{string.Join(", ", items.Select(i => $"{i.Text}:{i.IsChecked}"))}])");
        if (items.FirstOrDefault(i => i.Text == "Kind") is { } kindItem)
        {
            var peer = new Microsoft.UI.Xaml.Automation.Peers.ToggleMenuFlyoutItemAutomationPeer(kindItem);
            peer.Toggle();
            for (var i = 0; i < 20 && ctx.TextBlockWith("Odd") is null; i++) await Task.Delay(100);
            ctx.Expect(ctx.TepElements().OfType<Button>().Any(b => Microsoft.UI.Xaml.Automation.AutomationProperties.GetName(b) == "Kind") && ctx.TextBlockWith("Odd") is not null,
                "table.columns: checking Kind in the column menu should show the column");
        }

        // table.width: .width(90) makes Size 90 wide; Name takes the rest (the header was rebuilt above).
        await Task.Delay(300);
        header = ctx.TepElements().OfType<Button>().FirstOrDefault(b => Microsoft.UI.Xaml.Automation.AutomationProperties.GetName(b) == "Name");
        var sizeHeader = ctx.TepElements().OfType<Button>().FirstOrDefault(b => Microsoft.UI.Xaml.Automation.AutomationProperties.GetName(b) == "Size");
        ctx.Expect(sizeHeader is not null && Math.Abs(sizeHeader.ActualWidth - 90) <= 1 && header is not null && header.ActualWidth > 120,
            $"table.width: .width(90) should make Size 90 wide (was {sizeHeader?.ActualWidth:F0}; Name {header?.ActualWidth:F0})");
        await ctx.CaptureAsync("table");
    }

    private static async Task CheckMotionAsync(HarnessContext ctx)
    {
        // motion.animation-modifier: .animation(_:value:) fades the opacity change over 1 s.
        double Shown() => ctx.TextBlockWith("Fading text") is { } text ? AncestorsAndSelf(text).Select(e => e.Opacity).Aggregate(1.0, (p, o) => p * o) : -1;
        var shown = new List<double>();
        void OnRendering(object? sender, object e) => shown.Add(Shown());
        Microsoft.UI.Xaml.Media.CompositionTarget.Rendering += OnRendering;
        await ctx.InvokeButtonAsync("Dim");
        await Task.Delay(400);
        var midway = Shown();
        await Task.Delay(1000);
        Microsoft.UI.Xaml.Media.CompositionTarget.Rendering -= OnRendering;
        var settled = Shown();
        // motion.display-frames: what moves has a new place in each frame of the display. A few can go to other work.
        var fading = shown.Where(o => o is > 0.301 and < 0.999).ToList();
        var steps = fading.Distinct().Count();
        ctx.Expect(fading.Count > 10 && steps >= fading.Count * 0.8, $"motion.display-frames: a fade should change in nearly every frame ({steps} steps in {fading.Count} frames)");
        ctx.Expect(midway is > 0.35 and < 0.95 && Math.Abs(settled - 0.3) < 0.01,
            $"motion.animation-modifier: .animation(.easeInOut(duration: 1), value:) should fade to 0.3 over 1 s (opacity {midway:F2} at 0.4 s, {settled:F2} after)");

        // motion.with-animation: views that move because of withAnimation slide (implicit Offset
        // animation), then go back to snapping once it has run.
        await ctx.InvokeButtonAsync("Details");
        await Task.Delay(150);
        var details = ctx.TextBlockWith("Details panel");
        var footer = ctx.TextBlockWith("Footer");
        bool Slides(UIElement? e) => e is not null && AncestorsAndSelf(e).Any(a =>
            Microsoft.UI.Xaml.Hosting.ElementCompositionPreview.GetElementVisual(a).ImplicitAnimations?.ContainsKey("Offset") == true);
        ctx.Expect(details is not null, "motion.with-animation: withAnimation { showDetails.toggle() } should insert the details");
        ctx.Expect(Slides(footer), "motion.with-animation: the footer should slide to its new place under withAnimation");
        await Task.Delay(1500);
        ctx.Expect(!Slides(ctx.TextBlockWith("Footer")), "motion.with-animation: after the animation the footer should snap again (no implicit Offset left)");

        // motion.transition: an unanimated change has no transition; removing the details under
        // withAnimation keeps it drawing (hide animation) while it scales out.
        await ctx.InvokeButtonAsync("Details");
        await Task.Delay(100);
        ctx.Expect(ctx.TextBlockWith("Details panel") is null, "motion.transition: toggling again should remove the details");
        await Task.Delay(1500);

        // motion.drag-source / motion.drop-destination
        var dragMe = ctx.TextBlockWith("Drag me");
        ctx.Expect(dragMe is not null && AncestorsAndSelf(dragMe).OfType<FrameworkElement>().Any(e => e.CanDrag),
            "motion.drag-source: .draggable should make the view draggable (CanDrag)");
        var zoneText = ctx.TextBlockWith("Dropped: nothing");
        // AllowDrop is inherited, so the zone is the element that sets it; the label inherits it.
        var zone = zoneText is null ? null : AncestorsAndSelf(zoneText).OfType<FrameworkElement>()
            .FirstOrDefault(e => e.ReadLocalValue(UIElement.AllowDropProperty) is bool allow && allow);
        ctx.Expect(zone is not null && zoneText!.AllowDrop, "motion.drop-destination: .dropDestination should make the view, label included, accept drops (AllowDrop)");
        if (zone is not null && zoneText is not null)
        {
            var zb = ctx.BoundsOf(VisualTreeHelper.GetParent(zoneText) as FrameworkElement ?? zoneText);
            var tb = ctx.BoundsOf(zoneText);
            ctx.Expect(Math.Abs((zb.Top + zb.Bottom) / 2 - (tb.Top + tb.Bottom) / 2) < 2 && Math.Abs((zb.Left + zb.Right) / 2 - (tb.Left + tb.Right) / 2) < 2 && Math.Abs(zb.Width - 220) < 1,
                $"motion.drop-destination: the zone text should be centered in its 220x60 frame (frame {zb}, text {tb})");
        }
        if (zone is not null && ctx.Renderer?.HandleOf(zone) is ulong zoneHandle)
        {
            ctx.Renderer.DeliverDrop(zoneHandle, new[] { "hello", "world" });
            await Task.Delay(300);
            ctx.Expect(ctx.TextBlockWith("Dropped: hello,world") is not null,
                "motion.drop-destination: dropped items should reach the action (\"Dropped: hello,world\")");
        }
        else
        {
            ctx.Expect(false, "motion.drop-destination: the drop zone should map back to its node");
        }
        await ctx.CaptureAsync("motion");
    }

    private static IEnumerable<UIElement> AncestorsAndSelf(DependencyObject start)
    {
        for (var e = start; e is not null; e = VisualTreeHelper.GetParent(e))
        {
            if (e is UIElement u) yield return u;
        }
    }

    /// <summary>TepSlidersDemoView: what the native slider lacks, and when its thumb is held.</summary>
    private static async Task CheckSlidersAsync(HarnessContext ctx)
    {
        await ctx.CaptureAsync("start");
        Slider? Named(string name) => ctx.Find<Slider>(s => Microsoft.UI.Xaml.Automation.AutomationProperties.GetName(s) == name);
        static T? Part<T>(DependencyObject from, string name) where T : FrameworkElement
        {
            for (var i = 0; i < Microsoft.UI.Xaml.Media.VisualTreeHelper.GetChildrenCount(from); i++)
            {
                var child = Microsoft.UI.Xaml.Media.VisualTreeHelper.GetChild(from, i);
                if (child is T element && element.Name == name || (child = Part<T>(child, name)!) is not null) return (T)child;
            }
            return null;
        }
        if (Named("Level") is not { } level || Named("Balance") is not { } balance || Named("Part") is not { } part || Named("Bare") is not { } bare)
        {
            ctx.Expect(false, "controls.slider-details: four sliders should show");
            return;
        }
        Windows.Foundation.Rect Thumb(Slider slider) => ctx.BoundsOf(Part<FrameworkElement>(slider, "HorizontalThumb")!);
        static double Middle(Windows.Foundation.Rect r) => r.Left + r.Width / 2;

        // The labels stand under their values: 5 is where the thumb is.
        var five = ctx.BoundsOfText("At 5");
        ctx.Expect(five is { } label && Math.Abs(Middle(label) - Middle(Thumb(level))) < 1 && label.Top >= Thumb(level).Bottom - 6,
            $"controls.slider-details: the label of 5 should be under the thumb at 5 ({five} and {Thumb(level)})");
        ctx.Expect(ctx.BoundsOfText("At 0") is not null && ctx.BoundsOfText("At 10") is not null, "controls.slider-details: each label should show");

        var filled = Part<Grid>(balance, "HorizontalTemplate")!.Children.OfType<Microsoft.UI.Xaml.Shapes.Rectangle>().Last();
        var bounds = ctx.BoundsOf(filled);
        var track = ctx.BoundsOf(Part<FrameworkElement>(balance, "HorizontalTrackRect")!);
        // The thumb and each end are placed on whole pixels, which are as large as a unit at 100 %.
        ctx.Expect(Math.Abs(bounds.Left - Middle(Thumb(balance))) < 1.6 && Math.Abs(bounds.Right - Middle(track)) < 1.6,
            $"controls.slider-details: from the neutral 50 to 25 the track should be filled ({Middle(track):F1} to {Middle(Thumb(balance)):F1}), not {bounds.Right:F1} to {bounds.Left:F1}");
        ctx.Expect(Part<FrameworkElement>(bare, "HorizontalThumb") is { Opacity: 0 } && Part<FrameworkElement>(part, "HorizontalThumb") is { Opacity: 1 },
            "controls.slider-details: only the last slider should have no thumb");

        // As a key does. A slider from 0 to 1 without a step moves in small steps.
        ctx.Expect(part.StepFrequency < 0.01 && Math.Abs(part.SmallChange - 0.01) < 1e-9, $"controls.slider: without a step any value can be chosen (steps of {part.StepFrequency})");
        level.Value = 10;
        await ctx.ExpectSoonAsync("Level 8", "controls.slider-details: no more than the enabled 8 should be chosen");
        ctx.Expect(level.Value == 8, $"controls.slider-details: the thumb should stop at 8 too, not at {level.Value}");
        await ctx.ExpectSoonAsync("Held ()", "controls.slider: a change without the pointer is a beginning and an end");
        await ctx.CaptureAsync("end");

        using var mouse = ctx.TakeMouse();
        if (mouse is null) { ctx.Expect(false, "controls.slider: the harness window is not in the foreground, so the mouse was not used"); return; }
        var from = Thumb(part);
        await mouse.MoveAsync(new(Middle(from), from.Top + from.Height / 2));
        await mouse.LeftAsync(down: true);
        await mouse.MoveAsync(new(Middle(from) + 30, from.Top + from.Height / 2));
        await mouse.MoveAsync(new(Middle(from) + 60, from.Top + from.Height / 2));
        ctx.ExpectText("Held ()[");
        await mouse.LeftAsync(down: false);
        await ctx.ExpectSoonAsync("Held ()[]", "controls.slider: one drag should have one beginning and one end");
        ctx.Expect(part.Value > 0.51 && part.Value < 1, $"controls.slider: the thumb should have followed the pointer (at {part.Value})");
    }

    /// <summary>TepMovingRowsDemoView, with the mouse: a click still chooses a row, and a drag moves it.</summary>
    private static async Task CheckMovingRowsAsync(HarnessContext ctx)
    {
        await ctx.CaptureAsync("start");
        using var mouse = ctx.TakeMouse();
        if (mouse is null) { ctx.Expect(false, "lists.move: the harness window is not in the foreground, so the mouse was not used"); return; }
        var list = ctx.BoundsOf(ctx.TepElements().OfType<ScrollViewer>().First());
        Windows.Foundation.Point At(string row, bool atEnd = false)
        {
            var text = ctx.BoundsOfText(row)!.Value;
            return new(atEnd ? list.Right - 40 : text.Left + 6, text.Top + text.Height / 2);
        }
        Task Drag(Windows.Foundation.Point from, Windows.Foundation.Point to) => DragAsync(ctx, mouse, from, to);

        async Task Click(Windows.Foundation.Point at)
        {
            await mouse.MoveAsync(at);
            await mouse.LeftAsync(down: true);
            await mouse.LeftAsync(down: false);
        }
        await Click(At("Two"));
        await ctx.ExpectSoonAsync("Chosen Two", "lists.selection: a click should choose a row that can be moved");
        await ctx.CaptureAsync("chosen");
        await Click(At("Number 2", atEnd: false));
        await ctx.ExpectSoonAsync("Many 2", "lists.selection: a row with a menu and a button in it should be chosen by a click beside them");
        await Click(At("Number 1"));
        await ctx.ExpectSoonAsync("Many 1", "lists.selection: a click should select that row only, also where several can be selected");
        ctx.Expect(Item("Number 1, Number 2") is null, "lists.selection: a section should be no row, only the rows in it");
        await mouse.MoveAsync(At("Number 2"));
        await mouse.DoubleClickAsync();
        await ctx.ExpectSoonAsync("Opened 1", "gestures.tap: a double click should open a row, also when the app takes long over the first click");
        ctx.ExpectText("Many 2");
        Item("Number 1")?.AddToSelection();
        await ctx.ExpectSoonAsync("Many 1 2", "lists.selection: a row can be added to those selected");
        Item("Number 1")?.RemoveFromSelection();
        await ctx.ExpectSoonAsync("Many 2", "lists.selection: and one taken out");
        Item("Tagged")?.AddToSelection();
        await ctx.ExpectSoonAsync("Many 2 3", "lists.selection: a row with a tag can be added too");
        ctx.Expect(Item("Tagged") is { IsSelected: true }, "lists.selection: and says that it is selected");
        await Click(At("Tagged"));
        await ctx.ExpectSoonAsync("Many 3", "lists.selection: a click selects only the row with the tag");
        await Click(At("Number 2", atEnd: false));
        await ctx.ExpectSoonAsync("Many 2", "lists.selection: and one beside it only that");

        await mouse.MoveAsync(At("Spot"));
        await ctx.ExpectSoonAsync("Pointer over ", "gestures.hover: .onHover should tell that the pointer is over the view");
        await Click(At("Spot"));
        await ctx.ExpectSoonAsync("Pointer over tapped 6", "gestures.tap: a tap should tell where it was in the view");
        await mouse.MoveAsync(At("Field"));
        await ctx.ExpectSoonAsync("Pointer away moved 6", "gestures.hover: .onContinuousHover should tell where the pointer is");
        await mouse.MoveAsync(At("Opened 1"));
        await ctx.ExpectSoonAsync("Pointer away left", "gestures.hover: and that it left");
        await Click(At("Info 1"));
        await ctx.ExpectSoonAsync("Chosen info 1", "lists.selection: a button in a row should be pressed");
        ctx.ExpectText("Many 2");
        await Click(At("Two", atEnd: true));
        await ctx.ExpectSoonAsync("Chosen Two", "lists.selection: a row should be chosen by a click at its empty end too");

        Microsoft.UI.Xaml.Automation.Provider.ISelectionItemProvider? Item(string name) => ctx.TepElements().OfType<Grid>()
            .Select(g => Microsoft.UI.Xaml.Automation.Peers.FrameworkElementAutomationPeer.CreatePeerForElement(g))
            .Where(p => p?.GetName() == name).Select(p => p.GetPattern(Microsoft.UI.Xaml.Automation.Peers.PatternInterface.SelectionItem))
            .OfType<Microsoft.UI.Xaml.Automation.Provider.ISelectionItemProvider>().FirstOrDefault();
        ctx.Expect(Item("Two") is { IsSelected: true } && Item("Four") is { IsSelected: false }, "lists.selection: only the chosen row should say that it is selected");
        Item("Four")?.Select();
        await ctx.ExpectSoonAsync("Chosen Four", "lists.selection: a screen reader should be able to choose a row");
        Item("Two")?.Select();
        await ctx.ExpectSoonAsync("Chosen Two", "lists.selection: and another one after it");
        await Drag(At("One"), At("Three"));
        await ctx.ExpectSoonAsync("Tasks Two Three One Four", "lists.move: a row dropped on one further down should take its place");
        await Drag(At("Four", atEnd: true), At("Two", atEnd: true));
        await ctx.ExpectSoonAsync("Tasks Four Two Three One", "lists.move: a row should be dragged by its empty end too");
        await Drag(At("Blue"), At("Red"));
        await ctx.ExpectSoonAsync("Notes Blue Red Green", "lists.move: rows without a selection should move too");
        await Drag(At("Green", atEnd: true), At("Blue", atEnd: true));
        await ctx.ExpectSoonAsync("Notes Green Blue Red", "lists.move: a plain row should be dragged by its empty end too");
        ctx.ExpectText("Chosen Two");
        await Drag(At("Right"), At("Left"));
        await ctx.ExpectSoonAsync("Buttons Right Left", "lists.move: rows that are buttons should move too");
        ctx.ExpectText("Chosen Two"); // a drag is no press
    }

    private static async Task DragAsync(HarnessContext ctx, HarnessMouse mouse, Windows.Foundation.Point from, Windows.Foundation.Point to)
    {
        await mouse.MoveAsync(from);
        await mouse.LeftAsync(down: true);
        await mouse.MoveAsync(new(from.X, from.Y + 6));
        for (var i = 1; i <= 5; i++) await mouse.MoveAsync(new(from.X + (to.X - from.X) * i / 5, from.Y + (to.Y - from.Y) * i / 5));
        await ctx.CaptureAsync("dragging");
        await mouse.LeftAsync(down: false);
        await Task.Delay(500);
    }

    /// <summary>TepDragItemsDemoView, with the mouse: selected items go together, and the app hears of all of it.</summary>
    private static async Task CheckDragItemsAsync(HarnessContext ctx)
    {
        await ctx.CaptureAsync("start");
        using var mouse = ctx.TakeMouse();
        if (mouse is null) { ctx.Expect(false, "motion.drag-items: the harness window is not in the foreground, so the mouse was not used"); return; }
        Windows.Foundation.Point At(string text)
        {
            var box = ctx.BoundsOfText(text)!.Value;
            return new(box.Left + box.Width / 2, box.Top + box.Height / 2);
        }
        await DragAsync(ctx, mouse, At("Card 1"), At("Drop here"));
        await ctx.ExpectSoonAsync("Drag 1 dataTransferCompleted", "motion.drag-items: .onDragSessionUpdated should tell of the drag to its end");
        // The mouse stands on whole pixels.
        bool InTheMiddle(string before) => ctx.Find<TextBlock>(t => t.Text.StartsWith(before))?.Text is { } text
            && text[before.Length..].Split(' ').Select(double.Parse).ToArray() is [var x, var y] && Math.Abs(x - 150) < 2 && Math.Abs(y - 30) < 2;
        ctx.Expect(InTheMiddle("Got 1 and 3 at "), "motion.drag-items: the selected items should arrive together, and the place where they were dropped");
        ctx.Expect(InTheMiddle("Over "), "motion.drag-items: .onDropSessionUpdated should tell where the drag is");
        await DragAsync(ctx, mouse, At("Card 2"), At("Drop here"));
        ctx.ExpectText("Drag 1 dataTransferCompleted"); // its container has no such item
        await DragAsync(ctx, mouse, At("Card 3"), At("Not here"));
        await ctx.ExpectSoonAsync("Drag 2 cancelled", "motion.drag-items: a refused drop should end the drag as cancelled");
        ctx.ExpectText("Refused 0");
    }

    private const int WindowDrags = 3;

    /// <summary>TepRowDropsDemoView: drops beside a row or on it, and the line that shows where.</summary>
    private static async Task CheckRowDropsAsync(HarnessContext ctx)
    {
        await Task.Delay(300);
        await ctx.CaptureAsync("start");
        // The nearest view around a text that takes drops, and the widget it stands for.
        (FrameworkElement Row, ulong Handle)? RowOf(string label)
        {
            ulong? handle = null;
            for (DependencyObject? at = ctx.TextBlockWith(label); at is not null; at = VisualTreeHelper.GetParent(at))
            {
                if (at is not FrameworkElement element) continue;
                handle ??= ctx.Renderer?.HandleOf(element) is { } h && ctx.Renderer.DropsOnRow(h) is not null ? h : null;
                if (handle is { } found && element.ReadLocalValue(UIElement.AllowDropProperty) is true) return (element, found);
            }
            return null;
        }
        if (RowOf("Row one") is not { } one || RowOf("Row two") is not { } two || RowOf("Plank one") is not { } plank)
        {
            ctx.Expect(false, "lists.insert: the rows should take drops");
            return;
        }
        ctx.Expect(one.Row.ActualWidth > ctx.BoundsOfText("Row one")!.Value.Width * 3, $"lists.insert: the whole width of a row should take drops, not {one.Row.ActualWidth:F0}");
        ctx.Expect(RowOf("Plank two") is null, "lists.insert: a row that takes no drops shouldn't");
        // lists.insert: on the upper half it goes before the row, on the lower half after it.
        foreach (var (row, part, expected) in new[] { (one, 0.2, "Got x at 0"), (one, 0.8, "Got x at 1"), (two, 0.8, "Got x at 2"), (plank, 0.5, "Got x on it") })
        {
            ctx.Renderer!.DeliverDrop(row.Handle, ["x"], 5, row.Row.ActualHeight * part);
            await ctx.ExpectSoonAsync(expected, $"lists.insert: a drop at {part:P0} of a row should say '{expected}'");
        }

        // motion.drag-preview: the app's own picture under the pointer, with its padding.
        ulong? DraggedBy(string label)
        {
            for (DependencyObject? at = ctx.TextBlockWith(label); at is not null; at = VisualTreeHelper.GetParent(at))
                if (at is FrameworkElement element && ctx.Renderer!.HandleOf(element) is { } h && ctx.Renderer.HasDragPayload(h)) return h;
            return null;
        }
        var picture = DraggedBy("Pictured") is { } pictured ? await ctx.Renderer!.DragPreviewOfAsync(pictured) : null;
        var points = ctx.Root.XamlRoot.RasterizationScale;
        ctx.Expect(picture is not null && Math.Abs(picture.PixelWidth - 140 * points) < 2 && Math.Abs(picture.PixelHeight - 60 * points) < 2,
            $"motion.drag-preview: the picture should be 140x60 points, not {picture?.PixelWidth}x{picture?.PixelHeight} pixels");
        if (picture is not null)
        {
            var buffer = new Windows.Storage.Streams.Buffer((uint)(picture.PixelWidth * picture.PixelHeight * 4));
            picture.CopyToBuffer(buffer);
            var bytes = System.Runtime.InteropServices.WindowsRuntime.WindowsRuntimeBufferExtensions.ToArray(buffer);
            var center = (picture.PixelHeight / 2 * picture.PixelWidth + picture.PixelWidth / 2) * 4;
            ctx.Expect(bytes[center + 2] > 180 && bytes[center + 1] < 110 && bytes[center + 3] == 255 && bytes[3] == 0,
                $"motion.drag-preview: it should be red with clear edges (middle {bytes[center + 2]},{bytes[center + 1]},{bytes[center]},{bytes[center + 3]}; corner {bytes[3]})");
        }
        ctx.Expect(DraggedBy("Chip") is { } plain && await ctx.Renderer!.DragPreviewOfAsync(plain) is null, "motion.drag-preview: without one, the view itself is shown");

        // containers.arrangement: an empty part of the view in front lets a click through to the one behind.
        var behind = ctx.TextBlockWith("Behind")!;
        var middle = behind.TransformToVisual(null).TransformPoint(new(behind.ActualWidth / 2, behind.ActualHeight / 2));
        var top = VisualTreeHelper.FindElementsInHostCoordinates(middle, behind.XamlRoot.Content).FirstOrDefault();
        ctx.Expect(ReferenceEquals(top, behind), $"containers.arrangement: a click on an empty part should reach the view behind, not {top?.GetType().Name}");

        using var mouse = ctx.TakeMouse();
        if (mouse is null) { ctx.Expect(false, "lists.insert: the harness window is not in the foreground, so the mouse was not used"); return; }
        Windows.Foundation.Point At(FrameworkElement row, double part)
        {
            var box = ctx.BoundsOf(row);
            return new(box.Left + 60, box.Top + box.Height * part);
        }
        float? Line(FrameworkElement row) => (Microsoft.UI.Xaml.Hosting.ElementCompositionPreview.GetElementChildVisual(row) as Microsoft.UI.Composition.SpriteVisual)?.Offset.Y;
        var chip = ctx.BoundsOfText("Chip")!.Value;
        var from = new Windows.Foundation.Point(chip.Left + chip.Width / 2, chip.Top + chip.Height / 2);
        await mouse.MoveAsync(from);
        await mouse.LeftAsync(down: true);
        for (var i = 1; i <= 4; i++) await mouse.MoveAsync(new(from.X, from.Y + 3 * i));
        await mouse.MoveAsync(At(one.Row, 0.25));
        await Task.Delay(300);
        ctx.Expect(Line(one.Row) == 0, $"lists.insert: over its upper half, a line should be at the top of the row ({Line(one.Row)})");
        await mouse.MoveAsync(At(one.Row, 0.75));
        await Task.Delay(300);
        ctx.Expect(Line(one.Row) > one.Row.ActualHeight - 4, $"lists.insert: over its lower half, at the bottom ({Line(one.Row)})");
        await ctx.CaptureAsync("dragging");
        await mouse.LeftAsync(down: false);
        await ctx.ExpectSoonAsync("Got chip at 1", "lists.insert: the text should arrive at the place of the line");
        ctx.Expect(Line(one.Row) is null, "lists.insert: the line should go with the drag");

        // motion.drag-preview: a drag that shows the app's red picture around the pointer.
        var drawn = ctx.BoundsOfText("Pictured")!.Value;
        from = new(drawn.Left + drawn.Width / 2, drawn.Top + drawn.Height / 2);
        await mouse.MoveAsync(from);
        await mouse.LeftAsync(down: true);
        for (var i = 1; i <= 4; i++) await mouse.MoveAsync(new(from.X, from.Y + 3 * i));
        var over = At(two.Row, 0.75);
        await mouse.MoveAsync(over);
        await Task.Delay(300);
        var seen = await mouse.ColorAtAsync(new(over.X - 30, over.Y - 8));
        ctx.Expect(seen.R > seen.G + 60 && seen.R > seen.B + 60, $"motion.drag-preview: the red picture should be around the pointer, not {seen}");
        await mouse.LeftAsync(down: false);
        await ctx.ExpectSoonAsync("Got pictured at 2", "motion.drag-preview: what has a preview should arrive too");

        // motion.spring-loading: a button is pressed by holding something over it, not by passing over it or letting go there.
        var hold = ctx.BoundsOfText("Hold here")!.Value;
        var onButton = new Windows.Foundation.Point(hold.Left + hold.Width / 2, hold.Top + hold.Height / 2);
        from = new(chip.Left + chip.Width / 2, chip.Top + chip.Height / 2);
        await mouse.MoveAsync(from);
        await mouse.LeftAsync(down: true);
        for (var i = 1; i <= 4; i++) await mouse.MoveAsync(new(from.X, from.Y + 3 * i));
        await mouse.MoveAsync(onButton);
        await mouse.MoveAsync(At(one.Row, 0.75));
        await Task.Delay(1000);
        ctx.Expect(ctx.TextBlockWith("Presses 0") is not null, "motion.spring-loading: passing over the button shouldn't press it");
        await mouse.MoveAsync(onButton);
        await ctx.ExpectSoonAsync("Presses 1", "motion.spring-loading: holding something over the button should press it");
        await Task.Delay(1000);
        ctx.Expect(ctx.TextBlockWith("Presses 1") is not null, "motion.spring-loading: once");
        await mouse.LeftAsync(down: false);
        await Task.Delay(300);
        ctx.Expect(ctx.TextBlockWith("Presses 1") is not null && ctx.TextBlockWith("Got pictured at 2") is not null, "motion.spring-loading: the button takes no drop");

        // scenes.window-drag: a view that moves its window, each time, and only until the button is up.
        var window = ctx.Window.AppWindow;
        for (var time = 1; time <= WindowDrags; time++)
        {
            var (was, grip) = (window.Position, ctx.BoundsOfText("Move me")!.Value);
            var start = new Windows.Foundation.Point(grip.Left + grip.Width / 2, grip.Top + grip.Height / 2);
            await mouse.MoveAsync(start);
            NativeInput.GetCursorPos(out var pressed);
            await mouse.LeftAsync(down: true);
            for (var i = 1; i <= 4; i++)
            {
                // The point is one of the window, which moves along.
                var scale = ctx.Window.Content.XamlRoot.RasterizationScale;
                await mouse.MoveAsync(new(start.X + 8 * i - (window.Position.X - was.X) / scale, start.Y + 8 * i - (window.Position.Y - was.Y) / scale));
            }
            NativeInput.GetCursorPos(out var released);
            await mouse.LeftAsync(down: false);
            var (x, y) = (window.Position.X - was.X, window.Position.Y - was.Y);
            // It begins a few points after the press, when the drag is known to be one.
            var (offX, offY) = (released.X - pressed.X - x, released.Y - pressed.Y - y);
            ctx.Expect(x > 0 && y > 0 && offX is >= 0 and <= 20 && offY is >= 0 and <= 20,
                $"scenes.window-drag: drag {time} moved the window by {x},{y}, and the mouse by {released.X - pressed.X},{released.Y - pressed.Y} ({(ctx.Window as TepWinUIWindow)?.MoveReport})");
            var there = window.Position;
            await mouse.MoveAsync(new(start.X + 30, start.Y + 30));
            ctx.Expect(window.Position == there, $"scenes.window-drag: after drag {time} the window should stay when the button is up ({(ctx.Window as TepWinUIWindow)?.MoveReport})");
            window.Move(was);
            await Task.Delay(100);
        }

        // A maximized one gets its own size back, and stays under the mouse.
        var presenter = (Microsoft.UI.Windowing.OverlappedPresenter)window.Presenter;
        var size = window.Size;
        presenter.Maximize();
        await Task.Delay(500);
        var wide = ctx.BoundsOfText("Move me")!.Value;
        var onGrip = new Windows.Foundation.Point(wide.Left + wide.Width / 2, wide.Top + wide.Height / 2);
        await mouse.MoveAsync(onGrip);
        await mouse.LeftAsync(down: true);
        await mouse.MoveAsync(new(onGrip.X + 8, onGrip.Y + 8));
        await Task.Delay(300);
        NativeInput.GetCursorPos(out var at);
        ctx.Expect(presenter.State == Microsoft.UI.Windowing.OverlappedPresenterState.Restored && window.Size == size, $"scenes.window-drag: a maximized window should get its size back ({presenter.State}, {(ctx.Window as TepWinUIWindow)?.MoveReport})");
        ctx.Expect(at.X >= window.Position.X && at.X <= window.Position.X + window.Size.Width && at.Y >= window.Position.Y && at.Y <= window.Position.Y + window.Size.Height, "scenes.window-drag: the restored window should be under the mouse");
        await mouse.LeftAsync(down: false);
    }

    /// <summary>TepPagesDemoView: the native dots under pages, and a text editor without its box.</summary>
    private static async Task CheckPagesAsync(HarnessContext ctx)
    {
        await ctx.CaptureAsync("start");
        PipsPager? Dots(string page)
        {
            DependencyObject? at = ctx.TextBlockWith(page);
            while (at is not null and not TepPageHost) at = Microsoft.UI.Xaml.Media.VisualTreeHelper.GetParent(at);
            return at is TepPageHost host ? ((Border)host.Children[1]).Child as PipsPager : null;
        }
        static bool Shows(FrameworkElement? element) => element is { Parent: Border { Visibility: Visibility.Visible } };
        static bool HasBackground(FrameworkElement? element) => element is { Parent: Border { Background: not null } };

        var dots = Dots("Page one");
        ctx.Expect(Shows(dots) && dots!.NumberOfPages == 3 && dots.SelectedPageIndex == 0, "styles.page-dots: three pages should have three dots, with the first chosen");
        ctx.Expect(HasBackground(dots), "styles.page-dots: .indexViewStyle(.page(backgroundDisplayMode: .always)) should put a background behind the dots");
        ctx.Expect(ctx.TextBlockWith("Page two") is null, "styles.page-dots: only the chosen page should show");
        var bare = Dots("Bare two");
        ctx.Expect(bare is not null && !Shows(bare), "styles.page-dots: with .never there should be no dots");
        if (dots is null) return;

        dots.SelectedPageIndex = 1; // as a press on the second dot does
        await ctx.ExpectSoonAsync("On page 1", "styles.page-dots: a dot should choose its page");
        ctx.Expect(ctx.TextBlockWith("Page two") is not null && ctx.TextBlockWith("Page one") is null, "styles.page-dots: the page of the dot should show");
        await ctx.InvokeButtonAsync("Last page");
        await ctx.ExpectSoonAsync("On page 2", "styles.page-dots: the app should choose a page too");
        ctx.Expect(dots.SelectedPageIndex == 2 && ReferenceEquals(Dots("Page three"), dots), "styles.page-dots: the dots should follow the app");
        await ctx.InvokeButtonAsync("Other bare page");
        await ctx.ExpectSoonAsync("Bare one", "styles.page-dots: a page without dots should change too");

        TextBox? Editor(string text) => ctx.Find<TextBox>(b => b.Text == text);
        ctx.Expect(Editor("A plain note") is { AcceptsReturn: true, BorderThickness: { Left: 0, Bottom: 0 } }, "styles.text-editor: a plain editor should have no border");
        ctx.Expect(Editor("A framed note") is { AcceptsReturn: true, BorderThickness: { Left: > 0 } }, "styles.text-editor: any other editor keeps its box");
        await ctx.CaptureAsync("end");
    }

    private static async Task CheckStylesAsync(HarnessContext ctx)
    {
        // styles.button-height: bordered buttons are one height whatever is in them; plain ones hug.
        foreach (var name in new[] { "Icon only", "Small text", "Text" })
        {
            var button = ctx.TepElements().OfType<Button>().FirstOrDefault(b => Microsoft.UI.Xaml.Automation.AutomationProperties.GetName(b) == name);
            ctx.Expect(button is not null && Math.Abs(button.ActualHeight - 32) <= 0.7, $"styles.button-height: '{name}' should be 32 high (was {button?.ActualHeight:F1})");
        }
        var hugging = ctx.TepElements().OfType<Button>().FirstOrDefault(b => Microsoft.UI.Xaml.Automation.AutomationProperties.GetName(b) == "Plain icon");
        ctx.Expect(hugging is { ActualHeight: > 0 and < 28 }, $"styles.button-height: a plain button should hug its icon (was {hugging?.ActualHeight:F1})");
        var low = ctx.TepElements().OfType<Button>().FirstOrDefault(b => Microsoft.UI.Xaml.Automation.AutomationProperties.GetName(b) == "Low");
        ctx.Expect(low is not null && Math.Abs(low.ActualHeight - 24) <= 0.7, $"styles.button-height: .frame(height: 24) should win (was {low?.ActualHeight:F1})");

        ctx.Expect(hugging?.Content is FontIcon { FontSize: 16 }, "symbols.size: a symbol with no font should be 16, to go with body text");

        // styles.menu-prominent: a prominent Menu is filled with the accent color, as a prominent button is, and keeps its arrow.
        var mainMenu = ctx.Find<DropDownButton>(b => VisualTreeDump.TextOf(b) == "Main");
        ctx.Expect(mainMenu is not null, "styles.menu-prominent: the menu is missing");
        if (mainMenu is not null)
        {
            static Windows.UI.Color? ColorOf(object? brush) => (brush as SolidColorBrush)?.Color;
            var twin = new Button { Content = "Main", Style = (Style)Application.Current.Resources["AccentButtonStyle"] };
            var row = (Panel)VisualTreeHelper.GetParent(mainMenu);
            row.Children.Add(twin);
            row.UpdateLayout();
            var (fill, label) = (ColorOf(twin.Background), ColorOf(twin.Foreground));
            row.Children.Remove(twin);
            ctx.Expect(fill is not null && ColorOf(mainMenu.Background) == fill, $"styles.menu-prominent: it should be filled with {fill} (was {ColorOf(mainMenu.Background)})");
            ctx.Expect(label is not null && ColorOf(mainMenu.Foreground) == label, $"styles.menu-prominent: its label should be {label} (was {ColorOf(mainMenu.Foreground)})");
            var arrow = VisualTreeDump.Walk(mainMenu).OfType<FrameworkElement>().FirstOrDefault(e => e.Name is "ChevronIcon");
            ctx.Expect(arrow is { ActualWidth: > 0 }, "styles.menu-prominent: the arrow is missing");
            ctx.Expect(mainMenu.Resources.TryGetValue("ButtonBackgroundPointerOver", out var over) && over is SolidColorBrush hovered && hovered.Color.A > 0 && (hovered.Color, hovered.Opacity) != (fill, 1.0), "styles.menu-prominent: it should stay filled, a little fainter, under the pointer");
        }

        // styles.link-label: a link shows its own label, not its address, and is named by it.
        var link = ctx.TepElements().OfType<HyperlinkButton>().FirstOrDefault();
        ctx.Expect(link is { Content: UIElement } && ctx.TextBlockWith("Our site") is not null
                && ctx.TextBlockWith("https://example.com/site") is null
                && Microsoft.UI.Xaml.Automation.AutomationProperties.GetName(link) == "Our site",
            $"styles.link-label: the link should show and be named 'Our site' (named '{(link is null ? "no link" : Microsoft.UI.Xaml.Automation.AutomationProperties.GetName(link))}')");

        // styles.link-bordered: a link in a bordered style is a push button, as high as the others.
        var bordered = ctx.Find<Button>(b => Microsoft.UI.Xaml.Automation.AutomationProperties.GetName(b) == "Our terms" || b.Content is "Our terms" || VisualTreeDump.TextOf(b) == "Our terms");
        ctx.Expect(bordered is { ActualHeight: > 31 and < 33, BorderThickness.Left: > 0, Padding.Left: > 0 },
            $"styles.link-bordered: the link should be a push button (was {bordered?.ActualHeight:F1} high, border {bordered?.BorderThickness.Left}, padding {bordered?.Padding.Left})");

        // styles.minimum-scale: a line gets smaller to fit its frame, no smaller than its limit, and one that fits stays.
        (double Scale, double Width, bool Cut) Line(string text) => ctx.TextBlockWith(text) is { } line
            ? (line.TransformToVisual(ctx.Root).TransformBounds(new Windows.Foundation.Rect(0, 0, 100, 1)).Width / 100, ctx.BoundsOf(line).Width, line.IsTextTrimmed)
            : default;
        var (shrunk, smallest, whole) = (Line("A bit too wide"), Line("Wide even at half its size"), Line("Fits"));
        ctx.Expect(shrunk is { Scale: > 0.5 and < 1, Width: > 68 and < 70.7, Cut: false }, $"styles.minimum-scale: a line should shrink to its frame (was {shrunk})");
        ctx.Expect(smallest is { Scale: 0.5, Width: < 70.7, Cut: true }, $"styles.minimum-scale: a line should stop at its limit and be cut (was {smallest})");
        var shadow = ctx.TepElements().OfType<Canvas>()
            .Select(c => Microsoft.UI.Xaml.Hosting.ElementCompositionPreview.GetElementChildVisual(c)).OfType<Microsoft.UI.Composition.SpriteVisual>()
            .FirstOrDefault(v => v is { IsVisible: true, Shadow: not null });
        ctx.Expect(shadow is not null && Math.Abs(shadow.Size.X - shrunk.Width) < 1, $"styles.minimum-scale: a line's shadow should shrink with it (was {shadow?.Size.X} wide)");
        ctx.Expect(whole is { Scale: 1, Width: > 10 and < 50, Cut: false }, $"styles.minimum-scale: a line that fits should stay (was {whole})");

        // styles.field-height: a one-line field and a button in a row are one height.
        var field = ctx.TepElements().OfType<TextBox>().FirstOrDefault(t => t.PlaceholderText == "Rounded field");
        ctx.Expect(field is not null && Math.Abs(field.ActualHeight - 32) <= 0.7, $"styles.field-height: a field should be 32 high (was {field?.ActualHeight:F1})");

        // styles.picker-segmented-edge: the first label starts where the picker does.
        var first = ctx.Find<TepSelectorBar>(_ => true) is { } edgeHost
            ? VisualTreeDump.Walk(edgeHost).OfType<TextBlock>().FirstOrDefault(t => t.Text == "S")?.TransformToVisual(edgeHost).TransformPoint(new Windows.Foundation.Point(0, 0)).X
            : null;
        ctx.Expect(first is double x && Math.Abs(x) <= 1, $"styles.picker-segmented-edge: 'S' should start at the picker's edge (was {first:F1})");

        // styles.picker-segmented: a SelectorBar with the options, selecting one updates the binding.
        var segmentedHost = ctx.Find<TepSelectorBar>(_ => true);
        var segmented = segmentedHost?.Bar;
        ctx.Expect(segmented is not null && segmented.Items.Select(i => i.Text).SequenceEqual(new[] { "S", "M", "L" }) && segmented.SelectedItem == segmented.Items[1],
            "styles.picker-segmented: .segmented should be a SelectorBar S/M/L with M selected");
        if (segmented is not null)
        {
            segmented.SelectedItem = segmented.Items[2];
            await Task.Delay(300);
            ctx.Expect(ctx.TextBlockWith("Size: 2 Flavor: 0") is not null, "styles.picker-segmented: choosing L should update the selection");

            // styles.picker-segmented-overflow: what does not fit is in the More menu, the selection never is.
            segmentedHost!.MaxWidth = 66;   // S, M and L are about 76 across
            await Task.Delay(300);
            var menu = (segmentedHost.More.Flyout as MenuFlyout)?.Items.OfType<MenuFlyoutItem>().Select(i => i.Text).ToList();
            ctx.Expect(segmented.Items.Select(i => i.Text).SequenceEqual(new[] { "L" }) && segmented.SelectedItem == segmented.Items[0]
                    && menu is not null && menu.SequenceEqual(new[] { "S", "M" }),
                $"styles.picker-segmented-overflow: a narrow picker should show L with S and M under More (shown [{string.Join(", ", segmented.Items.Select(i => i.Text))}], menu [{string.Join(", ", menu ?? new List<string>())}], width {segmentedHost.ActualWidth:0}, More {segmentedHost.More.DesiredSize.Width:0})");
            await ctx.CaptureAsync("styles-overflow");
            segmentedHost.MaxWidth = double.PositiveInfinity;
            await Task.Delay(300);
            ctx.Expect(segmented.Items.Count == 3 && segmented.SelectedItem == segmented.Items[2] && ctx.TextBlockWith("Size: 2 Flavor: 0") is not null,
                "styles.picker-segmented-overflow: with room again every option should return, the selection unchanged");
        }

        // styles.picker-inline: radio buttons under the label.
        var radios = ctx.Find<RadioButtons>(_ => true);
        var shownRadios = radios is null ? new List<string>() : Descendants(radios).OfType<RadioButton>().Where(r => r.ActualHeight > 0).Select(r => r.Content?.ToString() ?? "").ToList();
        ctx.Expect(radios is { Header: "Flavor", SelectedIndex: 0 } && shownRadios.SequenceEqual(new[] { "Vanilla", "Mint" }),
            $"styles.picker-inline: .inline should be RadioButtons 'Flavor' showing Vanilla (selected) and Mint (header {radios?.Header}, index {radios?.SelectedIndex}, shown [{string.Join(", ", shownRadios)}])");
        if (radios is not null)
        {
            radios.SelectedIndex = 1;
            await Task.Delay(300);
            ctx.Expect(ctx.TextBlockWith("Size: 2 Flavor: 1") is not null, "styles.picker-inline: choosing Mint should update the selection");
        }

        // styles.textfield: .plain has no box or border; .roundedBorder keeps the Fluent box.
        var boxes = ctx.TepElements().OfType<TextBox>().ToList();
        var plainBox = boxes.FirstOrDefault(b => b.PlaceholderText == "Plain field");
        var roundBox = boxes.FirstOrDefault(b => b.PlaceholderText == "Rounded field");
        ctx.Expect(plainBox is { BorderThickness.Bottom: 0 } && plainBox.Resources.ContainsKey("TextControlBackground"),
            "styles.textfield: .plain should have no border or background");
        ctx.Expect(roundBox is not null && roundBox.BorderThickness.Bottom > 0, "styles.textfield: .roundedBorder should keep its border");

        // styles.tint: the toggle's accent (on fill) is the tint.
        var toggle = ctx.Find<ToggleSwitch>(_ => true);
        // The switch's on track as drawn by its template (SwitchKnobBounds).
        static IEnumerable<DependencyObject> Descendants(DependencyObject root)
        {
            for (var i = 0; i < VisualTreeHelper.GetChildrenCount(root); i++)
            {
                var c = VisualTreeHelper.GetChild(root, i);
                yield return c;
                foreach (var d in Descendants(c)) yield return d;
            }
        }
        var knob = toggle is null ? null : Descendants(toggle).OfType<Microsoft.UI.Xaml.Shapes.Rectangle>().FirstOrDefault(r => r.Name == "SwitchKnobBounds");
        var tint = (knob?.Fill as SolidColorBrush)?.Color;
        ctx.Expect(tint is { R: > 200, G: > 80 and < 200, B: < 80 },
            $"styles.tint: .tint(.orange) should make the switch's on fill orange (was {tint?.ToString() ?? "unset"})");

        // styles.list-inset: rows on a rounded card.
        var drafts = ctx.TextBlockWith("Drafts");
        var card = drafts is null ? null : FindAncestor<StackPanel>(drafts, p => p.CornerRadius.TopLeft == 8 && p.Background is not null);
        ctx.Expect(card is not null && ctx.BoundsOfText("Drafts") is { Height: > 0 } d && ctx.BoundsOf(card).Bottom >= d.Bottom,
            "styles.list-inset: .inset should draw the (visible) rows on a rounded card");

        // styles.badge: a row's badge sits at its trailing edge; a tab's badge is on its tab.
        var badge = ctx.TepElements().OfType<InfoBadge>().FirstOrDefault(b => b.Value == 3);
        var inbox = ctx.BoundsOfText("Inbox");
        ctx.Expect(badge is not null && inbox is { } ib && ctx.BoundsOf(badge).Left > ib.Right && card is not null && ctx.BoundsOf(badge).Right <= ctx.BoundsOf(card).Right,
            "styles.badge: Text(\"Inbox\").badge(3) should show a 3 at the row's trailing edge");
        var tab = ctx.Find<NavigationViewItem>(i => i.Content as string == "Controls");
        ctx.Expect(tab?.InfoBadge is { Value: 2 }, "styles.badge: the Controls tab should carry a badge of 2");

        // styles.image-mode: named image, resizable, fit vs fill.
        var images = ctx.TepElements().OfType<Microsoft.UI.Xaml.Controls.Image>().ToList();
        ctx.Expect(images.Count == 2 && images.All(i => i.Source is not null), $"styles.image-mode: both Image(\"tepui-sample\") views should load (found {images.Count})");
        ctx.Expect(images.Any(i => i.Stretch == Stretch.Uniform) && images.Any(i => i.Stretch == Stretch.UniformToFill),
            "styles.image-mode: .fit should be Uniform and .fill UniformToFill");
        foreach (var img in images)
        {
            // The frame is 80x60 in layout; .fit draws inside it, .fill covers it (and, unclipped, beyond).
            var slot = Microsoft.UI.Xaml.Controls.Primitives.LayoutInformation.GetLayoutSlot(img);
            var b = ctx.BoundsOf(img);
            ctx.Expect(Math.Abs(slot.Width - 80) <= 1 && Math.Abs(slot.Height - 60) <= 1, $"styles.image-mode: each image should take an 80x60 frame ({slot.Width:F0}x{slot.Height:F0})");
            ctx.Expect(img.Stretch == Stretch.Uniform ? b.Width <= 81 && b.Height <= 61 : b.Width >= 79 && b.Height >= 59,
                $"styles.image-mode: {img.Stretch} drew {b.Width:F0}x{b.Height:F0}");
        }
        await ctx.CaptureAsync("styles");
    }

    private static T? FindAncestor<T>(DependencyObject start, Func<T, bool> predicate) where T : DependencyObject
    {
        for (var d = VisualTreeHelper.GetParent(start); d is not null; d = VisualTreeHelper.GetParent(d))
        {
            if (d is T t && predicate(t)) return t;
        }
        return null;
    }

    /// <summary>
    /// TepPresentationDemoView: alert, confirmationDialog, sheet and popover show as a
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

        // present.confirmation.long-choices: a title too long for a dialog's own button is never cut off.
        await ctx.InvokeButtonAsync("Leave Page");
        await Task.Delay(500);
        var leave = ctx.OpenDialog();
        ctx.Expect(leave is { PrimaryButtonText: "", SecondaryButtonText: "", CloseButtonText: "Cancel" },
            $"confirmationDialog: long choices should be a column with Cancel below (own buttons '{leave?.PrimaryButtonText}', '{leave?.SecondaryButtonText}')");
        await ctx.CaptureAsync("confirmation-long");
        await ctx.InvokePopupButtonAsync("Leave and Remove Everything Here");
        await Task.Delay(500);
        ctx.ExpectText("Status: removed");
        ctx.Expect(ctx.OpenDialog() is null, "confirmationDialog: should close after a long choice");

        // present.sheet.dismiss: content shows; dismiss() and Escape both close it and run onDismiss.
        await ctx.InvokeButtonAsync("Show Sheet");
        await Task.Delay(500);
        ctx.Expect(ctx.OpenDialog() is not null && ctx.PopupHasText("Sheet body"), "sheet: should open showing 'Sheet body'");
        await ctx.CaptureAsync("sheet");

        // present.nested: an alert from a sheet shows above it, and answers without closing it.
        ContentDialog? Alert() => ctx.AllIncludingPopups().OfType<ContentDialog>().FirstOrDefault(d => d.Title as string == "Really?");
        foreach (var answer in new[] { "Yes", "No" })
        {
            await ctx.InvokePopupButtonAsync("Ask");
            await Task.Delay(500);
            if (Alert() is { } nested)
            {
                var area = ctx.BoundsOf(nested);
                ctx.Expect(area.Width >= ctx.Root.XamlRoot.Size.Width - 1, $"present.nested: the alert should cover the window (was {area.Width:F0} wide)");
                ctx.Expect(VisualTreeHelper.GetParent(nested) is Panel { Background: SolidColorBrush { Color.A: > 40 } }, "present.nested: the sheet under the alert should be dimmed");
                ctx.Expect(VisualTreeDump.Walk(nested).OfType<Control>().Any(c => c.FocusState != FocusState.Unfocused), "present.nested: the alert should have the focus");
                await ctx.CaptureAsync("nested");
            }
            else ctx.Expect(false, "present.nested: an alert should open above the sheet");
            ctx.Expect(ctx.PopupHasText("Sheet body"), "present.nested: the sheet should stay open under the alert");
            await ctx.InvokePopupButtonAsync(answer);
            await Task.Delay(500);
            ctx.Expect(Alert() is null, "present.nested: the alert should close after its action");
            ctx.Expect(ctx.PopupHasText($"Answer: {answer.ToLowerInvariant()}"), $"present.nested: '{answer}' should reach the open sheet");
        }
        await ctx.InvokePopupButtonAsync("Done");
        await Task.Delay(500);
        ctx.Expect(ctx.OpenDialog() is null, "sheet: dismiss() should close it");
        ctx.ExpectText("Sheet dismissals: 1");
        await ctx.InvokeButtonAsync("Show Sheet");
        await Task.Delay(500);
        ctx.OpenDialog()?.Hide(); // as Escape does
        await Task.Delay(500);
        ctx.ExpectText("Sheet dismissals: 2");

        // present.sheet.room: at least 500 high where the window has that; in a lower one its end stays above the footer.
        await ctx.InvokeButtonAsync("Show Roomy");
        await Task.Delay(600);
        (double Height, double Clear) Roomy()
        {
            var texts = ctx.AllIncludingPopups().OfType<TextBlock>().ToList();
            var close = ctx.AllIncludingPopups().OfType<Button>().First(b => VisualTreeDump.TextOf(b) == "Close roomy");
            var last = ctx.BoundsOf(texts.First(t => t.Text == "Last line"));
            return (last.Bottom - ctx.BoundsOf(texts.First(t => t.Text == "Roomy")).Top, ctx.BoundsOf(close).Top - 17 - last.Bottom);
        }
        var full = ctx.Window.AppWindow.Size;
        var roomy = Roomy();
        ctx.Expect(Math.Abs(roomy.Height - 484) < 2 && Math.Abs(roomy.Clear) < 2, $"sheet.room: 500 high, title 16 from the top, and the footer right below (was {roomy.Height + 16:F0}, {roomy.Clear:F0} above the footer)");
        ctx.Window.AppWindow.Resize(new Windows.Graphics.SizeInt32(full.Width, full.Height * 2 / 3));
        await Task.Delay(600);
        var low = Roomy();
        ctx.Expect(low.Height < roomy.Height - 40 && Math.Abs(low.Clear) < 2, $"sheet.room: in a low window it should be lower, its end above the footer (was {low.Height + 16:F0} high, {low.Clear:F0} above the footer)");
        await ctx.CaptureAsync("sheet-room");
        ctx.Window.AppWindow.Resize(full);
        await Task.Delay(600);
        ctx.Expect(Math.Abs(Roomy().Height - roomy.Height) < 2, $"sheet.room: its height should return with the window's (was {Roomy().Height + 16:F0})");
        await ctx.InvokePopupButtonAsync("Close roomy");
        await Task.Delay(500);

        // present.sheet.form: the ideal size asked for, buttons in a trailing footer (Cancel last),
        // and the text field stays in place while its text changes.
        await ctx.InvokeButtonAsync("Show Form");
        await Task.Delay(600);
        var field = ctx.AllIncludingPopups().OfType<TextBox>().FirstOrDefault();
        Button? PopupButton(string label) => ctx.AllIncludingPopups().OfType<Button>().FirstOrDefault(b => VisualTreeDump.TextOf(b) == label);
        if (field is not null && PopupButton("Save") is { } save && PopupButton("Cancel") is { } cancelButton)
        {
            var fieldBounds = ctx.BoundsOf(field);
            ctx.Expect(Math.Abs(fieldBounds.Width - (440 - 48)) < 3, $"sheet.form: a 440-wide sheet has a 392-wide field (was {fieldBounds.Width:F0})");
            var (s, c) = (ctx.BoundsOf(save), ctx.BoundsOf(cancelButton));
            ctx.Expect(c.Left >= s.Right && Math.Abs(c.Right - (fieldBounds.Right + 24 - 16)) < 3, $"sheet.form: Save then Cancel, 16 from the trailing edge like the title (field, padded 24, ends {fieldBounds.Right:F0}; Save {s.Left:F0}-{s.Right:F0}, Cancel {c.Left:F0}-{c.Right:F0})");
            ctx.Expect(Math.Abs(s.Top - (fieldBounds.Top - 24 + 240 + 17)) < 4, $"sheet.form: the footer is under 240 points of content (Save top {s.Top:F0}, field top {fieldBounds.Top:F0})");
            var unloaded = 0;
            field.Unloaded += (_, _) => unloaded++;
            field.Text = "abc";
            await Task.Delay(400);
            ctx.Expect(ctx.PopupHasText("Characters: 3"), "sheet.form: typing should update the sheet");
            ctx.Expect(unloaded == 0, "sheet.form: the field should stay in place while its text changes");
            await ctx.CaptureAsync("sheet-form");
            await ctx.InvokePopupButtonAsync("Save");
            await Task.Delay(500);
            ctx.ExpectText("Status: saved abc");
            ctx.Expect(ctx.OpenDialog() is null, "sheet.form: Save should close it");
        }
        else ctx.Expect(false, "sheet.form: the field and both buttons should show");

        // present.sheet.fit: a sheet that asks for no size is as tall as its content, up to the window.
        await ctx.InvokeButtonAsync("Show Options");
        await Task.Delay(500);
        var lastLine = ctx.AllIncludingPopups().OfType<TextBlock>().FirstOrDefault(t => t.Text == "Last line");
        if (lastLine is not null && PopupButton("Close Options") is { } close)
        {
            var below = ctx.BoundsOf(close).Top - ctx.BoundsOf(lastLine).Bottom;
            ctx.Expect(below is > 16 and < 60, $"sheet.fit: the buttons should follow the content (they are {below:F0} below it)");
            await ctx.CaptureAsync("sheet-fit");
            await ctx.InvokePopupButtonAsync("More lines");
            await Task.Delay(400);
            var bottom = close.TransformToVisual(null).TransformPoint(new(0, close.ActualHeight)).Y;
            var windowHeight = ctx.Root.XamlRoot.Size.Height;
            ctx.Expect(Math.Abs(bottom - (windowHeight - 32 - 16)) < 4, $"sheet.fit: with more than fits it should stop at the window (buttons end at {bottom:F0} of {windowHeight:F0})");
            await ctx.InvokePopupButtonAsync("Close Options");
            await Task.Delay(500);
        }
        else ctx.Expect(false, "sheet.fit: the content and its button should show");

        // Without a title, a toolbar item that doesn't end the sheet is its first row, clear of the edge.
        double ShowerWidth() => ctx.All().OfType<Button>().First(b => VisualTreeDump.TextOf(b) == "Show Untitled").ActualWidth;
        var shower = ShowerWidth();
        await ctx.InvokeButtonAsync("Show Untitled");
        await Task.Delay(500);
        ctx.Expect(Math.Abs(ShowerWidth() - shower) < 1, $"sheet.fit: the button that shows a sheet should keep its width under it ({shower:F0}, then {ShowerWidth():F0})");
        if (PopupButton("Fewer lines") is { } fewer && VisualTreeDump.Walk(ctx.OpenDialog()!).OfType<FrameworkElement>()
                .FirstOrDefault(e => e.Name == "BackgroundElement") is { } panel)
        {
            var above = ctx.BoundsOf(fewer).Top - ctx.BoundsOf(panel).Top;
            ctx.Expect(above is >= 14 and < 24, $"sheet.fit: an untitled sheet's toolbar should be 16 from its edge (it is {above:F0} below it)");
            await ctx.CaptureAsync("sheet-untitled");
            await ctx.InvokePopupButtonAsync("Close Options");
            await Task.Delay(500);
        }
        else ctx.Expect(false, "sheet.fit: the untitled sheet's toolbar item should show");

        // present.popover.anchor: a flyout next to its button; light dismiss resets the binding.
        await ctx.InvokeButtonAsync("Show Popover");
        await Task.Delay(500);
        ctx.ExpectText("Popover: open");
        ctx.Expect(ctx.PopupHasText("Popover body") && !ctx.HasText("Popover body"), "popover: body should show in a flyout");
        await ctx.CaptureAsync("popover");
        await CheckFieldStaysAsync("present.popover.field", "Note length: 3");
        await ctx.LightDismissAsync();
        ctx.ExpectText("Popover: closed");

        // present.alert.field: typing in an alert updates it around the field.
        await ctx.InvokeButtonAsync("Rename");
        await Task.Delay(500);
        await CheckFieldStaysAsync("present.alert.field", "Length: 3");
        await ctx.CaptureAsync("alert-field");
        await ctx.InvokePopupButtonAsync("Apply");
        await Task.Delay(500);
        ctx.ExpectText("Status: named abc");

        async Task CheckFieldStaysAsync(string id, string expected)
        {
            if (ctx.AllIncludingPopups().OfType<TextBox>().FirstOrDefault() is not { } box)
            {
                ctx.Expect(false, $"{id}: a field should show");
                return;
            }
            var left = 0;
            box.Unloaded += (_, _) => left++;
            box.Text = "abc";
            await Task.Delay(400);
            ctx.Expect(ctx.PopupHasText(expected), $"{id}: typing should show '{expected}'");
            ctx.Expect(left == 0, $"{id}: the field should stay in place while its text changes");
        }
    }

    /// <summary>
    /// TepSpacerDemoView: main-axis layout cases (docs/Conformance.md, layout.*), checked by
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

        // layout.frame.center / layout.frame.alignment: a Text in a fixed frame sits at the
        // frame's alignment, and padding before the frame is inside its size.
        FrameworkElement? FrameOf(string text) => VisualTreeHelper.GetParent(ctx.TextBlockWith(text)) as Border;
        if (FrameOf("Framed center") is { } centerBox && ctx.BoundsOfText("Framed center") is { } ct)
        {
            var b = ctx.BoundsOf(centerBox);
            ctx.Expect(Math.Abs(b.Width - 220) <= 1 && Math.Abs(b.Height - 60) <= 1,
                $"frame.center: .padding(8).frame(width: 220, height: 60) should be 220x60 with the padding inside (was {b.Width:F0}x{b.Height:F0})");
            ctx.Expect(Math.Abs((b.Left + b.Right) / 2 - (ct.Left + ct.Right) / 2) <= 1 && Math.Abs((b.Top + b.Bottom) / 2 - (ct.Top + ct.Bottom) / 2) <= 1,
                $"frame.center: the text should be centered in its frame (frame {b}, text {ct})");
        }
        else ctx.Expect(false, "frame.center: the framed text should be laid out in a frame box");
        if (FrameOf("Framed leading") is { } leadBox && ctx.BoundsOfText("Framed leading") is { } lt)
        {
            var b = ctx.BoundsOf(leadBox);
            ctx.Expect(Math.Abs(lt.Left - b.Left) <= 1 && Math.Abs((b.Top + b.Bottom) / 2 - (lt.Top + lt.Bottom) / 2) <= 1 && Math.Abs(b.Width - 220) <= 1,
                $"frame.alignment: alignment: .leading should put the text at the frame's leading edge, vertically centered (frame {b}, text {lt})");
        }
        else ctx.Expect(false, "frame.alignment: the framed text should be laid out in a frame box");

        return Task.CompletedTask;
    }

    /// <summary>TepLayoutDemoView: stack alignment, ZStack, onTapGesture, Menu.</summary>
    private static async Task CheckLayoutAsync(HarnessContext ctx)
    {
        // layout.frame.stack-position: a stack in a frame larger than its content sits at the frame's alignment.
        // layout.frame.capped-fill: a field with a maximum width sits at its stack's alignment (leading).
        if (ctx.BoundsOfText("Held in the middle") is { } held && ctx.BoundsOfText("Held at the end") is { } heldEnd &&
            ctx.Find<TextBox>(t => t.PlaceholderText == "Capped field") is { } cappedField)
        {
            var field = ctx.BoundsOf(cappedField);
            // The end row starts below the 36-high frame and a 1-high line.
            var below = heldEnd.Top - 1 - held.Bottom;
            ctx.Expect(Math.Abs(below - (36 - held.Height) / 2) <= 3, $"stack-position: a 36-high frame should center its text, but {below:F0} is left below it");
            ctx.Expect(heldEnd.Left > field.Right, $"stack-position: a trailing frame should hold its row at the end (x={heldEnd.Left:F0})");
            ctx.Expect(field.Left <= 2 && Math.Abs(field.Width - 200) <= 2, $"capped-fill: expected 200 wide at the leading edge, got {field}");
            var boxed = ctx.Find<TextBox>(t => t.PlaceholderText == "Boxed field") is { } boxedField ? ctx.BoundsOf(boxedField) : default;
            ctx.Expect(Math.Abs(boxed.Right - heldEnd.Right) <= 2 && Math.Abs(boxed.Width - 200) <= 2,
                $"capped-fill: a trailing box should hold its field at {heldEnd.Right:F0}, got {boxed}");
        }
        else ctx.Expect(false, "stack-position: demo views missing");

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
        var tapHost = ctx.Find<TepWinUI.Host.TepTapGestureHost>(_ => true);
        ctx.Expect(tapHost is not null, "onTapGesture should render a TepTapGestureHost");
        var writes = ctx.Renderer!.AlignmentWrites;
        if (tapHost is not null) await ctx.InvokeAsync(tapHost, "onTapGesture host");
        ctx.ExpectText("Taps: 1");
        // layout.kept-alignment: another text in one view leaves the alignment of all others as it is.
        writes = ctx.Renderer.AlignmentWrites - writes;
        ctx.Expect(writes is > 0 and <= 10, $"layout.kept-alignment: only the changed views should be aligned anew, not all ({writes} written)");

        // Menu: opens as a drop-down, items run their actions, the menu closes afterwards.
        ctx.Expect(ctx.Find<DropDownButton>(_ => true) is not null, "Menu should render as a DropDownButton");
        if (await ctx.ExpandAsync("Actions"))
        {
            await ctx.InvokePopupButtonAsync("Add 10");
            ctx.ExpectText("Taps: 11");
            ctx.Expect(!VisualTreeHelper.GetOpenPopupsForXamlRoot(ctx.Root.XamlRoot).Any(p => p.IsOpen && p.Child is FlyoutPresenter or MenuFlyoutPresenter),
                "menu flyout should close after choosing an item");
        }

        // menu.native: a Menu is the platform's own menu, not a box of buttons.
        var actions = ctx.Find<DropDownButton>(b => VisualTreeDump.TextOf(b) == "Actions")!;
        if (actions.Flyout is MenuFlyout menu)
        {
            string Describe(MenuFlyoutItemBase i) => i switch
            {
                RadioMenuFlyoutItem r => $"({(r.IsChecked ? "x" : " ")}) {r.Text}",
                ToggleMenuFlyoutItem t => $"[{(t.IsChecked ? "x" : " ")}] {t.Text}",
                MenuFlyoutSubItem s => $"{(s.Icon is null ? "" : "*")}{s.Text} > {string.Join(", ", s.Items.Select(Describe))}",
                MenuFlyoutItem m => $"{(m.Icon is null ? "" : "*")}{m.Text}{(m.IsEnabled ? "" : " (off)")}",
                _ => "-",
            };
            var items = string.Join(" | ", menu.Items.Select(Describe));
            const string wanted = "Add 10 | Reset | - | Options (off) | *Starred | [ ] Flag | Size > ( ) Small, (x) Large | *More > Inner | - | Erase | Ask first";
            ctx.Expect(items == wanted, $"menu.native: expected '{wanted}', got '{items}'");

            // menu.items: choosing an item acts, and the menu follows the state.
            if (await ctx.ExpandAsync("Actions")) await ctx.InvokePopupButtonAsync("Starred");
            ctx.ExpectText("Taps: 12");
            var flag = menu.Items.OfType<ToggleMenuFlyoutItem>().First();
            if (await ctx.ExpandAsync("Actions") && Microsoft.UI.Xaml.Automation.Peers.FrameworkElementAutomationPeer.CreatePeerForElement(flag)?
                    .GetPattern(Microsoft.UI.Xaml.Automation.Peers.PatternInterface.Toggle) is Microsoft.UI.Xaml.Automation.Provider.IToggleProvider toggler) toggler.Toggle();
            await Task.Delay(300);
            ctx.Expect(menu.Items.OfType<ToggleMenuFlyoutItem>().FirstOrDefault()?.IsChecked == true, "menu.items: the toggle's item should be checked");
            menu.Hide();

            // menu.alert: an alert on a menu item shows after the menu has closed.
            if (await ctx.ExpandAsync("Actions")) await ctx.InvokePopupButtonAsync("Ask first");
            await Task.Delay(400);
            await ctx.InvokePopupButtonAsync("Yes");
            ctx.ExpectText("Taps: 17");
        }
        else ctx.Expect(false, $"menu.native: a Menu should open a MenuFlyout (was {actions.Flyout?.GetType().Name})");
        // It is made when it opens, see menu.context.filled.
        FrameworkElementAutomationPeer.CreatePeerForElement(actions).ShowContextMenu();
        await Task.Delay(400);
        var contextMenu = VisualTreeDump.Walk(ctx.Root).OfType<FrameworkElement>().Select(e => e.ContextFlyout).FirstOrDefault(f => f is not null and not TextCommandBarFlyout);
        ctx.Expect(contextMenu is MenuFlyout { Items: [MenuFlyoutItem { Text: "From context" }] }, $"menu.context: a .contextMenu should be a MenuFlyout (was {contextMenu?.GetType().Name})");
        contextMenu?.Hide();
    }

    /// <summary>TepControlsDemoView: Slider, Stepper, ProgressView styles, Gauge, DatePicker, ColorPicker, TextEditor, Link, GroupBox, DisclosureGroup, disabled, help.</summary>
    private static async Task CheckControlsAsync(HarnessContext ctx)
    {
        ctx.ExpectText("Controls Conformance");
        ctx.Expect(ctx.Find<Slider>(_ => true) is not null, "controls.slider: expected native Slider");
        ctx.Expect(ctx.Find<ProgressBar>(_ => true) is not null, "controls.progress-linear: expected ProgressBar");
        ctx.Expect(ctx.Find<ProgressRing>(_ => true) is not null, "controls.progress-circular: expected ProgressRing");
        // controls.progress-label: above a bar, below a spinner.
        FrameworkElement? Label(string text) => ctx.Find<TextBlock>(t => t.Text == text);
        FrameworkElement? Beside(FrameworkElement? label, bool isBar) => label is null ? null
            : VisualTreeDump.Walk(VisualTreeHelper.GetParent(label)).OfType<FrameworkElement>().FirstOrDefault(e => isBar ? e is ProgressBar : e is ProgressRing);
        double Top(FrameworkElement? element) => element?.TransformToVisual(ctx.Root).TransformPoint(default).Y ?? double.NaN;
        var (copying, waiting) = (Label("Copying files"), Label("Waiting for others"));
        ctx.Expect(copying is { ActualWidth: > 40 } && Top(copying) < Top(Beside(copying, true)) && Beside(copying, true) is { ActualWidth: > 150 }, "controls.progress-label: a bar's label should be above it");
        ctx.Expect(waiting is { ActualWidth: > 40 } && Top(waiting) > Top(Beside(waiting, false)), "controls.progress-label: a spinner's title should be below it");
        ctx.Expect(Beside(Label("On its way"), true) is { ActualWidth: > 200 }, "controls.progress-label: a bar without a value should fill the width");
        var gauge = Label("Load") is { } load ? VisualTreeDump.Walk(VisualTreeHelper.GetParent(load)).OfType<ProgressBar>().FirstOrDefault() : null;
        ctx.Expect(gauge is { ActualWidth: > 200 }, $"controls.gauge: a gauge should fill the width (was {gauge?.ActualWidth:F0})");
        // controls.progress-frame: spinners in a tall frame and in one with a minimum height stay round, in its middle.
        foreach (var name in new[] { "Tall spinner", "Roomy spinner" })
        {
            var ring = ctx.Find<ProgressRing>(r => Microsoft.UI.Xaml.Automation.AutomationProperties.GetName(r) == name);
            var frame = ring is null ? null : VisualTreeHelper.GetParent(ring) as FrameworkElement;
            ctx.Expect(ring is { ActualWidth: > 0 } && Math.Abs(ring.ActualWidth - ring.ActualHeight) < 1 && frame is not null && Math.Abs(frame.ActualHeight - 90) < 1,
                $"controls.progress-frame: '{name}' should be round in a frame 90 high (was {ring?.ActualWidth:F0}x{ring?.ActualHeight:F0} in {frame?.ActualHeight:F0})");
        }
        var linkButton = ctx.Find<HyperlinkButton>(_ => true);
        ctx.Expect(linkButton is not null, "controls.link: expected HyperlinkButton");
        if (linkButton is not null && VisualTreeDump.Walk(linkButton).OfType<TextBlock>().FirstOrDefault() is { } linkText)
            ctx.Expect(Math.Abs(ctx.BoundsOf(linkText).Left - ctx.BoundsOf(linkButton).Left) < 1, "controls.link: its text should start at its edge");
        ctx.Expect(ctx.Find<Expander>(_ => true) is not null, "controls.disclosure: expected Expander");
        // controls.labels-hidden: no label is drawn, and assistive technologies still get it.
        var unlabeled = ctx.Find<ComboBox>(c => Microsoft.UI.Xaml.Automation.AutomationProperties.GetName(c) == "Hidden label");
        ctx.Expect(unlabeled is { Header: null }, "controls.labels-hidden: expected a ComboBox named, not headed, 'Hidden label'");
        ctx.ExpectText("Grouped metrics");
        // controls.groupbox: a card hugs its content, or fills the width when its content does.
        double CardWidth(string text)
        {
            DependencyObject? d = ctx.TextBlockWith(text);
            while (d is not null and not Border { CornerRadius.TopLeft: 8 }) d = VisualTreeHelper.GetParent(d);
            return (d as Border)?.ActualWidth ?? 0;
        }
        ctx.Expect(CardWidth("Full width") > 2 * CardWidth("Grouped metrics") && CardWidth("Grouped metrics") > 0,
            $"controls.groupbox: expected a filling card, got {CardWidth("Full width"):0} beside a hugging {CardWidth("Grouped metrics"):0}");

        var disabledBtn = ctx.Find<Button>(b => VisualTreeDump.TextOf(b) == "Disabled Action");
        ctx.Expect(disabledBtn is { IsEnabled: false }, "controls.disabled: Disabled Action button should have IsEnabled == false");

        ctx.Expect(ctx.TextBlockWith("Secret detail") is null, "controls.disclosure: should start collapsed");
        await ctx.InvokeButtonAsync("Toggle Advanced");
        ctx.ExpectText("Secret detail");

        // controls.disclosure-label: a label view is the header; without a binding the group opens itself.
        var custom = ctx.Find<Expander>(e => e.Header is TextBlock { Text: "Custom heading" });
        ctx.Expect(custom is not null, "controls.disclosure-label: the label view should be the expander's header");
        if (custom is not null)
        {
            var (heading, box) = (ctx.BoundsOf((TextBlock)custom.Header), ctx.BoundsOf(custom));
            ctx.Expect(heading.Width > 0 && heading.Left - box.Left < 30, $"controls.disclosure-label: the label should lead the header (at {heading.Left - box.Left:F0})");
            ctx.Expect(!custom.IsExpanded && ctx.TextBlockWith("Unbound detail") is null, "controls.disclosure-label: without a binding it should start collapsed");
            custom.IsExpanded = true;
            await Task.Delay(500);
            ctx.ExpectText("Unbound detail");
            ctx.ExpectText("Custom heading");
            custom.IsExpanded = false;
            await Task.Delay(500);
            ctx.Expect(ctx.TextBlockWith("Unbound detail") is null, "controls.disclosure-label: closing it should remove the content");
        }
    }

    /// <summary>TepDrawingDemoView: Canvas, Radial/Angular/Mesh gradients, glass/blur/transforms, layoutPriority, ViewThatFits, GeometryReader, containerRelativeFrame.</summary>
    private static async Task CheckDrawingAsync(HarnessContext ctx)
    {
        ctx.ExpectText("Drawing & Layout Conformance");
        ctx.Expect(ctx.TepElements().OfType<Canvas>().Count() >= 3, "drawing.canvas: expected Canvas + AngularGradient + MeshGradient native Canvases");
        // drawing.canvas: each command draws its path as one shape: a rounded rect, an outline and a closed curve.
        var drawn = ctx.TepElements().OfType<Canvas>()
            .Select(c => c.Children.OfType<Microsoft.UI.Xaml.Shapes.Path>().ToList()).FirstOrDefault(p => p.Count == 3);
        ctx.Expect(drawn is not null && drawn[0].Fill is not null && drawn[1].Fill is null && drawn[1].Stroke is not null,
            "drawing.canvas: expected a filled, a stroked and a filled path");
        if (drawn?[2] is { Fill: not null, Data: Microsoft.UI.Xaml.Media.PathGeometry peak })
        {
            var box = peak.Bounds;
            ctx.Expect(peak.Figures[0].IsClosed && Math.Abs(box.Left - 70) < 1 && Math.Abs(box.Top - 16) < 1 && Math.Abs(box.Bottom - 44) < 1,
                $"drawing.canvas: the closed curve should fill its outline, got {box}");
        }
        else ctx.Expect(false, "drawing.canvas: a closed path should be filled");
        ctx.ExpectText("Glass Card");
        ctx.ExpectText("Soft Blur");
        ctx.ExpectText("Transformed");
        ctx.ExpectText("Priority High");
        ctx.ExpectText("Fits Compact");
        ctx.ExpectText("Relative Box");
        ctx.Expect(ctx.Find<TextBlock>(tb => tb.Text.StartsWith("Viewport:", StringComparison.Ordinal)) is not null,
            "drawing.geometry-reader: expected GeometryReader Viewport text");
        await CheckFirstFrameSizedAsync(ctx);
    }

    /// <summary>
    /// scenes.first-frame.sized: a reader isn't drawn before the app has had its size, and a window
    /// isn't on the screen without it, also when the app is busy as it opens.
    /// </summary>
    private static async Task CheckFirstFrameSizedAsync(HarnessContext ctx)
    {
        var store = new TepWinUIStore();
        var window = new TepWinUIWindow("Second", store, new SentMessages());
        store.ApplyMutationBatchJson("""
            { "abiVersion": 1, "mutations": [
                { "op": "create", "handle": 1, "widget": { "kind": "group", "gestureKind": "geometry", "fillMaxWidth": true, "fillMaxHeight": true } },
                { "op": "create", "handle": 2, "widget": { "kind": "group", "gestureKind": "geometry", "fillMaxWidth": true, "fillMaxHeight": true } },
                { "op": "create", "handle": 3, "widget": { "kind": "text", "text": "Sized" } },
                { "op": "setChildren", "handle": 1, "children": [2] },
                { "op": "setChildren", "handle": 2, "children": [3] },
                { "op": "setRoot", "handle": 1 }] }
            """);
        var (shown, shownWithout, steps) = (false, false, 0);
        void Look()
        {
            if (shown || HarnessApp.IsCloaked(window)) return;
            shown = true;
            shownWithout = new ulong[] { 1, 2 }.Any(handle => !window.Renderer.TryGetElement(handle, out var reader) ||
                !Microsoft.UI.Xaml.Hosting.ElementCompositionPreview.GetElementVisual(reader).IsVisible);
        }
        // The updates of an app that loads its data: each queues the next, for most of a second.
        void Work()
        {
            Look();
            Thread.Sleep(60);
            if (++steps < 15) window.DispatcherQueue.TryEnqueue(Work);
        }
        window.RootHost.Loaded += (_, _) => window.DispatcherQueue.TryEnqueue(Work);
        window.Activate();
        for (var i = 0; i < 300 && !(shown && steps == 15); i++) { Look(); await Task.Delay(10); }
        ctx.Expect(shown && !shownWithout, $"scenes.first-frame.sized: the window should show with its sized view (shown {shown}, without it {shownWithout})");
        window.Close();
    }

    /// <summary>TepGesturesDemoView: @Observable, .onAppear, .onChange, .task, onTapGesture, DragGesture, MagnificationGesture, @Namespace/.matchedGeometryEffect, @FocusState, @AppStorage, TimelineView.</summary>
    private static async Task CheckGesturesAsync(HarnessContext ctx)
    {
        ctx.ExpectText("Gestures & Lifecycle Conformance");
        for (var i = 0; i < 20 && ctx.TextBlockWith("Appeared: yes | Task: ready") is null; i++)
        {
            await Task.Delay(50);
        }
        ctx.ExpectText("Appeared: yes | Task: ready");

        await ctx.InvokeButtonAsync("Bump Observable");
        ctx.ExpectText("Observable: 1 | Change: count=1");

        var tapHost = ctx.Find<TepWinUI.Host.TepTapGestureHost>(_ => true);
        ctx.Expect(tapHost is not null, "gestures.tap: expected TepTapGestureHost");
        if (tapHost is not null) await ctx.InvokeAsync(tapHost, "Tap Target");
        ctx.ExpectText("Tap Target: 1");

        ctx.ExpectText("Hero Badge");
        ctx.ExpectText("Timeline Ready");
        ctx.Expect(ctx.Find<ToggleSwitch>(_ => true) is not null, "gestures.appstorage-toggle: expected ToggleSwitch");
    }

    /// <summary>TepStateFlowDemoView: @StateObject, @ObservedObject, @EnvironmentObject, @SceneStorage, @FocusedValue, @FocusedBinding, PreferenceKey, .onDisappear, .onReceive, .onSubmit, .onLongPressGesture, .onKeyPress, openURL, layoutDirection, ViewModifier, ToggleStyle.</summary>
    private static async Task CheckStateFlowAsync(HarnessContext ctx)
    {
        ctx.ExpectText("State & Data Flow Conformance");
        ctx.ExpectText("Observed: 0 | EnvObj: 0");
        ctx.ExpectText("Focused: ActiveDoc | Flag: on");
        ctx.ExpectText("Scene: draft | Pref: ready");

        await ctx.InvokeButtonAsync("Bump StateObject");
        ctx.ExpectText("Observed: 1 | EnvObj: 1");
        ctx.ExpectText("Scene: saved-1 | Pref: ready");
        ctx.ExpectText("Disappeared: no | Received: 1");

        await ctx.InvokeButtonAsync("Toggle Transient");
        ctx.ExpectText("Disappeared: yes | Received: 1");

        // stateflow.incoming-link: a link from another program reaches .onOpenURL and shows at once.
        ctx.ExpectText("Link: none");
        TepWinUI.Core.TepWinUINativeBridge.DeliverOpenUrl("sample://item/1?q=a%20b");
        await Task.Delay(300);
        ctx.ExpectText("Link: sample://item/1?q=a%20b");

        ctx.Expect(ctx.Find<CheckBox>(_ => true) is not null, "stateflow.checkbox-toggle: expected native CheckBox");
        ctx.Expect(ctx.Find<Microsoft.UI.Xaml.Controls.Primitives.ToggleButton>(_ => true) is not null, "stateflow.button-toggle: expected native ToggleButton");

        // stateflow.toggle-label: a Toggle with its own label view keeps its switch or box beside
        // the label, also after a change, and is read out by the label's text.
        foreach (var state in new[] { "on", "off" })
        {
            var toggleSwitch = ctx.Find<ToggleSwitch>(s => Microsoft.UI.Xaml.Automation.AutomationProperties.GetName(s) == $"Switch {state}");
            var labeledBox = ctx.Find<CheckBox>(b => Microsoft.UI.Xaml.Automation.AutomationProperties.GetName(b) == $"Box {state}");
            ctx.Expect(toggleSwitch is not null && labeledBox is not null, $"stateflow.toggle-label: the switch and box should be there, named by their labels ({state})");
            if (toggleSwitch is null || labeledBox is null) return;
            ctx.Expect(toggleSwitch.IsOn == (state == "on") && labeledBox.IsChecked == toggleSwitch.IsOn, $"stateflow.toggle-label: both should show {state}");
            ctx.Expect(ctx.BoundsOfText($"Switch {state}") is { } label && label.Right <= ctx.BoundsOf(toggleSwitch).Left, "stateflow.toggle-label: the label should be before the switch");
            ctx.ExpectText($"Box {state}");
            if (state == "on")
            {
                toggleSwitch.IsOn = false;
                await Task.Delay(300);
            }
        }
    }

    /// <summary>A Form scrolls and insets its rows (TepFormDemoView, docs/conformance/containers.md).</summary>
    private static async Task CheckFormAsync(HarnessContext ctx)
    {
        await Task.Delay(200);
        var scroller = ctx.Find<ScrollViewer>(_ => true);
        ctx.Expect(scroller is { ScrollableHeight: > 100 }, $"containers.form: a form taller than its window should scroll (scrollable {scroller?.ScrollableHeight:F0})");
        if (scroller is null) return;
        var edges = ctx.BoundsOf(scroller);
        var field = ctx.Find<TextBox>(_ => true);
        ctx.Expect(field is not null && Math.Abs(ctx.BoundsOf(field).Left - edges.Left - 16) <= 1 && Math.Abs(edges.Right - ctx.BoundsOf(field).Right - 16) <= 1,
            "containers.form: a text field should fill the form, 16 in from both edges");
        foreach (var text in new[] { "Owner", "Entry 0 of 0" })
        {
            ctx.Expect(ctx.BoundsOfText(text) is { } b && Math.Abs(b.Left - edges.Left - 16) <= 1, $"containers.form: '{text}' should start 16 from the edge");
        }
        ctx.Expect(ctx.BoundsOfText("Nobody") is { } trailing && Math.Abs(edges.Right - trailing.Right - 16) <= 1, "containers.form: a row's trailing text should end 16 from the edge");
        var save = ctx.Find<Button>(b => VisualTreeDump.TextOf(b) == "Save draft");
        ctx.Expect(save is { BorderThickness.Left: > 0 } && ctx.BoundsOf(save).Width < 200 && Math.Abs(ctx.BoundsOf(save).Left - edges.Left - 16) <= 1,
            "containers.form: a button should stay a bordered button at the leading edge");
        // containers.form.labeled-fields: under one another they have one width, at the end of their
        // rows, whatever their labels. In a narrow window they give way to the labels.
        Windows.Foundation.Rect Field(string prompt) => ctx.Find<TextBox>(b => b.PlaceholderText == prompt) is { } box ? ctx.BoundsOf(box) : default;
        var (city, country) = (Field("The city"), Field("The country"));
        ctx.Expect(Math.Abs(city.Width - 240) <= 1 && Math.Abs(country.Width - 240) <= 1 && Math.Abs(edges.Right - city.Right - 16) <= 1 && Math.Abs(edges.Right - country.Right - 16) <= 1,
            $"containers.form.labeled-fields: both should be 240 wide and end 16 from the edge (from {city.Left:F0} and {country.Left:F0} to {city.Right:F0} and {country.Right:F0} in {edges.Right:F0})");
        var labelWidth = ctx.BoundsOfText("Country of residence")?.Width;
        var size = ctx.Window!.AppWindow.Size;
        ctx.Window.AppWindow.Resize(new Windows.Graphics.SizeInt32((int)(320 * scroller.XamlRoot.RasterizationScale), size.Height));
        await Task.Delay(600);
        await ctx.CaptureAsync("narrow");
        var (narrow, label) = (Field("The country"), ctx.BoundsOfText("Country of residence") ?? default);
        ctx.Expect(Math.Abs(label.Width - (labelWidth ?? 0)) <= 1 && narrow.Left >= label.Right && narrow.Width is > 40 and < 200 && Math.Abs(ctx.BoundsOf(scroller).Right - narrow.Right - 16) <= 1,
            $"containers.form.labeled-fields: a narrow window should keep the label whole ({label.Width:F0} of {labelWidth:F0}) and the field in the row ({narrow.Left:F0} to {narrow.Right:F0})");
        ctx.Window.AppWindow.Resize(size);
        await Task.Delay(600);
        // containers.section-footer: a footer is a small, secondary note, level with the rows.
        var note = ctx.TextBlockWith("Drafts stay on this device.");
        var owner = ctx.TextBlockWith("Owner");
        ctx.Expect(note is not null && owner is not null && note.FontSize < owner.FontSize &&
            note.Foreground is SolidColorBrush noteBrush && owner.Foreground is SolidColorBrush rowBrush && noteBrush.Color != rowBrush.Color &&
            Math.Abs(ctx.BoundsOf(note).Left - edges.Left - 16) <= 1,
            $"containers.section-footer: the footer should be smaller and dimmer than the rows, and level with them (size {note?.FontSize}, rows {owner?.FontSize})");
        // An update lays the rows out again: their insets must not add up.
        await ctx.InvokeButtonAsync("Save draft");
        await ctx.InvokeButtonAsync("Save draft");
        ctx.Expect(ctx.BoundsOfText("Entry 0 of 2") is { } again && Math.Abs(again.Left - edges.Left - 16) <= 1, "containers.form: rows should keep their inset after an update");
        // present.group: every section stays when an alert is attached to the group they are in,
        // also one added later.
        var tops = new[] { "Plan", "Free", "Devices", "This computer", "Notice", "Saved to this computer" }.Select(t => ctx.BoundsOfText(t)?.Top).ToList();
        ctx.Expect(tops.All(t => t is not null) && tops.Zip(tops.Skip(1)).All(p => p.First < p.Second),
            $"present.group: the sections should follow each other ({string.Join(", ", tops.Select(t => t?.ToString("F0") ?? "missing"))})");
        // containers.form-typing: WinUI reports typing a moment later. An update of the field in
        // between (here its prompt changes) must not put the old text back.
        if (field is not null)
        {
            field.Text = "Typed";
            await ctx.InvokeButtonAsync("Save draft");
            await Task.Delay(200);
            ctx.Expect(field.Text == "Typed" && field.PlaceholderText == "Name, saved 3 times",
                $"containers.form-typing: an update must keep what was just typed (text '{field.Text}', prompt '{field.PlaceholderText}')");
            await ctx.InvokeButtonAsync("Clear name");
            await Task.Delay(200);
            ctx.Expect(field.Text.Length == 0, $"containers.form-typing: the app can still clear the field (text '{field.Text}')");
        }
        await ctx.CaptureAsync("form");
    }

    /// <summary>TepContainersDemoView: NavigationView, TabSection, inspector, refreshable, swipeActions, ScrollViewReader, OutlineGroup, HSplitView/VSplitView, EditButton/onDelete/onMove, LazyHStack, Layout/AnyLayout, CGAffineTransform, ignoresSafeArea, fullScreenCover, fileImporter, ShareLink.</summary>
    private static async Task CheckContainersAsync(HarnessContext ctx)
    {
        ctx.ExpectText("Containers & Layout Conformance");
        ctx.ExpectText("Transform tx: 12 | Refreshed: 0");
        ctx.ExpectText("Layout A");
        ctx.ExpectText("Layout B");
        ctx.ExpectText("Chip 0");
        ctx.ExpectText("Left Split");
        ctx.ExpectText("Top Right");
        ctx.ExpectText("Bottom Right");
        ctx.ExpectText("Row Alpha");
        // containers.list-row-sheet: a Button row with a sheet is a row like any other: leading, not a push button.
        var sheetRow = ctx.TextBlockWith("Row Sheet");
        ctx.Expect(sheetRow is not null && FindAncestor<Button>(sheetRow, _ => true) is { BorderThickness.Left: 0 } rowButton &&
            ctx.BoundsOf(sheetRow).Left - ctx.BoundsOf(rowButton).Left < 20,
            "containers.list-row-sheet: a Button row with a sheet should be a borderless row with a leading label");
        // containers.list-bordered-button: one with a bezel of its own is a push button in the list, level with the text rows.
        var action = ctx.Find<Button>(b => VisualTreeDump.TextOf(b) == "Row Action");
        ctx.Expect(action is { BorderThickness.Left: > 0 } && ctx.BoundsOf(action).Width < 160 &&
            ctx.BoundsOfText("Row Alpha") is { } textRow && Math.Abs(ctx.BoundsOf(action).Left - textRow.Left) <= 1,
            $"containers.list-bordered-button: a .bordered button should keep its size at the rows' leading edge (width {action?.ActualWidth:F0}, border {action?.BorderThickness.Left})");

        await ctx.InvokeButtonAsync("Toggle Inspector");
        ctx.ExpectText("Inspector Panel");

        await ctx.InvokeButtonAsync("Show Cover");
        await Task.Delay(400);
        ctx.Expect(ctx.OpenDialog() is not null && ctx.PopupHasText("Full Screen Cover Body"),
            "containers.fullScreenCover: expected ContentDialog showing Full Screen Cover Body");
        ctx.OpenDialog()?.Hide();
        await Task.Delay(200);
    }

    private sealed class SentMessages : ITepWinUIEventSink
    {
        public List<(ulong Handle, string Message)> Sent { get; } = new();
        public void SendTextChanged(ulong handle, string value) => Sent.Add((handle, value));
        public void SendClick(ulong handle) { }
        public void SendBoolChanged(ulong handle, bool value) { }
        public void SendDoubleChanged(ulong handle, double value) { }
        public void SendSelectionChanged(ulong handle, int index) { }
        public void SendFocusChanged(ulong handle, bool isFocused) { }
    }

    /// <summary>TepNativePageDemoView: a page made in C# (CustomerPage) inside a Swift screen.</summary>
    private static async Task CheckNativePageAsync(HarnessContext ctx)
    {
        CustomerPage? Page() => ctx.Find<CustomerPage>(_ => true);
        if (Page() is not { } page)
        {
            ctx.Expect(false, "native.page: the registered page should show");
            return;
        }
        // native.page.fills: under the row of buttons, to the other three edges (Root is inside the screen's padding).
        var (place, root, next) = (ctx.BoundsOf(page), ctx.Root, ctx.BoundsOf(ctx.Find<Button>(b => VisualTreeDump.TextOf(b) == "Next customer")!));
        ctx.Expect(Math.Abs(place.Left) < 1 && Math.Abs(place.Right - root.ActualWidth) < 1 &&
            Math.Abs(place.Top - (next.Bottom + 12)) < 1 && Math.Abs(place.Bottom - root.ActualHeight) < 1,
            $"native.page.fills: {place.Left:F0},{place.Top:F0} to {place.Right:F0},{place.Bottom:F0} in {root.ActualWidth:F0}x{root.ActualHeight:F0}, under {next.Bottom:F0}");

        // native.page.update: new data reaches the same page, which keeps what was typed.
        ctx.ExpectText("Ada");
        await ctx.SetTextAsync(page.Note, "Call back", "the note");
        await ctx.InvokeButtonAsync("Next customer");
        await Task.Delay(300);
        ctx.ExpectText("Grace");
        ctx.Expect(ReferenceEquals(Page(), page) && page.Note.Text == "Call back", $"native.page.update: the page should stay, with its note (was '{Page()?.Note.Text}')");

        // native.page.send: a message reaches the Swift view as it is now, for the new customer.
        await ctx.InvokeButtonAsync("Save note");
        await Task.Delay(300);
        ctx.ExpectText("Saved for Grace: Call back");
        await ctx.CaptureAsync("page");

        // native.page.close: told when the view goes; shown again, it is a new page.
        ctx.Expect(page.IsOpen, "native.page.close: the page should be open while it shows");
        await ctx.InvokeButtonAsync("Close page");
        await Task.Delay(400);
        ctx.Expect(Page() is null && !page.IsOpen, $"native.page.close: the page should be told that it is gone (shown {Page() is not null}, open {page.IsOpen})");
        await ctx.InvokeButtonAsync("Open page");
        await Task.Delay(400);
        ctx.Expect(Page() is { IsOpen: true } again && !ReferenceEquals(again, page) && again.Note.Text == "", "native.page.close: opened again, it should be a new page");

        // native.page.windows: one registration serves another window, and closing that one closes its page.
        var (store, sent) = (new TepWinUIStore(), new SentMessages());
        var window = new TepWinUIWindow("Second", store, sent);
        store.ApplyMutationBatchJson("""
            { "abiVersion": 1, "mutations": [
                { "op": "create", "handle": 1, "widget": { "kind": "nativeHost", "nativeViewType": "CustomerPage", "nativeViewData": { "name": "Lin" } } },
                { "op": "setRoot", "handle": 1 }] }
            """);
        window.Renderer.TryGetElement(1, out var second);
        window.Activate();
        await Task.Delay(500);
        if (second is CustomerPage other)
        {
            other.Note.Text = "Hello";
            await ctx.InvokeAsync(VisualTreeDump.Walk(other).OfType<Button>().First(b => VisualTreeDump.TextOf(b) == "Save note"), "the second page's button");
            ctx.Expect(sent.Sent.SequenceEqual([(1UL, "Hello")]), $"native.page.windows: its message should come from its own view ({string.Join(", ", sent.Sent)})");
            window.Close();
            await Task.Delay(300);
            ctx.Expect(!other.IsOpen && Page() is { IsOpen: true }, "native.page.windows: closing a window should close its page only");
        }
        else
        {
            ctx.Expect(false, $"native.page.windows: a second window should show the page too (was {second?.GetType().Name ?? "nothing"})");
            window.Close();
        }
    }

    /// <summary>TepScrollAnchorsDemoView: the roles of .defaultScrollAnchor, and a page that keeps its place under another.</summary>
    private static async Task CheckScrollStopsAsync(HarnessContext ctx)
    {
        ScrollViewer? Around(string label)
        {
            DependencyObject? at = ctx.TextBlockWith(label);
            while (at is not null and not ScrollViewer) at = VisualTreeHelper.GetParent(at);
            return at as ScrollViewer;
        }
        await Task.Delay(400);
        var found = new[] { "Page 0", "View 0", "Center 0", "One 0", "Own 0", "Lazy 0", "Flashed 0", "Quiet 0", "Both ways", "One way", "Followed 0", "Faded 0" }.Select(Around).ToList();
        if (found.Any(f => f is null)) { ctx.Expect(false, "scroll.stops: a scroll view is missing"); return; }
        var (flashed, quiet, free, locked) = (found[6]!, found[7]!, found[8]!, found[9]!);

        // scroll.stops: the content comes to rest at a page or view, onward in the direction it was scrolled.
        // Each list: where it is scrolled to, and where it should stop then. The views show 220 of rows of 50.
        async Task Stops(int index, string name, params (double To, double Stop)[] steps)
        {
            var view = found[index]!;
            foreach (var (to, stop) in steps)
            {
                view.ChangeView(null, to, null, disableAnimation: true);
                await Task.Delay(900);
                ctx.Expect(Math.Abs(view.VerticalOffset - stop) < 1.5, $"scroll.stops: {name}, scrolled to {to}, should stop at {stop}, not {view.VerticalOffset:F0} (view {view.ViewportHeight:F0})");
            }
        }
        await Task.WhenAll(
            Stops(0, "pages", (30, 220), (400, 440), (420, 220)),
            Stops(1, "views", (12, 50), (240, 250), (238, 200)),
            Stops(2, "centered views", (12, 15), (240, 215)),
            Stops(3, "one at a time", (12, 50), (240, 100), (20, 50)),
            Stops(4, "the app's own", (100, 70), (120, 140)),
            Stops(5, "lazy rows", (12, 50), (60020, 60000), (59990, 59950)));
        ctx.ExpectText("Own at 140");
        await ctx.CaptureAsync("stopped");
        // Pages follow the size of the scroll view.
        await ctx.InvokeButtonAsync("Taller");
        await Task.Delay(400);
        await Stops(0, "taller pages", (300, 260), (300, 520));

        // scroll.position: a .scrollPosition scrolls to a point, and tells which view is first as the person scrolls.
        await ctx.InvokeButtonAsync("To 500");
        await Task.Delay(700);
        ctx.Expect(Math.Abs(found[10]!.VerticalOffset - 500) < 1.5, $"scroll.position: the app asked for 500, not {found[10]!.VerticalOffset:F0}");
        found[10]!.ChangeView(null, 750, null, disableAnimation: true);
        await Task.Delay(700);
        ctx.ExpectText("At row 15");
        ctx.ExpectText("Showing 15 to 17"); // in a view 150 high
        // scroll.phases: scrolling starts and ends.
        var phases = ctx.Find<TextBlock>(b => b.Text.StartsWith("Phases"))?.Text ?? "";
        ctx.Expect(phases.EndsWith(" idle") && phases.Split(' ').Length > 2, $"scroll.phases: it should have scrolled and come to rest ('{phases}')");

        // scroll.transition: a row fades as it leaves, and learns that it has left.
        double Shows(string label)
        {
            var opacity = 1.0;
            for (DependencyObject? at = ctx.TextBlockWith(label); at is not null and not ScrollViewer; at = VisualTreeHelper.GetParent(at))
                if (at is UIElement element) opacity *= element.Opacity;
            return opacity;
        }
        ctx.ExpectText("The first shows");
        ctx.Expect(Shows("Faded 1") == 1, $"scroll.transition: a row in view should show fully, not {Shows("Faded 1"):F2}");
        found[11]!.ChangeView(null, 125, null, disableAnimation: true);
        await Task.Delay(700);
        ctx.ExpectText("The first is away");
        ctx.Expect(Math.Abs(Shows("Faded 2") - 0.6) < 0.05 && Shows("Faded 3") == 1, $"scroll.transition: half outside, a row should be at 0.6, not {Shows("Faded 2"):F2}, and the next one at 1, not {Shows("Faded 3"):F2}");

        // scroll.axis-lock: a drag goes both ways unless the app wants it kept to one.
        ctx.Expect(!free.IsHorizontalRailEnabled && !free.IsVerticalRailEnabled, "scroll.axis-lock: a drag should go both ways");
        ctx.Expect(locked.IsHorizontalRailEnabled && locked.IsVerticalRailEnabled, "scroll.axis-lock: with .directional, a drag should keep to one direction");

        // scroll.flash: the bars show for a moment when the app asks. Windows can be set to show them always.
        if (!new Windows.UI.ViewManagement.UISettings().AutoHideScrollBars) return;
        static double Bar(ScrollViewer view) =>
            VisualTreeDump.Walk(view).OfType<Microsoft.UI.Xaml.Controls.Primitives.ScrollBar>().Where(b => b.Orientation == Orientation.Vertical)
                .SelectMany(VisualTreeDump.Walk).OfType<FrameworkElement>()
                .Where(e => e.Name is "VerticalRoot" or "VerticalPanningRoot" && e.Visibility == Visibility.Visible)
                .Select(e => e.Opacity).DefaultIfEmpty(0).Max();
        await Task.Delay(2500);
        var before = Bar(flashed);
        await ctx.InvokeButtonAsync("Flash");
        await Task.Delay(350);
        var (during, other) = (Bar(flashed), Bar(quiet));
        await ctx.CaptureAsync("flash");
        await Task.Delay(3000);
        ctx.Expect(before == 0 && during == 1 && other == 0 && Bar(flashed) == 0, $"scroll.flash: the bar should show for a moment ({before}, {during}, then {Bar(flashed)}; the other {other})");
    }

    private static async Task CheckScrollAnchorsAsync(HarnessContext ctx)
    {
        ScrollViewer? Around(string label)
        {
            DependencyObject? at = ctx.TextBlockWith(label);
            while (at is not null and not ScrollViewer) at = VisualTreeHelper.GetParent(at);
            return at as ScrollViewer;
        }
        string Offset(ScrollViewer? s) => s is null ? "none" : FormattableString.Invariant($"{s.VerticalOffset:F0} of {s.ScrollableHeight:F0}");
        static bool AtEnd(ScrollViewer? s) => s is { ScrollableHeight: > 100 } && Math.Abs(s.VerticalOffset - s.ScrollableHeight) < 2;

        await Task.Delay(400);
        var (chat, follow, start, middle, side) = (Around("Chat 0"), Around("Follow 0"), Around("Start 0"), Around("Middle 0"), Around("At the end"));
        // scroll.roles: content that fits is at the end, in the middle, or on the trailing side.
        if (chat is null || follow is null || start is null || middle is null || side is null)
        {
            ctx.Expect(false, "scroll.roles: a scroll view is missing");
            return;
        }
        var gap = ctx.BoundsOf(chat).Bottom - ctx.BoundsOfText("Chat 1")!.Value.Bottom;
        ctx.Expect(gap is > -1 and < 6, $"scroll.roles: short content should be at the bottom, not {gap:F0} above it");
        var (box, one, two) = (ctx.BoundsOf(middle), ctx.BoundsOfText("Middle 0")!.Value, ctx.BoundsOfText("Middle 1")!.Value);
        ctx.Expect(Math.Abs((one.Top + two.Bottom) / 2 - (box.Top + box.Bottom) / 2) < 3, $"scroll.roles: short content should be in the middle ({one.Top:F0} to {two.Bottom:F0} in {box.Top:F0} to {box.Bottom:F0})");
        gap = ctx.BoundsOf(side).Right - ctx.BoundsOfText("At the end")!.Value.Right;
        ctx.Expect(gap is > -1 and < 3, $"scroll.roles: narrow content should be on the trailing side, not {gap:F0} from it");
        // Each starts where it says, whatever it does later.
        ctx.Expect(follow.VerticalOffset < 1, $"scroll.roles: an anchor for size changes doesn't move the start ({Offset(follow)})");
        ctx.Expect(AtEnd(start), $"scroll.roles: this one starts at the end ({Offset(start)})");
        await ctx.CaptureAsync("start");

        var was = start.VerticalOffset;
        await ctx.InvokeButtonAsync("Add");
        await Task.Delay(500);
        ctx.Expect(AtEnd(chat), $"scroll.roles: content that outgrows the view should show its end ({Offset(chat)})");
        ctx.Expect(follow.VerticalOffset < 1, $"scroll.roles: away from its anchor, it should stay ({Offset(follow)})");
        ctx.Expect(Math.Abs(start.VerticalOffset - was) < 2, $"scroll.roles: held at the top, the end shouldn't be followed ({was:F0}, now {Offset(start)})");
        follow.ChangeView(null, follow.ScrollableHeight, null, disableAnimation: true);
        await Task.Delay(400);
        await ctx.InvokeButtonAsync("Add");
        await Task.Delay(500);
        ctx.Expect(AtEnd(follow), $"scroll.roles: scrolled to its anchor, it should follow ({Offset(follow)})");

        // scroll.kept: a page keeps its place while another is over it.
        var list = Around("Row 0");
        if (list is null) { ctx.Expect(false, "scroll.kept: the list is missing"); return; }
        list.ChangeView(null, 700, null, disableAnimation: true);
        start.ChangeView(null, 150, null, disableAnimation: true);
        await Task.Delay(500);
        var (listAt, startAt) = (list.VerticalOffset, start.VerticalOffset);
        ctx.Expect(listAt > 600 && startAt is > 148 and < 152, $"scroll.kept: could not scroll ({Offset(list)}, {Offset(start)})");
        var row = Enumerable.Range(0, 300).Select(i => $"Row {i}").First(r => ctx.BoundsOfText(r) is { } b && b.Top >= ctx.BoundsOf(list).Top);
        await ctx.InvokeButtonAsync("Next page");
        await Task.Delay(700);
        ctx.ExpectText("The next page");
        var back = ctx.Find<Button>(b => Microsoft.UI.Xaml.Automation.AutomationProperties.GetName(b) == "Back" && b.Visibility == Visibility.Visible);
        if (back is null) { ctx.Expect(false, "scroll.kept: the page has no Back button"); return; }
        await ctx.InvokeAsync(back, "Back");
        await Task.Delay(700);
        ctx.Expect(Around(row) is { } listNow && Math.Abs(listNow.VerticalOffset - listAt) < 2, $"scroll.kept: the list was at {listAt:F0} ({row}), now {Offset(Around(row))}");
        ctx.Expect(Around("Start 0") is { } startNow && Math.Abs(startNow.VerticalOffset - startAt) < 2, $"scroll.kept: the scroll view was at {startAt:F0}, now {Offset(Around("Start 0"))}");
        await ctx.CaptureAsync("after");
    }

    /// <summary>TepLongListsDemoView: a List scrolls, and long lists build only the rows near the viewport.</summary>
    private static async Task CheckScrollToAsync(HarnessContext ctx)
    {
        // Where a text is in the scroll view around it: its top and bottom, and the view's height.
        (double Top, double Bottom, double Height)? PlaceOf(string label)
        {
            if (ctx.TextBlockWith(label) is not { } text) return null;
            DependencyObject? at = text;
            while (at is not null and not ScrollViewer) at = VisualTreeHelper.GetParent(at);
            if (at is not ScrollViewer scroller) return null;
            var (view, bounds) = (ctx.BoundsOf(scroller), ctx.BoundsOf(text));
            return (bounds.Top - view.Top, bounds.Bottom - view.Top, view.Height);
        }
        void ExpectPlace(string id, string label, Func<(double Top, double Bottom, double Height), bool> right) =>
            ctx.Expect(PlaceOf(label) is { } place && right(place), $"{id}: '{label}' is in the wrong place ({PlaceOf(label)?.ToString() ?? "not built"})");
        static bool Visible((double Top, double Bottom, double Height) p) => p.Top >= -1 && p.Bottom <= p.Height + 1;

        // scroll.appear: a scroll asked for before the first layout. Enough lines follow for it to reach the top.
        await Task.Delay(300);
        ExpectPlace("scroll.appear", "Line 45", p => Math.Abs(p.Top) < 6);
        // scroll.lazy: a row not built yet goes to its anchor, and stays as rows around it are built.
        await ctx.InvokeButtonAsync("Row 600 to the top");
        await Task.Delay(500);
        ExpectPlace("scroll.lazy", "Row 600", p => p.Top is > -1 and < 12);
        await ctx.CaptureAsync("lazy");
        // scroll.minimal: a row in view does not move; one above comes in at the top.
        var before = PlaceOf("Row 603")?.Top;
        await ctx.InvokeButtonAsync("Show row 603");
        await Task.Delay(400);
        ctx.Expect(before is double was && Math.Abs((PlaceOf("Row 603")?.Top ?? -999) - was) < 1, $"scroll.minimal: a visible row should not move ({before} to {PlaceOf("Row 603")?.Top})");
        await ctx.InvokeButtonAsync("Show row 300");
        await Task.Delay(500);
        ExpectPlace("scroll.minimal", "Row 300", p => Visible(p) && p.Top < 12);
        // scroll.new-row: a row the same handler added.
        await ctx.InvokeButtonAsync("Add a row");
        await Task.Delay(500);
        ExpectPlace("scroll.new-row", "Row 1,000", p => Visible(p) && p.Height - p.Bottom < 40);
        // scroll.animated and scroll.edge.
        await ctx.InvokeButtonAsync("Center a line");
        await ctx.InvokeButtonAsync("Other end");
        await Task.Delay(1200);
        ExpectPlace("scroll.animated", "Line 40", p => Math.Abs((p.Top + p.Bottom) / 2 - p.Height / 2) < 6);
        ExpectPlace("scroll.edge", "Item 59", p => Visible(p) && p.Height - p.Bottom < 12);
        // scroll.anchor: starts at the bottom, stays there as it grows, and lets go once scrolled away.
        bool AtBottom((double Top, double Bottom, double Height) p) => Visible(p) && p.Height - p.Bottom < 12;
        ExpectPlace("scroll.anchor", "Message 49", AtBottom);
        // scroll.list-anchor: also a long list, which builds only the rows near the view.
        bool AtListBottom((double Top, double Bottom, double Height) p) => Visible(p) && p.Height - p.Bottom < 40;
        ExpectPlace("scroll.list-anchor", "Entry 199", AtListBottom);
        await ctx.InvokeButtonAsync("New message");
        await Task.Delay(500);
        ExpectPlace("scroll.anchor", "Message 50", AtBottom);
        ExpectPlace("scroll.list-anchor", "Entry 203", AtListBottom);
        DependencyObject? chat = ctx.TextBlockWith("Message 50");
        while (chat is not null and not ScrollViewer) chat = VisualTreeHelper.GetParent(chat);
        (chat as ScrollViewer)?.ChangeView(null, 100, null, disableAnimation: true);
        await Task.Delay(500);
        await ctx.InvokeButtonAsync("New message");
        await Task.Delay(500);
        ctx.Expect(chat is ScrollViewer { VerticalOffset: > 98 and < 102 }, $"scroll.anchor: scrolled away, it should stay ({(chat as ScrollViewer)?.VerticalOffset})");
        await ctx.CaptureAsync("after");
    }

    /// <summary>
    /// TepLayoutLabelsDemoView: a custom Layout gives each child its whole natural width, whatever
    /// fraction of a point that is, so no label is cut short (docs/conformance/containers.md).
    /// </summary>
    private static async Task CheckLayoutLabelsAsync(HarnessContext ctx)
    {
        await Task.Delay(500);
        var labels = ctx.All().OfType<TextBlock>().Where(t => t.ActualWidth > 0 && t.Text.Length > 0).ToList();
        ctx.Expect(labels.Count >= 20, $"containers.layout-labels: expected 20 labels, found {labels.Count}");
        var cut = labels.Where(t => t.IsTextTrimmed).Select(t => $"'{t.Text}' in {t.ActualWidth:F2}").ToList();
        var phrases = labels.Where(t => t.Text.StartsWith("Item ")).ToList();
        ctx.Expect(phrases.Count == 240, $"containers.layout-labels: expected 240 phrases, found {phrases.Count}");
        var wrapped = phrases.Where(t => t.ActualHeight > t.FontSize * 2).Select(t => $"'{t.Text}'").ToList();
        ctx.Expect(wrapped.Count == 0, $"containers.layout-labels: at its natural width no label wraps, but {wrapped.Count} did: {string.Join(", ", wrapped)}");
        ctx.Expect(cut.Count == 0, $"containers.layout-labels: no label should be cut short, but {string.Join(", ", cut)}");
    }

    [DllImport("user32.dll")]
    private static extern bool PostMessageW(nint window, uint message, nint wParam, nint lParam);

    /// <summary>TepDialogOptionsDemoView: what is in an alert besides text and buttons, and a window that asks before it closes.</summary>
    private static async Task CheckDialogsAsync(HarnessContext ctx)
    {
        // present.alert.options
        await ctx.InvokeButtonAsync("Rename");
        await Task.Delay(500);
        var alert = ctx.OpenDialog();
        ctx.Expect(alert is not null, "alert: a dialog should open");
        if (alert is null) return;
        await ctx.CaptureAsync("alert");
        ctx.Expect(alert.Title is Grid { Children: [FontIcon { Glyph.Length: > 0 }, TextBlock { Text: "Rename the item?" }] }, "alert: a warning sign beside the title");
        ctx.Expect(Microsoft.UI.Xaml.Automation.AutomationProperties.GetName(alert) == "Rename the item?", "alert: named by its title");
        var parts = ctx.AllIncludingPopups().ToList();
        var field = parts.OfType<TextBox>().FirstOrDefault();
        var box = parts.OfType<CheckBox>().FirstOrDefault();
        ctx.Expect(field is { Text: "Old", ActualWidth: > 100 }, "alert: its field is shown with its text");
        ctx.Expect(box is { ActualHeight: > 0 } && ctx.PopupHasText("Never ask again"), "alert: its box to tick is shown");
        if (field is null || box is null) return;
        await ctx.SetTextAsync(field, "New", "the alert's field");
        (FrameworkElementAutomationPeer.CreatePeerForElement(box).GetPattern(PatternInterface.Toggle) as IToggleProvider)?.Toggle();
        await Task.Delay(300);
        ctx.Expect(ctx.OpenDialog() is not null, "alert: it stays open while it is filled in");
        ctx.ExpectText("Name New, suppressed yes, answer none");
        await ctx.InvokePopupButtonAsync("Rename It");
        await Task.Delay(500);
        ctx.ExpectText("Name New, suppressed yes, answer renamed");
        ctx.Expect(ctx.OpenDialog() is null, "alert: its button closes it");
        await ctx.InvokeButtonAsync("Plain Alert");
        await Task.Delay(500);
        ctx.Expect(ctx.OpenDialog()?.Title as string == "No symbol", "alert: one without a symbol has only its title");
        await ctx.InvokePopupButtonAsync("Fine");
        await Task.Delay(400);

        // present.close-question, in a window of its own that can go.
        var session = tepui_demo_create_winui_dialogs_session();
        var other = TepWinUIApplication.OpenSessionWindow("Asks first", session);
        var isClosed = false;
        other.Closed += (_, _) => isClosed = true;
        other.Activate();
        await Task.Delay(1500);
        var failures = new List<string>();
        var second = new HarnessContext(other.RootHost, failures, window: other);
        async Task PressCloseAsync()
        {
            const uint WM_SYSCOMMAND = 0x0112;
            const nint SC_CLOSE = 0xF060;
            PostMessageW(WinRT.Interop.WindowNative.GetWindowHandle(other), WM_SYSCOMMAND, SC_CLOSE, 0);
            await Task.Delay(800);
        }
        await PressCloseAsync();
        ctx.Expect(!isClosed, "closing: the window stays while it asks");
        if (isClosed) return;
        ctx.Expect(second.OpenDialog()?.Title as string == "Close without saving?", "closing: the app's question is shown");
        await second.InvokePopupButtonAsync("Stay");
        await Task.Delay(500);
        ctx.Expect(!isClosed && second.OpenDialog() is null && second.HasText("answer stayed"), "closing: the window stays when told to");
        await PressCloseAsync();
        ctx.Expect(!isClosed && second.OpenDialog() is not null, "closing: it asks again the next time");
        await second.InvokePopupButtonAsync("Close Anyway");
        for (var i = 0; i < 30 && !isClosed; i++) await Task.Delay(100);
        ctx.Expect(isClosed, "closing: the window goes when it is let go");
        foreach (var failure in failures) ctx.Expect(false, "closing: " + failure);
        if (!isClosed) other.Close();
    }

    /// <summary>TepWindowsDemoApp: what Windows says of the windows that the app opens.</summary>
    private static async Task CheckWindowsAsync(HarnessContext ctx)
    {
        await Task.Delay(300);
        var main = WinRT.Interop.WindowNative.GetWindowHandle(ctx.Window);
        static nint Named(string title) => TepWindows.Mine().FirstOrDefault(w => TepWindows.Title(w) == title);
        async Task<nint> OpenAsync(string button, string title)
        {
            await ctx.InvokeButtonAsync(button);
            for (var i = 0; i < 40 && Named(title) == 0; i++) await Task.Delay(100);
            await Task.Delay(700);
            var window = Named(title);
            ctx.Expect(window != 0, $"scenes.windows: '{button}' should open '{title}'");
            return window;
        }
        async Task PressCloseAsync(nint window)
        {
            PostMessageW(window, 0x0112, 0xF060, 0);
            await Task.Delay(700);
        }
        var scale = ctx.Root.XamlRoot.RasterizationScale;
        var work = Microsoft.UI.Windowing.DisplayArea.GetFromWindowId(ctx.Window.AppWindow.Id, Microsoft.UI.Windowing.DisplayAreaFallback.Nearest).WorkArea;

        // scenes.window-limits
        var usual = TepWindows.Style(main);
        ctx.Expect((usual & (TepWindows.Frame | TepWindows.MinimizeBox | TepWindows.MaximizeBox)) == (TepWindows.Frame | TepWindows.MinimizeBox | TepWindows.MaximizeBox),
            "scenes.window-limits: a window has all its buttons and borders otherwise");
        var fixedWindow = await OpenAsync("Open Fixed", "Fixed Window");
        if (fixedWindow == 0) return;
        ctx.Expect((TepWindows.Style(fixedWindow) & (TepWindows.Frame | TepWindows.MinimizeBox | TepWindows.MaximizeBox)) == 0,
            $"scenes.window-limits: it can't be resized or minimized ({TepWindows.Style(fixedWindow):X})");
        var (fixedWidth, fixedHeight) = TepWindows.ClientSize(fixedWindow);
        ctx.Expect(Math.Abs(fixedWidth / scale - 420) <= 3 && Math.Abs(fixedHeight / scale - 340) <= 3,
            $"scenes.window-limits: it has the scene's size below its title bar ({fixedWidth / scale:F0} x {fixedHeight / scale:F0})");
        await PressCloseAsync(fixedWindow);
        ctx.Expect(Named("Fixed Window") != 0, "scenes.window-limits: a person can't close it");
        await ctx.InvokeButtonAsync("Close Fixed");
        await Task.Delay(700);
        ctx.Expect(Named("Fixed Window") == 0, "scenes.window-limits: the app can close it");

        // In front of the main window
        var tools = await OpenAsync("Open Tools", "Tool Window");
        ctx.Expect(TepWindows.Owner(tools) == main, "scenes.window-limits: a utility window stays in front of the main window");
        var toolFrame = TepWindows.Bounds(tools);
        ctx.Expect(Math.Abs(toolFrame.Left - work.X) <= 2 && Math.Abs(toolFrame.Top - work.Y) <= 2,
            $"scenes.window-position: .topLeading should be the work area's corner, {work.X},{work.Y}, not {toolFrame.Left},{toolFrame.Top}");
        await ctx.InvokeButtonAsync("Close Tools");
        await Task.Delay(700);
        ctx.Expect(Named("Tool Window") == 0 && TepWindows.IsVisible(main), "scenes.windows: the main window stays when the tools close");

        // Pushed, with the size of its content
        var small = await OpenAsync("Push Small", "Small Window");
        ctx.Expect(!TepWindows.IsVisible(main), "scenes.windows: a pushed window hides the one it came from");
        ctx.Expect((TepWindows.Style(small) & TepWindows.Frame) == 0, "scenes.window-limits: a window with the size of its content can't be resized");
        var (smallWidth, smallHeight) = TepWindows.ClientSize(small);
        ctx.Expect(smallWidth / scale is > 80 and < 250 && smallHeight / scale is > 90 and < 200, $"scenes.window-limits: it has the size of its content ({smallWidth / scale:F0} x {smallHeight / scale:F0})");
        var smallFrame = TepWindows.Bounds(small);
        ctx.Expect(Math.Abs(smallFrame.Right - work.X - work.Width) <= 2 && Math.Abs(smallFrame.Bottom - work.Y - work.Height) <= 2,
            $"scenes.window-position: .bottomTrailing should be the work area's corner, {work.X + work.Width},{work.Y + work.Height}, not {smallFrame.Right},{smallFrame.Bottom}");
        await Task.Delay(1800);
        ctx.Expect(TepWindows.Bounds(small).Right <= work.X + work.Width + 2, "scenes.on-screen: a window that grows with its content stays on the display");
        var (longWidth, longHeight) = TepWindows.ClientSize(small);
        ctx.Expect(longWidth > smallWidth + 60 * scale && longHeight == smallHeight, $"scenes.window-limits: it grows with its content ({longWidth / scale:F0} x {longHeight / scale:F0})");
        await PressCloseAsync(small);
        ctx.Expect(Named("Small Window") == 0 && TepWindows.IsVisible(main), "scenes.windows: the window comes back when the pushed one closes");

        // A size from its content and the display
        var placed = await OpenAsync("Open Placed", "Placed Window");
        var (placedWidth, placedHeight) = TepWindows.ClientSize(placed);
        ctx.Expect(placedWidth / scale is > 90 and <= 405 && Math.Abs(placedHeight / scale - 40 - work.Height / scale / 2) <= 3,
            $"scenes.windows: the scene says how large it starts ({placedWidth / scale:F0} x {placedHeight / scale:F0}, work area {work.Height / scale:F0})");
        var placedFrame = TepWindows.Bounds(placed);
        ctx.Expect(Math.Abs(placedFrame.Left - work.X - 100 * scale) <= 2 && Math.Abs(placedFrame.Top - work.Y - 50 * scale) <= 2,
            $"scenes.window-position: the scene's point is 100,50 in the work area, not {(placedFrame.Left - work.X) / scale:F0},{(placedFrame.Top - work.Y) / scale:F0}");
        await PressCloseAsync(placed);

        // What Windows sends as a person resizes: no mouse is used.
        TepWindows.Resize(main, sizing: false);
        await Task.Delay(300);
        ctx.ExpectText("Resizing: none");
        TepWindows.Resize(main, sizing: true);
        await Task.Delay(300);
        ctx.ExpectText("Resizing: none, starts, stops");
    }

    /// <summary>TepFirstWindowDemoApp: the first window closes before the others, and the app goes on.</summary>
    private static async Task CheckFirstWindowAsync(HarnessContext ctx)
    {
        var main = (TepWinUIWindow)ctx.Window;
        static nint Handle(Window window) => WinRT.Interop.WindowNative.GetWindowHandle(window);
        static bool IsShown(Window window) => TepWindows.IsVisible(Handle(window));
        var failures = new List<string>();
        async Task<HarnessContext?> OpenAsync(HarnessContext from, string button)
        {
            var before = TepWinUIApplication.OpenWindows.ToList();
            await from.InvokeButtonAsync(button);
            for (var i = 0; i < 40 && TepWinUIApplication.OpenWindows.Count == before.Count; i++) await Task.Delay(100);
            await Task.Delay(700);
            var opened = TepWinUIApplication.OpenWindows.Except(before).FirstOrDefault();
            ctx.Expect(opened is not null, $"scenes.first-window: '{button}' should open a window");
            return opened is null ? null : new HarnessContext(opened.RootHost, failures, window: opened);
        }
        static async Task PressCloseAsync(Window window)
        {
            PostMessageW(Handle(window), 0x0112, 0xF060, 0);
            await Task.Delay(700);
        }
        // Restoring a window puts it in front, whatever had the keyboard.
        static async Task BringForwardAsync(Window window)
        {
            var presenter = (Microsoft.UI.Windowing.OverlappedPresenter)window.AppWindow.Presenter;
            presenter.Minimize();
            await Task.Delay(500);
            presenter.Restore(true);
            await Task.Delay(700);
        }
        ctx.ExpectText("More windows can open");
        main.SetMinimumSize(500, 400);
        if (await OpenAsync(ctx, "New Page") is not { } second) return;
        ctx.ExpectText("2 shown");

        // scenes.window-title: the page's, before the window's own; and scenes.new-window-place
        var program = main.Title.Split(" - ").Last();
        void ExpectTitle(HarnessContext window, string title, string when) => ctx.Expect(
            window.Window.Title == title, $"scenes.window-title: {when}, the window should be '{title}' ('{window.Window.Title}')");
        ExpectTitle(ctx, $"Page 1 - {program}", "on the first page");
        ExpectTitle(second, "Page 2 - Page", "on the second page");
        await second.InvokeButtonAsync("Details");
        ExpectTitle(second, "Details - Page", "after going on");
        ExpectTitle(ctx, $"Page 1 - {program}", "while the other goes on");
        await second.InvokeButtonAsync("Details");
        ExpectTitle(second, "Page 2 - Page", "back again");
        await second.InvokeButtonAsync("Show Sheet");
        await Task.Delay(500);
        ctx.Expect(second.OpenDialog() is not null, "scenes.window-title: the sheet should open");
        ExpectTitle(second, "Page 2 - Page", "under a sheet");
        await second.InvokePopupButtonAsync("Done");
        await Task.Delay(500);
        var places = TepWinUIApplication.OpenWindows.Select(w => (w.AppWindow.Position.X, w.AppWindow.Position.Y)).ToList();
        ctx.Expect(places.Distinct().Count() == places.Count, $"scenes.new-window-place: a new window shouldn't be exactly over another ({string.Join(", ", places)})");

        // scenes.minimum-size: another window of the scene has the same.
        var scale = second.Root.XamlRoot.RasterizationScale;
        second.Window.AppWindow.Resize(new Windows.Graphics.SizeInt32(200, 150));
        await Task.Delay(300);
        var size = second.Window.AppWindow.Size;
        ctx.Expect(size.Width >= 500 * scale - 1 && size.Height >= 400 * scale - 1, $"scenes.minimum-size: another window of the scene should have the first one's ({size.Width}x{size.Height} at {scale})");

        // scenes.several-windows
        await BringForwardAsync(second.Window);
        ctx.ExpectText("Page 1 is not active");
        second.ExpectText("Page 2 is active");
        ctx.Expect(TepWinUIApplication.WindowInFront() == second.Window, "scenes.single-instance: the window that was in front last comes forward");
        TepWinUINativeBridge.DeliverOpenUrl("harness://page");
        await Task.Delay(300);
        ctx.ExpectText("The last link came to page 2");
        await BringForwardAsync(main);
        ctx.ExpectText("Page 1 is active");
        second.ExpectText("Page 2 is not active");
        ctx.Expect(TepWinUIApplication.WindowInFront() == main, "scenes.single-instance: the first window, now that it is in front");
        await ctx.CaptureAsync("both");

        // scenes.first-window: it leaves the screen, its views go, and the app stays.
        var isClosed = false;
        main.Closed += (_, _) => isClosed = true;
        await PressCloseAsync(main);
        ctx.Expect(!IsShown(main) && !isClosed, "scenes.first-window: it leaves the screen, and the app that is in it stays");
        second.ExpectText("1 shown");
        ctx.Expect(TepWinUIApplication.WindowInFront() == second.Window, "scenes.single-instance: one that was closed never comes forward");
        if (await OpenAsync(second, "Open Notes") is not { } notes) return;
        notes.ExpectText("Notes, pages: 1");
        ctx.Expect(TepWinUIApplication.WindowInFront() == notes.Window, "scenes.single-instance: a window that the app opened for a link comes forward");
        await PressCloseAsync(notes.Window);
        ctx.Expect(TepWinUIApplication.WindowInFront() == second.Window, "scenes.single-instance: the one before it is next");
        if (await OpenAsync(second, "New Page") is not { } third) return;
        third.ExpectText("2 shown");
        ctx.Expect(third.Window.AppWindow.Position != second.Window.AppWindow.Position, "scenes.new-window-place: nor should the third");
        await PressCloseAsync(second.Window);
        ctx.Expect(!isClosed && IsShown(third.Window), "scenes.first-window: the app goes on with the third window");

        // It ends with the last one. Without this, this program would too, before it could say so.
        Application.Current.DispatcherShutdownMode = DispatcherShutdownMode.OnExplicitShutdown;
        await PressCloseAsync(third.Window);
        ctx.Expect(isClosed && TepWinUIApplication.OpenWindows.Count == 0, $"scenes.first-window: all windows should be gone ({TepWinUIApplication.OpenWindows.Count} left)");
        foreach (var failure in failures) ctx.Expect(false, failure);
    }

    /// <summary>TepWindowValuesDemoApp: a value whose window is there brings that window forward, the first one too.</summary>
    private static async Task CheckWindowValuesAsync(HarnessContext ctx)
    {
        var main = (TepWinUIWindow)ctx.Window;
        static nint Handle(Window window) => WinRT.Interop.WindowNative.GetWindowHandle(window);
        static bool IsMinimized(Window window) => ((Microsoft.UI.Windowing.OverlappedPresenter)window.AppWindow.Presenter).State == Microsoft.UI.Windowing.OverlappedPresenterState.Minimized;
        var failures = new List<string>();
        ctx.ExpectText("Map 1 is ");
        await ctx.InvokeButtonAsync("Open 2");
        for (var i = 0; i < 40 && TepWinUIApplication.OpenWindows.Count < 2; i++) await Task.Delay(100);
        await Task.Delay(700);
        if (TepWinUIApplication.OpenWindows.FirstOrDefault(window => window != main) is not { } opened)
        {
            ctx.Expect(false, "scenes.window-values: a value without a window should open one");
            return;
        }
        var second = new HarnessContext(opened.RootHost, failures, window: opened);
        second.ExpectText("Map 2 is ");

        async Task ExpectForwardAsync(HarnessContext from, string button, Window window, string what)
        {
            // Restoring the window puts it in front, whatever had the keyboard: only a program in front may bring others there.
            var presenter = (Microsoft.UI.Windowing.OverlappedPresenter)from.Window.AppWindow.Presenter;
            presenter.Minimize();
            await Task.Delay(500);
            presenter.Restore(true);
            await Task.Delay(700);
            ctx.Expect(TepWinUIApplication.WindowInFront() == from.Window, $"scenes.window-values: {what}: the other window should be in front before");
            await from.InvokeButtonAsync(button);
            await Task.Delay(900);
            ctx.Expect(TepWinUIApplication.OpenWindows.Count == 2, $"scenes.window-values: {what}: no other window should open ({TepWinUIApplication.OpenWindows.Count})");
            ctx.Expect(TepWindows.IsVisible(Handle(window)) && !IsMinimized(window) && TepWinUIApplication.WindowInFront() == window,
                $"scenes.window-values: {what}: its window should come forward (shown {TepWindows.IsVisible(Handle(window))}, minimized {IsMinimized(window)})");
        }
        await ExpectForwardAsync(second, "Open 1", main, "the first window");
        ctx.ExpectText("Map 1 is active");
        await ExpectForwardAsync(ctx, "Open 2", opened, "another window");
        second.ExpectText("Map 2 is active");
        ((Microsoft.UI.Windowing.OverlappedPresenter)main.AppWindow.Presenter).Minimize();
        await ExpectForwardAsync(second, "Open 1", main, "the first window, minimized");
        PostMessageW(Handle(main), 0x0112, 0xF060, 0);
        await Task.Delay(700);
        ctx.Expect(!TepWindows.IsVisible(Handle(main)), "scenes.window-values: the first window should close");
        await ExpectForwardAsync(second, "Open 1", main, "the first window, closed");
        ctx.ExpectText("Map 1 is active");
        foreach (var failure in failures) ctx.Expect(false, failure);
    }

    /// <summary>TepAppServicesDemoView: the screen stays on while the app asks for it, and its last window stays when its delegate says so.</summary>
    private static async Task CheckAppServicesAsync(HarnessContext ctx)
    {
        // What this thread has asked Windows for: the call answers with the state before it, which is put back.
        static bool KeepsScreenOn()
        {
            const uint Continuous = 0x80000000, DisplayRequired = 2;
            var state = SetThreadExecutionState(Continuous);
            if (state != 0) SetThreadExecutionState(state | Continuous);
            return (state & DisplayRequired) != 0;
        }
        ctx.Expect(!KeepsScreenOn(), "screen: nothing should keep it on at first");
        await ctx.InvokeButtonAsync("Keep On");
        await Task.Delay(300);
        ctx.Expect(KeepsScreenOn(), "screen: it should stay on while the app asks for it");
        await ctx.InvokeButtonAsync("Release");
        await Task.Delay(300);
        ctx.Expect(!KeepsScreenOn(), "screen: it may turn off again");

        const uint WM_SYSCOMMAND = 0x0112;
        const nint SC_CLOSE = 0xF060;
        PostMessageW(WinRT.Interop.WindowNative.GetWindowHandle(ctx.Window), WM_SYSCOMMAND, SC_CLOSE, 0);
        await Task.Delay(800);
        ctx.ExpectText("Asked to quit 1 times");
        await ctx.CaptureAsync("asked");
    }

    /// <summary>TepTextPicturesDemoView: images among the words of a text.</summary>
    private static async Task CheckTextPicturesAsync(HarnessContext ctx)
    {
        await Task.Delay(300);
        await ctx.CaptureAsync("start");
        // text.picture: an image stands on the line of the words, in its own size, and isn't read out.
        static List<Run> PicturedRuns(RichTextBlock block) => block.Blocks.OfType<Paragraph>().SelectMany(p => p.Inlines)
            .SelectMany(i => i is Hyperlink link ? link.Inlines.OfType<Run>() : i is Run run ? [run] : Enumerable.Empty<Run>()).ToList();
        RichTextBlock? PicturedWith(string part) => ctx.Find<RichTextBlock>(t => PicturedRuns(t).Any(r => r.Text.Contains(part)));
        RichTextBlock? Pictured() => PicturedWith(" picture");
        var framed = Pictured();
        var picture = framed is null ? null : VisualTreeDump.Walk(framed).OfType<Image>().FirstOrDefault();
        ctx.Expect(picture is { ActualWidth: 40, ActualHeight: 20 }, $"text.picture: 80 by 40 pixels at scale 2 are 40 by 20 points, not {picture?.ActualWidth} by {picture?.ActualHeight}");
        ctx.Expect(picture?.Source is Microsoft.UI.Xaml.Media.Imaging.BitmapImage { PixelWidth: 80 }, "text.picture: the image should be loaded");
        ctx.Expect(framed is not null && FrameworkElementAutomationPeer.CreatePeerForElement(framed).GetName() == "A  picture", "text.picture: only the words are read out");
        if (framed is not null && picture is not null)
        {
            var bottom = ctx.BoundsOf(picture).Bottom - ctx.BoundsOf(framed).Top;
            var line = framed.BaselineOffset;
            ctx.Expect(Math.Abs(bottom - line) < 1.5, $"text.picture: its lower edge should be on the baseline ({bottom:F1}, baseline {line:F1})");
        }

        // Links and background colors after an image: the color is under its own words.
        if (PicturedWith("highlighted") is { } mark)
        {
            var words = PicturedRuns(mark).First(r => r.Text.Contains("highlighted"));
            var (from, to) = (words.ContentStart.GetCharacterRect(LogicalDirection.Forward).X, words.ContentEnd.GetCharacterRect(LogicalDirection.Backward).X);
            var bitmap = new Microsoft.UI.Xaml.Media.Imaging.RenderTargetBitmap();
            await bitmap.RenderAsync(mark);
            var pixels = System.Runtime.InteropServices.WindowsRuntime.WindowsRuntimeBufferExtensions.ToArray(await bitmap.GetPixelsAsync());
            var scale = mark.XamlRoot.RasterizationScale;
            var yellow = Enumerable.Range(0, bitmap.PixelWidth).Where(x => Enumerable.Range(0, bitmap.PixelHeight).Any(y =>
                pixels[(y * bitmap.PixelWidth + x) * 4 + 3] > 200 && pixels[(y * bitmap.PixelWidth + x) * 4 + 2] > 180 &&
                pixels[(y * bitmap.PixelWidth + x) * 4 + 1] > 150 && pixels[(y * bitmap.PixelWidth + x) * 4] < 120)).ToList();
            ctx.Expect(yellow.Count > 0 && Math.Abs(yellow[0] / scale - from) < 3 && Math.Abs(yellow[^1] / scale - to) < 3,
                $"text.picture: the background should be under its words ({from:F0} to {to:F0}), not from {yellow.FirstOrDefault() / scale:F0} to {yellow.LastOrDefault() / scale:F0}");
            var press = FrameworkElementAutomationPeer.CreatePeerForElement(mark).GetChildren()?
                .Select(p => p.GetPattern(PatternInterface.Invoke)).OfType<IInvokeProvider>().FirstOrDefault();
            ctx.Expect(press is not null, "text.picture: assistive technology can reach a link after an image");
            press?.Invoke();
            await ctx.ExpectSoonAsync("Opened https://example.com/pictured", "text.picture: the link should open");
        }
        else ctx.Expect(false, "text.picture: the marked text should be shown");
        DependencyObject? shrunk = PicturedWith("get smaller");
        while (shrunk is not null and not TepShrinkHost) shrunk = VisualTreeHelper.GetParent(shrunk);
        ctx.Expect(shrunk is TepShrinkHost { Scale: < 0.95 and >= 0.5 }, $"text.picture: one line should get smaller to fit ({(shrunk as TepShrinkHost)?.Scale:F2})");
        ctx.Expect(PicturedWith("Heading")?.FontWeight.Weight >= 600, $"text.picture: a section's header looks like one ({PicturedWith("Heading")?.FontWeight.Weight})");

        // A text can lose its image, and get it back.
        await ctx.InvokeButtonAsync("Switch");
        await Task.Delay(200);
        ctx.Expect(Pictured() is null && ctx.TextBlockWith("No picture") is not null, "text.picture: a text can lose its image");
        await ctx.InvokeButtonAsync("Switch");
        await Task.Delay(200);
        ctx.Expect(Pictured() is not null && ctx.TextBlockWith("No picture") is null, "text.picture: and get it back");
    }

    /// <summary>TepTabSidebarDemoView: titles and views around the tabs of a sidebar, and hiding a tab.</summary>
    private static async Task CheckInspectorAsync(HarnessContext ctx)
    {
        await Task.Delay(300);
        var window = ctx.Root.XamlRoot.Size;
        void IsLaidOut(double panel, string when)
        {
            // Compared in the window: the root view can be smaller than it without the panel.
            double? Left(string text) => ctx.TextBlockWith(text) is { } block ? block.TransformToVisual(null).TransformPoint(default).X : null;
            var page = ctx.TextBlockWith("The page");
            if (Left("The page") is not { } left || page is null) { ctx.Expect(false, $"containers.inspector-width: {when}: the page should show"); return; }
            var middle = left + page.ActualWidth / 2;
            var expected = (window.Width - (panel > 0 ? panel + 1 : 0)) / 2;
            ctx.Expect(Math.Abs(middle - expected) < 1.5, $"containers.inspector-width: {when}: the page is in the middle of the rest ({middle:F0} vs {expected:F0})");
            if (panel == 0) ctx.Expect(!ctx.HasText("The panel"), $"containers.inspector-width: {when}: no panel");
            else ctx.Expect(Left("The panel") is { } at && Math.Abs(at - (window.Width - panel)) < 1.5, $"containers.inspector-width: {when}: the panel is {panel} wide, at the end ({Left("The panel"):F0} of {window.Width:F0})");
        }
        IsLaidOut(0, "at first");
        await ctx.InvokeButtonAsync("Panel");
        await Task.Delay(300);
        IsLaidOut(220, "with its panel");
        await ctx.CaptureAsync("panel");
        await ctx.InvokeButtonAsync("Width");
        await Task.Delay(300);
        IsLaidOut(360, "with another width");
        await ctx.InvokeButtonAsync("Panel");
        await Task.Delay(300);
        IsLaidOut(0, "with the panel gone");
    }

    private static async Task CheckSearchButtonAsync(HarnessContext ctx)
    {
        await Task.Delay(300);
        await ctx.CaptureAsync("folded");
        var search = ctx.Find<AutoSuggestBox>(_ => true);
        var button = ctx.Find<Button>(b => Microsoft.UI.Xaml.Automation.AutomationProperties.GetName(b) == "Search trees");
        if (search is null || button is null) { ctx.Expect(false, $"search.minimized: no field or button ({search is not null}, {button is not null})"); return; }
        void IsFolded(bool folded, string when) => ctx.Expect(IsShown(button) == folded && IsShown(search) != folded,
            $"search.minimized: {when}: {(folded ? "only the button" : "only the field")} should show (button {IsShown(button)}, field {IsShown(search)})");
        IsFolded(true, "before it is used");
        ctx.ExpectText("Query '', selected nothing");
        var top = ctx.BoundsOfText("Query '', selected nothing")?.Top;

        await ctx.InvokeAsync(button, "the search button");
        await Task.Delay(400);
        IsFolded(false, "once pressed");
        await ctx.CaptureAsync("open");
        var opened = ctx.Find<TextBlock>(t => t.Text.StartsWith("Query '', selected", StringComparison.Ordinal)) is { } line ? ctx.BoundsOf(line).Top : (double?)null;
        ctx.Expect(opened is { } now && top is { } then && Math.Abs(now - then) < 1, $"search.minimized: the page should stay where it is ({top} vs {opened}; button {button.ActualHeight}, field {search.ActualHeight})");
        var field = VisualTreeDump.Walk(search).OfType<TextBox>().FirstOrDefault();
        if (field is null) { ctx.Expect(false, "search.minimized: the box has no text field"); return; }
        ctx.Expect(field.FocusState != FocusState.Unfocused, "search.minimized: the field should have the focus, to type at once");

        // Left empty it is a button again; with a text it stays.
        ctx.Find<Button>(b => VisualTreeDump.TextOf(b) == "Fill")!.Focus(FocusState.Programmatic);
        await Task.Delay(400);
        IsFolded(true, "left empty");
        await ctx.InvokeButtonAsync("Fill");
        await Task.Delay(400);
        IsFolded(false, "with a text from the app");
        ctx.Expect(field.Text == "pear tree", $"search.minimized: the field should show the text (was '{field.Text}')");

        field.Select(5, 4);
        await ctx.ExpectSoonAsync("Query 'pear tree', selected 'tree'", "search.selection: the app should know what is selected");
        await ctx.InvokeButtonAsync("Select");
        await Task.Delay(300);
        ctx.Expect(field.SelectedText == "pear", $"search.selection: the app can select (was '{field.SelectedText}')");
        await ctx.CaptureAsync("selected");
        await ctx.InvokeButtonAsync("Empty");
        await Task.Delay(400);
        IsFolded(true, "emptied by the app");
    }

    private static async Task CheckTitleMenuAsync(HarnessContext ctx)
    {
        await Task.Delay(300);
        TextBlock? Title(int renamed) => ctx.Find<TextBlock>(t => t.Text == $"Report {renamed}" && IsShown(t));
        DropDownButton? Menu() => ctx.Find<DropDownButton>(IsShown);
        for (var columns = 1; columns <= 3; columns++)
        {
            var before = columns - 1;
            await ctx.CaptureAsync($"columns{columns}");
            if (Title(before) is not { } title || Menu() is not { } menu)
            {
                ctx.Expect(false, $"nav.title-menu: {columns} columns should show the title and its menu ({Title(before) is not null}, {Menu() is not null})");
                return;
            }
            void IsBeside(string when)
            {
                var (text, button) = (ctx.BoundsOf(title), ctx.BoundsOf(menu));
                ctx.Expect(button.Left >= text.Right && button.Left - text.Right < 12 && button.Top < text.Bottom && text.Top < button.Bottom,
                    $"nav.title-menu: {columns} columns, {when}: the menu is right after the title ({text} vs {button})");
            }
            IsBeside("at the start");
            static bool IsPlain(DropDownButton button) => button.Background is SolidColorBrush { Color.A: 0 };
            ctx.Expect(IsPlain(menu), $"nav.title-menu: {columns} columns: only an arrow, without a button's background");
            var left = ctx.BoundsOf(title).Left;

            await ctx.InvokeButtonAsync("Center");
            await Task.Delay(300);
            IsBeside("in the middle");
            await ctx.CaptureAsync($"centered{columns}");
            if (ctx.BoundsOfText($"Page {columns}, renamed {before}") is { } page)
            {
                // The page's text is in the middle of the page. A toolbar's button beside the title takes some of its room.
                var middle = (ctx.BoundsOf(title).Left + ctx.BoundsOf(menu).Right) / 2;
                ctx.Expect(Math.Abs(middle - (page.Left + page.Right) / 2) < (columns == 3 ? 60 : 4) && ctx.BoundsOf(title).Left > left + 40,
                    $"nav.title-menu: {columns} columns: the title is in the middle ({middle:F0} vs {(page.Left + page.Right) / 2:F0})");
            }
            else ctx.Expect(false, "nav.title-menu: the page should show");
            await ctx.InvokeButtonAsync("Center");
            await Task.Delay(300);
            ctx.Expect(Math.Abs(ctx.BoundsOf(title).Left - left) < 1, $"nav.title-menu: {columns} columns: and back at the start");

            // Without a title the menu is still there, and it goes back to the title.
            await ctx.InvokeButtonAsync("Title");
            await Task.Delay(300);
            ctx.Expect(Title(before) is null && Menu() is { } alone && !IsPlain(alone), $"nav.title-menu: {columns} columns: without a title the menu stays, as a button");
            await ctx.InvokeButtonAsync("Title");
            await Task.Delay(300);
            if (Title(before) is { } again)
            {
                title = again;
                IsBeside("with its title again");
            }
            else ctx.Expect(false, $"nav.title-menu: {columns} columns: the title should be back");

            await ctx.InvokeAsync(menu, "the title's menu");
            await Task.Delay(400);
            await ctx.InvokePopupButtonAsync("Rename");
            await ctx.ExpectSoonAsync($"Page {columns}, renamed {columns}", "nav.title-menu: the menu's button should run");
            ctx.Expect(Title(columns) is not null, "nav.title-menu: and the title follow");
            if (columns == 3) break;
            await ctx.InvokeButtonAsync("More Columns");
            await ctx.ExpectSoonAsync($"Page {columns + 1}, renamed {columns}", "nav.title-menu: the next layout");
            await Task.Delay(300);
        }
    }

    private static async Task CheckTabSidebarAsync(HarnessContext ctx)
    {
        await Task.Delay(300);
        await ctx.CaptureAsync("start");
        var nav = ctx.Find<NavigationView>(_ => true);
        if (nav is null) { ctx.Expect(false, "tabs.sections: no NavigationView"); return; }
        string Rows() => string.Join(", ", nav.MenuItems.Select(m => m switch
        {
            NavigationViewItemSeparator => "-",
            NavigationViewItemHeader { Content: Grid row } => $"[{((TextBlock)row.Children[0]).Text}+{row.Children.Count - 1}]",
            NavigationViewItem tab => tab.Content as string,
            _ => m.GetType().Name,
        }));
        NavigationViewItem Tab(string title) => nav.MenuItems.OfType<NavigationViewItem>().First(i => i.Content as string == title);
        bool Shows(string text) => ctx.TextBlockWith(text) is { } block && IsShown(block);

        ctx.Expect(nav.PaneDisplayMode == NavigationViewPaneDisplayMode.Left, $"tabs.sections: a wide window should have a sidebar ({nav.ActualWidth:F0} wide, {nav.PaneDisplayMode})");
        ctx.Expect(Rows() == "Home, [Library+1], Songs, Albums, -, About", $"tabs.sections: titles above the tabs, and a line after a section ({Rows()})");
        ctx.Expect(Shows("Pane header") && Shows("Pane footer"), "tabs.sections: views above and below the tabs");
        if (ctx.BoundsOfText("Pane header") is { } above && ctx.BoundsOfText("Pane footer") is { } below && ctx.BoundsOfText("Page home, added 0") is { } page)
        {
            var (first, last) = (ctx.BoundsOf(Tab("Home")), ctx.BoundsOf(Tab("About")));
            ctx.Expect(above.Bottom <= first.Top && below.Top >= last.Bottom, "tabs.sections: they are around the tabs, not over them");
            ctx.Expect(above.Right <= page.Left && below.Right <= page.Left, "tabs.sections: they are in the sidebar");
        }
        else ctx.Expect(false, "tabs.sections: header, footer and page should be shown");
        ctx.Expect(Tab("Songs").InfoBadge is { Value: 4 } && Tab("Home").InfoBadge is null, "tabs.sections: the badge is on its own tab, also while another one shows");
        await ctx.InvokeButtonAsync("Add");
        await ctx.ExpectSoonAsync("Page home, added 1", "tabs.sections: the action of a section should run");
        nav.SelectedItem = Tab("About");
        await ctx.ExpectSoonAsync("Page about", "tabs.sections: a tab after a section should show its own page");
        ctx.Expect(ReferenceEquals(nav.SelectedItem, Tab("About")), "tabs.sections: and stay chosen");

        // Folded, there is room for icons only.
        nav.IsPaneOpen = false;
        await Task.Delay(400);
        ctx.Expect(!Shows("Pane header") && !Shows("Pane footer") && !Shows("Library"), "tabs.sections: a folded sidebar shows only its tabs");
        nav.IsPaneOpen = true;
        await Task.Delay(400);
        ctx.Expect(Shows("Pane header") && Shows("Library"), "tabs.sections: and all again when it opens");

        // A narrow one is a tab bar, which has only the tabs.
        nav.Width = 600;
        await Task.Delay(400);
        ctx.Expect(nav.PaneDisplayMode == NavigationViewPaneDisplayMode.Top && Rows() == "Home, Songs, Albums, About" && !Shows("Pane header"), $"tabs.sections: a tab bar has only the tabs ({nav.PaneDisplayMode}: {Rows()})");
        nav.Width = double.NaN;
        await Task.Delay(400);
        ctx.Expect(Rows() == "Home, [Library+1], Songs, Albums, -, About" && Shows("Pane header"), $"tabs.sections: the sidebar comes back whole ({Rows()})");

        // tabs.editing: people hide a tab.
        await ctx.InvokeButtonAsync("Edit");
        await Task.Delay(800);
        await ctx.CaptureAsync("editing");
        List<FrameworkElement> Boxes() => ctx.AllIncludingPopups().Where(e => e is ToggleSwitch or CheckBox).Cast<FrameworkElement>().Distinct().ToList();
        var boxes = Boxes();
        ctx.Expect(boxes.Count == 2, $"tabs.editing: a box for each tab that can be changed ({boxes.Count})");
        if (boxes.Count != 2) return;
        if (boxes[0] is ToggleSwitch toggle) toggle.IsOn = false; else ((CheckBox)boxes[0]).IsChecked = false;
        await Task.Delay(300);
        ctx.Expect(Boxes().Count == 2, "tabs.editing: what is hidden can be shown again");
        await ctx.InvokePopupButtonAsync("Done");
        await Task.Delay(800);
        ctx.Expect(Rows() == "Home, [Library+1], Albums, -, About" && ReferenceEquals(nav.SelectedItem, Tab("About")), $"tabs.editing: a hidden tab goes, and the chosen one stays ({Rows()})");
    }

    /// <summary>TepStyledTextDemoView: the parts of a text have their own styles, and a link is the view's to open.</summary>
    private static async Task CheckStyledTextAsync(HarnessContext ctx)
    {
        await Task.Delay(300);
        await ctx.CaptureAsync("before");
        static List<Run> Runs(TextBlock block) => block.Inlines
            .SelectMany(i => i is Hyperlink link ? link.Inlines : (IEnumerable<Inline>)new[] { i }).OfType<Run>().ToList();
        static string Joined(TextBlock block) => string.Concat(Runs(block).Select(r => r.Text));
        TextBlock? Block(string start) => ctx.Find<TextBlock>(t => Joined(t).StartsWith(start) || t.Text.StartsWith(start));

        var mixed = Block("Plain, ");
        ctx.Expect(mixed is not null, "text.runs: the text with parts should be shown");
        if (mixed is null) return;
        Run? Part(string text) => Runs(mixed).FirstOrDefault(r => r.Text == text);
        ctx.Expect(Part("bold")?.FontWeight.Weight == 700 && Part("Plain, ")?.FontWeight.Weight == mixed.FontWeight.Weight, "text.runs: only the bold part is bold");
        ctx.Expect(Part("italic")?.FontStyle == Windows.UI.Text.FontStyle.Italic, "text.runs: the italic part");
        ctx.Expect(Part("large")?.FontSize > mixed.FontSize, "text.runs: a part with its own size");
        ctx.Expect(Part("struck")?.TextDecorations == Windows.UI.Text.TextDecorations.Strikethrough, "text.runs: the struck part");
        ctx.Expect(Part("under")?.TextDecorations == Windows.UI.Text.TextDecorations.Underline, "text.runs: the underlined part");
        ctx.Expect(Part("code")?.FontFamily.Source != mixed.FontFamily.Source, "text.runs: the monospaced part");
        ctx.Expect(mixed.Text == Joined(mixed), $"text.runs: the whole text is read as one ('{mixed.Text}')");
        var spoken = FrameworkElementAutomationPeer.CreatePeerForElement(mixed).GetName();
        ctx.Expect(spoken == Joined(mixed), $"text.runs: a screen reader is given the whole text ('{spoken}')");
        ctx.Expect(mixed.ActualHeight > mixed.FontSize * 2.5, $"text.runs: a text with parts wraps ({mixed.ActualHeight:F0} high)");

        // text.digits: a clock does not move as it counts.
        double WidthOf(string text)
        {
            var block = ctx.TextBlockWith(text)!;
            block.Measure(new Windows.Foundation.Size(double.PositiveInfinity, double.PositiveInfinity));
            return block.DesiredSize.Width;
        }
        ctx.Expect(Math.Abs(WidthOf("11:11") - WidthOf("88:88")) < 0.5, $"text.digits: 11:11 and 88:88 should be equally wide, not {WidthOf("11:11"):F1} and {WidthOf("88:88"):F1}");
        // By the property: in some fonts, such as the one of Windows Server, all digits are of equal width.
        ctx.Expect(Typography.GetNumeralAlignment(ctx.TextBlockWith("11:11 ")!) == FontNumeralAlignment.Normal, "text.digits: only where the text asks for it");

        // text.link: the press goes to the view's openURL, not straight to the browser.
        var linked = Block("Read ");
        var link = linked?.Inlines.OfType<Hyperlink>().FirstOrDefault();
        ctx.Expect(link is { NavigateUri: null }, "text.link: the link is a link the view opens");
        if (linked is null || link is null) return;
        ctx.Expect(Joined(linked) == "Read the guide first.", $"text.link: Markdown's marks aren't shown ('{Joined(linked)}')");
        var peer = FrameworkElementAutomationPeer.CreatePeerForElement(linked).GetChildren()?
            .FirstOrDefault(p => p.GetPattern(PatternInterface.Invoke) is IInvokeProvider);
        ctx.Expect(peer is not null, "text.link: assistive technology can reach the link");
        (peer?.GetPattern(PatternInterface.Invoke) as IInvokeProvider)?.Invoke();
        await Task.Delay(300);
        ctx.Expect(ctx.TextBlockWith("Opened https://example.com/guide") is not null, "text.link: a press should reach openURL");
        ctx.Expect(linked.Inlines.Contains(link), "text.link: the link stays the same one when the view updates");

        // link.open-url: so do a Link of its own and one in a menu.
        var site = ctx.Find<HyperlinkButton>(b => VisualTreeDump.TextOf(b) == "The site");
        ctx.Expect(site is { NavigateUri: null }, "link.open-url: the link is one the view opens");
        if (site is not null) (FrameworkElementAutomationPeer.CreatePeerForElement(site).GetPattern(PatternInterface.Invoke) as IInvokeProvider)?.Invoke();
        await Task.Delay(300);
        ctx.ExpectText("Opened https://example.com/site");
        if (await ctx.ExpandAsync("Links"))
        {
            var shop = ctx.AllIncludingPopups().OfType<MenuFlyoutItem>().FirstOrDefault(i => i.Text == "The shop");
            ctx.Expect(shop is not null, "link.open-url: the menu shows its link");
            if (shop is not null) ((IInvokeProvider)new MenuFlyoutItemAutomationPeer(shop)).Invoke();
            await Task.Delay(400);
            ctx.ExpectText("Opened https://example.com/shop");
        }

        // text.symbol: a symbol is drawn in the line, from an icon font, and isn't read out.
        static string Spoken(TextBlock block) => FrameworkElementAutomationPeer.CreatePeerForElement(block).GetName();
        TextBlock? Ending(string end) => ctx.Find<TextBlock>(t => Joined(t).EndsWith(end) || t.Text.EndsWith(end));
        static bool IsIcon(Run run) => run.FontFamily.Source.Contains("Icons") && run.Text != "\u2022";
        var marked = Ending(" deleted");
        ctx.Expect(marked is not null, "text.symbol: the text with two symbols should be shown");
        if (marked is null) return;
        var parts = Runs(marked);
        ctx.Expect(parts.Count == 4 && IsIcon(parts[0]) && !IsIcon(parts[1]) && IsIcon(parts[2]) && !IsIcon(parts[3]), "text.symbol: symbol, words, symbol, words");
        ctx.Expect((parts[0].Foreground as SolidColorBrush)?.Color != (parts[1].Foreground as SolidColorBrush)?.Color, "text.symbol: a symbol has its own color");
        ctx.Expect(parts[2].FontWeight.Weight == 400, "text.symbol: a bold symbol isn't smeared");
        ctx.Expect(parts[0].FontSize == marked.FontSize, $"text.symbol: a symbol goes with its text's size ({parts[0].FontSize:F1} beside {marked.FontSize:F1})");
        ctx.Expect(Spoken(marked) == "Marked, then  deleted", $"text.symbol: only the words are read out ('{Spoken(marked)}')");
        var large = Ending(" Large")!;
        ctx.Expect(Runs(large)[0].FontSize == large.FontSize && large.FontSize > marked.FontSize * 1.5, "text.symbol: it grows with the font");
        ctx.Expect(ctx.Find<Button>(b => Microsoft.UI.Xaml.Automation.AutomationProperties.GetName(b) == "Add item") is not null, "text.symbol: a button is named by its words");
        ctx.Expect(Spoken(Ending("One symbol")!) == "One symbol", "text.symbol: read out before the switch");

        // The same words, in one style and back.
        ctx.Expect(Runs(Block("Same words")!).Count == 2, "text.runs: two parts at first");
        await ctx.InvokeButtonAsync("Switch");
        await Task.Delay(200);
        var same = Block("Same words")!;
        ctx.Expect(same.Text == "Same words" && Runs(same).All(r => r.FontWeight.Weight == same.FontWeight.Weight), $"text.runs: the style goes when its part does ('{same.Text}')");
        var without = Ending("No symbol");
        ctx.Expect(without is not null && Spoken(without) == "No symbol", "text.symbol: its name goes when it does");
        await ctx.InvokeButtonAsync("Switch");
        await Task.Delay(200);
        same = Block("Same words")!;
        ctx.Expect(Runs(same).Count == 2 && Runs(same)[1].FontWeight.Weight == 700, "text.runs: and comes back with it");
    }

    /// <summary>
    /// TepResizeDemoView: a quick view follows a drag, a slow one waits for it to rest, and both end at
    /// the right size. A view that a drag brings has its size in the drag already.
    /// </summary>
    private static async Task CheckResizeAsync(HarnessContext ctx)
    {
        await Task.Delay(400);
        var root = (FrameworkElement)ctx.Window.Content;
        (int Width, int Count) Reader()
        {
            var words = ctx.Find<TextBlock>(t => t.Text.StartsWith("Reader "))!.Text.Split(' ');
            return (int.Parse(words[1]), int.Parse(words[3]));
        }
        TepAspectRatioBox Box() => ctx.Find<TepAspectRatioBox>(_ => true)!;
        // The width of the view in the box, as laid out and as shown.
        (double Laid, double Shown) Kept()
        {
            var view = (FrameworkElement)Box().Child!;
            return (view.ActualWidth, view.ActualWidth * Microsoft.UI.Xaml.Hosting.ElementCompositionPreview.GetElementVisual(view).Scale.X);
        }
        (double Box, double Laid, double Shown) dragged = default;
        string? column = null;
        async Task<int> DragAsync(bool pauses = false)
        {
            var before = Reader().Count;
            var size = ctx.Window.AppWindow.Size;
            // In points: in pixels, the last drags would find the window at its least width on a screen at 100 %.
            var stride = (int)Math.Round(6.5 * root.XamlRoot.RasterizationScale);
            // The hardest moment to go on: a new view is laid out and hidden, and its size not yet sent.
            var wentOn = new TaskCompletionSource(TaskCreationOptions.RunContinuationsAsynchronously);
            void GoOn(object? sender, object e)
            {
                var text = ctx.Find<TextBlock>(t => t.Text.StartsWith("Below ") || t.Text.StartsWith("Beside "));
                if (text is not { ActualWidth: > 0 } || IsSeen(text)) return;
                root.LayoutUpdated -= GoOn;
                root.DispatcherQueue.TryEnqueue(Microsoft.UI.Dispatching.DispatcherQueuePriority.High, () =>
                {
                    ctx.Window.AppWindow.Resize(new Windows.Graphics.SizeInt32(size.Width - 2 * stride, size.Height));
                    wentOn.SetResult();
                });
            }
            if (pauses) root.LayoutUpdated += GoOn;
            for (var step = 1; step <= 20; step++)
            {
                ctx.Window.AppWindow.Resize(new Windows.Graphics.SizeInt32(size.Width - stride * step, size.Height));
                // In a pause the app is sent the size.
                if (pauses && step == 1) await Task.WhenAny(wentOn.Task, Task.Delay(2000));
                else await Task.Delay(16);
            }
            root.LayoutUpdated -= GoOn;
            ctx.Expect(!pauses || wentOn.Task.IsCompleted, "resize.switch: a pause should bring a new view, hidden until its size is sent");
            var during = Reader().Count - before;
            dragged = (Box().ActualWidth, Kept().Laid, Kept().Shown);
            var columnText = ctx.Find<TextBlock>(t => t.Text.StartsWith("Below ") || t.Text.StartsWith("Beside "));
            column = IsSeen(columnText) ? columnText!.Text : $"nothing ({columnText?.Text} is hidden)";
            await Task.Delay(800);
            ctx.Expect(Math.Abs(Kept().Laid - Box().ActualWidth) <= 1 && Math.Abs(Kept().Shown - Box().ActualWidth) <= 1,
                $"resize.ratio: at rest the view should be laid out in its box, {Box().ActualWidth:F0} wide, not {Kept()}");
            var expected = (int)Math.Round(root.ActualWidth);
            ctx.Expect(ctx.Find<TextBlock>(t => t.Text.StartsWith("Window ")) is { } window && Math.Abs(int.Parse(window.Text.Split(' ')[1]) - expected) <= 1,
                $"resize: the app should have the window's last width, {expected}");
            ctx.Expect(Math.Abs(Reader().Width - expected) <= 1, $"resize: the reader should have its last width, {expected}, not {Reader().Width}");
            return during;
        }
        // A drag back and forth in which something always waits for its turn before the sizes.
        async Task<int> DragWithoutPauseAsync()
        {
            var before = Reader().Count;
            var size = ctx.Window.AppWindow.Size;
            var stride = (int)Math.Round(6.5 * root.XamlRoot.RasterizationScale);
            var goesOn = true;
            void Work()
            {
                if (!goesOn) return;
                root.DispatcherQueue.TryEnqueue(Microsoft.UI.Dispatching.DispatcherQueuePriority.Normal, Work);
                Thread.Sleep(1);
            }
            Work();
            for (var step = 1; step <= 80; step++)
            {
                ctx.Window.AppWindow.Resize(new Windows.Graphics.SizeInt32(size.Width - stride * (step % 20), size.Height));
                await Task.Delay(16);
                root.UpdateLayout(); // comes with each step of a person's drag; here it would wait with the sizes
            }
            var during = Reader().Count - before;
            goesOn = false;
            await Task.Delay(800);
            return during;
        }
        // resize.first: each layout pass is followed by a frame, so what is visible after one is seen.
        var layouts = new List<string>();
        bool IsSeen(TextBlock? text)
        {
            if (text is not { ActualWidth: > 0 }) return false;
            for (DependencyObject? at = text; at is UIElement element; at = VisualTreeHelper.GetParent(at))
            {
                if (!Microsoft.UI.Xaml.Hosting.ElementCompositionPreview.GetElementVisual(element).IsVisible) return false;
            }
            return true;
        }
        void Note(object? sender, object e)
        {
            var outer = ctx.Find<TextBlock>(t => t.Text is "Wide layout" or "Narrow layout");
            if (!IsSeen(outer)) return;
            var inner = ctx.Find<TextBlock>(t => t.Text.StartsWith("Inner "));
            var seen = $"{outer!.Text}, {(IsSeen(inner) ? inner!.Text : "no inner")}";
            if (layouts.LastOrDefault() != seen) layouts.Add(seen);
        }
        root.LayoutUpdated += Note;
        await ctx.InvokeButtonAsync("Open");
        await Task.Delay(500);
        Note(null, root);
        root.LayoutUpdated -= Note;
        ctx.Expect(layouts.SequenceEqual(new[] { "Narrow layout, Inner 100" }),
            $"resize.first: a reader should first be seen in the layout for its own size and with the readers in it, not {string.Join(", then ", layouts)}");

        // Making the window took the app long, so the first drag waits for a rest whatever is in it.
        await DragAsync();
        var quick = await DragAsync();
        ctx.Expect(quick >= 5, $"resize.quick: a quick view should follow the drag, not change {quick} times");
        var busy = await DragWithoutPauseAsync();
        ctx.Expect(busy >= 3, $"resize.busy: a quick view should also follow a drag that leaves the window no pause, not change {busy} times");
        await ctx.InvokeButtonAsync("Slow");
        await Task.Delay(300);
        await DragAsync(); // the host finds out how long the view takes
        var slow = await DragAsync();
        // resize.ratio: what the app hasn't drawn again is scaled to the space it has now.
        ctx.Expect(Math.Abs(dragged.Shown - dragged.Box) <= 1 && dragged.Laid >= dragged.Box + 50,
            $"resize.ratio: in a drag the view should be scaled to its box, not (box, laid out, shown) {dragged}");
        ctx.Expect(slow <= 2, $"resize.slow: a slow view should wait for the drag to rest, not hold it up {slow} times");

        // resize.switch: a pause in the drag brings another view, and the rest of the drag is held back.
        await ctx.InvokeButtonAsync("Split");
        await Task.Delay(300);
        slow = await DragAsync(pauses: true);
        ctx.Expect(column == "Below 150", $"resize.switch: in the drag the new view should be seen and know its own size, not show '{column}'");
        ctx.Expect(slow <= 2, $"resize.switch: the drag should still wait for a rest, not be held up {slow} times");

        // resize.new: the drag goes on right after the update that brings another view, before that is laid out.
        await ctx.InvokeButtonAsync("Split");
        await Task.Delay(300);
        var columns = new List<string>();
        void See(object? sender, object e)
        {
            var text = ctx.Find<TextBlock>(t => t.Text.StartsWith("Below "));
            if (IsSeen(text) && columns.LastOrDefault() != text!.Text) columns.Add(text.Text);
        }
        root.LayoutUpdated += See;
        var start = ctx.Window.AppWindow.Size;
        var brought = new TaskCompletionSource(TaskCreationOptions.RunContinuationsAsynchronously);
        var hidden = false;
        string? part = null;
        void Step()
        {
            if (brought.Task.IsCompleted || ctx.Find<TextBlock>(t => t.Text.StartsWith("Below ")) is null) return;
            hidden = ((TepWinUI.Host.TepWinUIWindow)ctx.Window).Renderer.HasUnsizedViews;
            part = ctx.Find<TextBlock>(t => t.Text.StartsWith("Part "))?.Text;
            brought.SetResult();
            ctx.Window.AppWindow.Resize(new Windows.Graphics.SizeInt32(start.Width - 20, start.Height));
        }
        ctx.Window.AppWindow.Resize(new Windows.Graphics.SizeInt32(start.Width - 10, start.Height));
        // From another thread, so that one is always waiting for its turn when an update ends.
        await Task.WhenAny(brought.Task, Task.Run(async () =>
        {
            for (var i = 0; i < 1000 && !brought.Task.IsCompleted; i++)
            {
                root.DispatcherQueue.TryEnqueue(Microsoft.UI.Dispatching.DispatcherQueuePriority.High, Step);
                await Task.Delay(2);
            }
        }));
        await Task.Delay(800);
        root.LayoutUpdated -= See;
        ctx.Expect(columns.SequenceEqual(new[] { "Below 150" }), $"resize.new: the new view should only be seen at its own size, not as {string.Join(", then ", columns)}");

        ctx.Expect(!hidden && part == "Part 50", $"resize.new: right after the update the views should all have their sizes and be shown, not {(hidden ? "hidden" : "shown")} with '{part}'");

        // resize.goes-on: a step that comes during a long update doesn't wait until the new views have all their sizes.
        var handle = WinRT.Interop.WindowNative.GetWindowHandle(ctx.Window);
        var (letIn, seenThen) = (false, "no step came during an update");
        // The real mouse stays with the person at the computer.
        var isWaiting = 0;
        var renderer = ((TepWinUI.Host.TepWinUIWindow)ctx.Window).Renderer;
        var mouse = renderer.IsStepWaiting;
        renderer.IsStepWaiting = () => Volatile.Read(ref isWaiting) == 1;
        for (var attempt = 0; attempt < 6 && !letIn; attempt++)
        {
            await ctx.InvokeButtonAsync("Split");
            await Task.Delay(400);
            var from = ctx.Window.AppWindow.Size;
            // The update begins once the drag has rested; the second step is from another thread, as a person's is.
            ctx.Window.AppWindow.Resize(new Windows.Graphics.SizeInt32(from.Width - 6, from.Height));
            var wait = 150 + 20 * attempt;
            await Task.Run(async () =>
            {
                await Task.Delay(wait);
                Volatile.Write(ref isWaiting, 1);
                SetWindowPos(handle, 0, 0, 0, from.Width - 12, from.Height, 0x0016);
                Volatile.Write(ref isWaiting, 0);
            });
            var below = ctx.Find<TextBlock>(t => t.Text.StartsWith("Below "));
            var then = ctx.Find<TextBlock>(t => t.Text.StartsWith("Part "))?.Text;
            if (below is not null) seenThen = $"{below.Text}, {then}, {(IsSeen(below) ? "shown" : "hidden")}";
            letIn = below is not null && then != "Part 50" && IsSeen(below);
            await Task.Delay(800);
            ctx.Expect(ctx.Find<TextBlock>(t => t.Text == "Part 50") is not null, "resize.goes-on: at rest the view should have its size");
        }
        renderer.IsStepWaiting = mouse;
        ctx.Expect(letIn, $"resize.goes-on: the step should come before the new views' sizes, and show them as they are ({seenThen})");

        // resize.rows: rows that come as the window gets higher have their size in the drag too, most of them.
        var full = ctx.Window.AppWindow.Size;
        ctx.Window.AppWindow.Resize(new Windows.Graphics.SizeInt32(full.Width, full.Height - 450));
        await Task.Delay(800);
        await ctx.InvokeButtonAsync("Rows");
        await Task.Delay(800);
        List<string> Rows() => ctx.All().OfType<TextBlock>().Where(t => t.Text.StartsWith("Row ")).Select(t => t.Text).ToList();
        var known = Rows().Count(r => r.EndsWith(" 120"));
        var drag = System.Diagnostics.Stopwatch.StartNew();
        for (var step = 1; step <= 30; step++)
        {
            ctx.Window.AppWindow.Resize(new Windows.Graphics.SizeInt32(full.Width, full.Height - 450 + 15 * step));
            await Task.Delay(16);
        }
        var took = drag.ElapsedMilliseconds;
        var rows = Rows();
        var sized = rows.Count(r => r.EndsWith(" 120"));
        var report = $"{known} rows, then {rows.Count} with {sized} sized, in {took} ms";
        ctx.Expect(rows.Count > known && sized >= known + (rows.Count - known) / 2, $"resize.rows: rows that come in a drag should know their sizes in it ({report})");
        await Task.Delay(1200);
        ctx.Expect(Rows().All(r => r.EndsWith(" 120")), $"resize.rows: at rest every row should know its size ({report})");
        HarnessApp.Log($"resize.rows: {report}");
    }

    private static async Task CheckChangesAsync(HarnessContext ctx)
    {
        // modifiers.reset: a view goes back to how it was when its modifiers stop setting a value.
        string Describe()
        {
            var text = ctx.TextBlockWith("Changing text")!;
            var framed = ctx.TextBlockWith("Framed text")!;
            var stack = (FrameworkElement)VisualTreeHelper.GetParent(ctx.TextBlockWith("In a stack")!);
            var box = VisualTreeHelper.GetParent(framed) is Border frame ? ctx.BoundsOf(frame) : ctx.BoundsOf(framed);
            return FormattableString.Invariant($"font {text.FontSize} {text.FontWeight.Weight}, color {(text.Foreground as Microsoft.UI.Xaml.Media.SolidColorBrush)?.Color}, lines {text.MaxLines}, ") +
                FormattableString.Invariant($"frame {box.Width:F0}, stack {stack.ActualWidth:F0}x{stack.ActualHeight:F0}");
        }
        var toggle = ctx.Find<ToggleSwitch>(_ => true)!;
        var search = ctx.Find<AutoSuggestBox>(_ => true)!;
        Microsoft.UI.Xaml.Input.KeyboardAccelerator? Shortcut(string label) =>
            ctx.Find<Button>(b => VisualTreeDump.TextOf(b) == label)?.KeyboardAccelerators.FirstOrDefault();

        var before = Describe();
        await ctx.CaptureAsync("before");
        await ctx.InvokeButtonAsync("Switch");
        await Task.Delay(300);
        var during = Describe();
        await ctx.CaptureAsync("during");
        ctx.Expect(during.Contains("frame 300") && during.Contains("stack 320x60") && during.Contains("lines 1"), $"modifiers.reset: the modifiers should apply ({during})");
        // controls.disabled: also where the control is inside a row or beside a list.
        ctx.Expect(!toggle.IsEnabled, "controls.disabled: a disabled Toggle's switch");
        ctx.Expect(!search.IsEnabled, "controls.disabled: a disabled search field");
        // shortcuts: punctuation, digits and keys with no character.
        var control = Windows.System.VirtualKeyModifiers.Control;
        ctx.Expect(Shortcut("Settings") is { Key: (Windows.System.VirtualKey)188 } comma && comma.Modifiers == control, "shortcuts: Command+comma is Ctrl+comma");
        ctx.Expect(Shortcut("Tab three") is { Key: Windows.System.VirtualKey.Number3 } three && three.Modifiers == control, "shortcuts: Command+3 is Ctrl+3");
        ctx.Expect(Shortcut("Default")?.Key == Windows.System.VirtualKey.Enter, "shortcuts: .defaultAction is Enter");
        ctx.Expect(Shortcut("Back out")?.Key == Windows.System.VirtualKey.Escape, "shortcuts: .cancelAction is Escape");

        await ctx.InvokeButtonAsync("Switch");
        await Task.Delay(300);
        ctx.Expect(Describe() == before, $"modifiers.reset: should look as before ({before}; now {Describe()})");
        ctx.Expect(toggle.IsEnabled && search.IsEnabled, "controls.disabled: enabled again");
        ctx.Expect(Shortcut("Settings") is null, "modifiers.reset: a removed shortcut");

        // controls.editor: wraps, and its lines reach the app as lines.
        var editor = ctx.Find<TextBox>(t => t.AcceptsReturn)!;
        ctx.Expect(editor.TextWrapping == TextWrapping.Wrap, "controls.editor: long lines should wrap");
        editor.Text = "One\rTwo\rThree";
        await Task.Delay(300);
        ctx.ExpectText("Lines: 3");
        ctx.Expect(editor.Text == "One\rTwo\rThree", "controls.editor: the update should not rewrite the text");
        await ctx.CaptureAsync("after");
    }

    private static async Task CheckLongTitleAsync(HarnessContext ctx)
    {
        // split.long-title: trimmed before the toolbar's items, which stay in the window.
        await ctx.CaptureAsync("initial");
        var title = ctx.Find<TextBlock>(t => t.ActualWidth > 0 && t.Text.StartsWith("A page title", StringComparison.Ordinal));
        if (title is not null && ctx.BoundsOfText("First") is { } first && ctx.BoundsOfText("Second") is { } second)
        {
            var window = ctx.Root.XamlRoot.Size.Width;
            ctx.Expect(title.IsTextTrimmed, "split.long-title: the title should be trimmed");
            ctx.Expect(ctx.BoundsOf(title).Right <= first.Left, $"split.long-title: the title should end before the toolbar ({ctx.BoundsOf(title).Right:F0} vs {first.Left:F0})");
            // layout.frame.fill: text that fills the page sits in the middle of what the toolbar leaves.
            if (ctx.BoundsOfText("Detail") is { } middle)
            {
                var left = ctx.BoundsOf(title).Left - 16;
                ctx.Expect(Math.Abs((middle.Left + middle.Right) / 2 - (left + window) / 2) < 6 && middle.Top > ctx.Root.XamlRoot.Size.Height / 3,
                    $"layout.frame.fill: 'Detail' should be centered ({middle.Left:F0},{middle.Top:F0} in {left:F0}-{window:F0})");
            }
            ctx.Expect(second.Right <= window, $"split.long-title: the toolbar should stay in the window ({second.Right:F0} of {window:F0})");
        }
        else ctx.Expect(false, "split.long-title: the title and both buttons should show");

        // toolbar.page: the page's item is in the same row, before those of every page, and goes with it.
        for (var round = 0; round < 2; round++)
        {
            if (ctx.BoundsOfText("Own") is { } own && ctx.BoundsOfText("First") is { } shared)
                ctx.Expect(Math.Abs(own.Top - shared.Top) < 1 && own.Right < shared.Left, $"toolbar.page: 'Own' should be in the row, before 'First' ({own} vs {shared})");
            else ctx.Expect(false, "toolbar.page: the page's item should show");
            await ctx.InvokeButtonAsync("First");
            await Task.Delay(300);
            ctx.Expect(ctx.HasText("Other page") && !ctx.HasText("Own") && ctx.HasText("First"), "toolbar.page: the page's item should go with its page");
            await ctx.InvokeButtonAsync("First");
            await Task.Delay(300);
        }
    }

    /// <summary>TepPaintDemoView: each drawing is looked at in a few places.</summary>
    private static async Task CheckPaintAsync(HarnessContext ctx)
    {
        await Task.Delay(400);
        async Task Check(string drawing, params (int X, int Y, string Color)[] places)
        {
            var view = ctx.Find<FrameworkElement>(e => Microsoft.UI.Xaml.Automation.AutomationProperties.GetAutomationId(e) == drawing);
            if (view is null) { ctx.Expect(false, $"drawing.canvas-paint: no {drawing}"); return; }
            var bitmap = new Microsoft.UI.Xaml.Media.Imaging.RenderTargetBitmap();
            await bitmap.RenderAsync(view);
            var pixels = System.Runtime.InteropServices.WindowsRuntime.WindowsRuntimeBufferExtensions.ToArray(await bitmap.GetPixelsAsync());
            foreach (var (x, y, expected) in places)
            {
                var i = ((int)(y * bitmap.PixelHeight / view.ActualHeight) * bitmap.PixelWidth + (int)(x * bitmap.PixelWidth / view.ActualWidth)) * 4;
                var (b, g, r, a) = i + 3 < pixels.Length ? (pixels[i], pixels[i + 1], pixels[i + 2], pixels[i + 3]) : ((byte)0, (byte)0, (byte)0, (byte)0);
                var color = a < 128 ? "none" : r > 170 && g > 150 && b < 120 ? "yellow" : r > 170 && b < 120 ? "red" : b > 170 && r < 120 ? "blue" : g > 120 && r < 120 ? "green" : "mixed";
                ctx.Expect(color == expected, $"drawing.canvas-paint: {drawing} at {x},{y} should be {expected}, not {color} ({r},{g},{b},{a})");
            }
        }
        await Check("linear outline", (10, 50, "red"), (90, 50, "blue"), (50, 10, "mixed"), (50, 50, "none"));
        // Close to where the colors meet, so a picture in the wrong place shows.
        await Check("angular outline", (90, 54, "red"), (90, 46, "yellow"), (46, 90, "blue"), (54, 90, "red"), (10, 46, "green"), (10, 54, "blue"), (50, 30, "none"));
        await Check("angular fill", (75, 54, "red"), (75, 46, "yellow"), (46, 75, "blue"), (25, 46, "green"), (3, 3, "none"));
        await Check("ellipse", (80, 30, "red"), (80, 2, "blue"), (4, 30, "blue"), (118, 30, "mixed"), (80, 16, "mixed"));
        await Check("hole", (10, 10, "red"), (40, 30, "none"), (70, 50, "red"));
        await ctx.CaptureAsync("paint");
    }

    /// <summary>TepWindowTabsDemoView: a TabView in the title bar, whose tabs the app has.</summary>
    private static async Task CheckWindowTabsAsync(HarnessContext ctx)
    {
        DependencyObject top = ctx.Root;
        while (VisualTreeHelper.GetParent(top) is { } parent) top = parent;
        TabView? Strip() => VisualTreeDump.Walk(top).OfType<TabView>().FirstOrDefault();
        if (Strip() is not { } strip) { ctx.Expect(false, "scenes.window-tabs: the window has no TabView"); return; }
        string Titles() => string.Join(" ", strip.TabItems.OfType<TabViewItem>().Select(i => i.Header));
        string? Chosen() => (strip.SelectedItem as TabViewItem)?.Header as string;
        void Is(string what, string? actual, string expected) => ctx.Expect(actual == expected, $"scenes.window-tabs: {what} should be {expected}, not {actual}");
        void Shows(string text) => ctx.Expect(ctx.TextBlockWith(text) is not null, $"scenes.window-tabs: the content should say {text}");
        TabViewItem Tab(string title) => strip.TabItems.OfType<TabViewItem>().First(i => (string)i.Header == title);

        var window = strip.XamlRoot.Size;
        var place = strip.TransformToVisual(null).TransformBounds(new Windows.Foundation.Rect(0, 0, strip.ActualWidth, strip.ActualHeight));
        ctx.Expect(place.Top == 0 && place.Height == 40 && Math.Abs(place.Width + place.Left - window.Width) < 2, $"scenes.window-tabs: the strip should fill the title bar, not {place}");
        Is("the tabs", Titles(), "Alpha Beta Gamma Locked");
        Is("the chosen tab", Chosen(), "Alpha");
        ctx.Expect(!Tab("Alpha").IsClosable && Tab("Beta").IsClosable, "scenes.window-tabs: only Alpha can't be closed");
        await ctx.CaptureAsync("windowtabs");

        strip.SelectedItem = Tab("Beta");
        await Task.Delay(300);
        Shows("Shows Beta");

        // The app may refuse, and then the strip must not name something that isn't shown.
        strip.SelectedItem = Tab("Locked");
        await Task.Delay(2600);
        Is("the tab after a refusal", Chosen(), "Beta");

        // As a drag does it: out of the strip and in again.
        var beta = Tab("Beta");
        strip.TabItems.Remove(beta);
        strip.TabItems.Insert(0, beta);
        strip.SelectedItem = beta;
        await Task.Delay(400);
        Shows("Order Beta Alpha Gamma");
        Is("the order", Titles(), "Beta Alpha Gamma Locked");
        Is("the dragged tab", Chosen(), "Beta");
        ctx.Expect(ReferenceEquals(beta, Tab("Beta")), "scenes.window-tabs: a tab that stays should keep its element");

        async Task PressAsync(FrameworkElement within, string name)
        {
            if (VisualTreeDump.Walk(within).OfType<Button>().FirstOrDefault(b => b.Name == name) is { } button) await ctx.InvokeAsync(button, name);
            else ctx.Expect(false, $"scenes.window-tabs: no {name}");
            await Task.Delay(300);
        }
        await PressAsync(beta, "CloseButton");
        Is("the tabs after closing one", Titles(), "Alpha Gamma Locked");
        Is("the tab after closing the chosen one", Chosen(), "Gamma");
        await PressAsync(strip, "AddButton");
        Is("the tabs after adding one", Titles(), "Alpha Gamma Note 3 Locked");
        Shows("Shows Note 3");

        async Task ToggleTabsAsync()
        {
            await ctx.InvokeAsync(VisualTreeDump.Walk(top).OfType<Button>().First(b => VisualTreeDump.TextOf(b) == "Tabs"), "Tabs");
            await Task.Delay(300);
        }
        await ToggleTabsAsync();
        ctx.Expect(Strip() is null, "scenes.window-tabs: without them the title bar should have no strip");
        await ToggleTabsAsync();
        ctx.Expect(Strip() is not null, "scenes.window-tabs: they should come back");

        // An app may answer a wish by closing the window, and then nothing may touch the strip again.
        var store = new TepWinUIStore();
        var other = new TepWinUIWindow("Second", store, new SentMessages());
        store.ApplyMutationBatchJson("""
            { "abiVersion": 1, "mutations": [
                { "op": "create", "handle": 1, "widget": { "kind": "group", "windowTabs": { "canAdd": false, "canMove": false, "selected": "a",
                    "tabs": [ { "key": "a", "title": "One", "isClosable": true }, { "key": "b", "title": "Two", "isClosable": true } ] } } },
                { "op": "setRoot", "handle": 1 }] }
            """);
        other.Activate();
        await Task.Delay(500);
        DependencyObject second = other.Content;
        while (VisualTreeHelper.GetParent(second) is { } above) second = above;
        if (VisualTreeDump.Walk(second).OfType<TabView>().FirstOrDefault() is not { } left)
        {
            ctx.Expect(false, "scenes.window-tabs: a second window should have its own tabs");
            other.Close();
            return;
        }
        // A title that is too long ends in an ellipsis, also after the app has changed it.
        async Task ExpectTitleAsync(string title, bool isTrimmed)
        {
            store.ApplyMutationBatchJson($$"""
                { "abiVersion": 1, "mutations": [
                    { "op": "update", "handle": 1, "widget": { "kind": "group", "windowTabs": { "canAdd": false, "canMove": false, "selected": "a",
                        "tabs": [ { "key": "a", "title": "{{title}}", "isClosable": true }, { "key": "b", "title": "Two", "isClosable": true } ] } } }] }
                """);
            await Task.Delay(400);
            var tab = (TabViewItem)left.TabItems[0];
            var label = VisualTreeDump.Walk(tab).OfType<TextBlock>().FirstOrDefault(t => t.Text == title);
            ctx.Expect(label is { TextTrimming: TextTrimming.CharacterEllipsis } && label.IsTextTrimmed == isTrimmed,
                $"scenes.window-tabs: '{title}' should {(isTrimmed ? "end in an ellipsis" : "be whole")} (trimming {label?.TextTrimming}, trimmed {label?.IsTextTrimmed})");
            ctx.Expect(tab.Header as string == title, $"scenes.window-tabs: the tab's header should be '{title}', not '{tab.Header}'");
        }
        await ExpectTitleAsync("One", false);
        await ExpectTitleAsync("A title with many more words than a tab in the title bar has room for", true);
        await ExpectTitleAsync("Another title with many more words than a tab in the title bar has room for", true);
        await ExpectTitleAsync("One again", false);
        left.SelectedIndex = 1;
        await Task.Delay(300);
        other.Close();
        await Task.Delay(2500);
        ctx.Expect(left.SelectedIndex == 1, "scenes.window-tabs: a closed window's strip should be left alone");
        await CheckRoomBesideTabsAsync(ctx);
    }

    /// <summary>The strip's arrow and + stay clear of the window's own buttons, however many tabs there are and whatever width it has.</summary>
    private static async Task CheckRoomBesideTabsAsync(HarnessContext ctx)
    {
        var store = new TepWinUIStore();
        var window = new TepWinUIWindow("Many", store, new SentMessages());
        void Resize(int width)
        {
            var scale = ctx.Root.XamlRoot.RasterizationScale;
            window.AppWindow.Resize(new Windows.Graphics.SizeInt32((int)(width * scale), (int)(500 * scale)));
        }
        void Show(string op, int count, string after = "")
        {
            var tabs = string.Join(",", Enumerable.Range(1, count).Select(i => $$"""{ "key": "t{{i}}", "title": "Document {{i}}", "isClosable": true }"""));
            store.ApplyMutationBatchJson($$"""
                { "abiVersion": 1, "mutations": [
                    { "op": "{{op}}", "handle": 1, "widget": { "kind": "group", "windowTabs": { "canAdd": true, "canMove": false, "selected": "t1", "tabs": [ {{tabs}} ] } } }{{after}}] }
                """);
        }
        Resize(960);
        Show("create", 15, """, { "op": "setRoot", "handle": 1 }"""); // more than fit from the start
        window.Activate();
        await Task.Delay(900);
        DependencyObject top = window.Content;
        while (VisualTreeHelper.GetParent(top) is { } above) top = above;
        var strip = VisualTreeDump.Walk(top).OfType<TabView>().First();
        void ExpectRoom(string when)
        {
            Windows.Foundation.Rect Place(FrameworkElement e) => e.TransformToVisual(null).TransformBounds(new Windows.Foundation.Rect(0, 0, e.ActualWidth, e.ActualHeight));
            var add = Place(VisualTreeDump.Walk(strip).OfType<FrameworkElement>().First(e => e.Name == "AddButton"));
            var last = Place((TabViewItem)strip.TabItems[^1]);
            var width = strip.XamlRoot.Size.Width;
            var buttons = window.AppWindow.TitleBar.RightInset / strip.XamlRoot.RasterizationScale; // in pixels of the screen
            var state = $"{when}, {width:F0} px wide: + is at {add.Left:F0} to {add.Right:F0}, the last tab ends at {last.Right:F0}, the window's buttons take {buttons:F0}";
            ctx.Expect(buttons > 100 && add.Right <= width - buttons, $"scenes.window-tabs: the strip should end before the window's buttons: {state}");
            if (last.Right <= add.Left) ctx.Expect(add.Left - last.Right < 12, $"scenes.window-tabs: + should follow the last tab: {state}");
        }
        ExpectRoom("15 tabs from the start");
        foreach (var (count, width) in new[] { (15, 1200), (15, 500), (15, 960), (7, 960), (6, 960), (8, 700), (8, 1200), (3, 1200) })
        {
            Resize(width);
            Show("update", count);
            await Task.Delay(600);
            ExpectRoom($"{count} tabs");
        }
        window.Close();
    }

    /// <summary>search.suggestions: over what is found while the field is used, and only if there are any.</summary>
    private static async Task CheckSearchSuggestionsAsync(HarnessContext ctx)
    {
        if (ctx.Find<AutoSuggestBox>(_ => true) is not { } box || VisualTreeDump.Walk(box).OfType<TextBox>().FirstOrDefault() is not { } field ||
            ctx.Find<Button>(b => VisualTreeDump.TextOf(b) == "Elsewhere") is not { } elsewhere)
        {
            ctx.Expect(false, "search.suggestions: no search field, or no button beside it");
            return;
        }
        async Task ExpectAsync(string after, params string[] names)
        {
            await Task.Delay(800); // they stay for a moment, for a click on one
            var shown = new[] { "Apple", "Apricot", "Grape" }.Where(n => ctx.HasText("Try " + n)).ToArray();
            ctx.Expect(shown.SequenceEqual(names), $"search.suggestions: {after}, [{string.Join(", ", shown)}] are shown, not [{string.Join(", ", names)}]");
        }
        elsewhere.Focus(FocusState.Programmatic);
        await ExpectAsync("before the field is used");
        field.Focus(FocusState.Programmatic);
        await ExpectAsync("with the focus in the field", "Apple", "Apricot", "Grape");
        await ctx.CaptureAsync("suggesting");
        elsewhere.Focus(FocusState.Programmatic);
        await ExpectAsync("with the focus elsewhere");

        field.Focus(FocusState.Programmatic);
        await ctx.SetTextAsync(field, "ap", "search field");
        await ExpectAsync("with 'ap' in the field", "Apple", "Apricot");
        if (VisualTreeDump.Walk(box).OfType<Button>().FirstOrDefault(b => b.Name == "QueryButton") is { } glass) await ctx.InvokeAsync(glass, "magnifying glass");
        await ExpectAsync("once searched");
        ctx.ExpectText("Searched for ap, field ap");

        // Nothing starts with 'x': what was found stays in view, without an empty panel over it.
        await ctx.SetTextAsync(field, "x", "search field");
        await ExpectAsync("with 'x' in the field");
        ctx.Expect(!VisualTreeDump.Walk(ctx.Root).OfType<Border>().Any(b => b.Background is SolidColorBrush && b.ActualHeight > 100 && b.ActualWidth > 200 && string.IsNullOrEmpty(VisualTreeDump.TextOf(b))),
            "search.suggestions: an empty panel is over what was found");

        // A click on one takes the focus with it, searches for it and puts them away.
        async Task ChooseAsync(string typed, string name)
        {
            await ctx.SetTextAsync(field, typed, "search field");
            await ExpectAsync($"with '{typed}' in the field", name);
            if (ctx.Find<Button>(b => VisualTreeDump.TextOf(b)?.Contains("Try " + name) == true) is { } suggestion)
            {
                suggestion.Focus(FocusState.Programmatic);
                await ctx.InvokeAsync(suggestion, "Try " + name);
            }
            await ExpectAsync("once one is chosen");
            ctx.ExpectText($"Searched for {name}, field {name}");
            ctx.Expect(field.SelectionStart == name.Length, $"search.suggestions: typing would go on at {field.SelectionStart}, not after the chosen text");
        }
        await ChooseAsync("gr", "Grape");

        // search.focus: the app gives the field the focus and takes it back; typing doesn't move it.
        elsewhere.Focus(FocusState.Programmatic);
        await Task.Delay(300);
        ctx.ExpectText("not searching");
        await ctx.InvokeButtonAsync("Search now");
        await Task.Delay(300);
        ctx.Expect(field.FocusState != FocusState.Unfocused, "search.focus: the field should have the focus that the app gave it");
        ctx.ExpectText("searching");
        foreach (var typed in new[] { "a", "ap", "apr" })
        {
            field.Text = typed;
            field.SelectionStart = typed.Length;
            await Task.Delay(300);
            ctx.Expect(field.FocusState != FocusState.Unfocused && field.SelectionStart == typed.Length && field.Text == typed,
                $"search.focus: after '{typed}' the field has '{field.Text}', the cursor at {field.SelectionStart}, focus {field.FocusState}");
        }
        await ctx.InvokeButtonAsync("Leave the field");
        await Task.Delay(300);
        ctx.Expect(field.FocusState == FocusState.Unfocused, "search.focus: the app took the focus from the field");
        ctx.ExpectText("not searching");
        // The person's own focus stays, whatever the app shows meanwhile.
        field.Focus(FocusState.Programmatic);
        await Task.Delay(500);
        ctx.Expect(field.FocusState != FocusState.Unfocused, "search.focus: the field should keep the focus that it was given");
        ctx.ExpectText("searching");

        // The same for a field whose focus the app doesn't ask about.
        await ctx.InvokeButtonAsync("Another field");
        await Task.Delay(300);
        if (ctx.Find<AutoSuggestBox>(b => b != box) is not { } other || VisualTreeDump.Walk(other).OfType<TextBox>().FirstOrDefault() is not { } inner)
        {
            ctx.Expect(false, "search.focus: no other field");
            return;
        }
        field = inner;
        field.Focus(FocusState.Programmatic);
        await ChooseAsync("apr", "Apricot");
    }

    private static string[] Suggested(HarnessContext ctx) =>
        VisualTreeHelper.GetOpenPopupsForXamlRoot(ctx.Root.XamlRoot).Where(p => p.Child is not null).SelectMany(p => VisualTreeDump.Walk(p.Child))
            .OfType<TextBlock>().Select(t => t.Text).Where(t => t.StartsWith("Try ", StringComparison.Ordinal) || t.StartsWith("Last ", StringComparison.Ordinal)).ToArray();

    /// <summary>textfield.suggestions: over the page, beside the field and as wide, while it is used.</summary>
    private static async Task CheckTextSuggestionsAsync(HarnessContext ctx)
    {
        if (ctx.Find<TextBox>(b => b.PlaceholderText == "Fruit") is not { } field || ctx.Find<TextBox>(b => b.PlaceholderText == "Last") is not { } last ||
            ctx.Find<Button>(b => VisualTreeDump.TextOf(b) == "Elsewhere") is not { } elsewhere)
        {
            ctx.Expect(false, "textfield.suggestions: a field or the button is missing");
            return;
        }
        async Task ExpectAsync(string after, params string[] names)
        {
            await Task.Delay(800); // they stay for a moment, for a click on one
            var shown = Suggested(ctx);
            ctx.Expect(shown.SequenceEqual(names), $"textfield.suggestions: {after}, [{string.Join(", ", shown)}] are shown, not [{string.Join(", ", names)}]");
        }
        FrameworkElement? Surface() => VisualTreeHelper.GetOpenPopupsForXamlRoot(ctx.Root.XamlRoot).Select(p => p.Child).OfType<FlyoutPresenter>().FirstOrDefault();
        Windows.Foundation.Rect InWindow(FrameworkElement e) => e.TransformToVisual(null).TransformBounds(new Windows.Foundation.Rect(0, 0, e.ActualWidth, e.ActualHeight));
        void ExpectPlace(TextBox of, bool isBelow)
        {
            if (Surface() is not { } surface) return; // told above
            var (at, over) = (InWindow(of), InWindow(surface));
            ctx.Expect(Math.Abs(over.Left - at.Left) < 1 && Math.Abs(over.Width - at.Width) < 1, $"textfield.suggestions: at {over}, not as wide as the field at {at}");
            var gap = isBelow ? over.Top - at.Bottom : at.Top - over.Bottom;
            ctx.Expect(gap is >= 0 and < 12, $"textfield.suggestions: at {over}, not right {(isBelow ? "below" : "above")} the field at {at}");
        }

        elsewhere.Focus(FocusState.Programmatic);
        await ExpectAsync("before a field is used");
        var before = ctx.BoundsOf(elsewhere);
        field.Focus(FocusState.Programmatic);
        await ExpectAsync("with the focus in the field", "Try Apple", "Try Apricot", "Try Grape");
        ExpectPlace(field, true);
        ctx.Expect(ctx.BoundsOf(elsewhere) == before, $"textfield.suggestions: what is below the field moved from {before} to {ctx.BoundsOf(elsewhere)}");
        ctx.Expect(field.FocusState != FocusState.Unfocused, "textfield.suggestions: they took the focus from the field");
        await ctx.CaptureAsync("suggesting");

        // While someone types, they follow the text, and the field keeps the focus and the cursor.
        foreach (var (typed, names) in new[] { ("a", new[] { "Try Apple", "Try Apricot" }), ("ap", new[] { "Try Apple", "Try Apricot" }), ("apr", new[] { "Try Apricot" }) })
        {
            field.Text = typed;
            field.SelectionStart = typed.Length;
            await ExpectAsync($"with '{typed}' in the field", names);
            ctx.Expect(field.FocusState != FocusState.Unfocused && field.SelectionStart == typed.Length, $"textfield.suggestions: after '{typed}' the cursor is at {field.SelectionStart}, focus {field.FocusState}");
        }
        ExpectPlace(field, true);

        // One is chosen: it fills the field, which keeps the focus, and they go.
        var choice = VisualTreeDump.Walk(Surface() ?? ctx.Root).OfType<Button>().FirstOrDefault(b => VisualTreeDump.TextOf(b)?.Contains("Try Apricot") == true);
        ctx.Expect(choice is { AllowFocusOnInteraction: false }, "textfield.suggestions: a click on one would take the focus from the field");
        if (choice is not null) await ctx.InvokeAsync(choice, "Try Apricot");
        await ExpectAsync("once one is chosen");
        ctx.ExpectText("Fruit: Apricot, used");
        ctx.Expect(field.FocusState != FocusState.Unfocused, "textfield.suggestions: the field lost the focus to the one that was chosen");
        ctx.Expect(field.SelectionStart == "Apricot".Length, $"textfield.suggestions: typing would go on at {field.SelectionStart}, not after the chosen text");

        // From the keyboard, with the focus in the suggestions: the field gets it back.
        await ctx.SetTextAsync(field, "g", "Fruit");
        await ExpectAsync("with 'g' in the field", "Try Grape");
        await ctx.SetTextAsync(field, "x", "Fruit");
        await ExpectAsync("with 'x' in the field");
        ctx.Expect(Surface() is null, "textfield.suggestions: an empty panel is shown");
        elsewhere.Focus(FocusState.Programmatic);
        await Task.Delay(800);
        ctx.ExpectText("Fruit: x, unused");

        // At the bottom of the window they are above the field.
        last.Focus(FocusState.Programmatic);
        await ExpectAsync("with the focus in the last field", "Last Apple", "Last Apricot", "Last Grape");
        ExpectPlace(last, false);
        await ctx.CaptureAsync("above");
        elsewhere.Focus(FocusState.Programmatic);
        await ExpectAsync("with the focus elsewhere");
    }

    /// <summary>textfield.suggestions with the keyboard: real keys, so the window must be in front.</summary>
    private static async Task CheckSuggestionKeysAsync(HarnessContext ctx)
    {
        if (ctx.Find<TextBox>(b => b.PlaceholderText == "Fruit") is not { } field)
        {
            ctx.Expect(false, "textfield.suggestions: no field");
            return;
        }
        string? Focused() => Microsoft.UI.Xaml.Input.FocusManager.GetFocusedElement(ctx.Root.XamlRoot) is DependencyObject at ? at is TextBox box ? box.PlaceholderText : VisualTreeDump.TextOf(at) : null;
        async Task PressAsync(Windows.System.VirtualKey key, string focused)
        {
            await ctx.PressKeyAsync(key);
            await Task.Delay(700); // longer than they stay without the focus
            ctx.Expect(Focused()?.Contains(focused) == true, $"textfield.suggestions: after {key} the focus is in '{Focused()}', not '{focused}'");
        }
        field.Focus(FocusState.Programmatic);
        await Task.Delay(500);
        await PressAsync(Windows.System.VirtualKey.Down, "Try Apple");
        await PressAsync(Windows.System.VirtualKey.Down, "Try Apricot");
        ctx.Expect(Suggested(ctx).Length == 3, "textfield.suggestions: they went while the focus was in them");
        await PressAsync(Windows.System.VirtualKey.Up, "Try Apple");
        await PressAsync(Windows.System.VirtualKey.Up, "Fruit");
        await PressAsync(Windows.System.VirtualKey.Down, "Try Apple");
        await PressAsync(Windows.System.VirtualKey.Enter, "Fruit");
        ctx.ExpectText("Fruit: Apple, used");
        ctx.Expect(Suggested(ctx).Length == 0, "textfield.suggestions: they are still shown once one was chosen");
        await PressAsync(Windows.System.VirtualKey.Back, "Fruit");
        ctx.Expect(Suggested(ctx).SequenceEqual(new[] { "Try Apple" }), $"textfield.suggestions: for 'Appl' [{string.Join(", ", Suggested(ctx))}] are shown");
        await PressAsync(Windows.System.VirtualKey.Escape, "Fruit");
        ctx.Expect(Suggested(ctx).Length == 0, "textfield.suggestions: Escape puts them away");
    }

    private static async Task CheckTextEditingAsync(HarnessContext ctx)
    {
        var editors = ctx.TepElements().OfType<TepRichEditor>().ToList();
        var field = ctx.Find<TextBox>(b => b.PlaceholderText == "Plain");
        if (editors.Count != 2 || field is null)
        {
            ctx.Expect(false, $"textediting: {editors.Count} editors with styles, field {field is not null}");
            return;
        }
        var editor = editors[0];
        string Shown(string start) => ctx.Find<TextBlock>(t => t.Text.StartsWith(start, StringComparison.Ordinal))?.Text ?? "";
        Microsoft.UI.Text.ITextCharacterFormat Look(TepRichEditor of, int start, int end) => of.Document.GetRange(start, end).CharacterFormat;
        Button? Named(string title) => ctx.Find<Button>(b => Microsoft.UI.Xaml.Automation.Peers.FrameworkElementAutomationPeer.CreatePeerForElement(b)?.GetName() == title);
        async Task PressAsync(string title)
        {
            await ctx.InvokeAsync(Named(title)!, title);
            await Task.Delay(200);
        }

        // controls.button-symbol: a symbol beside the title, or alone and with the title as its name.
        FontIcon? SymbolOf(string title) => Named(title) is { } button ? VisualTreeDump.Walk(button).OfType<FontIcon>().FirstOrDefault(i => i.ActualWidth > 0) : null;
        ctx.Expect(SymbolOf("Select two") is not null && ctx.TextBlockWith("Select two") is { ActualWidth: > 0 }, "controls.button-symbol: 'Select two' shows its symbol and title");
        foreach (var title in new[] { "Previous", "Next", "Done" })
            ctx.Expect(SymbolOf(title) is not null && ctx.TextBlockWith(title) is null, $"controls.button-symbol: '{title}' shows its symbol alone");

        // textediting.styles: "a bold and red end", and the usual look between.
        ctx.Expect(editor.PlainText == "a bold and red end", $"textediting.styles: the text is '{editor.PlainText}'");
        ctx.Expect(Look(editor, 2, 6).Weight == 700 && Look(editor, 0, 2).Weight == 400, $"textediting.styles: 'bold' weighs {Look(editor, 2, 6).Weight}, 'a ' {Look(editor, 0, 2).Weight}");
        ctx.Expect(Look(editor, 11, 14).ForegroundColor == Microsoft.UI.Colors.Red, $"textediting.styles: 'red' is {Look(editor, 11, 14).ForegroundColor}");
        var usual = Look(editor, 0, 1).ForegroundColor;
        var isDark = editor.ActualTheme == ElementTheme.Dark;
        ctx.Expect(isDark ? usual.R > 200 : usual.R < 60, $"textediting.styles: the usual text is {usual} in the {editor.ActualTheme} theme");
        ctx.Expect(Math.Abs(Look(editor, 0, 1).Size * 4 / 3 - editor.FontSize) < 0.5, $"textediting.styles: the text is {Look(editor, 0, 1).Size} points, the editor {editor.FontSize}");
        editor.Focus(FocusState.Programmatic);
        await Task.Delay(300);
        ctx.Expect(Look(editor, 11, 14).ForegroundColor == Microsoft.UI.Colors.Red, $"textediting.styles: with the focus, 'red' is {Look(editor, 11, 14).ForegroundColor}");
        ctx.Root.RequestedTheme = isDark ? ElementTheme.Light : ElementTheme.Dark;
        await Task.Delay(500);
        var other = Look(editor, 0, 1).ForegroundColor;
        ctx.Expect(isDark ? other.R < 60 : other.R > 200, $"textediting.styles: in the other theme the usual text is {other}");
        ctx.Expect(Look(editor, 11, 14).ForegroundColor == Microsoft.UI.Colors.Red && Look(editor, 2, 6).Weight == 700, "textediting.styles: in the other theme the parts look as before");
        ctx.Root.RequestedTheme = ElementTheme.Default;
        await Task.Delay(500);
        ctx.Expect(!editor.Document.CanUndo(), "textediting.undo: there is nothing to undo at first");

        // textediting.selection: the app knows what is selected, and styles just that. It stays selected.
        editor.Document.Selection.SetRange(7, 10);
        await Task.Delay(200);
        await PressAsync("Bold");
        ctx.Expect(Shown("Styled:") == "Styled: a |bold*| |and*| |red| end", $"textediting.selection: Bold on 'and' gave '{Shown("Styled:")}'");
        ctx.Expect(Look(editor, 7, 10).Weight == 700, "textediting.selection: 'and' is bold on the screen");
        ctx.Expect(editor.Selected == (7, 10), $"textediting.selection: {editor.Selected} is selected, not (7, 10)");

        // textediting.typing: new text looks as what it is typed after, and its undoing passes over the looks.
        editor.Document.Selection.SetRange(6, 6);
        editor.Document.Selection.TypeText("er");
        await Task.Delay(300);
        ctx.Expect(Shown("Styled:") == "Styled: a |bolder*| |and*| |red| end", $"textediting.typing: typing gave '{Shown("Styled:")}'");
        ctx.Expect(Look(editor, 2, 8).Weight == 700, $"textediting.typing: 'bolder' weighs {Look(editor, 2, 8).Weight}");
        ctx.Expect(editor.Selected == (8, 8), $"textediting.typing: the cursor is at {editor.Selected}, not 8");
        editor.UndoTyping();
        await Task.Delay(300);
        ctx.Expect(Shown("Styled:") == "Styled: a |bold*| |and*| |red| end", $"textediting.undo: undoing gave '{Shown("Styled:")}'");
        editor.RedoTyping();
        await Task.Delay(300);
        ctx.Expect(Shown("Styled:") == "Styled: a |bolder*| |and*| |red| end", $"textediting.undo: redoing gave '{Shown("Styled:")}'");

        // textediting.field: a field's selection, both ways.
        await PressAsync("Select two");
        ctx.Expect(field.SelectedText == "two", $"textediting.field: '{field.SelectedText}' is selected, not 'two'");
        field.Select(0, 3);
        await Task.Delay(200);
        ctx.Expect(Shown("Selected:") == "Selected: [one]", $"textediting.field: the app knows of '{Shown("Selected:")}'");
        await PressAsync("Select two");
        ctx.Expect(field.SelectedText == "two", $"textediting.field: asked again, '{field.SelectedText}' is selected");

        // textediting.find: matches are marked in the text and the current one differently.
        var found = editors[1];
        if (ctx.Find<TextBox>(b => b.PlaceholderText == "Find") is not { } query)
        {
            ctx.Expect(false, "textediting.find: no field for what to find");
            return;
        }
        query.Text = "cat";
        await Task.Delay(400);
        var marks = new[] { (2, 5), (16, 19), (9, 12) }.Select(r => Look(found, r.Item1, r.Item2).BackgroundColor).ToList();
        ctx.Expect(marks.Distinct().Count() == 3, $"textediting.find: 'cat', 'Cat' and 'dog' have the backgrounds {string.Join(", ", marks)}");
        ctx.Expect(found.Selected == (2, 5), $"textediting.find: {found.Selected} is selected, not (2, 5)");
        query.Text = "";
        await Task.Delay(400);
        ctx.Expect(Look(found, 2, 5).BackgroundColor == marks[2], "textediting.find: with nothing to find, no text is marked");
    }

    /// <summary>commands.undo-keys: Ctrl+Z and Ctrl+Shift+Z undo and redo the typing in a focused text field, and are the menu's anywhere else.</summary>
    private static async Task CheckUndoKeysAsync(HarnessContext ctx)
    {
        var field = ctx.Find<TextBox>(_ => true);
        var elsewhere = ctx.Find<Button>(b => VisualTreeDump.TextOf(b)?.Contains("Elsewhere") == true || ctx.BoundsOf(b).Width > 0 && b.Content is "Elsewhere");
        if (field is null || elsewhere is null)
        {
            ctx.Expect(false, $"commands.undo-keys: no field ({field is not null}) or button ({elsewhere is not null})");
            return;
        }
        string Shown() => ctx.Find<TextBlock>(t => t.Text.StartsWith("Text: ", StringComparison.Ordinal))?.Text ?? "";
        field.Focus(FocusState.Keyboard);
        await Task.Delay(200);
        await ctx.PressKeyAsync(Windows.System.VirtualKey.A);
        await ctx.PressKeyAsync(Windows.System.VirtualKey.B);
        ctx.Expect(Shown() == "Text: ab, undone 0", $"commands.undo-keys: 'ab' should be typed ({Shown()})");
        await ctx.PressKeyAsync(Windows.System.VirtualKey.Z, withControl: true);
        await Task.Delay(200);
        ctx.Expect(Shown() == "Text: , undone 0", $"commands.undo-keys: Ctrl+Z in the field should undo the typing and nothing else ({Shown()})");
        await ctx.PressKeyAsync(Windows.System.VirtualKey.Z, withControl: true, withShift: true);
        await Task.Delay(200);
        ctx.Expect(Shown() == "Text: ab, undone 0", $"commands.undo-keys: Ctrl+Shift+Z in the field should bring the typing back and do nothing else ({Shown()})");
        elsewhere.Focus(FocusState.Keyboard);
        await Task.Delay(200);
        await ctx.PressKeyAsync(Windows.System.VirtualKey.Z, withControl: true);
        await Task.Delay(200);
        ctx.Expect(Shown() == "Text: ab, undone 1", $"commands.undo-keys: Ctrl+Z elsewhere should be the menu's ({Shown()})");
        await ctx.PressKeyAsync(Windows.System.VirtualKey.Z, withControl: true, withShift: true);
        await Task.Delay(200);
        ctx.Expect(Shown() == "Text: ab, undone 11", $"commands.undo-keys: Ctrl+Shift+Z elsewhere should be the menu's ({Shown()})");
    }

    private static async Task CheckCanvasAsync(HarnessContext ctx)
    {
        var canvas = ctx.TepElements().OfType<Canvas>().FirstOrDefault(c => c.ActualWidth == 120 && c.ActualHeight == 80);
        if (canvas is null) { ctx.Expect(false, "drawing.canvas-pictures: no canvas"); return; }
        var colors = new Dictionary<string, string>();
        for (var attempt = 0; attempt < 20; attempt++) // the picture is decoded in the background
        {
            var bitmap = new Microsoft.UI.Xaml.Media.Imaging.RenderTargetBitmap();
            await bitmap.RenderAsync(canvas);
            var pixels = System.Runtime.InteropServices.WindowsRuntime.WindowsRuntimeBufferExtensions.ToArray(await bitmap.GetPixelsAsync());
            string At(int x, int y)
            {
                var i = (y * bitmap.PixelHeight / 80 * bitmap.PixelWidth + x * bitmap.PixelWidth / 120) * 4;
                return i + 3 >= pixels.Length || pixels[i + 3] < 128 ? "none"
                    : pixels[i + 1] > 150 ? "green" : pixels[i + 2] > 170 ? "red" : pixels[i] > 170 ? "blue" : "mixed";
            }
            colors = new()
            {
                ["picture"] = At(10, 10), ["inside clip"] = At(35, 10), ["outside clip"] = At(45, 10), ["moved"] = At(75, 15),
                ["after move"] = At(100, 10), ["gradient start"] = At(3, 40), ["gradient middle"] = At(20, 40), ["gradient end"] = At(37, 40),
            };
            if (colors["picture"] == "green") break;
            await Task.Delay(100);
        }
        void Drawn(string rule, string part, string color) =>
            ctx.Expect(colors[part] == color, $"{rule}: {part} should be {color}, not {colors[part]}");
        Drawn("drawing.canvas-pictures", "picture", "green");
        Drawn("drawing.canvas-layers", "inside clip", "red");
        Drawn("drawing.canvas-layers", "outside clip", "none");
        Drawn("drawing.canvas-layers", "moved", "red");
        Drawn("drawing.canvas-layers", "after move", "none");
        Drawn("drawing.canvas-gradient", "gradient start", "red");
        Drawn("drawing.canvas-gradient", "gradient middle", "mixed");
        Drawn("drawing.canvas-gradient", "gradient end", "blue");

        var text = ctx.Find<TextBlock>(t => t.Text == "Corner");
        var corner = text?.TransformToVisual(canvas).TransformPoint(new Windows.Foundation.Point(text.ActualWidth, text.ActualHeight));
        ctx.Expect(corner is { } c && Math.Abs(c.X - 120) <= 1 && Math.Abs(c.Y - 70) <= 1, $"drawing.canvas-text: its corner should be at 120,70, not {corner}");
        ctx.Expect(text is { FontWeight.Weight: >= 600, Foreground: SolidColorBrush { Color: { R: 255, G: 0, B: 0 } } }, "drawing.canvas-text: it should be bold and red");

        // drawing.canvas-measure: a text is as large as the app was told while it drew.
        var fitted = ctx.Find<TextBlock>(t => TextOf(t) == "Will all of it fit");
        var said = ctx.Find<TextBlock>(t => t.Text.Split(' ') is { Length: 2 } two && two.All(part => double.TryParse(part, System.Globalization.CultureInfo.InvariantCulture, out _)))?.Text
            .Split(' ').Select(part => double.Parse(part, System.Globalization.CultureInfo.InvariantCulture)).ToArray();
        var measured = fitted is null ? null : TepCanvasText.LayoutOf(fitted);
        ctx.Expect(said is not null && measured is { Lines.Count: 2 } && Math.Abs(measured.Width - said[0]) < 0.6 && Math.Abs(measured.Height - said[1]) < 0.6,
            $"drawing.canvas-measure: two lines of {(said is null ? "nothing" : string.Join("x", said))}, not {measured?.Lines.Count} of {measured?.Width:0.##}x{measured?.Height:0.##}");

        // drawing.canvas-styles: a text with several styles, its corner at the anchor.
        var styled = ctx.Find<TextBlock>(t => TextOf(t) == "a Big");
        var big = styled?.Inlines.OfType<Microsoft.UI.Xaml.Documents.Run>().Last();
        ctx.Expect(big is { FontSize: 24, FontStyle: Windows.UI.Text.FontStyle.Italic, TextDecorations: Windows.UI.Text.TextDecorations.Underline, Foreground: SolidColorBrush { Color: { R: 255, G: 0, B: 0 } } },
            $"drawing.canvas-styles: 'Big' should be large, italic, underlined and red ({big?.FontSize} {big?.FontStyle} {big?.TextDecorations})");
        var end = styled?.TransformToVisual((UIElement)styled.Parent).TransformPoint(new Windows.Foundation.Point(styled.ActualWidth, styled.ActualHeight));
        ctx.Expect(end is { } e && Math.Abs(e.X - 200) <= 1 && Math.Abs(e.Y - 80) <= 1, $"drawing.canvas-styles: its corner should be at 200,80, not {end}");

        // text.renderer: each letter as far along as the ones before it are wide.
        var letters = "Wimple".Select(c => ctx.Find<TextBlock>(t => t.Text == c.ToString())).ToList();
        if (letters.Contains(null))
        {
            ctx.Expect(false, $"text.renderer: letters missing ({string.Join("", letters.Select(l => l?.Text ?? "?"))})");
        }
        else
        {
            var starts = letters.Select(l => ctx.BoundsOf(l!).Left - ctx.BoundsOf(letters[0]!).Left).ToList();
            var expected = Enumerable.Range(0, 6).Select(i =>
            {
                var start = new TextBlock { Text = "Wimple"[..i], FontSize = 20, UseLayoutRounding = false };
                start.Measure(new Windows.Foundation.Size(1000, 1000));
                start.Arrange(new Windows.Foundation.Rect(0, 0, 1000, 1000));
                return i == 0 ? 0 : start.ActualWidth;
            }).ToList();
            ctx.Expect(starts.Zip(expected).All(p => Math.Abs(p.First - p.Second) < 1),
                $"text.renderer: letters should be at {string.Join(" ", expected.Select(x => x.ToString("0.#")))}, not {string.Join(" ", starts.Select(x => x.ToString("0.#")))}");
        }
        static string TextOf(TextBlock t) => t.Inlines.Count > 0 ? string.Concat(t.Inlines.OfType<Microsoft.UI.Xaml.Documents.Run>().Select(r => r.Text)) : t.Text;

        // drawing.canvas-dash: an odd list of lengths repeats, so the dashes become gaps.
        var dashes = ctx.TepElements().OfType<Microsoft.UI.Xaml.Shapes.Path>().Where(p => p.StrokeDashArray?.Count > 0)
            .Select(p => string.Join(" ", p.StrokeDashArray.Select(d => d * p.StrokeThickness))).ToList();
        ctx.Expect(dashes.SequenceEqual(new[] { "5 5", "6 2 1 6 2 1" }), $"drawing.canvas-dash: got {string.Join(", ", dashes)}");

        // drawing.canvas-theme: what follows the theme is drawn again in its new colors.
        bool IsLight() => ctx.Find<TextBlock>(t => t.Text == "Theme")?.Foreground is SolidColorBrush { Color.R: > 128 };
        var root = (FrameworkElement)VisualTreeHelper.GetParent(ctx.Root);
        var dark = ctx.Root.ActualTheme == ElementTheme.Dark;
        ctx.Expect(IsLight() == dark, "drawing.canvas-theme: the text should contrast with the window");
        root.RequestedTheme = dark ? ElementTheme.Light : ElementTheme.Dark;
        await Task.Delay(500);
        ctx.Expect(IsLight() != dark, "drawing.canvas-theme: the text should follow the new theme");
        root.ClearValue(FrameworkElement.RequestedThemeProperty);
        await Task.Delay(300);

        // stacks.divider: upright in a row, however its siblings share the width, and flat below one.
        Windows.Foundation.Rect Box(FrameworkElement e) =>
            e.TransformToVisual(null).TransformBounds(new Windows.Foundation.Rect(0, 0, e.ActualWidth, e.ActualHeight));
        bool IsLine(double length) => length is > 0.5 and < 2; // rounded to whole pixels of a scaled display
        var one = Box(ctx.Find<TextBlock>(t => t.Text == "One")!);
        var two = Box(ctx.Find<TextBlock>(t => t.Text == "Two")!);
        var lines = ctx.TepElements().OfType<Border>().Select(Box).Where(b => IsLine(b.Width) || IsLine(b.Height)).ToList();
        ctx.Expect(lines.Count == 3 && IsLine(lines[0].Width) && Math.Abs(lines[0].Height - 20) < 1 && IsLine(lines[1].Width) && Math.Abs(lines[1].Height - 40) < 1 && lines[2].Width > 100,
            $"stacks.divider: expected 1x20, 1x40 and a flat one, got {string.Join("; ", lines.Select(l => $"{l.Width:F0}x{l.Height:F0}"))}");
        ctx.Expect(Math.Abs(two.Left - one.Right - 17) <= 1, $"stacks.divider: 17 between the texts, not {two.Left - one.Right:F0}");
    }

    /// <summary>TepAspectRatioDemoView: views without a size of their own, held to a ratio.</summary>
    private static Task CheckAspectRatioAsync(HarnessContext ctx)
    {
        Windows.Foundation.Rect Box(string id) =>
            ctx.Find<FrameworkElement>(e => Microsoft.UI.Xaml.Automation.AutomationProperties.GetAutomationId(e) == id) is { } view ? ctx.BoundsOf(view) : default;
        void Sized(string rule, string id, double width, double height)
        {
            var box = Box(id);
            ctx.Expect(Math.Abs(box.Width - width) <= 1.5 && Math.Abs(box.Height - height) <= 1.5,
                $"layout.aspect-ratio.{rule}: '{id}' should be {width}x{height}, not {box.Width:F0}x{box.Height:F0}");
        }

        Sized("spacer", "reader over spacer", 120, 120);
        var below = ctx.BoundsOfText("Below") ?? default;
        ctx.Expect(Math.Abs(below.Top - Box("reader over spacer").Bottom) <= 1.5, "layout.aspect-ratio.spacer: the text should follow the view directly");
        Sized("spacer", "nested", 120, 120);
        Sized("spacer", "canvas beside spacer", 120, 60);
        Sized("spacer", "reader beside spacer", 120, 60);
        Sized("share", "beside color", 100, 100);
        Sized("share", "color", 120, 100);
        Sized("frame", "in frame", 60, 60);
        // 60 + 8 + 200 + 8 + 200 + 8 points from the row's start to the frame, and 30 to its middle.
        var row = Box("canvas beside spacer").Left;
        ctx.Expect(Math.Abs(Box("in frame").Left - row - 446) <= 2, $"layout.aspect-ratio.frame: it should be centered in its frame, not at {Box("in frame").Left - row:F0}");
        Sized("frame", "capped", 100, 50);
        Sized("frame", "padded", 100, 100);
        Sized("frame", "fill", 120, 60);
        Sized("scroll", "unlimited height", 120, 60);
        Sized("scroll", "unlimited width", 80, 40);
        return Task.CompletedTask;
    }

    /// <summary>TepPositionsDemoView: geometry.position.*.</summary>
    private static async Task CheckPositionsAsync(HarnessContext ctx)
    {
        void ReaderIsRight(string when)
        {
            var text = ctx.Find<TextBlock>(t => t.Text.StartsWith("card "));
            var place = text?.TransformToVisual(null).TransformPoint(default) ?? default;
            var expected = $"card 15,25 window {Math.Round(place.X)},{Math.Round(place.Y)}";
            ctx.Expect(text?.Text == expected, $"geometry.position.reader: {when}, the reader should say '{expected}', not '{text?.Text}'");
        }

        await Task.Delay(500);
        ReaderIsRight("at first");

        var first = ctx.BoundsOfText("first value") ?? default;
        var second = ctx.BoundsOfText("second value") ?? default;
        ctx.Expect(first.Width > 0 && Math.Abs(first.Left - second.Left) <= 1, $"geometry.position.guide: a guide inside a row should line the rows up ({first.Left:F1} and {second.Left:F1})");
        ctx.Expect((ctx.BoundsOfText("Name") ?? default).Left > (ctx.BoundsOfText("A longer name") ?? default).Left + 10, "geometry.position.guide: the shorter row should be the one that moved");

        var third = ctx.BoundsOfText("third value") ?? default;
        var fourth = ctx.BoundsOfText("fourth value") ?? default;
        ctx.Expect(third.Width > 0 && Math.Abs(third.Left - fourth.Left) <= 1, $"geometry.position.guide: a VStackLayout should line its rows up ({third.Left:F1} and {fourth.Left:F1})");

        Windows.Foundation.Rect Named(string id) =>
            ctx.Find<FrameworkElement>(e => Microsoft.UI.Xaml.Automation.AutomationProperties.GetAutomationId(e) == id) is { } view ? ctx.BoundsOf(view) : default;
        var marked = ctx.BoundsOfText("marked") ?? default;
        var mark = Named("mark");
        ctx.Expect(mark.Width > 0 && Math.Abs(mark.Left - marked.Left) <= 1 && Math.Abs(mark.Bottom - marked.Bottom) <= 1.5,
            $"geometry.position.guide: an overlay should start at the guide, at the bottom ({mark} at {marked})");
        var behind = Named("behind");
        ctx.Expect(behind.Width > 0 && Math.Abs(behind.Right - marked.Left) <= 1 && Math.Abs(behind.Top - marked.Top) <= 1.5,
            $"geometry.position.guide: a background should end at the guide, at the top ({behind} at {marked})");
        var before = Named("before");
        var plain = ctx.BoundsOfText("plain") ?? default;
        ctx.Expect(before.Width > 0 && Math.Abs(before.Right - plain.Left) <= 1, $"geometry.position.guide: a background should be able to lie before its view ({before} at {plain})");
        var frame = Named("frame");
        var framed = ctx.BoundsOfText("framed") ?? default;
        ctx.Expect(Math.Abs(frame.Width - 200) <= 1 && Math.Abs(framed.Left - frame.Left - 30) <= 1 && Math.Abs(framed.Bottom - frame.Bottom) <= 1.5,
            $"geometry.position.guide: a frame should place its text by the guide ({framed} in {frame})");

        ctx.Expect(ctx.TextBlockWith("Scrolled 0") is not null, "geometry.position.scroll: nothing is scrolled at first");
        ctx.Find<ScrollViewer>(v => v.ScrollableHeight > 100)?.ChangeView(null, 120, null, true);
        await Task.Delay(500);
        ctx.Expect(ctx.TextBlockWith("Scrolled 120") is not null, $"geometry.position.scroll: the view should follow the scrolling ({ctx.Find<TextBlock>(t => t.Text.StartsWith("Scrolled"))?.Text})");
        await ctx.CaptureAsync("positions");

        await ctx.InvokeButtonAsync("Lower");
        await Task.Delay(500);
        ReaderIsRight("once it moved without a new size");
    }

    /// <summary>TepOverlaySizesDemoView: layout.overlay.*.</summary>
    private static async Task CheckOverlaySizesAsync(HarnessContext ctx)
    {
        await ctx.CaptureAsync("overlays");
        Windows.Foundation.Rect Box(string id) =>
            ctx.Find<FrameworkElement>(e => Microsoft.UI.Xaml.Automation.AutomationProperties.GetAutomationId(e) == id) is { } view ? ctx.BoundsOf(view) : default;
        void At(string rule, string what, Windows.Foundation.Rect box, double left, double top, double width, double height) =>
            ctx.Expect(Math.Abs(box.Left - left) <= 1.5 && Math.Abs(box.Top - top) <= 1.5 && Math.Abs(box.Width - width) <= 1.5 && Math.Abs(box.Height - height) <= 1.5,
                $"layout.overlay.{rule}: {what} should be {width:F0}x{height:F0} at {left:F0},{top:F0}, not {box.Width:F0}x{box.Height:F0} at {box.Left:F0},{box.Top:F0}");

        void MeterFits(string when, double side)
        {
            var square = Box("square");
            var (below, label, meter) = (ctx.BoundsOfText("Bottom") ?? default, ctx.BoundsOfText("M") ?? default, Box("meter"));
            At("fits", $"the {when} square", square, square.Left, square.Top, side, side);
            At("fits", $"what is in the {when} square", Box("inside"), square.Left, square.Top, side, side);
            At("fits", $"the {when} square's drawing", Box("drawing"), square.Left, square.Top, side, side);
            ctx.Expect(Math.Abs(below.Top - square.Bottom) <= 1.5, $"layout.overlay.fits: the text should follow the {when} square directly ({below.Top:F0} after {square.Bottom:F0})");
            ctx.Expect(Math.Abs(label.Top - square.Top) <= 1.5, $"layout.overlay.fits: the meter's label should be at the {when} square's top ({label.Top:F0}, not {square.Top:F0})");
            At("fits", $"the {when} square's meter", meter, square.Left - 30, label.Bottom + 2, 20, square.Bottom - label.Bottom - 2);
            At("fits", $"the {when} square's level", Box("level"), meter.Left, meter.Top + meter.Height / 4, 20, meter.Height * 3 / 4);
        }
        MeterFits("wide", 120);
        var low = Box("low square");
        At("fits", "the low square", low, low.Left, low.Top, 80, 80);
        At("fits", "its background", Box("back"), low.Left - 5, low.Top - 5, 90, 90);

        var small = Box("small");
        At("larger", "the small view", small, small.Left, small.Top, 40, 20);
        At("larger", "the large overlay", Box("large"), small.Left - 10, small.Top - 20, 60, 60);
        var corner = Box("cornered");
        At("larger", "the second small view", corner, small.Left + 80, small.Top, 40, 20);
        At("larger", "the overlay from its corner", Box("large corner"), corner.Right - 60, corner.Top, 60, 60);
        ctx.Expect(Math.Abs(Box("row end").Left - small.Left - 240) <= 1.5, $"layout.overlay.larger: overlays should not move the row ({Box("row end").Left - small.Left:F0})");
        At("larger", "the wide row", Box("wide row"), small.Left + 160 + 40 - 70, small.Top + 30, 70, 10);

        var text = ctx.BoundsOfText("Several words here") ?? default;
        ctx.Expect(text.Width <= 81 && text.Height > 25, $"layout.overlay.text: it should wrap at the view's width ({text.Width:F0}x{text.Height:F0})");
        var before = ctx.BoundsOfText("Behind this") ?? default;
        At("text", "what is behind the text", Box("behind"), before.Left, before.Top, before.Width, before.Height);
        // The card's background has the padding in it.
        FrameworkElement? card = ctx.TextBlockWith("Behind this");
        while (card is not null && card is not Border { Background: SolidColorBrush }) card = VisualTreeHelper.GetParent(card) as FrameworkElement;
        At("text", "the card around both", card is null ? default : ctx.BoundsOf(card), before.Left - 10, before.Top - 10, before.Width + 20, before.Height + 20);
        var greedy = Box("greedy");
        ctx.Expect(greedy.Width > 150, $"layout.overlay.greedy: the view should fill its row ({greedy.Width:F0})");
        At("greedy", "what is over a view that fills", Box("over greedy"), greedy.Left, greedy.Top, greedy.Width, 30);

        // Smaller, larger and smaller again: nothing keeps an earlier size.
        foreach (var (when, side) in new[] { ("narrow", 60.0), ("widened", 120.0), ("narrowed", 60.0) })
        {
            await ctx.InvokeButtonAsync("Top");
            await Task.Delay(500);
            MeterFits(when, side);
            await ctx.CaptureAsync(when);
        }

        // Nothing is cut off: the corners of what reaches past its view are drawn.
        var frame = ((TepWinUIWindow)ctx.Window).RootHost;
        var origin = ctx.Root.TransformToVisual(frame).TransformPoint(default);
        var bitmap = new Microsoft.UI.Xaml.Media.Imaging.RenderTargetBitmap();
        await bitmap.RenderAsync(frame);
        var pixels = System.Runtime.InteropServices.WindowsRuntime.WindowsRuntimeBufferExtensions.ToArray(await bitmap.GetPixelsAsync());
        var scale = bitmap.PixelWidth / frame.ActualWidth;
        bool IsColored(double x, double y)
        {
            var i = ((int)((origin.Y + y) * scale) * bitmap.PixelWidth + (int)((origin.X + x) * scale)) * 4;
            return i >= 0 && i + 3 < pixels.Length && pixels[i + 3] > 128 && pixels[i + 1] > pixels[i + 2] + 60; // green, not red
        }
        foreach (var id in new[] { "large", "large corner" })
        {
            var box = Box(id);
            ctx.Expect(IsColored(box.Left + 3, box.Top + 3) && IsColored(box.Right - 3, box.Bottom - 3) && IsColored(box.Left + 3, box.Bottom - 3),
                $"layout.overlay.larger: '{id}' should be drawn whole");
        }
        ctx.Expect(IsColored(Box("wide row").Left + 3, Box("wide row").Top + 5), "layout.overlay.larger: the wide row should be drawn whole");
    }

    /// <summary>TepCanvasLayersDemoView: the numbers of the first eleven were read from Apple's canvas.</summary>
    private static async Task CheckCanvasLayersAsync(HarnessContext ctx)
    {
        await Task.Delay(500);
        Windows.Foundation.Rect Box(string id) =>
            ctx.Find<FrameworkElement>(e => Microsoft.UI.Xaml.Automation.AutomationProperties.GetAutomationId(e) == id) is { } view ? ctx.BoundsOf(view) : default;
        var origin = ctx.Root.TransformToVisual(null).TransformPoint(default);
        var scale = ctx.Root.XamlRoot.RasterizationScale;
        var picture = WindowPicture.Of(ctx.Window);
        void Is(string id, double x, double y, int expected, int tolerance = 6)
        {
            var box = Box(id);
            var color = picture.At((origin.X + box.Left + x) * scale, (origin.Y + box.Top + y) * scale);
            var isNear = new[] { 16, 8, 0 }.All(shift => Math.Abs((color >> shift & 255) - (expected >> shift & 255)) <= tolerance);
            ctx.Expect(isNear, $"canvas.layers: '{id}' should be {expected:X6} at {x},{y}, not {color:X6}");
        }
        Is("blur", 40.5, 50, 0x2929FF);
        Is("blur", 45.5, 50, 0x5252FF);
        Is("blur", 60.5, 50, 0xDEDEFF);
        Is("blur", 90, 50, 0xFFFFFF);
        Is("shadow", 50, 50, 0x0000FF);
        Is("shadow", 75, 75, 0xFF0000);
        Is("shadow", 25, 25, 0xFFFFFF);
        Is("above", 50, 50, 0xFF0000);
        Is("above", 35, 35, 0x0000FF);
        Is("around", 25, 25, 0xFF0000);
        Is("around", 50, 50, 0x0000FF);
        Is("around", 75, 75, 0xFFFFFF);
        Is("threshold", 45, 50, 0xFF0000);
        Is("threshold", 55, 50, 0xFFFFFF);
        Is("contrast", 50, 50, 0x80FFFF);
        Is("multiply", 40, 50, 0x808000);
        Is("multiply", 60, 50, 0x8080FF);
        Is("multiply", 10, 50, 0xFFFF00);
        Is("layer", 40, 50, 0xFF8080);
        Is("layer", 10, 50, 0x8080FF);
        Is("mask", 40, 50, 0x8080FF);
        Is("mask", 10, 50, 0xFFFFFF);
        Is("mask", 60, 50, 0xFFFFFF);
        Is("inverse", 50, 50, 0xFFFFFF);
        Is("inverse", 32, 32, 0x0000FF);
        Is("turned", 50, 50, 0x0000FF);
        Is("turned", 50, 75, 0xFF0000);
        Is("turned", 75, 50, 0xFFFFFF);
        // The shadow of a shape's style reaches out of the shape's frame.
        var shape = Box("shape");
        Is("shape", shape.Width / 2, 20, 0x0000FF);
        Is("shape", shape.Width / 2 + 28, 20, 0xFF0000);
        Is("shape", shape.Width / 2 + 42, 20, 0xFFFFFF);
        // Nothing is drawn outside of a canvas.
        var gap = picture.At((origin.X + Box("blur").Left - 4) * scale, (origin.Y + Box("blur").Top + 50) * scale);
        ctx.Expect(gap == picture.At((origin.X + Box("blur").Left - 9) * scale, (origin.Y + Box("blur").Top + 50) * scale),
            $"canvas.layers: the blur should end where the canvas does ({gap:X6} beside it)");
        // Made up of the rules for these.
        Is("both", 10, 50, 0xFFFF00);
        Is("both", 40, 50, 0x800000);
        Is("both", 47.5, 50, 0x808000);
        Is("both", 60, 50, 0x8080FF);
        Is("both", 32, 32, 0xFFFF00);
        Is("both", 68, 68, 0xFFFFFF);
        Is("both", 90, 90, 0x0000FF);
        Is("moved", 30, 30, 0x0000FF);
        Is("moved", 50, 30, 0xFF0000);
        Is("moved", 70, 30, 0xFFFFFF);
        Is("moved", 30, 90, 0x0000FF);
        Is("edge", 20, 50, 0xFF0000);
        Is("edge", 60, 50, 0xFFFFFF);
        Is("exclusive", 10, 50, 0x0000FF);
        Is("exclusive", 40, 50, 0xFFFFFF);
        Is("exclusive", 60, 50, 0xFF0000);
        foreach (var width in new[] { 200, 60 })
        {
            await ctx.InvokeButtonAsync("Size");
            await Task.Delay(500);
            picture = WindowPicture.Of(ctx.Window);
            Is("resized", width - 6, 20, 0x0000FF);
        }
        await CheckLayersAreSharpAsync(ctx);
    }

    /// <summary>An edge on a whole pixel stays on it in a layer, however far its effects reach. At a scale of 100 % it always does.</summary>
    private static async Task CheckLayersAreSharpAsync(HarnessContext ctx)
    {
        static string Fill(int x, int y, int width, int height) =>
            $$"""{ "fill": { "color": { "semantic": "custom", "red": 1, "green": 0, "blue": 0, "opacity": 1 }, "path": [ { "rect": { "_0": { "origin": { "x": {{x}}, "y": {{y}} }, "size": { "width": {{width}}, "height": {{height}} } } } } ] } }""";
        const string layer = """{ "layer": { "_0": { "effects": [ { "shadow": { "_0": { "radius": 1.5, "x": 0, "y": 0, "color": { "semantic": "custom", "red": 1, "green": 1, "blue": 1, "opacity": 1 }, "isAbove": false, "isAlone": false, "isInverse": false } } } ] } } }""";
        foreach (var layers in new[] { 1, 2, 3 })
        {
            var store = new TepWinUIStore();
            var window = new TepWinUIWindow("Sharp", store, new SentMessages());
            // A white shadow on white, so that only the red is seen. The rows of layers are 40 apart.
            var commands = string.Join(", ", Enumerable.Range(0, layers).Select(i => $"{layer}, {Fill(20, 20 + 40 * i, 40, 20)}, {{ \"endLayer\": {{}} }}"));
            var colors = string.Join(", ", Enumerable.Repeat("\"#FFFFFFFF\", \"#FFFF0000\"", layers));
            store.ApplyMutationBatchJson($$"""
                { "abiVersion": 1, "mutations": [
                    { "op": "create", "handle": 1, "widget": { "kind": "canvas", "width": 200, "height": 200, "canvasColors": [ "#FFFFFFFF", {{colors}} ],
                        "canvasCommands": [ {{Fill(0, 0, 200, 200)}}, {{commands}} ] } },
                    { "op": "setRoot", "handle": 1 }] }
                """);
            window.Activate();
            await Task.Delay(800);
            DependencyObject top = window.Content;
            while (VisualTreeHelper.GetParent(top) is { } above) top = above;
            var canvas = VisualTreeDump.Walk(top).OfType<Canvas>().First(c => c.ActualWidth == 200);
            var scale = canvas.XamlRoot.RasterizationScale;
            var place = canvas.TransformToVisual(null).TransformPoint(default);
            var (left, top0) = (Math.Round(place.X * scale), Math.Round(place.Y * scale));
            var picture = WindowPicture.Of(window);
            var (outside, inside) = (picture.At(left + 20 * scale - 1, top0 + 30 * scale), picture.At(left + 20 * scale, top0 + 30 * scale));
            ctx.Expect(outside == 0xFFFFFF && inside == 0xFF0000,
                $"canvas.layers: with {layers} layers at a scale of {scale}, the edge should be white and red, not {outside:X6} and {inside:X6}");
            window.Close();
        }
    }

    /// <summary>TepCanvasPicturesDemoView: canvas.pictures. A picture that gets another size stays there in every frame.</summary>
    private static async Task CheckCanvasPicturesAsync(HarnessContext ctx)
    {
        await Task.Delay(800);
        var origin = ctx.Root.TransformToVisual(null).TransformPoint(default);
        var scale = ctx.Root.XamlRoot.RasterizationScale;
        string[] names = { "vector", "pixels", "filtered" };
        var boxes = names.Select(id => ctx.BoundsOf(
            ctx.Find<FrameworkElement>(e => Microsoft.UI.Xaml.Automation.AutomationProperties.GetAutomationId(e) == id)!)).ToArray();
        int[] Colors()
        {
            var picture = WindowPicture.Of(ctx.Window);
            return boxes.Select(b => picture.At((origin.X + b.Left + 20) * scale, (origin.Y + b.Top + 20) * scale)).ToArray();
        }
        static bool IsGreen(int color) => new[] { 16, 8, 0 }.All(shift => Math.Abs((color >> shift & 255) - (0x20C040 >> shift & 255)) <= 6);
        int Images() => ctx.All().OfType<Image>().Count();
        ctx.Expect(Colors().All(IsGreen), $"canvas.pictures: the pictures should be there at first ({string.Join(" ", Colors().Select(c => $"{c:X6}"))})");
        var atRest = Images();

        var frames = new List<int[]>();
        void OnRendering(object? sender, object e) => frames.Add(Colors());
        Microsoft.UI.Xaml.Media.CompositionTarget.Rendering += OnRendering;
        // More sizes than are kept, and then the first one again.
        for (var size = 0; size < 20; size++)
        {
            await ctx.InvokeButtonAsync("Size");
            await Task.Delay(120);
        }
        Microsoft.UI.Xaml.Media.CompositionTarget.Rendering -= OnRendering;
        ctx.Expect(frames.Count >= 60, $"canvas.pictures: there should be frames to look at, not {frames.Count}");
        for (var i = 0; i < names.Length; i++)
        {
            var without = frames.Count(f => !IsGreen(f[i]));
            ctx.Expect(without == 0, $"canvas.pictures: '{names[i]}' was missing in {without} of {frames.Count} frames");
        }
        await Task.Delay(300);
        ctx.Expect(Images() == atRest, $"canvas.pictures: what stood in for a picture should be gone, {atRest} images and not {Images()}");
        await ctx.CaptureAsync("resized");
    }

    /// <summary>Six files, none of them quick to draw, with a stripe for each pixel of 40 points at 150%.</summary>
    private static void WriteManyPictures()
    {
        for (var file = 0; file < 6; file++)
        {
            var details = string.Concat(Enumerable.Range(0, 60 + 40 * file).Select(k =>
                $"<path d=\"M{k % 60} {30 + k % 27} C 10 40 30 35 {k % 41} {30 + k % 29} S 50 50 {k % 23} 59 Z\" fill=\"#20C040\" stroke=\"#20C040\" stroke-width=\"0.3\"/>"));
            var stripes = string.Concat(Enumerable.Range(0, 30).Select(k => $"<rect x=\"{k * 2}\" width=\"1\" height=\"20\" fill=\"#000000\"/>"));
            File.WriteAllText(Path.Combine(AppContext.BaseDirectory, "Assets", $"tepui-many-{file}.svg"),
                "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 60 60\"><rect width=\"60\" height=\"60\" fill=\"#20C040\"/>"
                + $"<rect width=\"60\" height=\"20\" fill=\"#FFFFFF\"/>{stripes}{details}</svg>");
        }
    }

    /// <summary>TepManyPicturesDemoView: canvas.many, canvas.sharp.</summary>
    private static async Task CheckManyPicturesAsync(HarnessContext ctx)
    {
        await Task.Delay(800);
        var scale = ctx.Root.XamlRoot.RasterizationScale;
        FrameworkElement? Named(string id) =>
            ctx.Find<FrameworkElement>(e => Microsoft.UI.Xaml.Automation.AutomationProperties.GetAutomationId(e) == id);
        static int Blue(int color) => color & 0xFF;

        // A picture is as sharp where its drawing or its canvas is enlarged.
        double Contrast(string id, double y)
        {
            var (at, picture) = (Named(id)!.TransformToVisual(null).TransformPoint(default), WindowPicture.Of(ctx.Window));
            var row = Enumerable.Range(0, (int)(40 * scale)).Select(x => (double)Blue(picture.At(Math.Round(at.X * scale) + x, (at.Y + y) * scale))).ToList();
            return row.Skip(1).Zip(row, (a, b) => Math.Abs(a - b)).Average();
        }
        var plain = Contrast("many", 6);
        foreach (var (name, contrast) in new[] { ("an enlarged drawing", Contrast("many", 426)), ("an enlarged canvas", Contrast("effect", 6)) })
            ctx.Expect(contrast > 0.8 * plain, $"canvas.sharp: in {name} a picture should be as sharp as others, {plain:F0} and not {contrast:F0}");

        string Missing()
        {
            if (Named("many") is not { } view) return "the canvas";
            var (at, picture) = (view.TransformToVisual(null).TransformPoint(default), WindowPicture.Of(ctx.Window));
            // Near the lower left of each: green is dark in blue, and what is behind is white.
            return string.Join(", ", Enumerable.Range(0, 6).Where(file => Enumerable.Range(0, 8).Any(column =>
                Blue(picture.At((at.X + column * 70 + 4) * scale, (at.Y + file * 70 + 28) * scale)) > 0x80)));
        }
        ctx.Expect(Missing() == "", $"canvas.many: pictures should be there at first, not without {Missing()}");
        var random = new Random(1); // the same each time
        var without = new List<string>();
        var (seen, lacking, worst) = (0, new List<string>(), 0);
        var run = 0;
        void Watch(object? sender, object e)
        {
            if (Named("many") is not { IsLoaded: true } view) return;
            var (at, shot) = (view.TransformToVisual(null).TransformPoint(default), WindowPicture.Of(ctx.Window));
            bool IsRed(double y) => shot.At((at.X + 520) * scale, (at.Y + y) * scale) is var c && (c >> 16 & 0xFF) > 0xC0 && (c & 0xFF) < 0x40;
            if (!IsRed(440) && !IsRed(470)) return;
            seen++;
            var m = Missing();
            if (m == "" || m == "the canvas") { run = 0; return; }
            worst = Math.Max(worst, ++run);
            lacking.Add(m);
        }
        Microsoft.UI.Xaml.Media.CompositionTarget.Rendering += Watch;
        for (var step = 0; step < 24; step++)
        {
            var action = random.Next(6) switch { 0 => "Hide", <= 2 => "Other", _ => "Size" };
            await ctx.InvokeButtonAsync(action);
            if (action == "Hide")
            {
                await Task.Delay(random.Next(30, 700));
                await ctx.InvokeButtonAsync("Hide");
            }
            // Some more soon after each other, as when a window is resized, and then a rest.
            for (var more = random.Next(8); more > 0; more--)
            {
                await Task.Delay(random.Next(5, 60));
                await ctx.InvokeButtonAsync(random.Next(3) == 0 ? "Other" : "Size");
            }
            await Task.Delay(700);
            if (Missing() is { Length: > 0 } missing) without.Add($"{step}: {missing}");
        }

        // As in a drag, much sooner after each other than the harness presses a button. Only stand-ins have a number of pixels.
        string Kinds()
        {
            var images = VisualTreeDump.Walk(Named("many")!).OfType<Image>().ToList();
            var standIns = images.Count(i => i.Source is Microsoft.UI.Xaml.Media.Imaging.SvgImageSource svg && double.IsFinite(svg.RasterizePixelWidth));
            return $"{standIns} stand-ins and {images.Count - standIns} pictures";
        }
        var size = (Microsoft.UI.Xaml.Automation.Provider.IInvokeProvider)Microsoft.UI.Xaml.Automation.Peers.FrameworkElementAutomationPeer
            .CreatePeerForElement(ctx.All().OfType<Button>().First(b => VisualTreeDump.TextOf(b) == "Size"))
            .GetPattern(Microsoft.UI.Xaml.Automation.Peers.PatternInterface.Invoke);
        var passing = new List<string>();
        for (var quick = 0; quick < 13; quick++)
        {
            size.Invoke();
            await Task.Delay(30);
            passing.Add(Kinds());
        }
        await Task.Delay(900);
        var atRest = Kinds();
        Microsoft.UI.Xaml.Media.CompositionTarget.Rendering -= Watch;
        ctx.Expect(lacking.Count == 0, $"canvas.many: pictures were missing in {lacking.Count} of {seen} frames, {worst} at a time: {string.Join(" | ", lacking.Take(10))}");
        ctx.Expect(without.Count == 0, $"canvas.many: files whose pictures stayed away after a step: {string.Join("; ", without)}");
        ctx.Expect(passing.Contains("49 stand-ins and 0 pictures"),
            $"canvas.many: while the size keeps changing there should be only stand-ins, not {string.Join(", then ", passing)}");
        ctx.Expect(atRest == "0 stand-ins and 49 pictures", $"canvas.many: at rest there should be only the pictures, not {atRest}");
    }

    /// <summary>TepLostFocusDemoView: focus.lost.</summary>
    private static async Task CheckLostFocusAsync(HarnessContext ctx)
    {
        object? Focused() => Microsoft.UI.Xaml.Input.FocusManager.GetFocusedElement(ctx.Root.XamlRoot);
        string Name(object? element) => element is FrameworkElement { IsLoaded: true } view ? VisualTreeDump.TextOf(view) ?? view.GetType().Name : "nothing";
        Button The(string name) => ctx.All().OfType<Button>().First(b => VisualTreeDump.TextOf(b) == name);
        void Next() => Microsoft.UI.Xaml.Input.FocusManager.TryMoveFocus(
            Microsoft.UI.Xaml.Input.FocusNavigationDirection.Next, new() { SearchRoot = ctx.Root.XamlRoot.Content });
        async Task Press(string focused, string pressed)
        {
            The(focused).Focus(FocusState.Pointer);
            await Task.Delay(100);
            await ctx.InvokeButtonAsync(pressed);
            await Task.Delay(200);
        }

        for (var round = 0; round < 2; round++)
        {
            await Press("Search", "Search");
            ctx.Expect(!The("Search").IsEnabled && Name(Focused()) == "Search", $"focus.lost: a disabled button should keep the focus, not {Name(Focused())}");
            await Task.Delay(900);
            ctx.Expect(The("Search").IsEnabled && Name(Focused()) == "Search", $"focus.lost: an enabled button should have the focus again, not {Name(Focused())}");
        }
        // It can still go elsewhere from there, for the person and for the app.
        await Press("Search", "Search");
        Next();
        ctx.Expect(Name(Focused()) == "Next", $"focus.lost: Tab should go on from a disabled button to the next, not to {Name(Focused())}");
        await Task.Delay(900);
        await Press("Search", "Search");
        The("Turn").Focus(FocusState.Programmatic);
        ctx.Expect(Name(Focused()) == "Turn", $"focus.lost: the app should be able to move the focus from a disabled button, not {Name(Focused())}");
        await Task.Delay(900);

        // What the app follows, and any text field, loses the focus for good.
        TextBox Field(string name) => ctx.All().OfType<TextBox>().First(b => b.PlaceholderText == name);
        async Task Lock(string held, Func<Control> control)
        {
            await Task.Delay(100);
            ctx.Expect(control().FocusState != FocusState.Unfocused, $"focus.lost: {held} should have the focus first");
            await ctx.InvokeButtonAsync("Lock");
            await Task.Delay(200);
            ctx.Expect(!control().IsEnabled && Focused() is not (TextBox or Button), $"focus.lost: {held} should give up the focus when it is disabled, {Name(Focused())} has it");
            await ctx.InvokeButtonAsync("Lock");
            await Task.Delay(200);
            ctx.Expect(control().IsEnabled && Focused() is not (TextBox or Button), $"focus.lost: {held} shouldn't get the focus back, {Name(Focused())} has it");
        }
        for (var round = 0; round < 2; round++)
        {
            Field("First").Focus(FocusState.Pointer);
            await Task.Delay(100);
            ctx.ExpectText("First has the focus");
            await Lock("First", () => Field("First"));
            ctx.ExpectText("First has no focus");
            Field("Last").Focus(FocusState.Pointer);
            await Lock("Last", () => Field("Last"));
            await ctx.InvokeButtonAsync("Hold");
            ctx.ExpectText("Held has the focus");
            await Lock("Held", () => The("Held"));
            ctx.ExpectText("Held has no focus");
        }

        for (var round = 0; round < 4; round++)
        {
            await Press("Placed", "Turn");
            ctx.Expect(Name(Focused()) == "nothing", $"focus.lost: nothing should get the focus of a button made anew, not {Name(Focused())} (round {round})");
            ctx.ExpectText("First has no focus");
        }
        await Press("Start over", "Start over");
        ctx.Expect(!The("Start over").IsEnabled && ReferenceEquals(Focused(), Field("First")), $"focus.lost: a button that is disabled as the app moves the focus shouldn't keep it, {Name(Focused())} has it");
        ctx.ExpectText("First has the focus");
        await Press("Goes away", "Goes away");
        ctx.Expect(Name(Focused()) == "nothing", $"focus.lost: nothing should get the focus of a button that is gone, not {Name(Focused())}");
        ctx.ExpectText("First has no focus");
        Next();
        await Task.Delay(100);
        ctx.ExpectText("First has the focus");
    }

    /// <summary>TepMenusWhenOpenedDemoView: menu.context.filled.</summary>
    private static async Task CheckFilledMenusAsync(HarnessContext ctx)
    {
        IReadOnlyList<Microsoft.UI.Xaml.Controls.Primitives.Popup> Open() => VisualTreeHelper.GetOpenPopupsForXamlRoot(ctx.Root.XamlRoot);
        IEnumerable<MenuFlyoutItem> Items() => Open().SelectMany(p => VisualTreeDump.Walk(p.Child)).OfType<MenuFlyoutItem>();
        // As a right click does, or the menu key.
        async Task<List<MenuFlyoutItem>> Ask(string name)
        {
            var button = ctx.All().OfType<Button>().First(b => VisualTreeDump.TextOf(b) == name);
            FrameworkElementAutomationPeer.CreatePeerForElement(button).ShowContextMenu();
            await Task.Delay(400);
            return Items().ToList();
        }
        async Task CloseAll()
        {
            foreach (var popup in Open()) popup.IsOpen = false;
            await Task.Delay(300);
        }

        await ctx.InvokeButtonAsync("Count");
        ctx.ExpectText("Chosen: 0 made");
        for (var round = 0; round < 2; round++)
        {
            var items = await Ask("Row 3");
            ctx.Expect(items is [{ Text: "Choose 3 one" }], $"menu.context.filled: the menu should open with its item (round {round}: {string.Join(", ", items.Select(i => i.Text))})");
            if (items is not [var item]) return;
            ctx.Expect(item.KeyboardAcceleratorTextOverride == "Ctrl+Shift+K" && item.KeyboardAccelerators.All(a => !a.IsEnabled), $"menu.context.filled: the shortcut should only be written, was '{item.KeyboardAcceleratorTextOverride}'");
            await CloseAll();
        }
        await ctx.InvokeButtonAsync("Count");
        ctx.ExpectText("Chosen: 1 made");
        // What was opened follows the app, and what wasn't is made as it is by then.
        await ctx.InvokeButtonAsync("Rename");
        ctx.Expect(await Ask("Row 3") is [{ Text: "Choose 3 two" }], "menu.context.filled: an opened menu should follow the app");
        await CloseAll();
        ctx.Expect(await Ask("Row 4") is [{ Text: "Choose 4 two" }], "menu.context.filled: a menu should open as the app is by then");
        await ctx.InvokePopupButtonAsync("Choose 4 two");
        await Task.Delay(300);
        ctx.ExpectText("Chosen: 4 two");
        await CloseAll();
        ctx.Expect(await Ask("Swiped") is [{ Text: "Choose swipe" }], "menu.context.filled: swipe actions should open from a right click");
        await CloseAll();
        await Ask("Empty");
        ctx.Expect(Open().Count == 0, "menu.context.filled: a menu with nothing in it shouldn't show");
        await Ask("Slides");
        ctx.Expect(Open().SelectMany(p => VisualTreeDump.Walk(p.Child)).OfType<Slider>().Any(), "menu.context.filled: a menu of views should show them");
        await CloseAll();
    }

    /// <summary>TepKeptRowsDemoView: a list or form where nothing changed is not gone through, and its rows stay as they are.</summary>
    private static async Task CheckKeptRowsAsync(HarnessContext ctx)
    {
        var rows = new[] { "Labelled", "Pushed", "In a form" };
        string Look() => string.Join("; ", rows.Select(name => ctx.Find<Button>(b => VisualTreeDump.TextOf(b) == name) is { } b
            ? $"{name} {ctx.BoundsOf(b)} {b.HorizontalAlignment} {b.HorizontalContentAlignment}" : $"no {name}"));
        var before = Look();
        ctx.Expect(!before.Contains("no "), $"list.kept-rows: all rows should be shown ({before})");
        var passes = ctx.Renderer!.RowPasses.Lists;
        await ctx.InvokeButtonAsync("Count");
        await Task.Delay(200);
        ctx.ExpectText("Count: 1");
        ctx.Expect(ctx.Renderer.RowPasses.Lists == passes, "list.kept-rows: a change beside the lists should leave their rows alone");
        ctx.Expect(Look() == before, $"list.kept-rows: the rows should stay as they are ({before} -> {Look()})");

        await ctx.InvokeButtonAsync("Stars: 0");
        await Task.Delay(200);
        ctx.ExpectText("Stars: 1");
        ctx.Expect(ctx.Renderer.RowPasses.Lists == passes + 1, "list.kept-rows: a change in a row should go through its list, and that one only");
        ctx.Expect(Look() == before, $"list.kept-rows: the other rows should stay as they are ({before} -> {Look()})");
    }

    /// <summary>TepShortSectionsDemoView: list.lazy-sections.</summary>
    private static async Task CheckShortSectionsAsync(HarnessContext ctx)
    {
        var counts = new[] { 33, 9, 2 }.Concat(Enumerable.Range(0, 17).Select(i => 1 + i % 6)).ToArray();
        List<TextBlock> Rows() => ctx.All().OfType<TextBlock>().Where(t => t.Text.StartsWith("Row ")).ToList();
        double Top(FrameworkElement e) => e.TransformToVisual(ctx.Root).TransformPoint(default).Y;
        var scroller = ctx.All().OfType<ScrollViewer>().First(s => s.ScrollableHeight > 0);
        // Every row that should be between the first and the last in view is there, one below the other.
        void ExpectWhole(string when)
        {
            var shown = Rows().Where(t => Top(t) >= 0 && Top(t) < ctx.Root.ActualHeight).OrderBy(Top).Select(t => t.Text[4..].Split('.').Select(int.Parse).ToArray()).ToList();
            ctx.Expect(shown.Count > 5, $"list.lazy-sections: {when} there should be rows in view, were {shown.Count}");
            for (var i = 1; i < shown.Count; i++)
            {
                var (a, b) = (shown[i - 1], shown[i]);
                var follows = a[0] == b[0] ? b[1] == a[1] + 1 : b[0] == a[0] + 1 && b[1] == 0 && a[1] == counts[a[0]] - 1;
                if (!follows) ctx.Expect(false, $"list.lazy-sections: {when} rows are missing between {a[0]}.{a[1]} and {b[0]}.{b[1]}");
            }
        }
        async Task ScrollTo(double offset)
        {
            scroller.ChangeView(null, offset, null, true);
            await Task.Delay(400);
        }

        var first = Rows().Count;
        ctx.Expect(first < counts.Sum() * 2 / 3, $"list.lazy-sections: far rows should wait, {first} of {counts.Sum()} were made");
        Console.WriteLine($"short sections: {first} of {counts.Sum()} rows made first");
        ExpectWhole("at first");
        // To the end at once, and back up in steps: sections above the view are then made while others are looked at.
        await ScrollTo(scroller.ScrollableHeight);
        ExpectWhole("at the end");
        while (scroller.VerticalOffset > 1)
        {
            var kept = Rows().Where(t => Top(t) >= 0).MinBy(Top)!;
            var (top, step) = (Top(kept), Math.Min(250, scroller.VerticalOffset));
            await ScrollTo(scroller.VerticalOffset - step);
            // Rows made above it don't move what is in view.
            if (scroller.VerticalOffset > 1) ctx.Expect(Math.Abs(Top(kept) - top - step) < 2, $"list.lazy-sections: '{kept.Text}' should move by {step:F0}, moved by {Top(kept) - top:F0}");
            ExpectWhole($"at {scroller.VerticalOffset:F0}");
        }
        for (var at = 0.0; at < scroller.ScrollableHeight; at += 400) await ScrollTo(at);
        await ScrollTo(scroller.ScrollableHeight);
        ctx.Expect(Rows().Count == counts.Sum(), $"list.lazy-sections: all rows should be there in the end, were {Rows().Count} of {counts.Sum()}");
        await ScrollTo(0);
    }

    /// <summary>TepPaddedFramesDemoView: layout.frame.padding.</summary>
    private static async Task CheckPaddedFramesAsync(HarnessContext ctx)
    {
        await ctx.CaptureAsync("frames");
        Windows.Foundation.Rect Box(string id) =>
            ctx.Find<FrameworkElement>(e => Microsoft.UI.Xaml.Automation.AutomationProperties.GetAutomationId(e) == id) is { } view ? ctx.BoundsOf(view) : default;
        var origin = Box("in stack");
        void At(string id, double left, double top, double width, double height)
        {
            var box = Box(id);
            ctx.Expect(Math.Abs(box.Left - origin.Left - left) <= 1.5 && Math.Abs(box.Top - origin.Top - top) <= 1.5 && Math.Abs(box.Width - width) <= 1.5 && Math.Abs(box.Height - height) <= 1.5,
                $"layout.frame.padding: '{id}' should be {width}x{height} at {left},{top}, not {box.Width:F0}x{box.Height:F0} at {box.Left - origin.Left:F0},{box.Top - origin.Top:F0}");
        }
        // The first frame starts 30 to the left of what is in it.
        At("in stack", 0, 0, 120, 60);
        At("in layers", 140, 10, 80, 40);
        At("color", 250, 10, 80, 40);
        At("in row", -20, 80, 80, 40);
        var (end, end2, wide) = (ctx.BoundsOfText("End") ?? default, ctx.BoundsOfText("End 2") ?? default, ctx.BoundsOfText("Wide enough") ?? default);
        ctx.Expect(Math.Abs(end.Left - origin.Left - 350) <= 1.5, $"layout.frame.padding: the first row's end should be at 350, not {end.Left - origin.Left:F0}");
        ctx.Expect(Math.Abs(end2.Left - origin.Left - 420) <= 1.5, $"layout.frame.padding: the second row's end should be at 420, not {end2.Left - origin.Left:F0}");
        ctx.Expect(Math.Abs(wide.Left + wide.Width / 2 - origin.Left - 180) <= 1.5, $"layout.frame.padding: the text should be in the middle of its frame, not at {wide.Left + wide.Width / 2 - origin.Left:F0}");
        // Padding after the frame is around it: these are 44, 44, 50 and 70 wide with their backgrounds.
        At("padded color", 26, 162, 40, 20);
        At("in padded stack", 83, 165, 40, 20);
        var end3 = ctx.BoundsOfText("End 3") ?? default;
        ctx.Expect(Math.Abs(end3.Left - origin.Left - 218) <= 1.5, $"layout.frame.padding: the third row's end should be at 218, not {end3.Left - origin.Left:F0}");
        var under = ctx.Find<Border>(b => b.Background is not null && b.Child is Border color && Microsoft.UI.Xaml.Automation.AutomationProperties.GetAutomationId(color) == "padded color");
        ctx.Expect(under is not null && Math.Abs(ctx.BoundsOf(under).Width - 44) <= 1.5, "layout.frame.padding: the background should show under the padding around a color");
        // decor.background.button: it is around the button, which keeps its bezel and its height.
        // That isn't the same on every Windows (30 or 32): a button without a background tells it.
        var plainHeight = ctx.Find<Button>(b => VisualTreeDump.TextOf(b) == "Add 0") is { } plain ? ctx.BoundsOf(plain).Height : 0;
        foreach (var (name, width) in new[] { ("Go", 0.0), ("Go wide", 180.0) })
        {
            var go = ctx.Find<Button>(b => VisualTreeDump.TextOf(b) == name);
            var around = go is null ? null : VisualTreeHelper.GetParent(go) as Border;
            var (inner, outer) = (go is null ? default : ctx.BoundsOf(go), around is null ? default : ctx.BoundsOf(around));
            ctx.Expect(around?.Background is not null && !Equals((go!.Background as SolidColorBrush)?.Color, (around.Background as SolidColorBrush)?.Color) &&
                Math.Abs(outer.Width - inner.Width - 20) <= 1.5 && Math.Abs(outer.Height - inner.Height - 20) <= 1.5 && Math.Abs(inner.Height - plainHeight) <= 1.5 &&
                (width == 0 ? inner.Width < 100 : Math.Abs(inner.Width - width) <= 1.5),
                $"decor.background.button: '{name}' should have the background around it (button {inner.Width:F0}x{inner.Height:F0}, background {outer.Width:F0}x{outer.Height:F0}, another button {plainHeight:F0} high)");
        }
        await ctx.InvokeButtonAsync("Add 0");
        var button = ctx.Find<Button>(b => VisualTreeDump.TextOf(b) == "Add 1");
        ctx.Expect(button is not null, "layout.frame.padding: the button should still work");
        if (button is not null)
        {
            var box = ctx.BoundsOf(button);
            ctx.Expect(Math.Abs(box.Left + box.Width / 2 - origin.Left - 350) <= 1.5 && box.Width <= 100, $"layout.frame.padding: the button should be in the middle of its frame ({box.Width:F0} wide around {box.Left + box.Width / 2 - origin.Left:F0})");
        }
    }

    /// <summary>TepStackFramesDemoView: layout.frame.stack.</summary>
    private static async Task CheckStackFramesAsync(HarnessContext ctx)
    {
        await ctx.CaptureAsync("stackframes");
        Windows.Foundation.Rect Box(string id) =>
            ctx.Find<FrameworkElement>(e => Microsoft.UI.Xaml.Automation.AutomationProperties.GetAutomationId(e) == id) is { } view ? ctx.BoundsOf(view) : default;
        var origin = Box("start");
        void At(string id, double left, double top, double width, double height)
        {
            var box = Box(id);
            ctx.Expect(Math.Abs(box.Left - origin.Left - left) <= 1.5 && Math.Abs(box.Top - origin.Top - top) <= 1.5 && Math.Abs(box.Width - width) <= 1.5 && Math.Abs(box.Height - height) <= 1.5,
                $"layout.frame.stack: '{id}' should be {width}x{height} at {left},{top}, not {box.Width:F0}x{box.Height:F0} at {box.Left - origin.Left:F0},{box.Top - origin.Top:F0}");
        }
        // The frames start at 20, 230 and 440.
        At("centered short", 80, 0, 40, 20);
        At("centered long", 80, 20, 80, 20);
        At("trailing short", 350, 0, 40, 20);
        At("trailing long", 350, 20, 80, 20);
        At("corner short", 440, 0, 40, 20);
        At("corner long", 440, 20, 80, 20);
        // The first row is 60 high, so the second starts at 70.
        At("row short", 0, 100, 20, 20);
        At("row long", 20, 100, 20, 40);
        At("filled short", 50, 70, 40, 20);
        At("filled long", 50, 90, 200, 20);
        // 390 is left of the 650 for the last one.
        At("widest short", 415, 70, 40, 20);
        At("widest long", 415, 90, 80, 20);
    }

    /// <summary>TepSpokenActionsDemoView: a11y.actions.</summary>
    private static async Task CheckSpokenActionsAsync(HarnessContext ctx)
    {
        await ctx.CaptureAsync("spokenactions");
        FrameworkElement? Named(string name) => ctx.TepElements().Concat(VisualTreeDump.Walk(ctx.Root)).OfType<FrameworkElement>()
            .FirstOrDefault(e => Microsoft.UI.Xaml.Automation.AutomationProperties.GetName(e) == name);
        async Task Press(FrameworkElement? element, string name, string expected)
        {
            var peer = element is null ? null : FrameworkElementAutomationPeer.CreatePeerForElement(element);
            if (peer?.GetPattern(PatternInterface.Invoke) is not IInvokeProvider press)
            {
                ctx.Expect(false, $"a11y.actions: '{name}' should be there to press ({peer?.GetClassName() ?? "no element"})");
                return;
            }
            press.Invoke();
            await Task.Delay(200);
            ctx.ExpectText($"Last: {expected}");
        }
        async Task Choose(FrameworkElement? element, string name, string item, string expected)
        {
            if (element is null) { ctx.Expect(false, $"a11y.actions: there is no '{name}'"); return; }
            FrameworkElementAutomationPeer.CreatePeerForElement(element).ShowContextMenu();
            await Task.Delay(400);
            var items = VisualTreeHelper.GetOpenPopupsForXamlRoot(ctx.Root.XamlRoot).Where(p => p.Child is not null)
                .SelectMany(p => VisualTreeDump.Walk(p.Child)).OfType<MenuFlyoutItem>().ToList();
            var wanted = items.FirstOrDefault(i => i.Text == item);
            ctx.Expect(wanted is not null, $"a11y.actions: the menu of '{name}' should have '{item}' (it has: {string.Join(", ", items.Select(i => i.Text))})");
            if (wanted is null) return;
            (FrameworkElementAutomationPeer.CreatePeerForElement(wanted).GetPattern(PatternInterface.Invoke) as IInvokeProvider)?.Invoke();
            await Task.Delay(300);
            ctx.ExpectText($"Last: {expected}");
        }

        // Cells that can be pressed are laid out like those that cannot.
        for (var column = 1; column < 4; column++)
        {
            if (Named($"Cell 1.{column}") is not { } plain || Named($"Cell 2.{column}") is not { } pressable) { ctx.Expect(false, $"a11y.actions: cell {column} is missing"); continue; }
            var (a, b) = (ctx.BoundsOf(plain), ctx.BoundsOf(pressable));
            ctx.Expect(Math.Abs(a.Left - b.Left) <= 1 && Math.Abs(a.Width - b.Width) <= 1 && Math.Abs(a.Height - b.Height) <= 1,
                $"a11y.actions: cell {column} should have the same place and size with an action ({b}, not {a})");
            var peer = FrameworkElementAutomationPeer.CreatePeerForElement(pressable);
            ctx.Expect(peer.GetAutomationId() == $"cell2.{column}" && peer.GetHelpText() == "Marks it", $"a11y.actions: cell {column} should keep its identifier and hint");
            ctx.Expect(peer.GetChildren() is null or { Count: 0 }, $"a11y.actions: cell {column} should be one element");
        }
        await Press(Named("Cell 2.2"), "Cell 2.2", "marked 2");
        await Choose(Named("Cell 2.3"), "Cell 2.3", "Clear", "cleared 3");
        // What stands for a text: the element around it that has its name.
        FrameworkElement? HostOf(string text) => ctx.TextBlockWith(text)?.Parent is FrameworkElement host
            && FrameworkElementAutomationPeer.CreatePeerForElement(host)?.GetName() == text ? host : null;
        await Press(HostOf("A picture"), "A picture", "text");
        await Choose(HostOf("A row"), "A row", "Archive", "archived");
        await Choose(Named("Rating"), "Rating", "Decrease", "less");
        await Choose(Named("Rating"), "Rating", "Increase", "more");
        await Press(ctx.TepElements().OfType<TepWinUI.Host.TepTapGestureHost>().FirstOrDefault(), "Open", "opened");
        var options = ctx.TepElements().OfType<Button>().FirstOrDefault();
        await Press(options, "Options", "pressed");
        await Choose(options, "Options", "Pin", "pinned");
    }

    /// <summary>TepScenePhaseDemoView: scenes.phase.</summary>
    private static async Task CheckScenePhaseAsync(HarnessContext ctx)
    {
        async Task Expect(string when, string now, string had)
        {
            await Task.Delay(700);
            ctx.Expect(ctx.TextBlockWith($"Now {now}") is not null && ctx.TextBlockWith($"Had {had}") is not null,
                $"scenes.phase: {when}, the phase should be {now} after '{had}' (it is: {string.Join(", ", ctx.TepElements().OfType<TextBlock>().Select(t => t.Text))})");
        }
        var presenter = (Microsoft.UI.Windowing.OverlappedPresenter)ctx.Window.AppWindow.Presenter;
        ctx.Expect(ctx.Find<TextBlock>(t => t.Text.StartsWith("Had active")) is not null, "scenes.phase: the views should see a window that opens become active");
        // Restoring a window puts it in front, whatever had the keyboard when the check started.
        presenter.Minimize();
        await Task.Delay(700);
        presenter.Restore(true);
        await Task.Delay(700);
        var before = ctx.Find<TextBlock>(t => t.Text.StartsWith("Had "))!.Text[4..];
        ctx.Expect(before.EndsWith("background active", StringComparison.Ordinal), $"scenes.phase: a restored window should be active (it had: {before})");
        var activated = ctx.Find<TextBlock>(t => t.Text.StartsWith("Activated "))!.Text;

        // Another window of the app takes the keyboard: nothing changes.
        var other = new Window { Content = new TextBlock { Text = "Other" } };
        other.Activate();
        await Expect("with another window of the app in front", "active", before);
        other.Close();
        await Expect("back in the window", "active", before);
        // The desktop is another program's.
        SetForegroundWindow(GetShellWindow());
        await Expect("with another program in front", "inactive", before + " inactive");
        presenter.Minimize();
        await Expect("minimized", "background", before + " inactive background");
        presenter.Restore(true);
        await Expect("restored", "active", before + " inactive background active");
        ctx.Expect(ctx.Find<TextBlock>(t => t.Text.StartsWith("Activated "))!.Text != activated, "scenes.phase: the app should be told that it became active");
    }

    [DllImport("user32.dll")]
    private static extern nint GetShellWindow();

    [DllImport("user32.dll")]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool SetForegroundWindow(nint window);

    /// <summary>TepFixedSizeDemoView: layout.fixed-size.stack.</summary>
    private static async Task CheckFixedSizeAsync(HarnessContext ctx)
    {
        await ctx.CaptureAsync("fixedsize");
        // The same three buttons, first with all the room they want and then in the narrow row.
        var all = ctx.TepElements().OfType<Button>().Where(b => b.ActualWidth > 0).Select(b => ctx.BoundsOf(b)).OrderBy(b => b.Top).ThenBy(b => b.Left).ToList();
        ctx.Expect(all.Count == 6, $"layout.fixed-size.stack: there should be 6 buttons, not {all.Count}");
        if (all.Count == 6)
        {
            for (var i = 0; i < 3; i++)
                ctx.Expect(Math.Abs(all[i].Width - all[i + 3].Width) <= 1, $"layout.fixed-size.stack: button {i + 1} should keep its width of {all[i].Width:F0} in the narrow row, not {all[i + 3].Width:F0}");
            ctx.Expect(Math.Abs(all[5].Right - all[0].Left - 280) <= 1.5, $"layout.fixed-size.stack: the last button should end at the row's end, 280, not {all[5].Right - all[0].Left:F0}");
        }
    }

    /// <summary>TepMovedDemoView: styles.background.moves.</summary>
    private static async Task CheckMovedAsync(HarnessContext ctx)
    {
        // The border that draws a text's background.
        Border? Back(string text) => ctx.TextBlockWith(text) is { } block ? VisualTreeHelper.GetParent(block) as Border : null;
        double Shown(string text)
        {
            var opacity = 1.0;
            for (DependencyObject? at = ctx.TextBlockWith(text); at is UIElement element; at = VisualTreeHelper.GetParent(at)) opacity *= element.Opacity;
            return opacity;
        }
        void Around(string text)
        {
            var inner = ctx.BoundsOfText(text) ?? default;
            var outer = Back(text) is { } back ? ctx.BoundsOf(back) : default;
            ctx.Expect(inner.Width > 0 && outer.Left <= inner.Left + 0.5 && outer.Right >= inner.Right - 0.5 && outer.Top <= inner.Top + 0.5 && outer.Bottom >= inner.Bottom - 0.5,
                $"styles.background.moves: the background of '{text}' should be around it ({outer} around {inner})");
        }

        await Task.Delay(500);
        foreach (var text in new[] { "A first label that is long", "The second label", "Third", "Moved", "Grown", "Faded" }) Around(text);
        var first = ctx.BoundsOfText("A first label that is long") ?? default;
        var second = ctx.BoundsOfText("The second label") ?? default;
        ctx.Expect(second.Top >= first.Bottom && Math.Abs(second.Left - first.Left) <= 1, $"styles.background.moves: the second label should be on a row of its own ({second} below {first})");
        ctx.Expect(Math.Abs((ctx.BoundsOfText("Moved") ?? default).Left - first.Left - 60) <= 1, "styles.background.moves: .offset should move the text once");
        ctx.Expect(Back("Faded") is { } faded && Math.Abs(faded.Opacity - 0.4) < 0.01 && Math.Abs(Shown("Faded") - 0.4) < 0.01, "styles.background.moves: the background should fade with its text");
        await ctx.CaptureAsync("moved");

        // A border, and a move, that come later.
        await ctx.InvokeButtonAsync("Change");
        await Task.Delay(500);
        Around("Later");
        ctx.Expect(Math.Abs((ctx.BoundsOfText("Later") ?? default).Left - first.Left - 80 + 6) <= 1.5 && Math.Abs(Shown("Later") - 0.5) < 0.01,
            $"styles.background.moves: a text that gets a border should move 80 and fade to half, once (at {(ctx.BoundsOfText("Later") ?? default).Left - first.Left:F0}, {Shown("Later"):F2})");
    }

    /// <summary>TepSpacerPriorityDemoView: layout.spacer.priority, sizes as measured on macOS.</summary>
    private static Task CheckSpacerPriorityAsync(HarnessContext ctx)
    {
        void Sized(string id, double width, double height)
        {
            var box = ctx.Find<FrameworkElement>(e => Microsoft.UI.Xaml.Automation.AutomationProperties.GetAutomationId(e) == id) is { } view ? ctx.BoundsOf(view) : default;
            ctx.Expect(Math.Abs(box.Width - width) <= 1.5 && Math.Abs(box.Height - height) <= 1.5,
                $"layout.spacer.priority: '{id}' should be {width}x{height}, not {box.Width:F0}x{box.Height:F0}");
        }
        Windows.Foundation.Rect Field(string placeholder) =>
            ctx.Find<TextBox>(t => t.PlaceholderText == placeholder) is { } field ? ctx.BoundsOf(field) : default;

        Sized("over spacer", 40, 100);
        Sized("over minimum", 40, 80);
        Sized("first of two", 40, 50);
        Sized("second of two", 40, 50);
        Sized("beside spacer", 100, 40);
        var whole = Field("Whole row");
        ctx.Expect(Math.Abs(whole.Width - 200) <= 1.5, $"layout.spacer.priority: a field should fill its row, not {whole.Width:F0} of 200");
        foreach (var (placeholder, end) in new[] { ("Capped", "End"), ("Capped in a stack", "Stack end") })
        {
            var field = Field(placeholder);
            var text = ctx.BoundsOfText(end) ?? default;
            ctx.Expect(Math.Abs(field.Width - 120) <= 1.5 && Math.Abs(field.Left - whole.Left) <= 1.5,
                $"layout.spacer.priority: '{placeholder}' should be 120 wide at the start of its row, not {field.Width:F0} at {field.Left - whole.Left:F0}");
            ctx.Expect(Math.Abs(text.Right - whole.Left - 300) <= 1.5, $"layout.spacer.priority: '{end}' should be at the end of its row, not at {text.Right - whole.Left:F0}");
        }
        return Task.CompletedTask;
    }

    private static async Task CheckClipboardAsync(HarnessContext ctx)
    {
        var before = await ReadClipboardAsync();
        try
        {
            // clipboard.copy: in the first window, whose session is older than its host's connection.
            await ctx.InvokeButtonAsync("Copy");
            await Task.Delay(200);
            ctx.Expect(await ReadClipboardAsync() == "From the app", "clipboard.copy: other programs should see the app's copy");

            // clipboard.local: a text for this PC only is out of the clipboard's history, and expires.
            await ctx.InvokeButtonAsync("Copy a secret");
            await WaitAsync(async () => await ReadClipboardAsync() == "Secret", 4000);
            var secret = Clipboard.GetContent();
            var text = await ReadClipboardAsync();
            ctx.Expect(text == "Secret", $"clipboard.local: it can be pasted, not '{text}'");
            foreach (var mark in new[] { "CanIncludeInClipboardHistory", "CanUploadToCloudClipboard" })
                ctx.Expect(secret.AvailableFormats.Contains(mark), $"clipboard.local: it has no {mark}: {string.Join(", ", secret.AvailableFormats)}");
            await WaitAsync(async () => await ReadClipboardAsync() is null or "", 12000);
            ctx.Expect(await ReadClipboardAsync() is null or "", "clipboard.local: it should be gone after its six seconds");

            // clipboard.paste: what another program copied, not the app's own older copy.
            using (var other = Process.Start(new ProcessStartInfo("clip.exe") { RedirectStandardInput = true, UseShellExecute = false })!)
            {
                await other.StandardInput.WriteAsync("From elsewhere");
                other.StandardInput.Close();
                await other.WaitForExitAsync();
            }
            await ctx.InvokeButtonAsync("Paste from environment");
            await ctx.ExpectSoonAsync("Environment: From elsewhere", "clipboard.paste: the environment's clipboard should paste it");
            await ctx.InvokeButtonAsync("Paste from pasteboard");
            await ctx.ExpectSoonAsync("Pasteboard: From elsewhere", "clipboard.paste: the pasteboard should paste it");
        }
        finally
        {
            // The machine's owner may be using it.
            var package = new DataPackage();
            package.SetText(before ?? "");
            Clipboard.SetContent(package);
            Clipboard.Flush();
        }

        // A slow computer takes its time for both the copy and its end.
        static async Task WaitAsync(Func<Task<bool>> isDone, int most)
        {
            for (var waited = 0; waited < most && !await isDone(); waited += 200) await Task.Delay(200);
        }

        static async Task<string?> ReadClipboardAsync()
        {
            var content = Clipboard.GetContent();
            return content.Contains(StandardDataFormats.Text) ? await content.GetTextAsync() : null;
        }
    }

    private static async Task CheckFilesAsync(HarnessContext ctx)
    {
        var folder = Directory.CreateTempSubdirectory("tepui-files-").FullName;
        string one = Path.Combine(folder, "One.txt"), two = Path.Combine(folder, "Two.txt"), saved = Path.Combine(folder, "Saved");
        File.WriteAllText(one, "first text");
        File.WriteAllText(two, "second text");
        try
        {
            // files.open: with the app's own words, over its window.
            var dialog = await OpenAsync("Open one");
            ctx.Expect(dialog.Title == "Pick a note", $"files.open: the message should be the title, not '{dialog.Title}'");
            ctx.Expect(dialog.AcceptLabel.Replace("&", "") == "Use it", $"files.open: the button should say 'Use it', not '{dialog.AcceptLabel}'");
            await dialog.AcceptAsync(one);
            await ctx.ExpectSoonAsync("Read first text", "files.open: the app should read the chosen file");

            // files.cancel: closing the dialog changes nothing, and it opens again.
            dialog = await OpenAsync("Open one");
            await dialog.CancelAsync();
            await Task.Delay(300);
            ctx.Expect(ctx.HasText("Read first text"), "files.cancel: nothing should change");

            dialog = await OpenAsync("Open many");
            await dialog.AcceptAsync($"\"{one}\" \"{two}\"");
            await ctx.ExpectSoonAsync("Chose One.txt and Two.txt", "files.many: both files should arrive");

            // files.save: a name Windows accepts, and the type's extension.
            dialog = await OpenAsync("Save");
            ctx.Expect(dialog.FileName.StartsWith("A- note", StringComparison.Ordinal), $"files.save: the suggested name should be 'A- note', not '{dialog.FileName}'");
            await dialog.AcceptAsync(saved);
            await ctx.ExpectSoonAsync("Saved Saved.txt", "files.save: the app should learn the name");
            ctx.Expect(File.Exists(saved + ".txt") && File.ReadAllText(saved + ".txt") == "Saved text", "files.save: the file should hold the text");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }

        async Task<SystemFileDialog> OpenAsync(string button)
        {
            await ctx.InvokeButtonAsync(button);
            return await SystemFileDialog.WaitAsync(WinRT.Interop.WindowNative.GetWindowHandle(ctx.Window));
        }
    }

    private static async Task CheckLongListsAsync(HarnessContext ctx)
    {
        // lists.header-view: a header given as text is like one given as a title.
        if (ctx.TextBlockWith("Header view") is { } headerView && ctx.TextBlockWith("Short section") is { } headerTitle)
        {
            ctx.Expect(Math.Abs(ctx.BoundsOf(headerView).Left - ctx.BoundsOf(headerTitle).Left) < 1,
                $"lists.header-view: should start where a title does ({ctx.BoundsOf(headerView).Left:F0} vs {ctx.BoundsOf(headerTitle).Left:F0})");
            ctx.Expect(headerView.FontWeight.Weight == headerTitle.FontWeight.Weight, "lists.header-view: should have a title's weight");
        }
        else ctx.Expect(false, "lists.header-view: both headers should show");

        ScrollViewer? ScrollerOf(string row) =>
            ctx.TextBlockWith(row) is { } text ? FindAncestor<ScrollViewer>(text, _ => true) : null;
        List<(int Row, double Top)> Visible(string prefix, ScrollViewer scroller)
        {
            var frame = ctx.BoundsOf(scroller);
            return ctx.All().OfType<TextBlock>()
                .Where(t => t.Text.StartsWith(prefix, StringComparison.Ordinal))
                .Select(t => (Row: int.Parse(t.Text[prefix.Length..]), Bounds: ctx.BoundsOf(t)))
                .Where(t => t.Bounds.Bottom > frame.Top && t.Bounds.Top < frame.Bottom)
                .Select(t => (t.Row, t.Bounds.Top))
                .OrderBy(t => t.Top)
                .ToList();
        }
        int RowsIn(string prefix, ScrollViewer scroller) => ScrollerOf(Visible(prefix, scroller).Select(r => prefix + r.Row).FirstOrDefault() ?? "") == scroller
            ? Visible(prefix, scroller).Count : 0;
        int Built(string prefix) => ctx.All().OfType<TextBlock>().Count(t => t.Text.StartsWith(prefix, StringComparison.Ordinal));
        async Task ScrollAsync(ScrollViewer scroller, double y)
        {
            scroller.ChangeView(null, y, null, disableAnimation: true);
            await Task.Delay(350);
            // Rows built for a jump can take longer on a busy machine.
            for (var i = 0; i < 30 && Math.Max(RowsIn("List row ", scroller), RowsIn("Stack row ", scroller)) <= 4; i++) await Task.Delay(100);
            // The rows of the place it left go a moment after the new ones come.
            for (var i = 0; i < 30 && Math.Max(Built("List row "), Built("Stack row ")) >= 200; i++) await Task.Delay(100);
        }
        // No gaps: consecutive rows from the top of the viewport to its bottom.
        void ExpectFilled(string prefix, ScrollViewer scroller, string where)
        {
            var rows = Visible(prefix, scroller);
            ctx.Expect(rows.Count > 4 && rows[^1].Row - rows[0].Row == rows.Count - 1 && rows[0].Top - ctx.BoundsOf(scroller).Top < 90 &&
                ctx.BoundsOf(scroller).Bottom - rows[^1].Top < 90,
                $"longlists.filled: {prefix.Trim()}s {where} should fill the viewport, got {string.Join(",", rows.Select(r => r.Row))}");
            ctx.Expect(Built(prefix) < 200, $"longlists.lazy: {where}, {Built(prefix)} {prefix.Trim()}s are built");
        }

        async Task ExpectSteadyAsync(string prefix, ScrollViewer scroller, int step)
        {
            var worst = 0.0;
            for (var i = 0; i < 14; i++)
            {
                if (scroller.VerticalOffset + step < 0) break;
                var before = Visible(prefix, scroller).ToDictionary(r => r.Row, r => r.Top);
                scroller.ChangeView(null, scroller.VerticalOffset + step, null, disableAnimation: true);
                await Task.Delay(130);
                foreach (var (row, top) in Visible(prefix, scroller))
                    if (before.TryGetValue(row, out var was)) worst = Math.Max(worst, Math.Abs(was - top - step));
            }
            ctx.Expect(worst < 3, $"longlists.steady: {prefix.Trim()}s jumped by {worst:0} while scrolling by {step}");
            ExpectFilled(prefix, scroller, $"after steps of {step}");
        }

        await Task.Delay(300);
        var shortList = ScrollerOf("Short row 0");
        ctx.Expect(shortList is { ScrollableHeight: > 100 }, "longlists.scrolls: a List taller than its space should scroll");
        // Rows, tappable or not, and section titles start at the same inset; a row reaches as far as the other edge's.
        double LeftOf(string text) => (ctx.BoundsOfText(text)?.Left ?? double.NaN) - ctx.BoundsOf(shortList!).Left;
        foreach (var text in new[] { "Short section", "Button row", "Plain row", "Short row 0" })
            ctx.Expect(Math.Abs(LeftOf(text) - 16) <= 1, $"longlists.insets: '{text}' should start 16 in, got {LeftOf(text):0.0}");
        ctx.Expect(Math.Abs(LeftOf("Inset row") - 40) <= 1, $"longlists.insets: .listRowInsets(leading: 40) gave {LeftOf("Inset row"):0.0}");
        // longlists.switch-row: a switch row is about as high as a tappable one, not a switch in a row's own room.
        if (ctx.Find<ToggleSwitch>(_ => true) is { } listSwitch && VisualTreeHelper.GetParent(listSwitch) is FrameworkElement switchRow)
        {
            var taken = switchRow.ActualHeight + switchRow.Margin.Top + switchRow.Margin.Bottom;
            ctx.Expect(taken <= 42, $"longlists.switch-row: a switch row should take 40, took {taken:0}");
            ctx.Expect(Math.Abs(LeftOf("Switch in a list") - 16) <= 1, $"longlists.switch-row: its label should start 16 in, got {LeftOf("Switch in a list"):0.0}");
        }
        else ctx.Expect(false, "longlists.switch-row: no switch in the list");
        ctx.Expect(ctx.BoundsOfText("End") is { } end && Math.Abs(ctx.BoundsOf(shortList!).Right - end.Right - 16) <= 1,
            "longlists.insets: a row's trailing content should end 16 from the edge");

        foreach (var prefix in new[] { "List row ", "Stack row " })
        {
            if (ScrollerOf(prefix + "0") is not { } scroller)
            {
                ctx.Expect(false, $"longlists: no scroller around {prefix}0");
                continue;
            }
            ExpectFilled(prefix, scroller, "at the top");
            var extent = scroller.ExtentHeight;
            await ScrollAsync(scroller, scroller.ScrollableHeight / 2);
            ExpectFilled(prefix, scroller, "after a jump to the middle");
            var middle = Visible(prefix, scroller).FirstOrDefault().Row;
            ctx.Expect(middle is > 450 and < 550, $"longlists.jump: halfway should be near row 500, got {middle}");

            // Small steps either way move every row by the step: nothing jumps as rows are replaced,
            // whether they were built before (down, then back) or not (on up from the middle).
            foreach (var step in new[] { 120, -120, -121 }) await ExpectSteadyAsync(prefix, scroller, step);
            await ScrollAsync(scroller, scroller.ScrollableHeight);
            await ScrollAsync(scroller, scroller.ScrollableHeight);
            ExpectFilled(prefix, scroller, "at the end");
            ctx.Expect(Visible(prefix, scroller).LastOrDefault().Row == 999, $"longlists.end: the last {prefix.Trim()} should be 999");
            ctx.Expect(Math.Abs(scroller.ExtentHeight - extent) < extent * 0.05, $"longlists.extent: {extent:0} became {scroller.ExtentHeight:0}");
            await ScrollAsync(scroller, 0);
            ExpectFilled(prefix, scroller, "back at the top");
            ctx.Expect(Visible(prefix, scroller).FirstOrDefault().Row == 0, $"longlists.top: the first {prefix.Trim()} should be 0");
        }

        // A focused row that scrolls out of view does not pull the list back to it.
        if (ScrollerOf("List row 0") is { } list)
        {
            if (FindAncestor<Button>(ctx.TextBlockWith("List row 2")!, _ => true) is { } row) row.Focus(FocusState.Pointer);
            // Not from where the list is: a slow machine may not have done the last step yet.
            for (var offset = 300; offset <= 3600; offset += 300)
            {
                list.ChangeView(null, offset, null, disableAnimation: true);
                await Task.Delay(100);
            }
            ctx.Expect(Math.Abs(list.VerticalOffset - 3600) < 200, $"longlists.focus: the list should stay at 3600, it is at {list.VerticalOffset:0}");
            await ctx.CaptureAsync("scrolled");
            // A row built by scrolling works; a shorter list still fills the viewport.
            var shown = Visible("List row ", list)[3].Row;
            await ctx.InvokeAsync(FindAncestor<Button>(ctx.TextBlockWith($"List row {shown}")!, _ => true)!, $"List row {shown}");
            ctx.ExpectText($"Opened: {shown}");
            await ctx.InvokeButtonAsync("Filter");
            await Task.Delay(400);
            ExpectFilled("List row ", list, "after the list became shorter");
            // Up to the top through rows not built since: the list scrolls by what they differ from the estimate.
            await ScrollAsync(list, list.ScrollableHeight);
            await ExpectSteadyAsync("List row ", list, -170);
            await ScrollAsync(list, 0);
            ctx.Expect(Visible("List row ", list).FirstOrDefault().Row == 0, "longlists.top: the first row should show at the top");
        }
    }

    /// <summary>TepScenesAndMediaDemoView: Settings, DocumentGroup, Window, MenuBarExtra, SidebarCommands, ScenePhase, MultiDatePicker, PasteButton, RenameButton, AsyncImage, PhaseAnimator/KeyframeAnimator, visualEffect/scrollTransition, ImageRenderer, Material, AssetCatalog, NativeRepresentable.</summary>
    private static async Task CheckScenesAsync(HarnessContext ctx)
    {
        ctx.ExpectText("Scenes & Media Conformance");
        ctx.Expect(ctx.Find<TextBlock>(tb => tb.Text.Contains("conformance-aux", StringComparison.Ordinal)) is not null,
            "scenes.descriptors: expected Window/Settings/DocumentGroup/MenuBarExtra summary");
        ctx.ExpectText("Async Placeholder");
        ctx.ExpectText("Phase Ready");
        ctx.ExpectText("Keyframe 100%");
        ctx.ExpectText("Visual Effect");
        ctx.ExpectText("Scroll Transition");
        ctx.ExpectText("Material Card");
        ctx.ExpectText("WinUI Native Host");

        await ctx.InvokeButtonAsync("Rename");
        ctx.ExpectText("Renamed: 1 | Pasted: none");
        ctx.ExpectText("28"); // a day of the MultiDatePicker
    }
}
