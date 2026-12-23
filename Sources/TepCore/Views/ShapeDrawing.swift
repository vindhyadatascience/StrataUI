// Shapes that a native box with a border and round corners can't show are drawn on a canvas, from
// their outline at the size that they were laid out at.

import Foundation

/// The outline of a shape and how to paint it.
struct _ShapeDrawing {
    var path: @MainActor (CGRect) -> Path
    var fill: ColorValue?
    var stops: [GradientStop] = []
    var start: UnitPoint = .top
    var end: UnitPoint = .bottom
    /// For a radial gradient, from `start`.
    var radii: ClosedRange<Double>?
    var stroke: ColorValue?
    var lineWidth = 0.0
    var dash: [Double] = []
    var ends: StrokeEnds?

    @MainActor
    func reconcile(
        into node: ViewNode, reconciler: Reconciler, environment: EnvironmentValues, modifiers: ModifierContext
    ) {
        GeometryReader { proxy in
            _CommandsView(commands: commands(in: proxy.size)).frame(width: proxy.size.width, height: proxy.size.height)
        }
        ._reconcile(into: node, reconciler: reconciler, environment: environment, modifiers: modifiers)
    }

    @MainActor
    private func commands(in size: CGSize) -> [CanvasDrawCommand] {
        guard size.width > 0, size.height > 0 else { return [] }
        // A canvas can't draw outside of itself, so a line lies inside the frame. (Apple's is half outside.)
        let edge = stroke == nil ? 0 : min(lineWidth, Double(size.width), Double(size.height)) / 2
        let bounds = CGRect(x: edge, y: edge, width: Double(size.width) - 2 * edge, height: Double(size.height) - 2 * edge)
        let outline = path(bounds).elements
        guard !outline.isEmpty else { return [] }
        func place(_ point: UnitPoint) -> LayoutPoint {
            LayoutPoint(x: point.x * Double(size.width), y: point.y * Double(size.height))
        }
        var result: [CanvasDrawCommand] = []
        if stops.count >= 2, let radii {
            result.append(.fillRadialGradient(
                path: outline, stops: stops, center: place(start), startRadius: radii.lowerBound, endRadius: radii.upperBound
            ))
        } else if stops.count >= 2 {
            result.append(.fillLinearGradient(path: outline, stops: stops, start: place(start), end: place(end)))
        } else if let fill, fill.opacity > 0 {
            result.append(.fill(path: outline, color: fill))
        }
        if let stroke, lineWidth > 0 {
            result.append(.stroke(path: outline, color: stroke, lineWidth: lineWidth, dash: dash, ends: ends))
        }
        return result
    }
}

extension CanvasDrawCommand {
    var usesTint: Bool {
        switch self {
        case .fill(_, let color), .stroke(_, let color, _, _, _), .drawText(_, _, let color, _, _, _): color.isTint
        default: false
        }
    }

    /// Itself in the real colors.
    func tinted(_ tint: ColorValue?) -> CanvasDrawCommand {
        switch self {
        case .fill(let path, let color): .fill(path: path, color: color.tinted(tint))
        case .stroke(let path, let color, let lineWidth, let dash, let ends):
            .stroke(path: path, color: color.tinted(tint), lineWidth: lineWidth, dash: dash, ends: ends)
        case .drawText(let text, let at, let color, let fontSize, let anchor, let isBold):
            .drawText(text: text, at: at, color: color.tinted(tint), fontSize: fontSize, anchor: anchor, isBold: isBold)
        default: self
        }
    }
}

/// A canvas with what to draw on it.
struct _CommandsView: _BuiltinView {
    typealias Body = Never
    var body: Never { fatalError() }
    let commands: [CanvasDrawCommand]
    var opaque: Bool?

    func _reconcile(
        into node: ViewNode, reconciler: Reconciler, environment: EnvironmentValues, modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.isOn = opaque
        props.canvasCommands = commands
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(on: node, descriptor: WidgetDescriptor(kind: .canvas, properties: props))
    }
}

extension Shape {
    /// Whether no native box looks like this shape in a frame like this.
    nonisolated func isDrawn(in frame: FrameConstraints?) -> Bool {
        if self is Path { return false } // It has a place and size of its own.
        if shapeKind == "custom" || self is UnevenRoundedRectangle { return true }
        // Native circles are round boxes, which are pills unless they are square.
        guard shapeKind == "circle", let width = frame?.width, let height = frame?.height else { return false }
        return width != height
    }
}

/// `.clipShape`: a native box clips to round corners; other outlines are sent at the size that the
/// view was laid out at.
public struct _ClipShapeView<Content: View, S: Shape>: _BuiltinView, Animatable {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated(unsafe) let content: Content
    nonisolated(unsafe) var shape: S

    nonisolated public var animatableData: S.AnimatableData {
        get { shape.animatableData }
        set { shape.animatableData = newValue }
    }

    func _reconcile(
        into node: ViewNode, reconciler: Reconciler, environment: EnvironmentValues, modifiers: ModifierContext
    ) {
        let kind = shape.shapeKind
        let isPath = shape is Path || shape.isDrawn(in: nil) || (kind == "circle" && !reconciler.backend.clipsToCircles)
        if isPath {
            ModifierView(content: _PathClipView(content: content, shape: shape)) { $0.clipShapeKind = "custom" }
                ._reconcile(into: node, reconciler: reconciler, environment: environment, modifiers: modifiers)
        } else {
            ModifierView(content: content) {
                $0.cornerRadius = shape.shapeCornerRadius
                if ["circle", "ellipse"].contains(kind) { $0.clipShapeKind = kind }
            }
            ._reconcile(into: node, reconciler: reconciler, environment: environment, modifiers: modifiers)
        }
    }
}

/// A group that reports its size and draws its view inside an outline of that size.
struct _PathClipView<Content: View, S: Shape>: _BuiltinView {
    typealias Body = Never
    var body: Never { fatalError() }

    nonisolated(unsafe) let content: Content
    nonisolated(unsafe) let shape: S

    func _reconcile(
        into node: ViewNode, reconciler: Reconciler, environment: EnvironmentValues, modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.gestureKind = "geometry"
        var own = modifiers
        own.clipShapeKind = nil
        own.applying(to: &props, environment: environment)
        // For hosts that don't clip to paths.
        props.cornerRadius = shape.shapeCornerRadius
        if let size = node.laidOutSize {
            props.clipPath = shape.path(in: CGRect(x: 0, y: 0, width: size.width, height: size.height)).elements
        }
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .group, properties: props),
            geometryChanged: { [weak node] size in
                guard let node, node.laidOutSize != size else { return }
                node.laidOutSize = size
                node.markDirty()
            }
        )
        let childID = node.identity.appending(.slot(0))
        let child = reconciler.reconcile(
            view: content,
            existing: node.childrenByIdentity[childID],
            identity: childID,
            environment: environment,
            modifiers: ModifierContext(),
            parent: node
        )
        reconciler.attachChildren([child], to: node)

        node.reevaluateSelf = { [weak reconciler, weak node] in
            guard let reconciler, let node else { return }
            self._reconcile(into: node, reconciler: reconciler, environment: node.environment, modifiers: modifiers)
            reconciler.propagateChildAttachmentUpward(from: node)
        }
    }
}

/// Part of a shape's outline.
public struct _TrimmedShape<Base: Shape>: Shape {
    nonisolated(unsafe) var base: Base
    nonisolated(unsafe) var start: CGFloat
    nonisolated(unsafe) var end: CGFloat

    nonisolated public var animatableData: AnimatablePair<Base.AnimatableData, AnimatablePair<CGFloat, CGFloat>> {
        get { AnimatablePair(base.animatableData, AnimatablePair(start, end)) }
        set {
            base.animatableData = newValue.first
            (start, end) = (newValue.second.first, newValue.second.second)
        }
    }

    nonisolated public func path(in rect: CGRect) -> Path { base.path(in: rect).trimmedPath(from: start, to: end) }
}

/// A shape's outline, turned.
public struct _TurnedShape<Base: Shape>: Shape {
    nonisolated(unsafe) var base: Base
    nonisolated(unsafe) var angle: Angle
    let anchor: UnitPoint

    nonisolated public var animatableData: AnimatablePair<Base.AnimatableData, Double> {
        get { AnimatablePair(base.animatableData, angle.degrees) }
        set {
            base.animatableData = newValue.first
            angle.degrees = newValue.second
        }
    }

    nonisolated public func path(in rect: CGRect) -> Path {
        let x = rect.minX + CGFloat(anchor.x) * rect.width, y = rect.minY + CGFloat(anchor.y) * rect.height
        return base.path(in: rect).applying(
            CGAffineTransform(translationX: x, y: y).rotated(by: CGFloat(angle.radians)).translatedBy(x: -x, y: -y)
        )
    }
}

public extension Shape {
    /// The part of the outline between two fractions of its length, as for a ring that shows progress.
    nonisolated func trim(from start: CGFloat = 0, to end: CGFloat = 1) -> _TrimmedShape<Self> {
        _TrimmedShape(base: self, start: start, end: end)
    }

    nonisolated func rotation(_ angle: Angle, anchor: UnitPoint = .center) -> _TurnedShape<Self> {
        _TurnedShape(base: self, angle: angle, anchor: anchor)
    }
}
