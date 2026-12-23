import Foundation
#if canImport(FoundationNetworking)
@_exported import FoundationNetworking
#endif

// Pass 8 SwiftUI drop-in compatibility types & modifiers surfaced by real-app Android ARM64
// cross-compilation trials (`strata-ajo`). Kept in a dedicated file to stay cleanly additive.

// MARK: - Keyboard Type & Autocapitalization

public enum UIKeyboardType: String, Equatable, Hashable, Sendable {
    case `default`
    case asciiCapable
    case numbersAndPunctuation
    case URL
    case numberPad
    case phonePad
    case namePhonePad
    case emailAddress
    case decimalPad
    case twitter
    case webSearch
    case asciiCapableNumberPad
}

public enum UITextAutocapitalizationType: String, Equatable, Hashable, Sendable {
    case none
    case words
    case sentences
    case allCharacters

    nonisolated var wireName: String {
        switch self {
        case .none: return "never"
        case .words: return "words"
        case .sentences: return "sentences"
        case .allCharacters: return "characters"
        }
    }
}

// MARK: - Presentation, Redaction, Visual & Table/Window Style Types

public struct RedactionReasons: OptionSet, Hashable, Sendable {
    public let rawValue: Int
    nonisolated public init(rawValue: Int) { self.rawValue = rawValue }
    public static let placeholder = RedactionReasons(rawValue: 1 << 0)
    public static let privacy = RedactionReasons(rawValue: 1 << 1)
}

public enum ToolbarTitleDisplayMode: String, Equatable, Hashable, Sendable {
    case automatic
    case inline
    case inlineLarge
    case large
}

public enum MenuActionDismissBehavior: String, Equatable, Hashable, Sendable {
    case automatic
    case enabled
    case disabled
}

public enum BadgeProminence: String, Equatable, Hashable, Sendable {
    case standard
    case increased
    case decreased
}

public enum SensoryFeedback: Equatable, Hashable, Sendable {
    case success
    case warning
    case error
    case selection
    case increase
    case decrease
    case start
    case stop
    case alignment
    case levelChange
    case impact(weight: ImpactWeight = .medium, intensity: Double = 1.0)

    public enum ImpactWeight: String, Equatable, Hashable, Sendable {
        case light, medium, heavy, soft, rigid
    }
}

public extension Image {
    enum Scale: String, Equatable, Hashable, Sendable {
        case small
        case medium
        case large
    }
}

public struct AlternatingRowBackgroundBehavior: Hashable, Sendable {
    let alternates: Bool?
    /// As the style of the list or table says.
    public static let automatic = Self(alternates: nil)
    public static let enabled = Self(alternates: true)
    public static let disabled = Self(alternates: false)
}

struct _RowStyle: Equatable, Sendable {
    var alternates: Bool?
    var isBordered = false
}

private struct RowStyleKey: EnvironmentKey {
    static var defaultValue: _RowStyle { _RowStyle() }
}

extension EnvironmentValues {
    /// Of the lists and tables in this view.
    var rowStyle: _RowStyle {
        get { self[RowStyleKey.self] }
        set { self[RowStyleKey.self] = newValue }
    }
}

public protocol TableStyle: Sendable {
    var _isBordered: Bool { get }
    var _alternatesRows: Bool? { get }
}
public extension TableStyle {
    var _isBordered: Bool { false }
    var _alternatesRows: Bool? { nil }
}
public struct AutomaticTableStyle: TableStyle { nonisolated public init() {} }
public struct InsetTableStyle: TableStyle {
    public let _alternatesRows: Bool?
    nonisolated public init() { _alternatesRows = nil }
    nonisolated public init(alternatesRowBackgrounds: Bool) { _alternatesRows = alternatesRowBackgrounds }
}
public struct BorderedTableStyle: TableStyle {
    public let _alternatesRows: Bool?
    public var _isBordered: Bool { true }
    nonisolated public init() { _alternatesRows = nil }
    nonisolated public init(alternatesRowBackgrounds: Bool) { _alternatesRows = alternatesRowBackgrounds }
}
public extension TableStyle where Self == AutomaticTableStyle {
    static var automatic: AutomaticTableStyle { AutomaticTableStyle() }
}
public extension TableStyle where Self == InsetTableStyle {
    static var inset: InsetTableStyle { InsetTableStyle() }
    static func inset(alternatesRowBackgrounds: Bool) -> InsetTableStyle {
        InsetTableStyle(alternatesRowBackgrounds: alternatesRowBackgrounds)
    }
}
public extension TableStyle where Self == BorderedTableStyle {
    static var bordered: BorderedTableStyle { BorderedTableStyle() }
    static func bordered(alternatesRowBackgrounds: Bool) -> BorderedTableStyle {
        BorderedTableStyle(alternatesRowBackgrounds: alternatesRowBackgrounds)
    }
}

public protocol WindowStyle: Sendable {}
public struct AutomaticWindowStyle: WindowStyle { nonisolated public init() {} }
public struct HiddenTitleBarWindowStyle: WindowStyle { nonisolated public init() {} }
public struct PlainWindowStyle: WindowStyle { nonisolated public init() {} }
public extension WindowStyle where Self == AutomaticWindowStyle {
    static var automatic: AutomaticWindowStyle { AutomaticWindowStyle() }
}
public extension WindowStyle where Self == HiddenTitleBarWindowStyle {
    static var hiddenTitleBar: HiddenTitleBarWindowStyle { HiddenTitleBarWindowStyle() }
}
public extension WindowStyle where Self == PlainWindowStyle {
    static var plain: PlainWindowStyle { PlainWindowStyle() }
}

// MARK: - View & Scene Modifiers

public extension View {
    nonisolated func keyboardType(_ type: UIKeyboardType) -> ModifierView<Self> {
        ModifierView(content: self) {
            $0.keyboardType = type.rawValue
        }
    }

    nonisolated func autocapitalization(_ style: UITextAutocapitalizationType) -> ModifierView<Self> {
        ModifierView(content: self) {
            $0.autocapitalization = style.wireName
        }
    }

    nonisolated func rotationEffect(_ angle: Angle, anchor: UnitPoint = .center) -> ModifierView<Self> {
        ModifierView(content: self) {
            $0.rotationDegrees = angle.degrees
            $0.transformAnchor = anchor
        }
    }

    func fullScreenCover<CoverContent: View>(
        isPresented: Binding<Bool>,
        onDismiss: (@MainActor () -> Void)? = nil,
        @ViewBuilder content: @escaping @MainActor () -> CoverContent
    ) -> SheetPresentationView<Self, CoverContent> {
        sheet(isPresented: isPresented, onDismiss: onDismiss, content: content)
    }

    func fullScreenCover<Item: Identifiable, CoverContent: View>(
        item: Binding<Item?>,
        onDismiss: (@MainActor () -> Void)? = nil,
        @ViewBuilder content: @escaping @MainActor (Item) -> CoverContent
    ) -> SheetItemPresentationView<Self, Item, CoverContent> {
        sheet(item: item, onDismiss: onDismiss, content: content)
    }

    /// The page has no Back button. The system's Back on Android, and Escape on Linux, still go back.
    nonisolated func navigationBarBackButtonHidden(_ hidesBackButton: Bool = true) -> ModifierView<Self> {
        #if os(Windows)
        _hasNoEffectYet()
        #endif
        return ModifierView(content: self) { $0.hidesBackButton = hidesBackButton }
    }

    nonisolated func navigationBarHidden(_ hidden: Bool) -> ModifierView<Self> {
        ModifierView(content: self) { $0.navigationBarHidden = hidden }
    }

    nonisolated func toolbarTitleDisplayMode(_ mode: ToolbarTitleDisplayMode) -> ModifierView<Self> {
        ModifierView(content: self) { if mode != .automatic { $0.hasLargeTitle = mode == .large } }
    }

    nonisolated func layoutPriority(_ value: Double) -> ModifierView<Self> {
        ModifierView(content: self) { $0.layoutPriority = value }
    }

    nonisolated func tableColumnHeaders(_ visibility: Visibility) -> some View {
        #if os(Windows)
        _hasNoEffectYet()
        #endif
        return transformEnvironment(\.hidesColumnHeaders) { $0 = visibility == .hidden }
    }

    nonisolated func tableStyle<S: TableStyle>(_ style: S) -> some View {
        #if os(Windows)
        _hasNoEffectYet()
        #endif
        return transformEnvironment(\.rowStyle) {
            $0.isBordered = style._isBordered
            if let alternates = style._alternatesRows { $0.alternates = alternates }
        }
    }

    /// In lists and tables.
    nonisolated func alternatingRowBackgrounds(_ behavior: AlternatingRowBackgroundBehavior = .enabled) -> some View {
        #if os(Windows)
        _hasNoEffectYet()
        #endif
        return transformEnvironment(\.rowStyle) { $0.alternates = behavior.alternates }
    }

    nonisolated func blur(radius: CGFloat, opaque: Bool = false) -> ModifierView<Self> {
        _ = opaque
        return ModifierView(content: self) { $0.blurRadius = max(0, Double(radius)) }
    }

    nonisolated func compositingGroup() -> Self {
        self
    }

    nonisolated func drawingGroup(opaque: Bool = false, colorMode: Int = 0) -> Self {
        _ = (opaque, colorMode)
        return self
    }

    /// Vibrates when `trigger` changes. Computers do not vibrate.
    func sensoryFeedback<T: Equatable>(_ feedback: SensoryFeedback, trigger: T) -> some View {
        _SensoryFeedbackView(content: self, trigger: trigger, feedback: { _, _ in feedback })
    }

    func sensoryFeedback<T: Equatable>(
        _ feedback: SensoryFeedback,
        trigger: T,
        condition: @escaping @MainActor (_ oldValue: T, _ newValue: T) -> Bool
    ) -> some View {
        _SensoryFeedbackView(content: self, trigger: trigger, feedback: { condition($0, $1) ? feedback : nil })
    }

    func sensoryFeedback<T: Equatable>(
        trigger: T,
        _ feedback: @escaping @MainActor (_ oldValue: T, _ newValue: T) -> SensoryFeedback?
    ) -> some View {
        _SensoryFeedbackView(content: self, trigger: trigger, feedback: feedback)
    }

    nonisolated func menuActionDismissBehavior(_ behavior: MenuActionDismissBehavior) -> Self {
        _ = behavior
        _hasNoEffectYet()
        return self
    }

    /// What `.background` as a style is in this view: of a gradient, its first color.
    nonisolated func backgroundStyle<S: ShapeStyle>(_ style: S) -> some View {
        transformEnvironment(\.backgroundStyleColor) { $0 = style.resolvedColorValue }
    }

    /// Outside of the file modifiers it is for. Android's dialogs always use their own words.
    @_disfavoredOverload
    nonisolated func fileDialogConfirmationLabel(_ label: String) -> some View {
        #if os(Windows)
        _hasNoEffectYet()
        #endif
        return transformEnvironment(\.fileDialogLabels) { $0.confirmation = label }
    }

    /// Outside of the file modifiers it is for. The title of the dialog on Linux; Android's has none.
    @_disfavoredOverload
    nonisolated func fileDialogMessage(_ message: String) -> some View {
        #if os(Windows)
        _hasNoEffectYet()
        #endif
        return transformEnvironment(\.fileDialogLabels) { $0.message = message }
    }

    nonisolated func accessibilityInputLabels(_ inputLabels: [String]) -> Self {
        _ = inputLabels
        _hasNoEffectYet()
        return self
    }

    nonisolated func focusSection() -> Self {
        _hasNoEffectYet()
        return self
    }

    /// How much the badges of rows stand out. Linux shows them as text after the row's own.
    nonisolated func badgeProminence(_ prominence: BadgeProminence) -> some View {
        #if os(Windows) || os(Linux)
        _hasNoEffectYet()
        #endif
        return transformEnvironment(\.badgeProminence) { $0 = prominence }
    }
}

private struct BadgeProminenceKey: EnvironmentKey {
    static var defaultValue: BadgeProminence? { nil }
}

public extension EnvironmentValues {
    internal(set) var badgeProminence: BadgeProminence? {
        get { self[BadgeProminenceKey.self] }
        set { self[BadgeProminenceKey.self] = newValue }
    }
}

public extension Scene {
    nonisolated func windowStyle<S: WindowStyle>(_ style: S) -> Self {
        _ = style
        _hasNoEffectYet()
        return self
    }
}

struct _SensoryFeedbackView<Content: View, Trigger: Equatable>: View {
    let content: Content
    let trigger: Trigger
    let feedback: @MainActor (Trigger, Trigger) -> SensoryFeedback?
    @State private var latest: SensoryFeedbackRequest? = nil

    var body: some View {
        ModifierView(content: content.onChange(of: trigger, initial: false) { old, new in
            guard let kind = feedback(old, new) else { return }
            latest = SensoryFeedbackRequest(kind: kind, number: (latest?.number ?? 0) + 1)
        }) { [latest] in
            if let latest { $0.sensoryFeedback = latest }
        }
    }
}

/// A host performs the feedback when `number` changes.
public struct SensoryFeedbackRequest: Equatable, Hashable, Sendable {
    public var kind: SensoryFeedback
    public var number: Int
}
