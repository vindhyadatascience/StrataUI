// `.labelStyle`: which parts of the labels inside show, or an app's own arrangement of them.

public struct LabelStyleConfiguration {
    public struct Title: View {
        nonisolated(unsafe) let content: AnyView
        public var body: some View { content }
    }

    public struct Icon: View {
        nonisolated(unsafe) let content: AnyView
        public var body: some View { content }
    }

    public let title: Title
    public let icon: Icon
}

@MainActor @preconcurrency
public protocol LabelStyle {
    associatedtype Body: View
    typealias Configuration = LabelStyleConfiguration

    @ViewBuilder
    func makeBody(configuration: Self.Configuration) -> Self.Body
}

public struct DefaultLabelStyle: LabelStyle, Sendable {
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View { Label(configuration) }
}

public struct TitleAndIconLabelStyle: LabelStyle, Sendable {
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View { Label(configuration) }
}

public struct IconOnlyLabelStyle: LabelStyle, Sendable {
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View { configuration.icon }
}

public struct TitleOnlyLabelStyle: LabelStyle, Sendable {
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View { configuration.title }
}

public extension LabelStyle where Self == DefaultLabelStyle {
    nonisolated static var automatic: DefaultLabelStyle { DefaultLabelStyle() }
}

public extension LabelStyle where Self == TitleAndIconLabelStyle {
    nonisolated static var titleAndIcon: TitleAndIconLabelStyle { TitleAndIconLabelStyle() }
}

public extension LabelStyle where Self == IconOnlyLabelStyle {
    nonisolated static var iconOnly: IconOnlyLabelStyle { IconOnlyLabelStyle() }
}

public extension LabelStyle where Self == TitleOnlyLabelStyle {
    nonisolated static var titleOnly: TitleOnlyLabelStyle { TitleOnlyLabelStyle() }
}

public extension Label where Title == LabelStyleConfiguration.Title, Icon == LabelStyleConfiguration.Icon {
    /// The label a style was given, in the standard arrangement.
    nonisolated init(_ configuration: LabelStyleConfiguration) {
        self.init(title: { configuration.title }, icon: { configuration.icon })
    }
}

public extension View {
    /// For the labels inside, and the buttons made with a title and an image.
    nonisolated func labelStyle<S: LabelStyle>(_ style: S) -> EnvironmentModifierView<Self> {
        nonisolated(unsafe) let style = style
        return EnvironmentModifierView(content: self) { $0.inheritedStyles.labelStyle = _LabelStyleBox(style) }
    }
}

struct _LabelStyleBox: _StyleInput {
    enum Parts { case both, icon, title }

    /// What a built-in style shows; `nil` for an app's own style.
    let parts: Parts?
    nonisolated(unsafe) let style: Any
    let body: @MainActor (LabelStyleConfiguration) -> AnyView

    @MainActor init<S: LabelStyle>(_ style: S) {
        self.style = style
        parts = switch style {
        case is IconOnlyLabelStyle: .icon
        case is TitleOnlyLabelStyle: .title
        case is DefaultLabelStyle, is TitleAndIconLabelStyle: .both
        default: nil
        }
        body = { configuration in
            // A label inside the style's body has the standard arrangement.
            AnyView(_StyleBody(style: style) { $0.makeBody(configuration: configuration) }
                .environment(\.inheritedStyles.labelStyle, nil))
        }
    }
}
