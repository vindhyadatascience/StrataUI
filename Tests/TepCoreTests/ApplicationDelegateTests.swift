import Foundation
import Testing
@testable import TepCore

#if !((os(iOS) || os(tvOS) || os(visionOS) || os(watchOS)) && canImport(UIKit))

@MainActor private var log: [String] = []

// As apps write them: no `required`, no TepUI types.
private class AppDelegate: NSObject, UIApplicationDelegate, TepCombine.ObservableObject {
    private let started = "started"
    var numbers = [1, 2, 3]

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        log.append("launched \(started) \(numbers) \(application.delegate === self)")
        application.registerForRemoteNotifications()
        return true
    }
    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: any Error) { log.append("no push") }
    func applicationDidBecomeActive(_ application: UIApplication) { log.append("active") }
    func applicationWillResignActive(_ application: UIApplication) { log.append("resign") }
    func applicationDidEnterBackground(_ application: UIApplication) { log.append("background") }
    func applicationWillEnterForeground(_ application: UIApplication) { log.append("foreground") }
    func applicationWillTerminate(_ application: UIApplication) { log.append("quit") }

    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: connectingSceneSession.configuration.name, sessionRole: connectingSceneSession.role)
        configuration.delegateClass = SceneDelegate.self
        return configuration
    }
}

private class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    let name = "scene"
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) { log.append("\(name) connected") }
    func sceneDidBecomeActive(_ scene: UIScene) { log.append("\(name) active") }
}

private class OldDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?
    let value = 7
}

private class WithInit: NSObject, UIApplicationDelegate {
    let value: Int
    override init() {
        value = 42
        super.init()
    }
}

private struct DelegateApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate
    init() { log.append("App.init") }
    var body: some Scene {
        log.append("body \(delegate.numbers.count)")
        return WindowGroup { Text("Hello") }
    }
}

private struct ImplicitApp: App {
    @UIApplicationDelegateAdaptor private var delegate: OldDelegate
    var body: some Scene { WindowGroup { Text("\(delegate.value)") } }
}

private final class Model: TepCombine.ObservableObject { @TepCombine.Published var count = 0 }

private struct Counter: View {
    @State private var count = 0
    var body: some View { Button("Count \(count)") { count += 1 } }
}

private struct Hosted: UIViewControllerRepresentable {
    @Environment(\.layoutDirection) private var direction
    @State private var suffix = "!"
    let title: String
    func makeUIViewController(context: Context) -> UIViewController {
        let outer = UIViewController(), inner = UIHostingController(rootView: AnyView(EmptyView()))
        outer.addChild(inner)
        outer.view.addSubview(inner.view)
        return outer
    }
    func updateUIViewController(_ controller: UIViewController, context: Context) {
        (controller.children[0] as? UIHostingController<AnyView>)?.rootView = AnyView(VStack { Text(title); Text("\(direction)\(suffix)"); Counter() })
    }
}

private struct HostedParent: View {
    @State private var title = "one"
    var body: some View { VStack { Button("Rename") { title = "two" }; Hosted(title: title).environment(\.layoutDirection, .rightToLeft) } }
}

@MainActor private func titles(_ backend: MockBackend) -> [String] {
    backend.findWidgets { _ in true }.flatMap { [$0.descriptor.properties.title, $0.descriptor.properties.text].compactMap { $0 } }
}

@Suite("App delegates", .serialized)
@MainActor
struct ApplicationDelegateTests {
    @Test("An app's own delegate is created once and called at launch, on activity and on quitting")
    func delegateIsCalled() {
        defer { TepApplicationDelegates.shared.reset() }
        TepApplicationDelegates.shared.reset()
        log = []
        Reconciler(backend: MockBackend(autoFlush: true)).mount(app: DelegateApp())
        let first = DelegateApp().delegate
        #expect(first === DelegateApp().delegate)
        #expect(Array(log.prefix(5)) == ["App.init", "launched started [1, 2, 3] true", "no push", "scene connected", "body 3"])
        #expect(log.filter { $0.hasPrefix("launched") }.count == 1)

        log = []
        let lifecycle = TepAppLifecycle(center: NotificationCenter(), delegates: .shared)
        let window = NSObject()
        for phase in [ScenePhase.active, .inactive, .background, .active] { lifecycle.windowChanged(ObjectIdentifier(window), to: phase) }
        lifecycle.willTerminate()
        #expect(log == ["active", "scene active", "resign", "background", "foreground", "active", "scene active", "quit"])
    }

    @Test("Delegates based on UIResponder or with their own init() are created too")
    func otherDelegates() {
        defer { TepApplicationDelegates.shared.reset() }
        let backend = MockBackend(autoFlush: true)
        Reconciler(backend: backend).mount(app: ImplicitApp())
        #expect(titles(backend).contains("7"))
        #expect((TepClassFactory.make(WithInit.self) as? WithInit)?.value == 42)
    }

    @Test("UIHostingController shows its SwiftUI view, with its state, inside a representable")
    func hosting() {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(HostedParent())
        func titles() -> [String] { TepCoreTests.titles(backend) }
        func press(_ title: String) {
            if let node = backend.findWidgets(where: { $0.descriptor.kind == .button && $0.descriptor.properties.title == title }).first { backend.tap(node.handle) }
            reconciler.flushIfNeeded()
        }
        #expect(titles().contains("one") && titles().contains("Count 0"))
        #expect(titles().contains("rightToLeft!"), "@Environment and @State work in the representable itself")
        press("Count 0")
        #expect(titles().contains("Count 1"))
        press("Rename")
        #expect(titles().contains("two") && titles().contains("Count 1") && !titles().contains("one"))
    }
}
#endif
