import Foundation

#if !((os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)) && canImport(Charts))
import TepCore

// `LinePlot`, `BarPlot` and the others: marks for a whole collection, or for a function.

/// A property of the elements of a collection, with its name.
public struct PlottableProjection<DataElement, DataValue: Plottable>: @unchecked Sendable {
    let label: String
    let value: KeyPath<DataElement, DataValue>

    nonisolated public static func value(_ labelKey: LocalizedStringKey, _ value: KeyPath<DataElement, DataValue>) -> Self {
        Self(label: labelKey.stringValue, value: value)
    }

    @_disfavoredOverload
    nonisolated public static func value(_ label: some StringProtocol, _ value: KeyPath<DataElement, DataValue>) -> Self {
        Self(label: String(label), value: value)
    }

    nonisolated func of(_ element: DataElement) -> TepChartAxisValue { element[keyPath: value].tepChartAxisValue }
}

/// Marks of the elements of a collection, in their order.
public protocol VectorizedChartContent<DataElement>: ChartContent {
    associatedtype DataElement
    var _elements: [DataElement] { get }
}

/// The marks of a plot after a modifier.
public struct _ChartPlot<DataElement>: VectorizedChartContent {
    public let _elements: [DataElement]
    public let _tepChartEntries: [TepChartMarkEntry]
}

/// For plots that have no data.
public enum _FunctionPlotElement {}

extension VectorizedChartContent {
    nonisolated func changed(_ change: (inout TepChartMarkEntry, DataElement) -> Void) -> _ChartPlot<DataElement> {
        _ChartPlot(_elements: _elements, _tepChartEntries: zip(_tepChartEntries, _elements).map { entry, element in
            var entry = entry
            change(&entry, element)
            return entry
        })
    }
}

public extension VectorizedChartContent {
    nonisolated func foregroundStyle<S: ShapeStyle>(_ keyPath: KeyPath<DataElement, S>) -> _ChartPlot<DataElement> {
        changed { $0.color = $1[keyPath: keyPath].resolvedColorValue.map { Color($0) } ?? $0.color }
    }

    nonisolated func foregroundStyle<V: Plottable>(by value: PlottableProjection<DataElement, V>) -> _ChartPlot<DataElement> {
        changed { $0.setForeground(value.of($1)) }
    }

    nonisolated func position<V: Plottable>(
        by value: PlottableProjection<DataElement, V>, axis: Axis? = nil, span: MarkDimension = .automatic
    ) -> _ChartPlot<DataElement> {
        changed { $0.positionGroup = value.of($1).labelText }
    }

    nonisolated func opacity(_ keyPath: KeyPath<DataElement, CGFloat>) -> _ChartPlot<DataElement> {
        changed { $0.opacity = Double($1[keyPath: keyPath]) }
    }

    nonisolated func symbol<V: Plottable>(by value: PlottableProjection<DataElement, V>) -> _ChartPlot<DataElement> {
        changed { $0.symbolGroup = value.of($1).labelText }
    }

    nonisolated func symbolSize(_ area: KeyPath<DataElement, CGFloat>) -> _ChartPlot<DataElement> {
        changed { $0.symbolSize = TepChartMarkEntry.symbolSize(area: Double($1[keyPath: area])) }
    }

    nonisolated func symbolSize<V: Plottable>(by value: PlottableProjection<DataElement, V>) -> _ChartPlot<DataElement> {
        changed { $0.sizeKey = value.of($1) }
    }

    nonisolated func lineStyle(_ style: KeyPath<DataElement, StrokeStyle>) -> _ChartPlot<DataElement> {
        changed { $0.lineStyle = $1[keyPath: style] }
    }

    nonisolated func lineStyle<V: Plottable>(by value: PlottableProjection<DataElement, V>) -> _ChartPlot<DataElement> {
        changed { $0.lineStyleGroup = value.of($1).labelText }
    }
}

extension TepChartMarkEntry {
    /// The marks of a collection. Every property of it is one of the elements'.
    nonisolated static func marks<D: Collection>(
        _ kind: TepChartMarkKind, _ data: D, _ properties: [(WritableKeyPath<TepChartMarkEntry, TepChartAxisValue?>, (D.Element) -> TepChartAxisValue)],
        _ change: (inout TepChartMarkEntry, D.Element) -> Void = { _, _ in }
    ) -> [TepChartMarkEntry] {
        data.map { element in
            var entry = TepChartMarkEntry(kind: kind)
            for (path, value) in properties { entry[keyPath: path] = value(element) }
            change(&entry, element)
            return entry
        }
    }

    nonisolated static func function(_ kind: TepChartMarkKind, _ body: TepChartFunction.Body, _ domain: ClosedRange<Double>?) -> [TepChartMarkEntry] {
        var entry = TepChartMarkEntry(kind: kind)
        entry.function = TepChartFunction(body: body, domain: domain)
        if kind == .area { entry.stacking = .unstacked }
        return [entry]
    }
}

public struct LinePlot<DataElement>: VectorizedChartContent {
    public let _elements: [DataElement]
    public let _tepChartEntries: [TepChartMarkEntry]

    nonisolated public init<D: RandomAccessCollection, X: Plottable, Y: Plottable>(
        _ data: D, x: PlottableProjection<DataElement, X>, y: PlottableProjection<DataElement, Y>
    ) where D.Element == DataElement {
        _elements = Array(data)
        _tepChartEntries = TepChartMarkEntry.marks(.line, data, [(\.x, x.of), (\.y, y.of)])
    }

    nonisolated public init<D: RandomAccessCollection, X: Plottable, Y: Plottable, S: Plottable>(
        _ data: D, x: PlottableProjection<DataElement, X>, y: PlottableProjection<DataElement, Y>, series: PlottableProjection<DataElement, S>
    ) where D.Element == DataElement {
        _elements = Array(data)
        _tepChartEntries = TepChartMarkEntry.marks(.line, data, [(\.x, x.of), (\.y, y.of)]) { $0.series = series.of($1).labelText }
    }
}

public extension LinePlot where DataElement == _FunctionPlotElement {
    private nonisolated init(_ body: TepChartFunction.Body, _ domain: ClosedRange<Double>?) {
        _elements = []
        _tepChartEntries = TepChartMarkEntry.function(.line, body, domain)
    }

    /// The names of the axes are for screen readers, which don't get them yet.
    nonisolated init(
        x: LocalizedStringKey, y: LocalizedStringKey, domain: ClosedRange<Double>? = nil, function: @escaping @Sendable (Double) -> Double
    ) { self.init(.line(function), domain) }

    nonisolated init(x: Text, y: Text, domain: ClosedRange<Double>? = nil, function: @escaping @Sendable (Double) -> Double) {
        self.init(.line(function), domain)
    }

    @_disfavoredOverload
    nonisolated init(
        x: some StringProtocol, y: some StringProtocol, domain: ClosedRange<Double>? = nil, function: @escaping @Sendable (Double) -> Double
    ) { self.init(.line(function), domain) }

    nonisolated init(
        x: LocalizedStringKey, y: LocalizedStringKey, t: LocalizedStringKey, domain: ClosedRange<Double>,
        function: @escaping @Sendable (Double) -> (x: Double, y: Double)
    ) { self.init(.curve(function), domain) }

    nonisolated init(x: Text, y: Text, t: Text, domain: ClosedRange<Double>, function: @escaping @Sendable (Double) -> (x: Double, y: Double)) {
        self.init(.curve(function), domain)
    }

    @_disfavoredOverload
    nonisolated init(
        x: some StringProtocol, y: some StringProtocol, t: some StringProtocol, domain: ClosedRange<Double>,
        function: @escaping @Sendable (Double) -> (x: Double, y: Double)
    ) { self.init(.curve(function), domain) }
}

public struct AreaPlot<DataElement>: VectorizedChartContent {
    public let _elements: [DataElement]
    public let _tepChartEntries: [TepChartMarkEntry]

    nonisolated public init<D: RandomAccessCollection, X: Plottable, Y: Plottable>(
        _ data: D, x: PlottableProjection<DataElement, X>, y: PlottableProjection<DataElement, Y>, stacking: MarkStackingMethod = .standard
    ) where D.Element == DataElement {
        _elements = Array(data)
        _tepChartEntries = TepChartMarkEntry.marks(.area, data, [(\.x, x.of), (\.y, y.of)]) { entry, _ in entry.stacking = stacking.stacking }
    }

    nonisolated public init<D: RandomAccessCollection, X: Plottable, Y: Plottable, S: Plottable>(
        _ data: D, x: PlottableProjection<DataElement, X>, y: PlottableProjection<DataElement, Y>, series: PlottableProjection<DataElement, S>,
        stacking: MarkStackingMethod = .standard
    ) where D.Element == DataElement {
        _elements = Array(data)
        _tepChartEntries = TepChartMarkEntry.marks(.area, data, [(\.x, x.of), (\.y, y.of)]) { entry, element in
            entry.stacking = stacking.stacking
            entry.series = series.of(element).labelText
        }
    }

    nonisolated public init<D: RandomAccessCollection, X: Plottable, Y: Plottable>(
        _ data: D, x: PlottableProjection<DataElement, X>, yStart: PlottableProjection<DataElement, Y>, yEnd: PlottableProjection<DataElement, Y>
    ) where D.Element == DataElement {
        _elements = Array(data)
        _tepChartEntries = TepChartMarkEntry.marks(.area, data, [(\.x, x.of), (\.yStart, yStart.of), (\.yEnd, yEnd.of)])
    }

    nonisolated public init<D: RandomAccessCollection, X: Plottable, Y: Plottable, S: Plottable>(
        _ data: D, x: PlottableProjection<DataElement, X>, yStart: PlottableProjection<DataElement, Y>, yEnd: PlottableProjection<DataElement, Y>,
        series: PlottableProjection<DataElement, S>
    ) where D.Element == DataElement {
        _elements = Array(data)
        _tepChartEntries = TepChartMarkEntry.marks(.area, data, [(\.x, x.of), (\.yStart, yStart.of), (\.yEnd, yEnd.of)]) {
            $0.series = series.of($1).labelText
        }
    }
}

public extension AreaPlot where DataElement == _FunctionPlotElement {
    private nonisolated init(_ body: @escaping @Sendable (Double) -> (yStart: Double, yEnd: Double), _ domain: ClosedRange<Double>?) {
        _elements = []
        _tepChartEntries = TepChartMarkEntry.function(.area, .area(body), domain)
    }

    nonisolated init(
        x: LocalizedStringKey, yStart: LocalizedStringKey, yEnd: LocalizedStringKey, domain: ClosedRange<Double>? = nil,
        function: @escaping @Sendable (Double) -> (yStart: Double, yEnd: Double)
    ) { self.init(function, domain) }

    nonisolated init(
        x: Text, yStart: Text, yEnd: Text, domain: ClosedRange<Double>? = nil, function: @escaping @Sendable (Double) -> (yStart: Double, yEnd: Double)
    ) { self.init(function, domain) }

    @_disfavoredOverload
    nonisolated init(
        x: some StringProtocol, yStart: some StringProtocol, yEnd: some StringProtocol, domain: ClosedRange<Double>? = nil,
        function: @escaping @Sendable (Double) -> (yStart: Double, yEnd: Double)
    ) { self.init(function, domain) }

    nonisolated init(
        x: LocalizedStringKey, y: LocalizedStringKey, domain: ClosedRange<Double>? = nil, function: @escaping @Sendable (Double) -> Double
    ) { self.init({ (0, function($0)) }, domain) }

    nonisolated init(x: Text, y: Text, domain: ClosedRange<Double>? = nil, function: @escaping @Sendable (Double) -> Double) {
        self.init({ (0, function($0)) }, domain)
    }

    @_disfavoredOverload
    nonisolated init(
        x: some StringProtocol, y: some StringProtocol, domain: ClosedRange<Double>? = nil, function: @escaping @Sendable (Double) -> Double
    ) { self.init({ (0, function($0)) }, domain) }
}

public struct PointPlot<DataElement>: VectorizedChartContent {
    public let _elements: [DataElement]
    public let _tepChartEntries: [TepChartMarkEntry]

    nonisolated public init<D: RandomAccessCollection, X: Plottable, Y: Plottable>(
        _ data: D, x: PlottableProjection<DataElement, X>, y: PlottableProjection<DataElement, Y>
    ) where D.Element == DataElement {
        _elements = Array(data)
        _tepChartEntries = TepChartMarkEntry.marks(.point, data, [(\.x, x.of), (\.y, y.of)])
    }
}

public struct BarPlot<DataElement>: VectorizedChartContent {
    public let _elements: [DataElement]
    public let _tepChartEntries: [TepChartMarkEntry]

    nonisolated public init<D: RandomAccessCollection, X: Plottable, Y: Plottable>(
        _ data: D, x: PlottableProjection<DataElement, X>, y: PlottableProjection<DataElement, Y>, width: MarkDimension = .automatic,
        height: MarkDimension = .automatic, stacking: MarkStackingMethod = .standard
    ) where D.Element == DataElement {
        _elements = Array(data)
        _tepChartEntries = TepChartMarkEntry.marks(.bar, data, [(\.x, x.of), (\.y, y.of)]) { entry, _ in
            entry.thickness = (width == .automatic ? height : width).thickness
            entry.stacking = stacking.stacking
        }
    }

    nonisolated public init<D: RandomAccessCollection, X: Plottable, Y: Plottable>(
        _ data: D, xStart: PlottableProjection<DataElement, X>, xEnd: PlottableProjection<DataElement, X>, y: PlottableProjection<DataElement, Y>,
        height: MarkDimension = .automatic
    ) where D.Element == DataElement {
        _elements = Array(data)
        _tepChartEntries = TepChartMarkEntry.marks(.bar, data, [(\.xStart, xStart.of), (\.xEnd, xEnd.of), (\.y, y.of)]) { entry, _ in
            entry.thickness = height.thickness
        }
    }

    nonisolated public init<D: RandomAccessCollection, X: Plottable, Y: Plottable>(
        _ data: D, x: PlottableProjection<DataElement, X>, yStart: PlottableProjection<DataElement, Y>, yEnd: PlottableProjection<DataElement, Y>,
        width: MarkDimension = .automatic
    ) where D.Element == DataElement {
        _elements = Array(data)
        _tepChartEntries = TepChartMarkEntry.marks(.bar, data, [(\.x, x.of), (\.yStart, yStart.of), (\.yEnd, yEnd.of)]) { entry, _ in
            entry.thickness = width.thickness
        }
    }
}

public struct RectanglePlot<DataElement>: VectorizedChartContent {
    public let _elements: [DataElement]
    public let _tepChartEntries: [TepChartMarkEntry]

    nonisolated public init<D: RandomAccessCollection, X: Plottable, Y: Plottable>(
        _ data: D, x: PlottableProjection<DataElement, X>, y: PlottableProjection<DataElement, Y>, width: MarkDimension = .automatic,
        height: MarkDimension = .automatic
    ) where D.Element == DataElement {
        _elements = Array(data)
        _tepChartEntries = TepChartMarkEntry.marks(.rectangle, data, [(\.x, x.of), (\.y, y.of)]) { entry, _ in
            entry.thickness = width.thickness
            entry.height = height.thickness
        }
    }

    nonisolated public init<D: RandomAccessCollection, X: Plottable, Y: Plottable>(
        _ data: D, xStart: PlottableProjection<DataElement, X>, xEnd: PlottableProjection<DataElement, X>,
        yStart: PlottableProjection<DataElement, Y>, yEnd: PlottableProjection<DataElement, Y>
    ) where D.Element == DataElement {
        _elements = Array(data)
        _tepChartEntries = TepChartMarkEntry.marks(
            .rectangle, data, [(\.xStart, xStart.of), (\.xEnd, xEnd.of), (\.yStart, yStart.of), (\.yEnd, yEnd.of)])
    }
}

public struct RulePlot<DataElement>: VectorizedChartContent {
    public let _elements: [DataElement]
    public let _tepChartEntries: [TepChartMarkEntry]

    nonisolated public init<D: RandomAccessCollection, X: Plottable>(_ data: D, x: PlottableProjection<DataElement, X>) where D.Element == DataElement {
        _elements = Array(data)
        _tepChartEntries = TepChartMarkEntry.marks(.rule, data, [(\.x, x.of)])
    }

    nonisolated public init<D: RandomAccessCollection, Y: Plottable>(_ data: D, y: PlottableProjection<DataElement, Y>) where D.Element == DataElement {
        _elements = Array(data)
        _tepChartEntries = TepChartMarkEntry.marks(.rule, data, [(\.y, y.of)])
    }

    nonisolated public init<D: RandomAccessCollection, X: Plottable, Y: Plottable>(
        _ data: D, xStart: PlottableProjection<DataElement, X>, xEnd: PlottableProjection<DataElement, X>, y: PlottableProjection<DataElement, Y>
    ) where D.Element == DataElement {
        _elements = Array(data)
        _tepChartEntries = TepChartMarkEntry.marks(.rule, data, [(\.xStart, xStart.of), (\.xEnd, xEnd.of), (\.y, y.of)])
    }

    nonisolated public init<D: RandomAccessCollection, X: Plottable, Y: Plottable>(
        _ data: D, x: PlottableProjection<DataElement, X>, yStart: PlottableProjection<DataElement, Y>, yEnd: PlottableProjection<DataElement, Y>
    ) where D.Element == DataElement {
        _elements = Array(data)
        _tepChartEntries = TepChartMarkEntry.marks(.rule, data, [(\.x, x.of), (\.yStart, yStart.of), (\.yEnd, yEnd.of)])
    }
}

public struct SectorPlot<DataElement>: VectorizedChartContent {
    public let _elements: [DataElement]
    public let _tepChartEntries: [TepChartMarkEntry]

    nonisolated public init<D: RandomAccessCollection, A: Plottable>(
        _ data: D, angle: PlottableProjection<DataElement, A>, innerRadius: MarkRatio = .ratio(0), outerRadius: MarkRatio = .ratio(1),
        angularInset: CGFloat = 0
    ) where D.Element == DataElement {
        _elements = Array(data)
        _tepChartEntries = TepChartMarkEntry.marks(.sector, data, []) { entry, element in
            entry.angle = angle.of(element).numericValue ?? 0
            entry.innerRadiusRatio = innerRadius.ratioValue
            entry.outerRadiusRatio = outerRadius.ratioValue
            entry.angularInset = Double(angularInset)
        }
    }
}
#endif
