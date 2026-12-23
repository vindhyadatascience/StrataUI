// onScrollGeometryChange, from the sizes and positions that hosts report for any view.

import Foundation

private struct ScrollGeometrySinksKey: EnvironmentKey {
    static var defaultValue: [@MainActor (ScrollGeometry) -> Void] { [] }
}

extension EnvironmentValues {
    /// Who wants to know where the next `ScrollView` inside is scrolled to.
    var scrollGeometrySinks: [@MainActor (ScrollGeometry) -> Void] {
        get { self[ScrollGeometrySinksKey.self] }
        set { self[ScrollGeometrySinksKey.self] = newValue }
    }
}

/// A `ScrollView` that tells `sinks` about its geometry.
struct _TrackedScrollView<Content: View>: View {
    let scrollView: ScrollView<Content>
    let sinks: [@MainActor (ScrollGeometry) -> Void]

    @MainActor
    private final class Tracker {
        let space = UUID()
        var content: CGRect?
        var container: CGSize?
    }

    @State private var tracker = Tracker()

    var body: some View {
        let tracker = tracker, space = tracker.space
        ScrollView<GeometryChangeModifierView<Content, CGRect>>(scrollView.axes, showsIndicators: scrollView.showsIndicators) {
            GeometryChangeModifierView(content: scrollView.content, transform: { $0.frame(in: .named(space)) }) { _, frame in
                tracker.content = frame
                report()
            }
        }
        .onGeometryChange(for: CGSize.self, of: { $0.size }) { size in
            tracker.container = size
            report()
        }
        .coordinateSpace(name: space)
    }

    private func report() {
        guard let content = tracker.content, let container = tracker.container else { return }
        let geometry = ScrollGeometry(
            contentOffset: CGPoint(x: -content.minX, y: -content.minY), contentSize: content.size, containerSize: container
        )
        for sink in sinks { sink(geometry) }
    }
}

private struct ScrollGeometryChangeView<Content: View, Value: Equatable>: View {
    let content: Content
    let transform: (ScrollGeometry) -> Value
    let action: @MainActor (Value, Value) -> Void

    @MainActor
    private final class Last { var value: Value? }

    @State private var last = Last()

    var body: some View {
        let last = last, transform = transform, action = action
        content.transformEnvironment(\.scrollGeometrySinks) { sinks in
            sinks.append { geometry in
                let value = transform(geometry), old = last.value
                guard old != value else { return }
                last.value = value
                action(old ?? value, value)
            }
        }
    }
}

public extension View {
    /// Follows the first `ScrollView` in this view. A `List` doesn't tell where it is scrolled to.
    func onScrollGeometryChange<T: Equatable>(
        for type: T.Type,
        of transform: @escaping (ScrollGeometry) -> T,
        action: @escaping @MainActor (_ oldValue: T, _ newValue: T) -> Void
    ) -> some View {
        ScrollGeometryChangeView(content: self, transform: transform, action: action)
    }
}
