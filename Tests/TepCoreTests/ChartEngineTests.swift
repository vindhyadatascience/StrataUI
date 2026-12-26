import Foundation
import Testing
@testable import TepCore
@testable import TepCharts

/// What the chart engine draws, on every platform.
@MainActor
@Suite("Chart engine")
struct ChartEngineTests {
    private let size = CGSize(width: 400, height: 300)

    private func bar(_ x: TepChartAxisValue, _ y: TepChartAxisValue, _ group: String? = nil) -> TepChartMarkEntry {
        TepChartMarkEntry(kind: .bar, x: x, y: y, foregroundGroup: group)
    }

    private func layout(_ entries: [TepChartMarkEntry], _ edit: (inout TepChartConfiguration) -> Void = { _ in }) -> TepChartLayout {
        var configuration = TepChartConfiguration()
        edit(&configuration)
        return TepChartRenderer.layout(entries: entries, configuration: configuration, size: size)
    }

    private func texts(_ entries: [TepChartMarkEntry], _ edit: (inout TepChartConfiguration) -> Void = { _ in }) -> [String] {
        var configuration = TepChartConfiguration(), context = TepCore.GraphicsContext()
        edit(&configuration)
        TepChartRenderer.render(entries: entries, configuration: configuration, into: &context, size: size)
        return context.commands.compactMap { if case .drawText(let text, _, _, _, _, _) = $0 { text } else { nil } }
    }

    @Test("Bars of one place are stacked, up and down")
    func stacks() throws {
        let entries = [bar(.categorical("A"), .numeric(3), "x"), bar(.categorical("A"), .numeric(4), "y"), bar(.categorical("A"), .numeric(-2), "z")]
        let layout = layout(entries)
        let first = try #require(layout.rect(ofBar: 0, entries[0], gap: 1)), second = try #require(layout.rect(ofBar: 1, entries[1], gap: 1))
        let below = try #require(layout.rect(ofBar: 2, entries[2], gap: 1))
        #expect(abs(second.maxY - first.minY) < 0.01)
        #expect(abs(first.maxY - layout.y.place(0)) < 0.01)
        #expect(abs(below.minY - layout.y.place(0)) < 0.01)
        #expect(layout.y.domain.upperBound >= 7 && layout.y.domain.lowerBound <= -2)
    }

    @Test("Normalized stacks fill the whole, and unstacked bars all begin at zero")
    func stackingMethods() {
        var one = bar(.categorical("A"), .numeric(1), "x"), three = bar(.categorical("A"), .numeric(3), "y")
        one.stacking = .normalized; three.stacking = .normalized
        let whole = layout([one, three])
        #expect(whole.bars[1]?.from == 0.25 && whole.bars[1]?.to == 1)
        one.stacking = .unstacked; three.stacking = .unstacked
        let own = layout([one, three])
        #expect(own.bars[0]?.from == 0 && own.bars[1]?.from == 0)
    }

    @Test("Bars with a category on y lie, the first at the top")
    func horizontalBars() throws {
        let entries = [bar(.numeric(10), .categorical("Top")), bar(.numeric(5), .categorical("Bottom"))]
        let layout = layout(entries)
        let top = try #require(layout.rect(ofBar: 0, entries[0], gap: 1)), bottom = try #require(layout.rect(ofBar: 1, entries[1], gap: 1))
        #expect(abs(top.width - bottom.width * 2) < 0.01)
        #expect(top.maxY < bottom.minY)
        #expect(top.minX == layout.plot.minX)
    }

    @Test("Bars of different positions are side by side")
    func besideEachOther() throws {
        var one = bar(.categorical("A"), .numeric(1)), two = bar(.categorical("A"), .numeric(1))
        one.positionGroup = "1"; two.positionGroup = "2"
        let layout = layout([one, two])
        let left = try #require(layout.rect(ofBar: 0, one, gap: 1)), right = try #require(layout.rect(ofBar: 1, two, gap: 1))
        #expect(abs(left.maxX - right.minX) < 0.01)
        #expect(left.height == right.height)
    }

    @Test("A bar at a number is whole in the plot")
    func numericBars() throws {
        let entries = (1...5).map { bar(.numeric(Double($0)), .numeric(2)) }
        let layout = layout(entries), gap = layout.gap(entries)
        let first = try #require(layout.rect(ofBar: 0, entries[0], gap: gap)), second = try #require(layout.rect(ofBar: 1, entries[1], gap: gap))
        #expect(first.minX >= layout.plot.minX)
        #expect(first.maxX < second.minX)
    }

    @Test("A date with a unit has a bar as wide as that unit's part")
    func dayBars() throws {
        let day = Calendar.current.startOfDay(for: Date(timeIntervalSince1970: 1_700_000_000))
        let entries = (0..<4).map { index -> TepChartMarkEntry in
            var entry = bar(.date(Calendar.current.date(byAdding: .day, value: index, to: day)!.addingTimeInterval(3600)), .numeric(1))
            entry.xUnit = .day
            return entry
        }
        let layout = layout(entries)
        let first = try #require(layout.rect(ofBar: 0, entries[0], gap: 1))
        #expect(abs(first.midX - (layout.plot.minX + layout.plot.width / 8)) < 1)
        #expect(abs(first.width - layout.plot.width / 4 * 0.7) < 1)
    }

    @Test("Axes have round numbers")
    func roundNumbers() {
        #expect(TepChartScale.step(from: 0, to: 97, count: 5) == 20)
        let line = [TepChartMarkEntry(kind: .line, x: .numeric(0), y: .numeric(3)), TepChartMarkEntry(kind: .line, x: .numeric(1), y: .numeric(97))]
        let drawn = texts(line)
        for label in ["0", "20", "40", "100", "0.2", "0.6"] { #expect(drawn.contains(label), "\(label) in \(drawn)") }
    }

    @Test("Axes of numbers begin at zero, unless the app doesn't want that")
    func beginsAtZero() {
        let line = [TepChartMarkEntry(kind: .line, x: .numeric(50), y: .numeric(80)), TepChartMarkEntry(kind: .line, x: .numeric(60), y: .numeric(90))]
        #expect(layout(line).y.domain.lowerBound == 0 && layout(line).x.domain.lowerBound == 0)
        #expect(layout(line) { $0.yIncludesZero = false }.y.domain.lowerBound == 80)
    }

    @Test("Strides of months begin with their first days, also after a month of 31 days")
    func monthStride() {
        let calendar = Calendar.current
        let start = calendar.date(from: DateComponents(year: 2025, month: 1, day: 10))!, end = calendar.date(from: DateComponents(year: 2025, month: 6, day: 20))!
        let scale = TepChartScale(values: [.date(start), .date(end)], fixed: nil, order: nil, includesZero: false, rounds: false)
        let found = scale.ticks(.dates(.month, count: 1)).values.compactMap { value -> DateComponents? in
            guard case .date(let date) = value else { return nil }
            return calendar.dateComponents([.month, .day], from: date)
        }
        #expect(found.map(\.month) == [2, 3, 4, 5, 6])
        #expect(found.allSatisfy { $0.day == 1 })
    }

    @Test("An app's marks decide about values, labels and sides")
    func ownMarks() {
        let entries = [bar(.categorical("A"), .numeric(10))]
        let marks = TepChartAxisMarks(isOpposite: true, values: .explicit([.numeric(0), .numeric(5), .numeric(99)])) { tick in
            var label = TepChartAxisLabel()
            label.lines = [_DrawnText("no. \(tick.index)")]
            return [.label(label)]
        }
        let drawn = texts(entries) { $0.yAxis = TepChartAxis([marks]) }
        #expect(drawn.filter { $0.hasPrefix("no.") } == ["no. 0", "no. 1"])
        #expect(!drawn.contains("10"))
        let own = layout(entries) { $0.yAxis = TepChartAxis([marks]) }, usual = layout(entries)
        #expect(own.plot.minX < usual.plot.minX && own.plot.maxX < usual.plot.maxX)
        #expect(!texts(entries) { $0.yAxis = TepChartAxis([]) }.contains("10"))
    }

    @Test("Labels that would lie on each other are left out")
    func crowdedLabels() {
        let names = (0..<40).map { "Category number \($0)" }
        let drawn = texts(names.map { bar(.categorical($0), .numeric(1)) })
        #expect((1...4).contains(drawn.count { $0.hasPrefix("Category") }), "\(drawn)")
    }

    @Test("Curves go through their points, and monotone ones never beyond them")
    func curves() {
        let points = [CGPoint(x: 0, y: 0), CGPoint(x: 10, y: 0), CGPoint(x: 20, y: 50), CGPoint(x: 30, y: 50)]
        for method in [TepChartInterpolationMethod.monotone, .catmullRom, .cardinal, .stepStart, .stepCenter, .stepEnd] {
            let curve = TepChartLayout.curve(points, method)
            for point in points { #expect(curve.contains { abs($0.x - point.x) < 0.01 && abs($0.y - point.y) < 0.01 }, "\(method)") }
        }
        #expect(TepChartLayout.curve(points, .monotone).allSatisfy { $0.y >= -0.01 && $0.y <= 50.01 })
    }

    @Test("An annotation is drawn above its bar")
    func annotation() throws {
        var entry = bar(.categorical("A"), .numeric(10))
        entry.annotation = TepChartAnnotation(lines: [_DrawnText("ten")], place: .above, spacing: 3)
        var context = TepCore.GraphicsContext()
        TepChartRenderer.render(entries: [entry], into: &context, size: size)
        let place = context.commands.compactMap { if case .drawText("ten", let place, _, _, _, _) = $0 { place } else { nil } }.first
        let rect = try #require(layout([entry]).rect(ofBar: 0, entry, gap: 1))
        #expect(try #require(place).y <= rect.minY)
    }

    @Test("Texts are found in the views of a label")
    func textsInViews() {
        let isLong = false
        let view = TepCore.VStack {
            TepCore.Text(verbatim: "one").bold()
            TepCore.HStack { TepCore.Text(verbatim: "two"); TepCore.Text(verbatim: "three") }
            if isLong { TepCore.Text(verbatim: "four") } else { TepCore.Text(verbatim: "five").padding() }
        }
        let lines = _drawnText(in: view)
        #expect(lines.map(\.text) == ["one", "two three", "five"])
        #expect(lines.first?.isBold == true)
    }

    @Test("Empty charts and odd values don't stop the app")
    func oddValues() {
        for values in [[], [Double.nan], [.infinity, 1], [0, 0], [1e300, -1e300], [-5, -5]] as [[Double]] {
            _ = texts(values.map { bar(.numeric($0), .numeric($0)) })
            _ = texts(values.map { TepChartMarkEntry(kind: .line, x: .categorical("A"), y: .numeric($0)) })
        }
    }

    // MARK: Scrolling and selection. The numbers are those of Apple's charts for the same marks.

    private func numbers(_ count: Int) -> [TepChartMarkEntry] {
        (0..<count).map { TepChartMarkEntry(kind: .line, x: .numeric(Double($0)), y: .numeric(Double($0))) }
    }

    @Test("A chart that scrolls shows a third of its axis, or as much as the app says")
    func scrollingLengths() {
        let entries = numbers(41)
        let still = layout(entries) { $0.xVisible = 10 }
        #expect(still.plot == still.viewport)
        let third = layout(entries) { $0.scrollsX = true }
        #expect(abs(third.plot.width - third.viewport.width * 3) < 0.01 && third.plot.height == third.viewport.height)
        let quarter = layout(entries) { $0.scrollsX = true; $0.xVisible = 10 }
        #expect(abs(quarter.plot.width - quarter.viewport.width * 4) < 0.01)
        #expect(quarter.xAxis.marks[0].marks.count > still.xAxis.marks[0].marks.count * 2)
        let names = (0..<40).map { bar(.categorical("n\($0)"), .numeric(1)) }
        let five = layout(names) { $0.scrollsX = true; $0.xVisible = 5 }
        #expect(abs(five.plot.width - five.viewport.width * 8) < 0.01)
        let all = layout(entries) { $0.scrollsX = true; $0.xVisible = 1000 }
        #expect(all.plot.width == all.viewport.width)
        let up = layout(entries) { $0.scrollsY = true; $0.yVisible = 10 }
        #expect(abs(up.plot.height - up.viewport.height * 4) < 0.01 && up.plot.width == up.viewport.width)
    }

    @Test("Of a chart that scrolls, titles and the other axis stay, and a piece has only what shows in it")
    func scrollingParts() {
        let entries = (0..<40).map { bar(.categorical("n\($0)"), .numeric(50)) }
        var configuration = TepChartConfiguration()
        (configuration.scrollsX, configuration.xVisible, configuration.xAxisLabel) = (true, 5, "Title")
        let layout = TepChartRenderer.layout(entries: entries, configuration: configuration, size: size)
        func drawn(_ part: TepChartPart) -> (texts: [String], shapes: Int) {
            var context = TepCore.GraphicsContext()
            TepChartRenderer.draw(part, of: layout, entries: entries, configuration: configuration, size: size, into: &context)
            let texts: [String] = context.commands.compactMap { if case .drawText(let text, _, _, _, _, _) = $0 { text } else { nil } }
            return (texts, context.commands.count { if case .fill = $0 { true } else { false } })
        }
        let fixed = drawn(.fixed)
        #expect(fixed.texts.contains("Title") && fixed.texts.contains("50"))
        #expect(!fixed.texts.contains("n0") && fixed.shapes == 0)
        let page = layout.viewport.width
        let second = drawn(.scrolling(CGRect(x: layout.plot.minX + page, y: 0, width: page, height: 300)))
        #expect(second.texts.contains("n7") && !second.texts.contains("n30") && !second.texts.contains("50") && !second.texts.contains("Title"))
        #expect((5...7).contains(second.shapes), "\(second.shapes)")
    }

    @Test("Axes can be logarithmic, bent, reversed, and end before the plot")
    func scaleTypes() throws {
        let entries = [2.0, 50].map { TepChartMarkEntry(kind: .point, x: .numeric($0), y: .numeric($0)) }
        func part(_ scale: TepChartScale, _ value: Double) -> Double { (scale.place(value) - scale.start) / (scale.end - scale.start) }
        let log = layout(entries) { $0.xScale.type = .log; $0.yScale.type = .log }
        #expect(log.x.domain == 1...100 && log.y.domain == 1...100)
        #expect(abs(part(log.x, 10) - 0.5) < 0.001 && log.x.value(at: log.x.place(10))?.numericValue.map { abs($0 - 10) < 0.001 } == true)
        #expect(log.y.ticks(.automatic(count: nil)).values == [.numeric(1), .numeric(10), .numeric(100)])
        let wide = [-100.0, 100].map { TepChartMarkEntry(kind: .point, x: .numeric($0), y: .numeric($0)) }
        let bent = layout(wide) { $0.xScale.type = .symmetricLog; $0.yScale.type = .symmetricLog(slopeAtZero: 2) }
        #expect(abs(part(bent.x, 1) - (0.5 + 0.0751)) < 0.001 && abs(part(bent.y, 1) - (0.5 + 0.1036)) < 0.001)
        let root = layout(entries + [TepChartMarkEntry(kind: .point, x: .numeric(100), y: .numeric(100))]) { $0.xScale.type = .squareRoot }
        #expect(abs(part(root.x, 10) - 0.316) < 0.001)
        let turned = layout(entries) { $0.xScale.isReversed = true; $0.xScale.startPadding = 10; $0.xScale.endPadding = 30 }
        #expect(abs(turned.x.place(0) - (turned.plot.maxX - 10)) < 0.01 && abs(turned.x.place(50) - (turned.plot.minX + 30)) < 0.01)
        // A bar can't begin at zero there, but it is drawn.
        let bars = layout([bar(.categorical("A"), .numeric(500))]) { $0.yScale.type = .log }
        #expect(bars.y.domain.lowerBound > 0 && bars.rect(ofBar: 0, bar(.categorical("A"), .numeric(500)), gap: 1).map { $0.height.isFinite } == true)
    }

    @Test("Functions are drawn over the axis, end at gaps and poles, and don't stretch the chart by them")
    func functions() {
        func function(_ domain: ClosedRange<Double>? = nil, _ body: @escaping @Sendable (Double) -> Double) -> TepChartMarkEntry {
            var entry = TepChartMarkEntry(kind: .line)
            entry.function = TepChartFunction(body: .line(body), domain: domain)
            return entry
        }
        func axes(_ entries: [TepChartMarkEntry], x: ClosedRange<Double>? = nil) -> (x: ClosedRange<Double>, y: ClosedRange<Double>, parts: Int) {
            var configuration = TepChartConfiguration()
            configuration.xDomain = x
            let all = TepChartRenderer.expanded(entries, configuration)
            let layout = TepChartRenderer.layout(entries: all, configuration: configuration, size: size)
            return (layout.x.domain, layout.y.domain, Set(all.compactMap(\.part)).count)
        }
        let square = axes([function { $0 * $0 }])
        #expect(square.x == -10...10 && square.y == 0...100 && square.parts == 1)
        #expect(axes([function(0...3) { $0 * $0 }]).x == 0...3)
        #expect(axes([function(0...3) { $0 * $0 }], x: -2...10).y == 0...10)
        let points = [2.0, 7].map { TepChartMarkEntry(kind: .point, x: .numeric($0), y: .numeric($0)) }
        #expect(axes(points + [function { $0 * $0 }]).x == 0...7)
        let inverse = axes([function { 1 / $0 }], x: -2...2)
        #expect(inverse.parts == 2 && inverse.y.upperBound <= 6 && inverse.y.lowerBound >= -6, "\(inverse)")
        #expect(axes([function { tan($0) }], x: -2...2).parts == 3)
        #expect(axes([function { $0 > 5 && $0 < 5.2 ? 1000 : 1 }], x: 0...10).y == 0...1000)
        #expect(axes([function { sqrt($0) }], x: -4...4).y == 0...2)
        var circle = TepChartMarkEntry(kind: .line)
        circle.function = TepChartFunction(body: .curve { (cos($0), sin($0)) }, domain: 0...6.28)
        let round = axes([circle])
        #expect(abs(round.x.lowerBound + 1) < 0.001 && round.y == -1...1)
    }

    @Test("Numbers have colors and sizes by how large they are, names in turn")
    func stylesByValue() {
        func entries(_ values: [TepChartAxisValue]) -> [TepChartMarkEntry] {
            values.map { value in
                var entry = TepChartMarkEntry(kind: .point, x: .numeric(1), y: .numeric(1))
                entry.setForeground(value)
                entry.sizeKey = value
                entry.lineStyleGroup = value.labelText
                return entry
            }
        }
        let red = TepCore.Color(red: 1, green: 0, blue: 0), blue = TepCore.Color(red: 0, green: 0, blue: 1)
        var configuration = TepChartConfiguration()
        configuration.styles.colors = [red, blue]
        let numbers = entries((0..<5).map { .numeric(Double($0)) })
        func colors(_ entries: [TepChartMarkEntry]) -> [TepCore.Color] {
            let colors = TepChartColors(entries, configuration)
            return entries.enumerated().map { colors.color($1, $0) }
        }
        #expect(colors(numbers) == [red, red, blue, blue, blue])
        #expect(colors(entries(["a", "b", "c"].map { .categorical($0) })) == [red, blue, red])
        configuration.styles.isGradient = true
        #expect(colors(numbers)[2] == TepCore.Color(red: 0.5, green: 0, blue: 0.5))
        let sized = TepChartStyles().applied(to: numbers)
        #expect(abs(sized[4].symbolSize * sized[4].symbolSize - 1200) < 0.01 && abs(sized[2].symbolSize * sized[2].symbolSize - 600) < 0.01)
        #expect(sized[0].lineStyle?.dash == [] && sized[1].lineStyle?.dash != [])
    }

    #if !((os(macOS) || os(iOS)) && canImport(Charts))
    private struct Sale { var month: String; var amount: Double; var isGood: Bool; var kind: String }

    @Test("Plots have a mark for each element of a collection")
    func plotsOfData() {
        let sales = [Sale(month: "Jan", amount: 3, isGood: true, kind: "A"), Sale(month: "Feb", amount: 5, isGood: false, kind: "B")]
        let chart = Chart {
            BarPlot(sales, x: .value("Month", \.month), y: .value("Amount", \.amount)).foregroundStyle(by: .value("Kind", \.kind)).cornerRadius(2)
            LinePlot(sales, x: .value("Month", \.month), y: .value("Amount", \.amount)).foregroundStyle(.red)
            LinePlot(x: "x", y: "y") { x in x * 2 }
            RulePlot(sales, y: .value("Amount", \.amount))
        }
        .chartYScale(domain: .automatic(includesZero: false)).chartXScale(range: .plotDimension(padding: 5)).chartYScale(domain: 1...10, type: .log)
        #expect(chart.entries.map(\.kind) == [.bar, .bar, .line, .line, .line, .rule, .rule])
        #expect(chart.entries[1].x == .categorical("Feb") && chart.entries[1].foregroundGroup == "B" && chart.entries[1].cornerRadius == 2)
        #expect(chart.configuration.xScale.startPadding == 5 && chart.configuration.yScale.type == .log && chart.configuration.yDomain == 1...10)
    }

    private final class Picked { var x: Double?; var whole: Int?; var name: String?; var range: ClosedRange<Double>?; var angle: Double?; var names: ClosedRange<String>? }

    @Test("Selection goes on beyond the ends, rounds whole numbers, and adds up sectors from the top")
    func selection() {
        let picked = Picked()
        func binding<V>(_ path: ReferenceWritableKeyPath<Picked, V>) -> Binding<V> { Binding(get: { picked[keyPath: path] }, set: { picked[keyPath: path] = $0 }) }
        var all = ChartSelection()
        all.xValue = [ChartSelection.value(binding(\.x)), ChartSelection.value(binding(\.whole)), ChartSelection.value(binding(\.name))]
        all.xRange = [ChartSelection.range(binding(\.range)), ChartSelection.range(binding(\.names))]
        all.angle = [ChartSelection.value(binding(\.angle))]
        func proxy(_ entries: [TepChartMarkEntry]) -> ChartProxy { ChartProxy(layout(entries), entries, in: CGRect(origin: .zero, size: size), select: all) }

        let line = proxy(numbers(11)), one = line.plotSize.width / 10
        line.selectXValue(at: one * 2.5)
        #expect(abs((picked.x ?? 0) - 2.5) < 0.001 && picked.whole == 3 && picked.name == nil)
        line.selectXValue(at: one * 0.4)
        #expect(picked.whole == 0)
        line.selectXValue(at: -one)
        #expect(picked.whole == -1)
        line.selectXRange(from: one * 9, to: one * 3)
        #expect(picked.range.map { abs($0.lowerBound - 3) < 0.001 && abs($0.upperBound - 9) < 0.001 } == true)
        #expect(line.xDomain(dataType: Double.self) == [0, 10])

        let bars = proxy((0..<4).map { bar(.categorical("n\($0)"), .numeric(1)) })
        bars.selectXValue(at: bars.plotSize.width * 0.3)
        #expect(picked.name == "n1")
        bars.selectXValue(at: bars.plotSize.width + 40)
        #expect(picked.name == "n3")
        bars.selectXRange(from: 0, to: 100)
        #expect(picked.names == nil && picked.range == nil)
        #expect(bars.positionRange(forX: "n1").map { abs($0.lowerBound - bars.plotSize.width / 4) < 0.01 } == true)

        let pie = proxy([1, 2, 3].map { TepChartMarkEntry(kind: .sector, angle: $0) })
        pie.selectAngleValue(at: .degrees(90))
        #expect(picked.angle == 1.5)
        let middle = CGPoint(x: pie.plotSize.width / 2, y: pie.plotSize.height / 2)
        #expect(abs(pie.angle(at: CGPoint(x: middle.x + 50, y: middle.y)).degrees - 90) < 0.001)
        #expect(abs(pie.angle(at: CGPoint(x: middle.x - 50, y: middle.y)).degrees - 270) < 0.001)
    }

    @Test("Scrolling stops at round values, after a long way at major ones")
    func scrollStops() {
        var scale = TepChartScale(values: [.numeric(0), .numeric(100)], fixed: nil, order: nil, includesZero: true, rounds: false)
        (scale.start, scale.end) = (0, 1000)
        let stops = ValueAlignedChartScrollTargetBehavior(unit: 5, majorAlignment: .unit(20))
        #expect(stops.stop(83, from: 60, page: 200, foot: 0, on: scale, stops.x) == 100)
        #expect(stops.stop(283, from: 60, page: 200, foot: 0, on: scale, stops.x) == 200)
        let always = ValueAlignedChartScrollTargetBehavior(unit: 5, limitBehavior: .always)
        #expect(always.stop(900, from: 100, page: 200, foot: 0, on: scale, always.x) == 300)

        let calendar = Calendar.current, new = calendar.date(from: DateComponents(year: 2025, month: 3, day: 1))!
        var dates = TepChartScale(values: [.date(new), .date(new + 86400 * 10)], fixed: nil, order: nil, includesZero: false, rounds: false)
        (dates.start, dates.end) = (0, 1000)
        let days = ValueAlignedChartScrollTargetBehavior(matching: DateComponents(hour: 0))
        #expect(abs(days.stop(280, from: 200, page: 300, foot: 0, on: dates, days.x) - 300) < 0.01)
        #expect(abs(days.stop(130, from: 200, page: 300, foot: 0, on: dates, days.x) - 100) < 0.01)
    }
    #endif
}
