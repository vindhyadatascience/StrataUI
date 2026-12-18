import Foundation
import Observation

/// Thread-safe dirty-node signal queue used by `Observation.withObservationTracking`.
///
/// Because `Observation`'s `onChange` callback fires synchronously inside `willSet`
/// (before the new property value is written, and potentially from any thread),
/// we record the invalidated node IDs under a lightweight lock and schedule an
/// `@MainActor` reconciler flush to run after the setter finishes.
final class ObservationDirtyQueue: @unchecked Sendable {
    private let lock = NSLock()
    private var dirtyNodeIDs: Set<UInt64> = []

    func markDirty(_ nodeID: UInt64) {
        lock.lock()
        dirtyNodeIDs.insert(nodeID)
        lock.unlock()
    }

    func drain() -> Set<UInt64> {
        lock.lock()
        let result = dirtyNodeIDs
        dirtyNodeIDs.removeAll()
        lock.unlock()
        return result
    }

    var hasPending: Bool {
        lock.lock()
        let pending = !dirtyNodeIDs.isEmpty
        lock.unlock()
        return pending
    }
}

enum ObservationBridge {
    /// Evaluates `body` while tracking any `@Observable` property reads.
    /// When a tracked property subsequently mutates, `onChange` fires once.
    @MainActor
    static func track<T>(
        _ body: @MainActor () -> T,
        onChange: @escaping @Sendable () -> Void
    ) -> T {
        withObservationTracking {
            body()
        } onChange: {
            onChange()
        }
    }
}
