import Foundation
#if canImport(Android)
import Android
#endif

/// What TepUI tells the developer of an app, once each and in debug builds only.
enum TepDiagnostics {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var reported: Set<String> = []
    /// Receives messages in place of the console, for tests.
    nonisolated(unsafe) private static var receiver: ((String) -> Void)?

    static func report(_ message: String) {
        lock.lock()
        let isNew = reported.insert(message).inserted
        let receiver = receiver
        lock.unlock()
        guard isNew else { return }
        if let receiver { return receiver(message) }
        #if canImport(Android)
        _ = __android_log_write(Int32(ANDROID_LOG_WARN.rawValue), "TepUI", message)
        #else
        try? FileHandle.standardError.write(contentsOf: Data("TepUI: \(message)\n".utf8)) // a GUI process may have no stderr
        #endif
    }

    /// The messages from `body`, including any reported before.
    static func collecting(_ body: () -> Void) -> [String] {
        nonisolated(unsafe) var messages: [String] = []
        lock.lock()
        let before = reported
        reported = []
        receiver = { messages.append($0) }
        lock.unlock()
        body()
        lock.lock()
        reported.formUnion(before)
        receiver = nil
        lock.unlock()
        return messages
    }
}

/// For a modifier that is there so that code compiles and does nothing yet.
@inline(__always)
package func _hasNoEffectYet(_ modifier: StaticString = #function) {
    #if DEBUG
    TepDiagnostics.report(".\(modifier) has no effect yet in TepUI. The view is shown without it.")
    #endif
}
