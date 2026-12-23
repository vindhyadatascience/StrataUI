// Parts of SwiftUI that need nothing new from the hosts.

import Foundation

// MARK: Gradients and shapes

extension Gradient {
    public typealias Stop = GradientStop
}

extension LinearGradient {
    nonisolated public init(stops: [Gradient.Stop], startPoint: UnitPoint, endPoint: UnitPoint) {
        self.init(gradient: Gradient(stops: stops), startPoint: startPoint, endPoint: endPoint)
    }
}

extension RadialGradient {
    nonisolated public init(stops: [Gradient.Stop], center: UnitPoint, startRadius: CGFloat, endRadius: CGFloat) {
        self.init(gradient: Gradient(stops: stops), center: center, startRadius: Double(startRadius), endRadius: Double(endRadius))
    }
}

extension RoundedRectangle {
    /// Corners are round here, so they take the smaller of the two radii.
    nonisolated public init(cornerSize: CGSize, style: RoundedCornerStyle = .continuous) {
        self.init(cornerRadius: min(cornerSize.width, cornerSize.height), style: style)
    }
}

#if os(Android)
extension Shape where Self == Capsule {
    /// The shape of the platform's buttons.
    nonisolated public static var buttonBorder: Capsule { Capsule() }
}
#else
extension Shape where Self == RoundedRectangle {
    /// The shape of the platform's buttons.
    nonisolated public static var buttonBorder: RoundedRectangle { RoundedRectangle(cornerRadius: 6) }
}
#endif

// MARK: LabeledContentStyle

public struct LabeledContentStyleConfiguration {
    public struct Label: View {
        nonisolated(unsafe) let view: AnyView
        public var body: some View { view }
    }

    public struct Content: View {
        nonisolated(unsafe) let view: AnyView
        public var body: some View { view }
    }

    public let label: Label
    public let content: Content
}

@MainActor @preconcurrency
public protocol LabeledContentStyle {
    associatedtype Body: View
    typealias Configuration = LabeledContentStyleConfiguration
    @ViewBuilder func makeBody(configuration: Configuration) -> Body
}

public struct AutomaticLabeledContentStyle: LabeledContentStyle {
    nonisolated public init() {}
    public func makeBody(configuration: Configuration) -> some View { LabeledContent(configuration) }
}

extension LabeledContentStyle where Self == AutomaticLabeledContentStyle {
    nonisolated public static var automatic: AutomaticLabeledContentStyle { AutomaticLabeledContentStyle() }
}

struct AnyLabeledContentStyle: Sendable {
    let makeBody: @MainActor @Sendable (LabeledContentStyleConfiguration) -> AnyView
}

private struct LabeledContentStyleKey: EnvironmentKey {
    static let defaultValue: AnyLabeledContentStyle? = nil
}

extension EnvironmentValues {
    var labeledContentStyle: AnyLabeledContentStyle? {
        get { self[LabeledContentStyleKey.self] }
        set { self[LabeledContentStyleKey.self] = newValue }
    }
}

extension LabeledContent where LabelView == LabeledContentStyleConfiguration.Label, Content == LabeledContentStyleConfiguration.Content {
    nonisolated public init(_ configuration: LabeledContentStyleConfiguration) {
        self.init { configuration.content } label: { configuration.label }
    }
}

// MARK: Modifiers

extension View {
    public func labeledContentStyle<S: LabeledContentStyle>(_ style: S) -> some View {
        nonisolated(unsafe) let style = style
        return environment(
            \.labeledContentStyle,
            style is AutomaticLabeledContentStyle ? nil : AnyLabeledContentStyle { AnyView(style.makeBody(configuration: $0)) })
    }

    /// The older name of `tint(_:)`.
    public func accentColor(_ color: Color?) -> some View { tint(color) }

    /// Content is always inside the safe area here, and so is its background.
    public func background<S: ShapeStyle>(_ style: S, ignoresSafeAreaEdges edges: Edge.Set) -> ModifierView<Self> { background(style) }

    /// Shows the alert that `content` makes for `item` while there is one.
    public func alert<Item: Identifiable>(item: Binding<Item?>, content: @escaping @MainActor (Item) -> Alert) -> some View {
        let shown = item.wrappedValue
        return alert(isPresented: Binding(get: { item.wrappedValue != nil }, set: { if !$0 { item.wrappedValue = nil } })) {
            shown.map(content) ?? Alert(title: Text(verbatim: ""))
        }
    }

    /// Keeps the person from scrolling what is in this view. The app can still scroll it.
    public func scrollDisabled(_ disabled: Bool) -> ModifierView<Self> {
        #if os(Windows)
        if disabled { _hasNoEffectYet() }
        #endif
        return ModifierView(content: self) { $0.scrollDisabled = disabled }
    }

    public func onDeleteCommand(perform action: (@MainActor () -> Void)?) -> some View {
        onKeyPress { event in
            guard let action, event.key == .delete || event.key == .deleteForward else { return .ignored }
            action()
            return .handled
        }
    }

    public func onExitCommand(perform action: (@MainActor () -> Void)?) -> some View {
        onKeyPress { event in
            guard let action, event.key == .escape else { return .ignored }
            action()
            return .handled
        }
    }

    public func onMoveCommand(perform action: (@MainActor (MoveCommandDirection) -> Void)?) -> some View {
        onKeyPress { event in
            let direction: MoveCommandDirection? = switch event.key {
            case .upArrow: .up
            case .downArrow: .down
            case .leftArrow: .left
            case .rightArrow: .right
            default: nil
            }
            guard let action, let direction else { return .ignored }
            action(direction)
            return .handled
        }
    }
}

public enum MoveCommandDirection: Sendable { case up, down, left, right }

extension GeometryProxy {
    /// Zero, as the hosts keep a window's content clear of the system's bars.
    public var safeAreaInsets: EdgeInsets { EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0) }
}

extension EnvironmentValues {
    public var isScrollEnabled: Bool {
        get { inheritedStyles.scrollDisabled != true }
        set { inheritedStyles.scrollDisabled = !newValue }
    }
}

// MARK: Text size

/// The older form of `DynamicTypeSize`.
public enum ContentSizeCategory: Hashable, CaseIterable, Sendable {
    case extraSmall, small, medium, large, extraLarge, extraExtraLarge, extraExtraExtraLarge
    case accessibilityMedium, accessibilityLarge, accessibilityExtraLarge, accessibilityExtraExtraLarge, accessibilityExtraExtraExtraLarge

    public var isAccessibilityCategory: Bool { DynamicTypeSize(self).isAccessibilitySize }
}

extension ContentSizeCategory: Comparable {
    public static func < (a: Self, b: Self) -> Bool { DynamicTypeSize(a) < DynamicTypeSize(b) }
}

extension DynamicTypeSize {
    public init(_ category: ContentSizeCategory) { self = Self.allCases[ContentSizeCategory.allCases.firstIndex(of: category)!] }
}

extension EnvironmentValues {
    public var sizeCategory: ContentSizeCategory {
        get { ContentSizeCategory.allCases[dynamicTypeSize.rawValue] }
        set { dynamicTypeSize = DynamicTypeSize(newValue) }
    }
}
