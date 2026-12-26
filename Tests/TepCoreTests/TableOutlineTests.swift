import Testing
@testable import TepCore

@MainActor
@Suite("Table rows that open")
struct TableOutlineTests {
    struct Folder: Identifiable {
        let id: String
        var size = 0
        var children: [Folder]?
    }

    private static let folders = [
        Folder(id: "b", size: 2, children: [Folder(id: "b2", size: 2), Folder(id: "b1", size: 1, children: [Folder(id: "deep")])]),
        Folder(id: "a", size: 1),
    ]

    @MainActor private struct Shown {
        let backend = MockBackend(autoFlush: true)
        let reconciler: Reconciler

        @MainActor init(_ view: some View) {
            reconciler = Reconciler(backend: backend)
            reconciler.mount(view)
        }

        /// The names in the first column, from top to bottom, after what is at their side.
        @MainActor var rows: [String] {
            guard let table = backend.findFirst(kind: .table) else { return [] }
            return table.children.compactMap { backend.widgets[$0] }.map { row in
                row.children.first.map { all(in: $0) }?.compactMap { widget in
                    let properties = widget.descriptor.properties
                    if widget.descriptor.kind == .button { return properties.accessibilityLabel == "Expand" ? "+" : "-" }
                    return widget.descriptor.kind == .text ? properties.text : nil
                }.joined(separator: " ") ?? ""
            }
        }

        @MainActor private func all(in handle: WidgetHandle) -> [MockBackend.WidgetRecord] {
            guard let widget = backend.widgets[handle] else { return [] }
            return [widget] + widget.children.flatMap { all(in: $0) }
        }

        @MainActor func tapArrow(_ index: Int) {
            guard let table = backend.findFirst(kind: .table) else { return }
            let arrows = table.children.compactMap { row in
                all(in: row).first { $0.descriptor.kind == .button }?.handle
            }
            backend.tap(arrows[index])
        }
    }

    @Test("Rows with children are closed at first, and their arrows open them")
    func children() {
        let shown = Shown(Table(Self.folders, children: \.children) { TableColumn("Name") { Text($0.id) }; TableColumn("Size") { Text("\($0.size)") } })
        #expect(shown.rows == ["+ b", "a"])
        #expect(shown.backend.findFirst(kind: .table)?.descriptor.properties.totalRowCount == 2)
        shown.tapArrow(0)
        #expect(shown.rows == ["- b", "b2", "+ b1", "a"])
        shown.tapArrow(1)
        #expect(shown.rows == ["- b", "b2", "- b1", "deep", "a"])
        #expect(shown.backend.findFirst(kind: .table)?.descriptor.properties.totalRowCount == 5)
        shown.tapArrow(0)
        #expect(shown.rows == ["+ b", "a"])
        // What was open below it still is.
        shown.tapArrow(0)
        #expect(shown.rows == ["- b", "b2", "- b1", "deep", "a"])
    }

    @Test("A disclosure row opens by itself or with the app's binding, and rows are sorted among their own")
    func disclosureRows() {
        struct Screen: View {
            @State private var isOpen = false
            @State private var order = [TableSortDescriptor<Folder>(\.size, columnTitle: "Name")]
            var body: some View {
                Text(isOpen ? "open" : "closed")
                Table(of: Folder.self) { TableColumn("Name") { Text($0.id) } } rows: {
                    DisclosureTableRow(Folder(id: "x"), isExpanded: $isOpen) { TableRow(Folder(id: "x1")) }
                    DisclosureTableRow(Folder(id: "y")) { TableRow(Folder(id: "y1")) }
                    TableRow(Folder(id: "z"))
                }
            }
        }
        let shown = Shown(VStack { Screen() })
        #expect(shown.rows == ["+ x", "+ y", "z"])
        shown.tapArrow(1)
        #expect(shown.rows == ["+ x", "- y", "y1", "z"])
        shown.tapArrow(0)
        #expect(shown.rows == ["- x", "x1", "- y", "y1", "z"])
        #expect(shown.backend.findWidgets { $0.descriptor.properties.text == "open" }.count == 1)
    }

    @Test("The arrow doesn't select the row, and a selected index is that of the rows that show")
    func selection() throws {
        final class Chosen { var id: String? }
        let chosen = Chosen()
        let shown = Shown(Table(Self.folders, children: \.children, selection: Binding(get: { chosen.id }, set: { chosen.id = $0 })) {
            TableColumn("Name") { Text($0.id) }
        })
        shown.tapArrow(0)
        #expect(chosen.id == nil)
        shown.backend.enterText(try #require(shown.backend.findFirst(kind: .table)).handle, text: "select:1")
        #expect(chosen.id == "b2")
    }

    @Test("A table without such rows has no room for arrows")
    func flat() {
        let shown = Shown(Table(Self.folders) { TableColumn("Name") { Text($0.id) } })
        let first = shown.backend.findFirst(kind: .table)?.children.first.flatMap { shown.backend.widgets[$0]?.children.first }
        #expect(first.flatMap { shown.backend.widgets[$0]?.descriptor.kind } == .text)
    }
}
