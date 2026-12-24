// `#Rule` and `@Parameter` for the TipKit drop-in (Sources/TepTipKit).

import Foundation

/// `#Rule(Self.$isOn) { $0 }` becomes `Tips.Rule._of(Self.$isOn) { $0 }`.
func expandTipRuleMacro(source: String) -> String {
    let source = source.trimmingCharacters(in: .whitespacesAndNewlines)
    guard let name = source.range(of: "#Rule") ?? source.range(of: "Rule") else { return "" }
    var rest = source[name.upperBound...]
    // Without what is written before it, such as a comment or a module's name.
    if rest.first == "<" { rest = rest.drop { $0 != "(" } }
    return "Tips.Rule._of" + rest
}

/// `types` are the declarations around it, from the inside out.
func expandTipParameterMacro(role: String, attribute: String, declaration: String, types: [String]) -> [String] {
    var scanner = MemberScanner(SwiftSource(declaration))
    guard let property = scanner.next(), property.kind == .property else { return [] }
    let name = property.name.filter { $0 != "`" }
    guard role == "peer" else {
        return ["get {\n    $\(name).wrappedValue\n}", "set {\n    $\(name).wrappedValue = newValue\n}"]
    }
    let path = types.reversed().compactMap { source -> String? in
        var scanner = MemberScanner(SwiftSource(source))
        return scanner.next()?.name
    } + [name]
    var attributeScanner = MemberScanner(SwiftSource(attribute + " var _"))
    let options = attributeScanner.next()?.arguments(of: "Parameter") ?? ""
    let access = ["public", "package", "fileprivate", "private"].first { property.modifiers.contains($0) }.map { "\($0) " } ?? ""
    let type = property.type.map { ": Tips.Parameter<\($0)>" } ?? ""
    let value = property.defaultValue ?? "nil"
    return [
        "\(access)static let $\(name)\(type) = Tips.Parameter(\"\(path.joined(separator: "."))\", \(value)"
            + (options.isEmpty ? ")" : ", \(options))"),
    ]
}
