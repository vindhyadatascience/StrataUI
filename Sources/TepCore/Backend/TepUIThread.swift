import CTepRuntimeShims
import Dispatch
import Foundation

/// Non-trapping main-actor gate for C-ABI entry points called by a foreign host
/// (the .NET WinUI 3 host via P/Invoke, or the Android NDK JNI shim).
///
/// Why this exists: `MainActor.assumeIsolated` traps (illegal instruction, process killed with no
/// Swift message) when the current thread is not the one the Swift runtime considers "main".
/// When TepCore is loaded as a DLL/.so into a .NET or ART process, the runtime decides which
/// thread is "main" from whichever thread first loads the Swift runtime libraries, not from the
/// thread the host's UI framework runs on. A host that calls into the library from a
/// worker thread, or first loads it from one, would otherwise crash the whole process.
///
/// Swift 6 also inserts its own dynamic isolation checks inside TepCore (for example around
/// observation-tracking closures), so skipping the check only at the entry point is not enough:
/// the runtime's main thread must be the host's UI thread. This gate checks that without
/// trapping, returns `nil` when it is not, and logs a one-time diagnostic telling the host how to
/// fix its load order.
public enum TepUIThread {
    /// Whether the calling context is isolated to the main actor, as the Swift runtime itself
    /// decides (the same decision `MainActor.assumeIsolated` makes before trapping).
    ///
    /// Uses `swift_task_isCurrentExecutorWithFlags(..., MustNotAssert)`, so it never traps: it is
    /// `true` inside main-actor tasks, or outside any task on the runtime's main thread. On
    /// Windows, that thread is the one that loaded `swiftCore.dll` (`thread_is_main()` compares
    /// `GetCurrentThreadId()` with an ID captured at runtime initialization). Foundation's
    /// `Thread.isMainThread` is not a substitute there: it can disagree in both directions.
    public static var isMainActorContext: Bool {
        let executor = MainActor.sharedUnownedExecutor
        guard MemoryLayout<UnownedSerialExecutor>.size == 2 * MemoryLayout<UInt>.size else {
            return Thread.isMainThread
        }
        let words = unsafeBitCast(executor, to: (UnsafeRawPointer?, UInt).self)
        switch tepui_runtime_is_current_executor(words.0, words.1) {
        case 1: return true
        case 0: return false
        default:
            // Darwin: the runtime's main thread is pthread_main_np, which Foundation also uses.
            return Thread.isMainThread
        }
    }

    /// Runs `body` on the main actor if the calling thread is the Swift main thread.
    /// Returns `nil` (and logs once) from any other thread instead of trapping.
    ///
    /// Use this instead of `MainActor.assumeIsolated` in `@_cdecl` entry points.
    public static func withUIThread<T: Sendable>(
        _ entryPoint: StaticString = #function,
        _ body: @MainActor () -> T
    ) -> T? {
        guard isMainActorContext else {
            reportRejectedCall(entryPoint)
            return nil
        }
        return MainActor.assumeIsolated(body)
    }

    /// Drains any pending libdispatch main-queue jobs (`Task { @MainActor }`, `.task`,
    /// `AsyncImage`, background `@Observable` invalidations) on the current UI thread without
    /// blocking, and re-arms the host wake-up watcher.
    @MainActor
    public static func drainMainQueue() {
        // Touch DispatchQueue.main once so libdispatch initializes its main queue handle.
        _ = DispatchQueue.main
        renderingOnce { runWaitingTasks() }
    }

    /// Replaced by tests, which run on that queue themselves.
    @MainActor static var runWaitingTasks: () -> Void = { tepui_runtime_drain_main_queue() }

    /// Whether tasks are running whose changes are rendered together after them.
    @MainActor private(set) static var isInTurn = false
    @MainActor private static var waiting: [@MainActor () -> Void] = []

    /// Runs waiting tasks, and renders once after them, as SwiftUI does at the end of a turn of the run loop: a task that
    /// sets one state after the other must not be seen halfway.
    @MainActor
    static func renderingOnce(_ tasks: () -> Void) {
        guard !isInTurn else { return tasks() }
        isInTurn = true
        tasks()
        isInTurn = false
        renderWaiting()
    }

    /// Shows what the tasks have changed so far. Changes with another animation are an update of their own, as in SwiftUI,
    /// so this also comes before and after a `withAnimation` in a task.
    @MainActor
    static func renderWaiting() {
        let renders = waiting
        waiting = []
        for render in renders { render() }
    }

    @MainActor
    static func afterTurn(_ render: @escaping @MainActor () -> Void) { waiting.append(render) }

    /// Registers (or clears when `callback == nil`) the C-ABI wake-up callback fired from a
    /// background watcher thread whenever async work lands on Swift's main queue. A host has one,
    /// for all its windows; `addWakeup` is for hosts written in Swift.
    public static func setWakeupCallback(
        _ callback: (@convention(c) (UnsafeMutableRawPointer?) -> Void)?,
        userdata: UnsafeMutableRawPointer?
    ) {
        nonisolated(unsafe) let userdata = userdata
        if let callback {
            wakeups.setHost { callback(userdata) }
        } else {
            wakeups.setHost(nil)
        }
    }

    /// Calls `wake`, from any thread, whenever async work lands on Swift's main queue, until
    /// `removeWakeup`. It should arrange for `drainMainQueue` to run on the UI thread, and nothing else.
    public static func addWakeup(_ wake: @escaping @Sendable () -> Void) -> Int {
        wakeups.add(wake)
    }

    /// `wake` is not called any more once this returns.
    public static func removeWakeup(_ id: Int) {
        wakeups.remove(id)
    }

    /// Has every window's host collect what is waiting for it.
    public static func wakeHosts() {
        wakeups.wakeAll()
    }

    private static let wakeups = WakeupRegistry { isWanted in
        _ = DispatchQueue.main
        if isWanted {
            tepui_runtime_set_wakeup_callback({ _ in TepUIThread.wakeHosts() }, nil)
        } else {
            tepui_runtime_set_wakeup_callback(nil, nil)
        }
    }

    private static let diagnosticLock = NSLock()
    nonisolated(unsafe) private static var didReportRejection = false

    private static func reportRejectedCall(_ entryPoint: StaticString) {
        diagnosticLock.lock()
        let shouldReport = !didReportRejection
        didReportRejection = true
        diagnosticLock.unlock()
        guard shouldReport else { return }
        let message = """
        TepUI: \(entryPoint) was called from a thread the Swift runtime does not treat as the \
        main thread, so the call was ignored (returned NULL/0). Call Tep only from the UI thread, \
        and make sure the UI thread is the first thread to load the Tep library (on Windows, \
        call TepWinUINativeBridge.Preload() at startup before any background work touches it).

        """
        try? FileHandle.standardError.write(contentsOf: Data(message.utf8)) // a GUI process may have no stderr
    }
}
