// Moving rows and other views by dragging them, in any container.

import Foundation

public struct ReorderableSingleCollectionIdentifier: Hashable, Sendable {
    nonisolated public init() {}
}

/// Which items were moved, and where to.
public struct ReorderDifference<ItemID, CollectionID> {
    public struct Destination {
        public enum Position {
            case before(ItemID)
            case end
        }

        public var collectionID: CollectionID
        public var position: Position

        nonisolated public init(position: Position, collectionID: CollectionID) {
            self.position = position
            self.collectionID = collectionID
        }

        nonisolated public init(position: Position) where CollectionID == ReorderableSingleCollectionIdentifier {
            self.init(position: position, collectionID: ReorderableSingleCollectionIdentifier())
        }
    }

    public var sources: [ItemID]
    public var destination: Destination
}

extension ReorderDifference.Destination.Position: Equatable where ItemID: Equatable {}
extension ReorderDifference.Destination.Position: Hashable where ItemID: Hashable {}
extension ReorderDifference.Destination.Position: Sendable where ItemID: Sendable {}
extension ReorderDifference.Destination: Equatable where ItemID: Equatable, CollectionID: Equatable {}
extension ReorderDifference.Destination: Hashable where ItemID: Hashable, CollectionID: Hashable {}
extension ReorderDifference.Destination: Sendable where ItemID: Sendable, CollectionID: Sendable {}
extension ReorderDifference: Equatable where ItemID: Equatable, CollectionID: Equatable {}
extension ReorderDifference: Hashable where ItemID: Hashable, CollectionID: Hashable {}
extension ReorderDifference: Sendable where ItemID: Sendable, CollectionID: Sendable {}

// MARK: What moves

/// The items that can be dragged onto each other.
@MainActor
final class _ReorderContainer {
    private static var last = 0
    let prefix: String
    /// The ids to move, the one they go before, or nil for the end, and the collection it is in.
    var move: ([AnyHashable], AnyHashable?, AnyHashable) -> Void = { _, _, _ in }
    private var rows: [Int: Row] = [:]
    private var lastRow = 0

    private struct Row { weak var row: _MovableRow? }

    init() {
        Self.last += 1
        prefix = "tepui-move:\(Self.last):"
    }

    func add(_ row: _MovableRow) -> String {
        lastRow += 1
        _DragCenter.add(row, as: prefix + String(lastRow))
        // Rows of long lists come and go.
        if lastRow % 500 == 0 { rows = rows.filter { $0.value.row != nil } }
        rows[lastRow] = Row(row: row)
        return prefix + String(lastRow)
    }

    func row(for payload: String) -> _MovableRow? {
        guard payload.hasPrefix(prefix) else { return nil }
        return Int(payload.dropFirst(prefix.count)).flatMap { rows[$0]?.row }
    }
}

/// The items of one `ForEach`.
@MainActor
final class _ReorderCollection {
    let container: _ReorderContainer
    let id: AnyHashable
    var ids: () -> [AnyHashable] = { [] }
    var isSelected: (AnyHashable) -> Bool = { _ in false }
    var dragContext = _DragContext()
    private var rows: [AnyHashable: _MovableRow] = [:]

    init(container: _ReorderContainer, id: AnyHashable) {
        self.container = container
        self.id = id
    }

    func row(for id: AnyHashable) -> _MovableRow {
        if let row = rows[id] { return row }
        let row = _MovableRow(id: id, collection: self)
        rows[id] = row
        return row
    }

    /// The row, and with it the selected ones if it is one of them.
    func moving(with row: _MovableRow) -> [AnyHashable] {
        isSelected(row.id) ? ids().filter { isSelected($0) || $0 == row.id } : [row.id]
    }

    func keep(_ ids: Set<AnyHashable>) {
        if rows.count > ids.count { rows = rows.filter { ids.contains($0.key) } }
    }
}

/// One item: what is dragged, and what others are dropped on.
public final class _MovableRow: Hashable, _DragProviding, @unchecked Sendable {
    let id: AnyHashable
    @MainActor private(set) var payload = ""
    @MainActor private weak var collection: _ReorderCollection?
    @MainActor var size = CGSize.zero

    @MainActor
    init(id: AnyHashable, collection: _ReorderCollection) {
        self.id = id
        self.collection = collection
        payload = collection.container.add(self)
    }

    public static func == (a: _MovableRow, b: _MovableRow) -> Bool { a === b }
    public func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }

    @MainActor var draggedID: AnyHashable? { id }
    @MainActor var dragContext: _DragContext { collection?.dragContext ?? _DragContext() }

    /// The items if there is a `dragContainer` that has them; without one, rows only move.
    @MainActor
    func dragged() -> (ids: [AnyHashable], items: [Any])? {
        guard let collection else { return nil }
        let moving = collection.moving(with: self)
        guard let found = collection.dragContext.dragged(id, in: nil, orAll: moving) else { return (moving, []) }
        return found.items.isEmpty ? nil : found
    }

    /// Whether what was dropped is an item of the same container. It takes the place of this one, so that every place
    /// can be reached in rows, columns and grids alike.
    @MainActor
    func receive(_ items: [String], at point: CGPoint) -> Bool {
        guard let collection else { return false }
        let drag = _DragCenter.drag(for: items)
        let ids = collection.ids()
        guard let place = ids.firstIndex(of: id) else { return false }
        // Only the end of a collection that it isn't in has no item to take the place of.
        let isPastEnd = place == ids.count - 1 && size.width > 0 && size.height > 0
            && point.x / size.width + point.y / size.height > 1
        guard let dragged = (drag?.payload ?? items.first).flatMap(collection.container.row(for:)), let from = dragged.collection else {
            return collection.dragContext.target?.receive(items, at: point, destination: (isPastEnd ? nil : id, collection.id)) ?? false
        }
        let moving = drag?.ids ?? from.moving(with: dragged)
        guard !moving.contains(id) else { return false }
        let goesAfter = from === collection ? ids.firstIndex(of: dragged.id).map { $0 < place } ?? false : isPastEnd
        let next = goesAfter ? ids[(place + 1)...].first { !moving.contains($0) } : id
        drag?.operation = .move
        collection.container.move(moving, next, collection.id)
        return true
    }
}

extension EnvironmentValues {
    var reorderContainer: _ReorderContainer? {
        get { self[_ReorderContainerKey.self] }
        set { self[_ReorderContainerKey.self] = newValue }
    }

    /// Set by `reorderable` for the `ForEach` in it.
    var reorderCollection: AnyHashable? {
        get { self[_ReorderCollectionKey.self] }
        set { self[_ReorderCollectionKey.self] = newValue }
    }
}

private struct _ReorderContainerKey: EnvironmentKey { static var defaultValue: _ReorderContainer? { nil } }
private struct _ReorderCollectionKey: EnvironmentKey { static var defaultValue: AnyHashable? { nil } }

extension ForEach {
    /// What lets the rows be dragged, if anything does.
    func movableRows(on node: ViewNode, environment: EnvironmentValues) -> _ReorderCollection? {
        let old = node.stateBackings[107] as? _ReorderCollection
        let collection: _ReorderCollection
        let ids: () -> [AnyHashable] = { [data, idProvider] in data.map { AnyHashable(idProvider($0)) } }
        if let container = environment.reorderContainer, let id = environment.reorderCollection {
            collection = old?.container === container && old?.id == id ? old! : _ReorderCollection(container: container, id: id)
        } else if let onMove = environment.listOnMove {
            collection = old ?? _ReorderCollection(container: _ReorderContainer(), id: 0)
            collection.container.move = { moving, next, _ in
                let all = ids(), moving = Set(moving)
                let places = IndexSet(all.indices.filter { moving.contains(all[$0]) })
                onMove(places, next.flatMap { all.firstIndex(of: $0) } ?? all.count)
            }
        } else {
            node.stateBackings[107] = nil
            return nil
        }
        collection.ids = ids
        collection.isSelected = { [list = environment.listSelection] in list?.isSelected($0) ?? false }
        collection.dragContext = environment.dragContext
        node.stateBackings[107] = collection
        return collection
    }
}

// MARK: Modifiers

public struct _ReorderableView<Content: DynamicViewContent>: View, DynamicViewContent {
    let content: Content
    let collection: AnyHashable

    public var data: Content.Data { content.data }
    public var body: some View { content.environment(\.reorderCollection, collection) }
}

extension DynamicViewContent {
    /// Lets people drag the items to other places in the `reorderContainer` around them.
    public func reorderable() -> some DynamicViewContent<Data> {
        _ReorderableView(content: self, collection: ReorderableSingleCollectionIdentifier())
    }

    public func reorderable(collectionID: some Hashable & Sendable) -> some DynamicViewContent<Data> {
        _ReorderableView(content: self, collection: AnyHashable(collectionID))
    }
}

private struct _ReorderContainerView<Content: View, ItemID, CollectionID>: View {
    let content: Content
    let isEnabled: Bool
    let move: (ReorderDifference<ItemID, CollectionID>) -> Void
    @State private var container = _ReorderContainer()

    var body: some View {
        container.move = { moving, next, collection in
            guard let collection = collection.base as? CollectionID else { return }
            let sources = moving.compactMap { $0.base as? ItemID }
            guard sources.count == moving.count else { return }
            var position = ReorderDifference<ItemID, CollectionID>.Destination.Position.end
            if let next {
                guard let id = next.base as? ItemID else { return }
                position = .before(id)
            }
            move(ReorderDifference(sources: sources, destination: .init(position: position, collectionID: collection)))
        }
        return content.environment(\.reorderContainer, isEnabled ? container : nil)
    }
}

extension View {
    /// Items of `ForEach(…).reorderable()` in this view can be dragged to other places. `move` changes the data.
    public func reorderContainer<Item: Identifiable>(
        for item: Item.Type, isEnabled: Bool = true,
        move: @escaping (_ difference: ReorderDifference<Item.ID, ReorderableSingleCollectionIdentifier>) -> Void
    ) -> some View where Item.ID: Sendable {
        _ReorderContainerView(content: self, isEnabled: isEnabled, move: move)
    }

    public func reorderContainer<Item: Identifiable, CollectionID: Hashable & Sendable>(
        for item: Item.Type, in collectionID: CollectionID.Type, isEnabled: Bool = true,
        move: @escaping (_ difference: ReorderDifference<Item.ID, CollectionID>) -> Void
    ) -> some View where Item.ID: Sendable {
        _ReorderContainerView(content: self, isEnabled: isEnabled, move: move)
    }

    public func reorderContainer<Item, ItemID: Hashable & Sendable>(
        for item: Item.Type, itemID: KeyPath<Item, ItemID>, isEnabled: Bool = true,
        move: @escaping (_ difference: ReorderDifference<ItemID, ReorderableSingleCollectionIdentifier>) -> Void
    ) -> some View {
        _ReorderContainerView(content: self, isEnabled: isEnabled, move: move)
    }

    public func reorderContainer<Item, ItemID: Hashable & Sendable, CollectionID: Hashable & Sendable>(
        for item: Item.Type, itemID: KeyPath<Item, ItemID>, in collectionID: CollectionID.Type, isEnabled: Bool = true,
        move: @escaping (_ difference: ReorderDifference<ItemID, CollectionID>) -> Void
    ) -> some View {
        _ReorderContainerView(content: self, isEnabled: isEnabled, move: move)
    }
}
