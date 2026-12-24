import Foundation
import Testing
import TepCore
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
}
