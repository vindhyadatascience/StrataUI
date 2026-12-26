import TepCore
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

    @Test("Rows of a selecting list are selected by their id, also in sections and in views of the app")
    func rowsSelectById() throws {
        struct Extra: View {
            var body: some View { ForEach(["d"], id: \.self) { Text($0) } }
        }
        struct Rows: View {
            @State var one: String? = "b"
            @State var many: Set<Int> = [2]
            var body: some View {
                List(selection: $one) {
                    ForEach(["First"], id: \.self) { title in
                        Section(title) { ForEach(["a", "b"], id: \.self) { Text($0) } }
                    }
                    Extra()
                    ForEach(["c"], id: \.self) { row in HStack { ForEach(["a"], id: \.self) { Text("\(row)-\($0)") } } }
                }
                List([1, 2], id: \.self, selection: $many) { Text("n\($0)") }
                List(["x"], id: \.self) { Text($0) }
            }
        }
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        defer { withExtendedLifetime(reconciler) {} }
        reconciler.mount(Rows())
        func row(_ text: String) -> WidgetProperties? {
            backend.widgets.values.first { $0.descriptor.properties.text == text }?.descriptor.properties
        }
        func select(_ text: String) throws {
            let index = try #require(row(text)?.listRowIndex)
            func holds(_ handle: WidgetHandle) -> Bool {
                guard let widget = backend.widgets[handle] else { return false }
                return widget.descriptor.properties.text == text || widget.children.contains(where: holds)
            }
            backend.selectOption(try #require(backend.widgets.first { $0.value.descriptor.kind == .list && holds($0.key) }?.key), index: index)
        }
        func selected() -> [String] { ["a", "b", "d", "n1", "n2"].filter { row($0)?.listRowIsSelected == true } }
        #expect(selected() == ["b", "n2"])
        #expect(row("x")?.listRowIndex == nil && row("c-a")?.listRowIndex == nil)
        #expect(backend.widgets.values.contains { $0.descriptor.kind == .hStack && $0.descriptor.properties.listRowIndex != nil })
        try select("a")
        try select("n1")
        #expect(selected() == ["a", "n1", "n2"])
        try select("d")
        try select("n2")
        #expect(selected() == ["d", "n1"])
    }

    @Test("Tagged rows of a list with a Set selection are selected together, by their tag before their id")
    func taggedRows() throws {
        struct Rows: View {
            @State var picks: Set<Int> = [1]
            var body: some View {
                List(selection: $picks) {
                    Text("a").tag(1)
                    ForEach([1, 2], id: \.self) { Text("e\($0)").tag($0 + 10) }
                    Section("s") { Text("b").tag(2) }
                    Text("wrong type").tag("3")
                }
            }
        }
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        defer { withExtendedLifetime(reconciler) {} }
        reconciler.mount(Rows())
        func row(_ text: String) -> WidgetProperties? {
            backend.widgets.values.first { $0.descriptor.properties.text == text }?.descriptor.properties
        }
        let list = try #require(backend.widgets.first { $0.value.descriptor.kind == .list }?.key)
        func selected() -> [String] { ["a", "b", "e1", "e2"].filter { row($0)?.listRowIsSelected == true } }
        #expect(selected() == ["a"])
        for text in ["b", "e2"] { backend.selectOption(list, index: try #require(row(text)?.listRowIndex)) }
        #expect(selected() == ["a", "b", "e2"])
        backend.selectOption(list, index: try #require(row("a")?.listRowIndex))
        #expect(selected() == ["b", "e2"])
        #expect(row("wrong type")?.listRowIndex == nil)
    }

    @Test("A tag inside a row's own view goes before its id, also under a modifier", arguments: [0, 1, 2, 3])
    func tagInsideRow(form: Int) throws {
        struct Row: View {
            let name: String
            var body: some View { HStack { Text(name) }.tag("tag \(name)") }
        }
        struct Menu: ViewModifier {
            func body(content: Content) -> some View { content.contextMenu { Button("Open") {} } }
        }
        struct Rows: View {
            let form: Int
            let picked: (Set<String>) -> Void
            @State var picks: Set<String> = []
            var body: some View {
                List(selection: $picks) {
                    ForEach(["a", "b"], id: \.self) { name in
                        switch form {
                        case 0: Row(name: name)
                        case 1: Row(name: name).contextMenu { Button("Open") {} }
                        case 2: Row(name: name).modifier(Menu())
                        default: Text(name).tag("tag \(name)").modifier(Menu())
                        }
                    }
                }
                .onChange(of: picks) { _, now in picked(now) }
            }
        }
        final class Box { var picks: Set<String> = [] }
        let box = Box()
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        defer { withExtendedLifetime(reconciler) {} }
        reconciler.mount(Rows(form: form, picked: { box.picks = $0 }))
        let list = try #require(backend.widgets.first { $0.value.descriptor.kind == .list }?.key)
        // What the list has as its rows: the menu, where there is one.
        func rows() -> [WidgetProperties] {
            (backend.widgets[list]?.children ?? []).compactMap { backend.widgets[$0]?.descriptor.properties }
        }
        let indices = rows().compactMap(\.listRowIndex)
        #expect(indices.count == 2)
        #expect(rows().allSatisfy { $0.listRowIsSelected != true })
        backend.selectOption(list, index: try #require(indices.first))
        #expect(box.picks == ["tag a"])
        #expect(rows().map { $0.listRowIsSelected == true } == [true, false])
        backend.selectOption(list, index: try #require(indices.last))
        #expect(box.picks == ["tag a", "tag b"])
        #expect(rows().map { $0.listRowIsSelected == true } == [true, true])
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

    private struct TaggedSidebar: View {
        @State private var selection: Category? = .food
        var body: some View {
            VStack {
                List(selection: $selection) {
                    ForEach(Category.allCases) { category in
                        Label(category.rawValue, systemImage: "fork.knife").tag(category)
                    }
                }
                Text(selection.map { "Showing \($0.rawValue)" } ?? "Pick a category")
            }
        }
    }

    @Test("A tagged row in a selecting list is a selectable row that sets the selection")
    func taggedRowSelects() throws {
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(TaggedSidebar())

        func contains(_ root: WidgetHandle, _ target: WidgetHandle) -> Bool {
            root == target || (backend.widgets[root]?.children ?? []).contains { contains($0, target) }
        }
        func row(_ title: String) -> MockBackend.WidgetRecord? {
            backend.findWidgets(where: { $0.descriptor.kind == .navigationLink }).first { record in
                backend.findWidgets(where: { $0.descriptor.properties.title == title || $0.descriptor.properties.text == title })
                    .contains { contains(record.handle, $0.handle) }
            }
        }
        #expect(row("Food")?.descriptor.properties.isSelected == true)
        #expect(row("Drinks")?.descriptor.properties.isSelected == false)

        backend.tap(try #require(row("Drinks")).handle)
        reconciler.flushIfNeeded()
        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "Showing Drinks" }).count == 1)
        #expect(row("Drinks")?.descriptor.properties.isSelected == true)
        #expect(row("Food")?.descriptor.properties.isSelected == false)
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
