import Foundation

/// Retained imperative node representing one mounted `View` in the live reconciler graph.
@MainActor
public final class ViewNode {
    public let nodeID: UInt64
    public let identity: ViewIdentity
    public let viewTypeID: ObjectIdentifier

    weak var reconciler: Reconciler?
    weak var parent: ViewNode?

    /// Persistent `@State` backing storage keyed by property declaration slot.
    var stateBackings: [Int: AnyObject] = [:]
    /// The value a `.onGeometryChange` transform last produced, to report only changes.
    var lastGeometryValue: Any?
    /// The size the host last reported for a `.onGeometryChange` host.
    var laidOutSize: CGSize?
    var isGeometryReportScheduled = false
    /// Where this node's widget is in its window.
    var positionSource: PositionSource?
    /// Where the host last said that the widget is.
    var reportedOrigin: (handle: WidgetHandle, origin: CGPoint)?
    var scrollContainer: _ScrollContainer?
    /// What `.focused` does when the widget in it gets or loses the focus.
    var focusHandler: (@MainActor (Bool) -> Void)?
    /// For a button with a style of the app.
    var isPressed = false
    /// For a view with a gesture: the touches on it.
    var gestures: _GestureSession?

    /// Inherited environment at the time this node was last reconciled.
    var environment: EnvironmentValues = EnvironmentValues()

    /// Live native widget handle owned by this node (if this node renders a primitive/container widget).
    public internal(set) var widgetHandle: WidgetHandle?

    /// Last `WidgetDescriptor` sent to the backend (used for minimal diff patching).
    var lastDescriptor: WidgetDescriptor?

    /// Whether a `ForEach` directly in this node's container (a `List`, a `LazyVStack`) builds
    /// only the rows near the viewport.
    var laysOutRowsLazily = false
    /// For a stack or grid: which parts of the sections in it stay in view.
    var pinnedViews: PinnedScrollableViews = []
    var sectionGrid: SectionGrid?

    /// Last child widget handles attached to `widgetHandle`.
    var lastAttachedChildHandles: [WidgetHandle] = []
    /// A native stack around the widgets here, while there are several in a place for one.
    var stackHandle: WidgetHandle?
    var lastStackedHandles: [WidgetHandle] = []

    /// Child reconciler nodes (ordered).
    var children: [ViewNode] = []

    /// The children that are shown, if not all: a navigation stack keeps the pages under the top one.
    var presentedChildren: [ViewNode]?

    /// Removed children that are still shown, on their way out.
    var leaving: [LeavingView] = []
    /// What goes on of this node's widget coming in or leaving.
    var passage: Passage?
    /// For a view that came back while it was leaving: how far out it was.
    var returning: ReturningLook?
    /// For a view with a transition of the app's own.
    var transitionPhase: TransitionPhase?
    /// For a `TimelineView`.
    var timeline: _TimelineDates?
    /// Whether this widget's children were attached before.
    var hasShownChildren = false

    /// The views whose bodies this one looked into for their subviews. They are only here for their state.
    var seenThrough: [ViewIdentity: ViewNode] = [:]

    /// Keyed child lookup for O(1) structural / `ForEach` reconciliation.
    var childrenByIdentity: [ViewIdentity: ViewNode] = [:]

    /// For a `ForEach` that built only some rows: makes it build the one with this id at its next
    /// update, if there is one.
    var revealRow: ((AnyHashableSendable) -> Bool)?
    /// Of the `ForEach` of a short section that waits with one row: has it build the others.
    var revealAllRows: (() -> Void)?

    /// Stored closure to re-reconcile this node when its own `@State` or tracked `@Observable` changes.
    var reevaluateSelf: (@MainActor () -> Void)?

    /// Stored previous value for `.onChange(of:)` and `.onPreferenceChange(_:)` modifiers.
    var previousObservedValue: Any?
    /// Tells "no value yet" from an observed `nil`.
    var hasObservedValue = false

    /// Set for `.focusedValue`, which wants to know when the focus comes into it.
    var offersFocusedValue = false

    /// Upward preference values emitted by `.preference(key:value:)` on this node.
    var preferences: [ObjectIdentifier: Any] = [:]

    /// What `.transformPreference` on this node does to the values from inside it, by key.
    var preferenceChanges: [ObjectIdentifier: Any] = [:]

    /// Set by views that read the preferences of what is in them: called after something inside was
    /// updated on its own.
    var preferencesMayHaveChanged: (@MainActor () -> Void)?

    /// Tracks whether `.onAppear` has already fired for this node's lifetime.
    var hasAppeared: Bool = false

    /// Closure invoked when this node is unmounted (`.onDisappear`).
    var onDisappear: (@MainActor () -> Void)?

    /// Subscription teardown callbacks invoked on unmount (e.g., `ObservableObjectPublisher`).
    var cleanupActions: [@MainActor () -> Void] = []

    /// Structured concurrency task managed by `.task` / `.task(id:)`, auto-cancelled on unmount.
    var activeTask: Task<Void, Never>?
    /// Waits for when a text that counts by itself changes.
    var clockTask: Task<Void, Never>?

    /// Last task identity value for `.task(id:)` restart detection (supports any `Equatable`).
    var lastTaskID: Any?
    var lastTaskIDEquals: ((Any) -> Bool)?

    /// What is being animated of this node's widget.
    var motion: WidgetMotion?
    /// A `DataMotion` for the `animatableData` of this node's view.
    var dataMotion: AnyObject?

    /// What this node's view was last evaluated with, an `_EvaluatedInputs`, if that can be left
    /// out while it stays the same.
    var evaluatedInputs: AnyObject?
    /// For a `GeometryReader`: its size, for what is in it.
    var containerSize: ContainerSize?

    /// Whether this node is currently marked dirty for the next flush.
    var isDirty: Bool = false
    /// The reconciler's count of evaluated views when this was last one of them.
    var lastEvaluation: UInt64 = 0
    /// The same count when this was last marked dirty.
    var dirtySince: UInt64 = 0

    init(
        nodeID: UInt64,
        identity: ViewIdentity,
        viewTypeID: ObjectIdentifier,
        reconciler: Reconciler
    ) {
        self.nodeID = nodeID
        self.identity = identity
        self.viewTypeID = viewTypeID
        self.reconciler = reconciler
    }

    /// For the state of an app that several windows share: updates those instead.
    var passesOnDirt: (@MainActor () -> Void)?

    func markDirty() {
        if let passesOnDirt { return passesOnDirt() }
        isDirty = true
        reconciler?.scheduleDirtyNode(self)
    }

    /// Collects the immediate native `WidgetHandle`s rendered by this node or its transparent descendants
    /// (e.g., composite user `View`s, `TupleView`, `Group`, `ForEach`, `ConditionalView`).
    func collectWidgetHandles() -> [WidgetHandle] {
        collectWidgetNodes().compactMap(\.widgetHandle)
    }

    /// Whether this widget is a presentation or menu attached to a view: its first child is that
    /// view, and the rest is what it presents.
    var isAttachedPresentation: Bool {
        guard widgetHandle != nil, let kind = lastDescriptor?.kind else { return false }
        switch kind {
        case .sheet, .popover, .alert, .confirmationDialog, .contextMenu, .swipeActions: return true
        default: return false
        }
    }

    /// `Group { A; B; C }.alert(…)`: the alert's widget holds A, and B and C stay beside it as
    /// ordinary views of whatever contains the group (a form's sections, a stack's rows).
    private var viewsBesideAttached: [ViewNode] {
        guard isAttachedPresentation, let attached = children.first else { return [] }
        return Array(attached.collectWidgetNodes().dropFirst())
    }

    /// The outermost nodes here that have a widget.
    /// All in it that have a widget, however deep.
    var allWidgets: [ViewNode] { (widgetHandle == nil ? [] : [self]) + children.flatMap(\.allWidgets) }

    func collectWidgetNodes() -> [ViewNode] {
        if widgetHandle != nil { return [self] + viewsBesideAttached }
        return shownChildren.flatMap { $0.collectWidgetNodes() }
    }
}
