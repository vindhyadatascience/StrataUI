// Slider, its ticks and labels.

import Foundation

/// What a slider has besides its value and range.
public struct SliderDetails: Equatable, Hashable, Sendable, Codable {
    public struct Tick: Equatable, Hashable, Sendable, Codable {
        public var value: Double
        public var label: String?

        public init(value: Double, label: String? = nil) {
            self.value = value
            self.label = label
        }
    }

    public var ticks: [Tick] = []
    /// Where the filled part of the track starts, if that isn't the low end.
    public var neutralValue: Double?
    /// What can be chosen, if that isn't the whole range.
    public var enabledLower: Double?
    public var enabledUpper: Double?
    public var hidesThumb = false

    public init() {}
}

public struct Slider: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let bounds: ClosedRange<Double>
    public let step: Double?
    private let value: _SliderValue
    private var details = SliderDetails()
    nonisolated(unsafe) private var label: AnyView?
    nonisolated(unsafe) private var minimumLabel: AnyView?
    nonisolated(unsafe) private var maximumLabel: AnyView?
    private var name = ""
    private var valueText = ""

    nonisolated public init<V: BinaryFloatingPoint>(
        value: Binding<V>,
        in bounds: ClosedRange<V> = 0...1,
        step: V.Stride? = nil,
        onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }
    ) where V.Stride: BinaryFloatingPoint {
        self.value = _SliderValue(
            get: { Double(value.wrappedValue) }, set: { value.wrappedValue = V($0) }, editingChanged: onEditingChanged
        )
        self.bounds = Double(bounds.lowerBound)...Double(bounds.upperBound)
        self.step = step.map { Double($0) }
    }

    nonisolated public init<V: BinaryFloatingPoint, Label: View>(
        value: Binding<V>,
        in bounds: ClosedRange<V> = 0...1,
        step: V.Stride? = nil,
        @ViewBuilder label: () -> Label,
        onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }
    ) where V.Stride: BinaryFloatingPoint {
        self.init(value: value, in: bounds, step: step, onEditingChanged: onEditingChanged)
        setLabels(label(), EmptyView(), EmptyView(), EmptyView())
    }

    nonisolated public init<V: BinaryFloatingPoint, Label: View, ValueLabel: View>(
        value: Binding<V>,
        in bounds: ClosedRange<V> = 0...1,
        step: V.Stride? = nil,
        @ViewBuilder label: () -> Label,
        @ViewBuilder minimumValueLabel: () -> ValueLabel,
        @ViewBuilder maximumValueLabel: () -> ValueLabel,
        onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }
    ) where V.Stride: BinaryFloatingPoint {
        self.init(value: value, in: bounds, step: step, onEditingChanged: onEditingChanged)
        setLabels(label(), EmptyView(), minimumValueLabel(), maximumValueLabel())
    }

    nonisolated public init<V: BinaryFloatingPoint, Label: View, ValueLabel: View>(
        value: Binding<V>,
        in bounds: ClosedRange<V> = 0...1,
        step: V.Stride? = nil,
        onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in },
        minimumValueLabel: ValueLabel,
        maximumValueLabel: ValueLabel,
        @ViewBuilder label: () -> Label
    ) where V.Stride: BinaryFloatingPoint {
        self.init(value: value, in: bounds, step: step, onEditingChanged: onEditingChanged)
        setLabels(label(), EmptyView(), minimumValueLabel, maximumValueLabel)
    }

    @_disfavoredOverload
    nonisolated public init<V: BinaryFloatingPoint>(
        value: Binding<V>,
        in bounds: ClosedRange<V> = 0...1,
        neutralValue: V? = nil,
        enabledBounds: ClosedRange<V>? = nil,
        @ViewBuilder label: () -> some View,
        @ViewBuilder currentValueLabel: () -> some View = { EmptyView() },
        @ViewBuilder minimumValueLabel: () -> some View = { EmptyView() },
        @ViewBuilder maximumValueLabel: () -> some View = { EmptyView() },
        onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }
    ) where V.Stride: BinaryFloatingPoint {
        self.init(value: value, in: bounds, onEditingChanged: onEditingChanged)
        setLabels(label(), currentValueLabel(), minimumValueLabel(), maximumValueLabel())
        setRange(neutralValue, enabledBounds)
    }

    /// The ticks are marks: the values between them can be chosen too.
    @_disfavoredOverload
    nonisolated public init<V: BinaryFloatingPoint>(
        value: Binding<V>,
        in bounds: ClosedRange<V> = 0...1,
        neutralValue: V? = nil,
        enabledBounds: ClosedRange<V>? = nil,
        @ViewBuilder label: () -> some View,
        @ViewBuilder currentValueLabel: () -> some View = { EmptyView() },
        @ViewBuilder minimumValueLabel: () -> some View = { EmptyView() },
        @ViewBuilder maximumValueLabel: () -> some View = { EmptyView() },
        @SliderTickBuilder<V> ticks: () -> some SliderTickContent<V>,
        onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }
    ) where V.Stride: BinaryFloatingPoint {
        self.init(value: value, in: bounds, onEditingChanged: onEditingChanged)
        setLabels(label(), currentValueLabel(), minimumValueLabel(), maximumValueLabel())
        setRange(neutralValue, enabledBounds)
        details.ticks = ticks().body.map(\.details).filter { self.bounds.contains($0.value) }
    }

    /// Every step has a tick. `tick` gives some of them a label.
    @_disfavoredOverload
    nonisolated public init<V: BinaryFloatingPoint>(
        value: Binding<V>,
        in bounds: ClosedRange<V>,
        step: V.Stride,
        neutralValue: V? = nil,
        enabledBounds: ClosedRange<V>? = nil,
        @ViewBuilder label: () -> some View,
        @ViewBuilder currentValueLabel: () -> some View = { EmptyView() },
        @ViewBuilder minimumValueLabel: () -> some View = { EmptyView() },
        @ViewBuilder maximumValueLabel: () -> some View = { EmptyView() },
        tick: (V) -> SliderTick<V>? = { _ in nil },
        onEditingChanged: @escaping @MainActor (Bool) -> Void = { _ in }
    ) where V.Stride: BinaryFloatingPoint {
        self.init(value: value, in: bounds, step: step, onEditingChanged: onEditingChanged)
        setLabels(label(), currentValueLabel(), minimumValueLabel(), maximumValueLabel())
        setRange(neutralValue, enabledBounds)
        let length = self.bounds.upperBound - self.bounds.lowerBound, step = Double(step)
        guard step > 0, length / step <= 200 else { return }
        let values = (0...Int((length / step + 1e-9).rounded(.down))).map { self.bounds.lowerBound + Double($0) * step }
        let own = values.map { tick(V($0)) }
        guard own.contains(where: { $0 != nil }) else { return }
        details.ticks = zip(values, own).map { $1?.details ?? SliderDetails.Tick(value: $0) }
    }

    nonisolated private mutating func setLabels(
        _ label: some View, _ current: some View, _ minimum: some View, _ maximum: some View
    ) {
        func shown<Content: View>(_ view: Content) -> AnyView? { Content.self == EmptyView.self ? nil : AnyView(view) }
        self.label = shown(label)
        minimumLabel = shown(minimum)
        maximumLabel = shown(maximum)
        name = _labelText(of: label)
        valueText = _labelText(of: current)
    }

    nonisolated private mutating func setRange<V: BinaryFloatingPoint>(_ neutral: V?, _ enabled: ClosedRange<V>?) {
        details.neutralValue = neutral.map { min(max(Double($0), bounds.lowerBound), bounds.upperBound) }
        details.enabledLower = enabled.map { Double($0.lowerBound) }
        details.enabledUpper = enabled.map { Double($0.upperBound) }
    }

    func _reconcile(
        into node: ViewNode, reconciler: Reconciler, environment: EnvironmentValues, modifiers: ModifierContext
    ) {
        var details = details
        details.hidesThumb = environment.sliderThumbVisibility == .hidden
        var control = _SliderControl(value: value, bounds: bounds, step: step, details: details, name: name, valueText: valueText)
        #if os(Android)
        let shownLabel: AnyView? = nil // as on a phone from Apple
        #else
        let isHidden = modifiers.labelsHidden ?? environment.inheritedStyles.labelsHidden == true
        let shownLabel = isHidden ? nil : label
        #endif
        guard shownLabel != nil || minimumLabel != nil || maximumLabel != nil else {
            control._reconcile(into: node, reconciler: reconciler, environment: environment, modifiers: modifiers)
            return
        }
        // What names the slider belongs to it and not to the row.
        var modifiers = modifiers
        control.name = modifiers.accessibilityLabel ?? name
        control.valueText = modifiers.accessibilityValue ?? valueText
        control.identifier = modifiers.accessibilityIdentifier
        modifiers.accessibilityLabel = nil
        modifiers.accessibilityValue = nil
        modifiers.accessibilityIdentifier = nil
        HStack(spacing: 8) {
            if let shownLabel { shownLabel }
            if let minimumLabel { minimumLabel.foregroundStyle(.secondary) }
            control
            if let maximumLabel { maximumLabel.foregroundStyle(.secondary) }
        }
        ._reconcile(into: node, reconciler: reconciler, environment: environment, modifiers: modifiers)
    }
}

private struct _SliderValue: Sendable {
    let get: @MainActor @Sendable () -> Double
    let set: @MainActor @Sendable (Double) -> Void
    let editingChanged: @MainActor @Sendable (Bool) -> Void
}

/// Whether the thumb is held. A host that doesn't tell gets one begin and end for each change.
@MainActor private final class _SliderEditing { var isHeld = false }

private struct _SliderControl: _BuiltinView {
    typealias Body = Never
    var body: Never { fatalError() }

    let value: _SliderValue
    let bounds: ClosedRange<Double>
    let step: Double?
    let details: SliderDetails
    var name: String
    var valueText: String
    var identifier: String?

    /// The nearest value that can be chosen.
    func allowed(_ value: Double) -> Double {
        let low = max(bounds.lowerBound, details.enabledLower ?? -.infinity)
        let high = max(low, min(bounds.upperBound, details.enabledUpper ?? .infinity))
        guard let step, step > 0 else { return min(max(value, low), high) }
        func at(_ index: Double) -> Double { bounds.lowerBound + index * step }
        let first = ((low - bounds.lowerBound) / step - 1e-9).rounded(.up), last = ((high - bounds.lowerBound) / step + 1e-9).rounded(.down)
        guard first <= last else { return low }
        return at(min(max(((value - bounds.lowerBound) / step).rounded(), first), last))
    }

    func _reconcile(
        into node: ViewNode, reconciler: Reconciler, environment: EnvironmentValues, modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.doubleValue = value.get()
        props.rangeLower = bounds.lowerBound
        props.rangeUpper = bounds.upperBound
        props.stepValue = step
        if details != SliderDetails() { props.sliderDetails = details }
        if !name.isEmpty { props.accessibilityLabel = name }
        if !valueText.isEmpty { props.accessibilityValue = valueText }
        if let identifier { props.accessibilityIdentifier = identifier }
        modifiers.applying(to: &props, environment: environment)
        let editing = node.stateBackings[106] as? _SliderEditing ?? _SliderEditing()
        node.stateBackings[106] = editing
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .slider, properties: props),
            boolChanged: { isHeld in
                guard editing.isHeld != isHeld else { return }
                editing.isHeld = isHeld
                value.editingChanged(isHeld)
            },
            doubleChanged: { new in
                if !editing.isHeld { value.editingChanged(true) }
                let new = allowed(new)
                if new != value.get() { value.set(new) }
                if !editing.isHeld { value.editingChanged(false) }
            }
        )
    }
}

// MARK: Thumb

private struct _SliderThumbKey: EnvironmentKey { static var defaultValue: Visibility { .automatic } }

extension EnvironmentValues {
    var sliderThumbVisibility: Visibility {
        get { self[_SliderThumbKey.self] }
        set { self[_SliderThumbKey.self] = newValue }
    }
}

extension View {
    public func sliderThumbVisibility(_ visibility: Visibility) -> some View { environment(\.sliderThumbVisibility, visibility) }
}

// MARK: Ticks

public protocol SliderTickContent<Value> {
    associatedtype Value: BinaryFloatingPoint
    associatedtype Body: RandomAccessCollection where Body.Element == SliderTick<Value>
    var body: Body { get }
}

public struct SliderTick<V: BinaryFloatingPoint>: SliderTickContent, Identifiable, Comparable {
    public typealias Value = V
    public struct ID: Hashable { fileprivate let value: Double }

    fileprivate let details: SliderDetails.Tick
    private let value: V

    nonisolated public init(_ value: V) {
        self.value = value
        details = SliderDetails.Tick(value: Double(value))
    }

    /// The label shows as text.
    nonisolated public init(_ value: V, @ViewBuilder label: () -> some View) { self.init(value, text: _labelText(of: label())) }
    nonisolated public init(_ titleKey: LocalizedStringKey, _ value: V) { self.init(value) { Text(titleKey) } }
    @_disfavoredOverload
    nonisolated public init(_ titleResource: LocalizedStringResource, _ value: V) { self.init(value) { Text(titleResource) } }
    @_disfavoredOverload
    nonisolated public init<S: StringProtocol>(_ title: S, _ value: V) { self.init(value, text: String(title)) }

    nonisolated private init(_ value: V, text: String) {
        self.value = value
        details = SliderDetails.Tick(value: Double(value), label: text.isEmpty ? nil : text)
    }

    public var id: ID { ID(value: details.value) }
    public var body: [SliderTick<V>] { [self] }
    public static func < (lhs: Self, rhs: Self) -> Bool { lhs.value < rhs.value }
    public static func == (lhs: Self, rhs: Self) -> Bool { lhs.value == rhs.value }
}

public struct _SliderTicks<Value: BinaryFloatingPoint>: SliderTickContent {
    fileprivate let ticks: [SliderTick<Value>]
    public var body: [SliderTick<Value>] { ticks }
}

public struct SliderTickContentForEach<Data: RandomAccessCollection, ID: Hashable, Content: SliderTickContent>: SliderTickContent {
    public typealias Value = Content.Value
    public let data: Data
    public let content: (Data.Element) -> Content

    nonisolated public init<V>(_ data: Data, id: KeyPath<Data.Element, ID>, @SliderTickBuilder<V> content: @escaping (Data.Element) -> Content)
    where V == Data.Element, Data.Element == Content.Value {
        self.data = data
        self.content = content
    }

    nonisolated public init<V: Identifiable>(_ data: Data, @SliderTickBuilder<V> content: @escaping (Data.Element) -> Content)
    where ID == V.ID, V == Data.Element, Data.Element == Content.Value {
        self.data = data
        self.content = content
    }

    nonisolated public init<V>(_ data: Range<Int>, @SliderTickBuilder<V> content: @escaping (Int) -> Content)
    where Data == Range<Int>, V == Content.Value, ID == Int {
        self.data = data
        self.content = content
    }

    public var body: [SliderTick<Value>] { data.flatMap { Array(content($0).body) } }
}

@resultBuilder
public enum SliderTickBuilder<V: BinaryFloatingPoint> {
    public static func buildBlock(_ parts: _SliderTicks<V>...) -> _SliderTicks<V> { _SliderTicks(ticks: parts.flatMap(\.ticks)) }
    public static func buildExpression(_ content: some SliderTickContent<V>) -> _SliderTicks<V> { _SliderTicks(ticks: Array(content.body)) }
    public static func buildOptional(_ part: _SliderTicks<V>?) -> _SliderTicks<V> { part ?? _SliderTicks(ticks: []) }
    public static func buildEither(first: _SliderTicks<V>) -> _SliderTicks<V> { first }
    public static func buildEither(second: _SliderTicks<V>) -> _SliderTicks<V> { second }
    public static func buildLimitedAvailability(_ part: _SliderTicks<V>) -> _SliderTicks<V> { part }
}
