import StrataCore
import Testing

/// strata-637.12: in SwiftUI a NavigationLink(value:) inside List(selection:) — the usual
/// NavigationSplitView sidebar — selects its value instead of pushing it.
@Suite("NavigationLink(value:) in List(selection:)")
@MainActor
struct ListSelectionLinkTests {
    enum Category: String, CaseIterable, Hashable, Identifiable {
        case food = "Food", drinks = "Drinks"
        var id: String { rawValue }
    }

    private struct Sidebar: View {
        @State private var selection: Category?
        var body: some View {
            NavigationSplitView {
                Group {
                    List(Category.allCases, selection: $selection) { category in
                        NavigationLink(category.rawValue, value: category)
                    }
                }
                .navigationTitle("Menu")
            } detail: {
                Text(selection.map { "Showing \($0.rawValue)" } ?? "Pick a category")
            }
        }
    }

    private struct StackInRow: View {
        @State private var selection: Category?
        var body: some View {
            List(Category.allCases, selection: $selection) { category in
                NavigationStack {
                    NavigationLink("Open \(category.rawValue)", value: category.rawValue)
                        .navigationDestination(for: String.self) { Text("Pushed \($0)") }
                }
            }
        }
    }

    @Test("A value link in a selecting sidebar sets the selection and marks its row selected")
    func valueLinkSelects() {
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Sidebar())

        func link(_ title: String) -> MockBackend.WidgetRecord? {
            backend.findWidgets(where: { $0.descriptor.kind == .navigationLink && $0.descriptor.properties.title == title }).first
        }
        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "Pick a category" }).count == 1)
        backend.tap(link("Drinks")!.handle)
        reconciler.flushIfNeeded()

        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "Showing Drinks" }).count == 1)
        #expect(link("Drinks")?.descriptor.properties.isSelected == true)
        #expect(link("Food")?.descriptor.properties.isSelected == false)
    }

    @Test("A value link inside a NavigationStack in a row still pushes")
    func stackInsideRowPushes() {
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(StackInRow())

        let open = backend.findWidgets(where: { $0.descriptor.properties.title == "Open Food" }).first
        backend.tap(open!.handle)
        reconciler.flushIfNeeded()
        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "Pushed Food" }).count == 1)
    }
}
