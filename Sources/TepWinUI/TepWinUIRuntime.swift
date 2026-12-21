import Foundation
import TepCore

public enum TepWinUIABI {
    public static let version: UInt32 = 1
}

/// Manages active WinUI 3 window sessions (each owning a `WinUI3Backend` + `Reconciler`),
/// enabling multi-window `WindowGroup` scenes on Windows 10/11.
@MainActor
public final class TepWinUISessionRegistry {
    public static let shared = TepWinUISessionRegistry()

    public struct Session {
        public let id: UInt64
        public let backend: WinUI3Backend
        public let reconciler: Reconciler
    }

    public struct AuxiliaryWindowCommand: Encodable, Sendable {
        public let action: String // "open" or "dismiss"
        public let id: String
        public let title: String?
        public let kind: String?
        public let sessionID: UInt64?
        public let width: Double?
        public let height: Double?
    }

    private var nextID: UInt64 = 1
    private var sessions: [UInt64: Session] = [:]
    private var auxiliarySessionByWindowID: [String: UInt64] = [:]
    private var pendingWindowCommands: [AuxiliaryWindowCommand] = []

    private init() {}

    /// Installs `TepPlatformWindowManager` hooks so SwiftUI `openWindow(id:)`,
    /// `Settings`, and `dismissWindow(id:)` spawn and close independent WinUI 3 sessions.
    public func installMultiWindowHooks() {
        TepPlatformWindowManager.shared.onOpenWindow = { [weak self] request in
            guard let self else { return false }
            if let existingSessionID = self.auxiliarySessionByWindowID[request.id],
               self.sessions[existingSessionID] != nil {
                self.pendingWindowCommands.append(AuxiliaryWindowCommand(
                    action: "open",
                    id: request.id,
                    title: request.title,
                    kind: request.kind,
                    sessionID: existingSessionID,
                    width: request.defaultWidth,
                    height: request.defaultHeight
                ))
                return true
            }
            let sessionID = self.createSession {
                request.makeRootView()
            }
            self.auxiliarySessionByWindowID[request.id] = sessionID
            self.pendingWindowCommands.append(AuxiliaryWindowCommand(
                action: "open",
                id: request.id,
                title: request.title,
                kind: request.kind,
                sessionID: sessionID,
                width: request.defaultWidth,
                height: request.defaultHeight
            ))
            return true
        }
        TepPlatformWindowManager.shared.onDismissWindow = { [weak self] id in
            guard let self, let sessionID = self.auxiliarySessionByWindowID.removeValue(forKey: id) else {
                return false
            }
            self.pendingWindowCommands.append(AuxiliaryWindowCommand(
                action: "dismiss",
                id: id,
                title: nil,
                kind: nil,
                sessionID: sessionID,
                width: nil,
                height: nil
            ))
            self.destroySession(id: sessionID)
            return true
        }
    }

    public func popWindowCommandJSON() -> String? {
        guard !pendingWindowCommands.isEmpty else { return nil }
        let cmd = pendingWindowCommands.removeFirst()
        guard let data = try? JSONEncoder().encode(cmd) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    public func createSession<Root: View>(
        environment: EnvironmentValues = EnvironmentValues(),
        @ViewBuilder rootView: () -> Root
    ) -> UInt64 {
        let id = nextID
        nextID += 1
        let backend = WinUI3Backend()
        let reconciler = Reconciler(backend: backend, environment: environment)
        reconciler.mount(rootView())
        sessions[id] = Session(id: id, backend: backend, reconciler: reconciler)
        return id
    }

    /// Creates and mounts a reactive SwiftUI `App` into a new WinUI 3 session.
    public func createAppSession<A: App>(
        _ app: A = A(),
        environment: EnvironmentValues = EnvironmentValues()
    ) -> UInt64 {
        createSession(environment: environment) {
            AppSceneView(app)
        }
    }

    /// Creates a WinUI 3 session for the `App` registered via `TepAppLauncher.register(_:)`.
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

    public func dispatchEventJSON(sessionID: UInt64, eventJSON: String) -> String? {
        guard let session = sessions[sessionID],
              let data = eventJSON.data(using: .utf8) else {
            return nil
        }
        do {
            TepUIThread.drainMainQueue()
            try session.backend.applyInboundEventJSON(data)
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

    public func destroySession(id: UInt64) {
        if let session = sessions.removeValue(forKey: id) {
            session.reconciler.unmount()
        }
    }
}

// MARK: - C-ABI Entry Points (Called by WinUI 3 Host on DispatcherQueue UI Thread)

private func allocateWinUICString(_ string: String) -> UnsafeMutablePointer<CChar> {
    let utf8 = Array(string.utf8CString)
    let buffer = UnsafeMutablePointer<CChar>.allocate(capacity: utf8.count)
    buffer.initialize(from: utf8, count: utf8.count)
    return buffer
}

@_cdecl("tepui_winui_abi_version")
public func tepui_winui_abi_version() -> UInt32 {
    TepWinUIABI.version
}

@_cdecl("tepui_winui_drain_batch")
public func tepui_winui_drain_batch(_ sessionID: UInt64) -> UnsafeMutablePointer<CChar>? {
    let json: String? = TepUIThread.withUIThread {
        TepWinUISessionRegistry.shared.drainBatchJSON(sessionID: sessionID)
    } ?? nil
    return json.map(allocateWinUICString)
}

@_cdecl("tepui_winui_dispatch_event")
public func tepui_winui_dispatch_event(
    _ sessionID: UInt64,
    _ eventJSON: UnsafePointer<CChar>?
) -> UnsafeMutablePointer<CChar>? {
    guard let eventJSON else { return nil }
    let jsonStr = String(cString: eventJSON)
    let diff: String? = TepUIThread.withUIThread {
        TepWinUISessionRegistry.shared.dispatchEventJSON(
            sessionID: sessionID,
            eventJSON: jsonStr
        )
    } ?? nil
    return diff.map(allocateWinUICString)
}

@_cdecl("tepui_winui_set_color_scheme")
public func tepui_winui_set_color_scheme(
    _ sessionID: UInt64,
    _ isDark: Int32
) -> UnsafeMutablePointer<CChar>? {
    let diff: String? = TepUIThread.withUIThread {
        TepWinUISessionRegistry.shared.setColorSchemeJSON(
            sessionID: sessionID,
            isDark: isDark != 0
        )
    } ?? nil
    return diff.map(allocateWinUICString)
}

@_cdecl("tepui_winui_destroy_session")
public func tepui_winui_destroy_session(_ sessionID: UInt64) {
    _ = TepUIThread.withUIThread {
        TepWinUISessionRegistry.shared.destroySession(id: sessionID)
    }
}

@_cdecl("tepui_winui_string_free")
public func tepui_winui_string_free(_ ptr: UnsafeMutablePointer<CChar>?) {
    ptr?.deallocate()
}

@_cdecl("tepui_winui_set_wakeup_callback")
public func tepui_winui_set_wakeup_callback(
    _ callback: (@convention(c) (UnsafeMutableRawPointer?) -> Void)?,
    _ userdata: UnsafeMutableRawPointer?
) {
    TepUIThread.setWakeupCallback(callback, userdata: userdata)
}

@_cdecl("tepui_winui_create_registered_app_session")
public func tepui_winui_create_registered_app_session() -> UInt64 {
    TepUIThread.withUIThread {
        TepWinUISessionRegistry.shared.createRegisteredAppSession()
    } ?? 0
}

@_cdecl("tepui_winui_enable_multi_window")
public func tepui_winui_enable_multi_window() {
    _ = TepUIThread.withUIThread {
        TepWinUISessionRegistry.shared.installMultiWindowHooks()
    }
}

@_cdecl("tepui_winui_pop_window_command")
public func tepui_winui_pop_window_command() -> UnsafeMutablePointer<CChar>? {
    let json: String? = TepUIThread.withUIThread {
        TepWinUISessionRegistry.shared.popWindowCommandJSON()
    } ?? nil
    return json.map(allocateWinUICString)
}
