import Foundation

// Lightweight UIKit compatibility shims for non-UIKit platforms (Windows, Linux, Android,
// and macOS headless/desktop TepCore builds) so iOS-originating SwiftUI code that reaches
// `UIDevice.current.userInterfaceIdiom`, `UIColor` semantic colors (`Color(.label)`,
// `Color(.systemBackground)`), `UIScreen.main`, or `UIApplication.shared.open(_:)` through
// `import SwiftUI` compiles and behaves sensibly cross-platform.
//
// Omitted on real UIKit targets (`#if !canImport(UIKit)`) so there is never a clash on iOS/iPadOS.

#if !canImport(UIKit)

public enum UIUserInterfaceIdiom: Int, Equatable, Hashable, Sendable {
    case unspecified = -1
    case phone = 0
    case pad = 1
    case tv = 2
    case carPlay = 3
    case mac = 5
    case vision = 6
}

@MainActor
public final class UIDevice {
    public static let current = UIDevice()

    public var userInterfaceIdiom: UIUserInterfaceIdiom
    public var name: String
    public var model: String
    public var systemName: String
    public var systemVersion: String

    private init() {
        #if os(Android)
        self.userInterfaceIdiom = .phone
        self.name = "Android Device"
        self.model = "Android"
        self.systemName = "Android"
        #elseif os(Windows)
        self.userInterfaceIdiom = .mac
        self.name = "Windows PC"
        self.model = "PC"
        self.systemName = "Windows"
        #elseif os(Linux)
        self.userInterfaceIdiom = .mac
        self.name = "Linux Desktop"
        self.model = "PC"
        self.systemName = "Linux"
        #else
        self.userInterfaceIdiom = .mac
        self.name = "Desktop"
        self.model = "Mac"
        self.systemName = "macOS"
        #endif
        self.systemVersion = ProcessInfo.processInfo.operatingSystemVersionString
    }
}

@MainActor
public final class UIScreen {
    public static let main = UIScreen()

    public var bounds: CGRect = CGRect(x: 0, y: 0, width: 1280, height: 800)
    public var scale: CGFloat = 2.0

    private init() {}
}

public enum UIUserInterfaceStyle: Int, Equatable, Hashable, Sendable {
    case unspecified = 0
    case light = 1
    case dark = 2
}

public struct UITraitCollection: Equatable, Hashable, Sendable {
    public var userInterfaceStyle: UIUserInterfaceStyle
    public var userInterfaceIdiom: UIUserInterfaceIdiom
    public var displayScale: CGFloat

    nonisolated public static var current: UITraitCollection {
        UITraitCollection()
    }

    nonisolated public init(
        userInterfaceStyle: UIUserInterfaceStyle = .light,
        userInterfaceIdiom: UIUserInterfaceIdiom = .unspecified,
        displayScale: CGFloat = 2.0
    ) {
        self.userInterfaceStyle = userInterfaceStyle
        self.userInterfaceIdiom = userInterfaceIdiom
        self.displayScale = displayScale
    }
}

public final class UIFontMetrics: Sendable {
    public struct TextStyle: RawRepresentable, Equatable, Hashable, Sendable {
        public let rawValue: String
        nonisolated public init(rawValue: String) { self.rawValue = rawValue }
        nonisolated public static let largeTitle = TextStyle(rawValue: "largeTitle")
        nonisolated public static let title1 = TextStyle(rawValue: "title1")
        nonisolated public static let title2 = TextStyle(rawValue: "title2")
        nonisolated public static let title3 = TextStyle(rawValue: "title3")
        nonisolated public static let headline = TextStyle(rawValue: "headline")
        nonisolated public static let subheadline = TextStyle(rawValue: "subheadline")
        nonisolated public static let body = TextStyle(rawValue: "body")
        nonisolated public static let callout = TextStyle(rawValue: "callout")
        nonisolated public static let footnote = TextStyle(rawValue: "footnote")
        nonisolated public static let caption1 = TextStyle(rawValue: "caption1")
        nonisolated public static let caption2 = TextStyle(rawValue: "caption2")
    }

    nonisolated public static let `default` = UIFontMetrics()
    public let textStyle: TextStyle

    nonisolated public init(forTextStyle textStyle: TextStyle = .body) {
        self.textStyle = textStyle
    }

    nonisolated public func scaledValue(for value: CGFloat) -> CGFloat {
        value
    }

    nonisolated public func scaledValue(for value: CGFloat, compatibleWith traitCollection: UITraitCollection?) -> CGFloat {
        _ = traitCollection
        return value
    }
}

public final class UIColor: Equatable, Hashable, Sendable {
    public let colorValue: ColorValue

    nonisolated public init(colorValue: ColorValue) {
        self.colorValue = colorValue
    }

    nonisolated public init(dynamicProvider: (UITraitCollection) -> UIColor) {
        self.colorValue = dynamicProvider(UITraitCollection(userInterfaceStyle: .light)).colorValue
    }

    nonisolated public func resolvedColor(with traitCollection: UITraitCollection) -> UIColor {
        _ = traitCollection
        return self
    }

    nonisolated public init(red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) {
        self.colorValue = .rgba(
            red: Double(red),
            green: Double(green),
            blue: Double(blue),
            opacity: Double(alpha)
        )
    }

    nonisolated public init(white: CGFloat, alpha: CGFloat) {
        self.colorValue = .rgba(
            red: Double(white),
            green: Double(white),
            blue: Double(white),
            opacity: Double(alpha)
        )
    }

    nonisolated public init(_ color: Color) {
        self.colorValue = color.value
    }

    nonisolated public func withAlphaComponent(_ alpha: CGFloat) -> UIColor {
        var next = colorValue
        next.opacity = Double(alpha)
        return UIColor(colorValue: next)
    }

    nonisolated public static func == (lhs: UIColor, rhs: UIColor) -> Bool {
        lhs.colorValue == rhs.colorValue
    }

    nonisolated public func hash(into hasher: inout Hasher) {
        hasher.combine(colorValue)
    }

    // MARK: - Semantic UI Colors

    nonisolated public static let label = UIColor(colorValue: .primary)
    nonisolated public static let secondaryLabel = UIColor(colorValue: .secondary)
    nonisolated public static let tertiaryLabel = UIColor(colorValue: .tertiary)
    nonisolated public static let quaternaryLabel = UIColor(colorValue: ColorValue(semantic: .tertiary, opacity: 0.45))
    nonisolated public static let placeholderText = UIColor(colorValue: .tertiary)
    nonisolated public static let link = UIColor(colorValue: .accentColor)

    nonisolated public static let systemBackground = UIColor(colorValue: ColorValue(semantic: .background, red: 1.0, green: 1.0, blue: 1.0, opacity: 1.0))
    nonisolated public static let secondarySystemBackground = UIColor(colorValue: ColorValue(semantic: .secondaryBackground, red: 0.95, green: 0.95, blue: 0.97, opacity: 1.0))
    nonisolated public static let tertiarySystemBackground = UIColor(colorValue: ColorValue(semantic: .tertiaryBackground, red: 0.91, green: 0.91, blue: 0.94, opacity: 1.0))
    nonisolated public static let systemGroupedBackground = UIColor(colorValue: ColorValue(semantic: .secondaryBackground, red: 0.95, green: 0.95, blue: 0.97, opacity: 1.0))
    nonisolated public static let secondarySystemGroupedBackground = UIColor(colorValue: ColorValue(semantic: .background, red: 1.0, green: 1.0, blue: 1.0, opacity: 1.0))
    nonisolated public static let tertiarySystemGroupedBackground = UIColor(colorValue: ColorValue(semantic: .tertiaryBackground, red: 0.92, green: 0.92, blue: 0.95, opacity: 1.0))
    nonisolated public static let separator = UIColor(colorValue: ColorValue(semantic: .separator, red: 0.5, green: 0.5, blue: 0.52, opacity: 0.35))
    nonisolated public static let opaqueSeparator = UIColor(colorValue: ColorValue(semantic: .separator, red: 0.78, green: 0.78, blue: 0.80, opacity: 1.0))

    // MARK: - Standard & System Palette Colors

    nonisolated public static let clear = UIColor(colorValue: .clear)
    nonisolated public static let black = UIColor(colorValue: .black)
    nonisolated public static let white = UIColor(colorValue: .white)
    nonisolated public static let red = UIColor(colorValue: .red)
    nonisolated public static let green = UIColor(colorValue: .green)
    nonisolated public static let blue = UIColor(colorValue: .blue)
    nonisolated public static let orange = UIColor(colorValue: .orange)
    nonisolated public static let yellow = UIColor(colorValue: .yellow)
    nonisolated public static let purple = UIColor(colorValue: .purple)
    nonisolated public static let brown = UIColor(colorValue: .brown)
    nonisolated public static let cyan = UIColor(colorValue: .cyan)
    nonisolated public static let gray = UIColor(colorValue: .gray)
    nonisolated public static let lightGray = UIColor(white: 0.667, alpha: 1.0)
    nonisolated public static let darkGray = UIColor(white: 0.333, alpha: 1.0)
    nonisolated public static let magenta = UIColor(red: 1.0, green: 0.0, blue: 1.0, alpha: 1.0)

    nonisolated public static let systemRed = UIColor(colorValue: .red)
    nonisolated public static let systemGreen = UIColor(colorValue: .green)
    nonisolated public static let systemBlue = UIColor(colorValue: .blue)
    nonisolated public static let systemOrange = UIColor(colorValue: .orange)
    nonisolated public static let systemYellow = UIColor(colorValue: .yellow)
    nonisolated public static let systemPink = UIColor(colorValue: .pink)
    nonisolated public static let systemPurple = UIColor(colorValue: .purple)
    nonisolated public static let systemTeal = UIColor(colorValue: .teal)
    nonisolated public static let systemIndigo = UIColor(colorValue: .indigo)
    nonisolated public static let systemMint = UIColor(colorValue: .mint)
    nonisolated public static let systemCyan = UIColor(colorValue: .cyan)
    nonisolated public static let systemBrown = UIColor(colorValue: .brown)
    nonisolated public static let systemGray = UIColor(colorValue: .gray)
    nonisolated public static let systemGray2 = UIColor(red: 0.68, green: 0.68, blue: 0.70, alpha: 1.0)
    nonisolated public static let systemGray3 = UIColor(red: 0.78, green: 0.78, blue: 0.80, alpha: 1.0)
    nonisolated public static let systemGray4 = UIColor(red: 0.82, green: 0.82, blue: 0.84, alpha: 1.0)
    nonisolated public static let systemGray5 = UIColor(red: 0.90, green: 0.90, blue: 0.92, alpha: 1.0)
    nonisolated public static let systemGray6 = UIColor(red: 0.95, green: 0.95, blue: 0.97, alpha: 1.0)
    nonisolated public static let tintColor = UIColor(colorValue: .accentColor)
}

public extension Color {
    nonisolated init(uiColor: UIColor) {
        self.init(uiColor.colorValue)
    }

    @_disfavoredOverload
    nonisolated init(_ uiColor: UIColor) {
        self.init(uiColor.colorValue)
    }
}

@MainActor
public final class UIApplication {
    public struct OpenExternalURLOptionsKey: RawRepresentable, Equatable, Hashable, Sendable {
        public let rawValue: String
        nonisolated public init(rawValue: String) { self.rawValue = rawValue }
        nonisolated public static let universalLinksOnly = OpenExternalURLOptionsKey(rawValue: "universalLinksOnly")
    }

    public static let shared = UIApplication()
    public static let openSettingsURLString = "app-settings:"

    /// Optional platform URL opener hook (wired by native hosts or inspected in tests).
    public var urlOpener: (@MainActor (URL) -> Bool)?

    private init() {}

    public func canOpenURL(_ url: URL) -> Bool {
        url.scheme != nil
    }

    public func open(
        _ url: URL,
        options: [OpenExternalURLOptionsKey: Any] = [:],
        completionHandler completion: (@MainActor @Sendable (Bool) -> Void)? = nil
    ) {
        _ = options
        let opened = urlOpener?(url) ?? canOpenURL(url)
        completion?(opened)
    }
}

/// Lightweight cross-platform `UIPasteboard` shim (exposed through `TepCore` without creating
/// a `UIKit` module so `#if canImport(UIKit)` remains `false` on non-Apple targets).
@MainActor
public final class UIPasteboard {
    public static let general = UIPasteboard()

    /// Optional native clipboard bridge hook invoked when `string` is written.
    public var onWriteString: (@MainActor (String?) -> Void)?
    /// Optional native clipboard bridge hook invoked when `string` is read.
    public var onReadString: (@MainActor () -> String?)?

    private var storedString: String?
    private var storedURL: URL?

    private init() {}

    public var string: String? {
        get { onReadString?() ?? storedString }
        set {
            storedString = newValue
            onWriteString?(newValue)
        }
    }

    public var strings: [String]? {
        get { string.map { [$0] } }
        set { string = newValue?.first }
    }

    public var url: URL? {
        get { storedURL ?? string.flatMap(URL.init(string:)) }
        set {
            storedURL = newValue
            string = newValue?.absoluteString
        }
    }

    public var hasStrings: Bool {
        guard let s = string else { return false }
        return !s.isEmpty
    }
}

#endif

#if !canImport(AppKit)
/// Lightweight cross-platform `NSPasteboard` shim on non-AppKit hosts.
@MainActor
public final class NSPasteboard {
    public struct PasteboardType: RawRepresentable, Equatable, Hashable, Sendable {
        public let rawValue: String
        nonisolated public init(rawValue: String) { self.rawValue = rawValue }
        nonisolated public init(_ rawValue: String) { self.rawValue = rawValue }
        nonisolated public static let string = PasteboardType(rawValue: "public.utf8-plain-text")
        nonisolated public static let html = PasteboardType(rawValue: "public.html")
        nonisolated public static let png = PasteboardType(rawValue: "public.png")
        nonisolated public static let pdf = PasteboardType(rawValue: "com.adobe.pdf")
        nonisolated public static let URL = PasteboardType(rawValue: "public.url")
    }

    public static let general = NSPasteboard()

    private var storage: [PasteboardType: String] = [:]
    private var changeCountValue: Int = 0

    private init() {}

    public var changeCount: Int { changeCountValue }

    @discardableResult
    public func clearContents() -> Int {
        storage.removeAll()
        changeCountValue += 1
        return changeCountValue
    }

    @discardableResult
    public func setString(_ string: String, forType dataType: PasteboardType) -> Bool {
        storage[dataType] = string
        changeCountValue += 1
        return true
    }

    public func string(forType dataType: PasteboardType) -> String? {
        storage[dataType]
    }
}
#endif
