// `PrimitiveButtonStyle`: a style that decides itself when the button's action runs.

public struct PrimitiveButtonStyleConfiguration {
    public struct Label: View {
        nonisolated(unsafe) let content: AnyView
        public var body: some View { content }
    }

    public let role: ButtonRole?
    public let label: Label
    let title: String?
    let systemImage: String?
    let action: @MainActor () -> Void
    let afterAction: (@MainActor () -> Void)?

    /// Runs the button's action.
    @MainActor public func trigger() {
        action()
        afterAction?()
    }
}

@MainActor @preconcurrency
public protocol PrimitiveButtonStyle {
    associatedtype Body: View
    typealias Configuration = PrimitiveButtonStyleConfiguration

    @ViewBuilder
    func makeBody(configuration: Self.Configuration) -> Self.Body
}

public extension Button where LabelView == PrimitiveButtonStyleConfiguration.Label {
    /// The button a `PrimitiveButtonStyle` is given, to be styled further.
    nonisolated init(_ configuration: PrimitiveButtonStyleConfiguration) {
        self.init(
            title: configuration.title, systemImage: configuration.systemImage, role: configuration.role,
            action: configuration.action, customLabel: configuration.title == nil ? configuration.label : nil)
    }
}

public struct PlainButtonStyle: PrimitiveButtonStyle, Sendable {
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View { Button(configuration).buttonStyle(.plain) }
}

public struct BorderlessButtonStyle: PrimitiveButtonStyle, Sendable {
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View { Button(configuration).buttonStyle(.borderless) }
}

public struct BorderedButtonStyle: PrimitiveButtonStyle, Sendable {
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View { Button(configuration).buttonStyle(.bordered) }
}

public struct BorderedProminentButtonStyle: PrimitiveButtonStyle, Sendable {
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View { Button(configuration).buttonStyle(.borderedProminent) }
}

public struct DefaultButtonStyle: PrimitiveButtonStyle, Sendable {
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View { Button(configuration).buttonStyle(.automatic) }
}

public extension PrimitiveButtonStyle where Self == PlainButtonStyle {
    nonisolated static var plain: PlainButtonStyle { PlainButtonStyle() }
}

public extension PrimitiveButtonStyle where Self == BorderlessButtonStyle {
    nonisolated static var borderless: BorderlessButtonStyle { BorderlessButtonStyle() }
}

public extension PrimitiveButtonStyle where Self == BorderedButtonStyle {
    nonisolated static var bordered: BorderedButtonStyle { BorderedButtonStyle() }
}

public extension PrimitiveButtonStyle where Self == BorderedProminentButtonStyle {
    nonisolated static var borderedProminent: BorderedProminentButtonStyle { BorderedProminentButtonStyle() }
}

public extension PrimitiveButtonStyle where Self == DefaultButtonStyle {
    nonisolated static var automatic: DefaultButtonStyle { DefaultButtonStyle() }
}

/// A button that looks like a link.
public struct LinkButtonStyle: PrimitiveButtonStyle, Sendable {
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View { Button(configuration).buttonStyle(.borderless) }
}

/// For the bar above a list or an editor, where it narrows what is shown. Drawn as a borderless button.
public struct AccessoryBarButtonStyle: PrimitiveButtonStyle, Sendable {
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View { Button(configuration).buttonStyle(.borderless) }
}

/// For an action in such a bar. Drawn as a small bordered button.
public struct AccessoryBarActionButtonStyle: PrimitiveButtonStyle, Sendable {
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View { Button(configuration).buttonStyle(.bordered).controlSize(.small) }
}

public extension PrimitiveButtonStyle where Self == LinkButtonStyle {
    nonisolated static var link: LinkButtonStyle { LinkButtonStyle() }
}

public extension PrimitiveButtonStyle where Self == AccessoryBarButtonStyle {
    nonisolated static var accessoryBar: AccessoryBarButtonStyle { AccessoryBarButtonStyle() }
}

public extension PrimitiveButtonStyle where Self == AccessoryBarActionButtonStyle {
    nonisolated static var accessoryBarAction: AccessoryBarActionButtonStyle { AccessoryBarActionButtonStyle() }
}

struct _CustomPrimitiveButtonStyle: _StyleInput {
    nonisolated(unsafe) let style: Any
    let body: @MainActor (PrimitiveButtonStyleConfiguration) -> AnyView

    @MainActor init<S: PrimitiveButtonStyle>(_ style: S) {
        self.style = style
        body = { configuration in
            AnyView(_StyleBody(style: style) { $0.makeBody(configuration: configuration) })
        }
    }
}

public extension View {
    @_disfavoredOverload
    func buttonStyle<S: PrimitiveButtonStyle>(_ style: S) -> ModifierView<Self> {
        let name: String = switch style {
        case is PlainButtonStyle: "plain"
        case is BorderlessButtonStyle: "borderless"
        case is BorderedButtonStyle: "bordered"
        case is BorderedProminentButtonStyle: "borderedProminent"
        case is DefaultButtonStyle: "automatic"
        default: String(describing: S.self)
        }
        let custom = style is any _BuiltinControlStyle ? nil : _CustomPrimitiveButtonStyle(style)
        return ModifierView(content: self) {
            $0.buttonStyleName = name
            $0.customPrimitiveButtonStyle = custom
        }
    }
}
