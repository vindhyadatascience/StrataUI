import Testing
@testable import TepCore

/// Labels in a phone's bar show their icon, as on iPhone.
@MainActor
@Suite("Labels in bars")
struct BarLabelTests {
    private struct Page: View {
        var body: some View {
            Text("Page").toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Menu { Button("Paste", systemImage: "clipboard") {} } label: { Label("Import", systemImage: "square.and.arrow.down") }
                }
                ToolbarItem(placement: .primaryAction) { Menu("Sort", systemImage: "arrow.up.arrow.down") { Text("By name") } }
                ToolbarItem(placement: .primaryAction) { Button("Add", systemImage: "plus") {} }
                ToolbarItem(placement: .primaryAction) { Label("Star", systemImage: "star").labelStyle(.titleAndIcon) }
                ToolbarItem(placement: .primaryAction) { Label("Odd", systemImage: "no.such.symbol") }
            }
        }
    }

    private func words(_ labels: _BarLabels) -> Set<String> {
        let backend = MockBackend(autoFlush: true)
        var environment = EnvironmentValues()
        environment._barLabels = labels
        let reconciler = Reconciler(backend: backend, environment: environment)
        reconciler.mount(Page())
        defer { reconciler.unmount() }
        return Set(backend.widgets.values.flatMap { [$0.descriptor.properties.title, $0.descriptor.properties.text] }.compactMap { $0 }.filter { !$0.isEmpty })
    }

    @Test("Only icons show in a phone's bar, unless there is a style or no icon. Menus keep their words")
    func labels() {
        #expect(words(.icons) == ["Page", "Paste", "By name", "Star", "Odd"])
        #expect(words(.asWritten) == ["Page", "Import", "Paste", "Sort", "By name", "Add", "Star", "Odd"])
    }
}
