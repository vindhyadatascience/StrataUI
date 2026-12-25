import CTepRuntimeShims
import Foundation
import TepCombine

// App and scene delegates. An app that keeps `@UIApplicationDelegateAdaptor` or
// `@NSApplicationDelegateAdaptor` has its delegate created once, and called at launch, when the app
// comes to the front or leaves it, and when it quits.

// MARK: - Creating a delegate from its type

public protocol TepApplicationDelegateInitializable: AnyObject {
    init()
}

/// Calls `init()` of a class that is only known by its type.
///
/// Swift allows `type.init()` for `required` initializers only. `NSObject`'s is one in Objective-C but
/// not in Foundation for other platforms, and an app's delegate doesn't declare it so. The initializer
/// is in the class's method table all the same, where any `NSObject` subclass has its own; this finds it
/// there. The layout is Swift's stable ABI (docs/ABI/TypeMetadata.rst in the Swift repository).
@MainActor
enum TepClassFactory {
    static func make(_ type: AnyClass) -> AnyObject? {
        if let type = type as? any TepApplicationDelegateInitializable.Type { return type.init() }
        #if canImport(ObjectiveC)
        if let type = type as? NSObject.Type { return type.init() }
        #endif
        for root in roots where isSubclass(type, of: root) {
            guard let offset = initializerOffset(in: root) else { continue }
            let own = initializer(of: type, at: offset)
            // For a subclass that has no init(), Swift's own stub is there: it stops the app and names the class.
            guard let made = tepui_runtime_call_class_init(own, unsafeBitCast(type, to: UnsafeRawPointer.self)) else { return nil }
            return Unmanaged<AnyObject>.fromOpaque(made).takeRetainedValue()
        }
        return nil
    }

    /// For the message when it fails: the descriptors' flags.
    static var layout: String {
        roots.map { root in
            let word = MemoryLayout<UInt>.size
            #if canImport(ObjectiveC)
            let offset = 5 * word + 24
            #else
            let offset = 2 * word + 24
            #endif
            let descriptor = unsafeBitCast(root, to: UnsafeRawPointer.self).load(fromByteOffset: offset, as: UnsafeRawPointer?.self)
            return "\(root) " + (descriptor.map { String($0.load(as: UInt32.self), radix: 16) } ?? "none")
        }.joined(separator: ", ")
    }

    private static var roots: [AnyClass] {
        #if (os(iOS) || os(tvOS) || os(visionOS) || os(watchOS) || targetEnvironment(macCatalyst)) && canImport(UIKit)
        []
        #elseif canImport(ObjectiveC)
        [UIResponder.self]
        #else
        [NSObject.self, UIResponder.self]
        #endif
    }

    private static func isSubclass(_ type: AnyClass, of root: AnyClass) -> Bool {
        var current: AnyClass? = type
        while let each = current {
            if each == root { return true }
            current = _getSuperclass(each)
        }
        return false
    }

    private static func initializer(of type: AnyClass, at offset: Int) -> UnsafeRawPointer {
        unsafeBitCast(type, to: UnsafeRawPointer.self).load(fromByteOffset: offset, as: UnsafeRawPointer.self)
    }

    /// Where the metadata of `root` and its subclasses has the initializer, if `root` introduces just one.
    private static func initializerOffset(in root: AnyClass) -> Int? {
        let word = MemoryLayout<UInt>.size
        // Kind and superclass, with Objective-C three more words; then six fields that take 24 bytes.
        #if canImport(ObjectiveC)
        let descriptorOffset = 5 * word + 24
        #else
        let descriptorOffset = 2 * word + 24
        #endif
        let metadata = unsafeBitCast(root, to: UnsafeRawPointer.self)
        guard let descriptor = metadata.load(fromByteOffset: descriptorOffset, as: UnsafeRawPointer?.self) else { return nil }
        let flags = descriptor.load(as: UInt32.self)
        let isClass = flags & 0x1F == 16, isGeneric = flags & 0x80 != 0, hasTable = flags >> 31 == 1
        // 0: complete as compiled. 1: completed when first used, as Foundation's classes are on Windows,
        // which adds three fields before the table.
        let setup = (flags >> 16) & 0b11, hasResilientSuperclass = (flags >> 29) & 1 == 1
        guard isClass, hasTable, !isGeneric, setup <= 1, !hasResilientSuperclass else { return nil }
        let table = descriptor + (setup == 1 ? 14 : 11) * 4
        let start = Int(table.load(as: UInt32.self)), count = Int(table.load(fromByteOffset: 4, as: UInt32.self))
        let initializers = (0..<count).filter { table.load(fromByteOffset: 8 + $0 * 8, as: UInt32.self) & 0xF == 1 }
        guard initializers.count == 1 else { return nil }
        // The descriptor also says where the root's own initializer is. If the metadata has something
        // else there, this isn't the layout that it takes it for.
        let offset = (start + initializers[0]) * word
        let own = table + 8 + initializers[0] * 8 + 4
        guard own + Int(own.load(as: Int32.self)) == initializer(of: root, at: offset) else { return nil }
        return offset
    }
}

// MARK: - The app's delegates

/// Has the app's delegates, one of each type however often the `App` is created, and calls them.
@MainActor
public final class TepApplicationDelegates {
    public static let shared = TepApplicationDelegates()

    private var delegates: [ObjectIdentifier: AnyObject] = [:]
    private var launched = Set<ObjectIdentifier>()
    private var sceneDelegate: AnyObject?

    init() {}

    func delegate<D: AnyObject>(_ type: D.Type) -> D {
        if let existing = delegates[ObjectIdentifier(type)] as? D { return existing }
        guard let made = TepClassFactory.make(type) as? D else {
            fatalError("Can't create the app delegate \(type) (\(TepClassFactory.layout)): it needs an init() without parameters, and NSObject or UIResponder as its superclass. Otherwise conform it to TepApplicationDelegateInitializable.")
        }
        adopt(made)
        return made
    }

    func adopt(_ delegate: AnyObject) {
        delegates[ObjectIdentifier(type(of: delegate))] = delegate
        #if !((os(iOS) || os(tvOS) || os(visionOS) || os(watchOS) || targetEnvironment(macCatalyst)) && canImport(UIKit))
        if let delegate = delegate as? any UIApplicationDelegate { UIApplication.shared.delegate = delegate }
        #endif
        #if !(os(macOS) && !targetEnvironment(macCatalyst) && canImport(AppKit))
        if let delegate = delegate as? any NSApplicationDelegate { NSApplication.shared.delegate = delegate }
        #endif
    }

    /// Tells delegates that haven't heard it that the app has launched. The `App` exists by then, its
    /// scenes don't.
    func finishLaunching() {
        for (id, delegate) in delegates where launched.insert(id).inserted {
            #if !((os(iOS) || os(tvOS) || os(visionOS) || os(watchOS) || targetEnvironment(macCatalyst)) && canImport(UIKit))
            if let delegate = delegate as? any UIApplicationDelegate {
                _ = delegate.application(.shared, willFinishLaunchingWithOptions: nil)
                _ = delegate.application(.shared, didFinishLaunchingWithOptions: nil)
                connectScene(delegate)
            }
            #endif
            #if !(os(macOS) && !targetEnvironment(macCatalyst) && canImport(AppKit))
            if let delegate = delegate as? any NSApplicationDelegate {
                delegate.applicationWillFinishLaunching(Notification(name: NSApplication.willFinishLaunchingNotification))
                delegate.applicationDidFinishLaunching(Notification(name: NSApplication.didFinishLaunchingNotification))
            }
            #endif
        }
    }

    func reset() {
        delegates = [:]
        launched = []
        sceneDelegate = nil
        #if !((os(iOS) || os(tvOS) || os(visionOS) || os(watchOS) || targetEnvironment(macCatalyst)) && canImport(UIKit))
        UIApplication.shared.delegate = nil
        UIWindowScene.primary.delegate = nil
        #endif
        #if !(os(macOS) && !targetEnvironment(macCatalyst) && canImport(AppKit))
        NSApplication.shared.delegate = nil
        #endif
    }

    enum Event { case becameActive, willResignActive, enteredBackground, willEnterForeground, willTerminate }

    func send(_ event: Event) {
        for delegate in delegates.values {
            #if !((os(iOS) || os(tvOS) || os(visionOS) || os(watchOS) || targetEnvironment(macCatalyst)) && canImport(UIKit))
            if let delegate = delegate as? any UIApplicationDelegate {
                switch event {
                case .becameActive: delegate.applicationDidBecomeActive(.shared)
                case .willResignActive: delegate.applicationWillResignActive(.shared)
                case .enteredBackground: delegate.applicationDidEnterBackground(.shared)
                case .willEnterForeground: delegate.applicationWillEnterForeground(.shared)
                case .willTerminate: delegate.applicationWillTerminate(.shared)
                }
            }
            #endif
            #if !(os(macOS) && !targetEnvironment(macCatalyst) && canImport(AppKit))
            if let delegate = delegate as? any NSApplicationDelegate {
                switch event {
                case .becameActive:
                    delegate.applicationWillBecomeActive(Notification(name: NSApplication.willBecomeActiveNotification))
                    delegate.applicationDidBecomeActive(Notification(name: NSApplication.didBecomeActiveNotification))
                case .willResignActive:
                    delegate.applicationWillResignActive(Notification(name: NSApplication.willResignActiveNotification))
                    delegate.applicationDidResignActive(Notification(name: NSApplication.didResignActiveNotification))
                case .enteredBackground, .willEnterForeground: break
                case .willTerminate: delegate.applicationWillTerminate(Notification(name: NSApplication.willTerminateNotification))
                }
            }
            #endif
        }
        #if !((os(iOS) || os(tvOS) || os(visionOS) || os(watchOS) || targetEnvironment(macCatalyst)) && canImport(UIKit))
        if let scene = sceneDelegate as? any UISceneDelegate {
            switch event {
            case .becameActive: scene.sceneDidBecomeActive(UIWindowScene.primary)
            case .willResignActive: scene.sceneWillResignActive(UIWindowScene.primary)
            case .enteredBackground: scene.sceneDidEnterBackground(UIWindowScene.primary)
            case .willEnterForeground: scene.sceneWillEnterForeground(UIWindowScene.primary)
            case .willTerminate: scene.sceneDidDisconnect(UIWindowScene.primary)
            }
        }
        #endif
    }

    #if !((os(iOS) || os(tvOS) || os(visionOS) || os(watchOS) || targetEnvironment(macCatalyst)) && canImport(UIKit))
    /// All windows count as one scene here.
    private func connectScene(_ delegate: any UIApplicationDelegate) {
        guard sceneDelegate == nil else { return }
        let scene = UIWindowScene.primary, options = UIScene.ConnectionOptions()
        let configuration = delegate.application(.shared, configurationForConnecting: scene.session, options: options)
        guard let type = configuration.delegateClass else { return }
        guard let made = TepClassFactory.make(type) as? any UISceneDelegate else {
            fatalError("Can't create the scene delegate \(type): it needs UISceneDelegate, an init() without parameters, and NSObject or UIResponder as its superclass.")
        }
        sceneDelegate = made
        scene.delegate = made
        made.scene(scene, willConnectTo: scene.session, options: options)
    }
    #endif
}

// MARK: - UIKit

#if !((os(iOS) || os(tvOS) || os(visionOS) || os(watchOS) || targetEnvironment(macCatalyst)) && canImport(UIKit))

/// Methods that nothing calls off Apple platforms are here so that code with them compiles: those for
/// remote notifications, Home Screen quick actions, state restoration and background fetches.
/// Links go to `.onOpenURL`, as in any SwiftUI app.
@MainActor
public protocol UIApplicationDelegate: AnyObject {
    var window: UIWindow? { get set }
    func application(_ application: UIApplication, willFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool
    func applicationDidBecomeActive(_ application: UIApplication)
    func applicationWillResignActive(_ application: UIApplication)
    func applicationDidEnterBackground(_ application: UIApplication)
    func applicationWillEnterForeground(_ application: UIApplication)
    func applicationWillTerminate(_ application: UIApplication)
    func applicationDidReceiveMemoryWarning(_ application: UIApplication)
    func application(_ app: UIApplication, open url: URL, options: [UIApplication.OpenURLOptionsKey: Any]) -> Bool
    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data)
    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: any Error)
    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration
    func application(_ application: UIApplication, didDiscardSceneSessions sceneSessions: Set<UISceneSession>)
}

public extension UIApplicationDelegate {
    var window: UIWindow? { get { UIWindow.primary } set {} }
    func application(_ application: UIApplication, willFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool { true }
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool { true }
    func applicationDidBecomeActive(_ application: UIApplication) {}
    func applicationWillResignActive(_ application: UIApplication) {}
    func applicationDidEnterBackground(_ application: UIApplication) {}
    func applicationWillEnterForeground(_ application: UIApplication) {}
    func applicationWillTerminate(_ application: UIApplication) {}
    func applicationDidReceiveMemoryWarning(_ application: UIApplication) {}
    func application(_ app: UIApplication, open url: URL, options: [UIApplication.OpenURLOptionsKey: Any]) -> Bool { false }
    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {}
    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: any Error) {}
    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        connectingSceneSession.configuration
    }
    func application(_ application: UIApplication, didDiscardSceneSessions sceneSessions: Set<UISceneSession>) {}
}

extension UIApplication {
    public struct LaunchOptionsKey: RawRepresentable, Hashable, Sendable {
        public let rawValue: String
        public init(rawValue: String) { self.rawValue = rawValue }
        public static let url = LaunchOptionsKey(rawValue: "UIApplicationLaunchOptionsURLKey")
        public static let sourceApplication = LaunchOptionsKey(rawValue: "UIApplicationLaunchOptionsSourceApplicationKey")
        public static let remoteNotification = LaunchOptionsKey(rawValue: "UIApplicationLaunchOptionsRemoteNotificationKey")
        public static let shortcutItem = LaunchOptionsKey(rawValue: "UIApplicationLaunchOptionsShortcutItemKey")
        public static let userActivityDictionary = LaunchOptionsKey(rawValue: "UIApplicationLaunchOptionsUserActivityDictionaryKey")
        public static let location = LaunchOptionsKey(rawValue: "UIApplicationLaunchOptionsLocationKey")
    }

    public struct OpenURLOptionsKey: RawRepresentable, Hashable, Sendable {
        public let rawValue: String
        public init(rawValue: String) { self.rawValue = rawValue }
        public static let sourceApplication = OpenURLOptionsKey(rawValue: "UIApplicationOpenURLOptionsSourceApplicationKey")
        public static let annotation = OpenURLOptionsKey(rawValue: "UIApplicationOpenURLOptionsAnnotationKey")
        public static let openInPlace = OpenURLOptionsKey(rawValue: "UIApplicationOpenURLOptionsOpenInPlaceKey")
    }

    /// There is no push service to register with, so the delegate is told that it failed.
    public func registerForRemoteNotifications() {
        delegate?.application(self, didFailToRegisterForRemoteNotificationsWithError: CocoaError(.featureUnsupported))
    }

    public func unregisterForRemoteNotifications() {}
    public var isRegisteredForRemoteNotifications: Bool { false }

    /// The app has one icon off Apple platforms.
    public var supportsAlternateIcons: Bool { false }
    public var alternateIconName: String? { nil }

    public func setAlternateIconName(_ name: String?) async throws {
        if name != nil { throw CocoaError(.featureUnsupported) }
    }

    public func setAlternateIconName(_ name: String?, completionHandler: (@MainActor @Sendable ((any Error)?) -> Void)?) {
        completionHandler?(name == nil ? nil : CocoaError(.featureUnsupported))
    }

    public var openSessions: Set<UISceneSession> { [UIWindowScene.primary.session] }
}

/// A Home Screen quick action. No platform but Apple's shows them here.
open class UIApplicationShortcutItem: @unchecked Sendable {
    public let type: String
    public let localizedTitle: String
    public let localizedSubtitle: String?
    public let icon: UIApplicationShortcutIcon?
    public let userInfo: [String: Any]?

    public init(type: String, localizedTitle: String, localizedSubtitle: String? = nil, icon: UIApplicationShortcutIcon? = nil, userInfo: [String: Any]? = nil) {
        self.type = type
        self.localizedTitle = localizedTitle
        self.localizedSubtitle = localizedSubtitle
        self.icon = icon
        self.userInfo = userInfo
    }
}

open class UIApplicationShortcutIcon: @unchecked Sendable {
    let name: String
    public init(systemImageName: String) { name = systemImageName }
    public init(templateImageName: String) { name = templateImageName }
}

// MARK: Scenes

@MainActor
public protocol UISceneDelegate: AnyObject {
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions)
    func sceneDidDisconnect(_ scene: UIScene)
    func sceneDidBecomeActive(_ scene: UIScene)
    func sceneWillResignActive(_ scene: UIScene)
    func sceneWillEnterForeground(_ scene: UIScene)
    func sceneDidEnterBackground(_ scene: UIScene)
    func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>)
    func scene(_ scene: UIScene, continue userActivity: NSUserActivity)
}

public extension UISceneDelegate {
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {}
    func sceneDidDisconnect(_ scene: UIScene) {}
    func sceneDidBecomeActive(_ scene: UIScene) {}
    func sceneWillResignActive(_ scene: UIScene) {}
    func sceneWillEnterForeground(_ scene: UIScene) {}
    func sceneDidEnterBackground(_ scene: UIScene) {}
    func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {}
    func scene(_ scene: UIScene, continue userActivity: NSUserActivity) {}
}

@MainActor
public protocol UIWindowSceneDelegate: UISceneDelegate {
    var window: UIWindow? { get set }
    func windowScene(_ windowScene: UIWindowScene, performActionFor shortcutItem: UIApplicationShortcutItem, completionHandler: @escaping (Bool) -> Void)
}

public extension UIWindowSceneDelegate {
    var window: UIWindow? { get { UIWindow.primary } set {} }
    func windowScene(_ windowScene: UIWindowScene, performActionFor shortcutItem: UIApplicationShortcutItem, completionHandler: @escaping (Bool) -> Void) {
        completionHandler(false)
    }
}

@MainActor @preconcurrency
open class UISceneConfiguration {
    public let name: String?
    public let role: UISceneSession.Role
    open var delegateClass: AnyClass?
    open var sceneClass: AnyClass?

    public init(name: String?, sessionRole: UISceneSession.Role) {
        self.name = name
        role = sessionRole
    }
}

@MainActor @preconcurrency
open class UISceneSession: Hashable {
    public struct Role: RawRepresentable, Hashable, Sendable {
        public let rawValue: String
        public init(rawValue: String) { self.rawValue = rawValue }
        public static let windowApplication = Role(rawValue: "UIWindowSceneSessionRoleApplication")
    }

    public let role: Role = .windowApplication
    public let configuration = UISceneConfiguration(name: nil, sessionRole: .windowApplication)
    public let persistentIdentifier = UUID().uuidString
    open var userInfo: [String: Any]?
    public var scene: UIScene? { UIWindowScene.primary }

    init() {}

    nonisolated public static func == (lhs: UISceneSession, rhs: UISceneSession) -> Bool { lhs === rhs }
    nonisolated public func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }
}

extension UIScene {
    @MainActor
    public struct ConnectionOptions {
        public var shortcutItem: UIApplicationShortcutItem? { nil }
        public var urlContexts: Set<UIOpenURLContext> { [] }
        public var userActivities: Set<NSUserActivity> { [] }
        public var sourceApplication: String? { nil }
    }
}

public final class UIOpenURLContext: Hashable, Sendable {
    public let url: URL
    init(url: URL) { self.url = url }
    public static func == (lhs: UIOpenURLContext, rhs: UIOpenURLContext) -> Bool { lhs === rhs }
    public func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }
}

// MARK: The adaptor

@propertyWrapper
@MainActor @preconcurrency
public struct UIApplicationDelegateAdaptor<DelegateType: AnyObject>: @unchecked Sendable {
    public let wrappedValue: DelegateType

    @_disfavoredOverload
    public init(_ delegateType: DelegateType.Type = DelegateType.self) where DelegateType: UIApplicationDelegate {
        wrappedValue = TepApplicationDelegates.shared.delegate(delegateType)
    }

    public init(_ delegateType: DelegateType.Type = DelegateType.self) where DelegateType: TepApplicationDelegateInitializable {
        wrappedValue = TepApplicationDelegates.shared.delegate(delegateType)
    }

    public init(wrappedValue: DelegateType) {
        self.wrappedValue = wrappedValue
        TepApplicationDelegates.shared.adopt(wrappedValue)
    }
}

// MARK: Hosting SwiftUI in UIKit

/// The view of a `UIHostingController`; the representable that has it in its hierarchy shows the content.
@MainActor
final class TepHostingUIView: UIView, _TepContentHost {
    var content: AnyView { didSet { contentChanged?() } }
    var contentChanged: (() -> Void)?

    init(_ content: AnyView) {
        self.content = content
        super.init()
    }

    static func all(in view: UIView) -> [any _TepContentHost] {
        if let host = view as? TepHostingUIView { return [host] }
        return view.subviews.flatMap(all(in:))
    }
}

/// Shows its SwiftUI view when a `UIViewControllerRepresentable` or `UIViewRepresentable` returns it, or
/// a view or controller that contains its `view`.
@MainActor @preconcurrency
open class UIHostingController<Content: View>: UIViewController {
    private let host: TepHostingUIView

    open var rootView: Content {
        didSet { host.content = AnyView(rootView) }
    }

    open var preferredContentSize: CGSize = .zero
    /// The representable around it decides the size, whatever this says.
    open var sizingOptions: UIHostingControllerSizingOptions = []
    open var safeAreaRegions: SafeAreaRegions = .all

    public init(rootView: Content) {
        self.rootView = rootView
        host = TepHostingUIView(AnyView(rootView))
        super.init()
    }

    open override func loadView() { view = host }
}

public struct UIHostingControllerSizingOptions: OptionSet, Sendable {
    public let rawValue: Int
    nonisolated public init(rawValue: Int) { self.rawValue = rawValue }
    public static let preferredContentSize = Self(rawValue: 1 << 0)
    public static let intrinsicContentSize = Self(rawValue: 1 << 1)
}
#endif

/// A UIKit or AppKit view with SwiftUI content.
@MainActor
protocol _TepContentHost: AnyObject {
    var content: AnyView { get }
    var contentChanged: (() -> Void)? { get set }
}

// MARK: - AppKit

#if !(os(macOS) && !targetEnvironment(macCatalyst) && canImport(AppKit))

/// Shows its SwiftUI view when an `NSViewRepresentable` or `NSViewControllerRepresentable` returns it, or a view or
/// controller that contains it.
@MainActor @preconcurrency
open class NSHostingView<Content: View>: NSView, _TepContentHost {
    open var rootView: Content { didSet { contentChanged?() } }
    var content: AnyView { AnyView(rootView) }
    var contentChanged: (() -> Void)?
    /// The representable around it decides the size, whatever this says.
    open var sizingOptions: NSHostingSizingOptions = .standardBounds
    open var safeAreaRegions: SafeAreaRegions = .all

    public required init(rootView: Content) {
        self.rootView = rootView
        super.init()
    }
}

@MainActor
func _contentHosts(in view: NSView) -> [any _TepContentHost] {
    if let host = view as? any _TepContentHost { return [host] }
    return view.subviews.flatMap(_contentHosts(in:))
}

@MainActor @preconcurrency
open class NSHostingController<Content: View>: NSViewController {
    private let host: NSHostingView<Content>

    open var rootView: Content {
        get { host.rootView }
        set { host.rootView = newValue }
    }
    open var preferredContentSize: CGSize = .zero
    open var sizingOptions: NSHostingSizingOptions {
        get { host.sizingOptions }
        set { host.sizingOptions = newValue }
    }
    open var safeAreaRegions: SafeAreaRegions {
        get { host.safeAreaRegions }
        set { host.safeAreaRegions = newValue }
    }

    public init(rootView: Content) {
        host = NSHostingView(rootView: rootView)
        super.init()
    }

    open override func loadView() { view = host }
}

public struct NSHostingSizingOptions: OptionSet, Sendable {
    public let rawValue: Int
    nonisolated public init(rawValue: Int) { self.rawValue = rawValue }
    public static let minSize = Self(rawValue: 1 << 0)
    public static let intrinsicContentSize = Self(rawValue: 1 << 1)
    public static let maxSize = Self(rawValue: 1 << 2)
    public static let preferredContentSize = Self(rawValue: 1 << 3)
    public static let standardBounds: Self = [.minSize, .intrinsicContentSize, .maxSize]
}

/// Whether the app quits with its last window is up to the platform, so
/// `applicationShouldTerminateAfterLastWindowClosed` isn't asked. `applicationShouldTerminate` is on Linux, when the
/// main window closes, on Windows, when the last window closes, and on Android only for `NSApplication.terminate(_:)`: Android ends apps without asking.
/// Links go to `.onOpenURL`.
@MainActor
public protocol NSApplicationDelegate: AnyObject {
    func applicationWillFinishLaunching(_ notification: Notification)
    func applicationDidFinishLaunching(_ notification: Notification)
    func applicationWillBecomeActive(_ notification: Notification)
    func applicationDidBecomeActive(_ notification: Notification)
    func applicationWillResignActive(_ notification: Notification)
    func applicationDidResignActive(_ notification: Notification)
    func applicationWillTerminate(_ notification: Notification)
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool
    func application(_ application: NSApplication, open urls: [URL])
}

public extension NSApplicationDelegate {
    func applicationWillFinishLaunching(_ notification: Notification) {}
    func applicationDidFinishLaunching(_ notification: Notification) {}
    func applicationWillBecomeActive(_ notification: Notification) {}
    func applicationDidBecomeActive(_ notification: Notification) {}
    func applicationWillResignActive(_ notification: Notification) {}
    func applicationDidResignActive(_ notification: Notification) {}
    func applicationWillTerminate(_ notification: Notification) {}
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply { .terminateNow }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool { true }
    func application(_ application: NSApplication, open urls: [URL]) {}
}

extension NSApplication {
    public enum TerminateReply: UInt, Sendable { case terminateCancel, terminateNow, terminateLater }

    nonisolated public static let willFinishLaunchingNotification = Notification.Name("NSApplicationWillFinishLaunchingNotification")
    nonisolated public static let didFinishLaunchingNotification = Notification.Name("NSApplicationDidFinishLaunchingNotification")
}

@propertyWrapper
@MainActor @preconcurrency
public struct NSApplicationDelegateAdaptor<DelegateType: AnyObject>: @unchecked Sendable {
    public let wrappedValue: DelegateType

    @_disfavoredOverload
    public init(_ delegateType: DelegateType.Type = DelegateType.self) where DelegateType: NSApplicationDelegate {
        wrappedValue = TepApplicationDelegates.shared.delegate(delegateType)
    }

    public init(_ delegateType: DelegateType.Type = DelegateType.self) where DelegateType: TepApplicationDelegateInitializable {
        wrappedValue = TepApplicationDelegates.shared.delegate(delegateType)
    }

    public init(wrappedValue: DelegateType) {
        self.wrappedValue = wrappedValue
        TepApplicationDelegates.shared.adopt(wrappedValue)
    }
}
#endif

// MARK: - Where the platform has its own delegate types

#if (os(iOS) || os(tvOS) || os(visionOS) || os(watchOS) || targetEnvironment(macCatalyst)) && canImport(UIKit)
@propertyWrapper
@MainActor @preconcurrency
public struct UIApplicationDelegateAdaptor<DelegateType: NSObject>: Sendable where DelegateType: Sendable {
    public let wrappedValue: DelegateType
    public init(_ delegateType: DelegateType.Type = DelegateType.self) { wrappedValue = delegateType.init() }
}
#endif

#if os(macOS) && !targetEnvironment(macCatalyst) && canImport(AppKit)
@propertyWrapper
@MainActor @preconcurrency
public struct NSApplicationDelegateAdaptor<DelegateType: NSObject>: Sendable where DelegateType: Sendable {
    public let wrappedValue: DelegateType
    public init(_ delegateType: DelegateType.Type = DelegateType.self) { wrappedValue = delegateType.init() }
}
#endif

public extension UIApplicationDelegateAdaptor where DelegateType: TepCombine.ObservableObject {
    var projectedValue: ObservedObjectWrapper<DelegateType> { ObservedObjectWrapper(wrappedValue) }
}

public extension NSApplicationDelegateAdaptor where DelegateType: TepCombine.ObservableObject {
    var projectedValue: ObservedObjectWrapper<DelegateType> { ObservedObjectWrapper(wrappedValue) }
}

#if !canImport(ObjectiveC)
extension NSUserActivity: Hashable {
    public static func == (lhs: NSUserActivity, rhs: NSUserActivity) -> Bool { lhs === rhs }
    public func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }
}
#endif
