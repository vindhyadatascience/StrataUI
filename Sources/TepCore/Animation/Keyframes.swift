// The course of a keyframe track.

import Foundation

public struct _KeyframeSegment<Value> {
    enum Motion {
        case curve(UnitCurve)
        case spring(Spring)
        /// With the speed at its ends, if given. Between cubic keyframes the speed doesn't jump.
        case cubic(Value?, Value?)
    }

    let to: Value
    let duration: Double
    let motion: Motion

    private nonisolated var isCubic: Bool {
        if case .cubic = motion { true } else { false }
    }

    nonisolated static func value(of segments: [Self], from initial: Value, at time: Double) -> Value {
        var start = initial
        var elapsed = 0.0
        for (index, segment) in segments.enumerated() {
            guard time < elapsed + segment.duration else {
                elapsed += segment.duration
                start = segment.to
                continue
            }
            let part = (time - elapsed) / segment.duration
            switch segment.motion {
            case .curve(let curve): return between(start, segment.to, curve.value(at: part))
            case .spring(let spring):
                return between(start, segment.to, Animation.springProgress(time - elapsed, spring.response, spring.dampingRatio))
            case .cubic(let first, let last):
                /// The speed at a keyframe with cubic ones on both sides is that from the one before to the one after it.
                func speed(at joint: Int) -> Value? {
                    guard joint > 0, joint < segments.count, segments[joint - 1].isCubic, segments[joint].isCubic else { return nil }
                    let before = joint == 1 ? initial : segments[joint - 2].to
                    let length = segments[joint - 1].duration + segments[joint].duration
                    guard length > 0 else { return nil }
                    return _weightedSum([(1 / length, segments[joint].to), (-1 / length, before)])
                }
                let square = part * part, cube = square * part
                var parts = [(weight: 2 * cube - 3 * square + 1, value: start), (weight: 3 * square - 2 * cube, value: segment.to)]
                if let speed = first ?? speed(at: index) { parts.append((segment.duration * (cube - 2 * square + part), speed)) }
                if let speed = last ?? speed(at: index + 1) { parts.append((segment.duration * (cube - square), speed)) }
                return _weightedSum(parts) ?? start
            }
        }
        return start
    }

    private nonisolated static func between(_ a: Value, _ b: Value, _ progress: Double) -> Value {
        _weightedSum([(1 - progress, a), (progress, b)]) ?? a
    }
}
