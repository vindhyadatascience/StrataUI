// Small settings of labels, buttons and menus, and modifiers made from others.

import Foundation
import TepCombine

// MARK: Labels

private struct _LabelSpacingKey: EnvironmentKey { static var defaultValue: CGFloat? { nil } }
private struct _LabelIconWidthKey: EnvironmentKey { static var defaultValue: CGFloat? { nil } }
private struct _ButtonSizingKey: EnvironmentKey { static var defaultValue: ButtonSizing { .automatic } }
private struct _ButtonRepeatKey: EnvironmentKey { static var defaultValue: ButtonRepeatBehavior { .automatic } }
private struct _MenuOrderKey: EnvironmentKey { static var defaultValue: MenuOrder { .automatic } }

private struct _MenuIndicatorKey: EnvironmentKey { static var defaultValue: Visibility { .automatic } }
private struct _WheelItemHeightKey: EnvironmentKey { static var defaultValue: CGFloat { 32 } }

extension EnvironmentValues {
    public var menuIndicatorVisibility: Visibility {
        get { self[_MenuIndicatorKey.self] }
        set { self[_MenuIndicatorKey.self] = newValue }
    }

    /// Kept for an app's own wheels. No platform here has one.
    public var defaultWheelPickerItemHeight: CGFloat {
        get { self[_WheelItemHeightKey.self] }
        set { self[_WheelItemHeightKey.self] = newValue }
    }

    public var labelIconToTitleSpacing: CGFloat? {
        get { self[_LabelSpacingKey.self] }
        set { self[_LabelSpacingKey.self] = newValue }
    }

    public var labelReservedIconWidth: CGFloat? {
        get { self[_LabelIconWidthKey.self] }
        set { self[_LabelIconWidthKey.self] = newValue }
    }

    public var labelsVisibility: Visibility {
        get { inheritedStyles.labelsHidden.map { $0 ? .hidden : .visible } ?? .automatic }
        set { inheritedStyles.labelsHidden = newValue == .automatic ? nil : newValue == .hidden }
    }

    public var buttonSizing: ButtonSizing {
        get { self[_ButtonSizingKey.self] }
        set { self[_ButtonSizingKey.self] = newValue }
    }

    public var buttonRepeatBehavior: ButtonRepeatBehavior {
        get { self[_ButtonRepeatKey.self] }
        set { self[_ButtonRepeatKey.self] = newValue }
    }

    public var menuOrder: MenuOrder {
        get { self[_MenuOrderKey.self] }
        set { self[_MenuOrderKey.self] = newValue }
    }

    /// The hosts don't tell.
    public var systemPrefersReducedResourceUsage: Bool { false }
}

public struct ButtonSizing: Hashable, Sendable {
    private let name: String
    nonisolated public static let automatic = ButtonSizing(name: "automatic")
    /// As wide as the space there is.
    nonisolated public static let flexible = ButtonSizing(name: "flexible")
    nonisolated public static let fitted = ButtonSizing(name: "fitted")
}

public struct ButtonRepeatBehavior: Hashable, Sendable {
    private let name: String
    nonisolated public static let automatic = ButtonRepeatBehavior(name: "automatic")
    nonisolated public static let enabled = ButtonRepeatBehavior(name: "enabled")
    nonisolated public static let disabled = ButtonRepeatBehavior(name: "disabled")
}

/// The hosts keep a menu's items in the order that they are written in.
public struct MenuOrder: Hashable, Sendable {
    private let name: String
    nonisolated public static let automatic = MenuOrder(name: "automatic")
    nonisolated public static let priority = MenuOrder(name: "priority")
    nonisolated public static let fixed = MenuOrder(name: "fixed")
}

public struct TypesettingLanguage: Equatable, Sendable {
    private let identifier: String?
    nonisolated public static let automatic = TypesettingLanguage(identifier: nil)
    nonisolated public static func explicit(_ language: Locale.Language) -> TypesettingLanguage { TypesettingLanguage(identifier: language.maximalIdentifier) }
}

extension View {
    /// `.visible` shows the labels again inside of a view that hides them.
    public func labelsVisibility(_ visibility: Visibility) -> some View { environment(\.labelsVisibility, visibility) }

    /// The space between the icon and the title of a `Label`.
    public func labelIconToTitleSpacing(_ value: CGFloat) -> some View { environment(\.labelIconToTitleSpacing, value) }

    /// The width that a `Label` keeps for its icon, so that titles in a column line up.
    public func labelReservedIconWidth(_ value: CGFloat) -> some View { environment(\.labelReservedIconWidth, value) }

    public func buttonSizing(_ sizing: ButtonSizing) -> some View { environment(\.buttonSizing, sizing) }

    /// With `.enabled`, a button that is held keeps doing its action.
    public func buttonRepeatBehavior(_ behavior: ButtonRepeatBehavior) -> some View { environment(\.buttonRepeatBehavior, behavior) }

    public func menuOrder(_ order: MenuOrder) -> some View { environment(\.menuOrder, order) }

    /// The hosts choose the line height and breaks for a language themselves.
    public func typesettingLanguage(_ language: TypesettingLanguage, isEnabled: Bool = true) -> some View { self }
    public func typesettingLanguage(_ language: Locale.Language, isEnabled: Bool = true) -> some View { self }

    /// Shows the view mirrored where the language is read from right to left.
    public func flipsForRightToLeftLayoutDirection(_ enabled: Bool) -> some View {
        layoutDirectionBehavior(enabled ? .mirrors : .fixed)
    }

    /// Whether the view is shown mirrored in one of the directions.
    public func layoutDirectionBehavior(_ behavior: LayoutDirectionBehavior) -> some View { _FlippingView(content: self, behavior: behavior) }

    public func defaultWheelPickerItemHeight(_ height: CGFloat) -> some View { environment(\.defaultWheelPickerItemHeight, height) }

    /// Only widgets have content that the system invalidates.
    public func invalidatableContent(_ invalidatable: Bool = true) -> some View { self }

    /// Hides the mouse's pointer while it is over the view.
    public func pointerVisibility(_ visibility: Visibility) -> some View {
        #if os(Windows)
        if visibility == .hidden { _hasNoEffectYet() }
        #endif
        return ModifierView(content: self) { if visibility == .hidden { $0.pointerStyle = "none" } }
    }

    public func contextMenu<MenuItems: View>(_ contextMenu: ContextMenu<MenuItems>?) -> some View {
        self.contextMenu { contextMenu?.menuItems }
    }
}

private struct _FlippingView<Content: View>: View {
    let content: Content
    let behavior: LayoutDirectionBehavior
    @Environment(\.layoutDirection) private var direction

    init(content: Content, behavior: LayoutDirectionBehavior) { (self.content, self.behavior) = (content, behavior) }

    var body: some View { content.scaleEffect(x: behavior == .mirrors(in: direction) ? -1 : 1, y: 1) }
}

public enum LayoutDirectionBehavior: Hashable, Sendable {
    case fixed
    case mirrors(in: LayoutDirection)
    public static var mirrors: LayoutDirectionBehavior { .mirrors(in: .rightToLeft) }
}

public struct ContextMenu<MenuItems: View> {
    let menuItems: MenuItems
    public init(@ViewBuilder menuItems: () -> MenuItems) { self.menuItems = menuItems() }
}

// MARK: Modifiers

public struct EmptyModifier: ViewModifier {
    nonisolated public static let identity = EmptyModifier()
    nonisolated public init() {}
    public func body(content: Content) -> some View { content }
}

/// A modifier that is made from the environment of the view.
public protocol EnvironmentalModifier: ViewModifier {
    associatedtype ResolvedModifier: ViewModifier
    @MainActor func resolve(in environment: EnvironmentValues) -> ResolvedModifier
}

extension EnvironmentalModifier {
    public func body(content: Content) -> _EnvironmentalView<Self, Content> { _EnvironmentalView(modifier: self, content: content) }
}

public struct _EnvironmentalView<Modifier: EnvironmentalModifier, Content: View>: View {
    let modifier: Modifier
    let content: Content
    @Environment(\.self) private var environment

    init(modifier: Modifier, content: Content) { (self.modifier, self.content) = (modifier, content) }

    public var body: some View { content.modifier(modifier.resolve(in: environment)) }
}

/// `onReceive` as a view.
public struct SubscriptionView<PublisherType: Publisher, Content: View>: View where PublisherType.Failure == Never {
    public var content: Content
    public var publisher: PublisherType
    public var action: @MainActor (PublisherType.Output) -> Void

    public init(content: Content, publisher: PublisherType, action: @escaping @MainActor (PublisherType.Output) -> Void) {
        (self.content, self.publisher, self.action) = (content, publisher, action)
    }

    public var body: some View { content.onReceive(publisher, perform: action) }
}

// MARK: Held buttons

/// Does a button's action again and again while the button is held.
@MainActor
final class _ButtonRepeating {
    static let delay = Duration.milliseconds(500), interval = Duration.milliseconds(100)
    var action: (@MainActor () -> Void)?
    /// Whether the click that ends the press was already answered.
    private var hasRepeated = false
    private var timer: Task<Void, Never>?

    func pressChanged(_ isPressed: Bool) {
        timer?.cancel()
        timer = nil
        guard isPressed else {
            // There is no click if the finger or pointer has left the button.
            if hasRepeated {
                timer = Task { [weak self] in
                    try? await Task.sleep(for: Self.delay)
                    if !Task.isCancelled { self?.hasRepeated = false }
                }
            }
            return
        }
        hasRepeated = false
        timer = Task { [weak self] in
            try? await Task.sleep(for: Self.delay)
            while !Task.isCancelled, let self, let action = self.action {
                hasRepeated = true
                action()
                try? await Task.sleep(for: Self.interval)
            }
        }
    }

    func click() {
        defer { hasRepeated = false }
        if !hasRepeated { action?() }
    }

    deinit { timer?.cancel() }
}
