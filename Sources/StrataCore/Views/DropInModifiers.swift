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
}

public struct ListStyleDescriptor: Equatable, Hashable, Sendable {
    public let name: String
    public static let automatic = ListStyleDescriptor(name: "automatic")
    public static let plain = ListStyleDescriptor(name: "plain")
    public static let inset = ListStyleDescriptor(name: "inset")
    public static let sidebar = ListStyleDescriptor(name: "sidebar")
}

// MARK: - Animation & Transition Descriptors

public struct Animation: Equatable, Hashable, Sendable {
    public let name: String
    public static let `default` = Animation(name: "default")
    public static let easeInOut = Animation(name: "easeInOut")
    public static let easeIn = Animation(name: "easeIn")
    public static let easeOut = Animation(name: "easeOut")
    public static let linear = Animation(name: "linear")
    public static let spring = Animation(name: "spring")
}

public struct AnyTransition: Equatable, Hashable, Sendable {
    public let name: String
    public static let opacity = AnyTransition(name: "opacity")
    public static let slide = AnyTransition(name: "slide")
    public static let scale = AnyTransition(name: "scale")
    public static let identity = AnyTransition(name: "identity")
}

// MARK: - ToolbarItem & ToolbarPlacement

public enum ToolbarItemPlacement: String, Equatable, Hashable, Sendable {
    case automatic
    case primaryAction
    case cancellationAction
    case confirmationAction
    case navigation
    case principal
    case bottomBar
}

public struct ToolbarItem<Content: View>: View {
    public let placement: ToolbarItemPlacement
    public let content: Content

    public init(placement: ToolbarItemPlacement = .automatic, @ViewBuilder content: () -> Content) {
        self.placement = placement
        self.content = content()
    }

    public var body: some View {
        content
    }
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
        let barID = node.identity.appending(.slot(1))
        let barNode = reconciler.reconcile(
            view: toolbarContent,
            existing: node.childrenByIdentity[barID],
            identity: barID,
            environment: environment,
            modifiers: ModifierContext(),
            parent: node
        )
        reconciler.attachChildren([contentNode, barNode], to: node)
    }
}

// MARK: - Structured Concurrency .task Modifier

public struct TaskModifierView<Content: View, ID: Equatable & Hashable>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    let content: Content
    let taskID: ID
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

        let boxedID = AnyHashable(taskID)
        if node.lastTaskID != boxedID {
            node.activeTask?.cancel()
            node.lastTaskID = boxedID
            let taskAction = action
            node.activeTask = Task { @MainActor in
                await taskAction()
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
        ZStack(alignment: alignment) {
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
        ModifierView(content: self) { $0.listStyleName = style.name }
    }

    func tint(_ color: Color?) -> ModifierView<Self> {
        ModifierView(content: self) { $0.tintColor = color?.value }
    }

    func bold(_ isActive: Bool = true) -> ModifierView<Self> {
        ModifierView(content: self) { $0.isBold = isActive }
    }

    func italic(_ isActive: Bool = true) -> ModifierView<Self> {
        ModifierView(content: self) { $0.isItalic = isActive }
    }

    func monospacedDigit() -> Self {
        self
    }

    func lineLimit(_ number: Int?) -> ModifierView<Self> {
        ModifierView(content: self) { $0.lineLimit = number }
    }

    func multilineTextAlignment(_ alignment: TextAlignment) -> ModifierView<Self> {
        ModifierView(content: self) { $0.textAlignment = alignment }
    }

    func cornerRadius(_ radius: Double) -> ModifierView<Self> {
        ModifierView(content: self) { $0.cornerRadius = radius }
    }

    func clipShape<S: Shape>(_ shape: S) -> ModifierView<Self> {
        ModifierView(content: self) { $0.cornerRadius = shape.shapeCornerRadius }
    }

    func shadow(
        color: Color = .black,
        radius: Double,
        x: Double = 0,
        y: Double = 0
    ) -> Self {
        // Advisory modifier: gracefully degrades on backends without drop-shadow hooks yet.
        _ = (color, radius, x, y)
        return self
    }

    func border(_ color: Color, width: Double = 1) -> Self {
        _ = (color, width)
        return self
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

    func searchable(
        text: Binding<String>,
        prompt: String = "Search"
    ) -> ModifierView<Self> {
        ModifierView(content: self) {
            $0.searchText = text.wrappedValue
            $0.searchPrompt = prompt
        }
    }

    func task(_ action: @escaping @MainActor () async -> Void) -> TaskModifierView<Self, Int> {
        TaskModifierView(content: self, taskID: 0, action: action)
    }

    func task<ID: Equatable & Hashable>(
        id value: ID,
        _ action: @escaping @MainActor () async -> Void
    ) -> TaskModifierView<Self, ID> {
        TaskModifierView(content: self, taskID: value, action: action)
    }

    func badge(_ count: Int) -> ModifierView<Self> {
        ModifierView(content: self) { $0.badgeText = count > 0 ? String(count) : nil }
    }

    func badge(_ label: String?) -> ModifierView<Self> {
        ModifierView(content: self) { $0.badgeText = label }
    }

    func tag<V: Hashable>(_ tag: V) -> Self {
        _ = tag
        return self
    }

    func onSubmit(_ action: @escaping @MainActor () -> Void) -> Self {
        _ = action
        return self
    }

    func contextMenu<MenuItems: View>(@ViewBuilder menuItems: () -> MenuItems) -> Self {
        _ = menuItems
        return self
    }

    func popover<PopoverContent: View>(
        isPresented: Binding<Bool>,
        @ViewBuilder content: @escaping @MainActor () -> PopoverContent
    ) -> SheetPresentationView<Self, PopoverContent> {
        sheet(isPresented: isPresented, content: content)
    }

    func confirmationDialog<Actions: View>(
        _ title: String,
        isPresented: Binding<Bool>,
        @ViewBuilder actions: () -> Actions
    ) -> AlertPresentationView<Self> {
        _ = actions
        return alert(title, isPresented: isPresented)
    }

    func animation<V: Equatable>(_ animation: Animation?, value: V) -> Self {
        _ = (animation, value)
        return self
    }

    func transition(_ t: AnyTransition) -> Self {
        _ = t
        return self
    }
}
