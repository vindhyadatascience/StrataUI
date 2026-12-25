// SwiftUI-compatible NavigationPath, interactive NavigationStack (push/pop + path binding),
// NavigationLink (destination & value forms), and .navigationDestination(for: / isPresented:).

// MARK: - NavigationPath

/// Type-erased navigation stack path matching SwiftUI's `NavigationPath`.
public struct NavigationPath: Equatable {
    struct Entry: Equatable {
        let typeID: ObjectIdentifier
        let value: AnyHashable
    }

    var entries: [Entry]

    nonisolated public init() {
        self.entries = []
    }

    nonisolated public init<S: Sequence>(_ elements: S) where S.Element: Hashable {
        self.entries = elements.map { element in
            Entry(typeID: ObjectIdentifier(type(of: element)), value: AnyHashable(element))
        }
    }

    public var count: Int { entries.count }
    public var isEmpty: Bool { entries.isEmpty }

    public mutating func append<V: Hashable>(_ value: V) {
        entries.append(Entry(typeID: ObjectIdentifier(V.self), value: AnyHashable(value)))
    }

    public mutating func removeLast(_ k: Int = 1) {
        guard k > 0 else { return }
        let removeCount = min(k, entries.count)
        entries.removeLast(removeCount)
    }
}

// MARK: - Internal NavigationCoordinator

@MainActor
final class NavigationCoordinator {
    enum StackEntry {
        case value(typeID: ObjectIdentifier, hashable: AnyHashable)
        case destination(Page)
    }

    /// A page of a view, not of a value.
    struct Page {
        let id: Int
        /// The link or modifier it came from.
        let source: UInt64
        /// With a path of the app: how many of its values are under this page.
        let valuesBelow: Int
        var build: @MainActor () -> AnyView
        /// Called when the page goes in another way than by `remove(from:)`.
        let removed: (@MainActor () -> Void)?
    }

    /// With a path of the app these are only the pages of views, which the path can't hold.
    private var entries: [StackEntry] = []
    private var nextDestinationID: Int = 1
    private var destinationFactories: [ObjectIdentifier: @MainActor (AnyHashable) -> AnyView] = [:]

    /// Optional external path adapter when `NavigationStack(path:)` is used.
    var externalCount: (@MainActor () -> Int)?
    var externalTop: (@MainActor () -> (ObjectIdentifier, AnyHashable)?)?
    var externalAppend: (@MainActor (ObjectIdentifier, AnyHashable) -> Bool)?
    var externalPop: (@MainActor () -> Void)?

    /// The pushed pages that are mounted, and the pages (by node) that others cover.
    var pageDepths: [ViewIdentity: Int] = [:]
    var coveredPages: Set<UInt64> = []

    /// While the stack updates its own pages, what they register needs no update of the stack.
    var isUpdatingPages = false

    /// The first page came from a link in another column, which shows again when the page goes.
    var onLastPop: (@MainActor () -> Void)?

    /// Invalidates the owning `NavigationStack` node when internal stack state changes.
    var onStackChanged: (@MainActor () -> Void)?

    var depth: Int { (externalCount?() ?? 0) + entries.count }

    var isEmpty: Bool { depth == 0 }

    private var pages: [Page] {
        entries.compactMap { if case .destination(let page) = $0 { page } else { nil } }
    }

    /// The page on top, if it isn't one of a value in the app's path.
    private var topEntry: StackEntry? {
        guard let externalCount, case .destination(let page)? = entries.last else { return entries.last }
        return page.valuesBelow >= externalCount() ? entries.last : nil
    }

    func registerDestination<Data: Hashable>(
        for dataType: Data.Type,
        factory: @escaping @MainActor (Data) -> AnyView
    ) {
        destinationFactories[ObjectIdentifier(dataType)] = { anyHash in
            guard let typed = anyHash.base as? Data else {
                return AnyView(EmptyView())
            }
            return factory(typed)
        }
        pagesMayHaveChanged()
    }

    /// A view under the page on top was updated, and with it the closure that builds the page.
    private func pagesMayHaveChanged() {
        if !isUpdatingPages, depth > 0 { onStackChanged?() }
    }

    /// The link was updated: a page that came from it is now built with its new closure.
    func updateDestination(from source: UInt64, build: @escaping @MainActor () -> AnyView) {
        for (index, entry) in entries.enumerated() {
            guard case .destination(var page) = entry, page.source == source else { continue }
            page.build = build
            entries[index] = .destination(page)
            pagesMayHaveChanged()
        }
    }

    func push<V: Hashable>(value: V) {
        let typeID = ObjectIdentifier(V.self)
        let hashable = AnyHashable(value)
        if let externalAppend {
            if externalAppend(typeID, hashable) {
                onStackChanged?()
            }
            return
        }
        entries.append(.value(typeID: typeID, hashable: hashable))
        onStackChanged?()
    }

    func pushDestination(
        from source: UInt64, build: @escaping @MainActor () -> AnyView, removed: (@MainActor () -> Void)? = nil
    ) {
        entries.append(.destination(Page(
            id: nextDestinationID, source: source, valuesBelow: externalCount?() ?? 0, build: build, removed: removed)))
        nextDestinationID += 1
        onStackChanged?()
    }

    func hasPage(from source: UInt64) -> Bool { pages.contains { $0.source == source } }

    /// Takes the page from `source` away, with those on it.
    func remove(from source: UInt64) {
        let index = entries.firstIndex { if case .destination(let page) = $0 { page.source == source } else { false } }
        guard let index, case .destination(let page) = entries[index] else { return }
        let gone = Array(entries[index...].dropFirst())
        entries.removeSubrange(index...)
        if let externalCount, let externalPop {
            for _ in 0..<max(externalCount() - page.valuesBelow, 0) { externalPop() }
        }
        finishRemoving(gone)
    }

    func pop() {
        if let externalPop, topEntry == nil {
            guard externalCount?() ?? 0 > 0 else { return }
            externalPop()
            removeUnsupported()
            finishRemoving([])
            return
        }
        guard let last = entries.popLast() else { return }
        finishRemoving([last])
    }

    func popToRoot() {
        onLastPop = nil
        guard depth > 0 else { return }
        let gone = entries
        entries = []
        if let externalCount, let externalPop {
            for _ in 0..<externalCount() { externalPop() }
        }
        finishRemoving(gone)
    }

    /// The app may have taken values off its path: the pages that were on them go too.
    func removeUnsupported() {
        guard let count = externalCount?(),
              let index = entries.firstIndex(where: { if case .destination(let page) = $0 { page.valuesBelow > count } else { false } })
        else { return }
        let gone = Array(entries[index...])
        entries.removeSubrange(index...)
        tell(gone)
    }

    private func finishRemoving(_ gone: [StackEntry]) {
        onStackChanged?()
        if depth == 0 {
            onLastPop?()
            onLastPop = nil
        }
        tell(gone)
    }

    private func tell(_ gone: [StackEntry]) {
        for case .destination(let page) in gone.reversed() { page.removed?() }
    }

    func canResolveTop() -> Bool {
        switch topEntry {
        case .destination: return true
        case .value(let typeID, _): return destinationFactories[typeID] != nil
        case nil:
            guard let (typeID, _) = externalTop?() else { return false }
            return destinationFactories[typeID] != nil
        }
    }

    func resolveTopDestination() -> (identityKey: AnyHashableSendable, view: AnyView)? {
        let prefix: String, typeID: ObjectIdentifier, value: AnyHashable
        switch topEntry {
        case .destination(let page):
            return (AnyHashableSendable("dest-\(page.id)"), page.build())
        case .value(let type, let hashable):
            (prefix, typeID, value) = ("val", type, hashable)
        case nil:
            guard let (type, hashable) = externalTop?() else { return nil }
            (prefix, typeID, value) = ("path", type, hashable)
        }
        let key = AnyHashableSendable("\(prefix)-\(depth)-\(value.hashValue)")
        return (key, destinationFactories[typeID]?(value) ?? AnyView(Text(String(describing: value.base))))
    }
}

// MARK: - NavigationStack

public struct NavigationStack<Root: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    private enum PathMode {
        case internalStack
        case navigationPath(Binding<NavigationPath>)
        case typedArray(
            count: @MainActor () -> Int,
            top: @MainActor () -> (ObjectIdentifier, AnyHashable)?,
            append: @MainActor (ObjectIdentifier, AnyHashable) -> Bool,
            pop: @MainActor () -> Void
        )
    }

    private let pathMode: PathMode
    nonisolated(unsafe) public let root: Root

    nonisolated public init(@ViewBuilder root: () -> Root) {
        self.pathMode = .internalStack
        self.root = root()
    }

    nonisolated public init(path: Binding<NavigationPath>, @ViewBuilder root: () -> Root) {
        self.pathMode = .navigationPath(path)
        self.root = root()
    }

    nonisolated public init<Data: Hashable>(path: Binding<[Data]>, @ViewBuilder root: () -> Root) {
        self.pathMode = .typedArray(
            count: { path.wrappedValue.count },
            top: {
                guard let last = path.wrappedValue.last else { return nil }
                return (ObjectIdentifier(Data.self), AnyHashable(last))
            },
            append: { _, hashable in
                guard let typed = hashable.base as? Data else { return false }
                path.wrappedValue.append(typed)
                return true
            },
            pop: {
                if !path.wrappedValue.isEmpty {
                    path.wrappedValue.removeLast()
                }
            }
        )
        self.root = root()
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        let coordinator: NavigationCoordinator
        if let existing = node.stateBackings[0] as? NavigationCoordinator {
            coordinator = existing
        } else {
            let created = NavigationCoordinator()
            node.stateBackings[0] = created
            coordinator = created
        }

        coordinator.onStackChanged = { [weak node] in
            node?.markDirty()
        }

        switch pathMode {
        case .internalStack:
            coordinator.externalCount = nil
            coordinator.externalTop = nil
            coordinator.externalAppend = nil
            coordinator.externalPop = nil
        case .navigationPath(let pathBinding):
            coordinator.externalCount = { pathBinding.wrappedValue.count }
            coordinator.externalTop = {
                guard let last = pathBinding.wrappedValue.entries.last else { return nil }
                return (last.typeID, last.value)
            }
            coordinator.externalAppend = { typeID, hashable in
                pathBinding.wrappedValue.entries.append(
                    NavigationPath.Entry(typeID: typeID, value: hashable)
                )
                return true
            }
            coordinator.externalPop = {
                pathBinding.wrappedValue.removeLast()
            }
        case .typedArray(let count, let top, let append, let pop):
            coordinator.externalCount = count
            coordinator.externalTop = top
            coordinator.externalAppend = append
            coordinator.externalPop = pop
        }

        var navEnv = environment
        navEnv.navigationCoordinator = coordinator
        navEnv.listSelectValue = nil // links inside a stack push, even in a selecting List's row
        navEnv.listIsSelected = nil

        coordinator.removeUnsupported()
        let currentDepth = coordinator.depth
        var props = WidgetProperties()
        props.canGoBack = currentDepth > 0
        props.navigationDepth = currentDepth
        modifiers.applying(to: &props, environment: environment)

        let backAction: (@MainActor () -> Void)? = if currentDepth > 0 {
            { @MainActor in coordinator.pop() }
        } else {
            nil
        }
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .navigationStack, properties: props),
            action: backAction
        )

        _NavigationPages.reconcile(
            root: root, coordinator: coordinator, into: node, reconciler: reconciler, environment: navEnv
        ) { $0 }
        reconciler.syncNativeChildren(of: node)
    }
}

private struct IsPageCoveredKey: EnvironmentKey {
    static var defaultValue: Bool { false }
}

extension EnvironmentValues {
    /// Whether another page covers the one this is in: nothing in it appears, disappears or starts tasks.
    var isPageCovered: Bool {
        get { self[IsPageCoveredKey.self] }
        set { self[IsPageCoveredKey.self] = newValue }
    }
}

/// The pages of a navigation stack: its root and what was pushed. Only the top one is shown;
/// the ones under it stay mounted, so their state is there when they show again. As in
/// SwiftUI they disappear and appear: `.onDisappear` runs and `.task` is cancelled when a page is
/// covered, and `.onAppear` and `.task` run again when it is not. Only the root is updated while it is
/// covered, since what it presents may have changed with it.
@MainActor
enum _NavigationPages {
    static func reconcile<Root: View>(
        root: Root,
        coordinator: NavigationCoordinator,
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        wrapPushed: (AnyView) -> AnyView
    ) {
        let depth = coordinator.depth
        let rootID = node.identity.appending(.slot(0))

        func page<V: View>(_ view: V, _ identity: ViewIdentity, _ environment: EnvironmentValues) -> ViewNode {
            let existing = node.childrenByIdentity[identity]
            if let existing, coordinator.coveredPages.remove(existing.nodeID) != nil { uncover(existing) }
            return reconciler.reconcile(
                view: view, existing: existing, identity: identity,
                environment: environment, modifiers: ModifierContext(), parent: node
            )
        }

        guard depth > 0 else {
            let rootNode = page(root, rootID, environment)
            coordinator.pageDepths = [:]
            node.presentedChildren = nil
            reconciler.replaceChildren(of: node, with: [rootNode])
            return
        }

        // The root registers its `.navigationDestination(for:)` factories, also when the path
        // starts with pages on it, and again whenever it changes: the page on top is built with them.
        coordinator.isUpdatingPages = true
        var rootEnvironment = environment
        rootEnvironment.isPageCovered = true
        let covered = node.childrenByIdentity[rootID]
        if let covered, coordinator.coveredPages.insert(covered.nodeID).inserted { cover(covered) }
        let rootNode = reconciler.reconcile(
            view: root, existing: covered, identity: rootID,
            environment: rootEnvironment, modifiers: ModifierContext(), parent: node
        )
        if covered == nil { reconciler.replaceChildren(of: node, with: node.children + [rootNode]) }
        coordinator.isUpdatingPages = false
        if coordinator.depth != depth {
            // The root has just shown a page or taken one away.
            return self.reconcile(
                root: root, coordinator: coordinator, into: node, reconciler: reconciler, environment: environment, wrapPushed: wrapPushed)
        }
        var pages = node.children.filter { $0.identity == rootID || coordinator.pageDepths[$0.identity].map { $0 < depth } == true }
        for covered in pages where coordinator.coveredPages.insert(covered.nodeID).inserted { cover(covered) }

        if let resolved = coordinator.resolveTopDestination() {
            var pageEnvironment = environment
            pageEnvironment.dismiss = DismissAction { coordinator.pop() }
            let identity = node.identity.appending(.explicit(resolved.identityKey))
            let top = page(wrapPushed(resolved.view), identity, pageEnvironment)
            coordinator.pageDepths = coordinator.pageDepths.filter { $0.value < depth }
            coordinator.pageDepths[identity] = depth
            pages.append(top)
            node.presentedChildren = [top]
        } else {
            node.presentedChildren = []
        }
        reconciler.replaceChildren(of: node, with: pages)
    }

    static func cover(_ node: ViewNode) {
        for child in node.children { cover(child) }
        if node.lastTaskIDEquals != nil {
            node.activeTask?.cancel()
            node.activeTask = nil
        }
        if let onDisappear = node.onDisappear {
            node.onDisappear = nil // set again when the page is next updated
            onDisappear()
        }
    }

    static func uncover(_ node: ViewNode) {
        for child in node.children { uncover(child) }
        node.hasAppeared = false
        node.evaluatedInputs = nil // what is in it appears again
        if node.lastTaskIDEquals != nil {
            node.lastTaskID = nil
            node.lastTaskIDEquals = nil
        }
    }
}

/// The detail column of a `NavigationSplitView`: links in it push onto the column, as if it were
/// in a `NavigationStack`. A pushed page has a stack's title row and Back button; the column's
/// own content is shown as it is.
struct _ColumnNavigation<Content: View>: _BuiltinView {
    typealias Body = Never
    var body: Never { fatalError() }

    let content: Content
    let coordinator: NavigationCoordinator

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        coordinator.onStackChanged = { [weak node] in node?.markDirty() }
        var columnEnvironment = environment
        columnEnvironment.navigationCoordinator = coordinator
        columnEnvironment.leadingColumn = nil
        columnEnvironment.selectingColumn = nil
        _NavigationPages.reconcile(
            root: content, coordinator: coordinator, into: node, reconciler: reconciler, environment: columnEnvironment
        ) { [coordinator] page in
            AnyView(_PushedPage(content: page, depth: coordinator.depth) { coordinator.pop() })
        }
    }
}

private struct _PushedPage: _BuiltinView {
    typealias Body = Never
    var body: Never { fatalError() }

    let content: AnyView
    let depth: Int
    let pop: @MainActor () -> Void

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.canGoBack = true
        props.navigationDepth = depth
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(on: node, descriptor: WidgetDescriptor(kind: .navigationStack, properties: props), action: pop)
        let childID = node.identity.appending(.slot(0))
        let child = reconciler.reconcile(
            view: content, existing: node.childrenByIdentity[childID], identity: childID,
            environment: environment, modifiers: ModifierContext(), parent: node
        )
        reconciler.attachChildren([child], to: node)
    }
}

// MARK: - NavigationLink (Destination & Value Forms)

public struct NavigationLink<LabelView: View, Destination: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    private enum Target {
        case destination(@MainActor () -> AnyView)
        case value(AnyHashable?, @MainActor (NavigationCoordinator) -> Void)
        case activation(Binding<Bool>)
    }

    public let title: String?
    nonisolated(unsafe) private let label: LabelView?
    nonisolated(unsafe) private let target: Target
    var activation: _LinkActivation?
    var isDetailLink = true

    /// The link of one with an activation: it only sets that.
    private init(activating link: Self, _ isActive: Binding<Bool>) {
        (title, label, target) = (link.title, link.label, .activation(isActive))
    }

    nonisolated public init(
        @ViewBuilder destination: @escaping @MainActor () -> Destination,
        @ViewBuilder label: () -> LabelView
    ) {
        self.title = nil
        self.label = label()
        self.target = .destination { AnyView(destination()) }
    }

    @_disfavoredOverload
    nonisolated public init(
        _ title: String,
        @ViewBuilder destination: @escaping @MainActor () -> Destination
    ) where LabelView == Text {
        self.title = title
        self.label = nil
        self.target = .destination { AnyView(destination()) }
    }

    /// Legacy SwiftUI initializer taking a destination view value directly (`NavigationLink("Add", destination: AddView())`).
    @_disfavoredOverload
    nonisolated public init(
        _ title: String,
        destination: Destination
    ) where LabelView == Text {
        self.title = title
        self.label = nil
        nonisolated(unsafe) let dest = destination
        self.target = .destination { AnyView(dest) }
    }

    /// Legacy SwiftUI initializer taking a destination view value directly (`NavigationLink(destination: DetailView()) { ... }`).
    nonisolated public init(
        destination: Destination,
        @ViewBuilder label: () -> LabelView
    ) {
        self.title = nil
        self.label = label()
        nonisolated(unsafe) let dest = destination
        self.target = .destination { AnyView(dest) }
    }

    nonisolated public init<P: Hashable>(
        value: P?,
        @ViewBuilder label: () -> LabelView
    ) where Destination == Never {
        self.title = nil
        self.label = label()
        // Captured once into the main-actor push closure; SwiftUI only requires Hashable.
        nonisolated(unsafe) let value = value
        self.target = .value(value.map(AnyHashable.init)) { coordinator in
            if let value {
                coordinator.push(value: value)
            }
        }
    }

    @_disfavoredOverload
    nonisolated public init<P: Hashable>(
        _ title: String,
        value: P?
    ) where LabelView == Text, Destination == Never {
        self.title = title
        self.label = nil
        // Captured once into the main-actor push closure; SwiftUI only requires Hashable.
        nonisolated(unsafe) let value = value
        self.target = .value(value.map(AnyHashable.init)) { coordinator in
            if let value {
                coordinator.push(value: value)
            }
        }
    }

    nonisolated public init<P: Hashable>(
        _ titleKey: LocalizedStringKey,
        value: P?
    ) where LabelView == Text, Destination == Never {
        self.init(titleKey.stringValue, value: value)
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        if let activation {
            reconciler.releaseWidget(of: node)
            let id = node.identity.appending(.slot(1))
            let child = reconciler.reconcile(
                view: Self(activating: self, activation.isActive)
                    .navigationDestination(isPresented: activation.isActive, destination: activation.destination),
                existing: node.childrenByIdentity[id], identity: id,
                environment: environment, modifiers: modifiers, parent: node
            )
            reconciler.replaceChildren(of: node, with: [child])
            return
        }
        var props = WidgetProperties()
        props.title = title
        modifiers.applying(to: &props, environment: environment)
        if case .value(let value?, _) = target, let isSelected = environment.listIsSelected {
            props.isSelected = isSelected(value)
        }

        let isDisabled = props.isDisabled ?? false
        let coordinator = environment.navigationCoordinator
        let column = isDetailLink ? environment.leadingColumn.flatMap { $0.detail === coordinator ? $0 : nil } : nil
        let selectInList = environment.listSelectValue
        let linkTarget = target
        let source = node.nodeID
        if case .destination(let build) = target { coordinator?.updateDestination(from: source, build: build) }

        let action: (@MainActor () -> Void)? = if isDisabled {
            nil
        } else {
            {
                switch linkTarget {
                case .activation(let isActive): isActive.wrappedValue = true
                case .destination(let build):
                    let push = { @MainActor in coordinator?.pushDestination(from: source, build: build) ?? () }
                    if let column { column.link(push) } else { push() }
                case .value(let value, let pushValue):
                    // In a List(selection:) (e.g. a NavigationSplitView sidebar) the value is the
                    // row's selection, as in SwiftUI; elsewhere it is pushed onto the stack.
                    if let value, let selectInList, selectInList(value) { return }
                    guard let coordinator else { return }
                    if let column { column.link { pushValue(coordinator) } } else { pushValue(coordinator) }
                }
            }
        }

        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .navigationLink, properties: props),
            action: action
        )

        if let label {
            let childID = node.identity.appending(.slot(0))
            let childNode = reconciler.reconcile(
                view: label,
                existing: node.childrenByIdentity[childID],
                identity: childID,
                environment: environment,
                modifiers: ModifierContext(),
                parent: node
            )
            reconciler.attachChildren([childNode], to: node)
        }
    }
}

// MARK: - .navigationDestination Modifiers

public struct NavigationDestinationForTypeView<Content: View, Data: Hashable, Destination: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    let content: Content
    let dataType: Data.Type
    let destination: @MainActor (Data) -> Destination

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        let builder = destination
        environment.navigationCoordinator?.registerDestination(for: dataType) { value in
            AnyView(builder(value))
        }

        let childID = node.identity.appending(.slot(0))
        let childNode = reconciler.reconcile(
            view: content,
            existing: node.childrenByIdentity[childID],
            identity: childID,
            environment: environment,
            modifiers: modifiers,
            parent: node
        )
        reconciler.replaceChildren(of: node, with: [childNode])
    }
}

public struct NavigationDestinationPresentedView<Content: View, Destination: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    let content: Content
    let isPresented: Binding<Bool>
    let destination: @MainActor () -> Destination

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        let isShown = isPresented.wrappedValue
        if let coordinator = environment.navigationCoordinator {
            let source = node.nodeID, binding = isPresented, destination = destination
            let build = { @MainActor in AnyView(destination()) }
            switch (isShown, coordinator.hasPage(from: source)) {
            case (true, false):
                let push = { @MainActor in
                    coordinator.pushDestination(from: source, build: build) { binding.wrappedValue = false }
                }
                if let column = environment.leadingColumn, column.detail === coordinator { column.link(push) } else { push() }
            case (true, true): coordinator.updateDestination(from: source, build: build)
            case (false, true): coordinator.remove(from: source)
            case (false, false): break
            }
        }
        // Outside a stack there is nothing to push it on: it is shown in place.
        if isShown, environment.navigationCoordinator == nil {
            var destEnv = environment
            let binding = isPresented
            destEnv.dismiss = DismissAction {
                binding.wrappedValue = false
            }
            let destID = node.identity.appending(.slot(1))
            let destNode = reconciler.reconcile(
                view: reconciler.tracked(node) { destination() },
                existing: node.childrenByIdentity[destID],
                identity: destID,
                environment: destEnv,
                modifiers: modifiers,
                parent: node
            )
            reconciler.replaceChildren(of: node, with: [destNode])
        } else {
            let childID = node.identity.appending(.slot(0))
            let childNode = reconciler.reconcile(
                view: content,
                existing: node.childrenByIdentity[childID],
                identity: childID,
                environment: environment,
                modifiers: modifiers,
                parent: node
            )
            reconciler.replaceChildren(of: node, with: [childNode])
        }
    }
}

public extension View {
    func navigationDestination<D: Hashable, C: View>(
        for data: D.Type,
        @ViewBuilder destination: @escaping @MainActor (D) -> C
    ) -> NavigationDestinationForTypeView<Self, D, C> {
        NavigationDestinationForTypeView(content: self, dataType: data, destination: destination)
    }

    func navigationDestination<V: View>(
        isPresented: Binding<Bool>,
        @ViewBuilder destination: @escaping @MainActor () -> V
    ) -> NavigationDestinationPresentedView<Self, V> {
        NavigationDestinationPresentedView(
            content: self,
            isPresented: isPresented,
            destination: destination
        )
    }
}
