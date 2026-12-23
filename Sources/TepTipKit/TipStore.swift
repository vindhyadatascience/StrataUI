// What has happened with tips: shown, put away, events and parameters.

import Foundation
import Observation
import TepCore

final class TipStore: @unchecked Sendable, Observable {
    struct Donation: Codable { var date: Date; var info: Data }

    struct Record: Codable {
        var displays = 0
        var seconds: TimeInterval = 0
        var reason: Tips.InvalidationReason?
    }

    struct State: Codable {
        var tips: [String: Record] = [:]
        var events: [String: [Donation]] = [:]
        var parameters: [String: Data] = [:]
        var lastShown: String?
        var lastShownDate: Date?
        /// Parameters that aren't saved.
        var transient: [String: Data] = [:]

        enum CodingKeys: CodingKey { case tips, events, parameters, lastShown, lastShownDate }
    }

    enum Location: Equatable { case preferences, file(URL) }

    static let shared = TipStore()
    static let key = "TipKit.datastore"

    private let lock = NSRecursiveLock()
    private let registrar = ObservationRegistrar()
    private var state = State()
    private var isConfigured = false, isLoaded = false, startsOver = false
    private var location = Location.preferences
    private var frequency: TimeInterval = 0
    private var shown: [ObjectIdentifier: Bool] = [:]
    private var showsAll: Bool?
    private var watchers: [UUID: @Sendable () -> Void] = [:]
    private var version: Int { 0 }

    static func encoded(_ value: some Encodable) -> Data? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return try? encoder.encode([value]) // an array, as not every Foundation takes a single value
    }

    static func decoded<Value: Decodable>(_ data: Data) -> Value? {
        (try? JSONDecoder().decode([Value].self, from: data))?.first
    }

    func read<T>(_ body: (State) -> T) -> T {
        registrar.access(self, keyPath: \.version)
        return lock.withLock { body(state) }
    }

    func change(_ body: (inout State) -> Void) {
        lock.withLock { body(&state) }
        onMain { $0.changed() }
    }

    /// Now if this is the UI's thread, and soon otherwise.
    private func onMain(_ body: @escaping @MainActor @Sendable (TipStore) -> Void) {
        if TepUIThread.isMainActorContext {
            MainActor.assumeIsolated { body(self) }
        } else {
            Task { @MainActor in body(self) }
        }
    }

    /// After the change, so that views that update at once see it.
    @MainActor private func changed(saves: Bool = true) {
        registrar.withMutation(of: self, keyPath: \.version) {}
        for watcher in lock.withLock({ Array(watchers.values) }) { watcher() }
        if saves, lock.withLock({ isLoaded }) { save() }
    }

    // MARK: Keeping

    func configure(_ options: [Tips.ConfigurationOption]) throws {
        try lock.withLock {
            if isConfigured { throw TipKitError.tipsDatastoreAlreadyConfigured }
            isConfigured = true
            for option in options {
                switch option.kind {
                case .frequency(let seconds): frequency = seconds
                case .location(let place): location = place
                case .ignored: break
                }
            }
        }
        onMain { $0.load() }
    }

    func reset() throws {
        try lock.withLock {
            if isConfigured { throw TipKitError.tipsDatastoreAlreadyConfigured }
            startsOver = true
            state = State()
        }
        onMain { $0.changed() }
    }

    @MainActor private func load() {
        TepDefaultsPersistence.load(.standard)
        lock.withLock {
            let data = switch location {
            case .preferences: UserDefaults.standard.data(forKey: Self.key)
            case .file(let url): try? Data(contentsOf: url)
            }
            if !startsOver, let data, let saved = try? JSONDecoder().decode(State.self, from: data) {
                // What the app has done since it started wins.
                let since = state
                state = saved
                state.tips.merge(since.tips) { $1 }
                state.events.merge(since.events) { $0 + $1 }
                state.parameters.merge(since.parameters) { $1 }
                state.transient = since.transient
            }
            isLoaded = true
        }
        changed()
    }

    @MainActor private func save() {
        let (state, location) = lock.withLock { (self.state, self.location) }
        guard let data = try? JSONEncoder().encode(state) else { return }
        switch location {
        case .preferences:
            UserDefaults.standard.set(data, forKey: Self.key)
            TepDefaultsPersistence.save(.standard)
        case .file(let url):
            try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? data.write(to: url, options: .atomic)
        }
    }

    /// As when the app starts.
    func forgetForTests() {
        lock.withLock {
            state = State()
            (isConfigured, isLoaded, startsOver, frequency, location) = (false, false, false, 0, .preferences)
            (shown, showsAll) = ([:], nil)
        }
    }

    // MARK: Showing

    func status(of tip: some Tip) -> Tips.Status {
        let type = ObjectIdentifier(Swift.type(of: (tip as? AnyTip)?.base ?? tip as any Tip))
        let id = tip.id
        let record = read { $0.tips[id] }
        let (forced, isReady, isTooSoon) = lock.withLock {
            let sinceOther = state.lastShown == id ? nil : state.lastShownDate.map { Date().timeIntervalSince($0) }
            return (shown[type] ?? showsAll, isLoaded, (sinceOther ?? .infinity) < frequency)
        }
        if let forced { return forced ? .available : .pending }
        if let reason = record?.reason { return .invalidated(reason) }
        guard isReady, tip.rules.allSatisfy({ $0.isMet() }) else { return .pending }
        let ignoresFrequency = tip.options.contains { ($0 as? Tips.IgnoresDisplayFrequency)?.value == true }
        return isTooSoon && !ignoresFrequency ? .pending : .available
    }

    func invalidate(_ id: String, _ reason: Tips.InvalidationReason) {
        change { if $0.tips[id]?.reason == nil { $0.tips[id, default: Record()].reason = reason } }
    }

    func appeared(_ id: String) {
        change {
            $0.tips[id, default: Record()].displays += 1
            $0.lastShown = id
            $0.lastShownDate = Date()
        }
    }

    func disappeared(_ tip: some Tip, after seconds: TimeInterval) {
        let id = tip.id
        change { $0.tips[id, default: Record()].seconds += seconds }
        guard read({ $0.tips[id]?.reason }) == nil else { return }
        for case let most as Tips.MaxDisplayCount in tip.options where read({ $0.tips[id]?.displays ?? 0 }) >= most.value {
            invalidate(id, .displayCountExceeded)
        }
    }

    /// How much longer a tip may show.
    func secondsLeft(for tip: some Tip) -> TimeInterval? {
        let used = lock.withLock { state.tips[tip.id]?.seconds ?? 0 }
        return tip.options.lazy.compactMap { ($0 as? Tips.MaxDisplayDuration)?.value }.min().map { max(0, $0 - used) }
    }

    func force(_ shows: Bool, _ types: [any Tip.Type]? = nil) {
        lock.withLock {
            if let types { for type in types { shown[ObjectIdentifier(type)] = shows } } else { showsAll = shows }
        }
        onMain { $0.changed(saves: false) }
    }

    /// The value now and each time it is another one.
    func updates<Value: Equatable & Sendable>(_ value: @escaping @Sendable () -> Value) -> AsyncStream<Value> {
        AsyncStream { continuation in
            let id = UUID()
            let last = LastValue(value())
            continuation.yield(last.value)
            lock.withLock {
                watchers[id] = {
                    let now = value()
                    if last.replace(with: now) { continuation.yield(now) }
                }
            }
            continuation.onTermination = { _ in self.lock.withLock { self.watchers[id] = nil } }
        }
    }

    private final class LastValue<Value: Equatable>: @unchecked Sendable {
        private(set) var value: Value
        init(_ value: Value) { self.value = value }
        /// Only called on the main actor.
        func replace(with new: Value) -> Bool {
            defer { value = new }
            return value != new
        }
    }
}

public struct TipKitError: Error, LocalizedError, Hashable, Sendable {
    public let description: String
    public var errorDescription: String? { description }

    public static let invalidPredicateValueType = TipKitError(description: "The value of a rule has an invalid type.")
    public static let missingGroupContainerEntitlements = TipKitError(description: "App Groups aren't available on this platform.")
    public static let tipsDatastoreAlreadyConfigured = TipKitError(description: "The tips datastore was already configured.")

    public static func ~= (lhs: TipKitError, rhs: any Error) -> Bool { rhs as? TipKitError == lhs }
}

public extension Tips {
    /// Loads what is known about tips. None shows before this.
    static func configure(_ configuration: [ConfigurationOption] = []) throws { try TipStore.shared.configure(configuration) }
    /// Forgets everything. Only before `configure`.
    static func resetDatastore() throws { try TipStore.shared.reset() }
    static func showAllTipsForTesting() { TipStore.shared.force(true) }
    static func showTipsForTesting(_ tips: [any Tip.Type]) { TipStore.shared.force(true, tips) }
    static func hideAllTipsForTesting() { TipStore.shared.force(false) }
    static func hideTipsForTesting(_ tips: [any Tip.Type]) { TipStore.shared.force(false, tips) }

    struct ConfigurationOption: Sendable {
        enum Kind { case frequency(TimeInterval), location(TipStore.Location), ignored }
        let kind: Kind

        /// The least time between the first showings of two different tips.
        public static func displayFrequency(_ displayFrequency: DisplayFrequency) -> Self { Self(kind: .frequency(displayFrequency.seconds)) }
        public static func datastoreLocation(_ storeLocation: DatastoreLocation) -> Self { Self(kind: .location(storeLocation.location)) }
        /// Without effect: tips stay on the device.
        public static func cloudKitContainer(_ cloudKitContainer: CloudKitContainer?) -> Self { Self(kind: .ignored) }

        public struct CloudKitContainer: Equatable, Sendable {
            let name: String?
            public static var automatic: Self { Self(name: nil) }
            public static func named(_ containerName: String) -> Self { Self(name: containerName) }
        }

        public struct DatastoreLocation: Equatable, Sendable {
            let location: TipStore.Location
            public static var applicationDefault: Self { Self(location: .preferences) }
            /// A folder.
            public static func url(_ url: URL) -> Self { Self(location: .file(url.appendingPathComponent("tips.json"))) }
            public static func groupContainer(identifier: String) throws -> Self { throw TipKitError.missingGroupContainerEntitlements }
        }

        public struct DisplayFrequency: Equatable, Sendable {
            let seconds: TimeInterval
            public static var immediate: Self { Self(seconds: 0) }
            public static var hourly: Self { Self(seconds: 3600) }
            public static var daily: Self { Self(seconds: 86_400) }
            public static var weekly: Self { Self(seconds: 7 * 86_400) }
            public static var monthly: Self { Self(seconds: 30 * 86_400) }
        }
    }
}
