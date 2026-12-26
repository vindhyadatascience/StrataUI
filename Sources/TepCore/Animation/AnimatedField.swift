// The properties of widgets that can be animated, and what is between two of their values.

import Foundation

@MainActor
final class AnimatedField {
    typealias Values = WidgetProperties.Values

    let isSame: (Values, Values) -> Bool
    /// Puts what is `progress` of the way from one to the other into the last. False if there is nothing in between.
    let blend: (Values, Values, Double, inout Values) -> Bool
    /// The value, if it is a number.
    let read: ((Values) -> Double?)?

    init(
        read: ((Values) -> Double?)? = nil,
        isSame: @escaping (Values, Values) -> Bool,
        blend: @escaping (Values, Values, Double, inout Values) -> Bool
    ) {
        self.read = read
        self.isSame = isSame
        self.blend = blend
    }

    static func all(for kind: WidgetKind) -> [AnimatedField] {
        kind == .progress || kind == .gauge ? common + [value] : common
    }

    private static let value = number(\.doubleValue, nil)

    private static let common: [AnimatedField] = [
        number(\.opacity, 1, 0...1),
        number(\.offsetX, 0), number(\.offsetY, 0), number(\.shiftX, 0), number(\.shiftY, 0),
        number(\.rotationDegrees, 0),
        number(\.scaleX, 1), number(\.scaleY, 1),
        number(\.blurRadius, 0, 0...(.infinity)),
        number(\.cornerRadius, 0, 0...(.infinity)),
        number(\.shadowRadius, 0, 0...(.infinity)), number(\.shadowX, 0), number(\.shadowY, 0),
        number(\.borderWidth, 0, 0...(.infinity)), number(\.strokeWidth, 0, 0...(.infinity)),
        number(\.spacing, nil, 0...(.infinity)),
        length(\.width), length(\.height), length(\.minWidth), length(\.minHeight), length(\.maxWidth), length(\.maxHeight),
        color(\.backgroundColor, fades: true), color(\.borderColor, fades: true), color(\.shadowColor, fades: true),
        color(\.color), color(\.foregroundColor), color(\.tintColor), color(\.strokeColor),
        padding, gradient, drawing, projection,
    ]

    /// `missing` is what no value means.
    private static func number(
        _ path: WritableKeyPath<Values, Double?>, _ missing: Double?, _ range: ClosedRange<Double> = -Double.infinity...(.infinity)
    ) -> AnimatedField {
        AnimatedField(
            read: { $0[keyPath: path] ?? missing }, isSame: { ($0[keyPath: path] ?? missing) == ($1[keyPath: path] ?? missing) }
        ) { from, to, progress, result in
            guard let a = from[keyPath: path] ?? missing, let b = to[keyPath: path] ?? missing else { return false }
            result[keyPath: path] = min(max(a + (b - a) * progress, range.lowerBound), range.upperBound)
            return true
        }
    }

    private static func length(_ path: WritableKeyPath<FrameConstraints, Double?>) -> AnimatedField {
        AnimatedField(
            read: { $0.frame?[keyPath: path] }, isSame: { $0.frame?[keyPath: path] == $1.frame?[keyPath: path] }
        ) { from, to, progress, result in
            guard let a = from.frame?[keyPath: path], let b = to.frame?[keyPath: path], a.isFinite, b.isFinite else { return false }
            result.frame?[keyPath: path] = max(a + (b - a) * progress, 0)
            return true
        }
    }

    private static func color(_ path: WritableKeyPath<Values, ColorValue?>, fades: Bool = false) -> AnimatedField {
        AnimatedField(isSame: { $0[keyPath: path] == $1[keyPath: path] }) { from, to, progress, result in
            let missing: ColorValue? = fades ? .clear : nil
            guard let a = from[keyPath: path] ?? missing, let b = to[keyPath: path] ?? missing,
                  let mixed = blend(a, b, progress) else { return false }
            result[keyPath: path] = mixed
            return true
        }
    }

    private static let padding = AnimatedField(isSame: { $0.padding == $1.padding }) { from, to, progress, result in
        let a = from.padding ?? EdgeInsets(), b = to.padding ?? EdgeInsets()
        func between(_ path: KeyPath<EdgeInsets, CGFloat>) -> Double {
            max(Double(a[keyPath: path]) + Double(b[keyPath: path] - a[keyPath: path]) * progress, 0)
        }
        result.padding = EdgeInsets(top: between(\.top), leading: between(\.leading), bottom: between(\.bottom), trailing: between(\.trailing))
        if to.padding == nil {
            result.paddingInsideBackground = from.paddingInsideBackground
            result.paddingInsideFrame = from.paddingInsideFrame
        }
        return true
    }

    private static let projection = AnimatedField(isSame: { $0.projection == $1.projection }) { from, to, progress, result in
        let a = from.projection ?? ProjectionTransform(), b = to.projection ?? ProjectionTransform()
        var mixed = b
        mixed.parts = zip(a.parts, b.parts).map { $0 + ($1 - $0) * progress }
        result.projection = mixed
        return true
    }

    private static let gradient = AnimatedField(isSame: { $0.gradientStops == $1.gradientStops }) { from, to, progress, result in
        guard let a = from.gradientStops, let b = to.gradientStops, let mixed = blend(a, b, progress) else { return false }
        result.gradientStops = mixed
        return true
    }

    /// Colors and line widths of what is drawn. Its outline changes with a shape's `animatableData`.
    private static let drawing = AnimatedField(isSame: { $0.canvasCommands == $1.canvasCommands }) { from, to, progress, result in
        guard let a = from.canvasCommands, let b = to.canvasCommands, a.count == b.count else { return false }
        var commands: [CanvasDrawCommand] = []
        for (a, b) in zip(a, b) {
            switch (a, b) {
            case (.fill(let path, let old), .fill(let same, let new)):
                guard path == same, let color = blend(old, new, progress) else { return false }
                commands.append(.fill(path: path, color: color))
            case (.stroke(let path, let old, let thin, _, _), .stroke(let same, let new, let thick, let dash, let ends)):
                guard path == same, let color = blend(old, new, progress) else { return false }
                commands.append(.stroke(path: path, color: color, lineWidth: max(thin + (thick - thin) * progress, 0), dash: dash, ends: ends))
            case (.fillLinearGradient(let path, let old, _, _), .fillLinearGradient(let same, let new, let start, let end)):
                guard path == same, let stops = blend(old, new, progress) else { return false }
                commands.append(.fillLinearGradient(path: path, stops: stops, start: start, end: end))
            default:
                guard a == b else { return false }
                commands.append(b)
            }
        }
        result.canvasCommands = commands
        return true
    }

    // MARK: Colors

    static func blend(_ a: ColorValue, _ b: ColorValue, _ progress: Double) -> ColorValue? {
        let part = min(max(progress, 0), 1)
        let opacity = a.opacity + (b.opacity - a.opacity) * part
        if a.semantic == b.semantic, a.semantic != .custom {
            var result = b
            result.opacity = opacity
            return result
        }
        // What isn't seen has the color of the other.
        if a.opacity == 0 || b.opacity == 0 {
            var result = a.opacity == 0 ? b : a
            result.opacity = opacity
            return result
        }
        // Only hosts know what the system's colors look like now.
        guard !a.semantic.belongsToTheme, !b.semantic.belongsToTheme else { return nil }
        return .rgba(
            red: a.red + (b.red - a.red) * part, green: a.green + (b.green - a.green) * part,
            blue: a.blue + (b.blue - a.blue) * part, opacity: opacity
        )
    }

    private static func blend(_ a: [GradientStop], _ b: [GradientStop], _ progress: Double) -> [GradientStop]? {
        guard a.count == b.count else { return nil }
        var result: [GradientStop] = []
        for (a, b) in zip(a, b) {
            guard let color = blend(a.color, b.color, progress) else { return nil }
            result.append(GradientStop(color: color, location: a.location + (b.location - a.location) * progress))
        }
        return result
    }
}

private extension ColorValue.Semantic {
    var belongsToTheme: Bool {
        switch self {
        case .primary, .secondary, .tertiary, .accent, .background, .secondaryBackground, .tertiaryBackground, .material, .separator: true
        default: false
        }
    }
}
