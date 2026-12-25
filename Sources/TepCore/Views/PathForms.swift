// Paths made of others: rounded corners, outlines of lines, and what two paths have in common.

import Foundation

extension Path {
    /// What `forEach` passes: lines and curves, also for a path made of rectangles or circles.
    public enum Element: Equatable, Sendable {
        case move(to: CGPoint)
        case line(to: CGPoint)
        case quadCurve(to: CGPoint, control: CGPoint)
        case curve(to: CGPoint, control1: CGPoint, control2: CGPoint)
        case closeSubpath
    }

    nonisolated public func forEach(_ body: (Element) -> Void) {
        func at(_ p: LayoutPoint) -> CGPoint { CGPoint(x: p.x, y: p.y) }
        for command in outline {
            switch command {
            case .move(let p): body(.move(to: at(p)))
            case .line(let p): body(.line(to: at(p)))
            case .quadCurve(let p, let c): body(.quadCurve(to: at(p), control: at(c)))
            case .curve(let p, let c, let d): body(.curve(to: at(p), control1: at(c), control2: at(d)))
            case .closeSubpath: body(.closeSubpath)
            default: break // an outline has no others
            }
        }
    }

    // MARK: Corners

    nonisolated public init(roundedRect rect: CGRect, cornerRadius: CGFloat, style: RoundedCornerStyle) {
        self.init(roundedRect: rect, cornerRadius: cornerRadius)
    }

    nonisolated public init(roundedRect rect: CGRect, cornerSize: CGSize, style: RoundedCornerStyle = .continuous) {
        self.init()
        addRoundedRect(in: rect, cornerSize: cornerSize, style: style)
    }

    nonisolated public init(roundedRect rect: CGRect, cornerRadii: RectangleCornerRadii, style: RoundedCornerStyle = .continuous) {
        self = UnevenRoundedRectangle(cornerRadii: cornerRadii, style: style).path(in: rect)
    }

    nonisolated public mutating func addRoundedRect(
        in rect: CGRect, cornerSize: CGSize, style: RoundedCornerStyle = .continuous, transform: CGAffineTransform = .identity
    ) {
        let x = min(max(cornerSize.width, 0), rect.width / 2), y = min(max(cornerSize.height, 0), rect.height / 2)
        guard x > 0, y > 0 else { return addPath(Path(rect), transform: transform) }
        guard x != y else { return addPath(Path(roundedRect: rect, cornerRadius: x), transform: transform) }
        // Round corners in a rectangle that is then made narrower or wider.
        let tall = CGRect(x: rect.minX, y: rect.minY * x / y, width: rect.width, height: rect.height * x / y)
        addPath(Path(roundedRect: tall, cornerRadius: x).applying(CGAffineTransform(scaleX: 1, y: y / x)), transform: transform)
    }

    nonisolated public mutating func addRoundedRect(
        in rect: CGRect, cornerRadii: RectangleCornerRadii, style: RoundedCornerStyle = .continuous, transform: CGAffineTransform = .identity
    ) {
        addPath(Path(roundedRect: rect, cornerRadii: cornerRadii, style: style), transform: transform)
    }

    /// Rounds the corner at the first point, on the way to the second.
    nonisolated public mutating func addArc(tangent1End corner: CGPoint, tangent2End end: CGPoint, radius: CGFloat, transform: CGAffineTransform = .identity) {
        let start = (currentPoint ?? .zero).applying(transform.inverted())
        let ax = Double(start.x - corner.x), ay = Double(start.y - corner.y), bx = Double(end.x - corner.x), by = Double(end.y - corner.y)
        let a = (ax * ax + ay * ay).squareRoot(), b = (bx * bx + by * by).squareRoot(), r = Double(radius)
        let sine = a > 0 && b > 0 ? (ax * by - ay * bx) / (a * b) : 0
        guard r > 0, abs(sine) > 1e-9 else { return addLine(to: corner.applying(transform)) }
        let cosine = (ax * bx + ay * by) / (a * b)
        let length = r * (1 + cosine) / abs(sine) // from the corner to where the arc begins
        let from = LayoutPoint(x: Double(corner.x) + ax / a * length, y: Double(corner.y) + ay / a * length)
        let to = LayoutPoint(x: Double(corner.x) + bx / b * length, y: Double(corner.y) + by / b * length)
        // The arc turns away from the side that the second line is on.
        let side = sine > 0 ? -1.0 : 1.0
        let center = LayoutPoint(x: from.x + side * ay / a * r, y: from.y - side * ax / a * r)
        let first = atan2(from.y - center.y, from.x - center.x)
        var sweep = atan2(to.y - center.y, to.x - center.x) - first
        if sweep > .pi { sweep -= 2 * .pi } else if sweep < -.pi { sweep += 2 * .pi }
        var arc = Path()
        arc.appendArc(center: center, radius: r, start: first, end: first + sweep, turnsRight: sweep > 0)
        let curves = arc.applying(transform).outline
        guard case .move(let p)? = curves.first else { return }
        elements.append(currentPoint == nil ? .move(to: p) : .line(to: p))
        elements += curves.dropFirst()
    }

    nonisolated public mutating func addEllipse(in rect: CGRect, transform: CGAffineTransform) {
        addPath(Path(ellipseIn: rect), transform: transform)
    }

    nonisolated public mutating func addRect(_ rect: CGRect, transform: CGAffineTransform) { addPath(Path(rect), transform: transform) }

    nonisolated public mutating func addLines(_ lines: [CGPoint], transform: CGAffineTransform) {
        var path = Path()
        path.addLines(lines)
        addPath(path, transform: transform)
    }

    nonisolated public mutating func addArc(
        center: CGPoint, radius: CGFloat, startAngle: Angle, endAngle: Angle, clockwise: Bool, transform: CGAffineTransform
    ) {
        var arc = Path()
        arc.addArc(center: center, radius: radius, startAngle: startAngle, endAngle: endAngle, clockwise: clockwise)
        addPath(arc, transform: transform)
    }

    // MARK: Lines as areas

    /// The area that a line along this path covers.
    nonisolated public func strokedPath(_ style: StrokeStyle) -> Path {
        let half = style.lineWidth / 2
        guard half > 0 else { return Path() }
        var result = Path()
        /// Every piece turns the same way, so that where two are over each other isn't a hole.
        func add(_ points: [LayoutPoint]) {
            var area = 0.0
            for (a, b) in zip(points, points.dropFirst() + [points[0]]) { area += a.x * b.y - b.x * a.y }
            guard abs(area) > 1e-12 else { return }
            let points = area > 0 ? points : points.reversed()
            result.elements.append(.move(to: points[0]))
            result.elements += points.dropFirst().map { .line(to: $0) }
            result.elements.append(.closeSubpath)
        }
        func addCircle(_ p: LayoutPoint) { add((0..<32).map { LayoutPoint(x: p.x + half * cos(Double($0) * .pi / 16), y: p.y + half * sin(Double($0) * .pi / 16)) }) }

        for line in polylines.flatMap({ Self.dashes(of: $0, style) }) {
            var points = [line[0]]
            for p in line.dropFirst() where abs(p.x - points.last!.x) + abs(p.y - points.last!.y) > 1e-9 { points.append(p) }
            guard points.count > 1 else {
                if style.lineCap == .round { addCircle(points[0]) }
                continue
            }
            let isClosed = points.count > 3 && abs(points[0].x - points.last!.x) + abs(points[0].y - points.last!.y) < 1e-9
            let ways = zip(points, points.dropFirst()).map { a, b -> (x: Double, y: Double) in
                let length = ((b.x - a.x) * (b.x - a.x) + (b.y - a.y) * (b.y - a.y)).squareRoot()
                return ((b.x - a.x) / length, (b.y - a.y) / length)
            }
            for (index, way) in ways.enumerated() {
                var a = points[index], b = points[index + 1]
                if style.lineCap == .square, !isClosed {
                    if index == 0 { a = LayoutPoint(x: a.x - way.x * half, y: a.y - way.y * half) }
                    if index == ways.count - 1 { b = LayoutPoint(x: b.x + way.x * half, y: b.y + way.y * half) }
                }
                let nx = -way.y * half, ny = way.x * half
                add([LayoutPoint(x: a.x + nx, y: a.y + ny), LayoutPoint(x: b.x + nx, y: b.y + ny), LayoutPoint(x: b.x - nx, y: b.y - ny), LayoutPoint(x: a.x - nx, y: a.y - ny)])
                guard index + 1 < ways.count || isClosed else { continue }
                let next = ways[(index + 1) % ways.count], p = points[index + 1]
                let turn = way.x * next.y - way.y * next.x, along = way.x * next.x + way.y * next.y
                if abs(turn) < 1e-9, along > 0 { continue }
                if style.lineJoin == .round { addCircle(p); continue }
                // On the outer side of the turn.
                let side = turn > 0 ? -half : half
                let from = LayoutPoint(x: p.x - way.y * side, y: p.y + way.x * side), to = LayoutPoint(x: p.x - next.y * side, y: p.y + next.x * side)
                let miter = (2 / max(1 + along, 1e-12)).squareRoot()
                if style.lineJoin == .miter, miter <= style.miterLimit {
                    let mx = (from.x + to.x) / 2 - p.x, my = (from.y + to.y) / 2 - p.y
                    let scale = half * miter / max((mx * mx + my * my).squareRoot(), 1e-12)
                    add([p, from, LayoutPoint(x: p.x + mx * scale, y: p.y + my * scale), to])
                } else {
                    add([p, from, to])
                }
            }
            if style.lineCap == .round, !isClosed { points = [points[0], points.last!]; points.forEach(addCircle) }
        }
        return result
    }

    nonisolated private static func dashes(of line: [LayoutPoint], _ style: StrokeStyle) -> [[LayoutPoint]] {
        var pattern = style.dash
        guard pattern.reduce(0, +) > 0, !pattern.contains(where: { $0 < 0 }) else { return [line] }
        if pattern.count % 2 == 1 { pattern += pattern }
        let total = pattern.reduce(0, +)
        var phase = style.dashPhase.truncatingRemainder(dividingBy: total)
        if phase < 0 { phase += total }
        var index = 0
        while phase >= pattern[index] { phase -= pattern[index]; index = (index + 1) % pattern.count }
        var left = pattern[index] - phase
        var result: [[LayoutPoint]] = index % 2 == 0 ? [[line[0]]] : []
        for (a, b) in zip(line, line.dropFirst()) {
            let length = ((b.x - a.x) * (b.x - a.x) + (b.y - a.y) * (b.y - a.y)).squareRoot()
            var done = 0.0
            while length - done > left {
                done += left
                let p = LayoutPoint(x: a.x + (b.x - a.x) * done / length, y: a.y + (b.y - a.y) * done / length)
                if index % 2 == 0 { result[result.count - 1].append(p) } else { result.append([p]) }
                index = (index + 1) % pattern.count
                left = pattern[index]
            }
            left -= length - done
            if index % 2 == 0 { result[result.count - 1].append(b) }
        }
        return result
    }

    // MARK: Two areas

    nonisolated public func union(_ other: Path, eoFill: Bool = false) -> Path { combined(other, eoFill) { $0 || $1 } }
    nonisolated public func intersection(_ other: Path, eoFill: Bool = false) -> Path { combined(other, eoFill) { $0 && $1 } }
    nonisolated public func subtracting(_ other: Path, eoFill: Bool = false) -> Path { combined(other, eoFill) { $0 && !$1 } }
    nonisolated public func symmetricDifference(_ other: Path, eoFill: Bool = false) -> Path { combined(other, eoFill) { $0 != $1 } }

    /// The same area, without lines in it.
    nonisolated public func normalized(eoFill: Bool = true) -> Path { combined(Path(), eoFill) { inside, _ in inside } }

    /// The parts of the lines of this path that are in the other one.
    nonisolated public func lineIntersection(_ other: Path, eoFill: Bool = false) -> Path { lines(in: other, eoFill, true) }
    nonisolated public func lineSubtraction(_ other: Path, eoFill: Bool = false) -> Path { lines(in: other, eoFill, false) }

    nonisolated private func lines(in other: Path, _ eoFill: Bool, _ isInside: Bool) -> Path {
        let area = _Area(other, eoFill)
        var result = Path()
        for line in polylines {
            var end: LayoutPoint?
            for (a, b) in zip(line, line.dropFirst()) {
                let cuts = [0] + _Edge(a: a, b: b).cuts(by: area.edges) + [1]
                func at(_ t: Double) -> LayoutPoint { LayoutPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t) }
                for (from, to) in zip(cuts, cuts.dropFirst()) where to - from > 1e-9 {
                    let middle = at((from + to) / 2)
                    guard area.contains(middle.x, middle.y) == isInside else { end = nil; continue }
                    if end != at(from) { result.elements.append(.move(to: at(from))) }
                    let to = at(to)
                    result.elements.append(.line(to: to))
                    end = to
                }
            }
        }
        return result
    }

    /// Cuts all edges where they cross, and keeps the pieces that have the wanted area on one side only.
    nonisolated private func combined(_ other: Path, _ eoFill: Bool, _ isWanted: (Bool, Bool) -> Bool) -> Path {
        let first = _Area(self, eoFill), second = _Area(other, eoFill)
        let edges = first.edges + second.edges
        guard !edges.isEmpty else { return Path() }
        let box = boundingRect.union(other.boundingRect)
        let size = max(Double(box.width), Double(box.height), 1e-6)
        let aside = size * 1e-6, grid = size * 1e-7
        struct Key: Hashable { var x, y: Int }
        func key(_ p: LayoutPoint) -> Key { Key(x: Int((p.x / grid).rounded()), y: Int((p.y / grid).rounded())) }
        struct Piece: Hashable { var from, to: Key }

        var ends: [Key: [LayoutPoint]] = [:], seen: Set<Piece> = []
        var order: [LayoutPoint] = []
        for edge in edges {
            let cuts = [0] + edge.cuts(by: edges) + [1]
            for (from, to) in zip(cuts, cuts.dropFirst()) {
                var a = edge.at(from), b = edge.at(to)
                let dx = b.x - a.x, dy = b.y - a.y, length = (dx * dx + dy * dy).squareRoot()
                guard length > 4 * aside else { continue }
                let x = (a.x + b.x) / 2, y = (a.y + b.y) / 2, nx = -dy / length * aside, ny = dx / length * aside
                let left = isWanted(first.contains(x + nx, y + ny), second.contains(x + nx, y + ny))
                let right = isWanted(first.contains(x - nx, y - ny), second.contains(x - nx, y - ny))
                guard left != right else { continue }
                if right { swap(&a, &b) } // the area is always on the same side
                guard key(a) != key(b), seen.insert(Piece(from: key(a), to: key(b))).inserted else { continue }
                ends[key(a), default: []].append(b)
                order.append(a)
            }
        }

        var result = Path()
        for start in order {
            guard var next = ends[key(start)]?.popLast() else { continue }
            var ring = [start]
            while key(next) != key(start) {
                ring.append(next)
                // A piece too short to keep leaves a gap no wider than that.
                let near = ends[key(next)]?.isEmpty == false ? key(next) : ends.first { candidate in
                    !candidate.value.isEmpty && abs(Double(candidate.key.x) * grid - next.x) + abs(Double(candidate.key.y) * grid - next.y) < 16 * aside
                }?.key
                guard let near, let following = ends[near]?.popLast() else { break }
                next = following
            }
            // Points in the middle of a straight line say nothing.
            let count = ring.count
            let corners = ring.indices.filter { i in
                let a = ring[(i + count - 1) % count], b = ring[i], c = ring[(i + 1) % count]
                return abs((b.x - a.x) * (c.y - b.y) - (b.y - a.y) * (c.x - b.x)) > size * 1e-9
            }.map { ring[$0] }
            guard corners.count > 2 else { continue }
            result.elements.append(.move(to: corners[0]))
            result.elements += corners.dropFirst().map { .line(to: $0) }
            result.elements.append(.closeSubpath)
        }
        return result
    }
}

private struct _Edge {
    var a, b: LayoutPoint

    nonisolated func at(_ t: Double) -> LayoutPoint {
        t == 0 ? a : t == 1 ? b : LayoutPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
    }

    /// Where others cross or touch this one, from 0 to 1, in order.
    nonisolated func cuts(by others: [_Edge]) -> [Double] {
        let dx = b.x - a.x, dy = b.y - a.y, length = dx * dx + dy * dy
        guard length > 0 else { return [] }
        let left = min(a.x, b.x), right = max(a.x, b.x), top = min(a.y, b.y), bottom = max(a.y, b.y)
        var result: [Double] = []
        for other in others {
            if max(other.a.x, other.b.x) < left || min(other.a.x, other.b.x) > right || max(other.a.y, other.b.y) < top || min(other.a.y, other.b.y) > bottom { continue }
            let ex = other.b.x - other.a.x, ey = other.b.y - other.a.y, fx = other.a.x - a.x, fy = other.a.y - a.y
            let cross = dx * ey - dy * ex
            if abs(cross) > 1e-12 * (length * (ex * ex + ey * ey)).squareRoot() {
                let t = (fx * ey - fy * ex) / cross, u = (fx * dy - fy * dx) / cross
                if t > 1e-9, t < 1 - 1e-9, u > -1e-9, u < 1 + 1e-9 { result.append(t) }
            } else if abs(fx * dy - fy * dx) < 1e-9 * length {
                // They lie on one line.
                for p in [other.a, other.b] {
                    let t = ((p.x - a.x) * dx + (p.y - a.y) * dy) / length
                    if t > 1e-9, t < 1 - 1e-9 { result.append(t) }
                }
            }
        }
        return result.sorted()
    }
}

private struct _Area {
    let edges: [_Edge]
    let eoFill: Bool

    nonisolated init(_ path: Path, _ eoFill: Bool) {
        self.eoFill = eoFill
        // An open subpath is filled as if closed.
        edges = path.polylines.flatMap { line in
            zip(line, line.dropFirst() + [line[0]]).map { _Edge(a: $0, b: $1) }.filter { $0.a != $0.b }
        }
    }

    nonisolated func contains(_ x: Double, _ y: Double) -> Bool {
        var winding = 0, crossings = 0
        for edge in edges where (edge.a.y <= y) != (edge.b.y <= y) {
            guard edge.a.x + (y - edge.a.y) / (edge.b.y - edge.a.y) * (edge.b.x - edge.a.x) > x else { continue }
            winding += edge.a.y <= y ? 1 : -1
            crossings += 1
        }
        return eoFill ? crossings % 2 == 1 : winding != 0
    }
}
