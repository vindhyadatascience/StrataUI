@testable import TepCore
import Testing

private struct UnavailableApp: App {
    init() {}
    var body: some Scene {
        WindowGroup("Unavailable") {
            VStack {
                ContentUnavailableView {
                    Label("Nothing Here", systemImage: "tray")
                } description: {
                    Text("Add something first.")
                } actions: {
                    Label("Help", systemImage: "questionmark.circle")
                }
            }
        }
    }
}

@Suite("ContentUnavailableView labels")
@MainActor
struct ContentUnavailableLabelTests {
    @Test("The label stacks a large icon over its title; labels elsewhere stay in a row")
    func labelStacks() throws {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(app: UnavailableApp())
        let widgets = backend.widgets.values.map(\.descriptor)
        let icon = try #require(widgets.first { $0.kind == .image && $0.properties.systemImage == "tray" })
        #expect(icon.properties.foregroundColor == .secondary)
        let message = try #require(widgets.first { $0.properties.text == "Add something first." })
        #expect(message.properties.textAlignment == .center)
        #expect(message.properties.foregroundColor == .secondary)
        #expect(widgets.filter { $0.kind == .hStack }.count == 1)
    }
}
