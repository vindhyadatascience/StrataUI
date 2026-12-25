import Foundation

// The other forms of the controls' initializers: with an image of the asset catalog, for several
// values at once, with a label for the current value, and the older ones that existing apps call.

private func label(_ title: Text, _ image: ImageResource) -> Label<Text, Image> {
    Label { title } icon: { Image(image) }
}

/// One value for those of all `sources`: the first one's, and a change goes to each.
private func shared<Sources: RandomAccessCollection, Value>(
    _ sources: Sources, _ value: KeyPath<Sources.Element, Binding<Value>>
) -> (value: Binding<Value>?, all: [Binding<Value>]) {
    let all = sources.map { $0[keyPath: value] }
    guard let first = all.first else { return (nil, []) }
    return (Binding(get: { first.wrappedValue }, set: { new in for one in all { one.wrappedValue = new } }), all)
}

// MARK: - Picker

extension Picker {
    nonisolated public init<LabelView: View>(
        selection: Binding<SelectionValue>, label: LabelView, @ViewBuilder content: () -> Content
    ) {
        self.init(selection: selection, content: content, label: { label })
    }

    nonisolated public init(
        _ titleKey: LocalizedStringKey, image: ImageResource, selection: Binding<SelectionValue>, @ViewBuilder content: () -> Content
    ) {
        self.init(titleKey, selection: selection, content: content)
    }

    @_disfavoredOverload
    nonisolated public init<S: StringProtocol>(
        _ title: S, image: ImageResource, selection: Binding<SelectionValue>, @ViewBuilder content: () -> Content
    ) {
        self.init(String(title), selection: selection, content: content)
    }

    // The native pickers show the chosen option, so `currentValueLabel` isn't used.

    nonisolated public init<LabelView: View, ValueLabel: View>(
        selection: Binding<SelectionValue>, @ViewBuilder content: () -> Content, @ViewBuilder label: () -> LabelView,
        @ViewBuilder currentValueLabel: () -> ValueLabel
    ) {
        self.init(selection: selection, content: content, label: label)
    }

    nonisolated public init<ValueLabel: View>(
        _ titleKey: LocalizedStringKey, selection: Binding<SelectionValue>, @ViewBuilder content: () -> Content,
        @ViewBuilder currentValueLabel: () -> ValueLabel
    ) {
        self.init(titleKey, selection: selection, content: content)
    }

    @_disfavoredOverload
    nonisolated public init<S: StringProtocol, ValueLabel: View>(
        _ title: S, selection: Binding<SelectionValue>, @ViewBuilder content: () -> Content,
        @ViewBuilder currentValueLabel: () -> ValueLabel
    ) {
        self.init(String(title), selection: selection, content: content)
    }

    nonisolated public init<ValueLabel: View>(
        _ titleKey: LocalizedStringKey, systemImage: String, selection: Binding<SelectionValue>, @ViewBuilder content: () -> Content,
        @ViewBuilder currentValueLabel: () -> ValueLabel
    ) {
        self.init(titleKey, systemImage: systemImage, selection: selection, content: content)
    }

    // For several things at once. Nothing is chosen while they differ.

    nonisolated public init<C: RandomAccessCollection, LabelView: View>(
        sources: C, selection: KeyPath<C.Element, Binding<SelectionValue>>, @ViewBuilder content: () -> Content,
        @ViewBuilder label: () -> LabelView
    ) {
        self.init(_labelText(of: label()), several: shared(sources, selection).all, content: content())
    }

    nonisolated public init<C: RandomAccessCollection>(
        _ titleKey: LocalizedStringKey, sources: C, selection: KeyPath<C.Element, Binding<SelectionValue>>,
        @ViewBuilder content: () -> Content
    ) {
        self.init(titleKey.stringValue, several: shared(sources, selection).all, content: content())
    }

    @_disfavoredOverload
    nonisolated public init<C: RandomAccessCollection, S: StringProtocol>(
        _ title: S, sources: C, selection: KeyPath<C.Element, Binding<SelectionValue>>, @ViewBuilder content: () -> Content
    ) {
        self.init(String(title), several: shared(sources, selection).all, content: content())
    }

    nonisolated public init<C: RandomAccessCollection>(
        _ titleKey: LocalizedStringKey, systemImage: String, sources: C, selection: KeyPath<C.Element, Binding<SelectionValue>>,
        @ViewBuilder content: () -> Content
    ) {
        self.init(titleKey, sources: sources, selection: selection, content: content)
    }
}

// MARK: - Toggle

extension Toggle {
    /// On if all of them are.
    nonisolated public init<C: RandomAccessCollection>(
        sources: C, isOn: KeyPath<C.Element, Binding<Bool>>, @ViewBuilder label: () -> LabelView
    ) {
        let all = shared(sources, isOn).all
        self.init(isOn: Binding(
            get: { !all.isEmpty && all.allSatisfy(\.wrappedValue) }, set: { new in for one in all { one.wrappedValue = new } }
        ), label: label)
    }
}

extension Toggle where LabelView == Text {
    nonisolated public init<C: RandomAccessCollection>(
        _ titleKey: LocalizedStringKey, sources: C, isOn: KeyPath<C.Element, Binding<Bool>>
    ) {
        self.init(sources: sources, isOn: isOn) { Text(titleKey) }
    }

    @_disfavoredOverload
    nonisolated public init<S: StringProtocol, C: RandomAccessCollection>(
        _ title: S, sources: C, isOn: KeyPath<C.Element, Binding<Bool>>
    ) {
        self.init(sources: sources, isOn: isOn) { Text(title) }
    }
}

extension Toggle where LabelView == Label<Text, Image> {
    nonisolated public init(_ titleKey: LocalizedStringKey, systemImage: String, isOn: Binding<Bool>) {
        self.init(isOn: isOn) { Label(titleKey, systemImage: systemImage) }
    }

    @_disfavoredOverload
    nonisolated public init<S: StringProtocol>(_ title: S, systemImage: String, isOn: Binding<Bool>) {
        self.init(isOn: isOn) { Label(String(title), systemImage: systemImage) }
    }

    nonisolated public init(_ titleKey: LocalizedStringKey, image: ImageResource, isOn: Binding<Bool>) {
        self.init(isOn: isOn) { TepCore.label(Text(titleKey), image) }
    }

    @_disfavoredOverload
    nonisolated public init<S: StringProtocol>(_ title: S, image: ImageResource, isOn: Binding<Bool>) {
        self.init(isOn: isOn) { TepCore.label(Text(title), image) }
    }

    nonisolated public init<C: RandomAccessCollection>(
        _ titleKey: LocalizedStringKey, systemImage: String, sources: C, isOn: KeyPath<C.Element, Binding<Bool>>
    ) {
        self.init(sources: sources, isOn: isOn) { Label(titleKey, systemImage: systemImage) }
    }

    nonisolated public init<C: RandomAccessCollection>(
        _ titleKey: LocalizedStringKey, image: ImageResource, sources: C, isOn: KeyPath<C.Element, Binding<Bool>>
    ) {
        self.init(sources: sources, isOn: isOn) { TepCore.label(Text(titleKey), image) }
    }
}

// MARK: - Button

extension Button where LabelView == Label<Text, Image> {
    nonisolated public init(
        _ titleKey: LocalizedStringKey, image: ImageResource, role: ButtonRole? = nil, action: @escaping @MainActor () -> Void
    ) {
        self.init(role: role, action: action) { TepCore.label(Text(titleKey), image) }
    }

    @_disfavoredOverload
    nonisolated public init<S: StringProtocol>(
        _ title: S, image: ImageResource, role: ButtonRole? = nil, action: @escaping @MainActor () -> Void
    ) {
        self.init(role: role, action: action) { TepCore.label(Text(title), image) }
    }
}

// MARK: - Menu

/// A menu with an action of its own: a click does that, and the arrow beside it, a right click or
/// a long press opens the menu.
struct _MenuWithAction<LabelView: View, Content: View>: View {
    let label: LabelView
    let content: Content
    let action: @MainActor () -> Void

    var body: some View {
        HStack(spacing: 0) {
            Button(action: action) { label }.contextMenu { content }
            Menu { content } label: { Image(systemName: "chevron.down") }
                .accessibilityLabel(Text("More"))
        }
    }
}

extension Menu {
    nonisolated public init(
        @ViewBuilder content: () -> Content, @ViewBuilder label: () -> LabelView, primaryAction: @escaping @MainActor () -> Void
    ) {
        self.init(content: content, label: label)
        self.primaryAction = primaryAction
    }
}

extension Menu where LabelView == Text {
    nonisolated public init(
        _ titleKey: LocalizedStringKey, @ViewBuilder content: () -> Content, primaryAction: @escaping @MainActor () -> Void
    ) {
        self.init(content: content, label: { Text(titleKey) }, primaryAction: primaryAction)
    }

    @_disfavoredOverload
    nonisolated public init<S: StringProtocol>(
        _ title: S, @ViewBuilder content: () -> Content, primaryAction: @escaping @MainActor () -> Void
    ) {
        self.init(content: content, label: { Text(title) }, primaryAction: primaryAction)
    }
}

extension Menu where LabelView == Label<Text, Image> {
    nonisolated public init(
        _ titleKey: LocalizedStringKey, systemImage: String, @ViewBuilder content: () -> Content,
        primaryAction: @escaping @MainActor () -> Void
    ) {
        self.init(content: content, label: { Label(titleKey, systemImage: systemImage) }, primaryAction: primaryAction)
    }

    @_disfavoredOverload
    nonisolated public init<S: StringProtocol>(
        _ title: S, systemImage: String, @ViewBuilder content: () -> Content, primaryAction: @escaping @MainActor () -> Void
    ) {
        self.init(content: content, label: { Label(String(title), systemImage: systemImage) }, primaryAction: primaryAction)
    }

    nonisolated public init(_ titleKey: LocalizedStringKey, image: ImageResource, @ViewBuilder content: () -> Content) {
        self.init(content: content, label: { TepCore.label(Text(titleKey), image) })
    }

    @_disfavoredOverload
    nonisolated public init<S: StringProtocol>(_ title: S, image: ImageResource, @ViewBuilder content: () -> Content) {
        self.init(content: content, label: { TepCore.label(Text(title), image) })
    }

    nonisolated public init(
        _ titleKey: LocalizedStringKey, image: ImageResource, @ViewBuilder content: () -> Content,
        primaryAction: @escaping @MainActor () -> Void
    ) {
        self.init(content: content, label: { TepCore.label(Text(titleKey), image) }, primaryAction: primaryAction)
    }

    @_disfavoredOverload
    nonisolated public init<S: StringProtocol>(
        _ title: S, image: ImageResource, @ViewBuilder content: () -> Content, primaryAction: @escaping @MainActor () -> Void
    ) {
        self.init(content: content, label: { TepCore.label(Text(title), image) }, primaryAction: primaryAction)
    }
}

// MARK: - Stepper

/// A stepper that only tells of a step up or down. There is no value, which the native controls
/// need, so it has two buttons. One without an action can't be pressed.
struct _StepButtons<LabelView: View>: View {
    let label: LabelView?
    let steps: _StepActions

    var body: some View {
        HStack(spacing: 8) {
            if let label {
                label
                Spacer(minLength: 8)
            }
            button("minus", Text("Decrement"), steps.decrement)
            button("plus", Text("Increment"), steps.increment)
        }
    }

    private func button(_ image: String, _ name: Text, _ step: (@MainActor () -> Void)?) -> some View {
        Button {
            steps.editingChanged(true)
            step?()
            steps.editingChanged(false)
        } label: {
            Image(systemName: image)
        }
        .disabled(step == nil)
        .accessibilityLabel(name)
    }
}

struct _StepActions {
    let increment: (@MainActor () -> Void)?
    let decrement: (@MainActor () -> Void)?
    let editingChanged: @MainActor (Bool) -> Void
}

// The steps aren't marked as on the main actor, though they run there: the compiler can't make sense
// of `canStep ? { … } : nil` for such a type.
private func onMain(_ step: (() -> Void)?) -> (@MainActor () -> Void)? {
    guard let step else { return nil }
    nonisolated(unsafe) let action = step
    return { action() }
}

extension Stepper {
    nonisolated public init(
        @ViewBuilder label: () -> LabelView, onIncrement: (() -> Void)?, onDecrement: (() -> Void)?,
        onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }
    ) {
        self.init(label(), steps: _StepActions(
            increment: onMain(onIncrement), decrement: onMain(onDecrement), editingChanged: onEditingChanged))
    }

    nonisolated public init(
        onIncrement: (() -> Void)?, onDecrement: (() -> Void)?,
        onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }, @ViewBuilder label: () -> LabelView
    ) {
        self.init(label: label, onIncrement: onIncrement, onDecrement: onDecrement, onEditingChanged: onEditingChanged)
    }

    /// For any kind of number.
    @_disfavoredOverload
    nonisolated public init<V: Strideable>(
        value: Binding<V>, step: V.Stride = 1, @ViewBuilder label: () -> LabelView,
        onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }
    ) {
        self.init(value, nil, step, label(), onEditingChanged)
    }

    @_disfavoredOverload
    nonisolated public init<V: Strideable>(
        value: Binding<V>, in bounds: ClosedRange<V>, step: V.Stride = 1, @ViewBuilder label: () -> LabelView,
        onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }
    ) {
        self.init(value, bounds, step, label(), onEditingChanged)
    }

    @_disfavoredOverload
    nonisolated public init<V: Strideable>(
        value: Binding<V>, step: V.Stride = 1, onEditingChanged: @escaping @MainActor (Bool) -> Void, @ViewBuilder label: () -> LabelView
    ) {
        self.init(value, nil, step, label(), onEditingChanged)
    }

    @_disfavoredOverload
    nonisolated public init<V: Strideable>(
        value: Binding<V>, in bounds: ClosedRange<V>, step: V.Stride = 1, onEditingChanged: @escaping @MainActor (Bool) -> Void,
        @ViewBuilder label: () -> LabelView
    ) {
        self.init(value, bounds, step, label(), onEditingChanged)
    }

    /// The native control for the numbers that it knows, or two buttons.
    nonisolated private init<V: Strideable>(
        _ value: Binding<V>, _ bounds: ClosedRange<V>?, _ step: V.Stride, _ label: LabelView,
        _ editingChanged: @escaping @MainActor (Bool) -> Void
    ) {
        if let whole = value as? Binding<Int>, let step = step as? Int {
            self.init(value: whole, in: bounds as? ClosedRange<Int>, step: step, label: { label })
            self.editingChanged = editingChanged
        } else if let number = value as? Binding<Double>, let step = step as? Double {
            self.init(value: number, in: bounds as? ClosedRange<Double>, step: step, label: { label })
            self.editingChanged = editingChanged
        } else {
            nonisolated(unsafe) let bounds = bounds, step = step
            func move(_ way: V.Stride) -> @MainActor () -> Void {
                nonisolated(unsafe) let way = way
                return {
                    let next = value.wrappedValue.advanced(by: way)
                    value.wrappedValue = bounds.map { min(max(next, $0.lowerBound), $0.upperBound) } ?? next
                }
            }
            var back = step
            back.negate()
            self.init(label, steps: _StepActions(increment: move(step), decrement: move(back), editingChanged: editingChanged))
        }
    }
}

extension Stepper where LabelView == Text {
    nonisolated public init(
        _ titleKey: LocalizedStringKey, onIncrement: (() -> Void)?, onDecrement: (() -> Void)?,
        onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }
    ) {
        self.init(label: { Text(titleKey) }, onIncrement: onIncrement, onDecrement: onDecrement, onEditingChanged: onEditingChanged)
    }

    @_disfavoredOverload
    nonisolated public init<S: StringProtocol>(
        _ title: S, onIncrement: (() -> Void)?, onDecrement: (() -> Void)?,
        onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }
    ) {
        self.init(label: { Text(title) }, onIncrement: onIncrement, onDecrement: onDecrement, onEditingChanged: onEditingChanged)
    }

    @_disfavoredOverload
    nonisolated public init<V: Strideable>(
        _ titleKey: LocalizedStringKey, value: Binding<V>, step: V.Stride = 1,
        onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }
    ) {
        self.init(value: value, step: step, label: { Text(titleKey) }, onEditingChanged: onEditingChanged)
    }

    @_disfavoredOverload
    nonisolated public init<V: Strideable>(
        _ titleKey: LocalizedStringKey, value: Binding<V>, in bounds: ClosedRange<V>, step: V.Stride = 1,
        onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }
    ) {
        self.init(value: value, in: bounds, step: step, label: { Text(titleKey) }, onEditingChanged: onEditingChanged)
    }

    @_disfavoredOverload
    nonisolated public init<S: StringProtocol, V: Strideable>(
        _ title: S, value: Binding<V>, step: V.Stride = 1, onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }
    ) {
        self.init(value: value, step: step, label: { Text(title) }, onEditingChanged: onEditingChanged)
    }

    @_disfavoredOverload
    nonisolated public init<S: StringProtocol, V: Strideable>(
        _ title: S, value: Binding<V>, in bounds: ClosedRange<V>, step: V.Stride = 1,
        onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }
    ) {
        self.init(value: value, in: bounds, step: step, label: { Text(title) }, onEditingChanged: onEditingChanged)
    }
}

// MARK: - Slider

extension Slider {
    nonisolated public init<V: BinaryFloatingPoint, Label: View>(
        value: Binding<V>, in bounds: ClosedRange<V> = 0...1, onEditingChanged: @escaping @MainActor (Bool) -> Void,
        @ViewBuilder label: () -> Label
    ) where V.Stride: BinaryFloatingPoint {
        self.init(value: value, in: bounds, label: label, onEditingChanged: onEditingChanged)
    }

    nonisolated public init<V: BinaryFloatingPoint, Label: View>(
        value: Binding<V>, in bounds: ClosedRange<V>, step: V.Stride, onEditingChanged: @escaping @MainActor (Bool) -> Void,
        @ViewBuilder label: () -> Label
    ) where V.Stride: BinaryFloatingPoint {
        self.init(value: value, in: bounds, step: step, label: label, onEditingChanged: onEditingChanged)
    }
}

// MARK: - Text fields

extension TextField where Label == Text {
    /// `onEditingChanged` tells of the focus, and `onCommit` of Return.
    nonisolated public init(
        _ titleKey: LocalizedStringKey, text: Binding<String>, onEditingChanged: @escaping @MainActor (Bool) -> Void,
        onCommit: @escaping @MainActor () -> Void = {}
    ) {
        self.init(titleKey, text: text)
        (self.onEditingChanged, self.onCommit) = (onEditingChanged, onCommit)
    }

    nonisolated public init(_ titleKey: LocalizedStringKey, text: Binding<String>, onCommit: @escaping @MainActor () -> Void) {
        self.init(titleKey, text: text)
        self.onCommit = onCommit
    }

    @_disfavoredOverload
    nonisolated public init<S: StringProtocol>(
        _ title: S, text: Binding<String>, onEditingChanged: @escaping @MainActor (Bool) -> Void,
        onCommit: @escaping @MainActor () -> Void = {}
    ) {
        self.init(String(title), text: text)
        (self.onEditingChanged, self.onCommit) = (onEditingChanged, onCommit)
    }

    @_disfavoredOverload
    nonisolated public init<S: StringProtocol>(_ title: S, text: Binding<String>, onCommit: @escaping @MainActor () -> Void) {
        self.init(String(title), text: text)
        self.onCommit = onCommit
    }

    nonisolated public init<V>(
        _ titleKey: LocalizedStringKey, value: Binding<V>, formatter: Formatter, onEditingChanged: @escaping @MainActor (Bool) -> Void,
        onCommit: @escaping @MainActor () -> Void = {}
    ) {
        self.init(titleKey, value: value, formatter: formatter)
        (self.onEditingChanged, self.onCommit) = (onEditingChanged, onCommit)
    }

    nonisolated public init<V>(
        _ titleKey: LocalizedStringKey, value: Binding<V>, formatter: Formatter, onCommit: @escaping @MainActor () -> Void
    ) {
        self.init(titleKey, value: value, formatter: formatter)
        self.onCommit = onCommit
    }

    @_disfavoredOverload
    nonisolated public init<S: StringProtocol, V>(
        _ title: S, value: Binding<V>, formatter: Formatter, onEditingChanged: @escaping @MainActor (Bool) -> Void,
        onCommit: @escaping @MainActor () -> Void = {}
    ) {
        self.init(String(title), value: value, formatter: formatter)
        (self.onEditingChanged, self.onCommit) = (onEditingChanged, onCommit)
    }

    @_disfavoredOverload
    nonisolated public init<S: StringProtocol, V>(
        _ title: S, value: Binding<V>, formatter: Formatter, onCommit: @escaping @MainActor () -> Void
    ) {
        self.init(String(title), value: value, formatter: formatter)
        self.onCommit = onCommit
    }
}

extension SecureField {
    nonisolated public init<LabelView: View>(text: Binding<String>, prompt: Text? = nil, @ViewBuilder label: () -> LabelView) {
        self.init(_labelText(of: label()), text: text, prompt: prompt)
    }

    nonisolated public init(_ titleKey: LocalizedStringKey, text: Binding<String>, onCommit: @escaping @MainActor () -> Void) {
        self.init(titleKey, text: text)
        self.onCommit = onCommit
    }

    @_disfavoredOverload
    nonisolated public init<S: StringProtocol>(_ title: S, text: Binding<String>, onCommit: @escaping @MainActor () -> Void) {
        self.init(String(title), text: text)
        self.onCommit = onCommit
    }
}

extension EnvironmentValues {
    /// What Return does in a text field: `own`, then the actions of `onSubmit`.
    @MainActor
    func submitAction(after own: (@MainActor () -> Void)?) -> (@MainActor () -> Void)? {
        let submit = submitAction(for: .text)
        guard let own else { return submit }
        return {
            own()
            submit?()
        }
    }
}

// MARK: - NavigationLink

/// A link whose destination shows while a value of the app says so.
struct _LinkActivation {
    let isActive: Binding<Bool>
    let destination: @MainActor () -> AnyView
}

/// True while `selection` is `tag`.
private func isSelected<V: Hashable>(_ tag: V, _ selection: Binding<V?>) -> Binding<Bool> {
    nonisolated(unsafe) let tag = tag
    return Binding(
        get: { selection.wrappedValue == tag },
        set: { if $0 { selection.wrappedValue = tag } else if selection.wrappedValue == tag { selection.wrappedValue = nil } })
}

extension NavigationLink {
    nonisolated public init(isActive: Binding<Bool>, @ViewBuilder destination: () -> Destination, @ViewBuilder label: () -> LabelView) {
        self.init(destination: destination(), isActive: isActive, label: label)
    }

    nonisolated public init(destination: Destination, isActive: Binding<Bool>, @ViewBuilder label: () -> LabelView) {
        self.init(destination: destination, label: label)
        nonisolated(unsafe) let destination = destination
        activation = _LinkActivation(isActive: isActive) { AnyView(destination) }
    }

    nonisolated public init<V: Hashable>(
        tag: V, selection: Binding<V?>, @ViewBuilder destination: () -> Destination, @ViewBuilder label: () -> LabelView
    ) {
        self.init(destination: destination(), isActive: isSelected(tag, selection), label: label)
    }

    nonisolated public init<V: Hashable>(
        destination: Destination, tag: V, selection: Binding<V?>, @ViewBuilder label: () -> LabelView
    ) {
        self.init(destination: destination, isActive: isSelected(tag, selection), label: label)
    }

    /// `false` shows the destination in the column of the link, and not in the detail column.
    nonisolated public func isDetailLink(_ isDetailLink: Bool) -> Self {
        var link = self
        link.isDetailLink = isDetailLink
        return link
    }
}

extension NavigationLink where LabelView == Text {
    nonisolated public init(_ titleKey: LocalizedStringKey, isActive: Binding<Bool>, @ViewBuilder destination: () -> Destination) {
        self.init(destination: destination(), isActive: isActive) { Text(titleKey) }
    }

    @_disfavoredOverload
    nonisolated public init<S: StringProtocol>(_ title: S, isActive: Binding<Bool>, @ViewBuilder destination: () -> Destination) {
        self.init(destination: destination(), isActive: isActive) { Text(title) }
    }

    nonisolated public init(_ titleKey: LocalizedStringKey, destination: Destination, isActive: Binding<Bool>) {
        self.init(destination: destination, isActive: isActive) { Text(titleKey) }
    }

    @_disfavoredOverload
    nonisolated public init<S: StringProtocol>(_ title: S, destination: Destination, isActive: Binding<Bool>) {
        self.init(destination: destination, isActive: isActive) { Text(title) }
    }

    nonisolated public init<V: Hashable>(
        _ titleKey: LocalizedStringKey, tag: V, selection: Binding<V?>, @ViewBuilder destination: () -> Destination
    ) {
        self.init(destination: destination(), isActive: isSelected(tag, selection)) { Text(titleKey) }
    }

    @_disfavoredOverload
    nonisolated public init<S: StringProtocol, V: Hashable>(
        _ title: S, tag: V, selection: Binding<V?>, @ViewBuilder destination: () -> Destination
    ) {
        self.init(destination: destination(), isActive: isSelected(tag, selection)) { Text(title) }
    }

    nonisolated public init<V: Hashable>(_ titleKey: LocalizedStringKey, destination: Destination, tag: V, selection: Binding<V?>) {
        self.init(destination: destination, isActive: isSelected(tag, selection)) { Text(titleKey) }
    }

    @_disfavoredOverload
    nonisolated public init<S: StringProtocol, V: Hashable>(
        _ title: S, destination: Destination, tag: V, selection: Binding<V?>
    ) {
        self.init(destination: destination, isActive: isSelected(tag, selection)) { Text(title) }
    }
}

// MARK: - ShareLink

/// What is shared of an item: its text or address.
private func shared(_ item: some Transferable) -> String {
    switch item {
    case let url as URL: url.absoluteString
    case let text as String: text
    default: String(describing: item)
    }
}

// The share handler gets texts: the message, then the items. It has no place for a subject.
extension ShareLink {
    nonisolated public init<I: Transferable>(
        item: I, subject: Text? = nil, message: Text? = nil, @ViewBuilder label: () -> LabelView
    ) {
        self.init("Share", [shared(item)], message, label())
    }

    nonisolated public init<I: Transferable, PreviewImage, PreviewIcon>(
        item: I, subject: Text? = nil, message: Text? = nil, preview: SharePreview<PreviewImage, PreviewIcon>,
        @ViewBuilder label: () -> LabelView
    ) {
        self.init("Share", [shared(item)], message, label())
    }

    nonisolated public init<D: RandomAccessCollection>(
        items: D, subject: Text? = nil, message: Text? = nil, @ViewBuilder label: () -> LabelView
    ) where D.Element: Transferable {
        self.init("Share", items.map { shared($0) }, message, label())
    }

    nonisolated public init<D: RandomAccessCollection, PreviewImage, PreviewIcon>(
        items: D, subject: Text? = nil, message: Text? = nil, preview: (D.Element) -> SharePreview<PreviewImage, PreviewIcon>,
        @ViewBuilder label: () -> LabelView
    ) where D.Element: Transferable {
        self.init("Share", items.map { shared($0) }, message, label())
    }
}

extension ShareLink where LabelView == Text {
    @_disfavoredOverload
    nonisolated public init<I: Transferable>(item: I, subject: Text? = nil, message: Text? = nil) {
        self.init("Share", [shared(item)], message, nil)
    }

    @_disfavoredOverload
    nonisolated public init<I: Transferable, PreviewImage, PreviewIcon>(
        item: I, subject: Text? = nil, message: Text? = nil, preview: SharePreview<PreviewImage, PreviewIcon>
    ) {
        self.init(preview.title.isEmpty ? "Share" : preview.title, [shared(item)], message, nil)
    }

    nonisolated public init<D: RandomAccessCollection>(
        items: D, subject: Text? = nil, message: Text? = nil
    ) where D.Element: Transferable {
        self.init("Share", items.map { shared($0) }, message, nil)
    }

    nonisolated public init<D: RandomAccessCollection, PreviewImage, PreviewIcon>(
        items: D, subject: Text? = nil, message: Text? = nil, preview: (D.Element) -> SharePreview<PreviewImage, PreviewIcon>
    ) where D.Element: Transferable {
        self.init("Share", items.map { shared($0) }, message, nil)
    }

    nonisolated public init<I: Transferable>(
        _ titleKey: LocalizedStringKey, item: I, subject: Text? = nil, message: Text? = nil
    ) {
        self.init(titleKey.stringValue, [shared(item)], message, nil)
    }

    @_disfavoredOverload
    nonisolated public init<S: StringProtocol, I: Transferable>(_ title: S, item: I, subject: Text? = nil, message: Text? = nil) {
        self.init(String(title), [shared(item)], message, nil)
    }

    nonisolated public init<I: Transferable, PreviewImage, PreviewIcon>(
        _ titleKey: LocalizedStringKey, item: I, subject: Text? = nil, message: Text? = nil, preview: SharePreview<PreviewImage, PreviewIcon>
    ) {
        self.init(titleKey.stringValue, [shared(item)], message, nil)
    }

    @_disfavoredOverload
    nonisolated public init<S: StringProtocol, I: Transferable, PreviewImage, PreviewIcon>(
        _ title: S, item: I, subject: Text? = nil, message: Text? = nil, preview: SharePreview<PreviewImage, PreviewIcon>
    ) {
        self.init(String(title), [shared(item)], message, nil)
    }

    nonisolated public init<D: RandomAccessCollection>(
        _ titleKey: LocalizedStringKey, items: D, subject: Text? = nil, message: Text? = nil
    ) where D.Element: Transferable {
        self.init(titleKey.stringValue, items.map { shared($0) }, message, nil)
    }

    @_disfavoredOverload
    nonisolated public init<S: StringProtocol, D: RandomAccessCollection>(
        _ title: S, items: D, subject: Text? = nil, message: Text? = nil
    ) where D.Element: Transferable {
        self.init(String(title), items.map { shared($0) }, message, nil)
    }

    nonisolated public init<D: RandomAccessCollection, PreviewImage, PreviewIcon>(
        _ titleKey: LocalizedStringKey, items: D, subject: Text? = nil, message: Text? = nil,
        preview: (D.Element) -> SharePreview<PreviewImage, PreviewIcon>
    ) where D.Element: Transferable {
        self.init(titleKey.stringValue, items.map { shared($0) }, message, nil)
    }

    @_disfavoredOverload
    nonisolated public init<S: StringProtocol, D: RandomAccessCollection, PreviewImage, PreviewIcon>(
        _ title: S, items: D, subject: Text? = nil, message: Text? = nil, preview: (D.Element) -> SharePreview<PreviewImage, PreviewIcon>
    ) where D.Element: Transferable {
        self.init(String(title), items.map { shared($0) }, message, nil)
    }
}

// MARK: - The rest

extension ColorPicker {
    nonisolated public init<LabelView: View>(
        selection: Binding<Color>, supportsOpacity: Bool = true, @ViewBuilder label: () -> LabelView
    ) {
        self.init(_labelText(of: label()), selection: selection, supportsOpacity: supportsOpacity)
    }
}

extension ControlGroup {
    nonisolated public init<C: View>(_ titleKey: LocalizedStringKey, image: ImageResource, @ViewBuilder content: () -> C)
    where Content == LabeledControlGroupContent<C, Label<Text, Image>> {
        self.init(content: content, label: { TepCore.label(Text(titleKey), image) })
    }

    @_disfavoredOverload
    nonisolated public init<C: View, S: StringProtocol>(_ title: S, image: ImageResource, @ViewBuilder content: () -> C)
    where Content == LabeledControlGroupContent<C, Label<Text, Image>> {
        self.init(content: content, label: { TepCore.label(Text(title), image) })
    }
}

extension GroupBox {
    nonisolated public init(label: LabelView, @ViewBuilder content: () -> Content) {
        self.init(content: content, label: { label })
    }
}

extension Section where Parent == EmptyView {
    nonisolated public init(footer: Footer, @ViewBuilder content: () -> Content) {
        self.init(content: content, footer: { footer })
    }
}

extension Section {
    /// A section has an arrow only if it has a binding for it, so there is nothing to turn off.
    nonisolated public func collapsible(_ collapsible: Bool) -> Self { self }
}

extension LabeledContent where LabelView == Text, Content == Text {
    nonisolated public init<F: FormatStyle>(_ titleKey: LocalizedStringKey, value: F.FormatInput, format: F)
    where F.FormatInput: Equatable, F.FormatOutput == String {
        self.init { Text(verbatim: format.format(value)) } label: { Text(titleKey) }
    }

    @_disfavoredOverload
    nonisolated public init<S: StringProtocol, F: FormatStyle>(_ title: S, value: F.FormatInput, format: F)
    where F.FormatInput: Equatable, F.FormatOutput == String {
        self.init { Text(verbatim: format.format(value)) } label: { Text(title) }
    }
}

extension ContentUnavailableView where Label == TepCore.Label<Text, Image>, Description == Text?, Actions == EmptyView {
    nonisolated public init(_ titleKey: LocalizedStringKey, image name: String, description: Text? = nil) {
        self.init { TepCore.Label { Text(titleKey) } icon: { Image(name) } } description: { description } actions: { EmptyView() }
    }

    @_disfavoredOverload
    nonisolated public init<S: StringProtocol>(_ title: S, image name: String, description: Text? = nil) {
        self.init { TepCore.Label { Text(title) } icon: { Image(name) } } description: { description } actions: { EmptyView() }
    }
}

/// A stepper's own label, and a field with its value.
public struct _LabelAndField<LabelView: View>: View {
    nonisolated(unsafe) let label: LabelView
    nonisolated(unsafe) let field: TextField<Text>

    public var body: some View {
        HStack {
            label
            field.frame(width: 72).multilineTextAlignment(.trailing)
        }
    }
}

extension Stepper {
    public init<F: ParseableFormatStyle, L: View>(
        value: Binding<F.FormatInput>, step: F.FormatInput.Stride = 1, format: F, @ViewBuilder label: () -> L,
        onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }
    ) where F.FormatInput: Strideable, F.FormatOutput == String, LabelView == _LabelAndField<L> {
        self.init(value: value, step: step, label: {
            _LabelAndField(label: label(), field: TextField("", value: value, format: format))
        }, onEditingChanged: onEditingChanged)
    }

    public init<F: ParseableFormatStyle, L: View>(
        value: Binding<F.FormatInput>, in bounds: ClosedRange<F.FormatInput>, step: F.FormatInput.Stride = 1, format: F,
        @ViewBuilder label: () -> L, onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }
    ) where F.FormatInput: Strideable, F.FormatOutput == String, LabelView == _LabelAndField<L> {
        self.init(value: value, in: bounds, step: step, label: {
            _LabelAndField(label: label(), field: TextField("", value: value, format: format))
        }, onEditingChanged: onEditingChanged)
    }
}
