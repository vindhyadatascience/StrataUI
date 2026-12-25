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
    @MainActor @propertyWrapper
    public struct Binding {
        let get: @MainActor () -> Value
        let set: @MainActor (Value) -> Void

        public var wrappedValue: Value {
            get { get() }
            nonmutating set { set(newValue) }
        }

        public var projectedValue: Self { self }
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

private struct _FocusPair { let own, outer: Bool }

/// What a `focused` view last knew, for when it goes away.
@MainActor
private final class _HeldFocus {
    var isHeld = false
    var changed: (@MainActor (Bool) -> Void)?

    /// A view that goes away with the focus loses it, also when another with the same state takes its place.
    func leave() {
        guard isHeld else { return }
        isHeld = false
        changed?(false)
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
        var isFocused = isFocused, changed = onFocusChange
        if let outer = modifiers.isFocused, let tellOuter = modifiers.focusChanged {
            // Two states for one view: the one that changed last decides, and both are told.
            let last = node.stateBackings[1] as? StateBacking<_FocusPair>
            let own = isFocused, pair = _FocusPair(own: own, outer: outer)
            if let last, last.value.own == own { isFocused = last.value.outer == outer ? own || outer : outer }
            else if last == nil { isFocused = own || outer }
            node.stateBackings[1] = StateBacking(initialValue: pair)
            changed = { [onFocusChange] in onFocusChange($0); tellOuter($0) }
        }
        let held: _HeldFocus
        if let known = node.stateBackings[2] as? StateBacking<_HeldFocus> { held = known.value } else {
            held = _HeldFocus()
            node.stateBackings[2] = StateBacking(initialValue: held)
            node.cleanupActions.append { held.leave() }
        }
        held.isHeld = isFocused
        held.changed = changed
        let tell: @MainActor (Bool) -> Void = { [weak held] in
            held?.isHeld = $0
            changed($0)
        }
        nextModifiers.isFocused = isFocused
        nextModifiers.focusChanged = tell
        node.focusHandler = tell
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

/// A view that takes the focus without a `FocusState`, or with the one around it.
struct _FocusableView<Content: View>: _BuiltinView {
    typealias Body = Never
    var body: Never { fatalError() }

    @MainActor
    private final class Remembered { var hasFocus = false }

    let content: Content
    let isFocusable: Bool
    var changed: (@MainActor (Bool) -> Void)?

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var modifiers = modifiers
        if !isFocusable {
            modifiers.isFocused = nil
            modifiers.focusChanged = nil
        } else if modifiers.isFocused == nil {
            let backing = node.stateBackings[0] as? StateBacking<Remembered> ?? StateBacking(initialValue: Remembered())
            node.stateBackings[0] = backing
            let remembered = backing.value
            // Hosts are told what the user did, or the next update would take the focus away.
            modifiers.isFocused = remembered.hasFocus
            modifiers.focusChanged = { remembered.hasFocus = $0 }
            node.focusHandler = modifiers.focusChanged
        }
        if isFocusable, let changed {
            let own = modifiers.focusChanged
            modifiers.focusChanged = { isFocused in
                own?(isFocused)
                changed(isFocused)
            }
            node.focusHandler = modifiers.focusChanged
        }
        let childID = node.identity.appending(.slot(0))
        let childNode = reconciler.reconcile(
            view: content, existing: node.childrenByIdentity[childID], identity: childID,
            environment: environment, modifiers: modifiers, parent: node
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

    func focusEffectDisabled(_ disabled: Bool = true) -> some View {
        #if !os(Linux)
        _hasNoEffectYet()
        #endif
        return ModifierView(content: self) { $0.hidesFocusEffect = $0.hidesFocusEffect ?? disabled }
            .transformEnvironment(\.inheritedStyles.hidesFocusEffect) { $0 = $0 == true || disabled }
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
