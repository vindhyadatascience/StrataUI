import Foundation

/// The Markdown that a `Text` literal can have: emphasis, strikethrough, code and links, but no blocks.
/// Foundation only reads Markdown on Apple platforms. This gives the same result there and elsewhere.
enum InlineMarkdown {
    struct Run: Hashable, Sendable {
        var text: String
        var isStrong = false
        var isEmphasized = false
        var isStruckThrough = false
        var isCode = false
        var link: String?

        func hasStyle(of other: Run) -> Bool {
            isStrong == other.isStrong && isEmphasized == other.isEmphasized && isStruckThrough == other.isStruckThrough
                && isCode == other.isCode && link == other.link
        }
    }

    /// Whether there may be any Markdown in `text`. Most text has none.
    static func mayApply(to text: String) -> Bool {
        var previous: UInt8 = 0
        for byte in text.utf8 {
            switch byte {
            case UInt8(ascii: "*"), UInt8(ascii: "_"), UInt8(ascii: "~"), UInt8(ascii: "`"), UInt8(ascii: "["),
                 UInt8(ascii: "<"), UInt8(ascii: "\\"), UInt8(ascii: "&"), UInt8(ascii: "@"):
                return true
            case UInt8(ascii: "/") where previous == UInt8(ascii: "/"): return true
            case UInt8(ascii: ".") where previous == UInt8(ascii: "w"): return true
            default: previous = byte
            }
        }
        return false
    }

    static func runs(in text: String) -> [Run] {
        var reader = Reader(text)
        return reader.read()
    }

    private struct Item {
        var run: Run
        /// For `*`, `_` and `~`: how many are left, as they may or may not turn out to be emphasis.
        var delimiter: Character?
        var count = 0
        var length = 0
        var opens = false
        var closes = false
        /// For `[` and `![`.
        var isBracket = false
        var isImage = false
        var isActive = true
    }

    private struct Reader {
        let characters: [Character]
        var position = 0
        var items: [Item] = []
        var plain = ""

        init(_ text: String) { characters = Array(text) }

        func character(_ index: Int) -> Character? { characters.indices.contains(index) ? characters[index] : nil }

        mutating func flush() {
            guard !plain.isEmpty else { return }
            items.append(Item(run: Run(text: plain)))
            plain = ""
        }

        mutating func read() -> [Run] {
            while let next = character(position) {
                switch next {
                case "\\":
                    if let escaped = character(position + 1), escaped.isASCIIPunctuation {
                        plain.append(escaped)
                        position += 2
                    } else if character(position + 1)?.isNewline == true {
                        position += 1
                    } else {
                        plain.append(next)
                        position += 1
                    }
                case "`": readCode()
                case "*", "_", "~": readDelimiters(next)
                case "[": readBracket(isImage: false)
                case "!" where character(position + 1) == "[": readBracket(isImage: true)
                case "]": closeBracket()
                case "<":
                    if !readAngleLink() { take() }
                case "&":
                    if !readEntity() { take() }
                case "h", "H", "w", "W":
                    if !readBareLink() { take() }
                default: take()
                }
            }
            flush()
            applyEmphasis(from: 0)
            return merged(findingAddresses(in: finished()))
        }

        mutating func take() {
            plain.append(characters[position])
            position += 1
        }

        // MARK: Code

        mutating func readCode() {
            var count = 0
            while character(position + count) == "`" { count += 1 }
            var end = position + count
            while end < characters.count {
                guard characters[end] == "`" else { end += 1; continue }
                var closing = 0
                while character(end + closing) == "`" { closing += 1 }
                if closing == count {
                    var code = characters[(position + count)..<end].map { $0.isNewline ? " " : $0 }
                    if code.count > 1, code.first == " ", code.last == " ", code.contains(where: { $0 != " " }) {
                        code = Array(code.dropFirst().dropLast())
                    }
                    flush()
                    items.append(Item(run: Run(text: String(code), isCode: true)))
                    position = end + closing
                    return
                }
                end += closing
            }
            plain += String(repeating: "`", count: count)
            position += count
        }

        // MARK: Emphasis

        mutating func readDelimiters(_ delimiter: Character) {
            var count = 0
            while character(position + count) == delimiter { count += 1 }
            var before = character(position - 1), after = character(position + count)
            if delimiter != "~" {
                // Strikethrough around emphasis is not next to it.
                var index = position - 1
                while before == "~" { index -= 1; before = character(index) }
                index = position + count
                while after == "~" { index += 1; after = character(index) }
            }
            let spaceBefore = before?.isWhitespace ?? true, spaceAfter = after?.isWhitespace ?? true
            let markBefore = before?.isMark ?? false, markAfter = after?.isMark ?? false
            let isLeft = !spaceAfter && (!markAfter || spaceBefore || markBefore)
            let isRight = !spaceBefore && (!markBefore || spaceAfter || markAfter)
            flush()
            var item = Item(run: Run(text: ""), delimiter: delimiter, count: count, length: count)
            if delimiter == "_" {
                item.opens = isLeft && (!isRight || markBefore)
                item.closes = isRight && (!isLeft || markAfter)
            } else {
                item.opens = isLeft
                item.closes = isRight
            }
            if delimiter == "~", count > 2 {
                item.opens = false
                item.closes = false
            }
            items.append(item)
            position += count
        }

        /// Pairs what opens and closes emphasis among the items from `start` on, as CommonMark says.
        mutating func applyEmphasis(from start: Int) {
            var closer = start
            while closer < items.count {
                guard let delimiter = items[closer].delimiter, items[closer].closes, items[closer].count > 0 else {
                    closer += 1
                    continue
                }
                var opener = closer - 1
                while opener >= start, !matches(opener, closer, delimiter) { opener -= 1 }
                guard opener >= start else {
                    closer += 1
                    continue
                }
                let used = delimiter == "~" ? items[closer].count : items[opener].count >= 2 && items[closer].count >= 2 ? 2 : 1
                for index in (opener + 1)..<closer {
                    if delimiter == "~" {
                        items[index].run.isStruckThrough = true
                    } else if used == 2 {
                        items[index].run.isStrong = true
                    } else {
                        items[index].run.isEmphasized = true
                    }
                    // What is between the two can only pair up with each other.
                    items[index].opens = false
                    items[index].closes = false
                }
                items[opener].count -= used
                items[closer].count -= used
                if items[closer].count == 0 { closer += 1 }
            }
            for index in items.indices.dropFirst(start) {
                items[index].opens = false
                items[index].closes = false
            }
        }

        private func matches(_ opener: Int, _ closer: Int, _ delimiter: Character) -> Bool {
            let open = items[opener], close = items[closer]
            guard open.delimiter == delimiter, open.opens, open.count > 0 else { return false }
            if delimiter == "~" { return open.count == close.count }
            if open.closes || close.opens, (open.length + close.length) % 3 == 0 {
                return open.length % 3 == 0 && close.length % 3 == 0
            }
            return true
        }

        // MARK: Links

        mutating func readBracket(isImage: Bool) {
            flush()
            items.append(Item(run: Run(text: isImage ? "![" : "["), isBracket: true, isImage: isImage))
            position += isImage ? 2 : 1
        }

        mutating func closeBracket() {
            flush()
            guard let start = items.lastIndex(where: \.isBracket) else { return take() }
            guard items[start].isActive, let (destination, end) = destination(at: position + 1) else {
                items[start].isBracket = false
                return take()
            }
            let isImage = items[start].isImage
            applyEmphasis(from: start + 1)
            for index in items.indices.dropFirst(start + 1) where !isImage { items[index].run.link = destination }
            items.remove(at: start)
            // There are no links in links.
            if !isImage {
                for index in items.indices where items[index].isBracket && !items[index].isImage { items[index].isActive = false }
            }
            position = end
        }

        /// Reads `(https://example.com "a title")`.
        private func destination(at start: Int) -> (String, end: Int)? {
            guard character(start) == "(" else { return nil }
            var index = start + 1
            func skipSpace() { while let next = character(index), next.isWhitespace { index += 1 } }
            skipSpace()
            var destination = ""
            if character(index) == "<" {
                index += 1
                while let next = character(index), next != ">" {
                    if next.isNewline || next == "<" { return nil }
                    if next == "\\", let escaped = character(index + 1), escaped.isASCIIPunctuation { index += 1 }
                    destination.append(characters[index])
                    index += 1
                }
                guard character(index) == ">" else { return nil }
                index += 1
            } else {
                var depth = 0
                while let next = character(index), !next.isWhitespace {
                    if next == "\\", let escaped = character(index + 1), escaped.isASCIIPunctuation {
                        destination.append(escaped)
                        index += 2
                        continue
                    }
                    if next == "(" { depth += 1 }
                    if next == ")" {
                        if depth == 0 { break }
                        depth -= 1
                    }
                    destination.append(next)
                    index += 1
                }
                if depth != 0 { return nil }
            }
            let afterDestination = index
            skipSpace()
            if index > afterDestination, let quote = character(index), quote == "\"" || quote == "'" || quote == "(" {
                let closing: Character = quote == "(" ? ")" : quote
                index += 1
                while let next = character(index), next != closing { index += next == "\\" ? 2 : 1 }
                guard character(index) == closing else { return nil }
                index += 1
                skipSpace()
            }
            guard character(index) == ")" else { return nil }
            return (destination, index + 1)
        }

        /// Reads `<https://example.com>` and `<me@example.com>`.
        mutating func readAngleLink() -> Bool {
            guard let end = characters[position...].firstIndex(of: ">") else { return false }
            let inside = String(characters[(position + 1)..<end])
            guard !inside.contains(where: { $0.isWhitespace || $0 == "<" }) else { return false }
            let isAddress = Self.isAddress(inside)
            guard isAddress || inside.wholeMatch(of: #/[A-Za-z][A-Za-z0-9+.\-]{1,31}:.*/#) != nil else { return false }
            flush()
            items.append(Item(run: Run(text: inside, link: isAddress ? "mailto:" + inside : inside)))
            position = end + 1
            return true
        }

        /// Reads `https://example.com` and `www.example.com` in the middle of a text.
        mutating func readBareLink() -> Bool {
            guard !items.contains(where: \.isBracket) else { return false }
            if let before = character(position - 1), !before.isWhitespace, !"*_~(".contains(before) { return false }
            var end = position
            while let next = character(end), !next.isWhitespace, next != "<" { end += 1 }
            var link = characters[position..<end]
            let lowercased = String(link).lowercased()
            let hasScheme = lowercased.hasPrefix("http://") || lowercased.hasPrefix("https://")
            guard hasScheme || lowercased.hasPrefix("www.") else { return false }
            let host = String(link.dropLast()).drop { hasScheme && $0 != "/" }.drop { $0 == "/" }
                .prefix { $0.isLetter || $0.isNumber || "-_.".contains($0) || !$0.isASCII }
            guard host.contains("."), !host.hasPrefix("."), !host.split(separator: ".").suffix(2).contains(where: { $0.contains("_") })
            else { return false }
            // The punctuation around a link isn't of it.
            while let last = link.last {
                if last == ";", let entity = link.lastIndex(of: "&"), link[(entity + 1)...].dropLast().allSatisfy({ $0.isLetter }) {
                    link = link[..<entity]
                    continue
                }
                if last == ")" {
                    guard link.count(where: { $0 == ")" }) > link.count(where: { $0 == "(" }) else { break }
                } else if !"?!.,:*_~'\"".contains(last) {
                    break
                }
                link = link.dropLast()
            }
            let text = String(link)
            flush()
            // What can't be in a link makes it plain text.
            let isLink = !text.contains { "\"[]\\<>{}|^`".contains($0) }
            items.append(Item(run: Run(text: text, link: !isLink ? nil : hasScheme ? text : "http://" + text)))
            position += link.count
            return true
        }

        private static func isAddress(_ text: String) -> Bool {
            text.wholeMatch(of: #/[A-Za-z0-9.!#$%&'*+/=?^_`{|}~\-]+@[A-Za-z0-9\-]+(\.[A-Za-z0-9\-]+)*/#) != nil
        }

        // MARK: Entities

        mutating func readEntity() -> Bool {
            guard let end = characters[position...].prefix(12).firstIndex(of: ";") else { return false }
            let name = String(characters[(position + 1)..<end])
            let text: String
            if name.hasPrefix("#") {
                let digits = name.dropFirst()
                let code = digits.first == "x" || digits.first == "X" ? UInt32(digits.dropFirst(), radix: 16) : UInt32(digits)
                guard let code, let scalar = Unicode.Scalar(code) else { return false }
                text = String(Character(scalar))
            } else {
                guard let known = Self.entities[name] else { return false }
                text = known
            }
            plain += text
            position = end + 1
            return true
        }

        private static let entities = [
            "amp": "&", "lt": "<", "gt": ">", "quot": "\"", "apos": "'", "nbsp": "\u{A0}", "copy": "©", "reg": "®",
            "trade": "™", "hellip": "…", "ndash": "–", "mdash": "—", "lsquo": "‘", "rsquo": "’", "ldquo": "“",
            "rdquo": "”", "laquo": "«", "raquo": "»", "bull": "•", "middot": "·", "times": "×", "divide": "÷", "deg": "°",
            "euro": "€", "pound": "£", "yen": "¥", "cent": "¢", "larr": "←", "rarr": "→", "uarr": "↑", "darr": "↓",
        ]

        // MARK: The result

        private func finished() -> [Run] {
            items.compactMap { item in
                var run = item.run
                if let delimiter = item.delimiter { run.text = String(repeating: delimiter, count: item.count) }
                return run.text.isEmpty ? nil : run
            }
        }

        private func merged(_ runs: [Run]) -> [Run] {
            var result: [Run] = []
            for run in runs {
                if let last = result.last, last.hasStyle(of: run) {
                    result[result.count - 1].text += run.text
                } else {
                    result.append(run)
                }
            }
            return result
        }

        /// Makes links of e-mail addresses.
        private func findingAddresses(in runs: [Run]) -> [Run] {
            merged(runs).flatMap { run -> [Run] in
                guard run.link == nil, !run.isCode, run.text.contains("@") else { return [run] }
                var pieces: [Run] = []
                var rest = run.text[...]
                while let match = rest.firstMatch(of: #/[A-Za-z0-9.+_\-]+@[A-Za-z0-9_\-]+(\.[A-Za-z0-9][A-Za-z0-9_\-]*)+/#) {
                    var piece = run
                    piece.text = String(rest[..<match.range.lowerBound])
                    if !piece.text.isEmpty { pieces.append(piece) }
                    piece.text = String(match.output.0)
                    if let last = piece.text.last, last != "-", last != "_" { piece.link = "mailto:" + piece.text }
                    pieces.append(piece)
                    rest = rest[match.range.upperBound...]
                }
                var last = run
                last.text = String(rest)
                return last.text.isEmpty ? pieces : pieces + [last]
            }
        }
    }
}

private extension Character {
    var isASCIIPunctuation: Bool {
        guard let value = asciiValue else { return false }
        return (33...47).contains(value) || (58...64).contains(value) || (91...96).contains(value) || (123...126).contains(value)
    }

    /// Punctuation, for what is next to emphasis.
    var isMark: Bool { isASCIIPunctuation || isPunctuation }
}
