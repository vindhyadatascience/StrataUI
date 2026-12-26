// Scroll targets that are visible, scroll target behaviors of an app's own, and what is told of scroll bars.

import Foundation

// MARK: - Visible targets

/// Which rows of a `scrollTargetLayout` show, for `onScrollTargetVisibilityChange`.
@MainActor
final class _TargetVisibility {
    /// The view of a row has it as state, so it goes when the row does.
    @MainActor
    final class Row {
        let id: AnyHashableSendable
        var frame: CGRect?
        init(id: AnyHashableSendable) { self.id = id }
    }

    private struct WeakRow { weak var row: Row? }

    var threshold = 0.5
    var action: (@MainActor ([AnyHashableSendable]) -> Void)?
    weak var container: _ScrollContainer?
    private var rows: [ObjectIdentifier: WeakRow] = [:]
    private var visible: [AnyHashableSendable] = []
    private var isScheduled = false

    func moved(_ row: Row, to frame: CGRect) {
        row.frame = frame
        rows[ObjectIdentifier(row)] = WeakRow(row: row)
        schedule()
    }

    func schedule() {
        guard !isScheduled else { return }
        isScheduled = true
        Task { @MainActor [weak self] in self?.update() } // when all rows have reported
    }

    private func update() {
        isScheduled = false
        rows = rows.filter { $0.value.row != nil }
        guard let container, let size = container.size else { return }
        let isHorizontal = container.isHorizontal
        let shown = rows.values.compactMap { entry -> (id: AnyHashableSendable, along: CGFloat, across: CGFloat)? in
            guard let row = entry.row, let frame = row.frame,
                  Self.shownPart(of: frame, in: size, isHorizontal: isHorizontal) >= max(threshold, 1e-6) else { return nil }
            return isHorizontal ? (row.id, frame.minX, frame.minY) : (row.id, frame.minY, frame.minX)
        }
        let new = shown.sorted { ($0.along, $0.across) < ($1.along, $1.across) }.map(\.id)
        guard new != visible else { return }
        visible = new
        action?(new)
    }

    /// How much of a view with this frame shows, from 0 to 1.
    nonisolated static func shownPart(of frame: CGRect, in size: CGSize, isHorizontal: Bool) -> Double {
        let (start, length, room) = isHorizontal ? (frame.minX, frame.width, size.width) : (frame.minY, frame.height, size.height)
        guard length > 0 else { return 0 }
        return Double(max(0, min(start + length, room) - max(start, 0)) / length)
    }
}

/// A row of a target layout that tells where it is.
struct _VisibilityTarget<Content: View>: View {
    let content: Content
    let id: AnyHashableSendable
    let observers: [_TargetVisibility]
    @State private var row: _TargetVisibility.Row

    init(content: Content, id: AnyHashableSendable, observers: [_TargetVisibility]) {
        self.content = content
        self.id = id
        self.observers = observers
        _row = State(wrappedValue: _TargetVisibility.Row(id: id))
    }

    var body: some View {
        let row = row, observers = observers
        content.onGeometryChange(for: CGRect.self, of: { $0.frame(in: .named(_ScrollContainer.space)) }) { frame in
            for observer in observers { observer.moved(row, to: frame) }
        }
    }
}

private struct TargetVisibilityView<Content: View>: View {
    let content: Content
    let threshold: Double
    let action: @MainActor ([AnyHashableSendable]) -> Void
    @State private var visibility = _TargetVisibility()

    var body: some View {
        let visibility = visibility
        visibility.threshold = threshold
        visibility.action = action
        return content.transformEnvironment(\.scrollTargets) { $0.visibilityForScrollView.append(visibility) }
    }
}

public extension View {
    /// Calls `action` with the ids of the views of the `scrollTargetLayout` inside of which at least
    /// `threshold` shows, from the first to the last, whenever these change.
    func onScrollTargetVisibilityChange<ID: Hashable>(
        idType: ID.Type, threshold: Double = 0.5, _ action: @escaping @MainActor ([ID]) -> Void
    ) -> some View {
        #if os(Windows)
        _hasNoEffectYet()
        #endif
        return TargetVisibilityView(content: self, threshold: threshold) { ids in action(ids.compactMap { $0.base as? ID }) }
    }
}

// MARK: - Target behaviors

/// Where a scroll view is going to stop.
public struct ScrollTarget: Hashable {
    /// The part of the content that will show.
    public var rect: CGRect
    public var anchor: UnitPoint?

    public init(rect: CGRect, anchor: UnitPoint? = nil) {
        self.rect = rect
        self.anchor = anchor
    }
}

@dynamicMemberLookup
public struct ScrollTargetBehaviorContext {
    public let originalTarget: ScrollTarget
    /// In points per second.
    public let velocity: CGVector
    public let contentSize: CGSize
    public let containerSize: CGSize
    public let axes: Axis.Set
    let environment: EnvironmentValues

    public subscript<T>(dynamicMember keyPath: KeyPath<EnvironmentValues, T>) -> T { environment[keyPath: keyPath] }
}

public struct ScrollTargetBehaviorProperties: Equatable, Sendable {
    public var limitsScrolls = false
    public init() {}
}

public struct ScrollTargetBehaviorPropertiesContext {
    public let environment: EnvironmentValues
    public let axes: Axis.Set
}

/// Decides where a scroll view stops. Off Apple platforms a behavior of an app's own is asked once
/// the content stands still, with the place it stopped at as the target, and the content then moves
/// on to where the behavior wants it.
public protocol ScrollTargetBehavior {
    typealias TargetContext = ScrollTargetBehaviorContext
    typealias Properties = ScrollTargetBehaviorProperties
    typealias PropertiesContext = ScrollTargetBehaviorPropertiesContext

    func updateTarget(_ target: inout ScrollTarget, context: TargetContext)
    /// Nothing asks for these yet.
    func properties(context: PropertiesContext) -> Properties
}

public extension ScrollTargetBehavior {
    func properties(context: PropertiesContext) -> Properties { Properties() }
}

public struct AnyScrollTargetBehavior: ScrollTargetBehavior {
    public var base: any ScrollTargetBehavior
    public init(_ base: some ScrollTargetBehavior) { self.base = base }
    public func updateTarget(_ target: inout ScrollTarget, context: TargetContext) { base.updateTarget(&target, context: context) }
    public func properties(context: PropertiesContext) -> Properties { base.properties(context: context) }
}

public struct PagingScrollTargetBehavior: ScrollTargetBehavior, Sendable {
    nonisolated public init() {}

    /// To the page that shows most of itself.
    public func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {
        func page(_ offset: CGFloat, _ page: CGFloat, _ content: CGFloat) -> CGFloat {
            page > 0 ? min((offset / page).rounded() * page, max(0, content - page)) : offset
        }
        if context.axes.contains(.horizontal) {
            target.rect.origin.x = page(target.rect.minX, context.containerSize.width, context.contentSize.width)
        }
        if context.axes.contains(.vertical) {
            target.rect.origin.y = page(target.rect.minY, context.containerSize.height, context.contentSize.height)
        }
    }
}

public struct ViewAlignedScrollTargetBehavior: ScrollTargetBehavior, Sendable {
    public enum LimitBehavior: Sendable {
        case automatic
        case always
        case alwaysByOne
        case alwaysByFew
        case never
    }

    public let limitBehavior: LimitBehavior
    let anchor: UnitPoint?

    nonisolated public init(limitBehavior: LimitBehavior = .automatic) {
        self.init(limitBehavior: limitBehavior, anchor: nil)
    }

    /// `anchor` of a view stops at the same place of the scroll view. Without one, views stop at the beginning.
    nonisolated public init(limitBehavior: LimitBehavior, anchor: UnitPoint?) {
        self.limitBehavior = limitBehavior
        self.anchor = anchor
    }

    nonisolated public init(anchor: UnitPoint?) { self.init(limitBehavior: .automatic, anchor: anchor) }

    /// The scroll view does this itself. A behavior that calls it from its own gets the target back as it is.
    public func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {}
}

public extension ScrollTargetBehavior where Self == PagingScrollTargetBehavior {
    nonisolated static var paging: PagingScrollTargetBehavior { PagingScrollTargetBehavior() }
}

public extension ScrollTargetBehavior where Self == ViewAlignedScrollTargetBehavior {
    nonisolated static var viewAligned: ViewAlignedScrollTargetBehavior { ViewAlignedScrollTargetBehavior() }

    nonisolated static func viewAligned(
        limitBehavior: ViewAlignedScrollTargetBehavior.LimitBehavior
    ) -> ViewAlignedScrollTargetBehavior {
        ViewAlignedScrollTargetBehavior(limitBehavior: limitBehavior)
    }

    nonisolated static func viewAligned(
        limitBehavior: ViewAlignedScrollTargetBehavior.LimitBehavior, anchor: UnitPoint?
    ) -> ViewAlignedScrollTargetBehavior {
        ViewAlignedScrollTargetBehavior(limitBehavior: limitBehavior, anchor: anchor)
    }

    nonisolated static func viewAligned(anchor: UnitPoint?) -> ViewAlignedScrollTargetBehavior {
        ViewAlignedScrollTargetBehavior(anchor: anchor)
    }
}

/// Where hosts have a scroll view stop by themselves.
struct _ScrollSnap: Equatable {
    /// "paging" or "aligned".
    var kind: String
    var anchor: UnitPoint?
    var isByOne = false
}

/// Asks a behavior of the app's own where to go once a scroll view has come to rest.
@MainActor
final class _ScrollSettling {
    var behavior: (any ScrollTargetBehavior)?
    var environment = EnvironmentValues()
    var scroll: (@MainActor (CGPoint, ScrollGeometry) -> Void)?
    var pause = Duration.milliseconds(120)

    private var geometry: ScrollGeometry?
    private var start: (offset: CGPoint, time: ContinuousClock.Instant)?
    /// Where the behavior sent the content: coming to rest there is no reason to ask again.
    private var destination: CGPoint?
    private var rest: Task<Void, Never>?

    deinit { rest?.cancel() }

    func geometryChanged(_ new: ScrollGeometry) {
        let old = geometry
        geometry = new
        // A size that changes can move the content too, but nobody scrolls then.
        guard behavior != nil, let old, old.contentOffset != new.contentOffset, old.contentSize == new.contentSize,
              old.containerSize == new.containerSize else { return }
        if start == nil { start = (old.contentOffset, .now) }
        rest?.cancel()
        rest = Task { @MainActor [weak self, pause] in
            try? await Task.sleep(for: pause)
            guard !Task.isCancelled else { return }
            self?.cameToRest()
        }
    }

    private func cameToRest() {
        guard let behavior, let geometry, let start else { return }
        self.start = nil
        let offset = geometry.contentOffset
        if let destination {
            self.destination = nil
            if abs(destination.x - offset.x) < 2, abs(destination.y - offset.y) < 2 { return }
        }
        let time = start.time.duration(to: .now) - pause
        let seconds = max(0.016, Double(time.components.seconds) + Double(time.components.attoseconds) / 1e18)
        let room = CGSize(
            width: max(0, geometry.contentSize.width - geometry.containerSize.width),
            height: max(0, geometry.contentSize.height - geometry.containerSize.height)
        )
        var axes: Axis.Set = []
        if room.width > 0.5 { axes.insert(.horizontal) }
        if room.height > 0.5 { axes.insert(.vertical) }
        let original = ScrollTarget(rect: CGRect(origin: offset, size: geometry.containerSize))
        var target = original
        behavior.updateTarget(&target, context: ScrollTargetBehaviorContext(
            originalTarget: original,
            velocity: CGVector(dx: (offset.x - start.offset.x) / seconds, dy: (offset.y - start.offset.y) / seconds),
            contentSize: geometry.contentSize, containerSize: geometry.containerSize, axes: axes, environment: environment
        ))
        guard target.rect.minX.isFinite, target.rect.minY.isFinite else { return }
        let wanted = CGPoint(x: min(room.width, max(0, target.rect.minX)), y: min(room.height, max(0, target.rect.minY)))
        guard abs(wanted.x - offset.x) >= 1 || abs(wanted.y - offset.y) >= 1 else { return }
        destination = wanted
        scroll?(wanted, geometry)
    }
}

struct _ScrollTargetBehaviorView<Content: View>: _BuiltinView {
    typealias Body = Never
    var body: Never { fatalError() }

    nonisolated(unsafe) let content: Content
    /// Nil if the host does it.
    nonisolated(unsafe) let behavior: (any ScrollTargetBehavior)?

    func _reconcile(
        into node: ViewNode, reconciler: Reconciler, environment: EnvironmentValues, modifiers: ModifierContext
    ) {
        var environment = environment
        if let behavior {
            let settling = node.stateBackings[105] as? _ScrollSettling ?? _ScrollSettling()
            node.stateBackings[105] = settling
            settling.behavior = behavior
            settling.environment = environment
            settling.scroll = { [weak reconciler, weak node] point, geometry in
                guard let reconciler, let node else { return }
                reconciler.scroll(to: point, geometry, in: node)
            }
            environment.scrollGeometrySinks.append { [weak settling] in settling?.geometryChanged($0) }
        }
        let childID = node.identity.appending(.slot(0))
        let child = reconciler.reconcile(
            view: content, existing: node.childrenByIdentity[childID], identity: childID,
            environment: environment, modifiers: modifiers, parent: node
        )
        reconciler.replaceChildren(of: node, with: [child])
    }
}

extension Reconciler {
    /// Lines up the same part of the content and of what shows of it, which puts the content there.
    func scroll(to point: CGPoint, _ geometry: ScrollGeometry, in node: ViewNode) {
        func part(_ offset: CGFloat, _ hidden: CGFloat) -> CGFloat { hidden > 0 ? min(1, max(0, offset / hidden)) : 0 }
        scroll(to: .point(point), anchor: UnitPoint(
            x: part(point.x, geometry.contentSize.width - geometry.containerSize.width),
            y: part(point.y, geometry.contentSize.height - geometry.containerSize.height)
        ), in: node)
    }
}

public extension View {
    /// Where scroll views stop. The modifier nearest to the scroll view counts.
    nonisolated func scrollTargetBehavior(_ behavior: some ScrollTargetBehavior) -> some View {
        #if os(Windows)
        _hasNoEffectYet()
        #endif
        var own: any ScrollTargetBehavior = behavior
        while let any = own as? AnyScrollTargetBehavior { own = any.base }
        let snap: _ScrollSnap? = if own is PagingScrollTargetBehavior {
            _ScrollSnap(kind: "paging")
        } else if let aligned = own as? ViewAlignedScrollTargetBehavior {
            _ScrollSnap(kind: "aligned", anchor: aligned.anchor, isByOne: aligned.limitBehavior == .alwaysByOne)
        } else {
            nil
        }
        return _ScrollTargetBehaviorView(
            content: ModifierView(content: self) { $0.scrollSnap = .some(snap) }, behavior: snap == nil ? own : nil
        )
    }
}

// MARK: - Anchors

public struct ScrollAnchorRole: Hashable, Sendable {
    private let name: String
    /// Where the scrolling starts.
    public static let initialOffset = ScrollAnchorRole(name: "initialOffset")
    /// What stays in place as the content or the scroll view changes size.
    public static let sizeChanges = ScrollAnchorRole(name: "sizeChanges")
    /// Where content is that is smaller than the scroll view.
    public static let alignment = ScrollAnchorRole(name: "alignment")
}

public extension View {
    /// The anchor for one role, whatever `defaultScrollAnchor(_:)` says. Without one for `.sizeChanges`, content that
    /// starts at an anchor stays there while it grows, until someone scrolls away. Lists don't follow `.alignment`.
    nonisolated func defaultScrollAnchor(_ anchor: UnitPoint?, for role: ScrollAnchorRole) -> ModifierView<Self> {
        ModifierView(content: self) { $0.scrollAnchorRoles = [role: anchor].merging($0.scrollAnchorRoles ?? [:]) { new, _ in new } }
    }
}

/// The anchors of a scroll view, from its own modifiers and from around it.
struct _ScrollAnchors {
    var all: UnitPoint?
    var roles: [ScrollAnchorRole: UnitPoint?] = [:]

    mutating func apply(_ own: ModifierContext) {
        if let anchor = own.scrollAnchor {
            all = anchor
            roles = [:]
        }
        if let ownRoles = own.scrollAnchorRoles { roles.merge(ownRoles) { _, new in new } }
    }

    /// For the scroll view itself, not for those inside it.
    @MainActor
    static func take(_ modifiers: ModifierContext, _ environment: inout EnvironmentValues, into properties: inout WidgetProperties) {
        var anchors = environment.inheritedStyles.scrollAnchors
        environment.inheritedStyles.scrollAnchors = _ScrollAnchors()
        anchors.apply(modifiers)
        properties.scrollAnchor = anchors.roles[.initialOffset] ?? anchors.all
        if let held = anchors.roles[.sizeChanges], held != properties.scrollAnchor {
            properties.scrollSizeAnchor = held ?? .topLeading
        } else if anchors.roles[.initialOffset] != nil, let all = anchors.all, all != properties.scrollAnchor {
            properties.scrollSizeAnchor = all
        }
        properties.scrollAlignment = anchors.roles[.alignment] ?? anchors.all
    }
}

private struct _ScrollTargetAnchorKey: TransactionKey { static var defaultValue: UnitPoint? { nil } }

extension Transaction {
    /// Where the view goes that a `scrollPosition` changed in this transaction asks for.
    public var scrollTargetAnchor: UnitPoint? {
        get { self[_ScrollTargetAnchorKey.self] }
        set { self[_ScrollTargetAnchorKey.self] = newValue }
    }
}

// MARK: - Scroll bars and bouncing

private struct VerticalIndicatorsKey: EnvironmentKey { static var defaultValue: ScrollIndicatorVisibility { .automatic } }
private struct HorizontalIndicatorsKey: EnvironmentKey { static var defaultValue: ScrollIndicatorVisibility { .automatic } }
private struct VerticalBounceKey: EnvironmentKey { static var defaultValue: ScrollBounceBehavior { .automatic } }
private struct HorizontalBounceKey: EnvironmentKey { static var defaultValue: ScrollBounceBehavior { .automatic } }

public extension EnvironmentValues {
    var verticalScrollIndicatorVisibility: ScrollIndicatorVisibility {
        get { self[VerticalIndicatorsKey.self] }
        set { self[VerticalIndicatorsKey.self] = newValue }
    }
    var horizontalScrollIndicatorVisibility: ScrollIndicatorVisibility {
        get { self[HorizontalIndicatorsKey.self] }
        set { self[HorizontalIndicatorsKey.self] = newValue }
    }
    var verticalScrollBounceBehavior: ScrollBounceBehavior {
        get { self[VerticalBounceKey.self] }
        set { self[VerticalBounceKey.self] = newValue }
    }
    var horizontalScrollBounceBehavior: ScrollBounceBehavior {
        get { self[HorizontalBounceKey.self] }
        set { self[HorizontalBounceKey.self] = newValue }
    }

    /// Whether no scroll bar is to show along any of these axes.
    func hidesScrollIndicators(along axes: Axis.Set) -> Bool {
        func isHidden(_ visibility: ScrollIndicatorVisibility) -> Bool { visibility == .hidden || visibility == .never }
        return (!axes.contains(.vertical) || isHidden(verticalScrollIndicatorVisibility))
            && (!axes.contains(.horizontal) || isHidden(horizontalScrollIndicatorVisibility))
    }
}

public extension View {
    /// Of all scroll views and lists in this view. One that scrolls both ways hides its bars if both are hidden.
    nonisolated func scrollIndicators(_ visibility: ScrollIndicatorVisibility, axes: Axis.Set = [.vertical, .horizontal]) -> some View {
        transformEnvironment(\.self) {
            if axes.contains(.vertical) { $0.verticalScrollIndicatorVisibility = visibility }
            if axes.contains(.horizontal) { $0.horizontalScrollIndicatorVisibility = visibility }
        }
    }

    /// Hosts bounce, or don't, as is usual there. The environment tells what was asked for.
    nonisolated func scrollBounceBehavior(_ behavior: ScrollBounceBehavior, axes: Axis.Set = .vertical) -> some View {
        transformEnvironment(\.self) {
            if axes.contains(.vertical) { $0.verticalScrollBounceBehavior = behavior }
            if axes.contains(.horizontal) { $0.horizontalScrollBounceBehavior = behavior }
        }
    }

    /// The bars of the scroll views and lists in this view show for a moment when it appears.
    nonisolated func scrollIndicatorsFlash(onAppear: Bool) -> some View {
        #if os(Windows)
        if onAppear { _hasNoEffectYet() }
        #endif
        return _FlashingScrollBars(content: self, trigger: 0, flashesFirst: onAppear)
    }

    /// The same each time `value` changes.
    nonisolated func scrollIndicatorsFlash(trigger value: some Equatable) -> some View {
        #if os(Windows)
        _hasNoEffectYet()
        #endif
        return _FlashingScrollBars(content: self, trigger: value, flashesFirst: false)
    }

    /// Nothing blurs or fades at the edges of scroll views here, so there is nothing to hide.
    nonisolated func scrollEdgeEffectHidden(_ hidden: Bool = true, for edges: Edge.Set = .all) -> Self {
        _ = (hidden, edges)
        return self
    }
}

private struct ScrollBarFlashesKey: EnvironmentKey { static var defaultValue: Int { 0 } }

extension EnvironmentValues {
    var scrollBarFlashes: Int {
        get { self[ScrollBarFlashesKey.self] }
        set { self[ScrollBarFlashesKey.self] = newValue }
    }
}

struct _FlashingScrollBars<Content: View, Trigger: Equatable>: View {
    nonisolated(unsafe) let content: Content
    nonisolated(unsafe) let trigger: Trigger
    let flashesFirst: Bool
    @State private var count: Int

    nonisolated init(content: Content, trigger: Trigger, flashesFirst: Bool) {
        self.content = content
        self.trigger = trigger
        self.flashesFirst = flashesFirst
        _count = State(initialValue: 0)
    }

    var body: some View {
        content.transformEnvironment(\.scrollBarFlashes) { $0 += count }
            .onAppear { if flashesFirst { count += 1 } }
            .onChange(of: trigger) { count += 1 }
    }
}

// MARK: - Input

public struct ScrollInputBehavior: Equatable, Sendable {
    private let name: String
    public static let automatic = ScrollInputBehavior(name: "automatic")
    public static let enabled = ScrollInputBehavior(name: "enabled")
    public static let disabled = ScrollInputBehavior(name: "disabled")
}

/// Kinds of input that only a watch or a headset has.
public struct ScrollInputKind: Equatable, Sendable {
    private let name: String
    private var axes: Axis.Set = [.vertical, .horizontal]
    public static let handGestureShortcut = ScrollInputKind(name: "handGestureShortcut")
    public static let look = ScrollInputKind(name: "look")
    public static func look(axes: Axis.Set) -> ScrollInputKind { ScrollInputKind(name: "look", axes: axes) }
}

public struct ScrollGestureAxisLock: Hashable, Sendable {
    private let name: String
    public static let automatic = ScrollGestureAxisLock(name: "automatic")
    public static let directional = ScrollGestureAxisLock(name: "directional")
    public static let disabled = ScrollGestureAxisLock(name: "disabled")
}

public extension View {
    /// No host has these kinds of input, so there is nothing to turn on or off.
    nonisolated func scrollInputBehavior(_ behavior: ScrollInputBehavior, for input: ScrollInputKind) -> Self {
        _ = (behavior, input)
        return self
    }

    /// Whether a drag in a scroll view that scrolls both ways keeps to the direction it starts in. It doesn't unless
    /// `lock` is `.directional`, as on an iPhone. On Linux nothing locks.
    func scrollGestureAxisLock(_ lock: ScrollGestureAxisLock) -> some View {
        #if os(Windows) || os(Linux)
        if lock == .directional { _hasNoEffectYet() }
        #endif
        return environment(\.scrollGestureAxisLock, lock)
    }
}

private struct ScrollGestureAxisLockKey: EnvironmentKey { static var defaultValue: ScrollGestureAxisLock { .automatic } }

extension EnvironmentValues {
    var scrollGestureAxisLock: ScrollGestureAxisLock {
        get { self[ScrollGestureAxisLockKey.self] }
        set { self[ScrollGestureAxisLockKey.self] = newValue }
    }
}

// MARK: - Headers that stay

public struct PinnedScrollableViews: OptionSet, Sendable {
    public let rawValue: UInt32
    nonisolated public init(rawValue: UInt32) { self.rawValue = rawValue }
    nonisolated public static let sectionHeaders = PinnedScrollableViews(rawValue: 1 << 0)
    nonisolated public static let sectionFooters = PinnedScrollableViews(rawValue: 1 << 1)

    /// A host that doesn't move them lets them scroll with the rest.
    nonisolated func note() {
        #if os(Windows)
        if !isEmpty { _hasNoEffectYet("pinnedViews") }
        #endif
    }
}

public extension LazyVStack {
    nonisolated init(
        alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil, pinnedViews: PinnedScrollableViews,
        @ViewBuilder content: () -> Content
    ) {
        pinnedViews.note()
        self.init(alignment: alignment, spacing: spacing, content: content)
        self.pinnedViews = pinnedViews
    }
}

public extension LazyHStack {
    nonisolated init(
        alignment: VerticalAlignment = .center, spacing: CGFloat? = nil, pinnedViews: PinnedScrollableViews,
        @ViewBuilder content: () -> Content
    ) {
        pinnedViews.note()
        self.init(alignment: alignment, spacing: spacing, content: content)
        self.pinnedViews = pinnedViews
    }
}

public extension LazyVGrid {
    nonisolated init(
        columns: [GridItem], alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil,
        pinnedViews: PinnedScrollableViews, @ViewBuilder content: () -> Content
    ) {
        pinnedViews.note()
        self.init(columns: columns, alignment: alignment, spacing: spacing.map { Double($0) }, content: content)
        self.pinnedViews = pinnedViews
    }
}

public extension LazyHGrid {
    nonisolated init(
        rows: [GridItem], alignment: VerticalAlignment = .center, spacing: CGFloat? = nil,
        pinnedViews: PinnedScrollableViews, @ViewBuilder content: () -> Content
    ) {
        pinnedViews.note()
        self.init(rows: rows, alignment: alignment, spacing: spacing.map { Double($0) }, content: content)
        self.pinnedViews = pinnedViews
    }
}
