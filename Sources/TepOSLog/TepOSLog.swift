import Foundation

// Pure-Swift drop-in compatibility implementation of Apple's `OSLog` / `os.Logger` API
// for Android, Linux, and Windows (plus deterministic sink capture for unit tests).

public enum OSLogType: UInt8, Equatable, Hashable, Sendable {
    case `default` = 0
    case info = 1
    case debug = 2
    case error = 16
    case fault = 17

    public var label: String {
        switch self {
        case .default: return "NOTICE"
        case .info: return "INFO"
        case .debug: return "DEBUG"
        case .error: return "ERROR"
        case .fault: return "FAULT"
        }
    }
}

public struct OSLogPrivacy: Equatable, Hashable, Sendable {
    public let isPrivate: Bool

    nonisolated private init(isPrivate: Bool) {
        self.isPrivate = isPrivate
    }

    nonisolated public static let auto = OSLogPrivacy(isPrivate: false)
    nonisolated public static let `public` = OSLogPrivacy(isPrivate: false)
    nonisolated public static let `private` = OSLogPrivacy(isPrivate: true)
    nonisolated public static let sensitive = OSLogPrivacy(isPrivate: true)

    nonisolated public static func `private`(mask: OSLogPrivacyMask) -> OSLogPrivacy {
        _ = mask
        return .private
    }

    nonisolated public static func sensitive(mask: OSLogPrivacyMask) -> OSLogPrivacy {
        _ = mask
        return .sensitive
    }
}

public enum OSLogPrivacyMask: Equatable, Hashable, Sendable {
    case none
    case hash
}

public enum OSLogStringAlignment: Equatable, Hashable, Sendable {
    case none
    case left(columns: Int)
    case right(columns: Int)
}

public enum OSLogIntegerFormatting: Equatable, Hashable, Sendable {
    case decimal
    case hex
    case octal
}

public enum OSLogFloatFormatting: Equatable, Hashable, Sendable {
    case fixed
    case hybrid
    case exponential
}

public enum OSLogBoolFormat: Equatable, Hashable, Sendable {
    case truth
    case answer
}

public struct OSLogMessage: ExpressibleByStringLiteral, ExpressibleByStringInterpolation, Equatable, Hashable, Sendable {
    public let rendered: String

    nonisolated public init(stringLiteral value: String) {
        self.rendered = value
    }

    nonisolated public init(stringInterpolation: StringInterpolation) {
        self.rendered = stringInterpolation.storage
    }

    public struct StringInterpolation: StringInterpolationProtocol {
        fileprivate var storage = ""

        nonisolated public init(literalCapacity: Int, interpolationCount: Int) {
            storage.reserveCapacity(literalCapacity + interpolationCount * 12)
        }

        nonisolated public mutating func appendLiteral(_ literal: String) {
            storage.append(literal)
        }

        nonisolated public mutating func appendInterpolation(
            _ value: String,
            align: OSLogStringAlignment = .none,
            privacy: OSLogPrivacy = .auto
        ) {
            _ = align
            storage.append(privacy.isPrivate ? "<private>" : value)
        }

        nonisolated public mutating func appendInterpolation<T: CustomStringConvertible>(
            _ value: T,
            align: OSLogStringAlignment = .none,
            privacy: OSLogPrivacy = .auto
        ) {
            _ = align
            storage.append(privacy.isPrivate ? "<private>" : value.description)
        }

        nonisolated public mutating func appendInterpolation<T: BinaryInteger>(
            _ value: T,
            format: OSLogIntegerFormatting = .decimal,
            align: OSLogStringAlignment = .none,
            privacy: OSLogPrivacy = .auto
        ) {
            _ = align
            if privacy.isPrivate {
                storage.append("<private>")
                return
            }
            switch format {
            case .decimal: storage.append(String(value, radix: 10))
            case .hex: storage.append(String(value, radix: 16))
            case .octal: storage.append(String(value, radix: 8))
            }
        }

        nonisolated public mutating func appendInterpolation<T: BinaryFloatingPoint>(
            _ value: T,
            format: OSLogFloatFormatting = .hybrid,
            align: OSLogStringAlignment = .none,
            privacy: OSLogPrivacy = .auto
        ) {
            _ = (format, align)
            storage.append(privacy.isPrivate ? "<private>" : String(Double(value)))
        }

        nonisolated public mutating func appendInterpolation(
            _ value: Bool,
            format: OSLogBoolFormat = .truth,
            privacy: OSLogPrivacy = .auto
        ) {
            if privacy.isPrivate {
                storage.append("<private>")
                return
            }
            switch format {
            case .truth: storage.append(value ? "true" : "false")
            case .answer: storage.append(value ? "YES" : "NO")
            }
        }

        nonisolated public mutating func appendInterpolation<T>(
            _ value: T,
            privacy: OSLogPrivacy = .auto
        ) {
            storage.append(privacy.isPrivate ? "<private>" : String(describing: value))
        }
    }
}

public struct TepOSLogRecord: Equatable, Hashable, Sendable {
    public let subsystem: String
    public let category: String
    public let level: OSLogType
    public let message: String

    nonisolated public init(subsystem: String, category: String, level: OSLogType, message: String) {
        self.subsystem = subsystem
        self.category = category
        self.level = level
        self.message = message
    }
}

/// Thread-safe pluggable log sink used by `TepOSLog.Logger` (defaults to standard error on
/// non-Apple platforms; tests can override it temporarily via `setSink`).
public final class TepOSLogRouter: @unchecked Sendable {
    public static let shared = TepOSLogRouter()
    private let lock = NSLock()
    private var customSink: (@Sendable (TepOSLogRecord) -> Void)?

    private init() {}

    public func setSink(_ sink: (@Sendable (TepOSLogRecord) -> Void)?) {
        lock.lock()
        customSink = sink
        lock.unlock()
    }

    public func emit(_ record: TepOSLogRecord) {
        lock.lock()
        let sink = customSink
        lock.unlock()
        if let sink {
            sink(record)
        } else {
            let prefix = record.subsystem.isEmpty ? record.category : "\(record.subsystem)/\(record.category)"
            let line = "[\(record.level.label)] [\(prefix)] \(record.message)\n"
            // A windowed app (a Windows GUI process) has no standard error, and the non-throwing
            // write traps on a write that fails: drop the line instead.
            try? FileHandle.standardError.write(contentsOf: Data(line.utf8))
        }
    }
}

public final class OSLog: @unchecked Sendable {
    public let subsystem: String
    public let category: String
    public let isEnabled: Bool

    nonisolated public static let `default` = OSLog(subsystem: "", category: "default")
    nonisolated public static let disabled = OSLog(subsystem: "", category: "disabled", isEnabled: false)

    nonisolated public init(subsystem: String, category: String, isEnabled: Bool = true) {
        self.subsystem = subsystem
        self.category = category
        self.isEnabled = isEnabled
    }
}

public struct Logger: Sendable {
    public let subsystem: String
    public let category: String
    private let isEnabled: Bool

    nonisolated public init(_ log: OSLog = .default) {
        self.subsystem = log.subsystem
        self.category = log.category
        self.isEnabled = log.isEnabled
    }

    nonisolated public init(subsystem: String, category: String) {
        self.subsystem = subsystem
        self.category = category
        self.isEnabled = true
    }

    nonisolated public func log(level: OSLogType = .default, _ message: OSLogMessage) {
        guard isEnabled else { return }
        TepOSLogRouter.shared.emit(
            TepOSLogRecord(subsystem: subsystem, category: category, level: level, message: message.rendered)
        )
    }

    nonisolated public func log(_ message: OSLogMessage) {
        log(level: .default, message)
    }

    nonisolated public func trace(_ message: OSLogMessage) {
        log(level: .debug, message)
    }

    nonisolated public func debug(_ message: OSLogMessage) {
        log(level: .debug, message)
    }

    nonisolated public func info(_ message: OSLogMessage) {
        log(level: .info, message)
    }

    nonisolated public func notice(_ message: OSLogMessage) {
        log(level: .default, message)
    }

    nonisolated public func warning(_ message: OSLogMessage) {
        log(level: .error, message)
    }

    nonisolated public func error(_ message: OSLogMessage) {
        log(level: .error, message)
    }

    nonisolated public func critical(_ message: OSLogMessage) {
        log(level: .fault, message)
    }

    nonisolated public func fault(_ message: OSLogMessage) {
        log(level: .fault, message)
    }
}

/// Classic `os_log` compatibility helpers matching Apple's `os` module.
nonisolated public func os_log(_ type: OSLogType = .default, log: OSLog = .default, _ message: String) {
    Logger(log).log(level: type, OSLogMessage(stringLiteral: message))
}

nonisolated public func os_log(
    _ message: StaticString,
    log: OSLog = .default,
    type: OSLogType = .default,
    _ args: CVarArg...
) {
    let format = String(describing: message)
    let rendered = args.isEmpty ? format : _formatOSLogMessage(format, args: args)
    Logger(log).log(level: type, OSLogMessage(stringLiteral: rendered))
}

/// `os_log("Loaded %d items", log: log, type: .info, count)`, with C's format specifiers.
@_disfavoredOverload
nonisolated public func os_log(
    _ message: String,
    log: OSLog = .default,
    type: OSLogType = .default,
    _ arguments: any CVarArg...
) {
    let rendered = arguments.isEmpty ? message : _formatOSLogMessage(message, args: arguments)
    Logger(log).log(level: type, OSLogMessage(stringLiteral: rendered))
}

/// Safe pure-Swift formatter for Apple `os_log` format strings (`%{public}@`, `%{private}d`, `%@`, `%d`, etc.).
nonisolated internal func _formatOSLogMessage(_ format: String, args: [CVarArg]) -> String {
    var result = ""
    var argIndex = 0
    var i = format.startIndex
    while i < format.endIndex {
        let ch = format[i]
        guard ch == "%" else {
            result.append(ch)
            i = format.index(after: i)
            continue
        }
        let next = format.index(after: i)
        guard next < format.endIndex else {
            result.append("%")
            break
        }
        if format[next] == "%" {
            result.append("%")
            i = format.index(after: next)
            continue
        }
        var cursor = next
        var isPrivate = false
        if format[cursor] == "{" {
            if let close = format[cursor...].firstIndex(of: "}") {
                let qualifier = format[format.index(after: cursor)..<close]
                if qualifier.contains("private") || qualifier.contains("sensitive") {
                    isPrivate = true
                }
                cursor = format.index(after: close)
            }
        }
        let specifier = cursor
        // Skip flags, width, precision, and length modifiers until conversion specifier.
        while cursor < format.endIndex {
            let c = format[cursor]
            if c == "@" || c.isLetter {
                cursor = format.index(after: cursor)
                if c == "l" || c == "h" || c == "z" || c == "t" || c == "j" {
                    continue
                }
                break
            }
            cursor = format.index(after: cursor)
        }
        if argIndex < args.count {
            let arg = args[argIndex]
            argIndex += 1
            // Numbers as C writes them, such as "%.2f". Texts can't go to C on every platform.
            let conversion = format[specifier..<cursor]
            let isNumber = conversion.last.map { "dDiuUxXoOfFeEgGaAc".contains($0) } == true && !conversion.contains("*")
            result.append(isPrivate ? "<private>" : isNumber ? String(format: "%" + conversion, arg) : String(describing: arg))
        } else {
            result.append(String(format[i..<cursor]))
        }
        i = cursor
    }
    return result
}

/// Pure-Swift `OSAllocatedUnfairLock<State>` compatibility wrapper (matching Apple's `os` module)
/// backed by `NSLock` for Android, Linux, and Windows.
public final class OSAllocatedUnfairLock<State>: @unchecked Sendable {
    private let underlying = NSLock()
    private var state: State

    nonisolated public init(initialState: State) {
        self.state = initialState
    }

    nonisolated public convenience init() where State == () {
        self.init(initialState: ())
    }

    nonisolated public func withLock<R>(_ body: (inout State) throws -> R) rethrows -> R {
        underlying.lock()
        defer { underlying.unlock() }
        return try body(&state)
    }

    nonisolated public func withLockUnchecked<R>(_ body: (inout State) throws -> R) rethrows -> R {
        underlying.lock()
        defer { underlying.unlock() }
        return try body(&state)
    }

    nonisolated public func withLockIfAvailable<R>(_ body: (inout State) throws -> R) rethrows -> R? {
        guard underlying.try() else { return nil }
        defer { underlying.unlock() }
        return try body(&state)
    }

    nonisolated public func withLockIfAvailableUnchecked<R>(_ body: (inout State) throws -> R) rethrows -> R? {
        guard underlying.try() else { return nil }
        defer { underlying.unlock() }
        return try body(&state)
    }

    nonisolated public func lock() where State == () {
        underlying.lock()
    }

    nonisolated public func unlock() where State == () {
        underlying.unlock()
    }

    nonisolated public func lockIfAvailable() -> Bool where State == () {
        underlying.try()
    }
}
