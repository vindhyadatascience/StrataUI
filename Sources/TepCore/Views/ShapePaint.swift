// Gradients as the fill or the outline of a shape.

import Foundation

/// A gradient at its place in a canvas.
public struct CanvasPaint: Equatable, Hashable, Sendable, Codable {
    public enum Kind: String, Equatable, Hashable, Sendable, Codable {
        /// Only the first stop.
        case color
        /// From `start` to `end`.
        case linear
        /// Around `start`, out to `radius`.
        case radial
        /// Around `start`, clockwise from `angle` in radians. The stops go all the way around.
        case angular
    }

    public var kind: Kind
    public var stops: [GradientStop]
    public var start = LayoutPoint(x: 0, y: 0)
    public var end = LayoutPoint(x: 0, y: 0)
    public var radius = 0.0
    /// The height of a radial gradient as a part of its width.
    public var yScale = 1.0
    public var angle = 0.0

    nonisolated init(kind: Kind, stops: [GradientStop]) { (self.kind, self.stops) = (kind, stops) }

    nonisolated static func color(_ color: ColorValue) -> CanvasPaint { CanvasPaint(kind: .color, stops: [GradientStop(color: color, location: 0)]) }

    nonisolated static func linear(_ stops: [GradientStop], from start: LayoutPoint, to end: LayoutPoint) -> CanvasPaint {
        var paint = CanvasPaint(kind: .linear, stops: stops)
        (paint.start, paint.end) = (start, end)
        return paint
    }

    /// The hosts start at the center, so the stops begin where the inner radius is.
    nonisolated static func radial(_ stops: [GradientStop], center: LayoutPoint, from inner: Double, to outer: Double, yScale: Double = 1) -> CanvasPaint {
        let radius = max(inner, outer, 0.001)
        let moved = stops.map { GradientStop(color: $0.color, location: min(max((inner + $0.location * (outer - inner)) / radius, 0), 1)) }
        var paint = CanvasPaint(kind: .radial, stops: inner > outer ? moved.reversed() : moved)
        (paint.start, paint.radius, paint.yScale) = (center, radius, yScale)
        return paint
    }

    /// What a sweep leaves out is half in its last color and half in its first, as Apple does it.
    nonisolated static func angular(_ stops: [GradientStop], center: LayoutPoint, from start: Angle, to end: Angle) -> CanvasPaint {
        let part = min(abs(end.radians - start.radians) / (2 * .pi), 1)
        let turnsRight = end.radians >= start.radians
        let ordered = turnsRight ? stops : stops.reversed().map { GradientStop(color: $0.color, location: 1 - $0.location) }
        var around = ordered.map { GradientStop(color: $0.color, location: $0.location * part) }
        if part < 0.9999, let first = ordered.first, let last = ordered.last {
            let middle = (1 + part) / 2
            around += [
                GradientStop(color: last.color, location: middle), GradientStop(color: first.color, location: middle),
                GradientStop(color: first.color, location: 1),
            ]
        }
        var paint = CanvasPaint(kind: .angular, stops: around)
        (paint.start, paint.angle) = (center, min(start.radians, end.radians))
        return paint
    }

    nonisolated func opacity(_ opacity: Double) -> CanvasPaint {
        guard opacity != 1 else { return self }
        var paint = self
        for index in paint.stops.indices { paint.stops[index].color.opacity *= opacity }
        return paint
    }

    /// The same with its stops again and again, as far as the frame goes.
    nonisolated func repeated(over frame: CGRect, turnsBack: Bool) -> CanvasPaint {
        guard stops.count > 1, kind == .linear || kind == .radial else { return self }
        let dx = end.x - start.x, dy = end.y - start.y
        let length = kind == .linear ? (dx * dx + dy * dy).squareRoot() : radius
        guard length > 0 else { return self }
        let corners = [(frame.minX, frame.minY), (frame.maxX, frame.minY), (frame.minX, frame.maxY), (frame.maxX, frame.maxY)].map { corner -> Double in
            let x = Double(corner.0) - start.x, y = Double(corner.1) - start.y
            return kind == .linear ? (x * dx + y * dy) / (length * length) : (x * x + y * y).squareRoot() / length
        }
        let first = kind == .linear ? max(-32, min(0, corners.min()!.rounded(.down))) : 0
        let last = min(32, max(1, corners.max()!.rounded(.up)))
        var paint = self
        paint.stops = (Int(first)..<Int(last)).flatMap { round -> [GradientStop] in
            let isBack = turnsBack && round % 2 != 0
            return (isBack ? stops.reversed() : stops).map { stop in
                GradientStop(color: stop.color, location: (Double(round) + (isBack ? 1 - stop.location : stop.location) - first) / (last - first))
            }
        }
        if kind == .linear {
            paint.start = LayoutPoint(x: start.x + dx * first, y: start.y + dy * first)
            paint.end = LayoutPoint(x: start.x + dx * last, y: start.y + dy * last)
        } else {
            paint.radius = radius * last
        }
        return paint
    }

    nonisolated func color(at location: Double) -> ColorValue {
        guard let first = stops.first, let last = stops.last else { return .primary }
        guard location > first.location else { return first.color }
        for (a, b) in zip(stops, stops.dropFirst()) where location <= b.location {
            let part = b.location > a.location ? (location - a.location) / (b.location - a.location) : 1
            func mix(_ x: Double, _ y: Double) -> Double { x + (y - x) * part }
            return .mixing(a.color, b.color) { a, b in
                .rgba(red: mix(a.red, b.red), green: mix(a.green, b.green), blue: mix(a.blue, b.blue), opacity: mix(a.opacity, b.opacity))
            }
        }
        return last.color
    }
}

public struct CanvasStroke: Equatable, Hashable, Sendable, Codable {
    public var lineWidth: Double
    public var dash: [Double]
    public var ends: StrokeEnds?

    nonisolated public init(lineWidth: Double, dash: [Double] = [], ends: StrokeEnds? = nil) { (self.lineWidth, self.dash, self.ends) = (lineWidth, dash, ends) }
}

extension CanvasDrawCommand {
    /// The oldest command that says it: `paint` only where there is no other.
    nonisolated static func painting(_ path: [Path.Command], with paint: CanvasPaint, stroke: CanvasStroke? = nil, eoFill: Bool = false) -> [CanvasDrawCommand] {
        if let stroke {
            if paint.kind == .color { return [.stroke(path: path, color: paint.color(at: 0), lineWidth: stroke.lineWidth, dash: stroke.dash, ends: stroke.ends)] }
        } else if !eoFill {
            switch paint.kind {
            case .color: return [.fill(path: path, color: paint.color(at: 0))]
            case .linear: return [.fillLinearGradient(path: path, stops: paint.stops, start: paint.start, end: paint.end)]
            case .radial where paint.yScale == 1:
                return [.fillRadialGradient(path: path, stops: paint.stops, center: paint.start, startRadius: 0, endRadius: paint.radius)]
            default: break
            }
        }
        return [.paint(path: path, paint: paint, stroke: stroke, eoFill: eoFill ? true : nil)]
    }
}

/// A gradient over a text or a symbol, whose size only the host knows.
public struct ForegroundPaint: Equatable, Hashable, Sendable, Codable {
    /// `start` and `end` are parts of the size. The radius is in points.
    public var paint: CanvasPaint
    /// The radius is a part of the width, and across it is one of the height.
    public var isElliptical: Bool

    init?(_ style: _ShapePaint?) {
        guard let style, style.stops.count > 1 else { return nil }
        paint = style.placed(in: CGSize(width: 1, height: 1))
        isElliptical = style.kind == .elliptical
    }

    public func placed(in size: CGSize) -> CanvasPaint {
        let width = Double(size.width), height = Double(size.height)
        var placed = paint
        placed.start = LayoutPoint(x: paint.start.x * width, y: paint.start.y * height)
        placed.end = LayoutPoint(x: paint.end.x * width, y: paint.end.y * height)
        if isElliptical { (placed.radius, placed.yScale) = (paint.radius * width, height / max(width, 0.001)) }
        return placed
    }
}

extension ShapeStyle {
    nonisolated var gradientPaint: _ShapePaint? { (self as? any _PaintingStyle)?.paint }
}

extension Shape {
    /// Draws a shape without a fill of its own in the gradient around it, if there is one.
    func reconcilePainted(
        into node: ViewNode, reconciler: Reconciler, environment: EnvironmentValues, modifiers: ModifierContext
    ) -> Bool {
        guard let paint = modifiers.foregroundColor == nil ? environment.foregroundPaint : modifiers.foregroundPaint else { return false }
        let first = paint.stops.first?.color ?? .primary
        var view: FilledShapeView<Self>
        if paint.kind == .linear, paint.isPlain {
            view = FilledShapeView(shape: self, fillColor: first, gradientStops: paint.stops, gradientStart: paint.start, gradientEnd: paint.end)
        } else {
            view = FilledShapeView(shape: self, fillColor: first)
            view.paint = paint
        }
        view._reconcile(into: node, reconciler: reconciler, environment: environment, modifiers: modifiers)
        return true
    }
}

/// A style's gradient, which gets its place from the frame of what it paints.
struct _ShapePaint: Hashable, Sendable {
    enum Kind { case linear, radial, elliptical, angular }
    var kind: Kind
    var stops: [GradientStop]
    var start: UnitPoint
    var end = UnitPoint.center
    /// Radii, or for an ellipse parts of the frame, or angles in degrees.
    var from = 0.0
    var to = 0.0
    var shadows: [ShadowStyle] = []
    /// Lighter at the top, for a color that only the host knows.
    var hasSheen = false

    nonisolated func placed(in size: CGSize) -> CanvasPaint {
        let width = Double(size.width), height = Double(size.height)
        func place(_ point: UnitPoint) -> LayoutPoint { LayoutPoint(x: point.x * width, y: point.y * height) }
        if stops.count < 2 { return .color(stops.first?.color ?? .primary) }
        return switch kind {
        case .linear: .linear(stops, from: place(start), to: place(end))
        case .radial: .radial(stops, center: place(start), from: from, to: to)
        case .elliptical: .radial(stops, center: place(start), from: from * width, to: to * width, yScale: height / max(width, 0.001))
        case .angular: .angular(stops, center: place(start), from: .degrees(from), to: .degrees(to))
        }
    }

    /// For a path, which has a place of its own.
    nonisolated func placed(in rect: CGRect) -> CanvasPaint {
        var paint = placed(in: rect.size)
        paint.start = LayoutPoint(x: paint.start.x + Double(rect.minX), y: paint.start.y + Double(rect.minY))
        paint.end = LayoutPoint(x: paint.end.x + Double(rect.minX), y: paint.end.y + Double(rect.minY))
        return paint
    }

    nonisolated func opacity(_ opacity: Double) -> _ShapePaint {
        var paint = self
        for index in paint.stops.indices { paint.stops[index].color.opacity *= opacity }
        // The one that falls outside follows what it is the shadow of.
        paint.shadows = shadows.map { shadow in
            guard shadow.kind == .inner else { return shadow }
            var color = shadow.color
            color.opacity *= opacity
            return ShadowStyle(kind: .inner, color: color, radius: shadow.radius, x: shadow.x, y: shadow.y)
        }
        return paint
    }
}

/// A style that may be a gradient.
protocol _PaintingStyle { nonisolated var paint: _ShapePaint? { get } }

extension LinearGradient: _PaintingStyle {
    nonisolated var paint: _ShapePaint? { _ShapePaint(kind: .linear, stops: gradient.stops, start: startPoint, end: endPoint) }
}

extension RadialGradient: _PaintingStyle {
    nonisolated var paint: _ShapePaint? { _ShapePaint(kind: .radial, stops: gradient.stops, start: center, from: startRadius, to: endRadius) }
}

extension AngularGradient: _PaintingStyle {
    nonisolated var paint: _ShapePaint? { _ShapePaint(kind: .angular, stops: gradient.stops, start: center, from: startAngle.degrees, to: endAngle.degrees) }
}

extension OpacityShapeStyle: _PaintingStyle {
    nonisolated var paint: _ShapePaint? { (base as? any _PaintingStyle)?.paint?.opacity(opacityValue) }
}

extension AnyShapeStyle: _PaintingStyle {}

/// A radial gradient as wide and high as what it fills.
public struct EllipticalGradient: View, ShapeStyle, Equatable, Sendable {
    nonisolated let gradient: Gradient
    nonisolated let center: UnitPoint
    nonisolated let startRadiusFraction: CGFloat
    nonisolated let endRadiusFraction: CGFloat

    nonisolated public init(gradient: Gradient, center: UnitPoint = .center, startRadiusFraction: CGFloat = 0, endRadiusFraction: CGFloat = 0.5) {
        self.gradient = gradient
        self.center = center
        self.startRadiusFraction = startRadiusFraction
        self.endRadiusFraction = endRadiusFraction
    }

    nonisolated public init(colors: [Color], center: UnitPoint = .center, startRadiusFraction: CGFloat = 0, endRadiusFraction: CGFloat = 0.5) {
        self.init(gradient: Gradient(colors: colors), center: center, startRadiusFraction: startRadiusFraction, endRadiusFraction: endRadiusFraction)
    }

    nonisolated public init(stops: [GradientStop], center: UnitPoint = .center, startRadiusFraction: CGFloat = 0, endRadiusFraction: CGFloat = 0.5) {
        self.init(gradient: Gradient(stops: stops), center: center, startRadiusFraction: startRadiusFraction, endRadiusFraction: endRadiusFraction)
    }

    nonisolated public var resolvedColorValue: ColorValue? { gradient.stops.first?.color }

    public var body: some View { Rectangle().fill(self) }
}

extension EllipticalGradient: _PaintingStyle {
    nonisolated var paint: _ShapePaint? {
        _ShapePaint(kind: .elliptical, stops: gradient.stops, start: center, from: Double(startRadiusFraction), to: Double(endRadiusFraction))
    }
}

extension ModifierContext {
    /// Touches go through what draws nothing, such as the inside of an outline and a clear color, unless something
    /// around it asks for them. The line of an outline takes none here either.
    mutating func letTouchesThrough() {
        guard self.allowsHitTesting == nil, self.backgroundColor == nil, self.helpText == nil, self.dragPayload == nil,
              self.movableRow == nil, self.rowDrop == nil
        else { return }
        self.allowsHitTesting = false
    }
}
