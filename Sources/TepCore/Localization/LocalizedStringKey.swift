import Foundation

/// Text to look up in the app's string catalogs. A string literal given to `Text`, `Button` and the
/// like is one; a `String` variable is shown as it is.
public struct LocalizedStringKey: Equatable, Hashable, Sendable, ExpressibleByStringLiteral, ExpressibleByStringInterpolation {
    let format: LocalizedFormat

    /// The text in the user's language, without the marks of its Markdown: titles of controls have one style.
    public var stringValue: String {
        LocalizedText(format: format, table: nil, roots: nil).pieces().map(\.text).joined()
    }

    nonisolated public init(_ value: String) { format = LocalizedFormat(verbatim: value) }
    nonisolated public init(stringLiteral value: String) { self.init(value) }
    nonisolated public init(stringInterpolation: StringInterpolation) { format = stringInterpolation.format }

    public struct StringInterpolation: StringInterpolationProtocol {
        var format = LocalizedFormat()

        nonisolated public init(literalCapacity: Int, interpolationCount: Int) {}
        nonisolated public mutating func appendLiteral(_ literal: String) { format.append(literal: literal) }
        nonisolated public mutating func appendInterpolation<T>(_ value: T) { format.append(value) }
        nonisolated public mutating func appendInterpolation<T>(_ value: T, specifier: String) {
            format.append(value, specifier: specifier)
        }
        nonisolated public mutating func appendInterpolation<F: FormatStyle>(_ input: F.FormatInput, format style: F)
        where F.FormatOutput == String {
            format.append(text: style.format(input))
        }
        nonisolated public mutating func appendInterpolation<Subject>(_ subject: Subject, formatter: Formatter) {
            format.append(text: formatter.string(for: subject) ?? String(describing: subject))
        }
        nonisolated public mutating func appendInterpolation(_ date: Date, style: Text.DateStyle) {
            format.append(text: Text(date, style: style).content)
        }
        nonisolated public mutating func appendInterpolation(_ resource: LocalizedStringResource) {
            format.append(text: String(localized: resource))
        }
    }
}

/// What a `Text` looked up, to do it again where a view sets `.environment(\.locale, _)`.
struct LocalizedText: Sendable {
    let format: LocalizedFormat
    let table: String?
    let roots: [String]?

    func string(for locale: Locale? = nil) -> String {
        Localization.string(
            format, table: table, roots: roots,
            languages: locale.map { [$0.identifier.replacingOccurrences(of: "_", with: "-")] }, locale: locale
        )
    }
}

private struct LocaleKey: EnvironmentKey {
    static var defaultValue: Locale { Localization.locale }
}

public extension EnvironmentValues {
    /// Setting this translates the `Text` views below into that language. Titles given as strings to
    /// controls and modifiers stay in the user's language.
    var locale: Locale {
        get { self[LocaleKey.self] }
        set { self[LocaleKey.self] = newValue }
    }
}

#if !canImport(Darwin)
public extension String {
    struct LocalizationValue: ExpressibleByStringLiteral, ExpressibleByStringInterpolation, Equatable, Hashable, Sendable {
        let format: LocalizedFormat
        public var key: String { format.key }

        nonisolated public init(_ key: String) { format = LocalizedFormat(verbatim: key) }
        nonisolated public init(stringLiteral value: String) { self.init(value) }
        nonisolated public init(stringInterpolation: StringInterpolation) { format = stringInterpolation.format }

        public struct StringInterpolation: StringInterpolationProtocol {
            var format = LocalizedFormat()

            nonisolated public init(literalCapacity: Int, interpolationCount: Int) {}
            nonisolated public mutating func appendLiteral(_ literal: String) { format.append(literal: literal) }
            nonisolated public mutating func appendInterpolation<T>(_ value: T) { format.append(value) }
            nonisolated public mutating func appendInterpolation<T>(_ value: T, specifier: String) {
                format.append(value, specifier: specifier)
            }
            nonisolated public mutating func appendInterpolation<F: FormatStyle>(_ input: F.FormatInput, format style: F)
            where F.FormatOutput == String {
                format.append(text: style.format(input))
            }
        }
    }

    nonisolated init(
        localized keyAndValue: String.LocalizationValue, table: String? = nil, bundle: Bundle? = nil,
        locale: Locale? = nil, comment: StaticString? = nil
    ) {
        self = Localization.string(
            keyAndValue.format, table: table, roots: bundle.map(Localization.roots(of:)), locale: locale
        )
    }

    nonisolated init(
        localized key: StaticString, defaultValue: String.LocalizationValue, table: String? = nil, bundle: Bundle? = nil,
        locale: Locale? = nil, comment: StaticString? = nil
    ) {
        self = Localization.string(
            LocalizedFormat(verbatim: "\(key)"), default: defaultValue.format, table: table,
            roots: bundle.map(Localization.roots(of:)), locale: locale
        )
    }
}
#endif
