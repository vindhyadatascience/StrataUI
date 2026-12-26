import Foundation

/// The style that a `Text`, or a part of one, has of its own.
struct TextStyle: Hashable, Sendable {
    var font: Font?
    var weight: Font.Weight?
    var design: Font.Design?
    var width: Font.Width?
    var isBold: Bool?
    var isItalic: Bool?
    var isMonospacedDigit: Bool?
    var color: ColorValue? { didSet { paint = nil } }
    /// The gradient whose first color is `color`. Set after it. A part of a text has only the color.
    var paint: _ShapePaint?
    var backgroundColor: ColorValue?
    var isUnderlined: Bool?
    var isStruckThrough: Bool?
    var tracking: Double?
    var baselineOffset: Double?
    var link: String?
    /// Shown in place of the text.
    var image: ImageSource?
    var imageSize: LayoutSize?
    /// If it is another one in the dark.
    var darkImage: ImageSource?
    /// What `image` is made from if it has no file. It has one when the text is shown.
    var picture: TextPicture?
    /// The size is that of a secondary part.
    var isSecondaryScale: Bool?
    /// For a `TextRenderer`.
    var marks: TextMarks?

    /// This style, and `outer` where it says nothing.
    func filled(from outer: TextStyle) -> TextStyle {
        var style = self
        if style.font == nil {
            style.font = outer.font
            style.weight = style.weight ?? outer.weight
            style.design = style.design ?? outer.design
        }
        style.width = style.width ?? outer.width
        style.isBold = style.isBold ?? (weight == nil ? outer.isBold : nil)
        style.isItalic = style.isItalic ?? outer.isItalic
        style.isMonospacedDigit = style.isMonospacedDigit ?? outer.isMonospacedDigit
        style.fillColor(from: outer.color, outer.paint)
        style.backgroundColor = style.backgroundColor ?? outer.backgroundColor
        style.isUnderlined = style.isUnderlined ?? outer.isUnderlined
        style.isStruckThrough = style.isStruckThrough ?? outer.isStruckThrough
        style.tracking = style.tracking ?? outer.tracking
        style.isSecondaryScale = style.isSecondaryScale ?? outer.isSecondaryScale
        style.baselineOffset = style.baselineOffset ?? outer.baselineOffset
        style.link = style.link ?? outer.link
        if let marks = outer.marks { style.marks = style.marks?.filled(from: marks) ?? marks }
        return style
    }

    /// Takes a color from further out if there is none, or if this is a level of that one.
    mutating func fillColor(from outer: ColorValue?, _ outerPaint: _ShapePaint?) {
        guard let own = color else { return (color, paint) = (outer, outerPaint) }
        if own.level != 0, let outer, outer.level == 0 { color = own.leveled(outer.levels(in: [])) }
    }

    /// Sets what a modifier can set for a whole view.
    @MainActor
    func apply(to modifiers: inout ModifierContext, environment: EnvironmentValues) {
        if var font {
            if font.design == .default, let inherited = modifiers.font?.design { font.design = inherited }
            modifiers.font = font
        }
        if let weight {
            modifiers.font = (modifiers.font ?? environment.font ?? .body).weight(weight)
            if [.semibold, .bold, .heavy, .black].contains(weight) { modifiers.isBold = true }
        }
        if let design {
            var font = modifiers.font ?? environment.font ?? .body
            font.design = design
            modifiers.font = font
            modifiers.fontDesign = design
        }
        if let width { modifiers.fontWidth = width }
        if isSecondaryScale == true { modifiers.font = (modifiers.font ?? environment.font ?? .body).secondaryScale }
        if let isBold { modifiers.isBold = isBold }
        if let isItalic { modifiers.isItalic = isItalic }
        if let isMonospacedDigit { modifiers.isMonospacedDigit = isMonospacedDigit }
        if let color {
            modifiers.foregroundColor = color
            modifiers.foregroundPaint = paint
        }
        if let tracking { modifiers.tracking = tracking }
    }

    /// Whether some of it can only be drawn for a part of a text.
    var needsRun: Bool {
        link != nil || isUnderlined == true || isStruckThrough == true || backgroundColor != nil || (baselineOffset ?? 0) != 0
    }
}

/// A part of a `Text` with one style.
struct TextPiece: Hashable, Sendable {
    var text: String
    var style = TextStyle()
    /// Where the text comes from, if from the time.
    var clock: ClockText?

    func filled(from outer: TextStyle) -> TextPiece {
        var piece = self
        piece.style = style.filled(from: outer)
        return piece
    }

    func at(_ now: Date, _ locale: Locale?) -> TextPiece {
        guard let clock else { return self }
        var piece = self
        piece.text = clock.string(now, locale ?? Localization.locale)
        return piece
    }

    static func merged(_ pieces: [TextPiece]) -> [TextPiece] {
        pieces.reduce(into: []) { result, piece in
            if piece.text.isEmpty, piece.clock == nil { return }
            if let last = result.last, last.style == piece.style, piece.style.image == nil, last.clock == nil, piece.clock == nil {
                result[result.count - 1].text += piece.text
            } else {
                result.append(piece)
            }
        }
    }
}

/// A part of a text widget with a style of its own. What is nil is as in the rest of the widget.
/// A press on a `link` is reported as a changed text, which is the link.
public struct TextRun: Equatable, Hashable, Sendable {
    public var text: String
    public var textStyle: Font.TextStyle?
    public var pointSize: Double?
    public var weight: Font.Weight?
    public var isItalic: Bool?
    public var isMonospaced: Bool?
    public var isSerif: Bool?
    public var fontWidth: Font.Width?
    public var foregroundColor: ColorValue?
    public var backgroundColor: ColorValue?
    public var isUnderlined: Bool?
    public var isStruckThrough: Bool?
    public var tracking: Double?
    public var baselineOffset: Double?
    public var link: String?
    /// A symbol, or an image of the app by its name or path, that is shown in place of `text`.
    public var image: ImageSource?
    /// How large the image is in points, if a pixel of it isn't one.
    public var imageSize: LayoutSize?

    init(_ piece: TextPiece) {
        let style = piece.style
        text = piece.text
        textStyle = style.font?.style
        pointSize = style.font?.pointSize
        let own = style.font.flatMap { $0.fontWeight == .regular ? nil : $0.fontWeight }
        weight = style.weight ?? style.isBold.map { $0 ? .bold : .regular } ?? own
        isItalic = style.isItalic ?? (style.font?.isItalic == true ? true : nil)
        let design = style.design ?? style.font?.design
        isMonospaced = design == .monospaced ? true : nil
        isSerif = design == .serif ? true : nil
        fontWidth = style.width ?? style.font?.fontWidth
        foregroundColor = style.color
        backgroundColor = style.backgroundColor
        isUnderlined = style.isUnderlined
        isStruckThrough = style.isStruckThrough
        tracking = style.tracking
        baselineOffset = style.baselineOffset
        link = style.link
        image = style.image
        imageSize = style.imageSize
    }
}

extension LocalizedText {
    /// The text with the styles of its Markdown and of the `Text`s put into it. What is put into it
    /// as a string is shown as it is.
    func pieces(for locale: Locale? = nil) -> [TextPiece] {
        // Text arguments are stood in for while the Markdown is read.
        var format = format
        var inserted: [Unicode.Scalar: [TextPiece]] = [:]
        for index in format.arguments.indices {
            guard let stand = Unicode.Scalar(0xF0000 + UInt32(index)) else { break }
            switch format.arguments[index] {
            case .text(let text): inserted[stand] = [TextPiece(text: text)]
            case .pieces(let pieces): inserted[stand] = pieces
            default: continue
            }
            format.arguments[index] = .text(String(Character(stand)))
        }
        let string = LocalizedText(format: format, table: table, roots: roots).string(for: locale)
        let runs = InlineMarkdown.mayApply(to: string) ? InlineMarkdown.runs(in: string) : [InlineMarkdown.Run(text: string)]
        return TextPiece.merged(runs.flatMap { run -> [TextPiece] in
            var style = TextStyle()
            if run.isStrong { style.isBold = true }
            if run.isEmphasized { style.isItalic = true }
            if run.isCode { style.design = .monospaced }
            if run.isStruckThrough { style.isStruckThrough = true }
            guard !inserted.isEmpty else {
                style.link = run.link
                return [TextPiece(text: run.text, style: style)]
            }
            style.link = run.link.map { link in
                link.unicodeScalars.map { inserted[$0].map { $0.map(\.text).joined() } ?? String(Character($0)) }.joined()
            }
            var pieces: [TextPiece] = [], plain = String.UnicodeScalarView()
            for scalar in run.text.unicodeScalars {
                guard let insertion = inserted[scalar] else { plain.append(scalar); continue }
                pieces.append(TextPiece(text: String(plain), style: style))
                plain = .init()
                pieces += insertion.map { $0.filled(from: style) }
            }
            return pieces + [TextPiece(text: String(plain), style: style)]
        })
    }
}

// MARK: - Styles of a Text

public extension Text {
    nonisolated static func + (lhs: Text, rhs: Text) -> Text {
        if case .joined(let parts) = lhs.source, lhs.style == TextStyle() { return Text(parts + [rhs]) }
        return Text([lhs, rhs])
    }

    nonisolated private func styled(_ change: (inout TextStyle) -> Void) -> Text {
        var text = self
        change(&text.style)
        return text
    }

    nonisolated func font(_ font: Font?) -> Text {
        guard let font else { return self }
        return styled { style in
            // The one nearest to the text counts.
            if style.font == nil { style.font = font }
        }
    }

    nonisolated func fontWeight(_ weight: Font.Weight?) -> Text { styled { $0.weight = $0.weight ?? weight } }
    nonisolated func fontDesign(_ design: Font.Design?) -> Text { styled { $0.design = $0.design ?? design } }
    nonisolated func bold() -> Text { bold(true) }
    nonisolated func bold(_ isActive: Bool) -> Text { styled { $0.isBold = $0.isBold ?? isActive } }
    nonisolated func italic() -> Text { italic(true) }
    nonisolated func italic(_ isActive: Bool) -> Text { styled { $0.isItalic = $0.isItalic ?? isActive } }
    nonisolated func monospaced(_ isActive: Bool = true) -> Text { isActive ? fontDesign(.monospaced) : self }
    nonisolated func monospacedDigit() -> Text { styled { $0.isMonospacedDigit = true } }
    nonisolated func tracking(_ tracking: CGFloat) -> Text { styled { $0.tracking = $0.tracking ?? Double(tracking) } }
    nonisolated func kerning(_ kerning: CGFloat) -> Text { tracking(kerning) }
    nonisolated func baselineOffset(_ offset: CGFloat) -> Text { styled { $0.baselineOffset = $0.baselineOffset ?? Double(offset) } }
    nonisolated func foregroundColor(_ color: Color?) -> Text { styled { $0.fillColor(from: color?.value, nil) } }

    @MainActor func foregroundStyle<S: ShapeStyle>(_ style: S) -> Text {
        var color = style.resolvedColorValue
        if let level = color?.level { color?.level = -abs(level) }
        let paint = style.gradientPaint
        return styled { $0.fillColor(from: color, paint) }
    }

    /// The line has the color of the text.
    nonisolated func underline(_ isActive: Bool = true, pattern: LineStyle.Pattern = .solid, color: Color? = nil) -> Text {
        styled { $0.isUnderlined = $0.isUnderlined ?? isActive }
    }

    /// The line has the color of the text.
    nonisolated func strikethrough(_ isActive: Bool = true, pattern: LineStyle.Pattern = .solid, color: Color? = nil) -> Text {
        styled { $0.isStruckThrough = $0.isStruckThrough ?? isActive }
    }

    struct LineStyle: Hashable, Sendable {
        public struct Pattern: Hashable, Sendable {
            let name: String
            nonisolated public static let solid = Pattern(name: "solid")
            nonisolated public static let dot = Pattern(name: "dot")
            nonisolated public static let dash = Pattern(name: "dash")
            nonisolated public static let dashDot = Pattern(name: "dashDot")
            nonisolated public static let dashDotDot = Pattern(name: "dashDotDot")
        }

        let pattern: Pattern
        let color: Color?
        nonisolated public init(pattern: Pattern = .solid, color: Color? = nil) {
            self.pattern = pattern
            self.color = color
        }
        nonisolated public static let single = LineStyle()
    }
}

public extension View {
    /// Underlines the texts in this view.
    func underline(_ isActive: Bool = true, pattern: Text.LineStyle.Pattern = .solid, color: Color? = nil) -> ModifierView<Self> {
        ModifierView(content: self) { $0.isUnderlined = isActive }
    }

    /// Strikes the texts in this view through.
    func strikethrough(_ isActive: Bool = true, pattern: Text.LineStyle.Pattern = .solid, color: Color? = nil) -> ModifierView<Self> {
        ModifierView(content: self) { $0.isStruckThrough = isActive }
    }

    func monospaced(_ isActive: Bool = true) -> some View { fontDesign(isActive ? .monospaced : nil) }
}

// MARK: - AttributedString

public extension AttributeScopes {
    /// The attributes that `Text` shows.
    struct TepTextAttributes: AttributeScope {
        public let font: FontAttribute
        public let foregroundColor: ForegroundColorAttribute
        public let backgroundColor: BackgroundColorAttribute
        public let underlineStyle: UnderlineStyleAttribute
        public let strikethroughStyle: StrikethroughStyleAttribute
        public let kern: KerningAttribute
        public let tracking: TrackingAttribute
        public let baselineOffset: BaselineOffsetAttribute
        #if !canImport(Darwin)
        public let inlinePresentationIntent: InlinePresentationIntentAttribute
        #endif
        public let foundation: FoundationAttributes

        public enum FontAttribute: AttributedStringKey {
            public typealias Value = Font
            public static let name = "SwiftUI.Font"
        }
        public enum ForegroundColorAttribute: AttributedStringKey {
            public typealias Value = Color
            public static let name = "SwiftUI.ForegroundColor"
        }
        public enum BackgroundColorAttribute: AttributedStringKey {
            public typealias Value = Color
            public static let name = "SwiftUI.BackgroundColor"
        }
        public enum UnderlineStyleAttribute: AttributedStringKey {
            public typealias Value = Text.LineStyle
            public static let name = "SwiftUI.UnderlineStyle"
        }
        public enum StrikethroughStyleAttribute: AttributedStringKey {
            public typealias Value = Text.LineStyle
            public static let name = "SwiftUI.StrikethroughStyle"
        }
        public enum KerningAttribute: AttributedStringKey {
            public typealias Value = CGFloat
            public static let name = "SwiftUI.Kern"
        }
        public enum TrackingAttribute: AttributedStringKey {
            public typealias Value = CGFloat
            public static let name = "SwiftUI.Tracking"
        }
        public enum BaselineOffsetAttribute: AttributedStringKey {
            public typealias Value = CGFloat
            public static let name = "SwiftUI.BaselineOffset"
        }
    }

    #if !canImport(Darwin)
    typealias SwiftUIAttributes = TepTextAttributes
    var swiftUI: TepTextAttributes.Type { TepTextAttributes.self }
    #endif
}

public extension AttributeDynamicLookup {
    subscript<T: AttributedStringKey>(dynamicMember keyPath: KeyPath<AttributeScopes.TepTextAttributes, T>) -> T { self[T.self] }
}

#if !canImport(Darwin)
/// Foundation has this, and reads Markdown, only on Apple platforms.
public struct InlinePresentationIntent: OptionSet, Hashable, Sendable {
    public let rawValue: UInt
    public init(rawValue: UInt) { self.rawValue = rawValue }
    public static let emphasized = InlinePresentationIntent(rawValue: 1)
    public static let stronglyEmphasized = InlinePresentationIntent(rawValue: 2)
    public static let code = InlinePresentationIntent(rawValue: 4)
    public static let strikethrough = InlinePresentationIntent(rawValue: 32)
}

public extension AttributeScopes.TepTextAttributes {
    enum InlinePresentationIntentAttribute: AttributedStringKey {
        public typealias Value = InlinePresentationIntent
        public static let name = "NSInlinePresentationIntent"
    }
}

public extension AttributedString {
    struct MarkdownParsingOptions: Sendable {
        public enum InterpretedSyntax: Sendable { case full, inlineOnly, inlineOnlyPreservingWhitespace }
        public enum FailurePolicy: Sendable { case throwError, returnPartiallyParsedIfPossible }
        public var allowsExtendedAttributes: Bool
        public var interpretedSyntax: InterpretedSyntax
        public var failurePolicy: FailurePolicy
        public var languageCode: String?

        public init(
            allowsExtendedAttributes: Bool = false, interpretedSyntax: InterpretedSyntax = .full,
            failurePolicy: FailurePolicy = .throwError, languageCode: String? = nil
        ) {
            self.allowsExtendedAttributes = allowsExtendedAttributes
            self.interpretedSyntax = interpretedSyntax
            self.failurePolicy = failurePolicy
            self.languageCode = languageCode
        }
    }

    /// Reads emphasis, strikethrough, code and links. Headings, lists and other blocks stay as they are written.
    init(markdown: String, options: MarkdownParsingOptions = .init(), baseURL: URL? = nil) throws {
        self.init()
        for run in InlineMarkdown.runs(in: markdown) {
            var part = AttributedString(run.text)
            var intent: InlinePresentationIntent = []
            if run.isEmphasized { intent.insert(.emphasized) }
            if run.isStrong { intent.insert(.stronglyEmphasized) }
            if run.isCode { intent.insert(.code) }
            if run.isStruckThrough { intent.insert(.strikethrough) }
            if !intent.isEmpty { part.inlinePresentationIntent = intent }
            part.link = run.link.flatMap { URL(string: $0, relativeTo: baseURL) }
            append(part)
        }
    }
}
#endif

public extension Text {
    /// Disfavored, or a literal would be an `AttributedString` instead of a key to translate.
    @_disfavoredOverload
    nonisolated init(_ attributedContent: AttributedString) {
        typealias Attributes = AttributeScopes.TepTextAttributes
        self.init(TextPiece.merged(attributedContent.runs.map { run in
            var style = TextStyle()
            style.font = run[Attributes.FontAttribute.self]
            style.color = run[Attributes.ForegroundColorAttribute.self]?.value
            style.backgroundColor = run[Attributes.BackgroundColorAttribute.self]?.value
            if run[Attributes.UnderlineStyleAttribute.self] != nil { style.isUnderlined = true }
            if run[Attributes.StrikethroughStyleAttribute.self] != nil { style.isStruckThrough = true }
            style.tracking = (run[Attributes.TrackingAttribute.self] ?? run[Attributes.KerningAttribute.self]).map { Double($0) }
            style.baselineOffset = run[Attributes.BaselineOffsetAttribute.self].map { Double($0) }
            style.link = run.link?.absoluteString
            let intent = run.inlinePresentationIntent ?? []
            if intent.contains(.stronglyEmphasized) { style.isBold = true }
            if intent.contains(.emphasized) { style.isItalic = true }
            if intent.contains(.code) { style.design = .monospaced }
            if intent.contains(.strikethrough) { style.isStruckThrough = true }
            return TextPiece(text: String(attributedContent[run.range].characters), style: style)
        }))
    }
}
