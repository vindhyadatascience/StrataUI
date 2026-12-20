// SwiftUI-compatible `@FocusState` property wrapper and `.focused(...)` modifiers.

@MainActor
final class FocusBacking<Value: Hashable> {
    var value: Value
    var onDidSet: (@MainActor () -> Void)?

    init(initialValue: Value) {
        self.value = initialValue
    }

    func set(_ newValue: Value) {
        guard value != newValue else { return }
        value = newValue
        onDidSet?()
    }
}

@MainActor
final class FocusLocation<Value: Hashable> {
    var backing: FocusBacking<Value>

    init(initialValue: Value) {
        self.backing = FocusBacking(initialValue: initialValue)
    }
}

@propertyWrapper
@MainActor
public struct FocusState<Value: Hashable>: StatePropertyInstallable {
    @MainActor
    public struct Binding {
        let get: @MainActor () -> Value
        let set: @MainActor (Value) -> Void

        public var wrappedValue: Value {
            get { get() }
            nonmutating set { set(newValue) }
        }
    }

    private let location: FocusLocation<Value>

    public init() where Value == Bool {
        self.location = FocusLocation(initialValue: false)
    }

    public init<T: Hashable>() where Value == T? {
        self.location = FocusLocation(initialValue: nil)
    }

    public var wrappedValue: Value {
        get { location.backing.value }
        nonmutating set { location.backing.set(newValue) }
    }

    public var projectedValue: FocusState<Value>.Binding {
        let loc = location
        return Binding(
            get: { loc.backing.value },
            set: { loc.backing.set($0) }
        )
    }

    func installState(into node: ViewNode, slot: Int) {
        if let existing = node.stateBackings[slot] as? FocusBacking<Value> {
            location.backing = existing
        } else {
            let backing = location.backing
            backing.onDidSet = { [weak node] in
                node?.markDirty()
            }
            node.stateBackings[slot] = backing
        }
    }
}

public struct FocusedModifierView<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    let content: Content
    let isFocused: Bool
    let onFocusChange: @MainActor (Bool) -> Void

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var nextModifiers = modifiers
        nextModifiers.isFocused = isFocused
        nextModifiers.focusChanged = onFocusChange
        let childID = node.identity.appending(.slot(0))
        let childNode = reconciler.reconcile(
            view: content,
            existing: node.childrenByIdentity[childID],
            identity: childID,
            environment: environment,
            modifiers: nextModifiers,
            parent: node
        )
        reconciler.replaceChildren(of: node, with: [childNode])
    }
}

public extension View {
    func focused(_ condition: FocusState<Bool>.Binding) -> FocusedModifierView<Self> {
        FocusedModifierView(
            content: self,
            isFocused: condition.wrappedValue,
            onFocusChange: { focused in
                condition.wrappedValue = focused
            }
        )
    }

    func focused<Value: Hashable>(
        _ binding: FocusState<Value?>.Binding,
        equals value: Value
    ) -> FocusedModifierView<Self> {
        FocusedModifierView(
            content: self,
            isFocused: binding.wrappedValue == value,
            onFocusChange: { focused in
                if focused {
                    binding.wrappedValue = value
                } else if binding.wrappedValue == value {
                    binding.wrappedValue = nil
                }
            }
        )
    }

    func defaultFocus<Value: Hashable>(
        _ binding: FocusState<Value>.Binding,
        _ value: Value
    ) -> Self {
        _ = (binding, value)
        return self
    }

    func focusEffectDisabled(_ disabled: Bool = true) -> Self {
        _ = disabled
        return self
    }

    func focused<Value: Hashable>(
        _ binding: FocusState<Value>.Binding,
        equals value: Value
    ) -> FocusedModifierView<Self> {
        FocusedModifierView(
            content: self,
            isFocused: binding.wrappedValue == value,
            onFocusChange: { focused in
                if focused {
                    binding.wrappedValue = value
                } else if let boolValue = value as? Bool,
                          binding.wrappedValue == value,
                          let flipped = (!boolValue) as? Value {
                    binding.wrappedValue = flipped
                }
            }
        )
    }
}
