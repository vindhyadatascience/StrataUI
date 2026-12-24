using System.Runtime.InteropServices;
using System.Text;

namespace TepWinUI.Harness;

/// <summary>What Windows says of this process's windows.</summary>
internal static class TepWindows
{
    public const long Frame = 0x40000, MinimizeBox = 0x20000, MaximizeBox = 0x10000;

    public static List<nint> Mine()
    {
        var windows = new List<nint>();
        EnumWindows((window, _) =>
        {
            GetWindowThreadProcessId(window, out var process);
            if (process == Environment.ProcessId && IsWindowVisible(window)) windows.Add(window);
            return true;
        }, 0);
        return windows;
    }

    public static string Title(nint window)
    {
        var text = new StringBuilder(200);
        _ = GetWindowTextW(window, text, text.Capacity);
        return text.ToString();
    }

    public static long Style(nint window) => GetWindowLongPtrW(window, -16);
    public static nint Owner(nint window) => GetWindow(window, 4);
    public static bool IsVisible(nint window) => IsWindowVisible(window);

    public static (int Width, int Height) ClientSize(nint window)
    {
        GetClientRect(window, out var rect);
        return (rect.Right - rect.Left, rect.Bottom - rect.Top);
    }

    /// <summary>On the screen, in pixels.</summary>
    public static (int Left, int Top, int Right, int Bottom) Bounds(nint window) =>
        GetWindowRect(window, out var rect) ? (rect.Left, rect.Top, rect.Right, rect.Bottom) : default;

    /// <summary>The messages of a move or resize that changes nothing.</summary>
    public static void Resize(nint window, bool sizing)
    {
        const uint WM_ENTERSIZEMOVE = 0x0231, WM_EXITSIZEMOVE = 0x0232, WM_SIZING = 0x0214;
        GetWindowRect(window, out var rect);
        SendMessageW(window, WM_ENTERSIZEMOVE, 0, ref rect);
        if (sizing) SendMessageW(window, WM_SIZING, 2, ref rect);
        SendMessageW(window, WM_EXITSIZEMOVE, 0, ref rect);
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct Rect { public int Left, Top, Right, Bottom; }

    private delegate bool EnumProc(nint window, nint data);
    [DllImport("user32.dll")] private static extern bool EnumWindows(EnumProc proc, nint data);
    [DllImport("user32.dll")] private static extern uint GetWindowThreadProcessId(nint window, out uint process);
    [DllImport("user32.dll")] private static extern bool IsWindowVisible(nint window);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] private static extern int GetWindowTextW(nint window, StringBuilder text, int count);
    [DllImport("user32.dll")] private static extern nint GetWindowLongPtrW(nint window, int index);
    [DllImport("user32.dll")] private static extern nint GetWindow(nint window, uint command);
    [DllImport("user32.dll")] private static extern bool GetClientRect(nint window, out Rect rect);
    [DllImport("user32.dll")] private static extern bool GetWindowRect(nint window, out Rect rect);
    [DllImport("user32.dll")] private static extern nint SendMessageW(nint window, uint message, nint wParam, ref Rect lParam);
}
