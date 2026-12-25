// Desktop-first navigation, split panes, inspector panels, two-way .searchable,
// .refreshable, .swipeActions, and view-based .background.

// MARK: - 2-Column & 3-Column NavigationSplitView + Visibility

public enum NavigationSplitViewVisibility: String, Equatable, Hashable, Sendable, Codable {
    case automatic
    case all
    case doubleColumn
    case detailOnly
}

public enum NavigationSplitViewColumn: String, Equatable, Hashable, Sendable {
    case sidebar
    case content
    case detail
}

/// What a leading column of a `NavigationSplitView` tells the columns after it.
@MainActor
struct _LeadingColumn: _ComparedInput {
    func isSameInput(as other: Self) -> Bool {
        column == other.column && controller === other.controller && detail === other.detail
    }

    let column: NavigationSplitViewColumn
    weak var controller: TepSidebarController?
    weak var detail: NavigationCoordinator?

    /// The next column is the one to see in a narrow window.
    func advance() {
        guard let controller else { return }
        controller.compactColumn = column == .sidebar && controller.hasMiddleColumn ? .content : .detail
    }

    /// The `List` was made, or its selection changed. `clear` gives the selection up.
    func select(_ count: Int, isNew: Bool, clear: @escaping @MainActor () -> Void) {
        controller?.clearSelection[column] = clear
        if isNew {
            // What is selected at the start shows at the start, unless the app names a column.
            guard let controller, !controller.hasMounted, controller.compactBinding == nil,
                  controller.compactColumn == column else { return }
            if count == 1 { advance() }
            return
        }
        detail?.popToRoot()
        if count == 1 { advance() } else if count == 0 { controller?.compactColumn = column }
    }

    /// A link pushes onto the detail, in place of what it showed.
    func link(_ push: @MainActor () -> Void) {
        detail?.popToRoot()
        push()
        controller?.compactColumn = .detail
        detail?.onLastPop = { [weak controller, column] in controller?.compactColumn = column }
    }
}

/// Live sidebar controller bridging `NavigationSplitView`, `SidebarCommands`,
/// and `UISplitViewController` / `NSSplitViewController` compatibility shims.
@MainActor
public final class TepSidebarController {
    weak var reconciler: Reconciler?
    weak var node: ViewNode?
    var visibilityBinding: Binding<NavigationSplitViewVisibility>?
    var hasMiddleColumn = false
    var hasMounted = false
    var compactBinding: Binding<NavigationSplitViewColumn>?
    private var compactState = NavigationSplitViewColumn.sidebar
    var clearSelection: [NavigationSplitViewColumn: @MainActor () -> Void] = [:]
    /// The column that shows where there is room for one.
    var compactColumn: NavigationSplitViewColumn {
        get { compactBinding?.wrappedValue ?? compactState }
        set {
            guard newValue != compactColumn else { return }
            compactState = newValue
            compactBinding?.wrappedValue = newValue
            if hasMounted { node?.markDirty() }
        }
    }

    /// Back, in a narrow window. What was selected there no longer is, so that it can be again.
    func goBack() {
        let column: NavigationSplitViewColumn = compactColumn == .detail && hasMiddleColumn ? .content : .sidebar
        compactColumn = column
        clearSelection[column]?()
    }

    public private(set) var overrideVisibility: NavigationSplitViewVisibility?
    public var sidebarWidth: Double? {
        didSet { scheduleReconcile() }
    }
    public var minimumSidebarWidth: Double? {
        didSet { scheduleReconcile() }
    }
    public var maximumSidebarWidth: Double? {
        didSet { scheduleReconcile() }
    }

    public init() {}

    public var currentVisibility: NavigationSplitViewVisibility {
        if let binding = visibilityBinding {
            return binding.wrappedValue
        }
        return overrideVisibility ?? .automatic
    }

    public var resolvedSidebarWidth: Double? {
        guard var width = sidebarWidth else { return nil }
        if let minW = minimumSidebarWidth { width = max(width, minW) }
        if let maxW = maximumSidebarWidth { width = min(width, maxW) }
        return width
    }

    public func setVisibility(_ visibility: NavigationSplitViewVisibility) {
        if let binding = visibilityBinding {
            binding.wrappedValue = visibility
        } else {
            overrideVisibility = visibility
        }
        scheduleReconcile()
    }

    public func toggleSidebar() {
        let next: NavigationSplitViewVisibility = currentVisibility == .detailOnly ? .all : .detailOnly
        setVisibility(next)
    }

    func scheduleReconcile() {
        if let node {
            node.markDirty()
            reconciler?.flushIfNeeded()
        }
    }
}

/// Tracks mounted `NavigationSplitView` sidebar controllers so `SidebarCommands`
/// (`View -> Toggle Sidebar`) and `UI/NSSplitViewController` shims drive the live split view.
@MainActor
public final class TepSidebarRegistry {
    public static let shared = TepSidebarRegistry()

    private struct Entry {
        weak var controller: TepSidebarController?
    }

    private var entries: [Entry] = []

    private init() {}

    public var activeController: TepSidebarController? {
        entries.removeAll { $0.controller == nil }
        return entries.last?.controller
    }

    public func register(_ controller: TepSidebarController) {
        entries.removeAll { $0.controller == nil || $0.controller === controller }
        entries.append(Entry(controller: controller))
    }

    public func unregister(_ controller: TepSidebarController) {
        entries.removeAll { $0.controller == nil || $0.controller === controller }
    }

    @discardableResult
    public func toggleSidebar() -> Bool {
        guard let active = activeController else { return false }
        active.toggleSidebar()
        return true
    }

    public func reset() {
        entries.removeAll()
    }
}

public struct NavigationSplitView<Sidebar: View, Content: View, Detail: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    private let columnVisibility: Binding<NavigationSplitViewVisibility>?
    private let hasMiddleColumn: Bool
    private var compactColumn: Binding<NavigationSplitViewColumn>?
    nonisolated(unsafe) public let sidebar: Sidebar
    nonisolated(unsafe) public let content: Content
    nonisolated(unsafe) public let detail: Detail

    nonisolated public init(
        @ViewBuilder sidebar: () -> Sidebar,
        @ViewBuilder detail: () -> Detail
    ) where Content == EmptyView {
        self.columnVisibility = nil
        self.hasMiddleColumn = false
        self.sidebar = sidebar()
        self.content = EmptyView()
        self.detail = detail()
    }

    nonisolated public init(
        columnVisibility: Binding<NavigationSplitViewVisibility>,
        @ViewBuilder sidebar: () -> Sidebar,
        @ViewBuilder detail: () -> Detail
    ) where Content == EmptyView {
        self.columnVisibility = columnVisibility
        self.hasMiddleColumn = false
        self.sidebar = sidebar()
        self.content = EmptyView()
        self.detail = detail()
    }

    nonisolated public init(
        @ViewBuilder sidebar: () -> Sidebar,
        @ViewBuilder content: () -> Content,
        @ViewBuilder detail: () -> Detail
    ) {
        self.columnVisibility = nil
        self.hasMiddleColumn = true
        self.sidebar = sidebar()
        self.content = content()
        self.detail = detail()
    }

    nonisolated public init(
        columnVisibility: Binding<NavigationSplitViewVisibility>,
        @ViewBuilder sidebar: () -> Sidebar,
        @ViewBuilder content: () -> Content,
        @ViewBuilder detail: () -> Detail
    ) {
        self.columnVisibility = columnVisibility
        self.hasMiddleColumn = true
        self.sidebar = sidebar()
        self.content = content()
        self.detail = detail()
    }

    nonisolated public init(
        columnVisibility: Binding<NavigationSplitViewVisibility>,
        preferredCompactColumn: Binding<NavigationSplitViewColumn>,
        @ViewBuilder sidebar: () -> Sidebar,
        @ViewBuilder detail: () -> Detail
    ) where Content == EmptyView {
        self.compactColumn = preferredCompactColumn
        self.columnVisibility = columnVisibility
        self.hasMiddleColumn = false
        self.sidebar = sidebar()
        self.content = EmptyView()
        self.detail = detail()
    }

    nonisolated public init(
        columnVisibility: Binding<NavigationSplitViewVisibility>,
        preferredCompactColumn: Binding<NavigationSplitViewColumn>,
        @ViewBuilder sidebar: () -> Sidebar,
        @ViewBuilder content: () -> Content,
        @ViewBuilder detail: () -> Detail
    ) {
        self.compactColumn = preferredCompactColumn
        self.columnVisibility = columnVisibility
        self.hasMiddleColumn = true
        self.sidebar = sidebar()
        self.content = content()
        self.detail = detail()
    }

    nonisolated public init(
        preferredCompactColumn: Binding<NavigationSplitViewColumn>,
        @ViewBuilder sidebar: () -> Sidebar,
        @ViewBuilder detail: () -> Detail
    ) where Content == EmptyView {
        self.compactColumn = preferredCompactColumn
        self.columnVisibility = nil
        self.hasMiddleColumn = false
        self.sidebar = sidebar()
        self.content = EmptyView()
        self.detail = detail()
    }

    nonisolated public init(
        preferredCompactColumn: Binding<NavigationSplitViewColumn>,
        @ViewBuilder sidebar: () -> Sidebar,
        @ViewBuilder content: () -> Content,
        @ViewBuilder detail: () -> Detail
    ) {
        self.compactColumn = preferredCompactColumn
        self.columnVisibility = nil
        self.hasMiddleColumn = true
        self.sidebar = sidebar()
        self.content = content()
        self.detail = detail()
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        let controller: TepSidebarController
        if let existing = node.stateBackings[90] as? TepSidebarController {
            controller = existing
        } else {
            let created = TepSidebarController()
            node.stateBackings[90] = created
            node.cleanupActions.append { [weak created] in
                if let created {
                    TepSidebarRegistry.shared.unregister(created)
                }
            }
            controller = created
        }
        controller.reconciler = reconciler
        controller.node = node
        controller.visibilityBinding = columnVisibility
        controller.compactBinding = compactColumn
        controller.hasMiddleColumn = hasMiddleColumn
        defer { controller.hasMounted = true }
        let goBack: @MainActor () -> Void = { [weak controller] in controller?.goBack() }
        TepSidebarRegistry.shared.register(controller)

        let visibility = controller.currentVisibility
        var props = WidgetProperties()
        props.columnVisibility = visibility.rawValue
        if let width = controller.resolvedSidebarWidth {
            props.sidebarWidth = width
        }
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .navigationSplitView, properties: props),
            action: goBack
        )

        var children: [ViewNode] = []

        let showSidebar: Bool
        let showContent: Bool
        switch visibility {
        case .detailOnly:
            showSidebar = false
            showContent = false
        case .doubleColumn:
            showSidebar = !hasMiddleColumn
            showContent = hasMiddleColumn
        case .all, .automatic:
            showSidebar = true
            showContent = hasMiddleColumn
        }

        // Links in the detail push onto it; a link or a new selection in a leading column starts it over.
        let coordinator = node.stateBackings[91] as? NavigationCoordinator ?? NavigationCoordinator()
        node.stateBackings[91] = coordinator
        var leadingEnvironment = environment
        leadingEnvironment.navigationCoordinator = coordinator
        func leading(_ column: NavigationSplitViewColumn) -> EnvironmentValues {
            var environment = leadingEnvironment
            environment.leadingColumn = _LeadingColumn(column: column, controller: controller, detail: coordinator)
            environment.selectingColumn = environment.leadingColumn
            return environment
        }

        if showSidebar {
            let sidebarID = node.identity.appending(.slot(0))
            let sidebarNode = reconciler.reconcile(
                view: sidebar,
                existing: node.childrenByIdentity[sidebarID],
                identity: sidebarID,
                environment: leading(.sidebar),
                modifiers: ModifierContext(),
                parent: node
            )
            children.append(sidebarNode)
            if props.sidebarWidth == nil, let childWidth = Self.firstSidebarWidth(in: sidebarNode) {
                props.sidebarWidth = childWidth
                _ = reconciler.upsertWidget(
                    on: node,
                    descriptor: WidgetDescriptor(kind: .navigationSplitView, properties: props),
                    action: goBack
                )
            }
        }

        if showContent {
            let contentID = node.identity.appending(.slot(1))
            let contentNode = reconciler.reconcile(
                view: content,
                existing: node.childrenByIdentity[contentID],
                identity: contentID,
                environment: leading(.content),
                modifiers: ModifierContext(),
                parent: node
            )
            children.append(contentNode)
            props.contentColumnWidth = Self.firstSidebarWidth(in: contentNode)
        }

        let shown = (showSidebar ? [NavigationSplitViewColumn.sidebar] : []) + (showContent ? [.content] : []) + [.detail]
        props.compactColumn = shown.firstIndex(of: controller.compactColumn) ?? 0
        // Hosts can't tell two children apart (sidebar + detail, or content + detail) without this.
        props.splitColumns = ((showSidebar ? ["sidebar"] : []) + (showContent ? ["content"] : []) + ["detail"])
            .joined(separator: "+")
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .navigationSplitView, properties: props),
            action: goBack
        )

        let detailID = node.identity.appending(.slot(2))
        let detailNode = reconciler.reconcile(
            view: _ColumnNavigation(content: detail, coordinator: coordinator),
            existing: node.childrenByIdentity[detailID],
            identity: detailID,
            environment: environment,
            modifiers: ModifierContext(),
            parent: node
        )
        children.append(detailNode)

        reconciler.attachChildren(children, to: node)

        node.reevaluateSelf = { [weak reconciler, weak node] in
            guard let reconciler, let node else { return }
            self._reconcile(
                into: node,
                reconciler: reconciler,
                environment: node.environment,
                modifiers: modifiers
            )
            reconciler.propagateChildAttachmentUpward(from: node)
        }
    }

    private static func firstSidebarWidth(in node: ViewNode) -> Double? {
        if let w = node.lastDescriptor?.properties.sidebarWidth {
            return w
        }
        for child in node.children {
            if let w = firstSidebarWidth(in: child) {
                return w
            }
        }
        return nil
    }
}

// MARK: - Resizable Desktop Split Panes (HSplitView / VSplitView)

public struct HSplitView<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated(unsafe) public let content: Content

    nonisolated public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .hSplitView, properties: props)
        )
        let childID = node.identity.appending(.slot(0))
        let childNode = reconciler.reconcile(
            view: content,
            existing: node.childrenByIdentity[childID],
            identity: childID,
            environment: environment,
            modifiers: ModifierContext(),
            parent: node
        )
        reconciler.attachChildren([childNode], to: node)
    }
}

public struct VSplitView<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated(unsafe) public let content: Content

    nonisolated public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .vSplitView, properties: props)
        )
        let childID = node.identity.appending(.slot(0))
        let childNode = reconciler.reconcile(
            view: content,
            existing: node.childrenByIdentity[childID],
            identity: childID,
            environment: environment,
            modifiers: ModifierContext(),
            parent: node
        )
        reconciler.attachChildren([childNode], to: node)
    }
}

// MARK: - Inspector Side Panel (.inspector)

public struct InspectorPresentationView<Content: View, InspectorContent: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated(unsafe) let content: Content
    let isPresented: Binding<Bool>
    let inspectorContent: @MainActor () -> InspectorContent

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        let nowPresented = isPresented.wrappedValue
        var props = WidgetProperties()
        props.isPresented = nowPresented
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .inspector, properties: props)
        )

        var children: [ViewNode] = []
        let baseID = node.identity.appending(.slot(0))
        let baseNode = reconciler.reconcile(
            view: content,
            existing: node.childrenByIdentity[baseID],
            identity: baseID,
            environment: environment,
            modifiers: ModifierContext(),
            parent: node
        )
        children.append(baseNode)

        if nowPresented {
            var inspectorEnv = environment
            let binding = isPresented
            inspectorEnv.dismiss = DismissAction {
                binding.wrappedValue = false
            }
            let panelID = node.identity.appending(.slot(1))
            let panelNode = reconciler.reconcile(
                view: inspectorContent(),
                existing: node.childrenByIdentity[panelID],
                identity: panelID,
                environment: inspectorEnv,
                modifiers: ModifierContext(),
                parent: node
            )
            children.append(panelNode)
        }

        reconciler.attachChildren(children, to: node)
    }
}

// MARK: - Interactive Two-Way .searchable

public struct SearchableModifierView<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated(unsafe) let content: Content
    let text: Binding<String>
    let prompt: String
    var isPresented: Binding<Bool>?
    /// The tokens in the search, and those to choose from.
    var tokens: AnyView?
    var suggestedTokens: _SearchSuggestions?

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var barProps = WidgetProperties()
        barProps.text = text.wrappedValue
        barProps.placeholder = prompt
        barProps.searchText = text.wrappedValue
        barProps.searchPrompt = prompt
        modifiers.applying(to: &barProps, environment: environment)

        let binding = text
        if let selection = environment.searchSelection { barProps.textSelection = _selectionLink(selection, text: text) }
        if environment.searchToolbarBehavior == .minimize { barProps.isSearchMinimized = true }
        let suggestions = suggestedTokens?.with(environment.searchSuggestions) ?? environment.searchSuggestions
        let suggesting = node.stateBackings[90] as? StateBacking<_SearchSuggesting> ?? StateBacking(initialValue: _SearchSuggesting())
        node.stateBackings[90] = suggesting
        let shown = suggesting.value
        shown.changed = { [weak node] in node?.markDirty() }
        var focusChanged = modifiers.focusChanged
        let presenting = node.stateBackings[93] as? StateBacking<_SearchPresenting> ?? StateBacking(initialValue: _SearchPresenting())
        node.stateBackings[93] = presenting
        let presentation = presenting.value
        presentation.follow(isPresented, text: text)
        if let focus = environment.searchFocus {
            barProps.isFocused = focus.isFocused
            focusChanged = focus.changed
        } else {
            #if os(Windows)
            // Its field takes the focus back with each update while this is true, also from a suggestion that is
            // clicked. So it is only told what the app asked for.
            if isPresented != nil { barProps.isFocused = presentation.hasFocus }
            #else
            barProps.isFocused = presentation.hasFocus
            #endif
        }
        let ownFocusChanged = focusChanged
        focusChanged = { [weak node, isPresented] isFocused in
            if presentation.fieldChangedFocus(isFocused, isPresented, text: binding) { node?.markDirty() }
            ownFocusChanged?(isFocused)
        }
        let scopes = environment.searchScopes
        let choosing = node.stateBackings[91] as? StateBacking<_SearchSuggesting> ?? StateBacking(initialValue: _SearchSuggesting())
        node.stateBackings[91] = choosing
        let inUse = choosing.value
        inUse.changed = { [weak node] in node?.markDirty() }
        if scopes != nil {
            let own = focusChanged
            focusChanged = { isFocused in
                if isFocused { inUse.set(true) } else { inUse.fieldLostFocus() }
                own?(isFocused)
            }
        }
        if suggestions != nil {
            let own = focusChanged
            focusChanged = { isFocused in
                if isFocused { shown.set(true) } else { shown.fieldLostFocus() }
                own?(isFocused)
            }
        }
        let activation = node.stateBackings[92] as? StateBacking<_SearchActivation> ?? StateBacking(initialValue: _SearchActivation())
        node.stateBackings[92] = activation
        let activated = activation.value
        if activated.wantsFocus(for: environment.searchActivation) {
            barProps.isFocused = true
            let own = focusChanged
            focusChanged = { [weak node] isFocused in
                if !isFocused, activated.end() { node?.markDirty() }
                own?(isFocused)
            }
        }
        var submit = environment.submitAction(for: .search)
        if suggestions != nil {
            let own = submit
            submit = {
                shown.set(false) // what is found is under them
                own?()
            }
        }
        if scopes != nil { inUse.follow(barProps, after: node.lastDescriptor) }
        if suggestions != nil { shown.follow(barProps, after: node.lastDescriptor) }
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .searchBar, properties: barProps),
            action: submit,
            textChanged: { newQuery in
                if suggestions != nil, newQuery != binding.wrappedValue { shown.set(true) }
                binding.wrappedValue = newQuery
            },
            focusChanged: focusChanged
        )

        var childMods = ModifierContext()
        childMods.searchText = text.wrappedValue
        childMods.searchPrompt = prompt

        var childEnv = environment
        childEnv.isSearching = presentation.hasFocus == true || isPresented?.wrappedValue == true || !text.wrappedValue.isEmpty
        let endFocus = environment.searchFocus?.changed
        let dismissible = node.stateBackings[111] as? _DismissibleSearch ?? _DismissibleSearch()
        node.stateBackings[111] = dismissible
        dismissible.dismiss = { [weak node, isPresented] in
            binding.wrappedValue = ""
            endFocus?(false)
            if presentation.end(isPresented) { node?.markDirty() }
        }
        childEnv.dismissSearch = DismissSearchAction(dismissible)
        childEnv.searchSuggestions = nil
        childEnv.searchFocus = nil
        childEnv.searchSelection = nil
        childEnv.searchToolbarBehavior = .automatic
        childEnv.searchActivation = nil
        childEnv.searchScopes = nil

        var children: [ViewNode] = []
        if let tokens {
            let id = node.identity.appending(.slot(3))
            children.append(reconciler.reconcile(
                view: tokens, existing: node.childrenByIdentity[id], identity: id,
                environment: childEnv, modifiers: ModifierContext(), parent: node
            ))
        }
        if let scopes, !text.wrappedValue.isEmpty || (inUse.isShown && !scopes.activation.needsText) {
            let id = node.identity.appending(.slot(2))
            children.append(reconciler.reconcile(
                view: scopes.picker.padding(.horizontal, 12).padding(.vertical, 6),
                existing: node.childrenByIdentity[id], identity: id,
                environment: childEnv, modifiers: ModifierContext(), parent: node
            ))
        }
        if let suggestions, shown.isShown, !suggestions.isEmpty {
            var suggestionsEnvironment = childEnv
            suggestionsEnvironment.completeSearch = { [submit] completion in
                binding.wrappedValue = completion
                submit?() // choosing one starts the search, as Return does
            }
            let id = node.identity.appending(.slot(1))
            let list = VStack(alignment: .leading, spacing: 12) { suggestions.views }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(BackgroundStyle(level: 2))
            let suggestionsNode = reconciler.reconcile(
                view: list, existing: node.childrenByIdentity[id], identity: id,
                environment: suggestionsEnvironment, modifiers: ModifierContext(), parent: node
            )
            children.append(suggestionsNode)
        }

        let childID = node.identity.appending(.slot(0))
        let childNode = reconciler.reconcile(
            view: content,
            existing: node.childrenByIdentity[childID],
            identity: childID,
            environment: childEnv,
            modifiers: childMods,
            parent: node
        )
        #if os(Windows)
        children.insert(childNode, at: 0) // the last is drawn over the others there
        #else
        children.append(childNode)
        #endif
        reconciler.attachChildren(children, to: node)
    }
}

// MARK: - .refreshable, .swipeActions, and View-Based .background

public enum HorizontalEdge: String, Equatable, Hashable, Sendable {
    case leading
    case trailing
}

public struct RefreshableModifierView<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated(unsafe) let content: Content
    let action: @MainActor () async -> Void

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.title = "Refresh"
        props.gestureKind = "refresh"
        modifiers.applying(to: &props, environment: environment)

        let refreshAction = action
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .group, properties: props),
            action: {
                Task { @MainActor in
                    await refreshAction()
                }
            }
        )

        let childID = node.identity.appending(.slot(0))
        let childNode = reconciler.reconcile(
            view: content,
            existing: node.childrenByIdentity[childID],
            identity: childID,
            environment: environment,
            modifiers: ModifierContext(),
            parent: node
        )
        reconciler.attachChildren([childNode], to: node)
    }
}

public struct SwipeActionsModifierView<Content: View, Actions: View>: _BuiltinView, _SelectionEntryProvider {
    public typealias Body = Never
    public var body: Never { fatalError() }

    let content: Content
    let edge: HorizontalEdge
    let allowsFullSwipe: Bool
    let actions: Actions

    func _collectSelectionEntries() -> [_SelectionEntry] {
        _extractEntries(from: content)
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.subtitle = edge.rawValue
        props.isOn = allowsFullSwipe
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .swipeActions, properties: props)
        )

        let baseID = node.identity.appending(.slot(0))
        let baseNode = reconciler.reconcile(
            view: content,
            existing: node.childrenByIdentity[baseID],
            identity: baseID,
            environment: environment,
            modifiers: ModifierContext(),
            parent: node
        )
        let actionsID = node.identity.appending(.slot(1))
        let actionsNode = reconciler.reconcile(
            view: actions,
            existing: node.childrenByIdentity[actionsID],
            identity: actionsID,
            environment: environment,
            modifiers: ModifierContext(),
            parent: node
        )
        reconciler.attachChildren([baseNode, actionsNode], to: node)
    }
}

public struct BackgroundModifierView<Content: View, BackgroundContent: View>: View {
    let content: Content
    let alignment: Alignment
    let backgroundContent: BackgroundContent

    public var body: some View {
        if alignment.isCustom {
            _GuidedLayer(base: content, layer: backgroundContent, alignment: alignment, isBehind: true)
        } else {
            ZStack(alignment: alignment, sizedBy: "last") {
                backgroundContent
                content
            }
        }
    }
}

public extension View {
    func inspector<InspectorContent: View>(
        isPresented: Binding<Bool>,
        @ViewBuilder content: @escaping @MainActor () -> InspectorContent
    ) -> InspectorPresentationView<Self, InspectorContent> {
        InspectorPresentationView(
            content: self,
            isPresented: isPresented,
            inspectorContent: content
        )
    }

    func refreshable(
        action: @escaping @MainActor () async -> Void
    ) -> RefreshableModifierView<Self> {
        RefreshableModifierView(content: self, action: action)
    }

    func swipeActions<T: View>(
        edge: HorizontalEdge = .trailing,
        allowsFullSwipe: Bool = true,
        @ViewBuilder content: () -> T
    ) -> SwipeActionsModifierView<Self, T> {
        SwipeActionsModifierView(
            content: self,
            edge: edge,
            allowsFullSwipe: allowsFullSwipe,
            actions: content()
        )
    }

    func background<V: View>(
        alignment: Alignment = .center,
        @ViewBuilder content: () -> V
    ) -> BackgroundModifierView<Self, V> {
        BackgroundModifierView(content: self, alignment: alignment, backgroundContent: content())
    }
}
