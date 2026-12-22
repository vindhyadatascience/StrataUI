/// `#Predicate`, for Foundation's macro: see Sources/TepSwiftData/PredicateText.swift.
///
/// `a.localizedStandardContains(b)` becomes `a._tepSearched.contains(b)`.
/// Strings and comments stay as they are.
func expandTextPredicateMacro(source: String) -> String {
    let search = ".localizedStandardContains("
    let text = Array(source)
    var output: [Character] = []
    var i = 0

    func starts(_ word: String, at index: Int) -> Bool {
        index + word.count <= text.count && zip(word, text[index...]).allSatisfy { $0 == $1 }
    }
    func copy(until end: String) {
        while i < text.count, !starts(end, at: i) {
            if text[i] == "\\", end.hasPrefix("\""), i + 1 < text.count {
                output.append(text[i])
                i += 1
            }
            output.append(text[i])
            i += 1
        }
        output += text[i..<min(i + end.count, text.count)]
        i = min(i + end.count, text.count)
    }

    while i < text.count {
        if starts("//", at: i) {
            // Not until "\n": with Windows line ends, "\r\n" is one character.
            while i < text.count, !text[i].isNewline {
                output.append(text[i])
                i += 1
            }
        } else if starts("/*", at: i) {
            copy(until: "*/")
        } else if text[i] == "\"" {
            let quote = starts("\"\"\"", at: i) ? "\"\"\"" : "\""
            output += Array(quote)
            i += quote.count
            copy(until: quote)
        } else if starts(search, at: i) {
            output += Array("._tepSearched.contains(")
            i += search.count
        } else {
            output.append(text[i])
            i += 1
        }
    }
    let name = "#Predicate"
    let result = String(output)
    guard result.hasPrefix(name) else { return result }
    return "#_TepFoundationPredicate" + result.dropFirst(name.count)
}
