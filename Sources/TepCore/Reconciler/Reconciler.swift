import Foundation

/// Declarative-to-imperative reconciler driving any `DesktopBackend` (WinUI 3, GTK4+libadwaita,
/// or `MockBackend`) from standard SwiftUI `View` hierarchies.
@MainActor
public final class Reconciler {
    public let backend: any DesktopBackend

    public private(set) var rootNode: ViewNode?
    public private(set) var renderPassCount: Int = 0 {
        didSet { sectionRowsBuilt = 0 }
    }
    /// How many rows of sections this update has built, for `_LazyRows`.
    var sectionRowsBuilt = 0
    /// When `true`, lifecycle side effects (`.onAppear`, `.onDisappear`, `.onChange`, `.task`)
    /// are suppressed because the reconciler is only probing candidate layout metrics.
    var isMeasurementProbe: Bool = false

    private var nextNodeID: UInt64 = 1
    private var nodesByID: [UInt64: ViewNode] = [:]
    private var dirtyNodes: [UInt64: ViewNode] = [:]
    /// The transactions of the changes that made nodes dirty.
    private var dirtyTransactions: [UInt64: Transaction] = [:]
    /// The one of what is being updated now.
    private(set) var transaction = Transaction()
    private(set) lazy var animator = Animator(reconciler: self)
    private var runs = _UpdateRuns()
    /// What this update makes an app do, until its views are up to date.
    private var lifecycleActions = _LifecycleActions()
    private var keepsLifecycleActions = false
    private var flushScheduled: Bool = false
    private var batchDepth = 0
    private var scrollRequests: [ScrollRequest] = []
    /// The states of rows that are too far away to be built.
    private var waitingStates: [ViewIdentity: (viewTypeID: ObjectIdentifier, states: [Int: AnyObject])] = [:]
    /// While such rows are unmounted: the views whose state was kept.
    private(set) var keptIdentities: [ViewIdentity]?
    private var flushAfterTurn = false
    private var flushAfterBatch = false
    private var isFlushing: Bool = false
    private var lastRootHandle: WidgetHandle?
    private let observationQueue = ObservationDirtyQueue()
    private let windowSize: WindowSize
    let windowActivity: _WindowActivity
    /// The views that read the window's size when they were last evaluated, or before that.
    private var windowSizeReaders: Set<UInt64> = []
    private(set) var evaluationCount: UInt64 = 0
    /// While a host asks for everything to be evaluated.
    private var evaluatesAll = false

    /// Root environment values inherited by the entire view tree.
    public var rootEnvironment: EnvironmentValues
    var accessibility: AccessibilitySettings = []

    public init(backend: any DesktopBackend, environment: EnvironmentValues = EnvironmentValues()) {
        self.backend = backend
        var env = environment
        if !env.hasCustomSceneStorageStore {
            env.sceneStorageStore = InMemoryPreferencesStore()
        }
        windowSize = WindowSize(env.viewportSize)
        env.follow(windowSize)
        windowActivity = env.windowActivity ?? _WindowActivity()
        env.windowActivity = windowActivity
        env.defaultEditModeStorage = _EditModeStorage()
        self.rootEnvironment = env
    }

    /// Where a widget can have a color that is another one with another tint or theme.
    private static let colorProperties: [WritableKeyPath<WidgetProperties, ColorValue?>] = [
        \.color, \.strokeColor, \.foregroundColor, \.backgroundColor, \.borderColor, \.tintColor, \.shadowColor,
        \.barBackground, \.sheetBackground, \.listRowBackground, \.separatorTintAbove, \.separatorTintBelow,
    ]

    /// Dynamically updates the active OS `ColorScheme` (light/dark) and re-reconciles the live tree
    /// in place without destroying `@State` or recreating unchanged native widgets.
    public func setColorScheme(_ scheme: ColorScheme) {
        guard rootEnvironment.colorScheme != scheme else { return }
        rootEnvironment.colorScheme = scheme
        if let rootNode {
            rootNode.environment = rootEnvironment
            rootNode.markDirty()
            flushIfNeeded()
        }
    }

    /// Changes what all views get.
    func changeEnvironment(_ change: (inout EnvironmentValues) -> Void) {
        change(&rootEnvironment)
        guard let rootNode else { return }
        rootNode.environment = rootEnvironment
        rootNode.markDirty()
        flushIfNeeded()
    }

    /// Tells the views whether their window is in front, for `@Environment(\.scenePhase)`, and
    /// ``TepAppLifecycle`` along with it.
    public func setScenePhase(_ phase: ScenePhase) {
        TepAppLifecycle.shared.windowChanged(ObjectIdentifier(self), to: phase)
        // With what the views do about it.
        defer { if phase != .active { TepDefaultsPersistence.saveAll() } }
        guard rootEnvironment.scenePhase != phase else { return }
        rootEnvironment.scenePhase = phase
        animator.isPaused = phase == .background
        if let rootNode {
            rootNode.environment = rootEnvironment
            rootNode.markDirty()
            flushIfNeeded()
        }
    }

    /// Whether this is the app's window that was in front last.
    public var isWindowInFront: Bool { _WindowActivity.front === windowActivity }

    /// Tells whether the window is the one that people work in, for `appearsActive`, and for what goes to one
    /// window of several: links, and what the menus act on.
    public func setWindowActive(_ isActive: Bool) {
        windowActivity.set(isActive)
        flushIfNeeded()
    }

    /// Dynamically updates `@Environment(\.dynamicTypeSize)` when the host adjusts text zoom,
    /// re-reconciling the live tree in place without losing `@State`.
    public func setDynamicTypeSize(_ size: DynamicTypeSize) {
        guard rootEnvironment.dynamicTypeSize != size else { return }
        rootEnvironment.dynamicTypeSize = size
        if let rootNode {
            rootNode.environment = rootEnvironment
            rootNode.markDirty()
            flushIfNeeded()
        }
    }

    /// Dynamically updates `@Environment(\.horizontalSizeClass)` and
    /// `@Environment(\.verticalSizeClass)` when the host window resizes or rotates,
    /// re-reconciling the live tree in place without losing `@State`.
    public func setSizeClasses(
        horizontal: UserInterfaceSizeClass,
        vertical: UserInterfaceSizeClass
    ) {
        guard rootEnvironment.horizontalSizeClass != horizontal
                || rootEnvironment.verticalSizeClass != vertical else {
            return
        }
        rootEnvironment.horizontalSizeClass = horizontal
        rootEnvironment.verticalSizeClass = vertical
        if let rootNode {
            rootNode.environment = rootEnvironment
            rootNode.markDirty()
            flushIfNeeded()
        }
    }

    /// Dynamically updates `@Environment(\.viewportSize)` along with adaptive horizontal/vertical
    /// size classes and `TepPlatformWindowBridge.shared.frame` whenever the host window resizes,
    /// keeping `GeometryReader`, `.containerRelativeFrame`, and `AdaptiveShell` in sync without
    /// losing `@State`.
    public func setViewportSize(_ size: CGSize) {
        guard size.width > 0, size.height > 0 else { return }
        let horizontal: UserInterfaceSizeClass = size.width < 600 ? .compact : .regular
        let vertical: UserInterfaceSizeClass = size.height < 500 ? .compact : .regular
        let sizeChanged = abs(rootEnvironment.viewportSize.width - size.width) > 0.5
            || abs(rootEnvironment.viewportSize.height - size.height) > 0.5
        let classChanged = rootEnvironment.horizontalSizeClass != horizontal
            || rootEnvironment.verticalSizeClass != vertical
        guard sizeChanged || classChanged else { return }

        // A host or an app can have given the root a size of its own.
        let followsWindow = rootEnvironment.follows(windowSize)
        windowSize.size = size
        rootEnvironment.follow(windowSize)
        rootEnvironment.horizontalSizeClass = horizontal
        rootEnvironment.verticalSizeClass = vertical
        var frame = TepPlatformWindowBridge.shared.frame
        frame.size = size
        TepPlatformWindowBridge.shared.frame = frame

        guard let rootNode else { return }
        rootNode.environment = rootEnvironment
        if classChanged || !followsWindow {
            rootNode.markDirty()
        } else {
            // A window sends a size for every step of a drag: evaluate only what reads it.
            for id in windowSizeReaders {
                guard let node = nodesByID[id], dirtyNodes[id] == nil, node.environment.hasWindowSize else { continue }
                // Not markDirty(), which can update each one at once.
                node.isDirty = true
                addDirty(node)
            }
        }
        flushIfNeeded()
    }

    /// Dynamically updates `@Environment(\.foldingFeature)` when a foldable host transitions
    /// between flat, book, and tabletop postures without losing `@State`.
    public func setFoldingFeature(_ feature: TepFoldingFeature) {
        guard rootEnvironment.foldingFeature != feature else { return }
        rootEnvironment.foldingFeature = feature
        if let rootNode {
            rootNode.environment = rootEnvironment
            rootNode.markDirty()
            flushIfNeeded()
        }
    }

    /// Mounts a root SwiftUI view onto the backend, creating its live native widget tree.
    public func mount<V: View>(_ rootView: V) {
        if let existing = rootNode {
            unmountNode(existing)
            rootNode = nil
        }
        renderPassCount += 1
        let prevFlushing = isFlushing
        isFlushing = true
        animator.beginUpdate()
        keepingLifecycleActions {
            rootNode = reconcile(
                view: rootView,
                existing: nil,
                identity: .root,
                environment: rootEnvironment,
                modifiers: ModifierContext(),
                parent: nil
            )
        }
        syncRootWidget()
        isFlushing = prevFlushing
        if !isFlushing {
            flushIfNeeded()
        }
    }

    /// Updates the mounted root view with a new view value, preserving state and live widgets
    /// wherever structural identity matches.
    public func update<V: View>(_ rootView: V) {
        renderPassCount += 1
        let prevFlushing = isFlushing
        isFlushing = true
        evaluatesAll = true
        defer { evaluatesAll = false }
        animator.beginUpdate()
        keepingLifecycleActions {
            rootNode = reconcile(
                view: rootView,
                existing: rootNode,
                identity: .root,
                environment: rootEnvironment,
                modifiers: ModifierContext(),
                parent: nil
            )
        }
        syncRootWidget()
        isFlushing = prevFlushing
        if !isFlushing {
            flushIfNeeded()
        }
    }

    /// Tears down the entire live tree and destroys all native widgets.
    public func unmount() {
        if let existing = rootNode {
            // What views do as they go away changes state, which must not draw the ones that are left again.
            let wasFlushing = isFlushing
            isFlushing = true
            unmountNode(existing)
            isFlushing = wasFlushing
            rootNode = nil
        }
        if lastRootHandle != nil {
            lastRootHandle = nil
            backend.setRoot(nil)
        }
        dirtyNodes.removeAll()
        _ = runs.take()
        nodesByID.removeAll()
        animator.leaveDisplay()
        TepAppLifecycle.shared.windowClosed(ObjectIdentifier(self))
    }

    /// Flushes any dirty nodes invalidated by `@State` mutations or `@Observable` property changes.
    public func flushIfNeeded() {
        guard !isFlushing else { return }
        isFlushing = true
        PreferencesChangeHub.shared.noticeDirectWrites()
        TepDefaultsPersistence.saveSoon()
        isFlushing = false
        TepAnimationContext.shared.outsideTransaction {
            let runs = runs.take()
            if runs.count > 1 { update(in: runs) } else { updateDirtyNodes() }
            performScrollRequests()
        }
    }

    /// Changes with different animations get an update each.
    private func update(in runs: [_UpdateRun]) {
        drainObservationQueue()
        for run in runs {
            for node in run.nodes.values {
                node.isDirty = false
                dirtyNodes[node.nodeID] = nil
                dirtyTransactions[node.nodeID] = nil
            }
        }
        for run in runs.dropFirst().reversed() {
            for write in run.writes.values { write.undo() }
        }
        for (index, run) in runs.enumerated() {
            if index > 0 { for write in run.writes.values { write.redo() } }
            for node in run.nodes.values where isMounted(node) {
                node.isDirty = true
                addDirty(node)
                dirtyTransactions[node.nodeID] = run.transaction
            }
            // Measured on macOS: actions come after the updates of all changes that were made together, and so see the last values.
            updateDirtyNodes(performingActions: index == runs.count - 1)
        }
    }

    /// Runs what an app does about a change, or about a view that comes or goes: after the update, if one is going on.
    func perform(_ occasion: _LifecycleActions.Occasion, _ action: @escaping @MainActor () -> Void) {
        if keepsLifecycleActions { lifecycleActions.add(action, for: occasion) } else { action() }
    }

    private func keepingLifecycleActions(_ update: () -> Void) {
        let outer = keepsLifecycleActions
        keepsLifecycleActions = true
        update()
        keepsLifecycleActions = outer
    }

    func note(_ write: any _StateWrite, of state: AnyObject) {
        if !isFlushing { runs.note(write, of: state) }
    }

    func isMounted(_ node: ViewNode) -> Bool { nodesByID[node.nodeID] === node }

    /// Updates these at once, for the next frame of what they animate.
    func update(_ nodes: [ViewNode]) {
        for node in nodes where nodesByID[node.nodeID] != nil { addDirty(node) }
        flushIfNeeded()
    }

    /// Shows an app's own transition in another phase, still in this update if one is going on.
    func change(_ node: ViewNode, to phase: TransitionPhase, with animation: Animation) {
        node.transitionPhase = phase
        addDirty(node)
        dirtyTransactions[node.nodeID] = Transaction(animation: animation)
        if !isFlushing { scheduleFlushIfNeeded() }
    }

    func updating(with transaction: Transaction, _ body: () -> Void) {
        let outer = self.transaction
        self.transaction = transaction
        defer { self.transaction = outer }
        body()
    }

    private func updateDirtyNodes(performingActions: Bool = true) {
        drainObservationQueue()
        guard !dirtyNodes.isEmpty || (performingActions && !lifecycleActions.isEmpty) else { return }

        isFlushing = true
        defer { isFlushing = false }

        renderPassCount += 1
        animator.beginUpdate()
        // Drain in creation/top-down order so parent updates run before child updates.
        keepingLifecycleActions {
            repeat {
                if !dirtyNodes.isEmpty {
                    evaluateDirtyNodes()
                } else if performingActions {
                    // What they change is part of this update.
                    for action in lifecycleActions.next() { action() }
                }
                drainObservationQueue()
            } while !dirtyNodes.isEmpty || (performingActions && !lifecycleActions.isEmpty)
        }
        syncRootWidget()
    }

    private func evaluateDirtyNodes() {
        let sortedIDs = dirtyNodes.keys.sorted()
        var readers: [UInt64: ViewNode] = [:]
        for id in sortedIDs {
            let transaction = dirtyTransactions.removeValue(forKey: id) ?? Transaction()
            guard let node = dirtyNodes.removeValue(forKey: id) else { continue }
            guard nodesByID[id] != nil else { continue } // Already unmounted
            node.isDirty = false
            // A dirty one around it has just evaluated it.
            if node.lastEvaluation > node.dirtySince { continue }
            let outerWasRead = beginReadingWindowSize()
            updating(with: transaction) { node.reevaluateSelf?() }
            endReadingWindowSize(node, outerWasRead)
            var ancestor = node.parent
            while let current = ancestor {
                if current.preferencesMayHaveChanged != nil { readers[current.nodeID] = current }
                ancestor = current.parent
            }
        }
        // Innermost first: a reader may set a preference that one around it reads.
        for (id, reader) in readers.sorted(by: { $0.key > $1.key }) where nodesByID[id] != nil {
            reader.preferencesMayHaveChanged?()
        }
    }

    // MARK: - Scrolling

    private struct ScrollRequest {
        weak var node: ViewNode?
        let target: _ScrollDestination
        let anchor: UnitPoint?
    }

    /// Scrolls to something inside `node` after the next update, so a handler can add a row and
    /// scroll to it. Does nothing if the target is not there then.
    func scroll(to target: _ScrollDestination, anchor: UnitPoint?, in node: ViewNode) {
        scrollRequests.append(ScrollRequest(node: node, target: target, anchor: anchor))
        scheduleFlushIfNeeded()
    }

    private func performScrollRequests() {
        let requests = scrollRequests
        scrollRequests = []
        for request in requests {
            guard let node = request.node, nodesByID[node.nodeID] != nil else { continue }
            switch request.target {
            case .id(let id):
                var target = node.descendant(withID: id)
                if target == nil, let rows = node.revealRow(withID: id) {
                    addDirty(rows)
                    updateDirtyNodes()
                    target = node.descendant(withID: id)
                }
                if target == nil {
                    // A row can have an `.id` of its own, which isn't known before it is built.
                    let sections = node.revealShortSections()
                    sections.forEach { addDirty($0) }
                    if !sections.isEmpty { updateDirtyNodes() }
                    target = node.descendant(withID: id)
                }
                guard let handle = target?.collectWidgetHandles().first else { continue }
                backend.scrollIntoView(handle, anchor: request.anchor)
            case .edge(let edge):
                guard let content = node.scrollContentHandle(atEnd: edge == .bottom || edge == .trailing) else { continue }
                let anchor: UnitPoint = switch edge {
                case .top: .top
                case .bottom: .bottom
                case .leading: .leading
                case .trailing: .trailing
                }
                backend.scrollIntoView(content, anchor: anchor)
            case .point:
                guard let content = node.scrollContentHandle(atEnd: false) else { continue }
                backend.scrollIntoView(content, anchor: request.anchor)
            }
        }
    }

    // MARK: - Internal Scheduling

    /// Every way for a node to become dirty ends here.
    private func addDirty(_ node: ViewNode) {
        node.dirtySince = evaluationCount
        dirtyNodes[node.nodeID] = node
    }

    func scheduleDirtyNode(_ node: ViewNode) {
        addDirty(node)
        if let transaction = TepAnimationContext.shared.currentTransaction { dirtyTransactions[node.nodeID] = transaction }
        if !isFlushing {
            runs.note(node)
            scheduleFlushIfNeeded()
        }
    }

    /// Thread-safe invalidation entry point used by `@Observable` and `ObservableObjectPublisher`.
    /// Enqueues `nodeID` synchronously so both immediate `flushIfNeeded()` calls and async runloops
    /// observe the dirty node reliably on macOS, Linux, Windows, and Android.
    nonisolated func enqueueDirtyNodeFromAnyThread(_ nodeID: UInt64) {
        observationQueue.markDirty(nodeID, transaction: TepAnimationContext.transactionHere)
        if TepUIThread.isMainActorContext {
            MainActor.assumeIsolated {
                if !isFlushing, let node = nodesByID[nodeID] { runs.note(node) }
            }
        }
        Task { @MainActor [weak self] in
            self?.scheduleFlushIfNeeded()
        }
    }

    /// Runs an event handler and renders once after it, so no view is evaluated while the handler
    /// has written only some of the state it changes.
    func batched<T>(_ handler: @MainActor () -> T) -> T {
        batchDepth += 1
        defer {
            if batchDepth == 1 { PreferencesChangeHub.shared.noticeDirectWrites() }
            batchDepth -= 1
            if batchDepth == 0, flushAfterBatch {
                flushAfterBatch = false
                // Not after the tasks that are running: a dialog can wait for this event in one of them.
                scheduleFlushIfNeeded(isAfterTasks: true)
            }
        }
        return handler()
    }

    private func batching<Input, Output>(
        _ handler: (@MainActor (Input) -> Output)?
    ) -> (@MainActor (Input) -> Output)? {
        guard let handler else { return nil }
        return { [weak self] (input: Input) -> Output in
            guard let self else { return handler(input) }
            return self.batched { handler(input) }
        }
    }

    private func batching(_ handler: (@MainActor () -> Void)?) -> (@MainActor () -> Void)? {
        guard let handler else { return nil }
        return { [weak self] () -> Void in
            guard let self else { return handler() }
            self.batched { handler() }
        }
    }

    private func scheduleFlushIfNeeded(isAfterTasks: Bool = false) {
        guard batchDepth == 0 else {
            flushAfterBatch = true
            return
        }
        if TepUIThread.isInTurn, !isAfterTasks {
            guard !flushAfterTurn else { return }
            flushAfterTurn = true
            return TepUIThread.afterTurn { [weak self] in
                self?.flushAfterTurn = false
                self?.scheduleFlushIfNeeded(isAfterTasks: true)
            }
        }
        guard !flushScheduled else { return }
        flushScheduled = true
        backend.scheduleFlush { [weak self] in
            guard let self else { return }
            self.flushScheduled = false
            self.flushIfNeeded()
        }
    }

    private func drainObservationQueue() {
        for (id, transaction) in observationQueue.drain() {
            if let node = nodesByID[id] {
                node.isDirty = true
                addDirty(node)
                if let transaction { dirtyTransactions[id] = transaction }
            }
        }
    }

    private func syncRootWidget() {
        let nextRoot = rootNode.flatMap { handlesAsOne(of: $0).first }
        if nextRoot != lastRootHandle {
            lastRootHandle = nextRoot
            backend.setRoot(nextRoot)
        }
    }

    // MARK: - Observation outside `body`

    /// The builtin view node being reconciled, which `Binding` reads are tracked for.
    static weak var bindingReader: ViewNode?

    /// The view that is evaluated now, which has to know when what it reads changes. What a probe reads
    /// decides about the view that is measuring.
    static weak var reader: ViewNode?

    /// Runs `read` (a row builder, a sheet's content, a binding's getter) so that a change to any
    /// `@Observable` property it reads updates `node`. Such closures run after the `body` that
    /// made them, so tracking `body` alone misses their reads.
    func tracked<T>(_ node: ViewNode, _ read: @MainActor () -> T) -> T {
        let outer = Self.bindingReader, outerReader = Self.reader
        Self.bindingReader = nil
        if !isMeasurementProbe { Self.reader = node }
        let outerWasRead = beginReadingWindowSize()
        defer {
            Self.bindingReader = outer
            Self.reader = outerReader
            endReadingWindowSize(node, outerWasRead)
        }
        let nodeID = node.nodeID
        let queue = observationQueue
        let locale = node.environment.locale == Localization.locale ? nil : node.environment.locale
        let localized = { @MainActor in
            locale == Localization.viewLocale ? read() : Localization.$viewLocale.withValue(locale) { read() }
        }
        return ObservationBridge.track(localized, onChange: { [weak self] in
            queue.markDirty(nodeID, transaction: TepAnimationContext.transactionHere)
            Task { @MainActor [weak self] in
                self?.scheduleFlushIfNeeded()
            }
        })
    }

    private func reconcileBuiltin(
        _ view: any _BuiltinView, into node: ViewNode, environment: EnvironmentValues, modifiers: ModifierContext
    ) {
        let outer = Self.bindingReader, outerReader = Self.reader
        Self.bindingReader = node
        if !isMeasurementProbe { Self.reader = node }
        defer { (Self.bindingReader, Self.reader) = (outer, outerReader) }
        if environment.isFormRow, let row = view as? any (_FormRow & View) {
            row.formRow(modifiers)._reconcile(into: node, reconciler: self, environment: environment, modifiers: modifiers)
            return
        }
        view._reconcile(into: node, reconciler: self, environment: environment, modifiers: modifiers)
    }

    /// Removes a transparent node's own widget (its children are adopted by the parent's).
    func releaseWidget(of node: ViewNode) {
        guard let handle = node.widgetHandle else { return }
        backend.setChildren([], of: handle)
        backend.destroyWidget(handle)
        node.widgetHandle = nil
        node.lastDescriptor = nil
        node.lastAttachedChildHandles.removeAll()
    }

    // MARK: - Core Reconciliation

    func reconcile<V: View>(
        view: V,
        existing: ViewNode?,
        identity: ViewIdentity,
        environment: EnvironmentValues,
        modifiers: ModifierContext,
        parent: ViewNode?
    ) -> ViewNode {
        let typeID = ObjectIdentifier(V.self)
        let node: ViewNode

        if let existing, existing.identity == identity, existing.viewTypeID == typeID {
            node = existing
        } else {
            if let existing {
                unmountNode(existing)
            }
            node = allocateNode(identity: identity, viewTypeID: typeID, parent: parent)
        }

        node.parent = parent
        if node.evaluatedInputs != nil, let last = unchangedInputs(of: node, view: view) {
            switch reuse(last, of: node, environment: environment, modifiers: modifiers) {
            case .all: return node
            case .body:
                showBody(last, of: node, environment: environment, modifiers: modifiers)
                return node
            case .nothing: break
            }
        }
        node.environment = environment
        // A view that changed by itself keeps its own animation when one around it evaluates it.
        // (No closure here either: see `beginReadingWindowSize`.)
        let outerTransaction = transaction
        if let own = dirtyTransactions.removeValue(forKey: node.nodeID) { transaction = own }
        defer { transaction = outerTransaction }
        render(view, on: node, environment: environment, modifiers: modifiers)
        return node
    }

    /// What this view was last evaluated with, if it is the same view still. What it read that can change by
    /// itself (its state, observable objects, the size of the window) marks its node as dirty.
    private func unchangedInputs<V: View>(of node: ViewNode, view: V) -> _EvaluatedInputs<V>? {
        guard !evaluatesAll, !isMeasurementProbe, !node.isDirty,
              let last = node.evaluatedInputs as? _EvaluatedInputs<V>, SameInputs.areSame(view, last.view) else { return nil }
        return last
    }

    private enum Reuse { case all, body, nothing }

    /// How much of what a view showed it shows again in this environment and with these modifiers.
    @inline(never)
    private func reuse<V: View>(
        _ last: _EvaluatedInputs<V>, of node: ViewNode, environment: EnvironmentValues, modifiers: ModifierContext
    ) -> Reuse {
        // From what is quick to what is not.
        if modifiers.isSame(as: last.modifiers),
           environment.isUnchanged(from: node.environment) || SameInputs.areSame(environment, node.environment) { return .all }
        guard showsSameBody(node, in: environment), last.follow(environment) else { return .nothing }
        // The body goes on in the other environment, for the views in it that read what has changed.
        node.environment = environment
        last.modifiers = modifiers
        keepReevaluating(last.view, on: node, modifiers: modifiers)
        return .body
    }

    /// Whether nothing but what a view reads itself can make its body another one in this environment.
    private func showsSameBody(_ node: ViewNode, in environment: EnvironmentValues) -> Bool {
        // The text that a body makes is in its language, and views that it looks through read what they want.
        environment.rowBackground == nil && node.environment.rowBackground == nil && node.seenThrough.isEmpty
            && environment.locale == node.environment.locale
    }

    /// Evaluates what is in `container` and read its size, after that has changed.
    func containerSizeChanged(in container: ViewNode, since evaluation: UInt64) {
        for id in windowSizeReaders {
            guard let node = nodesByID[id], node !== container, node.lastEvaluation <= evaluation, dirtyNodes[id] == nil else { continue }
            var ancestor = node.parent
            while let current = ancestor, current !== container { ancestor = current.parent }
            guard ancestor != nil else { continue }
            node.isDirty = true
            addDirty(node)
        }
        if !isFlushing { scheduleFlushIfNeeded() }
    }

    /// These two go around whatever evaluates `node`. (Not a function taking a closure: that
    /// would add to the stack for every level of the tree.)
    private func beginReadingWindowSize() -> Bool {
        let outer = WindowSize.wasRead
        WindowSize.wasRead = false
        return outer
    }

    private func endReadingWindowSize(_ node: ViewNode, _ outer: Bool) {
        let wasRead = WindowSize.wasRead
        if wasRead { windowSizeReaders.insert(node.nodeID) }
        // What a probe measures decides about the view that is measuring.
        WindowSize.wasRead = outer || (wasRead && isMeasurementProbe)
    }

    private func render<V: View>(_ target: V, on node: ViewNode, environment: EnvironmentValues, modifiers: ModifierContext) {
        evaluationCount += 1
        node.lastEvaluation = evaluationCount
        node.evaluatedInputs = nil
        let outerWasRead = beginReadingWindowSize()
        defer { endReadingWindowSize(node, outerWasRead) }
        if let background = environment.rowBackground, (target as? any _RowsWrapper)?._holdsRows != true {
            let row = _RowWithBackground(
                content: AnyView(target), background: background,
                ownModifiers: (target as? any _RowsWrapper)?._rowModifiers() ?? ModifierContext())
            reconcileBuiltin(row, into: node, environment: environment, modifiers: modifiers)
            node.reevaluateSelf = { [weak self, weak node] in
                guard let self, let node else { return }
                self.render(target, on: node, environment: node.environment, modifiers: modifiers)
                self.propagateChildAttachmentUpward(from: node)
            }
            return
        }
        let view = animator.shown(target, on: node)
        if let builtin = view as? any _BuiltinView {
            reconcileBuiltin(builtin, into: node, environment: environment, modifiers: modifiers)
            // Keep reevaluation closure up to date in case a modifier/parent triggers refresh.
            node.reevaluateSelf = { [weak self, weak node] in
                guard let self, let node else { return }
                self.reconcileBuiltin(builtin, into: node, environment: node.environment, modifiers: modifiers)
                self.propagateChildAttachmentUpward(from: node)
            }
        } else if reconcilePlatformRepresentableIfApplicable(
            view: view,
            into: node,
            environment: environment,
            modifiers: modifiers
        ) {
            node.reevaluateSelf = { [weak self, weak node] in
                guard let self, let node else { return }
                _ = self.reconcilePlatformRepresentableIfApplicable(
                    view: view,
                    into: node,
                    environment: node.environment,
                    modifiers: modifiers
                )
                self.propagateChildAttachmentUpward(from: node)
            }
        } else {
            reconcileComposite(
                view: view,
                node: node,
                environment: environment,
                modifiers: modifiers
            )
        }
        if node.dataMotion != nil {
            // From what it should be, not from what is shown of it now.
            node.reevaluateSelf = { [weak self, weak node] in
                guard let self, let node else { return }
                self.render(target, on: node, environment: node.environment, modifiers: modifiers)
                self.propagateChildAttachmentUpward(from: node)
            }
        }
    }

    private func reconcileComposite<V: View>(
        view: V,
        node: ViewNode,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        let inputs = evaluate(view, on: node, environment: environment, modifiers: modifiers)
        showBody(inputs, of: node, environment: environment, modifiers: modifiers)
        // One that is animated isn't shown as it was made.
        node.evaluatedInputs = view is any Animatable ? nil : inputs
    }

    /// On its own, as what this has on the stack is gone again before the views in the body come.
    @inline(never)
    private func evaluate<V: View>(
        _ view: V, on node: ViewNode, environment: EnvironmentValues, modifiers: ModifierContext
    ) -> _EvaluatedInputs<V> {
        // Install @State and @Environment properties before evaluating body.
        let properties = installDynamicProperties(of: view, into: node, environment: environment)

        // Evaluate `view.body` inside `Observation.withObservationTracking` so any
        // `@Observable` property read automatically invalidates only this node.
        let outerReads = EnvironmentLocation.reads
        EnvironmentLocation.reads = []
        let body: V.Body = _SubviewOwner.during(node) { tracked(node) { view.body } }
        let reads = EnvironmentLocation.reads ?? []
        EnvironmentLocation.reads = outerReads
        keepReevaluating(view, on: node, modifiers: modifiers)
        return _EvaluatedInputs(view: view, body: body, modifiers: modifiers, properties: properties, reads: reads)
    }

    private func keepReevaluating<V: View>(_ view: V, on node: ViewNode, modifiers: ModifierContext) {
        node.reevaluateSelf = { [weak self, weak node] in
            guard let self, let node else { return }
            self.reconcileComposite(
                view: view,
                node: node,
                environment: node.environment,
                modifiers: modifiers
            )
            self.propagateChildAttachmentUpward(from: node)
        }
    }

    private func showBody<V: View>(
        _ inputs: _EvaluatedInputs<V>, of node: ViewNode, environment: EnvironmentValues, modifiers: ModifierContext
    ) {
        let childIdentity = node.identity.appending(.slot(0))
        let childNode = reconcile(
            view: inputs.body,
            existing: node.childrenByIdentity[childIdentity],
            identity: childIdentity,
            environment: environment,
            modifiers: modifiers,
            parent: node
        )
        replaceChildren(of: node, with: [childNode])
    }

    /// The body of a view that `owner` looks through, to lay out what is in it one by one. The view has a node for
    /// its state, but nothing is shown there. When it changes, its owner is evaluated again.
    func bodySeenThrough<V: View>(_ view: V, at identity: ViewIdentity, by owner: ViewNode, _ environment: EnvironmentValues) -> V.Body {
        let node = nodeSeenThrough(ObjectIdentifier(V.self), at: identity, by: owner, environment)
        installDynamicProperties(of: view, into: node, environment: environment)
        return tracked(node) { view.body }
    }

    func bodySeenThrough<M: ViewModifier>(
        _ target: M, around content: some View, at identity: ViewIdentity, by owner: ViewNode, _ environment: EnvironmentValues
    ) -> M.Body {
        let node = nodeSeenThrough(ObjectIdentifier(M.self), at: identity, by: owner, environment)
        let modifier = animator.shown(target, on: node)
        installDynamicProperties(of: modifier, into: node, environment: environment)
        return tracked(node) { modifier.body(content: contentPlaceholder(for: content)) }
    }

    /// Something that shows nothing and belongs to a view which looks through others, such as their `task`.
    func keepAlongside(_ view: some View, at identity: ViewIdentity, of owner: ViewNode, _ environment: EnvironmentValues) {
        owner.seenThrough[identity] = reconcile(
            view: view, existing: owner.seenThrough[identity], identity: identity,
            environment: environment, modifiers: ModifierContext(), parent: owner
        )
    }

    private func nodeSeenThrough(_ typeID: ObjectIdentifier, at identity: ViewIdentity, by owner: ViewNode, _ environment: EnvironmentValues) -> ViewNode {
        let node: ViewNode
        if let existing = owner.seenThrough[identity], existing.viewTypeID == typeID {
            node = existing
        } else {
            if let other = owner.seenThrough[identity] { unmountNode(other) }
            node = allocateNode(identity: identity, viewTypeID: typeID, parent: owner)
            owner.seenThrough[identity] = node
            node.reevaluateSelf = { [weak owner] in owner?.reevaluateSelf?() }
        }
        evaluationCount += 1
        node.lastEvaluation = evaluationCount
        node.environment = environment
        return node
    }

    /// What a modifier gets as its content.
    private func contentPlaceholder<Content: View, Modifier: ViewModifier>(for content: Content) -> _ViewModifier_Content<Modifier> {
        _ViewModifier_Content<Modifier>(wrapped: content) { holderNode, rec, env, mods in
            let innerID = holderNode.identity.appending(.slot(0))
            return rec.reconcile(
                view: content,
                existing: holderNode.childrenByIdentity[innerID],
                identity: innerID,
                environment: env,
                modifiers: mods,
                parent: holderNode
            )
        }
    }

    func forgetSeenThrough(of owner: ViewNode, allBut used: Set<ViewIdentity>) {
        for (identity, node) in owner.seenThrough where !used.contains(identity) {
            owner.seenThrough[identity] = nil
            unmountNode(node)
        }
    }

    /// A `ViewModifier` is evaluated like a composite view: its `@State`, `@Environment` and
    /// other dynamic properties live on its node, and a change to them re-evaluates its body
    /// (and so the wrapped content) in place, as in SwiftUI.
    func reconcileModifier<Content: View, Modifier: ViewModifier>(
        content: Content,
        modifier target: Modifier,
        node: ViewNode,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        let modifier = animator.shown(target, on: node)
        installDynamicProperties(of: modifier, into: node, environment: environment)

        let placeholder: _ViewModifier_Content<Modifier> = contentPlaceholder(for: content)

        let bodyView = _SubviewOwner.during(node) { tracked(node) { modifier.body(content: placeholder) } }

        let bodyID = node.identity.appending(.slot(0))
        let childNode = reconcile(
            view: bodyView,
            existing: node.childrenByIdentity[bodyID],
            identity: bodyID,
            environment: environment,
            modifiers: modifiers,
            parent: node
        )
        replaceChildren(of: node, with: [childNode])

        node.reevaluateSelf = { [weak self, weak node] in
            guard let self, let node else { return }
            self.reconcileModifier(
                content: content,
                modifier: target,
                node: node,
                environment: node.environment,
                modifiers: modifiers
            )
            self.propagateChildAttachmentUpward(from: node)
        }
    }

    /// Returns the properties that get the environment.
    @discardableResult
    func installDynamicProperties<V>(of view: V, into node: ViewNode, environment: EnvironmentValues) -> [any EnvironmentPropertyInstallable] {
        var stateSlot = 0, properties: [any EnvironmentPropertyInstallable] = []
        installDynamicProperties(in: Mirror(reflecting: view), into: node, slot: &stateSlot, environment: environment, found: &properties)
        return properties
    }

    private func installDynamicProperties(
        in mirror: Mirror, into node: ViewNode, slot stateSlot: inout Int, environment: EnvironmentValues,
        found: inout [any EnvironmentPropertyInstallable]
    ) {
        for child in mirror.children {
            // Install environment first so wrappers like @EnvironmentObject and @AppStorage
            // can resolve their environment-injected dependencies before subscribing state.
            let environmentProperty = child.value as? any EnvironmentPropertyInstallable
            if let environmentProperty {
                environmentProperty.installEnvironment(environment)
                found.append(environmentProperty)
            }
            if let stateProp = child.value as? any StatePropertyInstallable {
                stateProp.installState(into: node, slot: stateSlot)
                stateSlot += 1
            } else if environmentProperty == nil, var property = child.value as? any DynamicProperty {
                // An app's own wrapper, made of the ones above. Their storage is shared by reference,
                // so updating this copy updates the view's.
                installDynamicProperties(in: Mirror(reflecting: property), into: node, slot: &stateSlot, environment: environment, found: &found)
                property.update()
            }
        }
    }

    // MARK: - Native Widget Diffing Helpers

    func upsertWidget(
        on node: ViewNode,
        descriptor: WidgetDescriptor,
        action: (@MainActor () -> Void)? = nil,
        boolChanged: (@MainActor (Bool) -> Void)? = nil,
        textChanged: (@MainActor (String) -> Void)? = nil,
        doubleChanged: (@MainActor (Double) -> Void)? = nil,
        focusChanged: (@MainActor (Bool) -> Void)? = nil,
        selectionChanged: (@MainActor (Int) -> Void)? = nil,
        hoverChanged: (@MainActor (Bool) -> Void)? = nil,
        longPress: (@MainActor () -> Void)? = nil,
        keyPress: (@MainActor (KeyPressEvent) -> KeyPressResult)? = nil,
        dropReceived: (@MainActor ([String]) -> Bool)? = nil,
        gestureEvent: (@MainActor (GestureEvent) -> Void)? = nil,
        geometryChanged: (@MainActor (CGSize) -> Void)? = nil,
        rowsNeeded: (@MainActor (Range<Int>) -> Void)? = nil
    ) -> WidgetHandle {
        var descriptor = descriptor
        node.environment.inheritedStyles.apply(to: &descriptor)
        if descriptor.properties.lineLimit == 0 { descriptor.properties.lineLimit = nil }
        if let direction = node.environment.ownLayoutDirection { descriptor.properties.layoutDirection = direction }
        if descriptor.kind == .shape {
            let own = descriptor.properties
            if own.color == nil, own.gradientStops == nil, own.strokeColor == nil {
                descriptor.properties.color = own.foregroundColor ?? .primary
            }
        }
        if descriptor.kind == .list || descriptor.kind == .form, let spacing = node.environment.listSectionSpacing {
            descriptor.properties.listSectionSpacing = spacing
        }
        if descriptor.kind == .list || descriptor.kind == .section, let spacing = node.environment.listRowSpacing {
            descriptor.properties.listRowSpacing = Double(max(0, spacing))
        }
        if descriptor.kind == .menu {
            // The plain style is only the label, as in SwiftUI.
            let visibility = node.environment.menuIndicatorVisibility
            if visibility == .hidden || (visibility == .automatic && descriptor.properties.buttonStyleName == "plain") { descriptor.properties.menuIndicatorHidden = true }
        }
        if [.list, .scrollView].contains(descriptor.kind), node.environment.scrollBarFlashes > 0 {
            descriptor.properties.scrollBarFlashes = node.environment.scrollBarFlashes
        }
        if descriptor.kind == .list {
            descriptor.properties.minListRowHeight = node.environment.minListRowHeight
            if node.environment.hidesSectionIndex { descriptor.properties.hidesSectionIndex = true }
        }
        if descriptor.kind == .list || descriptor.kind == .table {
            let style = node.environment.rowStyle
            if let alternates = style.alternates { descriptor.properties.alternatesRows = alternates }
            if descriptor.kind == .table, style.isBordered { descriptor.properties.isBordered = true }
        }
        if descriptor.properties.badgeText != nil { descriptor.properties.badgeProminence = node.environment.badgeProminence?.rawValue }
        if let style = node.environment.backgroundStyleColor {
            // `.background` as a style means the one that was set.
            func styled(_ color: ColorValue?) -> ColorValue? {
                guard let color, color.semantic == .background else { return color }
                var style = style
                style.opacity *= color.opacity
                return style
            }
            descriptor.properties.backgroundColor = styled(descriptor.properties.backgroundColor)
            if descriptor.kind == .shape { descriptor.properties.color = styled(descriptor.properties.color) }
        }
        let tint = node.environment.tintColor
        let scheme = node.environment.colorScheme
        let levels = node.environment.foregroundLevels
        for property in Self.colorProperties {
            if let color = descriptor.properties[keyPath: property], color.needsPlace {
                descriptor.properties[keyPath: property] = color.resolved(tint: tint, scheme, levels: levels)
            }
        }
        if let runs = descriptor.properties.textRuns, runs.contains(where: { $0.foregroundColor?.needsPlace == true || $0.backgroundColor?.needsPlace == true }) {
            descriptor.properties.textRuns = runs.map { run in
                var run = run
                run.foregroundColor = run.foregroundColor?.resolved(tint: tint, scheme, levels: levels)
                run.backgroundColor = run.backgroundColor?.resolved(tint: tint, scheme, levels: levels)
                return run
            }
        }
        if let shadow = descriptor.properties.foregroundShadow {
            descriptor.properties.foregroundShadow = nil
            if descriptor.properties.shadowRadius == nil, descriptor.kind == .text || (descriptor.kind == .image && descriptor.properties.systemImage != nil) {
                descriptor.properties.shadowColor = shadow.color.resolved(tint: tint, scheme, levels: levels)
                descriptor.properties.shadowRadius = shadow.radius
                descriptor.properties.shadowX = shadow.x
                descriptor.properties.shadowY = shadow.y
            }
        }
        if var painted = descriptor.properties.foregroundPaint {
            if descriptor.kind == .text || (descriptor.kind == .image && descriptor.properties.systemImage != nil) {
                for index in painted.paint.stops.indices { painted.paint.stops[index].color = painted.paint.stops[index].color.resolved(tint: tint, scheme, levels: levels) }
                descriptor.properties.foregroundPaint = painted
                // Hosts may cut the gradient out with the text.
                descriptor.properties.foregroundColor?.opacity = 1
            } else {
                descriptor.properties.foregroundPaint = nil
            }
        }
        if let commands = descriptor.properties.canvasCommands, commands.contains(where: \.needsPlace) {
            descriptor.properties.canvasCommands = commands.map { $0.resolved(tint: tint, scheme, levels: levels) }
        }
        let hadActions = node.lastDescriptor?.properties.accessibilityActions != nil
        let hadTextSelection = node.lastDescriptor?.properties.textSelection != nil
        let hadPosition = node.lastDescriptor?.properties.positionSources != nil
        // As when an `AnyLayout` turns a row into a column. The views inside stay.
        let changesKind = node.lastDescriptor.map { $0.kind != descriptor.kind } ?? false
        if changesKind { releaseWidget(of: node) }
        defer { if changesKind { propagateChildAttachmentUpward(from: node) } }
        let handle: WidgetHandle
        if let existingHandle = node.widgetHandle {
            handle = existingHandle
            if let last = node.lastDescriptor, last != descriptor {
                backend.updateWidget(handle, descriptor: animator.shown(on: node, from: last, to: descriptor))
                let isMoved = node.lastDescriptor?.properties.zIndex != descriptor.properties.zIndex
                node.lastDescriptor = descriptor
                if isMoved { propagateChildAttachmentUpward(from: node) }
            }
        } else {
            if backend.showsTransitionFrames {
                if let entrance = entrance(of: node, descriptor) { animator.start(entrance, of: node) }
            } else if descriptor.properties.transitionName != nil, descriptor.properties.animationName == nil,
                      !transaction.disablesAnimations {
                descriptor.properties.animationName = transaction.animation?.name
            }
            handle = backend.createWidget(animator.passing(node, descriptor))
            node.widgetHandle = handle
            node.lastDescriptor = descriptor
        }

        backend.setAction(batching(action), for: handle)
        backend.setBoolChanged(batching(boolChanged), for: handle)
        backend.setTextChanged(batching(textChanged), for: handle)
        backend.setDoubleChanged(batching(doubleChanged), for: handle)
        var focusChanged = focusChanged
        if focusChanged == nil, descriptor.properties.isFocused != nil {
            // Any view can be `.focused`, not only a text field.
            focusChanged = sequence(first: node, next: \.parent).lazy.compactMap(\.focusHandler).first
        }
        let isTextInput = [.textField, .secureField, .textEditor].contains(descriptor.kind)
        if isTextInput || focusChanged != nil, FocusedValuesStore.shared.hasOffers {
            let own = focusChanged
            focusChanged = { [weak node] isFocused in
                own?(isFocused)
                guard isFocused, let node else { return }
                let offering = sequence(first: node, next: \.parent).filter(\.offersFocusedValue)
                if !offering.isEmpty { FocusedValuesStore.shared.gainedFocus(in: offering) }
            }
        }
        backend.setFocusChanged(batching(focusChanged), for: handle)
        backend.setSelectionChanged(batching(selectionChanged), for: handle)
        backend.setHoverChanged(batching(hoverChanged), for: handle)
        backend.setLongPress(batching(longPress), for: handle)
        backend.setKeyPress(batching(keyPress), for: handle)
        var dropReceived = dropReceived, geometryChanged = geometryChanged
        if let row = descriptor.properties.movableRow {
            let own = dropReceived, ownGeometry = geometryChanged
            dropReceived = { [weak self] items in
                // First what the view itself takes: one item dropped on another to combine them.
                own?(items) ?? false || row.receive(items, at: self?.backend.eventLocation ?? .zero)
            }
            if node.environment.reorderContainer != nil {
                geometryChanged = {
                    row.size = $0
                    ownGeometry?($0)
                }
            }
        }
        if let row = descriptor.properties.rowDrop {
            let own = dropReceived, ownGeometry = geometryChanged
            dropReceived = { [weak self] items in
                own?(items) ?? false || row.receive(items, at: self?.backend.eventLocation ?? .zero)
            }
            geometryChanged = {
                row.size = $0
                ownGeometry?($0)
            }
        }
        backend.setDropReceived(batching(dropReceived), for: handle)
        backend.setGestureEvent(batching(gestureEvent), for: handle)
        backend.setGeometryChanged(geometryChanged, for: handle)
        if let actions = descriptor.properties.accessibilityActions {
            backend.setAccessibilityAction({ [weak self] index, increments in
                guard actions.indices.contains(index) else { return }
                self?.batched { actions[index].handler(increments) }
            }, for: handle)
        } else if hadActions {
            backend.setAccessibilityAction(nil, for: handle)
        }
        if let sources = descriptor.properties.positionSources {
            backend.setPositionChanged({ [weak node] origin in
                node?.reportedOrigin = (handle, origin)
                sources.forEach { $0.update(origin) }
            }, for: handle)
            // The host says where a widget is once, so who asks later hears it from here.
            if let known = node.reportedOrigin, known.handle == handle {
                for source in sources where source.origin == nil { source.update(known.origin) }
            }
        } else if hadPosition {
            node.reportedOrigin = nil
            backend.setPositionChanged(nil, for: handle)
        }
        if let selection = descriptor.properties.textSelection {
            backend.setTextSelectionChanged(batching(selection.changed), for: handle)
        } else if hadTextSelection {
            backend.setTextSelectionChanged(nil, for: handle)
        }
        backend.setRowsNeeded(rowsNeeded, for: handle)
        return handle
    }

    func attachChildren(_ childNodes: [ViewNode], to containerNode: ViewNode) {
        replaceChildren(of: containerNode, with: childNodes)
        syncNativeChildren(of: containerNode)
    }

    /// The widget of what goes in a place for one view, such as a window, a sheet or a column. As in
    /// SwiftUI, several views there are stacked.
    private func handlesAsOne(of node: ViewNode) -> [WidgetHandle] {
        let handles = node.collectWidgetHandles()
        guard handles.count > 1 else {
            if let stack = node.stackHandle {
                backend.setChildren([], of: stack)
                backend.destroyWidget(stack)
                node.stackHandle = nil
                node.lastStackedHandles = []
            }
            return handles
        }
        let stack: WidgetHandle
        if let existing = node.stackHandle {
            stack = existing
        } else {
            var props = WidgetProperties()
            props.horizontalAlignment = .center
            props.spacing = 8
            stack = backend.createWidget(WidgetDescriptor(kind: .vStack, properties: props))
            node.stackHandle = stack
        }
        if node.lastStackedHandles != handles {
            backend.setChildren(handles, of: stack)
            node.lastStackedHandles = handles
        }
        return [stack]
    }

    /// How many of the children, from the first, may be several widgets. Hosts tell the others
    /// apart by their places.
    private func childrenWithSeveralWidgets(in container: ViewNode) -> Int {
        switch container.lastDescriptor?.kind {
        case .navigationStack, .navigationSplitView, .inspector, .searchBar: 0
        case .tabView: container.presentedChildren == nil ? .max : 0 // without tabs, each view is a page
        case .sheet, .popover: 1
        default: .max
        }
    }

    func syncNativeChildren(of containerNode: ViewNode) {
        guard let handle = containerNode.widgetHandle else { return }
        containerNode.hasShownChildren = true
        let childNodes = containerNode.shownChildren
        let several = childrenWithSeveralWidgets(in: containerNode)
        var childHandles = childNodes.enumerated().flatMap { index, child in
            if index >= several { return handlesAsOne(of: child) }
            let handles = child.collectWidgetHandles()
            // Only the first view is inside it; the others are beside it (ViewNode).
            return index == 0 && containerNode.isAttachedPresentation ? Array(handles.prefix(1)) : handles
        }
        // An overlay or background stack is sized by a child's place in it.
        if let stack = containerNode.lastDescriptor, stack.kind == .zStack, stack.properties.stackSizedBy == nil {
            let order = childNodes.flatMap { $0.collectWidgetNodes() }.map { $0.lastDescriptor?.properties.zIndex ?? 0 }
            if order.contains(where: { $0 != 0 }) {
                childHandles = zip(order, childHandles).enumerated()
                    .sorted { ($0.element.0, $0.offset) < ($1.element.0, $1.offset) }.map(\.element.1)
            }
        }
        if containerNode.lastAttachedChildHandles != childHandles {
            backend.setChildren(childHandles, of: handle)
            containerNode.lastAttachedChildHandles = childHandles
        }
    }

    func propagateChildAttachmentUpward(from node: ViewNode) {
        var cursor = node.parent
        while let current = cursor {
            if current.widgetHandle != nil {
                syncNativeChildren(of: current)
                // A view added beside an attached one belongs to the container further up.
                if !current.isAttachedPresentation { return }
            }
            cursor = current.parent
        }
        syncRootWidget()
    }

    func replaceChildren(of node: ViewNode, with newChildren: [ViewNode]) {
        let newIdentitySet = Set(newChildren.map(\.identity))
        for oldChild in node.children where !newIdentitySet.contains(oldChild.identity) {
            if !letLeave(oldChild, from: node) { unmountNode(oldChild) }
        }
        node.children = newChildren
        var map: [ViewIdentity: ViewNode] = [:]
        map.reserveCapacity(newChildren.count)
        for child in newChildren {
            map[child.identity] = child
        }
        node.childrenByIdentity = map
    }

    func allocateNode(identity: ViewIdentity, viewTypeID: ObjectIdentifier, parent: ViewNode?) -> ViewNode {
        let id = nextNodeID
        nextNodeID += 1
        let node = ViewNode(nodeID: id, identity: identity, viewTypeID: viewTypeID, reconciler: self)
        node.parent = parent
        nodesByID[id] = node
        if let parent, let same = parent.leaving.first(where: { $0.node.identity == identity }) {
            node.returning = takeOver(from: same, of: parent)
        }
        if !waitingStates.isEmpty, let waiting = waitingStates.removeValue(forKey: identity), waiting.viewTypeID == viewTypeID {
            node.stateBackings = waiting.states
            for case let state as any LastingState in waiting.states.values { state.attach(to: node) }
        }
        return node
    }

    /// Unmounts a view that will be back, and returns the ones in it whose state waits for that.
    func unmountKeepingState(_ node: ViewNode) -> [ViewIdentity] {
        keptIdentities = []
        unmountNode(node)
        defer { keptIdentities = nil }
        return keptIdentities ?? []
    }

    func forgetStates(of views: [ViewIdentity]) {
        for view in views { waitingStates[view] = nil }
    }

    func unmountNode(_ node: ViewNode) {
        node.activeTask?.cancel()
        node.activeTask = nil
        node.clockTask?.cancel()
        node.clockTask = nil
        node.lastTaskID = nil
        for child in node.children + node.leaving.map(\.node) + node.seenThrough.values {
            unmountNode(child)
        }
        node.seenThrough = [:]
        node.leaving.removeAll()
        if let onDisappear = node.onDisappear {
            node.onDisappear = nil
            perform(.disappearance, onDisappear)
        }
        let cleanups = node.cleanupActions
        node.cleanupActions.removeAll()
        for cleanup in cleanups {
            cleanup()
        }
        windowSizeReaders.remove(node.nodeID)
        node.children.removeAll()
        node.presentedChildren = nil
        node.childrenByIdentity.removeAll()
        if let stack = node.stackHandle {
            backend.destroyWidget(stack)
            node.stackHandle = nil
            node.lastStackedHandles = []
        }
        if let handle = node.widgetHandle {
            backend.destroyWidget(handle)
            node.widgetHandle = nil
            node.lastDescriptor = nil
            node.lastAttachedChildHandles.removeAll()
        }
        if keptIdentities != nil {
            let states = node.stateBackings.filter { $0.value is any LastingState }
            if !states.isEmpty {
                waitingStates[node.identity] = (node.viewTypeID, states)
                keptIdentities?.append(node.identity)
            }
        }
        node.stateBackings.removeAll()
        node.reevaluateSelf = nil
        animator.forget(node)
        dirtyNodes.removeValue(forKey: node.nodeID)
        dirtyTransactions.removeValue(forKey: node.nodeID)
        nodesByID.removeValue(forKey: node.nodeID)
    }
}

/// Accumulated modifier properties passed down to the next concrete widget node.
///
/// Like `WidgetProperties`, it keeps its `Values` in a shared, copy-on-write box: every view on the way
/// down has one or two of these on the stack, and a Windows thread has 1 MB of that.
@dynamicMemberLookup
public struct ModifierContext {
    public struct Values {
        public var padding: EdgeInsets?
        public var paddingInsideBackground: Bool?
        public var paddingInsideFrame: Bool?
        public var toolbarPlacement: String?
        public var frame: FrameConstraints?
        public var font: Font?
        /// A text's own, which counts more than those from around it.
        var fontWidth: Font.Width?
        var fontDesign: Font.Design?
        public var foregroundColor: ColorValue? { didSet { (foregroundPaint, foregroundLevels) = (nil, nil) } }
        /// If the style has several levels. Set after the color.
        var foregroundLevels: [ColorValue]?
        /// Set after its first color.
        var foregroundPaint: _ShapePaint?
        public var backgroundColor: ColorValue?
        public var tintColor: ColorValue?
        public var borderColor: ColorValue?
        public var borderWidth: Double?
        public var shadowColor: ColorValue?
        public var shadowRadius: Double?
        public var shadowX: Double?
        public var shadowY: Double?
        public var animationName: String?
        public var transitionName: String?
        public var colorEffects: [_ColorEffect]?
        /// For a view in a `gridRow`: how many columns it covers, its column's alignment and its own.
        public var gridCellColumns: Int?
        public var gridColumnAlignment: HorizontalAlignment?
        public var gridCellAnchor: UnitPoint?
        /// The directions in which it asks a grid for no room of its own.
        public var gridCellUnsizedAxes: Axis.Set?
        public var transitionTiming: _TransitionTiming?
        public var opacity: Double?
        public var isDisabled: Bool?
        public var isFocused: Bool?
        public var focusChanged: (@MainActor (Bool) -> Void)?
        public var isBold: Bool?
        public var isItalic: Bool?
        public var isMonospacedDigit: Bool?
        public var isUnderlined: Bool?
        public var isStruckThrough: Bool?
        public var baselineOffset: Double?
        /// 0 is without a limit, whatever a container says.
        public var lineLimit: Int?
        public var truncationMode: Text.TruncationMode?
        public var minimumScaleFactor: Double?
        public var presentationDetents: Set<PresentationDetent>?
        var presentationSizing: PresentationSize?
        var hidesFocusEffect: Bool?
        public var lineSpacing: Double?
        public var tracking: Double?
        public var labelsHidden: Bool?
        /// `.textCase`: `.some(nil)` shows text as written whatever a container sets.
        public var textCase: Text.Case??
        public var textAlignment: TextAlignment?
        public var cornerRadius: Double?
        public var buttonStyleName: String?
        public var controlSize: ControlSize?
        public var positionSources: [PositionSource]?
        public var submitLabel: SubmitLabel?
        public var isTextSelectable: Bool?
        public var interactiveDismissDisabled: Bool?
        public var scrollDismissesKeyboard: ScrollDismissesKeyboardMode?
        public var textContentType: String?
        public var listRowBackground: ColorValue?
        public var navigationSubtitle: String?
        public var barBackground: ColorValue?
        public var sheetBackground: ColorValue?
        public var sheetCornerRadius: Double?
        var sheetInteraction: PresentationBackgroundInteraction?
        public var hidesScrollBackground: Bool?
        var projection: ProjectionTransform?
        public var rotationX: Double?
        public var rotationY: Double?
        var listRowIndex: Int?
        var listRowIsSelected: Bool?
        public var navigationBarHidden: Bool?
        var hidesBackButton: Bool?
        var hasLargeTitle: Bool?
        var menuStyleName: String?
        public var sensoryFeedback: SensoryFeedbackRequest?
        var customButtonStyle: _CustomButtonStyle?
        var customPrimitiveButtonStyle: _CustomPrimitiveButtonStyle?
        var customToggleStyle: _CustomToggleStyle?
        public var scrollIndicatorsHidden: Bool?
        public var scrollDisabled: Bool?
        var scrollAnchor: UnitPoint??
        var scrollAnchorRoles: [ScrollAnchorRole: UnitPoint?]?
        var scrollSnap: _ScrollSnap??
        var blendMode: String?
        var isScrollTargetLayout: Bool?
        public var toggleStyleName: String?
        public var textFieldStyleName: String?
        public var pickerStyleName: String?
        public var listStyleName: String?
        var alternatesRows: Bool?
        public var tabViewStyleName: String?
        public var pageDots: String?
        var barMinimizes: String?
        var titleAlignment: String?
        public var searchText: String?
        public var searchPrompt: String?
        public var badgeText: String?
        public var navigationTitle: String?
        public var keyboardShortcut: KeyboardShortcutDescriptor?
        public var accessibilityLabel: String?
        public var accessibilityHint: String?
        /// Texts of `.accessibilityCustomContent`, the innermost first.
        var accessibilityContent: [(text: String, isImportant: Bool)]?
        public var accessibilityValue: String?
        public var accessibilityHidden: Bool?
        public var allowsHitTesting: Bool?
        public var accessibilityIdentifier: String?
        public var helpText: String?
        var pointerStyle: String?
        public var dragPayload: String?
        var movableRow: _MovableRow?
        var rowDrop: _RowDrop?
        public var keyboardType: String?
        public var autocapitalization: String?
        public var rotationDegrees: Double?
        public var scaleX: Double?
        public var scaleY: Double?
        public var transformAnchor: UnitPoint?
        /// Set to clip to a circle or ellipse, which no corner radius describes.
        public var clipShapeKind: String?
        public var isClipped: Bool?
        public var zIndex: Double?
        public var autocorrectionDisabled: Bool?
        public var offsetX: Double?
        /// In parts of the view's own size, by a transition.
        var shiftX: Double?
        var shiftY: Double?
        public var offsetY: Double?
        public var aspectRatio: Double?
        public var aspectRatioContentMode: String?
        public var fixedSizeHorizontal: Bool?
        public var fixedSizeVertical: Bool?
        public var layoutPriority: Double?
        public var ignoresSafeArea: Bool?
        public var safeAreaEdges: Int?
        public var ignoresTopSafeArea: Bool?
        public var hidesWindowToolbar: Bool?
        public var removesSidebarToggle: Bool?
        public var progressViewStyleName: String?
        public var blurRadius: Double?
        public var glassEffect: Bool?
        public var sidebarWidth: Double?
        public var listRowInsets: EdgeInsets?
        /// The edges that `.listRowInsets(_:_:)` has set.
        var listRowInsetEdges: Edge.Set = []
        public var hidesSeparatorAbove: Bool?
        public var hidesSeparatorBelow: Bool?
        var separatorTintAbove: ColorValue?
        var separatorTintBelow: ColorValue?
        var sectionIndexLabel: String?
        public var accessibilityTraits: AccessibilityTraits?
        var removedAccessibilityTraits: AccessibilityTraits = []
        var headingLevel: Int?
        var accessibilitySortPriority: Double?
        public var accessibilityChildren: AccessibilityChildBehavior?
        public var accessibilityActions: [AccessibilityActionEntry]?
        public var matchedGeometryID: String?

        public init() {}

        @MainActor
        public func applying(to properties: inout WidgetProperties, environment: EnvironmentValues) {
            if let padding { properties.padding = padding }
            if let paddingInsideBackground { properties.paddingInsideBackground = paddingInsideBackground }
            if let paddingInsideFrame { properties.paddingInsideFrame = paddingInsideFrame }
            if let toolbarPlacement { properties.toolbarPlacement = toolbarPlacement }
            if let frame { properties.frame = frame }
            var resolvedFont = font ?? environment.font
            // Measured on macOS: `fontWidth` counts more than the font's own, and `fontDesign` less.
            if let width = fontWidth ?? environment.inheritedStyles.fontWidth { resolvedFont = (resolvedFont ?? .body).width(width) }
            if let design = fontDesign ?? environment.inheritedStyles.fontDesign, (resolvedFont?.design ?? .default) == .default {
                resolvedFont = resolvedFont ?? .body
                resolvedFont?.design = design
            }
            if let resolvedFont {
                properties.font = resolvedFont
                if resolvedFont.hasMonospacedDigits { properties.isMonospacedDigit = true }
            }
            let resolvedTint = tintColor ?? environment.tintColor
            func applyActiveTint(_ color: ColorValue) -> ColorValue {
                guard color.semantic == .accent, let active = resolvedTint, active.semantic != .accent else {
                    return color
                }
                var next = active
                next.opacity = active.opacity * color.opacity
                return next
            }
            let resolvedFG = foregroundColor ?? environment.foregroundColor
            if let resolvedFG {
                properties.foregroundColor = applyActiveTint(resolvedFG)
            }
            let paint = foregroundColor == nil ? environment.foregroundPaint : foregroundPaint
            properties.foregroundPaint = ForegroundPaint(paint)
            properties.foregroundShadow = paint?.shadows.first { $0.kind == .drop }
            if let backgroundColor { properties.backgroundColor = applyActiveTint(backgroundColor) }
            if let resolvedTint { properties.tintColor = resolvedTint }
            if let borderColor { properties.borderColor = applyActiveTint(borderColor) }
            if let stroke = properties.strokeColor { properties.strokeColor = applyActiveTint(stroke) }
            if let color = properties.color { properties.color = applyActiveTint(color) }
            if let borderWidth { properties.borderWidth = borderWidth }
            if let shadowColor { properties.shadowColor = shadowColor }
            if let shadowRadius { properties.shadowRadius = shadowRadius }
            if let shadowX { properties.shadowX = shadowX }
            if let shadowY { properties.shadowY = shadowY }
            if let animationName { properties.animationName = animationName }
            if let transitionName { properties.transitionName = transitionName }
            if let transitionTiming { properties.transitionTiming = transitionTiming }
            if let opacity { properties.opacity = opacity }
            let disabled = isDisabled ?? (!environment.isEnabled)
            if disabled {
                properties.isDisabled = true
            }
            if let isFocused { properties.isFocused = isFocused }
            if let isBold { properties.isBold = isBold }
            if let isItalic { properties.isItalic = isItalic }
            if let isMonospacedDigit { properties.isMonospacedDigit = isMonospacedDigit }
            if let lineLimit { properties.lineLimit = lineLimit }
            if let minimumScaleFactor { properties.minimumScaleFactor = minimumScaleFactor }
            if let truncationMode { properties.truncationMode = truncationMode }
            if let presentationDetents { properties.presentationDetents = Set(presentationDetents.compactMap { $0.resolved(in: environment) }) }
            if let presentationSizing { properties.presentationSizing = presentationSizing }
            if let hidesFocusEffect { properties.hidesFocusEffect = hidesFocusEffect }
            if let lineSpacing { properties.lineSpacing = lineSpacing }
            if let tracking { properties.tracking = tracking }
            if let labelsHidden { properties.labelsHidden = labelsHidden }
            if let textAlignment { properties.textAlignment = textAlignment }
            if let cornerRadius { properties.cornerRadius = cornerRadius }
            if let submitLabel { properties.submitLabel = submitLabel }
            if let isTextSelectable { properties.isTextSelectable = isTextSelectable }
            if let interactiveDismissDisabled { properties.interactiveDismissDisabled = interactiveDismissDisabled }
            if let scrollDismissesKeyboard { properties.scrollDismissesKeyboard = scrollDismissesKeyboard }
            if let textContentType { properties.textContentType = textContentType }
            if let listRowBackground { properties.listRowBackground = listRowBackground }
            if let blendMode { properties.blendMode = blendMode }
            if let isScrollTargetLayout { properties.isScrollTargetLayout = isScrollTargetLayout }
            if let navigationSubtitle { properties.navigationSubtitle = navigationSubtitle }
            if let barBackground { properties.barBackground = barBackground }
            if let sheetBackground { properties.sheetBackground = sheetBackground }
            if let sheetCornerRadius { properties.sheetCornerRadius = sheetCornerRadius }
            if let sheetInteraction { properties.sheetInteraction = sheetInteraction }
            if let hidesScrollBackground { properties.hidesScrollBackground = hidesScrollBackground }
            if let projection { properties.projection = projection }
            if let rotationX { properties.rotationX = rotationX }
            if let rotationY { properties.rotationY = rotationY }
            if let listRowIndex { properties.listRowIndex = listRowIndex }
            if let listRowIsSelected { properties.listRowIsSelected = listRowIsSelected }
            if let navigationBarHidden { properties.navigationBarHidden = navigationBarHidden }
            if let hidesBackButton { properties.hidesBackButton = hidesBackButton }
            if let hasLargeTitle { properties.hasLargeTitle = hasLargeTitle }
            if let sensoryFeedback { properties.sensoryFeedback = sensoryFeedback }
            if let positionSources { properties.positionSources = (properties.positionSources ?? []) + positionSources }
            if let controlSize { properties.controlSize = controlSize }
            if let buttonStyleName { properties.buttonStyleName = buttonStyleName }
            if let scrollIndicatorsHidden { properties.scrollIndicatorsHidden = scrollIndicatorsHidden }
            if let scrollDisabled { properties.scrollDisabled = scrollDisabled }
            if let toggleStyleName { properties.toggleStyleName = toggleStyleName }
            if let textFieldStyleName { properties.textFieldStyleName = textFieldStyleName }
            if let pickerStyleName { properties.pickerStyleName = pickerStyleName }
            if let listStyleName { properties.listStyleName = listStyleName }
            if let alternatesRows { properties.alternatesRows = alternatesRows }
            if let pageDots { properties.pageDots = pageDots }
            if let barMinimizes { properties.barMinimizes = barMinimizes }
            if let titleAlignment { properties.titleAlignment = titleAlignment }
            if let tabViewStyleName { properties.tabViewStyleName = tabViewStyleName }
            if let searchText { properties.searchText = searchText }
            if let searchPrompt { properties.searchPrompt = searchPrompt }
            if let badgeText { properties.badgeText = badgeText }
            if let navigationTitle { properties.navigationTitle = navigationTitle }
            if let keyboardShortcut { properties.keyboardShortcut = keyboardShortcut }
            if let accessibilityLabel { properties.accessibilityLabel = accessibilityLabel }
            if let accessibilityHint { properties.accessibilityHint = accessibilityHint }
            if let accessibilityValue { properties.accessibilityValue = accessibilityValue }
            if let accessibilityHidden {
                properties.accessibilityHidden = accessibilityHidden
            } else if accessibilityLabel != nil, properties.accessibilityHidden == true {
                properties.accessibilityHidden = nil // an image that was only decoration until it got a label
            }
            if let allowsHitTesting { properties.allowsHitTesting = allowsHitTesting }
            if let accessibilityIdentifier { properties.accessibilityIdentifier = accessibilityIdentifier }
            if let helpText { properties.helpText = helpText }
            if let pointerStyle { properties.pointerStyle = pointerStyle }
            if let dragPayload { properties.dragPayload = dragPayload }
            if let movableRow {
                properties.movableRow = movableRow
                properties.acceptsDrop = true
            }
            if let rowDrop {
                properties.rowDrop = rowDrop
                properties.acceptsDrop = true
            }
            if let keyboardType { properties.keyboardType = keyboardType }
            if let autocapitalization { properties.autocapitalization = autocapitalization }
            if let rotationDegrees { properties.rotationDegrees = rotationDegrees }
            if let scaleX { properties.scaleX = scaleX }
            if let scaleY { properties.scaleY = scaleY }
            if let clipShapeKind { properties.shapeKind = clipShapeKind }
            if let transformAnchor { properties.transformAnchor = transformAnchor }
            if let isClipped { properties.isClipped = isClipped }
            if let zIndex { properties.zIndex = zIndex }
            if let autocorrectionDisabled { properties.autocorrectionDisabled = autocorrectionDisabled }
            if let offsetX { properties.offsetX = offsetX }
            if let shiftX { properties.shiftX = shiftX }
            if let shiftY { properties.shiftY = shiftY }
            if let offsetY { properties.offsetY = offsetY }
            if let aspectRatio { properties.aspectRatio = aspectRatio }
            if let aspectRatioContentMode { properties.aspectRatioContentMode = aspectRatioContentMode }
            if let fixedSizeHorizontal { properties.fixedSizeHorizontal = fixedSizeHorizontal }
            if let fixedSizeVertical { properties.fixedSizeVertical = fixedSizeVertical }
            if let layoutPriority { properties.layoutPriority = layoutPriority }
            if let ignoresSafeArea { properties.ignoresSafeArea = ignoresSafeArea }
            if let safeAreaEdges { properties.safeAreaEdges = safeAreaEdges }
            if let ignoresTopSafeArea { properties.ignoresTopSafeArea = ignoresTopSafeArea }
            if let hidesWindowToolbar { properties.hidesWindowToolbar = hidesWindowToolbar }
            if let removesSidebarToggle { properties.removesSidebarToggle = removesSidebarToggle }
            if let progressViewStyleName { properties.progressViewStyleName = progressViewStyleName }
            if let blurRadius { properties.blurRadius = blurRadius }
            if let colorEffects { properties.colorEffects = colorEffects }
            if let gridCellColumns { properties.gridCellColumns = gridCellColumns }
            if let gridColumnAlignment { properties.gridColumnAlignment = gridColumnAlignment }
            if let gridCellAnchor { properties.gridCellAnchor = gridCellAnchor }
            if let gridCellUnsizedAxes { properties.gridCellUnsizedAxes = gridCellUnsizedAxes }
            if let glassEffect { properties.glassEffect = glassEffect }
            if let sidebarWidth { properties.sidebarWidth = sidebarWidth }
            if let listRowInsets { properties.listRowInsets = listRowInsets }
            if let hidesSeparatorAbove { properties.hidesSeparatorAbove = hidesSeparatorAbove }
            if let hidesSeparatorBelow { properties.hidesSeparatorBelow = hidesSeparatorBelow }
            if let separatorTintAbove { properties.separatorTintAbove = separatorTintAbove }
            if let separatorTintBelow { properties.separatorTintBelow = separatorTintBelow }
            if let sectionIndexLabel { properties.sectionIndexLabel = sectionIndexLabel }
            if let accessibilityTraits { properties.accessibilityTraits = accessibilityTraits }
            if let headingLevel { properties.headingLevel = headingLevel }
            if let accessibilitySortPriority { properties.accessibilitySortPriority = accessibilitySortPriority }
            if let accessibilityActions { properties.accessibilityActions = accessibilityActions }
            for (text, isImportant) in accessibilityContent ?? [] {
                func added(to old: String?) -> String { old.map { "\($0), \(text)" } ?? text }
                if isImportant {
                    properties.accessibilityValue = added(to: properties.accessibilityValue)
                } else {
                    #if os(Android)
                    properties.accessibilityActions = (properties.accessibilityActions ?? []) + [AccessibilityActionEntry(kind: .named, name: text) { _ in }]
                    #else
                    properties.accessibilityHint = added(to: properties.accessibilityHint)
                    #endif
                }
            }
            if let accessibilityChildren { properties.accessibilityChildren = accessibilityChildren }
            if let matchedGeometryID { properties.matchedGeometryID = matchedGeometryID }
        }
    }

    private final class Storage {
        var values: Values
        init(_ values: Values) { self.values = values }
    }

    private var storage: Storage?
    nonisolated(unsafe) private static let empty = Values()

    public init() {}
    init(_ values: Values) { storage = Storage(values) }

    var values: Values { storage?.values ?? Self.empty }
    var storageIdentity: ObjectIdentifier? { storage.map(ObjectIdentifier.init) }

    public subscript<T>(dynamicMember keyPath: WritableKeyPath<Values, T>) -> T {
        get { storage?.values[keyPath: keyPath] ?? Self.empty[keyPath: keyPath] }
        set {
            if storage == nil {
                storage = Storage(Self.empty)
            } else if !isKnownUniquelyReferenced(&storage) {
                storage = storage.map { Storage($0.values) }
            }
            storage?.values[keyPath: keyPath] = newValue
        }
    }

    @MainActor
    public func applying(to properties: inout WidgetProperties, environment: EnvironmentValues) {
        if let storage {
            storage.values.applying(to: &properties, environment: environment)
        } else {
            Self.empty.applying(to: &properties, environment: environment)
        }
    }
}
