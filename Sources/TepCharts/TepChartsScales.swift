import Foundation
import TepCore

// How values become places, colors, sizes, shapes and line styles.

/// Whether equal steps of a value are equal distances.
public struct ScaleType: Equatable, Sendable {
    enum Kind: Equatable, Sendable { case linear, log, power(Double), symmetricLog(Double) }
    let kind: Kind

    public static var linear: ScaleType { ScaleType(kind: .linear) }
    /// Equal distances multiply the value. Only for values above zero.
    public static var log: ScaleType { ScaleType(kind: .log) }
    /// Dates and categories are known by their values.
    public static var date: ScaleType { .linear }
    public static var category: ScaleType { .linear }
    public static func power(exponent: Double) -> ScaleType { ScaleType(kind: .power(exponent)) }
    public static var squareRoot: ScaleType { .power(exponent: 0.5) }
    /// Like `log` far from zero, and through zero in a straight line.
    public static func symmetricLog(slopeAtZero: Double) -> ScaleType { ScaleType(kind: .symmetricLog(slopeAtZero)) }
    public static var symmetricLog: ScaleType { .symmetricLog(slopeAtZero: 1) }

    func bent(_ value: Double) -> Double {
        switch kind {
        case .linear: value
        case .log: log10(value)
        case .power(let exponent): value < 0 ? -pow(-value, exponent) : pow(value, exponent)
        case .symmetricLog(let slope): (value < 0 ? -1 : 1) * log1p(slope * abs(value))
        }
    }

    func straight(_ value: Double) -> Double {
        switch kind {
        case .linear: value
        case .log: pow(10, value)
        case .power(let exponent): value < 0 ? -pow(-value, 1 / exponent) : pow(value, 1 / exponent)
        case .symmetricLog(let slope): (value < 0 ? -1 : 1) * expm1(abs(value)) / slope
        }
    }
}

/// What an app says about an axis besides its values.
public struct TepChartAxisScale: Equatable, Sendable {
    var type = ScaleType.linear
    var isReversed = false
    /// Room at the ends of the plot, in points.
    var startPadding = 0.0
    var endPadding = 0.0
    nonisolated public init() {}
}

/// Colors, shapes, sizes and line styles for what `foregroundStyle(by:)` and the others name.
public struct TepChartStyles: Equatable, Sendable {
    /// Something that an app computes. Two are never known to be the same.
    struct Map<Value>: Equatable, @unchecked Sendable {
        let value: (TepChartAxisValue) -> Value?
        static func == (one: Self, other: Self) -> Bool { false }
    }
    var colors: [TepCore.Color] = []
    /// Whether numbers have colors between `colors`, and not one of them.
    var isGradient = false
    var color: Map<TepCore.Color>?
    var symbols: [String] = []
    var symbolOf: [String: String] = [:]
    /// Areas of the symbols for the least and the largest number.
    var sizes: ClosedRange<Double> = 0...1200
    var size: Map<Double>?
    var lines: [TepCore.StrokeStyle] = []
    var lineOf: [String: TepCore.StrokeStyle] = [:]
    nonisolated public init() {}

    static let usualSymbols = ["circle", "square", "triangle", "diamond", "pentagon", "plus", "cross", "asterisk"]
    static let usualLines: [TepCore.StrokeStyle] = [[], [6, 4], [2, 3], [8, 3, 2, 3], [12, 4], [4, 2]].map { TepCore.StrokeStyle(lineWidth: 2, dash: $0) }
    /// From a light to the full color of the first group.
    static let usualColors = [TepCore.Color(red: 0.85, green: 0.93, blue: 1), TepCore.Color(red: 0.05, green: 0.48, blue: 0.98)]

    /// The color of `part`, 0 to 1, of the way through the colors.
    func color(at part: Double) -> TepCore.Color {
        let colors = colors.isEmpty ? Self.usualColors : colors
        let part = min(max(part, 0), 1)
        guard isGradient || self.colors.isEmpty, colors.count > 1 else { return colors[min(Int(part * Double(colors.count)), colors.count - 1)] }
        let place = part * Double(colors.count - 1), index = min(Int(place), colors.count - 2), rest = place - Double(index)
        let one = colors[index].resolvedColorValue ?? .accentColor, two = colors[index + 1].resolvedColorValue ?? .accentColor
        func between(_ one: Double, _ two: Double) -> Double { one + (two - one) * rest }
        return TepCore.Color(
            red: between(one.red, two.red), green: between(one.green, two.green), blue: between(one.blue, two.blue),
            opacity: between(one.opacity, two.opacity))
    }

    /// Gives every mark the shape, size and line style that its value has.
    func applied(to entries: [TepChartMarkEntry]) -> [TepChartMarkEntry] {
        guard entries.contains(where: { $0.symbolGroup != nil || $0.sizeKey != nil || $0.lineStyleGroup != nil }) else { return entries }
        var shapes: [String] = [], styles: [String] = [], names: [String] = []
        for case let key? in entries.map(\.sizeKey) where key.numericValue == nil && !names.contains(key.labelText) { names.append(key.labelText) }
        let largest = entries.compactMap(\.sizeKey?.numericValue).max() ?? 0
        return entries.map { entry in
            var entry = entry
            if let group = entry.symbolGroup {
                if !shapes.contains(group) { shapes.append(group) }
                let usual = symbols.isEmpty ? Self.usualSymbols : symbols
                entry.symbol = symbolOf[group] ?? usual[shapes.firstIndex(of: group)! % usual.count]
            }
            if let group = entry.lineStyleGroup {
                if !styles.contains(group) { styles.append(group) }
                let usual = lines.isEmpty ? Self.usualLines : lines
                entry.lineStyle = lineOf[group] ?? usual[styles.firstIndex(of: group)! % usual.count]
            }
            if let key = entry.sizeKey {
                // As with colors, the scale of numbers begins at zero.
                let part = key.numericValue.map { largest > 0 ? $0 / largest : 1 }
                    ?? Double((names.firstIndex(of: key.labelText) ?? 0) + 1) / Double(max(1, names.count))
                entry.symbolSize = TepChartMarkEntry.symbolSize(area: size?.value(key) ?? max(sizes.lowerBound, part * sizes.upperBound))
            }
            return entry
        }
    }
}

extension TepChartMarkEntry {
    nonisolated static func symbolSize(area: Double) -> Double { max(2, area > 1 ? area.squareRoot() : 1) }

    nonisolated mutating func setForeground(_ value: TepChartAxisValue) {
        foregroundGroup = value.labelText
        foregroundKey = value
    }
}

#if !((os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)) && canImport(Charts))

/// What an axis or another scale goes from and to.
public protocol ScaleDomain {
    func _apply(_ axis: Axis, _ configuration: inout TepChartConfiguration)
}

private func setDomain(
    _ axis: Axis, _ configuration: inout TepChartConfiguration, _ range: ClosedRange<Double>?, _ categories: [String]?, isReversed: Bool
) {
    if axis == .horizontal {
        if let range { configuration.xDomain = range }
        if let categories { configuration.xCategories = categories }
        configuration.xScale.isReversed = isReversed
    } else {
        if let range { configuration.yDomain = range }
        if let categories { configuration.yCategories = categories }
        configuration.yScale.isReversed = isReversed
    }
}

extension ClosedRange: ScaleDomain where Bound: Plottable {
    public func _apply(_ axis: Axis, _ configuration: inout TepChartConfiguration) {
        guard let low = lowerBound.tepChartAxisValue.numericValue, let high = upperBound.tepChartAxisValue.numericValue else { return }
        setDomain(axis, &configuration, low...Swift.max(low, high), nil, isReversed: false)
    }
}

extension Array: ScaleDomain where Element: Plottable {
    /// Categories in this order, or numbers of which the first is at the start.
    public func _apply(_ axis: Axis, _ configuration: inout TepChartConfiguration) {
        let numbers = compactMap(\.tepChartAxisValue.numericValue)
        if let low = numbers.min(), let high = numbers.max() {
            setDomain(axis, &configuration, low...high, nil, isReversed: numbers[0] > numbers[numbers.count - 1])
        } else {
            setDomain(axis, &configuration, nil, map(\.tepChartAxisValue.labelText), isReversed: false)
        }
    }
}

/// The range of an axis that follows from the values.
public struct AutomaticScaleDomain: ScaleDomain, Sendable {
    var includesZero = true
    var isReversed = false

    public func _apply(_ axis: Axis, _ configuration: inout TepChartConfiguration) {
        if axis == .horizontal { configuration.xIncludesZero = includesZero } else { configuration.yIncludesZero = includesZero }
        setDomain(axis, &configuration, nil, nil, isReversed: isReversed)
    }
}

public extension ScaleDomain where Self == AutomaticScaleDomain {
    static var automatic: AutomaticScaleDomain { AutomaticScaleDomain() }
    static func automatic(includesZero: Bool? = nil, reversed: Bool? = nil) -> AutomaticScaleDomain {
        AutomaticScaleDomain(includesZero: includesZero ?? true, isReversed: reversed ?? false)
    }
}

/// The part of the plot that an axis uses.
public struct PlotDimensionScaleRange: Sendable {
    let start: Double
    let end: Double
    public static var plotDimension: Self { Self(start: 0, end: 0) }
    public static func plotDimension(padding: CGFloat) -> Self { Self(start: Double(padding), end: Double(padding)) }
    public static func plotDimension(startPadding: CGFloat = 0, endPadding: CGFloat = 0) -> Self {
        Self(start: Double(startPadding), end: Double(endPadding))
    }
}

extension TepChartConfiguration {
    mutating func setScale(_ axis: Axis, _ domain: (any ScaleDomain)?, _ range: PlotDimensionScaleRange?, _ type: ScaleType?) {
        domain?._apply(axis, &self)
        let path = axis == .horizontal ? \TepChartConfiguration.xScale : \.yScale
        if let range { (self[keyPath: path].startPadding, self[keyPath: path].endPadding) = (range.start, range.end) }
        if let type { self[keyPath: path].type = type }
    }
}

public extension ChartContent {
    nonisolated func symbolSize(_ size: CGSize) -> AnyChartContent { symbolSize(size.width * size.height) }

    nonisolated func symbolSize<V: Plottable & Sendable>(by value: PlottableValue<V>) -> AnyChartContent {
        let key = value.axisValue
        return AnyChartContent(_tepChartEntries.map { entry in
            var entry = entry
            entry.sizeKey = key
            return entry
        })
    }

    nonisolated func lineStyle<V: Plottable & Sendable>(by value: PlottableValue<V>) -> AnyChartContent {
        let group = value.axisValue.labelText
        return AnyChartContent(_tepChartEntries.map { entry in
            var entry = entry
            entry.lineStyleGroup = group
            return entry
        })
    }
}

private func names<K: Plottable, V>(_ pairs: [(K, V)]) -> [String: V] { Dictionary(pairs.map { ($0.tepChartAxisValue.labelText, $1) }) { $1 } }

public extension View {
    private func styled(_ edit: @escaping (inout TepChartStyles) -> Void) -> some View {
        nonisolated(unsafe) let edit = edit
        return transformEnvironment(\.chartEdits) { $0.edits.append { edit(&$0.styles) } }
    }

    /// Colors in turn for names. Numbers get one of them each, by how large they are.
    func chartForegroundStyleScale<S: ShapeStyle>(range: [S], type: ScaleType? = nil) -> some View {
        let colors = range.compactMap { $0.resolvedColorValue.map { Color($0) } }
        return styled { ($0.colors, $0.isGradient) = (colors, false) }
    }

    func chartForegroundStyleScale(range: Gradient, type: ScaleType? = nil) -> some View {
        styled { ($0.colors, $0.isGradient) = (range.stops.map { Color($0.color) }, true) }
    }

    func chartForegroundStyleScale<D: Collection, S: ShapeStyle>(domain: D, mapping: @escaping (D.Element) -> S) -> some View where D.Element: Plottable {
        let colors = names(domain.map { ($0, mapping($0)) }).compactMapValues { $0.resolvedColorValue.map { Color($0) } }
        return styled { $0.color = TepChartStyles.Map { colors[$0.labelText] } }
    }

    func chartForegroundStyleScale<V: Plottable, S: ShapeStyle>(mapping: @escaping (V) -> S) -> some View {
        styled { $0.color = TepChartStyles.Map { $0.converted(to: V.self).flatMap { mapping($0).resolvedColorValue }.map { Color($0) } } }
    }

    func chartSymbolScale(range: [BasicChartSymbolShape]) -> some View { styled { $0.symbols = range.map(\.rawValue) } }

    func chartSymbolScale<V: Plottable>(domain: [V], range: [BasicChartSymbolShape]) -> some View {
        let shapes = names(Array(zip(domain, range.map(\.rawValue))))
        return styled { $0.symbolOf = shapes }
    }

    func chartSymbolScale<V: Plottable>(_ mapping: KeyValuePairs<V, BasicChartSymbolShape>) -> some View {
        let shapes = names(mapping.map { ($0.key, $0.value.rawValue) })
        return styled { $0.symbolOf = shapes }
    }

    /// Areas for the numbers of `symbolSize(by:)`, from zero to the largest.
    func chartSymbolSizeScale(range: ClosedRange<CGFloat>, type: ScaleType? = nil) -> some View {
        styled { $0.sizes = Double(range.lowerBound)...Double(range.upperBound) }
    }

    func chartSymbolSizeScale<V: Plottable>(_ mapping: KeyValuePairs<V, CGFloat>) -> some View {
        let sizes = names(mapping.map { ($0.key, Double($0.value)) })
        return styled { $0.size = TepChartStyles.Map { sizes[$0.labelText] } }
    }

    func chartSymbolSizeScale<V: Plottable>(mapping: @escaping (V) -> CGFloat) -> some View {
        styled { $0.size = TepChartStyles.Map { $0.converted(to: V.self).map { Double(mapping($0)) } } }
    }

    func chartLineStyleScale(range: [StrokeStyle]) -> some View { styled { $0.lines = range } }

    func chartLineStyleScale<V: Plottable>(domain: [V], range: [StrokeStyle]) -> some View {
        let lines = names(Array(zip(domain, range)))
        return styled { $0.lineOf = lines }
    }

    func chartLineStyleScale<V: Plottable>(_ mapping: KeyValuePairs<V, StrokeStyle>) -> some View {
        let lines = names(mapping.map { ($0.key, $0.value) })
        return styled { $0.lineOf = lines }
    }
}
#endif
