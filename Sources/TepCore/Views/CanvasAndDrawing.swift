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
    public var dash: [Double]

    nonisolated public init(
        lineWidth: Double = 1,
        lineCap: LineCap = .butt,
        lineJoin: LineJoin = .miter,
        dash: [Double] = []
    ) {
        self.lineWidth = lineWidth
        self.lineCap = lineCap
        self.lineJoin = lineJoin
        self.dash = dash
    }
}

// MARK: - Path

public struct Path: Shape, _BuiltinView, Equatable, Hashable, Sendable, Codable {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public var shapeKind: String { "path" }
    public var shapeCornerRadius: Double? { nil }

    public enum Element: Equatable, Hashable, Sendable, Codable {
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

    public private(set) var elements: [Element] = []

    public var isEmpty: Bool { elements.isEmpty }

    nonisolated public init() {}

    nonisolated public init(_ callback: (inout Path) -> Void) {
        callback(&self)
    }

    nonisolated public init(_ rect: LayoutRect) {
        self.elements = [.rect(rect)]
    }

    nonisolated public init(roundedRect rect: LayoutRect, cornerRadius: Double) {
        self.elements = [.roundedRect(rect, cornerRadius: cornerRadius)]
    }

    nonisolated public init(ellipseIn rect: LayoutRect) {
        self.elements = [.ellipse(rect)]
    }

    public mutating func move(to point: LayoutPoint) {
        elements.append(.move(to: point))
    }

    public mutating func addLine(to point: LayoutPoint) {
        elements.append(.line(to: point))
    }

    public mutating func addLines(_ lines: [LayoutPoint]) {
        guard let first = lines.first else { return }
        move(to: first)
        for pt in lines.dropFirst() {
            addLine(to: pt)
        }
    }

    public mutating func addQuadCurve(to end: LayoutPoint, control: LayoutPoint) {
        elements.append(.quadCurve(to: end, control: control))
    }

    public mutating func addCurve(to end: LayoutPoint, control1: LayoutPoint, control2: LayoutPoint) {
        elements.append(.curve(to: end, control1: control1, control2: control2))
    }

    public mutating func addRect(_ rect: LayoutRect) {
        elements.append(.rect(rect))
    }

    nonisolated public mutating func addRoundedRect(in rect: LayoutRect, cornerSize: LayoutSize) {
        elements.append(.roundedRect(rect, cornerRadius: (cornerSize.width + cornerSize.height) / 2.0))
    }

    public mutating func addEllipse(in rect: LayoutRect) {
        elements.append(.ellipse(rect))
    }

    public mutating func addArc(
        center: LayoutPoint,
        radius: Double,
        startAngle: Angle,
        endAngle: Angle,
        clockwise: Bool
    ) {
        elements.append(.arc(
            center: center,
            radius: radius,
            startAngleRadians: startAngle.radians,
            endAngleRadians: endAngle.radians,
            clockwise: clockwise
        ))
    }

    public mutating func closeSubpath() {
        elements.append(.closeSubpath)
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

    public mutating func move(to point: CGPoint) {
        move(to: LayoutPoint(x: Double(point.x), y: Double(point.y)))
    }

    public mutating func addLine(to point: CGPoint) {
        addLine(to: LayoutPoint(x: Double(point.x), y: Double(point.y)))
    }

    public mutating func addLines(_ lines: [CGPoint]) {
        addLines(lines.map { LayoutPoint(x: Double($0.x), y: Double($0.y)) })
    }

    public mutating func addQuadCurve(to end: CGPoint, control: CGPoint) {
        addQuadCurve(
            to: LayoutPoint(x: Double(end.x), y: Double(end.y)),
            control: LayoutPoint(x: Double(control.x), y: Double(control.y))
        )
    }

    public mutating func addCurve(to end: CGPoint, control1: CGPoint, control2: CGPoint) {
        addCurve(
            to: LayoutPoint(x: Double(end.x), y: Double(end.y)),
            control1: LayoutPoint(x: Double(control1.x), y: Double(control1.y)),
            control2: LayoutPoint(x: Double(control2.x), y: Double(control2.y))
        )
    }

    public mutating func addRect(_ rect: CGRect) {
        addRect(LayoutRect(x: Double(rect.origin.x), y: Double(rect.origin.y), width: Double(rect.size.width), height: Double(rect.size.height)))
    }

    nonisolated public mutating func addRoundedRect(
        in rect: CGRect,
        cornerSize: CGSize,
        style: RoundedCornerStyle = .circular
    ) {
        _ = style
        addRoundedRect(
            in: LayoutRect(x: Double(rect.origin.x), y: Double(rect.origin.y), width: Double(rect.size.width), height: Double(rect.size.height)),
            cornerSize: LayoutSize(width: Double(cornerSize.width), height: Double(cornerSize.height))
        )
    }

    public mutating func addEllipse(in rect: CGRect) {
        addEllipse(in: LayoutRect(x: Double(rect.origin.x), y: Double(rect.origin.y), width: Double(rect.size.width), height: Double(rect.size.height)))
    }

    public mutating func addArc(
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
        var props = WidgetProperties()
        props.shapeKind = shapeKind
        let fillColor = modifiers.foregroundColor ?? ColorValue.primary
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
    case fill(path: [Path.Element], color: ColorValue)
    case stroke(path: [Path.Element], color: ColorValue, lineWidth: Double, dash: [Double])
    case drawText(text: String, at: LayoutPoint, color: ColorValue, fontSize: Double)
    case clip(rect: LayoutRect)
    case save
    case restore
    case translate(x: Double, y: Double)
    case rotate(radians: Double)
    case scale(x: Double, y: Double)
    case drawImage(name: String, at: LayoutPoint)
    case fillLinearGradient(path: [Path.Element], stops: [GradientStop], start: LayoutPoint, end: LayoutPoint)
    case fillRadialGradient(path: [Path.Element], stops: [GradientStop], center: LayoutPoint, startRadius: Double, endRadius: Double)
}

@MainActor
public struct GraphicsContext: Sendable {
    public struct Shading: Equatable, Hashable, Sendable {
        public enum Kind: Equatable, Hashable, Sendable {
            case color(ColorValue)
            case linearGradient(stops: [GradientStop], start: LayoutPoint, end: LayoutPoint)
            case radialGradient(stops: [GradientStop], center: LayoutPoint, startRadius: Double, endRadius: Double)
        }

        public let kind: Kind

        public var color: ColorValue {
            switch kind {
            case .color(let c): return c
            case .linearGradient(let stops, _, _): return stops.first?.color ?? .primary
            case .radialGradient(let stops, _, _, _): return stops.first?.color ?? .primary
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
            endPoint: CGPoint
        ) -> Shading {
            Shading(kind: .linearGradient(
                stops: gradient.stops,
                start: LayoutPoint(x: Double(startPoint.x), y: Double(startPoint.y)),
                end: LayoutPoint(x: Double(endPoint.x), y: Double(endPoint.y))
            ))
        }

        nonisolated public static func radialGradient(
            _ gradient: Gradient,
            center: CGPoint,
            startRadius: CGFloat,
            endRadius: CGFloat
        ) -> Shading {
            Shading(kind: .radialGradient(
                stops: gradient.stops,
                center: LayoutPoint(x: Double(center.x), y: Double(center.y)),
                startRadius: Double(startRadius),
                endRadius: Double(endRadius)
            ))
        }
    }

    public private(set) var commands: [CanvasDrawCommand] = []
    public var opacity: Double = 1.0

    nonisolated public init() {}

    public mutating func fill(_ path: Path, with shading: Shading) {
        switch shading.kind {
        case .color(var color):
            color.opacity *= opacity
            commands.append(.fill(path: path.elements, color: color))
        case .linearGradient(let stops, let start, let end):
            let scaled = stops.map { s -> GradientStop in
                var c = s.color
                c.opacity *= opacity
                return GradientStop(color: c, location: s.location)
            }
            commands.append(.fillLinearGradient(path: path.elements, stops: scaled, start: start, end: end))
        case .radialGradient(let stops, let center, let sr, let er):
            let scaled = stops.map { s -> GradientStop in
                var c = s.color
                c.opacity *= opacity
                return GradientStop(color: c, location: s.location)
            }
            commands.append(.fillRadialGradient(path: path.elements, stops: scaled, center: center, startRadius: sr, endRadius: er))
        }
    }

    public mutating func stroke(_ path: Path, with shading: Shading, lineWidth: Double = 1.0) {
        stroke(path, with: shading, style: StrokeStyle(lineWidth: lineWidth))
    }

    public mutating func stroke(_ path: Path, with shading: Shading, style: StrokeStyle) {
        var color = shading.color
        color.opacity *= opacity
        commands.append(.stroke(
            path: path.elements,
            color: color,
            lineWidth: style.lineWidth,
            dash: style.dash
        ))
    }

    public mutating func draw(_ text: Text, at point: LayoutPoint, color: Color = .primary, fontSize: Double = 14) {
        var resolved = color.value
        resolved.opacity *= opacity
        commands.append(.drawText(text: text.content, at: point, color: resolved, fontSize: fontSize))
    }

    public mutating func draw(_ text: Text, at point: CGPoint, anchor: UnitPoint = .center) {
        _ = anchor
        draw(text, at: LayoutPoint(x: Double(point.x), y: Double(point.y)))
    }

    public mutating func draw(_ image: Image, at point: CGPoint, anchor: UnitPoint = .center) {
        _ = anchor
        let name: String
        switch image.source {
        case .filePath(let p): name = p
        case .named(let n): name = n
        case .systemSymbol(let s): name = s
        case .url(let u): name = u
        case .data: name = ""
        }
        commands.append(.drawImage(name: name, at: LayoutPoint(x: Double(point.x), y: Double(point.y))))
    }

    public mutating func clip(to rect: LayoutRect) {
        commands.append(.clip(rect: rect))
    }

    public mutating func translateBy(x: CGFloat, y: CGFloat) {
        commands.append(.translate(x: Double(x), y: Double(y)))
    }

    public mutating func rotate(by angle: Angle) {
        commands.append(.rotate(radians: angle.radians))
    }

    public mutating func scaleBy(x: CGFloat, y: CGFloat) {
        commands.append(.scale(x: Double(x), y: Double(y)))
    }

    public mutating func drawLayer(content: (inout GraphicsContext) -> Void) {
        commands.append(.save)
        var sub = GraphicsContext()
        sub.opacity = opacity
        content(&sub)
        commands.append(contentsOf: sub.commands)
        commands.append(.restore)
    }
}

// MARK: - Canvas View

public struct Canvas: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let opaque: Bool
    private let renderer: @MainActor (inout GraphicsContext, LayoutSize) -> Void

    nonisolated public init(
        opaque: Bool = false,
        renderer: @escaping @MainActor (inout GraphicsContext, LayoutSize) -> Void
    ) {
        self.opaque = opaque
        self.renderer = renderer
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        let size = LayoutSize(
            width: modifiers.frame?.width ?? modifiers.frame?.idealWidth ?? 300,
            height: modifiers.frame?.height ?? modifiers.frame?.idealHeight ?? 200
        )
        var context = GraphicsContext()
        renderer(&context, size)

        var props = WidgetProperties()
        props.isOn = opaque
        props.canvasCommands = context.commands
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .canvas, properties: props)
        )
    }
}
