import Foundation

/// The language of `NSPredicate(format:)`: comparisons, string tests, `IN`, `BETWEEN`, `ANY`/`ALL`/`NONE` and
/// AND/OR/NOT, over `SELF`, key paths and arguments. Foundation has none off Apple platforms. Without arithmetic,
/// functions, `SUBQUERY` and variables.
struct _PredicateFormat {
    struct Problem: Error, CustomStringConvertible {
        let description: String
    }

    typealias Test = (Any?) -> Bool
    private typealias Operand = (Any?) -> Any?

    private enum Token: Equatable {
        case word(String), text(String), number(String), argument(Int, isKey: Bool), sign(String)
    }

    private let tokens: [Token]
    private let arguments: [Any]
    private var at = 0

    /// What the format says about an object.
    static func test(_ format: String, _ arguments: [Any]) throws -> Test {
        let (tokens, used) = try split(format)
        guard used <= arguments.count else { throw Problem(description: "\(format) needs \(used) arguments") }
        var parser = _PredicateFormat(tokens: tokens, arguments: arguments)
        let test = try parser.either()
        guard parser.at == tokens.count else { throw Problem(description: "\(format): there is more than one condition") }
        return test
    }

    private init(tokens: [Token], arguments: [Any]) { (self.tokens, self.arguments) = (tokens, arguments) }

    // MARK: Words

    private static func split(_ format: String) throws -> ([Token], Int) {
        var tokens: [Token] = [], used = 0
        let all = Array(format)
        var i = 0
        func isPart(_ c: Character) -> Bool { c.isLetter || c.isNumber || "_.@$#".contains(c) }
        while i < all.count {
            let c = all[i]
            if c.isWhitespace {
                i += 1
            } else if c == "\"" || c == "'" {
                var text = ""
                i += 1
                while i < all.count, all[i] != c {
                    if all[i] == "\\", i + 1 < all.count { i += 1 }
                    text.append(all[i])
                    i += 1
                }
                guard i < all.count else { throw Problem(description: "\(format): a quotation mark is missing") }
                i += 1
                tokens.append(.text(text))
            } else if c == "%" {
                i += 1
                while i < all.count, "lhqzt0123456789.".contains(all[i]) { i += 1 }
                guard i < all.count, "@KdDiuUxXfFeEgGcs".contains(all[i]) else { throw Problem(description: "\(format): an unknown argument") }
                tokens.append(.argument(used, isKey: all[i] == "K"))
                used += 1
                i += 1
            } else if c.isNumber || (c == "-" || c == ".") && i + 1 < all.count && all[i + 1].isNumber {
                var number = String(c)
                i += 1
                while i < all.count, all[i].isNumber || ".eE".contains(all[i]) || "+-".contains(all[i]) && "eE".contains(all[i - 1]) {
                    number.append(all[i])
                    i += 1
                }
                tokens.append(.number(number))
            } else if isPart(c) {
                var word = ""
                while i < all.count, isPart(all[i]) {
                    word.append(all[i])
                    i += 1
                }
                tokens.append(.word(word))
            } else {
                let two = i + 1 < all.count ? String(all[i...i + 1]) : ""
                if ["==", "!=", "<>", "<=", ">=", "=<", "=>", "&&", "||"].contains(two) {
                    tokens.append(.sign(two))
                    i += 2
                } else if "=<>!(){},[]".contains(c) {
                    tokens.append(.sign(String(c)))
                    i += 1
                } else {
                    throw Problem(description: "\(format): \(c) has no meaning here")
                }
            }
        }
        return (tokens, used)
    }

    private mutating func takes(_ choices: String...) -> Bool {
        guard at < tokens.count else { return false }
        let found = switch tokens[at] {
        case .word(let word): word.uppercased()
        case .sign(let sign): sign
        default: ""
        }
        guard choices.contains(found) else { return false }
        at += 1
        return true
    }

    private mutating func need(_ sign: String) throws {
        guard takes(sign) else { throw Problem(description: "\(sign) is missing") }
    }

    // MARK: Conditions

    private mutating func either() throws -> Test {
        var test = try both()
        while takes("OR", "||") {
            let first = test, second = try both()
            test = { first($0) || second($0) }
        }
        return test
    }

    private mutating func both() throws -> Test {
        var test = try one()
        while takes("AND", "&&") {
            let first = test, second = try one()
            test = { first($0) && second($0) }
        }
        return test
    }

    private mutating func one() throws -> Test {
        if takes("NOT", "!") {
            let test = try one()
            return { !test($0) }
        }
        if takes("TRUEPREDICATE") { return { _ in true } }
        if takes("FALSEPREDICATE") { return { _ in false } }
        if takes("(") {
            let test = try either()
            try need(")")
            return test
        }
        return try comparison()
    }

    private mutating func comparison() throws -> Test {
        let isAny = takes("ANY", "SOME"), isAll = !isAny && takes("ALL"), isNone = !isAny && !isAll && takes("NONE")
        let left = try operand()
        let compare = try comparing()
        let right = try operand()
        return { object in
            let (a, b) = (left(object), right(object))
            guard isAny || isAll || isNone else { return compare(a, b) }
            let values = Self.list(a) ?? []
            return isAll ? values.allSatisfy { compare($0, b) } : values.contains { compare($0, b) } == isAny
        }
    }

    private mutating func comparing() throws -> (Any?, Any?) -> Bool {
        guard at < tokens.count else { throw Problem(description: "a comparison is missing") }
        let token = tokens[at]
        at += 1
        let name = switch token {
        case .word(let word): word.uppercased()
        case .sign(let sign): sign
        default: ""
        }
        var options: String.CompareOptions = []
        if takes("[") {
            guard at < tokens.count, case .word(let letters) = tokens[at] else { throw Problem(description: "[ is not followed by options") }
            at += 1
            try need("]")
            if letters.lowercased().contains("c") { options.insert(.caseInsensitive) }
            if letters.lowercased().contains("d") { options.insert(.diacriticInsensitive) }
        }
        func strings(_ test: @escaping (String, String) -> Bool) -> (Any?, Any?) -> Bool {
            { a, b in
                guard let a = Self.text(a), let b = Self.text(b) else { return false }
                return test(a.folding(options: options, locale: nil), b.folding(options: options, locale: nil))
            }
        }
        func order(_ fits: @escaping (ComparisonResult) -> Bool) -> (Any?, Any?) -> Bool {
            { a, b in Self.order(a, b, options).map(fits) ?? false }
        }
        switch name {
        case "=", "==": return { Self.equal($0, $1, options) }
        case "!=", "<>": return { !Self.equal($0, $1, options) }
        case "<": return order { $0 == .orderedAscending }
        case ">": return order { $0 == .orderedDescending }
        case "<=", "=<": return order { $0 != .orderedDescending }
        case ">=", "=>": return order { $0 != .orderedAscending }
        case "BEGINSWITH": return strings { $0.hasPrefix($1) }
        case "ENDSWITH": return strings { $0.hasSuffix($1) }
        case "LIKE": return strings { Self.matches($0, NSRegularExpression.escapedPattern(for: $1).replacingOccurrences(of: "\\*", with: ".*").replacingOccurrences(of: "\\?", with: ".")) }
        case "MATCHES":
            // Folding would change the pattern's own classes, such as \W.
            return { a, b in
                guard let a = Self.text(a), let b = Self.text(b) else { return false }
                let isFolded = options.contains(.diacriticInsensitive)
                return Self.matches(isFolded ? a.folding(options: .diacriticInsensitive, locale: nil) : a, b, isCaseless: options.contains(.caseInsensitive))
            }
        case "CONTAINS": return { Self.contains($0, $1, options) }
        case "IN": return { Self.contains($1, $0, options) }
        case "BETWEEN":
            return { value, limits in
                guard let limits = Self.list(limits), limits.count == 2,
                      let low = Self.order(value, limits[0], options), let high = Self.order(value, limits[1], options) else { return false }
                return low != .orderedAscending && high != .orderedDescending
            }
        default: throw Problem(description: "\(name) is no comparison")
        }
    }

    // MARK: Values

    private mutating func operand() throws -> Operand {
        if takes("{") {
            var parts: [Operand] = []
            while !takes("}") {
                if !parts.isEmpty { try need(",") }
                parts.append(try operand())
            }
            return { object in parts.map { $0(object) as Any } }
        }
        guard at < tokens.count else { throw Problem(description: "a value is missing") }
        let token = tokens[at]
        at += 1
        switch token {
        case .text(let text): return { _ in text }
        case .number(let number):
            if let whole = Int(number) { return { _ in whole } }
            guard let value = Double(number) else { throw Problem(description: "\(number) is no number") }
            return { _ in value }
        case .argument(let index, let isKey):
            let value = arguments[index]
            guard isKey else { return { _ in value } }
            guard let key = Self.text(value) else { throw Problem(description: "%K needs a name") }
            return { Self.value(of: key, in: $0) }
        case .word(let word):
            switch word.uppercased() {
            case "TRUE", "YES": return { _ in true }
            case "FALSE", "NO": return { _ in false }
            case "NIL", "NULL": return { _ in nil }
            case "SELF": return { $0 }
            default:
                guard !word.hasPrefix("$") else { throw Problem(description: "\(word): there are no variables") }
                let path = word.hasPrefix("#") ? String(word.dropFirst()) : word
                return { Self.value(of: path, in: $0) }
            }
        case .sign(let sign): throw Problem(description: "\(sign) is no value")
        }
    }

    /// From a dictionary, or a property with this name. That of each element, if it is a list.
    private static func value(of path: String, in object: Any?) -> Any? {
        var value = plain(object)
        for (index, name) in path.split(separator: ".").map(String.init).enumerated() {
            if index == 0, name.uppercased() == "SELF" { continue }
            value = property(name, of: value)
        }
        return value
    }

    private static func property(_ name: String, of object: Any?) -> Any? {
        guard let object = plain(object) else { return nil }
        if let values = object as? [String: Any] { return plain(values[name]) }
        if let values = object as? NSDictionary { return plain(values[name]) }
        if let text = text(object) { return name == "length" ? text.utf16.count : nil }
        if let values = list(object) { return name == "@count" ? values.count : values.map { property(name, of: $0) as Any } }
        var mirror: Mirror? = Mirror(reflecting: object)
        while let shown = mirror {
            // A property with a wrapper or of an @Observable class has an underscore.
            for label in [name, "_" + name] {
                if let child = shown.children.first(where: { $0.label == label }) {
                    let value = plain(child.value)
                    guard label != name, let value, !(value is String), case let inside = Mirror(reflecting: value),
                          let wrapped = inside.children.first(where: { $0.label == "wrappedValue" || $0.label == "value" }) else { return value }
                    return plain(wrapped.value)
                }
            }
            mirror = shown.superclassMirror
        }
        return nil
    }

    /// Without the optionals around it.
    private static func plain(_ value: Any?) -> Any? {
        guard var value else { return nil }
        while case let mirror = Mirror(reflecting: value), mirror.displayStyle == .optional {
            guard let inside = mirror.children.first else { return nil }
            value = inside.value
        }
        return value is NSNull ? nil : value
    }

    private static func text(_ value: Any?) -> String? {
        switch plain(value) {
        case let text as String: text
        case let text as Substring: String(text)
        case let text as NSString: text.description
        default: nil
        }
    }

    private static func number(_ value: Any?) -> NSNumber? {
        switch plain(value) {
        case let value as Bool: NSNumber(value: value)
        case let value as any BinaryInteger: Int64(exactly: value).map { NSNumber(value: $0) } ?? NSNumber(value: Double(value))
        case let value as any BinaryFloatingPoint: NSNumber(value: Double(value))
        case let value as NSNumber: value
        default: nil
        }
    }

    private static func list(_ value: Any?) -> [Any]? {
        switch plain(value) {
        case let values as [Any]: values
        case let values as NSArray: values.map { $0 }
        case let values as NSSet: values.map { $0 }
        case let values as Set<AnyHashable>: Array(values)
        case is String, nil: nil
        case let values as any Collection: values.map { $0 as Any }
        default: nil
        }
    }

    private static func order(_ a: Any?, _ b: Any?, _ options: String.CompareOptions) -> ComparisonResult? {
        if let a = number(a), let b = number(b) { return a.compare(b) }
        if let a = text(a), let b = text(b) { return a.compare(b, options: options) }
        if let a = plain(a) as? Date, let b = plain(b) as? Date { return a.compare(b) }
        return nil
    }

    private static func equal(_ a: Any?, _ b: Any?, _ options: String.CompareOptions) -> Bool {
        let (a, b) = (plain(a), plain(b))
        guard let a, let b else { return a == nil && b == nil }
        if let order = order(a, b, options) { return order == .orderedSame }
        if let a = list(a), let b = list(b) { return a.count == b.count && zip(a, b).allSatisfy { equal($0, $1, options) } }
        guard let a = a as? AnyHashable, let b = b as? AnyHashable else { return false }
        return a == b
    }

    private static func contains(_ whole: Any?, _ part: Any?, _ options: String.CompareOptions) -> Bool {
        if let whole = text(whole) {
            guard let part = text(part) else { return false }
            return whole.range(of: part, options: options) != nil
        }
        // On a Mac, too, the options count for texts only.
        return list(whole)?.contains { equal($0, part, []) } ?? false
    }

    private static func matches(_ text: String, _ pattern: String, isCaseless: Bool = false) -> Bool {
        var options: NSRegularExpression.Options = []
        if isCaseless { options.insert(.caseInsensitive) }
        guard let expression = try? NSRegularExpression(pattern: "^(?:\(pattern))$", options: options) else { return false }
        let all = NSRange(text.startIndex..., in: text)
        return expression.firstMatch(in: text, options: [], range: all)?.range == all
    }
}

#if !canImport(ObjectiveC)
extension NSPredicate {
    /// As on Apple platforms, a format that can't be read ends the app.
    public convenience init(format predicateFormat: String, argumentArray arguments: [Any]?) {
        do {
            let test = try _PredicateFormat.test(predicateFormat, arguments ?? [])
            self.init(block: { object, _ in test(object) })
        } catch {
            fatalError("Unable to parse the format string \"\(predicateFormat)\": \(error)")
        }
    }

    public convenience init(format predicateFormat: String, _ arguments: Any...) {
        self.init(format: predicateFormat, argumentArray: arguments)
    }
}
#endif
