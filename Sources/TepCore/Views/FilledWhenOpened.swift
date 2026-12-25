// Menus and swipe actions whose content is made when they open. A long list has one or more for each row.

import Foundation

/// What a view shows only once people ask for it.
@MainActor
struct _FilledWhenOpened {
    private final class Opened {}
    private static let slot = 106

    private let node: ViewNode
    private let reconciler: Reconciler
    /// Whether the host is to say when it opens. Until then there is no content.
    let isWaiting: Bool

    /// Once it was open the content stays, as an action in it can come after it has closed.
    init(_ content: some View, on node: ViewNode, _ reconciler: Reconciler) {
        (self.node, self.reconciler) = (node, reconciler)
        isWaiting = reconciler.backend.fillsWhenOpened && !reconciler.isMeasurementProbe
            && !(node.stateBackings[Self.slot] is Opened) && !Self.isEmpty(content)
    }

    /// Call it once the node has its widget.
    func listen() {
        guard reconciler.backend.fillsWhenOpened, let handle = node.widgetHandle else { return }
        guard isWaiting else { return reconciler.backend.setBoolChanged(nil, for: handle) }
        reconciler.backend.setBoolChanged({ [weak node, weak reconciler] isOpen in
            guard isOpen, let node, let reconciler, !(node.stateBackings[Self.slot] is Opened) else { return }
            node.stateBackings[Self.slot] = Opened()
            // The host shows it as soon as this returns.
            reconciler.update([node])
        }, for: handle)
    }

    /// The nodes to attach: none while it is waiting.
    func nodes(of content: some View, at identity: ViewIdentity, _ environment: EnvironmentValues) -> [ViewNode] {
        guard !isWaiting else { return [] }
        return [reconciler.reconcile(
            view: content, existing: node.childrenByIdentity[identity], identity: identity,
            environment: environment, modifiers: ModifierContext(), parent: node
        )]
    }

    /// Whether there is nothing in it, as far as that can be told without making it.
    static func isEmpty(_ view: any View) -> Bool {
        if view is EmptyView { return true }
        return (view as? any _PerhapsEmpty)?.isEmptyContent ?? false
    }
}

@MainActor
private protocol _PerhapsEmpty {
    var isEmptyContent: Bool { get }
}

extension AnyView: _PerhapsEmpty {
    fileprivate var isEmptyContent: Bool { _FilledWhenOpened.isEmpty(content) }
}

extension OptionalView: _PerhapsEmpty {
    fileprivate var isEmptyContent: Bool { content.map { _FilledWhenOpened.isEmpty($0) } ?? true }
}

extension ConditionalView: _PerhapsEmpty {
    fileprivate var isEmptyContent: Bool {
        switch self {
        case .first(let content): _FilledWhenOpened.isEmpty(content)
        case .second(let content): _FilledWhenOpened.isEmpty(content)
        }
    }
}

extension Group: _PerhapsEmpty {
    fileprivate var isEmptyContent: Bool { _FilledWhenOpened.isEmpty(content) }
}

extension ForEach: _PerhapsEmpty {
    fileprivate var isEmptyContent: Bool { data.isEmpty }
}

extension TupleView: _PerhapsEmpty {
    fileprivate var isEmptyContent: Bool {
        for part in repeat each value {
            if !_FilledWhenOpened.isEmpty(part) { return false }
        }
        return true
    }
}
