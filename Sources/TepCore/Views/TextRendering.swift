// `TextRenderer`: an app draws the lines, runs and characters of a text itself.

import Foundation

/// Marks a part of a text for a `TextRenderer`, with `Text.customAttribute(_:)`.
public protocol TextAttribute: Hashable {}

/// The marks of a part of a text, by their types.
struct TextMarks: Hashable, @unchecked Sendable {
    private var values: [ObjectIdentifier: AnyHashable] = [:]

    subscript<T: TextAttribute>(_ type: T.Type) -> T? {
        get { values[ObjectIdentifier(type)]?.base as? T }
        set { values[ObjectIdentifier(type)] = newValue.map(AnyHashable.init) }
    }

    func filled(from outer: TextMarks) -> TextMarks {
        var marks = self
        marks.values.merge(outer.values) { own, _ in own }
        return marks
    }
}

public extension Text {
    nonisolated func customAttribute<T: TextAttribute>(_ value: T) -> Text {
        var text = self
        var marks = text.style.marks ?? TextMarks()
        marks[T.self] = value
        text.style.marks = marks
        return text
    }

    /// Where the host puts a text, for a `TextRenderer`. A host is asked for the places of characters, not of
    /// glyphs, so a slice of one character is what Apple's systems have one glyph for.
    struct Layout: RandomAccessCollection, Equatable {
        public struct CharacterIndex: Comparable, Hashable, Strideable, Sendable {
            var value: Int
            public static func < (lhs: Self, rhs: Self) -> Bool { lhs.value < rhs.value }
            public func advanced(by n: Int) -> Self { Self(value: value + n) }
            public func distance(to other: Self) -> Int { other.value - value }
        }

        public struct TypographicBounds: Equatable, Sendable {
            /// On the baseline.
            public var origin = CGPoint.zero
            public var width: CGFloat = 0
            public var ascent: CGFloat = 0
            public var descent: CGFloat = 0
            public var leading: CGFloat = 0
            public init() {}
            public var rect: CGRect { CGRect(x: origin.x, y: origin.y - ascent, width: width, height: ascent + descent) }

            init(from start: Double, to end: Double, baseline: Double, ascent: Double, descent: Double) {
                origin = CGPoint(x: Swift.min(start, end), y: baseline)
                (width, self.ascent, self.descent) = (Swift.abs(end - start), ascent, descent)
            }
        }

        public struct DrawingOptions: OptionSet, Sendable {
            public let rawValue: UInt32
            public init(rawValue: UInt32) { self.rawValue = rawValue }
            public static var disablesSubpixelQuantization: Self { Self(rawValue: 1 << 0) }
        }

        public struct Line: RandomAccessCollection, Equatable {
            public var origin: CGPoint
            var runs: [Run]
            var bounds: TypographicBounds
            public var startIndex: Int { 0 }
            public var endIndex: Int { runs.count }
            public subscript(index: Int) -> Run { runs[index] }
            public var typographicBounds: TypographicBounds { bounds }
        }

        /// A part of a line with one style.
        public struct Run: RandomAccessCollection, Equatable {
            var characters: [Character]
            var first: Int
            /// Where each character begins, and where the last one ends.
            var edges: [Double]
            var baseline: Double
            var ascent: Double
            var descent: Double
            var style: CanvasText.Run
            var marks: TextMarks?

            public var startIndex: Int { 0 }
            public var endIndex: Int { characters.count }
            public subscript(index: Int) -> RunSlice { self[index..<index + 1] }
            public subscript(bounds: Range<Int>) -> RunSlice { RunSlice(run: self, indices: bounds) }
            public subscript<T: TextAttribute>(key: T.Type) -> T? { marks?[key] }
            public var layoutDirection: LayoutDirection { (edges.last ?? 0) < (edges.first ?? 0) ? .rightToLeft : .leftToRight }
            public var typographicBounds: TypographicBounds { self[startIndex..<endIndex].typographicBounds }
            public var characterIndices: [CharacterIndex] { self[startIndex..<endIndex].characterIndices }
        }

        public struct RunSlice: RandomAccessCollection, Equatable {
            public var run: Run
            public var indices: Range<Int>
            public init(run: Run, indices: Range<Int>) { (self.run, self.indices) = (run, indices) }
            public var startIndex: Int { indices.lowerBound }
            public var endIndex: Int { indices.upperBound }
            public subscript(index: Int) -> RunSlice { self[index..<index + 1] }
            public subscript(bounds: Range<Int>) -> RunSlice { RunSlice(run: run, indices: bounds) }
            public subscript<T: TextAttribute>(key: T.Type) -> T? { run[key] }
            public var typographicBounds: TypographicBounds {
                TypographicBounds(
                    from: run.edges[indices.lowerBound], to: run.edges[indices.upperBound], baseline: run.baseline,
                    ascent: run.ascent, descent: run.descent)
            }
            public var characterIndices: [CharacterIndex] { indices.map { CharacterIndex(value: run.first + $0) } }
        }

        var lines: [Line]
        public var isTruncated: Bool
        public var startIndex: Int { 0 }
        public var endIndex: Int { lines.count }
        public subscript(index: Int) -> Line { lines[index] }
    }
}

extension Text.Layout {
    /// - Parameter marks: those of each of the text's runs.
    init(_ text: CanvasText, marks: [TextMarks?], _ measuring: CanvasTextMeasuring, down: Double = 0) {
        let layout = measuring.layout(text), characters = text.runs.map { Array($0.text) }
        // A run in a line with larger ones is less high than the line.
        let heights = text.runs.map { run in
            var letter = run
            letter.text = "x"
            let line = measuring.layout(CanvasText(runs: [letter])).lines.first
            return (ascent: line?.ascent ?? run.size, descent: line?.descent ?? 0)
        }
        isTruncated = layout.isTruncated
        lines = layout.lines.map { line in
            var runs: [Run] = [], start = 0
            for (index, all) in characters.enumerated() {
                defer { start += all.count }
                var part = line.characters.clamped(to: start..<start + all.count)
                while let last = part.last, all[last - start].isNewline { part = part.lowerBound..<last }
                guard !part.isEmpty else { continue }
                let edges = part.lowerBound - line.characters.lowerBound
                runs.append(Run(
                    characters: Array(all[part.lowerBound - start..<part.upperBound - start]), first: part.lowerBound,
                    edges: Array(line.edges[edges...edges + part.count]), baseline: line.baseline + down,
                    ascent: heights[index].ascent, descent: heights[index].descent, style: text.runs[index], marks: marks[index]))
            }
            return Line(
                origin: CGPoint(x: line.x, y: line.baseline + down), runs: runs,
                bounds: .init(from: line.x, to: line.x + line.width, baseline: line.baseline + down, ascent: line.ascent, descent: line.descent))
        }
    }
}

public extension GraphicsContext {
    func draw(_ line: Text.Layout.Line, options: Text.Layout.DrawingOptions = .init()) {
        for run in line { draw(run, options: options) }
    }

    func draw(_ run: Text.Layout.Run, options: Text.Layout.DrawingOptions = .init()) {
        draw(run[run.startIndex..<run.endIndex], options: options)
    }

    func draw(_ slice: Text.Layout.RunSlice, options: Text.Layout.DrawingOptions = .init()) {
        guard !slice.isEmpty else { return }
        var run = slice.run.style
        run.text = String(slice.run.characters[slice.indices])
        run.color.opacity *= opacity
        run.background?.opacity *= opacity
        let place = slice.typographicBounds.rect.origin
        draw(CanvasText(runs: [run]), at: place, anchor: .topLeading)
    }
}

/// The text that a `TextRenderer` draws, for its `sizeThatFits`.
public struct TextProxy {
    let text: CanvasText
    let measuring: CanvasTextMeasuring

    public func sizeThatFits(_ proposal: ProposedViewSize) -> CGSize {
        let room = CGSize(width: proposal.width ?? .infinity, height: proposal.height ?? .infinity)
        let layout = measuring.layout(text.fitted(in: room, measuring))
        return CGSize(width: layout.width, height: layout.height)
    }
}

/// Draws the texts in a view, instead of the host. With `animatableData` it is animated, as in a transition.
/// The filters of the context have no effect off Apple's platforms, and a size of its own is asked for without a proposal.
public protocol TextRenderer: Animatable {
    func draw(layout: Text.Layout, in ctx: inout GraphicsContext)
    func sizeThatFits(proposal: ProposedViewSize, text: TextProxy) -> CGSize
    /// How far outside of the text it draws.
    var displayPadding: EdgeInsets { get }
}

public extension TextRenderer {
    func sizeThatFits(proposal: ProposedViewSize, text: TextProxy) -> CGSize { text.sizeThatFits(proposal) }
    var displayPadding: EdgeInsets { EdgeInsets() }
}

private struct TextRendererKey: EnvironmentKey {
    static var defaultValue: (any TextRenderer)? { nil }
}

extension EnvironmentValues {
    var textRenderer: (any TextRenderer)? {
        get { self[TextRendererKey.self] }
        set { self[TextRendererKey.self] = newValue }
    }
}

private struct TextRendererView<Content: View, Renderer: TextRenderer>: View, Animatable {
    nonisolated(unsafe) let content: Content
    nonisolated(unsafe) var renderer: Renderer

    nonisolated var animatableData: Renderer.AnimatableData {
        get { renderer.animatableData }
        set { renderer.animatableData = newValue }
    }

    var body: some View { content.environment(\.textRenderer, renderer) }
}

public extension View {
    func textRenderer<T: TextRenderer>(_ renderer: T) -> some View { TextRendererView(content: self, renderer: renderer) }
}

extension Text {
    /// Shown by `renderer`: a text that isn't seen has the size, and a canvas on it draws.
    @MainActor
    func reconcile(
        drawnBy renderer: any TextRenderer, _ pieces: [TextPiece], _ props: WidgetProperties, into node: ViewNode, reconciler: Reconciler,
        environment: EnvironmentValues, modifiers: ModifierContext
    ) {
        var inherited = WidgetDescriptor(kind: .text, properties: props)
        environment.inheritedStyles.apply(to: &inherited)
        let props = inherited.properties
        var outer = TextStyle()
        outer.font = props.font ?? .body
        outer.isBold = props.isBold
        outer.isItalic = props.isItalic
        outer.color = props.foregroundColor
        outer.tracking = props.tracking
        outer.isUnderlined = modifiers.isUnderlined ?? environment.inheritedStyles.isUnderlined
        outer.isStruckThrough = modifiers.isStruckThrough ?? environment.inheritedStyles.isStruckThrough
        outer.baselineOffset = modifiers.baselineOffset ?? environment.inheritedStyles.baselineOffset
        let backend = reconciler.backend
        var text = CanvasText(pieces, in: outer, size: { backend.shownSize(of: $0) })
        let unit = backend.shownSize(of: .system(size: 1))
        let marks = pieces.map(\.style.marks), alignment = props.textAlignment ?? .leading, limit = props.lineLimit == 0 ? nil : props.lineLimit
        text.lineLimit = limit
        // Said in full, so that the host measures it as the canvas does.
        let unseen = Text(text.runs.map { run in
            var style = TextStyle()
            style.font = .system(size: run.size / unit, weight: .init(cssValue: run.weight), design: run.isMonospaced == true ? .monospaced : .default)
            style.isItalic = run.isItalic
            style.tracking = run.tracking ?? 0
            style.baselineOffset = run.baselineOffset
            return TextPiece(text: run.text, style: style)
        })
        let measuring = CanvasTextMeasuring(backend)
        defer { measuring.finish() }
        let proxy = TextProxy(text: text, measuring: measuring)
        let usual = proxy.sizeThatFits(.unspecified)
        var own = usual, change = renderer as? _TextChange, before: CanvasText?
        /// Neither text breaks, so the view can grow from the size of the old one to that of the new one.
        var isShort = false
        if change != nil {
            let old = CanvasText(change!.old, in: outer, size: { backend.shownSize(of: $0) })
            let size = TextProxy(text: old, measuring: measuring).sizeThatFits(.unspecified), room = environment.viewportSize.width / 2
            isShort = max(size.width, usual.width) < room && !text.string.contains(where: \.isNewline) && !old.string.contains(where: \.isNewline)
            let progress = min(max(change!.progress, 0), 1)
            if isShort {
                own = CGSize(width: size.width + (usual.width - size.width) * progress, height: size.height + (usual.height - size.height) * progress)
                change!.trailing = max(size.width, usual.width) - own.width
            }
            if change!.transition.rolls { change!.distance = usual.height * 0.4 }
            before = old
        } else {
            own = renderer.sizeThatFits(proposal: .unspecified, text: proxy)
        }
        let (changing, old, whole) = (change, before, isShort ? max(usual.width, own.width + (change?.trailing ?? 0)) : nil)
        let padding = changing?.displayPadding ?? renderer.displayPadding
        func canvas(_ size: CGSize) -> some View {
            Canvas { context, _ in
                var text = text
                // What the host rounds down must not break a line.
                text.width = (whole ?? Double(size.width)) + 1
                text.alignment = switch alignment {
                case .center where whole == nil: 1
                case .trailing where whole == nil: 2
                default: 0
                }
                func layout(_ text: CanvasText, _ marks: [TextMarks?]) -> Text.Layout {
                    let height = context._measuring.layout(text).height
                    return Text.Layout(text, marks: marks, context._measuring, down: max(0, (Double(size.height) - height) / 2))
                }
                context.translateBy(x: padding.leading, y: padding.top)
                if let changing, var old {
                    (old.width, old.alignment, old.lineLimit) = (text.width, text.alignment, text.lineLimit)
                    changing.draw(from: layout(old, old.runs.map { _ in nil }), to: layout(text, marks), in: context)
                } else {
                    renderer.draw(layout: layout(text, marks), in: &context)
                }
            }
            .frame(width: size.width + padding.leading + padding.trailing, height: size.height + padding.top + padding.bottom)
            .accessibilityLabel(text.string)
            .offset(x: -padding.leading, y: -padding.top)
        }
        let shown = unseen.lineLimit(whole == nil ? limit : 1).multilineTextAlignment(alignment)
            .frame(
                width: own.width == usual.width && whole == nil ? nil : own.width,
                height: own.height == usual.height && whole == nil ? nil : own.height)
            .opacity(0)
            .accessibilityHidden(true)
            .overlay(alignment: .topLeading) {
                // What the host has not measured yet would be in the wrong place at first.
                if whole != nil { canvas(own) } else { GeometryReader { canvas($0.size) } }
            }
        var inside = environment
        inside.textRenderer = nil
        ZStack { shown }._reconcile(into: node, reconciler: reconciler, environment: inside, modifiers: modifiers)
    }
}
