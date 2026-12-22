import Foundation
import Testing
@testable import TepAndroid
@testable import TepCore

@MainActor
@Suite("Scene phase and saved scenes")
struct AppLifecycleTests {
    private struct Draft: View {
        @Environment(\.scenePhase) private var phase
        @SceneStorage("draft") private var draft = "empty"
        @SceneStorage("count") private var count = 0
        let log: (String) -> Void

        var body: some View {
            VStack {
                Text(verbatim: "\(draft) \(count)")
                Button("Write") { draft = "written"; count += 1 }
            }
            .onAppear { log("appear \(phase)") }
            .onChange(of: phase) { old, new in log("\(old) to \(new)") }
        }
    }

    @Test("The phase reaches views, which hear of each change")
    func phaseReachesViews() {
        var log: [String] = []
        let reconciler = Reconciler(backend: MockBackend())
        reconciler.mount(Draft { log.append($0) })
        reconciler.setScenePhase(.inactive)
        reconciler.setScenePhase(.background)
        reconciler.setScenePhase(.background)
        reconciler.setScenePhase(.active)
        #expect(log == ["appear active", "active to inactive", "inactive to background", "background to active"])
        #expect(ScenePhase.background < .inactive && ScenePhase.inactive < .active)
        reconciler.unmount()
    }

    @Test("The app is as active as its most active window, and says so as UIKit and AppKit do")
    func appPhase() {
        let center = NotificationCenter()
        let app = TepAppLifecycle(center: center)
        nonisolated(unsafe) var names: [String] = []
        let token = center.addObserver(forName: nil, object: nil, queue: nil) { note in
            if note.name.rawValue.hasPrefix("UI") { names.append(note.name.rawValue) }
        }
        defer { center.removeObserver(token) }
        final class Window {}
        let first = Window(), second = Window()
        #expect(app.phase == .active)
        app.windowChanged(ObjectIdentifier(first), to: .active)
        app.windowChanged(ObjectIdentifier(second), to: .inactive)
        #expect(names == ["UIApplicationDidBecomeActiveNotification"])
        names = []
        app.windowChanged(ObjectIdentifier(first), to: .inactive)
        app.windowChanged(ObjectIdentifier(first), to: .background)
        #expect(app.phase == .inactive)
        app.windowClosed(ObjectIdentifier(second))
        #expect(app.phase == .background)
        app.windowChanged(ObjectIdentifier(first), to: .active)
        #expect(names == [
            "UIApplicationWillResignActiveNotification", "UIApplicationDidEnterBackgroundNotification",
            "UIApplicationWillEnterForegroundNotification", "UIApplicationDidBecomeActiveNotification",
        ])
    }

    @Test("Android: UserDefaults are kept in the app's own files, without registered defaults")
    func savedDefaults() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("tepui-\(UUID().uuidString)")
        let name = "tepui.tests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer {
            defaults.removePersistentDomain(forName: name)
            try? FileManager.default.removeItem(at: directory)
        }
        let set = ["flag", "count", "ratio", "names", "date"]
        let date = Date(timeIntervalSince1970: 1_000_000)
        defaults.register(defaults: ["registered": 1])
        defaults.set(true, forKey: "flag"); defaults.set(3, forKey: "count"); defaults.set(0.5, forKey: "ratio")
        defaults.set(["a", "b"], forKey: "names"); defaults.set(date, forKey: "date")
        SavedDefaults(directory: directory) { _, _ in set }.save(defaults, suite: name)

        for key in set { defaults.removeObject(forKey: key) }
        SavedDefaults(directory: directory) { _, _ in set }.load(defaults, suite: name)
        #expect(defaults.bool(forKey: "flag") && defaults.integer(forKey: "count") == 3 && defaults.double(forKey: "ratio") == 0.5)
        #expect(defaults.stringArray(forKey: "names") == ["a", "b"] && defaults.object(forKey: "date") as? Date == date)
        let file = try #require(FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil).first)
        #expect(try !String(contentsOf: file, encoding: .utf8).contains("registered"))
    }

    @Test("Android: scene storage survives the end of the process, and belongs to its window")
    func sceneStorageIsRestored() throws {
        struct Batch: Decodable {
            struct Item: Decodable { let op: String; let handle: UInt64?; let text: String?; let widget: Widget? }
            struct Widget: Decodable { let kind: String; let text: String? }
            let mutations: [Item]
        }
        let registry = TepAndroidSessionRegistry.shared
        func items(_ json: String?) throws -> [Batch.Item] {
            try JSONDecoder().decode(Batch.self, from: Data(#require(json).utf8)).mutations
        }
        func start() throws -> (id: UInt64, items: [Batch.Item]) {
            let id = registry.createSession { Draft { _ in } }
            return (id, try items(registry.drainBatchJSON(sessionID: id)))
        }
        let first = try start()
        defer { registry.destroySession(id: first.id) }
        #expect(first.items.contains { $0.widget?.text == "empty 0" })
        let button = try #require(first.items.first { $0.widget?.kind == "button" }?.handle)
        _ = registry.dispatchEventJSON(sessionID: first.id, eventJSON: #"{"type":"click","handle":\#(button)}"#)
        let background = try items(registry.setScenePhaseJSON(sessionID: first.id, phase: .background))
        let state = try #require(background.first { $0.op == "sceneState" }?.text)

        registry.restoreScene(state)
        let restored = try start(), other = try start()
        defer { registry.destroySession(id: restored.id); registry.destroySession(id: other.id) }
        #expect(restored.items.contains { $0.widget?.text == "written 1" })
        #expect(other.items.contains { $0.widget?.text == "empty 0" })
    }
}
