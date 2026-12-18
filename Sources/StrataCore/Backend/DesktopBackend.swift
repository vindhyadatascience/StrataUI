/// Opaque handle identifying a live native widget managed by a `DesktopBackend`.
public struct WidgetHandle: Hashable, Sendable, CustomStringConvertible {
    public let rawValue: UInt64

    public init(rawValue: UInt64) {
        self.rawValue = rawValue
    }

    public var description: String { "Widget#\(rawValue)" }
}

/// Semantic kind of a native widget managed by a desktop backend.
public enum WidgetKind: String, Equatable, Hashable, Sendable {
    // Leaf controls
    case text
    case button
    case toggle
    case textField
    case image
    case progress
    case divider
    case spacer
    case color
    case picker

    // Layout & containers
    case vStack
    case hStack
    case zStack
    case scrollView
    case list
    case section
    case group

    // Adaptive navigation & desktop chrome
    case navigationStack
    case navigationSplitView
    case tabView
    case window
    case sheet
    case alert
}

/// Keyboard shortcut descriptor attached to a widget or menu command.
public struct KeyboardShortcutDescriptor: Equatable, Hashable, Sendable {
    public var key: String
    public var modifiers: EventModifiers

    public init(key: String, modifiers: EventModifiers = .command) {
        self.key = key
        self.modifiers = modifiers
    }
}

/// Event modifier keys matching SwiftUI's `EventModifiers`.
public struct EventModifiers: OptionSet, Equatable, Hashable, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }

    public static let shift = EventModifiers(rawValue: 1 << 0)
    public static let control = EventModifiers(rawValue: 1 << 1)
    public static let option = EventModifiers(rawValue: 1 << 2)
    public static let command = EventModifiers(rawValue: 1 << 3)
}

/// Equatable snapshot of a widget's visual and semantic properties.
/// The reconciler compares consecutive `WidgetDescriptor` values so native backends
/// are only mutated when visual properties actually change.
public struct WidgetProperties: Equatable, Hashable, Sendable {
    public var text: String?
    public var title: String?
    public var placeholder: String?
    public var systemImage: String?
    public var isOn: Bool?
    public var selectedIndex: Int?
    public var options: [String]?
    public var spacing: Double?
    public var horizontalAlignment: HorizontalAlignment?
    public var verticalAlignment: VerticalAlignment?
    public var alignment: Alignment?
    public var scrollAxes: Axis.Set?
    public var color: ColorValue?
    public var minLength: Double?

    // Modifier-applied properties
    public var padding: EdgeInsets?
    public var frame: FrameConstraints?
    public var font: Font?
    public var foregroundColor: ColorValue?
    public var backgroundColor: ColorValue?
    public var opacity: Double?
    public var isDisabled: Bool?
    public var navigationTitle: String?
    public var keyboardShortcut: KeyboardShortcutDescriptor?
    public var accessibilityLabel: String?
    public var helpText: String?
    public var isPresented: Bool?
    public var alertTitle: String?
    public var alertMessage: String?

    public init() {}
}

public struct WidgetDescriptor: Equatable, Hashable, Sendable {
    public var kind: WidgetKind
    public var properties: WidgetProperties

    public init(kind: WidgetKind, properties: WidgetProperties = WidgetProperties()) {
        self.kind = kind
        self.properties = properties
    }
}

/// Unified backend protocol implemented by `StrataWinUI` (WinUI 3),
/// `StrataGTK` (GTK4 + libadwaita), `StrataAndroid` (Jetpack Compose / Material 3),
/// and `MockBackend` (headless test runner).
public typealias StrataBackend = DesktopBackend

@MainActor
public protocol DesktopBackend: AnyObject {
    var backendName: String { get }

    func createWidget(_ descriptor: WidgetDescriptor) -> WidgetHandle
    func updateWidget(_ handle: WidgetHandle, descriptor: WidgetDescriptor)
    func destroyWidget(_ handle: WidgetHandle)
    func setChildren(_ children: [WidgetHandle], of parent: WidgetHandle)
    func setRoot(_ handle: WidgetHandle?)

    // Interactive event callback registration (separated from Equatable WidgetDescriptor)
    func setAction(_ action: (@MainActor () -> Void)?, for handle: WidgetHandle)
    func setBoolChanged(_ handler: (@MainActor (Bool) -> Void)?, for handle: WidgetHandle)
    func setTextChanged(_ handler: (@MainActor (String) -> Void)?, for handle: WidgetHandle)
    func setSelectionChanged(_ handler: (@MainActor (Int) -> Void)?, for handle: WidgetHandle)

    func measureWidget(_ handle: WidgetHandle, proposal: ProposedViewSize) -> LayoutSize
    func scheduleFlush(_ callback: @escaping @MainActor () -> Void)
}

public extension DesktopBackend {
    func setAction(_ action: (@MainActor () -> Void)?, for handle: WidgetHandle) {}
    func setBoolChanged(_ handler: (@MainActor (Bool) -> Void)?, for handle: WidgetHandle) {}
    func setTextChanged(_ handler: (@MainActor (String) -> Void)?, for handle: WidgetHandle) {}
    func setSelectionChanged(_ handler: (@MainActor (Int) -> Void)?, for handle: WidgetHandle) {}
}

/// Baseline deterministic widget measurement estimator used by headless backends
/// and before native platform font metrics are attached.
public enum DefaultMetricEstimator {
    public static func estimate(descriptor: WidgetDescriptor, proposal: ProposedViewSize) -> LayoutSize {
        let fontSize = descriptor.properties.font?.pointSize ?? Font.body.pointSize
        switch descriptor.kind {
        case .text:
            let count = Double((descriptor.properties.text ?? "").count)
            let idealW = count * (fontSize * 0.55)
            let idealH = fontSize * 1.35
            let w = min(idealW, proposal.width ?? idealW)
            return LayoutSize(width: w, height: idealH)
        case .button:
            let count = Double((descriptor.properties.title ?? "").count)
            return LayoutSize(width: max(44, count * (fontSize * 0.55) + 24), height: max(32, fontSize * 1.8))
        case .toggle:
            let count = Double((descriptor.properties.title ?? "").count)
            return LayoutSize(width: max(56, count * (fontSize * 0.55) + 52), height: 32)
        case .textField:
            let w = proposal.width ?? 180
            return LayoutSize(width: w.isFinite ? w : 180, height: 34)
        case .divider:
            let w = proposal.width ?? 100
            return LayoutSize(width: w.isFinite ? w : 100, height: 1)
        case .spacer:
            let minLen = descriptor.properties.minLength ?? 0
            let w = proposal.width ?? minLen
            let h = proposal.height ?? minLen
            return LayoutSize(
                width: w.isFinite ? max(minLen, w) : minLen,
                height: h.isFinite ? max(minLen, h) : minLen
            )
        case .color:
            return proposal.replacingUnspecifiedDimensions(by: LayoutSize(width: 10, height: 10))
        case .image:
            return LayoutSize(width: fontSize * 1.2, height: fontSize * 1.2)
        case .progress:
            return LayoutSize(width: 24, height: 24)
        default:
            return proposal.replacingUnspecifiedDimensions(by: LayoutSize(width: 0, height: 0))
        }
    }
}
