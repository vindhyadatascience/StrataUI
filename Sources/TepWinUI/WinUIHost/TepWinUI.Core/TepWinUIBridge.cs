using System.Runtime.InteropServices;
using System.Text.Json;

namespace TepWinUI.Core;

public interface ITepWinUIEventSink
{
    void SendClick(ulong handle);
    void SendBoolChanged(ulong handle, bool value);
    void SendTextChanged(ulong handle, string value);
    void SendDoubleChanged(ulong handle, double value);
    void SendSelectionChanged(ulong handle, int index);
    void SendFocusChanged(ulong handle, bool isFocused);
    void SendDrop(ulong handle, IReadOnlyList<string> items) { }
    void SendHoverChanged(ulong handle, bool isHovered) { }
    void SendLongPress(ulong handle) { }
    void SendKeyPress(ulong handle, string key, int modifiers = 0) { }
    void SendSizeChanged(ulong handle, double width, double height) { }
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
    private WakeupCallbackDelegate? _pinnedWakeupDelegate;
    private bool _disposed;

    [UnmanagedFunctionPointer(CallingConvention.Cdecl)]
    private delegate void WakeupCallbackDelegate(nint userdata);

    public TepWinUINativeBridge(ulong sessionId, TepWinUIStore store)
    {
        _sessionId = sessionId;
        _store = store;
    }

    /// <summary>
    /// Loads the native Tep library on the calling thread, which must be the WinUI UI thread.
    /// Safe to call more than once; it only matters that the first load happens on the UI thread.
    /// </summary>
    public static void Preload()
    {
        NativeLibrary.Load(NativeLib, typeof(TepWinUINativeBridge).Assembly, searchPath: null);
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
    private static extern nint tepui_winui_set_color_scheme(ulong sessionId, int isDark);

    [DllImport(NativeLib, CallingConvention = CallingConvention.Cdecl)]
    private static extern void tepui_winui_destroy_session(ulong sessionId);

    [DllImport(NativeLib, CallingConvention = CallingConvention.Cdecl)]
    private static extern void tepui_winui_string_free(nint ptr);

    [DllImport(NativeLib, CallingConvention = CallingConvention.Cdecl)]
    private static extern void tepui_winui_set_wakeup_callback(
        WakeupCallbackDelegate? callback,
        nint userdata
    );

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
    public void DrainPending()
    {
        if (_disposed) return;
        VerifyThread();
        var json = ConsumeOwnedUtf8(tepui_winui_drain_batch(_sessionId));
        if (json is not null)
        {
            _store.ApplyMutationBatchJson(json);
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
    }

    /// <summary>
    /// Registers a host wake-up callback fired from a background watcher thread whenever async
    /// Swift work arrives on libdispatch's main queue. In WinUI 3, pass
    /// <c>() => DispatcherQueue.TryEnqueue(() => bridge.DrainPending())</c>.
    /// </summary>
    public void RegisterWakeupCallback(Action? onWakeup)
    {
        VerifyThread();
        if (onWakeup is null)
        {
            tepui_winui_set_wakeup_callback(null, nint.Zero);
            _pinnedWakeupDelegate = null;
            return;
        }
        // Keep the delegate rooted on this instance for the lifetime of the registration.
        WakeupCallbackDelegate nativeCb = _ => onWakeup();
        _pinnedWakeupDelegate = nativeCb;
        tepui_winui_set_wakeup_callback(nativeCb, nint.Zero);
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
    public void SendDrop(ulong handle, IReadOnlyList<string> items) =>
        Dispatch(new { type = "drop", handle, textValues = items });

    /// <summary>A drag entered or left a .dropDestination view (its isTargeted binding).</summary>
    public void SendHoverChanged(ulong handle, bool isHovered) =>
        Dispatch(new { type = "hoverChanged", handle, boolValue = isHovered });

    /// <summary>Long-press gesture fired on a .onLongPressGesture host.</summary>
    public void SendLongPress(ulong handle) =>
        Dispatch(new { type = "longPress", handle });

    /// <summary>Hardware key press event fired on a .onKeyPress host.</summary>
    public void SendKeyPress(ulong handle, string key, int modifiers = 0) =>
        Dispatch(new { type = "keyPress", handle, textValue = key, intValue = modifiers });

    /// <summary>A .onGeometryChange host was laid out at a new size.</summary>
    public void SendSizeChanged(ulong handle, double width, double height) =>
        Dispatch(new { type = "sizeChanged", handle, doubleValue = width, heightValue = height });

    private void Dispatch(object payload)
    {
        if (_disposed) return;
        VerifyThread();
        var eventJson = JsonSerializer.Serialize(payload);
        var diffJson = ConsumeOwnedUtf8(tepui_winui_dispatch_event(_sessionId, eventJson));
        if (diffJson is not null)
        {
            _store.ApplyMutationBatchJson(diffJson);
        }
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
        if (_pinnedWakeupDelegate is not null)
        {
            tepui_winui_set_wakeup_callback(null, nint.Zero);
            _pinnedWakeupDelegate = null;
        }
        tepui_winui_destroy_session(_sessionId);
    }
}
