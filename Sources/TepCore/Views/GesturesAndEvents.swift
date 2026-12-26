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
    public let phase: Phases

    nonisolated public init(
        key: KeyEquivalent,
        characters: String? = nil,
        modifiers: EventModifiers = [],
        phase: Phases = .down
    ) {
        self.key = key
        self.characters = characters ?? String(key.character)
        self.modifiers = modifiers
        self.phase = phase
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
    var coordinateSpace = CoordinateSpace.local
    let action: @MainActor (CGPoint) -> Void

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
        let source = node.positionSource(for: [coordinateSpace], environment: environment, props: &props)

        let action = action
        let space = coordinateSpace
        let tapAction: @MainActor () -> Void = { [weak reconciler] in
            action((reconciler?.backend.eventLocation ?? .zero) + source.origin(in: space))
        }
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
    var pressing: (@MainActor (Bool) -> Void)?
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
        if pressing != nil { props.tracksPresses = true }
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .group, properties: props),
            boolChanged: (props.isDisabled ?? false) ? nil : pressing,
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
    /// Set for `.onContinuousHover`, which also hears where the pointer is, in this space.
    var coordinateSpace: CoordinateSpace?
    let action: @MainActor (Bool, CGPoint) -> Void

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.gestureKind = "hover"
        if coordinateSpace != nil { props.doubleValue = 1 }
        modifiers.applying(to: &props, environment: environment)
        let space = coordinateSpace ?? .local
        let source = node.positionSource(for: [space], environment: environment, props: &props)

        let action = action
        let hoverAction: @MainActor (Bool) -> Void = { [weak reconciler] isHovering in
            action(isHovering, (reconciler?.backend.eventLocation ?? .zero) + source.origin(in: space))
        }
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
        if modifiers.frame != nil || modifiers.padding != nil {
            // What is reported is the view in the frame, not the frame.
            let (box, rest) = modifiers.splitForBox()
            var props = WidgetProperties()
            box.applying(to: &props, environment: environment)
            props.font = nil
            props.foregroundColor = nil
            _ = reconciler.upsertWidget(on: node, descriptor: WidgetDescriptor(kind: .group, properties: props))
            let identity = node.identity.appending(.slot(1))
            let inside = reconciler.reconcile(
                view: self, existing: node.childrenByIdentity[identity], identity: identity,
                environment: environment, modifiers: rest, parent: node
            )
            return reconciler.attachChildren([inside], to: node)
        }

        var props = WidgetProperties()
        props.gestureKind = "geometry"
        modifiers.applying(to: &props, environment: environment)

        let source = node.positionSource ?? PositionSource()
        node.positionSource = source
        source.spaces = environment.coordinateSpaces
        source.windowSize = environment.sizeOfWindow
        source.containerShape = environment.containerShape
        let hasNewFold = source.fold != environment.foldingFeature
        (source.fold, source.layoutDirection) = (environment.foldingFeature, environment.layoutDirection)
        if source.isUsed { props.positionSources = (props.positionSources ?? []) + [source] }

        let transform = transform
        let action = action
        let report: @MainActor () -> Void = { [weak node, weak reconciler] in
            guard let node, let reconciler, let size = node.laidOutSize else { return }
            let newValue = transform(GeometryProxy(size: size, source: source))
            // The first value has the real position.
            if reconciler.backend.reportsPositions, !source.isComplete { return }
            let oldValue = node.lastGeometryValue as? Value
            guard oldValue != newValue else { return }
            node.lastGeometryValue = newValue
            action(oldValue ?? newValue, newValue)
        }
        source.onFirstUse = { [weak node] in node?.markDirty() }
        // This view and a space it is in often move together: wait for both.
        source.onChange = { [weak node, weak reconciler] in
            guard let node, !node.isGeometryReportScheduled, let reconciler else { return }
            node.isGeometryReportScheduled = true
            reconciler.backend.scheduleFlush { [weak node] in
                node?.isGeometryReportScheduled = false
                report()
            }
        }
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .group, properties: props),
            geometryChanged: { [weak node] size in
                node?.laidOutSize = size
                report()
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
        if hasNewFold { source.onChange?() }
    }
}

public struct KeyPressModifierView<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    let content: Content
    let action: @MainActor (KeyPressEvent) -> KeyPressResult
    /// Copy, cut and paste: a text field inside gets the keys first.
    var isEditCommand = false
    /// Whether there is a way out of the view, which on Android the system's Back takes too. Nil for other keys.
    var exits: Bool?
    var phases: KeyPressPhases = [.down, .repeat]

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.gestureKind = "keyPress"
        if isEditCommand { props.subtitle = "editCommand" }
        if let exits { (props.subtitle, props.isOn) = ("exitCommand", exits) }
        modifiers.applying(to: &props, environment: environment)

        let phases = phases, action = action
        let keyAction: @MainActor (KeyPressEvent) -> KeyPressResult = { phases.contains($0.phase) ? action($0) : .ignored }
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

// MARK: - View Extension Gesture & DnD Modifiers

public extension View {
    func onTapGesture(
        count: Int = 1,
        perform action: @escaping @MainActor () -> Void
    ) -> TapGestureModifierView<Self> {
        TapGestureModifierView(content: self, count: max(1, count)) { _ in action() }
    }

    func onTapGesture(
        count: Int = 1,
        coordinateSpace: CoordinateSpace = .local,
        perform action: @escaping @MainActor (CGPoint) -> Void
    ) -> TapGestureModifierView<Self> {
        TapGestureModifierView(content: self, count: max(1, count), coordinateSpace: coordinateSpace, action: action)
    }

    /// The host decides how far a finger may move.
    func onLongPressGesture(
        minimumDuration: Double = 0.5, maximumDistance: CGFloat = 10,
        perform action: @escaping @MainActor () -> Void, onPressingChanged: (@MainActor (Bool) -> Void)? = nil
    ) -> LongPressGestureModifierView<Self> {
        LongPressGestureModifierView(content: self, minimumDuration: minimumDuration, pressing: onPressingChanged, action: action)
    }

    @_disfavoredOverload
    func onLongPressGesture(
        minimumDuration: Double = 0.5, maximumDistance: CGFloat = 10,
        pressing: (@MainActor (Bool) -> Void)? = nil, perform action: @escaping @MainActor () -> Void
    ) -> LongPressGestureModifierView<Self> {
        LongPressGestureModifierView(content: self, minimumDuration: minimumDuration, pressing: pressing, action: action)
    }

    func onHover(
        perform action: @escaping @MainActor (Bool) -> Void
    ) -> HoverModifierView<Self> {
        HoverModifierView(content: self) { isHovering, _ in action(isHovering) }
    }

    func onContinuousHover(
        coordinateSpace: CoordinateSpace = .local,
        perform action: @escaping @MainActor (HoverPhase) -> Void
    ) -> HoverModifierView<Self> {
        HoverModifierView(content: self, coordinateSpace: coordinateSpace) { isHovering, location in
            action(isHovering ? .active(location) : .ended)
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
        _ key: KeyEquivalent,
        phases: KeyPressPhases,
        action: @escaping @MainActor (KeyPressEvent) -> KeyPressResult
    ) -> KeyPressModifierView<Self> {
        KeyPressModifierView(content: self, action: { $0.key == key ? action($0) : .ignored }, phases: phases)
    }

    func onKeyPress(
        keys: Set<KeyEquivalent>,
        phases: KeyPressPhases = [.down, .repeat],
        action: @escaping @MainActor (KeyPressEvent) -> KeyPressResult
    ) -> KeyPressModifierView<Self> {
        KeyPressModifierView(content: self, action: { keys.contains($0.key) ? action($0) : .ignored }, phases: phases)
    }

    func onKeyPress(
        characters: CharacterSet,
        phases: KeyPressPhases = [.down, .repeat],
        action: @escaping @MainActor (KeyPressEvent) -> KeyPressResult
    ) -> KeyPressModifierView<Self> {
        KeyPressModifierView(content: self, action: { event in
            event.characters.unicodeScalars.contains { characters.contains($0) } ? action(event) : .ignored
        }, phases: phases)
    }

    func onKeyPress(
        phases: KeyPressPhases,
        action: @escaping @MainActor (KeyPressEvent) -> KeyPressResult
    ) -> KeyPressModifierView<Self> {
        KeyPressModifierView(content: self, action: action, phases: phases)
    }
}

// MARK: - MagnificationGesture & Live Gesture Dispatch (DragGesture, MagnifyGesture, MagnificationGesture)

/// Classic SwiftUI pinch-to-zoom gesture (`Value == CGFloat`), complementing `MagnifyGesture`.
public struct MagnificationGesture: Gesture, Equatable, Hashable, Sendable {
    public typealias Body = Never
    public typealias Value = CGFloat

    public var minimumScaleDelta: CGFloat

    nonisolated public init(minimumScaleDelta: CGFloat = 0.01) {
        self.minimumScaleDelta = minimumScaleDelta
    }
}

private func + (a: CGPoint, b: CGPoint) -> CGPoint { CGPoint(x: a.x + b.x, y: a.y + b.y) }

/// Reconcilable wrapper produced by `.gesture(_:)`, `.simultaneousGesture(_:)`, and
/// `.highPriorityGesture(_:)`, attaching live `DragGesture`, `MagnificationGesture`,
/// `MagnifyGesture`, `TapGesture`, and `LongPressGesture` dispatch onto a native `.group` host.
public struct GestureModifierView<Content: View, G: Gesture>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated(unsafe) let content: Content
    nonisolated(unsafe) let gesture: G
    /// Whether this gesture, and those of the views inside, get touches.
    let mask: GestureMask
    /// Before the gestures of the views inside.
    let goesFirst: Bool

    nonisolated init(content: Content, gesture: G, mask: GestureMask = .all, goesFirst: Bool = false) {
        self.content = content
        self.gesture = gesture
        self.mask = mask
        self.goesFirst = goesFirst
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        let leaves = gesture.allLeaves, spaces = leaves.map(\.space)
        let session = node.gestures ?? _GestureSession()
        node.gestures = session
        session.now = { [weak reconciler] in reconciler?.animator.clock() ?? Uptime.now() }
        let gesture = gesture
        session.send = { [weak reconciler, unowned session] input in
            let recognize = { @MainActor in gesture.recognize(input, session.memory)?.state }
            // The hosts' own events are together already.
            return input.kind == .time ? reconciler?.batched(recognize) ?? nil : recognize()
        }

        var hosts = _GestureHost.hosts(for: leaves, reportsTouchDown: reconciler.backend.reportsTouchDown)
        let inner = hosts.count > 1 ? hosts.removeLast() : nil
        let host = hosts[0]
        var props = WidgetProperties()
        let isEnabled = mask.contains(.gesture)
        #if os(Windows)
        if goesFirst, isEnabled { _hasNoEffectYet("highPriorityGesture") }
        props.gestureKind = host.kind
        #else
        // Without one, touches go on to what is around it.
        props.gestureKind = isEnabled ? host.kind : nil
        #endif
        props.doubleValue = host.amount
        props.gestureGoesFirst = goesFirst ? true : nil
        modifiers.applying(to: &props, environment: environment)
        let source = node.positionSource(for: spaces, environment: environment, props: &props)
        let isDisabled = (props.isDisabled ?? false) || !isEnabled
        let handlers = isDisabled ? nil : host.handlers(session, spaces, source, reconciler)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .group, properties: props),
            action: handlers?.tap,
            longPress: handlers?.longPress,
            gestureEvent: handlers?.event
        )

        let childID = node.identity.appending(.slot(0))
        var contentModifiers = ModifierContext()
        if !mask.contains(.subviews) { contentModifiers.allowsHitTesting = false }
        let innerHandlers = isDisabled ? nil : inner?.handlers(session, spaces, source, reconciler)
        let childNode: ViewNode = if let inner {
            reconciler.reconcile(
                view: _GestureHostView(
                    content: content, host: inner, handlers: innerHandlers, isEnabled: isEnabled, goesFirst: goesFirst, contentModifiers: contentModifiers
                ),
                existing: node.childrenByIdentity[childID],
                identity: childID, environment: environment, modifiers: ModifierContext(), parent: node
            )
        } else {
            reconciler.reconcile(
                view: content, existing: node.childrenByIdentity[childID],
                identity: childID, environment: environment, modifiers: contentModifiers, parent: node
            )
        }
        reconciler.attachChildren([childNode], to: node)
    }
}

/// A widget that tells of touches: `kind` is what the host looks for.
@MainActor
struct _GestureHost {
    let kind: String
    var amount: Double?

    /// One, or two around each other.
    static func hosts(for leaves: [_GestureLeaf], reportsTouchDown: Bool) -> [_GestureHost] {
        var hosts: [_GestureHost] = []
        func dragKind(_ leaf: _GestureLeaf) -> String {
            #if os(Windows)
            // There a view that follows the mouse as for other drags keeps it from the window.
            if leaf.movesWindow { return "windowDrag" }
            #endif
            return "drag"
        }
        let touches = leaves.filter { $0.kind != .pinch }
        func host(_ leaf: _GestureLeaf) -> _GestureHost {
            switch leaf.kind {
            case .tap: _GestureHost(kind: "tap", amount: leaf.amount)
            case .longPress: _GestureHost(kind: "longPress")
            case .drag, .pinch: _GestureHost(kind: dragKind(leaf), amount: leaf.amount)
            }
        }
        if let leaf = touches.first, touches.count == 1 || !reportsTouchDown,
           leaf.kind != .longPress || leaf.amount == 0.5 || !reportsTouchDown {
            hosts.append(host(leaf))
            if let other = touches.first(where: { $0.kind != leaf.kind }) { hosts.append(host(other)) }
        } else if !touches.isEmpty {
            // From touch down. Below zero: a scroll view around it can have the touch for this many seconds.
            let waits = touches.filter { $0.kind == .drag }.map(\.waits).min() ?? 1e6
            hosts.append(_GestureHost(kind: "drag", amount: -waits))
        }
        if touches.count < leaves.count, hosts.count < 2 { hosts.append(_GestureHost(kind: "magnification")) }
        return hosts.isEmpty ? [_GestureHost(kind: "drag", amount: 0)] : hosts
    }

    struct Handlers {
        var tap: (@MainActor () -> Void)?
        var longPress: (@MainActor () -> Void)?
        var event: (@MainActor (GestureEvent) -> Void)?
    }

    func handlers(_ session: _GestureSession, _ spaces: [CoordinateSpace], _ source: PositionSource, _ reconciler: Reconciler) -> Handlers {
        switch kind {
        case "tap":
            Handlers(tap: { [weak reconciler] in session.takes(.tap, at: reconciler?.backend.eventLocation ?? .zero, source: source) })
        case "longPress":
            Handlers(longPress: { [weak reconciler] in session.takes(.longPress, at: reconciler?.backend.eventLocation ?? .zero, source: source) })
        default:
            Handlers(event: { session.takes($0, spaces: spaces, source: source) })
        }
    }
}

/// The inner one of two.
struct _GestureHostView<Content: View>: _BuiltinView {
    typealias Body = Never
    var body: Never { fatalError() }

    let content: Content
    let host: _GestureHost
    let handlers: _GestureHost.Handlers?
    let isEnabled: Bool
    let goesFirst: Bool
    let contentModifiers: ModifierContext

    func _reconcile(into node: ViewNode, reconciler: Reconciler, environment: EnvironmentValues, modifiers: ModifierContext) {
        var props = WidgetProperties()
        #if os(Windows)
        props.gestureKind = host.kind
        #else
        props.gestureKind = isEnabled ? host.kind : nil
        #endif
        props.gestureGoesFirst = goesFirst ? true : nil
        props.doubleValue = host.amount
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node, descriptor: WidgetDescriptor(kind: .group, properties: props),
            action: handlers?.tap, longPress: handlers?.longPress, gestureEvent: handlers?.event
        )
        let identity = node.identity.appending(.slot(0))
        reconciler.attachChildren([reconciler.reconcile(
            view: content, existing: node.childrenByIdentity[identity], identity: identity,
            environment: environment, modifiers: contentModifiers, parent: node
        )], to: node)
    }
}

/// Reconcilable wrapper for `.onSecondaryDrag(...)` (right-click drag / stylus barrel drag).
public struct SecondaryDragModifierView<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    let content: Content
    let minimumDistance: CGFloat
    let onChanged: @MainActor (DragGesture.Value) -> Void
    let onEnded: @MainActor (DragGesture.Value) -> Void
    let onCancelled: (@MainActor () -> Void)?

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.gestureKind = "secondaryDrag"
        props.doubleValue = Double(minimumDistance)
        modifiers.applying(to: &props, environment: environment)

        let disabled = props.isDisabled ?? false
        let onChanged = self.onChanged
        let onEnded = self.onEnded
        let onCancelled = self.onCancelled
        let handler: (@MainActor (GestureEvent) -> Void)? = disabled ? nil : { @MainActor event in
            guard event.kind == .drag else { return }
            let value = DragGesture.Value(
                location: CGPoint(x: CGFloat(event.x), y: CGFloat(event.y)),
                startLocation: CGPoint(x: CGFloat(event.startX), y: CGFloat(event.startY)),
                button: event.button,
                pointerKind: event.pointerKind
            )
            switch event.phase {
            case .changed: onChanged(value)
            case .ended: onEnded(value)
            case .cancelled: onCancelled?()
            }
        }

        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .group, properties: props),
            gestureEvent: handler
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

/// Reconcilable wrapper for `.onScrollWheel(...)` (mouse wheel / trackpad scroll on interactive surfaces).
public struct ScrollWheelModifierView<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    let content: Content
    /// How many notches the wheel turned, and where the pointer is.
    let action: @MainActor (CGSize, CGPoint) -> Void

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.gestureKind = "scrollWheel"
        modifiers.applying(to: &props, environment: environment)

        let disabled = props.isDisabled ?? false
        let action = self.action
        let handler: (@MainActor (GestureEvent) -> Void)? = disabled ? nil : { @MainActor event in
            guard event.kind == .scrollWheel else { return }
            action(CGSize(width: event.deltaX, height: event.deltaY), CGPoint(x: event.x, y: event.y))
        }

        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .group, properties: props),
            gestureEvent: handler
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

public extension View {
    /// Observes secondary-button drags (right-click drag or stylus barrel drag) without
    /// breaking secondary-button click context menus.
    func onSecondaryDrag(
        minimumDistance: CGFloat = 4,
        onChanged: @escaping @MainActor (DragGesture.Value) -> Void = { _ in },
        onEnded: @escaping @MainActor (DragGesture.Value) -> Void,
        onCancelled: (@MainActor () -> Void)? = nil
    ) -> SecondaryDragModifierView<Self> {
        SecondaryDragModifierView(
            content: self,
            minimumDistance: minimumDistance,
            onChanged: onChanged,
            onEnded: onEnded,
            onCancelled: onCancelled
        )
    }

    /// Observes unmodified mouse-wheel or trackpad scroll deltas on an interactive surface, in notches of a wheel.
    func onScrollWheel(_ action: @escaping @MainActor (CGSize) -> Void) -> ScrollWheelModifierView<Self> {
        ScrollWheelModifierView(content: self) { turned, _ in action(turned) }
    }

    /// The same with the pointer's place in the view.
    package func _onScrollWheel(at action: @escaping @MainActor (CGSize, CGPoint) -> Void) -> some View {
        ScrollWheelModifierView(content: self, action: action)
    }
}
