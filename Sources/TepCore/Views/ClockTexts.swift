import Foundation

// Texts that count by themselves: timers, stopwatches, and how far away a date is. The words and the moments
// at which they change are those of SwiftUI on Apple platforms, with which `ClockTextTests` compares them.

/// A text that depends on when it is read. Two are the same if their `key` is.
struct ClockText: Hashable, @unchecked Sendable {
    private let key: AnyHashable
    let string: (_ now: Date, _ locale: Locale) -> String
    /// When it changes next, if ever.
    let nextChange: (_ now: Date, _ locale: Locale) -> Date?

    init(
        key: some Hashable, string: @escaping (Date, Locale) -> String,
        nextChange: @escaping (Date, Locale) -> Date? = { _, _ in nil }
    ) {
        self.key = AnyHashable(key)
        self.string = string
        self.nextChange = nextChange
    }

    /// A format of the time it is.
    init(_ style: some ClockStyle) {
        self.init(
            key: style, string: { String(style.locale($1).format($0).characters) },
            nextChange: { style.locale($1).discreteInput(after: $0) }
        )
    }

    static func == (first: Self, second: Self) -> Bool { first.key == second.key }
    func hash(into hasher: inout Hasher) { hasher.combine(key) }
}

/// What `DiscreteFormatStyle` asks for, which older systems don't have.
protocol ClockStyle: FormatStyle where FormatInput == Date, FormatOutput == AttributedString {
    func discreteInput(after input: Date) -> Date?
}

extension Text {
    nonisolated init(_ clock: ClockText) {
        self.init([TextPiece(text: clock.string(Date(), Localization.locale), clock: clock)])
    }
}

extension ViewNode {
    /// Has the node made again at `date`, in place of an earlier such date.
    func refresh(at date: Date?) {
        clockTask?.cancel()
        clockTask = nil
        guard let date else { return }
        clockTask = Task { @MainActor [weak self] in
            // Not more often than the eye can follow, and a long sleep may be a sleep of the computer's too.
            repeat {
                let seconds = min(max(date.timeIntervalSinceNow, 0.03), 3600)
                try? await Task.sleep(for: .seconds(seconds))
                if Task.isCancelled { return }
            } while date > Date()
            self?.markDirty()
        }
    }
}

// MARK: - Sources of time

/// A value that goes with the time, for a `Text` that counts by itself.
public struct TimeDataSource<Value> {
    enum Kind: Hashable { case currentDate, durationOffset, startingAt, endingAt }
    let kind: Kind
    let date: Date
    let value: @Sendable (_ now: Date) -> Value
    /// When the value is this one.
    let moment: @Sendable (Value) -> Date
}

extension TimeDataSource: Sendable where Value: Sendable {}

extension TimeDataSource {
    public static var currentDate: TimeDataSource<Date> {
        .init(kind: .currentDate, date: .distantPast, value: { $0 }, moment: { $0 })
    }

    /// How long ago `date` was; negative if it is to come.
    public static func durationOffset(to date: Date) -> TimeDataSource<Duration> {
        .init(
            kind: .durationOffset, date: date, value: { .seconds($0.timeIntervalSince(date)) },
            moment: { date.addingTimeInterval($0 / .seconds(1)) }
        )
    }

    public static func dateRange(startingAt date: Date) -> TimeDataSource<Range<Date>> {
        .init(kind: .startingAt, date: date, value: { date..<max(date, $0) }, moment: { $0.upperBound })
    }

    public static func dateRange(endingAt date: Date) -> TimeDataSource<Range<Date>> {
        .init(kind: .endingAt, date: date, value: { min(date, $0)..<date }, moment: { $0.lowerBound })
    }

    private struct Key<Format: Hashable>: Hashable { let kind: Kind, date: Date, format: Format }

    @available(macOS 15, iOS 18, tvOS 18, watchOS 11, *)
    func clock<F: DiscreteFormatStyle>(_ format: F, string: @escaping (F.FormatOutput) -> String) -> ClockText
    where F.FormatInput == Value {
        return ClockText(key: Key(kind: kind, date: date, format: format), string: { now, locale in
            string(format.locale(locale).format(value(now)))
        }, nextChange: { now, locale in
            let format = format.locale(locale), value = value(now)
            // A range that ends at a date gets shorter.
            return [format.discreteInput(after: value), format.discreteInput(before: value)]
                .compactMap { $0.map(moment) }.filter { $0 > now }.min()
        })
    }
}

extension Text {
    @available(macOS 15, iOS 18, tvOS 18, watchOS 11, *)
    nonisolated public init<V, F: DiscreteFormatStyle>(_ source: TimeDataSource<V>, format: F)
    where F.FormatInput == V, F.FormatOutput == AttributedString {
        self.init(source.clock(format) { String($0.characters) })
    }

    @_disfavoredOverload
    @available(macOS 15, iOS 18, tvOS 18, watchOS 11, *)
    nonisolated public init<V, F: DiscreteFormatStyle>(_ source: TimeDataSource<V>, format: F)
    where F.FormatInput == V, F.FormatOutput == String {
        self.init(source.clock(format) { $0 })
    }

    nonisolated public init(_ date: Date, style: Text.DateStyle) {
        struct Key: Hashable { let date: Date, style: Text.DateStyle }
        let key = Key(date: date, style: style)
        switch style {
        case .time: self.init(ClockText(key: key, string: { date.formatted(Date.FormatStyle(date: .omitted, time: .shortened, locale: $1)) }))
        case .date: self.init(ClockText(key: key, string: { date.formatted(Date.FormatStyle(date: .long, time: .omitted, locale: $1)) }))
        case .relative: self.init(ClockText(SystemFormatStyle.DateOffset(to: date, relative: .abbreviated)))
        case .offset: self.init(ClockText(SystemFormatStyle.DateOffset(to: date, relative: .wide)))
        case .timer:
            self.init(ClockText(key: key, string: { now, locale in
                ClockFormat(showsHours: true, maxFieldCount: 3, precision: 1, padsFirst: false)
                    .string(abs(now.timeIntervalSince(date)) + ClockFormat.tolerance, locale: locale)
            }, nextChange: { now, _ in
                let elapsed = now.timeIntervalSince(date), whole = abs(elapsed).rounded(.down)
                return date.addingTimeInterval(elapsed >= 0 ? whole + 1 : ClockFormat.tolerance - whole)
            }))
        }
    }

    nonisolated public init(
        timerInterval: ClosedRange<Date>, pauseTime: Date? = nil, countsDown: Bool = true, showsHours: Bool = true
    ) {
        let interval = timerInterval.lowerBound..<timerInterval.upperBound
        let timer = countsDown
            ? SystemFormatStyle.Timer(countingDownIn: interval, showsHours: showsHours)
            : SystemFormatStyle.Timer(countingUpIn: interval, showsHours: showsHours)
        guard let pauseTime else { self.init(ClockText(timer)); return }
        struct Key: Hashable { let timer: SystemFormatStyle.Timer, pauseTime: Date }
        self.init(ClockText(key: Key(timer: timer, pauseTime: pauseTime), string: { now, locale in
            String(timer.locale(locale).format(min(now, pauseTime)).characters)
        }, nextChange: { now, _ in
            now >= pauseTime ? nil : timer.discreteInput(after: now)
        }))
    }

    nonisolated public init(_ dates: ClosedRange<Date>) {
        self.init(ClockText(key: dates, string: { _, locale in
            let (first, last) = (dates.lowerBound, dates.upperBound)
            if Calendar.current.isDate(first, inSameDayAs: last) {
                return (first..<last).formatted(Date.IntervalFormatStyle(date: .omitted, time: .shortened, locale: locale))
            }
            let day = Date.FormatStyle(locale: locale).month(.abbreviated).day()
            return "\(first.formatted(day)) – \(last.formatted(day))"
        }))
    }

    nonisolated public init(_ interval: DateInterval) {
        self.init(interval.start...interval.end)
    }
}

extension LocalizedStringKey.StringInterpolation {
    @available(macOS 15, iOS 18, tvOS 18, watchOS 11, *)
    nonisolated public mutating func appendInterpolation<V, F: DiscreteFormatStyle>(_ source: TimeDataSource<V>, format: F)
    where F.FormatInput == V, F.FormatOutput == AttributedString {
        appendInterpolation(Text(source, format: format))
    }

    @_disfavoredOverload
    @available(macOS 15, iOS 18, tvOS 18, watchOS 11, *)
    nonisolated public mutating func appendInterpolation<V, F: DiscreteFormatStyle>(_ source: TimeDataSource<V>, format: F)
    where F.FormatInput == V, F.FormatOutput == String {
        appendInterpolation(Text(source, format: format))
    }

    nonisolated public mutating func appendInterpolation(_ date: Date, style: Text.DateStyle) {
        appendInterpolation(Text(date, style: style))
    }

    nonisolated public mutating func appendInterpolation(
        timerInterval: ClosedRange<Date>, pauseTime: Date? = nil, countsDown: Bool = true, showsHours: Bool = true
    ) {
        appendInterpolation(Text(timerInterval: timerInterval, pauseTime: pauseTime, countsDown: countsDown, showsHours: showsHours))
    }

    nonisolated public mutating func appendInterpolation(_ dates: ClosedRange<Date>) { appendInterpolation(Text(dates)) }
    nonisolated public mutating func appendInterpolation(_ interval: DateInterval) { appendInterpolation(Text(interval)) }
}

extension Text {
    nonisolated public init<F: FormatStyle>(_ input: F.FormatInput, format: F)
    where F.FormatInput: Equatable, F.FormatOutput == AttributedString {
        self.init(format.format(input))
    }
}

extension LocalizedStringKey.StringInterpolation {
    nonisolated public mutating func appendInterpolation<F: FormatStyle>(_ input: F.FormatInput, format: F)
    where F.FormatInput: Equatable, F.FormatOutput == AttributedString {
        appendInterpolation(Text(input, format: format))
    }
}

// MARK: - Progress

extension ProgressView {
    /// A bar that runs by itself, with the time left below it, or the time since if it counts up.
    nonisolated public init(timerInterval: ClosedRange<Date>, countsDown: Bool = true) {
        self.init(timerInterval: timerInterval, countsDown: countsDown) { EmptyView() }
    }

    nonisolated public init<L: View>(timerInterval: ClosedRange<Date>, countsDown: Bool = true, @ViewBuilder label: () -> L) {
        self.init(timerInterval: timerInterval, countsDown: countsDown, label: label) {
            Text(timerInterval: timerInterval, countsDown: countsDown).monospacedDigit()
        }
    }

    nonisolated public init<L: View, C: View>(
        timerInterval: ClosedRange<Date>, countsDown: Bool = true, @ViewBuilder label: () -> L, @ViewBuilder currentValueLabel: () -> C
    ) {
        self.init(value: 0, total: 1, label: label, currentValueLabel: currentValueLabel)
        timer = ProgressTimer(interval: timerInterval, countsDown: countsDown)
    }
}

struct ProgressTimer: Hashable, Sendable {
    let interval: ClosedRange<Date>
    let countsDown: Bool

    private var length: Double { interval.upperBound.timeIntervalSince(interval.lowerBound) }

    func value(at now: Date) -> Double {
        let passed = length > 0 ? min(max(now.timeIntervalSince(interval.lowerBound) / length, 0), 1) : 1
        return countsDown ? 1 - passed : passed
    }

    /// A bar has some hundreds of points to fill.
    func nextChange(after now: Date) -> Date? {
        if now < interval.lowerBound { return interval.lowerBound }
        return now >= interval.upperBound ? nil : min(interval.upperBound, now.addingTimeInterval(min(max(length / 400, 0.03), 60)))
    }
}

// MARK: - Formats

public enum SystemFormatStyle: Sendable {}

/// A time as on a clock's face: `1:02:05.50`, or in words where there are too few fields for that.
struct ClockFormat: Hashable, Codable, Sendable {
    /// Dates are less exact than what is counted here.
    static let tolerance = 1e-6

    var showsHours: Bool
    var maxFieldCount: Int
    /// In seconds.
    var precision: Double
    /// As in `00:05`.
    var padsFirst: Bool

    /// What is counted: seconds, or parts of them.
    var step: Double { min(max(precision, 0.001), 1) }
    /// How much what is shown changes: parts of seconds aren't shown if hours need their place.
    func stride(at seconds: Double) -> Double { precision >= 1 || digits(at: seconds) > 0 ? max(precision, step) : 1 }

    private func digits(at seconds: Double) -> Int {
        let base = showsHours && seconds >= 3600 ? 3 : 2
        return maxFieldCount > base && precision < 1 ? min(Int((-log10(step)).rounded(.up)), 3) : 0
    }

    func string(_ seconds: Double, locale: Locale) -> String {
        let whole = Int(seconds), hours = showsHours ? whole / 3600 : 0
        let fields = max(maxFieldCount, 1), base = hours > 0 ? 3 : 2
        guard fields >= base, precision < 60 else {
            var values: [(ClockUnits.Field, Int)] = [(.minute, whole / 60 - hours * 60), (.second, whole % 60)]
            if showsHours { values.insert((.hour, hours), at: 0) }
            if precision >= 60 { values.removeLast() }
            if precision >= 3600, showsHours { values.removeLast() }
            values = Array(values.drop { $0.1 == 0 }.prefix(fields)).isEmpty
                ? [values.last!] : Array(values.drop { $0.1 == 0 }.prefix(fields))
            return ClockUnits.string(values, width: .wide, locale: locale)
        }
        let digits = digits(at: seconds)
        let scale = pow(10, Double(digits))
        let shown = Duration.seconds((seconds * scale).rounded(.down) / scale)
        let first = padsFirst ? 2 : 1
        let pattern: Duration.TimeFormatStyle.Pattern = hours > 0
            ? .hourMinuteSecond(padHourToLength: first, fractionalSecondsLength: digits)
            : .minuteSecond(padMinuteToLength: first, fractionalSecondsLength: digits)
        let text = shown.formatted(.time(pattern: pattern).locale(locale))
        // A clock has no thousands.
        guard seconds >= (hours > 0 ? 3_600_000 : 60_000), let separator = locale.groupingSeparator else { return text }
        return text.replacingOccurrences(of: separator, with: "")
    }
}

/// Lengths of time in words.
enum ClockUnits {
    enum Field: Int, CaseIterable, Codable {
        case year, month, week, day, hour, minute, second

        var component: Calendar.Component {
            switch self {
            case .year: .year
            case .month: .month
            case .week: .weekOfYear
            case .day: .day
            case .hour: .hour
            case .minute: .minute
            case .second: .second
            }
        }

        func seconds(_ count: Int) -> Int {
            switch self {
            case .week: count * 604_800
            case .day: count * 86_400
            case .hour: count * 3600
            case .minute: count * 60
            default: count
            }
        }
    }

    enum Width: String, Codable { case wide, abbreviated }

    /// One and more years, one and more months, and what stands before the last of several.
    typealias Words = (year: String, years: String, month: String, months: String, last: String)

    /// Foundation has no years and months for lengths of time, so not every language has them here.
    static func words(_ width: Width, _ locale: Locale) -> Words? {
        let isWide = width == .wide
        switch locale.language.languageCode?.identifier {
        case "en": return isWide ? (" year", " years", " month", " months", ", ") : (" yr", " yrs", " mth", " mths", ", ")
        case "de": return isWide ? (" Jahr", " Jahre", " Monat", " Monate", " und ") : (" J", " J", " Mon.", " Mon.", ", ")
        case "fr": return isWide ? (" an", " ans", " mois", " mois", " et ") : (" an", " ans", " m", " m", " et ")
        case "es": return isWide ? (" año", " años", " mes", " meses", " y ") : (" a", " a", " m.", " m.", " y ")
        case "it": return (" anno", " anni", " mese", " mesi", " e ")
        case "pt": return (" ano", " anos", " mês", " meses", " e ")
        case "nl": return isWide ? (" jaar", " jaar", " maand", " maanden", " en ") : (" jr", " jr", " mnd", " mnd", ", ")
        case "sv": return isWide ? (" år", " år", " månad", " månader", ", ") : (" år", " år", " mån", " mån", ", ")
        case "tr": return (" yıl", " yıl", " ay", " ay", " ")
        case "ja": return ("年", "年", "か月", "か月", " ")
        case "ko": return ("년", "년", "개월", "개월", " ")
        case "zh": return ("年", "年", "个月", "个月", "")
        default: return nil
        }
    }

    static func string(_ values: [(Field, Int)], width: Width, locale: Locale) -> String {
        let short = values.filter { $0.0.rawValue >= Field.week.rawValue }
        var parts: [String] = []
        if let words = words(width, locale) {
            for (field, count) in values where field == .year || field == .month {
                let word = field == .year ? (count == 1 ? words.year : words.years) : (count == 1 ? words.month : words.months)
                parts.append(count.formatted(.number.locale(locale)) + word)
            }
        }
        if !short.isEmpty {
            let units = Set(short.map { field, _ -> Duration.UnitsFormatStyle.Unit in
                switch field {
                case .week: .weeks
                case .day: .days
                case .hour: .hours
                case .minute: .minutes
                default: .seconds
                }
            })
            let length = Duration.seconds(short.reduce(0) { $0 + $1.0.seconds($1.1) })
            parts.append(length.formatted(.units(
                allowed: units, width: width == .wide ? .wide : .abbreviated, zeroValueUnits: .show(length: 1)
            ).locale(locale)))
        }
        guard parts.count > 1, let last = words(width, locale)?.last else { return parts.first ?? "" }
        let comma = [" ", ""].contains(last) ? last : ", "
        return parts.dropLast().joined(separator: comma) + (short.count > 1 ? comma : last) + parts.last!
    }
}

extension SystemFormatStyle {
    /// The time since a date, as on a stopwatch.
    public struct Stopwatch: ClockStyle, Sendable {
        var start: Date
        var clock: ClockFormat
        var locale = Locale.autoupdatingCurrent

        public init(startingAt startDate: Date, showsHours: Bool = true, maxFieldCount: Int = 4, maxPrecision: Duration = .milliseconds(10)) {
            start = startDate
            clock = ClockFormat(showsHours: showsHours, maxFieldCount: maxFieldCount, precision: maxPrecision / .seconds(1), padsFirst: true)
        }

        private func elapsed(_ date: Date) -> Double { max(0, date.timeIntervalSince(start)) + ClockFormat.tolerance }

        public func format(_ input: Date) -> AttributedString {
            AttributedString(clock.string(elapsed(input), locale: locale))
        }

        public func locale(_ locale: Locale) -> Stopwatch {
            var style = self
            style.locale = locale
            return style
        }

        public func discreteInput(after input: Date) -> Date? {
            let elapsed = elapsed(input), stride = clock.stride(at: elapsed)
            return start.addingTimeInterval(((elapsed / stride).rounded(.down) + 1) * stride)
        }

        public func discreteInput(before input: Date) -> Date? {
            let elapsed = elapsed(input), stride = clock.stride(at: elapsed), count = (elapsed / stride).rounded(.down)
            return count < 1 ? nil : start.addingTimeInterval(count * stride - 2 * ClockFormat.tolerance)
        }
    }

    /// The time since the start of an interval, or until its end.
    public struct Timer: ClockStyle, Sendable {
        var interval: Range<Date>
        var countsDown: Bool
        var clock: ClockFormat
        var locale = Locale.autoupdatingCurrent

        public init(countingDownIn interval: Range<Date>, showsHours: Bool = true, maxFieldCount: Int = 3, maxPrecision: Duration = .seconds(1)) {
            self.init(interval, countsDown: true, showsHours, maxFieldCount, maxPrecision)
        }

        public init(countingUpIn interval: Range<Date>, showsHours: Bool = true, maxFieldCount: Int = 3, maxPrecision: Duration = .seconds(1)) {
            self.init(interval, countsDown: false, showsHours, maxFieldCount, maxPrecision)
        }

        private init(_ interval: Range<Date>, countsDown: Bool, _ showsHours: Bool, _ maxFieldCount: Int, _ maxPrecision: Duration) {
            self.interval = interval
            self.countsDown = countsDown
            clock = ClockFormat(showsHours: showsHours, maxFieldCount: maxFieldCount, precision: maxPrecision / .seconds(1), padsFirst: false)
        }

        /// Counted down, a started second is a whole one; counted up, it isn't one yet.
        private func seconds(at date: Date) -> Double {
            let date = min(max(date, interval.lowerBound), interval.upperBound)
            guard countsDown else { return date.timeIntervalSince(interval.lowerBound) + ClockFormat.tolerance }
            let left = interval.upperBound.timeIntervalSince(date) - ClockFormat.tolerance
            return max(0, (left / clock.step).rounded(.up) * clock.step) + ClockFormat.tolerance
        }

        public func format(_ input: Date) -> AttributedString {
            AttributedString(clock.string(seconds(at: input), locale: locale))
        }

        public func locale(_ locale: Locale) -> Timer {
            var style = self
            style.locale = locale
            return style
        }

        public func discreteInput(after input: Date) -> Date? {
            let seconds = seconds(at: input), stride = clock.stride(at: seconds), shown = (seconds / stride).rounded(.down) * stride
            if countsDown { return shown <= 0 ? nil : interval.upperBound.addingTimeInterval(clock.step - shown) }
            let next = interval.lowerBound.addingTimeInterval(shown + stride)
            return next > interval.upperBound ? nil : next
        }

        public func discreteInput(before input: Date) -> Date? {
            let seconds = seconds(at: input), stride = clock.stride(at: seconds), shown = (seconds / stride).rounded(.down) * stride
            let before = countsDown
                ? interval.upperBound.addingTimeInterval(clock.step - shown - stride)
                : interval.lowerBound.addingTimeInterval(shown)
            return before <= interval.lowerBound ? nil : before.addingTimeInterval(-2 * ClockFormat.tolerance)
        }
    }

    /// How far a date is from another: `1 hour, 2 minutes`, with a minus if it is before that.
    public struct DateOffset: ClockStyle, Sendable {
        enum Sign: Hashable, Codable { case automatic, never, always, alwaysButZero }
        var anchor: Date
        var fields: [ClockUnits.Field]
        var maxFieldCount: Int
        var sign: Sign
        var width = ClockUnits.Width.wide
        var calendar = Calendar.autoupdatingCurrent
        var locale = Locale.autoupdatingCurrent

        public init(
            to anchor: Date,
            allowedFields: Set<Date.ComponentsFormatStyle.Field> = [.year, .month, .week, .day, .hour, .minute, .second],
            maxFieldCount: Int = 2, sign: NumberFormatStyleConfiguration.SignDisplayStrategy = .automatic
        ) {
            self.anchor = anchor
            let all: [(Date.ComponentsFormatStyle.Field, ClockUnits.Field)] = [
                (.year, .year), (.month, .month), (.week, .week), (.day, .day), (.hour, .hour), (.minute, .minute), (.second, .second),
            ]
            fields = all.filter { allowedFields.contains($0.0) }.map(\.1)
            if fields.isEmpty { fields = [.second] }
            self.maxFieldCount = max(maxFieldCount, 1)
            self.sign = switch sign {
            case .never: .never
            case .always(includingZero: true): .always
            case .always(includingZero: false): .alwaysButZero
            default: .automatic
            }
        }

        /// The styles `relative` and `offset` of a `Text`.
        init(to anchor: Date, relative width: ClockUnits.Width) {
            self.init(
                to: anchor, allowedFields: [.year, .month, .day, .hour, .minute, .second],
                maxFieldCount: width == .wide ? 1 : 2, sign: width == .wide ? .always() : .never
            )
            self.width = width
        }

        /// The units between the dates, largest first, with those that are 0, and how many of them are looked at.
        private func values(at date: Date) -> [(ClockUnits.Field, Int)] {
            var fields = fields
            if fields.contains(where: { $0 == .year || $0 == .month }), ClockUnits.words(width, locale) == nil {
                fields = ClockUnits.Field.allCases.filter { [.week, .day].contains($0) || (fields.contains($0) && $0.rawValue > 1) }
            }
            // A little more, so that a unit is full when it should be.
            let (first, last) = (min(date, anchor), max(date, anchor).addingTimeInterval(ClockFormat.tolerance))
            let parts = calendar.dateComponents(Set(fields.map(\.component)), from: first, to: last)
            let values = fields.map { ($0, parts.value(for: $0.component) ?? 0) }
            let counted = values.drop { $0.1 == 0 }.prefix(maxFieldCount)
            return counted.isEmpty ? [values.last!] : Array(counted)
        }

        public func format(_ referenceDate: Date) -> AttributedString {
            let values = values(at: referenceDate), isZero = values.allSatisfy { $0.1 == 0 }
            // Hours and minutes are followed by those below also if there are none.
            let hidesZeros = values[0].0.rawValue < ClockUnits.Field.hour.rawValue
            let shown = values.enumerated().filter { $0.offset == 0 || $0.element.1 != 0 || !hidesZeros }.map(\.element)
            let isBefore = referenceDate < anchor
            let mark = switch sign {
            case .never: ""
            case .automatic: isBefore ? "−" : ""
            case .always: isBefore ? "−" : "+"
            case .alwaysButZero: isZero ? "" : isBefore ? "−" : "+"
            }
            return AttributedString(mark + ClockUnits.string(shown, width: width, locale: locale))
        }

        public func calendar(_ calendar: Calendar) -> DateOffset {
            var style = self
            style.calendar = calendar
            return style
        }

        public func locale(_ locale: Locale) -> DateOffset {
            var style = self
            style.locale = locale
            return style
        }

        /// Where the text of `date` ends, or where it began.
        private func turn(from date: Date, forward: Bool) -> Date? {
            let values = values(at: date), isBefore = date < anchor, grows = isBefore != forward
            // One more of any unit, as four weeks may be followed by a month, or just these.
            var turns: [Date] = []
            for field in fields where grows && field.rawValue < values[0].0.rawValue {
                if let turn = calendar.date(byAdding: field.component, value: isBefore ? -1 : 1, to: anchor) { turns.append(turn) }
            }
            var parts = DateComponents()
            for (index, (field, count)) in values.enumerated() {
                func add(_ count: Int) {
                    parts.setValue(isBefore ? -count : count, for: field.component)
                    if let turn = calendar.date(byAdding: parts, to: anchor) { turns.append(turn) }
                }
                if grows { add(count + 1) }
                if grows || index < values.count - 1 { parts.setValue(isBefore ? -count : count, for: field.component) } else { add(count) }
            }
            let past = 2 * ClockFormat.tolerance * (forward ? 1 : -1)
            guard var turn = (forward ? turns.min() : turns.max())?.addingTimeInterval(grows && forward ? 0 : past) else { return nil }
            let text = format(date)
            func isSame(_ other: Date) -> Bool { (forward ? other <= date : other >= date) || format(other) == text }
            guard isSame(turn) else { return turn }
            // Months counted to a date aren't quite those counted from it, and 0 may have no sign: look around there.
            var same = forward ? max(turn, date) : min(turn, date), step = past > 0 ? 1.0 : -1.0
            repeat {
                turn = same.addingTimeInterval(step)
                if abs(step) > 1e8 { return nil }
                step *= 2
            } while isSame(turn)
            while abs(turn.timeIntervalSince(same)) > ClockFormat.tolerance {
                let middle = same.addingTimeInterval(turn.timeIntervalSince(same) / 2)
                if isSame(middle) { same = middle } else { turn = middle }
            }
            return turn
        }

        public func discreteInput(after referenceDate: Date) -> Date? { turn(from: referenceDate, forward: true) }
        public func discreteInput(before referenceDate: Date) -> Date? { turn(from: referenceDate, forward: false) }
    }

    /// A date by how long ago it was, or as a date if that is long.
    @available(macOS 15, iOS 18, tvOS 18, watchOS 11, *)
    public struct DateReference: DiscreteFormatStyle, Sendable {
        public typealias Field = Date.RelativeFormatStyle.Field

        var date: Date
        var allowedFields: Set<Field>
        var maxFieldCount: Int
        var thresholdField: Field
        var calendar = Calendar.autoupdatingCurrent
        var locale = Locale.autoupdatingCurrent

        public init(
            to date: Date, allowedFields: Set<Field> = [.year, .month, .day, .hour, .minute],
            maxFieldCount: Int = 2, thresholdField: Field = .day
        ) {
            self.date = date
            self.allowedFields = allowedFields
            self.maxFieldCount = max(maxFieldCount, 1)
            self.thresholdField = thresholdField
        }

        private enum Form: Equatable { case now, relative(String), time, day, month, year }

        private var relative: Date.AnchoredRelativeFormatStyle {
            .init(anchor: date, allowedFields: allowedFields, presentation: .named, unitsStyle: .wide, locale: locale, calendar: calendar)
        }

        /// Up to here, minutes and hours are rounded to less than a whole hour or day.
        private static let lastMinute = 3569.5, lastHour = 84599.5, now = 29.5

        private func form(at now: Date) -> Form {
            let distance = abs(now.timeIntervalSince(date))
            func isSame(_ component: Calendar.Component) -> Bool { calendar.isDate(now, equalTo: date, toGranularity: component) }
            let isRelative = switch thresholdField {
            case .second: distance < 59.5
            case .minute: distance < Self.lastMinute
            case .hour: distance < Self.lastHour
            case .month: isSame(.year)
            case .year: true
            default: isSame(.month)
            }
            if isRelative {
                return !allowedFields.contains(.second) && distance < Self.now ? .now : .relative(relative.format(now))
            }
            return isSame(.day) ? .time : isSame(.month) ? .day : isSame(.year) ? .month : .year
        }

        public func format(_ referenceDate: Date) -> AttributedString {
            let form = form(at: referenceDate), style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
            var text: Date.FormatStyle
            var more = maxFieldCount
            switch form {
            case .relative(let string): return AttributedString(string)
            case .now:
                var relative = relative
                relative.allowedFields = [.second]
                return AttributedString(relative.format(date))
            case .time:
                text = style.hour()
                if more > 1 { text = text.minute() }
                return AttributedString(text.format(date))
            case .day:
                text = style.weekday(.wide).day()
                more -= 1
            case .month:
                text = style.month(.wide)
                if more > 1 { text = text.weekday(.wide).day() }
                more -= 2
            case .year:
                text = style.year()
                if more > 1 { text = text.month(.wide) }
                if more > 2 { text = text.day() }
                more -= 3
            }
            if more > 0 { text = text.hour() }
            if more > 1 { text = text.minute() }
            return AttributedString(text.format(date))
        }

        public func calendar(_ calendar: Calendar) -> DateReference {
            var style = self
            style.calendar = calendar
            return style
        }

        public func locale(_ locale: Locale) -> DateReference {
            var style = self
            style.locale = locale
            return style
        }

        /// The moments at which the form may change, other than by a relative one's own words.
        private var turns: [Date] {
            [Self.now, 59.5, Self.lastMinute, Self.lastHour].flatMap { [date.addingTimeInterval($0), date.addingTimeInterval(-$0)] }
                + [Calendar.Component.day, .month, .year].compactMap { calendar.dateInterval(of: $0, for: date) }.flatMap { [$0.start, $0.end] }
        }

        public func discreteInput(after referenceDate: Date) -> Date? {
            let form = form(at: referenceDate)
            var next = turns
            if case .relative = form { next += [relative.discreteInput(after: referenceDate)].compactMap(\.self) }
            return next.sorted().lazy.map { $0.addingTimeInterval(2 * ClockFormat.tolerance) }
                .first { $0 > referenceDate && self.form(at: $0) != form }
        }

        public func discreteInput(before referenceDate: Date) -> Date? {
            let form = form(at: referenceDate)
            var next = turns
            if case .relative = form { next += [relative.discreteInput(before: referenceDate)].compactMap(\.self) }
            return next.sorted(by: >).lazy.map { $0.addingTimeInterval(-2 * ClockFormat.tolerance) }
                .first { $0 < referenceDate && self.form(at: $0) != form }
        }
    }
}

@available(macOS 15, iOS 18, tvOS 18, watchOS 11, *)
extension SystemFormatStyle.Stopwatch: DiscreteFormatStyle {}
@available(macOS 15, iOS 18, tvOS 18, watchOS 11, *)
extension SystemFormatStyle.Timer: DiscreteFormatStyle {}
@available(macOS 15, iOS 18, tvOS 18, watchOS 11, *)
extension SystemFormatStyle.DateOffset: DiscreteFormatStyle {}

extension FormatStyle where Self == SystemFormatStyle.Stopwatch {
    public static func stopwatch(
        startingAt startDate: Date, showsHours: Bool = true, maxFieldCount: Int = 4, maxPrecision: Duration = .milliseconds(10)
    ) -> Self {
        .init(startingAt: startDate, showsHours: showsHours, maxFieldCount: maxFieldCount, maxPrecision: maxPrecision)
    }
}

extension FormatStyle where Self == SystemFormatStyle.Timer {
    public static func timer(
        countingDownIn interval: Range<Date>, showsHours: Bool = true, maxFieldCount: Int = 3, maxPrecision: Duration = .seconds(1)
    ) -> Self {
        .init(countingDownIn: interval, showsHours: showsHours, maxFieldCount: maxFieldCount, maxPrecision: maxPrecision)
    }

    public static func timer(
        countingUpIn interval: Range<Date>, showsHours: Bool = true, maxFieldCount: Int = 3, maxPrecision: Duration = .seconds(1)
    ) -> Self {
        .init(countingUpIn: interval, showsHours: showsHours, maxFieldCount: maxFieldCount, maxPrecision: maxPrecision)
    }
}

extension FormatStyle where Self == SystemFormatStyle.DateOffset {
    public static func offset(
        to anchor: Date, allowedFields: Set<Date.ComponentsFormatStyle.Field> = [.year, .month, .day, .hour, .minute, .second],
        maxFieldCount: Int = 2, sign: NumberFormatStyleConfiguration.SignDisplayStrategy = .automatic
    ) -> Self {
        .init(to: anchor, allowedFields: allowedFields, maxFieldCount: maxFieldCount, sign: sign)
    }
}

@available(macOS 15, iOS 18, tvOS 18, watchOS 11, *)
extension FormatStyle where Self == SystemFormatStyle.DateReference {
    public static func reference(
        to date: Date, allowedFields: Set<Date.RelativeFormatStyle.Field> = [.year, .month, .day, .hour, .minute],
        maxFieldCount: Int = 2, thresholdField: Date.RelativeFormatStyle.Field = .day
    ) -> Self {
        .init(to: date, allowedFields: allowedFields, maxFieldCount: maxFieldCount, thresholdField: thresholdField)
    }
}
