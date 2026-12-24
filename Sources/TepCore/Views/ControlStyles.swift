// Styles that an app writes itself for controls other than buttons, toggles and labels, and the
// names of the ones that the hosts draw.

import Foundation

// MARK: How a style of the app replaces a control

/// A style of the app, for the controls with this configuration.
struct _ControlStyle<Configuration>: Sendable {
    let makeBody: @MainActor @Sendable (Configuration) -> AnyView
}

private struct ControlStyleKey<Configuration>: EnvironmentKey {
    static var defaultValue: _ControlStyle<Configuration>? { nil }
}

struct _ControlStyleTag<Configuration>: Hashable, Sendable {}

extension EnvironmentValues {
    subscript<Configuration>(style tag: _ControlStyleTag<Configuration>) -> _ControlStyle<Configuration>? {
        get { self[ControlStyleKey<Configuration>.self] }
        set { self[ControlStyleKey<Configuration>.self] = newValue }
    }
}

extension View {
    /// Uses `style` for the controls in this view, or the host's own without one.
    nonisolated func controlStyle<Style, Configuration, Content: View>(
        _ style: Style?,
        _ makeBody: @escaping @MainActor @Sendable (Style, Configuration) -> Content
    ) -> some View {
        nonisolated(unsafe) let style = style is any _NamedStyle ? nil : style
        return transformEnvironment(\.[style: _ControlStyleTag<Configuration>()]) { value in
            value = style.map { style in
                nonisolated(unsafe) let style = style
                return _ControlStyle { configuration in
                    AnyView(_StyleBody(style: style) { makeBody($0, configuration) })
                }
            }
        }
    }
}

extension Reconciler {
    /// Shows what the app's style makes of a control in its place. False if there is no such style.
    /// A control of the same kind in the style is the host's own.
    func showsStyled<Configuration>(
        on node: ViewNode,
        environment: EnvironmentValues,
        modifiers: ModifierContext,
        configuration: @autoclosure () -> Configuration
    ) -> Bool {
        let tag = _ControlStyleTag<Configuration>()
        guard let style = environment[style: tag] else { return false }
        var inner = environment
        inner[style: tag] = nil
        releaseWidget(of: node)
        let id = node.identity.appending(.slot(90))
        let child = reconcile(
            view: style.makeBody(configuration()), existing: node.childrenByIdentity[id], identity: id,
            environment: inner, modifiers: modifiers, parent: node)
        replaceChildren(of: node, with: [child])
        return true
    }
}

/// A style that the hosts know by name.
protocol _NamedStyle {
    var styleName: String { get }
}

/// A part of a control that a style gets.
public struct _StyleContent: View {
    nonisolated(unsafe) let view: AnyView?

    nonisolated init<V: View>(_ view: V?) { self.view = view.map { AnyView($0) } }

    public var body: some View { view }
}

// MARK: GroupBox

public struct GroupBoxStyleConfiguration {
    public typealias Label = _StyleContent
    public typealias Content = _StyleContent
    public let label: Label
    public let content: Content
}

@MainActor @preconcurrency
public protocol GroupBoxStyle {
    associatedtype Body: View
    typealias Configuration = GroupBoxStyleConfiguration
    @ViewBuilder func makeBody(configuration: Configuration) -> Body
}

public struct DefaultGroupBoxStyle: GroupBoxStyle, _NamedStyle {
    nonisolated var styleName: String { "automatic" }
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View { GroupBox(configuration) }
}

extension GroupBoxStyle where Self == DefaultGroupBoxStyle {
    nonisolated public static var automatic: DefaultGroupBoxStyle { DefaultGroupBoxStyle() }
}

extension View {
    nonisolated public func groupBoxStyle<S: GroupBoxStyle>(_ style: S) -> some View {
        controlStyle(style) { $0.makeBody(configuration: $1) }
    }
}

// MARK: DisclosureGroup

public struct DisclosureGroupStyleConfiguration {
    public typealias Label = _StyleContent
    public typealias Content = _StyleContent
    public let label: Label
    public let content: Content
    @Binding public var isExpanded: Bool
}

@MainActor @preconcurrency
public protocol DisclosureGroupStyle {
    associatedtype Body: View
    typealias Configuration = DisclosureGroupStyleConfiguration
    @ViewBuilder func makeBody(configuration: Configuration) -> Body
}

public struct AutomaticDisclosureGroupStyle: DisclosureGroupStyle, _NamedStyle {
    nonisolated var styleName: String { "automatic" }
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        DisclosureGroup(isExpanded: configuration.$isExpanded) { configuration.content } label: { configuration.label }
    }
}

extension DisclosureGroupStyle where Self == AutomaticDisclosureGroupStyle {
    nonisolated public static var automatic: AutomaticDisclosureGroupStyle { AutomaticDisclosureGroupStyle() }
}

extension View {
    nonisolated public func disclosureGroupStyle<S: DisclosureGroupStyle>(_ style: S) -> some View {
        controlStyle(style) { $0.makeBody(configuration: $1) }
    }
}

// MARK: Gauge

public struct GaugeStyleConfiguration {
    public typealias Label = _StyleContent
    public typealias CurrentValueLabel = _StyleContent
    public typealias MinimumValueLabel = _StyleContent
    public typealias MaximumValueLabel = _StyleContent

    /// From 0 to 1.
    public let value: Double
    public let label: Label
    public let currentValueLabel: CurrentValueLabel?
    public let minimumValueLabel: MinimumValueLabel?
    public let maximumValueLabel: MaximumValueLabel?
}

@MainActor @preconcurrency
public protocol GaugeStyle {
    associatedtype Body: View
    typealias Configuration = GaugeStyleConfiguration
    @ViewBuilder func makeBody(configuration: Configuration) -> Body
}

public struct DefaultGaugeStyle: GaugeStyle, _NamedStyle {
    nonisolated var styleName: String { "automatic" }
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View { _LinearGauge(configuration: configuration) }
}

public struct LinearCapacityGaugeStyle: GaugeStyle, _NamedStyle {
    nonisolated var styleName: String { "linearCapacity" }
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View { _LinearGauge(configuration: configuration) }
}

public struct AccessoryLinearGaugeStyle: GaugeStyle {
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View { _LinearGauge(configuration: configuration, showsLabel: false) }
}

public struct AccessoryLinearCapacityGaugeStyle: GaugeStyle {
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View { _LinearGauge(configuration: configuration) }
}

public struct AccessoryCircularGaugeStyle: GaugeStyle {
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View { _CircularGauge(configuration: configuration, part: 0.75) }
}

public struct AccessoryCircularCapacityGaugeStyle: GaugeStyle {
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View { _CircularGauge(configuration: configuration, part: 1) }
}

extension GaugeStyle where Self == DefaultGaugeStyle {
    nonisolated public static var automatic: DefaultGaugeStyle { DefaultGaugeStyle() }
}

extension GaugeStyle where Self == LinearCapacityGaugeStyle {
    nonisolated public static var linearCapacity: LinearCapacityGaugeStyle { LinearCapacityGaugeStyle() }
}

extension GaugeStyle where Self == AccessoryLinearGaugeStyle {
    nonisolated public static var accessoryLinear: AccessoryLinearGaugeStyle { AccessoryLinearGaugeStyle() }
}

extension GaugeStyle where Self == AccessoryLinearCapacityGaugeStyle {
    nonisolated public static var accessoryLinearCapacity: AccessoryLinearCapacityGaugeStyle { AccessoryLinearCapacityGaugeStyle() }
}

extension GaugeStyle where Self == AccessoryCircularGaugeStyle {
    nonisolated public static var accessoryCircular: AccessoryCircularGaugeStyle { AccessoryCircularGaugeStyle() }
}

extension GaugeStyle where Self == AccessoryCircularCapacityGaugeStyle {
    nonisolated public static var accessoryCircularCapacity: AccessoryCircularCapacityGaugeStyle { AccessoryCircularCapacityGaugeStyle() }
}

extension View {
    nonisolated public func gaugeStyle<S: GaugeStyle>(_ style: S) -> some View {
        controlStyle(style) { $0.makeBody(configuration: $1) }
    }
}

/// The host's bar with the labels of the ends beside it, and that of the value below.
struct _LinearGauge: View {
    let configuration: GaugeStyleConfiguration
    var showsLabel = true
    var title = ""

    var body: some View {
        VStack(spacing: 4) {
            if showsLabel { configuration.label }
            HStack(spacing: 8) {
                configuration.minimumValueLabel
                Gauge(value: configuration.value) { EmptyView() }.accessibilityLabel(title)
                configuration.maximumValueLabel
            }
            if let value = configuration.currentValueLabel { value.font(.caption) }
        }
    }
}

/// A ring, open at the bottom unless `part` is 1.
struct _CircularGauge: View {
    let configuration: GaugeStyleConfiguration
    let part: Double

    var body: some View {
        ZStack {
            ring(to: part).opacity(0.25)
            ring(to: part * configuration.value)
            (configuration.currentValueLabel ?? configuration.label).font(.caption)
            if part < 1 {
                HStack(spacing: 6) {
                    configuration.minimumValueLabel
                    if configuration.minimumValueLabel == nil, configuration.maximumValueLabel == nil, configuration.currentValueLabel != nil {
                        configuration.label
                    }
                    configuration.maximumValueLabel
                }
                .font(.system(size: 9))
                .offset(y: 22)
            }
        }
        .frame(width: 58, height: 58)
    }

    private func ring(to end: Double) -> some View {
        Circle().trim(from: 0, to: end)
            .stroke(.tint, style: StrokeStyle(lineWidth: 6, lineCap: .round))
            .frame(width: 50, height: 50)
            .rotationEffect(.degrees(part < 1 ? 135 : -90))
    }
}

// MARK: ProgressView

public struct ProgressViewStyleConfiguration {
    public typealias Label = _StyleContent
    public typealias CurrentValueLabel = _StyleContent

    /// From 0 to 1, or nil if it isn't known.
    public let fractionCompleted: Double?
    public let label: Label?
    public let currentValueLabel: CurrentValueLabel?
}

@MainActor @preconcurrency
public protocol ProgressViewStyle {
    associatedtype Body: View
    typealias Configuration = ProgressViewStyleConfiguration
    @ViewBuilder func makeBody(configuration: Configuration) -> Body
}

public struct ProgressViewStyleDescriptor: ProgressViewStyle, _NamedStyle, Equatable, Hashable, Sendable {
    public let name: String
    nonisolated var styleName: String { name }
    public static let automatic = ProgressViewStyleDescriptor(name: "automatic")
    public static let linear = ProgressViewStyleDescriptor(name: "linear")
    public static let circular = ProgressViewStyleDescriptor(name: "circular")
    public func makeBody(configuration: Configuration) -> some View { _NamedProgressView(configuration: configuration, name: name) }
}

public struct DefaultProgressViewStyle: ProgressViewStyle, _NamedStyle, Equatable, Hashable, Sendable {
    nonisolated var styleName: String { "automatic" }
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View { _NamedProgressView(configuration: configuration, name: styleName) }
}

public struct LinearProgressViewStyle: ProgressViewStyle, _NamedStyle, Equatable, Hashable, Sendable {
    public let tint: Color?
    nonisolated var styleName: String { "linear" }
    nonisolated public init() { self.tint = nil }
    nonisolated public init(tint: Color) { self.tint = tint }
    public func makeBody(configuration: Configuration) -> some View { _NamedProgressView(configuration: configuration, name: styleName) }
}

public struct CircularProgressViewStyle: ProgressViewStyle, _NamedStyle, Equatable, Hashable, Sendable {
    public let tint: Color?
    nonisolated var styleName: String { "circular" }
    nonisolated public init() { self.tint = nil }
    nonisolated public init(tint: Color) { self.tint = tint }
    public func makeBody(configuration: Configuration) -> some View { _NamedProgressView(configuration: configuration, name: styleName) }
}

struct _NamedProgressView: View {
    let configuration: ProgressViewStyleConfiguration
    let name: String

    var body: some View { ModifierView(content: ProgressView(configuration)) { $0.progressViewStyleName = name } }
}

extension ProgressViewStyle where Self == ProgressViewStyleDescriptor {
    nonisolated public static var automatic: ProgressViewStyleDescriptor { ProgressViewStyleDescriptor(name: "automatic") }
    nonisolated public static var linear: ProgressViewStyleDescriptor { ProgressViewStyleDescriptor(name: "linear") }
    nonisolated public static var circular: ProgressViewStyleDescriptor { ProgressViewStyleDescriptor(name: "circular") }
}

extension View {
    public func progressViewStyle<S: ProgressViewStyle>(_ style: S) -> some View {
        let name = (style as? any _NamedStyle)?.styleName
        return ModifierView(content: self) { $0.progressViewStyleName = name }.controlStyle(style) { $0.makeBody(configuration: $1) }
    }
}

// MARK: DatePicker

public struct DatePickerStyleConfiguration {
    public typealias Label = _StyleContent
    public let label: Label
    @Binding public var selection: Date
    public let minimumDate: Date?
    public let maximumDate: Date?
    public let displayedComponents: DatePickerComponents
    let title: String
}

@MainActor @preconcurrency
public protocol DatePickerStyle {
    associatedtype Body: View
    typealias Configuration = DatePickerStyleConfiguration
    @ViewBuilder func makeBody(configuration: Configuration) -> Body
}

/// The hosts have one form of date picker, so these look the same.
public struct DefaultDatePickerStyle: DatePickerStyle, _NamedStyle {
    let styleName: String
    nonisolated public init() { styleName = "automatic" }
    nonisolated init(_ name: String) { styleName = name }
    public func makeBody(configuration: Configuration) -> some View { DatePicker(configuration) }
}

public struct CompactDatePickerStyle: DatePickerStyle, _NamedStyle {
    nonisolated var styleName: String { "compact" }
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View { DatePicker(configuration) }
}

public struct GraphicalDatePickerStyle: DatePickerStyle, _NamedStyle {
    nonisolated var styleName: String { "graphical" }
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View { DatePicker(configuration) }
}

public struct WheelDatePickerStyle: DatePickerStyle, _NamedStyle {
    nonisolated var styleName: String { "wheel" }
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View { DatePicker(configuration) }
}

public struct FieldDatePickerStyle: DatePickerStyle, _NamedStyle {
    nonisolated var styleName: String { "field" }
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View { DatePicker(configuration) }
}

public struct StepperFieldDatePickerStyle: DatePickerStyle, _NamedStyle {
    nonisolated var styleName: String { "stepperField" }
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View { DatePicker(configuration) }
}

extension DatePickerStyle where Self == DefaultDatePickerStyle {
    nonisolated public static var automatic: DefaultDatePickerStyle { DefaultDatePickerStyle() }
}

extension DatePickerStyle where Self == CompactDatePickerStyle {
    nonisolated public static var compact: CompactDatePickerStyle { CompactDatePickerStyle() }
}

extension DatePickerStyle where Self == GraphicalDatePickerStyle {
    nonisolated public static var graphical: GraphicalDatePickerStyle { GraphicalDatePickerStyle() }
}

extension DatePickerStyle where Self == WheelDatePickerStyle {
    nonisolated public static var wheel: WheelDatePickerStyle { WheelDatePickerStyle() }
}

extension DatePickerStyle where Self == FieldDatePickerStyle {
    nonisolated public static var field: FieldDatePickerStyle { FieldDatePickerStyle() }
}

extension DatePickerStyle where Self == StepperFieldDatePickerStyle {
    nonisolated public static var stepperField: StepperFieldDatePickerStyle { StepperFieldDatePickerStyle() }
}

extension View {
    /// A style of the app draws the picker. The named ones change nothing yet.
    nonisolated public func datePickerStyle<S: DatePickerStyle>(_ style: S) -> some View {
        if let named = style as? any _NamedStyle, !["automatic", "compact"].contains(named.styleName) { _hasNoEffectYet() }
        return controlStyle(style) { $0.makeBody(configuration: $1) }
    }
}

// MARK: Menu

public struct MenuStyleConfiguration {
    public typealias Label = _StyleContent
    public typealias Content = _StyleContent
    let label: Label
    let content: Content
}

@MainActor @preconcurrency
public protocol MenuStyle {
    associatedtype Body: View
    typealias Configuration = MenuStyleConfiguration
    @ViewBuilder func makeBody(configuration: Configuration) -> Body
}

public struct MenuStyleDescriptor: MenuStyle, _NamedStyle, Equatable, Hashable, Sendable {
    public let name: String
    nonisolated var styleName: String { name }
    public static let automatic = MenuStyleDescriptor(name: "automatic")
    public static let button = MenuStyleDescriptor(name: "button")
    public static let borderlessButton = MenuStyleDescriptor(name: "borderlessButton")
    public func makeBody(configuration: Configuration) -> some View { Menu(configuration) }
}

public struct DefaultMenuStyle: MenuStyle, _NamedStyle {
    nonisolated var styleName: String { "automatic" }
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View { Menu(configuration) }
}

public struct ButtonMenuStyle: MenuStyle, _NamedStyle {
    nonisolated var styleName: String { "button" }
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View { Menu(configuration) }
}

public struct BorderlessButtonMenuStyle: MenuStyle, _NamedStyle {
    nonisolated var styleName: String { "borderlessButton" }
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View { Menu(configuration) }
}

extension MenuStyle where Self == MenuStyleDescriptor {
    nonisolated public static var automatic: MenuStyleDescriptor { MenuStyleDescriptor(name: "automatic") }
    nonisolated public static var button: MenuStyleDescriptor { MenuStyleDescriptor(name: "button") }
    nonisolated public static var borderlessButton: MenuStyleDescriptor { MenuStyleDescriptor(name: "borderlessButton") }
}

extension View {
    /// Menus also follow `buttonStyle`, unless this says that they have no border.
    public func menuStyle<S: MenuStyle>(_ style: S) -> some View {
        let name = (style as? any _NamedStyle)?.styleName
        return ModifierView(content: self) { $0.menuStyleName = name }.controlStyle(style) { $0.makeBody(configuration: $1) }
    }
}

// MARK: Form

public struct FormStyleConfiguration {
    public typealias Content = _StyleContent
    public let content: Content
}

@MainActor @preconcurrency
public protocol FormStyle {
    associatedtype Body: View
    typealias Configuration = FormStyleConfiguration
    @ViewBuilder func makeBody(configuration: Configuration) -> Body
}

public struct FormStyleDescriptor: FormStyle, _NamedStyle, Equatable, Hashable, Sendable {
    public let name: String
    nonisolated var styleName: String { name }
    public static let automatic = FormStyleDescriptor(name: "automatic")
    public static let grouped = FormStyleDescriptor(name: "grouped")
    public static let columns = FormStyleDescriptor(name: "columns")
    public func makeBody(configuration: Configuration) -> some View { Form(configuration) }
}

public struct AutomaticFormStyle: FormStyle, _NamedStyle {
    nonisolated var styleName: String { "automatic" }
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View { Form(configuration) }
}

public struct GroupedFormStyle: FormStyle, _NamedStyle {
    nonisolated var styleName: String { "grouped" }
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View { Form(configuration) }
}

public struct ColumnsFormStyle: FormStyle, _NamedStyle {
    nonisolated var styleName: String { "columns" }
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View { Form(configuration) }
}

extension FormStyle where Self == FormStyleDescriptor {
    nonisolated public static var automatic: FormStyleDescriptor { FormStyleDescriptor(name: "automatic") }
    nonisolated public static var grouped: FormStyleDescriptor { FormStyleDescriptor(name: "grouped") }
    nonisolated public static var columns: FormStyleDescriptor { FormStyleDescriptor(name: "columns") }
}

extension View {
    /// `.columns` puts the labels of the controls in a column before them. Forms are grouped otherwise.
    nonisolated public func formStyle<S: FormStyle>(_ style: S) -> some View {
        let descriptor = FormStyleDescriptor(name: (style as? any _NamedStyle)?.styleName ?? "automatic")
        return transformEnvironment(\.formStyle) { $0 = descriptor }.controlStyle(style) { $0.makeBody(configuration: $1) }
    }
}

// MARK: TextField

@MainActor @preconcurrency
public protocol TextFieldStyle {
    associatedtype _Body: View
    typealias _Label = _StyleContent
    @ViewBuilder func _body(configuration: TextField<_Label>) -> _Body
}

public struct TextFieldStyleDescriptor: TextFieldStyle, _NamedStyle, Equatable, Hashable, Sendable {
    public let name: String
    nonisolated var styleName: String { name }
    public static let automatic = TextFieldStyleDescriptor(name: "automatic")
    public static let plain = TextFieldStyleDescriptor(name: "plain")
    public static let roundedBorder = TextFieldStyleDescriptor(name: "roundedBorder")
    public func _body(configuration: TextField<_Label>) -> some View { configuration }
}

public struct DefaultTextFieldStyle: TextFieldStyle, _NamedStyle {
    nonisolated var styleName: String { "automatic" }
    nonisolated public init() {}
    public func _body(configuration: TextField<_Label>) -> some View { configuration }
}

public struct PlainTextFieldStyle: TextFieldStyle, _NamedStyle {
    nonisolated var styleName: String { "plain" }
    nonisolated public init() {}
    public func _body(configuration: TextField<_Label>) -> some View { configuration }
}

public struct RoundedBorderTextFieldStyle: TextFieldStyle, _NamedStyle {
    nonisolated var styleName: String { "roundedBorder" }
    nonisolated public init() {}
    public func _body(configuration: TextField<_Label>) -> some View { configuration }
}

/// Its corners are round here.
public struct SquareBorderTextFieldStyle: TextFieldStyle, _NamedStyle {
    nonisolated var styleName: String { "roundedBorder" }
    nonisolated public init() {}
    public func _body(configuration: TextField<_Label>) -> some View { configuration }
}

extension TextFieldStyle where Self == TextFieldStyleDescriptor {
    nonisolated public static var automatic: TextFieldStyleDescriptor { TextFieldStyleDescriptor(name: "automatic") }
    nonisolated public static var plain: TextFieldStyleDescriptor { TextFieldStyleDescriptor(name: "plain") }
    nonisolated public static var roundedBorder: TextFieldStyleDescriptor { TextFieldStyleDescriptor(name: "roundedBorder") }
    /// Its corners are round here.
    nonisolated public static var squareBorder: TextFieldStyleDescriptor { TextFieldStyleDescriptor(name: "roundedBorder") }
}

extension View {
    /// What a style of the app gets is a field without a border.
    public func textFieldStyle<S: TextFieldStyle>(_ style: S) -> some View {
        let name = (style as? any _NamedStyle)?.styleName ?? "plain"
        return ModifierView(content: self) { $0.textFieldStyleName = name }.controlStyle(style) { $0._body(configuration: $1) }
    }
}

/// What was set on a field from outside, such as its focus. It belongs to the field, and not to
/// what a style puts around that.
struct _FieldModifiers {
    let field: ModifierContext
    let rest: ModifierContext

    init(_ modifiers: ModifierContext) {
        field = modifiers
        var rest = modifiers
        rest.focusChanged = nil
        rest.onSubmit = nil
        rest.isFocused = nil
        rest.accessibilityLabel = nil
        rest.accessibilityIdentifier = nil
        self.rest = rest
    }

    func added(to modifiers: ModifierContext) -> ModifierContext {
        var all = modifiers
        if all.focusChanged == nil { all.focusChanged = field.focusChanged }
        if all.onSubmit == nil { all.onSubmit = field.onSubmit }
        if all.isFocused == nil { all.isFocused = field.isFocused }
        if all.accessibilityLabel == nil { all.accessibilityLabel = field.accessibilityLabel }
        if all.accessibilityIdentifier == nil { all.accessibilityIdentifier = field.accessibilityIdentifier }
        return all
    }
}

// MARK: List and Picker

/// The hosts draw lists, so an app can't write a style of its own.
public protocol ListStyle: Sendable {}

public struct ListStyleDescriptor: ListStyle, _NamedStyle, Equatable, Hashable, Sendable {
    public let name: String
    var styleName: String { name }
    var alternatesRows: Bool?

    public static let automatic = ListStyleDescriptor(name: "automatic")
    public static let plain = ListStyleDescriptor(name: "plain")
    public static let inset = ListStyleDescriptor(name: "inset")
    public static let insetGrouped = ListStyleDescriptor(name: "insetGrouped")
    public static let grouped = ListStyleDescriptor(name: "grouped")
    public static let sidebar = ListStyleDescriptor(name: "sidebar")
    public static let bordered = ListStyleDescriptor(name: "bordered")

    nonisolated init(name: String, alternatesRows: Bool? = nil) {
        self.name = name
        self.alternatesRows = alternatesRows
    }
}

public struct DefaultListStyle: ListStyle, _NamedStyle {
    var styleName: String { "automatic" }
    nonisolated public init() {}
}

public struct PlainListStyle: ListStyle, _NamedStyle {
    var styleName: String { "plain" }
    nonisolated public init() {}
}

public struct InsetListStyle: ListStyle, _NamedStyle {
    var styleName: String { "inset" }
    var alternatesRows: Bool?
    nonisolated public init() {}
    nonisolated public init(alternatesRowBackgrounds: Bool) { alternatesRows = alternatesRowBackgrounds }
}

public struct InsetGroupedListStyle: ListStyle, _NamedStyle {
    var styleName: String { "insetGrouped" }
    nonisolated public init() {}
}

public struct GroupedListStyle: ListStyle, _NamedStyle {
    var styleName: String { "grouped" }
    nonisolated public init() {}
}

public struct SidebarListStyle: ListStyle, _NamedStyle {
    var styleName: String { "sidebar" }
    nonisolated public init() {}
}

public struct BorderedListStyle: ListStyle, _NamedStyle {
    var styleName: String { "bordered" }
    var alternatesRows: Bool?
    nonisolated public init() {}
    nonisolated public init(alternatesRowBackgrounds: Bool) { alternatesRows = alternatesRowBackgrounds }
}

extension ListStyle where Self == ListStyleDescriptor {
    nonisolated public static var automatic: ListStyleDescriptor { ListStyleDescriptor(name: "automatic") }
    nonisolated public static var plain: ListStyleDescriptor { ListStyleDescriptor(name: "plain") }
    nonisolated public static var inset: ListStyleDescriptor { ListStyleDescriptor(name: "inset") }
    nonisolated public static var insetGrouped: ListStyleDescriptor { ListStyleDescriptor(name: "insetGrouped") }
    nonisolated public static var grouped: ListStyleDescriptor { ListStyleDescriptor(name: "grouped") }
    nonisolated public static var sidebar: ListStyleDescriptor { ListStyleDescriptor(name: "sidebar") }
    nonisolated public static var bordered: ListStyleDescriptor { ListStyleDescriptor(name: "bordered") }
    nonisolated public static func inset(alternatesRowBackgrounds: Bool) -> ListStyleDescriptor {
        ListStyleDescriptor(name: "inset", alternatesRows: alternatesRowBackgrounds)
    }
    nonisolated public static func bordered(alternatesRowBackgrounds: Bool) -> ListStyleDescriptor {
        ListStyleDescriptor(name: "bordered", alternatesRows: alternatesRowBackgrounds)
    }
}

/// The hosts draw pickers, so an app can't write a style of its own.
public protocol PickerStyle: Sendable {}

public struct PickerStyleDescriptor: PickerStyle, _NamedStyle, Equatable, Hashable, Sendable {
    public let name: String
    var styleName: String { name }
    public static let automatic = PickerStyleDescriptor(name: "automatic")
    public static let menu = PickerStyleDescriptor(name: "menu")
    public static let segmented = PickerStyleDescriptor(name: "segmented")
    public static let inline = PickerStyleDescriptor(name: "inline")
    public static let wheel = PickerStyleDescriptor(name: "wheel")
}

public struct DefaultPickerStyle: PickerStyle, _NamedStyle {
    var styleName: String { "automatic" }
    nonisolated public init() {}
}

public struct SegmentedPickerStyle: PickerStyle, _NamedStyle {
    var styleName: String { "segmented" }
    nonisolated public init() {}
}

public struct MenuPickerStyle: PickerStyle, _NamedStyle {
    var styleName: String { "menu" }
    nonisolated public init() {}
}

public struct InlinePickerStyle: PickerStyle, _NamedStyle {
    var styleName: String { "inline" }
    nonisolated public init() {}
}

public struct WheelPickerStyle: PickerStyle, _NamedStyle {
    var styleName: String { "wheel" }
    nonisolated public init() {}
}

/// Segments, as the hosts have no palettes.
public struct PalettePickerStyle: PickerStyle, _NamedStyle {
    var styleName: String { "segmented" }
    nonisolated public init() {}
}

/// Radio buttons, which `.inline` shows too.
public struct RadioGroupPickerStyle: PickerStyle, _NamedStyle {
    var styleName: String { "inline" }
    nonisolated public init() {}
}

/// A menu in place of a page with the choices.
public struct NavigationLinkPickerStyle: PickerStyle, _NamedStyle {
    var styleName: String { "menu" }
    nonisolated public init() {}
}

public struct PopUpButtonPickerStyle: PickerStyle, _NamedStyle {
    var styleName: String { "menu" }
    nonisolated public init() {}
}

/// Segments, as in `.segmented`.
public struct TabsPickerStyle: PickerStyle, _NamedStyle {
    var styleName: String { "segmented" }
    nonisolated public init() {}
}

extension PickerStyle where Self == PickerStyleDescriptor {
    nonisolated public static var automatic: PickerStyleDescriptor { PickerStyleDescriptor(name: "automatic") }
    nonisolated public static var menu: PickerStyleDescriptor { PickerStyleDescriptor(name: "menu") }
    nonisolated public static var segmented: PickerStyleDescriptor { PickerStyleDescriptor(name: "segmented") }
    nonisolated public static var inline: PickerStyleDescriptor { PickerStyleDescriptor(name: "inline") }
    nonisolated public static var wheel: PickerStyleDescriptor { PickerStyleDescriptor(name: "wheel") }
}

extension PickerStyle where Self == PalettePickerStyle {
    nonisolated public static var palette: PalettePickerStyle { PalettePickerStyle() }
}

extension PickerStyle where Self == RadioGroupPickerStyle {
    nonisolated public static var radioGroup: RadioGroupPickerStyle { RadioGroupPickerStyle() }
}

extension PickerStyle where Self == NavigationLinkPickerStyle {
    nonisolated public static var navigationLink: NavigationLinkPickerStyle { NavigationLinkPickerStyle() }
}

extension PickerStyle where Self == TabsPickerStyle {
    nonisolated public static var tabs: TabsPickerStyle { TabsPickerStyle() }
}

extension View {
    nonisolated public func pickerStyle<S: PickerStyle>(_ style: S) -> ModifierView<Self> {
        let name = (style as? any _NamedStyle)?.styleName ?? "automatic"
        return ModifierView(content: self) { $0.pickerStyleName = name }
    }

    nonisolated public func listStyle<S: ListStyle>(_ style: S) -> ModifierView<Self> {
        let name = (style as? any _NamedStyle)?.styleName ?? "automatic"
        let alternatesRows = (style as? ListStyleDescriptor)?.alternatesRows
            ?? (style as? InsetListStyle)?.alternatesRows ?? (style as? BorderedListStyle)?.alternatesRows
        return ModifierView(content: self) {
            $0.listStyleName = name
            if let alternatesRows { $0.alternatesRows = alternatesRows }
        }
    }
}
