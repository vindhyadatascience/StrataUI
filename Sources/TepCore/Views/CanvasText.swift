import Foundation

/// Text as a `Canvas` draws it, with all of its style said. A host measures and draws it the same way.
public struct CanvasText: Equatable, Hashable, Sendable, Codable {
    public struct Run: Equatable, Hashable, Sendable, Codable {
        public var text: String
        public var size: Double
        /// As in CSS, from 100 to 900.
        public var weight: Int
        public var isItalic: Bool?
        public var isMonospaced: Bool?
        public var isSerif: Bool?
        /// Below 0 for narrow letters, as in `Font.Width`.
        public var fontWidth: Double?
        public var isUnderlined: Bool?
        public var isStruckThrough: Bool?
        public var tracking: Double?
        public var baselineOffset: Double?
        public var color: ColorValue
        public var background: ColorValue?

        public init(text: String, size: Double, weight: Int = 400, color: ColorValue = .primary) {
            (self.text, self.size, self.weight, self.color) = (text, size, weight, color)
        }
    }

    public var runs: [Run]
    /// Lines are broken at it. Nil is for as wide as the text is.
    public var width: Double?
    public var lineLimit: Int?
    /// 0 for lines that start at the leading edge, 1 for the middle and 2 for the trailing edge. Only with a width.
    public var alignment: Int?

    public init(runs: [Run]) { self.runs = runs }

    public var string: String { runs.map(\.text).joined() }

    /// Whether the simple command for a label says it all.
    var isPlain: Bool {
        guard runs.count == 1, width == nil, lineLimit == nil else { return runs.isEmpty }
        let run = runs[0]
        return (run.weight == 400 || run.weight == 600) && run.isItalic != true && run.isMonospaced != true && run.isSerif != true && (run.fontWidth ?? 0) == 0 && run.isUnderlined != true
            && run.isStruckThrough != true && (run.tracking ?? 0) == 0 && (run.baselineOffset ?? 0) == 0 && run.background == nil
            && !run.text.contains("\n")
    }
}

/// Where a host puts the lines and the characters of a `CanvasText`.
public struct CanvasTextLayout: Equatable, Sendable {
    public struct Line: Equatable, Sendable {
        /// The characters in it, counted from the start of the text.
        public var characters: Range<Int>
        public var x: Double
        public var baseline: Double
        public var width: Double
        public var ascent: Double
        public var descent: Double
        /// Where each character begins, and where the last one ends.
        public var edges: [Double]

        public init(characters: Range<Int>, x: Double, baseline: Double, width: Double, ascent: Double, descent: Double, edges: [Double]) {
            (self.characters, self.x, self.baseline, self.width) = (characters, x, baseline, width)
            (self.ascent, self.descent, self.edges) = (ascent, descent, edges)
        }
    }

    public var width: Double
    public var height: Double
    public var lines: [Line]
    public var isTruncated: Bool

    public init(width: Double, height: Double, lines: [Line], isTruncated: Bool = false) {
        (self.width, self.height, self.lines, self.isTruncated) = (width, height, lines, isTruncated)
    }
}

/// Asks the host that a canvas is shown by how it lays out a text, while the canvas is drawn.
final class CanvasTextMeasuring: @unchecked Sendable {
    private var backend: (any DesktopBackend)?

    init(_ backend: (any DesktopBackend)? = nil) { self.backend = backend }

    /// Hosts can only be asked on the thread they draw on, and a resolved text can be kept for longer.
    func finish() { backend = nil }

    func layout(_ text: CanvasText) -> CanvasTextLayout {
        guard let backend else { return Self.estimate(text) }
        return MainActor.assumeIsolated { backend.layout(text) } ?? Self.estimate(text)
    }

    /// Without a host that measures: each character is as wide as another.
    static func estimate(_ text: CanvasText) -> CanvasTextLayout {
        let characters = Array(text.string)
        let size = text.runs.map(\.size).max() ?? 14
        let advance = size * 8 / 14, height = (size * 18 / 14).rounded()
        var lines: [Range<Int>] = [], start = 0
        while start < characters.count {
            let hardEnd = characters[start...].firstIndex(of: "\n") ?? characters.count
            var end = hardEnd
            if let width = text.width {
                let room = max(1, Int(width / advance))
                if end - start > room {
                    let space = characters[start..<(start + room + 1)].lastIndex(of: " ")
                    end = space.map { $0 > start ? $0 + 1 : start + room } ?? start + room
                }
            }
            let next = end == hardEnd && end < characters.count ? end + 1 : end
            lines.append(start..<next)
            start = next
        }
        if characters.isEmpty || characters.last == "\n" { lines.append(characters.count..<characters.count) }
        let shown = text.lineLimit.map { Array(lines.prefix(max(1, $0))) } ?? lines
        func width(_ line: Range<Int>) -> Double {
            Double(line.count - characters[line].reversed().prefix { $0.isWhitespace }.count) * advance
        }
        let widest = shown.map(width).max() ?? 0
        return CanvasTextLayout(
            width: widest, height: Double(shown.count) * height,
            lines: shown.enumerated().map { index, line in
                let x = Double(text.alignment ?? 0) / 2 * (max(text.width ?? widest, widest) - width(line))
                return .init(
                    characters: line, x: x, baseline: Double(index) * height + height * 0.8, width: width(line),
                    ascent: height * 0.8, descent: height * 0.2, edges: (0...line.count).map { x + Double($0) * advance })
            },
            isTruncated: shown.count < lines.count)
    }
}

extension Font.Weight {
    init(cssValue: Int) {
        self = [.ultraLight, .thin, .light, .regular, .medium, .semibold, .bold, .heavy, .black][min(max(cssValue / 100, 1), 9) - 1]
    }

    var cssValue: Int {
        switch self {
        case .ultraLight: 100
        case .thin: 200
        case .light: 300
        case .medium: 500
        case .semibold: 600
        case .bold: 700
        case .heavy: 800
        case .black: 900
        default: 400
        }
    }
}

extension CanvasText {
    /// - Parameter outer: the style of what the text is in.
    init(_ text: Text, in outer: TextStyle = TextStyle(), color: ColorValue? = nil, opacity: Double = 1) {
        self.init(text.pieces(for: nil, at: Date()), in: text.style.filled(from: outer), color: color, opacity: opacity)
    }

    init(_ pieces: [TextPiece], in style: TextStyle, color: ColorValue? = nil, opacity: Double = 1, size: (Font) -> Double = \.pointSize) {
        runs = pieces.map { piece in
            let run = TextRun(TextPiece(text: piece.text, style: piece.style.filled(from: style)))
            var own = run.foregroundColor ?? color ?? Color.primary.value, background = run.backgroundColor
            own.opacity *= opacity
            background?.opacity *= opacity
            let filled = piece.style.filled(from: style)
            let font = filled.isSecondaryScale == true ? (filled.font ?? Font.body.pointSize(14)).secondaryScale : filled.font
            var canvas = Run(text: run.text, size: font.map(size) ?? 14, weight: run.weight?.cssValue ?? 400, color: own)
            (canvas.isItalic, canvas.isMonospaced, canvas.background) = (run.isItalic, run.isMonospaced, background)
            (canvas.isSerif, canvas.fontWidth) = (run.isSerif, run.fontWidth.map { Double($0.value) })
            (canvas.isUnderlined, canvas.isStruckThrough) = (run.isUnderlined, run.isStruckThrough)
            (canvas.tracking, canvas.baselineOffset) = (run.tracking, run.baselineOffset)
            return canvas
        }
        // A label has two weights.
        if runs.count == 1, runs[0].weight > 600 {
            var label = self
            label.runs[0].weight = 600
            if label.isPlain { self = label }
        }
    }

    /// Broken into lines that fit, or cut off if they don't.
    func fitted(in size: CGSize, _ measuring: CanvasTextMeasuring) -> CanvasText {
        var fitted = self
        if size.width.isFinite { fitted.width = max(0, Double(size.width)) }
        let layout = measuring.layout(fitted)
        if size.height.isFinite, layout.height > Double(size.height) + 0.5 {
            let fitting = layout.lines.prefix { $0.baseline + $0.descent <= Double(size.height) + 0.5 }.count
            if fitting < layout.lines.count { fitted.lineLimit = max(1, fitting) }
        }
        return fitted
    }
}
