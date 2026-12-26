// Dragging views and dropping on them: what is dragged, drag containers, and the sessions that tell of it.
//
// Within the app, the items themselves are handed over. Hosts carry only a text: a token that stands for the source,
// or, once `_DragCenter.began` told them of it, the text that other apps get.

import Foundation

// MARK: Operations

extension DropOperation {
    public struct Set: OptionSet, Hashable, Sendable {
        public let rawValue: Int
        nonisolated public init(rawValue: Int) { self.rawValue = rawValue }

        public static let cancel = Set(rawValue: 1)
        public static let copy = Set(rawValue: 2)
        public static let move = Set(rawValue: 4)
        public static let forbidden = Set(rawValue: 8)
        public static let delete = Set(rawValue: 16)
        public static let alias = Set(rawValue: 32)
    }
}

/// What may be done with the items of a drag.
public struct DragConfiguration {
    public struct OperationsWithinApp: Equatable, Sendable {
        var set: DropOperation.Set
        public var allowAlias: Bool {
            get { set.contains(.alias) }
            set { if newValue { set.insert(.alias) } else { set.remove(.alias) } }
        }

        nonisolated public init(allowCopy: Bool = true, allowMove: Bool = false, allowDelete: Bool = false) {
            set = _operations(copy: allowCopy, move: allowMove, delete: allowDelete)
        }
    }

    /// Kept, but other apps are always offered a copy.
    public struct OperationsOutsideApp: Equatable, Sendable {
        var set: DropOperation.Set
        public var allowAlias: Bool {
            get { set.contains(.alias) }
            set { if newValue { set.insert(.alias) } else { set.remove(.alias) } }
        }

        nonisolated public init(allowCopy: Bool = true, allowMove: Bool = false, allowDelete: Bool = false) {
            set = _operations(copy: allowCopy, move: allowMove, delete: allowDelete)
        }
    }

    public var operationsWithinApp: OperationsWithinApp
    public var operationsOutsideApp: OperationsOutsideApp

    nonisolated public init(operationsWithinApp: OperationsWithinApp = .init(), operationsOutsideApp: OperationsOutsideApp = .init()) {
        self.operationsWithinApp = operationsWithinApp
        self.operationsOutsideApp = operationsOutsideApp
    }

    nonisolated public init(allowMove: Bool) { self.init(allowMove: allowMove, allowDelete: false) }

    nonisolated public init(allowMove: Bool, allowDelete: Bool) {
        self.init(
            operationsWithinApp: .init(allowMove: allowMove, allowDelete: allowDelete),
            operationsOutsideApp: .init(allowMove: allowMove, allowDelete: allowDelete)
        )
    }
}

nonisolated private func _operations(copy: Bool, move: Bool, delete: Bool) -> DropOperation.Set {
    var set = DropOperation.Set()
    if copy { set.insert(.copy) }
    if move { set.insert(.move) }
    if delete { set.insert(.delete) }
    return set
}

/// What a drop does.
public struct DropConfiguration {
    public var operation: DropOperation
    public var acceptedItemCount: Int?
    var destination: (next: AnyHashable?, collection: AnyHashable)?

    nonisolated public init(operation: DropOperation) { self.operation = operation }

    nonisolated public init<ItemID: Hashable & Sendable, CollectionID: Hashable & Sendable>(
        operation: DropOperation, destination: ReorderDifference<ItemID, CollectionID>.Destination
    ) {
        self.operation = operation
        var next: AnyHashable?
        if case .before(let id) = destination.position { next = AnyHashable(id) }
        self.destination = (next, AnyHashable(destination.collectionID))
    }
}

/// How the pictures of several dragged items lie together. The platforms show one picture, of the view dragged.
public struct DragDropPreviewsFormation: Hashable, Sendable, CustomStringConvertible {
    public let description: String

    public static let `default` = DragDropPreviewsFormation(description: "default")
    public static let none = DragDropPreviewsFormation(description: "none")
    public static let pile = DragDropPreviewsFormation(description: "pile")
    public static let list = DragDropPreviewsFormation(description: "list")
    public static let stack = DragDropPreviewsFormation(description: "stack")
}

public struct SpringLoadingBehavior: Hashable, Sendable {
    private let name: String

    public static let automatic = SpringLoadingBehavior(name: "automatic")
    public static let enabled = SpringLoadingBehavior(name: "enabled")
    public static let disabled = SpringLoadingBehavior(name: "disabled")
}

// MARK: Sessions

/// A drag that began in this app.
public struct DragSession: Identifiable {
    public enum Phase: Hashable, Sendable {
        case initial
        case active
        case ending(DropOperation)
        case ended(DropOperation)
        case dataTransferCompleted
    }

    public struct ID: Hashable, Sendable { let number: Int }

    public let id: ID
    public let phase: Phase
    /// The place among the dragged items of the one that was taken hold of.
    public let draggedItemIndex: Int
    /// Where the drag began, in the view that is dragged.
    public var location: CGPoint
    let itemIDs: [AnyHashable]

    /// Empty if the items have ids of another type.
    public func draggedItemIDs<ItemID: Hashable>(for type: ItemID.Type) -> [ItemID] { itemIDs.compactMap { $0.base as? ItemID } }
}

/// Something dragged over a view that takes drops.
public struct DropSession: Identifiable {
    /// A drag that began in this app.
    public struct LocalSession {
        let itemIDs: [AnyHashable]

        /// Empty if the items have ids of another type.
        public func draggedItemIDs<ItemID: Hashable>(for type: ItemID.Type) -> [ItemID] { itemIDs.compactMap { $0.base as? ItemID } }
    }

    public struct ID: Hashable, Sendable { let number: Int }

    public enum Phase: Hashable, Sendable {
        case entering
        case active
        case exiting
        case ended(DropOperation)
        case dataTransferCompleted
    }

    public let id: ID
    public internal(set) var phase: Phase
    /// Nil if the drag began in another app, or on Windows, before the drop.
    public var localSession: LocalSession?
    /// 1 for a drag from another app, whose items are known when they are dropped.
    public var itemsCount: Int
    public var suggestedOperations: DropOperation.Set
    /// Of the view that takes the drop.
    public var size: CGSize
    /// In the view that takes the drop.
    public var location: CGPoint
    var destination: (next: AnyHashable?, collection: AnyHashable)?

    /// Where among the items of `reorderable()` it was dropped, or nil if on none of them.
    public func reorderDestination<Item: Identifiable, CollectionID: Hashable & Sendable>(
        for item: Item.Type, in collectionID: CollectionID.Type = ReorderableSingleCollectionIdentifier.self
    ) -> ReorderDifference<Item.ID, CollectionID>.Destination? { reorderDestination() }

    public func reorderDestination<Item, ItemID: Hashable & Sendable, CollectionID: Hashable & Sendable>(
        for item: Item.Type, itemID: KeyPath<Item, ItemID>,
        in collectionID: CollectionID.Type = ReorderableSingleCollectionIdentifier.self
    ) -> ReorderDifference<ItemID, CollectionID>.Destination? { reorderDestination() }

    private func reorderDestination<ItemID, CollectionID>() -> ReorderDifference<ItemID, CollectionID>.Destination? {
        guard let destination, let collection = destination.collection.base as? CollectionID else { return nil }
        guard let next = destination.next else { return .init(position: .end, collectionID: collection) }
        return (next.base as? ItemID).map { .init(position: .before($0), collectionID: collection) }
    }
}

// MARK: What is dragged

/// A view that can be dragged.
protocol _DragProviding: AnyObject {
    /// Nil if there is nothing to drag now.
    @MainActor func dragged() -> (ids: [AnyHashable], items: [Any])?
    /// The item that is taken hold of.
    @MainActor var draggedID: AnyHashable? { get }
    @MainActor var dragContext: _DragContext { get }
}

@MainActor
final class _ActiveDrag {
    let number: Int
    /// What the view's `dragPayload` says.
    let payload: String
    let source: (any _DragProviding)?
    let ids: [AnyHashable]
    let items: [Any]
    let draggedID: AnyHashable?
    let context: _DragContext
    var location = CGPoint.zero
    /// What a view of this app did with it.
    var operation: DropOperation?

    init(number: Int, payload: String, source: (any _DragProviding)?, ids: [AnyHashable], items: [Any]) {
        self.number = number
        self.payload = payload
        self.source = source
        self.ids = ids
        self.items = items
        draggedID = source?.draggedID
        context = source?.dragContext ?? _DragContext()
    }

    /// What other apps get. Rows that are only moved have nothing for them.
    var text: String { items.isEmpty ? payload : items.map(_DragCenter.text(of:)).joined(separator: "\n") }

    func report(_ phase: DragSession.Phase) {
        guard !context.dragUpdates.isEmpty else { return }
        let session = DragSession(
            id: .init(number: number), phase: phase,
            draggedItemIndex: draggedID.flatMap { ids.firstIndex(of: $0) } ?? 0, location: location, itemIDs: ids
        )
        for update in context.dragUpdates { update.value?(session) }
    }
}

/// What is being dragged from this app. Hosts tell of drags here; one that doesn't still has its drops understood.
@MainActor
public enum _DragCenter {
    private struct Source { weak var value: (any _DragProviding)? }
    private static var sources: [String: Source] = [:]
    private static var last = 0
    private(set) static var current: _ActiveDrag?
    /// Whether the view under the pointer doesn't want the drop.
    public internal(set) static var isRefused = false

    static func next() -> Int {
        last += 1
        return last
    }

    static func add(_ source: any _DragProviding, as payload: String) {
        // Views come and go.
        if sources.count % 500 == 499 { sources = sources.filter { $0.value.value != nil } }
        sources[payload] = Source(value: source)
    }

    /// A view with this `dragPayload` is about to be dragged. The answer is the text to drag, or nil not to.
    public static func began(_ payload: String, at location: CGPoint) -> String? {
        if current != nil { ended(accepted: false) }
        guard let drag = drag(from: payload) else { return nil }
        drag.location = location
        current = drag
        isRefused = false
        drag.report(.initial)
        drag.report(.active)
        return drag.text
    }

    /// What the app wants under the pointer during the drag that has begun. Nil: the view itself.
    public static func picture(scale: Double) -> _ViewPicture? {
        guard let preview = (current?.source as? _DragSource)?.preview else { return nil }
        return _ViewPictures.draw?(preview, .unspecified, scale)
    }

    /// The drag is over; `accepted` if something took it, here or in another app.
    public static func ended(accepted: Bool) {
        guard let drag = current else { return }
        current = nil
        isRefused = false
        let operation = drag.operation ?? (accepted ? .copy : .cancel)
        drag.report(.ending(operation))
        drag.report(.ended(operation))
        if operation != .cancel, operation != .forbidden { drag.report(.dataTransferCompleted) }
    }

    /// The drag that a dropped text stands for, if it is of this app.
    static func drag(for texts: [String]) -> _ActiveDrag? {
        if let current, texts.first == current.text || texts.joined(separator: "\n") == current.text { return current }
        // From a host that doesn't tell of drags.
        return texts.first.flatMap { sources[$0] == nil ? nil : drag(from: $0) }
    }

    private static func drag(from payload: String) -> _ActiveDrag? {
        guard let entry = sources[payload] else {
            return _ActiveDrag(number: next(), payload: payload, source: nil, ids: [], items: [payload])
        }
        guard let source = entry.value, let dragged = source.dragged() else { return nil }
        return _ActiveDrag(number: next(), payload: payload, source: source, ids: dragged.ids, items: dragged.items)
    }

    static func text(of item: Any) -> String {
        switch item {
        case let text as String: text
        case let url as URL: url.absoluteString
        case let provider as NSItemProvider: provider.suggestedName ?? ""
        default: String(describing: item)
        }
    }
}

/// `draggable`, `onDrag`: one view and what it stands for.
@MainActor
final class _DragSource: _DragProviding {
    private(set) var payload = ""
    var item: @MainActor () -> Any? = { nil }
    var itemID: @MainActor (Any) -> AnyHashable? = { _ in nil }
    /// `draggable(containerItemID:)`, whose items the container has.
    var containerItemID: AnyHashable?
    var namespace: Namespace.ID?
    /// What to show under the pointer in place of the view.
    var preview: AnyView?
    var dragContext = _DragContext()
    private(set) var draggedID: AnyHashable?

    func token() -> String {
        if payload.isEmpty {
            payload = "tepui-drag:\(_DragCenter.next())"
            _DragCenter.add(self, as: payload)
        }
        return payload
    }

    func dragged() -> (ids: [AnyHashable], items: [Any])? {
        let own = containerItemID == nil ? item() : nil
        draggedID = containerItemID ?? own.flatMap(itemID)
        if let draggedID, let found = dragContext.dragged(draggedID, in: namespace) { return found.items.isEmpty ? nil : found }
        return own.map { ([draggedID].compactMap(\.self), [$0]) }
    }
}

/// Holds a closure of a modifier, so that the environment stays equal when the view is built again.
@MainActor
final class _DragBox<Value>: Equatable {
    var value: Value?
    nonisolated init() {}
    nonisolated static func == (a: _DragBox, b: _DragBox) -> Bool { a === b }
}

/// What the modifiers around a view say of drags and drops.
struct _DragContext: Equatable {
    /// The items for the ids; nil if the ids are of another type.
    var containers: [Namespace.ID?: _DragBox<([AnyHashable]) -> [Any]?>] = [:]
    var selections: [Namespace.ID?: _DragBox<() -> [AnyHashable]>] = [:]
    var configuration: _DragBox<DragConfiguration>?
    var dragUpdates: [_DragBox<(DragSession) -> Void>] = []
    var dropUpdates: [_DragBox<(DropSession) -> Void>] = []
    var dropConfiguration: _DragBox<(DropSession) -> DropConfiguration>?
    /// The nearest `dropDestination` around the rows of a `reorderable()`.
    var target: _DropState?

    static func == (a: Self, b: Self) -> Bool {
        a.containers == b.containers && a.selections == b.selections && a.configuration == b.configuration
            && a.dragUpdates == b.dragUpdates && a.dropUpdates == b.dropUpdates
            && a.dropConfiguration == b.dropConfiguration && a.target === b.target
    }

    /// The item, and with it the selected ones if it is one of them. Nil without a container for it.
    @MainActor
    func dragged(_ id: AnyHashable, in namespace: Namespace.ID?, orAll others: [AnyHashable] = []) -> (ids: [AnyHashable], items: [Any])? {
        guard let container = containers[namespace]?.value else { return nil }
        var ids = [id]
        if let selected = selections[namespace]?.value?(), selected.contains(id) { ids = selected } else if others.contains(id) { ids = others }
        return container(ids).map { (ids, $0) }
    }
}

private struct _DragContextKey: EnvironmentKey { static var defaultValue: _DragContext { _DragContext() } }
private struct _SpringLoadingKey: EnvironmentKey { static var defaultValue: SpringLoadingBehavior { .automatic } }

extension EnvironmentValues {
    var dragContext: _DragContext {
        get { self[_DragContextKey.self] }
        set { self[_DragContextKey.self] = newValue }
    }

    public var springLoadingBehavior: SpringLoadingBehavior {
        get { self[_SpringLoadingKey.self] }
        set { self[_SpringLoadingKey.self] = newValue }
    }
}

private struct _DragContextView<Content: View, Value>: View {
    let content: Content
    let value: Value
    let set: @MainActor (inout _DragContext, _DragBox<Value>) -> Void
    @State private var box = _DragBox<Value>()

    var body: some View {
        box.value = value
        return content.transformEnvironment(\.dragContext) { [box, set] in set(&$0, box) }
    }
}

private struct _DraggableView<Content: View>: View {
    let content: Content
    let item: @MainActor () -> Any?
    var itemID: @MainActor (Any) -> AnyHashable? = { _ in nil }
    var containerItemID: AnyHashable?
    var namespace: Namespace.ID?
    /// A text that needs no token, as nothing asks for more than it.
    var plain: (@MainActor () -> String)?
    var preview: AnyView?
    @State private var source = _DragSource()
    @Environment(\.dragContext) private var context

    var body: some View {
        let payload: String
        if let plain, context.configuration == nil, context.dragUpdates.isEmpty {
            payload = plain()
        } else {
            source.item = item
            source.itemID = itemID
            source.containerItemID = containerItemID
            source.namespace = namespace
            source.dragContext = context
            source.preview = preview
            payload = source.token()
        }
        return ModifierView(content: content) { $0.dragPayload = payload }
    }
}

/// `draggable(_:preview:)`: the preview is drawn as it would look here.
private struct _PreviewedDraggableView<Content: View>: View, _SeveralWrapping {
    let draggable: _DraggableView<Content>
    let preview: AnyView
    var content: Content { draggable.content }
    @Environment(\.self) private var environment

    init(_ draggable: _DraggableView<Content>, preview: AnyView) { (self.draggable, self.preview) = (draggable, preview) }

    var body: some View {
        var view = draggable
        view.preview = AnyView(EnvironmentModifierView(content: preview) { [environment] in $0 = environment })
        return view
    }

    func around(_ subview: Subview) -> some View { _PreviewedDraggableView<Subview>(draggable.around(subview), preview: preview) }
}

extension _DraggableView: _SeveralWrapping {
    func around(_ subview: Subview) -> _DraggableView<Subview> {
        _DraggableView<Subview>(
            content: subview, item: item, itemID: itemID, containerItemID: containerItemID, namespace: namespace, plain: plain,
            preview: preview
        )
    }
}

extension View {
    /// Lets people drag the view, which stands for this item.
    public func draggable<T: Transferable>(_ payload: @autoclosure @escaping () -> T) -> some View {
        _DraggableView(content: self, item: payload, plain: T.self == String.self || T.self == URL.self ? { _DragCenter.text(of: payload()) } : nil)
    }

    /// `preview` is under the finger or the pointer while it is dragged. Windows still shows the view itself.
    public func draggable<V: View, T: Transferable>(_ payload: @autoclosure @escaping () -> T, @ViewBuilder preview: () -> V) -> some View {
        _PreviewedDraggableView(_DraggableView(content: self, item: payload), preview: AnyView(preview()))
    }

    public func draggable<Item: Transferable & Identifiable>(_ item: @autoclosure @escaping () -> Item) -> some View where Item.ID: Sendable {
        _draggable(item, id: { $0.id }, in: nil)
    }

    public func draggable<Item: Transferable & Identifiable>(
        _ item: @autoclosure @escaping () -> Item, containerNamespace: Namespace.ID
    ) -> some View where Item.ID: Sendable {
        _draggable(item, id: { $0.id }, in: containerNamespace)
    }

    public func draggable<Item: Transferable & Identifiable, Preview: View>(
        _ item: @autoclosure @escaping () -> Item, @ViewBuilder preview: () -> Preview
    ) -> some View where Item.ID: Sendable {
        _PreviewedDraggableView(_draggable(item, id: { $0.id }, in: nil), preview: AnyView(preview()))
    }

    public func draggable<Item: Transferable & Identifiable, Preview: View>(
        _ item: @autoclosure @escaping () -> Item, containerNamespace: Namespace.ID, @ViewBuilder preview: () -> Preview
    ) -> some View where Item.ID: Sendable {
        _PreviewedDraggableView(_draggable(item, id: { $0.id }, in: containerNamespace), preview: AnyView(preview()))
    }

    /// The view stands for an item of the `dragContainer` around it, and is dragged with the others that are selected.
    public func draggable<ItemID: Hashable & Sendable>(containerItemID: ItemID, containerNamespace: Namespace.ID? = nil) -> some View {
        _DraggableView(content: self, item: { nil }, containerItemID: AnyHashable(containerItemID), namespace: containerNamespace)
    }

    /// Nil: not to be dragged now.
    public func draggable<Item: Transferable & Identifiable>(
        _ itemType: Item.Type = Item.self, item: @autoclosure @escaping () -> Item?, containerNamespace: Namespace.ID? = nil
    ) -> some View where Item.ID: Sendable {
        _draggable(item, id: { $0.id }, in: containerNamespace)
    }

    public func draggable<Item: Transferable & Identifiable>(
        _ itemType: Item.Type = Item.self, containerNamespace: Namespace.ID? = nil, _ item: @escaping () -> Item?
    ) -> some View where Item.ID: Sendable {
        _draggable(item, id: { $0.id }, in: containerNamespace)
    }

    public func draggable<Item: Transferable, ItemID: Hashable & Sendable>(
        _ itemType: Item.Type = Item.self, id: KeyPath<Item, ItemID>, item: @autoclosure @escaping () -> Item?,
        containerNamespace: Namespace.ID? = nil
    ) -> some View {
        _draggable(item, id: { $0[keyPath: id] }, in: containerNamespace)
    }

    public func draggable<Item: Transferable, ItemID: Hashable & Sendable>(
        _ itemType: Item.Type = Item.self, id: KeyPath<Item, ItemID>, containerNamespace: Namespace.ID? = nil,
        _ payload: @escaping () -> Item?
    ) -> some View {
        _draggable(payload, id: { $0[keyPath: id] }, in: containerNamespace)
    }

    private func _draggable<Item, ID: Hashable>(
        _ item: @escaping () -> Item?, id: @escaping (Item) -> ID, in namespace: Namespace.ID?
    ) -> _DraggableView<Self> {
        _DraggableView(content: self, item: { item() }, itemID: { ($0 as? Item).map { AnyHashable(id($0)) } }, namespace: namespace)
    }

    public func onDrag(_ data: @escaping () -> NSItemProvider) -> some View { _DraggableView(content: self, item: data) }

    /// `preview` is under the finger or the pointer while it is dragged. Windows still shows the view itself.
    public func onDrag<V: View>(_ data: @escaping () -> NSItemProvider, @ViewBuilder preview: () -> V) -> some View {
        _PreviewedDraggableView(_DraggableView(content: self, item: data), preview: AnyView(preview()))
    }

    // MARK: Containers

    /// Has the items for the ids of the views that are dragged. None: they can't be.
    public func dragContainer<Item: Transferable & Identifiable, Data: Collection>(
        for itemType: Item.Type = Item.self, in namespace: Namespace.ID? = nil, _ payload: @escaping (_ draggedItemIDs: [Item.ID]) -> Data
    ) -> some View where Item == Data.Element, Item.ID: Sendable {
        _dragContainer(in: namespace) { (ids: [Item.ID]) in Array(payload(ids)) }
    }

    @_disfavoredOverload
    public func dragContainer<Item: Transferable & Identifiable, Data: Collection>(
        for itemType: Item.Type = Item.self, in namespace: Namespace.ID? = nil, _ payload: @escaping (_ draggedItemID: Item.ID) -> Data
    ) -> some View where Item == Data.Element, Item.ID: Sendable {
        _dragContainer(in: namespace) { (ids: [Item.ID]) in ids.flatMap { Array(payload($0)) as [Any] } }
    }

    public func dragContainer<ItemID: Hashable & Sendable, Item: Transferable, Data: Collection>(
        for itemType: Item.Type = Item.self, itemID: KeyPath<Item, ItemID>, in namespace: Namespace.ID? = nil,
        _ payload: @escaping (_ draggedItemIDs: [ItemID]) -> Data
    ) -> some View where Item == Data.Element {
        _dragContainer(in: namespace) { (ids: [ItemID]) in Array(payload(ids)) }
    }

    @_disfavoredOverload
    public func dragContainer<ItemID: Hashable & Sendable, Item: Transferable, Data: Collection>(
        for itemType: Item.Type = Item.self, itemID: KeyPath<Item, ItemID>, in namespace: Namespace.ID? = nil,
        _ payload: @escaping (_ draggedItemID: ItemID) -> Data
    ) -> some View where Item == Data.Element {
        _dragContainer(in: namespace) { (ids: [ItemID]) in ids.flatMap { Array(payload($0)) as [Any] } }
    }

    private func _dragContainer<ItemID: Hashable>(in namespace: Namespace.ID?, _ items: @escaping ([ItemID]) -> [Any]) -> some View {
        let value: ([AnyHashable]) -> [Any]? = { ids in
            let own = ids.compactMap { $0.base as? ItemID }
            return own.count == ids.count ? items(own) : nil
        }
        return _DragContextView(content: self, value: value) { $0.containers[namespace] = $1 }
    }

    /// Which items of the container are dragged together.
    public func dragContainerSelection<ItemID: Hashable & Sendable>(
        _ selection: @autoclosure @escaping () -> [ItemID], containerNamespace: Namespace.ID? = nil
    ) -> some View {
        _DragContextView(content: self, value: { selection().map { AnyHashable($0) } }) { $0.selections[containerNamespace] = $1 }
    }

    // MARK: Sessions

    public func dragConfiguration(_ configuration: DragConfiguration) -> some View {
        _DragContextView(content: self, value: configuration) { $0.configuration = $1 }
    }

    /// Follows the drags that begin in this view.
    public func onDragSessionUpdated(_ onUpdate: @escaping (DragSession) -> Void) -> some View {
        _DragContextView(content: self, value: onUpdate) { $0.dragUpdates.append($1) }
    }

    /// Follows what is dragged over the `dropDestination` in this view.
    public func onDropSessionUpdated(_ onUpdate: @escaping (DropSession) -> Void) -> some View {
        _DragContextView(content: self, value: onUpdate) { $0.dropUpdates.append($1) }
    }

    /// What a drop on the `dropDestination` in this view does. `.forbidden` and `.cancel` refuse it.
    public func dropConfiguration(_ configuration: @escaping (DropSession) -> DropConfiguration) -> some View {
        _DragContextView(content: self, value: configuration) { $0.dropConfiguration = $1 }
    }

    public func dragPreviewsFormation(_ formation: DragDropPreviewsFormation) -> some View {
        _hasNoEffectYet()
        return self
    }

    public func dropPreviewsFormation(_ formation: DragDropPreviewsFormation) -> some View {
        _hasNoEffectYet()
        return self
    }

    /// `.enabled`: a button is pressed when something that is dragged is held over it.
    public func springLoadingBehavior(_ behavior: SpringLoadingBehavior) -> some View {
        environment(\.springLoadingBehavior, behavior)
    }
}

// MARK: Dropping

/// What was dropped.
struct _Dropped {
    /// Of this app.
    let drag: _ActiveDrag?
    let texts: [String]

    /// The items if they are at hand; nil if they have to be read first.
    @MainActor
    func ready<T: Transferable>(_ type: T.Type) -> [T]? {
        if let drag {
            let items = drag.items.compactMap { $0 as? T }
            if items.count == drag.items.count { return items }
            guard drag.items.allSatisfy({ $0 is String || $0 is URL }) else { return nil }
        }
        let texts = drag.map { $0.items.map(_DragCenter.text(of:)) } ?? texts
        if T.self == String.self { return texts as? [T] }
        if T.self == URL.self { return texts.compactMap { URL(string: $0) } as? [T] }
        return nil
    }

    #if !(os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS))
    @MainActor
    func read<T: Transferable>(_ type: T.Type) async -> [T] {
        var found: [T] = []
        for source in await sources() where !Task.isCancelled {
            for part in source {
                guard let item = try? await T._item(from: part) else { continue }
                found.append(item)
                break
            }
        }
        return found
    }

    /// The representations of each item.
    @MainActor
    private func sources() async -> [[_TransferSource]] {
        guard let drag else { return texts.map { [Self.source(of: $0)] } }
        var all: [[_TransferSource]] = []
        for item in drag.items {
            if let provider = item as? NSItemProvider {
                var parts: [_TransferSource] = []
                for name in provider.registeredTypeIdentifiers {
                    guard let type = UTType(name) else { continue }
                    let data = await withCheckedContinuation { done in
                        _ = provider.loadDataRepresentation(forTypeIdentifier: name) { data, _ in done.resume(returning: data) }
                    }
                    if let data { parts.append(_TransferSource(types: [type], data: data)) }
                }
                all.append(parts)
            } else if let item = item as? any Transferable {
                all.append(await Self.parts(of: item))
            }
        }
        return all
    }

    @MainActor
    private static func parts<T: Transferable>(of item: T) async -> [_TransferSource] {
        nonisolated(unsafe) let item = item
        return ((try? await T._parts(of: item)) ?? []).map { _TransferSource(types: [$0.type], data: $0.data) }
    }

    private static func source(of text: String) -> _TransferSource {
        if let url = URL(string: text), url.isFileURL {
            return _TransferSource(types: UTType(filenameExtension: url.pathExtension).map { [$0] } ?? [], file: url)
        }
        return _TransferSource(types: [.text], data: Data(text.utf8)) // perhaps JSON or the like
    }
    #else
    /// Apple's `Transferable` doesn't let anyone else read with it. Only tests run here.
    @MainActor
    func read<T: Transferable>(_ type: T.Type) async -> [T] { [] }
    #endif

    /// As `onDrop` gets them.
    @MainActor var providers: [NSItemProvider] {
        let items = drag.map(\.items) ?? texts
        return items.map { $0 as? NSItemProvider ?? _makeStringItemProvider(_DragCenter.text(of: $0)) }
    }
}

struct _DropActions {
    var isTargeted: (@MainActor (Bool) -> Void)?
    /// Asked at each step until the drop; nil leaves it to the rest.
    var updated: (@MainActor (DropSession) -> DropOperation?)?
    /// Whether the app is given the session.
    var wantsSize = false
    /// Whether it takes the drop. `finished` is for when all is read.
    var perform: @MainActor (_ dropped: _Dropped, _ session: DropSession, _ finished: @escaping @MainActor () -> Void) -> Bool
}

/// One view that takes drops.
@MainActor
final class _DropState {
    var actions = _DropActions { _, _, _ in false }
    var context = _DragContext()
    var size = CGSize.zero
    private var session: DropSession?
    private var isTargeted = false

    var follows: Bool { actions.updated != nil || context.dropConfiguration != nil || !context.dropUpdates.isEmpty }

    func hover(_ isOver: Bool, at location: CGPoint) {
        if isOver {
            guard session == nil else { return }
            session = begin(_DragCenter.current, count: 1, at: location)
            report(.entering)
        } else if session != nil {
            report(.exiting)
            session = nil
            _DragCenter.isRefused = false
        }
        guard isOver != isTargeted else { return }
        isTargeted = isOver
        actions.isTargeted?(isOver)
    }

    func moved(to location: CGPoint) {
        guard session != nil else { return }
        session?.location = location
        session?.size = size // a host may tell it after the drag has come in
        report(.active)
    }

    /// `destination` is among the rows in this view, if it fell on one of them.
    func receive(_ texts: [String], at location: CGPoint, destination: (next: AnyHashable?, collection: AnyHashable)? = nil) -> Bool {
        let drag = _DragCenter.drag(for: texts)
        // A row in this view that was let go beside the others stays where it is.
        if destination == nil, let drag, drag.source is _MovableRow, drag.context.target === self { return false }
        if let drag, drag.items.isEmpty { return false }
        var dropped = session ?? begin(drag, count: texts.count, at: location)
        dropped.localSession = drag.map { DropSession.LocalSession(itemIDs: $0.ids) }
        dropped.itemsCount = drag?.items.count ?? texts.count
        dropped.location = location
        dropped.size = size
        dropped.destination = destination
        session = nil
        let configuration = context.dropConfiguration?.value?(dropped)
        if let chosen = configuration?.destination { dropped.destination = chosen }
        let allowed = dropped.suggestedOperations
        let operation = configuration?.operation ?? actions.updated?(dropped) ?? (allowed.contains(.move) && !allowed.contains(.copy) ? .move : .copy)
        _DragCenter.isRefused = false
        let isWanted = operation != .cancel && operation != .forbidden
        dropped.phase = .ended(isWanted ? operation : .cancel)
        let taken = isWanted && actions.perform(_Dropped(drag: drag, texts: texts), dropped) { [context] in
            dropped.phase = .dataTransferCompleted
            for update in context.dropUpdates { update.value?(dropped) }
        }
        if !taken { dropped.phase = .ended(.cancel) }
        drag?.operation = taken ? operation : .cancel
        for update in context.dropUpdates { update.value?(dropped) }
        return taken
    }

    private func begin(_ drag: _ActiveDrag?, count: Int, at location: CGPoint) -> DropSession {
        DropSession(
            id: .init(number: _DragCenter.next()), phase: .entering,
            localSession: drag.map { .init(itemIDs: $0.ids) }, itemsCount: drag.map { max($0.items.count, 1) } ?? count,
            suggestedOperations: drag?.context.configuration?.value?.operationsWithinApp.set ?? .copy,
            size: size, location: location
        )
    }

    private func report(_ phase: DropSession.Phase) {
        session?.phase = phase
        guard let session else { return }
        for update in context.dropUpdates { update.value?(session) }
        let asked = actions.updated?(session)
        guard phase != .exiting else { return }
        let operation = context.dropConfiguration?.value?(session).operation ?? asked
        _DragCenter.isRefused = operation == .cancel || operation == .forbidden
    }
}

public struct DropDestinationModifierView<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    let content: Content
    var isEnabled = true
    let actions: _DropActions

    func _reconcile(into node: ViewNode, reconciler: Reconciler, environment: EnvironmentValues, modifiers: ModifierContext) {
        let state = node.stateBackings[109] as? _DropState ?? _DropState()
        node.stateBackings[109] = state
        state.actions = actions
        state.context = environment.dragContext

        var props = WidgetProperties()
        if isEnabled { props.acceptsDrop = true }
        modifiers.applying(to: &props, environment: environment)
        var hover: (@MainActor (Bool) -> Void)?
        var receive: (@MainActor ([String]) -> Bool)?
        var move: (@MainActor (GestureEvent) -> Void)?
        if isEnabled {
            let location: @MainActor () -> CGPoint = { [weak reconciler] in reconciler?.backend.eventLocation ?? .zero }
            hover = { [weak state] isOver in state?.hover(isOver, at: location()) }
            receive = { [weak state] texts in state?.receive(texts, at: location()) ?? false }
            if state.follows {
                move = { [weak state] event in
                    if event.kind == .drop { state?.moved(to: CGPoint(x: event.x, y: event.y)) }
                }
            }
        }
        var resized: (@MainActor (CGSize) -> Void)?
        if isEnabled, state.follows || actions.wantsSize { resized = { [weak state] size in state?.size = size } }
        _ = reconciler.upsertWidget(
            on: node, descriptor: WidgetDescriptor(kind: .group, properties: props),
            hoverChanged: hover, dropReceived: receive, gestureEvent: move,
            geometryChanged: resized
        )
        var inside = environment
        var context = environment.dragContext
        context.dropUpdates = []
        context.dropConfiguration = nil
        context.target = isEnabled ? state : context.target
        if context != environment.dragContext { inside.dragContext = context }
        let childID = node.identity.appending(.slot(0))
        reconciler.attachChildren([reconciler.reconcile(
            view: content, existing: node.childrenByIdentity[childID], identity: childID, environment: inside,
            modifiers: ModifierContext(), parent: node
        )], to: node)
    }
}

extension View {
    /// Takes items of this type that are dropped on the view.
    @_disfavoredOverload
    public func dropDestination<T: Transferable>(
        for payloadType: T.Type = T.self,
        action: @escaping @MainActor (_ items: [T], _ location: CGPoint) -> Bool,
        isTargeted: @escaping @MainActor (Bool) -> Void = { _ in }
    ) -> DropDestinationModifierView<Self> {
        DropDestinationModifierView(content: self, actions: _DropActions(isTargeted: isTargeted) { dropped, session, finished in
            if let items = dropped.ready(T.self) {
                guard !items.isEmpty, action(items, session.location) else { return false }
                Task { finished() }
                return true
            }
            Task {
                let items = await dropped.read(T.self)
                if !items.isEmpty { _ = action(items, session.location) }
                finished()
            }
            return true
        })
    }

    /// Takes items of this type that are dropped on the view, and tells where among its `reorderable()` rows.
    public func dropDestination<T: Transferable>(
        for type: T.Type = T.self, isEnabled: Bool = true,
        action: @escaping @MainActor (_ items: [T], _ session: DropSession) -> Void
    ) -> DropDestinationModifierView<Self> {
        DropDestinationModifierView(content: self, isEnabled: isEnabled, actions: _DropActions(wantsSize: true) { dropped, session, finished in
            if let items = dropped.ready(T.self) {
                guard !items.isEmpty else { return false }
                action(items, session)
                Task { finished() }
                return true
            }
            Task {
                let items = await dropped.read(T.self)
                if !items.isEmpty { action(items, session) }
                finished()
            }
            return true
        })
    }

    public func onDrop(of supportedContentTypes: [UTType], delegate: any DropDelegate) -> DropDestinationModifierView<Self> {
        let asked = _DelegateDrop(delegate: delegate, types: supportedContentTypes.map(\.identifier))
        return DropDestinationModifierView(content: self, actions: _DropActions(
            isTargeted: nil, updated: { asked.follow($0) }, perform: { asked.perform($0, $1, $2) }
        ))
    }

    public func onDrop(
        of supportedContentTypes: [UTType], isTargeted: Binding<Bool>?, perform action: @escaping @MainActor ([NSItemProvider]) -> Bool
    ) -> DropDestinationModifierView<Self> {
        onDrop(of: supportedContentTypes, isTargeted: isTargeted) { providers, _ in action(providers) }
    }

    public func onDrop(
        of supportedContentTypes: [UTType], isTargeted: Binding<Bool>?,
        perform action: @escaping @MainActor ([NSItemProvider], CGPoint) -> Bool
    ) -> DropDestinationModifierView<Self> {
        DropDestinationModifierView(content: self, actions: _DropActions(isTargeted: { isTargeted?.wrappedValue = $0 }) { dropped, session, finished in
            guard action(dropped.providers, session.location) else { return false }
            Task { finished() }
            return true
        })
    }
}

@MainActor
private struct _DelegateDrop {
    let delegate: any DropDelegate
    let types: [String]

    private func info(_ session: DropSession, _ providers: [NSItemProvider]) -> DropInfo {
        DropInfo(location: session.location, types: types, providers: providers)
    }

    func follow(_ session: DropSession) -> DropOperation? {
        let providers = _DragCenter.current.map { _Dropped(drag: $0, texts: []).providers } ?? []
        let info = info(session, providers)
        if session.phase == .exiting {
            delegate.dropExited(info: info)
            return nil
        }
        guard delegate.validateDrop(info: info) else { return .forbidden }
        if session.phase == .entering {
            delegate.dropEntered(info: info)
            return nil
        }
        return session.phase == .active ? delegate.dropUpdated(info: info)?.operation : nil
    }

    func perform(_ dropped: _Dropped, _ session: DropSession, _ finished: @escaping @MainActor () -> Void) -> Bool {
        let info = info(session, dropped.providers)
        guard delegate.validateDrop(info: info), delegate.performDrop(info: info) else { return false }
        Task { finished() }
        return true
    }
}
