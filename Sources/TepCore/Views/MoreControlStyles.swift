// Styles of control groups, text editors, page dots and arrangements, and the names of those that
// only Apple's hosts tell apart.

import Foundation

/// What the app's style makes of a control that is made of views, or else `standard`.
private struct _Styled<Configuration, Standard: View>: View {
    let configuration: Configuration
    @ViewBuilder let standard: () -> Standard
    @Environment(\.[style: _ControlStyleTag<Configuration>()]) private var style

    var body: some View {
        if let style {
            style.makeBody(configuration)
                // The same control in the style is the host's own.
                .transformEnvironment(\.[style: _ControlStyleTag<Configuration>()]) { $0 = nil }
        } else {
            standard()
        }
    }
}

// MARK: ControlGroup

public struct ControlGroupStyleConfiguration {
    public typealias Content = _StyleContent
    public typealias Label = _StyleContent
    public let content: Content
    public let label: Label
}

@MainActor @preconcurrency
public protocol ControlGroupStyle {
    associatedtype Body: View
    typealias Configuration = ControlGroupStyleConfiguration
    @ViewBuilder func makeBody(configuration: Configuration) -> Body
}

public struct AutomaticControlGroupStyle: ControlGroupStyle, _NamedStyle, Sendable {
    nonisolated var styleName: String { "automatic" }
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View { ControlGroup(configuration) }
}

public struct NavigationControlGroupStyle: ControlGroupStyle, _NamedStyle, Sendable {
    nonisolated var styleName: String { "automatic" }
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View { ControlGroup(configuration) }
}

public struct PaletteControlGroupStyle: ControlGroupStyle, _NamedStyle, Sendable {
    nonisolated var styleName: String { "automatic" }
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View { ControlGroup(configuration) }
}

/// A button with the group's label, which opens a menu of its controls.
public struct MenuControlGroupStyle: ControlGroupStyle, Sendable {
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        Menu {
            configuration.content
        } label: {
            if configuration.label.view == nil { Image(systemName: "ellipsis") } else { configuration.label }
        }
    }
}

/// The same menu: no other host has a smaller one.
public struct CompactMenuControlGroupStyle: ControlGroupStyle, Sendable {
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View { MenuControlGroupStyle().makeBody(configuration: configuration) }
}

extension ControlGroupStyle where Self == AutomaticControlGroupStyle {
    nonisolated public static var automatic: AutomaticControlGroupStyle { AutomaticControlGroupStyle() }
}
extension ControlGroupStyle where Self == NavigationControlGroupStyle {
    nonisolated public static var navigation: NavigationControlGroupStyle { NavigationControlGroupStyle() }
}
extension ControlGroupStyle where Self == PaletteControlGroupStyle {
    nonisolated public static var palette: PaletteControlGroupStyle { PaletteControlGroupStyle() }
}
extension ControlGroupStyle where Self == MenuControlGroupStyle {
    nonisolated public static var menu: MenuControlGroupStyle { MenuControlGroupStyle() }
}
extension ControlGroupStyle where Self == CompactMenuControlGroupStyle {
    nonisolated public static var compactMenu: CompactMenuControlGroupStyle { CompactMenuControlGroupStyle() }
}

@MainActor
private protocol LabeledGroup {
    var configuration: ControlGroupStyleConfiguration { get }
}

/// The controls of a group that has a label, which only some styles show.
public struct LabeledControlGroupContent<Content: View, Label: View>: View, LabeledGroup {
    nonisolated(unsafe) let content: Content
    nonisolated(unsafe) let label: Label

    nonisolated init(content: Content, label: Label) {
        self.content = content
        self.label = label
    }

    fileprivate var configuration: ControlGroupStyleConfiguration {
        ControlGroupStyleConfiguration(content: _StyleContent(content), label: _StyleContent(label))
    }

    public var body: some View { content }
}

public struct ControlGroup<Content: View>: View {
    nonisolated(unsafe) public let content: Content
    nonisolated(unsafe) private let configuration: ControlGroupStyleConfiguration?

    nonisolated public init(@ViewBuilder content: () -> Content) {
        self.content = content()
        configuration = nil
    }

    nonisolated public init(_ configuration: ControlGroupStyleConfiguration) where Content == ControlGroupStyleConfiguration.Content {
        content = configuration.content
        self.configuration = configuration
    }

    nonisolated public init<C: View, L: View>(@ViewBuilder content: () -> C, @ViewBuilder label: () -> L)
    where Content == LabeledControlGroupContent<C, L> {
        self.content = LabeledControlGroupContent(content: content(), label: label())
        configuration = nil
    }

    nonisolated public init<C: View>(_ titleKey: LocalizedStringKey, @ViewBuilder content: () -> C)
    where Content == LabeledControlGroupContent<C, Text> {
        self.init(content: content) { Text(titleKey) }
    }

    @_disfavoredOverload
    nonisolated public init<C: View, S: StringProtocol>(_ title: S, @ViewBuilder content: () -> C)
    where Content == LabeledControlGroupContent<C, Text> {
        self.init(content: content) { Text(verbatim: String(title)) }
    }

    nonisolated public init<C: View>(_ titleKey: LocalizedStringKey, systemImage: String, @ViewBuilder content: () -> C)
    where Content == LabeledControlGroupContent<C, Label<Text, Image>> {
        self.init(content: content) { Label(titleKey, systemImage: systemImage) }
    }

    @_disfavoredOverload
    nonisolated public init<C: View, S: StringProtocol>(_ title: S, systemImage: String, @ViewBuilder content: () -> C)
    where Content == LabeledControlGroupContent<C, Label<Text, Image>> {
        self.init(content: content) { Label(String(title), systemImage: systemImage) }
    }

    public var body: some View {
        _Styled(
            configuration: configuration ?? (content as? any LabeledGroup)?.configuration
                ?? ControlGroupStyleConfiguration(content: _StyleContent(content), label: _StyleContent(nil as EmptyView?))
        ) {
            HStack(spacing: 8) { content }
        }
    }
}

extension View {
    nonisolated public func controlGroupStyle<S: ControlGroupStyle>(_ style: S) -> some View {
        controlStyle(style) { $0.makeBody(configuration: $1) }
    }
}

// MARK: TextEditor

/// Empty, as Apple's is: a style can't get at the editor.
public struct TextEditorStyleConfiguration {}

@MainActor @preconcurrency
public protocol TextEditorStyle {
    associatedtype Body: View
    typealias Configuration = TextEditorStyleConfiguration
    @ViewBuilder func makeBody(configuration: Configuration) -> Body
}

/// With the border that the host's editors have.
public struct AutomaticTextEditorStyle: TextEditorStyle, _NamedStyle {
    nonisolated var styleName: String { "automatic" }
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View { EmptyView() }
}

public struct PlainTextEditorStyle: TextEditorStyle, _NamedStyle {
    nonisolated var styleName: String { "plain" }
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View { EmptyView() }
}

public struct RoundedBorderTextEditorStyle: TextEditorStyle, _NamedStyle {
    nonisolated var styleName: String { "roundedBorder" }
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View { EmptyView() }
}

extension TextEditorStyle where Self == AutomaticTextEditorStyle {
    nonisolated public static var automatic: AutomaticTextEditorStyle { AutomaticTextEditorStyle() }
}
extension TextEditorStyle where Self == PlainTextEditorStyle {
    nonisolated public static var plain: PlainTextEditorStyle { PlainTextEditorStyle() }
}
extension TextEditorStyle where Self == RoundedBorderTextEditorStyle {
    nonisolated public static var roundedBorder: RoundedBorderTextEditorStyle { RoundedBorderTextEditorStyle() }
}

private struct TextEditorStyleNameKey: EnvironmentKey {
    static let defaultValue: String? = nil
}

private struct PageDotsBackgroundKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// Nil for the host's own.
    var textEditorStyleName: String? {
        get { self[TextEditorStyleNameKey.self] }
        set { self[TextEditorStyleNameKey.self] = newValue }
    }

    var pageDotsHaveBackground: Bool {
        get { self[PageDotsBackgroundKey.self] }
        set { self[PageDotsBackgroundKey.self] = newValue }
    }
}

extension View {
    nonisolated public func textEditorStyle(_ style: some TextEditorStyle) -> some View {
        #if os(Windows)
        _hasNoEffectYet()
        #endif
        let name = (style as? any _NamedStyle)?.styleName
        return transformEnvironment(\.textEditorStyleName) { $0 = name == "automatic" ? nil : name }
            .controlStyle(style) { (style, configuration: TextEditorStyleConfiguration) in style.makeBody(configuration: configuration) }
    }
}

// MARK: The dots under pages

public protocol IndexViewStyle {
    var _hasBackground: Bool { get }
}

public struct PageIndexViewStyle: IndexViewStyle, Sendable {
    public struct BackgroundDisplayMode: Hashable, Sendable {
        let isShown: Bool
        public static let automatic = BackgroundDisplayMode(isShown: false)
        /// Apple shows it while a finger is on the dots; here it always shows.
        public static let interactive = BackgroundDisplayMode(isShown: true)
        public static let always = BackgroundDisplayMode(isShown: true)
        public static let never = BackgroundDisplayMode(isShown: false)
    }

    public let _hasBackground: Bool
    nonisolated public init(backgroundDisplayMode: BackgroundDisplayMode = .automatic) { _hasBackground = backgroundDisplayMode.isShown }
}

extension IndexViewStyle where Self == PageIndexViewStyle {
    nonisolated public static var page: PageIndexViewStyle { PageIndexViewStyle() }
    nonisolated public static func page(backgroundDisplayMode: PageIndexViewStyle.BackgroundDisplayMode) -> PageIndexViewStyle {
        PageIndexViewStyle(backgroundDisplayMode: backgroundDisplayMode)
    }
}

extension View {
    nonisolated public func indexViewStyle<S: IndexViewStyle>(_ style: S) -> some View {
        #if !os(Android)
        _hasNoEffectYet()
        #endif
        let hasBackground = style._hasBackground
        return transformEnvironment(\.pageDotsHaveBackground) { $0 = hasBackground }
    }
}

// MARK: ArrangementView

public struct ArrangementViewStyleConfiguration {
    public typealias Primary = _StyleContent
    public typealias Secondary = _StyleContent
    public let primary: Primary
    public let secondary: Secondary
}

@MainActor @preconcurrency
public protocol ArrangementViewStyle {
    associatedtype Body: View
    typealias Configuration = ArrangementViewStyleConfiguration
    @ViewBuilder func makeBody(configuration: Configuration) -> Body
}

/// Two views that share the room, in the way that the style says.
public struct ArrangementView<Primary: View, Secondary: View>: View {
    nonisolated(unsafe) private let configuration: ArrangementViewStyleConfiguration

    nonisolated public init(@ViewBuilder primary: () -> Primary, @ViewBuilder secondary: () -> Secondary) {
        configuration = ArrangementViewStyleConfiguration(primary: _StyleContent(primary()), secondary: _StyleContent(secondary()))
    }

    nonisolated public init(_ configuration: ArrangementViewStyleConfiguration)
    where Primary == ArrangementViewStyleConfiguration.Primary, Secondary == ArrangementViewStyleConfiguration.Secondary {
        self.configuration = configuration
    }

    public var body: some View {
        _Styled(configuration: configuration) { SplitArrangementViewStyle().makeBody(configuration: configuration) }
    }
}

public struct AutomaticArrangementViewStyle: ArrangementViewStyle, _NamedStyle {
    nonisolated var styleName: String { "automatic" }
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View { SplitArrangementViewStyle().makeBody(configuration: configuration) }
}

/// Half of the room each: side by side where it is wider than high, or else one above the other.
public struct SplitArrangementViewStyle: ArrangementViewStyle {
    private var axes: Axis.Set = [.horizontal, .vertical]
    nonisolated public init() {}

    /// Along which axes the views may be put.
    nonisolated public func axes(_ axes: Axis.Set) -> SplitArrangementViewStyle {
        var style = self
        style.axes = axes
        return style
    }

    public func makeBody(configuration: Configuration) -> some View {
        GeometryReader { proxy in
            let isWide = axes.contains(.horizontal) && (!axes.contains(.vertical) || proxy.size.width > proxy.size.height)
            let layout = isWide ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 0))
            let width = isWide ? proxy.size.width / 2 : proxy.size.width
            let height = isWide ? proxy.size.height : proxy.size.height / 2
            layout {
                configuration.primary.frame(width: width, height: height)
                configuration.secondary.frame(width: width, height: height)
            }
        }
    }
}

/// The secondary view lies over the primary one, at its bottom.
public struct OverlayArrangementViewStyle: ArrangementViewStyle {
    nonisolated public init() {}

    /// Without effect: it is always the bottom.
    nonisolated public func axes(_ axes: Axis.Set) -> OverlayArrangementViewStyle { self }

    public func makeBody(configuration: Configuration) -> some View {
        ZStack(alignment: .bottom) {
            configuration.primary.frame(maxWidth: .infinity, maxHeight: .infinity)
            configuration.secondary
        }
    }
}

extension ArrangementViewStyle where Self == AutomaticArrangementViewStyle {
    nonisolated public static var automatic: AutomaticArrangementViewStyle { AutomaticArrangementViewStyle() }
}
extension ArrangementViewStyle where Self == SplitArrangementViewStyle {
    nonisolated public static var split: SplitArrangementViewStyle { SplitArrangementViewStyle() }
}
extension ArrangementViewStyle where Self == OverlayArrangementViewStyle {
    nonisolated public static var overlay: OverlayArrangementViewStyle { OverlayArrangementViewStyle() }
}

extension View {
    nonisolated public func arrangementViewStyle(_ style: some ArrangementViewStyle) -> some View {
        controlStyle(style) { $0.makeBody(configuration: $1) }
    }
}

// MARK: NavigationSplitView

public struct NavigationSplitViewStyleConfiguration {}

/// Only the three names: Apple's configuration is empty, so an app can't make a style of its own.
public protocol NavigationSplitViewStyle: Sendable {
    typealias Configuration = NavigationSplitViewStyleConfiguration
}

public struct AutomaticNavigationSplitViewStyle: NavigationSplitViewStyle { nonisolated public init() {} }
public struct BalancedNavigationSplitViewStyle: NavigationSplitViewStyle { nonisolated public init() {} }
public struct ProminentDetailNavigationSplitViewStyle: NavigationSplitViewStyle { nonisolated public init() {} }

extension NavigationSplitViewStyle where Self == AutomaticNavigationSplitViewStyle {
    nonisolated public static var automatic: AutomaticNavigationSplitViewStyle { AutomaticNavigationSplitViewStyle() }
}
extension NavigationSplitViewStyle where Self == BalancedNavigationSplitViewStyle {
    nonisolated public static var balanced: BalancedNavigationSplitViewStyle { BalancedNavigationSplitViewStyle() }
}
extension NavigationSplitViewStyle where Self == ProminentDetailNavigationSplitViewStyle {
    nonisolated public static var prominentDetail: ProminentDetailNavigationSplitViewStyle { ProminentDetailNavigationSplitViewStyle() }
}

extension View {
    /// The hosts' columns are always next to each other, as in `.balanced`.
    nonisolated public func navigationSplitViewStyle<S: NavigationSplitViewStyle>(_ style: S) -> Self {
        if style is ProminentDetailNavigationSplitViewStyle { _hasNoEffectYet() }
        return self
    }
}

// MARK: Menus and buttons that open them

/// An older name of `Menu`.
public struct MenuButton<Label: View, Content: View>: View {
    nonisolated(unsafe) private let label: Label
    nonisolated(unsafe) private let content: Content

    nonisolated public init(label: Label, @ViewBuilder content: () -> Content) {
        self.label = label
        self.content = content()
    }

    public var body: some View {
        Menu { content } label: { label }
    }
}

extension MenuButton where Label == Text {
    nonisolated public init(_ titleKey: LocalizedStringKey, @ViewBuilder content: () -> Content) {
        self.init(label: Text(titleKey), content: content)
    }

    @_disfavoredOverload
    nonisolated public init<S: StringProtocol>(_ title: S, @ViewBuilder content: () -> Content) {
        self.init(label: Text(verbatim: String(title)), content: content)
    }
}

public typealias PullDownButton = MenuButton

public protocol MenuButtonStyle {
    var _hasBorder: Bool { get }
}

public struct DefaultMenuButtonStyle: MenuButtonStyle {
    nonisolated public init() {}
    public var _hasBorder: Bool { true }
}
public struct PullDownMenuButtonStyle: MenuButtonStyle {
    nonisolated public init() {}
    public var _hasBorder: Bool { true }
}
public struct BorderlessButtonMenuButtonStyle: MenuButtonStyle {
    nonisolated public init() {}
    public var _hasBorder: Bool { false }
}
public struct BorderlessPullDownMenuButtonStyle: MenuButtonStyle {
    nonisolated public init() {}
    public var _hasBorder: Bool { false }
}

extension View {
    public func menuButtonStyle<S: MenuButtonStyle>(_ style: S) -> some View {
        menuStyle(style._hasBorder ? MenuStyleDescriptor.automatic : .borderlessButton)
    }
}

public struct BorderedButtonMenuStyle: MenuStyle, _NamedStyle {
    nonisolated var styleName: String { "button" }
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View { Menu(configuration) }
}

public struct AutomaticMenuBarExtraStyle: MenuBarExtraStyle {
    nonisolated public init() {}
}

extension MenuBarExtraStyle where Self == AutomaticMenuBarExtraStyle {
    public static var automatic: AutomaticMenuBarExtraStyle { AutomaticMenuBarExtraStyle() }
}

// MARK: Other names

public struct BorderedTextFieldStyle: TextFieldStyle, _NamedStyle {
    nonisolated var styleName: String { "roundedBorder" }
    nonisolated public init() {}
    public func _body(configuration: TextField<_Label>) -> some View { configuration }
}

extension TextFieldStyle where Self == BorderedTextFieldStyle {
    nonisolated public static var bordered: BorderedTextFieldStyle { BorderedTextFieldStyle() }
}

/// Apple Watch's; here as `.accessoryCircular`.
public struct CircularGaugeStyle: GaugeStyle {
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View { AccessoryCircularGaugeStyle().makeBody(configuration: configuration) }
}

/// Apple Watch's; here as `.accessoryLinear`.
public struct LinearGaugeStyle: GaugeStyle {
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View { AccessoryLinearGaugeStyle().makeBody(configuration: configuration) }
}

extension GaugeStyle where Self == CircularGaugeStyle {
    nonisolated public static var circular: CircularGaugeStyle { CircularGaugeStyle() }
}
extension GaugeStyle where Self == LinearGaugeStyle {
    nonisolated public static var linear: LinearGaugeStyle { LinearGaugeStyle() }
}

/// The color of text.
public struct ForegroundStyle: ShapeStyle, Hashable {
    nonisolated public init() {}
    public var resolvedColorValue: ColorValue? { Color.primary.resolvedColorValue }
}

extension ShapeStyle where Self == ForegroundStyle {
    nonisolated public static var foreground: ForegroundStyle { ForegroundStyle() }
}

public struct TableStyleConfiguration {}

/// tvOS's tabs in groups: the host's own.
public struct GroupedTabViewStyle: TabViewStyle, Hashable {
    nonisolated public var tabViewStyleName: String { "automatic" }
    nonisolated public init() {}
}

/// Apple Watch's pages, which are one below the other there. Here they are next to each other.
public struct VerticalPageTabViewStyle: TabViewStyle, Hashable {
    public struct TransitionStyle: Hashable, Sendable {
        private let name: String
        public static let automatic = TransitionStyle(name: "automatic")
        public static let blur = TransitionStyle(name: "blur")
        public static let identity = TransitionStyle(name: "identity")
    }

    nonisolated public var tabViewStyleName: String { "page" }
    nonisolated public init() {}
    nonisolated public init(transitionStyle: TransitionStyle) {}
}

extension TabViewStyle where Self == GroupedTabViewStyle {
    nonisolated public static var grouped: GroupedTabViewStyle { GroupedTabViewStyle() }
}
extension TabViewStyle where Self == VerticalPageTabViewStyle {
    nonisolated public static var verticalPage: VerticalPageTabViewStyle { VerticalPageTabViewStyle() }
    nonisolated public static func verticalPage(transitionStyle: VerticalPageTabViewStyle.TransitionStyle) -> VerticalPageTabViewStyle {
        VerticalPageTabViewStyle(transitionStyle: transitionStyle)
    }
}

// MARK: Windows and their toolbars

public typealias DefaultWindowStyle = AutomaticWindowStyle
public typealias DefaultWindowToolbarStyle = AutomaticWindowToolbarStyle
public struct TitleBarWindowStyle: WindowStyle { nonisolated public init() {} }

extension WindowStyle where Self == TitleBarWindowStyle {
    public static var titleBar: TitleBarWindowStyle { TitleBarWindowStyle() }
}

public struct ToolbarLabelStyle: Hashable, Sendable {
    private let name: String
    public static let automatic = ToolbarLabelStyle(name: "automatic")
    public static let titleAndIcon = ToolbarLabelStyle(name: "titleAndIcon")
    public static let iconOnly = ToolbarLabelStyle(name: "iconOnly")
    public static let titleOnly = ToolbarLabelStyle(name: "titleOnly")
}

extension EnvironmentValues {
    /// Nil: other hosts' toolbars show each item as its own label style says.
    public var toolbarLabelStyle: ToolbarLabelStyle? { nil }
}

extension Scene {
    public func windowToolbarLabelStyle(fixed: ToolbarLabelStyle) -> some Scene {
        _hasNoEffectYet()
        return self
    }

    public func windowToolbarLabelStyle(_ toolbarLabelStyle: Binding<ToolbarLabelStyle>) -> some Scene {
        _hasNoEffectYet()
        return self
    }
}

extension View {
    /// For the windows that this view opens. Hosts draw them as they draw the app's others.
    nonisolated public func presentedWindowStyle<S: WindowStyle>(_ style: S) -> some View { withoutEffect() }
    nonisolated public func presentedWindowToolbarStyle<S: WindowToolbarStyle>(_ style: S) -> some View { withoutEffect() }
    /// Use `.tint` for what is in the bar.
    nonisolated public func toolbarForegroundStyle<S: ShapeStyle>(_ style: S, for bars: ToolbarPlacement...) -> some View { withoutEffect() }
    /// The choices are one below the other.
    nonisolated public func horizontalRadioGroupLayout() -> some View { withoutEffect() }

    nonisolated private func withoutEffect(_ name: StaticString = #function) -> Self {
        _hasNoEffectYet(name)
        return self
    }
}
