import Foundation

// Pragmatic, high-value AppKit drop-in compatibility shims for non-AppKit platforms
// (iOS, Android, Windows, Linux).
//
// Exposed through `TepCore` WITHOUT making `#if canImport(AppKit)` true by default, so
// multiplatform Apple codebases keep their `#if canImport(AppKit)` guards intact.
// Single-platform macOS files that literally `import AppKit` for this high-value subset
// can explicitly opt in to the `AppKit` product in `Package.swift`.

#if !(os(macOS) && !targetEnvironment(macCatalyst) && canImport(AppKit))

// MARK: - NSAppearance

public final class NSAppearance: Equatable, Hashable, Sendable {
    public struct Name: RawRepresentable, Equatable, Hashable, Sendable {
        public let rawValue: String
        nonisolated public init(rawValue: String) { self.rawValue = rawValue }
        nonisolated public init(_ rawValue: String) { self.rawValue = rawValue }

        nonisolated public static let aqua = Name("NSAppearanceNameAqua")
        nonisolated public static let darkAqua = Name("NSAppearanceNameDarkAqua")
        nonisolated public static let vibrantLight = Name("NSAppearanceNameVibrantLight")
        nonisolated public static let vibrantDark = Name("NSAppearanceNameVibrantDark")
    }

    public let name: Name

    nonisolated public init?(named name: Name) {
        self.name = name
    }

    nonisolated public func bestMatch(from appearances: [Name]) -> Name? {
        if appearances.contains(name) { return name }
        if name == .darkAqua || name == .vibrantDark {
            return appearances.first { $0 == .darkAqua || $0 == .vibrantDark } ?? appearances.first
        }
        return appearances.first { $0 == .aqua || $0 == .vibrantLight } ?? appearances.first
    }

    nonisolated public static func == (lhs: NSAppearance, rhs: NSAppearance) -> Bool {
        lhs.name == rhs.name
    }

    nonisolated public func hash(into hasher: inout Hasher) {
        hasher.combine(name)
    }
}

// MARK: - NSEdgeInsets

public struct NSEdgeInsets: Equatable, Hashable, Sendable {
    public var top: CGFloat
    public var left: CGFloat
    public var bottom: CGFloat
    public var right: CGFloat

    nonisolated public init(top: CGFloat = 0, left: CGFloat = 0, bottom: CGFloat = 0, right: CGFloat = 0) {
        self.top = top
        self.left = left
        self.bottom = bottom
        self.right = right
    }
}

public extension EdgeInsets {
    nonisolated init(_ nsEdgeInsets: NSEdgeInsets) {
        self.init(
            top: nsEdgeInsets.top,
            leading: nsEdgeInsets.left,
            bottom: nsEdgeInsets.bottom,
            trailing: nsEdgeInsets.right
        )
    }
}

// MARK: - NSColorSpace & NSColor

public final class NSColorSpace: Equatable, Hashable, Sendable {
    public let name: String

    nonisolated public init(name: String) {
        self.name = name
    }

    nonisolated public static let sRGB = NSColorSpace(name: "sRGB")
    nonisolated public static let deviceRGB = NSColorSpace(name: "deviceRGB")
    nonisolated public static let genericRGB = NSColorSpace(name: "genericRGB")
    nonisolated public static let extendedSRGB = NSColorSpace(name: "extendedSRGB")
    nonisolated public static let displayP3 = NSColorSpace(name: "displayP3")

    nonisolated public static func == (lhs: NSColorSpace, rhs: NSColorSpace) -> Bool {
        lhs.name == rhs.name
    }

    nonisolated public func hash(into hasher: inout Hasher) {
        hasher.combine(name)
    }
}

public final class NSColor: Equatable, Hashable, Sendable {
    public typealias Name = String

    public let colorValue: ColorValue
    fileprivate let darkColorValue: ColorValue?

    nonisolated public init(colorValue: ColorValue, darkColorValue: ColorValue? = nil) {
        self.colorValue = colorValue
        self.darkColorValue = darkColorValue
    }

    nonisolated public init(red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) {
        self.colorValue = .rgba(red: Double(red), green: Double(green), blue: Double(blue), opacity: Double(alpha))
        self.darkColorValue = nil
    }

    nonisolated public init(srgbRed red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) {
        self.colorValue = .rgba(red: Double(red), green: Double(green), blue: Double(blue), opacity: Double(alpha))
        self.darkColorValue = nil
    }

    nonisolated public init(calibratedRed red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) {
        self.colorValue = .rgba(red: Double(red), green: Double(green), blue: Double(blue), opacity: Double(alpha))
        self.darkColorValue = nil
    }

    nonisolated public init(white: CGFloat, alpha: CGFloat) {
        self.colorValue = .rgba(red: Double(white), green: Double(white), blue: Double(white), opacity: Double(alpha))
        self.darkColorValue = nil
    }

    nonisolated public init(name: Name?, dynamicProvider: (NSAppearance) -> NSColor) {
        _ = name
        let light = dynamicProvider(NSAppearance(named: .aqua)!).colorValue
        let dark = dynamicProvider(NSAppearance(named: .darkAqua)!).colorValue
        self.colorValue = light
        self.darkColorValue = dark == light ? nil : dark
    }

    nonisolated public init(_ color: Color) {
        self.colorValue = color.value.resolved(tint: nil, .light)
        self.darkColorValue = color.value.dark
    }

    nonisolated public var redComponent: CGFloat { CGFloat(colorValue.red) }
    nonisolated public var greenComponent: CGFloat { CGFloat(colorValue.green) }
    nonisolated public var blueComponent: CGFloat { CGFloat(colorValue.blue) }
    nonisolated public var alphaComponent: CGFloat { CGFloat(colorValue.opacity) }

    nonisolated public func usingColorSpace(_ space: NSColorSpace) -> NSColor? {
        _ = space
        return self
    }

    nonisolated public func withAlphaComponent(_ alpha: CGFloat) -> NSColor {
        var next = colorValue
        next.opacity = Double(alpha)
        var nextDark = darkColorValue
        nextDark?.opacity = Double(alpha)
        return NSColor(colorValue: next, darkColorValue: nextDark)
    }

    nonisolated public func blended(withFraction fraction: CGFloat, of color: NSColor) -> NSColor? {
        let t = min(max(Double(fraction), 0.0), 1.0)
        let inv = 1.0 - t
        return NSColor(colorValue: .rgba(
            red: colorValue.red * inv + color.colorValue.red * t,
            green: colorValue.green * inv + color.colorValue.green * t,
            blue: colorValue.blue * inv + color.colorValue.blue * t,
            opacity: colorValue.opacity * inv + color.colorValue.opacity * t
        ))
    }

    nonisolated public static func == (lhs: NSColor, rhs: NSColor) -> Bool {
        lhs.colorValue == rhs.colorValue && lhs.darkColorValue == rhs.darkColorValue
    }

    nonisolated public func hash(into hasher: inout Hasher) {
        hasher.combine(colorValue)
        hasher.combine(darkColorValue)
    }

    // MARK: - Semantic AppKit Colors

    nonisolated public static let labelColor = NSColor(colorValue: .primary)
    nonisolated public static let secondaryLabelColor = NSColor(colorValue: .secondary)
    nonisolated public static let tertiaryLabelColor = NSColor(colorValue: .tertiary)
    nonisolated public static let quaternaryLabelColor = NSColor(colorValue: ColorValue(semantic: .tertiary, opacity: 0.10))
    nonisolated public static let textColor = NSColor(colorValue: .primary)
    nonisolated public static let placeholderTextColor = NSColor(colorValue: .tertiary)
    nonisolated public static let selectedTextColor = NSColor(colorValue: .primary)
    nonisolated public static let linkColor = NSColor(colorValue: .accentColor)

    nonisolated public static let windowBackgroundColor = NSColor(colorValue: ColorValue(semantic: .background, red: 0.96, green: 0.96, blue: 0.97, opacity: 1.0))
    nonisolated public static let controlBackgroundColor = NSColor(colorValue: ColorValue(semantic: .background, red: 1.0, green: 1.0, blue: 1.0, opacity: 1.0))
    nonisolated public static let textBackgroundColor = NSColor(colorValue: ColorValue(semantic: .background, red: 1.0, green: 1.0, blue: 1.0, opacity: 1.0))
    nonisolated public static let underPageBackgroundColor = NSColor(colorValue: ColorValue(semantic: .secondaryBackground, red: 0.92, green: 0.92, blue: 0.94, opacity: 1.0))
    nonisolated public static let unemphasizedSelectedContentBackgroundColor = NSColor(colorValue: ColorValue(semantic: .secondaryBackground, red: 0.86, green: 0.86, blue: 0.88, opacity: 1.0))
    nonisolated public static let selectedContentBackgroundColor = NSColor(colorValue: .accentColor)
    nonisolated public static let controlAccentColor = NSColor(colorValue: .accentColor)
    nonisolated public static let separatorColor = NSColor(colorValue: ColorValue(semantic: .separator, red: 0.5, green: 0.5, blue: 0.52, opacity: 0.35))
    nonisolated public static let gridColor = NSColor(colorValue: ColorValue(semantic: .separator, red: 0.82, green: 0.82, blue: 0.84, opacity: 0.6))
    nonisolated public static let alternatingContentBackgroundColors: [NSColor] = [
        .controlBackgroundColor,
        .underPageBackgroundColor,
    ]

    // MARK: - Standard & System Palette Colors

    nonisolated public static let clear = NSColor(colorValue: .clear)
    nonisolated public static let black = NSColor(colorValue: .black)
    nonisolated public static let white = NSColor(colorValue: .white)
    nonisolated public static let red = NSColor(colorValue: .red)
    nonisolated public static let green = NSColor(colorValue: .green)
    nonisolated public static let blue = NSColor(colorValue: .blue)
    nonisolated public static let orange = NSColor(colorValue: .orange)
    nonisolated public static let yellow = NSColor(colorValue: .yellow)
    nonisolated public static let purple = NSColor(colorValue: .purple)
    nonisolated public static let brown = NSColor(colorValue: .brown)
    nonisolated public static let cyan = NSColor(colorValue: .cyan)
    nonisolated public static let gray = NSColor(colorValue: .gray)
    nonisolated public static let lightGray = NSColor(white: 0.667, alpha: 1.0)
    nonisolated public static let darkGray = NSColor(white: 0.333, alpha: 1.0)
    nonisolated public static let magenta = NSColor(red: 1.0, green: 0.0, blue: 1.0, alpha: 1.0)

    nonisolated public static let systemRed = NSColor(colorValue: .red)
    nonisolated public static let systemGreen = NSColor(colorValue: .green)
    nonisolated public static let systemBlue = NSColor(colorValue: .blue)
    nonisolated public static let systemOrange = NSColor(colorValue: .orange)
    nonisolated public static let systemYellow = NSColor(colorValue: .yellow)
    nonisolated public static let systemPink = NSColor(colorValue: .pink)
    nonisolated public static let systemPurple = NSColor(colorValue: .purple)
    nonisolated public static let systemTeal = NSColor(colorValue: .teal)
    nonisolated public static let systemIndigo = NSColor(colorValue: .indigo)
    nonisolated public static let systemMint = NSColor(colorValue: .mint)
    nonisolated public static let systemCyan = NSColor(colorValue: .cyan)
    nonisolated public static let systemBrown = NSColor(colorValue: .brown)
    nonisolated public static let systemGray = NSColor(colorValue: .gray)
}

public extension Color {
    nonisolated init(nsColor: NSColor) {
        self.init(nsColor.colorValue.inDarkTheme(nsColor.darkColorValue))
    }

    @_disfavoredOverload
    nonisolated init(_ nsColor: NSColor) {
        self.init(nsColor.colorValue.inDarkTheme(nsColor.darkColorValue))
    }
}

// MARK: - NSImage & Image(nsImage:)

public final class NSImage: Equatable, Hashable, @unchecked Sendable {
    public typealias Name = String

    /// The formats that every platform's image views read.
    public static let imageTypes = ["public.png", "public.jpeg", "com.compuserve.gif", "com.microsoft.bmp"]

    public var size: CGSize
    public var isTemplate: Bool
    public let systemSymbolName: String?
    public let assetName: String?
    private let backingCGImage: CGImage?
    internal let encodedData: Data?

    nonisolated public init(size: CGSize) {
        self.size = size
        self.isTemplate = false
        self.systemSymbolName = nil
        self.assetName = nil
        self.backingCGImage = nil
        self.encodedData = nil
    }

    nonisolated public init?(data: Data) {
        guard !data.isEmpty else { return nil }
        let dims = _tepParseImagePixelSize(from: data)
        self.size = dims.map { CGSize(width: CGFloat($0.width), height: CGFloat($0.height)) } ?? .zero
        self.isTemplate = false
        self.systemSymbolName = nil
        self.assetName = nil
        self.backingCGImage = nil
        self.encodedData = data
    }

    nonisolated public convenience init?(contentsOf url: URL) {
        guard let data = try? Data(contentsOf: url) else { return nil }
        self.init(data: data)
    }

    nonisolated public convenience init?(contentsOfFile fileName: String) {
        self.init(contentsOf: URL(fileURLWithPath: fileName))
    }

    nonisolated public init(cgImage: CGImage, size: CGSize) {
        self.size = size == .zero
            ? CGSize(width: CGFloat(cgImage.width), height: CGFloat(cgImage.height))
            : size
        self.isTemplate = false
        self.systemSymbolName = nil
        self.assetName = nil
        self.backingCGImage = cgImage
        self.encodedData = _tepEncodeCGImageToPNG(cgImage)
    }

    nonisolated public init?(systemSymbolName name: String, accessibilityDescription description: String?) {
        _ = description
        guard !name.isEmpty else { return nil }
        self.size = CGSize(width: 24, height: 24)
        self.isTemplate = true
        self.systemSymbolName = name
        self.assetName = nil
        self.backingCGImage = nil
        self.encodedData = nil
    }

    nonisolated public init?(named name: Name) {
        guard !name.isEmpty else { return nil }
        if let file = TepAssetCatalog.image(named: name)?.light, let data = try? Data(contentsOf: URL(fileURLWithPath: file.path)) {
            self.size = file.size.map { CGSize(width: $0.width, height: $0.height) } ?? .zero
            self.encodedData = data
        } else {
            self.size = .zero
            self.encodedData = nil
        }
        self.isTemplate = false
        self.systemSymbolName = nil
        self.assetName = name
        self.backingCGImage = nil
    }

    nonisolated public var tiffRepresentation: Data? {
        pngData()
    }

    nonisolated public func pngData() -> Data? {
        if let encodedData, !encodedData.isEmpty {
            return encodedData
        }
        if let backingCGImage {
            return _tepEncodeCGImageToPNG(backingCGImage)
        }
        return nil
    }

    nonisolated public func cgImage(
        forProposedRect proposedDestRect: UnsafeMutablePointer<CGRect>?,
        context referenceContext: Any?,
        hints: [String: Any]?
    ) -> CGImage? {
        _ = (proposedDestRect, referenceContext, hints)
        return backingCGImage
    }

    nonisolated public static func == (lhs: NSImage, rhs: NSImage) -> Bool {
        lhs.size == rhs.size
            && lhs.systemSymbolName == rhs.systemSymbolName
            && lhs.assetName == rhs.assetName
            && lhs.encodedData == rhs.encodedData
    }

    nonisolated public func hash(into hasher: inout Hasher) {
        hasher.combine(Double(size.width))
        hasher.combine(Double(size.height))
        hasher.combine(systemSymbolName)
        hasher.combine(assetName)
        hasher.combine(encodedData?.count ?? 0)
    }
}

public extension Image {
    nonisolated init(nsImage: NSImage) {
        if let symbol = nsImage.systemSymbolName {
            self.init(systemName: symbol)
        } else if let data = nsImage.pngData(), !data.isEmpty {
            self.init(data: data)
        } else if let asset = nsImage.assetName {
            self.init(asset)
        } else {
            self.init(data: Data())
        }
    }
}

// MARK: - NSFont & Font(_ nsFont:)

public final class NSFont: Equatable, Hashable, Sendable {
    public struct Weight: RawRepresentable, Equatable, Hashable, Sendable {
        public let rawValue: CGFloat
        nonisolated public init(rawValue: CGFloat) { self.rawValue = rawValue }

        nonisolated public static let ultraLight = Weight(rawValue: -0.8)
        nonisolated public static let thin = Weight(rawValue: -0.6)
        nonisolated public static let light = Weight(rawValue: -0.4)
        nonisolated public static let regular = Weight(rawValue: 0.0)
        nonisolated public static let medium = Weight(rawValue: 0.23)
        nonisolated public static let semibold = Weight(rawValue: 0.3)
        nonisolated public static let bold = Weight(rawValue: 0.4)
        nonisolated public static let heavy = Weight(rawValue: 0.56)
        nonisolated public static let black = Weight(rawValue: 0.62)

        nonisolated internal var tepWeight: Font.Weight {
            switch rawValue {
            case ..<(-0.7): return .ultraLight
            case ..<(-0.5): return .thin
            case ..<(-0.2): return .light
            case ..<0.15: return .regular
            case ..<0.27: return .medium
            case ..<0.35: return .semibold
            case ..<0.48: return .bold
            case ..<0.60: return .heavy
            default: return .black
            }
        }
    }

    public let fontName: String
    public let pointSize: CGFloat
    public let fontWeight: Weight
    public let design: Font.Design

    nonisolated public init(
        fontName: String = ".SFNS-Regular",
        pointSize: CGFloat,
        weight: Weight = .regular,
        design: Font.Design = .default
    ) {
        self.fontName = fontName
        self.pointSize = pointSize
        self.fontWeight = weight
        self.design = design
    }

    nonisolated public convenience init?(name fontName: String, size fontSize: CGFloat) {
        guard !fontName.isEmpty, fontSize > 0 else { return nil }
        let lower = fontName.lowercased()
        let design: Font.Design = lower.contains("mono") || lower.contains("courier") || lower.contains("menlo")
            ? .monospaced
            : (lower.contains("serif") || lower.contains("georgia") ? .serif : .default)
        let weight: Weight = lower.contains("bold") ? .bold : (lower.contains("semibold") ? .semibold : .regular)
        self.init(fontName: fontName, pointSize: fontSize, weight: weight, design: design)
    }

    nonisolated public static var systemFontSize: CGFloat { 13 }
    nonisolated public static var smallSystemFontSize: CGFloat { 11 }
    nonisolated public static var labelFontSize: CGFloat { 10 }

    nonisolated public static func systemFont(ofSize fontSize: CGFloat, weight: Weight = .regular) -> NSFont {
        NSFont(pointSize: fontSize, weight: weight)
    }

    nonisolated public static func boldSystemFont(ofSize fontSize: CGFloat) -> NSFont {
        NSFont(fontName: ".SFNS-Bold", pointSize: fontSize, weight: .bold)
    }

    nonisolated public static func monospacedSystemFont(ofSize fontSize: CGFloat, weight: Weight = .regular) -> NSFont {
        NSFont(fontName: ".SFNSMono-Regular", pointSize: fontSize, weight: weight, design: .monospaced)
    }

    nonisolated public static func monospacedDigitSystemFont(ofSize fontSize: CGFloat, weight: Weight = .regular) -> NSFont {
        NSFont(pointSize: fontSize, weight: weight)
    }

    nonisolated public static func == (lhs: NSFont, rhs: NSFont) -> Bool {
        lhs.fontName == rhs.fontName
            && lhs.pointSize == rhs.pointSize
            && lhs.fontWeight == rhs.fontWeight
            && lhs.design == rhs.design
    }

    nonisolated public func hash(into hasher: inout Hasher) {
        hasher.combine(fontName)
        hasher.combine(pointSize)
        hasher.combine(fontWeight)
        hasher.combine(design)
    }
}

public extension Font {
    nonisolated init(_ nsFont: NSFont) {
        self.init(
            style: nil,
            pointSize: Double(nsFont.pointSize),
            weight: nsFont.fontWeight.tepWeight,
            design: nsFont.design
        )
    }
}

// MARK: - NSBezierPath & Path(_ nsBezierPath:)

public final class NSBezierPath: Equatable, Hashable {
    public var path: Path
    public var lineWidth: CGFloat = 1.0

    nonisolated public init() {
        self.path = Path()
    }

    nonisolated public init(rect: CGRect) {
        self.path = Path(rect)
    }

    nonisolated public init(ovalIn rect: CGRect) {
        self.path = Path(ellipseIn: rect)
    }

    nonisolated public init(roundedRect rect: CGRect, xRadius: CGFloat, yRadius: CGFloat) {
        self.path = Path(roundedRect: rect, cornerRadius: (xRadius + yRadius) / 2.0)
    }

    nonisolated public var isEmpty: Bool { path.isEmpty }
    nonisolated public var bounds: CGRect { path.boundingRect }

    nonisolated public func move(to point: CGPoint) {
        path.move(to: point)
    }

    nonisolated public func line(to point: CGPoint) {
        path.addLine(to: point)
    }

    nonisolated public func curve(to endPoint: CGPoint, controlPoint1: CGPoint, controlPoint2: CGPoint) {
        path.addCurve(to: endPoint, control1: controlPoint1, control2: controlPoint2)
    }

    nonisolated public func close() {
        path.closeSubpath()
    }

    nonisolated public func removeAllPoints() {
        path = Path()
    }

    nonisolated public static func == (lhs: NSBezierPath, rhs: NSBezierPath) -> Bool {
        lhs.path == rhs.path && lhs.lineWidth == rhs.lineWidth
    }

    nonisolated public func hash(into hasher: inout Hasher) {
        hasher.combine(path)
        hasher.combine(Double(lineWidth))
    }
}

public extension Path {
    nonisolated init(_ nsBezierPath: NSBezierPath) {
        self = nsBezierPath.path
    }
}

// MARK: - NSScreen, NSHapticFeedbackManager, NSWorkspace, NSApplication & NSPasteboard

@MainActor @preconcurrency
public final class NSScreen {
    public static let main: NSScreen? = NSScreen()
    public static var screens: [NSScreen] { main.map { [$0] } ?? [] }

    public var frame: CGRect = CGRect(x: 0, y: 0, width: 1280, height: 800)
    public var visibleFrame: CGRect { frame }
    public var backingScaleFactor: CGFloat = 2.0

    private init() {}
}

@MainActor
public enum NSHapticFeedbackManager {
    public enum FeedbackPattern: Int, Equatable, Hashable, Sendable {
        case generic = 0
        case alignment = 1
        case levelChange = 2
    }

    public enum PerformanceTime: UInt, Equatable, Hashable, Sendable {
        case `default` = 0
        case now = 1
        case drawCompleted = 2
    }

    @MainActor
    public final class Performer {
        fileprivate init() {}

        public func perform(_ pattern: FeedbackPattern, performanceTime: PerformanceTime) {
            _ = performanceTime
            switch pattern {
            case .generic: TepPlatformHaptics.trigger(.generic)
            case .alignment: TepPlatformHaptics.trigger(.alignment)
            case .levelChange: TepPlatformHaptics.trigger(.levelChange)
            }
        }
    }

    public static let defaultPerformer = Performer()
}

@MainActor @preconcurrency
public final class NSWorkspace {
    public final class OpenConfiguration: Sendable {
        public let activates: Bool
        nonisolated public init(activates: Bool = true) {
            self.activates = activates
        }
    }

    public static let shared = NSWorkspace()

    /// Optional URL opener hook (falls back to `TepPlatformURLOpener.handler`).
    public var urlOpener: (@MainActor (URL) -> Bool)?
    /// Optional reveal-in-file-manager hook.
    public var onRevealFileURLs: (@MainActor ([URL]) -> Void)?

    private init() {}

    @discardableResult
    public func open(_ url: URL) -> Bool {
        urlOpener?(url) ?? TepPlatformURLOpener.open(url)
    }

    public func open(
        _ url: URL,
        configuration: OpenConfiguration,
        completionHandler: (@MainActor @Sendable (Any?, Error?) -> Void)? = nil
    ) {
        _ = configuration
        _ = open(url)
        completionHandler?(nil, nil)
    }

    public func activateFileViewerSelecting(_ fileURLs: [URL]) {
        onRevealFileURLs?(fileURLs)
    }
}

@MainActor @preconcurrency
public final class NSApplication {
    public static let shared = NSApplication()

    public var effectiveAppearance: NSAppearance = NSAppearance(named: .aqua)!
    public var delegate: (any NSApplicationDelegate)?
    public var onTerminate: (@MainActor () -> Void)?

    private init() {}

    public func activate(ignoringOtherApps flag: Bool = true) {
        _ = flag
    }

    public func hide(_ sender: Any?) {
        _ = sender
    }

    public func terminate(_ sender: Any?) {
        _ = sender
        onTerminate?()
    }

    /// What a delegate says later that answered `.terminateLater`.
    public func reply(toApplicationShouldTerminate shouldTerminate: Bool) {
        TepAppTermination.reply(shouldTerminate)
    }
}

/// Lightweight cross-platform `NSPasteboard` shim synced with `InMemoryClipboard.shared`
/// for `.string` while preserving typed data storage for other pasteboard types.
@MainActor @preconcurrency
public final class NSPasteboard {
    public struct PasteboardType: RawRepresentable, Equatable, Hashable, Sendable {
        public let rawValue: String
        nonisolated public init(rawValue: String) { self.rawValue = rawValue }
        nonisolated public init(_ rawValue: String) { self.rawValue = rawValue }
        nonisolated public static let string = PasteboardType(rawValue: "public.utf8-plain-text")
        nonisolated public static let html = PasteboardType(rawValue: "public.html")
        nonisolated public static let png = PasteboardType(rawValue: "public.png")
        nonisolated public static let tiff = PasteboardType(rawValue: "public.tiff")
        nonisolated public static let pdf = PasteboardType(rawValue: "com.adobe.pdf")
        nonisolated public static let URL = PasteboardType(rawValue: "public.url")
    }

    public static let general = NSPasteboard()

    private var storage: [PasteboardType: String] = [:]
    private var dataStorage: [PasteboardType: Data] = [:]
    private var changeCountValue: Int = 0

    private init() {}

    public var changeCount: Int { changeCountValue }

    @discardableResult
    public func clearContents() -> Int {
        storage.removeAll()
        dataStorage.removeAll()
        InMemoryClipboard.shared.setString("")
        changeCountValue += 1
        return changeCountValue
    }

    @discardableResult
    public func setString(_ string: String, forType dataType: PasteboardType) -> Bool {
        storage[dataType] = string
        if dataType == .string {
            #if (os(iOS) || os(tvOS) || os(visionOS) || os(watchOS) || targetEnvironment(macCatalyst)) && canImport(UIKit)
            InMemoryClipboard.shared.setString(string)
            #else
            // The one a host connects to the system's clipboard.
            if let image = copiedImage {
                UIPasteboard.general.setImage(image, text: string)
            } else {
                UIPasteboard.general.string = string
            }
            #endif
        }
        changeCountValue += 1
        return true
    }

    public func string(forType dataType: PasteboardType) -> String? {
        if dataType == .string {
            #if (os(iOS) || os(tvOS) || os(visionOS) || os(watchOS) || targetEnvironment(macCatalyst)) && canImport(UIKit)
            let current = InMemoryClipboard.shared.getString()
            #else
            let current = UIPasteboard.general.string
            #endif
            if let live = current, !live.isEmpty {
                return live
            }
        }
        return storage[dataType]
    }

    @discardableResult
    public func setData(_ data: Data?, forType dataType: PasteboardType) -> Bool {
        dataStorage[dataType] = data
        changeCountValue += 1
        #if !((os(iOS) || os(tvOS) || os(visionOS) || os(watchOS) || targetEnvironment(macCatalyst)) && canImport(UIKit))
        if Self.imageTypes.contains(dataType), let image = copiedImage {
            UIPasteboard.general.setImage(image, text: storage[.string])
        }
        #endif
        return true
    }

    /// For an image, that of the system's clipboard, in the format that it has there.
    public func data(forType dataType: PasteboardType) -> Data? {
        #if !((os(iOS) || os(tvOS) || os(visionOS) || os(watchOS) || targetEnvironment(macCatalyst)) && canImport(UIKit))
        if Self.imageTypes.contains(dataType), let image = UIPasteboard.general.imageData { return image }
        #endif
        return dataStorage[dataType]
    }

    private static let imageTypes: [PasteboardType] = [.png, .tiff]

    private var copiedImage: Data? {
        Self.imageTypes.lazy.compactMap { self.dataStorage[$0] }.first { _imageType(of: $0) != nil }
    }

    @discardableResult
    public func writeObjects(_ objects: [any NSPasteboardWriting]) -> Bool {
        var isWritten = false
        for object in objects {
            switch object {
            case let image as NSImage:
                if let data = image.tiffRepresentation { isWritten = setData(data, forType: .png) || isWritten }
            case let text as NSString: isWritten = setString(text.description, forType: .string) || isWritten
            case let url as NSURL: isWritten = setString(url.absoluteString ?? "", forType: .string) || isWritten
            default: break
            }
        }
        return isWritten
    }
}

/// What `NSPasteboard.writeObjects` takes.
public protocol NSPasteboardWriting {}
extension NSImage: NSPasteboardWriting {}
extension NSString: NSPasteboardWriting {}
extension NSURL: NSPasteboardWriting {}

extension NSImage {
    /// The image on the clipboard, if there is one.
    @MainActor public convenience init?(pasteboard: NSPasteboard) {
        guard let data = pasteboard.data(forType: .png) else { return nil }
        self.init(data: data)
    }
}

#endif
