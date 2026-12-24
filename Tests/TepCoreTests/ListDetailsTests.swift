import Foundation
import Testing
@testable import TepCore

@Suite("List details") @MainActor
struct ListDetailsTests {
    private struct Item: Identifiable { let id: Int; var name: String }
    private final class Store { var items = (0..<4).map { Item(id: $0, name: "n\($0)") } }

    private func mount(_ view: some TepCore.View) -> MockBackend {
        let backend = MockBackend()
        Reconciler(backend: backend).mount(view)
        return backend
    }

    @Test("Row spacing and separator colors reach the list, its sections and rows")
    func spacingAndTints() {
        let backend = mount(TepCore.List {
            TepCore.Section("s") { TepCore.Text("a").listRowSeparatorTint(TepCore.Color.red, edges: .bottom) }
            TepCore.Text("b").listRowSeparatorTint(TepCore.Color.blue)
        }
        .listRowSpacing(12))
        #expect(backend.findFirst(kind: .list)?.descriptor.properties.listRowSpacing == 12)
        #expect(backend.findFirst(kind: .section)?.descriptor.properties.listRowSpacing == 12)
        let rows = backend.findWidgets { $0.descriptor.kind == .text }.map(\.descriptor.properties)
        let a = rows.first { $0.text == "a" }, b = rows.first { $0.text == "b" }
        #expect(a?.separatorTintBelow == TepCore.Color.red.value && a?.separatorTintAbove == nil)
        #expect(b?.separatorTintBelow == TepCore.Color.blue.value && b?.separatorTintAbove == TepCore.Color.blue.value)
    }

    @Test("Section actions come after the rows")
    func actions() {
        let backend = mount(TepCore.List {
            TepCore.Section("s") { TepCore.Text("row") }.sectionActions { TepCore.Button("Add") {} }
        })
        let section = backend.findFirst(kind: .section)
        #expect(section?.children.compactMap { backend.widgets[$0]?.descriptor.kind } == [.text, .button])
        #expect(section?.descriptor.properties.title == "s")
    }

    @Test("A list over a binding deletes and moves in the collection, as far as it may")
    func editing() {
        let store = Store()
        let items = TepCore.Binding(get: { store.items }, set: { store.items = $0 })
        let rows = TepCore.List(items, editActions: .all) { $item in TepCore.Text(item.name) }.content
        rows.content.action?(IndexSet(integer: 1))
        #expect(store.items.map(\.id) == [0, 2, 3])
        rows.action?(IndexSet(integer: 0), 3)
        #expect(store.items.map(\.id) == [2, 3, 0])
        rows.action?(IndexSet(integer: 2), 0)
        #expect(store.items.map(\.id) == [0, 2, 3])
        let fixed = TepCore.List(items, editActions: .move) { $item in TepCore.Text(item.name) }.content
        #expect(fixed.content.action == nil && fixed.action != nil)
        let backend = mount(TepCore.List { TepCore.ForEach(items, editActions: .delete) { $item in TepCore.Text(item.name) } })
        #expect(backend.findWidgets { $0.descriptor.kind == .text }.compactMap(\.descriptor.properties.text).sorted() == ["n0", "n2", "n3"])
    }

    @Test("Table rows open, and columns come from conditions and data")
    func tables() {
        let items = Store().items
        func names(_ isOpen: Bool) -> [Int] {
            TepCore.Table(of: Item.self) {
                TepCore.TableColumn("Name") { TepCore.Text($0.name) }.alignment(.trailing)
                if isOpen { TepCore.TableColumn("Extra") { TepCore.Text($0.name) } }
                TepCore.TableColumnForEach(0..<2, id: \.self) { n in TepCore.TableColumn("c\(n)") { _ in TepCore.Text("x") } }
            } rows: {
                TepCore.DisclosureTableRow(items[0], isExpanded: .constant(isOpen)) { TepCore.TableRow(items[1]) }
                TepCore.TableRow(items[2])
            }
            .rows.map(\.id)
        }
        #expect(names(true) == [0, 1, 2] && names(false) == [0, 2])
        #expect(TepCore.TableColumnAlignment.numeric.horizontal == .trailing && TepCore.TableColumnAlignment.automatic.horizontal == nil)
    }
}
