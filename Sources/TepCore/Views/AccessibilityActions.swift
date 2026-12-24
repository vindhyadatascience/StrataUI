// What a screen reader can do with a view, besides reading it.

import Foundation

// MARK: - Actions from buttons

/// A view that `.accessibilityActions` makes an action of.
@MainActor
protocol _AccessibilityActionProvider {
    var _accessibilityEntry: AccessibilityActionEntry? { get }
}

extension Button: _AccessibilityActionProvider {
    var _accessibilityEntry: AccessibilityActionEntry? {
        let name = title ?? (customLabel as? any _LabelDescriptorProvider)?._extractLabel().title ?? ""
        return name.isEmpty ? nil : AccessibilityActionEntry(kind: .named, name: name) { [action] _ in action() }
    }
}

/// The buttons in `view`, also those in groups, conditions and `ForEach`.
@MainActor
private func accessibilityEntries<V: View>(in view: V) -> [AccessibilityActionEntry] {
    _extractEntries(from: view).flatMap { $0.options.flatMap(\.accessibilityActions) }
}

/// The header of a group of actions. Hosts have no groups, so the actions are in one list.
public struct AccessibilityActionCategory: Equatable, Sendable {
    let name: String
    public static let `default` = AccessibilityActionCategory(name: "")
    public static let edit = AccessibilityActionCategory(name: "Edit")

    private init(name: String) { self.name = name }
    public init(_ name: Text) { self.name = name.content }
    public init(_ nameKey: LocalizedStringKey) { name = nameKey.stringValue }
    @_disfavoredOverload
    public init(_ name: some StringProtocol) { self.name = String(name) }
}

public struct AccessibilityZoomGestureAction {
    public enum Direction: Hashable, Sendable { case zoomIn, zoomOut }
    public let direction: Direction
    /// Always the middle: hosts don't say where.
    public let location: UnitPoint
    public let point: CGPoint
}

public struct AccessibilityDirectTouchOptions: OptionSet, Sendable {
    public let rawValue: UInt
    public init(rawValue: UInt) { self.rawValue = rawValue }
    public static let silentOnTouch = AccessibilityDirectTouchOptions(rawValue: 1)
    public static let requiresActivation = AccessibilityDirectTouchOptions(rawValue: 2)
}

public extension View {
    /// A screen reader offers each of the buttons in `content` as an action of this view.
    func accessibilityActions<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        _accessibilityActions(accessibilityEntries(in: content()))
    }

    func accessibilityActions<Content: View>(category: AccessibilityActionCategory, @ViewBuilder _ content: () -> Content) -> some View {
        _accessibilityActions(accessibilityEntries(in: content()))
    }

    internal func _accessibilityActions(_ entries: [AccessibilityActionEntry], _ name: StaticString = #function) -> ModifierView<Self> {
        #if os(Windows)
        _hasNoEffectYet(name)
        #endif
        return ModifierView(content: self) {
            guard !entries.isEmpty else { return }
            $0.accessibilityActions = entries + ($0.accessibilityActions ?? [])
        }
    }

    /// Two actions, "Zoom in" and "Zoom out": other screen readers have no gesture for it.
    func accessibilityZoomAction(_ handler: @escaping @MainActor (AccessibilityZoomGestureAction) -> Void) -> some View {
        func entry(_ name: LocalizedStringKey, _ direction: AccessibilityZoomGestureAction.Direction) -> AccessibilityActionEntry {
            AccessibilityActionEntry(kind: .named, name: name.stringValue) { _ in
                handler(AccessibilityZoomGestureAction(direction: direction, location: .center, point: .zero))
            }
        }
        return _accessibilityActions([entry("Zoom in", .zoomIn), entry("Zoom out", .zoomOut)])
    }

    /// Scrolling forward is `.bottom`, and back is `.top`.
    func accessibilityScrollAction(_ handler: @escaping @MainActor (Edge) -> Void) -> some View {
        _accessibilityActions([AccessibilityActionEntry(kind: .scroll, name: "") { handler($0 ? .bottom : .top) }])
    }

    /// Read as the value of the view, such as "Page 2 of 5".
    func accessibilityScrollStatus(_ status: Text, isEnabled: Bool = true) -> some View {
        ModifierView(content: self) { if isEnabled { $0.accessibilityValue = $0.accessibilityValue ?? status.content } }
    }

    func accessibilityScrollStatus(_ statusKey: LocalizedStringKey, isEnabled: Bool = true) -> some View {
        accessibilityScrollStatus(Text(statusKey), isEnabled: isEnabled)
    }

    @_disfavoredOverload
    func accessibilityScrollStatus(_ status: some StringProtocol, isEnabled: Bool = true) -> some View {
        accessibilityScrollStatus(Text(verbatim: String(status)), isEnabled: isEnabled)
    }

    /// Gives the view a screen reader's focus when it comes. Where `.accessibilityFocused` works.
    func accessibilityDefaultFocus<Value: Hashable>(_ binding: AccessibilityFocusState<Value>.Binding, _ value: Value) -> some View {
        onAppear { binding.wrappedValue = value }
    }

    // MARK: Accepted, for source compatibility

    /// Other screen readers act on a view, not on a point of it.
    func accessibilityActivationPoint(_ activationPoint: CGPoint, isEnabled: Bool = true) -> some View { withoutEffect(isEnabled) }
    func accessibilityActivationPoint(_ activationPoint: UnitPoint, isEnabled: Bool = true) -> some View { withoutEffect(isEnabled) }

    /// Other screen readers can't drag.
    func accessibilityDragPoint(_ point: UnitPoint, description: Text, isEnabled: Bool = true) -> some View { withoutEffect(isEnabled) }
    func accessibilityDragPoint(_ point: UnitPoint, description: LocalizedStringKey, isEnabled: Bool = true) -> some View { withoutEffect(isEnabled) }
    @_disfavoredOverload
    func accessibilityDragPoint(_ point: UnitPoint, description: some StringProtocol, isEnabled: Bool = true) -> some View { withoutEffect(isEnabled) }
    func accessibilityDropPoint(_ point: UnitPoint, description: Text, isEnabled: Bool = true) -> some View { withoutEffect(isEnabled) }
    func accessibilityDropPoint(_ point: UnitPoint, description: LocalizedStringKey, isEnabled: Bool = true) -> some View { withoutEffect(isEnabled) }
    @_disfavoredOverload
    func accessibilityDropPoint(_ point: UnitPoint, description: some StringProtocol, isEnabled: Bool = true) -> some View { withoutEffect(isEnabled) }

    /// Only a screen reader itself can let touches through elsewhere.
    func accessibilityDirectTouch(_ isDirectTouchArea: Bool = true, options: AccessibilityDirectTouchOptions = []) -> some View { withoutEffect(isDirectTouchArea) }

    /// Other systems keep their gestures.
    func directTouchSystemGesturesDisabled(_ prefersDisabled: Bool = true) -> some View { withoutEffect(prefersDisabled) }

    func accessibilityRespondsToUserInteraction(_ respondsToUserInteraction: Bool = true, isEnabled: Bool = true) -> some View {
        withoutEffect(isEnabled && !respondsToUserInteraction)
    }

    private func withoutEffect(_ matters: Bool, _ name: StaticString = #function) -> Self {
        if matters { _hasNoEffectYet(name) }
        return self
    }

    // MARK: Only if enabled

    func accessibilityLabel(_ label: Text, isEnabled: Bool) -> some View {
        ModifierView(content: self) { if isEnabled { $0.accessibilityLabel = label.content } }
    }

    func accessibilityLabel(_ labelKey: LocalizedStringKey, isEnabled: Bool) -> some View { accessibilityLabel(Text(labelKey), isEnabled: isEnabled) }

    @_disfavoredOverload
    func accessibilityLabel(_ label: some StringProtocol, isEnabled: Bool) -> some View {
        accessibilityLabel(Text(verbatim: String(label)), isEnabled: isEnabled)
    }

    func accessibilityHint(_ hint: Text, isEnabled: Bool) -> some View {
        ModifierView(content: self) { if isEnabled { $0.accessibilityHint = hint.content } }
    }

    func accessibilityHint(_ hintKey: LocalizedStringKey, isEnabled: Bool) -> some View { accessibilityHint(Text(hintKey), isEnabled: isEnabled) }

    @_disfavoredOverload
    func accessibilityHint(_ hint: some StringProtocol, isEnabled: Bool) -> some View {
        accessibilityHint(Text(verbatim: String(hint)), isEnabled: isEnabled)
    }

    func accessibilityValue(_ value: Text, isEnabled: Bool) -> some View {
        ModifierView(content: self) { if isEnabled { $0.accessibilityValue = value.content } }
    }

    func accessibilityValue(_ valueKey: LocalizedStringKey, isEnabled: Bool) -> some View { accessibilityValue(Text(valueKey), isEnabled: isEnabled) }

    @_disfavoredOverload
    func accessibilityValue(_ value: some StringProtocol, isEnabled: Bool) -> some View {
        accessibilityValue(Text(verbatim: String(value)), isEnabled: isEnabled)
    }

    func accessibilityHidden(_ hidden: Bool, isEnabled: Bool) -> some View {
        ModifierView(content: self) { if isEnabled { $0.accessibilityHidden = hidden } }
    }

    func accessibilityIdentifier(_ identifier: String, isEnabled: Bool) -> some View {
        ModifierView(content: self) { if isEnabled { $0.accessibilityIdentifier = identifier } }
    }
}

// MARK: - Rotors

/// The entries of a rotor. Only for the source to compile: no other screen reader has rotors of an
/// app's. They are views, which are never shown, so that `ForEach` and conditions work as elsewhere.
public protocol AccessibilityRotorContent: View {}

public typealias AccessibilityRotorContentBuilder = ViewBuilder

extension EmptyView: AccessibilityRotorContent {}
extension Group: AccessibilityRotorContent where Content: AccessibilityRotorContent {}
extension ForEach: AccessibilityRotorContent where Content: AccessibilityRotorContent {}
extension OptionalView: AccessibilityRotorContent where Content: AccessibilityRotorContent {}
extension ConditionalView: AccessibilityRotorContent where TrueContent: AccessibilityRotorContent, FalseContent: AccessibilityRotorContent {}
extension TupleView: AccessibilityRotorContent where repeat each Content: AccessibilityRotorContent {}

public struct AccessibilityRotorEntry<ID: Hashable>: AccessibilityRotorContent {
    public init(_ label: Text, id: ID, textRange: Range<String.Index>? = nil, prepare: @escaping () -> Void = {}) {}
    public init(_ label: Text, id: ID, in namespace: Namespace.ID, textRange: Range<String.Index>? = nil, prepare: @escaping () -> Void = {}) {}
    public init(_ label: Text? = nil, textRange: Range<String.Index>, prepare: @escaping () -> Void = {}) where ID == Never {}
    public init(_ labelKey: LocalizedStringKey, id: ID, textRange: Range<String.Index>? = nil, prepare: @escaping () -> Void = {}) {}
    public init(_ labelKey: LocalizedStringKey, id: ID, in namespace: Namespace.ID, textRange: Range<String.Index>? = nil, prepare: @escaping () -> Void = {}) {}
    public init(_ labelKey: LocalizedStringKey, textRange: Range<String.Index>, prepare: @escaping () -> Void = {}) where ID == Never {}
    @_disfavoredOverload
    public init<L: StringProtocol>(_ label: L, id: ID, textRange: Range<String.Index>? = nil, prepare: @escaping () -> Void = {}) {}
    @_disfavoredOverload
    public init<L: StringProtocol>(_ label: L, _ id: ID, in namespace: Namespace.ID, textRange: Range<String.Index>? = nil, prepare: @escaping () -> Void = {}) {}
    @_disfavoredOverload
    public init<L: StringProtocol>(_ label: L, textRange: Range<String.Index>, prepare: @escaping () -> Void = {}) where ID == Never {}

    public var body: some View { EmptyView() }
}

public struct AccessibilitySystemRotor: Sendable {
    public static func links(visited: Bool) -> AccessibilitySystemRotor { AccessibilitySystemRotor() }
    public static func headings(level: AccessibilityHeadingLevel) -> AccessibilitySystemRotor { AccessibilitySystemRotor() }
    public static let links = AccessibilitySystemRotor()
    public static let headings = AccessibilitySystemRotor()
    public static let boldText = AccessibilitySystemRotor()
    public static let italicText = AccessibilitySystemRotor()
    public static let underlineText = AccessibilitySystemRotor()
    public static let misspelledWords = AccessibilitySystemRotor()
    public static let images = AccessibilitySystemRotor()
    public static let textFields = AccessibilitySystemRotor()
    public static let tables = AccessibilitySystemRotor()
    public static let lists = AccessibilitySystemRotor()
    public static let landmarks = AccessibilitySystemRotor()
}

public extension View {
    func accessibilityRotor<C: AccessibilityRotorContent>(_ label: Text, @AccessibilityRotorContentBuilder entries: @escaping () -> C) -> some View { withoutRotor() }
    func accessibilityRotor<C: AccessibilityRotorContent>(_ labelKey: LocalizedStringKey, @AccessibilityRotorContentBuilder entries: @escaping () -> C) -> some View { withoutRotor() }
    @_disfavoredOverload
    func accessibilityRotor<L: StringProtocol, C: AccessibilityRotorContent>(_ label: L, @AccessibilityRotorContentBuilder entries: @escaping () -> C) -> some View { withoutRotor() }
    func accessibilityRotor<C: AccessibilityRotorContent>(_ systemRotor: AccessibilitySystemRotor, @AccessibilityRotorContentBuilder entries: @escaping () -> C) -> some View { withoutRotor() }
    func accessibilityRotor<EntryModel: Identifiable>(_ systemRotor: AccessibilitySystemRotor, entries: [EntryModel], entryLabel: KeyPath<EntryModel, String>) -> some View { withoutRotor() }
    func accessibilityRotor<EntryModel, ID: Hashable>(_ systemRotor: AccessibilitySystemRotor, entries: [EntryModel], entryID: KeyPath<EntryModel, ID>, entryLabel: KeyPath<EntryModel, String>) -> some View { withoutRotor() }
    func accessibilityRotor(_ label: Text, textRanges: [Range<String.Index>]) -> some View { withoutRotor() }
    func accessibilityRotor(_ labelKey: LocalizedStringKey, textRanges: [Range<String.Index>]) -> some View { withoutRotor() }
    func accessibilityRotor(_ systemRotor: AccessibilitySystemRotor, textRanges: [Range<String.Index>]) -> some View { withoutRotor() }

    /// For rotors, which other screen readers don't have.
    func accessibilityRotorEntry<ID: Hashable>(id: ID, in namespace: Namespace.ID) -> some View { self }

    private func withoutRotor() -> Self {
        _hasNoEffectYet("accessibilityRotor")
        return self
    }
}

// MARK: - Bold text

public enum LegibilityWeight: Hashable, Sendable {
    case regular, bold
}

private struct LegibilityWeightKey: EnvironmentKey {
    static let defaultValue: LegibilityWeight? = nil
}

public extension EnvironmentValues {
    /// Nil unless the app sets it: hosts make text bolder themselves if the person wants that.
    var legibilityWeight: LegibilityWeight? {
        get { self[LegibilityWeightKey.self] }
        set { self[LegibilityWeightKey.self] = newValue }
    }
}
