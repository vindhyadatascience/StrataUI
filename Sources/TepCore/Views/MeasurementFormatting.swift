import Foundation

// `Measurement.formatted()` and `PersonNameComponents.formatted()`, which Foundation has on Apple
// platforms only. The text is made here on every platform, so that tests can compare it with Apple's.

enum MeasurementText {
    enum Width: String, Codable { case wide, abbreviated, narrow }

    /// `convert`: to what the locale measures in, and rounded, as every usage but `.asProvided` does.
    static func string(
        _ value: Double, _ unit: Dimension, width: Width, convert: Bool, locale: Locale,
        number: FloatingPointFormatStyle<Double>? = nil
    ) -> String {
        var (value, unit) = (value, unit)
        var style = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(0...6))
        if convert {
            (value, unit) = localized(value, unit, locale)
            if !(unit is UnitTemperature) {
                style = abs(value) < 10 ? .number.precision(.significantDigits(1...2)) : .number.precision(.fractionLength(0))
            }
        }
        let text = value.formatted((number ?? style).locale(locale))
        let isEnglish = locale.language.languageCode?.identifier == "en"
        // Foundation's symbol for minutes is "m" on Linux, Windows and Android, and "min" on Apple platforms.
        let unitSymbol = (unit as? UnitDuration).flatMap { ["h": "hr", "m": "min"][$0.symbol] } ?? unit.symbol
        let names = names[unitSymbol]
        switch width {
        case .wide where isEnglish:
            guard let names else { return "\(text) \(unitSymbol)" }
            return "\(text) \(abs(value) == 1 ? names.one : names.many)"
        case .narrow where isEnglish:
            return text + (names?.narrow ?? names?.short ?? unitSymbol)
        default: // Only English has full names here.
            let symbol = isEnglish ? names?.short ?? unitSymbol : names?.international ?? unitSymbol
            return symbol.hasPrefix("°") && isEnglish ? text + symbol : "\(text) \(symbol)"
        }
    }

    private static func localized(_ value: Double, _ unit: Dimension, _ locale: Locale) -> (Double, Dimension) {
        let isUS = locale.measurementSystem == .us
        let isMetric = locale.measurementSystem == .metric
        /// The first unit there is at least one of, or the last.
        func pick<U: Dimension>(_ units: [U]) -> (Double, Dimension) {
            let all = units.map { (unit.converter.baseUnitValue(fromValue: value), $0) }
                .map { ($1.converter.value(fromBaseUnitValue: $0), $1 as Dimension) }
            return all.first { abs($0.0) > 1 - 1e-9 } ?? all.last!
        }
        switch unit {
        case is UnitTemperature: return pick([isUS ? UnitTemperature.fahrenheit : .celsius])
        case is UnitLength: return pick(isMetric ? [UnitLength.kilometers, .meters, .centimeters] : [.miles, .feet, .inches])
        case is UnitMass: return pick(isMetric ? [UnitMass.kilograms, .grams] : [.pounds, .ounces])
        case is UnitSpeed: return pick([isMetric ? UnitSpeed.kilometersPerHour : .milesPerHour])
        case is UnitArea: return pick(isMetric ? [UnitArea.squareKilometers, .hectares, .squareMeters] : [.squareMiles, .acres, .squareFeet])
        default: return (value, unit)
        }
    }

    private struct Names {
        let one: String, many: String
        /// What English and other languages abbreviate it to, where that isn't the unit's symbol.
        var short: String?, international: String?
        var narrow: String?
    }

    private static func regular(_ one: String, short: String? = nil, international: String? = nil, narrow: String? = nil) -> Names {
        Names(one: one, many: one + "s", short: short, international: international, narrow: narrow)
    }

    private static let names: [String: Names] = [
        "km": regular("kilometer"), "m": regular("meter"), "cm": regular("centimeter"), "mm": regular("millimeter"),
        "mi": regular("mile"), "yd": regular("yard"),
        "ft": Names(one: "foot", many: "feet", narrow: "′"), "in": Names(one: "inch", many: "inches", narrow: "″"),
        "°F": Names(one: "degree Fahrenheit", many: "degrees Fahrenheit", narrow: "°"),
        "°C": Names(one: "degree Celsius", many: "degrees Celsius"), "K": regular("kelvin"),
        "kg": regular("kilogram"), "g": regular("gram"), "mg": regular("milligram"),
        "lb": regular("pound", narrow: "#"), "oz": regular("ounce"),
        "km/h": Names(one: "kilometer per hour", many: "kilometers per hour"),
        "mph": Names(one: "mile per hour", many: "miles per hour", international: "mi/h"),
        "m/s": Names(one: "meter per second", many: "meters per second"),
        "km²": regular("square kilometer"), "m²": regular("square meter"), "ac": regular("acre"), "ha": regular("hectare"),
        "ft²": Names(one: "square foot", many: "square feet", short: "sq ft", narrow: "ft²"),
        "mi²": regular("square mile", short: "sq mi", narrow: "mi²"),
        "L": regular("liter", international: "l"), "mL": regular("milliliter", international: "ml"),
        "cup": regular("cup", short: "c"), "gal": regular("gallon"), "fl oz": regular("fluid ounce"),
        "hr": regular("hour", international: "h", narrow: "h"), "min": regular("minute", narrow: "m"),
        "s": regular("second", short: "sec", narrow: "s"),
        "hPa": regular("hectopascal"), "°": regular("degree", short: "deg", narrow: "°"),
        "kCal": regular("kilocalorie", short: "kcal", international: "kcal"), "kJ": regular("kilojoule"), "W": regular("watt"),
        "MB": regular("megabyte"), "GB": regular("gigabyte"), "kB": regular("kilobyte"), "Hz": Names(one: "hertz", many: "hertz"),
    ]
}

enum PersonNameText {
    enum Style: String, Codable { case short, medium, long, abbreviated }

    static func string(_ name: PersonNameComponents, _ style: Style) -> String {
        func present(_ parts: String?...) -> [String] { parts.compactMap { $0 }.filter { !$0.isEmpty } }
        // Chinese, Japanese and Korean names start with the family's, and have no spaces.
        let isEastAsian = present(name.familyName, name.givenName).joined().unicodeScalars.contains {
            (0x3040...0x30FF).contains($0.value) || (0x3400...0x9FFF).contains($0.value) || (0xAC00...0xD7AF).contains($0.value)
        }
        let long = isEastAsian
            ? present(name.namePrefix, name.familyName, name.middleName, name.givenName, name.nameSuffix)
            : present(name.namePrefix, name.givenName, name.middleName, name.familyName, name.nameSuffix)
        let medium = isEastAsian ? present(name.familyName, name.givenName) : present(name.givenName, name.familyName)
        let space = isEastAsian ? "" : " "
        switch style {
        case .long: return long.joined(separator: space)
        case .medium: return medium.joined(separator: space)
        case .short:
            if isEastAsian, present(name.nickname).isEmpty { return medium.joined() }
            return present(name.nickname, name.givenName, name.familyName).first ?? ""
        case .abbreviated:
            return isEastAsian ? medium.first ?? "" : medium.compactMap(\.first).map(String.init).joined().uppercased()
        }
    }
}

#if !(os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS))
/// What a measurement is of, which decides the units it is shown in. All but `.asProvided` use the
/// locale's for lengths, areas, masses, speeds and temperatures, and leave other units alone.
public struct MeasurementFormatUnitUsage<UnitType: Dimension>: Codable, Hashable, Sendable {
    let name: String

    public static var general: Self { Self(name: "general") }
    public static var asProvided: Self { Self(name: "asProvided") }
}

public extension MeasurementFormatUnitUsage where UnitType == UnitLength {
    static var person: Self { Self(name: "person") }
    static var road: Self { Self(name: "road") }
    static var visibility: Self { Self(name: "visibility") }
}

public extension MeasurementFormatUnitUsage where UnitType == UnitTemperature {
    static var person: Self { Self(name: "person") }
    static var weather: Self { Self(name: "weather") }
}

public extension MeasurementFormatUnitUsage where UnitType == UnitMass {
    static var personWeight: Self { Self(name: "personWeight") }
}

public extension Measurement where UnitType: Dimension {
    struct FormatStyle: Foundation.FormatStyle, Codable, Hashable, Sendable {
        public struct UnitWidth: Codable, Hashable, Sendable {
            let width: MeasurementText.Width
            public static var wide: Self { Self(width: .wide) }
            public static var abbreviated: Self { Self(width: .abbreviated) }
            public static var narrow: Self { Self(width: .narrow) }
        }

        public var width: UnitWidth
        public var locale: Locale
        public var usage: MeasurementFormatUnitUsage<UnitType>?
        public var numberFormatStyle: FloatingPointFormatStyle<Double>?

        public init(
            width: UnitWidth, locale: Locale = .autoupdatingCurrent, usage: MeasurementFormatUnitUsage<UnitType> = .general,
            numberFormatStyle: FloatingPointFormatStyle<Double>? = nil
        ) {
            self.width = width
            self.locale = locale
            self.usage = usage
            self.numberFormatStyle = numberFormatStyle
        }

        public func format(_ value: Measurement<UnitType>) -> String {
            MeasurementText.string(
                value.value, value.unit, width: width.width, convert: usage != .asProvided, locale: locale, number: numberFormatStyle)
        }

        public func locale(_ locale: Locale) -> Self {
            var copy = self
            copy.locale = locale
            return copy
        }
    }

    func formatted<S: Foundation.FormatStyle>(_ style: S) -> S.FormatOutput where S.FormatInput == Measurement<UnitType> {
        style.format(self)
    }

    func formatted() -> String { FormatStyle(width: .abbreviated).format(self) }
}

public extension FormatStyle {
    static func measurement<UnitType: Dimension>(
        width: Measurement<UnitType>.FormatStyle.UnitWidth, usage: MeasurementFormatUnitUsage<UnitType> = .general,
        numberFormatStyle: FloatingPointFormatStyle<Double>? = nil
    ) -> Self where Self == Measurement<UnitType>.FormatStyle {
        .init(width: width, usage: usage, numberFormatStyle: numberFormatStyle)
    }
}

public extension PersonNameComponents {
    struct FormatStyle: Foundation.FormatStyle, Codable, Hashable, Sendable {
        public enum Style: Codable, Hashable, Sendable { case short, medium, long, abbreviated }

        public var style: Style
        public var locale: Locale

        public init(style: Style = .medium, locale: Locale = .autoupdatingCurrent) {
            self.style = style
            self.locale = locale
        }

        public func format(_ value: PersonNameComponents) -> String {
            let shown: PersonNameText.Style = switch style {
            case .short: .short
            case .medium: .medium
            case .long: .long
            case .abbreviated: .abbreviated
            }
            return PersonNameText.string(value, shown)
        }

        public func locale(_ locale: Locale) -> Self { Self(style: style, locale: locale) }
    }

    func formatted<S: Foundation.FormatStyle>(_ style: S) -> S.FormatOutput where S.FormatInput == PersonNameComponents {
        style.format(self)
    }

    func formatted() -> String { FormatStyle().format(self) }
}

public extension FormatStyle where Self == PersonNameComponents.FormatStyle {
    static func name(style: PersonNameComponents.FormatStyle.Style) -> Self { .init(style: style) }
}
#endif
