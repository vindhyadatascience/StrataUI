import Foundation

/// Builds only the rows of a long `ForEach` that are near the viewport, when it sits directly in
/// a `List`, one of its `Section`s, or a `LazyVStack`, and the host supports it. Placeholders
/// stand in for the rows before and after; the host asks for others as they scroll into view.
///
/// A row that scrolls far out of view is unmounted: its `@State` starts over when it returns.
@MainActor
enum _LazyRows {
    /// Lists up to this long build every row.
    nonisolated static let threshold = 60
    /// The rows built before the host has reported which it needs.
    nonisolated static let initialCount = 40

    private static let stateSlot = 101

    private final class Window {
        var rows = 0..<_LazyRows.initialCount
    }

    private struct Placeholder {}

    /// The rows to build now: all of them, unless this is a long lazy list.
    static func builtRows(of total: Int, in node: ViewNode, reconciler: Reconciler) -> Range<Int> {
        guard total > threshold, reconciler.backend.buildsRowsLazily,
              node.parent?.nearestWidgetNode?.laysOutRowsLazily == true else {
            node.stateBackings[stateSlot] = nil
            return 0..<total
        }
        let window = node.stateBackings[stateSlot] as? Window ?? Window()
        node.stateBackings[stateSlot] = window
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
