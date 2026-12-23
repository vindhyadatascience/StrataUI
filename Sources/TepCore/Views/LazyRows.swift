import Foundation

/// Builds only the rows of a long `ForEach` that are near the viewport, when it sits directly in
/// a `List`, one of its `Section`s, or a `LazyVStack`, and the host supports it. Placeholders
/// stand in for the rows before and after; the host asks for others as they scroll into view.
///
/// A row that scrolls far out of view is unmounted. Its `@State` and `@StateObject`s wait for its
/// return, for as long as it is in the data.
@MainActor
enum _LazyRows {
    /// Lists up to this long build every row.
    nonisolated static let threshold = 60
    /// The rows built before the host has reported which it needs.
    nonisolated static let initialCount = 40

    private static let stateSlot = 101

    private final class Window {
        var rows = 0..<_LazyRows.initialCount
        /// The views with a state that waits, by the id of their row.
        var waiting: [AnyHashableSendable: [ViewIdentity]] = [:]
    }

    private struct Placeholder {}

    /// The rows to build now: all of them, unless this is a long lazy list.
    static func builtRows(of total: Int, in node: ViewNode, reconciler: Reconciler) -> Range<Int> {
        guard total > threshold, reconciler.backend.buildsRowsLazily,
              node.parent?.nearestWidgetNode?.laysOutRowsLazily == true else {
            (node.stateBackings[stateSlot] as? Window)?.rows = 0..<initialCount
            return 0..<total
        }
        if let window = node.stateBackings[stateSlot] as? Window { return clamped(window.rows, to: total) }
        let window = Window()
        node.stateBackings[stateSlot] = window
        node.cleanupActions.append { [weak reconciler] in
            window.waiting.values.forEach { reconciler?.forgetStates(of: $0) }
        }
        return clamped(window.rows, to: total)
    }

    /// Moves the rows to build so that `index` is in the middle.
    static func reveal(_ index: Int, in node: ViewNode) {
        guard let window = node.stateBackings[stateSlot] as? Window else { return }
        let count = max(window.rows.count, initialCount)
        window.rows = max(0, index - count / 2)..<(max(0, index - count / 2) + count)
    }

    /// `rows` moved, and if need be shortened, to lie within `total` rows.
    static func clamped(_ rows: Range<Int>, to total: Int) -> Range<Int> {
        let count = min(rows.count, total)
        let first = min(max(0, rows.lowerBound), total - count)
        return first..<(first + count)
    }

    /// Unmounts the rows that aren't in `rows` any more, and keeps the state of those that are in
    /// the data. `ids` are those of the data; they are read only if there is a state to keep.
    static func unmountRows(
        notIn rows: [ViewNode],
        of node: ViewNode,
        ids: () -> Set<AnyHashableSendable>,
        reconciler: Reconciler
    ) {
        guard let window = node.stateBackings[stateSlot] as? Window else { return }
        let depth = node.identity.components.count
        func id(of row: ViewNode) -> AnyHashableSendable? {
            guard row.identity.components.count > depth, case .explicit(let id) = row.identity.components[depth] else { return nil }
            return id
        }
        // What a row that is back did not take, it no longer has.
        if !window.waiting.isEmpty {
            for case let id? in rows.map(id(of:)) {
                if let views = window.waiting.removeValue(forKey: id) { reconciler.forgetStates(of: views) }
            }
        }
        let staying = Set(rows.map(\.identity))
        var others: [ViewNode] = []
        for row in node.children {
            guard !staying.contains(row.identity), let id = id(of: row) else {
                others.append(row)
                continue
            }
            let views = reconciler.unmountKeepingState(row)
            if !views.isEmpty { window.waiting[id, default: []] += views }
        }
        node.children = others
        guard !window.waiting.isEmpty else { return }
        let ids = ids()
        for (id, views) in window.waiting where !ids.contains(id) {
            reconciler.forgetStates(of: views)
            window.waiting[id] = nil
        }
    }

    static func addingPlaceholders(
        to rows: [ViewNode],
        built: Range<Int>,
        total: Int,
        in node: ViewNode,
        reconciler: Reconciler
    ) -> [ViewNode] {
        guard built.count < total, let window = node.stateBackings[stateSlot] as? Window else { return rows }
        let widgets = rows.reduce(0) { $0 + $1.collectWidgetHandles().count }

        func placeholder(slot: Int, for hidden: Range<Int>) -> [ViewNode] {
            guard !hidden.isEmpty else { return [] }
            let identity = node.identity.appending(.slot(slot))
            let child = node.childrenByIdentity[identity]
                ?? reconciler.allocateNode(identity: identity, viewTypeID: ObjectIdentifier(Placeholder.self), parent: node)
            var props = WidgetProperties()
            props.lazyRows = LazyRowsSpan(
                group: node.nodeID,
                first: hidden.lowerBound,
                count: hidden.count,
                builtFirst: built.lowerBound,
                builtCount: built.count,
                builtWidgets: widgets,
                total: total
            )
            _ = reconciler.upsertWidget(
                on: child,
                descriptor: WidgetDescriptor(kind: .group, properties: props),
                rowsNeeded: { [weak node] needed in
                    guard let node, !needed.isEmpty, needed != window.rows else { return }
                    window.rows = needed
                    node.markDirty()
                }
            )
            return [child]
        }

        return placeholder(slot: 0, for: 0..<built.lowerBound) + rows + placeholder(slot: 1, for: built.upperBound..<total)
    }
}

extension ViewNode {
    /// This node if it renders a widget, else its closest ancestor that does.
    var nearestWidgetNode: ViewNode? {
        var cursor: ViewNode? = self
        while let current = cursor, current.widgetHandle == nil { cursor = current.parent }
        return cursor
    }

    /// Whether a `List` or `Form` holds this node, at any depth.
    var isInListOrForm: Bool {
        var cursor = parent
        while let current = cursor {
            if let kind = current.lastDescriptor?.kind, kind == .list || kind == .form { return true }
            cursor = current.parent
        }
        return false
    }
}
