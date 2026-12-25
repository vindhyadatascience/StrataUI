import Foundation
import TepCore

// Plots of functions become lines and areas of many points before a chart is laid out.

/// Something that is computed from a number. Two are never known to be the same.
struct TepChartFunction: Equatable, Sendable {
    enum Body: Sendable {
        case line(@Sendable (Double) -> Double)
        case area(@Sendable (Double) -> (yStart: Double, yEnd: Double))
        /// Both places depend on a third number.
        case curve(@Sendable (Double) -> (x: Double, y: Double))
    }
    var body: Body
    /// Without one it is as wide as the axis.
    var domain: ClosedRange<Double>?

    static func == (one: Self, other: Self) -> Bool { false }
}

extension TepChartRenderer {
    /// How many points a function gets for the part that shows.
    private static let samples = 400

    /// Replaces the plots of functions with their points.
    static func expanded(_ entries: [TepChartMarkEntry], _ configuration: TepChartConfiguration) -> [TepChartMarkEntry] {
        guard entries.contains(where: { $0.function != nil }) else { return entries }
        let others = entries.filter { $0.function == nil }
        let axis: ClosedRange<Double> = if let fixed = configuration.xDomain {
            fixed
        } else if !others.isEmpty {
            layout(entries: others, configuration: configuration, size: CGSize(width: 300, height: 200)).x.domain
        } else {
            entries.compactMap { entry -> ClosedRange<Double>? in
                if case .curve? = entry.function?.body { return nil }
                return entry.function?.domain
            }.reduce(nil) { all, one in all.map { min($0.lowerBound, one.lowerBound)...max($0.upperBound, one.upperBound) } ?? one } ?? -10...10
        }
        let length = axis.upperBound - axis.lowerBound
        let zoom = configuration.scrollsX ? max(1, length / max(configuration.xVisible ?? length / 3, 1e-9)) : 1
        let count = Int(min(Double(samples) * zoom, 10000))
        return entries.enumerated().flatMap { index, entry in
            entry.function.map { points(of: $0, entry, index, on: axis, count: count) } ?? [entry]
        }
    }

    private static func points(
        of function: TepChartFunction, _ entry: TepChartMarkEntry, _ index: Int, on axis: ClosedRange<Double>, count: Int
    ) -> [TepChartMarkEntry] {
        var domain = function.domain ?? axis
        if case .curve = function.body {} else {
            // Nothing outside of the axis shows.
            guard domain.overlaps(axis) else { return [] }
            domain = domain.clamped(to: axis)
        }
        var points: [(x: Double, y: Double, start: Double?)] = []
        for step in 0...count {
            let t = domain.lowerBound + (domain.upperBound - domain.lowerBound) * Double(step) / Double(count)
            switch function.body {
            case .line(let body): points.append((t, body(t), nil))
            case .area(let body):
                let (start, end) = body(t)
                points.append((t, end, start))
            case .curve(let body):
                let (x, y) = body(t)
                points.append((x, y, nil))
            }
        }
        let limit = limit(points.flatMap { [$0.y] + ($0.start.map { [$0] } ?? []) })
        // A line ends where the function has no value, and at a pole, where it comes back from the other side.
        var part = 0, before: Double?
        var out: [TepChartMarkEntry] = []
        for point in points {
            guard point.x.isFinite, point.y.isFinite, point.start?.isFinite != false else {
                part += 1
                before = nil
                continue
            }
            if let limit, let last = before, last > limit.upperBound && point.y < limit.lowerBound || last < limit.lowerBound && point.y > limit.upperBound {
                part += 1
            }
            before = point.y
            var one = entry
            one.function = nil
            one.annotation = nil
            one.x = .numeric(point.x)
            if let start = point.start {
                (one.yStart, one.yEnd) = (.numeric(start), .numeric(point.y))
            } else {
                one.y = .numeric(point.y)
            }
            one.part = "function \(index) \(part)"
            one.isSampled = true
            one.yLimit = limit
            if case .curve = function.body { one.keepsOrder = true }
            out.append(one)
        }
        if let last = out.indices.last { out[last].annotation = entry.annotation }
        return out
    }

    /// What the axis should show of a function with a pole, or nil for all of it.
    private static func limit(_ values: [Double]) -> ClosedRange<Double>? {
        let sorted = values.filter(\.isFinite).sorted()
        guard sorted.count > 20, let low = sorted.first, let high = sorted.last else { return nil }
        let from = sorted[sorted.count / 20], to = sorted[sorted.count - 1 - sorted.count / 20]
        guard high - low > (to - from) * 10, to > from else { return nil }
        // Only a few values are near a pole. A step or a peak has more of them.
        let middle = (from + to) / 2, far = max(high - middle, middle - low) / 2
        return sorted.count { abs($0 - middle) > far } * 100 < sorted.count ? from...to : nil
    }
}
