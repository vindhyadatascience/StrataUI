import Foundation
import Observation
import Testing
@testable import TepCore

@Observable
private final class SelectionMenuModel {
    var many: Set<String> = []
    var one: String?
    var log: [String] = []
}

@Suite("contextMenu(forSelectionType:)")
@MainActor
struct SelectionMenuTests {
    private let backend = MockBackend(autoFlush: true)

    /// The title of the button in each row's menu.
    private func titles() -> [String?] {
        backend.findWidgets { $0.descriptor.kind == .contextMenu }.sorted { $0.handle.rawValue < $1.handle.rawValue }.map { menu in
            menu.children.dropFirst().first.flatMap { backend.widgets[$0]?.descriptor.properties.title }
        }
    }

    private struct Many: View {
        @TepCore.Bindable var model: SelectionMenuModel
        var tagged = false

        var body: some TepCore.View {
            List(selection: $model.many) {
                if tagged {
                    Text("a").tag("a")
                    Text("b").tag("b")
                } else {
                    ForEach(["a", "b", "c"], id: \.self) { Text($0).listRowBackground(Color.red).badge(3) }
                }
            }
            .contextMenu(forSelectionType: String.self) { items in
                Button("Delete " + items.sorted().joined()) { model.log.append("delete") }
            } primaryAction: { model.log.append("open " + $0.sorted().joined()) }
        }
    }

    @Test("A selected row's menu is for all that is selected, another's for itself")
    func items() {
        let model = SelectionMenuModel()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Many(model: model))
        #expect(titles() == ["Delete a", "Delete b", "Delete c"])
        model.many = ["a", "c"]
        reconciler.flushIfNeeded()
        #expect(titles() == ["Delete ac", "Delete b", "Delete ac"])
    }

    @Test("The row keeps its place in the selection, its color and its badge")
    func look() throws {
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Many(model: SelectionMenuModel()))
        let row = try #require(backend.findFirst(kind: .contextMenu)).descriptor.properties
        #expect(row.listRowIndex != nil && row.listRowBackground != nil && row.badgeText == "3")
    }

    @Test("Tagged rows have the menu too")
    func tags() {
        let model = SelectionMenuModel()
        model.many = ["b"]
        Reconciler(backend: backend).mount(Many(model: model, tagged: true))
        #expect(titles() == ["Delete a", "Delete b"])
    }

    @Test("The primary action takes two clicks, or one tap where a tap opens rows", arguments: [false, true])
    func primary(onTap: Bool) throws {
        backend.opensRowsOnTap = onTap
        let model = SelectionMenuModel()
        model.many = ["a", "b"]
        Reconciler(backend: backend).mount(Many(model: model))
        let row = try #require(backend.findFirst(kind: .contextMenu))
        #expect(row.descriptor.properties.gestureKind == "tap" && row.descriptor.properties.doubleValue == (onTap ? 1 : 2))
        backend.tap(row.handle)
        #expect(model.log == ["open ab"])
    }

    @Test("Values of another type have no menu")
    func otherType() {
        let model = SelectionMenuModel()
        Reconciler(backend: backend).mount(
            List(selection: Binding(get: { model.one }, set: { model.one = $0 })) { ForEach(["a"], id: \.self) { Text($0) } }
                .contextMenu(forSelectionType: Int.self) { _ in Button("No") {} })
        #expect(titles().isEmpty)
    }
}
