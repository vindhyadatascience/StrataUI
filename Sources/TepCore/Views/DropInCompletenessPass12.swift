import Foundation
#if (os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)) && canImport(UniformTypeIdentifiers)
import UniformTypeIdentifiers
#else
import TepUniformTypeIdentifiers
#endif

// Drop-in Completeness Pass 12:
// Real-world SwiftUI parity items surfaced by compiling mature multi-platform SwiftUI apps
// against TepCore: `@GestureState` + `Gesture.updating`, `LongPressGesture`, `SpatialTapGesture`,
// `RotateGesture`, composite gestures (`SimultaneousGesture`, `SequenceGesture`, `ExclusiveGesture`),
// `DropDelegate`/`DropInfo`/`DropProposal`/`.onDrag`/`.onDrop`, `EnvironmentValues.appearsActive`,
// `.listSectionSpacing`, `.coordinateSpace`, `.accessibilityAdjustableAction`, `.statusBarHidden`,
// `.persistentSystemOverlays`, `.hoverEffect`, `.pointerStyle`, `.scrollBounceBehavior`,
// `.containerBackground`, `.allowsTightening`, `.windowToolbarStyle`, and app delegate adaptors.

// MARK: - EnvironmentValues.appearsActive

private struct AppearsActiveEnvironmentKey: EnvironmentKey {
    static let defaultValue: Bool = true
}

public extension EnvironmentValues {
    var appearsActive: Bool {
        get { self[AppearsActiveEnvironmentKey.self] }
        set { self[AppearsActiveEnvironmentKey.self] = newValue }
    }
}

// MARK: - @GestureState & Gesture Composition

final class _GestureStateBox<Value>: @unchecked Sendable {
    var value: Value
    let initialValue: Value
    let resetTransaction: Transaction
    weak var ownerNode: ViewNode?

    nonisolated init(initialValue: Value, resetTransaction: Transaction = Transaction()) {
        self.value = initialValue
        self.initialValue = initialValue
        self.resetTransaction = resetTransaction
    }

    @MainActor
    func notifyChanged() {
        ownerNode?.markDirty()
        ownerNode?.reconciler?.flushIfNeeded()
    }

    @MainActor
    func resetAndNotify() {
        value = initialValue
        notifyChanged()
    }

    nonisolated func reset() {
        self.value = initialValue
    }
}

@propertyWrapper
public struct GestureState<Value>: @unchecked Sendable, StatePropertyInstallable {
    private final class BoxRef: @unchecked Sendable {
        var box: _GestureStateBox<Value>
        nonisolated init(_ box: _GestureStateBox<Value>) { self.box = box }
    }

    private let ref: BoxRef
    var box: _GestureStateBox<Value> { ref.box }

    nonisolated public init(wrappedValue: Value) {
        self.ref = BoxRef(_GestureStateBox(initialValue: wrappedValue))
    }

    nonisolated public init(initialValue: Value) {
        self.ref = BoxRef(_GestureStateBox(initialValue: initialValue))
    }

    nonisolated public init(wrappedValue: Value, resetTransaction: Transaction) {
        self.ref = BoxRef(_GestureStateBox(initialValue: wrappedValue, resetTransaction: resetTransaction))
    }

    nonisolated public init(initialValue: Value, resetTransaction: Transaction) {
        self.ref = BoxRef(_GestureStateBox(initialValue: initialValue, resetTransaction: resetTransaction))
    }

    nonisolated public init(
        wrappedValue: Value,
        reset: @escaping (Value, inout Transaction) -> Void
    ) {
        _ = reset
        self.ref = BoxRef(_GestureStateBox(initialValue: wrappedValue))
    }

    nonisolated public init(
        initialValue: Value,
        reset: @escaping (Value, inout Transaction) -> Void
    ) {
        _ = reset
        self.ref = BoxRef(_GestureStateBox(initialValue: initialValue))
    }

    nonisolated public var wrappedValue: Value {
        ref.box.value
    }

    nonisolated public var projectedValue: GestureState<Value> {
        self
    }

    @MainActor
    func installState(into node: ViewNode, slot: Int) {
        if let existing = node.stateBackings[slot] as? _GestureStateBox<Value> {
            existing.ownerNode = node
            ref.box = existing
        } else {
            let persistent = ref.box
            persistent.ownerNode = node
            node.stateBackings[slot] = persistent
        }
    }
}

public extension GestureState where Value: ExpressibleByNilLiteral {
    nonisolated init(resetTransaction: Transaction = Transaction()) {
        self.ref = BoxRef(_GestureStateBox(initialValue: nil, resetTransaction: resetTransaction))
    }
}

public struct LongPressGesture: Gesture, Equatable, Hashable, Sendable {
    public typealias Body = Never
    public typealias Value = Bool

    public var minimumDuration: Double
    public var maximumDistance: CGFloat

    nonisolated public init(minimumDuration: Double = 0.5, maximumDistance: CGFloat = 10) {
        self.minimumDuration = minimumDuration
        self.maximumDistance = maximumDistance
    }
}

public struct SpatialTapGesture: Gesture, Equatable, Sendable {
    public typealias Body = Never
    public struct Value: Equatable, Sendable {
        public var location: CGPoint

        nonisolated public init(location: CGPoint = .zero) {
            self.location = location
        }
    }

    public var count: Int
    public var coordinateSpace: CoordinateSpace

    nonisolated public init(count: Int = 1, coordinateSpace: CoordinateSpace = .local) {
        self.count = count
        self.coordinateSpace = coordinateSpace
    }
}

public struct RotateGesture: Gesture, Equatable, Sendable {
    public typealias Body = Never
    public struct Value: Equatable, Sendable {
        public var time: Date
        public var rotation: Angle
        public var velocity: Angle
        public var startAnchor: UnitPoint
        public var startLocation: CGPoint

        nonisolated public init(
            time: Date = Date(),
            rotation: Angle = .zero,
            velocity: Angle = .zero,
            startAnchor: UnitPoint = .center,
            startLocation: CGPoint = .zero
        ) {
            self.time = time
            self.rotation = rotation
            self.velocity = velocity
            self.startAnchor = startAnchor
            self.startLocation = startLocation
        }
    }

    public var minimumAngleDelta: Angle

    nonisolated public init(minimumAngleDelta: Angle = .degrees(1)) {
        self.minimumAngleDelta = minimumAngleDelta
    }
}

public struct GestureStateGesture<Base: Gesture, State>: Gesture {
    public typealias Body = Never
    public typealias Value = Base.Value
    public let base: Base
    public let state: GestureState<State>
    public let body: (Base.Value, inout State, inout Transaction) -> Void

    nonisolated public init(
        base: Base,
        state: GestureState<State>,
        body: @escaping (Base.Value, inout State, inout Transaction) -> Void
    ) {
        self.base = base
        self.state = state
        self.body = body
    }

    @MainActor
    public func _applyUpdate(_ value: Base.Value) {
        var tx = state.box.resetTransaction
        body(value, &state.box.value, &tx)
        state.box.notifyChanged()
    }

    @MainActor
    public func _resetState() {
        state.box.resetAndNotify()
    }
}

public struct SimultaneousGesture<First: Gesture, Second: Gesture>: Gesture {
    public typealias Body = Never
    public struct Value {
        public var first: First.Value?
        public var second: Second.Value?
        nonisolated public init(first: First.Value? = nil, second: Second.Value? = nil) {
            self.first = first
            self.second = second
        }
    }

    public var first: First
    public var second: Second

    nonisolated public init(_ first: First, _ second: Second) {
        self.first = first
        self.second = second
    }
}

public struct SequenceGesture<First: Gesture, Second: Gesture>: Gesture {
    public typealias Body = Never
    public enum Value {
        case first(First.Value)
        case second(First.Value, Second.Value?)
    }

    public var first: First
    public var second: Second

    nonisolated public init(_ first: First, _ second: Second) {
        self.first = first
        self.second = second
    }
}

public struct ExclusiveGesture<First: Gesture, Second: Gesture>: Gesture {
    public typealias Body = Never
    public enum Value {
        case first(First.Value)
        case second(Second.Value)
    }

    public var first: First
    public var second: Second

    nonisolated public init(_ first: First, _ second: Second) {
        self.first = first
        self.second = second
    }
}

public extension Gesture {
    nonisolated func updating<State>(
        _ state: GestureState<State>,
        body: @escaping (Self.Value, inout State, inout Transaction) -> Void
    ) -> GestureStateGesture<Self, State> {
        GestureStateGesture(base: self, state: state, body: body)
    }

    nonisolated func simultaneously<Other: Gesture>(with other: Other) -> SimultaneousGesture<Self, Other> {
        SimultaneousGesture(self, other)
    }

    nonisolated func sequenced<Other: Gesture>(before other: Other) -> SequenceGesture<Self, Other> {
        SequenceGesture(self, other)
    }

    nonisolated func exclusively<Other: Gesture>(before other: Other) -> ExclusiveGesture<Self, Other> {
        ExclusiveGesture(self, other)
    }
}

// MARK: - ListSectionSpacing

private struct ListSectionSpacingKey: EnvironmentKey {
    static var defaultValue: Double? { nil }
}

extension EnvironmentValues {
    /// Between the sections of lists and forms, if not the platform's.
    var listSectionSpacing: Double? {
        get { self[ListSectionSpacingKey.self] }
        set { self[ListSectionSpacingKey.self] = newValue }
    }
}

private struct MinListRowHeightKey: EnvironmentKey {
    static var defaultValue: Double? { nil }
}

public extension EnvironmentValues {
    /// The least height of a row in a list.
    var defaultMinListRowHeight: CGFloat {
        get {
            #if os(Android)
            CGFloat(minListRowHeight ?? 48)
            #else
            CGFloat(minListRowHeight ?? 0)
            #endif
        }
        set {
            #if os(Windows)
            _hasNoEffectYet("defaultMinListRowHeight")
            #endif
            minListRowHeight = max(0, Double(newValue))
        }
    }

    /// What the app set, if it did.
    internal var minListRowHeight: Double? {
        get { self[MinListRowHeightKey.self] }
        set { self[MinListRowHeightKey.self] = newValue }
    }
}

public enum ListSectionSpacing: Equatable, Hashable, Sendable {
    case `default`
    case compact
    case custom(Double)

    var points: Double? {
        switch self {
        case .default: nil
        case .compact: 8
        case .custom(let spacing): max(0, spacing)
        }
    }
}

public extension View {
    func listSectionSpacing(_ spacing: ListSectionSpacing) -> some View {
        sectionSpacing(spacing.points)
    }

    func listSectionSpacing(_ spacing: CGFloat) -> some View {
        sectionSpacing(max(0, Double(spacing)))
    }

    private func sectionSpacing(_ spacing: Double?) -> some View {
        #if os(Windows)
        _hasNoEffectYet("listSectionSpacing")
        #endif
        return transformEnvironment(\.listSectionSpacing) { $0 = spacing }
    }
}

// MARK: - CoordinateSpaceProtocol & .coordinateSpace

public protocol CoordinateSpaceProtocol {
    var coordinateSpace: CoordinateSpace { get }
}

public struct NamedCoordinateSpace: CoordinateSpaceProtocol, Equatable, Hashable, Sendable {
    public let name: String

    nonisolated public init(_ name: some Hashable) {
        self.name = String(describing: name)
    }

    nonisolated public var coordinateSpace: CoordinateSpace {
        .named(name)
    }

    nonisolated public static func named(_ name: some Hashable) -> NamedCoordinateSpace {
        NamedCoordinateSpace(name)
    }
}

public struct GlobalCoordinateSpace: CoordinateSpaceProtocol, Equatable, Hashable, Sendable {
    nonisolated public init() {}
    nonisolated public var coordinateSpace: CoordinateSpace { .global }
}

public struct LocalCoordinateSpace: CoordinateSpaceProtocol, Equatable, Hashable, Sendable {
    nonisolated public init() {}
    nonisolated public var coordinateSpace: CoordinateSpace { .local }
}

public extension CoordinateSpaceProtocol where Self == NamedCoordinateSpace {
    nonisolated static func named(_ name: some Hashable) -> NamedCoordinateSpace {
        NamedCoordinateSpace(name)
    }
}

public extension CoordinateSpaceProtocol where Self == GlobalCoordinateSpace {
    nonisolated static var global: GlobalCoordinateSpace { GlobalCoordinateSpace() }
}

public extension CoordinateSpaceProtocol where Self == LocalCoordinateSpace {
    nonisolated static var local: LocalCoordinateSpace { LocalCoordinateSpace() }
}

public extension GeometryProxy {
    func frame(in coordinateSpace: some CoordinateSpaceProtocol) -> CGRect {
        frame(in: coordinateSpace.coordinateSpace)
    }
}

public extension View {
    func coordinateSpace<T: Hashable>(name: T) -> CoordinateSpaceView<Self> {
        CoordinateSpaceView(content: self, name: String(describing: name))
    }

    func coordinateSpace(_ name: NamedCoordinateSpace) -> CoordinateSpaceView<Self> {
        CoordinateSpaceView(content: self, name: name.name)
    }
}

// MARK: - Accessibility Adjustable Action

public enum AccessibilityAdjustmentDirection: Equatable, Hashable, Sendable {
    case increment
    case decrement
}

public extension View {
    func accessibilityAdjustableAction(_ handler: @escaping @MainActor (AccessibilityAdjustmentDirection) -> Void) -> ModifierView<Self> {
        _accessibilityAction(.adjustable, name: "") { handler($0 ? .increment : .decrement) }
    }
}

// MARK: - System Chrome, Hover, Pointer, Scroll Bounce, Container Background, Text & Window Toolbar Modifiers

public enum HoverEffect: Equatable, Hashable, Sendable {
    case automatic
    case highlight
    case lift
}

public enum HorizontalDirection: Int8, CaseIterable, Codable, Sendable {
    case leading, trailing

    public struct Set: OptionSet, Sendable {
        public let rawValue: Int8
        nonisolated public init(rawValue: Int8) { self.rawValue = rawValue }
        nonisolated public init(_ direction: HorizontalDirection) { rawValue = 1 << direction.rawValue }
        public static let leading = Set(.leading), trailing = Set(.trailing)
        public static let all: Set = [.leading, .trailing]
    }
}

public enum VerticalDirection: Int8, CaseIterable, Codable, Sendable {
    case up, down

    public struct Set: OptionSet, Sendable {
        public let rawValue: Int8
        nonisolated public init(rawValue: Int8) { self.rawValue = rawValue }
        nonisolated public init(_ direction: VerticalDirection) { rawValue = 1 << direction.rawValue }
        public static let up = Set(.up), down = Set(.down)
        public static let all: Set = [.up, .down]
    }
}

public struct PointerStyle: Equatable, Hashable, Sendable {
    public let rawValue: String
    nonisolated public init(_ rawValue: String) { self.rawValue = rawValue }

    public static let `default` = PointerStyle("default")
    public static let link = PointerStyle("link")
    public static let horizontalText = PointerStyle("horizontalText")
    public static let verticalText = PointerStyle("verticalText")
    public static let grabIdle = PointerStyle("grabIdle")
    public static let grabActive = PointerStyle("grabActive")
    public static let rowResize = PointerStyle("rowResize")
    public static let columnResize = PointerStyle("columnResize")
    public static let frameResize = PointerStyle("frameResize")
    public static let zoomIn = PointerStyle("zoomIn")
    public static let zoomOut = PointerStyle("zoomOut")
    public static let rectSelection = PointerStyle("rectSelection")
    /// The arrows say where the column can go; hosts show the ones for both sides.
    public static func columnResize(directions: HorizontalDirection.Set) -> PointerStyle { .columnResize }
    public static func rowResize(directions: VerticalDirection.Set) -> PointerStyle { .rowResize }
}

public enum ScrollBounceBehavior: Equatable, Hashable, Sendable {
    case automatic
    case always
    case basedOnSize
}

public struct ContainerBackgroundPlacement: Equatable, Hashable, Sendable {
    public let rawValue: String
    nonisolated public init(_ rawValue: String) { self.rawValue = rawValue }

    public static let automatic = ContainerBackgroundPlacement("automatic")
    public static let navigation = ContainerBackgroundPlacement("navigation")
    public static let tabView = ContainerBackgroundPlacement("tabView")
    public static let window = ContainerBackgroundPlacement("window")
    public static let sheet = ContainerBackgroundPlacement("sheet")
}

public protocol WindowToolbarStyle: Sendable {}

public struct AutomaticWindowToolbarStyle: WindowToolbarStyle, Equatable, Hashable, Sendable {
    nonisolated public init() {}
}

public struct UnifiedWindowToolbarStyle: WindowToolbarStyle, Equatable, Hashable, Sendable {
    public let showsTitle: Bool
    nonisolated public init(showsTitle: Bool = true) { self.showsTitle = showsTitle }
}

public struct UnifiedCompactWindowToolbarStyle: WindowToolbarStyle, Equatable, Hashable, Sendable {
    public let showsTitle: Bool
    nonisolated public init(showsTitle: Bool = true) { self.showsTitle = showsTitle }
}

public struct ExpandedWindowToolbarStyle: WindowToolbarStyle, Equatable, Hashable, Sendable {
    nonisolated public init() {}
}

public extension WindowToolbarStyle where Self == AutomaticWindowToolbarStyle {
    nonisolated static var automatic: AutomaticWindowToolbarStyle { AutomaticWindowToolbarStyle() }
}

public extension WindowToolbarStyle where Self == UnifiedWindowToolbarStyle {
    nonisolated static var unified: UnifiedWindowToolbarStyle { UnifiedWindowToolbarStyle() }
    nonisolated static func unified(showsTitle: Bool) -> UnifiedWindowToolbarStyle {
        UnifiedWindowToolbarStyle(showsTitle: showsTitle)
    }
}

public extension WindowToolbarStyle where Self == UnifiedCompactWindowToolbarStyle {
    nonisolated static var unifiedCompact: UnifiedCompactWindowToolbarStyle { UnifiedCompactWindowToolbarStyle() }
    nonisolated static func unifiedCompact(showsTitle: Bool) -> UnifiedCompactWindowToolbarStyle {
        UnifiedCompactWindowToolbarStyle(showsTitle: showsTitle)
    }
}

public extension WindowToolbarStyle where Self == ExpandedWindowToolbarStyle {
    nonisolated static var expanded: ExpandedWindowToolbarStyle { ExpandedWindowToolbarStyle() }
}

public extension View {
    func statusBarHidden(_ hidden: Bool = true) -> Self {
        _ = hidden
        return self
    }

    func persistentSystemOverlays(_ visibility: Visibility) -> Self {
        _ = visibility
        return self
    }

    func hoverEffect(_ effect: HoverEffect = .automatic, isEnabled: Bool = true) -> Self {
        _ = (effect, isEnabled)
        return self
    }

    func hoverEffectGroup() -> Self { self }

    func importsItemProviders(
        _ contentTypes: [UTType], onImport: @escaping ([NSItemProvider]) -> Bool
    ) -> Self {
        _ = (contentTypes, onImport)
        _hasNoEffectYet()
        return self
    }

    func exportsItemProviders(_ contentTypes: [UTType], onExport: @escaping () -> [NSItemProvider]) -> Self {
        _ = (contentTypes, onExport)
        _hasNoEffectYet()
        return self
    }

    /// Where scroll views and lists start, and stay while they grow: `.bottom` for a chat.
    func defaultScrollAnchor(_ anchor: UnitPoint?) -> ModifierView<Self> {
        ModifierView(content: self) { $0.scrollAnchor = .some(anchor) }
    }

    func pointerStyle(_ style: PointerStyle?) -> ModifierView<Self> {
        #if os(Windows)
        _hasNoEffectYet()
        #endif
        return ModifierView(content: self) { $0.pointerStyle = $0.pointerStyle ?? style?.rawValue }
    }

    /// Behind the whole page, window or sheet that this view is the content of, up to its title bar.
    func containerBackground<S: ShapeStyle>(_ style: S, for placement: ContainerBackgroundPlacement) -> some View {
        containerBackground(for: placement) { Rectangle().fill(style) }
    }

    func containerBackground<V: View>(
        for placement: ContainerBackgroundPlacement,
        alignment: Alignment = .center,
        @ViewBuilder content: () -> V
    ) -> some View {
        _ = placement
        let background = content()
        return frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(alignment: alignment) { background.ignoresSafeArea() }
    }

    /// Only for `@Environment(\.allowsTightening)`: other toolkits don't move letters closer to fit a line.
    func allowsTightening(_ flag: Bool) -> some View {
        environment(\.allowsTightening, flag)
    }

    func windowToolbarStyle<S: WindowToolbarStyle>(_ style: S) -> Self {
        _ = style
        return self
    }
}

public extension Scene {
    func windowToolbarStyle<S: WindowToolbarStyle>(_ style: S) -> Self {
        _ = style
        return self
    }
}

// MARK: - Legacy Drag & Drop (`NSItemProvider` shim on non-Apple, `DropDelegate`, `.onDrag`, `.onDrop`)

#if !(os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS))
public enum NSItemProviderRepresentationVisibility: Int, Sendable {
    case all = 0, team = 1, group = 2, ownProcess = 3
}

public final class NSItemProvider: @unchecked Sendable {
    public typealias DataLoader = @Sendable (@escaping @Sendable (Data?, (any Error)?) -> Void) -> Progress?

    private let lock = NSLock()
    private var representations: [(type: String, load: DataLoader)] = []
    private var name: String?
    /// What `loadItem` hands over, for providers made of an object.
    private let item: Any?

    public var registeredTypeIdentifiers: [String] { lock.withLock { representations.map(\.type) } }

    public var suggestedName: String? {
        get { lock.withLock { name } }
        set { lock.withLock { name = newValue } }
    }

    nonisolated public init() { item = nil }

    nonisolated private init(item: Any?, data: Data?, types: [String]) {
        self.item = item
        self.representations = types.map { type in (type, { $0(data, data == nil ? Self.noData(type) : nil); return nil }) }
    }

    nonisolated public convenience init(object: String) {
        self.init(item: object, data: Data(object.utf8), types: [UTType.utf8PlainText.identifier, UTType.plainText.identifier])
    }

    nonisolated public convenience init(object: NSString) { self.init(object: String(describing: object)) }

    nonisolated public convenience init?(contentsOf fileURL: URL?) {
        guard let fileURL else { return nil }
        self.init(item: fileURL, data: try? Data(contentsOf: fileURL), types: [UTType.fileURL.identifier, UTType.url.identifier])
    }

    nonisolated public convenience init(item: (any Sendable)?, typeIdentifier: String?) {
        let data = item as? Data ?? (item as? String).map { Data($0.utf8) } ?? (item as? URL)?.absoluteString.data(using: .utf8)
        self.init(item: item, data: data, types: typeIdentifier.map { [$0] } ?? [])
    }

    nonisolated private static func noData(_ type: String) -> any Error {
        NSError(domain: "NSItemProviderErrorDomain", code: -1000, userInfo: [
            NSLocalizedDescriptionKey: "Cannot load representation of type \(type)",
        ])
    }

    nonisolated private func loader(for identifier: String) -> DataLoader? {
        lock.withLock { representations }.first { Self.type($0.type, conformsTo: identifier) }?.load
    }

    nonisolated private static func type(_ identifier: String, conformsTo other: String) -> Bool {
        guard identifier != other else { return true }
        guard let type = UTType(identifier), let wanted = UTType(other) else { return false }
        return type.conforms(to: wanted)
    }

    nonisolated public func hasItemConformingToTypeIdentifier(_ typeIdentifier: String) -> Bool {
        loader(for: typeIdentifier) != nil
    }

    /// Data that is made when someone asks for it.
    nonisolated public func registerDataRepresentation(
        forTypeIdentifier typeIdentifier: String, visibility: NSItemProviderRepresentationVisibility, loadHandler: @escaping DataLoader
    ) {
        _ = visibility
        lock.withLock { representations.append((typeIdentifier, loadHandler)) }
    }

    nonisolated public func registerDataRepresentation(
        for contentType: UTType, visibility: NSItemProviderRepresentationVisibility = .all, loadHandler: @escaping DataLoader
    ) {
        registerDataRepresentation(forTypeIdentifier: contentType.identifier, visibility: visibility, loadHandler: loadHandler)
    }

    nonisolated public func loadItem(
        forTypeIdentifier typeIdentifier: String,
        options: [AnyHashable: Any]? = nil,
        completionHandler: (@Sendable (Any?, (any Error)?) -> Void)?
    ) {
        _ = options
        if let item, hasItemConformingToTypeIdentifier(typeIdentifier) {
            completionHandler?(item, nil)
        } else {
            loadDataRepresentation(forTypeIdentifier: typeIdentifier) { completionHandler?($0, $1) }
        }
    }

    @discardableResult
    nonisolated public func loadDataRepresentation(
        forTypeIdentifier typeIdentifier: String,
        completionHandler: @escaping @Sendable (Data?, (any Error)?) -> Void
    ) -> Progress {
        if let load = loader(for: typeIdentifier) { return load(completionHandler) ?? Progress(totalUnitCount: 1) }
        completionHandler(nil, Self.noData(typeIdentifier))
        return Progress(totalUnitCount: 1)
    }

    @discardableResult
    nonisolated public func loadDataRepresentation(
        for contentType: UTType, completionHandler: @escaping @Sendable (Data?, (any Error)?) -> Void
    ) -> Progress {
        loadDataRepresentation(forTypeIdentifier: contentType.identifier, completionHandler: completionHandler)
    }
}
#endif

public enum DropOperation: Equatable, Hashable, Sendable {
    case cancel
    case forbidden
    case copy
    case move
}

public struct DropProposal: Equatable, Hashable, Sendable {
    public let operation: DropOperation

    nonisolated public init(operation: DropOperation) {
        self.operation = operation
    }
}

public struct DropInfo: @unchecked Sendable {
    public let location: CGPoint
    private let types: [String]
    private let providers: [NSItemProvider]

    nonisolated public init(
        location: CGPoint = .zero,
        types: [String] = [],
        providers: [NSItemProvider] = []
    ) {
        self.location = location
        self.types = types
        self.providers = providers
    }

    nonisolated public func hasItemsConforming(to contentTypes: [UTType]) -> Bool {
        let identifiers = Set(contentTypes.map(\.identifier))
        return types.contains { identifiers.contains($0) }
    }

    nonisolated public func hasItemsConforming(to contentTypes: [String]) -> Bool {
        let identifiers = Set(contentTypes)
        return types.contains { identifiers.contains($0) }
    }

    nonisolated public func itemProviders(for contentTypes: [UTType]) -> [NSItemProvider] {
        _ = contentTypes
        return providers
    }

    nonisolated public func itemProviders(for contentTypes: [String]) -> [NSItemProvider] {
        _ = contentTypes
        return providers
    }
}

@MainActor @preconcurrency
public protocol DropDelegate {
    func validateDrop(info: DropInfo) -> Bool
    func performDrop(info: DropInfo) -> Bool
    func dropEntered(info: DropInfo)
    func dropUpdated(info: DropInfo) -> DropProposal?
    func dropExited(info: DropInfo)
}

public extension DropDelegate {
    func validateDrop(info: DropInfo) -> Bool { _ = info; return true }
    func dropEntered(info: DropInfo) { _ = info }
    func dropUpdated(info: DropInfo) -> DropProposal? { _ = info; return nil }
    func dropExited(info: DropInfo) { _ = info }
}

private func _makeStringItemProvider(_ value: String) -> NSItemProvider {
    #if os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)
    return NSItemProvider(object: value as NSString)
    #else
    return NSItemProvider(object: value)
    #endif
}

public extension View {
    func onDrag(_ data: @escaping () -> NSItemProvider) -> ModifierView<Self> {
        _ = data
        return ModifierView(content: self) { $0.dragPayload = "" }
    }

    func onDrag<V: View>(
        _ data: @escaping () -> NSItemProvider,
        @ViewBuilder preview: () -> V
    ) -> ModifierView<Self> {
        _ = (data, preview)
        return ModifierView(content: self) { $0.dragPayload = "" }
    }

    func onDrop(of supportedContentTypes: [UTType], delegate: any DropDelegate) -> DropDestinationModifierView<Self> {
        let identifiers = supportedContentTypes.map(\.identifier)
        return DropDestinationModifierView(
            content: self,
            onDrop: { items, point in
                let providers = items.map(_makeStringItemProvider)
                let info = DropInfo(
                    location: CGPoint(x: point.x, y: point.y),
                    types: identifiers,
                    providers: providers
                )
                guard delegate.validateDrop(info: info) else { return false }
                return delegate.performDrop(info: info)
            },
            isTargeted: nil
        )
    }

    func onDrop(
        of supportedContentTypes: [UTType],
        isTargeted: Binding<Bool>?,
        perform action: @escaping @MainActor ([NSItemProvider]) -> Bool
    ) -> DropDestinationModifierView<Self> {
        _ = supportedContentTypes
        let targetCallback: (@MainActor @Sendable (Bool) -> Void)? = isTargeted.map { binding in
            { @MainActor @Sendable targeted in binding.wrappedValue = targeted }
        }
        return DropDestinationModifierView(
            content: self,
            onDrop: { items, _ in
                let providers = items.map(_makeStringItemProvider)
                return action(providers)
            },
            isTargeted: targetCallback
        )
    }

    func onDrop(
        of supportedContentTypes: [UTType],
        isTargeted: Binding<Bool>?,
        perform action: @escaping @MainActor ([NSItemProvider], CGPoint) -> Bool
    ) -> DropDestinationModifierView<Self> {
        _ = supportedContentTypes
        let targetCallback: (@MainActor @Sendable (Bool) -> Void)? = isTargeted.map { binding in
            { @MainActor @Sendable targeted in binding.wrappedValue = targeted }
        }
        return DropDestinationModifierView(
            content: self,
            onDrop: { items, point in
                let providers = items.map(_makeStringItemProvider)
                return action(providers, CGPoint(x: point.x, y: point.y))
            },
            isTargeted: targetCallback
        )
    }
}
