import Foundation
import TepCore

public enum TepAndroidABI {
    public static let version: UInt32 = 1
}

private final class TepAndroidOpenURLBridge: @unchecked Sendable {
    static let shared = TepAndroidOpenURLBridge()

    private let lock = NSLock()
    private var callback: (@convention(c) (UnsafePointer<CChar>?, UnsafeMutableRawPointer?) -> Void)?
    private var userdata: UnsafeMutableRawPointer?

    func set(
        callback: (@convention(c) (UnsafePointer<CChar>?, UnsafeMutableRawPointer?) -> Void)?,
        userdata: UnsafeMutableRawPointer?
    ) {
        lock.lock()
        self.callback = callback
        self.userdata = userdata
        lock.unlock()
    }

    func open(_ url: URL) -> Bool {
        lock.lock()
        let fn = callback
        let ctx = userdata
        lock.unlock()
        guard let fn else { return false }
        url.absoluteString.withCString { cStr in
            fn(cStr, ctx)
        }
        return true
    }
}

/// Manages live Android Compose sessions (each owning a `ComposeBackend` + `Reconciler`),
/// enabling multiple Activities or incrementally embedded Compose screens inside existing Skip apps.
/// Lays out and draws what a session shows: its number, the proposed width and height (below 0 if there is none),
/// the scale, and where the size in pixels goes. Returns red, green, blue and alpha of each, to be freed with `free`.
public typealias TepAndroidPictureDrawer = @convention(c) (
    UInt64, Double, Double, Double, UnsafeMutablePointer<Int32>?, UnsafeMutablePointer<Int32>?
) -> UnsafeMutablePointer<UInt8>?

@MainActor
public final class TepAndroidSessionRegistry {
    public static let shared = TepAndroidSessionRegistry()

    public struct Session {
        public let id: UInt64
        public let backend: ComposeBackend
        public let reconciler: Reconciler
        /// Nil for a picture.
        var window: TepHostWindow?
    }

    private var nextID: UInt64 = 1
    private var sessions: [UInt64: Session] = [:]
    /// The window whose event or update is being handled.
    private var activeID: UInt64?
    var connectsToSystem = false
    /// Android ends apps in the background without asking.
    var drafts = _DocumentDrafts(
        folder: URL(fileURLWithPath: ProcessInfo.processInfo.environment["XDG_DATA_HOME"] ?? NSHomeDirectory())
            .appendingPathComponent("tepui-drafts", isDirectory: true))
    var clipboardReader: (@convention(c) (Int32) -> UnsafeMutablePointer<CChar>?)?
    var pictureDrawer: TepAndroidPictureDrawer? {
        didSet {
            _ViewPictures.draw = pictureDrawer == nil ? nil : { [weak self] in
                self?.picture(of: $0, proposedSize: $1, scale: $2)
            }
        }
    }
    /// Answers a `CanvasText` as JSON with its layout.
    var textMeasurer: (@convention(c) (UnsafePointer<CChar>?) -> UnsafeMutablePointer<CChar>?)? {
        didSet {
            canvasTexts.ask = textMeasurer.map { measurer in
                { text in
                    guard let answer = text.withCString({ measurer($0) }) else { return nil }
                    defer { free(answer) }
                    return String(cString: answer)
                }
            }
        }
    }
    let canvasTexts = HostTextMeasurer()
    private var restoredScene: String?
    private var sceneToShow: _SceneToShow?
    var wakeHosts: @MainActor () -> Void = { TepUIThread.wakeHosts() }

    private init() {}

    /// Creates and mounts a SwiftUI root view into a new Android Compose session.
    public func createSession<Root: View>(
        environment: EnvironmentValues = EnvironmentValues(),
        @ViewBuilder rootView: () -> Root
    ) -> UInt64 {
        let id = nextID
        nextID += 1
        #if os(Android)
        installHostCommands()
        #endif
        let backend = ComposeBackend()
        var environment = environment
        if TepPlatformURLOpener.handler == nil {
            TepPlatformURLOpener.handler = { url in
                TepAndroidOpenURLBridge.shared.open(url)
            }
        }
        if connectsToSystem {
            environment.clipboard = PasteboardClipboard()
            if environment.shareHandler == nil { environment.shareHandler = SystemShareHandler(backend: backend) }
            let dialogs = AndroidFileDialogs(backend: backend)
            backend.fileDialogs = dialogs
            environment.fileDialogHandler = dialogs
            environment._documentDrafts = drafts
            // The activity reports each phase, from when it shows.
            environment.scenePhase = .inactive
        }
        if let restoredScene {
            environment.sceneStorageStore = InMemoryPreferencesStore(encodedValues: restoredScene)
            self.restoredScene = nil
        }
        environment._barLabels = .icons
        environment._sceneToShow = sceneToShow
        sceneToShow = nil
        let window = TepHostWindow(setTitle: { _ in }, present: { [weak self] in
            backend.present()
            self?.wakeHostsIfIdle()
        })
        window.close = { [weak self] _ in
            // On a phone there is one window, and it stays.
            guard TepPlatformWindowManager.shared.onOpenScene != nil else { return }
            backend.finish()
            self?.wakeHostsIfIdle()
        }
        environment.hostWindow = window
        let reconciler = Reconciler(backend: backend, environment: environment)
        backend.onFoldingFeatureChanged = { [weak reconciler] feature in
            reconciler?.setFoldingFeature(feature)
        }
        backend.onWindowActive = { [weak reconciler] in reconciler?.setWindowActive($0) }
        if TepPlatformScreen.keepsOn { backend.keepScreenOn(true) }
        reconciler.mount(rootView())
        sessions[id] = Session(id: id, backend: backend, reconciler: reconciler, window: window)
        return id
    }

    /// Shows a SwiftUI `App` in a new Android Compose session. There is one app for the process, which is made for the
    /// first session and stays when all are closed.
    public func createAppSession<A: App>(
        _ app: @autoclosure () -> A = A(),
        environment: EnvironmentValues = EnvironmentValues()
    ) -> UInt64 {
        createSession(environment: environment) { _SharedApp.view(of: app) }
    }

    /// Creates an Android Compose session for the `App` registered via `TepAppLauncher.register(_:)`.
    public func createRegisteredAppSession(
        environment: EnvironmentValues = EnvironmentValues()
    ) -> UInt64 {
        guard let factory = TepAppLauncher._sharedAppFactory else { return 0 }
        return createSession(environment: environment) {
            factory()
        }
    }

    /// Connects links, `openURL` and copying to the system, through the window they happen in.
    func installHostCommands() {
        connectsToSystem = true
        TepPlatformURLOpener.handler = { [weak self] url in
            guard url.scheme != nil else { return false }
            // An app that opens links itself comes first.
            if TepAndroidOpenURLBridge.shared.open(url) { return true }
            return self?.send { $0.openURL(url) } ?? false
        }
        TepPlatformHaptics.handler = { [weak self] event in
            _ = self?.send { $0.vibrate(WireWidgetPayload.feedbackName(event)) }
        }
        TepPlatformSounds.perform = { [weak self] request in self?.send { $0.sound(request) } ?? false }
        if TepPlatformScreen.onKeepsOnChanged == nil {
            TepPlatformScreen.onKeepsOnChanged = { [weak self] keepsOn in
                guard let self else { return }
                for session in sessions.values { session.backend.keepScreenOn(keepsOn) }
                wakeHostsIfIdle()
            }
        }
        #if !canImport(AppKit)
        NSApplication.shared.onTerminate = { [weak self] in
            let finish = { @MainActor in
                guard let self else { return }
                for session in self.sessions.values { session.backend.finish() }
                _SharedApp.reset()
                self.wakeHostsIfIdle()
            }
            if TepAppTermination.canQuit(orLater: finish) { finish() }
        }
        #endif
        UIPasteboard.general.onWriteString = { [weak self] text in
            _ = self?.send { $0.copyText(text ?? "") }
        }
        UIPasteboard.general.onWriteLocalString = { [weak self] text in _ = self?.send { $0.copyLocalText(text) } }
        UIPasteboard.general.onExpire = { [weak self] date in _ = self?.send { $0.expireClipboard(at: date) } }
        UIPasteboard.general.onWriteImage = { [weak self] data, text in
            let file = Self.fileToCopy(data)
            _ = self?.send { $0.copyText(text ?? "", imageFile: file) }
        }
        if clipboardReader != nil {
            UIPasteboard.general.onReadString = { [weak self] in self?.readClipboard(onlyCheck: false) }
            UIPasteboard.general.onCheckString = { [weak self] in self?.readClipboard(onlyCheck: true) != nil }
            UIPasteboard.general.onReadImage = { [weak self] in self?.readClipboardImage() }
            UIPasteboard.general.onCheckImage = { [weak self] in self?.hasClipboardImage ?? false }
        }
    }

    /// Draws a view off screen: in a session of its own, which the host lays out and draws at once.
    private func picture(of view: AnyView, proposedSize: ProposedViewSize, scale: Double) -> _ViewPicture? {
        guard let pictureDrawer else { return nil }
        let id = nextID
        nextID += 1
        let backend = ComposeBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(view)
        sessions[id] = Session(id: id, backend: backend, reconciler: reconciler)
        defer { destroySession(id: id) }
        var width: Int32 = 0, height: Int32 = 0
        guard let pixels = pictureDrawer(
            id, Double(proposedSize.width ?? -1), Double(proposedSize.height ?? -1), scale, &width, &height
        ) else { return nil }
        defer { free(pixels) }
        return _ViewPicture(rgba: Data(bytes: pixels, count: Int(width) * Int(height) * 4), width: Int(width), height: Int(height))
    }

    private func readClipboard(onlyCheck: Bool) -> String? {
        if let copied = sessions.values.lazy.compactMap(\.backend.pendingCopy).first {
            return copied.text.isEmpty ? nil : copied.text
        }
        return askClipboard(onlyCheck ? 1 : 0)
    }

    private func askClipboard(_ what: Int32) -> String? {
        guard let answer = clipboardReader?(what) else { return nil }
        defer { free(answer) }
        return String(cString: answer)
    }

    private var hasClipboardImage: Bool {
        if let copied = sessions.values.lazy.compactMap(\.backend.pendingCopy).first { return copied.imageFile != nil }
        return askClipboard(3) != nil
    }

    private func readClipboardImage() -> Data? {
        if let copied = sessions.values.lazy.compactMap(\.backend.pendingCopy).first {
            return copied.imageFile.flatMap { try? Data(contentsOf: URL(fileURLWithPath: $0)) }
        }
        guard let path = askClipboard(2) else { return nil }
        let file = URL(fileURLWithPath: path)
        defer { try? FileManager.default.removeItem(at: file) } // It is a copy for this.
        return try? Data(contentsOf: file)
    }

    /// Writes an image that was copied to where `TepClipboardProvider` lets other apps read it. Only the last
    /// one is kept, as there is one clipboard.
    private static func fileToCopy(_ data: Data) -> String? {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("tepui-clipboard")
        try? FileManager.default.removeItem(at: folder)
        let kind = data.starts(with: [0x89, 0x50]) ? "png" : data.starts(with: [0xFF, 0xD8]) ? "jpg" : data.starts(with: Array("GIF8".utf8)) ? "gif" : "webp"
        let file = folder.appendingPathComponent("\(UUID().uuidString).\(kind)")
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try data.write(to: file)
            return file.path
        } catch {
            return nil
        }
    }

    private func send(_ command: (ComposeBackend) -> Void) -> Bool {
        if let session = activeID.flatMap({ sessions[$0] }) {
            command(session.backend)
        } else if let session = sessions.values.max(by: { $0.id < $1.id }) {
            command(session.backend)
            wakeHosts()
        } else {
            return false
        }
        return true
    }

    /// Has the host fetch what was asked of it, unless it is about to anyway.
    func wakeHostsIfIdle() {
        if activeID == nil { wakeHosts() }
    }

    /// Runs `body` as something that happens in one window.
    private func within<Result>(_ id: UInt64, _ body: () throws -> Result) rethrows -> Result {
        let outer = activeID
        activeID = id
        defer { activeID = outer }
        return try body()
    }

    @MainActor
    private final class SystemShareHandler: ShareHandler {
        private weak var backend: ComposeBackend?
        init(backend: ComposeBackend) { self.backend = backend }
        func share(_ items: [String]) { backend?.shareText(items.joined(separator: "\n")) }
    }

    @MainActor
    private final class PasteboardClipboard: TepClipboard {
        func setString(_ value: String) { UIPasteboard.general.string = value }
        func getString() -> String? { UIPasteboard.general.string }
    }

    public func session(id: UInt64) -> Session? {
        sessions[id]
    }

    public func drainBatchJSON(sessionID: UInt64) -> String? {
        guard let session = sessions[sessionID] else { return nil }
        within(sessionID) {
            TepUIThread.drainMainQueue()
            _SharedApp.update()
            session.reconciler.flushIfNeeded()
        }
        guard let data = try? session.backend.drainEncodedBatchJSON(),
              let json = String(data: data, encoding: .utf8) else {
            return nil
        }
        return json
    }

    /// Single-hop JNI cycle: applies an inbound Compose event JSON, flushes dirty SwiftUI state,
    /// and immediately returns the minimal resulting mutation batch JSON.
    public func dispatchEventJSON(sessionID: UInt64, eventJSON: String) -> String? {
        guard let session = sessions[sessionID],
              let data = eventJSON.data(using: .utf8) else {
            return nil
        }
        do {
            try within(sessionID) {
                TepUIThread.drainMainQueue()
                try session.backend.applyInboundEventJSON(data)
                TepUIThread.drainMainQueue()
                _SharedApp.update()
                session.reconciler.flushIfNeeded()
            }
            let diffData = try session.backend.drainEncodedBatchJSON()
            // The handler may have changed what another window shows, and only this one is returning.
            if sessions.values.contains(where: { $0.id != sessionID && $0.backend.hasPendingMutations }) { wakeHosts() }
            return String(data: diffData, encoding: .utf8)
        } catch {
            return nil
        }
    }

    public func setColorSchemeJSON(sessionID: UInt64, isDark: Bool) -> String? {
        guard let session = sessions[sessionID] else { return nil }
        TepUIThread.drainMainQueue()
        session.reconciler.setColorScheme(isDark ? .dark : .light)
        guard let data = try? session.backend.drainEncodedBatchJSON(),
              let json = String(data: data, encoding: .utf8) else {
            return nil
        }
        return json
    }

    public func setAccessibilityJSON(sessionID: UInt64, _ settings: AccessibilitySettings) -> String? {
        guard let session = sessions[sessionID] else { return nil }
        TepUIThread.drainMainQueue()
        session.reconciler.setAccessibility(settings)
        guard let data = try? session.backend.drainEncodedBatchJSON() else { return nil }
        return String(data: data, encoding: .utf8)
    }

    public func setSizeClassesJSON(
        sessionID: UInt64,
        horizontalIsRegular: Bool,
        verticalIsRegular: Bool
    ) -> String? {
        guard let session = sessions[sessionID] else { return nil }
        TepUIThread.drainMainQueue()
        session.reconciler.setSizeClasses(
            horizontal: horizontalIsRegular ? .regular : .compact,
            vertical: verticalIsRegular ? .regular : .compact
        )
        guard let data = try? session.backend.drainEncodedBatchJSON(),
              let json = String(data: data, encoding: .utf8) else {
            return nil
        }
        return json
    }

    public func setViewportSizeJSON(
        sessionID: UInt64,
        width: Double,
        height: Double
    ) -> String? {
        guard let session = sessions[sessionID] else { return nil }
        // The size of the fonts can have changed too.
        canvasTexts.forget()
        TepUIThread.drainMainQueue()
        session.reconciler.setViewportSize(CGSize(width: width, height: height))
        guard let data = try? session.backend.drainEncodedBatchJSON(),
              let json = String(data: data, encoding: .utf8) else {
            return nil
        }
        return json
    }

    public func deliverOpenURLJSON(sessionID: UInt64, urlString: String) -> String? {
        guard let session = sessions[sessionID],
              let url = URL(string: urlString) else {
            return nil
        }
        within(sessionID) {
            TepUIThread.drainMainQueue()
            TepPlatformIncomingURLCenter.shared.deliver(url)
            TepUIThread.drainMainQueue()
            _SharedApp.update()
            session.reconciler.flushIfNeeded()
        }
        guard let data = try? session.backend.drainEncodedBatchJSON(),
              let json = String(data: data, encoding: .utf8) else {
            return nil
        }
        return json
    }

    /// The `@SceneStorage` values of the next session, from the `sceneState` of an earlier one.
    public func restoreScene(_ values: String) {
        restoredScene = values
    }

    /// What the window that is made next shows, and whether the app can have several: not on a phone's screen, where
    /// other scenes are sheets.
    public func prepareWindow(scene: String?, value: String?, opensWindows: Bool) {
        sceneToShow = scene.map { _SceneToShow(id: $0, value: value) }
        guard opensWindows else { return TepPlatformWindowManager.shared.onOpenScene = nil }
        TepPlatformWindowManager.shared.onOpenScene = { [weak self] id, value, isNew in
            guard let self else { return false }
            return send { $0.openWindow(sceneID: id, payload: value, isNew: isNew) }
        }
    }

    public func setScenePhaseJSON(sessionID: UInt64, phase: ScenePhase) -> String? {
        guard let session = sessions[sessionID] else { return nil }
        within(sessionID) {
            TepUIThread.drainMainQueue()
            session.reconciler.setScenePhase(phase)
            TepUIThread.drainMainQueue()
            _SharedApp.update()
            session.reconciler.flushIfNeeded()
        }
        if phase == .background,
           let store = session.reconciler.rootEnvironment.sceneStorageStore as? InMemoryPreferencesStore {
            session.backend.keepSceneState(store.encodedValues ?? "")
        }
        guard let data = try? session.backend.drainEncodedBatchJSON() else { return nil }
        return String(data: data, encoding: .utf8)
    }

    public func destroySession(id: UInt64) {
        if let session = sessions.removeValue(forKey: id) {
            session.reconciler.unmount()
            session.window?.didClose()
        }
    }
}

// MARK: - C-ABI Entry Points (Called by Android NDK JNI shim `tepui_jni.c` on Main Looper)

private func allocateCString(_ string: String) -> UnsafeMutablePointer<CChar> {
    let utf8 = Array(string.utf8CString)
    let buffer = UnsafeMutablePointer<CChar>.allocate(capacity: utf8.count)
    buffer.initialize(from: utf8, count: utf8.count)
    return buffer
}

@_cdecl("tepui_android_abi_version")
public func tepui_android_abi_version() -> UInt32 {
    TepAndroidABI.version
}

@_cdecl("tepui_android_drain_batch")
public func tepui_android_drain_batch(_ sessionID: UInt64) -> UnsafeMutablePointer<CChar>? {
    let json: String? = TepUIThread.withUIThread {
        TepAndroidSessionRegistry.shared.drainBatchJSON(sessionID: sessionID)
    } ?? nil
    return json.map(allocateCString)
}

@_cdecl("tepui_android_dispatch_event")
public func tepui_android_dispatch_event(
    _ sessionID: UInt64,
    _ eventJSON: UnsafePointer<CChar>?
) -> UnsafeMutablePointer<CChar>? {
    guard let eventJSON else { return nil }
    let jsonStr = String(cString: eventJSON)
    let diff: String? = TepUIThread.withUIThread {
        TepAndroidSessionRegistry.shared.dispatchEventJSON(
            sessionID: sessionID,
            eventJSON: jsonStr
        )
    } ?? nil
    return diff.map(allocateCString)
}

@_cdecl("tepui_android_set_color_scheme")
public func tepui_android_set_color_scheme(
    _ sessionID: UInt64,
    _ isDark: Int32
) -> UnsafeMutablePointer<CChar>? {
    let diff: String? = TepUIThread.withUIThread {
        TepAndroidSessionRegistry.shared.setColorSchemeJSON(
            sessionID: sessionID,
            isDark: isDark != 0
        )
    } ?? nil
    return diff.map(allocateCString)
}

@_cdecl("tepui_android_set_size_class")
public func tepui_android_set_size_class(
    _ sessionID: UInt64,
    _ horizontalRegular: Int32,
    _ verticalRegular: Int32
) -> UnsafeMutablePointer<CChar>? {
    let diff: String? = TepUIThread.withUIThread {
        TepAndroidSessionRegistry.shared.setSizeClassesJSON(
            sessionID: sessionID,
            horizontalIsRegular: horizontalRegular != 0,
            verticalIsRegular: verticalRegular != 0
        )
    } ?? nil
    return diff.map(allocateCString)
}

@_cdecl("tepui_android_set_viewport_size")
public func tepui_android_set_viewport_size(
    _ sessionID: UInt64,
    _ width: Double,
    _ height: Double
) -> UnsafeMutablePointer<CChar>? {
    let diff: String? = TepUIThread.withUIThread {
        TepAndroidSessionRegistry.shared.setViewportSizeJSON(
            sessionID: sessionID,
            width: width,
            height: height
        )
    } ?? nil
    return diff.map(allocateCString)
}

/// Called once, before any of the app's own code.
@_cdecl("tepui_android_load_defaults")
public func tepui_android_load_defaults() {
    _ = TepUIThread.withUIThread { SavedDefaults.shared.install() }
}

/// `settings`: the numbers of `AccessibilitySettings`, added up.
@_cdecl("tepui_android_set_accessibility")
public func tepui_android_set_accessibility(_ sessionID: UInt64, _ settings: Int32) -> UnsafeMutablePointer<CChar>? {
    let diff: String? = TepUIThread.withUIThread {
        TepAndroidSessionRegistry.shared.setAccessibilityJSON(sessionID: sessionID, AccessibilitySettings(rawValue: settings))
    } ?? nil
    return diff.map(allocateCString)
}

/// `phase`: 0 for background, 1 for inactive, 2 for active.
@_cdecl("tepui_android_set_scene_phase")
public func tepui_android_set_scene_phase(_ sessionID: UInt64, _ phase: Int32) -> UnsafeMutablePointer<CChar>? {
    let diff: String? = TepUIThread.withUIThread {
        TepAndroidSessionRegistry.shared.setScenePhaseJSON(
            sessionID: sessionID, phase: phase == 0 ? .background : phase == 1 ? .inactive : .active
        )
    } ?? nil
    return diff.map(allocateCString)
}

@_cdecl("tepui_android_restore_scene")
public func tepui_android_restore_scene(_ values: UnsafePointer<CChar>?) {
    guard let values = values.map({ String(cString: $0) }) else { return }
    _ = TepUIThread.withUIThread { TepAndroidSessionRegistry.shared.restoreScene(values) }
}

/// Called before each window is made. `scene` is null for the app's first.
@_cdecl("tepui_android_prepare_window")
public func tepui_android_prepare_window(_ scene: UnsafePointer<CChar>?, _ value: UnsafePointer<CChar>?, _ opensWindows: Int32) {
    let scene = scene.map { String(cString: $0) }, value = value.map { String(cString: $0) }
    _ = TepUIThread.withUIThread {
        TepAndroidSessionRegistry.shared.prepareWindow(scene: scene, value: value, opensWindows: opensWindows != 0)
    }
}

@_cdecl("tepui_android_set_clipboard_reader")
public func tepui_android_set_clipboard_reader(_ reader: (@convention(c) (Int32) -> UnsafeMutablePointer<CChar>?)?) {
    _ = TepUIThread.withUIThread { TepAndroidSessionRegistry.shared.clipboardReader = reader }
}

@_cdecl("tepui_android_set_text_measurer")
public func tepui_android_set_text_measurer(_ measurer: (@convention(c) (UnsafePointer<CChar>?) -> UnsafeMutablePointer<CChar>?)?) {
    _ = TepUIThread.withUIThread { TepAndroidSessionRegistry.shared.textMeasurer = measurer }
}

@_cdecl("tepui_android_set_picture_drawer")
public func tepui_android_set_picture_drawer(_ drawer: TepAndroidPictureDrawer?) {
    _ = TepUIThread.withUIThread { TepAndroidSessionRegistry.shared.pictureDrawer = drawer }
}

@_cdecl("tepui_android_destroy_session")
public func tepui_android_destroy_session(_ sessionID: UInt64) {
    _ = TepUIThread.withUIThread {
        TepAndroidSessionRegistry.shared.destroySession(id: sessionID)
    }
}

@_cdecl("tepui_android_string_free")
public func tepui_android_string_free(_ ptr: UnsafeMutablePointer<CChar>?) {
    ptr?.deallocate()
}

@_cdecl("tepui_android_set_wakeup_callback")
public func tepui_android_set_wakeup_callback(
    _ callback: (@convention(c) (UnsafeMutableRawPointer?) -> Void)?,
    _ userdata: UnsafeMutableRawPointer?
) {
    TepUIThread.setWakeupCallback(callback, userdata: userdata)
}

@_cdecl("tepui_android_deliver_open_url")
public func tepui_android_deliver_open_url(
    _ sessionID: UInt64,
    _ urlC: UnsafePointer<CChar>?
) -> UnsafeMutablePointer<CChar>? {
    guard let urlC else { return nil }
    let urlString = String(cString: urlC)
    let diff: String? = TepUIThread.withUIThread {
        TepAndroidSessionRegistry.shared.deliverOpenURLJSON(
            sessionID: sessionID,
            urlString: urlString
        )
    } ?? nil
    return diff.map(allocateCString)
}

@_cdecl("tepui_android_set_open_url_callback")
public func tepui_android_set_open_url_callback(
    _ callback: (@convention(c) (UnsafePointer<CChar>?, UnsafeMutableRawPointer?) -> Void)?,
    _ userdata: UnsafeMutableRawPointer?
) {
    TepAndroidOpenURLBridge.shared.set(callback: callback, userdata: userdata)
}

@_cdecl("tepui_android_create_registered_app_session")
public func tepui_android_create_registered_app_session() -> UInt64 {
    TepUIThread.withUIThread {
        TepAndroidSessionRegistry.shared.createRegisteredAppSession()
    } ?? 0
}
