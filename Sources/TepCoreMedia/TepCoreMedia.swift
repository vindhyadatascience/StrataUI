// The time types of CoreMedia, for platforms without it.

import Foundation

public typealias CMTimeValue = Int64
public typealias CMTimeScale = Int32
public typealias CMTimeEpoch = Int64

public struct CMTimeFlags: OptionSet, Hashable, Sendable {
    public let rawValue: UInt32
    public init(rawValue: UInt32) { self.rawValue = rawValue }

    public static let valid = CMTimeFlags(rawValue: 1)
    public static let hasBeenRounded = CMTimeFlags(rawValue: 2)
    public static let positiveInfinity = CMTimeFlags(rawValue: 4)
    public static let negativeInfinity = CMTimeFlags(rawValue: 8)
    public static let indefinite = CMTimeFlags(rawValue: 16)
    public static let impliedValueFlagsMask: CMTimeFlags = [.positiveInfinity, .negativeInfinity, .indefinite]
}

/// `value / timescale` seconds.
public struct CMTime: Sendable {
    public var value: CMTimeValue
    public var timescale: CMTimeScale
    public var flags: CMTimeFlags
    public var epoch: CMTimeEpoch

    public init() { self.init(value: 0, timescale: 0, flags: [], epoch: 0) }

    public init(value: CMTimeValue, timescale: CMTimeScale, flags: CMTimeFlags, epoch: CMTimeEpoch) {
        self.value = value
        self.timescale = timescale
        self.flags = flags
        self.epoch = epoch
    }

    public init(value: CMTimeValue, timescale: CMTimeScale) {
        self.init(value: value, timescale: timescale, flags: timescale > 0 ? .valid : [], epoch: 0)
    }

    public init(seconds: Double, preferredTimescale: CMTimeScale) {
        guard !seconds.isNaN, preferredTimescale > 0 else { self = .invalid; return }
        let exact = seconds * Double(preferredTimescale)
        guard let value = CMTimeValue(exactly: exact.rounded()) else {
            self = seconds > 0 ? .positiveInfinity : .negativeInfinity
            return
        }
        self.init(value: value, timescale: preferredTimescale)
        if Double(value) != exact { flags.insert(.hasBeenRounded) }
    }

    public static let zero = CMTime(value: 0, timescale: 1)
    public static let invalid = CMTime()
    public static let indefinite = CMTime(value: 0, timescale: 0, flags: [.valid, .indefinite], epoch: 0)
    public static let positiveInfinity = CMTime(value: 0, timescale: 0, flags: [.valid, .positiveInfinity], epoch: 0)
    public static let negativeInfinity = CMTime(value: 0, timescale: 0, flags: [.valid, .negativeInfinity], epoch: 0)

    public var isValid: Bool { flags.contains(.valid) }
    public var isIndefinite: Bool { isValid && flags.contains(.indefinite) }
    public var isPositiveInfinity: Bool { isValid && flags.contains(.positiveInfinity) }
    public var isNegativeInfinity: Bool { isValid && flags.contains(.negativeInfinity) }
    public var isNumeric: Bool { isValid && flags.isDisjoint(with: .impliedValueFlagsMask) }
    public var hasBeenRounded: Bool { isNumeric && flags.contains(.hasBeenRounded) }

    public var seconds: Double {
        if isNumeric { return Double(value) / Double(timescale) }
        return isPositiveInfinity ? .infinity : isNegativeInfinity ? -.infinity : .nan
    }

    public func convertScale(_ timescale: CMTimeScale, method: CMTimeRoundingMethod) -> CMTime {
        guard isNumeric, timescale > 0 else { return isNumeric ? .invalid : self }
        let product = value.multipliedFullWidth(by: Int64(timescale))
        guard product.high == (product.low > Int64.max.magnitude ? -1 : 0) else {
            return CMTime(seconds: seconds, preferredTimescale: timescale)
        }
        let scaled = Int64(truncatingIfNeeded: product.low), divisor = Int64(self.timescale)
        var (result, rest) = scaled.quotientAndRemainder(dividingBy: divisor)
        let away: Int64 = scaled < 0 ? -1 : 1
        switch method {
        case .roundHalfAwayFromZero: if rest.magnitude * 2 >= divisor.magnitude { result += away }
        case .roundTowardZero: break
        case .roundAwayFromZero: if rest != 0 { result += away }
        case .roundTowardPositiveInfinity: if rest > 0 { result += 1 }
        case .roundTowardNegativeInfinity: if rest < 0 { result -= 1 }
        }
        var time = CMTime(value: result, timescale: timescale)
        if rest != 0 || hasBeenRounded { time.flags.insert(.hasBeenRounded) }
        return time
    }

    private static func combined(_ a: CMTime, _ b: CMTime, _ combine: (Int64, Int64) -> (partialValue: Int64, overflow: Bool)) -> CMTime {
        // In a scale that both fit in, or the finer one.
        var (x, y) = (Int64(a.timescale), Int64(b.timescale))
        while y != 0 { (x, y) = (y, x % y) }
        let shared = Int64(a.timescale) / x * Int64(b.timescale)
        let scale = CMTimeScale(exactly: shared) ?? max(a.timescale, b.timescale)
        let first = a.convertScale(scale, method: .default), second = b.convertScale(scale, method: .default)
        let (value, overflow) = combine(first.value, second.value)
        if overflow { return first.value > 0 ? .positiveInfinity : .negativeInfinity }
        return CMTime(value: value, timescale: scale, flags: first.flags.union(second.flags), epoch: a.epoch)
    }

    public static func + (a: CMTime, b: CMTime) -> CMTime {
        if a.isNumeric, b.isNumeric { return combined(a, b) { $0.addingReportingOverflow($1) } }
        if !a.isValid || !b.isValid { return .invalid }
        if a.isIndefinite || b.isIndefinite { return .indefinite }
        if a.isNumeric { return b }
        return b.isNumeric || a.flags == b.flags ? a : .invalid
    }

    public static func - (a: CMTime, b: CMTime) -> CMTime {
        if a.isNumeric, b.isNumeric { return combined(a, b) { $0.subtractingReportingOverflow($1) } }
        return a + (b.isPositiveInfinity ? .negativeInfinity : b.isNegativeInfinity ? .positiveInfinity : b)
    }
}

public enum CMTimeRoundingMethod: UInt32, Sendable {
    case roundHalfAwayFromZero = 1, roundTowardZero, roundAwayFromZero
    case roundTowardPositiveInfinity = 5, roundTowardNegativeInfinity
    public static let `default` = CMTimeRoundingMethod.roundHalfAwayFromZero
}

extension CMTime: Comparable, Hashable {
    /// After all numbers come infinite, indefinite and invalid times.
    private var rank: Int {
        !isValid ? 4 : isNegativeInfinity ? 0 : isNumeric ? 1 : isPositiveInfinity ? 2 : 3
    }

    private static func order(_ a: CMTime, _ b: CMTime) -> Int {
        guard a.rank == b.rank else { return a.rank < b.rank ? -1 : 1 }
        guard a.isNumeric else { return 0 }
        let x = a.value.multipliedFullWidth(by: Int64(b.timescale)), y = b.value.multipliedFullWidth(by: Int64(a.timescale))
        if x.high != y.high { return x.high < y.high ? -1 : 1 }
        return x.low == y.low ? 0 : x.low < y.low ? -1 : 1
    }

    public static func == (a: CMTime, b: CMTime) -> Bool { order(a, b) == 0 }
    public static func < (a: CMTime, b: CMTime) -> Bool { order(a, b) < 0 }
    public func hash(into hasher: inout Hasher) {
        hasher.combine(rank)
        if isNumeric { hasher.combine(seconds) }
    }
}

public struct CMTimeRange: Hashable, Sendable {
    public var start: CMTime
    public var duration: CMTime

    public init(start: CMTime, duration: CMTime) {
        self.start = start
        self.duration = duration
    }

    public init(start: CMTime, end: CMTime) { self.init(start: start, duration: end - start) }

    public static let zero = CMTimeRange(start: .zero, duration: .zero)
    public static let invalid = CMTimeRange(start: .invalid, duration: .invalid)

    public var end: CMTime { start + duration }
    public var isValid: Bool { start.isValid && duration.isValid }
    public var isEmpty: Bool { isValid && duration == .zero }
    public func containsTime(_ time: CMTime) -> Bool { isValid && time.isValid && time >= start && time < end }
}

public func CMTimeMake(value: Int64, timescale: Int32) -> CMTime { CMTime(value: value, timescale: timescale) }
public func CMTimeMakeWithSeconds(_ seconds: Double, preferredTimescale: Int32) -> CMTime {
    CMTime(seconds: seconds, preferredTimescale: preferredTimescale)
}
public func CMTimeGetSeconds(_ time: CMTime) -> Double { time.seconds }
public func CMTimeAdd(_ a: CMTime, _ b: CMTime) -> CMTime { a + b }
public func CMTimeSubtract(_ a: CMTime, _ b: CMTime) -> CMTime { a - b }
public func CMTimeCompare(_ a: CMTime, _ b: CMTime) -> Int32 { a == b ? 0 : a < b ? -1 : 1 }
