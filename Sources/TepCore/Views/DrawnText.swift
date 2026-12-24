/// A line of text that something draws itself, such as the labels of a chart's axis.
package struct _DrawnText: Equatable, Sendable {
    package var text: String
    package var color: Color?
    package var size: Double?
    package var isBold: Bool

    nonisolated package init(_ text: String, color: Color? = nil, size: Double? = nil, isBold: Bool = false) {
        self.text = text
        self.color = color
        self.size = size
        self.isBold = isBold
    }
}

/// The lines of text in `view`, from top to bottom. Views of the app's own and images have none.
nonisolated package func _drawnText(in view: some View) -> [_DrawnText] {
    (view as? any _DrawnTextProvider)?._drawnText ?? []
}

protocol _DrawnTextProvider {
    nonisolated var _drawnText: [_DrawnText] { get }
}

extension Text: _DrawnTextProvider {
    nonisolated var _drawnText: [_DrawnText] {
        let weight = style.weight ?? style.font?.fontWeight
        let isBold = style.isBold ?? (weight.map { [.semibold, .bold, .heavy, .black].contains($0) } ?? false)
        return [_DrawnText(content, color: style.color.map { Color($0) }, size: style.font?.pointSize, isBold: isBold)]
    }
}

extension TupleView: _DrawnTextProvider {
    nonisolated var _drawnText: [_DrawnText] {
        var lines: [_DrawnText] = []
        for child in repeat each value { lines += TepCore._drawnText(in: child) }
        return lines
    }
}

extension HStack: _DrawnTextProvider {
    nonisolated var _drawnText: [_DrawnText] {
        let parts = TepCore._drawnText(in: content)
        guard var line = parts.first else { return [] }
        line.text = parts.map(\.text).joined(separator: " ")
        return [line]
    }
}

extension ConditionalView: _DrawnTextProvider {
    nonisolated var _drawnText: [_DrawnText] {
        switch self {
        case .first(let content): TepCore._drawnText(in: content)
        case .second(let content): TepCore._drawnText(in: content)
        }
    }
}

extension OptionalView: _DrawnTextProvider {
    nonisolated var _drawnText: [_DrawnText] { content.map { TepCore._drawnText(in: $0) } ?? [] }
}
extension VStack: _DrawnTextProvider {
    nonisolated var _drawnText: [_DrawnText] { TepCore._drawnText(in: content) }
}
extension Group: _DrawnTextProvider {
    nonisolated var _drawnText: [_DrawnText] { TepCore._drawnText(in: content) }
}
extension ModifierView: _DrawnTextProvider {
    nonisolated var _drawnText: [_DrawnText] { TepCore._drawnText(in: content) }
}
extension EnvironmentModifierView: _DrawnTextProvider {
    nonisolated var _drawnText: [_DrawnText] { TepCore._drawnText(in: content) }
}
