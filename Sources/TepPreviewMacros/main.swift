// Compiler plugin for `#Preview`, `@Previewable`, and `@Entry` outside Apple platforms
// (strata-7f4.16, strata-jgi).
//
// Because Swift's compiler plugin protocol is a simple length-prefixed JSON stream over
// stdin/stdout, implementing it directly avoids pulling swift-syntax into every clean build.
//
// Supported macros:
// - `#Preview` / `@Previewable`: type-checked by the compiler, expand to nothing outside Xcode.
// - `@Model`, `@Query`, `@ModelActor`: see ModelMacros.swift.
// - `#Predicate`, with text functions that Foundation's macro lacks: see PredicateMacro.swift.
// - `@Entry`: attached `accessor` + `peer` macro generating `get`/`set` subscripting a synthesized
//   `private struct __Key_<name>: EnvironmentKey` (or `TransactionKey` / `FocusedValueKey` /
//   `ContainerValueKey` based on the enclosing extension's lexical context).

import Foundation

#if os(Windows)
import ucrt
#elseif canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#elseif canImport(Musl)
import Musl
#elseif canImport(Android)
import Android
#endif

#if os(Windows)
// ucrt's stdin/stdout are C macros, which Swift cannot import.
private let input = __acrt_iob_func(0)
private let output = __acrt_iob_func(1)
#else
// Avoid referencing mutable C globals `stdin`/`stdout` (rejected under Swift 6 on Linux glibc).
private let input = fdopen(0, "rb")!
private let output = fdopen(1, "wb")!
#endif

/// The newest protocol version this plugin speaks; version 5 added `expandMacroResult`.
private let pluginProtocolVersion = 8

@MainActor private func readExactly(_ count: Int) -> [UInt8]? {
    var buffer = [UInt8](repeating: 0, count: count)
    var offset = 0
    while offset < count {
        let n = buffer.withUnsafeMutableBytes { raw in
            fread(raw.baseAddress! + offset, 1, count - offset, input)
        }
        if n == 0 { return nil }
        offset += n
    }
    return buffer
}

@MainActor private func sendJSON(_ object: [String: Any]) {
    guard let data = try? JSONSerialization.data(withJSONObject: object, options: []) else {
        return
    }
    var payload = Array(data)
    var header = UInt64(payload.count).littleEndian
    withUnsafeBytes(of: &header) { _ = fwrite($0.baseAddress, 1, 8, output) }
    payload.withUnsafeMutableBytes { _ = fwrite($0.baseAddress, 1, $0.count, output) }
    fflush(output)
}

// MARK: - @Entry Declaration Parser & Expansion

private struct ParsedEntryVar {
    let name: String
    let typeAnnotation: String?
    let initializer: String?
}

private func parseEntryVariable(from source: String) -> ParsedEntryVar? {
    let chars = Array(source)
    let count = chars.count
    var i = 0

    func skipWhitespaceAndComments() {
        while i < count {
            let c = chars[i]
            if c.isWhitespace {
                i += 1
            } else if c == "/", i + 1 < count, chars[i + 1] == "/" {
                i += 2
                while i < count && !chars[i].isNewline { i += 1 }
            } else if c == "/", i + 1 < count, chars[i + 1] == "*" {
                i += 2
                var depth = 1
                while i + 1 < count && depth > 0 {
                    if chars[i] == "/" && chars[i + 1] == "*" {
                        depth += 1
                        i += 2
                    } else if chars[i] == "*" && chars[i + 1] == "/" {
                        depth -= 1
                        i += 2
                    } else {
                        i += 1
                    }
                }
            } else {
                break
            }
        }
    }

    func isIdentStart(_ c: Character) -> Bool {
        c == "_" || c.isLetter
    }

    func isIdentContinue(_ c: Character) -> Bool {
        c == "_" || c.isLetter || c.isNumber
    }

    func readIdentifier() -> String? {
        skipWhitespaceAndComments()
        guard i < count else { return nil }
        if chars[i] == "`" {
            i += 1
            let start = i
            while i < count && chars[i] != "`" { i += 1 }
            let ident = String(chars[start..<i])
            if i < count { i += 1 }
            return ident.isEmpty ? nil : ident
        }
        guard isIdentStart(chars[i]) else { return nil }
        let start = i
        i += 1
        while i < count && isIdentContinue(chars[i]) { i += 1 }
        return String(chars[start..<i])
    }

    // Advance until we hit the `var` keyword at top level (skipping `@Attr(...)` and modifiers).
    while i < count {
        skipWhitespaceAndComments()
        guard i < count else { return nil }
        if chars[i] == "@" {
            i += 1
            _ = readIdentifier()
            skipWhitespaceAndComments()
            if i < count && chars[i] == "(" {
                var depth = 1
                i += 1
                while i < count && depth > 0 {
                    if chars[i] == "(" { depth += 1 }
                    else if chars[i] == ")" { depth -= 1 }
                    i += 1
                }
            }
            continue
        }
        if let word = readIdentifier() {
            if word == "var" {
                break
            }
            continue
        }
        i += 1
    }

    guard let rawName = readIdentifier() else { return nil }

    // Scan at depth 0 for top-level `:` (type annotation) and `=` (initializer).
    var parenDepth = 0
    var bracketDepth = 0
    var braceDepth = 0
    var angleDepth = 0
    var inString = false
    var colonIndex: Int?
    var equalsIndex: Int?

    var scan = i
    while scan < count {
        let c = chars[scan]
        if inString {
            if c == "\\" && scan + 1 < count {
                scan += 2
                continue
            }
            if c == "\"" { inString = false }
            scan += 1
            continue
        }
        if c == "\"" {
            inString = true
            scan += 1
            continue
        }
        if c == "/", scan + 1 < count, chars[scan + 1] == "/" {
            scan += 2
            while scan < count && !chars[scan].isNewline { scan += 1 }
            continue
        }
        if c == "/", scan + 1 < count, chars[scan + 1] == "*" {
            scan += 2
            var depth = 1
            while scan + 1 < count && depth > 0 {
                if chars[scan] == "/" && chars[scan + 1] == "*" { depth += 1; scan += 2 }
                else if chars[scan] == "*" && chars[scan + 1] == "/" { depth -= 1; scan += 2 }
                else { scan += 1 }
            }
            continue
        }

        if parenDepth == 0 && bracketDepth == 0 && braceDepth == 0 && angleDepth == 0 {
            if c == ":" && colonIndex == nil && equalsIndex == nil {
                colonIndex = scan
            } else if c == "=" && equalsIndex == nil {
                let nextIsEq = (scan + 1 < count && chars[scan + 1] == "=")
                let prevIsOp = (scan > 0 && (chars[scan - 1] == "=" || chars[scan - 1] == "!" || chars[scan - 1] == "<" || chars[scan - 1] == ">"))
                if !nextIsEq && !prevIsOp {
                    equalsIndex = scan
                    break
                }
            } else if c == "{" && equalsIndex == nil {
                break
            }
        }

        switch c {
        case "(": parenDepth += 1
        case ")": if parenDepth > 0 { parenDepth -= 1 }
        case "[": bracketDepth += 1
        case "]": if bracketDepth > 0 { bracketDepth -= 1 }
        case "{": braceDepth += 1
        case "}": if braceDepth > 0 { braceDepth -= 1 }
        case "<": angleDepth += 1
        case ">":
            // Do not treat `->` arrow as closing a generic angle bracket.
            if scan > 0 && chars[scan - 1] != "-" && angleDepth > 0 {
                angleDepth -= 1
            }
        default:
            break
        }
        scan += 1
    }

    let typeAnnotation: String?
    if let colon = colonIndex {
        let end = equalsIndex ?? count
        let raw = String(chars[(colon + 1)..<end]).trimmingCharacters(in: .whitespacesAndNewlines)
        typeAnnotation = raw.isEmpty ? nil : raw
    } else {
        typeAnnotation = nil
    }

    let initializer: String?
    if let eq = equalsIndex {
        let raw = String(chars[(eq + 1)..<count]).trimmingCharacters(in: .whitespacesAndNewlines)
        initializer = raw.isEmpty ? nil : raw
    } else {
        initializer = nil
    }

    return ParsedEntryVar(name: rawName, typeAnnotation: typeAnnotation, initializer: initializer)
}

private func entryKeyProtocol(from lexicalContext: [[String: Any]]?) -> String {
    guard let lexicalContext else { return "EnvironmentKey" }
    for item in lexicalContext {
        guard let src = item["source"] as? String else { continue }
        if src.contains("Transaction") { return "TransactionKey" }
        if src.contains("FocusedValues") { return "FocusedValueKey" }
        if src.contains("ContainerValues") { return "ContainerValueKey" }
        if src.contains("EnvironmentValues") { return "EnvironmentKey" }
    }
    return "EnvironmentKey"
}

private func expandEntryMacro(
    role: String,
    declSource: String,
    lexicalContext: [[String: Any]]?
) -> [String] {
    guard let parsed = parseEntryVariable(from: declSource) else {
        return []
    }
    let keyName = "__Key_\(parsed.name)"
    let keyProtocol = entryKeyProtocol(from: lexicalContext)

    if role == "accessor" {
        return [
            "get {\n    self[\(keyName).self]\n}",
            "set {\n    self[\(keyName).self] = newValue\n}",
        ]
    }

    if role == "peer" {
        if keyProtocol == "FocusedValueKey" {
            let valueType = parsed.typeAnnotation ?? "Any"
            return [
                "private struct \(keyName): FocusedValueKey {\n    typealias Value = \(valueType)\n}",
            ]
        }

        if let typeAnn = parsed.typeAnnotation, let initExpr = parsed.initializer {
            return [
                "private struct \(keyName): \(keyProtocol) {\n    typealias Value = \(typeAnn)\n    static var defaultValue: Value {\n        \(initExpr)\n    }\n}",
            ]
        } else if let initExpr = parsed.initializer {
            return [
                "private struct \(keyName): \(keyProtocol) {\n    static let defaultValue = \(initExpr)\n}",
            ]
        } else if let typeAnn = parsed.typeAnnotation {
            return [
                "private struct \(keyName): \(keyProtocol) {\n    typealias Value = \(typeAnn)\n    static var defaultValue: Value { nil }\n}",
            ]
        }
    }

    return []
}

// MARK: - Plugin Message Loop

#if os(Windows)
// Binary I/O: no CRLF translation, and 0x1A is not end of file.
_ = _setmode(_fileno(input), 0x8000 /* _O_BINARY */)
_ = _setmode(_fileno(output), 0x8000)
#endif

var hostVersion = 0
while let header = readExactly(8) {
    let size = header.withUnsafeBytes { Int(UInt64(littleEndian: $0.loadUnaligned(as: UInt64.self))) }
    guard let body = readExactly(size) else { break }
    guard let root = (try? JSONSerialization.jsonObject(with: Data(body), options: [])) as? [String: Any] else {
        break
    }

    if let req = root["getCapability"] as? [String: Any] {
        if let cap = req["capability"] as? [String: Any], let ver = cap["protocolVersion"] as? Int {
            hostVersion = ver
        }
        sendJSON([
            "getCapabilityResult": [
                "capability": [
                    "protocolVersion": pluginProtocolVersion,
                ],
            ],
        ])
    } else if let req = root["expandFreestandingMacro"] as? [String: Any] {
        let key = hostVersion >= 5 ? "expandMacroResult" : "expandFreestandingMacroResult"
        var expansion = ""
        if (req["macro"] as? [String: Any])?["typeName"] as? String == "TextPredicateMacro" {
            let source = (req["syntax"] as? [String: Any])?["source"] as? String ?? ""
            expansion = expandTextPredicateMacro(source: source.trimmingCharacters(in: .whitespacesAndNewlines))
        } else if (req["macro"] as? [String: Any])?["typeName"] as? String == "TipRuleMacro" {
            let source = (req["syntax"] as? [String: Any])?["source"] as? String ?? ""
            expansion = expandTipRuleMacro(source: source)
        }
        sendJSON([key: ["expandedSource": expansion, "diagnostics": []]])
    } else if let req = root["expandAttachedMacro"] as? [String: Any] {
        let macroInfo = req["macro"] as? [String: Any]
        let typeName = macroInfo?["typeName"] as? String ?? ""
        let role = req["macroRole"] as? String ?? ""
        let declSyntax = req["declSyntax"] as? [String: Any]
        let declSource = declSyntax?["source"] as? String ?? ""
        let lexicalContext = req["lexicalContext"] as? [[String: Any]]

        let expansions: [String]
        if typeName == "EntryMacro" {
            expansions = expandEntryMacro(role: role, declSource: declSource, lexicalContext: lexicalContext)
        } else if typeName == "AnimatableMacro", role == "extension" {
            let extSyntax = req["extendedTypeSyntax"] as? [String: Any]
            let extendedType = (extSyntax?["source"] as? String ?? "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            expansions = extendedType.isEmpty ? [] : [expandAnimatableMacro(declaration: declSource, extendedType: extendedType)]
        } else {
            let extendedType = ((req["extendedTypeSyntax"] as? [String: Any])?["source"] as? String)?
                .trimmingCharacters(in: .whitespacesAndNewlines)
            switch typeName {
            case "PersistentModelMacro":
                expansions = expandModelMacro(role: role, declaration: declSource, extendedType: extendedType)
            case "PersistedPropertyMacro":
                expansions = expandPersistedPropertyMacro(role: role, declaration: declSource)
            case "QueryMacro":
                let attribute = (req["attributeSyntax"] as? [String: Any])?["source"] as? String ?? ""
                expansions = expandQueryMacro(role: role, attribute: attribute, declaration: declSource)
            case "TipParameterMacro":
                let attribute = (req["attributeSyntax"] as? [String: Any])?["source"] as? String ?? ""
                expansions = expandTipParameterMacro(
                    role: role, attribute: attribute, declaration: declSource,
                    types: (lexicalContext ?? []).compactMap { $0["source"] as? String }
                )
            case "ModelActorMacro":
                let attribute = (req["attributeSyntax"] as? [String: Any])?["source"] as? String ?? ""
                expansions = expandModelActorMacro(
                    role: role, attribute: attribute, declaration: declSource, extendedType: extendedType
                )
            default:
                expansions = []
            }
        }

        if hostVersion >= 5 {
            sendJSON([
                "expandMacroResult": [
                    "expandedSource": expansions.joined(separator: "\n"),
                    "diagnostics": [],
                ],
            ])
        } else {
            sendJSON([
                "expandAttachedMacroResult": [
                    "expandedSources": expansions,
                    "diagnostics": [],
                ],
            ])
        }
    } else if root["loadPluginLibrary"] != nil {
        sendJSON(["loadPluginLibraryResult": ["loaded": false, "diagnostics": []]])
    } else {
        break
    }
}
