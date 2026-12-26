// Gradients (LinearGradient, RadialGradient), Shape.stroke, live .border/.shadow,
// withAnimation/.animation/.transition hooks, and full Accessibility modifiers.

// MARK: - Gradients

public struct GradientStop: Equatable, Hashable, Sendable, Codable {
    public var color: ColorValue
    public var location: Double

    @_disfavoredOverload // so .red is a Color
    nonisolated public init(color: ColorValue, location: Double) {
        self.color = color
        self.location = location
    }

    nonisolated public init(color: Color, location: Double) {
        self.color = color.value
        self.location = location
    }
}

public struct Gradient: Equatable, Hashable, Sendable {
    public var stops: [GradientStop]

    nonisolated public init(stops: [GradientStop]) {
        self.stops = stops
    }

    nonisolated public init(colors: [Color]) {
        if colors.count <= 1 {
            self.stops = colors.map { GradientStop(color: $0, location: 0) }
        } else {
            let denom = Double(colors.count - 1)
            self.stops = colors.enumerated().map { idx, color in
                GradientStop(color: color, location: Double(idx) / denom)
            }
        }
    }
}

public struct LinearGradient: _BuiltinView, Equatable, Sendable {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated public let gradient: Gradient
    nonisolated public let startPoint: UnitPoint
    nonisolated public let endPoint: UnitPoint

    nonisolated public init(gradient: Gradient, startPoint: UnitPoint, endPoint: UnitPoint) {
        self.gradient = gradient
        self.startPoint = startPoint
        self.endPoint = endPoint
    }

    nonisolated public init(colors: [Color], startPoint: UnitPoint, endPoint: UnitPoint) {
        self.gradient = Gradient(colors: colors)
        self.startPoint = startPoint
        self.endPoint = endPoint
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.gradientStops = gradient.stops
        props.gradientStart = startPoint
        props.gradientEnd = endPoint
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .linearGradient, properties: props)
        )
    }
}

public struct RadialGradient: _BuiltinView, Equatable, Sendable {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated public let gradient: Gradient
    nonisolated public let center: UnitPoint
    nonisolated public let startRadius: Double
    nonisolated public let endRadius: Double

    nonisolated public init(gradient: Gradient, center: UnitPoint, startRadius: Double, endRadius: Double) {
        self.gradient = gradient
        self.center = center
        self.startRadius = startRadius
        self.endRadius = endRadius
    }

    nonisolated public init(colors: [Color], center: UnitPoint, startRadius: Double, endRadius: Double) {
        self.gradient = Gradient(colors: colors)
        self.center = center
        self.startRadius = startRadius
        self.endRadius = endRadius
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.gradientStops = gradient.stops
        props.gradientStart = center
        props.rangeLower = startRadius
        props.rangeUpper = endRadius
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .radialGradient, properties: props)
        )
    }
}

// MARK: - Shape.stroke

public struct StrokedShapeView<S: Shape>: _BuiltinView, Animatable {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated(unsafe) public private(set) var shape: S
    nonisolated public var animatableData: S.AnimatableData {
        get { shape.animatableData }
        set { shape.animatableData = newValue }
    }
    public let strokeColor: ColorValue
    public let lineWidth: Double
    public let fillColor: ColorValue?
    public let gradientStops: [GradientStop]?
    public let gradientStart: UnitPoint?
    public let gradientEnd: UnitPoint?
    var paint: _ShapePaint?
    var strokePaint: _ShapePaint?
    var dash: [Double] = []
    var ends: StrokeEnds?

    public init(
        shape: S,
        strokeColor: ColorValue,
        lineWidth: Double,
        fillColor: ColorValue? = nil,
        gradientStops: [GradientStop]? = nil,
        gradientStart: UnitPoint? = nil,
        gradientEnd: UnitPoint? = nil
    ) {
        self.shape = shape
        self.strokeColor = strokeColor
        self.lineWidth = lineWidth
        self.fillColor = fillColor
        self.gradientStops = gradientStops
        self.gradientStart = gradientStart
        self.gradientEnd = gradientEnd
    }

    public func fill<ST: ShapeStyle>(_ content: ST) -> StrokedShapeView<S> {
        let linear = content as? LinearGradient
        var view = StrokedShapeView(
            shape: shape,
            strokeColor: strokeColor,
            lineWidth: lineWidth,
            fillColor: linear?.gradient.stops.first?.color ?? content.resolvedColorValue ?? .primary,
            gradientStops: linear?.gradient.stops,
            gradientStart: linear?.startPoint,
            gradientEnd: linear?.endPoint
        )
        if linear == nil { view.paint = (content as? any _PaintingStyle)?.paint }
        view.strokePaint = strokePaint
        view.dash = dash
        view.ends = ends
        return view
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var modifiers = modifiers
        if fillColor == nil, gradientStops == nil, paint == nil { modifiers.letTouchesThrough() }
        let fillPaint = paint ?? gradientStops.map {
            _ShapePaint(kind: .linear, stops: $0, start: gradientStart ?? .top, end: gradientEnd ?? .bottom)
        }
        let followsContainer = shape is ContainerRelativeShape && environment.containerShape != nil
        if !(shape is Path), shape.isDrawn(in: modifiers.frame) || followsContainer || paint != nil || strokePaint != nil || !dash.isEmpty {
            _ShapeDrawing(
                path: shape.outline(following: environment), fill: fillColor, paint: fillPaint,
                stroke: strokeColor, strokePaint: strokePaint, lineWidth: lineWidth, dash: dash, ends: ends
            )
            .reconcile(into: node, reconciler: reconciler, environment: environment, modifiers: modifiers)
            return
        }
        var props = WidgetProperties()
        props.shapeKind = shape.shapeKind
        props.cornerRadius = shape.shapeCornerRadius
        if let path = shape as? Path {
            var commands: [CanvasDrawCommand] = []
            let box = path.boundingRect
            if fillColor != nil || fillPaint != nil {
                let paint = fillPaint ?? _ShapePaint(color: fillColor ?? .primary)
                commands += paint.commands(path.elements, placed: paint.placed(in: box))
            }
            let paint = strokePaint ?? _ShapePaint(color: strokeColor)
            commands += paint.commands(
                path.elements, placed: paint.placed(in: box),
                stroke: CanvasStroke(lineWidth: lineWidth, dash: dash, ends: ends)
            )
            props.canvasCommands = commands
            modifiers.applying(to: &props, environment: environment)
            _ = reconciler.upsertWidget(
                on: node,
                descriptor: WidgetDescriptor(kind: .canvas, properties: props)
            )
            return
        }
        if let stops = gradientStops, stops.count >= 2 {
            props.gradientStops = stops
            props.gradientStart = gradientStart
            props.gradientEnd = gradientEnd
            props.color = nil
        } else {
            props.color = fillColor
        }
        props.strokeColor = strokeColor
        props.strokeWidth = lineWidth
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .shape, properties: props)
        )
    }
}

public extension Shape {
    /// The outline alone, in the primary color.
    func stroke(lineWidth: CGFloat = 1, antialiased: Bool = true) -> StrokedShapeView<Self> { stroke(Color.primary, lineWidth: lineWidth) }

    func stroke(style: StrokeStyle, antialiased: Bool = true) -> StrokedShapeView<Self> { stroke(Color.primary, style: style) }

    func strokeBorder(lineWidth: CGFloat = 1, antialiased: Bool = true) -> StrokedShapeView<Self> { stroke(Color.primary, lineWidth: lineWidth) }

    func strokeBorder(style: StrokeStyle, antialiased: Bool = true) -> StrokedShapeView<Self> { stroke(Color.primary, style: style) }

    func stroke<S: ShapeStyle>(_ content: S, lineWidth: CGFloat = 1, antialiased: Bool = true) -> StrokedShapeView<Self> {
        stroke(content, style: StrokeStyle(lineWidth: lineWidth))
    }

    func stroke<S: ShapeStyle>(_ content: S, style: StrokeStyle, antialiased: Bool = true) -> StrokedShapeView<Self> {
        var view = StrokedShapeView(
            shape: self, strokeColor: content.resolvedColorValue ?? .primary, lineWidth: Double(style.lineWidth)
        )
        view.strokePaint = (content as? any _PaintingStyle)?.paint
        view.dash = style.dash
        view.ends = StrokeEnds(style)
        return view
    }

    func strokeBorder<S: ShapeStyle>(_ content: S, lineWidth: CGFloat = 1, antialiased: Bool = true) -> StrokedShapeView<Self> {
        _ = antialiased
        return stroke(content, lineWidth: lineWidth)
    }

    func strokeBorder<S: ShapeStyle>(_ content: S, style: StrokeStyle, antialiased: Bool = true) -> StrokedShapeView<Self> {
        _ = antialiased
        return stroke(content, style: style)
    }
}

// MARK: - Live Styling, Animation & Accessibility View Modifiers

public extension View {
    func border(_ color: Color, width: Double = 1) -> ModifierView<Self> {
        ModifierView(content: self) {
            $0.borderColor = color.value
            $0.borderWidth = width
        }
    }

    func border<S: ShapeStyle>(_ content: S, width: Double = 1) -> ModifierView<Self> {
        ModifierView(content: self) {
            $0.borderColor = content.resolvedColorValue
            $0.borderWidth = width
        }
    }

    func shadow(
        color: Color = .black,
        radius: Double,
        x: Double = 0,
        y: Double = 0
    ) -> ModifierView<Self> {
        ModifierView(content: self) {
            $0.shadowColor = color.value
            $0.shadowRadius = radius
            $0.shadowX = x
            $0.shadowY = y
        }
    }

    func animation<V: Equatable>(_ animation: Animation?, value: V) -> ValueAnimationModifierView<Self, V> {
        ValueAnimationModifierView(content: self, animation: animation, value: value)
    }

    func accessibilityHint(_ hint: String) -> ModifierView<Self> {
        ModifierView(content: self) { $0.accessibilityHint = hint }
    }

    func accessibilityValue(_ value: String) -> ModifierView<Self> {
        ModifierView(content: self) { $0.accessibilityValue = value }
    }

    func accessibilityHidden(_ hidden: Bool) -> ModifierView<Self> {
        ModifierView(content: self) { $0.accessibilityHidden = hidden }
    }

    func accessibilityIdentifier(_ identifier: String) -> ModifierView<Self> {
        ModifierView(content: self) { $0.accessibilityIdentifier = identifier }
    }
}
