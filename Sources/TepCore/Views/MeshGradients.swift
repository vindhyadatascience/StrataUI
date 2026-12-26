import Foundation

/// The colors of a mesh over its curved patches.
public struct CanvasMesh: Equatable, Hashable, Sendable, Codable {
    /// How many colors there are in a row, and rows of them.
    public var columns: Int
    public var rows: Int
    public var colors: [ColorValue]
    /// How many cells there are along each side of a patch.
    public var steps: Int
    /// Whether colors change slowly near their places.
    public var isSmooth: Bool
    /// The corners of the cells: x and y in turn, row after row, of `(columns - 1) * steps + 1` corners each.
    public var corners: [Double]

    public var cornersInRow: Int { (columns - 1) * steps + 1 }
    public var cornersInColumn: Int { (rows - 1) * steps + 1 }

    /// A place for a color and where the lines from it set out to, as parts of the size.
    struct Place {
        var at: SIMD2<Double>
        var left: SIMD2<Double>, top: SIMD2<Double>, right: SIMD2<Double>, bottom: SIMD2<Double>
    }

    init?(columns: Int, rows: Int, places: [Place], colors: [ColorValue], isSmooth: Bool, in size: CGSize, steps: Int = 8) {
        guard columns >= 2, rows >= 2, places.count >= columns * rows, colors.count >= columns * rows else { return nil }
        (self.columns, self.rows, self.steps, self.isSmooth) = (columns, rows, steps, isSmooth)
        self.colors = Array(colors.prefix(columns * rows))
        corners = []
        let (across, down) = (cornersInRow, cornersInColumn)
        func rounded(_ value: Double) -> Double { (value * 100).rounded() / 100 }
        for y in 0..<down {
            for x in 0..<across {
                // The patch, and the place in it: between its four edges, as far from each as this says.
                let column = min(x / steps, columns - 2), row = min(y / steps, rows - 2)
                let u = Double(x - column * steps) / Double(steps), v = Double(y - row * steps) / Double(steps)
                let a = places[row * columns + column], b = places[row * columns + column + 1]
                let c = places[(row + 1) * columns + column], d = places[(row + 1) * columns + column + 1]
                let rowEdges = Self.curve(a.at, a.right, b.left, b.at, u) * (1 - v) + Self.curve(c.at, c.right, d.left, d.at, u) * v
                let columnEdges = Self.curve(a.at, a.bottom, c.top, c.at, v) * (1 - u) + Self.curve(b.at, b.bottom, d.top, d.at, v) * u
                let straight = (a.at * (1 - u) + b.at * u) * (1 - v) + (c.at * (1 - u) + d.at * u) * v
                let point = rowEdges + columnEdges - straight
                corners += [rounded(point.x * Double(size.width)), rounded(point.y * Double(size.height))]
            }
        }
    }

    private static func curve(
        _ start: SIMD2<Double>, _ first: SIMD2<Double>, _ second: SIMD2<Double>, _ end: SIMD2<Double>, _ t: Double
    ) -> SIMD2<Double> {
        let s = 1 - t
        return start * (s * s * s) + first * (3 * s * s * t) + second * (3 * s * t * t) + end * (t * t * t)
    }

    /// Lines through these. At a middle one they go halfway between the directions to its neighbors, and reach
    /// as far as each of those is away, as in SwiftUI.
    static func places(through points: [SIMD2<Double>], columns: Int, rows: Int) -> [Place] {
        guard columns >= 2, rows >= 2, points.count >= columns * rows else { return [] }
        func length(_ way: SIMD2<Double>) -> Double { (way.x * way.x + way.y * way.y).squareRoot() }
        func unit(_ way: SIMD2<Double>) -> SIMD2<Double> { way / max(length(way), 1e-9) }
        func pulls(_ point: SIMD2<Double>, _ before: Int?, _ after: Int?) -> (SIMD2<Double>, SIMD2<Double>) {
            let come = before.map { point - points[$0] } ?? .zero, go = after.map { points[$0] - point } ?? .zero
            guard before != nil, after != nil else { return (point - come / 3, point + go / 3) }
            let direction = unit(unit(come) + unit(go))
            return (point - direction * (length(come) / 3), point + direction * (length(go) / 3))
        }
        return (0..<columns * rows).map { index in
            let point = points[index], column = index % columns, row = index / columns
            let (left, right) = pulls(point, column > 0 ? index - 1 : nil, column < columns - 1 ? index + 1 : nil)
            let (top, bottom) = pulls(point, row > 0 ? index - columns : nil, row < rows - 1 ? index + columns : nil)
            return Place(at: point, left: left, top: top, right: right, bottom: bottom)
        }
    }

    /// How the corner at `index` of a row or column is mixed: from the color there to the next, and how much of that.
    public func mix(at index: Int) -> (from: Int, part: Double) {
        let from = index / steps, part = Double(index % steps) / Double(steps)
        return (from, isSmooth ? part * part * (3 - 2 * part) : part)
    }
}

/// Colors at places on a surface, and all that lies between them.
public struct MeshGradient: View, ShapeStyle, Hashable, Sendable {
    /// A place, and the points that pull the lines to its neighbors.
    public struct BezierPoint: Hashable, Sendable {
        public var position: SIMD2<Float>
        public var leadingControlPoint: SIMD2<Float>
        public var topControlPoint: SIMD2<Float>
        public var trailingControlPoint: SIMD2<Float>
        public var bottomControlPoint: SIMD2<Float>

        nonisolated public init(
            position: SIMD2<Float>, leadingControlPoint: SIMD2<Float>, topControlPoint: SIMD2<Float>,
            trailingControlPoint: SIMD2<Float>, bottomControlPoint: SIMD2<Float>
        ) {
            self.position = position
            self.leadingControlPoint = leadingControlPoint
            self.topControlPoint = topControlPoint
            self.trailingControlPoint = trailingControlPoint
            self.bottomControlPoint = bottomControlPoint
        }
    }

    public enum Locations: Hashable, Sendable {
        case points([SIMD2<Float>])
        case bezierPoints([BezierPoint])
    }

    public enum Colors: Hashable, Sendable {
        case colors([Color])
        case resolvedColors([Color.Resolved])
    }

    public var width: Int
    public var height: Int
    public var locations: Locations
    public var colors: Colors
    public var background: Color
    public var smoothsColors: Bool
    /// Colors are always mixed as in `.device`.
    public var colorSpace: Gradient.ColorSpace

    nonisolated public init(
        width: Int, height: Int, locations: Locations, colors: Colors, background: Color = .clear,
        smoothsColors: Bool = true, colorSpace: Gradient.ColorSpace = .device
    ) {
        self.width = width
        self.height = height
        self.locations = locations
        self.colors = colors
        self.background = background
        self.smoothsColors = smoothsColors
        self.colorSpace = colorSpace
    }

    nonisolated public init(
        width: Int, height: Int, points: [SIMD2<Float>], colors: [Color], background: Color = .clear,
        smoothsColors: Bool = true, colorSpace: Gradient.ColorSpace = .device
    ) {
        self.init(width: width, height: height, locations: .points(points), colors: .colors(colors), background: background, smoothsColors: smoothsColors, colorSpace: colorSpace)
    }

    nonisolated public init(
        width: Int, height: Int, points: [SIMD2<Float>], resolvedColors: [Color.Resolved], background: Color = .clear,
        smoothsColors: Bool = true, colorSpace: Gradient.ColorSpace = .device
    ) {
        self.init(width: width, height: height, locations: .points(points), colors: .resolvedColors(resolvedColors), background: background, smoothsColors: smoothsColors, colorSpace: colorSpace)
    }

    nonisolated public init(
        width: Int, height: Int, bezierPoints: [BezierPoint], colors: [Color], background: Color = .clear,
        smoothsColors: Bool = true, colorSpace: Gradient.ColorSpace = .device
    ) {
        self.init(width: width, height: height, locations: .bezierPoints(bezierPoints), colors: .colors(colors), background: background, smoothsColors: smoothsColors, colorSpace: colorSpace)
    }

    nonisolated public init(
        width: Int, height: Int, bezierPoints: [BezierPoint], resolvedColors: [Color.Resolved], background: Color = .clear,
        smoothsColors: Bool = true, colorSpace: Gradient.ColorSpace = .device
    ) {
        self.init(width: width, height: height, locations: .bezierPoints(bezierPoints), colors: .resolvedColors(resolvedColors), background: background, smoothsColors: smoothsColors, colorSpace: colorSpace)
    }

    nonisolated private var colorValues: [ColorValue] {
        switch colors {
        case .colors(let colors): colors.map(\.value)
        case .resolvedColors(let colors):
            colors.map { .rgba(red: Double($0.red), green: Double($0.green), blue: Double($0.blue), opacity: Double($0.opacity)) }
        }
    }

    nonisolated private var places: [CanvasMesh.Place] {
        func place(_ point: SIMD2<Float>) -> SIMD2<Double> { SIMD2(Double(point.x), Double(point.y)) }
        switch locations {
        case .points(let points): return CanvasMesh.places(through: points.map(place), columns: width, rows: height)
        case .bezierPoints(let points):
            return points.map {
                .init(
                    at: place($0.position), left: place($0.leadingControlPoint), top: place($0.topControlPoint),
                    right: place($0.trailingControlPoint), bottom: place($0.bottomControlPoint)
                )
            }
        }
    }

    nonisolated public var resolvedColorValue: ColorValue? { colorValues.first ?? background.value }

    public var body: some View {
        Canvas { context, size in
            let bounds = CGRect(origin: .zero, size: size)
            context.clip(to: Path(bounds))
            draw(in: context, bounds, over: bounds)
        }
    }

    /// Its points go from 0 to 1 across `frame`. The background has all of `area`.
    func draw(in context: GraphicsContext, _ frame: CGRect, over area: CGRect) {
        var context = context
        if background.value.opacity > 0 { context.fill(Path(area), with: .color(background)) }
        guard let mesh = CanvasMesh(
            columns: width, rows: height, places: places, colors: colorValues, isSmooth: smoothsColors, in: frame.size
        ) else { return }
        context.translateBy(x: frame.minX, y: frame.minY)
        #if os(Windows)
        // Its canvas has no meshes yet.
        let row = mesh.cornersInRow
        for y in 0..<mesh.cornersInColumn - 1 {
            for x in 0..<row - 1 {
                let at = [y * row + x, y * row + x + 1, (y + 1) * row + x + 1, (y + 1) * row + x]
                let cell = Path { path in
                    path.addLines(at.map { CGPoint(x: mesh.corners[2 * $0], y: mesh.corners[2 * $0 + 1]) })
                    path.closeSubpath()
                }
                context.fill(cell, with: .color(Color(mesh.color(x: x, y: y))))
            }
        }
        #else
        context.draw(mesh)
        #endif
    }
}

#if os(Windows)
extension CanvasMesh {
    /// Of the cell with this corner.
    func color(x: Int, y: Int) -> ColorValue {
        let (column, across) = mix(at: x), (row, down) = mix(at: y)
        func mixed(_ first: ColorValue, _ second: ColorValue, _ part: Double) -> ColorValue {
            CanvasPaint(kind: .linear, stops: [GradientStop(color: first, location: 0), GradientStop(color: second, location: 1)]).color(at: max(part, 1e-9))
        }
        func line(_ row: Int) -> ColorValue { mixed(colors[row * columns + column], colors[row * columns + min(column + 1, columns - 1)], across) }
        return mixed(line(row), line(min(row + 1, rows - 1)), down)
    }
}
#endif

/// A style that is drawn as a view, and cut to the shape that it fills.
protocol _ViewPaintingStyle: Sendable {
    @MainActor var painting: AnyView? { get }
}

extension MeshGradient: _ViewPaintingStyle {
    var painting: AnyView? { AnyView(self) }
}

extension AnyShapeStyle: _ViewPaintingStyle {
    var painting: AnyView? { viewStyle?.painting }
}
