import Foundation
#if (os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)) && canImport(CoreGraphics)
import CoreGraphics
#endif

// Pragmatic, high-value UIKit drop-in compatibility shims for non-UIKit platforms
// (macOS headless/desktop TepCore builds, Android, Windows, Linux) plus shared
// cross-platform host hooks (`TepPlatformHaptics`, `TepPlatformURLOpener`).
//
// Exposed through `TepCore` WITHOUT making `#if canImport(UIKit)` true by default, so
// multiplatform Apple codebases keep their `#if canImport(UIKit)` guards intact.
// Single-platform files that literally `import UIKit` for this high-value subset can
// explicitly opt in to the `UIKit` product in `Package.swift`.

// MARK: - Shared Cross-Platform Host Hooks

/// Semantic haptic events emitted by `UIImpactFeedbackGenerator`,
/// `UINotificationFeedbackGenerator`, `UISelectionFeedbackGenerator`, and
/// `NSHapticFeedbackManager` so native hosts (Android Vibrator/Haptics, etc.)
/// or unit tests can observe them in one place.
public enum TepHapticEvent: Equatable, Hashable, Sendable {
    public enum ImpactStyle: String, Equatable, Hashable, Sendable {
        case light
        case medium
        case heavy
        case soft
        case rigid
    }

    public enum NotificationKind: String, Equatable, Hashable, Sendable {
        case success
        case warning
        case error
    }

    case impact(style: ImpactStyle, intensity: Double)
    case notification(NotificationKind)
    case selection
    case alignment
    case levelChange
    case generic
}

@MainActor
public enum TepPlatformHaptics {
    /// Optional host callback invoked whenever a UIKit/AppKit haptic shim fires.
    public static var handler: (@MainActor (TepHapticEvent) -> Void)?

    public static func trigger(_ event: TepHapticEvent) {
        handler?(event)
    }
}

@MainActor
public enum TepPlatformURLOpener {
    /// Optional host callback invoked by `UIApplication.shared.open(_:)` and
    /// `NSWorkspace.shared.open(_:)`.
    public static var handler: (@MainActor (URL) -> Bool)?

    @discardableResult
    public static func open(_ url: URL) -> Bool {
        if let handler {
            return handler(url)
        }
        return url.scheme != nil
    }
}

/// Process-wide incoming URL dispatcher backing SwiftUI's `.onOpenURL(perform:)` modifier.
///
/// Native platform hosts (such as GTK4 `GApplication::open`, Android intents, or WinUI protocol
/// activations) call `deliver(_:)` whenever the OS routes an external URI into the running app.
/// URLs arriving before the view tree mounts are buffered and drained as soon as the first
/// `.onOpenURL` handler registers.
@MainActor
public final class TepPlatformIncomingURLCenter {
    public static var shared: TepPlatformIncomingURLCenter { _OwnWindows.links ?? app }
    private static let app = TepPlatformIncomingURLCenter()

    private struct Handler {
        weak var window: _WindowActivity?
        let action: @MainActor (URL) -> Void
    }

    /// Each window counts its views on its own.
    private struct Key: Hashable {
        let window: ObjectIdentifier?
        let view: UInt64
    }

    private var handlers: [Key: Handler] = [:]
    private var orderedKeys: [Key] = []
    private var pendingURLs: [URL] = []
    /// The windows of a `DocumentGroup`, by their session, from the oldest to the newest.
    private var documentWindows: [_DocumentWindow] = []

    init() {}

    /// Files go to one window with documents, and to each `.onOpenURL`.
    func setDocumentWindow(_ window: _DocumentWindow) {
        removeDocumentWindow(window.id)
        documentWindows.append(window)
        let files = pendingURLs.filter(\.isFileURL)
        pendingURLs.removeAll(where: \.isFileURL)
        files.forEach { openDocument(at: $0) }
    }

    /// In the newest window that reads such files, or else in the newest one, which says what is wrong.
    @discardableResult
    func openDocument(at url: URL) -> Bool {
        let type: UTType? = UTType(filenameExtension: url.pathExtension)
        guard let window = documentWindows.last(where: { window in type.map(window.reads) ?? false }) ?? documentWindows.last else {
            return false
        }
        window.open(url)
        return true
    }

    func createDocument(_ document: Any?, contentType: UTType?, source: DocumentCreationSource?) {
        let windows = documentWindows.reversed().filter { window in contentType.map(window.reads) ?? true }
        _ = windows.first { $0.create(document, source) }
    }

    func removeDocumentWindow(_ id: ObjectIdentifier) {
        documentWindows.removeAll { $0.id == id }
    }

    /// Delivers a URL to the `.onOpenURL` handlers of one window, the one that was in front last, or keeps it
    /// until there is a handler.
    public func deliver(_ url: URL) {
        let isOpen = url.isFileURL && openDocument(at: url)
        if orderedKeys.isEmpty {
            if !isOpen { pendingURLs.append(url) }
        } else {
            handle(url)
        }
    }

    private func handle(_ url: URL) {
        let all = orderedKeys.compactMap { handlers[$0] }
        // The first of those that were in front as long ago as each other.
        let window = all.compactMap(\.window).reduce(nil) { best, next -> _WindowActivity? in
            next.lastFront > best?.lastFront ?? -1 ? next : best
        }
        for handler in all where handler.window == nil || handler.window === window { handler.action(url) }
    }

    /// Registers or updates the handler of a view. The first one gets the URLs that came before it.
    public func setHandler(forKey key: UInt64, _ handler: @escaping @MainActor (URL) -> Void) {
        setHandler(forKey: key, in: nil, handler)
    }

    func setHandler(forKey key: UInt64, in window: _WindowActivity?, _ handler: @escaping @MainActor (URL) -> Void) {
        let key = Key(window: window.map(ObjectIdentifier.init), view: key)
        if handlers.updateValue(Handler(window: window, action: handler), forKey: key) == nil { orderedKeys.append(key) }
        let waiting = pendingURLs
        pendingURLs.removeAll()
        waiting.forEach(handle)
    }

    /// Unregisters an `.onOpenURL` handler when its view node unmounts.
    public func removeHandler(forKey key: UInt64) { removeHandler(forKey: key, in: nil) }

    func removeHandler(forKey key: UInt64, in window: _WindowActivity?) {
        let key = Key(window: window.map(ObjectIdentifier.init), view: key)
        handlers.removeValue(forKey: key)
        orderedKeys.removeAll { $0 == key }
    }

    /// Clears all handlers and pending URLs (useful for test isolation and host teardown).
    public func reset() {
        handlers.removeAll()
        orderedKeys.removeAll()
        pendingURLs.removeAll()
        documentWindows.removeAll()
    }
}

/// Parses pixel dimensions from PNG (IHDR) or JPEG (SOF0/SOF1/SOF2) headers with zero
/// external dependencies so `UIImage(data:).size` and `NSImage(data:).size` report real sizes.
nonisolated internal func _tepParseImagePixelSize(from data: Data) -> (width: Int, height: Int)? {
    let bytes = [UInt8](data)
    // PNG signature (8 bytes) + IHDR length (4) + "IHDR" (4) + width (4) + height (4)
    if bytes.count >= 24,
       bytes[0] == 0x89, bytes[1] == 0x50, bytes[2] == 0x4E, bytes[3] == 0x47,
       bytes[4] == 0x0D, bytes[5] == 0x0A, bytes[6] == 0x1A, bytes[7] == 0x0A,
       bytes[12] == 0x49, bytes[13] == 0x48, bytes[14] == 0x44, bytes[15] == 0x52 {
        let width = (Int(bytes[16]) << 24) | (Int(bytes[17]) << 16) | (Int(bytes[18]) << 8) | Int(bytes[19])
        let height = (Int(bytes[20]) << 24) | (Int(bytes[21]) << 16) | (Int(bytes[22]) << 8) | Int(bytes[23])
        if width > 0 && height > 0 {
            return (width, height)
        }
    }
    // JPEG SOI (0xFF 0xD8) -> scan markers for SOF0 (0xC0), SOF1 (0xC1), SOF2 (0xC2)
    if bytes.count >= 11, bytes[0] == 0xFF, bytes[1] == 0xD8 {
        var i = 2
        while i + 3 < bytes.count {
            if bytes[i] != 0xFF {
                i += 1
                continue
            }
            while i < bytes.count && bytes[i] == 0xFF {
                i += 1
            }
            guard i < bytes.count else { break }
            let marker = bytes[i]
            i += 1
            if marker == 0xD8 || marker == 0xD9 || marker == 0x01 || (marker >= 0xD0 && marker <= 0xD7) {
                continue
            }
            guard i + 1 < bytes.count else { break }
            let segmentLength = (Int(bytes[i]) << 8) | Int(bytes[i + 1])
            if (marker == 0xC0 || marker == 0xC1 || marker == 0xC2), i + 6 < bytes.count {
                let height = (Int(bytes[i + 3]) << 8) | Int(bytes[i + 4])
                let width = (Int(bytes[i + 5]) << 8) | Int(bytes[i + 6])
                if width > 0 && height > 0 {
                    return (width, height)
                }
            }
            guard segmentLength >= 2 else { break }
            i += segmentLength
        }
    }
    return nil
}

/// Encodes a `CGImage` into PNG bytes on both Apple and non-Apple hosts.
nonisolated internal func _tepEncodeCGImageToPNG(_ cgImage: CGImage) -> Data? {
    #if (os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)) && canImport(CoreGraphics)
    let width = cgImage.width
    let height = cgImage.height
    guard width > 0, height > 0 else { return nil }
    var rgba = Data(count: width * height * 4)
    let drawn: Bool = rgba.withUnsafeMutableBytes { rawBuf in
        guard let base = rawBuf.baseAddress,
              let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(
                  data: base,
                  width: width,
                  height: height,
                  bitsPerComponent: 8,
                  bytesPerRow: width * 4,
                  space: colorSpace,
                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              ) else {
            return false
        }
        ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        return true
    }
    guard drawn else { return nil }
    return TepRasterImageEncoder.encodePNG(rgba: rgba, width: width, height: height, premultiplied: true)
    #else
    return cgImage.encodingCache.png {
        TepRasterImageEncoder.encodePNG(
            rgba: cgImage.rgbaData,
            width: cgImage.width,
            height: cgImage.height,
            premultiplied: cgImage.isPremultipliedAlpha
        )
    }
    #endif
}

// MARK: - Non-UIKit Compatibility Shims

#if !((os(iOS) || os(tvOS) || os(visionOS) || os(watchOS) || targetEnvironment(macCatalyst)) && canImport(UIKit))

public enum UIUserInterfaceIdiom: Int, Equatable, Hashable, Sendable {
    case unspecified = -1
    case phone = 0
    case pad = 1
    case tv = 2
    case carPlay = 3
    case mac = 5
    case vision = 6
}

@MainActor @preconcurrency
public final class UIDevice {
    public static let current = UIDevice()

    public var userInterfaceIdiom: UIUserInterfaceIdiom
    public var name: String
    public var model: String
    public var systemName: String
    public var systemVersion: String
    public var identifierForVendor: UUID? = UUID()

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

@MainActor @preconcurrency
public final class UIScreen {
    public static let main = UIScreen()

    public var bounds: CGRect = CGRect(x: 0, y: 0, width: 1280, height: 800)
    public var nativeBounds: CGRect {
        CGRect(
            x: bounds.origin.x * scale,
            y: bounds.origin.y * scale,
            width: bounds.size.width * scale,
            height: bounds.size.height * scale
        )
    }
    public var scale: CGFloat = 2.0
    public var nativeScale: CGFloat { scale }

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

// MARK: - UIEdgeInsets & UIRectCorner

public struct UIEdgeInsets: Equatable, Hashable, Sendable {
    public var top: CGFloat
    public var left: CGFloat
    public var bottom: CGFloat
    public var right: CGFloat

    nonisolated public static let zero = UIEdgeInsets(top: 0, left: 0, bottom: 0, right: 0)

    nonisolated public init(top: CGFloat = 0, left: CGFloat = 0, bottom: CGFloat = 0, right: CGFloat = 0) {
        self.top = top
        self.left = left
        self.bottom = bottom
        self.right = right
    }
}

public extension EdgeInsets {
    nonisolated init(_ uiEdgeInsets: UIEdgeInsets) {
        self.init(
            top: uiEdgeInsets.top,
            leading: uiEdgeInsets.left,
            bottom: uiEdgeInsets.bottom,
            trailing: uiEdgeInsets.right
        )
    }
}

public struct UIRectCorner: OptionSet, Equatable, Hashable, Sendable {
    public let rawValue: UInt

    nonisolated public init(rawValue: UInt) {
        self.rawValue = rawValue
    }

    nonisolated public static let topLeft = UIRectCorner(rawValue: 1 << 0)
    nonisolated public static let topRight = UIRectCorner(rawValue: 1 << 1)
    nonisolated public static let bottomLeft = UIRectCorner(rawValue: 1 << 2)
    nonisolated public static let bottomRight = UIRectCorner(rawValue: 1 << 3)
    nonisolated public static let allCorners: UIRectCorner = [.topLeft, .topRight, .bottomLeft, .bottomRight]
}

// MARK: - UIFontMetrics & UIFont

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

    nonisolated public func scaledFont(for font: UIFont) -> UIFont {
        font
    }

    nonisolated public func scaledFont(for font: UIFont, maximumPointSize: CGFloat) -> UIFont {
        font.pointSize > maximumPointSize ? font.withSize(maximumPointSize) : font
    }
}

public final class UIFont: Equatable, Hashable, Sendable {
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

    public typealias TextStyle = UIFontMetrics.TextStyle

    public let fontName: String
    public let familyName: String
    public let pointSize: CGFloat
    public let fontWeight: Weight
    public let design: Font.Design
    public let isItalic: Bool

    nonisolated public init(
        fontName: String = ".SFUI-Regular",
        familyName: String = ".SFUI",
        pointSize: CGFloat,
        weight: Weight = .regular,
        design: Font.Design = .default,
        isItalic: Bool = false
    ) {
        self.fontName = fontName
        self.familyName = familyName
        self.pointSize = pointSize
        self.fontWeight = weight
        self.design = design
        self.isItalic = isItalic
    }

    nonisolated public convenience init?(name fontName: String, size fontSize: CGFloat) {
        guard !fontName.isEmpty, fontSize > 0 else { return nil }
        let lower = fontName.lowercased()
        let design: Font.Design = lower.contains("mono") || lower.contains("courier") || lower.contains("menlo")
            ? .monospaced
            : (lower.contains("serif") || lower.contains("georgia") || lower.contains("times") ? .serif : .default)
        let weight: Weight = lower.contains("bold") ? .bold : (lower.contains("semibold") ? .semibold : (lower.contains("medium") ? .medium : .regular))
        let italic = lower.contains("italic") || lower.contains("oblique")
        self.init(fontName: fontName, familyName: fontName, pointSize: fontSize, weight: weight, design: design, isItalic: italic)
    }

    nonisolated public static var systemFontSize: CGFloat { 17 }
    nonisolated public static var smallSystemFontSize: CGFloat { 12 }
    nonisolated public static var labelFontSize: CGFloat { 17 }
    nonisolated public static var buttonFontSize: CGFloat { 18 }

    nonisolated public static func systemFont(ofSize fontSize: CGFloat, weight: Weight = .regular) -> UIFont {
        UIFont(pointSize: fontSize, weight: weight)
    }

    nonisolated public static func boldSystemFont(ofSize fontSize: CGFloat) -> UIFont {
        UIFont(fontName: ".SFUI-Bold", pointSize: fontSize, weight: .bold)
    }

    nonisolated public static func italicSystemFont(ofSize fontSize: CGFloat) -> UIFont {
        UIFont(fontName: ".SFUI-Italic", pointSize: fontSize, weight: .regular, isItalic: true)
    }

    nonisolated public static func monospacedSystemFont(ofSize fontSize: CGFloat, weight: Weight = .regular) -> UIFont {
        UIFont(fontName: ".SFNSMono-Regular", familyName: "SF Mono", pointSize: fontSize, weight: weight, design: .monospaced)
    }

    nonisolated public static func monospacedDigitSystemFont(ofSize fontSize: CGFloat, weight: Weight = .regular) -> UIFont {
        UIFont(pointSize: fontSize, weight: weight, design: .default)
    }

    nonisolated public static func preferredFont(forTextStyle style: TextStyle) -> UIFont {
        let tepFont: Font
        switch style {
        case .largeTitle: tepFont = .largeTitle
        case .title1: tepFont = .title
        case .title2: tepFont = .title2
        case .title3: tepFont = .title3
        case .headline: tepFont = .headline
        case .subheadline: tepFont = .subheadline
        case .callout: tepFont = .callout
        case .footnote: tepFont = .footnote
        case .caption1: tepFont = .caption
        case .caption2: tepFont = .caption2
        default: tepFont = .body
        }
        return UIFont(pointSize: CGFloat(tepFont.pointSize), weight: tepFont.fontWeight == .bold ? .bold : (tepFont.fontWeight == .semibold ? .semibold : .regular))
    }

    nonisolated public func withSize(_ fontSize: CGFloat) -> UIFont {
        UIFont(fontName: fontName, familyName: familyName, pointSize: fontSize, weight: fontWeight, design: design, isItalic: isItalic)
    }

    nonisolated public static func == (lhs: UIFont, rhs: UIFont) -> Bool {
        lhs.fontName == rhs.fontName
            && lhs.pointSize == rhs.pointSize
            && lhs.fontWeight == rhs.fontWeight
            && lhs.design == rhs.design
            && lhs.isItalic == rhs.isItalic
    }

    nonisolated public func hash(into hasher: inout Hasher) {
        hasher.combine(fontName)
        hasher.combine(pointSize)
        hasher.combine(fontWeight)
        hasher.combine(design)
        hasher.combine(isItalic)
    }
}

public extension Font {
    nonisolated init(_ uiFont: UIFont) {
        self.init(
            style: nil,
            pointSize: Double(uiFont.pointSize),
            weight: uiFont.fontWeight.tepWeight,
            design: uiFont.design,
            isItalic: uiFont.isItalic
        )
    }
}

// MARK: - UIColor

public final class UIColor: Equatable, Hashable, Sendable {
    public let colorValue: ColorValue
    fileprivate let darkColorValue: ColorValue?

    nonisolated public init(colorValue: ColorValue, darkColorValue: ColorValue? = nil) {
        self.colorValue = colorValue
        self.darkColorValue = darkColorValue
    }

    nonisolated public init(dynamicProvider: (UITraitCollection) -> UIColor) {
        let light = dynamicProvider(UITraitCollection(userInterfaceStyle: .light)).colorValue
        let dark = dynamicProvider(UITraitCollection(userInterfaceStyle: .dark)).colorValue
        self.colorValue = light
        self.darkColorValue = dark == light ? nil : dark
    }

    nonisolated public func resolvedColor(with traitCollection: UITraitCollection) -> UIColor {
        if traitCollection.userInterfaceStyle == .dark, let darkColorValue {
            return UIColor(colorValue: darkColorValue)
        }
        return self
    }

    nonisolated public init(red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) {
        self.colorValue = .rgba(
            red: Double(red),
            green: Double(green),
            blue: Double(blue),
            opacity: Double(alpha)
        )
        self.darkColorValue = nil
    }

    nonisolated public init(white: CGFloat, alpha: CGFloat) {
        self.colorValue = .rgba(
            red: Double(white),
            green: Double(white),
            blue: Double(white),
            opacity: Double(alpha)
        )
        self.darkColorValue = nil
    }

    nonisolated public init(hue: CGFloat, saturation: CGFloat, brightness: CGFloat, alpha: CGFloat) {
        let h = ((Double(hue).truncatingRemainder(dividingBy: 1.0)) + 1.0).truncatingRemainder(dividingBy: 1.0)
        let s = min(max(Double(saturation), 0.0), 1.0)
        let v = min(max(Double(brightness), 0.0), 1.0)
        let i = Int(floor(h * 6.0))
        let f = h * 6.0 - Double(i)
        let p = v * (1.0 - s)
        let q = v * (1.0 - f * s)
        let t = v * (1.0 - (1.0 - f) * s)
        let (r, g, b): (Double, Double, Double)
        switch i % 6 {
        case 0: (r, g, b) = (v, t, p)
        case 1: (r, g, b) = (q, v, p)
        case 2: (r, g, b) = (p, v, t)
        case 3: (r, g, b) = (p, q, v)
        case 4: (r, g, b) = (t, p, v)
        default: (r, g, b) = (v, p, q)
        }
        self.colorValue = .rgba(red: r, green: g, blue: b, opacity: Double(alpha))
        self.darkColorValue = nil
    }

    nonisolated public init(_ color: Color) {
        self.colorValue = color.value.resolved(tint: nil, .light)
        self.darkColorValue = color.value.dark
    }

    nonisolated public func withAlphaComponent(_ alpha: CGFloat) -> UIColor {
        var next = colorValue
        next.opacity = Double(alpha)
        var nextDark = darkColorValue
        nextDark?.opacity = Double(alpha)
        return UIColor(colorValue: next, darkColorValue: nextDark)
    }

    @discardableResult
    nonisolated public func getRed(
        _ red: UnsafeMutablePointer<CGFloat>?,
        green: UnsafeMutablePointer<CGFloat>?,
        blue: UnsafeMutablePointer<CGFloat>?,
        alpha: UnsafeMutablePointer<CGFloat>?
    ) -> Bool {
        red?.pointee = CGFloat(colorValue.red)
        green?.pointee = CGFloat(colorValue.green)
        blue?.pointee = CGFloat(colorValue.blue)
        alpha?.pointee = CGFloat(colorValue.opacity)
        return true
    }

    @discardableResult
    nonisolated public func getWhite(
        _ white: UnsafeMutablePointer<CGFloat>?,
        alpha: UnsafeMutablePointer<CGFloat>?
    ) -> Bool {
        let luminance = 0.2126 * colorValue.red + 0.7152 * colorValue.green + 0.0722 * colorValue.blue
        white?.pointee = CGFloat(luminance)
        alpha?.pointee = CGFloat(colorValue.opacity)
        return true
    }

    nonisolated public static func == (lhs: UIColor, rhs: UIColor) -> Bool {
        lhs.colorValue == rhs.colorValue && lhs.darkColorValue == rhs.darkColorValue
    }

    nonisolated public func hash(into hasher: inout Hasher) {
        hasher.combine(colorValue)
        hasher.combine(darkColorValue)
    }

    // MARK: - Semantic UI Colors

    nonisolated public static let label = UIColor(colorValue: .primary)
    nonisolated public static let secondaryLabel = UIColor(colorValue: .secondary)
    nonisolated public static let tertiaryLabel = UIColor(colorValue: .tertiary)
    nonisolated public static let quaternaryLabel = UIColor(colorValue: ColorValue(semantic: .tertiary, opacity: 0.18))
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
    nonisolated public static let systemFill = UIColor(colorValue: ColorValue(semantic: .tertiaryBackground, red: 0.47, green: 0.47, blue: 0.50, opacity: 0.20))
    nonisolated public static let secondarySystemFill = UIColor(colorValue: ColorValue(semantic: .tertiaryBackground, red: 0.47, green: 0.47, blue: 0.50, opacity: 0.16))
    nonisolated public static let tertiarySystemFill = UIColor(colorValue: ColorValue(semantic: .tertiaryBackground, red: 0.46, green: 0.46, blue: 0.50, opacity: 0.12))
    nonisolated public static let quaternarySystemFill = UIColor(colorValue: ColorValue(semantic: .tertiaryBackground, red: 0.45, green: 0.45, blue: 0.50, opacity: 0.08))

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
    nonisolated public static let systemGray5 = UIColor(colorValue: ColorValue(semantic: .tertiaryBackground, red: 0.90, green: 0.90, blue: 0.92, opacity: 1.0))
    nonisolated public static let systemGray6 = UIColor(colorValue: ColorValue(semantic: .secondaryBackground, red: 0.95, green: 0.95, blue: 0.97, opacity: 1.0))
    nonisolated public static let tintColor = UIColor(colorValue: .accentColor)
}

public extension Color {
    nonisolated init(uiColor: UIColor) {
        self.init(uiColor.colorValue.inDarkTheme(uiColor.darkColorValue))
    }

    @_disfavoredOverload
    nonisolated init(_ uiColor: UIColor) {
        self.init(uiColor.colorValue.inDarkTheme(uiColor.darkColorValue))
    }
}

// MARK: - UIImage & Image(uiImage:)

public final class UIImage: Equatable, Hashable, @unchecked Sendable {
    public enum Orientation: Int, Equatable, Hashable, Sendable {
        case up = 0
        case down = 1
        case left = 2
        case right = 3
        case upMirrored = 4
        case downMirrored = 5
        case leftMirrored = 6
        case rightMirrored = 7
    }

    public enum RenderingMode: Int, Equatable, Hashable, Sendable {
        case automatic = 0
        case alwaysOriginal = 1
        case alwaysTemplate = 2
    }

    public let size: CGSize
    public let scale: CGFloat
    public let imageOrientation: Orientation
    public let renderingMode: RenderingMode
    public let cgImage: CGImage?
    public let systemName: String?
    public let assetName: String?
    internal let encodedData: Data?

    private init(
        size: CGSize,
        scale: CGFloat,
        orientation: Orientation = .up,
        renderingMode: RenderingMode = .automatic,
        cgImage: CGImage? = nil,
        systemName: String? = nil,
        assetName: String? = nil,
        encodedData: Data? = nil
    ) {
        self.size = size
        self.scale = max(scale, 1.0)
        self.imageOrientation = orientation
        self.renderingMode = renderingMode
        self.cgImage = cgImage
        self.systemName = systemName
        self.assetName = assetName
        self.encodedData = encodedData
    }

    nonisolated public convenience init() {
        self.init(size: .zero, scale: 1.0)
    }

    nonisolated public convenience init?(data: Data, scale: CGFloat = 1.0) {
        guard !data.isEmpty else { return nil }
        let effectiveScale = max(scale, 1.0)
        let dims = _tepParseImagePixelSize(from: data)
        let pointSize = dims.map { CGSize(width: CGFloat($0.width) / effectiveScale, height: CGFloat($0.height) / effectiveScale) } ?? .zero
        self.init(size: pointSize, scale: effectiveScale, encodedData: data)
    }

    nonisolated public convenience init?(contentsOfFile path: String) {
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: path)) else { return nil }
        self.init(data: data, scale: 1.0)
    }

    nonisolated public convenience init(cgImage: CGImage, scale: CGFloat = 1.0, orientation: Orientation = .up) {
        let effectiveScale = max(scale, 1.0)
        let pointSize = CGSize(
            width: CGFloat(cgImage.width) / effectiveScale,
            height: CGFloat(cgImage.height) / effectiveScale
        )
        let png = _tepEncodeCGImageToPNG(cgImage)
        self.init(
            size: pointSize,
            scale: effectiveScale,
            orientation: orientation,
            cgImage: cgImage,
            encodedData: png
        )
    }

    nonisolated public convenience init?(systemName: String) {
        guard !systemName.isEmpty else { return nil }
        self.init(size: CGSize(width: 24, height: 24), scale: 1.0, systemName: systemName)
    }

    nonisolated public convenience init?(
        named name: String,
        in bundle: Bundle? = nil,
        compatibleWith traitCollection: UITraitCollection? = nil
    ) {
        _ = traitCollection
        guard !name.isEmpty else { return nil }
        if let file = TepAssetCatalog.image(named: name, bundle: bundle)?.light, let data = try? Data(contentsOf: URL(fileURLWithPath: file.path)) {
            let pointSize = file.size.map { CGSize(width: $0.width, height: $0.height) } ?? .zero
            self.init(size: pointSize, scale: CGFloat(file.scale), assetName: name, encodedData: data)
        } else {
            self.init(size: .zero, scale: 1.0, assetName: name)
        }
    }

    nonisolated public func pngData() -> Data? {
        if let encodedData, !encodedData.isEmpty {
            return encodedData
        }
        if let cgImage {
            return _tepEncodeCGImageToPNG(cgImage)
        }
        return nil
    }

    nonisolated public func jpegData(compressionQuality: CGFloat) -> Data? {
        _ = compressionQuality
        return encodedData
    }

    nonisolated public func withRenderingMode(_ renderingMode: RenderingMode) -> UIImage {
        UIImage(
            size: size,
            scale: scale,
            orientation: imageOrientation,
            renderingMode: renderingMode,
            cgImage: cgImage,
            systemName: systemName,
            assetName: assetName,
            encodedData: encodedData
        )
    }

    nonisolated public func withTintColor(_ color: UIColor, renderingMode: RenderingMode = .automatic) -> UIImage {
        _ = color
        return withRenderingMode(renderingMode)
    }

    nonisolated public static func == (lhs: UIImage, rhs: UIImage) -> Bool {
        lhs.size == rhs.size
            && lhs.scale == rhs.scale
            && lhs.systemName == rhs.systemName
            && lhs.assetName == rhs.assetName
            && lhs.encodedData == rhs.encodedData
    }

    nonisolated public func hash(into hasher: inout Hasher) {
        hasher.combine(Double(size.width))
        hasher.combine(Double(size.height))
        hasher.combine(Double(scale))
        hasher.combine(systemName)
        hasher.combine(assetName)
        hasher.combine(encodedData?.count ?? 0)
    }
}

public extension Image {
    nonisolated init(uiImage: UIImage) {
        if let systemName = uiImage.systemName {
            self.init(systemName: systemName)
        } else if let data = uiImage.pngData(), !data.isEmpty {
            self.init(data: data, scale: uiImage.scale)
        } else if let assetName = uiImage.assetName {
            self.init(assetName)
        } else {
            self.init(data: Data(), scale: uiImage.scale)
        }
    }
}

// MARK: - UIBezierPath & Path(_ uiBezierPath:)

public final class UIBezierPath: Equatable, Hashable {
    public var path: Path
    public var lineWidth: CGFloat = 1.0
    public var usesEvenOddFillRule: Bool = false

    nonisolated public init() {
        self.path = Path()
    }

    nonisolated public init(rect: CGRect) {
        self.path = Path(rect)
    }

    nonisolated public init(ovalIn rect: CGRect) {
        self.path = Path(ellipseIn: rect)
    }

    nonisolated public init(roundedRect rect: CGRect, cornerRadius: CGFloat) {
        self.path = Path(roundedRect: rect, cornerRadius: cornerRadius)
    }

    nonisolated public init(
        roundedRect rect: CGRect,
        byRoundingCorners corners: UIRectCorner,
        cornerRadii: CGSize
    ) {
        if corners.isEmpty {
            self.path = Path(rect)
        } else {
            let radius = (cornerRadii.width + cornerRadii.height) / 2.0
            self.path = Path(roundedRect: rect, cornerRadius: radius)
        }
    }

    nonisolated public var isEmpty: Bool { path.isEmpty }
    nonisolated public var bounds: CGRect { path.boundingRect }

    nonisolated public func move(to point: CGPoint) {
        path.move(to: point)
    }

    nonisolated public func addLine(to point: CGPoint) {
        path.addLine(to: point)
    }

    nonisolated public func addQuadCurve(to endPoint: CGPoint, controlPoint: CGPoint) {
        path.addQuadCurve(to: endPoint, control: controlPoint)
    }

    nonisolated public func addCurve(to endPoint: CGPoint, controlPoint1: CGPoint, controlPoint2: CGPoint) {
        path.addCurve(to: endPoint, control1: controlPoint1, control2: controlPoint2)
    }

    nonisolated public func addArc(
        withCenter center: CGPoint,
        radius: CGFloat,
        startAngle: CGFloat,
        endAngle: CGFloat,
        clockwise: Bool
    ) {
        // Unlike SwiftUI's, UIKit's "clockwise" is as seen on screen.
        path.appendArc(
            center: LayoutPoint(x: Double(center.x), y: Double(center.y)), radius: Double(radius),
            start: Double(startAngle), end: Double(endAngle), turnsRight: clockwise
        )
    }

    nonisolated public func close() {
        path.closeSubpath()
    }

    nonisolated public func removeAllPoints() {
        path = Path()
    }

    nonisolated public func append(_ bezierPath: UIBezierPath) {
        path.addPath(bezierPath.path)
    }

    nonisolated public static func == (lhs: UIBezierPath, rhs: UIBezierPath) -> Bool {
        lhs.path == rhs.path && lhs.lineWidth == rhs.lineWidth
    }

    nonisolated public func hash(into hasher: inout Hasher) {
        hasher.combine(path)
        hasher.combine(Double(lineWidth))
    }
}

public extension Path {
    nonisolated init(_ uiBezierPath: UIBezierPath) {
        self = uiBezierPath.path
    }
}

// MARK: - UIFeedbackGenerator Family

@MainActor @preconcurrency
open class UIFeedbackGenerator {
    public init() {}
    open func prepare() {}
}

@MainActor @preconcurrency
public final class UIImpactFeedbackGenerator: UIFeedbackGenerator {
    public enum FeedbackStyle: Int, Equatable, Hashable, Sendable {
        case light = 0
        case medium = 1
        case heavy = 2
        case soft = 3
        case rigid = 4

        var tepStyle: TepHapticEvent.ImpactStyle {
            switch self {
            case .light: return .light
            case .medium: return .medium
            case .heavy: return .heavy
            case .soft: return .soft
            case .rigid: return .rigid
            }
        }
    }

    public let style: FeedbackStyle

    public init(style: FeedbackStyle = .medium) {
        self.style = style
        super.init()
    }

    public func impactOccurred() {
        TepPlatformHaptics.trigger(.impact(style: style.tepStyle, intensity: 1.0))
    }

    public func impactOccurred(intensity: CGFloat) {
        TepPlatformHaptics.trigger(.impact(style: style.tepStyle, intensity: Double(intensity)))
    }
}

@MainActor @preconcurrency
public final class UINotificationFeedbackGenerator: UIFeedbackGenerator {
    public enum FeedbackType: Int, Equatable, Hashable, Sendable {
        case success = 0
        case warning = 1
        case error = 2

        var tepKind: TepHapticEvent.NotificationKind {
            switch self {
            case .success: return .success
            case .warning: return .warning
            case .error: return .error
            }
        }
    }

    public override init() {
        super.init()
    }

    public func notificationOccurred(_ notificationType: FeedbackType) {
        TepPlatformHaptics.trigger(.notification(notificationType.tepKind))
    }
}

@MainActor @preconcurrency
public final class UISelectionFeedbackGenerator: UIFeedbackGenerator {
    public override init() {
        super.init()
    }

    public func selectionChanged() {
        TepPlatformHaptics.trigger(.selection)
    }
}

// MARK: - UIAccessibility

@MainActor
public enum UIAccessibility {
    public struct Notification: RawRepresentable, Equatable, Hashable, Sendable {
        public let rawValue: UInt32
        nonisolated public init(rawValue: UInt32) { self.rawValue = rawValue }

        nonisolated public static let screenChanged = Notification(rawValue: 1)
        nonisolated public static let layoutChanged = Notification(rawValue: 2)
        nonisolated public static let announcement = Notification(rawValue: 3)
        nonisolated public static let pageScrolled = Notification(rawValue: 4)
    }

    public static var isVoiceOverRunning: Bool = false
    public static var isReduceMotionEnabled: Bool = false
    public static var isReduceTransparencyEnabled: Bool = false
    public static var isInvertColorsEnabled: Bool = false
    public static var isDarkerSystemColorsEnabled: Bool = false
    public static var shouldDifferentiateWithoutColor: Bool = false
    public static var isBoldTextEnabled: Bool = false
    public static var isSwitchControlRunning: Bool = false

    /// Optional hook invoked by `UIAccessibility.post(notification:argument:)`.
    public static var onPost: (@MainActor (Notification, Any?) -> Void)?

    public static func post(notification: Notification, argument: Any?) {
        onPost?(notification, argument)
    }
}

// MARK: - UIApplication

@MainActor @preconcurrency
public final class UIApplication {
    public struct OpenExternalURLOptionsKey: RawRepresentable, Equatable, Hashable, Sendable {
        public let rawValue: String
        nonisolated public init(rawValue: String) { self.rawValue = rawValue }
        nonisolated public static let universalLinksOnly = OpenExternalURLOptionsKey(rawValue: "universalLinksOnly")
    }

    public static let shared = UIApplication()
    public static let openSettingsURLString = "app-settings:"

    /// Optional platform URL opener hook (overrides `TepPlatformURLOpener.handler` when set).
    public var urlOpener: (@MainActor (URL) -> Bool)?
    public var delegate: (any UIApplicationDelegate)?
    /// Keeps the screen on while the app shows.
    public var isIdleTimerDisabled: Bool {
        get { TepPlatformScreen.isIdleTimerDisabled }
        set { TepPlatformScreen.isIdleTimerDisabled = newValue }
    }
    public var applicationIconBadgeNumber: Int = 0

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
        let opened = urlOpener?(url) ?? TepPlatformURLOpener.open(url)
        completion?(opened)
    }

    @discardableResult
    public func open(_ url: URL, options: [OpenExternalURLOptionsKey: Any] = [:]) async -> Bool {
        _ = options
        return urlOpener?(url) ?? TepPlatformURLOpener.open(url)
    }
}

// MARK: - UIPasteboard (Synced with TepCore InMemoryClipboard)

/// Lightweight cross-platform `UIPasteboard` shim (exposed through `TepCore` without creating
/// a `UIKit` module so `#if canImport(UIKit)` remains `false` on non-Apple targets).
@MainActor @preconcurrency
public final class UIPasteboard {
    public static let general = UIPasteboard()

    /// Optional native clipboard bridge hook invoked when `string` is written.
    public var onWriteString: (@MainActor (String?) -> Void)?
    /// Optional native clipboard bridge hook invoked when `string` is read.
    public var onReadString: (@MainActor () -> String?)?
    /// Writes a text that stays on this device and out of the clipboard's history. Without this hook it is written as any other.
    public var onWriteLocalString: (@MainActor (String) -> Void)?
    /// Tells whether there is text without reading it, where the system tells people of each read.
    public var onCheckString: (@MainActor () -> Bool)?
    /// The same for the contents of an image file, which is written together with a text.
    public var onWriteImage: (@MainActor (Data, String?) -> Void)?
    public var onReadImage: (@MainActor () -> Data?)?
    public var onCheckImage: (@MainActor () -> Bool)?

    private var storedURL: URL?
    private var typedValues: [String: Any] = [:]
    /// Has the host take away what was just copied at this time, if nothing else was copied since. Without this
    /// hook the text is read and compared, which a host that tells people of each read shouldn't do.
    public var onExpire: (@MainActor (Date) -> Void)?
    private var expiry: Task<Void, Never>?

    init() {}

    public struct OptionsKey: RawRepresentable, Hashable, Sendable {
        public let rawValue: String
        nonisolated public init(rawValue: String) { self.rawValue = rawValue }
        /// A `Date` from which on a text is no longer there, if it is still what was copied last.
        nonisolated public static let expirationDate = OptionsKey(rawValue: "expirationDate")
        /// `true` keeps a text from the person's other devices.
        nonisolated public static let localOnly = OptionsKey(rawValue: "localOnly")
    }

    /// Replaces what is there with the first of these items. The options are for texts.
    public func setItems(_ items: [[String: Any]], options: [OptionsKey: Any] = [:]) {
        typedValues = [:]
        guard let item = items.first, let text = item.values.lazy.compactMap({ $0 as? String }).first else {
            string = nil
            for (type, value) in items.first ?? [:] { setValue(value, forPasteboardType: type) }
            return
        }
        if options[.localOnly] as? Bool == true, let onWriteLocalString {
            expiry?.cancel()
            InMemoryClipboard.shared.setString(text)
            onWriteLocalString(text)
        } else {
            string = text
        }
        guard let date = options[.expirationDate] as? Date else { return }
        if let onExpire { return onExpire(date) }
        expiry = Task { [weak self] in
            try? await Task.sleep(for: .seconds(max(0, date.timeIntervalSinceNow)))
            guard !Task.isCancelled, let self, string == text else { return }
            string = nil
        }
    }

    public var string: String? {
        get {
            if let onReadString { return onReadString() }
            return InMemoryClipboard.shared.getString()
        }
        set {
            expiry?.cancel()
            InMemoryClipboard.shared.setString(newValue ?? "")
            onWriteString?(newValue)
        }
    }

    func setImage(_ data: Data, text: String?) {
        expiry?.cancel()
        InMemoryClipboard.shared.setImage(data, text: text)
        if let onWriteImage { onWriteImage(data, text) } else { onWriteString?(text) }
    }

    var imageData: Data? {
        if let onReadImage { return onReadImage() }
        // A host that knows of text only: the image is there for as long as its text is.
        if let onReadString, (onReadString() ?? "") != (InMemoryClipboard.shared.getString() ?? "") { return nil }
        return InMemoryClipboard.shared.getImage()
    }

    public var image: UIImage? {
        get { imageData.flatMap { UIImage(data: $0) } }
        set {
            if let data = newValue?.pngData() { setImage(data, text: nil) } else { string = nil }
        }
    }

    public var images: [UIImage]? {
        get { image.map { [$0] } }
        set { image = newValue?.first }
    }

    public var hasImages: Bool { onCheckImage?() ?? (imageData != nil) }

    public var strings: [String]? {
        get {
            guard let value = string, !value.isEmpty else { return nil }
            return [value]
        }
        set { string = newValue?.first }
    }

    public var url: URL? {
        get {
            let text = string
            // Another app may have copied something since.
            if let storedURL, storedURL.absoluteString == text { return storedURL }
            return text.flatMap(URL.init(string:))
        }
        set {
            storedURL = newValue
            string = newValue?.absoluteString
        }
    }

    public var hasStrings: Bool {
        if let onCheckString { return onCheckString() }
        guard let s = string else { return false }
        return !s.isEmpty
    }

    public func setValue(_ value: Any, forPasteboardType pasteboardType: String) {
        typedValues[pasteboardType] = value
        if let str = value as? String {
            self.string = str
        } else if let u = value as? URL {
            self.url = u
        } else if let image = value as? UIImage {
            self.image = image
        } else if let data = value as? Data, _imageType(of: data) != nil {
            setImage(data, text: nil)
        } else if let data = value as? Data, let str = String(data: data, encoding: .utf8) {
            self.string = str
        }
    }

    public func value(forPasteboardType pasteboardType: String) -> Any? {
        typedValues[pasteboardType] ?? string
    }

    public func setData(_ data: Data, forPasteboardType pasteboardType: String) {
        typedValues[pasteboardType] = data
        if _imageType(of: data) != nil {
            setImage(data, text: nil)
        } else if let str = String(data: data, encoding: .utf8) {
            self.string = str
        }
    }

    public func data(forPasteboardType pasteboardType: String) -> Data? {
        if let data = typedValues[pasteboardType] as? Data {
            return data
        }
        if UTType(pasteboardType)?.conforms(to: .image) == true { return imageData }
        return string?.data(using: .utf8)
    }
}

#endif
