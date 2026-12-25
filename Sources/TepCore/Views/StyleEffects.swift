// What a style does besides its color: shadows, and the soft gradient of a color.

import Foundation

extension _ShapePaint {
    /// One color.
    nonisolated init(color: ColorValue) {
        self.init(kind: .linear, stops: [GradientStop(color: color, location: 0)], start: .top, end: .bottom)
    }

    /// Whether a host's own box can show it.
    nonisolated var isPlain: Bool { shadows.isEmpty && !hasSheen }

    /// The commands that paint an outline with it. `placed` is it, in the place where the outline is.
    nonisolated func commands(
        _ outline: [Path.Command], placed: CanvasPaint, stroke: CanvasStroke? = nil, eoFill: Bool = false
    ) -> [CanvasDrawCommand] {
        let own = CanvasDrawCommand.painting(outline, with: placed, stroke: stroke, eoFill: eoFill)
        guard !isPlain else { return own }
        let opaque = CanvasDrawCommand.painting(outline, with: .color(.rgba(red: 0, green: 0, blue: 0, opacity: 1)), stroke: stroke, eoFill: eoFill)

        func shadow(_ style: ShadowStyle, of commands: [CanvasDrawCommand], isInverse: Bool) -> [CanvasDrawCommand] {
            let shadow = CanvasShadow(
                color: style.color, radius: style.radius, x: style.x, y: style.y, isAbove: false, isAlone: true, isInverse: isInverse
            )
            return [.layer(CanvasLayer(effects: [.shadow(shadow)]))] + commands + [.endLayer]
        }

        // A shadow falls around what it is the shadow of, also if that lets it through.
        let drops = shadows.filter { $0.kind == .drop }.flatMap { shadow($0, of: own, isInverse: false) }
        var result = drops
        if !drops.isEmpty, stops.contains(where: { $0.color.opacity < 1 }) {
            result = [.layer(CanvasLayer())] + drops + [.layer(CanvasLayer(blendMode: .destinationOut))] + opaque + [.endLayer, .endLayer]
        }
        result += own
        if hasSheen {
            let alpha = Self.sheen * (stops.first?.color.opacity ?? 1)
            var light = _ShapePaint(color: .rgba(red: 1, green: 1, blue: 1, opacity: alpha))
            light.stops.append(GradientStop(color: .rgba(red: 1, green: 1, blue: 1, opacity: 0), location: 0.7))
            result += CanvasDrawCommand.painting(outline, with: light.placed(in: Path(outline).boundingRect), stroke: stroke, eoFill: eoFill)
        }
        for inner in shadows where inner.kind == .inner {
            result.append(.layer(CanvasLayer()))
            result += shadow(inner, of: opaque, isInverse: true)
            result += [.layer(CanvasLayer(blendMode: .destinationIn))] + opaque + [.endLayer, .endLayer]
        }
        return result
    }

    /// How far its shadows fall outside of what it paints.
    nonisolated var reach: EdgeInsets {
        shadows.filter { $0.kind == .drop }.reduce(into: EdgeInsets()) { reach, shadow in
            let blur = 3 * shadow.radius
            reach.top = max(reach.top, blur - shadow.y)
            reach.leading = max(reach.leading, blur - shadow.x)
            reach.bottom = max(reach.bottom, blur + shadow.y)
            reach.trailing = max(reach.trailing, blur + shadow.x)
        }
    }

    nonisolated static let sheen = 0.2
}

private extension Path {
    nonisolated init(_ commands: [Path.Command]) {
        self.init()
        elements = commands
    }
}

extension ShapeStyle {
    /// A shadow around what is painted with the style, or inside of it.
    nonisolated public func shadow(_ style: ShadowStyle) -> AnyShapeStyle {
        AnyShapeStyle(self, shadow: style)
    }
}

extension AnyGradient: _PaintingStyle {
    /// Measured on macOS 27: a color is lighter at the top, down to 70 % of the height. One that is already
    /// light is darker at the bottom instead, from 30 %.
    nonisolated var paint: _ShapePaint? {
        let value = color.value
        // The host knows these.
        let isNamed = [.primary, .secondary, .tertiary, .accent, .background, .secondaryBackground, .tertiaryBackground, .material, .separator]
            .contains(value.semantic)
        guard !value.isTint, !isNamed else {
            var paint = _ShapePaint(color: value)
            paint.hasSheen = true
            return paint
        }
        func stop(_ location: Double, lighter: Double, darker: Double) -> GradientStop {
            GradientStop(color: .mixing(value, value) { color, _ in
                let isLight = 0.2126 * color.red + 0.7152 * color.green + 0.0722 * color.blue > 0.77
                func part(_ part: Double) -> Double { min(max(part + (isLight ? -0.1 * darker : (0.2 - 0.12 * part) * lighter), 0), 1) }
                return .rgba(red: part(color.red), green: part(color.green), blue: part(color.blue), opacity: color.opacity)
            }, location: location)
        }
        return _ShapePaint(kind: .linear, stops: [
            stop(0, lighter: 1, darker: 0), stop(0.3, lighter: 4.0 / 7, darker: 0), stop(0.7, lighter: 0, darker: 4.0 / 7), stop(1, lighter: 0, darker: 1),
        ], start: .top, end: .bottom)
    }
}

extension Font {
    /// The size of a secondary part of a text, as macOS 27 has it.
    nonisolated var secondaryScale: Font {
        let sizes: [(Double, Double)] = [
            (8, 7.06), (12, 10.4), (17, 14.56), (20, 16.69), (24, 19.14), (28, 21.55), (34, 24.64), (40, 27.28), (50, 30.86), (80, 39.22),
        ]
        var font = self
        font.style = nil
        let size = Double(pointSize)
        if size <= 8 {
            font.pointSize = size * 0.8825
        } else if let next = sizes.firstIndex(where: { $0.0 >= size }), next > 0 {
            let (a, b) = (sizes[next - 1], sizes[next])
            font.pointSize = a.1 + (b.1 - a.1) * (size - a.0) / (b.0 - a.0)
        } else {
            font.pointSize = size * 0.49
        }
        return font
    }
}
