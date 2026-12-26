import Foundation

/// The margins that content is to keep from the edges of something.
public struct ContentMarginGuide {
    /// Of the window here: 16 points at its sides, none above and below. The margin counts from the window's edge, so a
    /// view that is further away has none, as on an iPhone. Sidebars, columns and sheets have no margins of their own.
    public static var container: ContentMarginGuide { ContentMarginGuide(insets: EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 16)) }
    let insets: EdgeInsets

    /// What is left of the margins for a view at `frame`.
    func margins(at frame: CGRect, in window: CGSize, edges: Edge.Set) -> EdgeInsets {
        func left(_ edge: Edge.Set, _ inset: CGFloat, _ distance: CGFloat) -> CGFloat {
            edges.contains(edge) && inset > 0 ? min(inset, max(0, inset - distance)) : 0
        }
        return EdgeInsets(
            top: left(.top, insets.top, frame.minY), leading: left(.leading, insets.leading, frame.minX),
            bottom: left(.bottom, insets.bottom, window.height - frame.maxY),
            trailing: left(.trailing, insets.trailing, window.width - frame.maxX)
        )
    }
}

public extension GeometryProxy {
    /// What a view here has to add to keep the margins. Like positions, known once the host has laid the view out.
    func contentMargins(for guide: ContentMarginGuide, edges: Edge.Set = .all) -> EdgeInsets {
        guard let source, let window = source.windowSize else { return .zero }
        let frame = frame(in: .global)
        guard source.isComplete else { return .zero }
        return guide.margins(at: frame, in: window, edges: edges)
    }
}

struct _GuidedMargins<Content: View>: View {
    nonisolated(unsafe) let content: Content
    nonisolated(unsafe) let guide: ContentMarginGuide
    let edges: Edge.Set
    @State private var frame: CGRect?
    @Environment private var window: CGSize

    nonisolated init(content: Content, guide: ContentMarginGuide, edges: Edge.Set) {
        self.content = content
        self.guide = guide
        self.edges = edges
        _frame = State(initialValue: nil)
        _window = Environment(\.sizeOfWindow)
    }

    var body: some View {
        content.padding(frame.map { guide.margins(at: $0, in: window, edges: edges) } ?? .zero)
            .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { frame = $0 }
    }
}

public extension View {
    /// Keeps the view inside the margins of `guide`. An alignment inside them has no effect yet.
    nonisolated func contentMargins(for guide: ContentMarginGuide, edges: Edge.Set = .all, alignment: Alignment? = nil) -> some View {
        if alignment != nil { _hasNoEffectYet() }
        return _GuidedMargins(content: self, guide: guide, edges: edges)
    }
}
