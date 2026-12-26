// More ways to write shapes and what fills them.

import Foundation

// MARK: Shapes by name

extension Shape where Self == RoundedRectangle {
    nonisolated public static func rect(cornerSize: CGSize, style: RoundedCornerStyle = .continuous) -> RoundedRectangle {
        RoundedRectangle(cornerSize: cornerSize, style: style)
    }
}

extension Shape where Self == UnevenRoundedRectangle {
    nonisolated public static func rect(cornerRadii: RectangleCornerRadii, style: RoundedCornerStyle = .continuous) -> UnevenRoundedRectangle {
        UnevenRoundedRectangle(cornerRadii: cornerRadii, style: style)
    }

    nonisolated public static func rect(
        topLeadingRadius: CGFloat = 0, bottomLeadingRadius: CGFloat = 0, bottomTrailingRadius: CGFloat = 0, topTrailingRadius: CGFloat = 0,
        style: RoundedCornerStyle = .continuous
    ) -> UnevenRoundedRectangle {
        UnevenRoundedRectangle(
            topLeadingRadius: topLeadingRadius, bottomLeadingRadius: bottomLeadingRadius,
            bottomTrailingRadius: bottomTrailingRadius, topTrailingRadius: topTrailingRadius, style: style
        )
    }
}

extension Capsule {
    /// Corners are round here in either style.
    nonisolated public init(style: RoundedCornerStyle) { self.init() }
}

extension Shape where Self == Capsule {
    nonisolated public static func capsule(style: RoundedCornerStyle) -> Capsule { Capsule(style: style) }
}

// MARK: Two shapes

/// What is left of two shapes in the same frame.
public struct _CombinedShape<First: Shape, Second: Shape>: Shape {
    enum Kind { case union, intersection, subtracting, symmetricDifference, lineIntersection, lineSubtraction }

    nonisolated(unsafe) var first: First
    nonisolated(unsafe) var second: Second
    let kind: Kind
    let eoFill: Bool

    nonisolated init(_ first: First, _ second: Second, _ kind: Kind, _ eoFill: Bool) {
        (self.first, self.second, self.kind, self.eoFill) = (first, second, kind, eoFill)
    }

    nonisolated public var animatableData: AnimatablePair<First.AnimatableData, Second.AnimatableData> {
        get { AnimatablePair(first.animatableData, second.animatableData) }
        set { (first.animatableData, second.animatableData) = (newValue.first, newValue.second) }
    }

    nonisolated public func path(in rect: CGRect) -> Path {
        let path = first.path(in: rect), other = second.path(in: rect)
        return switch kind {
        case .union: path.union(other, eoFill: eoFill)
        case .intersection: path.intersection(other, eoFill: eoFill)
        case .subtracting: path.subtracting(other, eoFill: eoFill)
        case .symmetricDifference: path.symmetricDifference(other, eoFill: eoFill)
        case .lineIntersection: path.lineIntersection(other, eoFill: eoFill)
        case .lineSubtraction: path.lineSubtraction(other, eoFill: eoFill)
        }
    }
}

extension Shape {
    nonisolated public func union<T: Shape>(_ other: T, eoFill: Bool = false) -> _CombinedShape<Self, T> { _CombinedShape(self, other, .union, eoFill) }
    nonisolated public func intersection<T: Shape>(_ other: T, eoFill: Bool = false) -> _CombinedShape<Self, T> { _CombinedShape(self, other, .intersection, eoFill) }
    nonisolated public func subtracting<T: Shape>(_ other: T, eoFill: Bool = false) -> _CombinedShape<Self, T> { _CombinedShape(self, other, .subtracting, eoFill) }
    nonisolated public func symmetricDifference<T: Shape>(_ other: T, eoFill: Bool = false) -> _CombinedShape<Self, T> {
        _CombinedShape(self, other, .symmetricDifference, eoFill)
    }
    nonisolated public func lineIntersection<T: Shape>(_ other: T, eoFill: Bool = false) -> _CombinedShape<Self, T> {
        _CombinedShape(self, other, .lineIntersection, eoFill)
    }
    nonisolated public func lineSubtraction<T: Shape>(_ other: T, eoFill: Bool = false) -> _CombinedShape<Self, T> {
        _CombinedShape(self, other, .lineSubtraction, eoFill)
    }
}

// MARK: Levels of a style

extension ShapeStyle {
    /// A weaker one of the same color.
    nonisolated public var secondary: OpacityShapeStyle<Self> { opacity(0.5) }
    nonisolated public var tertiary: OpacityShapeStyle<Self> { opacity(0.25) }
    nonisolated public var quaternary: OpacityShapeStyle<Self> { opacity(0.18) }
    nonisolated public var quinary: OpacityShapeStyle<Self> { opacity(0.18) }

    /// How the style's color is mixed with what is behind it. Hosts can't do that for a style yet.
    @_disfavoredOverload // a Color is a view first
    nonisolated public func blendMode(_ mode: BlendMode) -> AnyShapeStyle {
        if mode != .normal { _hasNoEffectYet() }
        return AnyShapeStyle(self)
    }
}

extension FillShapeStyle {
    nonisolated public var secondary: OpacityShapeStyle<Self> { opacity(0.8) }
    nonisolated public var tertiary: OpacityShapeStyle<Self> { opacity(0.5) }
    nonisolated public var quaternary: OpacityShapeStyle<Self> { opacity(0.3) }
    nonisolated public var quinary: OpacityShapeStyle<Self> { opacity(0.2) }
}

extension HierarchicalShapeStyle {
    nonisolated public static let quinary = HierarchicalShapeStyle(level: 5)
}

extension ShapeStyle where Self == HierarchicalShapeStyle {
    nonisolated public static var primary: HierarchicalShapeStyle { .init(level: 1) }
    nonisolated public static var secondary: HierarchicalShapeStyle { .init(level: 2) }
    nonisolated public static var tertiary: HierarchicalShapeStyle { .init(level: 3) }
    nonisolated public static var quinary: HierarchicalShapeStyle { .init(level: 5) }
}

extension Material {
    public static let ultraThin = ultraThinMaterial
    public static let thin = thinMaterial
    public static let regular = regularMaterial
    public static let thick = thickMaterial
    public static let ultraThick = ultraThickMaterial
}

/// Whether materials look different in a window that isn't active. Here they never do.
public struct MaterialActiveAppearance: Equatable, Sendable {
    private let name: String
    public static let automatic = MaterialActiveAppearance(name: "automatic")
    public static let active = MaterialActiveAppearance(name: "active")
    public static let inactive = MaterialActiveAppearance(name: "inactive")
    public static let matchWindow = MaterialActiveAppearance(name: "matchWindow")
}

private struct MaterialActiveAppearanceKey: EnvironmentKey { static var defaultValue: MaterialActiveAppearance { .automatic } }

extension EnvironmentValues {
    public var materialActiveAppearance: MaterialActiveAppearance {
        get { self[MaterialActiveAppearanceKey.self] }
        set { self[MaterialActiveAppearanceKey.self] = newValue }
    }
}

extension View {
    nonisolated public func materialActiveAppearance(_ appearance: MaterialActiveAppearance) -> some View {
        transformEnvironment(\.materialActiveAppearance) { $0 = appearance }
    }
}

extension Material {
    /// Every material looks active here.
    nonisolated public func materialActiveAppearance(_ appearance: MaterialActiveAppearance) -> Material { self }
}

// MARK: Gradients by name

extension ShapeStyle where Self == LinearGradient {
    nonisolated public static func linearGradient(_ gradient: Gradient, startPoint: UnitPoint, endPoint: UnitPoint) -> LinearGradient {
        LinearGradient(gradient: gradient, startPoint: startPoint, endPoint: endPoint)
    }
    nonisolated public static func linearGradient(colors: [Color], startPoint: UnitPoint, endPoint: UnitPoint) -> LinearGradient {
        linearGradient(Gradient(colors: colors), startPoint: startPoint, endPoint: endPoint)
    }
    nonisolated public static func linearGradient(stops: [Gradient.Stop], startPoint: UnitPoint, endPoint: UnitPoint) -> LinearGradient {
        linearGradient(Gradient(stops: stops), startPoint: startPoint, endPoint: endPoint)
    }
}

extension ShapeStyle where Self == RadialGradient {
    nonisolated public static func radialGradient(_ gradient: Gradient, center: UnitPoint = .center, startRadius: CGFloat = 0, endRadius: CGFloat) -> RadialGradient {
        RadialGradient(gradient: gradient, center: center, startRadius: Double(startRadius), endRadius: Double(endRadius))
    }
    nonisolated public static func radialGradient(colors: [Color], center: UnitPoint = .center, startRadius: CGFloat, endRadius: CGFloat) -> RadialGradient {
        radialGradient(Gradient(colors: colors), center: center, startRadius: startRadius, endRadius: endRadius)
    }
    nonisolated public static func radialGradient(stops: [Gradient.Stop], center: UnitPoint = .center, startRadius: CGFloat, endRadius: CGFloat) -> RadialGradient {
        radialGradient(Gradient(stops: stops), center: center, startRadius: startRadius, endRadius: endRadius)
    }
}

extension ShapeStyle where Self == EllipticalGradient {
    nonisolated public static func ellipticalGradient(
        _ gradient: Gradient, center: UnitPoint = .center, startRadiusFraction: CGFloat = 0, endRadiusFraction: CGFloat = 0.5
    ) -> EllipticalGradient {
        EllipticalGradient(gradient: gradient, center: center, startRadiusFraction: startRadiusFraction, endRadiusFraction: endRadiusFraction)
    }
    nonisolated public static func ellipticalGradient(
        colors: [Color], center: UnitPoint = .center, startRadiusFraction: CGFloat = 0, endRadiusFraction: CGFloat = 0.5
    ) -> EllipticalGradient {
        ellipticalGradient(Gradient(colors: colors), center: center, startRadiusFraction: startRadiusFraction, endRadiusFraction: endRadiusFraction)
    }
    nonisolated public static func ellipticalGradient(
        stops: [Gradient.Stop], center: UnitPoint = .center, startRadiusFraction: CGFloat = 0, endRadiusFraction: CGFloat = 0.5
    ) -> EllipticalGradient {
        ellipticalGradient(Gradient(stops: stops), center: center, startRadiusFraction: startRadiusFraction, endRadiusFraction: endRadiusFraction)
    }
}

extension ShapeStyle where Self == AngularGradient {
    nonisolated public static func angularGradient(_ gradient: Gradient, center: UnitPoint = .center, startAngle: Angle, endAngle: Angle) -> AngularGradient {
        AngularGradient(gradient: gradient, center: center, startAngle: startAngle, endAngle: endAngle)
    }
    nonisolated public static func angularGradient(colors: [Color], center: UnitPoint, startAngle: Angle, endAngle: Angle) -> AngularGradient {
        angularGradient(Gradient(colors: colors), center: center, startAngle: startAngle, endAngle: endAngle)
    }
    nonisolated public static func angularGradient(stops: [Gradient.Stop], center: UnitPoint, startAngle: Angle, endAngle: Angle) -> AngularGradient {
        angularGradient(Gradient(stops: stops), center: center, startAngle: startAngle, endAngle: endAngle)
    }
    nonisolated public static func conicGradient(_ gradient: Gradient, center: UnitPoint = .center, angle: Angle = Angle(radians: 0)) -> AngularGradient {
        angularGradient(gradient, center: center, startAngle: angle, endAngle: angle + Angle(degrees: 360))
    }
    nonisolated public static func conicGradient(colors: [Color], center: UnitPoint, angle: Angle = Angle(radians: 0)) -> AngularGradient {
        conicGradient(Gradient(colors: colors), center: center, angle: angle)
    }
    nonisolated public static func conicGradient(stops: [Gradient.Stop], center: UnitPoint, angle: Angle = Angle(radians: 0)) -> AngularGradient {
        conicGradient(Gradient(stops: stops), center: center, angle: angle)
    }
}
