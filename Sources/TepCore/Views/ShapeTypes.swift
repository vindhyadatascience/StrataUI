// Shapes made from other shapes, and rectangles whose corners follow their container's.

import Foundation

/// A shape whose outline depends on the views around it.
@MainActor
protocol _EnvironmentShape { func path(in rect: CGRect, environment: EnvironmentValues) -> Path }

extension Shape {
    @MainActor
    func outline(in rect: CGRect, _ environment: EnvironmentValues) -> Path {
        (self as? any _EnvironmentShape)?.path(in: rect, environment: environment) ?? path(in: rect)
    }

    nonisolated public static var role: ShapeRole { .fill }
}

public enum ShapeRole: Hashable, Sendable { case fill, stroke, separator }

/// Any shape. A change of the shape inside isn't animated.
public struct AnyShape: Shape, _EnvironmentShape, @unchecked Sendable {
    nonisolated(unsafe) let base: any Shape

    nonisolated public init<S: Shape>(_ shape: S) { base = (shape as? AnyShape)?.base ?? shape }

    // A native box only shows what the shape says of itself.
    nonisolated public var shapeKind: String { base is Path || base.isDrawn(in: nil) ? "custom" : base.shapeKind }
    nonisolated public var shapeCornerRadius: Double? { base.shapeCornerRadius }
    nonisolated public func path(in rect: CGRect) -> Path { base.path(in: rect) }
    func path(in rect: CGRect, environment: EnvironmentValues) -> Path { base.outline(in: rect, environment) }
}

public struct OffsetShape<Content: Shape>: Shape, _EnvironmentShape {
    nonisolated(unsafe) public var shape: Content
    nonisolated(unsafe) public var offset: CGSize

    nonisolated public init(shape: Content, offset: CGSize) { (self.shape, self.offset) = (shape, offset) }

    nonisolated public var animatableData: AnimatablePair<Content.AnimatableData, AnimatablePair<CGFloat, CGFloat>> {
        get { AnimatablePair(shape.animatableData, AnimatablePair(offset.width, offset.height)) }
        set {
            shape.animatableData = newValue.first
            offset = CGSize(width: newValue.second.first, height: newValue.second.second)
        }
    }

    nonisolated public func path(in rect: CGRect) -> Path { shape.path(in: rect).offsetBy(dx: offset.width, dy: offset.height) }
    func path(in rect: CGRect, environment: EnvironmentValues) -> Path { shape.outline(in: rect, environment).offsetBy(dx: offset.width, dy: offset.height) }
}

public struct ScaledShape<Content: Shape>: Shape {
    nonisolated(unsafe) public var shape: Content
    nonisolated(unsafe) public var scale: CGSize
    nonisolated(unsafe) public var anchor: UnitPoint

    nonisolated public init(shape: Content, scale: CGSize, anchor: UnitPoint = .center) { (self.shape, self.scale, self.anchor) = (shape, scale, anchor) }

    nonisolated public var animatableData: AnimatablePair<Content.AnimatableData, AnimatablePair<CGFloat, CGFloat>> {
        get { AnimatablePair(shape.animatableData, AnimatablePair(scale.width, scale.height)) }
        set {
            shape.animatableData = newValue.first
            scale = CGSize(width: newValue.second.first, height: newValue.second.second)
        }
    }

    nonisolated public func path(in rect: CGRect) -> Path {
        let x = rect.minX + CGFloat(anchor.x) * rect.width, y = rect.minY + CGFloat(anchor.y) * rect.height
        return shape.path(in: rect).applying(CGAffineTransform(translationX: x, y: y).scaledBy(x: scale.width, y: scale.height).translatedBy(x: -x, y: -y))
    }
}

public struct TransformedShape<Content: Shape>: Shape {
    nonisolated(unsafe) public var shape: Content
    nonisolated(unsafe) public var transform: CGAffineTransform

    nonisolated public init(shape: Content, transform: CGAffineTransform) { (self.shape, self.transform) = (shape, transform) }

    nonisolated public var animatableData: Content.AnimatableData {
        get { shape.animatableData }
        set { shape.animatableData = newValue }
    }

    nonisolated public func path(in rect: CGRect) -> Path { shape.path(in: rect).applying(transform) }
}

/// A shape in a rectangle of its own size.
public struct _SizedShape<Content: Shape>: Shape {
    nonisolated(unsafe) var shape: Content
    nonisolated(unsafe) var size: CGSize
    let anchor: UnitPoint

    nonisolated public var animatableData: AnimatablePair<Content.AnimatableData, AnimatablePair<CGFloat, CGFloat>> {
        get { AnimatablePair(shape.animatableData, AnimatablePair(size.width, size.height)) }
        set {
            shape.animatableData = newValue.first
            size = CGSize(width: newValue.second.first, height: newValue.second.second)
        }
    }

    nonisolated public func path(in rect: CGRect) -> Path {
        shape.path(in: CGRect(
            x: rect.minX + CGFloat(anchor.x) * (rect.width - size.width), y: rect.minY + CGFloat(anchor.y) * (rect.height - size.height),
            width: size.width, height: size.height
        ))
    }
}

/// A shape in a smaller rectangle.
public struct _InsetShape<Content: Shape>: InsettableShape {
    nonisolated(unsafe) var shape: Content
    nonisolated(unsafe) var amount: CGFloat

    nonisolated public var animatableData: AnimatablePair<Content.AnimatableData, CGFloat> {
        get { AnimatablePair(shape.animatableData, amount) }
        set { (shape.animatableData, amount) = (newValue.first, newValue.second) }
    }

    nonisolated public func path(in rect: CGRect) -> Path {
        // Too much of an inset leaves nothing, in the middle.
        let x = min(amount, rect.width / 2), y = min(amount, rect.height / 2)
        return shape.path(in: CGRect(x: rect.minX + x, y: rect.minY + y, width: rect.width - 2 * x, height: rect.height - 2 * y))
    }

    nonisolated public func inset(by amount: CGFloat) -> _InsetShape {
        guard let rounded = shape as? RoundedRectangle, let smaller = rounded.withRadius(insetBy: amount) as? Content else {
            return _InsetShape(shape: shape, amount: self.amount + amount)
        }
        return _InsetShape(shape: smaller, amount: self.amount + amount)
    }
}

extension RoundedRectangle {
    /// A smaller radius keeps the edges parallel.
    nonisolated func withRadius(insetBy amount: CGFloat) -> RoundedRectangle {
        RoundedRectangle(cornerRadius: max(0, CGFloat(cornerRadius) - amount), style: style)
    }
}

public extension Shape {
    nonisolated func offset(_ offset: CGSize) -> OffsetShape<Self> { OffsetShape(shape: self, offset: offset) }
    nonisolated func offset(_ offset: CGPoint) -> OffsetShape<Self> { OffsetShape(shape: self, offset: CGSize(width: offset.x, height: offset.y)) }
    nonisolated func offset(x: CGFloat = 0, y: CGFloat = 0) -> OffsetShape<Self> { OffsetShape(shape: self, offset: CGSize(width: x, height: y)) }

    nonisolated func scale(x: CGFloat = 1, y: CGFloat = 1, anchor: UnitPoint = .center) -> ScaledShape<Self> {
        ScaledShape(shape: self, scale: CGSize(width: x, height: y), anchor: anchor)
    }

    nonisolated func scale(_ scale: CGFloat, anchor: UnitPoint = .center) -> ScaledShape<Self> {
        ScaledShape(shape: self, scale: CGSize(width: scale, height: scale), anchor: anchor)
    }

    nonisolated func transform(_ transform: CGAffineTransform) -> TransformedShape<Self> { TransformedShape(shape: self, transform: transform) }

    nonisolated func size(_ size: CGSize, anchor: UnitPoint = .topLeading) -> _SizedShape<Self> { _SizedShape(shape: self, size: size, anchor: anchor) }

    nonisolated func size(width: CGFloat, height: CGFloat, anchor: UnitPoint = .topLeading) -> _SizedShape<Self> {
        _SizedShape(shape: self, size: CGSize(width: width, height: height), anchor: anchor)
    }
}

// MARK: Corners

extension Edge {
    public enum Corner: Int8, Hashable, CaseIterable, Sendable {
        case topLeading, topTrailing, bottomLeading, bottomTrailing

        public struct Set: OptionSet, Hashable, Sendable {
            public let rawValue: Int8
            nonisolated public init(rawValue: Int8) { self.rawValue = rawValue }
            nonisolated public init(_ corner: Corner) { rawValue = 1 << corner.rawValue }
            nonisolated public static let none = Set([])
            nonisolated public static let topLeading = Set(.topLeading), topTrailing = Set(.topTrailing)
            nonisolated public static let bottomLeading = Set(.bottomLeading), bottomTrailing = Set(.bottomTrailing)
            nonisolated public static let top: Set = [.topLeading, .topTrailing], bottom: Set = [.bottomLeading, .bottomTrailing]
            nonisolated public static let leading: Set = [.topLeading, .bottomLeading], trailing: Set = [.topTrailing, .bottomTrailing]
            nonisolated public static let all: Set = [.top, .bottom]
            nonisolated public func contains(_ corner: Corner) -> Bool { rawValue & (1 << corner.rawValue) != 0 }
        }

        /// A radius, or the one that fits the container's corner.
        public struct Style: Hashable, Sendable, ExpressibleByFloatLiteral, ExpressibleByIntegerLiteral {
            /// For a concentric corner the least radius.
            let radius: CGFloat
            let isConcentric: Bool

            nonisolated init(radius: CGFloat, isConcentric: Bool) { (self.radius, self.isConcentric) = (radius, isConcentric) }
            nonisolated public init(floatLiteral value: Double) { self.init(radius: CGFloat(value), isConcentric: false) }
            nonisolated public init(integerLiteral value: Int) { self.init(radius: CGFloat(value), isConcentric: false) }
            nonisolated public static func fixed(_ radius: CGFloat) -> Style { Style(radius: radius, isConcentric: false) }
            nonisolated public static var concentric: Style { Style(radius: 0, isConcentric: true) }
            nonisolated public static func concentric(minimum: Style? = nil) -> Style { Style(radius: minimum?.radius ?? 0, isConcentric: true) }

            nonisolated func resolved(_ container: CGFloat) -> CGFloat { isConcentric ? max(radius, container) : radius }
        }
    }
}

public struct RoundedRectangularShapeCorners: Hashable, Sendable {
    public var topLeading: Edge.Corner.Style
    public var topTrailing: Edge.Corner.Style
    public var bottomLeading: Edge.Corner.Style
    public var bottomTrailing: Edge.Corner.Style

    nonisolated public init(
        topLeading: Edge.Corner.Style = 0, topTrailing: Edge.Corner.Style = 0,
        bottomLeading: Edge.Corner.Style = 0, bottomTrailing: Edge.Corner.Style = 0
    ) {
        (self.topLeading, self.topTrailing, self.bottomLeading, self.bottomTrailing) = (topLeading, topTrailing, bottomLeading, bottomTrailing)
    }

    nonisolated public init(all: Edge.Corner.Style) { self.init(topLeading: all, topTrailing: all, bottomLeading: all, bottomTrailing: all) }
    nonisolated public static func fixed(_ radius: CGFloat) -> Self { Self(all: .fixed(radius)) }
    nonisolated public static var concentric: Self { Self(all: .concentric) }
    nonisolated public static func concentric(minimum: Edge.Corner.Style? = nil) -> Self { Self(all: .concentric(minimum: minimum)) }

    nonisolated public subscript(corner: Edge.Corner) -> Edge.Corner.Style {
        switch corner {
        case .topLeading: topLeading
        case .topTrailing: topTrailing
        case .bottomLeading: bottomLeading
        case .bottomTrailing: bottomTrailing
        }
    }
}

/// A shape that is a rectangle with corners that may be round.
public protocol RoundedRectangularShape: InsettableShape {
    typealias Corners = RoundedRectangularShapeCorners
    nonisolated func corners(in size: CGSize?) -> Corners?
}

extension Rectangle: RoundedRectangularShape { nonisolated public func corners(in size: CGSize?) -> Corners? { .fixed(0) } }
extension RoundedRectangle: RoundedRectangularShape { nonisolated public func corners(in size: CGSize?) -> Corners? { .fixed(CGFloat(cornerRadius)) } }

extension Capsule: RoundedRectangularShape {
    nonisolated public func corners(in size: CGSize?) -> Corners? { size.map { .fixed(min($0.width, $0.height) / 2) } }
}

extension UnevenRoundedRectangle: RoundedRectangularShape {
    nonisolated public func corners(in size: CGSize?) -> Corners? {
        Corners(
            topLeading: .fixed(cornerRadii.topLeading), topTrailing: .fixed(cornerRadii.topTrailing),
            bottomLeading: .fixed(cornerRadii.bottomLeading), bottomTrailing: .fixed(cornerRadii.bottomTrailing)
        )
    }
}

/// A rectangle whose corners fit the ones of the `containerShape` around it. They have the container's
/// radius: how far away its edges are isn't known here, so give an inner one its padding with
/// `inset(by:)` for parallel edges.
public struct ConcentricRectangle: RoundedRectangularShape, _EnvironmentShape {
    public typealias Style = Edge.Corner.Style
    nonisolated let styles: RoundedRectangularShapeCorners
    nonisolated let isUniform: Bool
    nonisolated(unsafe) var amount: CGFloat = 0

    nonisolated public init() { self.init(corners: .concentric) }

    nonisolated public init(corners: Style, isUniform: Bool = false) { (styles, self.isUniform) = (RoundedRectangularShapeCorners(all: corners), isUniform) }

    nonisolated public init(
        topLeadingCorner: Style = .concentric, topTrailingCorner: Style = .concentric,
        bottomLeadingCorner: Style = .concentric, bottomTrailingCorner: Style = .concentric
    ) {
        styles = RoundedRectangularShapeCorners(
            topLeading: topLeadingCorner, topTrailing: topTrailingCorner, bottomLeading: bottomLeadingCorner, bottomTrailing: bottomTrailingCorner
        )
        isUniform = false
    }

    nonisolated public init(uniformTopCorners: Style = .concentric, uniformBottomCorners: Style = .concentric) {
        self.init(
            topLeadingCorner: uniformTopCorners, topTrailingCorner: uniformTopCorners,
            bottomLeadingCorner: uniformBottomCorners, bottomTrailingCorner: uniformBottomCorners
        )
    }

    nonisolated public init(uniformLeadingCorners: Style = .concentric, uniformTrailingCorners: Style = .concentric) {
        self.init(
            topLeadingCorner: uniformLeadingCorners, topTrailingCorner: uniformTrailingCorners,
            bottomLeadingCorner: uniformLeadingCorners, bottomTrailingCorner: uniformTrailingCorners
        )
    }

    nonisolated public var shapeKind: String { "custom" }
    nonisolated public func corners(in size: CGSize?) -> Corners? { styles }

    nonisolated public func inset(by amount: CGFloat) -> ConcentricRectangle {
        var shape = self
        shape.amount += amount
        return shape
    }

    nonisolated public func path(in rect: CGRect) -> Path { path(in: rect, container: 0) }

    func path(in rect: CGRect, environment: EnvironmentValues) -> Path {
        let shape = environment.containerShape
        return path(in: rect, container: shape.map { $0.kind == "capsule" ? min(rect.width, rect.height) / 2 : CGFloat($0.cornerRadius ?? 0) } ?? 0)
    }

    nonisolated private func path(in rect: CGRect, container: CGFloat) -> Path {
        var radii = Edge.Corner.allCases.map { styles[$0].resolved(container) }
        if isUniform, let most = radii.max() { radii = radii.map { _ in most } }
        return _InsetShape(
            shape: UnevenRoundedRectangle(cornerRadii: RectangleCornerRadii(
                topLeading: max(radii[0] - amount, 0), bottomLeading: max(radii[2] - amount, 0),
                bottomTrailing: max(radii[3] - amount, 0), topTrailing: max(radii[1] - amount, 0)
            )), amount: amount
        ).path(in: rect)
    }
}

extension ContainerRelativeShape: _EnvironmentShape {
    func path(in rect: CGRect, environment: EnvironmentValues) -> Path {
        let shape = resolved(in: environment)
        let inner = _InsetShape(shape: Rectangle(), amount: CGFloat(insetAmount)).path(in: rect).boundingRect
        return switch shape.kind {
        case "circle": Circle().path(in: inner)
        case "ellipse": Ellipse().path(in: inner)
        case "capsule": Capsule().path(in: inner)
        case "rectangle": Path(inner)
        default: Path(roundedRect: inner, cornerRadius: CGFloat(shape.cornerRadius ?? 0))
        }
    }
}

public struct RectangleCornerInsets: Hashable, Sendable {
    public var topLeading: CGSize
    public var topTrailing: CGSize
    public var bottomLeading: CGSize
    public var bottomTrailing: CGSize

    nonisolated public init() { self.init(topLeading: .zero, topTrailing: .zero, bottomLeading: .zero, bottomTrailing: .zero) }

    nonisolated public init(topLeading: CGSize, topTrailing: CGSize, bottomLeading: CGSize, bottomTrailing: CGSize) {
        (self.topLeading, self.topTrailing, self.bottomLeading, self.bottomTrailing) = (topLeading, topTrailing, bottomLeading, bottomTrailing)
    }
}

// MARK: Styles

/// The color of links.
public struct LinkShapeStyle: ShapeStyle, Hashable, Sendable {
    nonisolated public init() {}
    public var resolvedColorValue: ColorValue? { Color.accentColor.value }
}

/// The color behind small controls, such as the track of a slider.
public struct FillShapeStyle: ShapeStyle, Hashable, Sendable {
    nonisolated public init() {}
    public var resolvedColorValue: ColorValue? { HierarchicalShapeStyle.quaternary.resolvedColorValue }
}

extension ShapeStyle where Self == LinkShapeStyle { nonisolated public static var link: LinkShapeStyle { LinkShapeStyle() } }
extension ShapeStyle where Self == FillShapeStyle { nonisolated public static var fill: FillShapeStyle { FillShapeStyle() } }

public struct BackgroundProminence: Hashable, Sendable {
    private let isIncreased: Bool
    nonisolated public static let standard = BackgroundProminence(isIncreased: false)
    nonisolated public static let increased = BackgroundProminence(isIncreased: true)
}

public enum Prominence: Hashable, Sendable { case standard, increased }

private struct _BackgroundProminenceKey: EnvironmentKey { static var defaultValue: BackgroundProminence { .standard } }
private struct _HeaderProminenceKey: EnvironmentKey { static var defaultValue: Prominence { .standard } }

extension EnvironmentValues {
    public var backgroundProminence: BackgroundProminence {
        get { self[_BackgroundProminenceKey.self] }
        set { self[_BackgroundProminenceKey.self] = newValue }
    }

    public var headerProminence: Prominence {
        get { self[_HeaderProminenceKey.self] }
        set { self[_HeaderProminenceKey.self] = newValue }
    }
}

public struct PaletteSelectionEffect: Equatable, Sendable {
    private let name: String
    nonisolated public static let automatic = PaletteSelectionEffect(name: "automatic")
    nonisolated public static let custom = PaletteSelectionEffect(name: "custom")
    nonisolated public static func symbolVariant(_ variant: SymbolVariants) -> PaletteSelectionEffect { PaletteSelectionEffect(name: variant.name) }
}

extension View {
    /// A larger header for a section of a list.
    public func headerProminence(_ prominence: Prominence) -> some View {
        if prominence == .increased { _hasNoEffectYet() }
        return environment(\.headerProminence, prominence)
    }

    public func paletteSelectionEffect(_ effect: PaletteSelectionEffect) -> some View {
        if effect != .automatic { _hasNoEffectYet() }
        return self
    }
}

// MARK: Shaders

/// Metal's shaders run on Apple's platforms only. A view with one shows without it (strata-474h).
@dynamicMemberLookup
public struct ShaderLibrary: Equatable, Sendable {
    let name: String
    nonisolated public static let `default` = ShaderLibrary(name: "default")
    nonisolated public static func bundle(_ bundle: Bundle) -> ShaderLibrary { ShaderLibrary(name: bundle.bundlePath) }
    nonisolated init(name: String) { self.name = name }
    nonisolated public init(data: Data) { name = "\(data.count) bytes" }
    nonisolated public init(url: URL) { name = url.absoluteString }
    nonisolated public static subscript(dynamicMember name: String) -> ShaderFunction { ShaderFunction(library: .default, name: name) }
    nonisolated public subscript(dynamicMember name: String) -> ShaderFunction { ShaderFunction(library: self, name: name) }
}

@dynamicCallable
public struct ShaderFunction: Equatable, Sendable {
    public var library: ShaderLibrary
    public var name: String
    nonisolated public init(library: ShaderLibrary, name: String) { (self.library, self.name) = (library, name) }
    nonisolated public func dynamicallyCall(withArguments args: [Shader.Argument]) -> Shader { Shader(function: self, arguments: args) }
}

public struct Shader: Equatable, Sendable {
    public struct Argument: Equatable, Sendable {
        let values: [Float]
        nonisolated public static func float<T: BinaryFloatingPoint>(_ x: T) -> Argument { Argument(values: [Float(x)]) }
        nonisolated public static func float2<T: BinaryFloatingPoint>(_ x: T, _ y: T) -> Argument { Argument(values: [Float(x), Float(y)]) }
        nonisolated public static func float3<T: BinaryFloatingPoint>(_ x: T, _ y: T, _ z: T) -> Argument { Argument(values: [Float(x), Float(y), Float(z)]) }
        nonisolated public static func float4<T: BinaryFloatingPoint>(_ x: T, _ y: T, _ z: T, _ w: T) -> Argument {
            Argument(values: [Float(x), Float(y), Float(z), Float(w)])
        }
        nonisolated public static func float2(_ point: CGPoint) -> Argument { float2(point.x, point.y) }
        nonisolated public static func float2(_ size: CGSize) -> Argument { float2(size.width, size.height) }
        nonisolated public static func float2(_ vector: CGVector) -> Argument { float2(vector.dx, vector.dy) }
        nonisolated public static func floatArray(_ array: [Float]) -> Argument { Argument(values: array) }
        nonisolated public static func color(_ color: Color) -> Argument {
            float4(color.value.red, color.value.green, color.value.blue, color.value.opacity)
        }
        nonisolated public static func colorArray(_ array: [Color]) -> Argument { Argument(values: array.flatMap { Argument.color($0).values }) }
        /// The size of the view, which the shader gets when it runs.
        nonisolated public static var boundingRect: Argument { Argument(values: []) }
    }

    public var function: ShaderFunction
    public var arguments: [Argument]
    public var dithersColor = false
    nonisolated public init(function: ShaderFunction, arguments: [Argument]) { (self.function, self.arguments) = (function, arguments) }
}

extension View {
    public func colorEffect(_ shader: Shader, isEnabled: Bool = true) -> some View {
        if isEnabled { _hasNoEffectYet() }
        return self
    }

    public func distortionEffect(_ shader: Shader, maxSampleOffset: CGSize, isEnabled: Bool = true) -> some View {
        if isEnabled { _hasNoEffectYet() }
        return self
    }

    public func layerEffect(_ shader: Shader, maxSampleOffset: CGSize, isEnabled: Bool = true) -> some View {
        if isEnabled { _hasNoEffectYet() }
        return self
    }
}
