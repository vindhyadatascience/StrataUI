// Finding what `ScrollViewReader` and `.scrollPosition` scroll to; backends do the scrolling.

enum _ScrollDestination {
    /// A `ForEach` element's id or an `.id(_:)`.
    case id(AnyHashableSendable)
    case edge(Edge)
    /// How far the content is scrolled. The anchor puts it there.
    case point(CGPoint)
}

extension ViewNode {
    /// The first view below this one with the given id.
    func descendant(withID id: AnyHashableSendable) -> ViewNode? {
        var queue = children[...]
        while let node = queue.popFirst() {
            if case .explicit(let own) = node.identity.last, own == id, !node.collectWidgetHandles().isEmpty {
                return node
            }
            queue.append(contentsOf: node.presentedChildren ?? node.children)
        }
        return nil
    }

    /// The short sections in this subtree whose rows aren't all built, now set to build them.
    func revealShortSections() -> [ViewNode] {
        if let revealAllRows {
            revealAllRows()
            return [self]
        }
        return children.flatMap { $0.revealShortSections() }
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

/// Which of the rows in a `scrollTargetLayout` is where the anchor of a `.scrollPosition` is, as the
/// user scrolls. Hosts report where the rows are.
@MainActor
final class _ScrollTargets {
    /// Its widget has the source, so it goes when the row does.
    private struct Row { weak var source: PositionSource? }

    var anchor: UnitPoint?
    weak var container: _ScrollContainer?
    /// The user has scrolled. Gets the row that is there now, if any row has a place.
    var onScroll: (@MainActor (AnyHashableSendable?) -> Void)?
    /// What `onScroll` set the position to: that isn't a request to scroll there.
    var reported: Any?
    var geometry: ScrollGeometry?
    /// A point to scroll to once the size of the content is known.
    var pendingPoint: CGPoint?
    /// Where it was sent, and the sizes at that time.
    var sentPoint: (point: CGPoint, geometry: ScrollGeometry)?

    private var rows: [AnyHashableSendable: Row] = [:]
    private var current: AnyHashableSendable?
    private var hasNewOffset = false
    private var isScheduled = false
    /// While the app scrolls, the position stays what the app set. That lasts until things have
    /// stood still for a moment, or one second if nothing had to move.
    private var requestedAt: ContinuousClock.Instant?
    private var lastMove: ContinuousClock.Instant?

    func willScroll() {
        requestedAt = .now
        lastMove = nil
    }

    func source(for id: AnyHashableSendable) -> PositionSource {
        if let source = rows[id]?.source { return source }
        let source = PositionSource()
        source.onChange = { [weak self] in self?.moved() }
        rows[id] = Row(source: source)
        return source
    }

    func geometryChanged(_ new: ScrollGeometry) {
        let old = geometry
        geometry = new
        guard let old, old.contentOffset != new.contentOffset else { return }
        hasNewOffset = true
        moved()
    }

    private func moved() {
        let now = ContinuousClock.now
        if let requestedAt, lastMove.map({ now - $0 > .milliseconds(400) }) ?? (now - requestedAt > .seconds(1)) {
            self.requestedAt = nil
        }
        lastMove = now
        guard !isScheduled else { return }
        isScheduled = true
        Task { @MainActor [weak self] in self?.update() } // when all rows have reported
    }

    private func update() {
        isScheduled = false
        let old = current, new = rowAtAnchor()
        if let new { current = new }
        let hasScrolled = hasNewOffset || (old != nil && new != nil && old != new)
        hasNewOffset = false
        if hasScrolled, requestedAt == nil { onScroll?(new) }
    }

    private func rowAtAnchor() -> AnyHashableSendable? {
        rows = rows.filter { $0.value.source != nil }
        guard let container, let start = container.source.origin, let size = container.size else { return nil }
        let isHorizontal = container.isHorizontal
        let places = rows.compactMap { id, row -> (id: AnyHashableSendable, along: CGFloat, across: CGFloat)? in
            guard let origin = row.source?.origin else { return nil }
            let x = origin.x - start.x, y = origin.y - start.y
            return isHorizontal ? (id, x, y) : (id, y, x)
        }
        guard let anchor else { return places.min { (abs($0.along), $0.across) < (abs($1.along), $1.across) }?.id }
        let line = isHorizontal ? anchor.x * size.width : anchor.y * size.height
        let started = places.filter { $0.along <= (line > 0 ? line - 0.5 : 0.5) }
        return (started.isEmpty ? places : started).min { (-$0.along, $0.across) < (-$1.along, $1.across) }?.id
    }
}

private struct ScrollTargetsKey: EnvironmentKey {
    static var defaultValue: _ScrollTargetsScope { _ScrollTargetsScope() }
}

/// Each step down hands the targets on: `.scrollPosition` to the next scroll view, that to its
/// `scrollTargetLayout`, and that to its rows.
struct _ScrollTargetsScope {
    var forScrollView: _ScrollTargets?
    var forLayout: _ScrollTargets?
    var forRows: _ScrollTargets?
    /// The same steps, for `onScrollTargetVisibilityChange`.
    var visibilityForScrollView: [_TargetVisibility] = []
    var visibilityForLayout: [_TargetVisibility] = []
    var visibilityForRows: [_TargetVisibility] = []
}

extension EnvironmentValues {
    var scrollTargets: _ScrollTargetsScope {
        get { self[ScrollTargetsKey.self] }
        set { self[ScrollTargetsKey.self] = newValue }
    }
}

struct _ScrollPositionView<Content: View, Position: Equatable>: _BuiltinView {
    typealias Body = Never
    var body: Never { fatalError() }

    let content: Content
    let position: Binding<Position>
    let anchor: UnitPoint?
    /// Whether to follow scrolling also where there are no targets, and to scroll to points.
    var needsGeometry = false
    let target: @MainActor (Position) -> (_ScrollDestination, UnitPoint?)?
    /// The position once the user has scrolled to a row, or somewhere.
    let scrolled: @MainActor (Position, AnyHashableSendable?) -> Position

    func _reconcile(
        into node: ViewNode, reconciler: Reconciler, environment: EnvironmentValues, modifiers: ModifierContext
    ) {
        let targets = node.stateBackings[104] as? _ScrollTargets ?? _ScrollTargets()
        node.stateBackings[104] = targets
        targets.anchor = anchor
        targets.onScroll = { [weak targets, position, scrolled] id in
            let old = position.wrappedValue, new = scrolled(old, id)
            guard new != old else { return }
            targets?.reported = new
            position.wrappedValue = new
        }
        var environment = environment
        environment.scrollTargets.forScrollView = targets
        if needsGeometry {
            environment.scrollGeometrySinks.append { [weak targets, weak reconciler, weak node] geometry in
                guard let targets, let reconciler, let node else { return }
                targets.geometryChanged(geometry)
                if let sent = targets.sentPoint {
                    // Hosts are told a part of the way, which was of another length.
                    let isSame = sent.geometry.contentSize == geometry.contentSize && sent.geometry.containerSize == geometry.containerSize
                    targets.sentPoint = nil
                    if !isSame { scroll(to: sent.point, targets, reconciler, node) }
                }
                if let point = targets.pendingPoint { scroll(to: point, targets, reconciler, node) }
            }
        }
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
        let isReported = targets.reported as? Position == new
        targets.reported = nil
        guard !isReported, let (target, anchor) = target(new) else { return }
        targets.willScroll()
        targets.pendingPoint = nil
        targets.sentPoint = nil
        if case .point(let point) = target {
            scroll(to: point, targets, reconciler, node)
        } else {
            reconciler.scroll(to: target, anchor: reconciler.transaction.scrollTargetAnchor ?? anchor, in: node)
        }
    }

    private func scroll(to point: CGPoint, _ targets: _ScrollTargets, _ reconciler: Reconciler, _ node: ViewNode) {
        guard let geometry = targets.geometry else {
            targets.pendingPoint = point
            return
        }
        targets.pendingPoint = nil
        targets.willScroll()
        targets.sentPoint = (point, geometry)
        reconciler.scroll(to: point, geometry, in: node)
    }
}
