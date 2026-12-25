#if os(Windows)
import WinSDK

/// Keeps the screen, and with it the computer, on. Windows forgets this when the thread that asked ends,
/// so it is asked on the UI thread, which lasts as long as the app.
@MainActor
enum WindowsScreen {
    private static let continuous: UInt32 = 0x8000_0000, systemRequired: UInt32 = 0x1, displayRequired: UInt32 = 0x2

    static func keepOn(_ keepsOn: Bool) {
        _ = SetThreadExecutionState(EXECUTION_STATE(keepsOn ? continuous | systemRequired | displayRequired : continuous))
    }
}
#endif
