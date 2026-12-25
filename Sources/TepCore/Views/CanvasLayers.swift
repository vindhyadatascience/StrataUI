// What a canvas does to a part of its picture as a whole.

import Foundation

/// A picture of its own in a canvas. First come the effects, then the opacity, then the blend mode.
public struct CanvasLayer: Equatable, Hashable, Sendable, Codable {
    public var opacity: Double?
    /// The name of a `GraphicsContext.BlendMode`. None is the normal one.
    public var blendMode: String?
    public var effects: [CanvasEffect]?

    nonisolated init(opacity: Double = 1, blendMode: GraphicsContext.BlendMode = .normal, effects: [CanvasEffect] = []) {
        self.opacity = opacity == 1 ? nil : opacity
        self.blendMode = blendMode == .normal ? nil : blendMode.name
        self.effects = effects.isEmpty ? nil : effects
    }

    /// How far effects can reach beyond what is drawn.
    public var margin: Double {
        (effects ?? []).reduce(0) { sum, effect in
            switch effect {
            case .blur(let radius): sum + 3 * radius
            case .shadow(let shadow): sum + 3 * shadow.radius + max(abs(shadow.x), abs(shadow.y))
            default: sum
            }
        }
    }
}

extension CanvasDrawCommand {
    /// For a host without layers and clips of any shape: a path clips to its frame, and what would only cut out or be a
    /// shadow isn't drawn.
    public static func withoutLayers(_ commands: [CanvasDrawCommand]) -> [CanvasDrawCommand] {
        var result: [CanvasDrawCommand] = [], isCutting: [Bool] = []
        for command in commands {
            switch command {
            case .layer(let layer): 
                let isShadow = layer.effects?.contains { if case .shadow(let shadow) = $0 { shadow.isAlone } else { false } } == true
                isCutting.append(isShadow || ["destinationIn", "destinationOut"].contains(layer.blendMode ?? "") || isCutting.last == true)
            case .endLayer: _ = isCutting.popLast()
            case _ where isCutting.last == true: break
            case .clipPath(let path, _, let isInverse):
                var outline = Path()
                outline.elements = path
                let frame = outline.boundingRect
                if !isInverse { result.append(.clip(rect: LayoutRect(x: Double(frame.minX), y: Double(frame.minY), width: Double(frame.width), height: Double(frame.height)))) }
            default: result.append(command)
            }
        }
        return result
    }
}

/// Lengths are in points of the canvas, whatever its transform is when the layer ends.
public enum CanvasEffect: Equatable, Hashable, Sendable, Codable {
    /// Four rows for red, green, blue and opacity: the parts of the old ones, then what is added.
    case matrix([Double])
    /// The radius is the standard deviation.
    case blur(radius: Double)
    case shadow(CanvasShadow)
    case threshold(min: Double, max: Double, color: ColorValue)

    nonisolated var color: ColorValue? {
        get {
            switch self {
            case .shadow(let shadow): shadow.color
            case .threshold(_, _, let color): color
            default: nil
            }
        }
        set {
            guard let newValue else { return }
            switch self {
            case .shadow(var shadow):
                shadow.color = newValue
                self = .shadow(shadow)
            case .threshold(let min, let max, _): self = .threshold(min: min, max: max, color: newValue)
            default: break
            }
        }
    }

    /// A shadow turns with what it is the shadow of.
    nonisolated func applying(_ transform: CGAffineTransform) -> CanvasEffect {
        let factor = Double(abs(transform.a * transform.d - transform.b * transform.c)).squareRoot()
        switch self {
        case .blur(let radius): return .blur(radius: radius * factor)
        case .shadow(var shadow):
            shadow.radius *= factor
            let offset = CGSize(width: shadow.x, height: shadow.y).applying(transform)
            (shadow.x, shadow.y) = (Double(offset.width), Double(offset.height))
            return .shadow(shadow)
        default: return self
        }
    }
}

public struct CanvasShadow: Equatable, Hashable, Sendable, Codable {
    public var color: ColorValue
    public var radius: Double
    public var x: Double
    public var y: Double
    /// Over what it is the shadow of.
    public var isAbove: Bool
    /// Without what it is the shadow of.
    public var isAlone: Bool
    /// Of what is around it.
    public var isInverse: Bool
}

/// How new colors are made of the old ones.
public struct ColorMatrix: Equatable, Hashable, Sendable {
    public var r1: Float = 1, r2: Float = 0, r3: Float = 0, r4: Float = 0, r5: Float = 0
    public var g1: Float = 0, g2: Float = 1, g3: Float = 0, g4: Float = 0, g5: Float = 0
    public var b1: Float = 0, b2: Float = 0, b3: Float = 1, b4: Float = 0, b5: Float = 0
    public var a1: Float = 0, a2: Float = 0, a3: Float = 0, a4: Float = 1, a5: Float = 0

    nonisolated public init() {}

    nonisolated var rows: [Double] {
        [r1, r2, r3, r4, r5, g1, g2, g3, g4, g5, b1, b2, b3, b4, b5, a1, a2, a3, a4, a5].map(Double.init)
    }
}
