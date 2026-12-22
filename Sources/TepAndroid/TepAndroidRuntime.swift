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
@MainActor
public final class TepAndroidSessionRegistry {
    public static let shared = TepAndroidSessionRegistry()

    public struct Session {
        public let id: UInt64
        public let backend: ComposeBackend
        public let reconciler: Reconciler
    }

    private var nextID: UInt64 = 1
    private var sessions: [UInt64: Session] = [:]

    private init() {}

    /// Creates and mounts a SwiftUI root view into a new Android Compose session.
    public func createSession<Root: View>(
        environment: EnvironmentValues = EnvironmentValues(),
        @ViewBuilder rootView: () -> Root
    ) -> UInt64 {
        let id = nextID
        nextID += 1
        var env = environment
        env.openURL = OpenURLAction { url in
            _ = TepPlatformURLOpener.open(url)
        }
        if TepPlatformURLOpener.handler == nil {
            TepPlatformURLOpener.handler = { url in
                TepAndroidOpenURLBridge.shared.open(url)
            }
        }
        let backend = ComposeBackend()
        let reconciler = Reconciler(backend: backend, environment: env)
        reconciler.mount(rootView())
        sessions[id] = Session(id: id, backend: backend, reconciler: reconciler)
        return id
    }

    /// Creates and mounts a reactive SwiftUI `App` into a new Android Compose session.
    public func createAppSession<A: App>(
        _ app: A = A(),
        environment: EnvironmentValues = EnvironmentValues()
    ) -> UInt64 {
        createSession(environment: environment) {
            AppSceneView(app)
        }
    }

    /// Creates an Android Compose session for the `App` registered via `TepAppLauncher.register(_:)`.
    public func createRegisteredAppSession(
        environment: EnvironmentValues = EnvironmentValues()
    ) -> UInt64 {
        guard let factory = TepAppLauncher.registeredAppFactory else { return 0 }
        return createSession(environment: environment) {
            factory()
        }
    }

    public func session(id: UInt64) -> Session? {
        sessions[id]
    }

    public func drainBatchJSON(sessionID: UInt64) -> String? {
        guard let session = sessions[sessionID] else { return nil }
        TepUIThread.drainMainQueue()
        session.reconciler.flushIfNeeded()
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
            TepUIThread.drainMainQueue()
            try session.backend.applyInboundEventJSON(data)
            TepUIThread.drainMainQueue()
            session.reconciler.flushIfNeeded()
            let diffData = try session.backend.drainEncodedBatchJSON()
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
        TepUIThread.drainMainQueue()
        TepPlatformIncomingURLCenter.shared.deliver(url)
        TepUIThread.drainMainQueue()
        session.reconciler.flushIfNeeded()
        guard let data = try? session.backend.drainEncodedBatchJSON(),
              let json = String(data: data, encoding: .utf8) else {
            return nil
        }
        return json
    }

    public func destroySession(id: UInt64) {
        if let session = sessions.removeValue(forKey: id) {
            session.reconciler.unmount()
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
