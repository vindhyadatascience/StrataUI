// Gradients (LinearGradient, RadialGradient), Shape.stroke, live .border/.shadow,
// withAnimation/.animation/.transition hooks, and full Accessibility modifiers.

// MARK: - Gradients

public struct GradientStop: Equatable, Hashable, Sendable, Codable {
    public var color: ColorValue
    public var location: Double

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

public struct StrokedShapeView<S: Shape>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let shape: S
    public let strokeColor: ColorValue
    public let lineWidth: Double
    public let fillColor: ColorValue?
    public let gradientStops: [GradientStop]?
    public let gradientStart: UnitPoint?
    public let gradientEnd: UnitPoint?
    var dash: [Double] = []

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
        view.dash = dash
        return view
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        if shape.isDrawn(in: modifiers.frame) || !dash.isEmpty {
            _ShapeDrawing(
                path: { shape.path(in: $0) }, fill: fillColor, stops: gradientStops ?? [],
                start: gradientStart ?? .top, end: gradientEnd ?? .bottom,
                stroke: strokeColor, lineWidth: lineWidth, dash: dash
            )
            .reconcile(into: node, reconciler: reconciler, environment: environment, modifiers: modifiers)
            return
        }
        var props = WidgetProperties()
        props.shapeKind = shape.shapeKind
        props.cornerRadius = shape.shapeCornerRadius
        if let path = shape as? Path {
            var commands: [CanvasDrawCommand] = []
            if let fillColor {
                commands.append(.fill(path: path.elements, color: fillColor))
            }
            commands.append(.stroke(path: path.elements, color: strokeColor, lineWidth: lineWidth, dash: []))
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
    nonisolated func inset(by amount: CGFloat) -> Self {
        _ = amount
        return self
    }

    /// The outline alone, in the primary color.
    func stroke(lineWidth: CGFloat = 1) -> StrokedShapeView<Self> { stroke(Color.primary, lineWidth: lineWidth) }

    func stroke(style: StrokeStyle) -> StrokedShapeView<Self> { stroke(Color.primary, style: style) }

    func stroke<S: ShapeStyle>(_ content: S, lineWidth: CGFloat = 1) -> StrokedShapeView<Self> {
        StrokedShapeView(shape: self, strokeColor: content.resolvedColorValue ?? .primary, lineWidth: Double(lineWidth))
    }

    func stroke<S: ShapeStyle>(_ content: S, style: StrokeStyle) -> StrokedShapeView<Self> {
        var view = StrokedShapeView(
            shape: self, strokeColor: content.resolvedColorValue ?? .primary, lineWidth: Double(style.lineWidth)
        )
        view.dash = style.dash.map { Double($0) }
        return view
    }

    func strokeBorder<S: ShapeStyle>(_ content: S, lineWidth: CGFloat = 1, antialiased: Bool = true) -> StrokedShapeView<Self> {
        _ = antialiased
        return StrokedShapeView(shape: self, strokeColor: content.resolvedColorValue ?? .primary, lineWidth: Double(lineWidth))
    }

    func strokeBorder<S: ShapeStyle>(_ content: S, style: StrokeStyle, antialiased: Bool = true) -> StrokedShapeView<Self> {
        _ = antialiased
        return stroke(content, style: style)
    }
}

// MARK: - Animation Transaction Helper

@MainActor
public final class AnimationContext {
    public static let shared = AnimationContext()
    public private(set) var currentAnimation: Animation?
    /// The animation of the last `withAnimation` / `withTransaction` since the backend last
    /// flushed: the state changes it wrapped re-render in the next batch, which that animation
    /// applies to (backends read it with `takePendingBatchAnimation()`).
    public private(set) var pendingBatchAnimation: Animation?

    /// Returns and clears the animation for the batch being flushed.
    public func takePendingBatchAnimation() -> Animation? {
        defer { pendingBatchAnimation = nil }
        return pendingBatchAnimation
    }

    func perform<Result>(_ animation: Animation?, _ body: () throws -> Result) rethrows -> Result {
        let previous = currentAnimation
        currentAnimation = animation
        if let animation { pendingBatchAnimation = animation }
        defer { currentAnimation = previous }
        return try body()
    }
}

public struct AnimationCompletionCriteria: Equatable, Hashable, Sendable {
    public let rawValue: String

    nonisolated public init(_ rawValue: String) {
        self.rawValue = rawValue
    }

    nonisolated public static let logicallyComplete = AnimationCompletionCriteria("logicallyComplete")
    nonisolated public static let removed = AnimationCompletionCriteria("removed")
}

@MainActor
public func withAnimation<Result>(
    _ animation: Animation? = .default,
    _ body: () throws -> Result
) rethrows -> Result {
    try AnimationContext.shared.perform(animation, body)
}

@MainActor
public func withAnimation<Result>(
    _ animation: Animation? = .default,
    completionCriteria: AnimationCompletionCriteria = .logicallyComplete,
    _ body: () throws -> Result,
    completion: @escaping @MainActor () -> Void
) rethrows -> Result {
    _ = completionCriteria
    let result = try AnimationContext.shared.perform(animation, body)
    completion()
    return result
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

    func transition(_ t: AnyTransition) -> ModifierView<Self> {
        ModifierView(content: self) {
            $0.transitionName = t.name
        }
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
