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

    nonisolated public init<X: Plottable & Sendable, Y: Plottable & Sendable>(
        x: PlottableValue<X>,
        y: PlottableValue<Y>,
        width: MarkDimension = .automatic,
        height: MarkDimension = .automatic,
        stacking: MarkStackingMethod = .standard
    ) {
        _ = (width, height, stacking)
        self._tepChartEntries = [
            TepChartMarkEntry(
                kind: .bar,
                xLabel: x.label,
                x: x.axisValue,
                yLabel: y.label,
                y: y.axisValue
            )
        ]
    }

    nonisolated public init<X: Plottable & Sendable, Y: Plottable & Sendable>(
        x: PlottableValue<X>,
        yStart: PlottableValue<Y>,
        yEnd: PlottableValue<Y>,
        width: MarkDimension = .automatic
    ) {
        _ = width
        self._tepChartEntries = [
            TepChartMarkEntry(
                kind: .bar,
                xLabel: x.label,
                x: x.axisValue,
                yLabel: yEnd.label,
                y: yEnd.axisValue,
                yStart: yStart.axisValue,
                yEnd: yEnd.axisValue
            )
        ]
    }
}

public struct LineMark: ChartContent, Sendable {
    public var _tepChartEntries: [TepChartMarkEntry]

    nonisolated public init<X: Plottable & Sendable, Y: Plottable & Sendable>(
        x: PlottableValue<X>,
        y: PlottableValue<Y>
    ) {
        self._tepChartEntries = [
            TepChartMarkEntry(
                kind: .line,
                xLabel: x.label,
                x: x.axisValue,
                yLabel: y.label,
                y: y.axisValue
            )
        ]
    }

    nonisolated public init<X: Plottable & Sendable, Y: Plottable & Sendable, S: Plottable & Sendable>(
        x: PlottableValue<X>,
        y: PlottableValue<Y>,
        series: PlottableValue<S>
    ) {
        self._tepChartEntries = [
            TepChartMarkEntry(
                kind: .line,
                xLabel: x.label,
                x: x.axisValue,
                yLabel: y.label,
                y: y.axisValue,
                series: series.axisValue.labelText
            )
        ]
    }
}

public struct AreaMark: ChartContent, Sendable {
    public var _tepChartEntries: [TepChartMarkEntry]

    nonisolated public init<X: Plottable & Sendable, Y: Plottable & Sendable>(
        x: PlottableValue<X>,
        y: PlottableValue<Y>,
        stacking: MarkStackingMethod = .standard
    ) {
        _ = stacking
        self._tepChartEntries = [
            TepChartMarkEntry(
                kind: .area,
                xLabel: x.label,
                x: x.axisValue,
                yLabel: y.label,
                y: y.axisValue
            )
        ]
    }

    nonisolated public init<X: Plottable & Sendable, Y: Plottable & Sendable>(
        x: PlottableValue<X>,
        yStart: PlottableValue<Y>,
        yEnd: PlottableValue<Y>
    ) {
        self._tepChartEntries = [
            TepChartMarkEntry(
                kind: .area,
                xLabel: x.label,
                x: x.axisValue,
                yLabel: yEnd.label,
                y: yEnd.axisValue,
                yStart: yStart.axisValue,
                yEnd: yEnd.axisValue
            )
        ]
    }
}

public struct PointMark: ChartContent, Sendable {
    public var _tepChartEntries: [TepChartMarkEntry]

    nonisolated public init<X: Plottable & Sendable, Y: Plottable & Sendable>(
        x: PlottableValue<X>,
        y: PlottableValue<Y>
    ) {
        self._tepChartEntries = [
            TepChartMarkEntry(
                kind: .point,
                xLabel: x.label,
                x: x.axisValue,
                yLabel: y.label,
                y: y.axisValue
            )
        ]
    }
}

public struct RuleMark: ChartContent, Sendable {
    public var _tepChartEntries: [TepChartMarkEntry]

    nonisolated public init<Y: Plottable & Sendable>(y: PlottableValue<Y>) {
        self._tepChartEntries = [
            TepChartMarkEntry(kind: .rule, yLabel: y.label, y: y.axisValue)
        ]
    }

    nonisolated public init<X: Plottable & Sendable>(x: PlottableValue<X>) {
        self._tepChartEntries = [
            TepChartMarkEntry(kind: .rule, xLabel: x.label, x: x.axisValue)
        ]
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
        let color = (style as? Color) ?? Color.accentColor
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
            if copy.series == nil { copy.series = group }
            return copy
        })
    }

    nonisolated func lineStyle(_ style: StrokeStyle) -> AnyChartContent {
        AnyChartContent(_tepChartEntries.map { entry in
            var copy = entry
            copy.lineWidth = style.lineWidth
            copy.dash = style.dash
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
        _ = shape
        return AnyChartContent(_tepChartEntries)
    }

    nonisolated func symbol<V: Plottable & Sendable>(by value: PlottableValue<V>) -> AnyChartContent {
        _ = value
        return AnyChartContent(_tepChartEntries)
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
        _ = (position, alignment, spacing, overflowResolution, content)
        return AnyChartContent(_tepChartEntries)
    }
}

// MARK: - Axes, Proxy & Chart View

public protocol ChartAxisContent {}

public struct AnyChartAxisContent: ChartAxisContent, Sendable {
    nonisolated public init() {}
}

public struct AxisMarkValues: Equatable, Sendable {
    public var desiredCount: Int?
    public var explicitValues: [Double]?

    nonisolated public init(desiredCount: Int? = nil, explicitValues: [Double]? = nil) {
        self.desiredCount = desiredCount
        self.explicitValues = explicitValues
    }

    nonisolated public static var automatic: AxisMarkValues {
        AxisMarkValues()
    }

    nonisolated public static func automatic(
        desiredCount: Int? = nil,
        roundLowerBound: Bool = true,
        roundUpperBound: Bool = true
    ) -> AxisMarkValues {
        _ = (roundLowerBound, roundUpperBound)
        return AxisMarkValues(desiredCount: desiredCount)
    }

    nonisolated public static func stride(by count: Double) -> AxisMarkValues {
        _ = count
        return AxisMarkValues()
    }

    nonisolated public static func stride(
        by component: Calendar.Component,
        count: Int = 1
    ) -> AxisMarkValues {
        _ = (component, count)
        return AxisMarkValues()
    }
}

public struct AxisValue: Sendable {
    public let index: Int
    public let count: Int
    private let numericValue: Double?
    private let dateValue: Date?
    private let stringValue: String?

    nonisolated public init(
        index: Int = 0,
        count: Int = 1,
        numericValue: Double? = nil,
        dateValue: Date? = nil,
        stringValue: String? = nil
    ) {
        self.index = index
        self.count = count
        self.numericValue = numericValue
        self.dateValue = dateValue
        self.stringValue = stringValue
    }

    nonisolated public func `as`<T>(_ type: T.Type) -> T? {
        if type == Double.self, let numericValue { return numericValue as? T }
        if type == Int.self, let numericValue { return Int(numericValue.rounded()) as? T }
        if type == CGFloat.self, let numericValue { return CGFloat(numericValue) as? T }
        if type == Date.self, let dateValue { return dateValue as? T }
        if type == String.self, let stringValue { return stringValue as? T }
        return nil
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
    nonisolated public init(
        centered: Bool? = nil,
        stroke: StrokeStyle? = nil
    ) {
        _ = (centered, stroke)
    }
}

public struct AxisTick: ChartAxisContent, Sendable {
    nonisolated public init(
        centered: Bool? = nil,
        length: CGFloat? = nil,
        stroke: StrokeStyle? = nil
    ) {
        _ = (centered, length, stroke)
    }
}

public struct AxisValueLabel: ChartAxisContent, Sendable {
    nonisolated public init() {}
    nonisolated public init(_ text: String) { _ = text }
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
        _ = (centered, anchor, multiLabelAlignment, collisionResolution, offsetsMarks, horizontalSpacing, verticalSpacing, orientation, content)
    }
    nonisolated public init<F: FormatStyle>(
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
        _ = (format, centered, anchor, multiLabelAlignment, collisionResolution, offsetsMarks, horizontalSpacing, verticalSpacing, orientation)
    }

    nonisolated public func font(_ font: Font?) -> AxisValueLabel {
        _ = font
        return self
    }

    nonisolated public func foregroundStyle(_ color: Color) -> AxisValueLabel {
        _ = color
        return self
    }
}

public struct AxisMarks: ChartAxisContent, Sendable {
    nonisolated public init() {}
    nonisolated public init(position: AnnotationPosition = .automatic) { _ = position }
    nonisolated public init(values: [Double]) { _ = values }
    nonisolated public init<A: ChartAxisContent>(
        position: AnnotationPosition = .automatic,
        values: AxisMarkValues = .automatic,
        @ChartAxisContentBuilder content: (AxisValue) -> A
    ) {
        _ = (position, values, content)
    }
    nonisolated public init<A: ChartAxisContent>(
        position: AnnotationPosition = .automatic,
        values: [Double],
        @ChartAxisContentBuilder content: (AxisValue) -> A
    ) {
        _ = (position, values, content)
    }
}

public struct ChartProxy: Sendable {
    public let plotSize: CGSize
    public let plotFrame: Anchor<CGRect>?
    private let xDomain: ClosedRange<Double>?
    private let yDomain: ClosedRange<Double>?

    nonisolated public init(
        plotSize: CGSize = CGSize(width: 300, height: 200),
        xDomain: ClosedRange<Double>? = nil,
        yDomain: ClosedRange<Double>? = nil
    ) {
        self.plotSize = plotSize
        self.plotFrame = Anchor<CGRect>._make(
            frame: CGRect(origin: .zero, size: plotSize),
            source: .bounds
        )
        self.xDomain = xDomain
        self.yDomain = yDomain
    }

    nonisolated public func value<T: Plottable>(atX x: CGFloat, as type: T.Type = T.self) -> T? {
        guard plotSize.width > 0 else { return nil }
        let ratio = max(0.0, min(1.0, Double(x / plotSize.width)))
        let domain = xDomain ?? (0.0...1.0)
        let raw = domain.lowerBound + ratio * (domain.upperBound - domain.lowerBound)
        return Self.convertNumeric(raw, to: type)
    }

    nonisolated public func value<T: Plottable>(atY y: CGFloat, as type: T.Type = T.self) -> T? {
        guard plotSize.height > 0 else { return nil }
        let ratio = max(0.0, min(1.0, 1.0 - Double(y / plotSize.height)))
        let domain = yDomain ?? (0.0...1.0)
        let raw = domain.lowerBound + ratio * (domain.upperBound - domain.lowerBound)
        return Self.convertNumeric(raw, to: type)
    }

    nonisolated private static func convertNumeric<T>(_ raw: Double, to type: T.Type) -> T? {
        if type == Double.self { return raw as? T }
        if type == Int.self { return Int(raw.rounded()) as? T }
        if type == CGFloat.self { return CGFloat(raw) as? T }
        if type == Float.self { return Float(raw) as? T }
        if type == Date.self { return Date(timeIntervalSince1970: raw) as? T }
        return nil
    }
}

public struct Chart<Content: ChartContent>: View {
    public let entries: [TepChartMarkEntry]
    public var configuration: TepChartConfiguration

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
        TepChartCanvasView(entries: entries, configuration: configuration)
    }

    public func chartXAxis(_ visibility: Visibility) -> Chart<Content> {
        var copy = self
        copy.configuration.showXAxis = (visibility != .hidden)
        return copy
    }

    public func chartYAxis(_ visibility: Visibility) -> Chart<Content> {
        var copy = self
        copy.configuration.showYAxis = (visibility != .hidden)
        return copy
    }

    public func chartXAxis<A: ChartAxisContent>(@ChartAxisContentBuilder content: () -> A) -> Chart<Content> {
        _ = content
        return self
    }

    public func chartYAxis<A: ChartAxisContent>(@ChartAxisContentBuilder content: () -> A) -> Chart<Content> {
        _ = content
        return self
    }

    public func chartLegend(_ visibility: Visibility) -> Chart<Content> {
        var copy = self
        copy.configuration.showLegend = (visibility != .hidden)
        return copy
    }

    public func chartLegend(
        position: AnnotationPosition,
        alignment: Alignment = .leading,
        spacing: CGFloat? = nil
    ) -> Chart<Content> {
        _ = (position, alignment, spacing)
        var copy = self
        copy.configuration.showLegend = true
        return copy
    }

    public func chartXScale(domain: ClosedRange<Double>) -> Chart<Content> {
        var copy = self
        copy.configuration.xDomain = domain
        return copy
    }

    public func chartYScale(domain: ClosedRange<Double>) -> Chart<Content> {
        var copy = self
        copy.configuration.yDomain = domain
        return copy
    }

    public func chartForegroundStyleScale(_ mapping: KeyValuePairs<String, Color>) -> Chart<Content> {
        var copy = self
        for (k, v) in mapping {
            copy.configuration.foregroundStyleMapping[k] = v
        }
        return copy
    }

    public func chartXAxisLabel(_ labelKey: TepCore.LocalizedStringKey) -> Chart<Content> {
        chartXAxisLabel(labelKey.stringValue)
    }

    @_disfavoredOverload
    public func chartXAxisLabel(_ label: String) -> Chart<Content> {
        var copy = self
        copy.configuration.xAxisLabel = label
        return copy
    }

    public func chartYAxisLabel(_ labelKey: TepCore.LocalizedStringKey) -> Chart<Content> {
        chartYAxisLabel(labelKey.stringValue)
    }

    @_disfavoredOverload
    public func chartYAxisLabel(_ label: String) -> Chart<Content> {
        var copy = self
        copy.configuration.yAxisLabel = label
        return copy
    }

    public func chartOverlay<V: View>(
        alignment: Alignment = .center,
        @ViewBuilder content: (ChartProxy) -> V
    ) -> Chart<Content> {
        _ = (alignment, content)
        return self
    }
}

@resultBuilder
public struct ChartAxisContentBuilder {
    nonisolated public static func buildExpression<A: ChartAxisContent>(_ expression: A) -> AnyChartAxisContent {
        _ = expression
        return AnyChartAxisContent()
    }
    nonisolated public static func buildBlock() -> AnyChartAxisContent { AnyChartAxisContent() }
    nonisolated public static func buildPartialBlock(first: AnyChartAxisContent) -> AnyChartAxisContent { first }
    nonisolated public static func buildPartialBlock(accumulated: AnyChartAxisContent, next: AnyChartAxisContent) -> AnyChartAxisContent {
        _ = next
        return accumulated
    }
    nonisolated public static func buildOptional(_ component: AnyChartAxisContent?) -> AnyChartAxisContent {
        component ?? AnyChartAxisContent()
    }
    nonisolated public static func buildEither(first component: AnyChartAxisContent) -> AnyChartAxisContent { component }
    nonisolated public static func buildEither(second component: AnyChartAxisContent) -> AnyChartAxisContent { component }
}

public extension View {
    func chartXAxis(_ visibility: Visibility) -> Self { _ = visibility; return self }
    func chartYAxis(_ visibility: Visibility) -> Self { _ = visibility; return self }
    func chartXAxis<A: ChartAxisContent>(@ChartAxisContentBuilder content: () -> A) -> Self {
        _ = content
        return self
    }
    func chartYAxis<A: ChartAxisContent>(@ChartAxisContentBuilder content: () -> A) -> Self {
        _ = content
        return self
    }
    func chartLegend(_ visibility: Visibility) -> Self { _ = visibility; return self }
    func chartLegend(
        position: AnnotationPosition,
        alignment: Alignment = .leading,
        spacing: CGFloat? = nil
    ) -> Self {
        _ = (position, alignment, spacing)
        return self
    }
    func chartXScale(domain: ClosedRange<Double>) -> Self { _ = domain; return self }
    func chartYScale(domain: ClosedRange<Double>) -> Self { _ = domain; return self }
    func chartForegroundStyleScale(_ mapping: KeyValuePairs<String, Color>) -> Self { _ = mapping; return self }
    func chartPlotStyle<V: View>(@ViewBuilder content: (Self) -> V) -> V { content(self) }
    func chartOverlay<V: View>(alignment: Alignment = .center, @ViewBuilder content: (ChartProxy) -> V) -> Self {
        _ = (alignment, content)
        return self
    }
}
#endif
