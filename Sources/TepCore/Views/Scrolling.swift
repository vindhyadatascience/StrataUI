// Finding what `ScrollViewReader` and `.scrollPosition` scroll to; backends do the scrolling.

enum ScrollTarget {
    /// A `ForEach` element's id or an `.id(_:)`.
    case id(AnyHashableSendable)
    case edge(Edge)
}

extension ViewNode {
    /// The first view below this one with the given id.
    func descendant(withID id: AnyHashableSendable) -> ViewNode? {
        var queue = children[...]
        while let node = queue.popFirst() {
            if case .explicit(let own) = node.identity.components.last, own == id, !node.collectWidgetHandles().isEmpty {
                return node
            }
            queue.append(contentsOf: node.presentedChildren ?? node.children)
        }
        return nil
    }

    /// Has the first `ForEach` with such a row that is not built build it, and returns that `ForEach`.
    func revealRow(withID id: AnyHashableSendable) -> ViewNode? {
        if revealRow?(id) == true { return self }
        for child in presentedChildren ?? children {
            if let found = child.revealRow(withID: id) { return found }
        }
        return nil
    }

    /// What is at the start or end of the first scrolling widget at or below this node.
    func scrollContentHandle(atEnd: Bool) -> WidgetHandle? {
        if let kind = lastDescriptor?.kind, [.scrollView, .list, .form].contains(kind) {
            return atEnd ? lastAttachedChildHandles.last : lastAttachedChildHandles.first
        }
        for child in presentedChildren ?? children {
            if let found = child.scrollContentHandle(atEnd: atEnd) { return found }
        }
        return nil
    }
}

struct _ScrollPositionView<Content: View, Position: Equatable>: _BuiltinView {
    typealias Body = Never
    var body: Never { fatalError() }

    let content: Content
    let position: Binding<Position>
    let target: @MainActor (Position) -> (ScrollTarget, UnitPoint?)?

    func _reconcile(
        into node: ViewNode, reconciler: Reconciler, environment: EnvironmentValues, modifiers: ModifierContext
    ) {
        let childID = node.identity.appending(.slot(0))
        let child = reconciler.reconcile(
            view: content, existing: node.childrenByIdentity[childID], identity: childID,
            environment: environment, modifiers: modifiers, parent: node
        )
        reconciler.replaceChildren(of: node, with: [child])
        let new = position.wrappedValue
        guard !node.hasObservedValue || node.previousObservedValue as? Position != new else { return }
        node.hasObservedValue = true
        node.previousObservedValue = new
        if let (target, anchor) = target(new) { reconciler.scroll(to: target, anchor: anchor, in: node) }
    }
}
