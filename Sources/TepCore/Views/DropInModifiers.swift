// Drop-in SwiftUI baseline modifiers: styles, .task structured concurrency, .toolbar,
// .searchable, .overlay, .clipShape, typography helpers, and graceful degradation stubs.

// MARK: - Control Style Descriptors (SwiftUI Dot-Syntax Compatible)

public struct ButtonStyleDescriptor: Equatable, Hashable, Sendable {
    public let name: String
    public static let automatic = ButtonStyleDescriptor(name: "automatic")
    public static let bordered = ButtonStyleDescriptor(name: "bordered")
    public static let borderedProminent = ButtonStyleDescriptor(name: "borderedProminent")
    public static let borderless = ButtonStyleDescriptor(name: "borderless")
    public static let plain = ButtonStyleDescriptor(name: "plain")
    public static let glass = ButtonStyleDescriptor(name: "glass")
    public static let glassProminent = ButtonStyleDescriptor(name: "glassProminent")
}

public struct TextFieldStyleDescriptor: Equatable, Hashable, Sendable {
    public let name: String
    public static let automatic = TextFieldStyleDescriptor(name: "automatic")
    public static let plain = TextFieldStyleDescriptor(name: "plain")
    public static let roundedBorder = TextFieldStyleDescriptor(name: "roundedBorder")
}

public struct PickerStyleDescriptor: Equatable, Hashable, Sendable {
    public let name: String
    public static let automatic = PickerStyleDescriptor(name: "automatic")
    public static let menu = PickerStyleDescriptor(name: "menu")
    public static let segmented = PickerStyleDescriptor(name: "segmented")
    public static let inline = PickerStyleDescriptor(name: "inline")
    public static let wheel = PickerStyleDescriptor(name: "wheel")
}

public struct ListStyleDescriptor: Equatable, Hashable, Sendable {
    public let name: String
    public static let automatic = ListStyleDescriptor(name: "automatic")
    public static let plain = ListStyleDescriptor(name: "plain")
    public static let inset = ListStyleDescriptor(name: "inset")
    public static let insetGrouped = ListStyleDescriptor(name: "insetGrouped")
    public static let grouped = ListStyleDescriptor(name: "grouped")
    public static let sidebar = ListStyleDescriptor(name: "sidebar")
    public static let bordered = ListStyleDescriptor(name: "bordered")
    public static func inset(alternatesRowBackgrounds: Bool) -> ListStyleDescriptor {
        ListStyleDescriptor(name: "inset", alternatesRows: alternatesRowBackgrounds)
    }
    public static func bordered(alternatesRowBackgrounds: Bool) -> ListStyleDescriptor {
        ListStyleDescriptor(name: "bordered", alternatesRows: alternatesRowBackgrounds)
    }

    var alternatesRows: Bool?

    init(name: String, alternatesRows: Bool? = nil) {
        self.name = name
        self.alternatesRows = alternatesRows
    }
}

/// Legacy SwiftUI `ListStyle` constructor helpers (`.listStyle(PlainListStyle())`, etc.).
nonisolated public func DefaultListStyle() -> ListStyleDescriptor { .automatic }
nonisolated public func PlainListStyle() -> ListStyleDescriptor { .plain }
nonisolated public func InsetListStyle() -> ListStyleDescriptor { .inset }
nonisolated public func InsetGroupedListStyle() -> ListStyleDescriptor { .insetGrouped }
nonisolated public func GroupedListStyle() -> ListStyleDescriptor { .grouped }
nonisolated public func SidebarListStyle() -> ListStyleDescriptor { .sidebar }
nonisolated public func BorderedListStyle() -> ListStyleDescriptor { .bordered }

// MARK: - TabViewStyle (SwiftUI Drop-In + Adaptive Presentation)

public protocol TabViewStyle: Sendable {
    nonisolated var tabViewStyleName: String { get }
}

public struct DefaultTabViewStyle: TabViewStyle, Equatable, Hashable, Sendable {
    nonisolated public var tabViewStyleName: String { "automatic" }
    nonisolated public init() {}
}

public struct SidebarAdaptableTabViewStyle: TabViewStyle, Equatable, Hashable, Sendable {
    nonisolated public var tabViewStyleName: String { "sidebarAdaptable" }
    nonisolated public init() {}
}

public struct TabBarOnlyTabViewStyle: TabViewStyle, Equatable, Hashable, Sendable {
    nonisolated public var tabViewStyleName: String { "tabBarOnly" }
    nonisolated public init() {}
}

public struct PageTabViewStyle: TabViewStyle, Equatable, Hashable, Sendable {
    public enum IndexDisplayMode: String, Equatable, Hashable, Sendable {
        case automatic
        case always
        case never
    }

    nonisolated public let indexDisplayMode: IndexDisplayMode
    nonisolated public var tabViewStyleName: String { "page" }

    nonisolated public init(indexDisplayMode: IndexDisplayMode = .automatic) {
        self.indexDisplayMode = indexDisplayMode
    }
}

public extension TabViewStyle where Self == DefaultTabViewStyle {
    nonisolated static var automatic: DefaultTabViewStyle { DefaultTabViewStyle() }
}

public extension TabViewStyle where Self == SidebarAdaptableTabViewStyle {
    nonisolated static var sidebarAdaptable: SidebarAdaptableTabViewStyle { SidebarAdaptableTabViewStyle() }
}

public extension TabViewStyle where Self == TabBarOnlyTabViewStyle {
    nonisolated static var tabBarOnly: TabBarOnlyTabViewStyle { TabBarOnlyTabViewStyle() }
}

public extension TabViewStyle where Self == PageTabViewStyle {
    nonisolated static var page: PageTabViewStyle { PageTabViewStyle() }
    nonisolated static func page(indexDisplayMode: PageTabViewStyle.IndexDisplayMode) -> PageTabViewStyle {
        PageTabViewStyle(indexDisplayMode: indexDisplayMode)
    }
}

// MARK: - Animation & Transition Descriptors

public struct AnyTransition: Equatable, Hashable, Sendable {
    public let name: String
    public static let opacity = AnyTransition(name: "opacity")
    public static let slide = AnyTransition(name: "slide")
    public static let scale = AnyTransition(name: "scale")
    public static let identity = AnyTransition(name: "identity")

    var timing: _TransitionTiming?

    nonisolated init(name: String, timing: _TransitionTiming? = nil) {
        self.name = name
        self.timing = timing
    }

    /// Animates the transition with this and not with the animation of the update.
    nonisolated public func animation(_ animation: Animation?) -> AnyTransition {
        AnyTransition(name: name, timing: animation.map { _TransitionTiming(insertion: $0, removal: $0) })
    }
}

// MARK: - ToolbarItem & ToolbarPlacement

public enum ToolbarItemPlacement: String, Equatable, Hashable, Sendable {
    case automatic
    case primaryAction
    case secondaryAction
    case cancellationAction
    case confirmationAction
    case destructiveAction
    case navigation
    case navigationBarLeading
    case navigationBarTrailing
    case principal
    case status
    case bottomBar
    case keyboard

    nonisolated public static let largeTitle: ToolbarItemPlacement = .principal
    nonisolated public static let title: ToolbarItemPlacement = .principal
    nonisolated public static let subtitle: ToolbarItemPlacement = .principal
    nonisolated public static let topBarLeading: ToolbarItemPlacement = .navigationBarLeading
    nonisolated public static let topBarTrailing: ToolbarItemPlacement = .navigationBarTrailing
}

public struct ToolbarItem<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let placement: ToolbarItemPlacement
    nonisolated(unsafe) public let content: Content

    nonisolated public init(placement: ToolbarItemPlacement = .automatic, @ViewBuilder content: () -> Content) {
        self.placement = placement
        self.content = content()
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        _reconcileToolbarItem(placement: placement, content: content, into: node, reconciler: reconciler,
                              environment: environment, modifiers: modifiers)
    }
}

/// A toolbar item is a row of its views tagged with its placement, so a backend can lay the
/// items of a `.toolbar` out in a bar (leading, principal, trailing, bottom) apart from the content.
@MainActor
func _reconcileToolbarItem<Content: View>(
    placement: ToolbarItemPlacement,
    content: Content,
    into node: ViewNode,
    reconciler: Reconciler,
    environment: EnvironmentValues,
    modifiers: ModifierContext
) {
    var tagged = modifiers
    tagged.toolbarPlacement = placement.rawValue
    var props = WidgetProperties()
    props.verticalAlignment = .center
    props.spacing = 8
    tagged.applying(to: &props, environment: environment)
    _ = reconciler.upsertWidget(on: node, descriptor: WidgetDescriptor(kind: .hStack, properties: props))
    let childID = node.identity.appending(.slot(0))
    let child = reconciler.reconcile(
        view: content,
        existing: node.childrenByIdentity[childID],
        identity: childID,
        environment: environment,
        modifiers: ModifierContext(),
        parent: node
    )
    reconciler.attachChildren([child], to: node)
}

public struct ToolbarModifierView<Content: View, ToolbarContent: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    let content: Content
    let toolbarContent: ToolbarContent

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
            descriptor: WidgetDescriptor(kind: .toolbar, properties: props)
        )
        let contentID = node.identity.appending(.slot(0))
        let contentNode = reconciler.reconcile(
            view: content,
            existing: node.childrenByIdentity[contentID],
            identity: contentID,
            environment: environment,
            modifiers: ModifierContext(),
            parent: node
        )
        // Views placed directly in .toolbar { } (not in a ToolbarItem) are .automatic items.
        var barModifiers = ModifierContext()
        barModifiers.toolbarPlacement = ToolbarItemPlacement.automatic.rawValue
        let barID = node.identity.appending(.slot(1))
        let barNode = reconciler.reconcile(
            view: toolbarContent,
            existing: node.childrenByIdentity[barID],
            identity: barID,
            environment: environment,
            modifiers: barModifiers,
            parent: node
        )
        reconciler.attachChildren([contentNode, barNode], to: node)
    }
}

// MARK: - Structured Concurrency .task Modifier

public struct TaskModifierView<Content: View, ID: Equatable>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    let content: Content
    let taskID: ID
    var priority: TaskPriority?
    let action: @MainActor () async -> Void

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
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
        guard !reconciler.isMeasurementProbe, !environment.isPageCovered else { return }

        let sameAsPrevious = node.lastTaskIDEquals?(taskID) ?? false
        if !sameAsPrevious {
            node.activeTask?.cancel()
            let capturedID = taskID
            node.lastTaskID = capturedID
            node.lastTaskIDEquals = { other in
                guard let typed = other as? ID else { return false }
                return typed == capturedID
            }
            let taskAction = action
            node.activeTask = Task(priority: priority) { @MainActor in
                await taskAction()
                PreferencesChangeHub.shared.noticeDirectWrites()
            }
        }
    }
}

// MARK: - Overlay Wrapper

public struct OverlayModifierView<Content: View, OverlayContent: View>: View {
    let content: Content
    let alignment: Alignment
    let overlayContent: OverlayContent

    public var body: some View {
        ZStack(alignment: alignment, sizedBy: "first") {
            content
            overlayContent
        }
    }
}

// MARK: - View Extension Drop-In Modifiers

public extension View {
    func buttonStyle(_ style: ButtonStyleDescriptor) -> ModifierView<Self> {
        ModifierView(content: self) { $0.buttonStyleName = style.name }
    }

    func textFieldStyle(_ style: TextFieldStyleDescriptor) -> ModifierView<Self> {
        ModifierView(content: self) { $0.textFieldStyleName = style.name }
    }

    func pickerStyle(_ style: PickerStyleDescriptor) -> ModifierView<Self> {
        ModifierView(content: self) { $0.pickerStyleName = style.name }
    }

    func listStyle(_ style: ListStyleDescriptor) -> ModifierView<Self> {
        ModifierView(content: self) {
            $0.listStyleName = style.name
            if let alternatesRows = style.alternatesRows { $0.alternatesRows = alternatesRows }
        }
    }

    func tabViewStyle<S: TabViewStyle>(_ style: S) -> ModifierView<Self> {
        ModifierView(content: self) { $0.tabViewStyleName = style.tabViewStyleName }
    }

    /// Sets the default `TabViewStyle` used by descendant `TabView`s whose style is `.automatic`.
    func tepDefaultTabViewStyle<S: TabViewStyle>(_ style: S) -> EnvironmentModifierView<Self> {
        environment(\.defaultTabViewStyle, style.tabViewStyleName)
    }

    func bold(_ isActive: Bool = true) -> ModifierView<Self> {
        ModifierView(content: self) { $0.isBold = isActive }
    }

    func italic(_ isActive: Bool = true) -> ModifierView<Self> {
        ModifierView(content: self) { $0.isItalic = isActive }
    }

    func monospacedDigit() -> some View {
        ModifierView(content: self) { $0.isMonospacedDigit = true }
    }

    func lineLimit(_ number: Int?) -> ModifierView<Self> {
        ModifierView(content: self) { $0.lineLimit = number }
    }

    func lineLimit(_ number: Int, reservesSpace: Bool) -> ModifierView<Self> {
        _ = reservesSpace
        return ModifierView(content: self) { $0.lineLimit = number }
    }

    func lineLimit(_ limit: ClosedRange<Int>) -> ModifierView<Self> {
        ModifierView(content: self) { $0.lineLimit = limit.upperBound }
    }

    func lineLimit(_ limit: PartialRangeFrom<Int>) -> ModifierView<Self> {
        _ = limit
        return ModifierView(content: self) { $0.lineLimit = nil }
    }

    func lineLimit(_ limit: PartialRangeThrough<Int>) -> ModifierView<Self> {
        ModifierView(content: self) { $0.lineLimit = limit.upperBound }
    }

    func multilineTextAlignment(_ alignment: TextAlignment) -> ModifierView<Self> {
        ModifierView(content: self) { $0.textAlignment = alignment }
    }

    func cornerRadius(_ radius: CGFloat) -> ModifierView<Self> {
        ModifierView(content: self) { $0.cornerRadius = Double(radius) }
    }

    func clipShape<S: Shape>(_ shape: S) -> _ClipShapeView<Self, S> {
        _ClipShapeView(content: self, shape: shape)
    }

    func overlay<Overlay: View>(
        alignment: Alignment = .center,
        @ViewBuilder content: () -> Overlay
    ) -> OverlayModifierView<Self, Overlay> {
        OverlayModifierView(content: self, alignment: alignment, overlayContent: content())
    }

    func toolbar<ToolbarContent: View>(
        @ViewBuilder content: () -> ToolbarContent
    ) -> ToolbarModifierView<Self, ToolbarContent> {
        ToolbarModifierView(content: self, toolbarContent: content())
    }

    func task(_ action: @escaping @MainActor () async -> Void) -> TaskModifierView<Self, Int> {
        TaskModifierView(content: self, taskID: 0, action: action)
    }

    func task(priority: TaskPriority, _ action: @escaping @MainActor () async -> Void) -> TaskModifierView<Self, Int> {
        TaskModifierView(content: self, taskID: 0, priority: priority, action: action)
    }

    func task<ID: Equatable>(
        id value: ID,
        priority: TaskPriority,
        _ action: @escaping @MainActor () async -> Void
    ) -> TaskModifierView<Self, ID> {
        TaskModifierView(content: self, taskID: value, priority: priority, action: action)
    }

    func task<ID: Equatable>(
        id value: ID,
        _ action: @escaping @MainActor () async -> Void
    ) -> TaskModifierView<Self, ID> {
        TaskModifierView(content: self, taskID: value, action: action)
    }

    func badge(_ count: Int) -> ModifierView<Self> {
        ModifierView(content: self) { $0.badgeText = count > 0 ? String(count) : nil }
    }

    @_disfavoredOverload
    func badge(_ label: String?) -> ModifierView<Self> {
        ModifierView(content: self) { $0.badgeText = label }
    }

    func badge(_ label: Text?) -> ModifierView<Self> {
        ModifierView(content: self) { $0.badgeText = label?.content }
    }
}
