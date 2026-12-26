using System.Runtime.InteropServices;
using System.Text.Json;
using System.Text.Json.Serialization;

namespace TepWinUI.Core;

public sealed record TepWinUIHostCommand(
    [property: JsonPropertyName("action")] string Action,
    [property: JsonPropertyName("id")] string? Id = null,
    [property: JsonPropertyName("title")] string? Title = null,
    [property: JsonPropertyName("kind")] string? Kind = null,
    [property: JsonPropertyName("sessionID")] ulong? SessionId = null,
    [property: JsonPropertyName("width")] double? Width = null,
    [property: JsonPropertyName("height")] double? Height = null,
    [property: JsonPropertyName("url")] string? Url = null,
    [property: JsonPropertyName("clipboardText")] string? ClipboardText = null,
    [property: JsonPropertyName("clipboardIsLocal")] bool ClipboardIsLocal = false,
    [property: JsonPropertyName("files")] TepWinUIFileRequest? Files = null,
    [property: JsonPropertyName("window")] TepWinUIWindowState? Window = null,
    [property: JsonPropertyName("isLikeMain")] bool IsLikeMain = false
);

/// <summary>What a window lets people do, and how it is.</summary>
public sealed record TepWinUIWindowState(
    [property: JsonPropertyName("canClose")] bool CanClose = true,
    [property: JsonPropertyName("canMinimize")] bool CanMinimize = true,
    [property: JsonPropertyName("canResize")] bool CanResize = true,
    [property: JsonPropertyName("staysAboveMainWindow")] bool StaysAboveMainWindow = false,
    [property: JsonPropertyName("movesByBackground")] bool MovesByBackground = false,
    [property: JsonPropertyName("fitsContent")] bool FitsContent = false
);

public interface ITepWinUIEventSink
{
    void SendClick(ulong handle);
    /// <summary>A click on a view with a tap gesture, and where it was in the view.</summary>
    void SendTap(ulong handle, double x, double y) => SendClick(handle);
    /// <summary>Several reports of a list with a Set selection; -1 deselects all.</summary>
    void SendSelectionChanges(ulong handle, IReadOnlyList<int> indices) { }
    void SendPointerMoved(ulong handle, double x, double y) { }
    void SendBoolChanged(ulong handle, bool value);
    void SendTextChanged(ulong handle, string value);
    void SendDoubleChanged(ulong handle, double value);
    void SendSelectionChanged(ulong handle, int index);
    void SendFocusChanged(ulong handle, bool isFocused);
    void SendDrop(ulong handle, IReadOnlyList<string> items, double x = 0, double y = 0) { }
    /// <summary>A view is about to be dragged. The answer is the text to drag, or null not to.</summary>
    string? BeginDrag(string payload, double x, double y) => payload;
    void EndDrag(bool accepted) { }
    /// <summary>A session with the app's own picture of what is dragged, or 0 for the view itself. The caller ends it.</summary>
    ulong DragPreviewSession() => 0;
    void SendDropMoved(ulong handle, double x, double y) { }
    /// <summary>Whether the view under the pointer doesn't want what is dragged over it.</summary>
    bool DropIsRefused => false;
    void SendHoverChanged(ulong handle, bool isHovered) { }
    void SendLongPress(ulong handle) { }
    void SendAccessibilityAction(ulong handle, int index, bool flag) { }
    void SendKeyPress(ulong handle, string key, int modifiers = 0) { }
    void SendDrag(ulong handle, string phase, double startX, double startY, double x, double y) { }
    void SendDrag(ulong handle, string phase, double startX, double startY, double x, double y, string button, string pointerKind) { }
    void SendScrollWheel(ulong handle, double deltaX, double deltaY, double x, double y) { }
    void SendMagnification(ulong handle, string phase, double scale) { }
    void SendSizeChanged(ulong handle, double width, double height) { }
    void SendRowsNeeded(ulong handle, int first, int end) { }

    /// <summary>What is selected in a text field, in UTF-16 units. Told after the text it is in.</summary>
    void SendTextSelectionChanged(ulong handle, int start, int end) { }

    /// <summary>What a layout pass settled on, sizes and places in the window, applied before the app renders again.</summary>
    void SendLayoutChanged(IReadOnlyList<(ulong Handle, double Width, double Height)> sizes, IReadOnlyList<(ulong Handle, double X, double Y)> positions)
    {
        foreach (var (handle, width, height) in sizes) SendSizeChanged(handle, width, height);
    }
}

/// <summary>
/// Single-hop P/Invoke bridge into a Swift-compiled TepWinUI DLL (`tepui_winui_*` C-ABI).
/// Every WinUI 3 interaction sends one JSON event and receives back the minimal diff batch JSON.
/// <para>
/// Thread affinity: a bridge must be created and used on the WinUI UI thread that owns the session.
/// Calls from any other thread throw <see cref="InvalidOperationException"/>; the native library
/// would otherwise return NULL (see the threading contract in <c>tepui_winui.h</c>).
/// </para>
/// <para>
/// Load order: the Swift runtime treats whichever thread first loads the native library as its
/// main thread. Call <see cref="Preload"/> on the UI thread at startup (for example in the
/// <c>App</c> constructor) before any background work can touch the library.
/// </para>
/// </summary>
public sealed class TepWinUINativeBridge : ITepWinUIEventSink, IDisposable
{
    public const uint ExpectedAbiVersion = 1;
    private const string NativeLib = "TepApp";

    private readonly ulong _sessionId;
    private readonly TepWinUIStore _store;
    private readonly int _ownerThreadId = Environment.CurrentManagedThreadId;
    private Action? _wakeup;

    // Rooted for as long as Swift may call it.
    private static WakeupCallbackDelegate? _pinnedWakeupDelegate;
    private static readonly TepWakeups Wakeups = new(wakeAll =>
    {
        WakeupCallbackDelegate? callback = wakeAll is null ? null : _ => wakeAll();
        tepui_winui_set_wakeup_callback(callback, nint.Zero);
        _pinnedWakeupDelegate = callback;
    });
    private bool _disposed;

    private static nint _preloadedHandle;
    private static bool _resolverInstalled;

    /// <summary>Raised on the UI thread when Swift emits a host command (open/dismiss window, openURL, copyClipboard, chooseFiles).</summary>
    public event Action<TepWinUIHostCommand>? HostCommandReceived;

    [UnmanagedFunctionPointer(CallingConvention.Cdecl)]
    private delegate void WakeupCallbackDelegate(nint userdata);

    public TepWinUINativeBridge(ulong sessionId, TepWinUIStore store)
    {
        _sessionId = sessionId;
        _store = store;
    }

    /// <summary>
    /// Loads the native Tep library on the calling thread, which must be the WinUI UI thread.
    /// Pass a custom DLL name or absolute path (e.g. <c>"MyApp.dll"</c>) to redirect all
    /// <c>TepApp</c> P/Invoke calls to that library via <see cref="NativeLibrary.SetDllImportResolver"/>.
    /// Safe to call more than once; it only matters that the first load happens on the UI thread.
    /// </summary>
    public static nint Preload(string? nativeLibraryPathOrName = null)
    {
        if (_preloadedHandle != nint.Zero)
        {
            return _preloadedHandle;
        }

        var target = string.IsNullOrWhiteSpace(nativeLibraryPathOrName) ? NativeLib : nativeLibraryPathOrName;
        _preloadedHandle = NativeLibrary.Load(target, typeof(TepWinUINativeBridge).Assembly, searchPath: null);

        if (!_resolverInstalled)
        {
            _resolverInstalled = true;
            NativeLibrary.SetDllImportResolver(typeof(TepWinUINativeBridge).Assembly, (libraryName, assembly, searchPath) =>
            {
                if (libraryName == NativeLib && _preloadedHandle != nint.Zero)
                {
                    return _preloadedHandle;
                }
                return NativeLibrary.TryLoad(libraryName, assembly, searchPath, out var h) ? h : nint.Zero;
            });
        }

        return _preloadedHandle;
    }

    [DllImport(NativeLib, CallingConvention = CallingConvention.Cdecl)]
    private static extern uint tepui_winui_abi_version();

    [DllImport(NativeLib, CallingConvention = CallingConvention.Cdecl)]
    private static extern nint tepui_winui_drain_batch(ulong sessionId);

    [DllImport(NativeLib, CallingConvention = CallingConvention.Cdecl)]
    private static extern nint tepui_winui_dispatch_event(
        ulong sessionId,
        [MarshalAs(UnmanagedType.LPUTF8Str)] string eventJson
    );

    [DllImport(NativeLib, CallingConvention = CallingConvention.Cdecl)]
    private static extern void tepui_winui_set_accessibility(int settings);

    [UnmanagedFunctionPointer(CallingConvention.Cdecl)]
    private delegate void TextMeasurerDelegate(nint text);

    [DllImport(NativeLib, CallingConvention = CallingConvention.Cdecl)]
    private static extern void tepui_winui_set_text_measurer(TextMeasurerDelegate? measurer);

    [DllImport(NativeLib, CallingConvention = CallingConvention.Cdecl)]
    private static extern void tepui_winui_answer_text([MarshalAs(UnmanagedType.LPUTF8Str)] string layout);

    // Rooted for as long as Swift may call it.
    private static TextMeasurerDelegate? _pinnedTextMeasurer;

    [DllImport(NativeLib, CallingConvention = CallingConvention.Cdecl)]
    private static extern nint tepui_winui_set_color_scheme(ulong sessionId, int isDark);

    [DllImport(NativeLib, CallingConvention = CallingConvention.Cdecl)]
    private static extern nint tepui_winui_set_viewport_size(ulong sessionId, double width, double height);

    [DllImport(NativeLib, CallingConvention = CallingConvention.Cdecl)]
    private static extern nint tepui_winui_set_scene_phase(ulong sessionId, int phase);

    [DllImport(NativeLib, CallingConvention = CallingConvention.Cdecl)]
    private static extern nint tepui_winui_set_window_active(ulong sessionId, int isActive);

    [DllImport(NativeLib, CallingConvention = CallingConvention.Cdecl)]
    private static extern void tepui_winui_destroy_session(ulong sessionId);

    [DllImport(NativeLib, CallingConvention = CallingConvention.Cdecl)]
    private static extern void tepui_winui_string_free(nint ptr);

    [DllImport(NativeLib, CallingConvention = CallingConvention.Cdecl)]
    private static extern void tepui_winui_set_wakeup_callback(
        WakeupCallbackDelegate? callback,
        nint userdata
    );

    [DllImport(NativeLib, CallingConvention = CallingConvention.Cdecl)]
    private static extern void tepui_winui_enable_multi_window();

    [DllImport(NativeLib, CallingConvention = CallingConvention.Cdecl)]
    private static extern nint tepui_winui_pop_window_command();

    [DllImport(NativeLib, CallingConvention = CallingConvention.Cdecl)]
    private static extern nint tepui_winui_accent_colors();

    [DllImport(NativeLib, CallingConvention = CallingConvention.Cdecl)]
    private static extern void tepui_winui_deliver_open_url([MarshalAs(UnmanagedType.LPUTF8Str)] string url);

    /// <summary>
    /// Gives a link another program opened to the app's <c>.onOpenURL</c> views. One that arrives
    /// before any of them exists waits for the first. Call it on the UI thread, after <see cref="Preload"/>.
    /// </summary>
    public static void DeliverOpenUrl(string url)
    {
        try
        {
            tepui_winui_deliver_open_url(url);
        }
        catch (EntryPointNotFoundException)
        {
            // An older Swift library cannot take links.
        }
    }

    [DllImport(NativeLib, CallingConvention = CallingConvention.Cdecl)]
    private static extern void tepui_winui_answer_files([MarshalAs(UnmanagedType.LPUTF8Str)] string answerJson);

    [DllImport(NativeLib, CallingConvention = CallingConvention.Cdecl)]
    private static extern int tepui_winui_can_close(ulong sessionId);

    /// <summary>
    /// Whether the window can close now. If not, the app is asking about it, and a <c>close</c>
    /// command follows if the person lets the window go.
    /// </summary>
    public bool CanClose()
    {
        VerifyThread();
        return _disposed || tepui_winui_can_close(_sessionId) != 0;
    }

    [DllImport(NativeLib, CallingConvention = CallingConvention.Cdecl)]
    private static extern void tepui_winui_set_resizing(ulong sessionId, int isResizing);

    [UnmanagedFunctionPointer(CallingConvention.Cdecl)]
    private delegate void MeasureDelegate(ref double width, ref double height);

    [DllImport(NativeLib, CallingConvention = CallingConvention.Cdecl)]
    private static extern void tepui_winui_place(ulong sessionId, [In, Out] double[] values, MeasureDelegate measure);

    /// <summary>The person starts or stops resizing the window.</summary>
    public void SetResizing(bool isResizing)
    {
        if (_disposed) return;
        VerifyThread();
        tepui_winui_set_resizing(_sessionId, isResizing ? 1 : 0);
    }

    /// <summary>
    /// How large the window's scene wants it at first and where on the display its top left corner goes, each null if
    /// it doesn't say. <paramref name="frame"/> is how much larger the window is than its content, and
    /// <paramref name="measure"/> gives the size that the content takes of one that is offered; null in it means any.
    /// </summary>
    public (double? Width, double? Height, double? X, double? Y) Place(
        (double Width, double Height) size, (double Width, double Height) display,
        (double X, double Y, double Width, double Height) workArea, (double Width, double Height) frame,
        Func<double?, double?, (double Width, double Height)> measure)
    {
        if (_disposed) return default;
        VerifyThread();
        double[] values = [size.Width, size.Height, display.Width, display.Height, workArea.X, workArea.Y, workArea.Width, workArea.Height, frame.Width, frame.Height];
        void Measure(ref double width, ref double height) =>
            (width, height) = measure(width < 0 ? null : width, height < 0 ? null : height);
        tepui_winui_place(_sessionId, values, Measure);
        double? Said(int index) => double.IsFinite(values[index]) ? values[index] : null;
        return (Said(0), Said(1), Said(2), Said(3));
    }

    /// <summary>Tells the app what the person chose for a <c>chooseFiles</c> command. Call it on the UI thread.</summary>
    public static void AnswerFiles(TepWinUIFileAnswer answer) => tepui_winui_answer_files(JsonSerializer.Serialize(answer));

    /// <summary>
    /// The app's accent (its AccentColor color set) as #AARRGGBB for the light and dark themes,
    /// or null when the app has none or the Swift library predates the export.
    /// </summary>
    public static (string Light, string Dark)? AppAccentColors()
    {
        try
        {
            var json = ConsumeOwnedUtf8(tepui_winui_accent_colors());
            if (json is null) return null;
            using var doc = JsonDocument.Parse(json);
            var light = doc.RootElement.GetProperty("light").GetString();
            var dark = doc.RootElement.GetProperty("dark").GetString();
            return light is null || dark is null ? null : (light, dark);
        }
        catch (EntryPointNotFoundException)
        {
            return null;
        }
    }

    public void SyncInitialTree()
    {
        VerifyThread();
        var abi = tepui_winui_abi_version();
        if (abi != ExpectedAbiVersion)
        {
            throw new InvalidOperationException($"TepWinUI ABI mismatch: expected {ExpectedAbiVersion}, got {abi}");
        }
        DrainPending();
    }

    /// <summary>
    /// Drains pending Swift main-queue tasks (`.task`, `AsyncImage`, background `@Observable`
    /// updates) and applies any resulting widget mutations to the WinUI store.
    /// Must be called on the UI thread (typically marshaled from <see cref="RegisterWakeupCallback"/>
    /// via <c>DispatcherQueue.TryEnqueue</c>).
    /// </summary>
    public void DrainPending() => Drain("drain", tepui_winui_drain_batch);

    /// <summary>Something began or stopped moving: call <see cref="ShowFrame"/> for each frame of the display, or no more.</summary>
    public event Action<bool>? FramesWantedChanged;

    private bool _wantsFrames;

    /// <summary>Moves what is moving to where it is now.</summary>
    public void ShowFrame()
    {
        if (_wantsFrames) Drain("frame", tepui_winui_show_frame);
    }

    private void SyncFramesWanted()
    {
        var wanted = tepui_winui_wants_frames(_sessionId) != 0;
        if (wanted == _wantsFrames) return;
        _wantsFrames = wanted;
        FramesWantedChanged?.Invoke(wanted);
    }

    [DllImport(NativeLib, CallingConvention = CallingConvention.Cdecl)]
    private static extern int tepui_winui_wants_frames(ulong sessionId);

    [DllImport(NativeLib, CallingConvention = CallingConvention.Cdecl)]
    private static extern nint tepui_winui_show_frame(ulong sessionId);

    private void Drain(string what, Func<ulong, nint> batch)
    {
        if (_disposed) return;
        VerifyThread();
        var started = TimingTrace.Begin(what);
        var json = ConsumeOwnedUtf8(batch(_sessionId));
        var drained = TimingTrace.Start();
        if (json is not null)
        {
            _store.ApplyMutationBatchJson(json);
        }
        TimingTrace.Report(what, started, drained, json?.Length ?? 0);
        if (json is not null) TimingTrace.DumpLarge(json);
        DrainHostCommands();
    }

    /// <summary>
    /// Sets who says how a canvas's text is laid out, from and to JSON. Set it again when texts change in size.
    /// </summary>
    public static void SetTextMeasurer(Func<string, string?> layout)
    {
        TextMeasurerDelegate measurer = text =>
        {
            try
            {
                if (Marshal.PtrToStringUTF8(text) is { } json && layout(json) is { } answer) tepui_winui_answer_text(answer);
            }
            catch (Exception error)
            {
                // Nothing may be thrown into Swift, which estimates then.
                Console.Error.WriteLine($"[TepWinUI] A canvas's text could not be measured: {error.Message}");
            }
        };
        try
        {
            tepui_winui_set_text_measurer(measurer);
            _pinnedTextMeasurer = measurer;
        }
        catch (EntryPointNotFoundException)
        {
            // An older app library estimates.
        }
    }

    /// <summary>Tells the app what the person has set up for accessibility, also for windows that open later.</summary>
    public static void SetAccessibility(TepAccessibilitySettings settings)
    {
        try
        {
            tepui_winui_set_accessibility((int)settings);
        }
        catch (EntryPointNotFoundException)
        {
            // An older app library: its views keep the defaults.
        }
    }

    /// <summary>
    /// Syncs the host system/window theme into Swift's `@Environment(\.colorScheme)`
    /// and applies any resulting widget mutations to the WinUI store.
    /// </summary>
    public void SetColorScheme(bool isDark)
    {
        if (_disposed) return;
        VerifyThread();
        var diffJson = ConsumeOwnedUtf8(tepui_winui_set_color_scheme(_sessionId, isDark ? 1 : 0));
        if (diffJson is not null)
        {
            _store.ApplyMutationBatchJson(diffJson);
        }
        DrainHostCommands();
    }

    /// <summary>
    /// Syncs the WinUI window's viewport size into Swift's `@Environment(\.viewportSize)`
    /// and adaptive size classes, applying any resulting widget mutations.
    /// </summary>
    public void SetViewportSize(double width, double height)
    {
        if (_disposed || double.IsNaN(width) || double.IsNaN(height) || width <= 0 || height <= 0) return;
        VerifyThread();
        try
        {
            var diffJson = ConsumeOwnedUtf8(tepui_winui_set_viewport_size(_sessionId, width, height));
            if (diffJson is not null)
            {
                _store.ApplyMutationBatchJson(diffJson);
            }
            DrainHostCommands();
        }
        catch (EntryPointNotFoundException)
        {
            // Older Swift DLLs without tepui_winui_set_viewport_size gracefully ignore resize sync.
        }
    }

    /// <summary>
    /// Tells Swift's <c>@Environment(\.scenePhase)</c> whether the app is in front, and the app's
    /// delegates and lifecycle notifications along with it.
    /// </summary>
    public void SetScenePhase(TepScenePhase phase)
    {
        if (_disposed) return;
        VerifyThread();
        if (ConsumeOwnedUtf8(tepui_winui_set_scene_phase(_sessionId, (int)phase)) is { } diffJson) _store.ApplyMutationBatchJson(diffJson);
        DrainHostCommands();
    }

    /// <summary>Tells whether the window is the one that people work in.</summary>
    public void SetWindowActive(bool isActive)
    {
        if (_disposed) return;
        VerifyThread();
        if (ConsumeOwnedUtf8(tepui_winui_set_window_active(_sessionId, isActive ? 1 : 0)) is { } diffJson) _store.ApplyMutationBatchJson(diffJson);
        DrainHostCommands();
    }

    /// <summary>
    /// Enables Swift multi-window, openURL, and clipboard host commands. Call it before the first session is made: the
    /// app is told whether it can have more windows, and opens those that it starts with. After <see cref="Preload"/>.
    /// </summary>
    public static void EnableMultiWindow()
    {
        try
        {
            tepui_winui_enable_multi_window();
        }
        catch (EntryPointNotFoundException)
        {
        }
    }

    /// <summary>Drains queued Swift host commands (open/dismiss window, openURL, copyClipboard, chooseFiles).</summary>
    public void DrainHostCommands()
    {
        if (_disposed) return;
        VerifyThread();
        SyncFramesWanted();
        if (HostCommandReceived is null) return;
        try
        {
            while (true)
            {
                var cmdJson = ConsumeOwnedUtf8(tepui_winui_pop_window_command());
                if (cmdJson is null) break;
                var cmd = JsonSerializer.Deserialize<TepWinUIHostCommand>(cmdJson);
                if (cmd is not null)
                {
                    HostCommandReceived.Invoke(cmd);
                }
            }
        }
        catch (EntryPointNotFoundException)
        {
        }
    }

    /// <summary>
    /// Registers a host wake-up callback fired from a background watcher thread whenever async
    /// Swift work arrives on libdispatch's main queue. In WinUI 3, pass
    /// <c>() => DispatcherQueue.TryEnqueue(() => bridge.DrainPending())</c>.
    /// </summary>
    public void RegisterWakeupCallback(Action? onWakeup)
    {
        VerifyThread();
        if (_wakeup is not null) Wakeups.Remove(_wakeup);
        _wakeup = onWakeup;
        if (onWakeup is not null) Wakeups.Add(onWakeup);
    }

    public void SendClick(ulong handle) =>
        Dispatch(new { type = "click", handle });

    public void SendBoolChanged(ulong handle, bool value) =>
        Dispatch(new { type = "boolChanged", handle, boolValue = value });

    public void SendTextChanged(ulong handle, string value) =>
        Dispatch(new { type = "textChanged", handle, textValue = value });

    public void SendDoubleChanged(ulong handle, double value) =>
        Dispatch(new { type = "doubleChanged", handle, doubleValue = value });

    public void SendSelectionChanged(ulong handle, int index) =>
        Dispatch(new { type = "selectionChanged", handle, intValue = index });

    public void SendFocusChanged(ulong handle, bool isFocused) =>
        Dispatch(new { type = "focusChanged", handle, boolValue = isFocused });

    /// <summary>Items dropped on a .dropDestination view (text, URLs or file paths).</summary>
    public void SendDrop(ulong handle, IReadOnlyList<string> items, double x = 0, double y = 0) =>
        Dispatch(new { type = "drop", handle, textValues = items, x, y });

    public string? BeginDrag(string payload, double x, double y)
    {
        Dispatch(new { type = "dragBegan", handle = 0UL, textValue = payload, x, y });
        return ConsumeOwnedUtf8(tepui_winui_dragged_text(_sessionId));
    }

    public void EndDrag(bool accepted) => Dispatch(new { type = "dragEnded", handle = 0UL, boolValue = accepted });

    public ulong DragPreviewSession() => _disposed ? 0 : tepui_winui_drag_preview_session();

    [DllImport(NativeLib, CallingConvention = CallingConvention.Cdecl)]
    private static extern ulong tepui_winui_drag_preview_session();

    public void SendDropMoved(ulong handle, double x, double y) => Dispatch(new { type = "dropMoved", handle, x, y });

    public bool DropIsRefused => tepui_winui_drop_is_refused() != 0;

    [DllImport(NativeLib, CallingConvention = CallingConvention.Cdecl)]
    private static extern nint tepui_winui_dragged_text(ulong sessionId);

    [DllImport(NativeLib, CallingConvention = CallingConvention.Cdecl)]
    private static extern int tepui_winui_drop_is_refused();

    /// <summary>A click on a view with a tap gesture, and where it was in the view.</summary>
    public void SendTap(ulong handle, double x, double y) =>
        Dispatch(new { type = "click", handle, x, y });

    public void SendSelectionChanges(ulong handle, IReadOnlyList<int> indices) =>
        Dispatch(indices.Select(index => new { type = "selectionChanged", handle, intValue = index }).ToArray());

    /// <summary>The pointer is over an .onContinuousHover host, or a drag came over a .dropDestination.</summary>
    public void SendPointerMoved(ulong handle, double x, double y) =>
        Dispatch(new { type = "hoverChanged", handle, boolValue = true, x, y });

    public void SendHoverChanged(ulong handle, bool isHovered) =>
        Dispatch(new { type = "hoverChanged", handle, boolValue = isHovered });

    /// <summary>Long-press gesture fired on a .onLongPressGesture host.</summary>
    public void SendLongPress(ulong handle) =>
        Dispatch(new { type = "longPress", handle });

    /// <summary>A screen reader ran the action at this place in the view's list. The flag is for stepping up or forward.</summary>
    public void SendAccessibilityAction(ulong handle, int index, bool flag) =>
        Dispatch(new { type = "accessibilityAction", handle, intValue = index, boolValue = flag });

    /// <summary>Hardware key press event fired on a .onKeyPress host.</summary>
    public void SendKeyPress(ulong handle, string key, int modifiers = 0) =>
        Dispatch(new { type = "keyPress", handle, textValue = key, intValue = modifiers });

    /// <summary>Drag gesture update/end fired on a DragGesture host.</summary>
    public void SendDrag(ulong handle, string phase, double startX, double startY, double x, double y) =>
        Dispatch(new { type = "drag", handle, textValue = phase, startX, startY, x, y });

    public void SendDrag(ulong handle, string phase, double startX, double startY, double x, double y, string button, string pointerKind) =>
        Dispatch(new { type = "drag", handle, textValue = phase, startX, startY, x, y, button, pointerKind });

    public void SendScrollWheel(ulong handle, double deltaX, double deltaY, double x, double y) =>
        Dispatch(new { type = "scrollWheel", handle, deltaX, deltaY, x, y });

    /// <summary>Pinch/scale magnification gesture update/end fired on a MagnificationGesture host.</summary>
    public void SendMagnification(ulong handle, string phase, double scale) =>
        Dispatch(new { type = "magnification", handle, textValue = phase, scale });

    /// <summary>A .onGeometryChange host was laid out at a new size.</summary>
    public void SendSizeChanged(ulong handle, double width, double height) =>
        Dispatch(new { type = "sizeChanged", handle, doubleValue = width, heightValue = height });

    /// <summary>Rows of a lazily built list that should exist now, asked for through one of its placeholders.</summary>
    public void SendTextSelectionChanged(ulong handle, int start, int end) =>
        Dispatch(new { type = "textSelectionChanged", handle, intValue = start, endValue = end });

    public void SendRowsNeeded(ulong handle, int first, int end) =>
        Dispatch(new { type = "rowsNeeded", handle, intValue = first, endValue = end });

    /// <summary>
    /// The sizes and places one layout pass settled on, as one event array: the app applies them all
    /// and renders once, rather than once (and at an intermediate size) per view.
    /// </summary>
    public void SendLayoutChanged(IReadOnlyList<(ulong Handle, double Width, double Height)> sizes, IReadOnlyList<(ulong Handle, double X, double Y)> positions)
    {
        if (sizes.Count + positions.Count == 0) return;
        if (sizes.Count == 1 && positions.Count == 0)
        {
            SendSizeChanged(sizes[0].Handle, sizes[0].Width, sizes[0].Height);
            return;
        }
        Dispatch(sizes.Select(s => (object)new { type = "sizeChanged", handle = s.Handle, doubleValue = s.Width, heightValue = s.Height })
            .Concat(positions.Select(p => new { type = "positionChanged", handle = p.Handle, x = p.X, y = p.Y })).ToArray());
    }

    private void Dispatch(object payload)
    {
        if (_disposed) return;
        VerifyThread();
        var eventJson = JsonSerializer.Serialize(payload);
        var started = TimingTrace.Begin(eventJson);
        var diffJson = ConsumeOwnedUtf8(tepui_winui_dispatch_event(_sessionId, eventJson));
        var dispatched = TimingTrace.Start();
        TimingTrace.Mark($"returned {diffJson?.Length ?? 0}");
        if (diffJson is not null)
        {
            _store.ApplyMutationBatchJson(diffJson);
        }
        TimingTrace.Report(eventJson, started, dispatched, diffJson?.Length ?? 0);
        if (diffJson is not null) TimingTrace.DumpLarge(diffJson);
        DrainHostCommands();
    }

    private void VerifyThread()
    {
        if (Environment.CurrentManagedThreadId != _ownerThreadId)
        {
            throw new InvalidOperationException(
                "TepWinUINativeBridge was called off the WinUI UI thread that created it. " +
                "Marshal the call with DispatcherQueue.TryEnqueue.");
        }
    }

    private static string? ConsumeOwnedUtf8(nint ptr)
    {
        if (ptr == nint.Zero) return null;
        try
        {
            return Marshal.PtrToStringUTF8(ptr);
        }
        finally
        {
            tepui_winui_string_free(ptr);
        }
    }

    public void Dispose()
    {
        if (_disposed) return;
        VerifyThread();
        _disposed = true;
        if (_wakeup is not null)
        {
            Wakeups.Remove(_wakeup);
            _wakeup = null;
        }
        tepui_winui_destroy_session(_sessionId);
    }
}
