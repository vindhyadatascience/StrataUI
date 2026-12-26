// Shapes that a native box with a border and round corners can't show are drawn on a canvas, from
// their outline at the size that they were laid out at.

import Foundation

/// The outline of a shape and how to paint it.
struct _ShapeDrawing {
    var path: @MainActor (CGRect, GeometryProxy) -> Path
    var fill: ColorValue?
    /// Instead of `fill`.
    var paint: _ShapePaint?
    var eoFill = false
    var stroke: ColorValue?
    /// Instead of `stroke`.
    var strokePaint: _ShapePaint?
    var lineWidth = 0.0
    var dash: [Double] = []
    var ends: StrokeEnds?

    @MainActor
    func reconcile(
        into node: ViewNode, reconciler: Reconciler, environment: EnvironmentValues, modifiers: ModifierContext
    ) {
        var environment = environment
        if modifiers.allowsHitTesting == false { environment.inheritedStyles.allowsHitTesting = false }
        GeometryReader { proxy in
            let (commands, outside) = commands(in: proxy)
            if outside == EdgeInsets() {
                _CommandsView(commands: commands).frame(width: proxy.size.width, height: proxy.size.height)
            } else {
                // A canvas clips at its edges, so it is as large as what it shows.
                _CommandsView(commands: [.translate(x: Double(outside.leading), y: Double(outside.top))] + commands)
                    .frame(
                        width: proxy.size.width + outside.leading + outside.trailing,
                        height: proxy.size.height + outside.top + outside.bottom
                    )
                    .offset(x: -outside.leading, y: -outside.top)
            }
        }
        ._reconcile(into: node, reconciler: reconciler, environment: environment, modifiers: modifiers)
    }

    /// The commands, and how far the outline is outside of the frame.
    @MainActor
    private func commands(in proxy: GeometryProxy) -> ([CanvasDrawCommand], EdgeInsets) {
        let size = proxy.size
        guard size.width > 0, size.height > 0 else { return ([], EdgeInsets()) }
        let hasStroke = stroke != nil || strokePaint != nil
        // The line of an outline along the frame lies inside of it. (Apple's is half outside.)
        let edge = hasStroke ? min(lineWidth, Double(size.width), Double(size.height)) / 2 : 0
        let bounds = CGRect(x: edge, y: edge, width: Double(size.width) - 2 * edge, height: Double(size.height) - 2 * edge)
        let path = path(bounds, proxy), outline = path.elements
        guard !outline.isEmpty else { return ([], EdgeInsets()) }
        var result: [CanvasDrawCommand] = []
        if let paint {
            result += paint.commands(outline, placed: paint.placed(in: size), eoFill: eoFill)
        } else if let fill, fill.opacity > 0 {
            result += CanvasDrawCommand.painting(outline, with: .color(fill), eoFill: eoFill)
        }
        if hasStroke, lineWidth > 0 {
            let paint = strokePaint ?? _ShapePaint(color: stroke ?? .primary)
            result += paint.commands(outline, placed: paint.placed(in: size), stroke: CanvasStroke(lineWidth: lineWidth, dash: dash, ends: ends))
        }
        let box = path.boundingRect.insetBy(dx: -CGFloat(edge), dy: -CGFloat(edge))
        func beyond(_ distance: CGFloat, _ reach: KeyPath<EdgeInsets, CGFloat>) -> CGFloat {
            let all = distance + max(paint?.reach[keyPath: reach] ?? 0, hasStroke ? strokePaint?.reach[keyPath: reach] ?? 0 : 0)
            return all > 0.5 ? all.rounded(.up) : 0
        }
        return (result, EdgeInsets(
            top: beyond(-box.minY, \.top), leading: beyond(-box.minX, \.leading),
            bottom: beyond(box.maxY - size.height, \.bottom), trailing: beyond(box.maxX - size.width, \.trailing)
        ))
    }
}

extension CanvasDrawCommand {
    var needsPlace: Bool {
        switch self {
        case .fill(_, let color), .stroke(_, let color, _, _, _), .drawText(_, _, let color, _, _, _): color.needsPlace
        case .paint(_, let paint, _, _): paint.stops.contains(where: \.color.needsPlace)
        case .mesh(let mesh): mesh.colors.contains(where: \.needsPlace)
        case .styledText(let text, _, _): text.runs.contains { $0.color.needsPlace || $0.background?.needsPlace == true }
        case .layer(let layer): layer.effects?.contains { $0.color?.needsPlace == true } == true
        default: false
        }
    }

    /// Itself in the real colors.
    func resolved(tint: ColorValue?, _ scheme: ColorScheme, levels: [ColorValue] = []) -> CanvasDrawCommand {
        switch self {
        case .fill(let path, let color): .fill(path: path, color: color.resolved(tint: tint, scheme, levels: levels))
        case .stroke(let path, let color, let lineWidth, let dash, let ends):
            .stroke(path: path, color: color.resolved(tint: tint, scheme, levels: levels), lineWidth: lineWidth, dash: dash, ends: ends)
        case .drawText(let text, let at, let color, let fontSize, let anchor, let isBold):
            .drawText(text: text, at: at, color: color.resolved(tint: tint, scheme, levels: levels), fontSize: fontSize, anchor: anchor, isBold: isBold)
        case .paint(let path, var paint, let stroke, let eoFill):
            {
                for index in paint.stops.indices { paint.stops[index].color = paint.stops[index].color.resolved(tint: tint, scheme, levels: levels) }
                return .paint(path: path, paint: paint, stroke: stroke, eoFill: eoFill)
            }()
        case .layer(var layer):
            {
                layer.effects = layer.effects?.map { effect in
                    var effect = effect
                    effect.color = effect.color?.resolved(tint: tint, scheme, levels: levels)
                    return effect
                }
                return .layer(layer)
            }()
        case .mesh(var mesh):
            {
                mesh.colors = mesh.colors.map { $0.resolved(tint: tint, scheme, levels: levels) }
                return .mesh(mesh)
            }()
        case .styledText(var text, let at, let anchor):
            {
                for index in text.runs.indices {
                    text.runs[index].color = text.runs[index].color.resolved(tint: tint, scheme, levels: levels)
                    text.runs[index].background = text.runs[index].background?.resolved(tint: tint, scheme, levels: levels)
                }
                return .styledText(text, at: at, anchor: anchor)
            }()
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
        if let shape = self as? ContainerRelativeShape, shape.insetAmount != 0 { return true }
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
            let source = node.positionSource ?? PositionSource()
            node.positionSource = source
            source.spaces = environment.coordinateSpaces
            source.onChange = { [weak node] in node?.markDirty() }
            source.isBuilding = true
            props.clipPath = shape.outline(following: environment)(CGRect(origin: .zero, size: size), GeometryProxy(size: size, source: source)).elements
            source.isBuilding = false
            if source.isUsed { props.positionSources = (props.positionSources ?? []) + [source] }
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
public struct RotatedShape<Content: Shape>: Shape {
    nonisolated(unsafe) public var shape: Content
    nonisolated(unsafe) public var angle: Angle
    nonisolated(unsafe) public var anchor: UnitPoint

    nonisolated public init(shape: Content, angle: Angle, anchor: UnitPoint = .center) { (self.shape, self.angle, self.anchor) = (shape, angle, anchor) }

    nonisolated public var animatableData: AnimatablePair<Content.AnimatableData, Double> {
        get { AnimatablePair(shape.animatableData, angle.degrees) }
        set {
            shape.animatableData = newValue.first
            angle.degrees = newValue.second
        }
    }

    nonisolated public func path(in rect: CGRect) -> Path {
        let x = rect.minX + CGFloat(anchor.x) * rect.width, y = rect.minY + CGFloat(anchor.y) * rect.height
        return shape.path(in: rect).applying(
            CGAffineTransform(translationX: x, y: y).rotated(by: CGFloat(angle.radians)).translatedBy(x: -x, y: -y)
        )
    }
}

public extension Shape {
    /// The part of the outline between two fractions of its length, as for a ring that shows progress.
    nonisolated func trim(from start: CGFloat = 0, to end: CGFloat = 1) -> _TrimmedShape<Self> {
        _TrimmedShape(base: self, start: start, end: end)
    }

    nonisolated func rotation(_ angle: Angle, anchor: UnitPoint = .center) -> RotatedShape<Self> {
        RotatedShape(shape: self, angle: angle, anchor: anchor)
    }
}
