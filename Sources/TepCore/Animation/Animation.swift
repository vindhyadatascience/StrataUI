// What an animation is: how far along a change is at a time after it began.

import Foundation

public struct Animation: Equatable, Hashable, Sendable {
    enum Curve: Equatable, Hashable, Sendable {
        case bezier(UnitCurve, duration: Double)
        /// `response` is the time of one swing without damping; a `damping` of 1 doesn't overshoot.
        case spring(response: Double, damping: Double)
        /// Computed by the app.
        case own(_OwnCurve)
    }

    /// What `delay`, `speed` and `repeatCount` do to the animation before them.
    enum Step: Equatable, Hashable, Sendable {
        case delay(Double)
        case speed(Double)
        case repeats(Double, autoreverses: Bool)
    }

    /// The name of the curve and its duration, for what hosts animate themselves.
    public let name: String
    private(set) var curve: Curve
    var steps: [Step] = []
    /// Set by `logicallyComplete(after:)`.
    var completesAfter: Double?

    init(name: String, curve: Curve) {
        self.name = name
        self.curve = curve
    }

    private init(_ name: String, _ curve: UnitCurve, _ duration: Double? = nil) {
        self.init(name: duration.map { "\(name)(\($0))" } ?? name, curve: .bezier(curve, duration: duration ?? 0.35))
    }

    private init(_ name: String, bounce: Double) {
        self.init(name: name, curve: Spring(duration: 0.5, bounce: bounce).curve)
    }

    public static let `default` = Animation("default", bounce: 0)
    public static let easeInOut = Animation("easeInOut", .easeInOut)
    public static let easeIn = Animation("easeIn", .easeIn)
    public static let easeOut = Animation("easeOut", .easeOut)
    public static let linear = Animation("linear", .linear)
    public static let spring = Animation(name: "spring", curve: .spring(response: 0.5, damping: 0.825))
    public static let snappy = Animation("snappy", bounce: 0.15)
    public static let smooth = Animation("smooth", bounce: 0)
    public static let bouncy = Animation("bouncy", bounce: 0.3)
    public static let interactiveSpring = interactiveSpring()
    public static let interpolatingSpring = Animation("spring", bounce: 0)

    public static func easeInOut(duration: Double) -> Animation { Animation("easeInOut", .easeInOut, duration) }
    public static func easeIn(duration: Double) -> Animation { Animation("easeIn", .easeIn, duration) }
    public static func easeOut(duration: Double) -> Animation { Animation("easeOut", .easeOut, duration) }
    public static func linear(duration: Double) -> Animation { Animation("linear", .linear, duration) }

    public static func timingCurve(
        _ p1x: Double, _ p1y: Double, _ p2x: Double, _ p2y: Double, duration: Double = 0.35
    ) -> Animation {
        Animation("timingCurve", UnitCurve(x1: p1x, y1: p1y, x2: p2x, y2: p2y), duration)
    }

    public static func timingCurve(_ curve: UnitCurve, duration: Double) -> Animation {
        Animation("timingCurve", curve, duration)
    }

    public static func spring(response: Double = 0.5, dampingFraction: Double = 0.825, blendDuration: Double = 0) -> Animation {
        Animation(
            name: "spring(\(response),\(dampingFraction),\(blendDuration))",
            curve: .spring(response: response, damping: dampingFraction)
        )
    }
    public static func spring(duration: Double, bounce: Double = 0) -> Animation {
        Animation(name: "spring(\(duration),\(bounce))", curve: Spring(duration: duration, bounce: bounce).curve)
    }
    public static func spring(_ spring: Spring, blendDuration: TimeInterval = 0) -> Animation {
        Animation(name: "spring(\(spring.duration),\(spring.bounce),\(blendDuration))", curve: spring.curve)
    }
    public static func interactiveSpring(
        response: Double = 0.15, dampingFraction: Double = 0.86, blendDuration: Double = 0.25
    ) -> Animation {
        spring(response: response, dampingFraction: dampingFraction, blendDuration: blendDuration)
    }
    public static func interpolatingSpring(duration: Double = 0.5, bounce: Double = 0, initialVelocity: Double = 0) -> Animation {
        spring(duration: duration, bounce: bounce)
    }
    public static func interpolatingSpring(
        mass: Double = 1, stiffness: Double, damping: Double, initialVelocity: Double = 0
    ) -> Animation {
        let frequency = (max(stiffness, 1e-6) / max(mass, 1e-6)).squareRoot()
        return spring(response: 2 * .pi / frequency, dampingFraction: damping / (2 * max(mass, 1e-6) * frequency))
    }
    public static func snappy(duration: Double = 0.5, extraBounce: Double = 0) -> Animation {
        Animation(name: "snappy(\(duration),\(extraBounce))", curve: Spring.snappy(duration: duration, extraBounce: extraBounce).curve)
    }
    public static func smooth(duration: Double = 0.5, extraBounce: Double = 0) -> Animation {
        Animation(name: "smooth(\(duration),\(extraBounce))", curve: Spring.smooth(duration: duration, extraBounce: extraBounce).curve)
    }
    public static func bouncy(duration: Double = 0.5, extraBounce: Double = 0) -> Animation {
        Animation(name: "bouncy(\(duration),\(extraBounce))", curve: Spring.bouncy(duration: duration, extraBounce: extraBounce).curve)
    }

    nonisolated public func delay(_ delay: Double) -> Animation { adding(.delay(delay)) }
    nonisolated public func speed(_ speed: Double) -> Animation { adding(.speed(speed)) }
    nonisolated public func repeatCount(_ repeatCount: Int, autoreverses: Bool = true) -> Animation {
        adding(.repeats(Double(max(repeatCount, 0)), autoreverses: autoreverses))
    }
    nonisolated public func repeatForever(autoreverses: Bool = true) -> Animation {
        adding(.repeats(.infinity, autoreverses: autoreverses))
    }

    /// This for one change: what an animation of the app's own keeps isn't shared with others.
    nonisolated var started: Animation {
        guard case .own(let own) = curve else { return self }
        var result = self
        result.curve = .own(own.started)
        return result
    }

    var own: _OwnCurve? {
        if case .own(let own) = curve { own } else { nil }
    }

    /// This in place of `other`, which has gone on for `time`, if it is the app's own and wants to go on with it.
    func merged(with other: Animation, at time: Double) -> Animation? {
        guard steps.isEmpty, let merged = own?.merged(with: other, at: time) else { return nil }
        var result = self
        result.curve = .own(merged)
        return result
    }

    nonisolated private func adding(_ step: Step) -> Animation {
        var result = self
        result.steps.append(step)
        return result
    }
}

// MARK: - Over time

extension Animation {
    /// How far along the change is after `time` seconds: 0 is the old value, 1 the new one, and
    /// springs go beyond. Nil once it is over.
    func progress(at time: Double) -> Double? { progress(at: time, steps: steps[...]) }

    /// The same for a spring that took over something moving: `speed` is how fast it went, in changes a second.
    func progress(at time: Double, speed: Double) -> Double? {
        let rest = progress(at: time)
        guard speed != 0, let push = push(at: time, steps: steps[...]) else { return rest }
        if rest == nil, abs(speed) * push.bound < 0.001 { return nil }
        return (rest ?? 1) + speed * push.value
    }

    func speed(at time: Double, speed: Double) -> Double {
        let step = 1e-4
        if let own, steps.isEmpty {
            if let known = own.velocity(at: time) { return known }
            guard let now = own.peek(at: time), let next = own.peek(at: time + step) else { return 0 }
            return (next - now) / step
        }
        guard let now = progress(at: time, speed: speed), let next = progress(at: time + step, speed: speed) else { return 0 }
        return (next - now) / step
    }

    /// Where a spring at rest is, `time` after it got a speed of 1, and how far it still goes at
    /// most. Nil for what isn't a spring: that starts anew.
    func push(at time: Double) -> (value: Double, bound: Double)? { push(at: time, steps: steps[...]) }

    private func push(at time: Double, steps: ArraySlice<Step>) -> (value: Double, bound: Double)? {
        guard case .spring(let response, let damping) = curve, response > 0 else { return nil }
        guard let step = steps.last else {
            let time = max(time, 0), frequency = 2 * .pi / response
            let decay = max(damping, 0) * frequency
            if damping < 0.9999 {
                let swing = frequency * (1 - max(damping, 0) * max(damping, 0)).squareRoot()
                return (exp(-decay * time) * sin(swing * time) / swing, exp(-decay * time) / swing)
            }
            if damping < 1.0001 {
                let value = time * exp(-frequency * time)
                return (value, time * frequency < 1 ? 1 / frequency : value)
            }
            let root = frequency * (damping * damping - 1).squareRoot()
            let slow = exp((-decay + root) * time), fast = exp((-decay - root) * time)
            return ((slow - fast) / (2 * root), slow / (2 * root))
        }
        switch step {
        case .delay(let delay): return time < delay ? (0, .infinity) : push(at: time - delay, steps: steps.dropLast())
        case .speed(let speed):
            guard speed > 0 else { return nil }
            return push(at: time * speed, steps: steps.dropLast()).map { ($0.value / speed, $0.bound / speed) }
        case .repeats: return nil
        }
    }

    /// Until nothing moves any more.
    var duration: Double { duration(settled: true, steps: steps[...]) }

    /// Until it looks done; a spring still settles after that.
    var logicalDuration: Double { completesAfter ?? duration(settled: false, steps: steps[...]) }

    private func progress(at time: Double, steps: ArraySlice<Step>) -> Double? {
        guard let step = steps.last else {
            if case .own(let own) = curve { return own.progress(at: max(time, 0)) }
            guard time < duration(settled: true, steps: []) else { return nil }
            switch curve {
            case .bezier(let curve, let duration): return curve.value(at: max(time, 0) / duration)
            case .spring(let response, let damping): return Self.springProgress(max(time, 0), response, damping)
            case .own: return nil
            }
        }
        let inner = steps.dropLast()
        switch step {
        case .delay(let delay):
            return time < delay ? 0 : progress(at: time - delay, steps: inner)
        case .speed(let speed):
            return speed > 0 ? progress(at: time * speed, steps: inner) : 0
        case .repeats(let count, let autoreverses):
            let length = duration(settled: true, steps: inner)
            guard length > 0, length.isFinite else { return progress(at: time, steps: inner) }
            let round = (max(time, 0) / length).rounded(.down)
            guard round < count else { return nil }
            let within = max(time, 0) - round * length
            let turnsBack = autoreverses && round.truncatingRemainder(dividingBy: 2) == 1
            return progress(at: turnsBack ? length - within : within, steps: inner) ?? 1
        }
    }

    private func duration(settled: Bool, steps: ArraySlice<Step>) -> Double {
        guard let step = steps.last else {
            switch curve {
            case .bezier(_, let duration): return max(duration, 0)
            case .spring(let response, let damping): return settled ? Self.settling(response, damping) : max(response, 0)
            case .own(let own): return own.duration(settled: settled)
            }
        }
        let inner = steps.dropLast()
        switch step {
        case .delay(let delay): return max(delay, 0) + duration(settled: settled, steps: inner)
        case .speed(let speed): return speed > 0 ? duration(settled: settled, steps: inner) / speed : .infinity
        case .repeats(let count, _): return count == 0 ? 0 : duration(settled: true, steps: inner) * count
        }
    }

    static func springProgress(_ time: Double, _ response: Double, _ damping: Double) -> Double {
        guard response > 0 else { return 1 }
        let frequency = 2 * .pi / response
        let decay = max(damping, 0) * frequency
        if damping < 0.9999 {
            let swing = frequency * (1 - max(damping, 0) * max(damping, 0)).squareRoot()
            return 1 - exp(-decay * time) * (cos(swing * time) + decay / swing * sin(swing * time))
        }
        if damping < 1.0001 { return 1 - exp(-frequency * time) * (1 + frequency * time) }
        let root = frequency * (damping * damping - 1).squareRoot()
        let slow = -decay + root, fast = -decay - root
        return 1 - (fast * exp(slow * time) - slow * exp(fast * time)) / (fast - slow)
    }

    /// When a spring stays within a thousandth of the new value.
    static func settling(_ response: Double, _ damping: Double) -> Double {
        guard response > 0 else { return 0 }
        guard damping > 0.01 else { return .infinity }
        let frequency = 2 * .pi / response
        if damping < 0.95 { return 6.91 / (damping * frequency) }
        var time = 6.91 / frequency
        while abs(1 - springProgress(time, response, damping)) > 0.001, time < 1000 * response { time *= 1.05 }
        return time
    }
}

/// A curve from 0 to 1.
public struct UnitCurve: Equatable, Hashable, Sendable {
    let x1, y1, x2, y2: Double

    nonisolated init(x1: Double, y1: Double, x2: Double, y2: Double) {
        self.x1 = min(max(x1, 0), 1)
        self.y1 = y1
        self.x2 = min(max(x2, 0), 1)
        self.y2 = y2
    }

    nonisolated public static func bezier(startControlPoint: UnitPoint, endControlPoint: UnitPoint) -> UnitCurve {
        UnitCurve(x1: startControlPoint.x, y1: startControlPoint.y, x2: endControlPoint.x, y2: endControlPoint.y)
    }

    nonisolated public static let linear = UnitCurve(x1: 0, y1: 0, x2: 1, y2: 1)
    nonisolated public static let easeInOut = UnitCurve(x1: 0.42, y1: 0, x2: 0.58, y2: 1)
    nonisolated public static let easeIn = UnitCurve(x1: 0.42, y1: 0, x2: 1, y2: 1)
    nonisolated public static let easeOut = UnitCurve(x1: 0, y1: 0, x2: 0.58, y2: 1)
    nonisolated public static let circularEaseIn = UnitCurve(x1: 0.55, y1: 0, x2: 1, y2: 0.45)
    nonisolated public static let circularEaseOut = UnitCurve(x1: 0, y1: 0.55, x2: 0.45, y2: 1)
    nonisolated public static let circularEaseInOut = UnitCurve(x1: 0.85, y1: 0, x2: 0.15, y2: 1)

    nonisolated public var inverse: UnitCurve { UnitCurve(x1: y1, y1: x1, x2: y2, y2: x2) }

    nonisolated public func value(at progress: Double) -> Double {
        let x = min(max(progress, 0), 1)
        if x == 0 || x == 1 || (x1 == y1 && x2 == y2) { return x }
        func along(_ t: Double, _ a: Double, _ b: Double) -> Double {
            3 * (1 - t) * (1 - t) * t * a + 3 * (1 - t) * t * t * b + t * t * t
        }
        var low = 0.0, high = 1.0
        for _ in 0..<30 {
            let middle = (low + high) / 2
            if along(middle, x1, x2) < x { low = middle } else { high = middle }
        }
        return along((low + high) / 2, y1, y2)
    }
}

public struct Spring: Equatable, Hashable, Sendable {
    public let duration: Double
    public let bounce: Double
    public let response: Double
    public let dampingRatio: Double

    nonisolated public init(duration: TimeInterval = 0.5, bounce: Double = 0.0) {
        self.duration = duration
        self.bounce = bounce
        self.response = duration
        self.dampingRatio = bounce < 0 ? 1 / max(1 + bounce, 0.001) : max(0.0, 1.0 - bounce)
    }

    nonisolated public init(response: Double, dampingRatio: Double = 0.825) {
        self.duration = response
        self.bounce = max(-1.0, 1.0 - dampingRatio)
        self.response = response
        self.dampingRatio = dampingRatio
    }

    nonisolated var curve: Animation.Curve { .spring(response: response, damping: dampingRatio) }

    nonisolated public var settlingDuration: TimeInterval { Animation.settling(response, dampingRatio) }

    nonisolated public static var smooth: Spring { Spring(duration: 0.5, bounce: 0.0) }
    nonisolated public static var snappy: Spring { Spring(duration: 0.5, bounce: 0.15) }
    nonisolated public static var bouncy: Spring { Spring(duration: 0.5, bounce: 0.3) }

    nonisolated public static func smooth(duration: TimeInterval = 0.5, extraBounce: Double = 0.0) -> Spring {
        Spring(duration: duration, bounce: extraBounce)
    }

    nonisolated public static func snappy(duration: TimeInterval = 0.5, extraBounce: Double = 0.0) -> Spring {
        Spring(duration: duration, bounce: 0.15 + extraBounce)
    }

    nonisolated public static func bouncy(duration: TimeInterval = 0.5, extraBounce: Double = 0.0) -> Spring {
        Spring(duration: duration, bounce: 0.3 + extraBounce)
    }
}
