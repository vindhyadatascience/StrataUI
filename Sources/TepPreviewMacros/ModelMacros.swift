// `@Model`, `@Query`, `@ModelActor` and `#Unique` for the SwiftData drop-in (strata-81t.7).
//
// The plugin gets declarations as source text. `SwiftSource` hides comments and string contents so
// the member scanner below only has to balance brackets.

struct SwiftSource {
    /// The source with comments blanked out.
    let text: [Character]
    /// The same with string literals' contents blanked out too, for finding structure.
    let shape: [Character]

    init(_ source: String) {
        var text = Array(source)
        var shape = text
        var i = 0

        func isAt(_ token: String, _ index: Int) -> Bool {
            let token = Array(token)
            return index + token.count <= text.count && Array(text[index..<index + token.count]) == token
        }

        /// The index after the string literal whose quotes start at `start`, given its `#` count.
        func endOfString(from start: Int, pounds: Int) -> Int {
            let quote = isAt("\"\"\"", start) ? "\"\"\"" : "\""
            let marks = String(repeating: "#", count: pounds)
            var j = start + quote.count
            while j < text.count {
                if isAt(quote + marks, j) { return j + quote.count + pounds }
                if text[j] == "\\", isAt("\\" + marks, j) {
                    j += 1 + pounds
                    guard j < text.count else { break }
                    guard text[j] == "(" else { j += 1; continue }
                    var depth = 0
                    repeat {
                        if text[j] == "(" { depth += 1 } else if text[j] == ")" { depth -= 1 }
                        j = text[j] == "\"" ? endOfString(from: j, pounds: 0) : j + 1
                    } while depth > 0 && j < text.count
                    continue
                }
                j += 1
            }
            return text.count
        }

        while i < text.count {
            if isAt("//", i) {
                while i < text.count, !text[i].isNewline { text[i] = " "; shape[i] = " "; i += 1 }
            } else if isAt("/*", i) {
                var depth = 0
                repeat {
                    let opens = isAt("/*", i), closes = isAt("*/", i)
                    depth += opens ? 1 : closes ? -1 : 0
                    for _ in 0..<(opens || closes ? 2 : 1) {
                        if !text[i].isNewline { text[i] = " "; shape[i] = " " }
                        i += 1
                    }
                } while depth > 0 && i < text.count
            } else if text[i] == "\"" || text[i] == "#" {
                var quote = i
                while quote < text.count, text[quote] == "#" { quote += 1 }
                guard quote < text.count, text[quote] == "\"" else { i = quote; continue }
                let end = endOfString(from: quote, pounds: quote - i)
                for j in i..<end { shape[j] = "\"" }
                i = end
            } else {
                i += 1
            }
        }
        self.text = text
        self.shape = shape
    }

    func string(_ range: Range<Int>) -> String {
        var range = range
        while let first = range.first, text[first].isWhitespace { range = first + 1..<range.upperBound }
        while let last = range.last, text[last].isWhitespace { range = range.lowerBound..<last }
        return String(text[range])
    }
}

struct SourceMember {
    enum Kind { case property, macro, other }
    var kind = Kind.other
    var name = ""
    var attributes: [(name: String, arguments: String)] = []
    var modifiers: Set<String> = []
    var type: String?
    var initialValue: String?
    var isVariable = false
    var isComputed = false
    var arguments = ""

    /// Whether `@Model` stores the property.
    var isPersisted: Bool {
        kind == .property && isVariable && !isComputed && !name.hasPrefix("_$")
            && modifiers.isDisjoint(with: ["static", "class", "lazy", "weak", "unowned"])
            && !attributes.contains { ["Transient", "_PersistedProperty"].contains($0.name) }
    }

    var isOptional: Bool {
        guard let type else { return false }
        return type.hasSuffix("?") || type.hasSuffix("!") || type.hasPrefix("Optional<")
    }

    /// What the property holds before anything is assigned.
    var defaultValue: String? { initialValue ?? (isOptional ? "nil" : nil) }

    func arguments(of attribute: String) -> String? {
        attributes.first { $0.name == attribute || $0.name.hasSuffix(".\(attribute)") }?.arguments
    }
}

struct MemberScanner {
    let source: SwiftSource
    var i: Int
    let end: Int
    private var shape: [Character] { source.shape }

    init(_ source: SwiftSource, in range: Range<Int>? = nil) {
        self.source = source
        i = range?.lowerBound ?? 0
        end = range?.upperBound ?? source.text.count
    }

    private mutating func skipSpace(newlines: Bool = true) {
        while i < end, shape[i].isWhitespace, newlines || !shape[i].isNewline { i += 1 }
    }

    private mutating func word() -> String? {
        if i < end, shape[i] == "`" {
            let start = i
            i += 1
            while i < end, shape[i] != "`" { i += 1 }
            i += 1
            return source.string(start..<min(i, end))
        }
        guard i < end, shape[i] == "_" || shape[i] == "$" || shape[i].isLetter else { return nil }
        let start = i
        while i < end, shape[i] == "_" || shape[i] == "$" || shape[i].isLetter || shape[i].isNumber { i += 1 }
        return String(shape[start..<i])
    }

    /// Moves past the bracket at `i` and everything in it, and returns what is inside.
    private mutating func skipBrackets() -> Range<Int> {
        let start = i + 1
        var depth = 0
        while i < end {
            if "([{".contains(shape[i]) { depth += 1 } else if ")]}".contains(shape[i]) { depth -= 1 }
            i += 1
            if depth == 0 { return start..<i - 1 }
        }
        return min(start, end)..<end
    }

    private func peekWord(at index: Int) -> String? {
        var copy = self
        copy.i = index
        copy.skipSpace()
        return copy.word()
    }

    /// Whether the newline at `i` ends the expression or type that runs up to it.
    private func newlineEndsDeclaration() -> Bool {
        var before = i - 1
        while before >= 0, shape[before].isWhitespace { before -= 1 }
        if before >= 0, "=+-*/%&|<,:([{.".contains(shape[before]) { return false }
        var next = i
        while next < end, shape[next].isWhitespace { next += 1 }
        guard next < end else { return true }
        if ".?:+-*/%&|<>=,".contains(shape[next]) { return false }
        return !["as", "is"].contains(peekWord(at: next) ?? "")
    }

    /// Moves to the end of a type or expression.
    private mutating func skipToEnd(ofType: Bool) {
        var angles = 0
        while i < end {
            let c = shape[i]
            if c == ";" || (c == "," && angles == 0) || (ofType && c == "=") { return }
            if c.isNewline, angles == 0, newlineEndsDeclaration() { return }
            if c == "{" {
                if ofType || ["didSet", "willSet"].contains(peekWord(at: i + 1) ?? "") { return }
                _ = skipBrackets()
                continue
            }
            if c == "(" || c == "[" { _ = skipBrackets(); continue }
            if ofType {
                if c == "<" { angles += 1 } else if c == ">", shape[i - 1] != "-" { angles -= 1 }
            }
            i += 1
        }
    }

    mutating func next() -> SourceMember? {
        var member = SourceMember()
        while true {
            skipSpace()
            guard i < end else { return nil }
            let c = shape[i]
            if c == "@" {
                i += 1
                var name = word() ?? ""
                while i < end, shape[i] == ".", let next = peekWord(at: i + 1) { i += 1; _ = word(); name += "." + next }
                let arguments = i < end && shape[i] == "(" ? source.string(skipBrackets()) : ""
                member.attributes.append((name, arguments))
            } else if c == "#" {
                i += 1
                member.name = word() ?? ""
                if ["if", "elseif", "else", "endif"].contains(member.name) {
                    while i < end, !shape[i].isNewline { i += 1 }
                    member.name = ""
                    continue
                }
                while i < end, shape[i] != "(", !shape[i].isNewline { i += 1 }
                if i < end, shape[i] == "(" { member.arguments = source.string(skipBrackets()) }
                member.kind = .macro
                return member
            } else if let keyword = word() {
                switch keyword {
                case "var", "let":
                    member.isVariable = keyword == "var"
                    scanProperty(&member)
                    return member
                case "class" where ["var", "let", "func", "subscript", "override", "final"].contains(peekWord(at: i) ?? ""):
                    member.modifiers.insert(keyword)
                case "func", "init", "deinit", "subscript", "enum", "struct", "class", "actor", "extension", "protocol":
                    skipSpace()
                    member.name = word() ?? keyword
                    while i < end, shape[i] != "{" {
                        if shape[i] == "(" || shape[i] == "[" { _ = skipBrackets() } else { i += 1 }
                    }
                    if i < end { _ = skipBrackets() }
                    return member
                case "typealias", "case", "import", "associatedtype":
                    skipToEnd(ofType: false)
                    return member
                default:
                    if i < end, shape[i] == "(" { _ = skipBrackets() } else { member.modifiers.insert(keyword) }
                }
            } else {
                if "([{".contains(c) { _ = skipBrackets() } else { i += 1 }
            }
        }
    }

    private mutating func scanProperty(_ member: inout SourceMember) {
        member.kind = .property
        skipSpace()
        member.name = word() ?? ""
        skipSpace(newlines: false)
        if i < end, shape[i] == ":" {
            i += 1
            let start = i
            skipToEnd(ofType: true)
            member.type = source.string(start..<i)
        }
        let afterType = i
        skipSpace()
        if i < end, shape[i] == "=" {
            i += 1
            let start = i
            skipToEnd(ofType: false)
            member.initialValue = source.string(start..<i)
        } else if i < end, shape[i] == "{" {
            member.isComputed = !["didSet", "willSet"].contains(peekWord(at: i + 1) ?? "")
            _ = skipBrackets()
        } else {
            i = afterType
        }
    }
}

/// A class or actor declaration: its name, whether it is public, and its members.
private func parseType(_ source: String) -> (name: String, access: String, members: [SourceMember])? {
    let source = SwiftSource(source)
    var header = MemberScanner(source)
    // The type itself is the scanner's first "member"; its body is the last top-level brace pair.
    guard let declaration = header.next(), !declaration.name.isEmpty,
          let open = bodyStart(source.shape) else { return nil }
    var scanner = MemberScanner(source, in: open + 1..<max(open + 1, header.i - 1))
    var members: [SourceMember] = []
    while let member = scanner.next() { members.append(member) }
    let isPublic = !declaration.modifiers.isDisjoint(with: ["public", "open"])
    return (declaration.name, isPublic ? "public " : "", members)
}

private func bodyStart(_ shape: [Character]) -> Int? {
    var depth = 0
    for (index, c) in shape.enumerated() {
        if c == "(" || c == "[" { depth += 1 } else if c == ")" || c == "]" { depth -= 1 }
        if c == "{", depth == 0 { return index }
    }
    return nil
}

func expandModelMacro(role: String, declaration: String, extendedType: String?) -> [String] {
    switch role {
    case "extension":
        return extendedType.map { ["extension \($0): PersistentModel {}"] } ?? []
    case "memberAttribute":
        var scanner = MemberScanner(SwiftSource(declaration))
        return scanner.next()?.isPersisted == true ? ["@_PersistedProperty"] : []
    case "member":
        guard let model = parseType(declaration) else { return [] }
        let properties = model.members.filter(\.isPersisted)
        let metadata = properties.map { property in
            let detail = if let arguments = property.arguments(of: "Relationship") {
                "Schema.Relationship(\(arguments))"
            } else if let arguments = property.arguments(of: "Attribute") {
                "Schema.Attribute(\(arguments))"
            } else {
                "nil"
            }
            let fallback = property.defaultValue.map { "{ \($0) }" } ?? "nil"
            let name = property.name.filter { $0 != "`" }
            return "._$property(\"\(name)\", \\\(model.name).\(property.name), \\\(model.name)._\(name), default: \(fallback), \(detail))"
        }
        let faults = properties.map { "    _\($0.name.filter { $0 != "`" }) = .fault" }
        let unique = model.members.filter { $0.kind == .macro && $0.name == "Unique" }
            .map { "[\($0.arguments)] as [[PartialKeyPath<\(model.name)>]]" }
        return [
            "\(model.access)let _$swiftData = _$ModelState()",
            "\(model.access)required init(_$faults: _$Faults) {\n\(faults.joined(separator: "\n"))\n}",
            """
            \(model.access)static var schemaMetadata: [Schema.PropertyMetadata] {
                [
                    \(metadata.joined(separator: ",\n        "))
                ]
            }
            """,
            """
            \(model.access)static var _$uniqueConstraints: [[AnyKeyPath]] {
                \(unique.isEmpty ? "[]" : "(\(unique.joined(separator: " + "))).map { $0.map { $0 as AnyKeyPath } }")
            }
            """,
        ]
    default:
        return []
    }
}

func expandPersistedPropertyMacro(role: String, declaration: String) -> [String] {
    var scanner = MemberScanner(SwiftSource(declaration))
    guard let property = scanner.next(), property.kind == .property else { return [] }
    let name = property.name
    let bare = name.filter { $0 != "`" }
    if role == "peer" {
        var type = property.type
        if type?.hasSuffix("!") == true { type = type.map { $0.dropLast() + "?" } }
        let annotation = type.map { ": _$PersistedValue<\($0)>" } ?? ""
        let value = property.defaultValue.map { " = _$PersistedValue(\($0))" } ?? ""
        return ["private var _\(bare)\(annotation)\(value)"]
    }
    return [
        "@storageRestrictions(initializes: _\(bare))\ninit(initialValue) {\n    _\(bare) = _$PersistedValue(initialValue)\n}",
        "get {\n    _$willRead(\"\(bare)\", \\.\(name), isFault: _\(bare).isFault)\n    return _\(bare).value\n}",
        """
        set {
            let related = _$willChange("\(bare)", \\.\(name))
            _\(bare) = _$PersistedValue(newValue)
            _$didChange("\(bare)", \\.\(name), from: related)
        }
        """,
    ]
}

func expandQueryMacro(role: String, attribute: String, declaration: String) -> [String] {
    var scanner = MemberScanner(SwiftSource(declaration))
    guard let property = scanner.next(), property.kind == .property else { return [] }
    let name = property.name.filter { $0 != "`" }
    // In a preview it is a local variable, whose getter can't see a variable made next to it.
    let isLocal = declaration.contains("@Previewable")
    if role != "peer", !isLocal { return ["get {\n    _\(name).wrappedValue\n}"] }
    if role == "peer", isLocal { return [] }
    // The attribute alone, read as the start of a declaration.
    var attributeScanner = MemberScanner(SwiftSource(attribute + " var _"))
    let arguments = attributeScanner.next()?.arguments(of: "Query") ?? ""
    var query = "Query"
    if let type = property.type {
        let element = if type.hasPrefix("["), type.hasSuffix("]") {
            String(type.dropFirst().dropLast())
        } else if type.hasPrefix("Array<"), type.hasSuffix(">") {
            String(type.dropFirst(6).dropLast())
        } else {
            "_"
        }
        query += "<\(element), \(type)>"
    }
    let made = "\(query)(\(arguments))"
    return [isLocal ? "get {\n    \(made).wrappedValue\n}" : "private var _\(name) = \(made)"]
}

func expandModelActorMacro(role: String, attribute: String, declaration: String, extendedType: String?) -> [String] {
    if role == "extension" { return extendedType.map { ["extension \($0): ModelActor {}"] } ?? [] }
    guard role == "member", let type = parseType(declaration) else { return [] }
    let stored = [
        "\(type.access)nonisolated let modelExecutor: any ModelExecutor",
        "\(type.access)nonisolated let modelContainer: ModelContainer",
    ]
    if attribute.contains("true") { return stored } // disableGenerateInit: true
    return stored + [
        """
        \(type.access)init(modelContainer: ModelContainer) {
            self.modelExecutor = DefaultSerialModelExecutor(modelContext: ModelContext(modelContainer))
            self.modelContainer = modelContainer
        }
        """,
    ]
}

// MARK: - @Animatable

func expandAnimatableMacro(declaration: String, extendedType: String) -> String {
    guard let type = parseType(declaration), !type.members.contains(where: { $0.name == "animatableData" }) else {
        return "extension \(extendedType): Animatable {}"
    }
    // Attributes are property wrappers, such as `@State`, or `@AnimatableIgnored`.
    let properties = type.members.filter { $0.isPersisted && $0.attributes.isEmpty }
    guard !properties.isEmpty else { return "extension \(extendedType): Animatable {}" }
    var types: [String] = []
    for property in properties {
        if let written = property.type {
            types.append("\(written.trimmingCharacters(in: .whitespacesAndNewlines)).AnimatableData")
        } else if let value = property.initialValue.map({ $0.trimmingCharacters(in: .whitespacesAndNewlines) }), value.contains("."), Double(value) != nil {
            types.append("Double.AnimatableData")
        } else {
            return "#error(\"@Animatable needs the type of '\(property.name)'. Write it, or mark the property @AnimatableIgnored.\")"
        }
    }
    let names = properties.map(\.name)
    // x, y and z are AnimatablePair(x, AnimatablePair(y, z)).
    let last = names.count - 1
    let pairType = types.dropLast().reversed().reduce(types[last]) { "AnimatablePair<\($1), \($0)>" }
    let pair = names.dropLast().reversed().reduce("\(names[last]).animatableData") { "AnimatablePair(\($1).animatableData, \($0))" }
    let setters = names.enumerated().map { index, name in
        let path = String(repeating: ".second", count: index) + (index < last ? ".first" : "")
        return "            \(name).animatableData = newValue\(path)"
    }
    return """
    extension \(extendedType): Animatable {
        \(type.access)var animatableData: \(pairType) {
            get { \(pair) }
            set {
    \(setters.joined(separator: "\n"))
            }
        }
    }
    """
}
