import Foundation

/// A key and the values interpolated into it: `"\(count) items"` is the key `%lld items` and a count.
struct LocalizedFormat: Hashable, Sendable {
    enum Argument: Hashable, Sendable {
        case text(String)
        /// A `Text`, with its styles.
        case pieces([TextPiece])
        case integer(Int64)
        case unsigned(UInt64)
        case number(Double)
    }

    var key = ""
    var arguments: [Argument] = []

    init(verbatim key: String) { self.key = key }
    init() {}

    mutating func append(literal: String) {
        key += literal.replacingOccurrences(of: "%", with: "%%")
    }

    mutating func append(text: String) {
        key += "%@"
        arguments.append(.text(text))
    }

    mutating func append<T>(_ value: T, specifier: String? = nil) {
        let (argument, usual): (Argument, String) = switch value {
        case let value as String: (.text(value), "%@")
        case let value as Int: (.integer(Int64(value)), "%lld")
        case let value as Int64: (.integer(value), "%lld")
        case let value as UInt: (.unsigned(UInt64(value)), "%llu")
        case let value as UInt64: (.unsigned(value), "%llu")
        case let value as Int32: (.integer(Int64(value)), "%d")
        case let value as Int16: (.integer(Int64(value)), "%d")
        case let value as Int8: (.integer(Int64(value)), "%d")
        case let value as UInt32: (.unsigned(UInt64(value)), "%u")
        case let value as UInt16: (.unsigned(UInt64(value)), "%u")
        case let value as UInt8: (.unsigned(UInt64(value)), "%u")
        case let value as Double: (.number(value), "%lf")
        case let value as Float: (.number(Double(value)), "%f")
        case let value as CGFloat: (.number(Double(value)), "%lf")
        case let value as Text: (.pieces(value.styledPieces), "%@")
        case let value as Image: (.pieces(Text(value).styledPieces), "%@")
        case let value as AttributedString: (.pieces(Text(value).styledPieces), "%@")
        case let value as AttributedSubstring: (.pieces(Text(AttributedString(value)).styledPieces), "%@")
        default: (.text(String(describing: value)), "%@")
        }
        key += specifier ?? usual
        arguments.append(argument)
    }

    /// The text for this key: `entry` if there is a translation, else the key itself.
    func string(using entry: LocalizedEntry?, language: String, locale: Locale) -> String {
        let entry = entry ?? LocalizedEntry(value: .text(key))
        let template = entry.value.text(for: arguments.first { $0.isNumeric }, language: language)
        guard !arguments.isEmpty else { return template }
        var next = 0
        return fill(template, entry: entry, language: language, locale: locale, next: &next, substituted: nil)
    }

    private func fill(
        _ template: String, entry: LocalizedEntry, language: String, locale: Locale, next: inout Int, substituted: Int?
    ) -> String {
        var output = ""
        var rest = template[...]
        while let percent = rest.firstIndex(of: "%") {
            output += rest[..<percent]
            rest = rest[rest.index(after: percent)...]
            if rest.first == "%" {
                output += "%"
                rest = rest.dropFirst()
                continue
            }
            // `%arg` in a substitution is the number it is about.
            if let substituted, rest.hasPrefix("arg") {
                output += formatted(substituted, flags: "", conversion: "@", locale: locale)
                rest = rest.dropFirst(3)
                continue
            }
            var index: Int?
            let digits = rest.prefix { $0.isASCII && $0.isNumber }
            if !digits.isEmpty, rest.dropFirst(digits.count).first == "$" {
                index = Int(digits).map { $0 - 1 }
                rest = rest.dropFirst(digits.count + 1)
            }
            if rest.hasPrefix("#@"), let end = rest.dropFirst(2).firstIndex(of: "@") {
                let name = String(rest.dropFirst(2)[..<end])
                rest = rest[rest.index(after: end)...]
                guard let substitution = entry.substitutions[name] else { continue }
                let argument = substitution.argument ?? index ?? next
                if substitution.argument == nil, index == nil { next += 1 }
                guard arguments.indices.contains(argument) else { continue }
                var inner = argument
                output += fill(
                    substitution.value.text(for: arguments[argument], language: language),
                    entry: entry, language: language, locale: locale, next: &inner, substituted: argument
                )
                continue
            }
            let flags = rest.prefix { "+-# 0123456789.'".contains($0) }
            let conversion = rest.dropFirst(flags.count).drop { "hlqLzjt".contains($0) }
            guard let kind = conversion.first, "@dDiuUxXofFeEgGaAcCsS".contains(kind) else {
                output += "%"
                continue
            }
            rest = conversion.dropFirst()
            let argument = index ?? next
            if index == nil { next += 1 }
            if arguments.indices.contains(argument) {
                output += formatted(argument, flags: String(flags), conversion: kind, locale: locale)
            }
        }
        return output + rest
    }

    /// As on Apple platforms, numbers get the locale's separators whatever the specifier.
    private func formatted(_ index: Int, flags: String, conversion: Character, locale: Locale) -> String {
        let number: Double
        switch arguments[index] {
        case .text(let text): return text
            case .pieces(let pieces): return pieces.map(\.text).joined()
        case .integer(let value):
            if "xXo".contains(conversion) { return String(format: "%\(flags)ll\(conversion)", value) }
            if flags.isEmpty, !"fFeEgGaA".contains(conversion) { return value.formatted(.number.locale(locale)) }
            if "dDiuU@".contains(conversion) { return String(format: "%\(flags)lld", locale: locale, value) }
            number = Double(value)
        case .unsigned(let value):
            if "xXo".contains(conversion) { return String(format: "%\(flags)ll\(conversion)", value) }
            if flags.isEmpty, !"fFeEgGaA".contains(conversion) { return value.formatted(.number.locale(locale)) }
            if "dDiuU@".contains(conversion) { return String(format: "%\(flags)llu", locale: locale, value) }
            number = Double(value)
        case .number(let value): number = value
        }
        let conversion = "fFeEgGaA".contains(conversion) ? conversion : "f"
        // `%f` and `%.2f`; with other flags, as `String(format:)` has it.
        let places = flags.isEmpty ? 6 : flags.first == "." ? Int(flags.dropFirst()) ?? (flags == "." ? 0 : nil) : nil
        if conversion == "f", let places, number.isFinite {
            return number.formatted(.number.precision(.fractionLength(places)).locale(locale))
        }
        return String(format: "%\(flags)\(conversion)", locale: locale, number)
    }
}

extension LocalizedFormat.Argument {
    var isNumeric: Bool {
        switch self { case .text, .pieces: false; default: true }
    }

    /// The value, and whether it is whole.
    var magnitude: (value: Double, isWhole: Bool)? {
        switch self {
        case .text, .pieces: nil
        case .integer(let value): (abs(Double(value)), true)
        case .unsigned(let value): (Double(value), true)
        case .number(let value): (abs(value), false)
        }
    }
}

/// One translation.
struct LocalizedEntry: Sendable {
    indirect enum Value: Sendable {
        case text(String)
        /// By plural category: zero, one, two, few, many, other.
        case plural([String: Value])

        func text(for number: LocalizedFormat.Argument?, language: String) -> String {
            switch self {
            case .text(let text): return text
            case .plural(let forms):
                let category = number?.magnitude.map {
                    // "zero" may be given for any language.
                    $0.value == 0 && forms["zero"] != nil
                        ? "zero" : PluralRules.category(of: $0.value, isWhole: $0.isWhole, language: language)
                }
                return (forms[category ?? "other"] ?? forms["other"])?.text(for: number, language: language) ?? ""
            }
        }
    }

    struct Substitution: Sendable {
        /// Which argument decides the form; nil for the next one.
        var argument: Int?
        var value: Value
    }

    var value: Value
    var substitutions: [String: Substitution] = [:]
}

/// Cardinal plural categories after Unicode CLDR.
enum PluralRules {
    static func category(of value: Double, isWhole: Bool, language: String) -> String {
        let code = language.lowercased().prefix { $0 != "-" && $0 != "_" }
        guard isWhole, value < 1e15 else {
            // Only a few languages have a form other than this for fractions.
            switch code {
            case "fr", "hy", "pt": return value < 2 ? "one" : "other"
            case "ru", "uk", "be", "pl": return value == value.rounded() ? "many" : "other"
            case "cs", "sk", "lt": return "many"
            default: return "other"
            }
        }
        let n = Int(value), n10 = n % 10, n100 = n % 100
        switch code {
        case "ja", "zh", "ko", "vi", "th", "id", "ms", "lo", "my", "yue", "jv", "km":
            return "other"
        case "fr", "pt", "hy", "hi", "bn", "gu", "fa", "am", "kn", "zu", "pa", "ln", "mg":
            return n == 0 && language.lowercased().hasPrefix("pt-pt") ? "other" : n < 2 ? "one" : "other"
        case "ru", "uk", "be":
            if n10 == 1, n100 != 11 { return "one" }
            return (2...4).contains(n10) && !(12...14).contains(n100) ? "few" : "many"
        case "sr", "hr", "bs":
            if n10 == 1, n100 != 11 { return "one" }
            return (2...4).contains(n10) && !(12...14).contains(n100) ? "few" : "other"
        case "pl":
            if n == 1 { return "one" }
            return (2...4).contains(n10) && !(12...14).contains(n100) ? "few" : "many"
        case "cs", "sk":
            return n == 1 ? "one" : (2...4).contains(n) ? "few" : "other"
        case "lt":
            if (11...19).contains(n100) || n10 == 0 { return "other" }
            return n10 == 1 ? "one" : "few"
        case "lv":
            if n10 == 0 || (11...19).contains(n100) { return "zero" }
            return n10 == 1 ? "one" : "other"
        case "sl":
            return n100 == 1 ? "one" : n100 == 2 ? "two" : n100 == 3 || n100 == 4 ? "few" : "other"
        case "ro", "mo":
            return n == 1 ? "one" : n == 0 || (1...19).contains(n100) ? "few" : "other"
        case "ar":
            if n < 3 { return ["zero", "one", "two"][n] }
            return (3...10).contains(n100) ? "few" : n100 >= 11 ? "many" : "other"
        case "he", "iw":
            return n == 1 ? "one" : n == 2 ? "two" : "other"
        case "ga":
            return n == 1 ? "one" : n == 2 ? "two" : (3...6).contains(n) ? "few" : (7...10).contains(n) ? "many" : "other"
        case "cy":
            return [0: "zero", 1: "one", 2: "two", 3: "few", 6: "many"][n] ?? "other"
        case "mt":
            if n < 3 { return ["few", "one", "two"][n] }
            return (3...10).contains(n100) ? "few" : (11...19).contains(n100) ? "many" : "other"
        case "is", "mk":
            return n10 == 1 && n100 != 11 ? "one" : "other"
        default:
            return n == 1 ? "one" : "other"
        }
    }
}
