import StrataCore

/// High-level device idiom used by `StrataAdaptive` composites to pick native
/// interaction chrome without scattering `#if os(...)` guards through app views.
public enum PlatformIdiom: String, Equatable, Hashable, Sendable {
    case phone
    case tablet
    case desktop
}

/// Runtime capability profile injected via `@Environment(\.platformCapabilities)`.
///
/// Instead of writing `#if SKIP`, `#if os(macOS)`, `#if os(Windows)`, or `#if os(Linux)`
/// inside every screen, shared views query capabilities such as `hasMenuBar`,
/// `hasKeyboardShortcuts`, `hasPointerHover`, and `prefersCompactNavigation`.
public struct PlatformCapabilities: Equatable, Hashable, Sendable {
    public var idiom: PlatformIdiom
    public var hasMenuBar: Bool
    public var hasMultiWindow: Bool
    public var hasPointerHover: Bool
    public var hasKeyboardShortcuts: Bool
    public var hasNativeFileDialogs: Bool
    public var prefersCompactNavigation: Bool

    public init(
        idiom: PlatformIdiom,
        hasMenuBar: Bool,
        hasMultiWindow: Bool,
        hasPointerHover: Bool,
        hasKeyboardShortcuts: Bool,
        hasNativeFileDialogs: Bool,
        prefersCompactNavigation: Bool
    ) {
        self.idiom = idiom
        self.hasMenuBar = hasMenuBar
        self.hasMultiWindow = hasMultiWindow
        self.hasPointerHover = hasPointerHover
        self.hasKeyboardShortcuts = hasKeyboardShortcuts
        self.hasNativeFileDialogs = hasNativeFileDialogs
        self.prefersCompactNavigation = prefersCompactNavigation
    }

    public static let desktop = PlatformCapabilities(
        idiom: .desktop,
        hasMenuBar: true,
        hasMultiWindow: true,
        hasPointerHover: true,
        hasKeyboardShortcuts: true,
        hasNativeFileDialogs: true,
        prefersCompactNavigation: false
    )

    public static let tablet = PlatformCapabilities(
        idiom: .tablet,
        hasMenuBar: false,
        hasMultiWindow: true,
        hasPointerHover: true,
        hasKeyboardShortcuts: true,
        hasNativeFileDialogs: true,
        prefersCompactNavigation: false
    )

    public static let phone = PlatformCapabilities(
        idiom: .phone,
        hasMenuBar: false,
        hasMultiWindow: false,
        hasPointerHover: false,
        hasKeyboardShortcuts: false,
        hasNativeFileDialogs: false,
        prefersCompactNavigation: true
    )

    public static var current: PlatformCapabilities {
        #if os(iOS) || os(Android)
        return .phone
        #else
        return .desktop
        #endif
    }
}

private struct PlatformCapabilitiesKey: EnvironmentKey {
    static let defaultValue: PlatformCapabilities = .current
}

public extension EnvironmentValues {
    var platformCapabilities: PlatformCapabilities {
        get { self[PlatformCapabilitiesKey.self] }
        set { self[PlatformCapabilitiesKey.self] = newValue }
    }
}
