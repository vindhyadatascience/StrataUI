import Foundation
import Observation

// MARK: - ColorScheme & Size Classes

public enum ColorScheme: String, CaseIterable, Equatable, Hashable, Sendable {
    case light
    case dark
}

public enum UserInterfaceSizeClass: String, Equatable, Hashable, Sendable {
    case compact
    case regular
}

public struct DismissAction: @unchecked Sendable {
    private let action: @MainActor () -> Void

    public init(_ action: @escaping @MainActor () -> Void = {}) {
        self.action = action
    }

    @MainActor
    public func callAsFunction() {
        action()
    }
}

public struct OpenWindowAction: @unchecked Sendable {
    private let handler: @MainActor (_ id: String?, _ value: AnyHashable?) -> Void

    public init(_ handler: @escaping @MainActor (_ id: String?, _ value: AnyHashable?) -> Void = { _, _ in }) {
        self.handler = handler
    }

    @MainActor
    public func callAsFunction(id: String) {
        handler(id, nil)
    }

    @MainActor
    public func callAsFunction<D: Hashable>(value: D) {
        handler(nil, AnyHashable(value))
    }

    @MainActor
    public func callAsFunction<D: Hashable>(id: String, value: D) {
        handler(id, AnyHashable(value))
    }
}

public struct OpenURLAction: @unchecked Sendable {
    public struct Result: Sendable {
        fileprivate enum Outcome { case handled, discarded, system(URL?) }
        fileprivate let outcome: Outcome

        public static let handled = Result(outcome: .handled)
        public static let discarded = Result(outcome: .discarded)
        /// Leaves the URL to the system.
        public static let systemAction = Result(outcome: .system(nil))
        /// Leaves another URL to the system.
        public static func systemAction(_ url: URL) -> Result { Result(outcome: .system(url)) }
    }

    private let handler: @MainActor (URL) -> Result

    /// Opens the URL in the app the system has for it.
    init() {
        handler = { _ in .systemAction }
    }

    public init(handler: @escaping @MainActor (URL) -> Result) {
        self.handler = handler
    }

    @MainActor
    public func callAsFunction(_ url: URL) {
        callAsFunction(url) { _ in }
    }

    /// `completion` gets whether the URL was opened.
    @MainActor
    public func callAsFunction(_ url: URL, completion: @escaping (Bool) -> Void) {
        switch handler(url).outcome {
        case .handled: completion(true)
        case .discarded: completion(false)
        case .system(let other): completion(TepPlatformURLOpener.open(other ?? url))
        }
    }
}

/// Legacy SwiftUI `PresentationMode` backing `@Environment(\.presentationMode)`.
public struct PresentationMode: @unchecked Sendable {
    public var isPresented: Bool
    private let dismissAction: @MainActor () -> Void

    nonisolated public init(isPresented: Bool = true, dismiss: @escaping @MainActor () -> Void = {}) {
        self.isPresented = isPresented
        self.dismissAction = dismiss
    }

    @MainActor
    public mutating func dismiss() {
        isPresented = false
        dismissAction()
    }
}

/// SwiftUI `EditMode` indicating whether a `List` or screen is in editing mode.
public enum EditMode: Hashable, Sendable {
    case inactive
    case transient
    case active

    public var isEditing: Bool {
        self != .inactive
    }
}

final class _EditModeStorage: @unchecked Sendable {
    var mode: EditMode = .inactive {
        didSet {
            guard oldValue != mode else { return }
            let callbacks = Array(observers.values)
            for cb in callbacks {
                MainActor.assumeIsolated { cb() }
            }
        }
    }
    private var observers: [UInt64: @MainActor () -> Void] = [:]

    nonisolated init() {}

    @MainActor
    func observe(nodeID: UInt64, onChange: @escaping @MainActor () -> Void) {
        observers[nodeID] = onChange
    }

    @MainActor
    func removeObserver(nodeID: UInt64) {
        observers.removeValue(forKey: nodeID)
    }
}

private struct EditModeKey: EnvironmentKey {
    static let defaultValue: Binding<EditMode>? = nil
}

// MARK: - EnvironmentKey & EnvironmentValues

public protocol EnvironmentKey {
    associatedtype Value
    static var defaultValue: Value { get }
}

private struct IsEnabledKey: EnvironmentKey {
    static let defaultValue: Bool = true
}

private struct ColorSchemeKey: EnvironmentKey {
    static let defaultValue: ColorScheme = .light
}

private struct FontEnvironmentKey: EnvironmentKey {
    static let defaultValue: Font? = nil
}

private struct HorizontalSizeClassKey: EnvironmentKey {
    static let defaultValue: UserInterfaceSizeClass? = .regular
}

private struct VerticalSizeClassKey: EnvironmentKey {
    static let defaultValue: UserInterfaceSizeClass? = .regular
}

private struct ForegroundPaintKey: EnvironmentKey {
    static var defaultValue: _ShapePaint? { nil }
}

private struct ForegroundLevelsKey: EnvironmentKey {
    static var defaultValue: [ColorValue] { [] }
}

private struct ForegroundStyleKey: EnvironmentKey {
    static let defaultValue: ColorValue? = nil
}

private struct TintColorKey: EnvironmentKey {
    static let defaultValue: ColorValue? = nil
}

private struct DefaultTabViewStyleKey: EnvironmentKey {
    static let defaultValue: String? = nil
}

public struct EnvironmentValues {
    private var storage = _EnvironmentStorage()
    public var dismiss: DismissAction = DismissAction()
    public var openWindow: OpenWindowAction = OpenWindowAction()
    public var openURL: OpenURLAction = OpenURLAction()
    var navigationCoordinator: NavigationCoordinator? = nil
    /// The size of the window this is in, and the sides that a container has set for its content.
    var windowSize: WindowSize? = nil
    var ownViewportWidth: CGFloat? = nil
    var ownViewportHeight: CGFloat? = nil
    /// The size of the `GeometryReader` this is in.
    var container: ContainerSize? = nil
    /// The leading column of a `NavigationSplitView` this is in, for its links.
    var leadingColumn: _LeadingColumn? = nil
    /// The same for its `List`, but not for lists in that list's rows.
    var selectingColumn: _LeadingColumn? = nil
    /// Set by `.navigationViewStyle(.stack)`.
    var navigationViewIsStack = false
    /// The enclosing `List(selection:)`, for its rows: a `NavigationLink(value:)` inside one selects
    /// its value instead of pushing it.
    var listSelection: _ListSelection? = nil
    /// The same, for what numbers the rows by their ids.
    var listOfRows: _ListSelection? = nil
    /// The same for the tags of rows, in a `List` with a `Set` selection.
    var listOfTags: _ListSelection? = nil
    /// The same, for the rows of a section that is itself made for an id.
    var listOfSectionRows: _ListSelection? = nil
    /// Set by `.contextMenu(forSelectionType:)` for the list in it, and by that list for its rows.
    var selectionMenu: _SelectionMenu? = nil
    var rowMenu: (@MainActor (AnyHashable) -> _RowMenu?)? = nil
    /// Styles a container passes to the controls and text inside it.
    var inheritedStyles = _SharedStyles()
    /// The window this is in, if the host has windows.
    public var hostWindow: TepHostWindow? = nil
    /// Shows a document in a window of its own. False if there can't be one.
    var openDocumentWindow: _DocumentWindowOpener? = nil
    /// A direction that a view set for what is in it, if it isn't the app's.
    var ownLayoutDirection: LayoutDirection? = nil
    /// The `.coordinateSpace`s this is in.
    var coordinateSpaces: [String: PositionSource] = [:]
    /// A Label in a ContentUnavailableView's label slot shows a large icon above its title.
    var stacksLabels = false
    var autoDismissOnButtonAction: (@MainActor () -> Void)? = nil
    var listOnDelete: (@MainActor (IndexSet) -> Void)? = nil
    var listOnMove: (@MainActor (IndexSet, Int) -> Void)? = nil
    var defaultEditModeStorage: _EditModeStorage

    public init() {
        self.defaultEditModeStorage = _EditModeStorage()
    }

    /// Legacy `@Environment(\.presentationMode)` bridged to `dismiss`.
    @MainActor
    public var presentationMode: Binding<PresentationMode> {
        let action = dismiss
        return Binding<PresentationMode>(
            get: { PresentationMode(isPresented: true, dismiss: { action() }) },
            set: { _ in }
        )
    }

    /// Binding to the active `EditMode` for `EditButton` and editable `List`/`ForEach` rows.
    @MainActor
    public var editMode: Binding<EditMode>? {
        get {
            if let explicit = self[EditModeKey.self] {
                return explicit
            }
            let box = defaultEditModeStorage
            return Binding<EditMode>(
                get: { box.mode },
                set: { box.mode = $0 }
            )
        }
        set {
            self[EditModeKey.self] = newValue
        }
    }

    public subscript<K: EnvironmentKey>(key: K.Type) -> K.Value {
        get {
            // Unwrapped first: "nothing there" cast to an optional Value would be nil, not the default.
            guard let stored = storage.values[ObjectIdentifier(key)] else { return K.defaultValue }
            return (stored as? K.Value) ?? K.defaultValue
        }
        set {
            storage.values[ObjectIdentifier(key)] = newValue
        }
    }

    public subscript<T: AnyObject>(objectType: T.Type) -> T? {
        get {
            storage.objects[ObjectIdentifier(objectType)] as? T
        }
        set {
            let key = ObjectIdentifier(objectType)
            if let newValue {
                storage.objects[key] = newValue
            } else {
                storage.objects.removeValue(forKey: key)
            }
        }
    }

    public var isEnabled: Bool {
        get { self[IsEnabledKey.self] }
        set { self[IsEnabledKey.self] = newValue }
    }

    public var colorScheme: ColorScheme {
        get { self[ColorSchemeKey.self] }
        set { self[ColorSchemeKey.self] = newValue }
    }

    public var font: Font? {
        get { self[FontEnvironmentKey.self] }
        set { self[FontEnvironmentKey.self] = newValue }
    }

    public var horizontalSizeClass: UserInterfaceSizeClass? {
        get { self[HorizontalSizeClassKey.self] }
        set { self[HorizontalSizeClassKey.self] = newValue }
    }

    public var verticalSizeClass: UserInterfaceSizeClass? {
        get { self[VerticalSizeClassKey.self] }
        set { self[VerticalSizeClassKey.self] = newValue }
    }

    public var foregroundColor: ColorValue? {
        get { self[ForegroundStyleKey.self] }
        set {
            self[ForegroundStyleKey.self] = newValue
            foregroundPaint = nil
            let levels = newValue?.levels(in: foregroundLevels) ?? []
            if levels != foregroundLevels { foregroundLevels = levels }
        }
    }

    /// What `.primary`, `.secondary` and so on stand for here, if a style is set.
    var foregroundLevels: [ColorValue] {
        get { self[ForegroundLevelsKey.self] }
        set { self[ForegroundLevelsKey.self] = newValue }
    }

    /// The gradient whose first color is `foregroundColor`. Set after it.
    var foregroundPaint: _ShapePaint? {
        get { self[ForegroundPaintKey.self] }
        set { self[ForegroundPaintKey.self] = newValue }
    }

    public var tintColor: ColorValue? {
        get { self[TintColorKey.self] }
        set { self[TintColorKey.self] = newValue }
    }

    /// App-level default `TabViewStyle` name (`"sidebarAdaptable"`, `"tabBarOnly"`, `"page"`,
    /// or `nil` / `"automatic"` for each platform's native default).
    public var defaultTabViewStyle: String? {
        get { self[DefaultTabViewStyleKey.self] }
        set { self[DefaultTabViewStyleKey.self] = newValue }
    }
}

// MARK: - Internal State & Environment Property Installation Protocols

@MainActor
protocol StatePropertyInstallable {
    func installState(into node: ViewNode, slot: Int)
}

@MainActor
protocol EnvironmentPropertyInstallable {
    func installEnvironment(_ values: EnvironmentValues)
    /// Installs these for a view that keeps the body it has. False if it needs another one for them in any case.
    func follow(_ values: EnvironmentValues) -> Bool
}

extension EnvironmentPropertyInstallable {
    func follow(_ values: EnvironmentValues) -> Bool { false }
}

// MARK: - @State

/// State that a view can have back after it was unmounted.
@MainActor
protocol LastingState: AnyObject {
    func attach(to node: ViewNode)
}

@MainActor
final class StateBacking<Value>: LastingState {
    var value: Value
    var onDidSet: (@MainActor () -> Void)?
    /// The views that read this through a binding. Those between them and the one it belongs to can be left alone.
    private var readers: [ObjectIdentifier: WeakNode] = [:]

    private weak var owner: ViewNode?
    /// Whether the value is one from before, for an update that comes before the last change.
    private var isTakenBack = false

    private struct WeakNode { weak var node: ViewNode? }

    private struct Write: _StateWrite {
        let backing: StateBacking
        let old: Value, new: Value

        func undo() { (backing.value, backing.isTakenBack) = (old, true) }
        /// What an update has set meanwhile, as in `onChange`, stays.
        func redo() { if backing.isTakenBack { backing.value = new } }
        func followed(by later: any _StateWrite) -> any _StateWrite {
            Write(backing: backing, old: old, new: (later as? Write)?.new ?? new)
        }
    }

    init(initialValue: Value) {
        self.value = initialValue
    }

    func set(_ newValue: Value) {
        owner?.reconciler?.note(Write(backing: self, old: value, new: newValue), of: self)
        isTakenBack = false
        value = newValue
        onDidSet?()
        for (id, reader) in readers {
            if let node = reader.node { node.markDirty() } else { readers[id] = nil }
        }
    }

    func readThroughBinding() -> Value {
        if let node = Reconciler.reader { readers[ObjectIdentifier(node)] = WeakNode(node: node) }
        return value
    }

    func attach(to node: ViewNode) {
        owner = node
        onDidSet = { [weak node] in node?.markDirty() }
    }
}

@MainActor
final class StateLocation<Value> {
    var backing: StateBacking<Value>

    init(initialValue: Value) {
        self.backing = StateBacking(initialValue: initialValue)
    }
}

@propertyWrapper
@MainActor @preconcurrency
public struct State<Value>: StatePropertyInstallable {
    private let location: StateLocation<Value>

    public init(wrappedValue: Value) {
        self.location = StateLocation(initialValue: wrappedValue)
    }

    public init(initialValue: Value) {
        self.location = StateLocation(initialValue: initialValue)
    }

    public var wrappedValue: Value {
        get { location.backing.value }
        nonmutating set { location.backing.set(newValue) }
    }

    public var projectedValue: Binding<Value> {
        let loc = location
        return Binding(
            origin: _BindingOrigin(source: loc.backing),
            get: { loc.backing.readThroughBinding() },
            set: { loc.backing.set($0) }
        )
    }

    func installState(into node: ViewNode, slot: Int) {
        if let existing = node.stateBackings[slot] as? StateBacking<Value> {
            location.backing = existing
        } else {
            let backing = location.backing
            backing.attach(to: node)
            node.stateBackings[slot] = backing
        }
    }
}

// MARK: - @Binding

/// Where the value of a binding is: in an object that tells the views which read it of its changes.
struct _BindingOrigin: Equatable {
    let source: AnyObject
    /// The way from there: key paths and places in collections.
    var path: [AnyHashable] = []

    static func == (a: Self, b: Self) -> Bool { a.source === b.source && a.path == b.path }

    func appending(_ step: AnyHashable) -> Self { Self(source: source, path: path + [step]) }
}

@dynamicMemberLookup
@propertyWrapper
@MainActor @preconcurrency
public struct Binding<Value> {
    private let getter: @MainActor () -> Value
    private let setter: @MainActor (Value) -> Void
    /// Nil if it isn't known, as for one with an app's own closures.
    let origin: _BindingOrigin?

    public init(
        get: @escaping @MainActor () -> Value,
        set: @escaping @MainActor (Value) -> Void
    ) {
        self.init(origin: nil, get: get, set: set)
    }

    init(origin: _BindingOrigin?, get: @escaping @MainActor () -> Value, set: @escaping @MainActor (Value) -> Void) {
        self.origin = origin
        self.getter = get
        self.setter = set
    }

    public init(projectedValue: Binding<Value>) {
        self = projectedValue
    }

    public static func constant(_ value: Value) -> Binding<Value> {
        Binding(get: { value }, set: { _ in })
    }

    public var wrappedValue: Value {
        get {
            guard let node = Reconciler.bindingReader, let reconciler = node.reconciler else { return getter() }
            return reconciler.tracked(node, getter)
        }
        nonmutating set { setter(newValue) }
    }

    public var projectedValue: Binding<Value> {
        self
    }

    public subscript<Subject>(dynamicMember keyPath: WritableKeyPath<Value, Subject>) -> Binding<Subject> {
        let getParent = getter
        let setParent = setter
        return Binding<Subject>(
            origin: origin?.appending(keyPath),
            get: { getParent()[keyPath: keyPath] },
            set: { newValue in
                var copy = getParent()
                copy[keyPath: keyPath] = newValue
                setParent(copy)
            }
        )
    }
}

// MARK: - @Bindable (SwiftUI iOS 17+ / @Observable Two-Way Bindings)

@dynamicMemberLookup
@propertyWrapper
@MainActor @preconcurrency
public struct Bindable<Value> {
    public var wrappedValue: Value

    public var projectedValue: Bindable<Value> {
        self
    }

    public init(wrappedValue: Value) {
        self.wrappedValue = wrappedValue
    }

    public init(_ wrappedValue: Value) {
        self.wrappedValue = wrappedValue
    }

    public subscript<Subject>(
        dynamicMember keyPath: ReferenceWritableKeyPath<Value, Subject>
    ) -> Binding<Subject> where Value: AnyObject {
        let object = wrappedValue
        return Binding(
            // Others don't say when they change.
            origin: object is any Observation.Observable ? _BindingOrigin(source: object, path: [keyPath]) : nil,
            get: { object[keyPath: keyPath] },
            set: { object[keyPath: keyPath] = $0 }
        )
    }
}

// MARK: - @Environment

@MainActor
final class EnvironmentLocation {
    var values: EnvironmentValues = EnvironmentValues()

    /// While a view's body is evaluated: for each value it reads, whether that still is the same.
    static var reads: [@MainActor () -> Bool]?
}

@propertyWrapper
@MainActor @preconcurrency
public struct Environment<Value>: EnvironmentPropertyInstallable {
    private let resolver: @MainActor (EnvironmentValues) -> Value
    private let location = EnvironmentLocation()

    public init(_ keyPath: KeyPath<EnvironmentValues, Value>) {
        self.resolver = { $0[keyPath: keyPath] }
    }

    public init(_ objectType: Value.Type) where Value: AnyObject {
        self.resolver = { values in
            guard let object = values[objectType] else {
                fatalError("No object of type \(Value.self) found in EnvironmentValues. Inject it via .environment(_:).")
            }
            return object
        }
    }

    public init<T: AnyObject>(_ objectType: T.Type) where Value == T? {
        self.resolver = { values in
            values[objectType]
        }
    }

    public var wrappedValue: Value {
        let value = resolver(location.values)
        EnvironmentLocation.reads?.append { SameInputs.areSame(value, resolver(location.values)) }
        return value
    }

    func installEnvironment(_ values: EnvironmentValues) {
        location.values = values
    }

    /// What was read is compared by itself.
    func follow(_ values: EnvironmentValues) -> Bool {
        location.values = values
        return true
    }
}

// A binding to a collection is a collection of bindings: `ForEach($items)`, `$items[0].name`.

extension Binding: @MainActor Sequence where Value: MutableCollection {
    public typealias Element = Binding<Value.Element>
    public typealias Iterator = IndexingIterator<Binding<Value>>
    public typealias SubSequence = Slice<Binding<Value>>
}

extension Binding: @MainActor Collection where Value: MutableCollection {
    public typealias Index = Value.Index
    public typealias Indices = Value.Indices

    public var startIndex: Value.Index { wrappedValue.startIndex }
    public var endIndex: Value.Index { wrappedValue.endIndex }
    public var indices: Value.Indices { wrappedValue.indices }
    public func index(after i: Value.Index) -> Value.Index { wrappedValue.index(after: i) }
    public func formIndex(after i: inout Value.Index) { wrappedValue.formIndex(after: &i) }

    public subscript(position: Value.Index) -> Binding<Value.Element> {
        let whole = self
        return Binding<Value.Element>(origin: (position as? any Hashable).flatMap { origin?.appending(AnyHashable($0)) }, get: { whole.wrappedValue[position] }, set: { whole.wrappedValue[position] = $0 })
    }
}

extension Binding: @MainActor BidirectionalCollection where Value: BidirectionalCollection, Value: MutableCollection {
    public func index(before i: Value.Index) -> Value.Index { wrappedValue.index(before: i) }
    public func formIndex(before i: inout Value.Index) { wrappedValue.formIndex(before: &i) }
}

extension Binding: @MainActor RandomAccessCollection where Value: MutableCollection, Value: RandomAccessCollection {}
