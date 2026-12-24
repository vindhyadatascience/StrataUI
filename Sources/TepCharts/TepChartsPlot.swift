import Foundation
import TepCore

// The marks of a chart with two axes.

/// Where everything in a chart goes, for a size.
struct TepChartLayout {
    /// The part of a bar chart that a bar has for itself.
    struct Bar {
        var from: Double
        var to: Double
        var isHorizontal: Bool
        /// Side by side with others: which of how many.
        var slot = 0
        var slots = 1
    }

    /// The whole plot. When it scrolls, it is longer than the part that shows, and so is `width`.
    var plot: CGRect
    var viewport: CGRect
    var width: Double
    var scrollsX = false
    var scrollsY = false
    var x: TepChartScale
    var y: TepChartScale
    var xAxis: TepChartAxisLayout
    var yAxis: TepChartAxisLayout
    /// What bars and areas reach from and to, by the index of their entry. They are stacked on each other.
    var bars: [Int: Bar] = [:]
    var areas: [Int: (from: Double, to: Double)] = [:]

    init(entries: [TepChartMarkEntry], configuration: TepChartConfiguration, size: CGSize, legend: Double) {
        var xValues: [TepChartAxisValue] = [], yValues: [TepChartAxisValue] = []
        var xHasZero = false, yHasZero = false
        // The bars of one place: how far they reach up and down, and the groups that are side by side.
        var reach: [String: (up: Double, down: Double)] = [:], slots: [String] = []
        var totals: [String: Double] = [:]

        func key(_ entry: TepChartMarkEntry, _ place: TepChartAxisValue?) -> String {
            "\(entry.kind) \(place.map { "\($0)" } ?? "") \(entry.positionGroup ?? "")"
        }
        func isHorizontal(_ entry: TepChartMarkEntry) -> Bool {
            if entry.xStart != nil { return true }
            if entry.yStart != nil { return false }
            if case .categorical = entry.y { return entry.x?.numericValue != nil }
            return entry.yUnit != nil && entry.xUnit == nil
        }
        func amount(_ entry: TepChartMarkEntry) -> Double? { (isHorizontal(entry) ? entry.x : entry.y)?.numericValue }
        func place(_ entry: TepChartMarkEntry) -> TepChartAxisValue? { isHorizontal(entry) ? entry.y : entry.x }

        for entry in entries where entry.kind == .bar || entry.kind == .area {
            totals[key(entry, place(entry)), default: 0] += abs(amount(entry) ?? 0)
            if let group = entry.positionGroup, !slots.contains(group) { slots.append(group) }
        }
        let areaGroups = Set(entries.filter { $0.kind == .area }.map(\.group))

        for (index, entry) in entries.enumerated() {
            switch entry.kind {
            case .sector: continue
            case .bar, .area:
                let isHorizontal = isHorizontal(entry), key = key(entry, place(entry))
                let start = (isHorizontal ? entry.xStart : entry.yStart)?.numericValue
                let end = (isHorizontal ? entry.xEnd : entry.yEnd)?.numericValue ?? amount(entry)
                // A number that isn't one has no bar.
                guard let end, end.isFinite, start?.isFinite != false else { continue }
                var from = start ?? 0, to = end
                if start == nil, entry.stacking != .unstacked, entry.kind == .bar || areaGroups.count > 1 {
                    let total = totals[key] ?? 0
                    let part = entry.stacking == .normalized ? (total > 0 ? end / total : 0) : end
                    var place = reach[key] ?? (0, 0)
                    if entry.stacking == .center, reach[key] == nil { place = (-total / 2, -total / 2) }
                    if part >= 0 {
                        (from, to) = (place.up, place.up + part)
                        place.up = to
                    } else {
                        (from, to) = (place.down, place.down + part)
                        place.down = to
                    }
                    reach[key] = place
                }
                if entry.kind == .bar {
                    bars[index] = Bar(
                        from: from, to: to, isHorizontal: isHorizontal,
                        slot: entry.positionGroup.flatMap(slots.firstIndex) ?? 0, slots: entry.positionGroup == nil ? 1 : slots.count
                    )
                } else {
                    areas[index] = (from, to)
                }
                if isHorizontal {
                    xValues += [.numeric(from), .numeric(to)]
                    xHasZero = xHasZero || start == nil
                } else {
                    yValues += [from, to].map { value in .numeric(entry.yLimit.map { min(max(value, $0.lowerBound), $0.upperBound) } ?? value) }
                    yHasZero = yHasZero || start == nil
                }
            default:
                break
            }
            // What the marks themselves say, except for the lengths of bars, which are above.
            let isLong = entry.kind == .bar || entry.kind == .area
            if !(isLong && isHorizontal(entry)) { xValues += Self.ends(of: entry.x, unit: entry.xUnit, isWide: entry.kind == .bar) }
            if !(isLong && !isHorizontal(entry)) { yValues += Self.ends(of: Self.limited(entry), unit: entry.yUnit, isWide: entry.kind == .bar) }
            if !isLong {
                xValues += [entry.xStart, entry.xEnd].compactMap { $0 }
                yValues += [entry.yStart, entry.yEnd].compactMap { $0 }
            }
        }

        let hasUpright = bars.values.contains { !$0.isHorizontal }, hasHorizontal = bars.values.contains(where: \.isHorizontal)
        x = TepChartScale(values: xValues, fixed: configuration.xDomain, order: configuration.xCategories, includesZero: xHasZero || configuration.xIncludesZero, rounds: hasHorizontal, type: configuration.xScale.type)
        y = TepChartScale(values: yValues, fixed: configuration.yDomain, order: configuration.yCategories, includesZero: yHasZero || configuration.yIncludesZero, rounds: !(hasHorizontal && !hasUpright), type: configuration.yScale.type)
        // Room for half of the first and the last bar, where they are at a number.
        if hasUpright, configuration.xDomain == nil, !x.isCategorical, !entries.contains(where: { $0.kind == .bar && $0.xUnit != nil }) {
            x.widen(by: Self.gap(between: xValues) / 2)
        }
        if hasHorizontal, configuration.yDomain == nil, !y.isCategorical, !entries.contains(where: { $0.kind == .bar && $0.yUnit != nil }) {
            y.widen(by: Self.gap(between: yValues) / 2)
        }

        let usual: @Sendable (TepChartTick) -> [TepChartAxisPart] = { _ in
            [.gridLine(centered: nil, stroke: nil, color: nil), .label(TepChartAxisLabel())]
        }
        // A line between categories says nothing.
        let xIsCategorical = x.isCategorical, yIsCategorical = y.isCategorical
        let label: @Sendable (TepChartTick) -> [TepChartAxisPart] = { _ in [.label(TepChartAxisLabel())] }
        let none = TepChartAxis([])
        // The plot is this many times longer than the part that shows.
        func zoom(_ scale: TepChartScale, _ visible: Double?) -> Double { max(1, scale.length / max(visible ?? scale.length / 3, 1e-9)) }
        let zoomX = configuration.scrollsX ? zoom(x, configuration.xVisible) : 1
        let zoomY = configuration.scrollsY ? zoom(y, configuration.yVisible) : 1
        (scrollsX, scrollsY) = (configuration.scrollsX, configuration.scrollsY)
        xAxis = TepChartAxisLayout(
            configuration.showXAxis ? configuration.xAxis ?? TepChartAxis([TepChartAxisMarks(parts: xIsCategorical ? label : usual)]) : none, scale: x, zoom: zoomX)
        yAxis = TepChartAxisLayout(
            configuration.showYAxis ? configuration.yAxis ?? TepChartAxis([TepChartAxisMarks(parts: yIsCategorical ? label : usual)]) : none, scale: y, zoom: zoomY)

        let titleHeight = 16.0
        width = max(40, Double(size.width))
        let height = max(40, Double(size.height))
        let left = max(12, yAxis.room(isOpposite: false, isVertical: true) + 4)
        let right = max(14, yAxis.room(isOpposite: true, isVertical: true) + 4)
        // What is written above the highest mark.
        let above = entries.compactMap { entry in
            entry.annotation.flatMap { $0.place == .above ? TepChartAxisLayout.size($0.lines).height + $0.spacing : nil }
        }.max() ?? 0
        let top = max(10, above) + xAxis.room(isOpposite: true, isVertical: false)
            + (configuration.legendIsBelow ? 0 : legend) + (configuration.yAxisLabel == nil ? 0 : titleHeight)
        let bottom = max(6, xAxis.room(isOpposite: false, isVertical: false) + 4)
            + (configuration.legendIsBelow ? legend : 0) + (configuration.xAxisLabel == nil ? 0 : titleHeight)
        viewport = CGRect(x: left, y: top, width: max(16, width - left - right), height: max(16, height - top - bottom))
        plot = CGRect(x: left, y: top, width: viewport.width * zoomX, height: viewport.height * zoomY)
        width += plot.width - viewport.width
        if entries.contains(where: { $0.kind == .sector }) {
            plot = CGRect(x: 0, y: configuration.legendIsBelow ? 0 : legend, width: width, height: height - legend)
            viewport = plot
        }
        (x.start, x.end) = (plot.minX, plot.maxX)
        // Categories go down, as in a list. Numbers go up.
        (y.start, y.end) = y.isCategorical ? (plot.minY, plot.maxY) : (plot.maxY, plot.minY)
        Self.fit(&x, configuration.xScale)
        Self.fit(&y, configuration.yScale)
    }

    /// Turns an axis around, and leaves room at its ends.
    private static func fit(_ scale: inout TepChartScale, _ wanted: TepChartAxisScale) {
        if wanted.isReversed { swap(&scale.start, &scale.end) }
        let sign = scale.end < scale.start ? -1.0 : 1
        guard abs(scale.end - scale.start) > wanted.startPadding + wanted.endPadding else { return }
        scale.start += sign * wanted.startPadding
        scale.end -= sign * wanted.endPadding
    }

    private static func limited(_ entry: TepChartMarkEntry) -> TepChartAxisValue? {
        guard let limit = entry.yLimit, let y = entry.y?.numericValue else { return entry.y }
        return .numeric(min(max(y, limit.lowerBound), limit.upperBound))
    }

    /// A date with a unit is that whole day, month or so.
    static func interval(_ value: TepChartAxisValue?, _ unit: Calendar.Component?) -> DateInterval? {
        guard case .date(let date) = value, let unit else { return nil }
        return Calendar.current.dateInterval(of: unit, for: date)
    }

    private static func ends(of value: TepChartAxisValue?, unit: Calendar.Component?, isWide: Bool) -> [TepChartAxisValue] {
        guard let value else { return [] }
        guard let interval = interval(value, unit) else { return [value] }
        let middle = interval.start.addingTimeInterval(interval.duration / 2)
        return isWide ? [.date(interval.start), .date(interval.end)] : [.date(middle)]
    }

    private static func gap(between values: [TepChartAxisValue]) -> Double {
        let numbers = Set(values.compactMap(\.numericValue)).sorted()
        return zip(numbers, numbers.dropFirst()).map { $1 - $0 }.min() ?? 1
    }

    func place(_ value: TepChartAxisValue?, _ unit: Calendar.Component?, on scale: TepChartScale) -> Double? {
        guard let value else { return nil }
        if let interval = Self.interval(value, unit), !scale.isCategorical {
            return scale.place(interval.start.timeIntervalSince1970 + interval.duration / 2)
        }
        return scale.place(value)
    }

    func point(_ entry: TepChartMarkEntry) -> CGPoint? {
        guard let x = place(entry.x, entry.xUnit, on: x), let y = place(entry.y, entry.yUnit, on: y) else { return nil }
        return CGPoint(x: x, y: y)
    }

    /// `width` of what `band` offers.
    private func thickness(_ width: TepChartMarkEntry.Thickness, of band: Double) -> Double {
        switch width {
        case .automatic: max(1, band * 0.7)
        case .fixed(let width): width
        case .ratio(let ratio): max(1, band * ratio)
        case .inset(let inset): max(1, band - inset * 2)
        }
    }

    /// How much room there is for a mark at `value`.
    private func band(_ value: TepChartAxisValue?, _ unit: Calendar.Component?, on scale: TepChartScale, gap: Double) -> Double {
        if scale.isCategorical { return scale.band }
        if let interval = Self.interval(value, unit) {
            return abs(scale.place(interval.end.timeIntervalSince1970) - scale.place(interval.start.timeIntervalSince1970))
        }
        return min(abs(scale.place(gap) - scale.place(0)), abs(scale.end - scale.start))
    }

    func rect(ofBar index: Int, _ entry: TepChartMarkEntry, gap: Double) -> CGRect? {
        guard let bar = bars[index] else { return nil }
        let across = bar.isHorizontal ? y : x, along = bar.isHorizontal ? x : y
        let value = bar.isHorizontal ? entry.y : entry.x, unit = bar.isHorizontal ? entry.yUnit : entry.xUnit
        guard let middle = place(value, unit, on: across), !along.isCategorical else { return nil }
        let whole = thickness(entry.thickness, of: band(value, unit, on: across, gap: gap))
        let part = whole / Double(bar.slots)
        let side = middle - whole / 2 + part * Double(bar.slot)
        let one = along.place(bar.from), two = along.place(bar.to)
        let low = min(one, two), length = max(1, abs(two - one))
        return bar.isHorizontal
            ? CGRect(x: low, y: side, width: length, height: part) : CGRect(x: side, y: low, width: part, height: length)
    }

    func rect(ofRectangle entry: TepChartMarkEntry) -> CGRect? {
        func span(_ value: TepChartAxisValue?, _ unit: Calendar.Component?, _ from: TepChartAxisValue?, _ to: TepChartAxisValue?, _ scale: TepChartScale, _ size: TepChartMarkEntry.Thickness) -> (Double, Double)? {
            if let from = from.flatMap(scale.place), let to = to.flatMap(scale.place) { return (min(from, to), max(1, abs(to - from))) }
            guard value != nil else { return (min(scale.start, scale.end), abs(scale.end - scale.start)) }
            guard let middle = place(value, unit, on: scale) else { return nil }
            let band = scale.isCategorical || unit != nil ? band(value, unit, on: scale, gap: 0) : 8
            let length = size == .automatic ? band : thickness(size, of: band)
            return (middle - length / 2, length)
        }
        guard let x = span(entry.x, entry.xUnit, entry.xStart, entry.xEnd, x, entry.thickness),
              let y = span(entry.y, entry.yUnit, entry.yStart, entry.yEnd, y, entry.height) else { return nil }
        return CGRect(x: x.0, y: y.0, width: x.1, height: y.1)
    }

    /// The distance of the bars that are closest to each other, in values of the axis they stand on.
    func gap(_ entries: [TepChartMarkEntry]) -> Double {
        Self.gap(between: entries.enumerated().compactMap { index, entry in bars[index].flatMap { $0.isHorizontal ? entry.y : entry.x } })
    }

    /// Points on the way through `points`.
    static func curve(_ points: [CGPoint], _ method: TepChartInterpolationMethod) -> [CGPoint] {
        guard points.count > 1 else { return points }
        switch method {
        case .linear: return points
        case .stepStart: return [points[0]] + zip(points, points.dropFirst()).flatMap { [CGPoint(x: $0.x, y: $1.y), $1] }
        case .stepEnd: return [points[0]] + zip(points, points.dropFirst()).flatMap { [CGPoint(x: $1.x, y: $0.y), $1] }
        case .stepCenter:
            return [points[0]] + zip(points, points.dropFirst()).flatMap { one, two -> [CGPoint] in
                let middle = (one.x + two.x) / 2
                return [CGPoint(x: middle, y: one.y), CGPoint(x: middle, y: two.y), two]
            }
        case .monotone, .catmullRom, .cardinal:
            guard points.count > 2 else { return points }
            let steps = points.count > 200 ? 4 : 12
            var out = [points[0]]
            let tangents = method == .monotone ? monotone(points) : []
            for index in 0..<(points.count - 1) {
                let one = points[index], two = points[index + 1]
                let start: CGPoint, end: CGPoint
                if method == .monotone {
                    let width = two.x - one.x
                    start = CGPoint(x: width, y: tangents[index] * width)
                    end = CGPoint(x: width, y: tangents[index + 1] * width)
                } else {
                    let before = points[max(0, index - 1)], after = points[min(points.count - 1, index + 2)]
                    start = CGPoint(x: (two.x - before.x) / 2, y: (two.y - before.y) / 2)
                    end = CGPoint(x: (after.x - one.x) / 2, y: (after.y - one.y) / 2)
                }
                for step in 1...steps {
                    let t = Double(step) / Double(steps), t2 = t * t, t3 = t2 * t
                    let a = 2 * t3 - 3 * t2 + 1, b = t3 - 2 * t2 + t, c = 3 * t2 - 2 * t3, d = t3 - t2
                    out.append(CGPoint(x: a * one.x + b * start.x + c * two.x + d * end.x, y: a * one.y + b * start.y + c * two.y + d * end.y))
                }
            }
            return out
        }
    }

    /// The slopes at the points, such that the curve never goes beyond them (Fritsch and Carlson).
    private static func monotone(_ points: [CGPoint]) -> [Double] {
        let slopes = zip(points, points.dropFirst()).map { one, two in two.x == one.x ? 0 : Double((two.y - one.y) / (two.x - one.x)) }
        var tangents = [slopes[0]]
        for (one, two) in zip(slopes, slopes.dropFirst()) {
            tangents.append(one * two <= 0 ? 0 : 2 * one * two / (one + two))
        }
        return tangents + [slopes[slopes.count - 1]]
    }
}

extension TepChartScale {
    mutating func widen(by amount: Double) { domain = (domain.lowerBound - amount)...(domain.upperBound + amount) }
}

extension TepChartMarkEntry {
    var group: String { part ?? series ?? foregroundGroup ?? "" }
}

extension TepChartRenderer {
    @MainActor
    static func drawPlot(
        _ layout: TepChartLayout, entries: [TepChartMarkEntry], configuration: TepChartConfiguration, part: TepChartPart = .whole,
        color colorFor: (TepChartMarkEntry, Int) -> TepCore.Color, into context: inout TepCore.GraphicsContext
    ) {
        let plot = layout.plot, window = part.window
        if case .fixed = part {
            // An axis stays when only the other one scrolls.
            if !layout.scrollsY { layout.yAxis.draw(scale: layout.y, plot: layout.viewport, isVertical: true, hasLines: false, into: &context) }
            if !layout.scrollsX { layout.xAxis.draw(scale: layout.x, plot: layout.viewport, isVertical: false, hasLines: false, into: &context) }
            drawTitles(layout, configuration, into: &context)
            return
        }
        let isWhole = window == nil
        layout.yAxis.draw(scale: layout.y, plot: plot, isVertical: true, hasLabels: isWhole || layout.scrollsY, window: window, into: &context)
        layout.xAxis.draw(scale: layout.x, plot: plot, isVertical: false, hasLabels: isWhole || layout.scrollsX, window: window, into: &context)
        /// Whether something shows in the part that is drawn.
        func isSeen(_ frame: CGRect) -> Bool {
            guard let window else { return true }
            return window.insetBy(dx: -4, dy: -4).intersects(CGRect(x: frame.minX, y: frame.minY, width: max(frame.width, 1), height: max(frame.height, 1)))
        }
        /// Functions go on beyond the axes.
        func clipped(_ entry: TepChartMarkEntry) -> TepCore.GraphicsContext {
            guard entry.isSampled else { return context }
            var inner = context
            inner.clip(to: plot.insetBy(dx: -1, dy: -1))
            return inner
        }
        /// The part of a line from left to right that shows.
        func seen(_ points: [CGPoint]) -> [CGPoint] {
            guard let window, points.count > 2 else { return points }
            let first = points.lastIndex { $0.x < window.minX - 8 } ?? 0
            let last = points[first...].firstIndex { $0.x > window.maxX + 8 } ?? points.count - 1
            return Array(points[first...last])
        }

        var annotations: [(TepChartAnnotation, CGRect)] = []
        func note(_ entry: TepChartMarkEntry, _ frame: CGRect) {
            // Its text can be far longer than the mark.
            if let annotation = entry.annotation, isSeen(frame.insetBy(dx: -300, dy: -100)) { annotations.append((annotation, frame)) }
        }
        /// In the order in which the app has them.
        func groups(_ kind: TepChartMarkKind) -> [[(offset: Int, element: TepChartMarkEntry)]] {
            var order: [String] = [], members: [String: [(offset: Int, element: TepChartMarkEntry)]] = [:]
            for item in entries.enumerated() where item.element.kind == kind {
                if members[item.element.group] == nil { order.append(item.element.group) }
                members[item.element.group, default: []].append(item)
            }
            return order.map { name in
                members[name]![0].element.keepsOrder ? members[name]! : members[name]!.sorted { ($0.element.x?.numericValue ?? 0, $0.offset) < ($1.element.x?.numericValue ?? 0, $1.offset) }
            }
        }

        for group in groups(.area) {
            let points: [(x: Double, from: Double, to: Double)] = group.compactMap { index, entry in
                guard let x = layout.place(entry.x, entry.xUnit, on: layout.x), let area = layout.areas[index], !layout.y.isCategorical else { return nil }
                return (x, layout.y.place(area.from), layout.y.place(area.to))
            }
            guard points.count > 1, let first = group.first else { continue }
            let method = first.element.interpolation
            var path = TepCore.Path()
            path.addLines(seen(TepChartLayout.curve(points.map { CGPoint(x: $0.x, y: $0.to) }, method)))
            for point in seen(TepChartLayout.curve(points.map { CGPoint(x: $0.x, y: $0.from) }, method)).reversed() { path.addLine(to: point) }
            path.closeSubpath()
            // Areas on each other are solid. One alone lets the lines of the axes through.
            let isStacked = first.element.yStart == nil && first.element.color == nil && first.element.foregroundGroup != nil
            clipped(first.element).fill(path, with: .color(colorFor(first.element, first.offset).opacity(first.element.opacity * (isStacked ? 0.8 : first.element.color == nil ? 0.4 : 1))))
            if let top = points.min(by: { $0.to < $1.to }) { note(first.element, CGRect(x: top.x, y: top.to, width: 0, height: 0)) }
        }

        for (index, entry) in entries.enumerated() where entry.kind == .rectangle {
            guard let rect = layout.rect(ofRectangle: entry) else { continue }
            note(entry, rect)
            guard isSeen(rect) else { continue }
            let path = TepCore.Path(roundedRect: rect, cornerRadius: min(entry.hasCornerRadius ? entry.cornerRadius : 0, min(rect.width, rect.height) / 2))
            context.fill(path, with: .color(colorFor(entry, index).opacity(entry.opacity)))
        }

        let gap = layout.gap(entries)
        for (index, entry) in entries.enumerated() where entry.kind == .bar {
            guard let whole = layout.rect(ofBar: index, entry, gap: gap) else { continue }
            let rect = whole.intersection(plot)
            guard !rect.isNull else { continue }
            note(entry, rect)
            guard isSeen(rect) else { continue }
            let radius = min(entry.cornerRadius, min(rect.width, rect.height) / 2)
            let path = radius > 0 ? TepCore.Path(roundedRect: rect, cornerRadius: radius) : TepCore.Path(rect)
            context.fill(path, with: .color(colorFor(entry, index).opacity(entry.opacity)))
        }

        for group in groups(.line) {
            let points = group.compactMap { _, entry in layout.point(entry).map { (entry, $0) } }
            guard let first = group.first, !points.isEmpty else { continue }
            let color = colorFor(first.element, first.offset).opacity(first.element.opacity)
            if points.count > 1 {
                var path = TepCore.Path()
                let line = TepChartLayout.curve(points.map(\.1), first.element.interpolation)
                // Dashes are counted from the start of the line.
                path.addLines(first.element.stroke.dash.isEmpty && !first.element.keepsOrder ? seen(line) : line)
                clipped(first.element).stroke(path, with: .color(color), style: first.element.stroke)
            }
            for (entry, point) in points {
                if entry.symbol != nil || points.count == 1, isSeen(CGRect(x: point.x - 8, y: point.y - 8, width: 16, height: 16)) {
                    let size = max(5, min(8, entry.symbolSize))
                    context.fill(symbol(entry.symbol ?? "circle", at: point, size: size), with: .color(color))
                }
                note(entry, CGRect(x: point.x, y: point.y, width: 0, height: 0))
            }
        }

        for (index, entry) in entries.enumerated() where entry.kind == .point {
            guard let point = layout.point(entry) else { continue }
            let size = max(5, entry.symbolSize)
            guard isSeen(CGRect(x: point.x - size, y: point.y - size, width: size * 2, height: size * 2)) else { continue }
            context.fill(symbol(entry.symbol ?? "circle", at: point, size: size), with: .color(colorFor(entry, index).opacity(entry.opacity)))
            note(entry, CGRect(x: point.x - size / 2, y: point.y - size / 2, width: size, height: size))
        }

        for entry in entries where entry.kind == .rule {
            let from, to: CGPoint
            if let y = layout.place(entry.y, entry.yUnit, on: layout.y) {
                from = CGPoint(x: entry.xStart.flatMap(layout.x.place) ?? plot.minX, y: y)
                to = CGPoint(x: entry.xEnd.flatMap(layout.x.place) ?? plot.maxX, y: y)
            } else if let x = layout.place(entry.x, entry.xUnit, on: layout.x) {
                from = CGPoint(x: x, y: entry.yStart.flatMap(layout.y.place) ?? plot.maxY)
                to = CGPoint(x: x, y: entry.yEnd.flatMap(layout.y.place) ?? plot.minY)
            } else {
                continue
            }
            var path = TepCore.Path()
            path.move(to: from)
            path.addLine(to: to)
            let color = (entry.color ?? entry.foregroundGroup.map { _ in colorFor(entry, 0) } ?? TepCore.Color.secondary).opacity(entry.opacity)
            var stroke = entry.stroke
            if !entry.hasLineStyle { stroke.lineWidth = 1 }
            context.stroke(path, with: .color(color), style: stroke)
            let frame = CGRect(x: min(from.x, to.x), y: min(from.y, to.y), width: abs(to.x - from.x), height: abs(to.y - from.y))
            note(entry, frame)
            if let text = entry.annotationText {
                TepChartAxisLayout.draw([_DrawnText(text, color: color)], at: CGPoint(x: frame.minX + 6, y: max(14, frame.minY - 2)), anchor: .bottomLeading, into: &context)
            }
        }

        // On top of all marks.
        for (annotation, frame) in annotations { draw(annotation, around: frame, chartWidth: layout.width, into: &context) }
        if isWhole { drawTitles(layout, configuration, into: &context) }
    }

    @MainActor
    private static func drawTitles(_ layout: TepChartLayout, _ configuration: TepChartConfiguration, into context: inout TepCore.GraphicsContext) {
        let plot = layout.viewport
        if let title = configuration.yAxisLabel {
            TepChartAxisLayout.draw([_DrawnText(title, color: .secondary)], at: CGPoint(x: 4, y: plot.minY - 6), anchor: .bottomLeading, into: &context)
        }
        if let title = configuration.xAxisLabel {
            let y = plot.maxY + layout.xAxis.room(isOpposite: false, isVertical: false) + 6
            TepChartAxisLayout.draw([_DrawnText(title, color: .secondary)], at: CGPoint(x: plot.midX, y: y), anchor: .top, into: &context)
        }
    }

    @MainActor
    static func draw(_ annotation: TepChartAnnotation, around frame: CGRect, chartWidth: Double, into context: inout TepCore.GraphicsContext) {
        let gap = annotation.spacing
        var (point, anchor): (CGPoint, TepCore.UnitPoint) = switch annotation.place {
        case .above: (CGPoint(x: frame.midX, y: frame.minY - gap), .bottom)
        case .below: (CGPoint(x: frame.midX, y: frame.maxY + gap), .top)
        case .leading: (CGPoint(x: frame.minX - gap, y: frame.midY), .trailing)
        case .trailing: (CGPoint(x: frame.maxX + gap, y: frame.midY), .leading)
        case .center: (CGPoint(x: frame.midX, y: frame.midY), .center)
        }
        // At the leading or trailing end of a long mark.
        if annotation.place == .above || annotation.place == .below, annotation.alignment != 0.5 {
            point.x = frame.minX + frame.width * annotation.alignment
            anchor = TepCore.UnitPoint(x: annotation.alignment, y: anchor.y)
        }
        let size = TepChartAxisLayout.size(annotation.lines)
        // Not beyond the top of the chart.
        point.y = max(point.y, size.height * anchor.y)
        point.x = min(max(point.x, size.width * anchor.x), max(chartWidth - size.width * (1 - anchor.x), 0))
        TepChartAxisLayout.draw(annotation.lines, at: point, anchor: anchor, into: &context)
    }

    static func symbol(_ name: String, at center: CGPoint, size: Double) -> TepCore.Path {
        let half = size / 2
        let rect = CGRect(x: center.x - half, y: center.y - half, width: size, height: size)
        func polygon(_ count: Int, turned: Double = 0, inner: Double? = nil) -> TepCore.Path {
            var path = TepCore.Path()
            let corners = inner == nil ? count : count * 2
            path.addLines((0..<corners).map { index in
                let angle = -Double.pi / 2 + turned + Double(index) * 2 * .pi / Double(corners)
                let radius = half * 1.15 * (index % 2 == 1 ? inner ?? 1 : 1)
                return CGPoint(x: center.x + cos(angle) * radius, y: center.y + sin(angle) * radius)
            })
            path.closeSubpath()
            return path
        }
        switch name {
        case "square": return TepCore.Path(rect)
        case "triangle": return polygon(3)
        case "diamond": return polygon(4)
        case "pentagon": return polygon(5)
        case "asterisk": return polygon(6, inner: 0.4)
        case "plus": return polygon(4, inner: 0.35)
        case "cross": return polygon(4, turned: .pi / 4, inner: 0.35)
        default: return TepCore.Path(ellipseIn: rect)
        }
    }
}
