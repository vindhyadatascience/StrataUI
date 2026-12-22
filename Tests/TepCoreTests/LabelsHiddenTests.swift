@testable import TepCore
import Testing

private struct LabelsHiddenApp: App {
    init() {}
    var body: some Scene {
        WindowGroup("Labels") {
            VStack {
                VStack {
                    Picker("Sort", selection: .constant(1)) { Text("Median").tag(1) }
                }
                .labelsHidden()
                Toggle("Shown", isOn: .constant(true))
            }
        }
    }
}

@Suite("labelsHidden")
@MainActor
struct LabelsHiddenTests {
    @Test("It reaches the controls inside, which keep their title for assistive technologies")
    func reachesControlsInside() throws {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(app: LabelsHiddenApp())
        let widgets = backend.widgets.values.map(\.descriptor)
        let picker = try #require(widgets.first { $0.kind == .picker })
        #expect(picker.properties.labelsHidden == true && picker.properties.title == "Sort")
        let toggle = try #require(widgets.first { $0.kind == .toggle })
        #expect(toggle.properties.labelsHidden == nil)
    }
}
