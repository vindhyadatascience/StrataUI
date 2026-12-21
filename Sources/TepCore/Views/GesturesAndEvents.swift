import Foundation

// Cross-platform gestures, pointer hover, keyboard press events, and drag-and-drop
// (.onTapGesture, .onLongPressGesture, .onHover, .onKeyPress, .draggable, .dropDestination).

// MARK: - KeyPress Types

public struct KeyPressEvent: Equatable, Hashable, Sendable {
    public typealias Result = KeyPressResult
    public typealias Phases = KeyPressPhases

    public let key: KeyEquivalent
    public let characters: String
    public let modifiers: EventModifiers

    nonisolated public init(
        key: KeyEquivalent,
        characters: String? = nil,
        modifiers: EventModifiers = []
    ) {
        self.key = key
        self.characters = characters ?? String(key.character)
        self.modifiers = modifiers
    }
}

public extension KeyEquivalent {
    /// Decodes a backend wire key name (e.g. `"return"`, `"escape"`, `"upArrow"`, `"a"`) into a `KeyEquivalent`.
    nonisolated static func fromWireName(_ raw: String) -> KeyEquivalent? {
        switch raw {
        case "return", "enter", "\r", "\n": return .return
        case "escape", "esc", "\u{1B}": return .escape
        case "tab", "\t": return .tab
        case "space", " ": return .space
        case "delete", "backspace", "\u{7F}": return .delete
        case "upArrow", "up", "ArrowUp": return .upArrow
        case "downArrow", "down", "ArrowDown": return .downArrow
        case "leftArrow", "left", "ArrowLeft": return .leftArrow
        case "rightArrow", "right", "ArrowRight": return .rightArrow
        case "home", "Home": return .home
        case "end", "End": return .end
        case "pageUp", "PageUp": return .pageUp
        case "pageDown", "PageDown": return .pageDown
        case "clear": return .clear
        default:
            return raw.count == 1 ? KeyEquivalent(raw.first!) : nil
        }
    }
}

public typealias KeyPress = KeyPressEvent

public enum KeyPressResult: Equatable, Hashable, Sendable {
    case handled
    case ignored
}

public struct KeyPressPhases: OptionSet, Equatable, Hashable, Sendable {
    public let rawValue: Int
    nonisolated public init(rawValue: Int) { self.rawValue = rawValue }
    public static let down = KeyPressPhases(rawValue: 1 << 0)
    public static let `repeat` = KeyPressPhases(rawValue: 1 << 1)
    public static let up = KeyPressPhases(rawValue: 1 << 2)
    public static let all: KeyPressPhases = [.down, .repeat, .up]
}

public enum HoverPhase: Equatable, Sendable {
    case active(CGPoint)
    case ended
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
        props.gestureKind = "keyPress"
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

/// `.onGeometryChange`: a transparent host whose laid-out size the backend reports. The
/// transform runs on each reported size and the action sees the value when it changes,
/// including the first one, as in SwiftUI.
public struct GeometryChangeModifierView<Content: View, Value: Equatable>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    let content: Content
    let transform: (GeometryProxy) -> Value
    let action: @MainActor (_ oldValue: Value, _ newValue: Value) -> Void

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.gestureKind = "geometry"
        modifiers.applying(to: &props, environment: environment)

        let transform = transform
        let action = action
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .group, properties: props),
            geometryChanged: { [weak node] size in
                guard let node else { return }
                let newValue = transform(GeometryProxy(size: size))
                let oldValue = node.lastGeometryValue as? Value
                guard oldValue != newValue else { return }
                node.lastGeometryValue = newValue
                action(oldValue ?? newValue, newValue)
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
        props.gestureKind = "keyPress"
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

    func onTapGesture(
        count: Int = 1,
        coordinateSpace: CoordinateSpace = .local,
        perform action: @escaping @MainActor (CGPoint) -> Void
    ) -> TapGestureModifierView<Self> {
        _ = coordinateSpace
        return TapGestureModifierView(content: self, count: max(1, count)) {
            action(.zero)
        }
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

    func onContinuousHover(
        coordinateSpace: CoordinateSpace = .local,
        perform action: @escaping @MainActor (HoverPhase) -> Void
    ) -> HoverModifierView<Self> {
        _ = coordinateSpace
        return HoverModifierView(content: self) { hovering in
            action(hovering ? .active(.zero) : .ended)
        }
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

    func onKeyPress(
        keys: Set<KeyEquivalent>,
        phases: KeyPressPhases = .down,
        action: @escaping @MainActor (KeyPressEvent) -> KeyPressResult
    ) -> KeyPressModifierView<Self> {
        _ = phases
        return KeyPressModifierView(content: self) { event in
            keys.contains(event.key) ? action(event) : .ignored
        }
    }

    func onKeyPress(
        characters: CharacterSet,
        phases: KeyPressPhases = .down,
        action: @escaping @MainActor (KeyPressEvent) -> KeyPressResult
    ) -> KeyPressModifierView<Self> {
        _ = phases
        return KeyPressModifierView(content: self) { event in
            let matches = event.characters.unicodeScalars.contains { characters.contains($0) }
            return matches ? action(event) : .ignored
        }
    }

    func onKeyPress(
        phases: KeyPressPhases,
        action: @escaping @MainActor (KeyPressEvent) -> KeyPressResult
    ) -> KeyPressModifierView<Self> {
        _ = phases
        return KeyPressModifierView(content: self, action: action)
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
