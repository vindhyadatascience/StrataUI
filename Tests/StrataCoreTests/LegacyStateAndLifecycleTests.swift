import Foundation
import StrataCore
import Testing

@Suite("Legacy ObservableObject, @SceneStorage, .onDisappear & ColorScheme Sync")
@MainActor
struct LegacyStateAndLifecycleTests {
    // MARK: - ObservableObject, @Published, @StateObject, @ObservedObject, @EnvironmentObject

    private final class LegacyCounterModel: StrataCore.ObservableObject {
        @StrataCore.Published var count: Int = 0
        @StrataCore.Published var label: String = "Alpha"
        let instanceID = UUID()
    }

    private struct ChildObservedView: View {
        @ObservedObject var model: LegacyCounterModel
        @EnvironmentObject var shared: LegacyCounterModel

        var body: some View {
            VStack {
                Text("Observed: \(model.label)=\(model.count)")
                Text("EnvObj: \(shared.label)=\(shared.count)")
                TextField("Label", text: $model.label)
                Button("Bump Shared") {
                    shared.count += 1
                }
            }
        }
    }

    private struct StateObjectHost: View {
        @StateObject private var owned = LegacyCounterModel()
        let externalTag: String

        var body: some View {
            VStack {
                Text("Owned[\(externalTag)]: \(owned.count) (\(owned.instanceID.uuidString.prefix(4)))")
                Button("Inc Owned") {
                    owned.count += 1
                }
            }
        }
    }

    @Test("@StateObject persists across parent updates and @Published triggers live re-renders")
    func stateObjectPersistenceAndPublished() {
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)

        reconciler.mount(StateObjectHost(externalTag: "v1"))
        let firstText = backend.findWidgets(where: { $0.descriptor.kind == .text }).first?.descriptor.properties.text ?? ""
        #expect(firstText.hasPrefix("Owned[v1]: 0 ("))

        let incBtn = backend.findWidgets(where: { $0.descriptor.properties.title == "Inc Owned" }).first!
        backend.tap(incBtn.handle)
        reconciler.flushIfNeeded()

        let afterTapText = backend.findWidgets(where: { $0.descriptor.kind == .text }).first?.descriptor.properties.text ?? ""
        #expect(afterTapText.hasPrefix("Owned[v1]: 1 ("))

        // Parent update must keep the exact same @StateObject instance and count
        reconciler.update(StateObjectHost(externalTag: "v2"))
        let afterUpdateText = backend.findWidgets(where: { $0.descriptor.kind == .text }).first?.descriptor.properties.text ?? ""
        #expect(afterUpdateText.hasPrefix("Owned[v2]: 1 ("))
        #expect(afterTapText.suffix(6) == afterUpdateText.suffix(6))
    }

    @Test("@ObservedObject and @EnvironmentObject re-render on @Published edits and support $object bindings")
    func observedAndEnvironmentObjectReactivity() {
        let localModel = LegacyCounterModel()
        let envModel = LegacyCounterModel()
        envModel.label = "Global"

        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(
            ChildObservedView(model: localModel)
                .environmentObject(envModel)
        )

        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "Observed: Alpha=0" }).count == 1)
        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "EnvObj: Global=0" }).count == 1)

        // Two-way $model.label binding updates @Published property and re-renders
        let field = backend.findWidgets(where: { $0.descriptor.kind == .textField }).first!
        backend.enterText(field.handle, text: "Renamed")
        reconciler.flushIfNeeded()
        #expect(localModel.label == "Renamed")
        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "Observed: Renamed=0" }).count == 1)

        // Mutating @EnvironmentObject triggers re-render
        let bumpBtn = backend.findWidgets(where: { $0.descriptor.properties.title == "Bump Shared" }).first!
        backend.tap(bumpBtn.handle)
        reconciler.flushIfNeeded()
        #expect(envModel.count == 1)
        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "EnvObj: Global=1" }).count == 1)

        // Direct external mutation on @Published also updates the view
        localModel.count = 99
        reconciler.flushIfNeeded()
        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "Observed: Renamed=99" }).count == 1)
    }

    // MARK: - .onDisappear

    private struct DisappearHost: View {
        @State private var showChild = true
        let onChildDisappear: @MainActor () -> Void

        var body: some View {
            VStack {
                if showChild {
                    Text("Visible Child")
                        .onDisappear {
                            onChildDisappear()
                        }
                }
                Button("Hide Child") {
                    showChild = false
                }
            }
        }
    }

    @Test(".onDisappear fires when conditional branches unmount and when reconciler unmounts")
    func onDisappearLifecycle() {
        var disappearCount = 0
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)

        reconciler.mount(DisappearHost { disappearCount += 1 })
        #expect(disappearCount == 0)

        let hideBtn = backend.findWidgets(where: { $0.descriptor.properties.title == "Hide Child" }).first!
        backend.tap(hideBtn.handle)
        reconciler.flushIfNeeded()
        #expect(disappearCount == 1)

        // Unmounting an active view also fires .onDisappear
        var rootDisappearCount = 0
        reconciler.mount(Text("Root").onDisappear { rootDisappearCount += 1 })
        #expect(rootDisappearCount == 0)
        reconciler.unmount()
        #expect(rootDisappearCount == 1)
    }

    // MARK: - @SceneStorage (Isolated Per-Window Persistence)

    private struct SceneDraftView: View {
        @SceneStorage("draft.title") private var title = "Untitled"
        @SceneStorage("draft.note") private var optionalNote: String?

        var body: some View {
            VStack {
                Text("Scene: \(title) | \(optionalNote ?? "nil")")
                Button("Save Draft") {
                    title = "Report"
                    optionalNote = "Ready"
                }
            }
        }
    }

    @Test("@SceneStorage isolates per-window state across separate Reconcilers")
    func sceneStorageIsolation() {
        let backend1 = MockBackend()
        let window1 = Reconciler(backend: backend1)
        let backend2 = MockBackend()
        let window2 = Reconciler(backend: backend2)

        window1.mount(SceneDraftView())
        window2.mount(SceneDraftView())

        let save1 = backend1.findWidgets(where: { $0.descriptor.properties.title == "Save Draft" }).first!
        backend1.tap(save1.handle)
        window1.flushIfNeeded()

        #expect(backend1.findWidgets(where: { $0.descriptor.properties.text == "Scene: Report | Ready" }).count == 1)
        // Window 2 remains isolated with its own scene storage
        #expect(backend2.findWidgets(where: { $0.descriptor.properties.text == "Scene: Untitled | nil" }).count == 1)
    }

    // MARK: - Dynamic OS ColorScheme Sync & .preferredColorScheme

    private struct ThemeAwareView: View {
        @Environment(\.colorScheme) private var colorScheme
        @State private var counter = 0

        var body: some View {
            VStack {
                Text("Scheme: \(colorScheme.rawValue) | Count: \(counter)")
                Button("Bump") { counter += 1 }
                ThemeOverrideChild()
                    .preferredColorScheme(.dark)
            }
        }
    }

    private struct ThemeOverrideChild: View {
        @Environment(\.colorScheme) private var colorScheme

        var body: some View {
            Text("Forced: \(colorScheme.rawValue)")
        }
    }

    @Test("Reconciler.setColorScheme updates @Environment(\\.colorScheme) live without losing @State")
    func dynamicColorSchemeSync() {
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(ThemeAwareView())

        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "Scheme: light | Count: 0" }).count == 1)
        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "Forced: dark" }).count == 1)

        let bumpBtn = backend.findWidgets(where: { $0.descriptor.properties.title == "Bump" }).first!
        backend.tap(bumpBtn.handle)
        reconciler.flushIfNeeded()
        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "Scheme: light | Count: 1" }).count == 1)

        // OS switches to dark mode: @Environment(\.colorScheme) updates while @State counter == 1 survives!
        reconciler.setColorScheme(.dark)
        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "Scheme: dark | Count: 1" }).count == 1)
    }
}
