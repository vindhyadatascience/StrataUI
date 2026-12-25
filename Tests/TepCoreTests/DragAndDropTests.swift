import Foundation
import Testing
#if canImport(CoreTransferable)
import CoreTransferable
import UniformTypeIdentifiers
#endif
@testable import TepCore

private struct Card: Codable, Equatable, Identifiable, Transferable {
    var id: Int
    var name: String

    static var transferRepresentation: some TransferRepresentation {
        CodableRepresentation(contentType: .json)
        ProxyRepresentation(exporting: \.name)
    }
}

@MainActor
private final class Desk {
    var cards: [Card] = []
    var names: [String] = []
    var phases: [String] = []
    var ids: [Int] = []
    var place = "none"
    var operation = DropOperation.copy
    var moves = 0
    var targeted: [Bool] = []
}

@MainActor
@Suite("Drag and drop")
struct DragAndDropTests {
    private let cards = [Card(id: 1, name: "a"), Card(id: 2, name: "b"), Card(id: 3, name: "c")]
    private let backend = MockBackend(autoFlush: true)
    private let desk = Desk()

    private func mount(_ view: some View) -> Reconciler {
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(view)
        return reconciler
    }

    private func sources() -> [MockBackend.WidgetRecord] { backend.findWidgets { $0.descriptor.properties.dragPayload != nil } }
    private func targets() -> [MockBackend.WidgetRecord] { backend.findWidgets { $0.descriptor.properties.acceptsDrop == true } }
    private func payload(_ index: Int) throws -> String {
        let all = sources()
        try #require(all.count > index)
        return try #require(all[index].descriptor.properties.dragPayload)
    }

    @Test("An item of the app's own type arrives as itself, also from a host that doesn't tell of drags")
    func ownTypes() throws {
        let desk = desk, card = cards[0]
        let reconciler = mount(VStack {
            Text("card").draggable(card)
            Text("here").dropDestination(for: Card.self) { items, _ in desk.cards += items }
        })
        defer { reconciler.unmount() }
        let token = try payload(0), target = try #require(targets().first).handle
        #expect(backend.deliverDrop(target, items: [token]))
        #expect(desk.cards == [card])

        let text = try #require(_DragCenter.began(token, at: .zero))
        #expect(!text.hasPrefix("tepui-drag"))
        #expect(backend.deliverDrop(target, items: [text]))
        _DragCenter.ended(accepted: true)
        #expect(desk.cards == [card, card])
    }

    #if !(os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS))
    @Test("Another type is read from what the item exports, and a text of another app from its text")
    func conversions() async throws {
        let desk = desk, card = cards[0]
        let reconciler = mount(VStack {
            Text("card").draggable(card)
            Text("names").dropDestination(for: String.self) { items, _ in desk.names += items }
            Text("cards").dropDestination(for: Card.self) { items, _ in desk.cards += items }
        })
        defer { reconciler.unmount() }
        let all = targets().map(\.handle)
        try #require(all.count == 2)
        #expect(try backend.deliverDrop(all[0], items: [payload(0)]))
        #expect(backend.deliverDrop(all[1], items: [#"{"id":7,"name":"z"}"#]))
        #expect(backend.deliverDrop(all[0], items: ["plain"]))
        for _ in 0..<200 where desk.names.count < 2 || desk.cards.isEmpty { try await Task.sleep(for: .milliseconds(10)) }
        #expect(desk.names.sorted().last == "plain")
        #expect(desk.names.count == 2)
        #expect(desk.cards.map(\.id) == [7])
    }
    #endif

    @Test("Selected items of a container are dragged together, and an empty answer forbids it")
    func containers() throws {
        let desk = desk, cards = cards
        let reconciler = mount(VStack {
            ForEach(cards) { Text($0.name).draggable(containerItemID: $0.id) }
            Text("here").dropDestination(for: Card.self) { items, session in
                desk.cards = items
                desk.ids = session.localSession?.draggedItemIDs(for: Int.self) ?? []
            }
        }
        .dragContainer(for: Card.self) { (ids: [Int]) in cards.filter { ids.contains($0.id) && $0.id != 2 } }
        .dragContainerSelection([1, 3])
        .onDragSessionUpdated { desk.phases.append("\($0.phase) \($0.draggedItemIndex) \($0.draggedItemIDs(for: Int.self))") })
        defer { reconciler.unmount() }
        #expect(try _DragCenter.began(payload(1), at: .zero) == nil)
        let text = try #require(_DragCenter.began(payload(2), at: .zero))
        #expect(try backend.deliverDrop(#require(targets().first).handle, items: [text]))
        _DragCenter.ended(accepted: true)
        #expect(desk.cards.map(\.id) == [1, 3])
        #expect(desk.ids == [1, 3])
        #expect(desk.phases == [
            "initial 1 [1, 3]", "active 1 [1, 3]", "ending(TepCore.DropOperation.copy) 1 [1, 3]",
            "ended(TepCore.DropOperation.copy) 1 [1, 3]", "dataTransferCompleted 1 [1, 3]",
        ])
    }

    @Test("A drop session enters, moves, leaves and ends, and can be refused")
    func dropSessions() async throws {
        let desk = desk
        let reconciler = mount(VStack {
            Text("x").draggable("x").dragConfiguration(DragConfiguration(allowMove: true))
            Text("here").dropDestination(for: String.self) { items, _ in desk.names += items }
                .dropConfiguration { _ in DropConfiguration(operation: desk.operation) }
                .onDropSessionUpdated { desk.phases.append("\($0.phase) \(Int($0.location.x)) \($0.suggestedOperations.contains(.move))") }
        })
        defer { reconciler.unmount() }
        let target = try #require(targets().first).handle
        let text = try #require(_DragCenter.began(payload(0), at: .zero))
        #expect(text == "x")
        func move(_ x: Double) { backend.sendGestureEvent(target, event: GestureEvent(kind: .drop, phase: .changed, startX: 0, startY: 0, x: x, y: 0)) }
        backend.setHover(target, isHovering: true)
        move(5)
        #expect(!_DragCenter.isRefused)
        backend.setHover(target, isHovering: false)
        #expect(desk.phases == ["entering 0 true", "active 5 true", "exiting 5 true"])
        desk.phases = []
        desk.operation = .forbidden
        backend.setHover(target, isHovering: true)
        #expect(_DragCenter.isRefused)
        #expect(!backend.deliverDrop(target, items: [text]))
        #expect(desk.names.isEmpty)
        desk.operation = .move
        #expect(backend.deliverDrop(target, items: [text], at: CGPoint(x: 9, y: 0)))
        #expect(desk.names == ["x"])
        for _ in 0..<200 where desk.phases.count < 4 { try await Task.sleep(for: .milliseconds(10)) }
        #expect(desk.phases == [
            "entering 0 true", "ended(TepCore.DropOperation.cancel) 0 true",
            "ended(TepCore.DropOperation.move) 9 true", "dataTransferCompleted 9 true",
        ])
        _DragCenter.ended(accepted: true)
        #expect(_DragCenter.current == nil)
    }

    @Test("Rows still move; dropped on one another they combine, and others find their place among them")
    func reorderable() throws {
        let desk = desk, cards = cards
        let reconciler = mount(VStack {
            Text("new").draggable(Card(id: 9, name: "new"))
            HStack {
                ForEach(cards) { card in
                    Text(card.name).dropDestination(for: Card.self, isEnabled: card.id == 3) { items, _ in desk.cards = items }
                }
                .reorderable()
            }
            .reorderContainer(for: Card.self) { _ in desk.moves += 1 }
            .dragContainer(for: Card.self) { (id: Int) in cards.filter { $0.id == id } }
            .dropDestination(for: Card.self) { items, session in
                desk.cards = items
                guard let place = session.reorderDestination(for: Card.self) else { return desk.place = "beside" }
                switch place.position {
                case .before(let id): desk.place = "before \(id)"
                case .end: desk.place = "end"
                }
            }
        })
        defer { reconciler.unmount() }
        let rows = backend.findWidgets { $0.descriptor.properties.movableRow != nil }
        try #require(rows.count == 3)
        let combining = rows[2].handle
        let container = try #require(targets().first { $0.descriptor.properties.movableRow == nil }).handle
        let new = try payload(0), first = try #require(rows[0].descriptor.properties.dragPayload)

        #expect(backend.deliverDrop(rows[1].handle, items: [first]))
        #expect(desk.moves == 1)
        #expect(desk.cards.isEmpty)
        #expect(backend.deliverDrop(combining, items: [first]))
        #expect(desk.cards.map(\.id) == [1])
        #expect(!backend.deliverDrop(container, items: [first]))
        #expect(backend.deliverDrop(rows[1].handle, items: [new]))
        #expect(desk.place == "before 2")
        #expect(desk.cards.map(\.id) == [9])
        #expect(backend.deliverDrop(container, items: [new]))
        #expect(desk.place == "beside")
        #expect(desk.moves == 1)
    }

    @Test("onDrag's provider reaches onDrop and a delegate")
    func providers() throws {
        let desk = desk, provider = NSItemProvider()
        provider.suggestedName = "file"
        struct Delegate: DropDelegate {
            let desk: Desk
            func dropEntered(info: DropInfo) { desk.phases.append("in") }
            func dropUpdated(info: DropInfo) -> DropProposal? {
                desk.phases.append("over \(Int(info.location.x))")
                return DropProposal(operation: .move)
            }
            func dropExited(info: DropInfo) { desk.phases.append("out") }
            func performDrop(info: DropInfo) -> Bool {
                desk.names = info.itemProviders(for: [UTType.plainText]).compactMap(\.suggestedName)
                return true
            }
        }
        let reconciler = mount(VStack {
            Text("x").onDrag { provider }
            Text("a").onDrop(of: [UTType.plainText], isTargeted: Binding(get: { false }, set: { desk.targeted.append($0) })) { providers in
                providers.first === provider
            }
            Text("b").onDrop(of: [UTType.plainText], delegate: Delegate(desk: desk))
        })
        defer { reconciler.unmount() }
        let all = targets().map(\.handle), token = try payload(0)
        backend.setHover(all[0], isHovering: true)
        #expect(backend.deliverDrop(all[0], items: [token]))
        backend.setHover(all[0], isHovering: false)
        #expect(desk.targeted == [true, false])
        backend.setHover(all[1], isHovering: true)
        backend.sendGestureEvent(all[1], event: GestureEvent(kind: .drop, phase: .changed, startX: 0, startY: 0, x: 4, y: 0))
        backend.setHover(all[1], isHovering: false)
        #expect(desk.phases == ["in", "over 4", "out"])
        #expect(backend.deliverDrop(all[1], items: [token]))
        #expect(desk.names == ["file"])
    }
}
