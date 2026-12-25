using System.Runtime.InteropServices;
using Microsoft.UI.Dispatching;
using TepWinUI.Core;

namespace TepWinUI.Host;

// @Environment(\.scenePhase). Every window has the phase of the app: active while a window of this
// process has the keyboard, also a file dialog, inactive while another program's has, and
// background while all its windows are minimized.
public abstract partial class TepWinUIApplication
{
    private static readonly Dictionary<TepWinUIWindow, TepScenePhase> ReportedPhases = [];
    private static readonly WinEventProc PhaseHook = (_, _, _, _, _, _, _) => QueuePhase();
    private static DispatcherQueueTimer? _phaseTimer;
    private static bool _wasActive;

    private static void FollowPhase(DispatcherQueue queue)
    {
        if (_phaseTimer is null)
        {
            _phaseTimer = queue.CreateTimer();
            // Between two windows of the app, none is in front for a moment.
            _phaseTimer.Interval = TimeSpan.FromMilliseconds(150);
            _phaseTimer.IsRepeating = false;
            _phaseTimer.Tick += (_, _) => ReportPhase();
            // Windows calls the hook on this thread, from its message loop.
            SetWinEventHook(EventSystemForeground, EventSystemForeground, 0, PhaseHook, 0, 0, 0);
            SetWinEventHook(EventSystemMinimizeStart, EventSystemMinimizeEnd, 0, PhaseHook, (uint)Environment.ProcessId, 0, 0);
        }
        ReportPhase();
    }

    private static void QueuePhase() => _phaseTimer?.Start();

    private static void ReportPhase()
    {
        SyncAccessibility(); // A screen reader can start without a word to other programs.
        // A window that is hidden is neither in front nor minimized.
        var shown = SessionWindows.Values.Select(WinRT.Interop.WindowNative.GetWindowHandle).Where(IsWindowVisible).ToList();
        TepScenePhase phase;
        if (shown.Count > 0 && shown.All(IsIconic))
        {
            phase = TepScenePhase.Background;
        }
        else
        {
            _ = GetWindowThreadProcessId(GetForegroundWindow(), out var process);
            var isActive = process == Environment.ProcessId;
            _wasActive |= isActive;
            // An app that Windows did not put in front when it started counts as active until it was.
            phase = isActive || !_wasActive ? TepScenePhase.Active : TepScenePhase.Inactive;
        }
        foreach (var closed in ReportedPhases.Keys.Except(SessionWindows.Values).ToList()) ReportedPhases.Remove(closed);
        foreach (var window in SessionWindows.Values.ToList())
        {
            if (ReportedPhases.TryGetValue(window, out var reported) && reported == phase) continue;
            ReportedPhases[window] = phase;
            window.ReportScenePhase(phase);
        }
    }

    private const uint EventSystemForeground = 0x0003, EventSystemMinimizeStart = 0x0016, EventSystemMinimizeEnd = 0x0017;

    private delegate void WinEventProc(nint hook, uint ev, nint window, int objectId, int childId, uint thread, uint time);

    [DllImport("user32.dll")]
    private static extern nint SetWinEventHook(uint first, uint last, nint module, WinEventProc callback, uint process, uint thread, uint flags);

    [DllImport("user32.dll")]
    private static extern nint GetForegroundWindow();

    [DllImport("user32.dll")]
    private static extern uint GetWindowThreadProcessId(nint window, out uint process);

    [DllImport("user32.dll")]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool IsIconic(nint window);

    [DllImport("user32.dll")]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool IsWindowVisible(nint window);
}
