import Testing
@testable import TepCore

/// strata-637.17: a Table moves its materialized window as the backend scrolls, selects rows by
/// their index in the whole table (keyboard), and shows or hides customizable columns.
@Suite("Table scroll window, keyboard selection and column customization")
@MainActor
struct TableWindowTests {
    struct Item: Identifiable {
        let id: Int
        let name: String
        let kind: String
    }

    struct BigTable: View {
        let items = (0..<1_000).map { Item(id: $0, name: "Item \($0)", kind: $0 % 2 == 0 ? "Even" : "Odd") }
        @State private var selection: Int?
        @State private var columns = TableColumnCustomization<Item>()

        var body: some View {
            VStack {
                Text("Selected: \(selection.map(String.init) ?? "none")")
                Table(items, selection: $selection, columnCustomization: $columns) {
                    TableColumn("Name", value: \.name)
                        .customizationID("name")
                        .width(min: 80)
                    TableColumn("Kind", value: \.kind)
                        .customizationID("kind")
                        .defaultVisibility(.hidden)
                        .width(70)
                }
            }
        }
    }

    private func status(_ backend: MockBackend) -> String? {
        backend.findWidgets { $0.descriptor.properties.text?.hasPrefix("Selected:") ?? false }.first?.descriptor.properties.text
    }

    @Test("window:<start> moves the materialized rows; select:<row> selects any row")
    func windowMovesAndSelectsAnyRow() throws {
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(BigTable())

        var table = try #require(backend.findFirst(kind: .table))
        #expect(table.descriptor.properties.totalRowCount == 1_000)
        #expect(table.descriptor.properties.visibleRowStart == 0)
        #expect(table.descriptor.properties.visibleRowEnd == 50)
        #expect(table.descriptor.properties.tableSelectionMode == "single")

        backend.enterText(table.handle, text: "window:500")
        reconciler.flushIfNeeded()
        table = try #require(backend.findFirst(kind: .table))
        #expect(table.descriptor.properties.visibleRowStart == 500)
        #expect(table.descriptor.properties.visibleRowEnd == 550)
        #expect(backend.findWidgets { $0.descriptor.properties.text == "Item 500" }.count == 1)
        #expect(backend.findWidgets { $0.descriptor.properties.text == "Item 0" }.isEmpty)

        // The window never runs past the end.
        backend.enterText(table.handle, text: "window:990")
        reconciler.flushIfNeeded()
        table = try #require(backend.findFirst(kind: .table))
        #expect(table.descriptor.properties.visibleRowStart == 950)

        // Keyboard selection targets rows by their index in the whole table, in or out of the window.
        backend.enterText(table.handle, text: "select:3")
        reconciler.flushIfNeeded()
        #expect(status(backend) == "Selected: 3")
        backend.selectOption(table.handle, index: 999)
        reconciler.flushIfNeeded()
        #expect(status(backend) == "Selected: 999")
    }

    @Test("Hidden columns are left out; column:<id> toggles one; widths are sent per shown column")
    func columnCustomization() throws {
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(BigTable())

        var table = try #require(backend.findFirst(kind: .table))
        #expect(table.descriptor.properties.columnTitles == ["Name"])
        #expect(table.descriptor.properties.tableColumnWidths == [0])
        #expect(table.descriptor.properties.tableColumnMinWidths == [80])
        #expect(table.descriptor.properties.tableColumnStates == [
            TableColumnState(id: "name", title: "Name", isVisible: true),
            TableColumnState(id: "kind", title: "Kind", isVisible: false),
        ])
        #expect(backend.findWidgets { $0.descriptor.properties.text == "Odd" }.isEmpty)

        backend.enterText(table.handle, text: "column:kind")
        reconciler.flushIfNeeded()
        table = try #require(backend.findFirst(kind: .table))
        #expect(table.descriptor.properties.columnTitles == ["Name", "Kind"])
        #expect(table.descriptor.properties.tableColumnWidths == [0, 70])
        #expect(backend.findWidgets { $0.descriptor.properties.text == "Odd" }.count > 0)

        backend.enterText(table.handle, text: "column:name")
        reconciler.flushIfNeeded()
        table = try #require(backend.findFirst(kind: .table))
        #expect(table.descriptor.properties.columnTitles == ["Kind"])
    }

    @Test("TableColumnCustomization stores only non-default visibility")
    func customizationValue() {
        var customization = TableColumnCustomization<Item>()
        #expect(customization[visibility: "kind"] == .automatic)
        customization[visibility: "kind"] = .visible
        #expect(customization[visibility: "kind"] == .visible)
        customization[visibility: "kind"] = .automatic
        #expect(customization == TableColumnCustomization<Item>())
        customization[visibility: "name"] = .hidden
        customization.resetVisibility()
        #expect(customization[visibility: "name"] == .automatic)
    }
}
