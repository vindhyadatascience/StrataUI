import Foundation

/// Everyone who wants to know that work arrived on Swift's main queue. The process has one watcher
/// for that queue, and each window needs its own wake-up.
final class WakeupRegistry: @unchecked Sendable {
    typealias Wake = @Sendable () -> Void

    /// Held while adding and removing, so that starting and stopping the watcher keep their order.
    private let changes = NSLock()
    /// Held while calling, so that nothing is called once `remove` has returned.
    private let calls = NSLock()
    private var wakes: [Int: Wake] = [:]
    private var nextID = 1
    private var hostID: Int?
    private let watch: @Sendable (Bool) -> Void

    /// - Parameter watch: Starts and stops the watcher. Stopping may wait for a `wakeAll` under way.
    init(watch: @escaping @Sendable (Bool) -> Void) {
        self.watch = watch
    }

    func add(_ wake: @escaping Wake) -> Int {
        changes.withLock { insert(wake) }
    }

    func remove(_ id: Int) {
        changes.withLock { delete(id) }
    }

    /// The one wake-up a host registers through the C ABI, which replaces its previous one.
    func setHost(_ wake: Wake?) {
        changes.withLock {
            let previous = hostID
            hostID = wake.map(insert)
            if let previous { delete(previous) }
        }
    }

    func wakeAll() {
        calls.withLock { wakes.values.forEach { $0() } }
    }

    private func insert(_ wake: @escaping Wake) -> Int {
        let id = nextID
        nextID += 1
        let isFirst = calls.withLock {
            wakes[id] = wake
            return wakes.count == 1
        }
        if isFirst { watch(true) }
        return id
    }

    private func delete(_ id: Int) {
        let (wasThere, isEmpty) = calls.withLock { (wakes.removeValue(forKey: id) != nil, wakes.isEmpty) }
        guard wasThere else { return }
        if isEmpty {
            watch(false)
        } else {
            // The watcher waits until someone drains the queue, which may have been left to this one.
            wakeAll()
        }
    }
}
