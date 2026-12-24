import Foundation

#if (os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)) && canImport(Charts)
@_exported import Charts
#else
import TepCore

// Swift Charts-compatible declarative charting surface backed by `TepChartRenderer`
// and `TepCore.Canvas` on Android, Windows, and Linux.

public typealias Plottable = TepPlottable
public typealias PlottableValue = TepPlottableValue
public typealias InterpolationMethod = TepChartInterpolationMethod

public enum MarkDimension: Equatable, Hashable, Sendable {
    case automatic
    case fixed(CGFloat)
    case ratio(CGFloat)
    case inset(CGFloat)
}

public enum MarkStackingMethod: String, Equatable, Hashable, Sendable {
    case standard
    case unstacked
    case normalized
    case center
}

public enum BasicChartSymbolShape: String, Equatable, Hashable, Sendable {
    case circle
    case square
    case triangle
    case diamond
    case pentagon
    case cross
    case plus
    case asterisk
}

public enum AnnotationPosition: String, Equatable, Hashable, Sendable {
    case automatic
    case top
    case bottom
    case leading
    case trailing
    case overlay
    case topLeading
    case topTrailing
    case bottomLeading
    case bottomTrailing
}

public enum MarkRatio: Equatable, Hashable, Sendable {
    case ratio(Double)
    case fixed(Double)
    case inset(Double)

    public var ratioValue: Double {
        switch self {
        case .ratio(let r): return r
        case .fixed: return 0.5
        case .inset: return 0.9
        }
    }
}

extension MarkDimension {
    nonisolated var thickness: TepChartMarkEntry.Thickness {
        switch self {
        case .automatic: .automatic
        case .fixed(let size): .fixed(Double(size))
        case .ratio(let ratio): .ratio(Double(ratio))
        case .inset(let inset): .inset(Double(inset))
        }
    }
}

extension MarkStackingMethod {
    nonisolated var stacking: TepChartMarkEntry.Stacking {
        switch self {
        case .standard: .standard
        case .unstacked: .unstacked
        case .normalized: .normalized
        case .center: .center
        }
    }
}

extension TepChartMarkEntry {
    /// A mark of `kind` at the values that it has.
    nonisolated static func mark<X: Plottable & Sendable, Y: Plottable & Sendable>(
        _ kind: TepChartMarkKind, x: PlottableValue<X>? = nil, xStart: PlottableValue<X>? = nil, xEnd: PlottableValue<X>? = nil,
        y: PlottableValue<Y>? = nil, yStart: PlottableValue<Y>? = nil, yEnd: PlottableValue<Y>? = nil
    ) -> TepChartMarkEntry {
        var entry = TepChartMarkEntry(
            kind: kind, xLabel: (x ?? xEnd)?.label, x: x?.axisValue, xEnd: xEnd?.axisValue,
            yLabel: (y ?? yEnd)?.label, y: y?.axisValue, yStart: yStart?.axisValue, yEnd: yEnd?.axisValue
        )
        entry.xStart = xStart?.axisValue
        entry.xUnit = x?.unit
        entry.yUnit = y?.unit
        return entry
    }
}

public protocol ChartContent {
    var _tepChartEntries: [TepChartMarkEntry] { get }
}

public struct EmptyChartContent: ChartContent, Sendable {
    public var _tepChartEntries: [TepChartMarkEntry] { [] }
    nonisolated public init() {}
}

public struct AnyChartContent: ChartContent, Sendable {
    public let _tepChartEntries: [TepChartMarkEntry]
    nonisolated public init(_ entries: [TepChartMarkEntry]) {
        self._tepChartEntries = entries
    }
    nonisolated public init<C: ChartContent>(_ content: C) {
        self._tepChartEntries = content._tepChartEntries
    }
}

@resultBuilder
public struct ChartContentBuilder {
    nonisolated public static func buildExpression<C: ChartContent>(_ expression: C) -> AnyChartContent {
        AnyChartContent(expression._tepChartEntries)
    }

    nonisolated public static func buildBlock() -> EmptyChartContent {
        EmptyChartContent()
    }

    nonisolated public static func buildPartialBlock<C: ChartContent>(first: C) -> AnyChartContent {
        AnyChartContent(first._tepChartEntries)
    }

    nonisolated public static func buildPartialBlock<C: ChartContent>(
        accumulated: AnyChartContent,
        next: C
    ) -> AnyChartContent {
        AnyChartContent(accumulated._tepChartEntries + next._tepChartEntries)
    }

    nonisolated public static func buildOptional(_ component: AnyChartContent?) -> AnyChartContent {
        component ?? AnyChartContent([])
    }

    nonisolated public static func buildEither(first component: AnyChartContent) -> AnyChartContent {
        component
    }

    nonisolated public static func buildEither(second component: AnyChartContent) -> AnyChartContent {
        component
    }

    nonisolated public static func buildArray(_ components: [AnyChartContent]) -> AnyChartContent {
        AnyChartContent(components.flatMap(\._tepChartEntries))
    }

    nonisolated public static func buildLimitedAvailability<C: ChartContent>(_ component: C) -> AnyChartContent {
        AnyChartContent(component._tepChartEntries)
    }
}

/// Chart-scoped `ForEach` allowing `Chart { ForEach(items) { BarMark(...) } }` without colliding
/// with `TepCore.ForEach` (whose `Content` is constrained to `View`).
public struct ForEach<Data: RandomAccessCollection, ID: Hashable, Content: ChartContent>: ChartContent {
    public let _tepChartEntries: [TepChartMarkEntry]

    nonisolated public init(
        _ data: Data,
        id: KeyPath<Data.Element, ID>,
        @ChartContentBuilder content: (Data.Element) -> Content
    ) {
        _ = id
        self._tepChartEntries = data.flatMap { content($0)._tepChartEntries }
    }

    nonisolated public init(
        _ data: Data,
        @ChartContentBuilder content: (Data.Element) -> Content
    ) where Data.Element: Identifiable, Data.Element.ID == ID {
        self._tepChartEntries = data.flatMap { content($0)._tepChartEntries }
    }

    nonisolated public init(
        _ data: Range<Int>,
        @ChartContentBuilder content: (Int) -> Content
    ) where Data == Range<Int>, ID == Int {
        self._tepChartEntries = data.flatMap { content($0)._tepChartEntries }
    }
}

// MARK: - Marks

public struct BarMark: ChartContent, Sendable {
    public var _tepChartEntries: [TepChartMarkEntry]

    /// Stands on x, or lies along it if only y is a category.
    nonisolated public init<X: Plottable & Sendable, Y: Plottable & Sendable>(
        x: PlottableValue<X>, y: PlottableValue<Y>,
        width: MarkDimension = .automatic, height: MarkDimension = .automatic, stacking: MarkStackingMethod = .standard
    ) {
        var entry = TepChartMarkEntry.mark(.bar, x: x, y: y)
        entry.thickness = width == .automatic ? height.thickness : width.thickness
        entry.stacking = stacking.stacking
        _tepChartEntries = [entry]
    }

    nonisolated public init<X: Plottable & Sendable, Y: Plottable & Sendable>(
        x: PlottableValue<X>, yStart: PlottableValue<Y>, yEnd: PlottableValue<Y>, width: MarkDimension = .automatic
    ) {
        var entry = TepChartMarkEntry.mark(.bar, x: x, yStart: yStart, yEnd: yEnd)
        entry.thickness = width.thickness
        _tepChartEntries = [entry]
    }

    nonisolated public init<X: Plottable & Sendable, Y: Plottable & Sendable>(
        xStart: PlottableValue<X>, xEnd: PlottableValue<X>, y: PlottableValue<Y>, height: MarkDimension = .automatic
    ) {
        var entry = TepChartMarkEntry.mark(.bar, xStart: xStart, xEnd: xEnd, y: y)
        entry.thickness = height.thickness
        _tepChartEntries = [entry]
    }
}

public struct RectangleMark: ChartContent, Sendable {
    public var _tepChartEntries: [TepChartMarkEntry]

    nonisolated public init<X: Plottable & Sendable, Y: Plottable & Sendable>(
        x: PlottableValue<X>, y: PlottableValue<Y>, width: MarkDimension = .automatic, height: MarkDimension = .automatic
    ) {
        var entry = TepChartMarkEntry.mark(.rectangle, x: x, y: y)
        entry.thickness = width.thickness
        entry.height = height.thickness
        _tepChartEntries = [entry]
    }

    nonisolated public init<X: Plottable & Sendable, Y: Plottable & Sendable>(
        xStart: PlottableValue<X>, xEnd: PlottableValue<X>, yStart: PlottableValue<Y>, yEnd: PlottableValue<Y>
    ) {
        _tepChartEntries = [.mark(.rectangle, xStart: xStart, xEnd: xEnd, yStart: yStart, yEnd: yEnd)]
    }

    nonisolated public init<X: Plottable & Sendable>(xStart: PlottableValue<X>, xEnd: PlottableValue<X>) {
        _tepChartEntries = [.mark(.rectangle, xStart: xStart, xEnd: xEnd, y: nil as PlottableValue<Double>?)]
    }

    nonisolated public init<Y: Plottable & Sendable>(yStart: PlottableValue<Y>, yEnd: PlottableValue<Y>) {
        _tepChartEntries = [.mark(.rectangle, x: nil as PlottableValue<Double>?, yStart: yStart, yEnd: yEnd)]
    }
}

public struct LineMark: ChartContent, Sendable {
    public var _tepChartEntries: [TepChartMarkEntry]

    nonisolated public init<X: Plottable & Sendable, Y: Plottable & Sendable>(x: PlottableValue<X>, y: PlottableValue<Y>) {
        _tepChartEntries = [.mark(.line, x: x, y: y)]
    }

    nonisolated public init<X: Plottable & Sendable, Y: Plottable & Sendable, S: Plottable & Sendable>(
        x: PlottableValue<X>, y: PlottableValue<Y>, series: PlottableValue<S>
    ) {
        var entry = TepChartMarkEntry.mark(.line, x: x, y: y)
        entry.series = series.axisValue.labelText
        _tepChartEntries = [entry]
    }
}

public struct AreaMark: ChartContent, Sendable {
    public var _tepChartEntries: [TepChartMarkEntry]

    nonisolated public init<X: Plottable & Sendable, Y: Plottable & Sendable>(
        x: PlottableValue<X>, y: PlottableValue<Y>, stacking: MarkStackingMethod = .standard
    ) {
        var entry = TepChartMarkEntry.mark(.area, x: x, y: y)
        entry.stacking = stacking.stacking
        _tepChartEntries = [entry]
    }

    nonisolated public init<X: Plottable & Sendable, Y: Plottable & Sendable, S: Plottable & Sendable>(
        x: PlottableValue<X>, y: PlottableValue<Y>, series: PlottableValue<S>, stacking: MarkStackingMethod = .standard
    ) {
        self.init(x: x, y: y, stacking: stacking)
        _tepChartEntries[0].series = series.axisValue.labelText
    }

    nonisolated public init<X: Plottable & Sendable, Y: Plottable & Sendable>(
        x: PlottableValue<X>, yStart: PlottableValue<Y>, yEnd: PlottableValue<Y>
    ) {
        _tepChartEntries = [.mark(.area, x: x, yStart: yStart, yEnd: yEnd)]
    }
}

public struct PointMark: ChartContent, Sendable {
    public var _tepChartEntries: [TepChartMarkEntry]

    nonisolated public init<X: Plottable & Sendable, Y: Plottable & Sendable>(x: PlottableValue<X>, y: PlottableValue<Y>) {
        _tepChartEntries = [.mark(.point, x: x, y: y)]
    }
}

public struct RuleMark: ChartContent, Sendable {
    public var _tepChartEntries: [TepChartMarkEntry]

    nonisolated public init<Y: Plottable & Sendable>(y: PlottableValue<Y>) {
        _tepChartEntries = [.mark(.rule, x: nil as PlottableValue<Double>?, y: y)]
    }

    nonisolated public init<X: Plottable & Sendable>(x: PlottableValue<X>) {
        _tepChartEntries = [.mark(.rule, x: x, y: nil as PlottableValue<Double>?)]
    }

    nonisolated public init<X: Plottable & Sendable, Y: Plottable & Sendable>(
        xStart: PlottableValue<X>, xEnd: PlottableValue<X>, y: PlottableValue<Y>
    ) {
        _tepChartEntries = [.mark(.rule, xStart: xStart, xEnd: xEnd, y: y)]
    }

    nonisolated public init<X: Plottable & Sendable, Y: Plottable & Sendable>(
        x: PlottableValue<X>, yStart: PlottableValue<Y>, yEnd: PlottableValue<Y>
    ) {
        _tepChartEntries = [.mark(.rule, x: x, yStart: yStart, yEnd: yEnd)]
    }
}

public struct SectorMark: ChartContent, Sendable {
    public var _tepChartEntries: [TepChartMarkEntry]

    nonisolated public init<A: Plottable & Sendable>(
        angle: PlottableValue<A>,
        innerRadius: MarkRatio = .ratio(0),
        outerRadius: MarkRatio = .ratio(1),
        angularInset: CGFloat = 0
    ) {
        self._tepChartEntries = [
            TepChartMarkEntry(
                kind: .sector,
                angle: angle.axisValue.numericValue ?? 0,
                innerRadiusRatio: innerRadius.ratioValue,
                outerRadiusRatio: outerRadius.ratioValue,
                angularInset: Double(angularInset)
            )
        ]
    }
}

// MARK: - ChartContent Modifiers

public enum AnnotationOverflowResolutionScope: String, Equatable, Hashable, Sendable {
    case automatic
    case chart
    case plot
}

public enum AnnotationOverflowResolutionStrategy: Equatable, Hashable, Sendable {
    case automatic
    case disabled
    case fit(to: AnnotationOverflowResolutionScope)
    case padScale
}

public struct AnnotationOverflowResolution: Equatable, Hashable, Sendable {
    public var x: AnnotationOverflowResolutionStrategy
    public var y: AnnotationOverflowResolutionStrategy

    nonisolated public init(
        x: AnnotationOverflowResolutionStrategy = .automatic,
        y: AnnotationOverflowResolutionStrategy = .automatic
    ) {
        self.x = x
        self.y = y
    }
}

public extension ChartContent {
    nonisolated func foregroundStyle(_ color: Color) -> AnyChartContent {
        AnyChartContent(_tepChartEntries.map { entry in
            var copy = entry
            copy.color = color
            return copy
        })
    }

    nonisolated func foregroundStyle<S: ShapeStyle>(_ style: S) -> AnyChartContent {
        let color = (style as? Color) ?? style.resolvedColorValue.map { Color($0) } ?? Color.accentColor
        return foregroundStyle(color)
    }

    nonisolated func foregroundStyle<V: Plottable & Sendable>(by value: PlottableValue<V>) -> AnyChartContent {
        let group = value.axisValue.labelText
        return AnyChartContent(_tepChartEntries.map { entry in
            var copy = entry
            copy.foregroundGroup = group
            return copy
        })
    }

    nonisolated func position<V: Plottable & Sendable>(by value: PlottableValue<V>) -> AnyChartContent {
        let group = value.axisValue.labelText
        return AnyChartContent(_tepChartEntries.map { entry in
            var copy = entry
            copy.positionGroup = group
            return copy
        })
    }

    nonisolated func lineStyle(_ style: StrokeStyle) -> AnyChartContent {
        AnyChartContent(_tepChartEntries.map { entry in
            var copy = entry
            copy.lineWidth = style.lineWidth
            copy.dash = style.dash
            copy.lineStyle = style
            return copy
        })
    }

    nonisolated func interpolationMethod(_ method: InterpolationMethod) -> AnyChartContent {
        AnyChartContent(_tepChartEntries.map { entry in
            var copy = entry
            copy.interpolation = method
            return copy
        })
    }

    nonisolated func symbol(_ shape: BasicChartSymbolShape) -> AnyChartContent {
        AnyChartContent(_tepChartEntries.map { entry in
            var copy = entry
            copy.symbol = shape.rawValue
            return copy
        })
    }

    nonisolated func symbol<V: Plottable & Sendable>(by value: PlottableValue<V>) -> AnyChartContent {
        let group = value.axisValue.labelText
        return AnyChartContent(_tepChartEntries.map { entry in
            var copy = entry
            copy.symbolGroup = group
            return copy
        })
    }

    nonisolated func symbolSize(_ size: CGFloat) -> AnyChartContent {
        let r = max(2.0, sqrt(max(1.0, Double(size))))
        return AnyChartContent(_tepChartEntries.map { entry in
            var copy = entry
            copy.symbolSize = r
            return copy
        })
    }

    nonisolated func cornerRadius(_ radius: CGFloat) -> AnyChartContent {
        AnyChartContent(_tepChartEntries.map { entry in
            var copy = entry
            copy.cornerRadius = Double(radius)
            copy.hasCornerRadius = true
            return copy
        })
    }

    nonisolated func opacity(_ opacity: Double) -> AnyChartContent {
        AnyChartContent(_tepChartEntries.map { entry in
            var copy = entry
            copy.opacity = opacity
            return copy
        })
    }

    nonisolated func annotation<V: View>(
        position: AnnotationPosition = .automatic,
        alignment: Alignment = .center,
        spacing: CGFloat? = nil,
        overflowResolution: AnnotationOverflowResolution = .init(),
        @ViewBuilder content: () -> V
    ) -> AnyChartContent {
        _ = overflowResolution
        let place: TepChartAnnotation.Place = switch position {
        case .automatic, .top, .topLeading, .topTrailing: .above
        case .bottom, .bottomLeading, .bottomTrailing: .below
        case .leading: .leading
        case .trailing: .trailing
        case .overlay: .center
        }
        let end: Double = switch position {
        case .topLeading, .bottomLeading: 0
        case .topTrailing, .bottomTrailing: 1
        default: alignment.horizontal == .leading ? 0 : alignment.horizontal == .trailing ? 1 : 0.5
        }
        let lines = _drawnText(in: content())
        guard !lines.isEmpty, var last = _tepChartEntries.last else { return AnyChartContent(_tepChartEntries) }
        last.annotation = TepChartAnnotation(lines: lines, place: place, spacing: Double(spacing ?? 3), alignment: end)
        return AnyChartContent(_tepChartEntries.dropLast() + [last])
    }
}

// MARK: - Axes, Proxy & Chart View

/// The range of an axis that follows from the values.
public struct AutomaticScaleDomain: Sendable {
    let includesZero: Bool

    nonisolated public static var automatic: AutomaticScaleDomain { automatic() }
    nonisolated public static func automatic(includesZero: Bool? = nil, reversed: Bool? = nil) -> AutomaticScaleDomain {
        AutomaticScaleDomain(includesZero: includesZero ?? true)
    }
}

/// What is in `.chartXAxis { }`, and what is in an `AxisMarks { }`.
public protocol ChartAxisContent {
    nonisolated var _axisMarks: [TepChartAxisMarks] { get }
    nonisolated var _axisParts: [TepChartAxisPart] { get }
}

public extension ChartAxisContent {
    nonisolated var _axisMarks: [TepChartAxisMarks] { [] }
    nonisolated var _axisParts: [TepChartAxisPart] { [] }
}

public typealias AxisContent = ChartAxisContent
public typealias AxisMark = ChartAxisContent
public typealias AxisContentBuilder = ChartAxisContentBuilder
public typealias AxisMarkBuilder = ChartAxisContentBuilder
public typealias AnyAxisContent = AnyChartAxisContent
public typealias AnyAxisMark = AnyChartAxisContent
public typealias AxisMarkPosition = AnnotationPosition

public struct AnyChartAxisContent: ChartAxisContent, Sendable {
    public let _axisMarks: [TepChartAxisMarks]
    public let _axisParts: [TepChartAxisPart]

    nonisolated public init() {
        _axisMarks = []
        _axisParts = []
    }

    nonisolated public init(_ content: some ChartAxisContent) {
        _axisMarks = content._axisMarks
        _axisParts = content._axisParts
    }

    nonisolated init(_ one: AnyChartAxisContent, _ two: AnyChartAxisContent) {
        _axisMarks = one._axisMarks + two._axisMarks
        _axisParts = one._axisParts + two._axisParts
    }
}

public enum AxisMarkPreset: Equatable, Hashable, Sendable {
    case automatic, extended, aligned, inset
}

public struct AxisMarkValues: Equatable, Sendable {
    let values: TepChartAxisValues

    nonisolated init(_ values: TepChartAxisValues) { self.values = values }

    nonisolated public init(desiredCount: Int? = nil, explicitValues: [Double]? = nil) {
        values = explicitValues.map { .explicit($0.map { .numeric($0) }) } ?? .automatic(count: desiredCount)
    }

    nonisolated public static var automatic: AxisMarkValues { AxisMarkValues() }

    nonisolated public static func automatic(
        desiredCount: Int? = nil, roundLowerBound: Bool? = nil, roundUpperBound: Bool? = nil
    ) -> AxisMarkValues {
        AxisMarkValues(desiredCount: desiredCount)
    }

    nonisolated public static func stride<P: Plottable>(
        by step: P, roundLowerBound: Bool? = nil, roundUpperBound: Bool? = nil
    ) -> AxisMarkValues {
        AxisMarkValues(step.tepChartAxisValue.numericValue.map { .stride($0) } ?? .automatic(count: nil))
    }

    nonisolated public static func stride(
        by component: Calendar.Component, count: Int = 1, roundLowerBound: Bool? = nil, roundUpperBound: Bool? = nil, calendar: Calendar? = nil
    ) -> AxisMarkValues {
        AxisMarkValues(.dates(component, count: count))
    }
}

public struct AxisValue: Sendable {
    public let index: Int
    public let count: Int
    private let value: TepChartAxisValue?

    nonisolated public init(
        index: Int = 0,
        count: Int = 1,
        numericValue: Double? = nil,
        dateValue: Date? = nil,
        stringValue: String? = nil
    ) {
        self.index = index
        self.count = count
        value = dateValue.map { .date($0) } ?? numericValue.map { .numeric($0) } ?? stringValue.map { .categorical($0) }
    }

    nonisolated init(_ tick: TepChartTick) {
        index = tick.index
        count = tick.count
        value = tick.value
    }

    nonisolated public func `as`<T>(_ type: T.Type) -> T? { value?.converted(to: type) }
}

extension TepChartAxisValue {
    nonisolated func converted<T>(to type: T.Type) -> T? {
        switch self {
        case .categorical(let name): return name as? T
        case .date(let date): return date as? T
        case .numeric(let number):
            if type == Double.self { return number as? T }
            if type == CGFloat.self { return CGFloat(number) as? T }
            if type == Float.self { return Float(number) as? T }
            if type == Decimal.self { return Decimal(number) as? T }
            guard let whole = Int64(exactly: number.rounded()) else { return nil }
            if type == Int.self { return Int(exactly: whole) as? T }
            if type == Int64.self { return whole as? T }
            if type == Int32.self { return Int32(exactly: whole) as? T }
            return nil
        }
    }
}

public enum AxisValueLabelCollisionResolution: String, Equatable, Hashable, Sendable {
    case automatic
    case greedy
    case disabled
}

public enum AxisValueLabelOrientation: String, Equatable, Hashable, Sendable {
    case automatic
    case horizontal
    case vertical
    case verticalReversed
}

public struct AxisGridLine: ChartAxisContent, Sendable {
    private let centered: Bool?
    private let stroke: StrokeStyle?
    private var color: Color?

    nonisolated public init(centered: Bool? = nil, stroke: StrokeStyle? = nil) {
        self.centered = centered
        self.stroke = stroke
    }

    nonisolated public var _axisParts: [TepChartAxisPart] { [.gridLine(centered: centered, stroke: stroke, color: color)] }

    nonisolated public func foregroundStyle(_ style: some ShapeStyle) -> AxisGridLine {
        var line = self
        line.color = style.resolvedColorValue.map { Color($0) }
        return line
    }
}

public struct AxisTick: ChartAxisContent, Sendable {
    private let centered: Bool?
    private let length: CGFloat?
    private let stroke: StrokeStyle?
    private var color: Color?

    nonisolated public init(centered: Bool? = nil, length: CGFloat? = nil, stroke: StrokeStyle? = nil) {
        self.centered = centered
        self.length = length
        self.stroke = stroke
    }

    nonisolated public var _axisParts: [TepChartAxisPart] {
        [.tick(centered: centered, length: length.map { Double($0) }, stroke: stroke, color: color)]
    }

    nonisolated public func foregroundStyle(_ style: some ShapeStyle) -> AxisTick {
        var tick = self
        tick.color = style.resolvedColorValue.map { Color($0) }
        return tick
    }
}

/// Shows the texts of its content. Other views in it aren't drawn.
public struct AxisValueLabel: ChartAxisContent, Sendable {
    private var label = TepChartAxisLabel()

    nonisolated public var _axisParts: [TepChartAxisPart] { [.label(label)] }

    nonisolated public init(
        centered: Bool? = nil, anchor: UnitPoint? = nil, multiLabelAlignment: Alignment? = nil,
        collisionResolution: AxisValueLabelCollisionResolution = .automatic, offsetsMarks: Bool? = nil,
        orientation: AxisValueLabelOrientation = .automatic, horizontalSpacing: CGFloat? = nil, verticalSpacing: CGFloat? = nil
    ) {
        label.isCentered = centered
        label.allowsOverlap = collisionResolution == .disabled
        label.spacing = (horizontalSpacing ?? verticalSpacing).map { Double($0) }
    }

    @_disfavoredOverload
    nonisolated public init<S: StringProtocol>(_ text: S) { label.lines = [_DrawnText(String(text))] }

    nonisolated public init(_ key: LocalizedStringKey) { label.lines = [_DrawnText(key.stringValue)] }

    nonisolated public init<V: View>(
        centered: Bool? = nil,
        anchor: UnitPoint? = nil,
        multiLabelAlignment: Alignment? = nil,
        collisionResolution: AxisValueLabelCollisionResolution = .automatic,
        offsetsMarks: Bool? = nil,
        horizontalSpacing: CGFloat? = nil,
        verticalSpacing: CGFloat? = nil,
        orientation: AxisValueLabelOrientation = .automatic,
        @ViewBuilder content: () -> V
    ) {
        self.init(centered: centered, collisionResolution: collisionResolution, horizontalSpacing: horizontalSpacing, verticalSpacing: verticalSpacing)
        label.lines = _drawnText(in: content())
    }

    nonisolated public init<F: FormatStyle & Sendable>(
        format: F,
        centered: Bool? = nil,
        anchor: UnitPoint? = nil,
        multiLabelAlignment: Alignment? = nil,
        collisionResolution: AxisValueLabelCollisionResolution = .automatic,
        offsetsMarks: Bool? = nil,
        horizontalSpacing: CGFloat? = nil,
        verticalSpacing: CGFloat? = nil,
        orientation: AxisValueLabelOrientation = .automatic
    ) where F.FormatOutput == String {
        self.init(centered: centered, collisionResolution: collisionResolution, horizontalSpacing: horizontalSpacing, verticalSpacing: verticalSpacing)
        label.format = { $0.converted(to: F.FormatInput.self).map(format.format) }
    }

    nonisolated public func font(_ font: Font?) -> AxisValueLabel {
        var copy = self
        copy.label.size = font?.pointSize
        return copy
    }

    nonisolated public func foregroundStyle(_ style: some ShapeStyle) -> AxisValueLabel {
        var copy = self
        copy.label.color = style.resolvedColorValue.map { Color($0) }
        return copy
    }
}

public struct AxisMarks: ChartAxisContent, Sendable {
    public let _axisMarks: [TepChartAxisMarks]

    nonisolated private init(
        _ position: AxisMarkPosition, _ values: TepChartAxisValues, parts: @escaping @Sendable (TepChartTick) -> [TepChartAxisPart]
    ) {
        _axisMarks = [TepChartAxisMarks(isOpposite: position == .trailing || position == .top, values: values, parts: parts)]
    }

    /// Lines, ticks and `label`.
    nonisolated private static func usual(_ stroke: StrokeStyle?, _ label: AxisValueLabel = AxisValueLabel()) -> @Sendable (TepChartTick) -> [TepChartAxisPart] {
        { _ in AxisGridLine(stroke: stroke)._axisParts + AxisTick(stroke: stroke)._axisParts + label._axisParts }
    }

    nonisolated public init(
        preset: AxisMarkPreset = .automatic, position: AxisMarkPosition = .automatic,
        values: AxisMarkValues = .automatic, stroke: StrokeStyle? = nil
    ) {
        self.init(position, values.values, parts: Self.usual(stroke))
    }

    nonisolated public init<Value: Plottable>(
        preset: AxisMarkPreset = .automatic, position: AxisMarkPosition = .automatic, values: [Value], stroke: StrokeStyle? = nil
    ) {
        self.init(position, .explicit(values.map(\.tepChartAxisValue)), parts: Self.usual(stroke))
    }

    nonisolated public init<F: FormatStyle & Sendable>(
        format: F, preset: AxisMarkPreset = .automatic, position: AxisMarkPosition = .automatic,
        values: AxisMarkValues = .automatic, stroke: StrokeStyle? = nil
    ) where F.FormatOutput == String {
        self.init(position, values.values, parts: Self.usual(stroke, AxisValueLabel(format: format)))
    }

    nonisolated public init<F: FormatStyle & Sendable, Value: Plottable>(
        format: F, preset: AxisMarkPreset = .automatic, position: AxisMarkPosition = .automatic,
        values: [Value], stroke: StrokeStyle? = nil
    ) where F.FormatOutput == String {
        self.init(position, .explicit(values.map(\.tepChartAxisValue)), parts: Self.usual(stroke, AxisValueLabel(format: format)))
    }

    nonisolated public init<A: ChartAxisContent>(
        preset: AxisMarkPreset = .automatic, position: AxisMarkPosition = .automatic, values: AxisMarkValues = .automatic,
        @ChartAxisContentBuilder content: @escaping (AxisValue) -> A
    ) {
        nonisolated(unsafe) let content = content
        self.init(position, values.values, parts: { content(AxisValue($0))._axisParts })
    }

    nonisolated public init<A: ChartAxisContent, Value: Plottable>(
        preset: AxisMarkPreset = .automatic, position: AxisMarkPosition = .automatic, values: [Value],
        @ChartAxisContentBuilder content: @escaping (AxisValue) -> A
    ) {
        nonisolated(unsafe) let content = content
        self.init(position, .explicit(values.map(\.tepChartAxisValue)), parts: { content(AxisValue($0))._axisParts })
    }
}

/// Turns places in a chart's plot into values, and values into places.
public struct ChartProxy: Sendable {
    /// Of the whole plot, also of what isn't scrolled to.
    public let plotSize: CGSize
    public let plotFrame: Anchor<CGRect>?
    /// The part of the chart in which the plot shows.
    public let plotContainerFrame: Anchor<CGRect>?
    let x: TepChartScale
    let y: TepChartScale
    /// The sum of the sectors.
    private var total = 0.0
    nonisolated(unsafe) private var selection = ChartSelection()

    nonisolated public init(
        plotSize: CGSize = CGSize(width: 300, height: 200),
        xDomain: ClosedRange<Double>? = nil,
        yDomain: ClosedRange<Double>? = nil
    ) {
        self.plotSize = plotSize
        plotFrame = Anchor<CGRect>._make(frame: CGRect(origin: .zero, size: plotSize), source: .bounds)
        plotContainerFrame = plotFrame
        var x = TepChartScale(values: [], fixed: xDomain ?? 0...1, order: nil, includesZero: false, rounds: false), y = x
        (x.start, x.end) = (0, plotSize.width)
        y.domain = yDomain ?? 0...1
        (y.start, y.end) = (plotSize.height, 0)
        (self.x, self.y) = (x, y)
    }

    /// For a chart whose own frame on the screen is `frame`, and whose plot is scrolled by `scrolled`.
    nonisolated init(
        _ layout: TepChartLayout, _ entries: [TepChartMarkEntry] = [], in frame: CGRect, scrolled: CGPoint = .zero, select: ChartSelection = ChartSelection()
    ) {
        let plot = layout.plot
        plotSize = plot.size
        plotFrame = Anchor<CGRect>._make(frame: plot.offsetBy(dx: frame.minX - scrolled.x, dy: frame.minY - scrolled.y), source: .bounds)
        plotContainerFrame = Anchor<CGRect>._make(frame: layout.viewport.offsetBy(dx: frame.minX, dy: frame.minY), source: .bounds)
        total = entries.reduce(0) { $0 + ($1.kind == .sector ? max(0, $1.angle ?? 0) : 0) }
        selection = select
        var x = layout.x, y = layout.y
        (x.start, x.end) = (x.start - plot.minX, x.end - plot.minX)
        (y.start, y.end) = (y.start - plot.minY, y.end - plot.minY)
        (self.x, self.y) = (x, y)
    }

    public var plotAreaSize: CGSize { plotSize }
    public var plotAreaFrame: Anchor<CGRect> { plotFrame! }

    nonisolated public func value<T: Plottable>(atX position: CGFloat, as type: T.Type = T.self) -> T? {
        x.value(at: Double(position))?.converted(to: type)
    }

    nonisolated public func value<T: Plottable>(atY position: CGFloat, as type: T.Type = T.self) -> T? {
        y.value(at: Double(position))?.converted(to: type)
    }

    nonisolated public func value<X: Plottable, Y: Plottable>(at position: CGPoint, as type: (X, Y).Type = (X, Y).self) -> (X, Y)? {
        guard let x: X = value(atX: position.x), let y: Y = value(atY: position.y) else { return nil }
        return (x, y)
    }

    nonisolated public func position<P: Plottable>(forX value: P) -> CGFloat? { x.place(value.tepChartAxisValue).map { CGFloat($0) } }
    nonisolated public func position<P: Plottable>(forY value: P) -> CGFloat? { y.place(value.tepChartAxisValue).map { CGFloat($0) } }

    nonisolated public func position<X: Plottable, Y: Plottable>(for value: (x: X, y: Y)) -> CGPoint? {
        guard let x = position(forX: value.x), let y = position(forY: value.y) else { return nil }
        return CGPoint(x: x, y: y)
    }

    /// What a category has for itself. A number has no width.
    nonisolated public func positionRange<P: Plottable>(forX value: P) -> ClosedRange<CGFloat>? { Self.range(x, value) }
    nonisolated public func positionRange<P: Plottable>(forY value: P) -> ClosedRange<CGFloat>? { Self.range(y, value) }

    nonisolated public func positionRange<X: Plottable, Y: Plottable>(for value: (x: X, y: Y)) -> CGRect? {
        guard let x = positionRange(forX: value.x), let y = positionRange(forY: value.y) else { return nil }
        return CGRect(x: x.lowerBound, y: y.lowerBound, width: x.upperBound - x.lowerBound, height: y.upperBound - y.lowerBound)
    }

    nonisolated private static func range<P: Plottable>(_ scale: TepChartScale, _ value: P) -> ClosedRange<CGFloat>? {
        guard let place = scale.place(value.tepChartAxisValue) else { return nil }
        let half = scale.isCategorical ? scale.band / 2 : 0
        return CGFloat(place - half)...CGFloat(place + half)
    }

    /// The ends of an axis of numbers or dates, or all categories.
    nonisolated public func xDomain<P: Plottable>(dataType: P.Type) -> [P] { Self.domain(x) }
    nonisolated public func yDomain<P: Plottable>(dataType: P.Type) -> [P] { Self.domain(y) }

    nonisolated private static func domain<P: Plottable>(_ scale: TepChartScale) -> [P] {
        if scale.isCategorical { return scale.categories.compactMap { TepChartAxisValue.categorical($0).converted(to: P.self) } }
        return [scale.domain.lowerBound, scale.domain.upperBound].compactMap { number in
            (scale.isDate ? TepChartAxisValue.date(Date(timeIntervalSince1970: number)) : .numeric(number)).converted(to: P.self)
        }
    }

    /// Clockwise from the top.
    nonisolated public func angle(at position: CGPoint) -> Angle {
        let turn = atan2(Double(position.x - plotSize.width / 2), Double(plotSize.height / 2 - position.y))
        return .radians(turn < 0 ? turn + 2 * .pi : turn)
    }

    nonisolated public func value<P: Plottable>(atAngle angle: Angle, as type: P.Type = P.self) -> P? { value(atAngle: angle).converted(to: type) }
    nonisolated private func value(atAngle angle: Angle) -> TepChartAxisValue { .numeric(angle.degrees / 360 * total) }

    // These set what the app gave to `chartXSelection` and the others.

    nonisolated public func selectXValue(at xPosition: CGFloat) { Self.select(x, xPosition, selection.xValue) }
    nonisolated public func selectYValue(at yPosition: CGFloat) { Self.select(y, yPosition, selection.yValue) }
    nonisolated public func selectAngleValue(at angle: Angle) { for select in selection.angle { select(value(atAngle: angle)) } }

    nonisolated public func selectXRange(from: CGFloat, to: CGFloat) {
        for select in selection.xRange { select(Self.ends(x, from, to)) }
    }

    nonisolated public func selectYRange(from: CGFloat, to: CGFloat) {
        for select in selection.yRange { select(Self.ends(y, from, to)) }
    }

    nonisolated private static func select(_ scale: TepChartScale, _ place: CGFloat, _ selections: [(TepChartAxisValue?) -> Void]) {
        // Beyond the last category is still the last.
        let place = scale.isCategorical ? min(Double(place), max(scale.start, scale.end)) : Double(place)
        guard let value = scale.value(at: place) else { return }
        for select in selections { select(value) }
    }

    nonisolated private static func ends(_ scale: TepChartScale, _ from: CGFloat, _ to: CGFloat) -> (TepChartAxisValue, TepChartAxisValue)? {
        guard let one = scale.value(at: Double(from)), let two = scale.value(at: Double(to)) else { return nil }
        return (one, two)
    }
}

/// What the modifiers around a chart say, from the outside in. Those on the chart itself come after them.
struct ChartEdits {
    var edits: [(inout TepChartConfiguration) -> Void] = []
    var overlays: [ChartLayer] = []
    var selection = ChartSelection()
    var scrolling = ChartScrolling()
}

private struct ChartEditsKey: EnvironmentKey {
    static var defaultValue: ChartEdits { ChartEdits() }
}

extension EnvironmentValues {
    var chartEdits: ChartEdits {
        get { self[ChartEditsKey.self] }
        set { self[ChartEditsKey.self] = newValue }
    }
}

/// A `chartOverlay` or `chartBackground`.
struct ChartLayer {
    var isBehind: Bool
    var alignment: Alignment
    var content: (ChartProxy) -> AnyView
}

public struct Chart<Content: ChartContent>: View {
    public let entries: [TepChartMarkEntry]
    public var configuration: TepChartConfiguration
    private var own = ChartEdits()
    @Environment(\.chartEdits) private var outer
    /// How far the plot is scrolled, where an overlay has to know.
    @State private var scrolled = CGPoint.zero

    public init(@ChartContentBuilder content: () -> Content) {
        self.entries = content()._tepChartEntries
        self.configuration = TepChartConfiguration()
    }

    public init<Data: RandomAccessCollection>(
        _ data: Data,
        @ChartContentBuilder content: (Data.Element) -> Content
    ) where Data.Element: Identifiable {
        self.entries = data.flatMap { content($0)._tepChartEntries }
        self.configuration = TepChartConfiguration()
    }

    public init<Data: RandomAccessCollection, ID: Hashable>(
        _ data: Data,
        id: KeyPath<Data.Element, ID>,
        @ChartContentBuilder content: (Data.Element) -> Content
    ) {
        _ = id
        self.entries = data.flatMap { content($0)._tepChartEntries }
        self.configuration = TepChartConfiguration()
    }

    init(entries: [TepChartMarkEntry], configuration: TepChartConfiguration) {
        self.entries = entries
        self.configuration = configuration
    }

    public var body: some View {
        var configuration = configuration
        for edit in outer.edits + own.edits { edit(&configuration) }
        let layers = outer.overlays + own.overlays, selection = outer.selection
        // A pie has no axes to scroll along.
        let scrolls = (configuration.scrollsX || configuration.scrollsY) && !entries.isEmpty && !entries.contains { $0.kind == .sector }
        let canvas = TepChartCanvasView(entries: entries, configuration: configuration)
        return Group {
            if layers.isEmpty, selection.isEmpty, !scrolls {
                canvas
            } else {
                GeometryReader { geometry in
                    let layout = TepChartRenderer.layout(entries: entries, configuration: configuration, size: geometry.size)
                    let proxy = ChartProxy(
                        layout, entries, in: geometry.frame(in: .global), scrolled: scrolls ? scrolled : .zero, select: selection)
                    ZStack(alignment: .topLeading) {
                        Self.layers(layers.filter(\.isBehind), proxy, geometry.size)
                        if scrolls {
                            TepCore.Canvas { context, size in
                                TepChartRenderer.draw(.fixed, of: layout, entries: entries, configuration: configuration, size: size, into: &context)
                            }
                            ChartScrollArea(
                                entries: entries, configuration: configuration, layout: layout, size: geometry.size,
                                scrolling: outer.scrolling, selection: selection,
                                moved: layers.isEmpty ? nil : { place in if place != scrolled { scrolled = place } }
                            )
                        } else {
                            canvas
                            if !selection.isEmpty {
                                ChartSelectionArea(proxy: proxy, selection: selection)
                                    .frame(width: layout.plot.width, height: layout.plot.height)
                                    .padding(.leading, layout.plot.minX).padding(.top, layout.plot.minY)
                            }
                        }
                        Self.layers(layers.filter { !$0.isBehind }, proxy, geometry.size)
                    }
                }
            }
        }
    }

    private static func layers(_ layers: [ChartLayer], _ proxy: ChartProxy, _ size: CGSize) -> some View {
        TepCore.ForEach(Array(layers.enumerated()), id: \.offset) { _, layer in
            layer.content(proxy).frame(width: size.width, height: size.height, alignment: layer.alignment)
        }
    }

    /// Changes this chart, also where a modifier further out says something else.
    private func edited(_ edit: @escaping (inout TepChartConfiguration) -> Void) -> Chart<Content> {
        var copy = self
        edit(&copy.configuration)
        copy.own.edits.append(edit)
        return copy
    }

    public func chartXAxis(_ visibility: Visibility) -> Chart<Content> {
        edited { $0.showXAxis = visibility != .hidden }
    }

    public func chartYAxis(_ visibility: Visibility) -> Chart<Content> {
        edited { $0.showYAxis = visibility != .hidden }
    }

    public func chartXAxis<A: ChartAxisContent>(@ChartAxisContentBuilder content: () -> A) -> Chart<Content> {
        let axis = TepChartAxis(content()._axisMarks)
        return edited { $0.xAxis = axis }
    }

    public func chartYAxis<A: ChartAxisContent>(@ChartAxisContentBuilder content: () -> A) -> Chart<Content> {
        let axis = TepChartAxis(content()._axisMarks)
        return edited { $0.yAxis = axis }
    }

    public func chartLegend(_ visibility: Visibility) -> Chart<Content> {
        edited { $0.showLegend = visibility == .automatic ? nil : visibility == .visible }
    }

    public func chartLegend(position: AnnotationPosition, alignment: Alignment? = nil, spacing: CGFloat? = nil) -> Chart<Content> {
        edited { 
            $0.showLegend = true
            $0.legendIsBelow = ![.top, .topLeading, .topTrailing].contains(position)
         }
    }

    public func chartXScale<P: Plottable & Comparable>(domain: ClosedRange<P>) -> Chart<Content> {
        let range = _chartRange(domain)
        return edited { $0.xDomain = range }
    }

    public func chartYScale<P: Plottable & Comparable>(domain: ClosedRange<P>) -> Chart<Content> {
        let range = _chartRange(domain)
        return edited { $0.yDomain = range }
    }

    public func chartXScale(domain: AutomaticScaleDomain) -> Chart<Content> {
        edited { $0.xIncludesZero = domain.includesZero }
    }

    public func chartYScale(domain: AutomaticScaleDomain) -> Chart<Content> {
        edited { $0.yIncludesZero = domain.includesZero }
    }

    public func chartXScale<P: Plottable>(domain: [P]) -> Chart<Content> {
        edited { _chartSet(domain, &$0.xDomain, &$0.xCategories) }
    }

    public func chartYScale<P: Plottable>(domain: [P]) -> Chart<Content> {
        edited { _chartSet(domain, &$0.yDomain, &$0.yCategories) }
    }

    public func chartForegroundStyleScale<P: Plottable, S: ShapeStyle>(_ mapping: KeyValuePairs<P, S>) -> Chart<Content> {
        let colors = _chartColors(mapping.map { ($0.key, $0.value) })
        return edited { $0.foregroundStyleMapping.merge(colors) { $1 } }
    }

    public func chartForegroundStyleScale<P: Plottable, S: ShapeStyle>(domain: [P], range: [S]) -> Chart<Content> {
        let colors = _chartColors(Array(zip(domain, range)))
        return edited { $0.foregroundStyleMapping.merge(colors) { $1 } }
    }

    public func chartXAxisLabel(_ labelKey: TepCore.LocalizedStringKey) -> Chart<Content> {
        edited { $0.xAxisLabel = labelKey.stringValue }
    }

    public func chartYAxisLabel(_ labelKey: TepCore.LocalizedStringKey) -> Chart<Content> {
        edited { $0.yAxisLabel = labelKey.stringValue }
    }

    @_disfavoredOverload
    public func chartXAxisLabel<S: StringProtocol>(_ label: S) -> Chart<Content> {
        edited { $0.xAxisLabel = String(label) }
    }

    @_disfavoredOverload
    public func chartYAxisLabel<S: StringProtocol>(_ label: S) -> Chart<Content> {
        edited { $0.yAxisLabel = String(label) }
    }

    public func chartOverlay<V: View>(alignment: Alignment = .center, @ViewBuilder content: @escaping (ChartProxy) -> V) -> Chart<Content> {
        var copy = self
        copy.own.overlays.append(ChartLayer(isBehind: false, alignment: alignment) { AnyView(content($0)) })
        return copy
    }

    public func chartBackground<V: View>(alignment: Alignment = .center, @ViewBuilder content: @escaping (ChartProxy) -> V) -> Chart<Content> {
        var copy = self
        copy.own.overlays.append(ChartLayer(isBehind: true, alignment: alignment) { AnyView(content($0)) })
        return copy
    }
}

@resultBuilder
public struct ChartAxisContentBuilder {
    nonisolated public static func buildExpression<A: ChartAxisContent>(_ expression: A) -> AnyChartAxisContent { AnyChartAxisContent(expression) }
    nonisolated public static func buildBlock() -> AnyChartAxisContent { AnyChartAxisContent() }
    nonisolated public static func buildPartialBlock(first: AnyChartAxisContent) -> AnyChartAxisContent { first }
    nonisolated public static func buildPartialBlock(accumulated: AnyChartAxisContent, next: AnyChartAxisContent) -> AnyChartAxisContent {
        AnyChartAxisContent(accumulated, next)
    }
    nonisolated public static func buildOptional(_ component: AnyChartAxisContent?) -> AnyChartAxisContent { component ?? AnyChartAxisContent() }
    nonisolated public static func buildEither(first component: AnyChartAxisContent) -> AnyChartAxisContent { component }
    nonisolated public static func buildEither(second component: AnyChartAxisContent) -> AnyChartAxisContent { component }
    nonisolated public static func buildLimitedAvailability(_ component: AnyChartAxisContent) -> AnyChartAxisContent { component }
}

/// Colors that a chart's marks get by the group that `foregroundStyle(by:)` names.
private func _chartColors<P: Plottable, S: ShapeStyle>(_ pairs: [(P, S)]) -> [String: Color] {
    Dictionary(pairs.compactMap { value, style in
        style.resolvedColorValue.map { (value.tepChartAxisValue.labelText, Color($0)) }
    }) { $1 }
}

private func _chartRange<P: Plottable & Comparable>(_ range: ClosedRange<P>) -> ClosedRange<Double>? {
    guard let low = range.lowerBound.tepChartAxisValue.numericValue, let high = range.upperBound.tepChartAxisValue.numericValue else { return nil }
    return low...max(low, high)
}

private func _chartSet<P: Plottable>(_ values: [P], _ domain: inout ClosedRange<Double>?, _ categories: inout [String]?) {
    let numbers = values.compactMap(\.tepChartAxisValue.numericValue)
    if let low = numbers.min(), let high = numbers.max() { domain = low...high } else { categories = values.map(\.tepChartAxisValue.labelText) }
}

/// The modifiers of charts for the charts in any view.
public extension View {
    private func editedCharts(_ edit: @escaping (inout TepChartConfiguration) -> Void) -> EnvironmentModifierView<Self> {
        nonisolated(unsafe) let edit = edit
        return transformEnvironment(\.chartEdits) { $0.edits.append(edit) }
    }

    func chartXAxis(_ visibility: Visibility) -> EnvironmentModifierView<Self> {
        editedCharts { $0.showXAxis = visibility != .hidden }
    }

    func chartYAxis(_ visibility: Visibility) -> EnvironmentModifierView<Self> {
        editedCharts { $0.showYAxis = visibility != .hidden }
    }

    func chartXAxis<A: ChartAxisContent>(@ChartAxisContentBuilder content: () -> A) -> EnvironmentModifierView<Self> {
        let axis = TepChartAxis(content()._axisMarks)
        return editedCharts { $0.xAxis = axis }
    }

    func chartYAxis<A: ChartAxisContent>(@ChartAxisContentBuilder content: () -> A) -> EnvironmentModifierView<Self> {
        let axis = TepChartAxis(content()._axisMarks)
        return editedCharts { $0.yAxis = axis }
    }

    func chartLegend(_ visibility: Visibility) -> EnvironmentModifierView<Self> {
        editedCharts { $0.showLegend = visibility == .automatic ? nil : visibility == .visible }
    }

    func chartLegend(position: AnnotationPosition, alignment: Alignment? = nil, spacing: CGFloat? = nil) -> EnvironmentModifierView<Self> {
        editedCharts { 
            $0.showLegend = true
            $0.legendIsBelow = ![.top, .topLeading, .topTrailing].contains(position)
         }
    }

    func chartXScale<P: Plottable & Comparable>(domain: ClosedRange<P>) -> EnvironmentModifierView<Self> {
        let range = _chartRange(domain)
        return editedCharts { $0.xDomain = range }
    }

    func chartYScale<P: Plottable & Comparable>(domain: ClosedRange<P>) -> EnvironmentModifierView<Self> {
        let range = _chartRange(domain)
        return editedCharts { $0.yDomain = range }
    }

    func chartXScale(domain: AutomaticScaleDomain) -> EnvironmentModifierView<Self> {
        editedCharts { $0.xIncludesZero = domain.includesZero }
    }

    func chartYScale(domain: AutomaticScaleDomain) -> EnvironmentModifierView<Self> {
        editedCharts { $0.yIncludesZero = domain.includesZero }
    }

    func chartXScale<P: Plottable>(domain: [P]) -> EnvironmentModifierView<Self> {
        editedCharts { _chartSet(domain, &$0.xDomain, &$0.xCategories) }
    }

    func chartYScale<P: Plottable>(domain: [P]) -> EnvironmentModifierView<Self> {
        editedCharts { _chartSet(domain, &$0.yDomain, &$0.yCategories) }
    }

    func chartForegroundStyleScale<P: Plottable, S: ShapeStyle>(_ mapping: KeyValuePairs<P, S>) -> EnvironmentModifierView<Self> {
        let colors = _chartColors(mapping.map { ($0.key, $0.value) })
        return editedCharts { $0.foregroundStyleMapping.merge(colors) { $1 } }
    }

    func chartForegroundStyleScale<P: Plottable, S: ShapeStyle>(domain: [P], range: [S]) -> EnvironmentModifierView<Self> {
        let colors = _chartColors(Array(zip(domain, range)))
        return editedCharts { $0.foregroundStyleMapping.merge(colors) { $1 } }
    }

    func chartXAxisLabel(_ labelKey: TepCore.LocalizedStringKey) -> EnvironmentModifierView<Self> {
        editedCharts { $0.xAxisLabel = labelKey.stringValue }
    }

    func chartYAxisLabel(_ labelKey: TepCore.LocalizedStringKey) -> EnvironmentModifierView<Self> {
        editedCharts { $0.yAxisLabel = labelKey.stringValue }
    }

    @_disfavoredOverload
    func chartXAxisLabel<S: StringProtocol>(_ label: S) -> EnvironmentModifierView<Self> {
        editedCharts { $0.xAxisLabel = String(label) }
    }

    @_disfavoredOverload
    func chartYAxisLabel<S: StringProtocol>(_ label: S) -> EnvironmentModifierView<Self> {
        editedCharts { $0.yAxisLabel = String(label) }
    }

    func chartPlotStyle<V: View>(@ViewBuilder content: (Self) -> V) -> V { content(self) }

    func chartOverlay<V: View>(alignment: Alignment = .center, @ViewBuilder content: @escaping (ChartProxy) -> V) -> EnvironmentModifierView<Self> {
        nonisolated(unsafe) let layer = ChartLayer(isBehind: false, alignment: alignment) { AnyView(content($0)) }
        return transformEnvironment(\.chartEdits) { $0.overlays.append(layer) }
    }

    func chartBackground<V: View>(alignment: Alignment = .center, @ViewBuilder content: @escaping (ChartProxy) -> V) -> EnvironmentModifierView<Self> {
        nonisolated(unsafe) let layer = ChartLayer(isBehind: true, alignment: alignment) { AnyView(content($0)) }
        return transformEnvironment(\.chartEdits) { $0.overlays.append(layer) }
    }
}
#endif
