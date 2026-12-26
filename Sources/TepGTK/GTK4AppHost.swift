import Foundation
import TepCore

/// The scene phase that the app's windows have together.
struct GTK4ScenePhaseTracker {
    /// Until a window has had the focus, the app is taken to be in front: some displays have no
    /// window manager to give it.
    private(set) var phase = ScenePhase.active
    private(set) var wasActive = false

    mutating func update(_ windows: [(isActive: Bool, isSuspended: Bool)]) -> ScenePhase {
        if windows.contains(where: \.isActive) {
            wasActive = true
            phase = .active
        } else if !windows.isEmpty, windows.allSatisfy(\.isSuspended) {
            phase = .background
        } else if wasActive || phase == .background {
            phase = .inactive
        }
        return phase
    }
}

#if os(Linux) && canImport(CGTK4Adwaita)
import CGTK4Adwaita

private final class GTKActivationBox {
    let activate: @MainActor () -> Void
    let openURI: @MainActor (String) -> Void
    init(
        activate: @escaping @MainActor () -> Void,
        openURI: @escaping @MainActor (String) -> Void
    ) {
        self.activate = activate
        self.openURI = openURI
    }
}

private final class GTKWindowZoomBox {
    weak var backend: GTK4AdwaitaBackend?
    init(_ backend: GTK4AdwaitaBackend) { self.backend = backend }
}

@MainActor
private final class GTK4AuxiliaryWindowSession {
    let window: UnsafeMutablePointer<GtkWidget>
    let backend: GTK4AdwaitaBackend
    let reconciler: Reconciler
    let themeObserver: GTK4ColorSchemeObserver
    let wakeupBridge: GTK4MainQueueBridge
    let zoomBox: Unmanaged<GTKWindowZoomBox>
    let hostWindow: TepHostWindow
    let isDocument: Bool
    /// Whether the app goes on for it when the main window is closed: not for settings and tools.
    let keepsAppRunning: Bool
    let onDidClose: @MainActor () -> Void

    init(
        window: UnsafeMutablePointer<GtkWidget>,
        backend: GTK4AdwaitaBackend,
        reconciler: Reconciler,
        themeObserver: GTK4ColorSchemeObserver,
        wakeupBridge: GTK4MainQueueBridge,
        zoomBox: Unmanaged<GTKWindowZoomBox>,
        hostWindow: TepHostWindow,
        isDocument: Bool,
        keepsAppRunning: Bool,
        onDidClose: @escaping @MainActor () -> Void
    ) {
        self.window = window
        self.backend = backend
        self.reconciler = reconciler
        self.themeObserver = themeObserver
        self.wakeupBridge = wakeupBridge
        self.zoomBox = zoomBox
        self.hostWindow = hostWindow
        self.isDocument = isDocument
        self.keepsAppRunning = keepsAppRunning
        self.onDidClose = onDidClose
    }

    func close() {
        tearDown()
        tepui_window_close(window)
        onDidClose()
    }

    /// For a window that is closing already.
    func tearDown() {
        hostWindow.didClose()
        tepui_detach_capture_key_controller(window)
        zoomBox.release()
        wakeupBridge.stop()
        themeObserver.stop()
        backend.onTextZoomChanged = nil
        backend.onRootChanged = nil
        reconciler.unmount()
    }
}

/// What a window's host does when it closes and when it gets another size.
@MainActor
private final class GTK4WindowEvents {
    /// Whether the window can close.
    var onClose: () -> Bool = { true }
    var onResize: (CGSize) -> Void = { _ in }
    var onPhase: () -> Void = {}

    static func connect(to window: UnsafeMutablePointer<GtkWidget>?) -> GTK4WindowEvents {
        let events = GTK4WindowEvents()
        tepui_window_connect_events(
            window, Unmanaged.passRetained(events).toOpaque(),
            { raw in
                guard let raw else { return 1 }
                let events = Unmanaged<GTK4WindowEvents>.fromOpaque(raw).takeUnretainedValue()
                return MainActor.assumeIsolated { events.onClose() } ? 1 : 0
            },
            { raw, width, height in
                guard let raw else { return }
                let events = Unmanaged<GTK4WindowEvents>.fromOpaque(raw).takeUnretainedValue()
                MainActor.assumeIsolated { events.onResize(CGSize(width: Int(width), height: Int(height))) }
            },
            { raw in
                guard let raw else { return }
                let events = Unmanaged<GTK4WindowEvents>.fromOpaque(raw).takeUnretainedValue()
                MainActor.assumeIsolated { events.onPhase() }
            },
            { raw in
                guard let raw else { return }
                Unmanaged<GTK4WindowEvents>.fromOpaque(raw).release()
            }
        )
        return events
    }
}

@MainActor
private final class GTK4AuxiliaryWindowStore {
    var sessions: [String: GTK4AuxiliaryWindowSession] = [:]
    var documents: [GTK4AuxiliaryWindowSession] { sessions.values.filter(\.isDocument) }
    /// Those that keep the app going without its main window, or with one that ends the app.
    func keepingAppRunning(endsApp: Bool) -> [GTK4AuxiliaryWindowSession] {
        endsApp ? documents : sessions.values.filter { $0.isDocument || $0.keepsAppRunning }
    }
    init() {}
}

/// Does for a window what its scene and the views in it want.
@MainActor
private final class GTK4WindowManners {
    let window: UnsafeMutablePointer<GtkWidget>
    private var traits = TepWindowTraits()
    /// Whether the window has the size of its content.
    var fitsContent = false
    var canFullScreen: Bool { traits.canEnterFullScreen }

    /// `main` is what it can stay above.
    init(_ window: UnsafeMutablePointer<GtkWidget>, of host: TepHostWindow, main: @escaping @MainActor () -> UnsafeMutablePointer<GtkWidget>?) {
        self.window = window
        host.setFitsContent = { [weak self] in self?.fitsContent = $0 }
        host.setHidden = { hidden in
            if hidden { gtk_widget_set_visible(window, 0) } else { tepui_window_present(window) }
        }
        host.onTraitsChange = { [weak self] traits in
            guard let self else { return }
            self.traits = traits
            tepui_window_set_allows(window, traits.canClose ? 1 : 0, traits.canMinimize ? 1 : 0)
            tepui_window_set_above(window, traits.staysAboveMainWindow ? main() : nil)
            tepui_window_set_moves_by_background(window, traits.movesByBackground ? 1 : 0)
            tepui_window_set_resizable(window, traits.canResize ? 1 : 0)
        }
    }

    func contentChanged(stretches: Bool) {
        tepui_window_set_resizable(window, traits.canResize && (!fitsContent || stretches) ? 1 : 0)
    }

    /// Before the window is first shown.
    func place(_ host: TepHostWindow, default size: CGSize) {
        var width: Int32 = 1280, height: Int32 = 800
        tepui_display_size(&width, &height)
        let bounds = CGRect(x: 0, y: 0, width: Int(width), height: Int(height))
        let placed = host.placedSize(default: size, display: DisplayProxy(bounds: bounds, visibleRect: bounds)) { [window] proposal in
            func whole(_ length: CGFloat?) -> Int32 { length.map { $0.isFinite ? Int32(clamping: Int($0)) : .max } ?? -1 }
            var width = whole(proposal.width), height = whole(proposal.height)
            tepui_window_measure(window, &width, &height)
            return CGSize(width: Int(width), height: Int(height))
        }
        guard let placed else { return }
        tepui_window_set_default_size(
            window, Int32(max(1, min(placed.width, bounds.width))), Int32(max(1, min(placed.height, bounds.height)))
        )
    }
}

/// Observes `AdwStyleManager`'s `notify::dark` signal and forwards live GNOME / XDG Desktop
/// Portal dark-mode changes into a `TepCore.Reconciler`, with what is set up for accessibility.
@MainActor
public final class GTK4ColorSchemeObserver {
    private final class Box {
        weak var reconciler: Reconciler?
        init(_ reconciler: Reconciler) { self.reconciler = reconciler }
    }

    private nonisolated(unsafe) var handlerID: UInt = 0
    private nonisolated(unsafe) var retainedBox: Unmanaged<Box>?
    private nonisolated(unsafe) var accessibility: UnsafeMutableRawPointer?

    public init(reconciler: Reconciler) {
        let initialDark = tepui_adw_style_manager_get_dark() != 0
        reconciler.setColorScheme(initialDark ? .dark : .light)

        let box = Box(reconciler)
        let retained = Unmanaged.passRetained(box)
        self.retainedBox = retained
        self.handlerID = UInt(tepui_adw_style_manager_connect_dark({ raw, isDark in
            guard let raw else { return }
            let box = Unmanaged<Box>.fromOpaque(raw).takeUnretainedValue()
            let dark = isDark != 0
            MainActor.assumeIsolated {
                box.reconciler?.setColorScheme(dark ? .dark : .light)
            }
        }, retained.toOpaque()))
        self.accessibility = tepui_accessibility_watch_new({ raw, settings in
            guard let raw else { return }
            let box = Unmanaged<Box>.fromOpaque(raw).takeUnretainedValue()
            MainActor.assumeIsolated { box.reconciler?.setAccessibility(AccessibilitySettings(rawValue: settings)) }
        }, retained.toOpaque())
    }

    public func stop() {
        tepui_accessibility_unwatch(accessibility)
        accessibility = nil
        if handlerID != 0 {
            tepui_adw_style_manager_disconnect(gulong(handlerID))
            handlerID = 0
        }
        if let retained = retainedBox {
            retained.release()
            retainedBox = nil
        }
    }

    deinit {
        tepui_accessibility_unwatch(accessibility)
        if handlerID != 0 {
            tepui_adw_style_manager_disconnect(gulong(handlerID))
            handlerID = 0
        }
        if let retained = retainedBox {
            retained.release()
            retainedBox = nil
        }
    }

    /// Forces libadwaita color scheme (`-1` light, `1` dark, `0` system default) for live tests.
    public static func setAdwaitaColorSchemeOverride(_ mode: Int32) {
        tepui_adw_style_manager_set_color_scheme(mode)
    }
}

/// Event-driven bridge between Swift's `libdispatch` main queue and GLib's `GMainLoop`.
///
/// Whenever async Swift work (`.task`, `AsyncImage`, `Task { @MainActor in ... }`) lands on
/// `libdispatch`'s main queue while GLib owns the OS main thread, the background `eventfd`
/// watcher invokes `tepui_schedule_idle` (`g_idle_add`) to wake GLib with zero polling and
/// drain the main queue + flush reconciled GTK widgets on the GTK main thread.
@MainActor
public final class GTK4MainQueueBridge {
    private final class Box: @unchecked Sendable {
        weak var reconciler: Reconciler?
        var stopped = false
        init(_ reconciler: Reconciler) { self.reconciler = reconciler }
    }

    private let box: Box
    private nonisolated(unsafe) var wakeup: Int?

    public init(reconciler: Reconciler) {
        let box = Box(reconciler)
        self.box = box
        wakeup = TepUIThread.addWakeup { Self.scheduleFlush(of: box) }
    }

    /// Schedules a single GLib idle drain/flush pass (useful for tests pumping `GMainContext`).
    public func scheduleIdleFlush() {
        Self.scheduleFlush(of: box)
    }

    private nonisolated static func scheduleFlush(of box: Box) {
        _ = tepui_schedule_idle({ idleRaw in
            guard let idleRaw else { return }
            let idleBox = Unmanaged<Box>.fromOpaque(idleRaw).takeRetainedValue()
            MainActor.assumeIsolated {
                guard !idleBox.stopped else { return }
                TepUIThread.drainMainQueue()
                idleBox.reconciler?.flushIfNeeded()
            }
        }, Unmanaged.passRetained(box).toOpaque())
    }

    /// Pumps all currently queued GLib main-context idle/event sources without blocking.
    public static func iteratePendingMainLoopEvents() {
        tepui_glib_iterate_pending()
    }

    public func stop() {
        box.stopped = true
        if let wakeup { TepUIThread.removeWakeup(wakeup) }
        wakeup = nil
    }

    deinit {
        box.stopped = true
        if let wakeup { TepUIThread.removeWakeup(wakeup) }
    }
}
#endif

/// Native Linux desktop application host built on `AdwApplication` + `AdwApplicationWindow`.
///
/// Mounts any `TepCore.View` (including `TepAdaptive.AdaptiveShell`) into a real
/// GNOME / libadwaita window and runs the GLib event loop.
@MainActor
public final class GTK4AppHost {
    public let applicationID: String
    public let title: String
    public let defaultWidth: Int
    public let defaultHeight: Int
    #if os(Linux) && canImport(CGTK4Adwaita)
    private var mainBackend: GTK4AdwaitaBackend?
    private var otherWindows: GTK4AuxiliaryWindowStore?
    private var mainWindow: UnsafeMutablePointer<GtkWidget>?

    /// How a window is now.
    public struct WindowState: Equatable, Sendable {
        public var isVisible: Bool
        public var canResize: Bool
        /// Whether its buttons for this work. Nil without the button, as on desktops that show none.
        public var canClose: Bool?
        public var canMinimize: Bool?
        public var isAboveMain: Bool
        public var width: Int
        public var height: Int
    }

    /// Of the windows there are, by ID. The main one is "". For tests.
    public var windowStates: [String: WindowState] {
        var windows = otherWindows?.sessions.mapValues(\.window) ?? [:]
        windows[""] = mainWindow
        return windows.mapValues { window in
            func allows(_ action: String) -> Bool? {
                let answer = tepui_window_allows_action(window, action)
                return answer < 0 ? nil : answer != 0
            }
            return WindowState(
                isVisible: gtk_widget_get_visible(window) != 0,
                canResize: tepui_window_is_resizable(window) != 0,
                canClose: allows("window.close"), canMinimize: allows("window.minimize"),
                isAboveMain: tepui_window_is_above(window, mainWindow) != 0,
                width: Int(gtk_widget_get_width(window)), height: Int(gtk_widget_get_height(window))
            )
        }
    }

    /// Closes a window as its button does. For tests.
    public func pressClose(_ id: String) {
        if let window = id.isEmpty ? mainWindow : otherWindows?.sessions[id]?.window { tepui_window_press_close(window) }
    }
    /// Of the windows there are, the main one first. For tests.
    public var backends: [GTK4AdwaitaBackend] {
        [mainBackend].compactMap { $0 } + (otherWindows.map { $0.sessions.sorted { $0.key < $1.key }.map(\.value.backend) } ?? [])
    }
    #endif

    public init(
        applicationID: String = "dev.tepui.app",
        title: String = "TepUI",
        defaultWidth: Int = 960,
        defaultHeight: Int = 640
    ) {
        self.applicationID = applicationID
        self.title = title
        self.defaultWidth = defaultWidth
        self.defaultHeight = defaultHeight
    }

    /// What the desktop knows this app by. Starting an app whose ID is running brings that one
    /// forward instead, so no two apps may share it: the ID its package gives it, or one from the
    /// executable's name.
    public static func defaultApplicationID(
        environment: [String: String] = ProcessInfo.processInfo.environment,
        bundleID: String? = Bundle.main.bundleIdentifier,
        executable: String = CommandLine.arguments.first ?? ""
    ) -> String {
        for id in [environment["TEPUI_APP_ID"], environment["FLATPAK_ID"], bundleID] {
            if let id, !id.isEmpty { return id }
        }
        let name = executable.split(separator: "/").last.map(String.init) ?? ""
        var element = String(name.map { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_") ? $0 : "_" })
        if element.first?.isNumber ?? true { element = "_" + element }
        return "dev.tepui." + element
    }

    /// What a window keeps in `@SceneStorage`, also between launches: a file for each window of the
    /// app, in the folder that the desktop has for the state of apps.
    static func sceneStorage(
        applicationID: String,
        window: String,
        environment: [String: String] = ProcessInfo.processInfo.environment
    ) -> FilePreferencesStore {
        // As the XDG specification has it, a path that isn't absolute doesn't count.
        let state = environment["XDG_STATE_HOME"].flatMap { $0.hasPrefix("/") ? URL(fileURLWithPath: $0) : nil }
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent(".local/state")
        let name = window.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? "window"
        return FilePreferencesStore(fileURL: state.appendingPathComponent("\(applicationID)/scenes/\(name).json"))
    }

    /// Extracts `argv[0]` plus any positional URI arguments (`scheme://...` or RFC 8252
    /// `reverse.dns.scheme:/...`) suitable for forwarding into `GApplication`
    /// (`G_APPLICATION_HANDLES_OPEN`) without confusing GLib with app-specific CLI flags.
    public static func filterOpenURIArguments(_ arguments: [String]) -> [String] {
        guard let program = arguments.first else { return [] }
        var filtered: [String] = [program]
        for arg in arguments.dropFirst() {
            guard !arg.hasPrefix("-"), isURIWithScheme(arg) else { continue }
            filtered.append(arg)
        }
        return filtered
    }

    private static func isURIWithScheme(_ candidate: String) -> Bool {
        guard let range = candidate.range(of: ":/") else { return false }
        let scheme = candidate[..<range.lowerBound]
        guard scheme.utf8.count >= 2,
              let first = scheme.utf8.first,
              (first >= 65 && first <= 90) || (first >= 97 && first <= 122) else {
            return false
        }
        return scheme.utf8.allSatisfy { b in
            (b >= 65 && b <= 90) || (b >= 97 && b <= 122)
                || (b >= 48 && b <= 57) || b == 43 || b == 45 || b == 46
        }
    }

    #if os(Linux) && canImport(CGTK4Adwaita)
    /// Runs the native `AdwApplication` loop and presents `rootView` inside an `AdwApplicationWindow`.
    @discardableResult
    public func run<Root: View>(
        arguments: [String] = CommandLine.arguments,
        @ViewBuilder rootView: @escaping @MainActor () -> Root
    ) -> Int32 {
        guard let app = tepui_adw_app_new(applicationID) else {
            return 1
        }

        var retainedReconciler: Reconciler?
        var retainedBackend: GTK4AdwaitaBackend?
        var retainedThemeObserver: GTK4ColorSchemeObserver?
        var retainedWakeupBridge: GTK4MainQueueBridge?
        var retainedWindow: UnsafeMutablePointer<GtkWidget>?
        var retainedZoomBox: Unmanaged<GTKWindowZoomBox>?

        var mainHostWindow: TepHostWindow?
        // Closed by the person, but still needed: other documents are open, and the app is in it.
        var isMainWindowHidden = false
        var closesWithoutAsking = false
        /// The app's delegate has agreed.
        var mayQuit = false

        let auxiliaryWindows = GTK4AuxiliaryWindowStore()
        otherWindows = auxiliaryWindows
        // The window bridge's frame follows the main window; that is not a request to resize it.
        var isReportingSize = false

        var phases = GTK4ScenePhaseTracker()
        let setPhase: @MainActor (ScenePhase) -> Void = { phase in
            for reconciler in [retainedReconciler].compactMap({ $0 }) + auxiliaryWindows.sessions.values.map(\.reconciler) {
                reconciler.setScenePhase(phase)
            }
        }
        let updatePhase: @MainActor () -> Void = {
            guard let retainedWindow else { return }
            setPhase(phases.update(((isMainWindowHidden ? [] : [retainedWindow]) + auxiliaryWindows.sessions.values.map(\.window)).map {
                (tepui_window_is_active($0) != 0, tepui_window_is_suspended($0) != 0)
            }))
            guard phases.wasActive else { return }
            retainedReconciler?.setWindowActive(tepui_window_is_active(retainedWindow) != 0)
            for session in auxiliaryWindows.sessions.values {
                session.reconciler.setWindowActive(tepui_window_is_active(session.window) != 0)
            }
        }
        let tearDownMainWindow: @MainActor () -> Void = {
            guard let window = retainedWindow else { return }
            setPhase(.background)
            TepAppLifecycle.shared.willTerminate()
            retainedWindow = nil
            self.mainWindow = nil
            let sessions = auxiliaryWindows.sessions.values
            auxiliaryWindows.sessions.removeAll()
            for session in sessions { session.close() }
            mainHostWindow?.didClose()
            mainHostWindow = nil
            NSApplication.shared.onTerminate = nil
            TepPlatformScreen.onKeepsOnChanged?(false)
            TepPlatformScreen.onKeepsOnChanged = nil
            TepPlatformURLOpener.handler = nil
            TepPlatformSounds.perform = nil
            TepPlatformWindowManager.shared.reset()
            TepPlatformWindowBridge.shared.reset()
            tepui_detach_capture_key_controller(window)
            retainedZoomBox?.release()
            retainedZoomBox = nil
            retainedBackend?.onTextZoomChanged = nil
            retainedBackend?.onRootChanged = nil
            retainedWakeupBridge?.stop()
            retainedThemeObserver?.stop()
            retainedReconciler?.unmount()
            retainedReconciler = nil
            retainedBackend = nil
            self.mainBackend = nil
            retainedWakeupBridge = nil
            retainedThemeObserver = nil
        }

        let ensureWindowPresented: @MainActor () -> Void = {
            if let existing = retainedWindow {
                if isMainWindowHidden {
                    isMainWindowHidden = false
                    closesWithoutAsking = false
                    mainHostWindow?.startOver()
                    retainedReconciler?.flushIfNeeded()
                }
                tepui_window_present(existing)
                return
            }
            _ = tepui_gtk_init_headless_safe()
            if let schemeEnv = ProcessInfo.processInfo.environment["TEPUI_GTK_COLOR_SCHEME"]?.lowercased() {
                if schemeEnv == "dark" {
                    tepui_adw_style_manager_set_color_scheme(1)
                } else if schemeEnv == "light" {
                    tepui_adw_style_manager_set_color_scheme(-1)
                }
            }
            let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
            backend.managesWindowChrome = true
            let window = tepui_adw_window_new(app, self.title, Int32(self.defaultWidth), Int32(self.defaultHeight))
            var initialEnv = EnvironmentValues()
            initialEnv.colorScheme = tepui_adw_style_manager_get_dark() != 0 ? .dark : .light
            initialEnv.viewportSize = CGSize(width: Double(self.defaultWidth), height: Double(self.defaultHeight))
            initialEnv.horizontalSizeClass = self.defaultWidth >= 600 ? .regular : .compact
            initialEnv.verticalSizeClass = self.defaultHeight >= 500 ? .regular : .compact
            let clipboard = GTK4Clipboard()
            clipboard.connectPasteboards()
            initialEnv.clipboard = clipboard
            initialEnv.sceneStorageStore = Self.sceneStorage(applicationID: self.applicationID, window: "main")
            initialEnv.fileDialogHandler = GTK4FileDialogHandler(parentWindow: window)
            var mainTitle = self.title
            let hostWindow = TepHostWindow(
                setTitle: { mainTitle = $0; tepui_window_set_title(window, $0) },
                present: { tepui_window_present(window) }
            )
            mainHostWindow = hostWindow
            initialEnv.hostWindow = hostWindow
            let manners = window.map { GTK4WindowManners($0, of: hostWindow, main: { nil }) }
            hostWindow.close = { withoutAsking in
                if withoutAsking { closesWithoutAsking = true }
                tepui_window_close(window)
            }
            TepPlatformSounds.perform = { GTK4Sounds.perform($0) }
            TepPlatformURLOpener.handler = { url in
                url.absoluteString.withCString { cURI in
                    tepui_gtk_open_uri(window, cURI)
                }
                return true
            }

            TepPlatformWindowBridge.shared.title = self.title
            TepPlatformWindowBridge.shared.frame = CGRect(
                x: 0,
                y: 0,
                width: CGFloat(self.defaultWidth),
                height: CGFloat(self.defaultHeight)
            )
            TepPlatformWindowBridge.shared.onTitleChanged = { newTitle in
                mainTitle = newTitle
                tepui_window_set_title(window, newTitle)
            }
            TepPlatformWindowBridge.shared.onFrameChanged = { newFrame in
                guard !isReportingSize else { return }
                tepui_window_set_default_size(
                    window,
                    Int32(max(1, newFrame.size.width)),
                    Int32(max(1, newFrame.size.height))
                )
            }
            TepPlatformWindowBridge.shared.onCloseRequested = {
                tepui_window_close(window)
            }
            TepPlatformWindowBridge.shared.onToggleFullScreenRequested = {
                guard manners?.canFullScreen ?? true || tepui_window_is_full_screen(window) != 0 else { return }
                tepui_window_toggle_fullscreen(window)
            }

            TepPlatformWindowManager.shared.onOpenWindow = { request in
                if let existing = auxiliaryWindows.sessions[request.id] {
                    tepui_window_present(existing.window)
                    return true
                }
                let auxWidth = Int32(request.defaultWidth ?? 640)
                let auxHeight = Int32(request.defaultHeight ?? 480)
                guard let auxWin = tepui_adw_window_new(app, request.title, auxWidth, auxHeight) else {
                    return false
                }
                let auxBackend = GTK4AdwaitaBackend(enableLiveDisplay: true)
                auxBackend.managesWindowChrome = true
                var auxEnv = initialEnv
                auxEnv.fileDialogHandler = GTK4FileDialogHandler(parentWindow: auxWin)
                let isDocument = request.kind == TepWindowOpenRequest.documentKind
                // Documents have no window of their own that would be the same one next time.
                auxEnv.sceneStorageStore = isDocument
                    ? InMemoryPreferencesStore()
                    : Self.sceneStorage(applicationID: self.applicationID, window: "window " + request.id)
                var auxTitle = request.title
                let auxHostWindow = TepHostWindow(
                    setTitle: { auxTitle = $0; tepui_window_set_title(auxWin, $0) },
                    present: { tepui_window_present(auxWin) }
                )
                auxEnv.hostWindow = auxHostWindow
                let auxManners = GTK4WindowManners(auxWin, of: auxHostWindow, main: { retainedWindow })
                auxEnv.viewportSize = CGSize(width: Double(auxWidth), height: Double(auxHeight))
                auxEnv.horizontalSizeClass = auxWidth >= 600 ? .regular : .compact
                auxEnv.verticalSizeClass = auxHeight >= 500 ? .regular : .compact
                auxEnv.scenePhase = phases.phase
                let auxReconciler = Reconciler(backend: auxBackend, environment: auxEnv)
                auxBackend.onTextZoomChanged = { [weak auxReconciler] _, dtSize in
                    auxReconciler?.setDynamicTypeSize(dtSize)
                }
                let auxZoomBox = Unmanaged.passRetained(GTKWindowZoomBox(auxBackend))
                GTK4AdwaitaBackend.watchModifierKeys(in: auxWin)
                tepui_attach_capture_key_controller(auxWin, { raw, keyval, state in
                    guard let raw else { return 0 }
                    let box = Unmanaged<GTKWindowZoomBox>.fromOpaque(raw).takeUnretainedValue()
                    return MainActor.assumeIsolated {
                        box.backend?.handleWindowZoomKeyPress(keyval: keyval, state: state) == true ? 1 : 0
                    }
                }, auxZoomBox.toOpaque())
                auxBackend.onRootChanged = { rootPtr in
                    let rootKind = auxBackend.currentRoot.flatMap { auxBackend.descriptor(for: $0)?.kind }
                    let hasOwnHeader = (rootKind == .navigationStack || rootKind == .navigationSplitView)
                    auxTitle.withCString { cTitle in
                        tepui_adw_window_set_managed_content(auxWin, cTitle, rootPtr, hasOwnHeader ? 1 : 0)
                    }
                    auxManners.contentChanged(stretches: auxBackend.contentStretches)
                }
                let auxWakeup = GTK4MainQueueBridge(reconciler: auxReconciler)
                auxReconciler.mount(request.makeRootView())
                let auxTheme = GTK4ColorSchemeObserver(reconciler: auxReconciler)
                let events = GTK4WindowEvents.connect(to: auxWin)
                var hasAsked = false
                events.onClose = {
                    guard let session = auxiliaryWindows.sessions[request.id], session.window == auxWin else { return true }
                    guard hasAsked || auxHostWindow.canClose(orLater: {
                        hasAsked = true
                        // Not while the answer is still being handled.
                        Task { @MainActor in
                            if auxiliaryWindows.sessions[request.id]?.window == auxWin { tepui_window_close(auxWin) }
                        }
                    }) else { return false }
                    auxiliaryWindows.sessions[request.id] = nil
                    session.tearDown()
                    session.onDidClose()
                    if isMainWindowHidden, auxiliaryWindows.keepingAppRunning(endsApp: hostWindow.endsApp).isEmpty {
                        Task { @MainActor in
                            if isMainWindowHidden, let retainedWindow { tepui_window_close(retainedWindow) }
                        }
                    }
                    return true
                }
                events.onPhase = updatePhase
                events.onResize = { [weak auxReconciler] size in
                    let mainFrame = TepPlatformWindowBridge.shared.frame
                    isReportingSize = true
                    auxReconciler?.setViewportSize(size)
                    TepPlatformWindowBridge.shared.frame = mainFrame
                    isReportingSize = false
                    if tepui_window_is_resized_by_person(auxWin) != 0 { auxHostWindow.isResized() }
                }
                auxManners.place(auxHostWindow, default: CGSize(width: Int(auxWidth), height: Int(auxHeight)))
                tepui_window_present(auxWin)
                auxiliaryWindows.sessions[request.id] = GTK4AuxiliaryWindowSession(
                    window: auxWin,
                    backend: auxBackend,
                    reconciler: auxReconciler,
                    themeObserver: auxTheme,
                    wakeupBridge: auxWakeup,
                    zoomBox: auxZoomBox,
                    hostWindow: auxHostWindow,
                    isDocument: isDocument,
                    keepsAppRunning: ["window", "windowGroup"].contains(request.kind),
                    onDidClose: request.onDidClose
                )
                return true
            }

            TepPlatformWindowManager.shared.onDismissWindow = { id in
                guard let session = auxiliaryWindows.sessions[id] else { return false }
                if TepPlatformWindowManager.shared.dismissesWithoutAsking {
                    auxiliaryWindows.sessions[id] = nil
                    session.close()
                } else {
                    tepui_window_close(session.window) // which may ask first
                }
                return auxiliaryWindows.sessions[id] == nil
            }

            let reconciler = Reconciler(backend: backend, environment: initialEnv)
            backend.onTextZoomChanged = { [weak reconciler] _, dtSize in
                reconciler?.setDynamicTypeSize(dtSize)
            }
            if let zoomStr = ProcessInfo.processInfo.environment["TEPUI_GTK_TEXT_ZOOM"],
               let initialZoom = Double(zoomStr) {
                backend.setTextZoomScale(initialZoom)
            }
            let zoomBox = Unmanaged.passRetained(GTKWindowZoomBox(backend))
            if let window {
                GTK4AdwaitaBackend.watchModifierKeys(in: window)
                tepui_attach_capture_key_controller(window, { raw, keyval, state in
                    guard let raw else { return 0 }
                    let box = Unmanaged<GTKWindowZoomBox>.fromOpaque(raw).takeUnretainedValue()
                    return MainActor.assumeIsolated {
                        box.backend?.handleWindowZoomKeyPress(keyval: keyval, state: state) == true ? 1 : 0
                    }
                }, zoomBox.toOpaque())
            }

            var latestRootPtr: UnsafeMutablePointer<GtkWidget>?
            let syncManagedWindowContent: @MainActor () -> Void = {
                guard let rootPtr = latestRootPtr else { return }
                let hasOwnHeader = backend.rootContainsNavigationChrome()
                    || backend.rootHidesWindowToolbar()
                    || TepPlatformWindowBridge.shared.isTitleBarHidden
                mainTitle.withCString { cTitle in
                    tepui_adw_window_set_managed_content(window, cTitle, rootPtr, hasOwnHeader ? 1 : 0)
                }
            }

            backend.onRootChanged = { rootPtr in
                latestRootPtr = rootPtr
                syncManagedWindowContent()
                manners?.contentChanged(stretches: backend.contentStretches)
            }
            TepPlatformWindowBridge.shared.onTitleBarHiddenChanged = { _ in
                syncManagedWindowContent()
            }

            let wakeupBridge = GTK4MainQueueBridge(reconciler: reconciler)
            GTK4AdwaitaBackend.registerBundledIconSearchPaths()
            reconciler.mount(rootView())
            let themeObserver = GTK4ColorSchemeObserver(reconciler: reconciler)
            let events = GTK4WindowEvents.connect(to: window)
            // The other windows are the app's, whose scenes this one keeps: they go with it.
            events.onClose = {
                guard closesWithoutAsking || hostWindow.canClose(orLater: {
                    closesWithoutAsking = true
                    // Not while the answer is still being handled.
                    Task { @MainActor in if retainedWindow == window { tepui_window_close(window) } }
                }) else {
                    TepPlatformWindowBridge.shared.isVisible = true
                    TepPlatformWindowBridge.shared.isKeyWindow = true
                    return false
                }
                guard auxiliaryWindows.keepingAppRunning(endsApp: hostWindow.endsApp).isEmpty else {
                    isMainWindowHidden = true
                    closesWithoutAsking = true
                    hostWindow.didHide()
                    if let window { gtk_widget_set_visible(window, 0) }
                    return false
                }
                guard mayQuit || TepAppTermination.canQuit(orLater: {
                    mayQuit = true
                    closesWithoutAsking = true
                    Task { @MainActor in if retainedWindow == window { tepui_window_close(window) } }
                }) else {
                    // The app goes on, with a window that can be seen, and asks again next time.
                    closesWithoutAsking = false
                    if isMainWindowHidden {
                        isMainWindowHidden = false
                        hostWindow.startOver()
                        retainedReconciler?.flushIfNeeded()
                        tepui_window_present(window)
                    }
                    return false
                }
                tearDownMainWindow()
                return true
            }
            NSApplication.shared.onTerminate = {
                for session in auxiliaryWindows.keepingAppRunning(endsApp: hostWindow.endsApp) { tepui_window_close(session.window) }
                if let retainedWindow { tepui_window_close(retainedWindow) }
            }
            TepPlatformScreen.onKeepsOnChanged = { tepui_app_keep_screen_on(app, window, $0 ? 1 : 0) }
            events.onPhase = updatePhase
            events.onResize = { [weak reconciler] size in
                isReportingSize = true
                reconciler?.setViewportSize(size)
                isReportingSize = false
                if tepui_window_is_resized_by_person(window) != 0 { hostWindow.isResized() }
            }
            manners?.place(hostWindow, default: CGSize(width: self.defaultWidth, height: self.defaultHeight))
            tepui_window_present(window)

            if let exitStr = ProcessInfo.processInfo.environment["TEPUI_AUTO_EXIT_MS"],
               let delayMs = UInt32(exitStr), delayMs > 0 {
                let shotPath = ProcessInfo.processInfo.environment["TEPUI_AUTO_SCREENSHOT_PATH"] ?? ""
                shotPath.withCString { cPath in
                    tepui_adw_app_schedule_auto_exit(app, window, guint(delayMs), cPath)
                }
            }

            retainedBackend = backend
            self.mainBackend = backend
            retainedReconciler = reconciler
            retainedThemeObserver = themeObserver
            retainedWakeupBridge = wakeupBridge
            retainedWindow = window
            self.mainWindow = window
            retainedZoomBox = zoomBox
            _ = (retainedBackend, retainedReconciler, retainedThemeObserver, retainedWakeupBridge, retainedWindow, retainedZoomBox)
        }

        let box = GTKActivationBox(
            activate: ensureWindowPresented,
            openURI: { uri in
                // The window that gets it.
                if let session = self.otherWindows?.sessions.values.first(where: { $0.reconciler.isWindowInFront }) {
                    tepui_window_present(session.window)
                } else {
                    ensureWindowPresented()
                }
                if let url = URL(string: uri) {
                    TepPlatformIncomingURLCenter.shared.deliver(url)
                }
            }
        )

        let rawBox = Unmanaged.passRetained(box).toOpaque()
        _ = tepui_adw_app_connect_activate(app, { raw in
            guard let raw else { return }
            let box = Unmanaged<GTKActivationBox>.fromOpaque(raw).takeUnretainedValue()
            MainActor.assumeIsolated {
                box.activate()
            }
        }, rawBox)
        _ = tepui_adw_app_connect_open(app, { raw, cURI in
            guard let raw, let cURI else { return }
            let uri = String(cString: cURI)
            let box = Unmanaged<GTKActivationBox>.fromOpaque(raw).takeUnretainedValue()
            MainActor.assumeIsolated {
                box.openURI(uri)
            }
        }, rawBox)

        let filteredArgs = Self.filterOpenURIArguments(arguments)
        let exitCode: Int32
        if filteredArgs.count > 1 {
            let cStrings = filteredArgs.map { strdup($0) }
            defer {
                for ptr in cStrings {
                    free(ptr)
                }
            }
            var argvPtrs: [UnsafeMutablePointer<CChar>?] = cStrings + [nil]
            exitCode = argvPtrs.withUnsafeMutableBufferPointer { buf in
                tepui_adw_app_run_args(app, Int32(filteredArgs.count), buf.baseAddress)
            }
        } else {
            exitCode = tepui_adw_app_run(app)
        }
        tearDownMainWindow()
        TepPlatformIncomingURLCenter.shared.reset()
        Unmanaged<GTKActivationBox>.fromOpaque(rawBox).release()
        return exitCode
    }

    /// Runs a SwiftUI `App` reactively inside a live GTK4 + libadwaita window.
    @discardableResult
    public func run<A: App>(app: A = A()) -> Int32 {
        run {
            AppSceneView(app)
        }
    }

    /// Installs `GTK4AppHost` as the default `TepAppLauncher` runner for `App.main()`.
    ///
    /// - Parameter applicationID: By default `defaultApplicationID()`.
    public static func installAsDefaultLauncher(applicationID: String? = nil) {
        let applicationID = applicationID ?? {
            let id = defaultApplicationID()
            return tepui_app_id_is_valid(id) != 0 ? id : "dev.tepui.app"
        }()
        TepAppLauncher.runner = { rootFactory, title in
            let size = TepAppLauncher.primaryWindowSize ?? CGSize(width: 960, height: 640)
            let host = GTK4AppHost(
                applicationID: applicationID, title: title, defaultWidth: Int(size.width), defaultHeight: Int(size.height)
            )
            _ = host.run { rootFactory() }
        }
    }
    #endif
}

#if os(Linux) && canImport(CGTK4Adwaita)
/// Weak-linked C entry point called automatically by `TepCore`'s `App.main()` on Linux
/// whenever `TepGTK` is linked into the executable, so unmodified `@main struct MyApp: App`
/// launches a live GTK4 + libadwaita window with zero platform boilerplate.
@_cdecl("tepui_gtk4_bootstrap_launcher")
public func tepui_gtk4_bootstrap_launcher() {
    MainActor.assumeIsolated {
        GTK4AppHost.installAsDefaultLauncher()
    }
}

/// The system's clipboard. GTK reads it asynchronously, so its text and image are kept here, and up to date,
/// for `getString()` and `getImage()`.
@MainActor
public final class GTK4Clipboard: TepClipboard {
    /// There is one clipboard, however many windows.
    private static var text: String?
    private static var image: Data?

    public init() {
        tepui_clipboard_watch { raw, bytes, length in
            let text = raw.map { String(cString: $0) }
            let image = bytes.map { Data(bytes: $0, count: length) }
            MainActor.assumeIsolated {
                GTK4Clipboard.text = text
                GTK4Clipboard.image = image
            }
        }
    }

    /// Makes `UIPasteboard` and `NSPasteboard` use it too.
    func connectPasteboards() {
        UIPasteboard.general.onReadString = { self.getString() }
        UIPasteboard.general.onWriteString = { self.setString($0 ?? "") }
        UIPasteboard.general.onWriteLocalString = { self.set($0, isSecret: true) }
        UIPasteboard.general.onReadImage = { self.getImage() }
        UIPasteboard.general.onWriteImage = { self.setImage($0, text: $1) }
    }

    public func setString(_ value: String) { set(value, isSecret: false) }

    func set(_ value: String, isSecret: Bool) {
        Self.text = value
        Self.image = nil
        _ = tepui_clipboard_set(value, nil, 0, nil, 1, isSecret ? 1 : 0)
    }

    public func getString() -> String? {
        Self.text
    }

    public func setImage(_ data: Data, text: String?) {
        Self.text = text
        Self.image = data
        Self.offer(data, text: text, isOurs: true)
    }

    public func getImage() -> Data? {
        Self.image
    }

    /// Without `isOurs`, as a test does it, that is as if another program did it.
    static func offer(_ data: Data, text: String?, isOurs: Bool) {
        let isPNG = data.starts(with: [0x89, 0x50, 0x4E, 0x47])
        let mime = isPNG ? "image/png" : data.starts(with: [0xFF, 0xD8]) ? "image/jpeg" : data.starts(with: Array("GIF8".utf8)) ? "image/gif" : "image/webp"
        data.withUnsafeBytes { _ = tepui_clipboard_set(text, $0.baseAddress, $0.count, mime, isOurs ? 1 : 0, 0) }
    }
}

/// Native GTK4 open/save file dialog backed by `GtkFileDialog` (GTK 4.10+).
@MainActor
public final class GTK4FileDialogHandler: FileDialogHandler {
    private let parentWindow: UnsafeMutablePointer<GtkWidget>?

    public init(parentWindow: UnsafeMutablePointer<GtkWidget>? = nil) {
        self.parentWindow = parentWindow
    }

    private final class Answer {
        let completion: @MainActor (Result<[URL], any Error>) -> Void
        init(_ completion: @escaping @MainActor (Result<[URL], any Error>) -> Void) { self.completion = completion }
    }

    public func present(_ request: FileDialogRequest, completion: @escaping @MainActor (Result<[URL], any Error>) -> Void) {
        let kind: TepuiFileDialogKind = if request.mode == .save {
            TEPUI_FILES_SAVE
        } else if request.asksForFolders {
            TEPUI_FILES_FOLDER
        } else {
            request.allowsMultipleSelection ? TEPUI_FILES_OPEN_MULTIPLE : TEPUI_FILES_OPEN
        }
        let filter = (request.asksForFolders ? request : request.forFiles).typeFilter
        // The folder that the last dialog of this name was left in comes before the one the app asks for.
        let key = request.customizationID.map { "TepUI.fileDialogFolder." + $0 }
        let folder = key.flatMap { UserDefaults.standard.string(forKey: $0) } ?? request.directory?.path
        let completion: @MainActor (Result<[URL], any Error>) -> Void = { result in
            if let key, let url = try? result.get().first {
                UserDefaults.standard.set(kind == TEPUI_FILES_FOLDER ? url.path : url.deletingLastPathComponent().path, forKey: key)
            }
            completion(result)
        }
        tepui_gtk_file_dialog_show(
            parentWindow, kind, request.defaultFilename, filter.suffixes.joined(separator: "\n"),
            filter.mimeTypes.joined(separator: "\n"), request.confirmationLabel, request.message, folder,
            { userdata, paths, count, error in
                let answer = Unmanaged<Answer>.fromOpaque(userdata!).takeRetainedValue()
                let urls = (0..<Int(count)).compactMap { paths?[$0].map { URL(fileURLWithPath: String(cString: $0)) } }
                let message = error.map { String(cString: $0) }
                MainActor.assumeIsolated {
                    if let message {
                        answer.completion(.failure(CocoaError(.fileReadUnknown, userInfo: [NSLocalizedDescriptionKey: message])))
                    } else {
                        answer.completion(urls.isEmpty ? .failure(FileDialogError.cancelled) : .success(urls))
                    }
                }
            },
            Unmanaged.passRetained(Answer(completion)).toOpaque())
    }
}

/// Live realized `AdwWindow` session for headless/Xvfb conformance verification (`GTK4Harness`).
///
/// Mounts any SwiftUI view into a real GTK4 + libadwaita window, pumps `GMainLoop` until layout
/// allocation completes, computes real pixel bounds via `gtk_widget_compute_bounds`, dumps the
/// native widget tree, and captures software Cairo PNG screenshots via `GtkWidgetPaintable`.
@MainActor
public final class GTK4HarnessSession {
    public let backend: GTK4AdwaitaBackend
    public let reconciler: Reconciler
    public let themeObserver: GTK4ColorSchemeObserver
    public let wakeupBridge: GTK4MainQueueBridge
    private var window: UnsafeMutablePointer<GtkWidget>?

    public init(title: String, width: Int = 900, height: Int = 700) {
        self.backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        var initialEnv = EnvironmentValues()
        initialEnv.colorScheme = tepui_adw_style_manager_get_dark() != 0 ? .dark : .light
        initialEnv.viewportSize = CGSize(width: Double(width), height: Double(height))
        initialEnv.horizontalSizeClass = width >= 700 ? .regular : .compact
        initialEnv.verticalSizeClass = height >= 500 ? .regular : .compact
        self.reconciler = Reconciler(backend: backend, environment: initialEnv)
        self.themeObserver = GTK4ColorSchemeObserver(reconciler: reconciler)
        self.wakeupBridge = GTK4MainQueueBridge(reconciler: reconciler)
        self.window = tepui_harness_window_new(title, Int32(width), Int32(height))

        let winPtr = self.window
        self.backend.onRootChanged = { rootPtr in
            if let winPtr {
                tepui_harness_window_set_content(winPtr, rootPtr)
            }
        }
    }

    @discardableResult
    public func mountAndPresent<V: View>(_ view: V, maxTicks: Int = 60) -> Bool {
        reconciler.mount(view)
        reconciler.flushIfNeeded()
        guard let win = window else { return false }
        return tepui_harness_window_present_and_pump(win, Int32(maxTicks)) != 0
    }

    public func pump(ticks: Int = 8) {
        wakeupBridge.scheduleIdleFlush()
        tepui_harness_pump(Int32(ticks))
        reconciler.flushIfNeeded()
        tepui_harness_pump(2)
    }

    public func bounds(of handle: WidgetHandle) -> LayoutRect? {
        guard let win = window, let ptr = backend.liveNativePointer(for: handle) else { return nil }
        var x: Double = 0
        var y: Double = 0
        var w: Double = 0
        var h: Double = 0
        guard tepui_widget_compute_bounds_in(ptr, win, &x, &y, &w, &h) != 0 else { return nil }
        return LayoutRect(x: x, y: y, width: w, height: h)
    }

    public func windowSize() -> LayoutSize {
        guard let win = window else { return .zero }
        var x: Double = 0
        var y: Double = 0
        var w: Double = 0
        var h: Double = 0
        _ = tepui_widget_compute_bounds_in(win, win, &x, &y, &w, &h)
        return LayoutSize(width: w, height: h)
    }

    @discardableResult
    public func saveScreenshotPNG(to path: String) -> Bool {
        guard let win = window else { return false }
        pump(ticks: 4)
        return path.withCString { tepui_harness_snapshot_png(win, $0) != 0 }
    }

    public func dumpVisualTree() -> String {
        guard let win = window else { return "<no window>\n" }
        var lines: [String] = []
        dumpNode(win, relativeTo: win, depth: 0, lines: &lines)
        return lines.joined(separator: "\n") + "\n"
    }

    private func dumpNode(
        _ node: UnsafeMutablePointer<GtkWidget>,
        relativeTo root: UnsafeMutablePointer<GtkWidget>,
        depth: Int,
        lines: inout [String]
    ) {
        let indent = String(repeating: "  ", count: depth)
        let typeName = String(cString: tepui_widget_get_type_name(node))
        let visible = tepui_widget_is_visible_live(node) != 0
        var x: Double = 0
        var y: Double = 0
        var w: Double = 0
        var h: Double = 0
        let hasBounds = tepui_widget_compute_bounds_in(node, root, &x, &y, &w, &h) != 0
        let boundsStr = hasBounds
            ? String(format: "[%.1f,%.1f %.1fx%.1f]", x, y, w, h)
            : "[unallocated]"
        let preview = String(cString: tepui_widget_text_preview(node))
            .replacingOccurrences(of: "\n", with: "\\n")
        let previewPart = preview.isEmpty ? "" : " \"\(preview)\""
        let visPart = visible ? "" : " (hidden)"
        lines.append("\(indent)\(typeName) \(boundsStr)\(visPart)\(previewPart)")

        var child = tepui_widget_first_child(node)
        while let c = child {
            dumpNode(c, relativeTo: root, depth: depth + 1, lines: &lines)
            child = tepui_widget_next_sibling(c)
        }
    }

    public func close() {
        backend.onRootChanged = nil
        wakeupBridge.stop()
        themeObserver.stop()
        if let win = window {
            tepui_harness_window_set_content(win, nil)
        }
        reconciler.unmount()
        if let win = window {
            tepui_harness_window_destroy(win)
            window = nil
        }
    }
}
#endif
