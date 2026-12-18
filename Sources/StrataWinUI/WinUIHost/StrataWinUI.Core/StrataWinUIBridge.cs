using System.Runtime.InteropServices;
using System.Text.Json;

namespace StrataWinUI.Core;

public interface IStrataWinUIEventSink
{
    void SendClick(ulong handle);
    void SendBoolChanged(ulong handle, bool value);
    void SendTextChanged(ulong handle, string value);
    void SendDoubleChanged(ulong handle, double value);
    void SendSelectionChanged(ulong handle, int index);
    void SendFocusChanged(ulong handle, bool isFocused);
}

/// <summary>
/// Single-hop P/Invoke bridge into a Swift-compiled StrataWinUI DLL (`strata_winui_*` C-ABI).
/// Every WinUI 3 interaction sends one JSON event and receives back the minimal diff batch JSON.
/// </summary>
public sealed class StrataWinUINativeBridge : IStrataWinUIEventSink, IDisposable
{
    public const uint ExpectedAbiVersion = 1;
    private const string NativeLib = "StrataApp";

    private readonly ulong _sessionId;
    private readonly StrataWinUIStore _store;
    private bool _disposed;

    public StrataWinUINativeBridge(ulong sessionId, StrataWinUIStore store)
    {
        _sessionId = sessionId;
        _store = store;
    }

    [DllImport(NativeLib, CallingConvention = CallingConvention.Cdecl)]
    private static extern uint strata_winui_abi_version();

    [DllImport(NativeLib, CallingConvention = CallingConvention.Cdecl)]
    private static extern nint strata_winui_drain_batch(ulong sessionId);

    [DllImport(NativeLib, CallingConvention = CallingConvention.Cdecl)]
    private static extern nint strata_winui_dispatch_event(
        ulong sessionId,
        [MarshalAs(UnmanagedType.LPUTF8Str)] string eventJson
    );

    [DllImport(NativeLib, CallingConvention = CallingConvention.Cdecl)]
    private static extern void strata_winui_destroy_session(ulong sessionId);

    [DllImport(NativeLib, CallingConvention = CallingConvention.Cdecl)]
    private static extern void strata_winui_string_free(nint ptr);

    public void SyncInitialTree()
    {
        var abi = strata_winui_abi_version();
        if (abi != ExpectedAbiVersion)
        {
            throw new InvalidOperationException($"StrataWinUI ABI mismatch: expected {ExpectedAbiVersion}, got {abi}");
        }
        var json = ConsumeOwnedUtf8(strata_winui_drain_batch(_sessionId));
        if (json is not null)
        {
            _store.ApplyMutationBatchJson(json);
        }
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

    private void Dispatch(object payload)
    {
        if (_disposed) return;
        var eventJson = JsonSerializer.Serialize(payload);
        var diffJson = ConsumeOwnedUtf8(strata_winui_dispatch_event(_sessionId, eventJson));
        if (diffJson is not null)
        {
            _store.ApplyMutationBatchJson(diffJson);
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
            strata_winui_string_free(ptr);
        }
    }

    public void Dispose()
    {
        if (_disposed) return;
        _disposed = true;
        strata_winui_destroy_session(_sessionId);
    }
}
