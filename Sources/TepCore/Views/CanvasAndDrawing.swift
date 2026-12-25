import Foundation

// SwiftUI-compatible Angle, Path, StrokeStyle, GraphicsContext, and Canvas
// emitting a Codable vector display list (`[CanvasDrawCommand]`) for Cairo (GTK4),
// WinUI 3 Canvas/Shapes, and Android Jetpack Compose Canvas.

// MARK: - Angle

public struct Angle: Equatable, Hashable, Sendable, Codable {
    public var radians: Double

    public var degrees: Double {
        get { radians * 180.0 / .pi }
        set { radians = newValue * .pi / 180.0 }
    }

    nonisolated public init(radians: Double) {
        self.radians = radians
    }

    nonisolated public init(degrees: Double) {
        self.radians = degrees * .pi / 180.0
    }

    public static let zero = Angle(radians: 0)
    public static func degrees(_ degrees: Double) -> Angle { Angle(degrees: degrees) }
    public static func radians(_ radians: Double) -> Angle { Angle(radians: radians) }

    nonisolated public static prefix func - (angle: Angle) -> Angle {
        Angle(radians: -angle.radians)
    }

    nonisolated public static func + (lhs: Angle, rhs: Angle) -> Angle {
        Angle(radians: lhs.radians + rhs.radians)
    }

    nonisolated public static func - (lhs: Angle, rhs: Angle) -> Angle {
        Angle(radians: lhs.radians - rhs.radians)
    }
}

// MARK: - StrokeStyle

public enum LineCap: String, Equatable, Hashable, Sendable, Codable {
    case butt
    case round
    case square
}

public enum LineJoin: String, Equatable, Hashable, Sendable, Codable {
    case miter
    case round
    case bevel
}

public struct StrokeStyle: Equatable, Hashable, Sendable, Codable {
    public var lineWidth: Double
    public var lineCap: LineCap
    public var lineJoin: LineJoin
    public var miterLimit: Double
    public var dash: [Double]
    public var dashPhase: Double

    nonisolated public init(
        lineWidth: Double = 1,
        lineCap: LineCap = .butt,
        lineJoin: LineJoin = .miter,
        miterLimit: Double = 10,
        dash: [Double] = [],
        dashPhase: Double = 0
    ) {
        self.lineWidth = lineWidth
        self.lineCap = lineCap
        self.lineJoin = lineJoin
        self.miterLimit = miterLimit
        self.dash = dash
        self.dashPhase = dashPhase
    }
}

/// How a line ends, turns and starts its dashes, where that isn't as usual.
public struct StrokeEnds: Equatable, Hashable, Sendable, Codable {
    public let cap: LineCap
    public let join: LineJoin
    public let miterLimit: Double
    public let dashPhase: Double

    nonisolated init?(_ style: StrokeStyle) {
        guard style.lineCap != .butt || style.lineJoin != .miter || style.miterLimit != 10 || style.dashPhase != 0 else { return nil }
        cap = style.lineCap
        join = style.lineJoin
        miterLimit = style.miterLimit
        dashPhase = style.dashPhase
    }
}

// MARK: - Path

public struct Path: Shape, _BuiltinView, Equatable, Hashable, Sendable, Codable {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public var shapeKind: String { "path" }
    public var shapeCornerRadius: Double? { nil }

    public enum Command: Equatable, Hashable, Sendable, Codable {
        case move(to: LayoutPoint)
        case line(to: LayoutPoint)
        case quadCurve(to: LayoutPoint, control: LayoutPoint)
        case curve(to: LayoutPoint, control1: LayoutPoint, control2: LayoutPoint)
        case rect(LayoutRect)
        case roundedRect(LayoutRect, cornerRadius: Double)
        case ellipse(LayoutRect)
        case arc(
            center: LayoutPoint,
            radius: Double,
            startAngleRadians: Double,
            endAngleRadians: Double,
            clockwise: Bool
        )
        case closeSubpath
    }

    public internal(set) var elements: [Command] = []

    nonisolated public var isEmpty: Bool { elements.isEmpty }

    nonisolated public var boundingRect: CGRect {
        guard !elements.isEmpty else { return .zero }
        var minX = Double.greatestFiniteMagnitude
        var minY = Double.greatestFiniteMagnitude
        var maxX = -Double.greatestFiniteMagnitude
        var maxY = -Double.greatestFiniteMagnitude

        func include(_ x: Double, _ y: Double) {
            minX = min(minX, x)
            minY = min(minY, y)
            maxX = max(maxX, x)
            maxY = max(maxY, y)
        }
        func includeRect(_ r: LayoutRect) {
            include(r.origin.x, r.origin.y)
            include(r.origin.x + r.size.width, r.origin.y + r.size.height)
        }

        for el in elements {
            switch el {
            case .move(let p), .line(let p):
                include(p.x, p.y)
            case .quadCurve(let p, let c):
                include(p.x, p.y)
                include(c.x, c.y)
            case .curve(let p, let c1, let c2):
                include(p.x, p.y)
                include(c1.x, c1.y)
                include(c2.x, c2.y)
            case .rect(let r), .roundedRect(let r, _), .ellipse(let r):
                includeRect(r)
            case .arc(let center, let radius, _, _, _):
                include(center.x - radius, center.y - radius)
                include(center.x + radius, center.y + radius)
            case .closeSubpath:
                break
            }
        }
        guard minX <= maxX, minY <= maxY else { return .zero }
        return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }

    nonisolated public init() {}

    nonisolated public init(_ callback: (inout Path) -> Void) {
        callback(&self)
    }

    @_disfavoredOverload
    nonisolated public init(_ rect: LayoutRect) {
        self.elements = [.rect(rect)]
    }

    @_disfavoredOverload
    nonisolated public init(roundedRect rect: LayoutRect, cornerRadius: Double) {
        self.elements = [.roundedRect(rect, cornerRadius: cornerRadius)]
    }

    @_disfavoredOverload
    nonisolated public init(ellipseIn rect: LayoutRect) {
        self.elements = [.ellipse(rect)]
    }

    @_disfavoredOverload
    nonisolated public mutating func move(to point: LayoutPoint) {
        elements.append(.move(to: point))
    }

    @_disfavoredOverload
    nonisolated public mutating func addLine(to point: LayoutPoint) {
        elements.append(.line(to: point))
    }

    @_disfavoredOverload
    nonisolated public mutating func addLines(_ lines: [LayoutPoint]) {
        guard let first = lines.first else { return }
        move(to: first)
        for pt in lines.dropFirst() {
            addLine(to: pt)
        }
    }

    @_disfavoredOverload
    nonisolated public mutating func addQuadCurve(to end: LayoutPoint, control: LayoutPoint) {
        elements.append(.quadCurve(to: end, control: control))
    }

    @_disfavoredOverload
    nonisolated public mutating func addCurve(to end: LayoutPoint, control1: LayoutPoint, control2: LayoutPoint) {
        elements.append(.curve(to: end, control1: control1, control2: control2))
    }

    @_disfavoredOverload
    nonisolated public mutating func addRect(_ rect: LayoutRect) {
        elements.append(.rect(rect))
    }

    @_disfavoredOverload
    nonisolated public mutating func addRoundedRect(in rect: LayoutRect, cornerSize: LayoutSize) {
        elements.append(.roundedRect(rect, cornerRadius: (cornerSize.width + cornerSize.height) / 2.0))
    }

    @_disfavoredOverload
    nonisolated public mutating func addEllipse(in rect: LayoutRect) {
        elements.append(.ellipse(rect))
    }

    @_disfavoredOverload
    nonisolated public mutating func addArc(
        center: LayoutPoint,
        radius: Double,
        startAngle: Angle,
        endAngle: Angle,
        clockwise: Bool
    ) {
        // The y axis points down, so SwiftUI's "clockwise" is counterclockwise on screen.
        appendArc(center: center, radius: radius, start: startAngle.radians, end: endAngle.radians, turnsRight: !clockwise)
    }

    /// An arc that is clockwise on screen, with increasing angles, if `turnsRight`.
    nonisolated mutating func appendArc(center: LayoutPoint, radius: Double, start: Double, end: Double, turnsRight: Bool) {
        // Backends take equal angles for a full circle.
        guard abs(end - start) > 1e-9, radius > 0 else {
            let point = LayoutPoint(x: center.x + radius * cos(start), y: center.y + radius * sin(start))
            elements.append(currentPoint == nil ? .move(to: point) : .line(to: point))
            return
        }
        let isFull = abs(end - start) >= 2 * .pi - 1e-9
        elements.append(.arc(
            center: center,
            radius: radius,
            startAngleRadians: start,
            endAngleRadians: isFull ? start + (turnsRight ? 2 : -2) * .pi : end,
            clockwise: turnsRight
        ))
    }

    nonisolated public mutating func closeSubpath() {
        elements.append(.closeSubpath)
    }

    // MARK: - Transforms and measures

    /// The path as lines and curves only.
    nonisolated var outline: [Command] {
        var result: [Command] = []
        var hasPoint = false
        func closed(_ corners: [LayoutPoint]) {
            result.append(.move(to: corners[0]))
            result += corners.dropFirst().map { .line(to: $0) }
            result.append(.closeSubpath)
        }
        func addArc(_ center: LayoutPoint, _ rx: Double, _ ry: Double, from start: Double, sweep: Double) {
            let count = max(1, Int((abs(sweep) / (.pi / 2)).rounded(.up)))
            let step = sweep / Double(count), k = 4.0 / 3.0 * tan(step / 4)
            func at(_ angle: Double, _ tangent: Double) -> LayoutPoint {
                LayoutPoint(x: center.x + rx * (cos(angle) - tangent * sin(angle)), y: center.y + ry * (sin(angle) + tangent * cos(angle)))
            }
            result.append(hasPoint ? .line(to: at(start, 0)) : .move(to: at(start, 0)))
            for i in 0..<count {
                let a = start + Double(i) * step, b = a + step
                result.append(.curve(to: at(b, 0), control1: at(a, k), control2: at(b, -k)))
            }
        }
        for element in elements {
            switch element {
            case .move, .line, .quadCurve, .curve, .closeSubpath:
                result.append(element)
            case .rect(let r):
                let x = r.origin.x, y = r.origin.y, w = r.size.width, h = r.size.height
                closed([LayoutPoint(x: x, y: y), LayoutPoint(x: x + w, y: y), LayoutPoint(x: x + w, y: y + h), LayoutPoint(x: x, y: y + h)])
            case .roundedRect(let r, let cornerRadius):
                let c = min(cornerRadius, r.size.width / 2, r.size.height / 2)
                let left = r.origin.x + c, right = r.origin.x + r.size.width - c
                let top = r.origin.y + c, bottom = r.origin.y + r.size.height - c
                hasPoint = false
                for (i, center) in [(right, top), (right, bottom), (left, bottom), (left, top)].enumerated() {
                    addArc(LayoutPoint(x: center.0, y: center.1), c, c, from: Double(i - 1) * .pi / 2, sweep: .pi / 2)
                    hasPoint = true
                }
                result.append(.closeSubpath)
            case .ellipse(let r):
                hasPoint = false
                let center = LayoutPoint(x: r.origin.x + r.size.width / 2, y: r.origin.y + r.size.height / 2)
                addArc(center, r.size.width / 2, r.size.height / 2, from: 0, sweep: 2 * .pi)
                result.append(.closeSubpath)
            case .arc(let center, let radius, let start, let end, let turnsRight):
                var sweep = end - start
                while turnsRight, sweep <= 0 { sweep += 2 * .pi }
                while !turnsRight, sweep >= 0 { sweep -= 2 * .pi }
                addArc(center, radius, radius, from: start, sweep: sweep)
            }
            hasPoint = true
        }
        return result
    }

    /// The outline as straight pieces, one list of points for each subpath.
    nonisolated var polylines: [[LayoutPoint]] {
        var result: [[LayoutPoint]] = []
        func add(_ steps: Int, _ point: (Double) -> LayoutPoint) {
            for i in 1...steps { result[result.count - 1].append(point(Double(i) / Double(steps))) }
        }
        for element in outline {
            if case .move(let p) = element { result.append([p]); continue }
            guard let from = result.last?.last else { continue }
            switch element {
            case .line(let p):
                result[result.count - 1].append(p)
            case .quadCurve(let p, let c):
                add(24) { t in
                    let u = 1 - t
                    return LayoutPoint(x: u * u * from.x + 2 * u * t * c.x + t * t * p.x, y: u * u * from.y + 2 * u * t * c.y + t * t * p.y)
                }
            case .curve(let p, let c, let d):
                add(24) { t in
                    let u = 1 - t, a = u * u * u, b = 3 * u * u * t, e = 3 * u * t * t, f = t * t * t
                    return LayoutPoint(x: a * from.x + b * c.x + e * d.x + f * p.x, y: a * from.y + b * c.y + e * d.y + f * p.y)
                }
            case .closeSubpath:
                let first = result[result.count - 1][0]
                if from != first { result[result.count - 1].append(first) }
                // What follows without a move starts there.
                result.append([first])
            default:
                break
            }
        }
        return result.filter { $0.count > 1 }
    }

    nonisolated public var currentPoint: CGPoint? {
        var start: LayoutPoint?, point: LayoutPoint?
        for element in outline {
            switch element {
            case .move(let p): (start, point) = (p, p)
            case .line(let p), .quadCurve(let p, _), .curve(let p, _, _): point = p
            default: point = start
            }
        }
        return point.map { CGPoint(x: $0.x, y: $0.y) }
    }

    nonisolated public func applying(_ transform: CGAffineTransform) -> Path {
        func moved(_ p: LayoutPoint) -> LayoutPoint {
            LayoutPoint(
                x: Double(transform.a) * p.x + Double(transform.c) * p.y + Double(transform.tx),
                y: Double(transform.b) * p.x + Double(transform.d) * p.y + Double(transform.ty)
            )
        }
        var result = Path()
        result.elements = outline.map {
            switch $0 {
            case .move(let p): .move(to: moved(p))
            case .line(let p): .line(to: moved(p))
            case .quadCurve(let p, let c): .quadCurve(to: moved(p), control: moved(c))
            case .curve(let p, let c, let d): .curve(to: moved(p), control1: moved(c), control2: moved(d))
            default: $0
            }
        }
        return result
    }

    nonisolated public func offsetBy(dx: CGFloat, dy: CGFloat) -> Path {
        applying(CGAffineTransform(translationX: dx, y: dy))
    }

    nonisolated public mutating func addPath(_ path: Path, transform: CGAffineTransform = .identity) {
        elements += transform == .identity ? path.elements : path.applying(transform).elements
    }

    nonisolated public mutating func addRects(_ rects: [CGRect], transform: CGAffineTransform = .identity) {
        for rect in rects { addPath(Path(rect), transform: transform) }
    }

    nonisolated public mutating func addRelativeArc(
        center: CGPoint, radius: CGFloat, startAngle: Angle, delta: Angle, transform: CGAffineTransform = .identity
    ) {
        var arc = Path()
        if transform == .identity, let point = currentPoint { arc.move(to: point) }
        arc.appendArc(
            center: LayoutPoint(x: Double(center.x), y: Double(center.y)), radius: Double(radius),
            start: startAngle.radians, end: startAngle.radians + delta.radians, turnsRight: delta.radians >= 0
        )
        if transform == .identity, currentPoint != nil {
            elements += arc.elements.dropFirst()
        } else {
            addPath(arc, transform: transform)
        }
    }

    nonisolated public func contains(_ point: CGPoint, eoFill: Bool = false) -> Bool {
        let x = Double(point.x), y = Double(point.y)
        var winding = 0, crossings = 0
        for line in polylines {
            // An open subpath is filled as if closed.
            for (a, b) in zip(line, line.dropFirst() + [line[0]]) where (a.y <= y) != (b.y <= y) {
                guard a.x + (y - a.y) / (b.y - a.y) * (b.x - a.x) > x else { continue }
                winding += a.y <= y ? 1 : -1
                crossings += 1
            }
        }
        return eoFill ? crossings % 2 == 1 : winding != 0
    }

    /// The part between two fractions of the path's length.
    nonisolated public func trimmedPath(from: CGFloat, to: CGFloat) -> Path {
        let lines = polylines
        func length(_ a: LayoutPoint, _ b: LayoutPoint) -> Double { ((b.x - a.x) * (b.x - a.x) + (b.y - a.y) * (b.y - a.y)).squareRoot() }
        let total = lines.reduce(0) { sum, line in zip(line, line.dropFirst()).reduce(sum) { $0 + length($1.0, $1.1) } }
        let start = max(0, Double(from)) * total, end = min(1, Double(to)) * total
        var result = Path(), passed = 0.0
        for line in lines {
            var draws = false
            for (a, b) in zip(line, line.dropFirst()) {
                let piece = length(a, b)
                defer { passed += piece }
                guard piece > 0, passed < end, passed + piece > start else { continue }
                func at(_ distance: Double) -> LayoutPoint {
                    let t = min(max((distance - passed) / piece, 0), 1)
                    return LayoutPoint(x: a.x + t * (b.x - a.x), y: a.y + t * (b.y - a.y))
                }
                if !draws { result.move(to: at(start)) }
                draws = true
                result.addLine(to: at(end))
            }
        }
        return result
    }

    // MARK: - CoreGraphics Geometry Overloads

    nonisolated public init(_ rect: CGRect) {
        self.init(LayoutRect(x: Double(rect.origin.x), y: Double(rect.origin.y), width: Double(rect.size.width), height: Double(rect.size.height)))
    }

    nonisolated public init(roundedRect rect: CGRect, cornerRadius: CGFloat) {
        self.init(roundedRect: LayoutRect(x: Double(rect.origin.x), y: Double(rect.origin.y), width: Double(rect.size.width), height: Double(rect.size.height)), cornerRadius: Double(cornerRadius))
    }

    nonisolated public init(ellipseIn rect: CGRect) {
        self.init(ellipseIn: LayoutRect(x: Double(rect.origin.x), y: Double(rect.origin.y), width: Double(rect.size.width), height: Double(rect.size.height)))
    }

    nonisolated public mutating func move(to point: CGPoint) {
        move(to: LayoutPoint(x: Double(point.x), y: Double(point.y)))
    }

    nonisolated public mutating func addLine(to point: CGPoint) {
        addLine(to: LayoutPoint(x: Double(point.x), y: Double(point.y)))
    }

    nonisolated public mutating func addLines(_ lines: [CGPoint]) {
        addLines(lines.map { LayoutPoint(x: Double($0.x), y: Double($0.y)) })
    }

    nonisolated public mutating func addQuadCurve(to end: CGPoint, control: CGPoint) {
        addQuadCurve(
            to: LayoutPoint(x: Double(end.x), y: Double(end.y)),
            control: LayoutPoint(x: Double(control.x), y: Double(control.y))
        )
    }

    nonisolated public mutating func addCurve(to end: CGPoint, control1: CGPoint, control2: CGPoint) {
        addCurve(
            to: LayoutPoint(x: Double(end.x), y: Double(end.y)),
            control1: LayoutPoint(x: Double(control1.x), y: Double(control1.y)),
            control2: LayoutPoint(x: Double(control2.x), y: Double(control2.y))
        )
    }

    nonisolated public mutating func addRect(_ rect: CGRect) {
        addRect(LayoutRect(x: Double(rect.origin.x), y: Double(rect.origin.y), width: Double(rect.size.width), height: Double(rect.size.height)))
    }

    nonisolated public mutating func addEllipse(in rect: CGRect) {
        addEllipse(in: LayoutRect(x: Double(rect.origin.x), y: Double(rect.origin.y), width: Double(rect.size.width), height: Double(rect.size.height)))
    }

    nonisolated public mutating func addArc(
        center: CGPoint,
        radius: CGFloat,
        startAngle: Angle,
        endAngle: Angle,
        clockwise: Bool
    ) {
        addArc(
            center: LayoutPoint(x: Double(center.x), y: Double(center.y)),
            radius: Double(radius),
            startAngle: startAngle,
            endAngle: endAngle,
            clockwise: clockwise
        )
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        if reconcilePainted(into: node, reconciler: reconciler, environment: environment, modifiers: modifiers) { return }
        var props = WidgetProperties()
        props.shapeKind = shapeKind
        let fillColor = modifiers.foregroundColor ?? environment.foregroundColor ?? .primary
        props.canvasCommands = [.fill(path: elements, color: fillColor)]
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .canvas, properties: props)
        )
    }
}

// MARK: - Serializable Vector Display List & GraphicsContext

public enum CanvasDrawCommand: Equatable, Hashable, Sendable, Codable {
    case fill(path: [Path.Command], color: ColorValue)
    case stroke(path: [Path.Command], color: ColorValue, lineWidth: Double, dash: [Double], ends: StrokeEnds? = nil)
    case drawText(text: String, at: LayoutPoint, color: ColorValue, fontSize: Double, anchor: LayoutPoint? = nil, isBold: Bool? = nil)
    case clip(rect: LayoutRect)
    case save
    case restore
    case translate(x: Double, y: Double)
    case rotate(radians: Double)
    case scale(x: Double, y: Double)
    /// Without a size it has its own, and `anchor` is the part of it that is at the point.
    case drawImage(name: String, at: LayoutPoint, size: LayoutSize? = nil, anchor: LayoutPoint? = nil)
    case fillLinearGradient(path: [Path.Command], stops: [GradientStop], start: LayoutPoint, end: LayoutPoint)
    case fillRadialGradient(path: [Path.Command], stops: [GradientStop], center: LayoutPoint, startRadius: Double, endRadius: Double)
    /// Fills the path, or with a stroke draws its outline. Made by `painting`.
    case paint(path: [Path.Command], paint: CanvasPaint, stroke: CanvasStroke?, eoFill: Bool? = nil)
    case mesh(CanvasMesh)
    /// Text with more than one style or line. `anchor` is the part of it that is at the point.
    case styledText(CanvasText, at: LayoutPoint, anchor: LayoutPoint)
}

public struct FillStyle: Equatable, Hashable, Sendable {
    public var isEOFilled: Bool
    public var isAntialiased: Bool

    nonisolated public init(eoFill: Bool = false, antialiased: Bool = true) {
        self.isEOFilled = eoFill
        self.isAntialiased = antialiased
    }
}

public struct GraphicsContext: Sendable {
    public struct ClipOptions: OptionSet, Equatable, Hashable, Sendable {
        public let rawValue: UInt32
        nonisolated public init(rawValue: UInt32 = 0) { self.rawValue = rawValue }
        public static let inverse = ClipOptions(rawValue: 1 << 0)
    }

    public struct FilterOptions: OptionSet, Equatable, Hashable, Sendable {
        public let rawValue: UInt32
        nonisolated public init(rawValue: UInt32 = 0) { self.rawValue = rawValue }
        public static let linearColor = FilterOptions(rawValue: 1 << 0)
    }

    public struct ShadowOptions: OptionSet, Equatable, Hashable, Sendable {
        public let rawValue: UInt32
        nonisolated public init(rawValue: UInt32 = 0) { self.rawValue = rawValue }
        public static let shadowAbove = ShadowOptions(rawValue: 1 << 0)
        public static let shadowOnly = ShadowOptions(rawValue: 1 << 1)
        public static let invertsAlpha = ShadowOptions(rawValue: 1 << 2)
        public static let disablesGroup = ShadowOptions(rawValue: 1 << 3)
    }

    public struct BlurOptions: OptionSet, Equatable, Hashable, Sendable {
        public let rawValue: UInt32
        nonisolated public init(rawValue: UInt32 = 0) { self.rawValue = rawValue }
        public static let opaque = BlurOptions(rawValue: 1 << 0)
        public static let clipsToBounds = BlurOptions(rawValue: 1 << 1)
    }

    public struct GradientOptions: OptionSet, Equatable, Hashable, Sendable {
        public let rawValue: UInt32
        nonisolated public init(rawValue: UInt32 = 0) { self.rawValue = rawValue }
        public static let `repeat` = GradientOptions(rawValue: 1 << 0)
        /// Repeated, with every other one the other way around.
        public static let mirror = GradientOptions(rawValue: 1 << 1)
        public static let linearColor = GradientOptions(rawValue: 1 << 2)
    }

    public struct Filter: Equatable, Hashable, Sendable {
        public let name: String

        nonisolated public init(_ name: String) { self.name = name }

        nonisolated public static func shadow(
            color: Color = Color(red: 0, green: 0, blue: 0, opacity: 0.33),
            radius: CGFloat,
            x: CGFloat = 0,
            y: CGFloat = 0,
            blendMode: BlendMode = .normal,
            options: ShadowOptions = ShadowOptions()
        ) -> Filter {
            _ = (color, radius, x, y, blendMode, options)
            return Filter("shadow")
        }

        nonisolated public static func blur(
            radius: CGFloat,
            options: BlurOptions = BlurOptions()
        ) -> Filter {
            _ = (radius, options)
            return Filter("blur")
        }

        nonisolated public static func saturation(_ amount: Double) -> Filter {
            _ = amount
            return Filter("saturation")
        }

        nonisolated public static func grayscale(_ amount: Double) -> Filter {
            _ = amount
            return Filter("grayscale")
        }

        nonisolated public static func brightness(_ amount: Double) -> Filter {
            _ = amount
            return Filter("brightness")
        }

        nonisolated public static func contrast(_ amount: Double) -> Filter {
            _ = amount
            return Filter("contrast")
        }

        nonisolated public static func colorMultiply(_ color: Color) -> Filter {
            _ = color
            return Filter("colorMultiply")
        }

        nonisolated public static var luminanceToAlpha: Filter {
            Filter("luminanceToAlpha")
        }

        nonisolated public static func alphaThreshold(
            min: Double,
            max: Double = 1.0,
            color: Color = .black
        ) -> Filter {
            _ = (min, max, color)
            return Filter("alphaThreshold")
        }
    }

    public struct ResolvedImage: Sendable {
        public let image: Image
        public var size: CGSize
        public var shading: Shading?

        nonisolated public init(image: Image, size: CGSize = CGSize(width: 24, height: 24), shading: Shading? = nil) {
            self.image = image
            self.size = size
            self.shading = shading
        }
    }

    public struct ResolvedText: Sendable {
        public let text: Text
        public var shading: Shading?
        fileprivate var measuring = CanvasTextMeasuring()

        nonisolated public init(text: Text, shading: Shading? = nil) {
            self.text = text
            self.shading = shading
        }

        /// Text is drawn in one color, so a gradient has no effect.
        fileprivate var color: ColorValue? {
            if case .color(let color)? = shading?.kind { color } else { nil }
        }

        private func layout(in size: CGSize) -> CanvasTextLayout {
            measuring.layout(CanvasText(text).fitted(in: size, measuring))
        }

        /// How large the text is where there is room of `size`. On Windows this is an estimate so far.
        nonisolated public func measure(in size: CGSize) -> CGSize {
            let layout = layout(in: size)
            return CGSize(width: layout.width, height: layout.height)
        }

        nonisolated public func firstBaseline(in size: CGSize) -> CGFloat { CGFloat(layout(in: size).lines.first?.baseline ?? 0) }
        nonisolated public func lastBaseline(in size: CGSize) -> CGFloat { CGFloat(layout(in: size).lines.last?.baseline ?? 0) }
    }

    public struct ResolvedSymbol: @unchecked Sendable {
        public let id: AnyHashable
        public var size: CGSize

        nonisolated public init(id: AnyHashable, size: CGSize = CGSize(width: 24, height: 24)) {
            self.id = id
            self.size = size
        }
    }

    public struct Shading: Equatable, Hashable, Sendable {
        public enum Kind: Equatable, Hashable, Sendable {
            case color(ColorValue)
            case linearGradient(stops: [GradientStop], start: LayoutPoint, end: LayoutPoint)
            case radialGradient(stops: [GradientStop], center: LayoutPoint, startRadius: Double, endRadius: Double)
            case paint(CanvasPaint)
        }

        public let kind: Kind
        /// What is beyond the ends of a gradient.
        var options = GradientOptions()
        /// The gradient of a style, placed in the frame of what it fills.
        var style: _ShapePaint?

        nonisolated var paint: CanvasPaint {
            switch kind {
            case .color(let color): .color(color)
            case .linearGradient(let stops, let start, let end): .linear(stops, from: start, to: end)
            case .radialGradient(let stops, let center, let from, let to): .radial(stops, center: center, from: from, to: to)
            case .paint(let paint): paint
            }
        }

        nonisolated func paint(for path: Path) -> CanvasPaint {
            if let style { return style.placed(in: path.boundingRect) }
            guard options.contains(.repeat) || options.contains(.mirror) else { return paint }
            return paint.repeated(over: path.boundingRect, turnsBack: options.contains(.mirror))
        }

        public var color: ColorValue {
            switch kind {
            case .color(let c): return c
            case .linearGradient(let stops, _, _): return stops.first?.color ?? .primary
            case .radialGradient(let stops, _, _, _): return stops.first?.color ?? .primary
            case .paint(let paint): return paint.color(at: 0)
            }
        }

        nonisolated public init(color: ColorValue) {
            self.kind = .color(color)
        }

        nonisolated private init(kind: Kind) {
            self.kind = kind
        }

        nonisolated public static func color(_ color: Color) -> Shading {
            Shading(color: color.value)
        }

        nonisolated public static func linearGradient(
            _ gradient: Gradient,
            startPoint: CGPoint,
            endPoint: CGPoint,
            options: GradientOptions = GradientOptions()
        ) -> Shading {
            var shading = Shading(kind: .linearGradient(
                stops: gradient.stops,
                start: LayoutPoint(x: Double(startPoint.x), y: Double(startPoint.y)),
                end: LayoutPoint(x: Double(endPoint.x), y: Double(endPoint.y))
            ))
            shading.options = options
            return shading
        }

        nonisolated public static func color(white: Double, opacity: Double = 1) -> Shading { .color(Color(white: white, opacity: opacity)) }
        nonisolated public static func color(_ space: Color.RGBColorSpace = .sRGB, white: Double, opacity: Double = 1) -> Shading {
            .color(Color(space, white: white, opacity: opacity))
        }
        nonisolated public static func color(
            _ space: Color.RGBColorSpace = .sRGB, red: Double, green: Double, blue: Double, opacity: Double = 1
        ) -> Shading {
            .color(Color(space, red: red, green: green, blue: blue, opacity: opacity))
        }

        /// The color or gradient of a style. A gradient is as large as the path.
        nonisolated public static func style<S: ShapeStyle>(_ style: S) -> Shading {
            var shading = Shading(color: style.resolvedColorValue ?? .primary)
            if let paint = style.gradientPaint, paint.stops.count > 1 { shading.style = paint }
            return shading
        }

        /// Shadings for the layers of a symbol. A path takes the first.
        nonisolated public static func palette(_ shadings: [Shading]) -> Shading { shadings.first ?? .foreground }

        nonisolated public static var foreground: Shading { Shading(color: .primary) }

        nonisolated public static func conicGradient(_ gradient: Gradient, center: CGPoint, angle: Angle = .zero) -> Shading {
            Shading(kind: .paint(.angular(
                gradient.stops, center: LayoutPoint(x: Double(center.x), y: Double(center.y)), from: angle, to: angle + .degrees(360)
            )))
        }

        nonisolated public static func radialGradient(
            _ gradient: Gradient,
            center: CGPoint,
            startRadius: CGFloat,
            endRadius: CGFloat,
            options: GradientOptions = GradientOptions()
        ) -> Shading {
            var shading = Shading(kind: .radialGradient(
                stops: gradient.stops,
                center: LayoutPoint(x: Double(center.x), y: Double(center.y)),
                startRadius: Double(startRadius),
                endRadius: Double(endRadius)
            ))
            shading.options = options
            return shading
        }
    }

    /// What a canvas and all copies of its context draw. Each copy has moves and clips of its own.
    private final class _CommandStorage: @unchecked Sendable {
        var commands: [CanvasDrawCommand] = []
        /// Every move or clip of any copy, with the one before it. The first is none at all.
        private var states: [(before: Int, command: CanvasDrawCommand)] = [(0, .save)]
        /// What the commands so far leave in effect.
        private var applied = 0
        private(set) var isSaved = false

        func add(_ command: CanvasDrawCommand, to state: Int) -> Int {
            states.append((state, command))
            if applied == state {
                commands.append(command)
                applied = states.count - 1
            }
            return states.count - 1
        }

        func draw(_ command: CanvasDrawCommand, in state: Int) {
            apply(state)
            commands.append(command)
        }

        func apply(_ state: Int) {
            guard state != applied else { return }
            var missing: [CanvasDrawCommand] = [], at = state
            while at != 0, at != applied {
                missing.append(states[at].command)
                at = states[at].before
            }
            if at != applied {
                // Another copy has moved. Only going back to the start undoes that.
                if !isSaved { commands.insert(.save, at: 0) }
                isSaved = true
                commands += [.restore, .save]
            }
            commands += missing.reversed()
            applied = state
        }
    }

    private let _storage = _CommandStorage()
    private var _state = 0
    private var _transform = CGAffineTransform.identity
    var _measuring = CanvasTextMeasuring()
    public var commands: [CanvasDrawCommand] { _storage.commands + (_storage.isSaved ? [.restore] : []) }
    public var opacity: Double = 1.0

    nonisolated public init() {}

    public func fill(_ path: Path, with shading: Shading, style: FillStyle = FillStyle()) {
        for command in CanvasDrawCommand.painting(path.elements, with: shading.paint(for: path).opacity(opacity), eoFill: style.isEOFilled) {
            _storage.draw(command, in: _state)
        }
    }

    func draw(_ mesh: CanvasMesh) {
        var mesh = mesh
        if opacity != 1 { for index in mesh.colors.indices { mesh.colors[index].opacity *= opacity } }
        _storage.draw(.mesh(mesh), in: _state)
    }

    public func stroke(_ path: Path, with shading: Shading, lineWidth: Double = 1.0) {
        stroke(path, with: shading, style: StrokeStyle(lineWidth: lineWidth))
    }

    public func stroke(_ path: Path, with shading: Shading, style: StrokeStyle) {
        let stroke = CanvasStroke(lineWidth: style.lineWidth, dash: style.dash, ends: StrokeEnds(style))
        for command in CanvasDrawCommand.painting(path.elements, with: shading.paint(for: path).opacity(opacity), stroke: stroke) {
            _storage.draw(command, in: _state)
        }
    }

    public func resolve(_ image: Image) -> ResolvedImage {
        ResolvedImage(image: image)
    }

    public func resolve(_ text: Text) -> ResolvedText {
        var resolved = ResolvedText(text: text)
        resolved.measuring = _measuring
        return resolved
    }

    public func resolveSymbol<ID: Hashable>(id: ID) -> ResolvedSymbol? {
        ResolvedSymbol(id: AnyHashable(id))
    }

    public mutating func addFilter(_ filter: Filter, options: FilterOptions = FilterOptions()) {
        _ = (filter, options)
    }

    public func draw(_ text: Text, at point: LayoutPoint, color: Color = .primary, fontSize: Double = 14) {
        var resolved = color.value
        resolved.opacity *= opacity
        _storage.draw(.drawText(text: text.content, at: point, color: resolved, fontSize: fontSize), in: _state)
    }

    public func draw(_ text: Text, at point: CGPoint, anchor: UnitPoint = .center) {
        draw(text, color: nil, at: point, anchor: anchor)
    }

    private func draw(_ text: Text, color: ColorValue?, at point: CGPoint, anchor: UnitPoint) {
        draw(CanvasText(text, color: color, opacity: opacity), at: point, anchor: anchor)
    }

    func draw(_ text: CanvasText, at point: CGPoint, anchor: UnitPoint) {
        let point = LayoutPoint(x: Double(point.x), y: Double(point.y))
        guard text.isPlain else {
            return _storage.draw(.styledText(text, at: point, anchor: LayoutPoint(x: anchor.x, y: anchor.y)), in: _state)
        }
        guard let run = text.runs.first else { return }
        _storage.draw(.drawText(
            text: text.string, at: point, color: run.color, fontSize: run.size,
            anchor: anchor.x == 0 && anchor.y == 0 ? nil : LayoutPoint(x: anchor.x, y: anchor.y), isBold: run.weight >= 600 ? true : nil
        ), in: _state)
    }

    /// Breaks the text into lines that fit in `rect`.
    public func draw(_ text: Text, in rect: CGRect) { draw(text, color: nil, in: rect) }

    private func draw(_ text: Text, color: ColorValue?, in rect: CGRect) {
        let styled = CanvasText(text, color: color, opacity: opacity).fitted(in: rect.size, _measuring)
        let layout = _measuring.layout(styled)
        guard layout.lines.count <= 1, !layout.isTruncated else {
            return _storage.draw(.styledText(
                styled, at: LayoutPoint(x: Double(rect.minX), y: Double(rect.minY)), anchor: LayoutPoint(x: 0, y: 0)
            ), in: _state)
        }
        draw(text, color: color, at: rect.origin, anchor: .topLeading)
    }

    public func draw(_ text: ResolvedText, at point: CGPoint, anchor: UnitPoint = .center) {
        draw(text.text, color: text.color, at: point, anchor: anchor)
    }

    public func draw(_ text: ResolvedText, in rect: CGRect) {
        draw(text.text, color: text.color, in: rect)
    }

    private func _imageName(_ image: Image) -> String {
        switch image.source {
        case .filePath(let p): return p
        case .named(let n): return n
        case .systemSymbol(let s): return s
        case .url(let u): return u
        case .data: return ""
        }
    }

    public func draw(_ image: Image, at point: CGPoint, anchor: UnitPoint = .center) {
        if let size = image.assetSize {
            let origin = CGPoint(x: Double(point.x) - anchor.x * size.width, y: Double(point.y) - anchor.y * size.height)
            return draw(image, in: CGRect(origin: origin, size: CGSize(width: size.width, height: size.height)))
        }
        _storage.draw(.drawImage(
            name: _imageName(image),
            at: LayoutPoint(x: Double(point.x), y: Double(point.y)),
            anchor: LayoutPoint(x: anchor.x, y: anchor.y)
        ), in: _state)
    }

    public func draw(_ image: Image, in rect: CGRect, style: FillStyle = FillStyle()) {
        _ = style
        _storage.draw(.drawImage(
            name: _imageName(image),
            at: LayoutPoint(x: Double(rect.minX), y: Double(rect.minY)),
            size: LayoutSize(width: Double(rect.width), height: Double(rect.height))
        ), in: _state)
    }

    public func draw(_ image: ResolvedImage, in rect: CGRect, style: FillStyle = FillStyle()) {
        draw(image.image, in: rect, style: style)
    }

    public func draw(_ image: ResolvedImage, at point: CGPoint, anchor: UnitPoint = .center) {
        draw(image.image, at: point, anchor: anchor)
    }

    public func draw(_ symbol: ResolvedSymbol, at point: CGPoint, anchor: UnitPoint = .center) {
        _ = (symbol, point, anchor)
    }

    public func draw(_ symbol: ResolvedSymbol, in rect: CGRect) {
        _ = (symbol, rect)
    }

    public mutating func clip(to rect: LayoutRect) {
        _state = _storage.add(.clip(rect: rect), to: _state)
    }

    public mutating func clip(to rect: CGRect) {
        _state = _storage.add(.clip(rect: LayoutRect(
            origin: LayoutPoint(x: Double(rect.origin.x), y: Double(rect.origin.y)),
            size: LayoutSize(width: Double(rect.size.width), height: Double(rect.size.height))
        )), to: _state)
    }

    public mutating func clip(to path: Path, style: FillStyle = FillStyle(), options: ClipOptions = ClipOptions()) {
        _ = (style, options)
        let bounds = path.boundingRect
        if bounds.width > 0 || bounds.height > 0 {
            clip(to: bounds)
        }
    }

    public mutating func translateBy(x: CGFloat, y: CGFloat) {
        _state = _storage.add(.translate(x: Double(x), y: Double(y)), to: _state)
        _transform = _transform.translatedBy(x: x, y: y)
    }

    public mutating func rotate(by angle: Angle) {
        _state = _storage.add(.rotate(radians: angle.radians), to: _state)
        _transform = _transform.rotated(by: CGFloat(angle.radians))
    }

    public mutating func scaleBy(x: CGFloat, y: CGFloat) {
        _state = _storage.add(.scale(x: Double(x), y: Double(y)), to: _state)
        _transform = _transform.scaledBy(x: x, y: y)
    }

    /// From the coordinates that are drawn in to those of the canvas.
    public var transform: CGAffineTransform {
        get { _transform }
        set {
            // One that makes everything flat can't be undone.
            guard _transform.a * _transform.d != _transform.b * _transform.c else { return }
            concatenate(newValue.concatenating(_transform.inverted()))
            _transform = newValue
        }
    }

    /// Every such matrix is a turn, a scale and another turn.
    public mutating func concatenate(_ matrix: CGAffineTransform) {
        guard matrix != .identity else { return }
        let a = Double(matrix.a), b = Double(matrix.b), c = Double(matrix.c), d = Double(matrix.d)
        let e = (a + d) / 2, f = (a - d) / 2, g = (b + c) / 2, h = (b - c) / 2
        let sum = (e * e + h * h).squareRoot(), difference = (f * f + g * g).squareRoot()
        let one = atan2(g, f), other = atan2(h, e)
        let before = _transform
        if matrix.tx != 0 || matrix.ty != 0 { translateBy(x: matrix.tx, y: matrix.ty) }
        if abs(one + other) > 1e-12 { rotate(by: Angle(radians: (other + one) / 2)) }
        if abs(sum + difference - 1) > 1e-12 || abs(sum - difference - 1) > 1e-12 {
            scaleBy(x: CGFloat(sum + difference), y: CGFloat(sum - difference))
        }
        if abs(other - one) > 1e-12 { rotate(by: Angle(radians: (other - one) / 2)) }
        _transform = matrix.concatenating(before)
    }

    public func drawLayer(content: (inout GraphicsContext) -> Void) {
        _storage.draw(.save, in: _state)
        var sub = GraphicsContext()
        sub.opacity = opacity
        sub._transform = _transform
        sub._measuring = _measuring
        content(&sub)
        _storage.commands.append(contentsOf: sub.commands)
        _storage.commands.append(.restore)
    }
}

// MARK: - Canvas View

public struct Canvas: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let opaque: Bool
    public let colorMode: ColorRenderingMode
    public let rendersAsynchronously: Bool
    private let renderer: @MainActor (inout GraphicsContext, CGSize) -> Void

    nonisolated public init(
        opaque: Bool = false,
        colorMode: ColorRenderingMode = .nonLinear,
        rendersAsynchronously: Bool = false,
        renderer: @escaping @MainActor (inout GraphicsContext, CGSize) -> Void
    ) {
        self.opaque = opaque
        self.colorMode = colorMode
        self.rendersAsynchronously = rendersAsynchronously
        self.renderer = renderer
    }

    nonisolated public init<Symbols: View>(
        opaque: Bool = false,
        colorMode: ColorRenderingMode = .nonLinear,
        rendersAsynchronously: Bool = false,
        renderer: @escaping @MainActor (inout GraphicsContext, CGSize) -> Void,
        @ViewBuilder symbols: () -> Symbols
    ) {
        _ = symbols
        self.opaque = opaque
        self.colorMode = colorMode
        self.rendersAsynchronously = rendersAsynchronously
        self.renderer = renderer
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        guard let width = modifiers.frame?.width, let height = modifiers.frame?.height else {
            // Drawn at the size it gets.
            GeometryReader { proxy in
                _CommandsView(commands: commands(in: proxy.size, reconciler.backend), opaque: opaque)
                    .frame(width: proxy.size.width, height: proxy.size.height)
            }
            ._reconcile(into: node, reconciler: reconciler, environment: environment, modifiers: modifiers)
            return
        }
        _CommandsView(commands: commands(in: CGSize(width: width, height: height), reconciler.backend), opaque: opaque)
            ._reconcile(into: node, reconciler: reconciler, environment: environment, modifiers: modifiers)
    }

    private func commands(in size: CGSize, _ backend: any DesktopBackend) -> [CanvasDrawCommand] {
        var context = GraphicsContext()
        context._measuring = CanvasTextMeasuring(backend)
        defer { context._measuring.finish() }
        renderer(&context, size)
        return context.commands
    }
}
