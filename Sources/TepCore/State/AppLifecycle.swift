import Foundation

/// The phase of the whole app, from those of its windows, and the notifications UIKit and AppKit
/// post when it changes. Each window's host reports through ``Reconciler/setScenePhase(_:)``.
@MainActor
public final class TepAppLifecycle {
    public static let shared = TepAppLifecycle()

    private var phases: [ObjectIdentifier: ScenePhase] = [:]
    /// Nil until a host has reported: without one the app counts as active.
    private var reported: ScenePhase?
    private let center: NotificationCenter
    private let delegates: TepApplicationDelegates

    public convenience init(center: NotificationCenter = .default) {
        self.init(center: center, delegates: .shared)
    }

    init(center: NotificationCenter, delegates: TepApplicationDelegates) {
        self.center = center
        self.delegates = delegates
    }

    /// The most active phase of any window.
    public var phase: ScenePhase { reported ?? .active }

    func windowChanged(_ window: ObjectIdentifier, to phase: ScenePhase) {
        phases[window] = phase
        let all = phases.values
        move(to: all.contains(.active) ? .active : all.contains(.inactive) ? .inactive : .background)
    }

    /// The app keeps the phase it had with its last window, as it is not in front without one.
    func windowClosed(_ window: ObjectIdentifier) {
        guard phases.removeValue(forKey: window) != nil, let first = phases.first else { return }
        windowChanged(first.key, to: first.value)
    }

    /// For hosts to call when the app is about to quit.
    public func willTerminate() {
        delegates.send(.willTerminate)
        post("UIApplicationWillTerminate", "NSApplicationWillTerminate")
    }

    private func move(to new: ScenePhase) {
        let old = reported
        guard new != old else { return }
        reported = new
        if old == .active || (old == nil && new == .background) {
            delegates.send(.willResignActive)
            post("UIApplicationWillResignActive", "NSApplicationWillResignActive", "NSApplicationDidResignActive")
        }
        if new == .background {
            delegates.send(.enteredBackground)
            post("UIApplicationDidEnterBackground")
        }
        if old == .background {
            delegates.send(.willEnterForeground)
            post("UIApplicationWillEnterForeground")
        }
        if new == .active {
            delegates.send(.becameActive)
            post("NSApplicationWillBecomeActive", "UIApplicationDidBecomeActive", "NSApplicationDidBecomeActive")
        }
    }

    private func post(_ names: String...) {
        for name in names { center.post(name: Notification.Name("\(name)Notification"), object: nil) }
    }
}

#if !canImport(UIKit)
extension UIApplication {
    public enum State: Int, Sendable {
        case active, inactive, background
    }

    public var applicationState: State {
        switch TepAppLifecycle.shared.phase {
        case .active: .active
        case .inactive: .inactive
        case .background: .background
        }
    }

    nonisolated public static let didBecomeActiveNotification = Notification.Name("UIApplicationDidBecomeActiveNotification")
    nonisolated public static let willResignActiveNotification = Notification.Name("UIApplicationWillResignActiveNotification")
    nonisolated public static let didEnterBackgroundNotification = Notification.Name("UIApplicationDidEnterBackgroundNotification")
    nonisolated public static let willEnterForegroundNotification = Notification.Name("UIApplicationWillEnterForegroundNotification")
    nonisolated public static let willTerminateNotification = Notification.Name("UIApplicationWillTerminateNotification")
}

#endif

#if !(os(macOS) && !targetEnvironment(macCatalyst) && canImport(AppKit))
extension NSApplication {
    public var isActive: Bool { TepAppLifecycle.shared.phase == .active }

    nonisolated public static let willBecomeActiveNotification = Notification.Name("NSApplicationWillBecomeActiveNotification")
    nonisolated public static let didBecomeActiveNotification = Notification.Name("NSApplicationDidBecomeActiveNotification")
    nonisolated public static let willResignActiveNotification = Notification.Name("NSApplicationWillResignActiveNotification")
    nonisolated public static let didResignActiveNotification = Notification.Name("NSApplicationDidResignActiveNotification")
    nonisolated public static let willTerminateNotification = Notification.Name("NSApplicationWillTerminateNotification")
}
#endif
