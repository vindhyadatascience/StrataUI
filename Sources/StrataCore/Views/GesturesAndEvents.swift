import Foundation

// Cross-platform gestures, pointer hover, keyboard press events, and drag-and-drop
// (.onTapGesture, .onLongPressGesture, .onHover, .onKeyPress, .draggable, .dropDestination).

// MARK: - KeyPress Types

public struct KeyPressEvent: Equatable, Hashable, Sendable {
    public let key: KeyEquivalent
    public let characters: String
    public let modifiers: EventModifiers

    public init(
        key: KeyEquivalent,
        characters: String? = nil,
        modifiers: EventModifiers = []
    ) {
        self.key = key
        self.characters = characters ?? String(key.character)
        self.modifiers = modifiers
    }
}

public enum KeyPressResult: Equatable, Hashable, Sendable {
    case handled
    case ignored
}

// MARK: - Gesture & Interaction Wrapper Views

public struct TapGestureModifierView<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    let content: Content
    let count: Int
    let action: @MainActor () -> Void

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.doubleValue = Double(count)
        props.gestureKind = "tap"
        modifiers.applying(to: &props, environment: environment)

        let tapAction = action
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .group, properties: props),
            action: (props.isDisabled ?? false) ? nil : tapAction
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

public struct LongPressGestureModifierView<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    let content: Content
    let minimumDuration: Double
    let action: @MainActor () -> Void

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.doubleValue = minimumDuration
        props.gestureKind = "longPress"
        modifiers.applying(to: &props, environment: environment)

        let pressAction = action
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .group, properties: props),
            longPress: (props.isDisabled ?? false) ? nil : pressAction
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

public struct HoverModifierView<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    let content: Content
    let action: @MainActor (Bool) -> Void

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        modifiers.applying(to: &props, environment: environment)

        let hoverAction = action
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .group, properties: props),
            hoverChanged: hoverAction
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

public struct KeyPressModifierView<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    let content: Content
    let action: @MainActor (KeyPressEvent) -> KeyPressResult

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        modifiers.applying(to: &props, environment: environment)

        let keyAction = action
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .group, properties: props),
            keyPress: keyAction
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

public struct DropDestinationModifierView<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    let content: Content
    let onDrop: @MainActor ([String], LayoutPoint) -> Bool
    let isTargeted: (@MainActor (Bool) -> Void)?

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.acceptsDrop = true
        modifiers.applying(to: &props, environment: environment)

        let dropHandler = onDrop
        let targetedHandler = isTargeted
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .group, properties: props),
            hoverChanged: targetedHandler,
            dropReceived: { items in
                dropHandler(items, .zero)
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

// MARK: - View Extension Gesture & DnD Modifiers

public extension View {
    func onTapGesture(
        count: Int = 1,
        perform action: @escaping @MainActor () -> Void
    ) -> TapGestureModifierView<Self> {
        TapGestureModifierView(content: self, count: max(1, count), action: action)
    }

    func onLongPressGesture(
        minimumDuration: Double = 0.5,
        perform action: @escaping @MainActor () -> Void
    ) -> LongPressGestureModifierView<Self> {
        LongPressGestureModifierView(content: self, minimumDuration: minimumDuration, action: action)
    }

    func onHover(
        perform action: @escaping @MainActor (Bool) -> Void
    ) -> HoverModifierView<Self> {
        HoverModifierView(content: self, action: action)
    }

    func onKeyPress(
        action: @escaping @MainActor (KeyPressEvent) -> KeyPressResult
    ) -> KeyPressModifierView<Self> {
        KeyPressModifierView(content: self, action: action)
    }

    func onKeyPress(
        _ key: KeyEquivalent,
        action: @escaping @MainActor () -> KeyPressResult
    ) -> KeyPressModifierView<Self> {
        KeyPressModifierView(content: self) { event in
            event.key == key ? action() : .ignored
        }
    }

    func draggable(_ payload: String) -> ModifierView<Self> {
        ModifierView(content: self) { $0.dragPayload = payload }
    }

    func draggable(_ url: URL) -> ModifierView<Self> {
        ModifierView(content: self) { $0.dragPayload = url.absoluteString }
    }

    func dropDestination(
        for payloadType: String.Type,
        action: @escaping @MainActor ([String], LayoutPoint) -> Bool,
        isTargeted: (@MainActor (Bool) -> Void)? = nil
    ) -> DropDestinationModifierView<Self> {
        _ = payloadType
        return DropDestinationModifierView(content: self, onDrop: action, isTargeted: isTargeted)
    }

    func dropDestination(
        for payloadType: URL.Type,
        action: @escaping @MainActor ([URL], LayoutPoint) -> Bool,
        isTargeted: (@MainActor (Bool) -> Void)? = nil
    ) -> DropDestinationModifierView<Self> {
        _ = payloadType
        return DropDestinationModifierView(
            content: self,
            onDrop: { strings, point in
                let urls = strings.compactMap { URL(string: $0) }
                guard !urls.isEmpty else { return false }
                return action(urls, point)
            },
            isTargeted: isTargeted
        )
    }
}
