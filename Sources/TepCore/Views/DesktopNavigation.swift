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

public struct NavigationSplitViewStyleDescriptor: Equatable, Hashable, Sendable {
    public let name: String
    public static let automatic = NavigationSplitViewStyleDescriptor(name: "automatic")
    public static let balanced = NavigationSplitViewStyleDescriptor(name: "balanced")
    public static let prominentDetail = NavigationSplitViewStyleDescriptor(name: "prominentDetail")
}

public struct NavigationSplitView<Sidebar: View, Content: View, Detail: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    private let columnVisibility: Binding<NavigationSplitViewVisibility>?
    private let hasMiddleColumn: Bool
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
        _ = preferredCompactColumn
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
        _ = preferredCompactColumn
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
        _ = preferredCompactColumn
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
        _ = preferredCompactColumn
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
        let visibility = columnVisibility?.wrappedValue ?? .automatic
        var props = WidgetProperties()
        props.columnVisibility = visibility.rawValue
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .navigationSplitView, properties: props)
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

        if showSidebar {
            let sidebarID = node.identity.appending(.slot(0))
            let sidebarNode = reconciler.reconcile(
                view: sidebar,
                existing: node.childrenByIdentity[sidebarID],
                identity: sidebarID,
                environment: environment,
                modifiers: ModifierContext(),
                parent: node
            )
            children.append(sidebarNode)
        }

        if showContent {
            let contentID = node.identity.appending(.slot(1))
            let contentNode = reconciler.reconcile(
                view: content,
                existing: node.childrenByIdentity[contentID],
                identity: contentID,
                environment: environment,
                modifiers: ModifierContext(),
                parent: node
            )
            children.append(contentNode)
        }

        let detailID = node.identity.appending(.slot(2))
        let detailNode = reconciler.reconcile(
            view: detail,
            existing: node.childrenByIdentity[detailID],
            identity: detailID,
            environment: environment,
            modifiers: ModifierContext(),
            parent: node
        )
        children.append(detailNode)

        reconciler.attachChildren(children, to: node)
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
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .searchBar, properties: barProps),
            textChanged: { newQuery in
                binding.wrappedValue = newQuery
            }
        )

        var childMods = ModifierContext()
        childMods.searchText = text.wrappedValue
        childMods.searchPrompt = prompt

        var childEnv = environment
        childEnv.isSearching = !text.wrappedValue.isEmpty
        childEnv.dismissSearch = DismissSearchAction {
            binding.wrappedValue = ""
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
        reconciler.attachChildren([childNode], to: node)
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
        ZStack(alignment: alignment) {
            backgroundContent
            content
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

    func searchable(
        text: Binding<String>,
        placement: SearchFieldPlacement = .automatic,
        prompt: String = "Search"
    ) -> SearchableModifierView<Self> {
        _ = placement
        return SearchableModifierView(content: self, text: text, prompt: prompt)
    }

    func searchable(
        text: Binding<String>,
        placement: SearchFieldPlacement = .automatic,
        prompt: Text
    ) -> SearchableModifierView<Self> {
        _ = placement
        return SearchableModifierView(content: self, text: text, prompt: prompt.content)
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

    func navigationSplitViewStyle(_ style: NavigationSplitViewStyleDescriptor) -> Self {
        _ = style
        return self
    }
}
