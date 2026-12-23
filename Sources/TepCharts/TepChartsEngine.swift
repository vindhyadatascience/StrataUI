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
        _ = unit
        return TepPlottableValue<Date>(String(label), value)
    }
}

public enum TepChartMarkKind: String, Equatable, Hashable, Sendable {
    case bar
    case line
    case area
    case point
    case rule
    case sector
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
        guard !entries.isEmpty else { return }

        // Build deterministic group -> color mapping
        var groupOrder: [String] = []
        var groupColors: [String: TepCore.Color] = configuration.foregroundStyleMapping
        for e in entries {
            if let g = e.foregroundGroup ?? e.series, !groupOrder.contains(g) {
                groupOrder.append(g)
                if groupColors[g] == nil {
                    groupColors[g] = defaultPalette[(groupOrder.count - 1) % defaultPalette.count]
                }
            }
        }

        func colorFor(_ entry: TepChartMarkEntry, index: Int) -> TepCore.Color {
            if let explicit = entry.color { return explicit }
            if let g = entry.foregroundGroup ?? entry.series, let mapped = groupColors[g] {
                return mapped
            }
            if entry.kind == .sector {
                return defaultPalette[index % defaultPalette.count]
            }
            return defaultPalette[0]
        }

        let showLegend = configuration.showLegend ?? (groupOrder.count > 1)
        let legendH: Double = showLegend && !groupOrder.isEmpty ? 22.0 : 0.0

        // SectorMark (Pie / Donut) rendering path
        let sectorEntries = entries.filter { $0.kind == .sector }
        if !sectorEntries.isEmpty {
            let total = sectorEntries.compactMap(\.angle).reduce(0, +)
            guard total > 0 else { return }
            let cx = width * 0.5
            let cy = legendH + (height - legendH) * 0.5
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

                var col = colorFor(entry, index: idx)
                if entry.opacity < 1.0 { col = col.opacity(entry.opacity) }
                context.fill(path, with: .color(col))
                currentAngle += sweep
            }

            if showLegend {
                drawLegend(groupOrder: groupOrder, groupColors: groupColors, width: width, context: &context)
            }
            return
        }

        // Cartesian plot bounds
        let leftPad: Double = configuration.showYAxis ? 42.0 : 12.0
        let rightPad: Double = 14.0
        let topPad: Double = 12.0 + legendH
        let bottomPad: Double = configuration.showXAxis ? 28.0 : 12.0
        let plotW = max(16.0, width - leftPad - rightPad)
        let plotH = max(16.0, height - topPad - bottomPad)
        let plotRect = LayoutRect(x: leftPad, y: topPad, width: plotW, height: plotH)

        // Discover X categories vs numeric / date domain
        var xCategories: [String] = []
        var xNumericValues: [Double] = []
        var isDateX = false
        for e in entries {
            if let x = e.x {
                switch x {
                case .categorical(let s):
                    if !xCategories.contains(s) { xCategories.append(s) }
                case .numeric(let v):
                    xNumericValues.append(v)
                case .date(let d):
                    isDateX = true
                    xNumericValues.append(d.timeIntervalSince1970)
                }
            }
        }
        let isCategoricalX = !xCategories.isEmpty

        var yNumericValues: [Double] = []
        for e in entries {
            if let y = e.y?.numericValue { yNumericValues.append(y) }
            if let ys = e.yStart?.numericValue { yNumericValues.append(ys) }
            if let ye = e.yEnd?.numericValue { yNumericValues.append(ye) }
        }
        let hasBarsOrAreas = entries.contains { $0.kind == .bar || $0.kind == .area }
        if hasBarsOrAreas { yNumericValues.append(0.0) }

        let yMinRaw = configuration.yDomain?.lowerBound ?? (yNumericValues.min() ?? 0.0)
        var yMaxRaw = configuration.yDomain?.upperBound ?? (yNumericValues.max() ?? 1.0)
        if yMaxRaw <= yMinRaw { yMaxRaw = yMinRaw + 1.0 }
        let ySpan = yMaxRaw - yMinRaw

        let xMinRaw = configuration.xDomain?.lowerBound ?? (xNumericValues.min() ?? 0.0)
        var xMaxRaw = configuration.xDomain?.upperBound ?? (xNumericValues.max() ?? 1.0)
        if xMaxRaw <= xMinRaw { xMaxRaw = xMinRaw + 1.0 }
        let xSpan = xMaxRaw - xMinRaw

        func mapX(_ val: TepChartAxisValue) -> Double {
            if isCategoricalX {
                if case .categorical(let s) = val, let idx = xCategories.firstIndex(of: s) {
                    let count = max(1, xCategories.count)
                    return plotRect.origin.x + (Double(idx) + 0.5) * (plotRect.size.width / Double(count))
                }
                return plotRect.origin.x + plotRect.size.width * 0.5
            } else {
                let v = val.numericValue ?? xMinRaw
                let t = (v - xMinRaw) / xSpan
                return plotRect.origin.x + t * plotRect.size.width
            }
        }

        func mapY(_ v: Double) -> Double {
            let t = (v - yMinRaw) / ySpan
            return plotRect.origin.y + plotRect.size.height * (1.0 - t)
        }

        // Draw gridlines & axes
        let gridColor = TepCore.Color(red: 0.5, green: 0.5, blue: 0.55, opacity: 0.22)
        let axisLabelColor = TepCore.Color.secondary
        let tickCount = 4
        if configuration.showYAxis {
            for i in 0...tickCount {
                let frac = Double(i) / Double(tickCount)
                let val = yMinRaw + ySpan * frac
                let yPos = mapY(val)
                var grid = TepCore.Path()
                grid.move(to: LayoutPoint(x: plotRect.origin.x, y: yPos))
                grid.addLine(to: LayoutPoint(x: plotRect.origin.x + plotRect.size.width, y: yPos))
                context.stroke(grid, with: .color(gridColor), lineWidth: 1.0)

                let label = TepChartAxisValue.numeric(val).labelText
                context.draw(TepCore.Text(label), at: LayoutPoint(x: 4.0, y: yPos - 6.0), color: axisLabelColor, fontSize: 10)
            }
        }
        if configuration.showXAxis {
            var baseAxis = TepCore.Path()
            let baseY = plotRect.origin.y + plotRect.size.height
            baseAxis.move(to: LayoutPoint(x: plotRect.origin.x, y: baseY))
            baseAxis.addLine(to: LayoutPoint(x: plotRect.origin.x + plotRect.size.width, y: baseY))
            context.stroke(baseAxis, with: .color(gridColor), lineWidth: 1.0)

            if isCategoricalX {
                let step = max(1, xCategories.count / 6)
                for (i, cat) in xCategories.enumerated() where i % step == 0 {
                    let xPos = mapX(.categorical(cat))
                    context.draw(TepCore.Text(cat), at: LayoutPoint(x: max(plotRect.origin.x, xPos - 14), y: baseY + 6), color: axisLabelColor, fontSize: 10)
                }
            } else {
                let tickCountX = 3
                for i in 0...tickCountX {
                    let val = xMinRaw + xSpan * (Double(i) / Double(tickCountX))
                    let xPos = mapX(.numeric(val))
                    let label = isDateX
                        ? TepChartAxisValue.date(Date(timeIntervalSince1970: val)).labelText
                        : TepChartAxisValue.numeric(val).labelText
                    let clampedX = min(
                        max(plotRect.origin.x, xPos - (i == tickCountX ? 34 : 14)),
                        max(plotRect.origin.x, width - 48)
                    )
                    context.draw(TepCore.Text(label), at: LayoutPoint(x: clampedX, y: baseY + 6), color: axisLabelColor, fontSize: 10)
                }
            }
        }

        // Draw AreaMarks (grouped by series)
        let areaEntries = entries.enumerated().filter { $0.element.kind == .area }
        if !areaEntries.isEmpty {
            let grouped = Dictionary(grouping: areaEntries) { $0.element.series ?? $0.element.foregroundGroup ?? "__default__" }
            for (_, seriesItems) in grouped {
                guard seriesItems.count >= 2 else { continue }
                let first = seriesItems[0].element
                let baseColor = colorFor(first, index: seriesItems[0].offset).opacity(0.28 * first.opacity)
                var path = TepCore.Path()
                let pts: [(Double, Double, Double)] = seriesItems.compactMap { _, item in
                    guard let xv = item.x, let yv = item.y?.numericValue ?? item.yEnd?.numericValue else { return nil }
                    let y0 = item.yStart?.numericValue ?? max(yMinRaw, 0.0)
                    return (mapX(xv), mapY(yv), mapY(y0))
                }
                guard let firstPt = pts.first else { continue }
                path.move(to: LayoutPoint(x: firstPt.0, y: firstPt.2))
                for p in pts { path.addLine(to: LayoutPoint(x: p.0, y: p.1)) }
                for p in pts.reversed() { path.addLine(to: LayoutPoint(x: p.0, y: p.2)) }
                path.closeSubpath()
                context.fill(path, with: .color(baseColor))
            }
        }

        // Draw BarMarks
        let barEntries = entries.enumerated().filter { $0.element.kind == .bar }
        if !barEntries.isEmpty {
            let slotCount = isCategoricalX ? max(1, xCategories.count) : max(1, barEntries.count)
            let slotWidth = plotRect.size.width / Double(slotCount)
            let barW = max(4.0, slotWidth * 0.62)
            let zeroY = mapY(max(yMinRaw, min(yMaxRaw, 0.0)))
            for (idx, entry) in barEntries {
                guard let xv = entry.x, let yv = entry.y?.numericValue else { continue }
                let cx = mapX(xv)
                let topY = mapY(yv)
                let startY = entry.yStart?.numericValue.map(mapY) ?? zeroY
                let rectY = min(topY, startY)
                let rectH = max(1.0, abs(startY - topY))
                let rect = LayoutRect(x: cx - barW * 0.5, y: rectY, width: barW, height: rectH)
                let path = entry.cornerRadius > 0
                    ? TepCore.Path(roundedRect: rect, cornerRadius: min(entry.cornerRadius, min(barW, rectH) * 0.5))
                    : TepCore.Path(rect)
                let col = colorFor(entry, index: idx).opacity(entry.opacity)
                context.fill(path, with: .color(col))
            }
        }

        // Draw LineMarks (grouped by series)
        let lineEntries = entries.enumerated().filter { $0.element.kind == .line }
        if !lineEntries.isEmpty {
            let grouped = Dictionary(grouping: lineEntries) { $0.element.series ?? $0.element.foregroundGroup ?? "__default__" }
            for (_, seriesItems) in grouped {
                let sortedItems = seriesItems.sorted { lhs, rhs in
                    (lhs.element.x?.numericValue ?? 0) < (rhs.element.x?.numericValue ?? 0)
                }
                let pts: [LayoutPoint] = sortedItems.compactMap { _, item in
                    guard let xv = item.x, let yv = item.y?.numericValue else { return nil }
                    return LayoutPoint(x: mapX(xv), y: mapY(yv))
                }
                guard !pts.isEmpty else { continue }
                let first = sortedItems[0].element
                let col = colorFor(first, index: sortedItems[0].offset).opacity(first.opacity)
                if pts.count >= 2 {
                    var path = TepCore.Path()
                    path.addLines(pts)
                    context.stroke(path, with: .color(col), style: TepCore.StrokeStyle(lineWidth: first.lineWidth, dash: first.dash))
                }
                // Draw subtle vertex symbols when series/group symbols or single-point lines are present.
                if pts.count == 1 || first.series != nil || first.foregroundGroup != nil {
                    let r = max(2.5, min(4.0, first.symbolSize * 0.5))
                    for pt in pts {
                        let rect = LayoutRect(x: pt.x - r, y: pt.y - r, width: r * 2, height: r * 2)
                        context.fill(TepCore.Path(ellipseIn: rect), with: .color(col))
                    }
                }
            }
        }

        // Draw PointMarks
        for (idx, entry) in entries.enumerated() where entry.kind == .point {
            guard let xv = entry.x, let yv = entry.y?.numericValue else { continue }
            let cx = mapX(xv)
            let cy = mapY(yv)
            let r = max(2.5, entry.symbolSize * 0.5)
            let rect = LayoutRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)
            let col = colorFor(entry, index: idx).opacity(entry.opacity)
            context.fill(TepCore.Path(ellipseIn: rect), with: .color(col))
        }

        // Draw RuleMarks
        for entry in entries where entry.kind == .rule {
            var path = TepCore.Path()
            if let yv = entry.y?.numericValue {
                let yPos = mapY(yv)
                path.move(to: LayoutPoint(x: plotRect.origin.x, y: yPos))
                path.addLine(to: LayoutPoint(x: plotRect.origin.x + plotRect.size.width, y: yPos))
            } else if let xv = entry.x {
                let xPos = mapX(xv)
                path.move(to: LayoutPoint(x: xPos, y: plotRect.origin.y))
                path.addLine(to: LayoutPoint(x: xPos, y: plotRect.origin.y + plotRect.size.height))
            } else {
                continue
            }
            let col = (entry.color ?? TepCore.Color.secondary).opacity(entry.opacity)
            let dash = entry.dash.isEmpty ? [4.0, 4.0] : entry.dash
            context.stroke(path, with: .color(col), style: TepCore.StrokeStyle(lineWidth: max(1.0, entry.lineWidth), dash: dash))
            if let ann = entry.annotationText {
                let yPos = entry.y?.numericValue.map(mapY) ?? (plotRect.origin.y + 8)
                context.draw(TepCore.Text(ann), at: LayoutPoint(x: plotRect.origin.x + 6, y: max(4, yPos - 14)), color: col, fontSize: 10)
            }
        }

        if showLegend {
            drawLegend(groupOrder: groupOrder, groupColors: groupColors, width: width, context: &context)
        }
    }

    @MainActor
    private static func drawLegend(
        groupOrder: [String],
        groupColors: [String: TepCore.Color],
        width: Double,
        context: inout TepCore.GraphicsContext
    ) {
        var cursorX = 12.0
        for g in groupOrder {
            if cursorX > width - 48 { break }
            let col = groupColors[g] ?? defaultPalette[0]
            let swatch = LayoutRect(x: cursorX, y: 4.0, width: 10.0, height: 10.0)
            context.fill(TepCore.Path(roundedRect: swatch, cornerRadius: 2.0), with: .color(col))
            context.draw(TepCore.Text(g), at: LayoutPoint(x: cursorX + 14.0, y: 2.0), color: .primary, fontSize: 10)
            cursorX += Double(g.count) * 6.5 + 26.0
        }
    }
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
