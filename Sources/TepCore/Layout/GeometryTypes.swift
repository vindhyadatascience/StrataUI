// Core SwiftUI-compatible geometry, alignment, typography, and color value types.
import Foundation

public struct ProposedViewSize: Equatable, Hashable, Sendable {
    public var width: CGFloat?
    public var height: CGFloat?

    public static let zero = ProposedViewSize(width: 0, height: 0)
    public static let unspecified = ProposedViewSize(width: nil, height: nil)
    public static let infinity = ProposedViewSize(width: .infinity, height: .infinity)

    public init(width: CGFloat? = nil, height: CGFloat? = nil) {
        self.width = width
        self.height = height
    }

    public init(_ size: CGSize) {
        self.width = size.width
        self.height = size.height
    }

    public init(_ size: LayoutSize) {
        self.width = CGFloat(size.width)
        self.height = CGFloat(size.height)
    }

    public func replacingUnspecifiedDimensions(by defaultSize: CGSize = CGSize(width: 10, height: 10)) -> CGSize {
        CGSize(
            width: width ?? defaultSize.width,
            height: height ?? defaultSize.height
        )
    }

    internal func replacingUnspecifiedDimensions(by defaultSize: LayoutSize) -> LayoutSize {
        LayoutSize(
            width: width.map(Double.init) ?? defaultSize.width,
            height: height.map(Double.init) ?? defaultSize.height
        )
    }
}

public struct LayoutSize: Equatable, Hashable, Sendable, Codable {
    public var width: Double
    public var height: Double

    public static let zero = LayoutSize(width: 0, height: 0)

    public init(width: Double, height: Double) {
        self.width = width
        self.height = height
    }
}

public struct LayoutPoint: Equatable, Hashable, Sendable, Codable {
    public var x: Double
    public var y: Double

    public static let zero = LayoutPoint(x: 0, y: 0)

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }
}

public struct LayoutRect: Equatable, Hashable, Sendable, Codable {
    public var origin: LayoutPoint
    public var size: LayoutSize

    public static let zero = LayoutRect(origin: .zero, size: .zero)

    public init(origin: LayoutPoint, size: LayoutSize) {
        self.origin = origin
        self.size = size
    }

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.origin = LayoutPoint(x: x, y: y)
        self.size = LayoutSize(width: width, height: height)
    }

    public var minX: Double { origin.x }
    public var minY: Double { origin.y }
    public var maxX: Double { origin.x + size.width }
    public var maxY: Double { origin.y + size.height }
}

public struct UnitPoint: Equatable, Hashable, Sendable {
    public var x: Double
    public var y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }

    public static let zero = UnitPoint(x: 0, y: 0)
    public static let center = UnitPoint(x: 0.5, y: 0.5)
    public static let leading = UnitPoint(x: 0, y: 0.5)
    public static let trailing = UnitPoint(x: 1, y: 0.5)
    public static let top = UnitPoint(x: 0.5, y: 0)
    public static let bottom = UnitPoint(x: 0.5, y: 1)
    public static let topLeading = UnitPoint(x: 0, y: 0)
    public static let topTrailing = UnitPoint(x: 1, y: 0)
    public static let bottomLeading = UnitPoint(x: 0, y: 1)
    public static let bottomTrailing = UnitPoint(x: 1, y: 1)
}

public enum Axis: String, Equatable, Hashable, Sendable {
    case horizontal
    case vertical

    public struct Set: OptionSet, Equatable, Hashable, Sendable {
        public let rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }

        public static let horizontal = Axis.Set(rawValue: 1 << 0)
        public static let vertical = Axis.Set(rawValue: 1 << 1)
    }
}

public enum Edge: Int8, CaseIterable, Equatable, Hashable, Sendable {
    case top = 0
    case leading = 1
    case bottom = 2
    case trailing = 3

    public struct Set: OptionSet, Equatable, Hashable, Sendable {
        public let rawValue: Int8
        public init(rawValue: Int8) { self.rawValue = rawValue }

        public static let top = Edge.Set(rawValue: 1 << 0)
        public static let leading = Edge.Set(rawValue: 1 << 1)
        public static let bottom = Edge.Set(rawValue: 1 << 2)
        public static let trailing = Edge.Set(rawValue: 1 << 3)
        public static let horizontal: Edge.Set = [.leading, .trailing]
        public static let vertical: Edge.Set = [.top, .bottom]
        public static let all: Edge.Set = [.top, .leading, .bottom, .trailing]
    }
}

public struct EdgeInsets: Equatable, Hashable, Sendable {
    public var top: CGFloat
    public var leading: CGFloat
    public var bottom: CGFloat
    public var trailing: CGFloat

    public static let zero = EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0)

    public init(top: CGFloat = 0, leading: CGFloat = 0, bottom: CGFloat = 0, trailing: CGFloat = 0) {
        self.top = top
        self.leading = leading
        self.bottom = bottom
        self.trailing = trailing
    }

    public init(edges: Edge.Set, length: CGFloat) {
        self.top = edges.contains(.top) ? length : 0
        self.leading = edges.contains(.leading) ? length : 0
        self.bottom = edges.contains(.bottom) ? length : 0
        self.trailing = edges.contains(.trailing) ? length : 0
    }
}

public struct HorizontalAlignment: Equatable, Hashable, Sendable {
    /// Those that hosts know.
    package enum Kind: String, Sendable {
        case leading
        case center
        case trailing
        case listRowSeparatorLeading
        case listRowSeparatorTrailing
    }

    private enum Guide: Hashable, Sendable {
        case known(Kind)
        case custom(ObjectIdentifier)
    }

    private let guide: Guide
    /// For an alignment of the app's, the one that its default is nearest to.
    package let kind: Kind
    private let customValue: (@Sendable (ViewDimensions) -> CGFloat)?

    private init(_ kind: Kind) { (guide, self.kind, customValue) = (.known(kind), kind, nil) }

    /// An alignment by a guide that the app declares.
    public init(_ id: any AlignmentID.Type) {
        nonisolated(unsafe) let id = id
        let share = id.defaultValue(in: ViewDimensions(width: 100, height: 100)) / 100
        guide = .custom(ObjectIdentifier(id))
        kind = share < 0.25 ? .leading : share > 0.75 ? .trailing : .center
        customValue = { id.defaultValue(in: $0) }
    }

    public var rawValue: String { kind.rawValue }
    package var isCustom: Bool { customValue != nil }

    func value(in dimensions: ViewDimensions) -> CGFloat {
        if let customValue { return customValue(dimensions) }
        return switch kind {
        case .leading, .listRowSeparatorLeading: 0
        case .center: dimensions.width / 2
        case .trailing, .listRowSeparatorTrailing: dimensions.width
        }
    }

    public static func == (a: Self, b: Self) -> Bool { a.guide == b.guide }
    public func hash(into hasher: inout Hasher) { hasher.combine(guide) }

    public static let leading = HorizontalAlignment(.leading)
    public static let center = HorizontalAlignment(.center)
    public static let trailing = HorizontalAlignment(.trailing)
    public static let listRowSeparatorLeading = HorizontalAlignment(.listRowSeparatorLeading)
    public static let listRowSeparatorTrailing = HorizontalAlignment(.listRowSeparatorTrailing)
}

public enum TextAlignment: String, Equatable, Hashable, Sendable {
    case leading
    case center
    case trailing
}

public struct VerticalAlignment: Equatable, Hashable, Sendable {
    /// Those that hosts know.
    package enum Kind: String, Sendable {
        case top
        case center
        case bottom
        case firstTextBaseline
        case lastTextBaseline
    }

    private enum Guide: Hashable, Sendable {
        case known(Kind)
        case custom(ObjectIdentifier)
    }

    private let guide: Guide
    /// For an alignment of the app's, the one that its default is nearest to.
    package let kind: Kind
    private let customValue: (@Sendable (ViewDimensions) -> CGFloat)?

    private init(_ kind: Kind) { (guide, self.kind, customValue) = (.known(kind), kind, nil) }

    /// An alignment by a guide that the app declares.
    public init(_ id: any AlignmentID.Type) {
        nonisolated(unsafe) let id = id
        let share = id.defaultValue(in: ViewDimensions(width: 100, height: 100)) / 100
        guide = .custom(ObjectIdentifier(id))
        kind = share < 0.25 ? .top : share > 0.75 ? .bottom : .center
        customValue = { id.defaultValue(in: $0) }
    }

    public var rawValue: String { kind.rawValue }
    package var isCustom: Bool { customValue != nil }

    func value(in dimensions: ViewDimensions) -> CGFloat {
        if let customValue { return customValue(dimensions) }
        return switch kind {
        case .top: 0
        case .center: dimensions.height / 2
        case .bottom, .firstTextBaseline, .lastTextBaseline: dimensions.height
        }
    }

    public static func == (a: Self, b: Self) -> Bool { a.guide == b.guide }
    public func hash(into hasher: inout Hasher) { hasher.combine(guide) }

    public static let top = VerticalAlignment(.top)
    public static let center = VerticalAlignment(.center)
    public static let bottom = VerticalAlignment(.bottom)
    public static let firstTextBaseline = VerticalAlignment(.firstTextBaseline)
    public static let lastTextBaseline = VerticalAlignment(.lastTextBaseline)
}

public struct Alignment: Equatable, Hashable, Sendable {
    public var horizontal: HorizontalAlignment
    public var vertical: VerticalAlignment

    public init(horizontal: HorizontalAlignment, vertical: VerticalAlignment) {
        self.horizontal = horizontal
        self.vertical = vertical
    }

    package var isCustom: Bool { horizontal.isCustom || vertical.isCustom }

    public static let topLeading = Alignment(horizontal: .leading, vertical: .top)
    public static let top = Alignment(horizontal: .center, vertical: .top)
    public static let topTrailing = Alignment(horizontal: .trailing, vertical: .top)
    public static let leading = Alignment(horizontal: .leading, vertical: .center)
    public static let center = Alignment(horizontal: .center, vertical: .center)
    public static let trailing = Alignment(horizontal: .trailing, vertical: .center)
    public static let bottomLeading = Alignment(horizontal: .leading, vertical: .bottom)
    public static let bottom = Alignment(horizontal: .center, vertical: .bottom)
    public static let bottomTrailing = Alignment(horizontal: .trailing, vertical: .bottom)
}

public struct FrameConstraints: Equatable, Hashable, Sendable {
    public var width: Double?
    public var height: Double?
    public var minWidth: Double?
    public var idealWidth: Double?
    public var maxWidth: Double?
    public var minHeight: Double?
    public var idealHeight: Double?
    public var maxHeight: Double?
    public var alignment: Alignment

    public init(
        width: Double? = nil,
        height: Double? = nil,
        minWidth: Double? = nil,
        idealWidth: Double? = nil,
        maxWidth: Double? = nil,
        minHeight: Double? = nil,
        idealHeight: Double? = nil,
        maxHeight: Double? = nil,
        alignment: Alignment = .center
    ) {
        self.width = width
        self.height = height
        self.minWidth = minWidth
        self.idealWidth = idealWidth
        self.maxWidth = maxWidth
        self.minHeight = minHeight
        self.idealHeight = idealHeight
        self.maxHeight = maxHeight
        self.alignment = alignment
    }
}

public struct Font: Equatable, Hashable, Sendable {
    public enum TextStyle: String, Equatable, Hashable, Sendable, CaseIterable {
        case largeTitle
        case title
        case title2
        case title3
        case headline
        case subheadline
        case body
        case callout
        case footnote
        case caption
        case caption2
    }

    public enum Weight: String, Equatable, Hashable, Sendable {
        case ultraLight, thin, light, regular, medium, semibold, bold, heavy, black
    }

    public enum Design: String, Equatable, Hashable, Sendable {
        case `default`, serif, rounded, monospaced
    }

    public enum Leading: String, Equatable, Hashable, Sendable {
        case standard, tight, loose
    }

    public var style: TextStyle?
    public var pointSize: Double
    public var fontWeight: Weight
    public var design: Design
    public var isItalic: Bool
    package var fontWidth: Width?
    /// Digits of equal width. Views show it as their own `isMonospacedDigit`.
    var hasMonospacedDigits = false

    public init(
        style: TextStyle? = nil,
        pointSize: Double,
        weight: Weight = .regular,
        design: Design = .default,
        isItalic: Bool = false
    ) {
        self.style = style
        self.pointSize = pointSize
        self.fontWeight = weight
        self.design = design
        self.isItalic = isItalic
    }

    public static let largeTitle = Font(style: .largeTitle, pointSize: 34, weight: .bold)
    public static let title = Font(style: .title, pointSize: 28, weight: .semibold)
    public static let title2 = Font(style: .title2, pointSize: 22, weight: .semibold)
    public static let title3 = Font(style: .title3, pointSize: 20, weight: .medium)
    public static let headline = Font(style: .headline, pointSize: 17, weight: .semibold)
    public static let subheadline = Font(style: .subheadline, pointSize: 15, weight: .regular)
    public static let body = Font(style: .body, pointSize: 14, weight: .regular)
    public static let callout = Font(style: .callout, pointSize: 13, weight: .regular)
    public static let footnote = Font(style: .footnote, pointSize: 12, weight: .regular)
    public static let caption = Font(style: .caption, pointSize: 11, weight: .regular)
    public static let caption2 = Font(style: .caption2, pointSize: 10, weight: .regular)

    public static func system(size: CGFloat, weight: Weight = .regular, design: Design = .default) -> Font {
        Font(style: nil, pointSize: Double(size), weight: weight, design: design)
    }

    public static func system(_ style: TextStyle, design: Design = .default, weight: Weight? = nil) -> Font {
        let base: Font
        switch style {
        case .largeTitle: base = .largeTitle
        case .title: base = .title
        case .title2: base = .title2
        case .title3: base = .title3
        case .headline: base = .headline
        case .subheadline: base = .subheadline
        case .body: base = .body
        case .callout: base = .callout
        case .footnote: base = .footnote
        case .caption: base = .caption
        case .caption2: base = .caption2
        }
        return Font(
            style: style,
            pointSize: base.pointSize,
            weight: weight ?? base.fontWeight,
            design: design
        )
    }

    public static func custom(_ name: String, size: CGFloat) -> Font {
        _ = name
        return Font(style: nil, pointSize: Double(size), weight: .regular, design: .default)
    }

    public static func custom(_ name: String, size: CGFloat, relativeTo textStyle: TextStyle) -> Font {
        _ = name
        return Font(style: textStyle, pointSize: Double(size), weight: .regular, design: .default)
    }

    public func weight(_ weight: Weight) -> Font {
        var copy = self
        copy.fontWeight = weight
        return copy
    }

    public func bold() -> Font {
        var copy = self
        copy.fontWeight = .bold
        return copy
    }

    public func italic() -> Font {
        var copy = self
        copy.isItalic = true
        return copy
    }

    public func monospaced() -> Font {
        var copy = self
        copy.design = .monospaced
        return copy
    }

    /// Keeps the font, and gives its digits the same width.
    public func monospacedDigit() -> Font {
        var copy = self
        copy.hasMonospacedDigits = true
        return copy
    }

    public func leading(_ leading: Leading) -> Font {
        _ = leading
        return self
    }
}

public struct ColorValue: Equatable, Hashable, Sendable, Codable {
    public enum Semantic: String, Equatable, Hashable, Sendable, Codable {
        case primary
        case secondary
        case tertiary
        case accent
        case clear
        case red
        case green
        case blue
        case orange
        case yellow
        case purple
        case teal
        case indigo
        case mint
        case cyan
        case pink
        case brown
        case gray
        case white
        case black
        case custom
        // Theme-dependent styles: backends with a system theme map these to its own colors
        // (the RGB is the light-theme fallback).
        case background
        case secondaryBackground
        case tertiaryBackground
        case material
        case separator
    }

    public var semantic: Semantic
    public var red: Double
    public var green: Double
    public var blue: Double
    public var opacity: Double {
        didSet {
            guard let dark, oldValue != 0 else { return }
            self.dark = dark.with(opacity: dark.opacity * opacity / oldValue)
        }
    }
    /// Whether it stands for the tint of where it is used, which isn't known before that. Hosts never see it.
    var isTint = false
    /// 1 to 5 if it stands for `.primary` to `.quinary` of the styles around where it is used, which aren't known before
    /// that either. Of a `Text`'s own style it is below 0: that one is of the first style only, as in SwiftUI.
    var level: Int8 = 0
    /// What it is in a dark theme, if that is another color. Hosts never see it either.
    private var darkOne: [ColorValue] = []

    var dark: ColorValue? {
        get { darkOne.first }
        set { darkOne = newValue.map { [$0] } ?? [] }
    }

    /// Itself with another color for a dark theme.
    func inDarkTheme(_ dark: ColorValue?) -> ColorValue {
        var color = self
        color.dark = dark == self ? nil : dark
        return color
    }

    /// What `mix` makes of two colors, for each theme.
    static func mixing(_ a: ColorValue, _ b: ColorValue, _ mix: (ColorValue, ColorValue) -> ColorValue) -> ColorValue {
        let light = mix(a, b)
        return a.dark == nil && b.dark == nil ? light : light.inDarkTheme(mix(a.dark ?? a, b.dark ?? b))
    }

    private func with(opacity: Double) -> ColorValue {
        var color = self
        color.opacity = opacity
        return color
    }

    /// Whether the real color depends on where it is used.
    var needsPlace: Bool { isTint || level != 0 || !darkOne.isEmpty }

    /// The real color where the tint, the theme and the levels of the style around are these.
    func resolved(tint: ColorValue?, _ scheme: ColorScheme, levels: [ColorValue] = []) -> ColorValue {
        guard needsPlace else { return self }
        if level != 0 { return leveled(levels).resolved(tint: tint, scheme) }
        var color = tinted(tint)
        if let dark = color.dark {
            if scheme == .dark { return dark.resolved(tint: tint, scheme) }
            color.dark = nil
        }
        return color
    }

    /// Itself, or the one of `levels` that it stands for. One style has the others as weaker ones of itself.
    func leveled(_ levels: [ColorValue]) -> ColorValue {
        guard level != 0 else { return self }
        var plain = self
        plain.level = 0
        guard let first = levels.first else { return plain }
        let index = Int(abs(level)) - 1, whole = HierarchicalShapeStyle.color(ofLevel: index + 1).opacity
        let isOfFirst = levels.count == 1 || level < 0
        var color = isOfFirst ? first : levels[min(index, levels.count - 1)]
        color.opacity *= opacity / whole * (isOfFirst ? [1, 0.5, 0.25, 0.18, 0.18][index] : 1)
        return color
    }

    /// The levels where this is the style: those around it if it is one of them or a label color.
    func levels(in outer: [ColorValue]) -> [ColorValue] {
        if level != 0 { return outer }
        return [.primary, .secondary, .tertiary].contains(self) ? [] : [self]
    }

    private enum CodingKeys: String, CodingKey { case semantic, red, green, blue, opacity }

    static let tint: ColorValue = {
        var color = accentColor
        color.isTint = true
        return color
    }()

    /// Itself, or `tint` if it stands for that.
    func tinted(_ tint: ColorValue?) -> ColorValue {
        guard isTint else { return self }
        var color = tint ?? .accentColor
        color.isTint = false
        color.opacity *= opacity
        return color
    }

    public init(semantic: Semantic, red: Double = 0, green: Double = 0, blue: Double = 0, opacity: Double = 1) {
        self.semantic = semantic
        self.red = red
        self.green = green
        self.blue = blue
        self.opacity = opacity
    }

    public static let primary = ColorValue(semantic: .primary)
    public static let secondary = ColorValue(semantic: .secondary, opacity: 0.7)
    public static let tertiary = ColorValue(semantic: .tertiary, opacity: 0.45)
    public static let accentColor = ColorValue(semantic: .accent, red: 0.0, green: 0.478, blue: 1.0)
    public static let clear = ColorValue(semantic: .clear, opacity: 0)
    public static let red = ColorValue(semantic: .red, red: 0.9, green: 0.2, blue: 0.2)
    public static let green = ColorValue(semantic: .green, red: 0.2, green: 0.75, blue: 0.35)
    public static let blue = ColorValue(semantic: .blue, red: 0.1, green: 0.45, blue: 0.95)
    public static let orange = ColorValue(semantic: .orange, red: 0.95, green: 0.55, blue: 0.1)
    public static let yellow = ColorValue(semantic: .yellow, red: 0.95, green: 0.8, blue: 0.1)
    public static let purple = ColorValue(semantic: .purple, red: 0.6, green: 0.3, blue: 0.85)
    public static let teal = ColorValue(semantic: .teal, red: 0.19, green: 0.69, blue: 0.78)
    public static let indigo = ColorValue(semantic: .indigo, red: 0.35, green: 0.34, blue: 0.84)
    public static let mint = ColorValue(semantic: .mint, red: 0.0, green: 0.78, blue: 0.75)
    public static let cyan = ColorValue(semantic: .cyan, red: 0.2, green: 0.68, blue: 0.9)
    public static let pink = ColorValue(semantic: .pink, red: 1.0, green: 0.18, blue: 0.33)
    public static let brown = ColorValue(semantic: .brown, red: 0.64, green: 0.52, blue: 0.37)
    public static let gray = ColorValue(semantic: .gray, red: 0.55, green: 0.55, blue: 0.58)
    public static let white = ColorValue(semantic: .white, red: 1, green: 1, blue: 1)
    public static let black = ColorValue(semantic: .black, red: 0, green: 0, blue: 0)

    public static func rgba(red: Double, green: Double, blue: Double, opacity: Double = 1) -> ColorValue {
        ColorValue(semantic: .custom, red: red, green: green, blue: blue, opacity: opacity)
    }

    /// Parses `#RRGGBB` or `#AARRGGBB` hex color strings (used by `ColorPicker` round-trips).
    public static func fromHex(_ hex: String) -> ColorValue? {
        var cleaned = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("#") {
            cleaned.removeFirst()
        }
        guard cleaned.count == 6 || cleaned.count == 8, let raw = UInt64(cleaned, radix: 16) else {
            return nil
        }
        if cleaned.count == 6 {
            let r = Double((raw >> 16) & 0xFF) / 255.0
            let g = Double((raw >> 8) & 0xFF) / 255.0
            let b = Double(raw & 0xFF) / 255.0
            return .rgba(red: r, green: g, blue: b, opacity: 1.0)
        } else {
            let a = Double((raw >> 24) & 0xFF) / 255.0
            let r = Double((raw >> 16) & 0xFF) / 255.0
            let g = Double((raw >> 8) & 0xFF) / 255.0
            let b = Double(raw & 0xFF) / 255.0
            return .rgba(red: r, green: g, blue: b, opacity: a)
        }
    }
}
