import Foundation
import TepCore

// Pure-Swift Canvas-backed charting engine shared across all platforms (Apple, Android, Windows, Linux).
// Renders BarMark, LineMark, AreaMark, PointMark, RuleMark, and SectorMark directly into
// `TepCore.GraphicsContext` vector draw commands, which execute natively on Compose Canvas,
// WinUI 3 Canvas, and GTK4 Cairo.

public enum TepChartAxisValue: Equatable, Hashable, Sendable {
    case numeric(Double)
    case categorical(String)
    case date(Date)

    public var numericValue: Double? {
        switch self {
        case .numeric(let v): return v
        case .date(let d): return d.timeIntervalSince1970
        case .categorical: return nil
        }
    }

    public var labelText: String {
        switch self {
        case .numeric(let v):
            if v.rounded() == v, abs(v) < 1_000_000 {
                return String(Int(v))
            }
            return String(format: "%.1f", v)
        case .categorical(let s):
            return s
        case .date(let d):
            let f = DateFormatter()
            f.dateStyle = .short
            f.timeStyle = .none
            return f.string(from: d)
        }
    }
}

public protocol TepPlottable {
    var tepChartAxisValue: TepChartAxisValue { get }
}

extension Double: TepPlottable {
    public var tepChartAxisValue: TepChartAxisValue { .numeric(self) }
}

extension Float: TepPlottable {
    public var tepChartAxisValue: TepChartAxisValue { .numeric(Double(self)) }
}

extension CGFloat: TepPlottable {
    public var tepChartAxisValue: TepChartAxisValue { .numeric(Double(self)) }
}

extension Int: TepPlottable {
    public var tepChartAxisValue: TepChartAxisValue { .numeric(Double(self)) }
}

extension Int64: TepPlottable {
    public var tepChartAxisValue: TepChartAxisValue { .numeric(Double(self)) }
}

extension Int32: TepPlottable {
    public var tepChartAxisValue: TepChartAxisValue { .numeric(Double(self)) }
}

extension String: TepPlottable {
    public var tepChartAxisValue: TepChartAxisValue { .categorical(self) }
}

extension Date: TepPlottable {
    public var tepChartAxisValue: TepChartAxisValue { .date(self) }
}

public struct TepPlottableValue<Value: TepPlottable>: Sendable where Value: Sendable {
    public let label: String
    public let value: Value
    public var axisValue: TepChartAxisValue { value.tepChartAxisValue }
    /// A date with a unit is that whole day, month or so.
    var unit: Calendar.Component?

    nonisolated public init(_ label: String, _ value: Value) {
        self.label = label
        self.value = value
    }

    nonisolated public static func value(_ labelKey: TepCore.LocalizedStringKey, _ value: Value) -> TepPlottableValue<Value> {
        TepPlottableValue(labelKey.stringValue, value)
    }

    nonisolated public static func value(
        _ labelKey: TepCore.LocalizedStringKey, _ value: Date, unit: Calendar.Component
    ) -> TepPlottableValue<Date> where Value == Date {
        self.value(labelKey.stringValue, value, unit: unit)
    }

    @_disfavoredOverload
    nonisolated public static func value<L: StringProtocol>(_ label: L, _ value: Value) -> TepPlottableValue<Value> {
        TepPlottableValue(String(label), value)
    }

    @_disfavoredOverload
    nonisolated public static func value<L: StringProtocol>(
        _ label: L,
        _ value: Date,
        unit: Calendar.Component
    ) -> TepPlottableValue<Date> where Value == Date {
        var plottable = TepPlottableValue<Date>(String(label), value)
        plottable.unit = unit
        return plottable
    }
}

public enum TepChartMarkKind: String, Equatable, Hashable, Sendable {
    case bar
    case line
    case area
    case point
    case rule
    case sector
    case rectangle
}

public enum TepChartInterpolationMethod: String, Equatable, Hashable, Sendable {
    case linear
    case catmullRom
    case monotone
    case stepStart
    case stepCenter
    case stepEnd
    case cardinal
}

public struct TepChartMarkEntry: Equatable, Sendable {
    public var kind: TepChartMarkKind
    public var xLabel: String?
    public var x: TepChartAxisValue?
    public var xEnd: TepChartAxisValue?
    public var yLabel: String?
    public var y: TepChartAxisValue?
    public var yStart: TepChartAxisValue?
    public var yEnd: TepChartAxisValue?
    public var angle: Double?
    public var innerRadiusRatio: Double
    public var outerRadiusRatio: Double
    public var angularInset: Double
    public var series: String?
    public var foregroundGroup: String?
    public var color: TepCore.Color?
    public var lineWidth: Double
    public var dash: [Double]
    public var symbolSize: Double
    public var cornerRadius: Double
    public var opacity: Double
    public var interpolation: TepChartInterpolationMethod
    public var annotationText: String?

    enum Thickness: Equatable, Sendable { case automatic, fixed(Double), ratio(Double), inset(Double) }
    var xStart: TepChartAxisValue?
    var xUnit: Calendar.Component?
    var yUnit: Calendar.Component?
    /// The width of a bar across its length, and the size of a rectangle.
    var thickness = Thickness.automatic
    var height = Thickness.automatic
    var stacking = Stacking.standard
    /// Bars of different groups are side by side.
    var positionGroup: String?
    /// The name of a shape, or nil for none.
    var symbol: String?
    /// By which value the symbols differ.
    var symbolGroup: String?
    var annotation: TepChartAnnotation?
    var lineStyle: TepCore.StrokeStyle?
    var hasLineStyle: Bool { lineStyle != nil || !dash.isEmpty || lineWidth != 2 }
    var hasCornerRadius = false
    /// What `foregroundStyle(by:)`, `symbolSize(by:)` and `lineStyle(by:)` were given.
    var foregroundKey: TepChartAxisValue?
    var sizeKey: TepChartAxisValue?
    var lineStyleGroup: String?
    /// The plot of a function, until it is laid out. Then it is many entries.
    var function: TepChartFunction?
    var isSampled = false
    /// Lines are drawn through the entries of one part.
    var part: String?
    var keepsOrder = false
    /// What an axis has to show of the values.
    var yLimit: ClosedRange<Double>?
    var stroke: TepCore.StrokeStyle { lineStyle ?? TepCore.StrokeStyle(lineWidth: max(1, lineWidth), dash: dash) }

    enum Stacking: Equatable, Sendable { case standard, unstacked, normalized, center }

    nonisolated public init(
        kind: TepChartMarkKind,
        xLabel: String? = nil,
        x: TepChartAxisValue? = nil,
        xEnd: TepChartAxisValue? = nil,
        yLabel: String? = nil,
        y: TepChartAxisValue? = nil,
        yStart: TepChartAxisValue? = nil,
        yEnd: TepChartAxisValue? = nil,
        angle: Double? = nil,
        innerRadiusRatio: Double = 0,
        outerRadiusRatio: Double = 1,
        angularInset: Double = 0,
        series: String? = nil,
        foregroundGroup: String? = nil,
        color: TepCore.Color? = nil,
        lineWidth: Double = 2.0,
        dash: [Double] = [],
        symbolSize: Double = 6.0,
        cornerRadius: Double = 3.0,
        opacity: Double = 1.0,
        interpolation: TepChartInterpolationMethod = .linear,
        annotationText: String? = nil
    ) {
        self.kind = kind
        self.xLabel = xLabel
        self.x = x
        self.xEnd = xEnd
        self.yLabel = yLabel
        self.y = y
        self.yStart = yStart
        self.yEnd = yEnd
        self.angle = angle
        self.innerRadiusRatio = innerRadiusRatio
        self.outerRadiusRatio = outerRadiusRatio
        self.angularInset = angularInset
        self.series = series
        self.foregroundGroup = foregroundGroup
        self.color = color
        self.lineWidth = lineWidth
        self.dash = dash
        self.symbolSize = symbolSize
        self.cornerRadius = cornerRadius
        self.opacity = opacity
        self.interpolation = interpolation
        self.annotationText = annotationText
    }
}

public struct TepChartConfiguration: Equatable, Sendable {
    public var showXAxis: Bool = true
    public var showYAxis: Bool = true
    public var showLegend: Bool? = nil
    public var xDomain: ClosedRange<Double>? = nil
    public var yDomain: ClosedRange<Double>? = nil
    public var xAxisLabel: String? = nil
    public var yAxisLabel: String? = nil
    public var foregroundStyleMapping: [String: TepCore.Color] = [:]
    /// The marks of the axes, or nil for the usual ones.
    public var xAxis: TepChartAxis? = nil
    public var yAxis: TepChartAxis? = nil
    /// The categories of an axis, in the order of the app.
    public var xCategories: [String]? = nil
    public var yCategories: [String]? = nil
    public var legendIsBelow = true
    /// Axes of numbers begin at zero, unless the app says otherwise.
    public var xIncludesZero = true
    public var yIncludesZero = true
    /// The axes along which the plot is longer than the chart, and how much of them shows. Nil is a third.
    var scrollsX = false
    var scrollsY = false
    var xVisible: Double?
    var yVisible: Double?
    var xScale = TepChartAxisScale()
    var yScale = TepChartAxisScale()
    var styles = TepChartStyles()

    nonisolated public init() {}
}

public enum TepChartRenderer {
    public static let defaultPalette: [TepCore.Color] = [
        TepCore.Color(red: 0.05, green: 0.48, blue: 0.98), // Blue
        TepCore.Color(red: 0.19, green: 0.72, blue: 0.36), // Green
        TepCore.Color(red: 0.96, green: 0.52, blue: 0.12), // Orange
        TepCore.Color(red: 0.62, green: 0.32, blue: 0.88), // Purple
        TepCore.Color(red: 0.90, green: 0.24, blue: 0.32), // Red
        TepCore.Color(red: 0.14, green: 0.72, blue: 0.74), // Teal
        TepCore.Color(red: 0.95, green: 0.74, blue: 0.12), // Yellow
        TepCore.Color(red: 0.88, green: 0.32, blue: 0.62), // Pink
        TepCore.Color(red: 0.34, green: 0.40, blue: 0.86), // Indigo
        TepCore.Color(red: 0.52, green: 0.60, blue: 0.66), // Slate
    ]

    @MainActor
    public static func render(
        entries: [TepChartMarkEntry],
        configuration: TepChartConfiguration = TepChartConfiguration(),
        into context: inout TepCore.GraphicsContext,
        size: CGSize
    ) {
        let width = max(40.0, Double(size.width))
        let height = max(40.0, Double(size.height))
        let entries = expanded(entries, configuration)
        guard !entries.isEmpty else { return }
        let colors = TepChartColors(entries, configuration)
        let showLegend = colors.showsLegend(configuration)
        let legendH: Double = showLegend && !colors.groups.isEmpty ? 22.0 : 0.0

        // SectorMark (Pie / Donut) rendering path
        let sectorEntries = entries.filter { $0.kind == .sector }
        if !sectorEntries.isEmpty {
            let total = sectorEntries.compactMap(\.angle).reduce(0, +)
            guard total > 0 else { return }
            let cx = width * 0.5
            let cy = (configuration.legendIsBelow ? 0 : legendH) + (height - legendH) * 0.5
            let maxR = max(12.0, min(width, height - legendH) * 0.42)
            var currentAngle = -Double.pi / 2.0

            for (idx, entry) in sectorEntries.enumerated() {
                let value = max(0, entry.angle ?? 0)
                let sweep = (value / total) * (2.0 * Double.pi)
                let insetRad = entry.angularInset > 0 ? min(sweep * 0.25, entry.angularInset / maxR) : 0
                let startA = currentAngle + insetRad * 0.5
                let endA = currentAngle + sweep - insetRad * 0.5
                let outerR = maxR * max(0.1, min(1.0, entry.outerRadiusRatio))
                let innerR = maxR * max(0.0, min(0.95, entry.innerRadiusRatio))

                var path = TepCore.Path()
                let segments = max(8, Int((sweep / (Double.pi / 18.0)).rounded(.up)))
                if innerR > 0.5 {
                    for s in 0...segments {
                        let a = startA + (endA - startA) * (Double(s) / Double(segments))
                        let pt = LayoutPoint(x: cx + cos(a) * outerR, y: cy + sin(a) * outerR)
                        if s == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
                    }
                    for s in (0...segments).reversed() {
                        let a = startA + (endA - startA) * (Double(s) / Double(segments))
                        path.addLine(to: LayoutPoint(x: cx + cos(a) * innerR, y: cy + sin(a) * innerR))
                    }
                    path.closeSubpath()
                } else {
                    path.move(to: LayoutPoint(x: cx, y: cy))
                    for s in 0...segments {
                        let a = startA + (endA - startA) * (Double(s) / Double(segments))
                        path.addLine(to: LayoutPoint(x: cx + cos(a) * outerR, y: cy + sin(a) * outerR))
                    }
                    path.closeSubpath()
                }

                var col = colors.color(entry, idx)
                if entry.opacity < 1.0 { col = col.opacity(entry.opacity) }
                context.fill(path, with: .color(col))
                if let annotation = entry.annotation {
                    let middle = (startA + endA) / 2, far = annotation.place == .center ? (innerR + outerR) / 2 : outerR + 14
                    let point = CGPoint(x: cx + cos(middle) * far, y: cy + sin(middle) * far)
                    TepChartAxisLayout.draw(annotation.lines, at: point, anchor: .center, into: &context)
                }
                currentAngle += sweep
            }

            if showLegend { drawLegend(colors, configuration, size, into: &context) }
            return
        }

        let layout = layout(entries: entries, configuration: configuration, size: size)
        draw(.whole, of: layout, entries: entries, configuration: configuration, size: size, into: &context)
    }

    /// Draws a chart with axes, or a part of one that scrolls.
    @MainActor
    static func draw(
        _ part: TepChartPart, of layout: TepChartLayout, entries: [TepChartMarkEntry], configuration: TepChartConfiguration, size: CGSize,
        into context: inout TepCore.GraphicsContext
    ) {
        let colors = TepChartColors(entries, configuration)
        drawPlot(layout, entries: configuration.styles.applied(to: entries), configuration: configuration, part: part, color: colors.color, into: &context)
        if part.hasFixed, colors.showsLegend(configuration) { drawLegend(colors, configuration, size, into: &context) }
    }

    static func layout(entries: [TepChartMarkEntry], configuration: TepChartConfiguration, size: CGSize) -> TepChartLayout {
        let groups = Set(entries.compactMap { $0.foregroundGroup ?? $0.series })
        let hasLegend = configuration.showLegend ?? (groups.count > 1) && !groups.isEmpty
        return TepChartLayout(entries: entries, configuration: configuration, size: size, legend: hasLegend ? 22 : 0)
    }

    @MainActor
    private static func drawLegend(
        _ colors: TepChartColors, _ configuration: TepChartConfiguration, _ size: CGSize, into context: inout TepCore.GraphicsContext
    ) {
        let width = max(40, Double(size.width)), y = configuration.legendIsBelow ? max(40, Double(size.height)) - 16 : 4
        var cursorX = 12.0
        for g in colors.groups {
            if cursorX > width - 48 { break }
            let col = colors.byGroup[g] ?? defaultPalette[0]
            let swatch = LayoutRect(x: cursorX, y: y, width: 10.0, height: 10.0)
            context.fill(TepCore.Path(roundedRect: swatch, cornerRadius: 2.0), with: .color(col))
            TepChartAxisLayout.draw([_DrawnText(g)], at: CGPoint(x: cursorX + 14, y: y + 5), anchor: .leading, into: &context)
            cursorX += Double(g.count) * 6.5 + 26.0
        }
    }
}

/// The color of every group, in the order in which the app has them.
struct TepChartColors {
    private(set) var groups: [String] = []
    private(set) var byGroup: [String: TepCore.Color]
    private var numbers: [String: Double] = [:]

    init(_ entries: [TepChartMarkEntry], _ configuration: TepChartConfiguration) {
        byGroup = configuration.foregroundStyleMapping
        let palette = TepChartRenderer.defaultPalette
        for entry in entries {
            guard let group = entry.foregroundGroup ?? entry.series, !groups.contains(group) else { continue }
            groups.append(group)
            if let key = entry.foregroundKey, let color = configuration.styles.color?.value(key) { byGroup[group] = color }
            if let number = entry.foregroundKey?.numericValue { numbers[group] = number }
            if byGroup[group] == nil, entry.foregroundKey?.numericValue == nil {
                let colors = configuration.styles.colors.isEmpty ? palette : configuration.styles.colors
                byGroup[group] = colors[(groups.count - numbers.count - 1) % colors.count]
            }
        }
        // Numbers have a color by how large they are, and dates by how late.
        if let low = numbers.values.min(), let high = numbers.values.max() {
            let isDate = entries.contains { if case .date? = $0.foregroundKey { true } else { false } }
            let from = isDate ? low : min(0, low), length = max(high, from) - from
            for (group, number) in numbers where byGroup[group] == nil {
                byGroup[group] = configuration.styles.color(at: length > 0 ? (number - from) / length : 1)
            }
            groups.sort { (numbers[$0] ?? -.infinity) < (numbers[$1] ?? -.infinity) }
        }
    }

    func color(_ entry: TepChartMarkEntry, _ index: Int) -> TepCore.Color {
        if let color = entry.color ?? (entry.foregroundGroup ?? entry.series).flatMap({ byGroup[$0] }) { return color }
        let palette = TepChartRenderer.defaultPalette
        return palette[entry.kind == .sector ? index % palette.count : 0]
    }

    func showsLegend(_ configuration: TepChartConfiguration) -> Bool { configuration.showLegend ?? (groups.count > 1) }
}

/// What of a chart to draw.
enum TepChartPart {
    case whole
    /// What stays where it is while the rest scrolls: titles, legend, and the labels of the other axis.
    case fixed
    /// What scrolls, as far as it is in this part of the chart.
    case scrolling(CGRect)

    var hasFixed: Bool { if case .scrolling = self { false } else { true } }
    var hasMarks: Bool { if case .fixed = self { false } else { true } }
    var window: CGRect? { if case .scrolling(let window) = self { window } else { nil } }
}

/// Cross-platform pure-Swift Canvas-backed Chart view usable directly on any platform
/// (and backing `TepCharts.Chart` on Android, Windows, and Linux).
public struct TepChartCanvasView: TepCore.View {
    public let entries: [TepChartMarkEntry]
    public let configuration: TepChartConfiguration

    nonisolated public init(
        entries: [TepChartMarkEntry],
        configuration: TepChartConfiguration = TepChartConfiguration()
    ) {
        self.entries = entries
        self.configuration = configuration
    }

    public var body: some TepCore.View {
        TepCore.Canvas { context, size in
            TepChartRenderer.render(entries: entries, configuration: configuration, into: &context, size: size)
        }
    }
}
