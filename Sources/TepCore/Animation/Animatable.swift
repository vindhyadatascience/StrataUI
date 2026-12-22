// Values that an animation can go through, and views and shapes made of them.

import Foundation

public protocol VectorArithmetic: AdditiveArithmetic {
    mutating func scale(by rhs: Double)
    var magnitudeSquared: Double { get }
}

extension Double: VectorArithmetic {
    public mutating func scale(by rhs: Double) { self *= rhs }
    public var magnitudeSquared: Double { self * self }
}

extension Float: VectorArithmetic {
    public mutating func scale(by rhs: Double) { self *= Float(rhs) }
    public var magnitudeSquared: Double { Double(self * self) }
}

extension CGFloat: VectorArithmetic {
    public mutating func scale(by rhs: Double) { self *= CGFloat(rhs) }
    public var magnitudeSquared: Double { Double(self * self) }
}

public struct EmptyAnimatableData: VectorArithmetic, Hashable, Sendable {
    nonisolated public init() {}
    nonisolated public static var zero: EmptyAnimatableData { EmptyAnimatableData() }
    nonisolated public static func + (lhs: Self, rhs: Self) -> Self { lhs }
    nonisolated public static func - (lhs: Self, rhs: Self) -> Self { lhs }
    nonisolated public mutating func scale(by rhs: Double) {}
    nonisolated public var magnitudeSquared: Double { 0 }
}

public struct AnimatablePair<First: VectorArithmetic, Second: VectorArithmetic>: VectorArithmetic {
    public var first: First
    public var second: Second

    nonisolated public init(_ first: First, _ second: Second) {
        self.first = first
        self.second = second
    }

    nonisolated public static var zero: Self { Self(.zero, .zero) }
    nonisolated public static func + (lhs: Self, rhs: Self) -> Self { Self(lhs.first + rhs.first, lhs.second + rhs.second) }
    nonisolated public static func - (lhs: Self, rhs: Self) -> Self { Self(lhs.first - rhs.first, lhs.second - rhs.second) }
    nonisolated public mutating func scale(by rhs: Double) {
        first.scale(by: rhs)
        second.scale(by: rhs)
    }
    nonisolated public var magnitudeSquared: Double { first.magnitudeSquared + second.magnitudeSquared }
}

extension AnimatablePair: Sendable where First: Sendable, Second: Sendable {}
extension AnimatablePair: Hashable where First: Hashable, Second: Hashable {}

/// A view, modifier or shape that is shown with `animatableData` in between when an animated
/// update changes it.
public protocol Animatable {
    associatedtype AnimatableData: VectorArithmetic = EmptyAnimatableData
    nonisolated var animatableData: AnimatableData { get set }
}

public extension Animatable where AnimatableData == EmptyAnimatableData {
    nonisolated var animatableData: EmptyAnimatableData {
        get { EmptyAnimatableData() }
        set {}
    }
}

extension Double: Animatable {
    nonisolated public var animatableData: Double {
        get { self }
        set { self = newValue }
    }
}

extension Float: Animatable {
    nonisolated public var animatableData: Float {
        get { self }
        set { self = newValue }
    }
}

extension CGFloat: Animatable {
    nonisolated public var animatableData: CGFloat {
        get { self }
        set { self = newValue }
    }
}

extension Angle: Animatable {
    nonisolated public var animatableData: Double {
        get { degrees }
        set { degrees = newValue }
    }
}

extension CGPoint: Animatable {
    public typealias AnimatableData = AnimatablePair<CGFloat, CGFloat>
    nonisolated public var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(x, y) }
        set { (x, y) = (newValue.first, newValue.second) }
    }
}

extension CGSize: Animatable {
    public typealias AnimatableData = AnimatablePair<CGFloat, CGFloat>
    nonisolated public var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(width, height) }
        set { (width, height) = (newValue.first, newValue.second) }
    }
}

extension CGRect: Animatable {
    public typealias AnimatableData = AnimatablePair<AnimatablePair<CGFloat, CGFloat>, AnimatablePair<CGFloat, CGFloat>>
    nonisolated public var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, AnimatablePair<CGFloat, CGFloat>> {
        get { AnimatablePair(origin.animatableData, size.animatableData) }
        set {
            origin.animatableData = newValue.first
            size.animatableData = newValue.second
        }
    }
}

extension UnitPoint: Animatable {
    nonisolated public var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(x, y) }
        set { (x, y) = (newValue.first, newValue.second) }
    }
}

public protocol AnimatableModifier: ViewModifier, Animatable {}

/// The sum of the values, each times its weight. Nil if they aren't animatable.
nonisolated func _weightedSum<T>(_ parts: [(weight: Double, value: T)]) -> T? {
    func sum<V: VectorArithmetic>(_ values: [V]) -> V {
        zip(parts, values).reduce(into: V.zero) { total, part in
            var value = part.1
            value.scale(by: part.0.weight)
            total += value
        }
    }
    func vectors<V: VectorArithmetic>(_ first: V) -> T? { sum(parts.compactMap { $0.value as? V }) as? T }
    func animatables<A: Animatable>(_ first: A) -> T? {
        var result = first
        result.animatableData = sum(parts.compactMap { ($0.value as? A)?.animatableData })
        return result as? T
    }
    guard let first = parts.first?.value else { return nil }
    if let vector = first as? any VectorArithmetic { return vectors(vector) }
    if let animatable = first as? any Animatable { return animatables(animatable) }
    return nil
}
