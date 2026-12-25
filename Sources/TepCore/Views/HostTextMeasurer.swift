import Foundation

/// Asks a host in another language how it lays out the texts of canvases.
@MainActor
public final class HostTextMeasurer {
    /// Answers a `CanvasText` with its layout, both as JSON. The answer counts in UTF-16.
    public var ask: ((String) -> String?)? { didSet { forget() } }
    private var layouts: [CanvasText: CanvasTextLayout] = [:]

    public init() {}

    /// For when the size of the fonts can have changed.
    public func forget() { layouts = [:] }

    private struct Answer: Decodable {
        struct Line: Decodable {
            var start: Int, end: Int
            var x: Double, baseline: Double, width: Double, ascent: Double, descent: Double
            var edges: [Double]
        }
        var width: Double, height: Double
        var isTruncated: Bool
        var lines: [Line]
    }

    public func layout(_ text: CanvasText) -> CanvasTextLayout? {
        guard let ask else { return nil }
        // The colors have no part in it.
        var key = text
        for index in key.runs.indices { (key.runs[index].color, key.runs[index].background) = (.primary, nil) }
        if let known = layouts[key] { return known }
        guard let json = try? JSONEncoder().encode(key), let answer = ask(String(decoding: json, as: UTF8.self)),
              let wire = try? JSONDecoder().decode(Answer.self, from: Data(answer.utf8)) else { return nil }
        var starts: [Int] = [], unit = 0
        for character in text.string {
            starts.append(unit)
            unit += character.utf16.count
        }
        starts.append(unit)
        let layout = CanvasTextLayout(width: wire.width, height: wire.height, lines: wire.lines.map { line in
            let first = starts.firstIndex { $0 >= line.start } ?? starts.count - 1
            let end = max(first, starts.lastIndex { $0 <= line.end } ?? first)
            return .init(
                characters: first..<end, x: line.x, baseline: line.baseline, width: line.width, ascent: line.ascent, descent: line.descent,
                edges: (first...end).map { index in
                    let place = starts[index] - line.start
                    return line.edges.indices.contains(place) ? line.edges[place] : line.x
                })
        }, isTruncated: wire.isTruncated)
        // A canvas that counts asks for new ones all the time.
        if layouts.count > 1000 { layouts = [:] }
        layouts[key] = layout
        return layout
    }
}
