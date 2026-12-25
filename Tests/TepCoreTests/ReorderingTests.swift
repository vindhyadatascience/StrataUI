import Foundation
import Testing
@testable import TepCore

@Suite("Moving items by dragging them")
@MainActor
struct ReorderingTests {
    struct Item: Identifiable, Hashable { var id: String }
    struct Shelf: Identifiable { var id: Int; var items: [Item] }

    @Observable
    final class Model {
        var items = ["a", "b", "c", "d"].map(Item.init(id:))
        var shelves = [Shelf(id: 1, items: [Item(id: "a"), Item(id: "b")]), Shelf(id: 2, items: [Item(id: "c"), Item(id: "d")])]
        var selection: Set<String> = []
        var isEnabled = true
        var log: [String] = []
        var order: String { items.map(\.id).joined() }
    }

    private struct Grid: View {
        let model: Model
        var body: some View {
            LazyVGrid(columns: [GridItem(), GridItem()]) {
                ForEach(model.items) { Text($0.id).moveDisabled($0.id == "d") }.reorderable()
            }
            .reorderContainer(for: Item.self, isEnabled: model.isEnabled) { difference in
                let moving = model.items.filter { difference.sources.contains($0.id) }
                model.items.removeAll { difference.sources.contains($0.id) }
                switch difference.destination.position {
                case .before(let id): model.items.insert(contentsOf: moving, at: model.items.firstIndex { $0.id == id }!)
                case .end: model.items += moving
                }
            }
        }
    }

    private struct Shelves: View {
        let model: Model
        var body: some View {
            List {
                ForEach(model.shelves) { shelf in
                    Section("Shelf") { ForEach(shelf.items) { Text($0.id) }.reorderable(collectionID: shelf.id) }
                }
            }
            .reorderContainer(for: Item.self, in: Int.self) { model.log.append("\($0.sources) \($0.destination.collectionID) \($0.destination.position)") }
        }
    }

    private struct Rows: View {
        @Bindable var model: Model
        var body: some View {
            List(selection: $model.selection) {
                ForEach(model.items) { Text($0.id) }.onMove { model.items.move(fromOffsets: $0, toOffset: $1) }
            }
        }
    }

    private func text(_ text: String, in backend: MockBackend) throws -> MockBackend.WidgetRecord {
        try #require(backend.widgets.values.first { $0.descriptor.properties.text == text })
    }

    @discardableResult
    private func drag(_ item: String, onto target: String, at point: CGPoint = .zero, _ backend: MockBackend, _ reconciler: Reconciler) throws -> Bool {
        let payload = try #require(try text(item, in: backend).descriptor.properties.dragPayload)
        let taken = backend.deliverDrop(try text(target, in: backend).handle, items: [payload], at: point)
        reconciler.flushIfNeeded()
        return taken
    }

    @Test("In a grid an item takes the place of the one it is dropped on")
    func grid() throws {
        let model = Model(), backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
        reconciler.mount(Grid(model: model))
        try drag("a", onto: "c", backend, reconciler)
        #expect(model.order == "bcad")
        try drag("a", onto: "b", backend, reconciler)
        #expect(model.order == "abcd")
        try drag("b", onto: "d", backend, reconciler)
        #expect(model.order == "acdb")
        #expect(try !drag("b", onto: "b", backend, reconciler))
        #expect(try text("d", in: backend).descriptor.properties.dragPayload == nil)
        #expect(!backend.deliverDrop(try text("a", in: backend).handle, items: ["something else"]))
        model.isEnabled = false
        reconciler.flushIfNeeded()
        let shown = try text("a", in: backend).descriptor.properties
        #expect(shown.dragPayload == nil && shown.acceptsDrop != true)
    }

    @Test("Items go to other sections, also to the end of one")
    func sections() throws {
        let model = Model(), backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
        reconciler.mount(Shelves(model: model))
        backend.layOut(try text("d", in: backend).handle, size: CGSize(width: 100, height: 40))
        try drag("a", onto: "c", backend, reconciler)
        try drag("a", onto: "d", at: CGPoint(x: 10, y: 5), backend, reconciler)
        try drag("a", onto: "d", at: CGPoint(x: 50, y: 35), backend, reconciler)
        try drag("d", onto: "c", backend, reconciler)
        #expect(model.log == [#"["a"] 2 before("c")"#, #"["a"] 2 before("d")"#, #"["a"] 2 end"#, #"["d"] 2 before("c")"#])
    }

    @Test("Rows with onMove can be dragged, and the selected ones move together")
    func list() throws {
        let model = Model(), backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
        reconciler.mount(Rows(model: model))
        try drag("d", onto: "a", backend, reconciler)
        #expect(model.order == "dabc")
        model.selection = ["d", "b"]
        reconciler.flushIfNeeded()
        try drag("d", onto: "c", backend, reconciler)
        #expect(model.order == "acdb")
        #expect(try !drag("d", onto: "b", backend, reconciler))
        try drag("a", onto: "c", backend, reconciler)
        #expect(model.order == "cadb")
    }

    @Test("listItemTint colors the icon of a label and not its title")
    func tint() throws {
        let backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
        reconciler.mount(List { Label("Trips", systemImage: "star").listItemTint(.red) })
        #expect(try text("Trips", in: backend).descriptor.properties.foregroundColor == nil)
        let icon = backend.widgets.values.first { $0.descriptor.kind == .image }
        #expect(icon?.descriptor.properties.foregroundColor == Color.red.value)
    }
}
