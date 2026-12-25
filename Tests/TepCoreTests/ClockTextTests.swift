import Foundation
import Testing
@testable import TepCore

/// What is expected here was printed by SwiftUI on macOS 27.
@MainActor
@Suite("Texts that count by themselves")
struct ClockTextTests {
    let english = Locale(identifier: "en_US"), german = Locale(identifier: "de_DE")
    let start = Date(timeIntervalSince1970: 1_700_000_000) // Tuesday, November 14, 2023, 22:13:20
    var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    /// ICU's narrow spaces differ between its versions.
    func plain(_ text: String) -> String { text.replacingOccurrences(of: "\u{202F}", with: " ") }
    func text(_ text: AttributedString) -> String { plain(String(text.characters)) }

    @Test("A stopwatch and timers")
    func clocks() {
        typealias Style = SystemFormatStyle
        let hour = start..<start.addingTimeInterval(4000), day = start..<start.addingTimeInterval(1e5)
        func row(_ seconds: Double) -> [String] {
            let now = start.addingTimeInterval(seconds)
            return [
                text(Style.Stopwatch(startingAt: start).locale(english).format(now)),
                text(Style.Stopwatch(startingAt: start, showsHours: false).locale(english).format(now)),
                text(Style.Stopwatch(startingAt: start, maxFieldCount: 2, maxPrecision: .seconds(1)).locale(english).format(now)),
                text(Style.Timer(countingDownIn: hour).locale(english).format(now)),
                text(Style.Timer(countingUpIn: hour).locale(english).format(now)),
                text(Style.Timer(countingDownIn: start..<start.addingTimeInterval(70), maxPrecision: .milliseconds(100)).locale(english).format(now)),
                text(Style.Timer(countingDownIn: hour, showsHours: false, maxFieldCount: 2).locale(english).format(now)),
            ]
        }
        #expect(row(0) == ["00:00.00", "00:00.00", "00:00", "1:06:40", "0:00", "1:10.0", "66:40"])
        #expect(row(0.5) == ["00:00.50", "00:00.50", "00:00", "1:06:40", "0:00", "1:09.5", "66:40"])
        #expect(row(1.234) == ["00:01.23", "00:01.23", "00:01", "1:06:39", "0:01", "1:08.8", "66:39"])
        #expect(row(59.99) == ["00:59.99", "00:59.99", "00:59", "1:05:41", "0:59", "0:10.1", "65:41"])
        #expect(row(65.25) == ["01:05.25", "01:05.25", "01:05", "1:05:35", "1:05", "0:04.8", "65:35"])
        #expect(row(3725.5) == ["01:02:05.50", "62:05.50", "1 hour, 2 minutes", "4:35", "1:02:05", "0:00.0", "4:35"])
        #expect(row(90061.5) == ["25:01:01.50", "1501:01.50", "25 hours, 1 minute", "0:00", "1:06:40", "0:00.0", "0:00"])

        func up(_ fields: Int, _ seconds: Double) -> String {
            text(Style.Timer(countingUpIn: day, maxFieldCount: fields, maxPrecision: .milliseconds(10)).locale(english).format(start.addingTimeInterval(seconds)))
        }
        #expect([5.25, 65.25, 3725.25].map { up(1, $0) } == ["5 seconds", "1 minute", "1 hour"])
        #expect([5.25, 65.25, 3725.25].map { up(3, $0) } == ["0:05.25", "1:05.25", "1:02:05"])
        #expect(up(4, 3725.25) == "1:02:05.25")
        func minutes(_ seconds: Double) -> [String] {
            let now = start.addingTimeInterval(seconds)
            return [
                text(Style.Timer(countingUpIn: day, maxPrecision: .seconds(60)).locale(english).format(now)),
                text(Style.Timer(countingDownIn: day, maxPrecision: .seconds(60)).locale(english).format(now)),
                text(Style.Stopwatch(startingAt: start, maxPrecision: .seconds(3600)).locale(english).format(now)),
            ]
        }
        #expect(minutes(5.25) == ["0 minutes", "27 hours, 46 minutes", "0 hours"])
        #expect(minutes(3725.25) == ["1 hour, 2 minutes", "26 hours, 44 minutes", "1 hour"])
    }

    @Test("How far a date is from another")
    func offsets() {
        func offset(_ seconds: Double, _ count: Int = 2, _ locale: Locale? = nil, sign: NumberFormatStyleConfiguration.SignDisplayStrategy = .automatic) -> String {
            text(SystemFormatStyle.DateOffset(to: start, maxFieldCount: count, sign: sign).calendar(calendar).locale(locale ?? english)
                .format(start.addingTimeInterval(seconds)))
        }
        #expect([0.5, -0.5, 65.5, -65.5, 3600.5, 86400.5, 90061.5, 700_000.5].map { offset($0) } == [
            "0 seconds", "−0 seconds", "1 minute, 5 seconds", "−1 minute, 5 seconds", "1 hour, 0 minutes", "1 day", "1 day, 1 hour", "1 week, 1 day",
        ])
        #expect([2_700_000.5, 30_000_000.5, 40_000_000.5].map { offset($0) } == ["1 month", "11 months, 1 week", "1 year, 3 months"])
        #expect([3605, 86405, 86700, 608_400, 2_685_600].map { offset($0, 3) } == [
            "1 hour, 0 minutes, 5 seconds", "1 day", "1 day, 5 minutes", "1 week, 1 hour", "1 month, 1 day",
        ])
        #expect(offset(-65.5, 1, sign: .never) == "1 minute")
        #expect(offset(3725.5, 3, sign: .always()) == "+1 hour, 2 minutes, 5 seconds")
        #expect([65.5, 90061.5, 3e7, 4e7].map { offset($0, 2, german) } == [
            "1 Minute und 5 Sekunden", "1 Tag und 1 Stunde", "11 Monate und 1 Woche", "1 Jahr und 3 Monate",
        ])
        // A language whose months aren't known counts in weeks.
        let polish = offset(2_700_000.5, 2, Locale(identifier: "pl_PL"))
        #expect(polish.contains("4") && polish.contains("tyg"), "\(polish)")
    }

    @available(macOS 15, *)
    @Test("A date by how long ago it was, or as a date")
    func references() {
        func reference(_ seconds: Double, _ count: Int = 2, _ threshold: Date.RelativeFormatStyle.Field = .day) -> String {
            text(SystemFormatStyle.DateReference(to: start, maxFieldCount: count, thresholdField: threshold).calendar(calendar).locale(english)
                .format(start.addingTimeInterval(seconds)))
        }
        #expect([20, 31, -31, 3569, 3570, 86400, 1.2e6, 1.5e6, 5e6].map { reference($0) } == [
            "now", "1 minute ago", "in 1 minute", "59 minutes ago", "1 hour ago", "yesterday", "14 days ago", "Tuesday, November 14", "November 2023",
        ])
        #expect([5e4, 9e4, 1.5e6, 5e6].map { reference($0, 1, .hour) } == ["14 hours ago", "Tuesday 14", "November", "2023"])
        #expect([9e4, 1.5e6, 5e6].map { reference($0, 3, .hour) } == ["Tuesday 14, 10:13 PM", "Tuesday, November 14 at 10 PM", "November 14, 2023"])
        #expect([1.5e6, 5e6, 5e7].map { reference($0, 2, .year) } == ["18 days ago", "2 months ago", "2 years ago"])
    }

    @available(macOS 15, *)
    @Test("They say when they change: not before, and then they do")
    func changes() {
        let end = start.addingTimeInterval(4000)
        func check<F: DiscreteFormatStyle>(_ name: String, _ style: F, from: Double) where F.FormatInput == Date, F.FormatOutput == AttributedString {
            var now = start.addingTimeInterval(from)
            func shown(_ date: Date) -> String { text(style.format(date)) }
            for _ in 0..<40 {
                guard let next = style.discreteInput(after: now) else { return }
                let place = "\(name) \(now.timeIntervalSince(start)): \(shown(now)), \(next.timeIntervalSince(start)): \(shown(next))"
                let before = now.addingTimeInterval(next.timeIntervalSince(now) * 0.98)
                let isMoment = next.timeIntervalSince(now) < 1e-4
                #expect(next > now && (isMoment || shown(before) == shown(now)) && shown(next) != shown(now), "\(place)")
                if let back = style.discreteInput(before: next) {
                    #expect(back < next && shown(back) != shown(next), "\(place) back \(back.timeIntervalSince(start)): \(shown(back))")
                }
                now = next
            }
        }
        for from in [0, 0.004, 3595.5, 3999.2] {
            check("stopwatch", SystemFormatStyle.Stopwatch(startingAt: start), from: from)
            check("up", SystemFormatStyle.Timer(countingUpIn: start..<end), from: from)
            check("down", SystemFormatStyle.Timer(countingDownIn: start..<end), from: from)
            check("tenths", SystemFormatStyle.Timer(countingDownIn: start..<end, maxPrecision: .milliseconds(100)), from: from)
            check("minutes", SystemFormatStyle.Timer(countingDownIn: start..<end, maxPrecision: .seconds(60)), from: from)
        }
        for from in [-4e7, -90000, -3700, -65, -3, 0, 3500, 86000, 2.5e6] {
            check("offset", SystemFormatStyle.DateOffset(to: start).calendar(calendar), from: from)
            check("one", SystemFormatStyle.DateOffset(to: start, maxFieldCount: 1, sign: .never).calendar(calendar), from: from)
            check("reference", SystemFormatStyle.DateReference(to: start).calendar(calendar).locale(english), from: from)
            check("hour", SystemFormatStyle.DateReference(to: start, thresholdField: .hour).calendar(calendar).locale(english), from: from)
        }
    }

    @Test("The styles of a date")
    func dateStyles() {
        let now = Date()
        func shown(_ seconds: Double, _ style: Text.DateStyle) -> String {
            plain(Text(now.addingTimeInterval(seconds), style: style).pieces(for: english, at: now).map(\.text).joined())
        }
        #expect([5.5, -65.5, 3725.5, -90061.5].map { shown($0, .timer) } == ["0:05", "1:05", "1:02:05", "25:01:01"])
        #expect([5.5, -65.5, 3725.5, -86401].map { shown($0, .relative) } == ["5 sec", "1 min, 5 sec", "1 hr, 2 min", "1 day"])
        #expect([5.5, -65.5, 3725.5].map { shown($0, .offset) } == ["−5 seconds", "+1 minute", "−1 hour"])
        func timer(_ range: ClosedRange<Double>, pause: Double? = nil, down: Bool = true, hours: Bool = true) -> String {
            let interval = now.addingTimeInterval(range.lowerBound)...now.addingTimeInterval(range.upperBound)
            return Text(timerInterval: interval, pauseTime: pause.map(now.addingTimeInterval), countsDown: down, showsHours: hours)
                .pieces(for: english, at: now).map(\.text).joined()
        }
        #expect([timer(-10...90), timer(-10...90, down: false), timer(-10...4000), timer(-10...4000, hours: false)] == ["1:30", "0:10", "1:06:40", "66:40"])
        #expect([timer(10...90), timer(-100 ... -10), timer(-10...90, pause: 20), timer(-10...90, pause: -5)] == ["1:20", "0:00", "1:30", "1:35"])
    }

    @Test("A text on the screen counts, alone, joined, in a sentence and in a button, and stops")
    func counting() async throws {
        let backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
        let now = Date(), end = now.addingTimeInterval(1.5)
        reconciler.mount(VStack {
            Text(timerInterval: now...end)
            Text("Left: ").bold() + Text(timerInterval: now...end)
            Text("\(Text(timerInterval: now...end).italic()) to go")
            Button {} label: { Text(timerInterval: now...end) }
            ProgressView(timerInterval: now...end)
            Text("still")
        })
        defer { reconciler.unmount() }
        func texts() -> [String] { backend.findWidgets { $0.descriptor.kind == .text }.compactMap(\.descriptor.properties.text).sorted() }
        func progress() -> Double? { backend.findWidgets { $0.descriptor.kind == .progress }.first?.descriptor.properties.doubleValue }
        let first = texts(), full = try #require(progress())
        // On a busy machine the first of them may be there after the first second already.
        let isLate = Date() > now.addingTimeInterval(0.4)
        #expect(isLate || first == ["0:02", "0:02", "0:02", "0:02 to go", "Left: 0:02", "still"])
        #expect(isLate || full > 0.5)
        while Date() < end.addingTimeInterval(0.4) {
            try await Task.sleep(for: .milliseconds(20))
            reconciler.flushIfNeeded()
        }
        let done = ["0:00", "0:00", "0:00", "0:00 to go", "Left: 0:00", "still"]
        while progress() != 0 || texts() != done, Date() < end.addingTimeInterval(20) {
            try await Task.sleep(for: .milliseconds(20))
            reconciler.flushIfNeeded()
        }
        #expect(texts() == done)
        #expect(progress() == 0)
        let run = try #require(backend.findWidgets { $0.descriptor.properties.text == "0:00 to go" }.first?.descriptor.properties.textRuns)
        #expect(run.map(\.text) == ["0:00", " to go"] && run[0].isItalic == true)
    }

    @available(macOS 15, *)
    @Test("Sources of time, and a stopwatch on the screen")
    func sources() async throws {
        let now = Date()
        func shown(_ text: Text) -> String { text.pieces(for: english, at: now).map(\.text).joined() }
        #expect(shown(Text(.durationOffset(to: now.addingTimeInterval(-65.5)), format: .time(pattern: .minuteSecond))) == "1:06")
        #expect(shown(Text("Up for \(.currentDate, format: SystemFormatStyle.DateOffset(to: now.addingTimeInterval(-65)))")) == "Up for 1 minute, 5 seconds")
        #if !canImport(Darwin) // There, Apple's own are in reach of a test too.
        #expect(shown(Text(.currentDate, format: .stopwatch(startingAt: now.addingTimeInterval(-65), maxPrecision: .seconds(1)))) == "01:05")
        #expect(shown(Text(.currentDate, format: .timer(countingUpIn: now.addingTimeInterval(-65)..<now))) == "1:05")
        #expect(shown(Text(.currentDate, format: .offset(to: now.addingTimeInterval(-65)))) == "1 minute, 5 seconds")
        #expect(shown(Text(.currentDate, format: .reference(to: now.addingTimeInterval(-65)))) == "1 minute ago")
        #endif

        let backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
        reconciler.mount(Text(.currentDate, format: SystemFormatStyle.Stopwatch(startingAt: now, maxPrecision: .milliseconds(100))))
        defer { reconciler.unmount() }
        var seen: Set<String> = []
        // Other tests keep the main actor busy.
        while seen.count < 4, Date() < now.addingTimeInterval(20) {
            try await Task.sleep(for: .milliseconds(10))
            reconciler.flushIfNeeded()
            if let text = backend.findWidgets(where: { $0.descriptor.kind == .text }).first?.descriptor.properties.text { seen.insert(text) }
        }
        #expect(seen.count >= 4, "\(seen.sorted())")
    }
}
