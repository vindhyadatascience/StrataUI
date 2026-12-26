// Shapes whose corners follow the ones of a container around them, less the distance to it.

import Foundation

/// `.containerShape(_:)`: tells the shapes inside where the container is.
struct _ShapeContainer<Content: View>: View {
    nonisolated static var space: String { "tepui.containerShape" }

    nonisolated(unsafe) let content: Content
    let shape: _ContainerShape
    @State private var source: PositionSource

    nonisolated init(content: Content, shape: _ContainerShape) {
        self.content = content
        self.shape = shape
        _source = State(initialValue: PositionSource())
    }

    var body: some View {
        let source = source
        // Its size is always known.
        source.onSizeUse = {}
        return CoordinateSpaceView(
            content: content.environment(\.containerShape, shape).onGeometryChange(for: CGSize.self, of: { $0.size }) { size in
                source.size = size
                source.notifyReaders()
            },
            name: Self.space, source: source
        )
    }
}

private struct ContainerBoundsKey: EnvironmentKey { static var defaultValue: CGRect? { nil } }

extension EnvironmentValues {
    /// Where the container is, seen from the shape that is being drawn. Nil until hosts have laid both out.
    var containerBounds: CGRect? {
        get { self[ContainerBoundsKey.self] }
        set { self[ContainerBoundsKey.self] = newValue }
    }

    /// The radii that keep the corners of `rect` parallel to the container's: each is the container's, less how far the
    /// corner is from the container's edges, whichever is further. Measured on macOS 27.
    func concentricRadii(in rect: CGRect) -> RectangleCornerRadii {
        guard let shape = containerShape else { return RectangleCornerRadii() }
        let bounds = containerBounds ?? rect
        let radius = switch shape.kind {
        case "capsule", "circle": min(bounds.width, bounds.height) / 2
        default: CGFloat(shape.cornerRadius ?? 0)
        }
        let radii = shape.radii ?? RectangleCornerRadii(topLeading: radius, bottomLeading: radius, bottomTrailing: radius, topTrailing: radius)
        let left = rect.minX - bounds.minX, right = bounds.maxX - rect.maxX, top = rect.minY - bounds.minY, bottom = bounds.maxY - rect.maxY
        func less(_ radius: CGFloat, _ x: CGFloat, _ y: CGFloat) -> CGFloat { max(0, radius - max(0, x, y)) }
        return RectangleCornerRadii(
            topLeading: less(radii.topLeading, left, top), bottomLeading: less(radii.bottomLeading, left, bottom),
            bottomTrailing: less(radii.bottomTrailing, right, bottom), topTrailing: less(radii.topTrailing, right, top)
        )
    }
}

extension Shape {
    /// The outline for drawing. A shape that follows a container is drawn again when it moves in it.
    @MainActor
    func outline(following environment: EnvironmentValues) -> @MainActor (CGRect, GeometryProxy) -> Path {
        { rect, proxy in
            var environment = environment
            if environment.containerShape != nil, (self as? any _EnvironmentShape)?.followsContainer == true {
                environment.containerBounds = proxy.bounds(of: .named(_ShapeContainer<EmptyView>.space))
            }
            return outline(in: rect, environment)
        }
    }
}

public extension GeometryProxy {
    /// The radii of corners that are parallel to those of the `containerShape` around this view. Nil without one.
    var concentricCornerRadii: RectangleCornerRadii? { concentricCornerRadii(in: CGRect(origin: .zero, size: size)) }

    /// The same for a part of this view.
    func concentricCornerRadii(in frame: CGRect) -> RectangleCornerRadii? {
        guard let shape = source?.containerShape else { return nil }
        var environment = EnvironmentValues()
        environment.containerShape = shape
        environment.containerBounds = bounds(of: .named(_ShapeContainer<EmptyView>.space))
        return environment.concentricRadii(in: frame)
    }
}
