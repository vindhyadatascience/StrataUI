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
        var props = WidgetProperties()
        props.gestureKind = "geometry"
        modifiers.applying(to: &props, environment: environment)

        let source = node.positionSource ?? PositionSource()
        node.positionSource = source
        source.spaces = environment.coordinateSpaces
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
    }
}

public struct KeyPressModifierView<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    let content: Content
    let action: @MainActor (KeyPressEvent) -> KeyPressResult
    /// Copy, cut and paste: a text field inside gets the keys first.
    var isEditCommand = false

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.gestureKind = "keyPress"
        if isEditCommand { props.subtitle = "editCommand" }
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
            dropReceived: { [weak reconciler] items in
                let location = reconciler?.backend.eventLocation ?? .zero
                return dropHandler(items, LayoutPoint(x: location.x, y: location.y))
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
        TapGestureModifierView(content: self, count: max(1, count)) { _ in action() }
    }

    func onTapGesture(
        count: Int = 1,
        coordinateSpace: CoordinateSpace = .local,
        perform action: @escaping @MainActor (CGPoint) -> Void
    ) -> TapGestureModifierView<Self> {
        TapGestureModifierView(content: self, count: max(1, count), coordinateSpace: coordinateSpace, action: action)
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

// MARK: - MagnificationGesture & Live Gesture Dispatch (DragGesture, MagnifyGesture, MagnificationGesture)

/// Classic SwiftUI pinch-to-zoom gesture (`Value == CGFloat`), complementing `MagnifyGesture`.
public struct MagnificationGesture: Gesture, Equatable, Hashable, Sendable {
    public typealias Value = CGFloat

    public var minimumScaleDelta: CGFloat

    nonisolated public init(minimumScaleDelta: CGFloat = 0.01) {
        self.minimumScaleDelta = minimumScaleDelta
    }
}

@MainActor
protocol _GestureDispatchable {
    var _wireGestureKind: String { get }
    /// The gestures this one is made of.
    var _parts: [any _GestureDispatchable] { get }
    /// For one with a location: the space it is in.
    var _ownSpace: CoordinateSpace? { get }
    /// How many taps, or how far to drag.
    var _ownThreshold: Double? { get }
    /// `origin` is where the view is in a space.
    func _dispatchGestureEvent(_ event: GestureEvent, origin: @MainActor (CoordinateSpace) -> CGPoint)
}

extension _GestureDispatchable {
    var _parts: [any _GestureDispatchable] { [] }
    var _ownSpace: CoordinateSpace? { nil }
    var _ownThreshold: Double? { nil }

    var _spaces: [CoordinateSpace] { (_ownSpace.map { [$0] } ?? []) + _parts.flatMap(\._spaces) }
    var _threshold: Double? { _ownThreshold ?? _parts.compactMap(\._threshold).min() }

    func _moved(_ event: GestureEvent, _ origin: @MainActor (CoordinateSpace) -> CGPoint) -> GestureEvent {
        guard let space = _spaces.first, space != .local else { return event }
        let origin = origin(space)
        var event = event
        event.startX += origin.x
        event.startY += origin.y
        event.x += origin.x
        event.y += origin.y
        return event
    }
}

private func + (a: CGPoint, b: CGPoint) -> CGPoint { CGPoint(x: a.x + b.x, y: a.y + b.y) }

@MainActor
private func _makeGestureValue<V>(for type: V.Type, from event: GestureEvent) -> V? {
    if type == DragGesture.Value.self, event.kind == .drag {
        let v = DragGesture.Value(
            location: CGPoint(x: CGFloat(event.x), y: CGFloat(event.y)),
            startLocation: CGPoint(x: CGFloat(event.startX), y: CGFloat(event.startY)),
            button: event.button,
            pointerKind: event.pointerKind
        )
        return v as? V
    }
    if type == MagnifyGesture.Value.self, event.kind == .magnification {
        let v = MagnifyGesture.Value(
            magnification: CGFloat(event.scale),
            startLocation: CGPoint(x: CGFloat(event.startX), y: CGFloat(event.startY))
        )
        return v as? V
    }
    if type == CGFloat.self, event.kind == .magnification {
        return CGFloat(event.scale) as? V
    }
    if type == Void.self {
        return () as? V
    }
    if type == Bool.self {
        return true as? V
    }
    if type == SpatialTapGesture.Value.self {
        return SpatialTapGesture.Value(location: CGPoint(x: CGFloat(event.x), y: CGFloat(event.y))) as? V
    }
    return nil
}

extension DragGesture: _GestureDispatchable {
    var _ownSpace: CoordinateSpace? { coordinateSpace }
    var _ownThreshold: Double? { Double(minimumDistance) }
    var _wireGestureKind: String { "drag" }
    func _dispatchGestureEvent(_ event: GestureEvent, origin: @MainActor (CoordinateSpace) -> CGPoint) {}
}

extension MagnifyGesture: _GestureDispatchable {
    var _wireGestureKind: String { "magnification" }
    func _dispatchGestureEvent(_ event: GestureEvent, origin: @MainActor (CoordinateSpace) -> CGPoint) {}
}

extension MagnificationGesture: _GestureDispatchable {
    var _wireGestureKind: String { "magnification" }
    func _dispatchGestureEvent(_ event: GestureEvent, origin: @MainActor (CoordinateSpace) -> CGPoint) {}
}

extension TapGesture: _GestureDispatchable {
    var _ownThreshold: Double? { Double(count) }
    var _wireGestureKind: String { "tap" }
    func _dispatchGestureEvent(_ event: GestureEvent, origin: @MainActor (CoordinateSpace) -> CGPoint) {}
}

extension LongPressGesture: _GestureDispatchable {
    var _wireGestureKind: String { "longPress" }
    func _dispatchGestureEvent(_ event: GestureEvent, origin: @MainActor (CoordinateSpace) -> CGPoint) {}
}

extension SpatialTapGesture: _GestureDispatchable {
    var _ownSpace: CoordinateSpace? { coordinateSpace }
    var _ownThreshold: Double? { Double(count) }
    var _wireGestureKind: String { "tap" }
    func _dispatchGestureEvent(_ event: GestureEvent, origin: @MainActor (CoordinateSpace) -> CGPoint) {}
}

extension RotateGesture: _GestureDispatchable {
    var _wireGestureKind: String { "magnification" }
    func _dispatchGestureEvent(_ event: GestureEvent, origin: @MainActor (CoordinateSpace) -> CGPoint) {}
}

extension GestureCallbackWrapper: _GestureDispatchable {
    var _parts: [any _GestureDispatchable] { [base as? any _GestureDispatchable].compactMap { $0 } }
    var _wireGestureKind: String {
        (base as? any _GestureDispatchable)?._wireGestureKind ?? "drag"
    }

    func _dispatchGestureEvent(_ event: GestureEvent, origin: @MainActor (CoordinateSpace) -> CGPoint) {
        let value = _makeGestureValue(for: Base.Value.self, from: _moved(event, origin))
        switch event.phase {
        case .changed:
            if let inner = base as? any _GestureDispatchable {
                inner._dispatchGestureEvent(event, origin: origin)
            }
            if let value { onChangedHandler?(value) }
        case .ended:
            // Run onEnded before inner GestureStateGesture resets @GestureState so
            // .onChange(of: gestureState) observers cannot clear state read by onEnded.
            if let value { onEndedHandler?(value) }
            if let inner = base as? any _GestureDispatchable {
                inner._dispatchGestureEvent(event, origin: origin)
            }
        case .cancelled:
            if let inner = base as? any _GestureDispatchable {
                inner._dispatchGestureEvent(event, origin: origin)
            }
        }
    }
}

extension GestureStateGesture: _GestureDispatchable {
    var _parts: [any _GestureDispatchable] { [base as? any _GestureDispatchable].compactMap { $0 } }
    var _wireGestureKind: String {
        (base as? any _GestureDispatchable)?._wireGestureKind ?? "drag"
    }

    func _dispatchGestureEvent(_ event: GestureEvent, origin: @MainActor (CoordinateSpace) -> CGPoint) {
        if let inner = base as? any _GestureDispatchable {
            inner._dispatchGestureEvent(event, origin: origin)
        }
        guard let value = _makeGestureValue(for: Base.Value.self, from: _moved(event, origin)) else { return }
        switch event.phase {
        case .changed:
            _applyUpdate(value)
        case .ended, .cancelled:
            _resetState()
        }
    }
}

extension SimultaneousGesture: _GestureDispatchable {
    var _parts: [any _GestureDispatchable] {
        [first as? any _GestureDispatchable, second as? any _GestureDispatchable].compactMap { $0 }
    }
    var _wireGestureKind: String {
        (first as? any _GestureDispatchable)?._wireGestureKind
            ?? (second as? any _GestureDispatchable)?._wireGestureKind
            ?? "drag"
    }

    func _dispatchGestureEvent(_ event: GestureEvent, origin: @MainActor (CoordinateSpace) -> CGPoint) {
        (first as? any _GestureDispatchable)?._dispatchGestureEvent(event, origin: origin)
        (second as? any _GestureDispatchable)?._dispatchGestureEvent(event, origin: origin)
    }
}

extension SequenceGesture: _GestureDispatchable {
    var _parts: [any _GestureDispatchable] {
        [first as? any _GestureDispatchable, second as? any _GestureDispatchable].compactMap { $0 }
    }
    var _wireGestureKind: String {
        (first as? any _GestureDispatchable)?._wireGestureKind ?? "drag"
    }

    func _dispatchGestureEvent(_ event: GestureEvent, origin: @MainActor (CoordinateSpace) -> CGPoint) {
        (first as? any _GestureDispatchable)?._dispatchGestureEvent(event, origin: origin)
        (second as? any _GestureDispatchable)?._dispatchGestureEvent(event, origin: origin)
    }
}

extension ExclusiveGesture: _GestureDispatchable {
    var _parts: [any _GestureDispatchable] {
        [first as? any _GestureDispatchable, second as? any _GestureDispatchable].compactMap { $0 }
    }
    var _wireGestureKind: String {
        (first as? any _GestureDispatchable)?._wireGestureKind ?? "drag"
    }

    func _dispatchGestureEvent(_ event: GestureEvent, origin: @MainActor (CoordinateSpace) -> CGPoint) {
        (first as? any _GestureDispatchable)?._dispatchGestureEvent(event, origin: origin)
        (second as? any _GestureDispatchable)?._dispatchGestureEvent(event, origin: origin)
    }
}

@MainActor
private final class _GestureDispatchBox {
    let dispatchable: any _GestureDispatchable
    init(_ dispatchable: any _GestureDispatchable) {
        self.dispatchable = dispatchable
    }
}

/// Reconcilable wrapper produced by `.gesture(_:)`, `.simultaneousGesture(_:)`, and
/// `.highPriorityGesture(_:)`, attaching live `DragGesture`, `MagnificationGesture`,
/// `MagnifyGesture`, `TapGesture`, and `LongPressGesture` dispatch onto a native `.group` host.
public struct GestureModifierView<Content: View, G: Gesture>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated(unsafe) let content: Content
    nonisolated(unsafe) let gesture: G
    let isEnabled: Bool

    nonisolated init(content: Content, gesture: G, isEnabled: Bool = true) {
        self.content = content
        self.gesture = gesture
        self.isEnabled = isEnabled
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        let box = (gesture as? any _GestureDispatchable).map(_GestureDispatchBox.init)
        let threshold = box?.dispatchable._threshold
        let wireKind = box?.dispatchable._wireGestureKind ?? "drag"
        var props = WidgetProperties()
        props.gestureKind = wireKind
        if wireKind == "tap" || wireKind == "drag" { props.doubleValue = threshold }
        modifiers.applying(to: &props, environment: environment)
        let source = node.positionSource(for: box?.dispatchable._spaces ?? [], environment: environment, props: &props)

        let disabled = (props.isDisabled ?? false) || !isEnabled
        let tapHandler: (@MainActor () -> Void)? = (!disabled && wireKind == "tap") ? { @MainActor [weak reconciler] in
            let at = reconciler?.backend.eventLocation ?? .zero
            box?.dispatchable._dispatchGestureEvent(
                GestureEvent(kind: .drag, phase: .ended, startX: at.x, startY: at.y, x: at.x, y: at.y), origin: source.origin(in:)
            )
        } : nil
        let longPressHandler: (@MainActor () -> Void)? = (!disabled && wireKind == "longPress") ? { @MainActor in
            box?.dispatchable._dispatchGestureEvent(GestureEvent(kind: .drag, phase: .ended), origin: source.origin(in:))
        } : nil
        let gestureHandler: (@MainActor (GestureEvent) -> Void)? = !disabled ? { @MainActor [weak node] event in
            guard let node, let box else { return }
            guard event.kind == .drag else {
                return box.dispatchable._dispatchGestureEvent(event, origin: source.origin(in:))
            }
            var drag = node.drag ?? DragProgress(
                origins: Dictionary(box.dispatchable._spaces.map { ($0, source.origin(in: $0)) }, uniquingKeysWith: { a, _ in a })
            )
            let distance = hypot(event.x - event.startX, event.y - event.startY)
            // A quick drag may end before the host reported a movement.
            let begins = !drag.hasBegun && event.phase != .cancelled && distance >= (threshold ?? 0)
            if begins { drag.hasBegun = true }
            node.drag = event.phase == .changed ? drag : nil
            guard drag.hasBegun else { return }
            if begins, event.phase == .ended {
                var change = event
                change.phase = .changed
                box.dispatchable._dispatchGestureEvent(change) { drag.origins[$0] ?? .zero }
            }
            box.dispatchable._dispatchGestureEvent(event) { drag.origins[$0] ?? .zero }
        } : nil

        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .group, properties: props),
            action: tapHandler,
            longPress: longPressHandler,
            gestureEvent: gestureHandler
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
    let action: @MainActor (CGSize) -> Void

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
            action(CGSize(width: CGFloat(event.deltaX), height: CGFloat(event.deltaY)))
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

    /// Observes unmodified mouse-wheel or trackpad scroll deltas on an interactive surface.
    func onScrollWheel(_ action: @escaping @MainActor (CGSize) -> Void) -> ScrollWheelModifierView<Self> {
        ScrollWheelModifierView(content: self, action: action)
    }
}
