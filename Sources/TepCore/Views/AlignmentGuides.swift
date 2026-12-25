// alignmentGuide, and what a screen reader reads instead of a view.

import Foundation

private struct StackAlignmentKey: EnvironmentKey {
    static var defaultValue: (horizontal: HorizontalAlignment?, vertical: VerticalAlignment?) { (nil, nil) }
}

extension EnvironmentValues {
    /// How the stack around a view aligns it; nil along the stack.
    var stackAlignment: (horizontal: HorizontalAlignment?, vertical: VerticalAlignment?) {
        get { self[StackAlignmentKey.self] }
        set { self[StackAlignmentKey.self] = newValue }
    }
}

/// Builds a view on the main actor, for modifiers that are called elsewhere.
struct _DeferredView<Content: View>: View {
    nonisolated(unsafe) let make: @MainActor () -> Content

    nonisolated init(@ViewBuilder _ make: @escaping @MainActor () -> Content) { self.make = make }

    var body: some View { make() }
}

extension AlignmentGuideView: _SeveralWrapping {
    func around(_ subview: Subview) -> some View { AlignmentGuideView<Subview>(content: subview, horizontal: horizontal, vertical: vertical) }
}

/// Moves a view by what its guide differs from the usual one. The stack keeps the size it has without.
private struct AlignmentGuideView<Content: View>: View {
    let content: Content
    var horizontal: (guide: HorizontalAlignment, value: (ViewDimensions) -> CGFloat)?
    var vertical: (guide: VerticalAlignment, value: (ViewDimensions) -> CGFloat)?
    @Environment(\.stackAlignment) private var stack
    @Environment(\.alignmentTargets) private var targets
    @State private var size: CGSize?

    var body: some View {
        if let horizontal, let targets = targets.horizontal[horizontal.guide] {
            _AlignmentReporter(content: content, targets: targets, isHorizontal: true, value: horizontal.value)
        } else if let vertical, let targets = targets.vertical[vertical.guide] {
            _AlignmentReporter(content: content, targets: targets, isHorizontal: false, value: vertical.value)
        } else {
            moved
        }
    }

    private var moved: some View {
        var x: CGFloat = 0, y: CGFloat = 0
        if let size {
            let dimensions = ViewDimensions(width: Double(size.width), height: Double(size.height))
            if let horizontal, horizontal.guide == stack.horizontal { x = dimensions[horizontal.guide] - horizontal.value(dimensions) }
            if let vertical, vertical.guide == stack.vertical { y = dimensions[vertical.guide] - vertical.value(dimensions) }
        }
        return content.onGeometryChange(for: CGSize.self, of: { $0.size }) { size = $0 }.offset(x: x, y: y)
    }
}

public extension View {
    /// Has an effect directly in a stack, overlay or background that is aligned by `g`, or anywhere inside of a stack
    /// if `g` is an alignment of the app's.
    nonisolated func alignmentGuide(_ g: HorizontalAlignment, computeValue: @escaping (ViewDimensions) -> CGFloat) -> some View {
        nonisolated(unsafe) let content = self, value = computeValue
        return _DeferredView { AlignmentGuideView(content: content, horizontal: (g, value)) }
    }

    /// Has an effect directly in a stack, overlay or background that is aligned by `g`, or anywhere inside of a stack
    /// if `g` is an alignment of the app's.
    nonisolated func alignmentGuide(_ g: VerticalAlignment, computeValue: @escaping (ViewDimensions) -> CGFloat) -> some View {
        nonisolated(unsafe) let content = self, value = computeValue
        return _DeferredView { AlignmentGuideView(content: content, vertical: (g, value)) }
    }

    /// Screen readers read `representation`, which lies unseen behind this view.
    nonisolated func accessibilityRepresentation<V: View>(@ViewBuilder representation: () -> V) -> some View {
        nonisolated(unsafe) let representation = representation(), content = self
        // Not 0: hosts leave out what is fully transparent.
        return _DeferredView {
            ZStack(alignment: .center, sizedBy: "last") {
                ZStack { representation }.opacity(0.01)
                content.accessibilityHidden(true)
            }
        }
    }

    /// Screen readers find `children`, which lie unseen behind this view, beside it.
    nonisolated func accessibilityChildren<V: View>(@ViewBuilder children: () -> V) -> some View {
        nonisolated(unsafe) let children = children(), content = self
        return _DeferredView {
            ZStack(alignment: .center, sizedBy: "last") {
                ZStack { children }.opacity(0.01)
                content
            }
        }
    }
}
