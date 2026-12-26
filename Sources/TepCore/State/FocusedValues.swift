// `@FocusedValue` and `.focusedValue`: what the view with the focus offers to menus and toolbars.

import Foundation

public protocol FocusedValueKey {
    associatedtype Value
}

public struct FocusedValues {
    private var storage: [ObjectIdentifier: Any] = [:]
    nonisolated public init() {}
    public subscript<Key: FocusedValueKey>(key: Key.Type) -> Key.Value? {
        get { storage[ObjectIdentifier(key)] as? Key.Value }
        set { storage[ObjectIdentifier(key)] = newValue }
    }
}

/// What views offer to `@FocusedValue`. A view offers its value from when it is shown. Of several, the
/// one that last had the focus in it wins; before that, the one built last. (On Apple platforms a
/// `.focusedValue` counts only while the focus is in its view.) With several windows, only what is in the one in
/// front counts, as people use the menus of that one.
@MainActor
public final class FocusedValuesStore {
    public static let shared = FocusedValuesStore()

    private struct Offer {
        /// A view that is gone without a word can leave its address to another.
        weak var node: ViewNode?
        weak var window: _WindowActivity?
        var order: Int
        var lastFocus = 0
        /// Nil if the view offers nothing now.
        var apply: ((inout FocusedValues) -> Void)?
        var value: Any?
    }

    private struct Reader { weak var node: ViewNode? }

    private var own = FocusedValues()
    private var offers: [ObjectIdentifier: Offer] = [:]
    private var readers: [ObjectIdentifier: Reader] = [:]
    private var clock = 0

    private init() {}

    var hasOffers: Bool { offers.values.contains { $0.node != nil } }

    public var values: FocusedValues {
        get {
            var result = own
            let front = _WindowActivity.front
            for offer in offers.values.filter({ $0.node != nil && (front == nil || $0.window === front) }).sorted(by: { ($0.lastFocus, $0.order) < ($1.lastFocus, $1.order) }) { offer.apply?(&result) }
            return result
        }
        set {
            own = newValue
            tellReaders()
        }
    }

    func offer<Value>(_ value: Value?, at keyPath: WritableKeyPath<FocusedValues, Value?>, from node: ViewNode, in window: _WindowActivity? = nil) {
        let id = ObjectIdentifier(node)
        let old = offers[id].flatMap { $0.node === node ? $0 : nil }
        if old == nil { node.cleanupActions.append { [weak self] in self?.withdraw(id) } }
        clock += 1
        var offer = old ?? Offer(node: node, window: window, order: clock)
        offer.value = Self.comparable(value)
        offer.apply = value.map { value in { $0[keyPath: keyPath] = value } }
        offers[id] = offer
        guard let old, (old.apply == nil) == (value == nil) else { return tellReaders() }
        // Others that can't be compared are read anew when they are used.
        if let new = Self.comparable(value), let last = old.value, !Self.isEqual(new, last) { tellReaders() }
    }

    func gainedFocus(in nodes: [ViewNode]) {
        clock += 1
        for node in nodes { offers[ObjectIdentifier(node)]?.lastFocus = clock }
        tellReaders()
    }

    func addReader(_ node: ViewNode) {
        readers[ObjectIdentifier(node)] = Reader(node: node)
    }

    func windowChanged() {
        if !offers.isEmpty { tellReaders() }
    }

    private func withdraw(_ id: ObjectIdentifier) {
        offers[id] = nil
        tellReaders()
    }

    private func tellReaders() {
        readers = readers.filter { $0.value.node != nil }
        offers = offers.filter { $0.value.node != nil }
        for reader in readers.values { reader.node?.markDirty() }
    }

    /// What tells whether an offered value has changed: of a binding, what it has now.
    private static func comparable<Value>(_ value: Value?) -> (any Equatable)? {
        (value as? any _HoldsValue)?.heldValue as? any Equatable ?? value as? any Equatable
    }

    private static func isEqual<T: Equatable>(_ value: T, _ other: Any) -> Bool { value == other as? T }
}

@MainActor
private protocol _HoldsValue { var heldValue: Any { get } }

extension Binding: _HoldsValue {
    fileprivate var heldValue: Any { wrappedValue }
}

public struct FocusedValueModifierView<Content: View, Value>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated(unsafe) public let content: Content
    nonisolated(unsafe) public let keyPath: WritableKeyPath<FocusedValues, Value?>
    nonisolated(unsafe) public let value: Value?

    nonisolated public init(
        content: Content,
        keyPath: WritableKeyPath<FocusedValues, Value?>,
        value: Value?
    ) {
        self.content = content
        self.keyPath = keyPath
        self.value = value
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        node.offersFocusedValue = true
        if !reconciler.isMeasurementProbe { FocusedValuesStore.shared.offer(value, at: keyPath, from: node, in: reconciler.windowActivity) }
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
    }
}

@propertyWrapper
public struct FocusedValue<Value> {
    nonisolated(unsafe) private let keyPath: KeyPath<FocusedValues, Value?>
    nonisolated public init(_ keyPath: KeyPath<FocusedValues, Value?>) {
        self.keyPath = keyPath
    }
    @MainActor
    public var wrappedValue: Value? {
        FocusedValuesStore.shared.values[keyPath: keyPath]
    }
}

@propertyWrapper
public struct FocusedBinding<Value> {
    nonisolated(unsafe) private let keyPath: KeyPath<FocusedValues, Binding<Value>?>
    nonisolated public init(_ keyPath: KeyPath<FocusedValues, Binding<Value>?>) {
        self.keyPath = keyPath
    }
    @MainActor
    public var wrappedValue: Value? {
        get { FocusedValuesStore.shared.values[keyPath: keyPath]?.wrappedValue }
        nonmutating set {
            guard let newValue, let binding = FocusedValuesStore.shared.values[keyPath: keyPath] else { return }
            binding.wrappedValue = newValue
        }
    }

    @MainActor
    public var projectedValue: Binding<Value?> {
        Binding(get: { wrappedValue }, set: { wrappedValue = $0 })
    }
}

extension FocusedValue: StatePropertyInstallable {
    func installState(into node: ViewNode, slot: Int) { FocusedValuesStore.shared.addReader(node) }
}

extension FocusedBinding: StatePropertyInstallable {
    func installState(into node: ViewNode, slot: Int) { FocusedValuesStore.shared.addReader(node) }
}
