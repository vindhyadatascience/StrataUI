// Dropping between the rows of a `ForEach`, on the rows of a table and on buttons, and moving a window by a view in it.

import Foundation
#if (os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)) && canImport(UniformTypeIdentifiers)
import UniformTypeIdentifiers
#endif

// MARK: Between rows

/// What `onInsert` and `dropDestination` of a `ForEach` do.
@MainActor
final class _RowInsert: Equatable {
    var perform: (Int, _Dropped, @escaping @MainActor () -> Void) -> Bool = { _, _, _ in false }

    nonisolated init() {}
    nonisolated static func == (a: _RowInsert, b: _RowInsert) -> Bool { a === b }
}

/// A row that takes drops: before or after itself, or, in a table, on itself.
public final class _RowDrop: Hashable, @unchecked Sendable {
    @MainActor var insert: _RowInsert?
    @MainActor var index = 0
    @MainActor var size = CGSize.zero
    /// What the row itself takes comes first.
    @MainActor var own: _DropActions?
    @MainActor private let state = _DropState()

    @MainActor init() {}

    /// Whether what is dropped goes beside the row, and not on it: hosts can show the place.
    @MainActor public var isBetween: Bool { insert != nil && own == nil }

    public static func == (a: _RowDrop, b: _RowDrop) -> Bool { a === b }
    public func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }

    @MainActor
    func receive(_ texts: [String], at location: CGPoint) -> Bool {
        let own = own, insert = insert
        let place = location.y > size.height / 2 && size.height > 0 ? index + 1 : index
        state.actions = _DropActions { dropped, session, finished in
            if let own, own.perform(dropped, session, finished) { return true }
            return insert?.perform(place, dropped, finished) ?? false
        }
        return state.receive(texts, at: location)
    }
}

/// The rows of one `ForEach`.
@MainActor
final class _RowDrops {
    private var rows: [AnyHashable: _RowDrop] = [:]

    func row(for id: AnyHashable, at index: Int, _ insert: _RowInsert) -> _RowDrop {
        let row = rows[id] ?? _RowDrop()
        rows[id] = row
        (row.index, row.insert) = (index, insert)
        return row
    }

    func keep(_ ids: Set<AnyHashable>) {
        if rows.count > ids.count { rows = rows.filter { ids.contains($0.key) } }
    }
}

private struct _RowInsertKey: EnvironmentKey { static var defaultValue: _RowInsert? { nil } }

extension EnvironmentValues {
    /// For the `ForEach` in it.
    var rowInsert: _RowInsert? {
        get { self[_RowInsertKey.self] }
        set { self[_RowInsertKey.self] = newValue }
    }
}

/// A `ForEach` that things can be dropped into.
public struct _InsertingRows<Content: DynamicViewContent>: View, DynamicViewContent {
    let content: Content
    let perform: @MainActor (Int, _Dropped, @escaping @MainActor () -> Void) -> Bool
    @State private var insert = _RowInsert()

    init(content: Content, perform: @escaping @MainActor (Int, _Dropped, @escaping @MainActor () -> Void) -> Bool) {
        self.content = content
        self.perform = perform
    }

    public var data: Content.Data { content.data }

    public var body: some View {
        insert.perform = perform
        return content.transformEnvironment(\.rowInsert) { [insert] in $0 = insert }
    }
}

extension _InsertingRows: TableRowContent where Content: TableRowContent {
    public var _tableRows: [_TableRowEntry<Content.TableRowValue>] {
        let insert = _RowInsert()
        insert.perform = perform
        return content._tableRows.enumerated().map { index, row in
            var row = row
            row.extras.insert = (index, insert)
            return row
        }
    }
}

extension DynamicViewContent {
    /// What is dropped between the rows, and at which place. Nothing can be dropped while there are no rows.
    public func onInsert(
        of supportedContentTypes: [UTType], perform action: @escaping (Int, [NSItemProvider]) -> Void
    ) -> _InsertingRows<Self> {
        _InsertingRows(content: self) { place, dropped, finished in
            let providers = dropped.providers.filter { provider in
                supportedContentTypes.contains { type in
                    provider.registeredTypeIdentifiers.contains { UTType($0)?.conforms(to: type) ?? ($0 == type.identifier) }
                }
            }
            guard !providers.isEmpty else { return false }
            action(place, providers)
            finished()
            return true
        }
    }

    @_disfavoredOverload
    public func onInsert(
        of acceptedTypeIdentifiers: [String], perform action: @escaping (Int, [NSItemProvider]) -> Void
    ) -> _InsertingRows<Self> {
        onInsert(of: acceptedTypeIdentifiers.compactMap { UTType($0) }, perform: action)
    }

    /// Takes items of this type that are dropped between the rows, and tells at which place. Nothing can be dropped
    /// while there are no rows.
    public func dropDestination<T: Transferable>(
        for payloadType: T.Type = T.self, action: @escaping ([T], Int) -> Void
    ) -> _InsertingRows<Self> {
        _InsertingRows(content: self) { place, dropped, finished in dropped.give(T.self, finished) { action($0, place) } }
    }
}

extension DynamicViewContent where Self: TableRowContent {
    /// Takes items of this type that are dropped between the rows of a table.
    public func dropDestination<T: Transferable>(
        for payloadType: T.Type = T.self, action: @escaping (Int, [T]) -> Void
    ) -> _InsertingRows<Self> {
        _InsertingRows(content: self) { place, dropped, finished in dropped.give(T.self, finished) { action(place, $0) } }
    }
}

extension _Dropped {
    /// The items, at once or when they are read. False if there are none of the type.
    @MainActor
    func give<T: Transferable>(_ type: T.Type, _ finished: @escaping @MainActor () -> Void, to action: @escaping @MainActor ([T]) -> Void) -> Bool {
        if let items = ready(T.self) {
            guard !items.isEmpty else { return false }
            action(items)
            Task { finished() }
            return true
        }
        Task {
            let items = await read(T.self)
            if !items.isEmpty { action(items) }
            finished()
        }
        return true
    }
}

// MARK: Rows of tables

/// What the modifiers of a `TableRow` say.
struct _TableRowExtras {
    var item: (@MainActor () -> Any?)?
    /// Puts the menu around a cell.
    var menu: (@MainActor (AnyView) -> AnyView)?
    var drop: _DropActions?
    var insert: (index: Int, insert: _RowInsert)?

    @MainActor
    func apply(to modifiers: inout ModifierContext, node: ViewNode, environment: EnvironmentValues) {
        if let item {
            let source = node.stateBackings[110] as? _DragSource ?? _DragSource()
            node.stateBackings[110] = source
            source.item = item
            source.dragContext = environment.dragContext
            modifiers.dragPayload = source.token()
        }
        guard drop != nil || insert != nil else { return }
        let row = node.stateBackings[111] as? _RowDrop ?? _RowDrop()
        node.stateBackings[111] = row
        (row.own, row.insert, row.index) = (drop, insert?.insert, insert?.index ?? 0)
        modifiers.rowDrop = row
    }
}

/// Rows with something said of all of them.
public struct _ModifiedTableRows<Content: TableRowContent>: View, TableRowContent {
    nonisolated(unsafe) let content: Content
    let change: @MainActor (inout _TableRowExtras) -> Void

    /// It is a view only so that `ForEach` can hold it.
    public var body: some View { EmptyView() }
    public var _tableRows: [_TableRowEntry<Content.TableRowValue>] {
        content._tableRows.map { row in
            var row = row
            change(&row.extras)
            return row
        }
    }
}

extension TableRowContent {
    /// Takes items of this type that are dropped on the row.
    public func dropDestination<T: Transferable>(
        for payloadType: T.Type = T.self, action: @escaping (_ items: [T]) -> Void
    ) -> _ModifiedTableRows<Self> {
        nonisolated(unsafe) let action = action
        return _ModifiedTableRows(content: self) {
            $0.drop = _DropActions { dropped, _, finished in dropped.give(T.self, finished) { action($0) } }
        }
    }
}

// MARK: Buttons

/// Presses a button when something has been held over it for a while.
@MainActor
final class _SpringLoading {
    static let delay = 0.7
    var action: (@MainActor () -> Void)?
    private var waiting: Task<Void, Never>?

    deinit { waiting?.cancel() }

    func hover(_ isOver: Bool) {
        waiting?.cancel()
        waiting = nil
        _DragCenter.isRefused = isOver // it isn't for the button
        guard isOver else { return }
        waiting = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(Self.delay * 1_000_000_000))
            if !Task.isCancelled { self?.action?() }
        }
    }
}

// MARK: Windows

/// How the running backend lets the person move the window with the drag that is going on. Nil if windows can't be moved.
@MainActor
public enum _WindowDragging {
    public static var begin: (() -> Void)?
}

/// Moves the window by the view. Only where windows can be moved by their app: on Linux and Windows.
public struct WindowDragGesture: Gesture {
    public typealias Body = Never
    public struct Value: Equatable {}

    nonisolated public init() {}
}

extension WindowDragGesture: _Recognizer {
    /// As far as the mouse goes before it is no click.
    private static let least = 4.0
    var leaves: [_GestureLeaf] { [_GestureLeaf(kind: .drag, amount: Self.least, movesWindow: true)] }

    func update(_ input: _GestureInput, _ memory: _GestureMemory) -> _GesturePhase<Value>? {
        switch input.kind {
        case .down, .move:
            let isNew = input.kind == .down || memory.state == .idle
            if isNew { (memory.state, memory.count) = (.undecided, 0) }
            guard memory.count == 0, input.distance >= Self.least else { return isNew ? .possible : nil }
            memory.count = 1
            _WindowDragging.begin?()
            return .changed(Value())
        case .up, .cancel:
            let hadBegun = memory.state == .undecided && memory.count == 1
            memory.state = .idle
            // The window system takes the mouse, which ends the gesture for the app.
            return hadBegun ? .ended(Value()) : .failed
        default: return nil
        }
    }
}
