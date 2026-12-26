import Foundation

/// Pluggable key-value persistence store backing `@AppStorage` across platforms
/// (JSON file in XDG config on Linux, `%LOCALAPPDATA%` on Windows, `UserDefaults`/App Support on Apple,
/// or `InMemoryPreferencesStore` in deterministic tests).
@MainActor
public protocol PreferencesStore: AnyObject {
    func bool(forKey key: String) -> Bool?
    func integer(forKey key: String) -> Int?
    func double(forKey key: String) -> Double?
    func string(forKey key: String) -> String?
    func set(_ value: Bool, forKey key: String)
    func set(_ value: Int, forKey key: String)
    func set(_ value: Double, forKey key: String)
    func set(_ value: String, forKey key: String)
    func removeValue(forKey key: String)
    func data(forKey key: String) -> Data?
    func date(forKey key: String) -> Date?
    func set(_ value: Data, forKey key: String)
    func set(_ value: Date, forKey key: String)
}

/// For stores of only text and numbers.
public extension PreferencesStore {
    func data(forKey key: String) -> Data? { string(forKey: key).flatMap { Data(base64Encoded: $0) } }
    func date(forKey key: String) -> Date? { double(forKey: key).map(Date.init(timeIntervalSinceReferenceDate:)) }
    func set(_ value: Data, forKey key: String) { set(value.base64EncodedString(), forKey: key) }
    func set(_ value: Date, forKey key: String) { set(value.timeIntervalSinceReferenceDate, forKey: key) }
}

@MainActor
public final class InMemoryPreferencesStore: PreferencesStore {
    public static let shared = InMemoryPreferencesStore()
    private var values: [String: Any] = [:]

    public init(initial: [String: Any] = [:]) {
        self.values = initial
    }

    public func bool(forKey key: String) -> Bool? { values[key] as? Bool }
    public func integer(forKey key: String) -> Int? { values[key] as? Int }
    public func double(forKey key: String) -> Double? { values[key] as? Double }
    public func string(forKey key: String) -> String? { values[key] as? String }

    public func set(_ value: Bool, forKey key: String) { values[key] = value }
    public func set(_ value: Int, forKey key: String) { values[key] = value }
    public func set(_ value: Double, forKey key: String) { values[key] = value }
    public func set(_ value: String, forKey key: String) { values[key] = value }
    public func removeValue(forKey key: String) { values.removeValue(forKey: key) }

    private enum Stored: Codable {
        case bool(Bool), int(Int), double(Double), string(String)
    }

    /// The values as text, for a host that keeps a window's `@SceneStorage`. Nil if there are none.
    public var encodedValues: String? {
        let stored = values.compactMapValues { value -> Stored? in
            switch value {
            case let value as Bool: .bool(value)
            case let value as Int: .int(value)
            case let value as Double: value.isFinite ? .double(value) : nil
            case let value as String: .string(value)
            default: nil
            }
        }
        guard !stored.isEmpty, let data = try? JSONEncoder().encode(stored) else { return nil }
        return String(decoding: data, as: UTF8.self)
    }

    /// With the values of ``encodedValues``.
    public convenience init(encodedValues: String) {
        let stored = (try? JSONDecoder().decode([String: Stored].self, from: Data(encodedValues.utf8))) ?? [:]
        self.init(initial: stored.mapValues { value -> Any in
            switch value {
            case .bool(let value): value
            case .int(let value): value
            case .double(let value): value
            case .string(let value): value
            }
        })
    }
}

/// `PreferencesStore` over Foundation `UserDefaults`: the default for `@AppStorage`, as in
/// SwiftUI, so values persist across launches and match direct `UserDefaults` reads and
/// writes of the same keys. (Foundation keeps them per app: a plist in `%LOCALAPPDATA%` on
/// Windows, `~/.config` on Linux.)
@MainActor
public final class UserDefaultsPreferencesStore: PreferencesStore {
    /// Over `UserDefaults.standard`; one shared instance so every view sees the same changes.
    public static let standard = UserDefaultsPreferencesStore()

    public let defaults: UserDefaults

    public init(_ defaults: UserDefaults = .standard) {
        self.defaults = defaults
        TepDefaultsPersistence.load(defaults)
    }

    private static var suites: [String: UserDefaultsPreferencesStore] = [:]
    private static var others: [ObjectIdentifier: UserDefaultsPreferencesStore] = [:]

    /// The one store for these defaults, so that views which each make their own
    /// `UserDefaults(suiteName:)` see each other's changes.
    public static func shared(for defaults: UserDefaults) -> UserDefaultsPreferencesStore {
        if defaults === UserDefaults.standard { return standard }
        switch TepDefaultsPersistence.suite(of: defaults) {
        case .standard: return standard
        case .named(let name):
            if let store = suites[name] { return store }
            let store = UserDefaultsPreferencesStore(defaults)
            suites[name] = store
            return store
        case .unknown:
            if let store = others[ObjectIdentifier(defaults)] { return store }
            let store = UserDefaultsPreferencesStore(defaults)
            others[ObjectIdentifier(defaults)] = store
            return store
        }
    }

    public func bool(forKey key: String) -> Bool? { defaults.object(forKey: key) == nil ? nil : defaults.bool(forKey: key) }
    public func integer(forKey key: String) -> Int? { defaults.object(forKey: key) == nil ? nil : defaults.integer(forKey: key) }
    public func double(forKey key: String) -> Double? { defaults.object(forKey: key) == nil ? nil : defaults.double(forKey: key) }
    public func string(forKey key: String) -> String? { defaults.string(forKey: key) }

    public func data(forKey key: String) -> Data? { defaults.data(forKey: key) }
    public func date(forKey key: String) -> Date? { defaults.object(forKey: key) as? Date }

    public func set(_ value: Data, forKey key: String) { defaults.set(value, forKey: key); persist() }
    public func set(_ value: Date, forKey key: String) { defaults.set(value, forKey: key); persist() }
    public func set(_ value: Bool, forKey key: String) { defaults.set(value, forKey: key); persist() }
    public func set(_ value: Int, forKey key: String) { defaults.set(value, forKey: key); persist() }
    public func set(_ value: Double, forKey key: String) { defaults.set(value, forKey: key); persist() }
    public func set(_ value: String, forKey key: String) { defaults.set(value, forKey: key); persist() }
    public func removeValue(forKey key: String) { defaults.removeObject(forKey: key); persist() }

    /// Foundation off Apple writes defaults to disk only when synchronized (not at exit), so a
    /// stored value is written at once; Apple's Foundation saves on its own.
    private func persist() {
        TepDefaultsPersistence.save(defaults)
    }
}

/// How `UserDefaults` get to disk, for hosts whose Foundation cannot do it.
@MainActor
public enum TepDefaultsPersistence {
    public enum Suite: Hashable {
        case standard
        case named(String)
        case unknown
    }

    /// Which defaults these are. Foundation has no public way to ask.
    public static func suite(of defaults: UserDefaults) -> Suite {
        if defaults === UserDefaults.standard { return .standard }
        for child in Mirror(reflecting: defaults).children where child.label == "suite" {
            return (child.value as? String).map(Suite.named) ?? .standard
        }
        return .unknown
    }

    /// Called before values are first read.
    public static var load: (UserDefaults) -> Void = { _ in }
    public static var save: (UserDefaults) -> Void = { defaults in
        #if !canImport(Darwin)
        defaults.synchronize()
        #endif
    }
    /// Called when a window is no longer in front, for what was set without `@AppStorage`.
    public static var saveAll: () -> Void = { save(.standard) }

    private static var saving: Task<Void, Never>?

    /// Called after each event and change, as Foundation doesn't tell when an app sets a value itself.
    static func saveSoon() {
        #if !canImport(Darwin)
        guard saving == nil else { return }
        saving = Task {
            try? await Task.sleep(for: .milliseconds(500))
            saving = nil
            saveAll()
        }
        #endif
    }
}

/// Cross-platform JSON-backed `PreferencesStore` persisting atomically to a file URL
/// (usable on Linux, Windows, macOS, and Android without Foundation `UserDefaults` quirks).
@MainActor
public final class FilePreferencesStore: PreferencesStore {
    private struct Snapshot: Codable {
        var bools: [String: Bool] = [:]
        var ints: [String: Int] = [:]
        var doubles: [String: Double] = [:]
        var strings: [String: String] = [:]
    }

    public let fileURL: URL
    private var snapshot: Snapshot

    public init(fileURL: URL) {
        self.fileURL = fileURL
        if let data = try? Data(contentsOf: fileURL),
           let decoded = try? JSONDecoder().decode(Snapshot.self, from: data) {
            self.snapshot = decoded
        } else {
            self.snapshot = Snapshot()
        }
    }

    public func bool(forKey key: String) -> Bool? { snapshot.bools[key] }
    public func integer(forKey key: String) -> Int? { snapshot.ints[key] }
    public func double(forKey key: String) -> Double? { snapshot.doubles[key] }
    public func string(forKey key: String) -> String? { snapshot.strings[key] }

    public func set(_ value: Bool, forKey key: String) {
        snapshot.bools[key] = value
        persist()
    }

    public func set(_ value: Int, forKey key: String) {
        snapshot.ints[key] = value
        persist()
    }

    public func set(_ value: Double, forKey key: String) {
        snapshot.doubles[key] = value
        persist()
    }

    public func set(_ value: String, forKey key: String) {
        snapshot.strings[key] = value
        persist()
    }

    public func removeValue(forKey key: String) {
        snapshot.bools.removeValue(forKey: key)
        snapshot.ints.removeValue(forKey: key)
        snapshot.doubles.removeValue(forKey: key)
        snapshot.strings.removeValue(forKey: key)
        persist()
    }

    private func persist() {
        let dir = fileURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        if let data = try? JSONEncoder().encode(snapshot) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }
}

private struct PreferencesStoreKey: EnvironmentKey {
    static var defaultValue: (any PreferencesStore)? { nil }
}

private struct SceneStorageStoreKey: EnvironmentKey {
    static var defaultValue: (any PreferencesStore)? { nil }
}

public extension EnvironmentValues {
    @MainActor
    var preferencesStore: any PreferencesStore {
        get { self[PreferencesStoreKey.self] ?? UserDefaultsPreferencesStore.standard }
        set { self[PreferencesStoreKey.self] = newValue }
    }

    @MainActor
    var sceneStorageStore: any PreferencesStore {
        get { self[SceneStorageStoreKey.self] ?? InMemoryPreferencesStore.shared }
        set { self[SceneStorageStoreKey.self] = newValue }
    }

    internal var hasCustomSceneStorageStore: Bool {
        self[SceneStorageStoreKey.self] != nil
    }
}

// MARK: - @AppStorage

@MainActor
final class PreferencesChangeHub {
    static let shared = PreferencesChangeHub()

    private struct Subscription {
        let token: UUID
        weak var node: ViewNode?
    }

    private struct Key: Hashable {
        let storeID: ObjectIdentifier
        let prefKey: String
    }

    private struct Seen {
        let store: UserDefaultsPreferencesStore
        var value: AnyHashable?
    }

    private var subscribers: [Key: [Subscription]] = [:]
    /// What the views that use `UserDefaults` were last told of.
    private var seen: [Key: Seen] = [:]

    /// Foundation off Apple platforms doesn't tell when an app writes to `UserDefaults` itself, so
    /// this looks at what views use. Called after each event, and before views are updated.
    func noticeDirectWrites() {
        guard !seen.isEmpty else { return }
        var changed: [(Key, UserDefaultsPreferencesStore)] = []
        for (key, last) in seen {
            let value = last.store.defaults.object(forKey: key.prefKey) as? AnyHashable
            if value != last.value { changed.append((key, last.store)) }
        }
        for (key, store) in changed { notify(store: store, key: key.prefKey) }
        for store in Dictionary(changed.map { (ObjectIdentifier($0.1), $0.1) }, uniquingKeysWith: { first, _ in first }).values {
            TepDefaultsPersistence.save(store.defaults)
        }
    }

    /// Nil if the node is subscribed already.
    func subscribe(store: any PreferencesStore, key: String, node: ViewNode) -> UUID? {
        let mapKey = Key(storeID: ObjectIdentifier(store), prefKey: key)
        var list = subscribers[mapKey] ?? []
        guard !list.contains(where: { $0.node === node }) else { return nil }
        let token = UUID()
        list.removeAll { $0.node == nil }
        list.append(Subscription(token: token, node: node))
        subscribers[mapKey] = list
        if seen[mapKey] == nil, let store = store as? UserDefaultsPreferencesStore {
            seen[mapKey] = Seen(store: store, value: store.defaults.object(forKey: key) as? AnyHashable)
        }
        return token
    }

    func unsubscribe(store: any PreferencesStore, key: String, token: UUID) {
        let mapKey = Key(storeID: ObjectIdentifier(store), prefKey: key)
        guard var list = subscribers[mapKey] else { return }
        list.removeAll { $0.token == token || $0.node == nil }
        if list.isEmpty {
            subscribers.removeValue(forKey: mapKey)
            seen.removeValue(forKey: mapKey)
        } else {
            subscribers[mapKey] = list
        }
    }

    func notify(store: any PreferencesStore, key: String) {
        let mapKey = Key(storeID: ObjectIdentifier(store), prefKey: key)
        guard var list = subscribers[mapKey] else { return }
        list.removeAll { $0.node == nil }
        if list.isEmpty {
            subscribers.removeValue(forKey: mapKey)
            seen.removeValue(forKey: mapKey)
            return
        }
        if let store = seen[mapKey]?.store {
            seen[mapKey]?.value = store.defaults.object(forKey: key) as? AnyHashable
        }
        subscribers[mapKey] = list
        for sub in list {
            sub.node?.markDirty()
        }
    }
}

private final class AppStorageLocation<Value> {
    let key: String
    let defaultValue: Value
    let readFromStore: @MainActor (any PreferencesStore, String) -> Value?
    let writeToStore: @MainActor (any PreferencesStore, Value, String) -> Void

    private var _store: (any PreferencesStore)?
    /// The `UserDefaults` the property was declared with.
    var defaults: UserDefaults?
    private weak var _ownerNode: ViewNode?
    private var _subscriptionToken: UUID?
    private var _subscribedStore: (any PreferencesStore)?

    init(
        key: String,
        defaultValue: Value,
        store: (any PreferencesStore)?,
        read: @escaping @MainActor (any PreferencesStore, String) -> Value?,
        write: @escaping @MainActor (any PreferencesStore, Value, String) -> Void
    ) {
        self.key = key
        self.defaultValue = defaultValue
        self._store = store
        self.readFromStore = read
        self.writeToStore = write
    }

    @MainActor
    private var resolvedStore: any PreferencesStore {
        if let existing = _store {
            return existing
        }
        let fallback = defaults.map(UserDefaultsPreferencesStore.shared(for:)) ?? .standard
        _store = fallback
        return fallback
    }

    @MainActor
    var currentValue: Value {
        readFromStore(resolvedStore, key) ?? defaultValue
    }

    /// By store and key, as each time that the view is made it has another location.
    @MainActor
    var bindingOrigin: _BindingOrigin? {
        guard let fallback = defaultValue as? any Hashable else { return nil }
        return _BindingOrigin(source: resolvedStore, path: [AnyHashable(key), AnyHashable(fallback)])
    }

    /// The view that reads the binding is told of changes, as it may be evaluated without the one that made it.
    @MainActor
    func readThroughBinding() -> Value {
        if let node = Reconciler.reader {
            let store = resolvedStore, prefKey = key
            if let token = PreferencesChangeHub.shared.subscribe(store: store, key: key, node: node) {
                node.cleanupActions.append { PreferencesChangeHub.shared.unsubscribe(store: store, key: prefKey, token: token) }
            }
        }
        return currentValue
    }

    /// Whether this is for the same value. `usesOwnStore`: one that the property was given, not the environment's.
    @MainActor
    func isSame(as other: AppStorageLocation, usesOwnStore: Bool) -> Bool {
        key == other.key && defaults === other.defaults && (!usesOwnStore || _store === other._store)
            && SameInputs.areSame(defaultValue, other.defaultValue)
    }

    @MainActor
    func uses(_ store: any PreferencesStore) -> Bool { _store === store }

    @MainActor
    func setValue(_ newValue: Value) {
        let activeStore = resolvedStore
        writeToStore(activeStore, newValue, key)
        _ownerNode?.markDirty()
        PreferencesChangeHub.shared.notify(store: activeStore, key: key)
    }

    @MainActor
    func setStore(_ store: any PreferencesStore) {
        _store = store
        refreshSubscription()
    }

    @MainActor
    func setOwnerNode(_ node: ViewNode) {
        _ownerNode = node
        refreshSubscription()
    }

    @MainActor
    private func refreshSubscription() {
        if let prevToken = _subscriptionToken, let prevStore = _subscribedStore {
            PreferencesChangeHub.shared.unsubscribe(store: prevStore, key: key, token: prevToken)
            _subscriptionToken = nil
            _subscribedStore = nil
        }
        guard let node = _ownerNode else { return }
        let activeStore = resolvedStore
        guard let token = PreferencesChangeHub.shared.subscribe(store: activeStore, key: key, node: node) else { return }
        _subscriptionToken = token
        _subscribedStore = activeStore
        let prefKey = key
        node.cleanupActions.append {
            PreferencesChangeHub.shared.unsubscribe(store: activeStore, key: prefKey, token: token)
        }
    }
}

/// SwiftUI-compatible `@AppStorage` property wrapper backed by `PreferencesStore`.
/// Supports `Bool`, `Int`, `Double`, `String`, `URL`, `Data`, `Date`, and `RawRepresentable` (`String`/`Int`).
@propertyWrapper
public struct AppStorage<Value> {
    private let location: AppStorageLocation<Value>
    private let hasExplicitStore: Bool

    @MainActor
    public var wrappedValue: Value {
        get { location.currentValue }
        nonmutating set { location.setValue(newValue) }
    }

    @MainActor
    public var projectedValue: Binding<Value> {
        let loc = location
        return Binding(
            origin: loc.bindingOrigin,
            get: { loc.readThroughBinding() },
            set: { loc.setValue($0) }
        )
    }

    @_disfavoredOverload
    nonisolated public init(wrappedValue: Value, _ key: String, store: (any PreferencesStore)? = nil) where Value == Data {
        self.hasExplicitStore = store != nil
        self.location = AppStorageLocation(
            key: key,
            defaultValue: wrappedValue,
            store: store,
            read: { $0.data(forKey: $1) },
            write: { $0.set($1, forKey: $2) }
        )
    }

    @_disfavoredOverload
    nonisolated public init(wrappedValue: Value, _ key: String, store: (any PreferencesStore)? = nil) where Value == Date {
        self.hasExplicitStore = store != nil
        self.location = AppStorageLocation(
            key: key,
            defaultValue: wrappedValue,
            store: store,
            read: { $0.date(forKey: $1) },
            write: { $0.set($1, forKey: $2) }
        )
    }

    @_disfavoredOverload
    nonisolated public init(_ key: String, store: (any PreferencesStore)? = nil) where Value == Data? {
        self.hasExplicitStore = store != nil
        self.location = AppStorageLocation(
            key: key,
            defaultValue: nil,
            store: store,
            read: { store, key in store.data(forKey: key) },
            write: { store, value, key in
                if let value { store.set(value, forKey: key) } else { store.removeValue(forKey: key) }
            }
        )
    }

    @_disfavoredOverload
    nonisolated public init(_ key: String, store: (any PreferencesStore)? = nil) where Value == Date? {
        self.hasExplicitStore = store != nil
        self.location = AppStorageLocation(
            key: key,
            defaultValue: nil,
            store: store,
            read: { store, key in store.date(forKey: key) },
            write: { store, value, key in
                if let value { store.set(value, forKey: key) } else { store.removeValue(forKey: key) }
            }
        )
    }

    @_disfavoredOverload
    nonisolated public init(wrappedValue: Value, _ key: String, store: (any PreferencesStore)? = nil) where Value == Bool {
        self.hasExplicitStore = store != nil
        self.location = AppStorageLocation(
            key: key,
            defaultValue: wrappedValue,
            store: store,
            read: { $0.bool(forKey: $1) },
            write: { $0.set($1, forKey: $2) }
        )
    }

    @_disfavoredOverload
    nonisolated public init(wrappedValue: Value, _ key: String, store: (any PreferencesStore)? = nil) where Value == Int {
        self.hasExplicitStore = store != nil
        self.location = AppStorageLocation(
            key: key,
            defaultValue: wrappedValue,
            store: store,
            read: { $0.integer(forKey: $1) },
            write: { $0.set($1, forKey: $2) }
        )
    }

    @_disfavoredOverload
    nonisolated public init(wrappedValue: Value, _ key: String, store: (any PreferencesStore)? = nil) where Value == Double {
        self.hasExplicitStore = store != nil
        self.location = AppStorageLocation(
            key: key,
            defaultValue: wrappedValue,
            store: store,
            read: { $0.double(forKey: $1) },
            write: { $0.set($1, forKey: $2) }
        )
    }

    @_disfavoredOverload
    nonisolated public init(wrappedValue: Value, _ key: String, store: (any PreferencesStore)? = nil) where Value == String {
        self.hasExplicitStore = store != nil
        self.location = AppStorageLocation(
            key: key,
            defaultValue: wrappedValue,
            store: store,
            read: { $0.string(forKey: $1) },
            write: { $0.set($1, forKey: $2) }
        )
    }

    @_disfavoredOverload
    nonisolated public init(wrappedValue: Value, _ key: String, store: (any PreferencesStore)? = nil) where Value == URL {
        self.hasExplicitStore = store != nil
        self.location = AppStorageLocation(
            key: key,
            defaultValue: wrappedValue,
            store: store,
            read: { $0.string(forKey: $1).flatMap(URL.init(string:)) },
            write: { $0.set($1.absoluteString, forKey: $2) }
        )
    }

    @_disfavoredOverload
    nonisolated public init(wrappedValue: Value, _ key: String, store: (any PreferencesStore)? = nil)
    where Value: RawRepresentable, Value.RawValue == String {
        self.hasExplicitStore = store != nil
        self.location = AppStorageLocation(
            key: key,
            defaultValue: wrappedValue,
            store: store,
            read: { store, key in store.string(forKey: key).flatMap { Value(rawValue: $0) } },
            write: { $0.set($1.rawValue, forKey: $2) }
        )
    }

    @_disfavoredOverload
    nonisolated public init(wrappedValue: Value, _ key: String, store: (any PreferencesStore)? = nil)
    where Value: RawRepresentable, Value.RawValue == Int {
        self.hasExplicitStore = store != nil
        self.location = AppStorageLocation(
            key: key,
            defaultValue: wrappedValue,
            store: store,
            read: { store, key in store.integer(forKey: key).flatMap { Value(rawValue: $0) } },
            write: { $0.set($1.rawValue, forKey: $2) }
        )
    }

    @_disfavoredOverload
    nonisolated public init(_ key: String, store: (any PreferencesStore)? = nil) where Value == String? {
        self.hasExplicitStore = store != nil
        self.location = AppStorageLocation(
            key: key,
            defaultValue: nil,
            store: store,
            read: { store, key in store.string(forKey: key) },
            write: { store, value, key in
                if let value { store.set(value, forKey: key) } else { store.removeValue(forKey: key) }
            }
        )
    }

    @_disfavoredOverload
    nonisolated public init(_ key: String, store: (any PreferencesStore)? = nil) where Value == Bool? {
        self.hasExplicitStore = store != nil
        self.location = AppStorageLocation(
            key: key,
            defaultValue: nil,
            store: store,
            read: { store, key in store.bool(forKey: key) },
            write: { store, value, key in
                if let value { store.set(value, forKey: key) } else { store.removeValue(forKey: key) }
            }
        )
    }

    @_disfavoredOverload
    nonisolated public init(_ key: String, store: (any PreferencesStore)? = nil) where Value == Int? {
        self.hasExplicitStore = store != nil
        self.location = AppStorageLocation(
            key: key,
            defaultValue: nil,
            store: store,
            read: { store, key in store.integer(forKey: key) },
            write: { store, value, key in
                if let value { store.set(value, forKey: key) } else { store.removeValue(forKey: key) }
            }
        )
    }

    @_disfavoredOverload
    nonisolated public init(_ key: String, store: (any PreferencesStore)? = nil) where Value == Double? {
        self.hasExplicitStore = store != nil
        self.location = AppStorageLocation(
            key: key,
            defaultValue: nil,
            store: store,
            read: { store, key in store.double(forKey: key) },
            write: { store, value, key in
                if let value { store.set(value, forKey: key) } else { store.removeValue(forKey: key) }
            }
        )
    }

    @_disfavoredOverload
    nonisolated public init(_ key: String, store: (any PreferencesStore)? = nil) where Value == URL? {
        self.hasExplicitStore = store != nil
        self.location = AppStorageLocation(
            key: key,
            defaultValue: nil,
            store: store,
            read: { store, key in store.string(forKey: key).flatMap(URL.init(string:)) },
            write: { store, value, key in
                if let value { store.set(value.absoluteString, forKey: key) } else { store.removeValue(forKey: key) }
            }
        )
    }

    @_disfavoredOverload
    nonisolated public init<R>(_ key: String, store: (any PreferencesStore)? = nil)
    where Value == R?, R: RawRepresentable, R.RawValue == String {
        self.hasExplicitStore = store != nil
        self.location = AppStorageLocation(
            key: key,
            defaultValue: nil,
            store: store,
            read: { store, key in store.string(forKey: key).flatMap { R(rawValue: $0) } },
            write: { store, value, key in
                if let value { store.set(value.rawValue, forKey: key) } else { store.removeValue(forKey: key) }
            }
        )
    }

    @_disfavoredOverload
    nonisolated public init<R>(_ key: String, store: (any PreferencesStore)? = nil)
    where Value == R?, R: RawRepresentable, R.RawValue == Int {
        self.hasExplicitStore = store != nil
        self.location = AppStorageLocation(
            key: key,
            defaultValue: nil,
            store: store,
            read: { store, key in store.integer(forKey: key).flatMap { R(rawValue: $0) } },
            write: { store, value, key in
                if let value { store.set(value.rawValue, forKey: key) } else { store.removeValue(forKey: key) }
            }
        )
    }
}

public extension AppStorage where Value == TabViewCustomization {
    nonisolated init(wrappedValue: Value = TabViewCustomization(), _ key: String, store: UserDefaults? = nil) {
        self.hasExplicitStore = false
        self.location = AppStorageLocation(
            key: key,
            defaultValue: wrappedValue,
            store: nil,
            read: { store, key in TabViewCustomization(stored: store.string(forKey: key)) },
            write: { $0.set($1.stored, forKey: $2) }
        )
        location.defaults = store
    }
}

public extension SceneStorage where Value == TabViewCustomization {
    nonisolated init(wrappedValue: Value = TabViewCustomization(), _ key: String, store: UserDefaults? = nil) {
        self.location = AppStorageLocation(
            key: key,
            defaultValue: wrappedValue,
            store: nil,
            read: { store, key in TabViewCustomization(stored: store.string(forKey: key)) },
            write: { $0.set($1.stored, forKey: $2) }
        )
    }
}

/// With `UserDefaults` of the app's choice, such as those of an app group.
public extension AppStorage {
    nonisolated init(wrappedValue: Value, _ key: String, store: UserDefaults?) where Value == Data {
        self.init(wrappedValue: wrappedValue, key)
        location.defaults = store
    }

    nonisolated init(wrappedValue: Value, _ key: String, store: UserDefaults?) where Value == Date {
        self.init(wrappedValue: wrappedValue, key)
        location.defaults = store
    }

    nonisolated init(_ key: String, store: UserDefaults?) where Value == Data? {
        self.init(key)
        location.defaults = store
    }

    nonisolated init(_ key: String, store: UserDefaults?) where Value == Date? {
        self.init(key)
        location.defaults = store
    }

    nonisolated init(wrappedValue: Value, _ key: String, store: UserDefaults?) where Value == Bool {
        self.init(wrappedValue: wrappedValue, key)
        location.defaults = store
    }

    nonisolated init(wrappedValue: Value, _ key: String, store: UserDefaults?) where Value == Int {
        self.init(wrappedValue: wrappedValue, key)
        location.defaults = store
    }

    nonisolated init(wrappedValue: Value, _ key: String, store: UserDefaults?) where Value == Double {
        self.init(wrappedValue: wrappedValue, key)
        location.defaults = store
    }

    nonisolated init(wrappedValue: Value, _ key: String, store: UserDefaults?) where Value == String {
        self.init(wrappedValue: wrappedValue, key)
        location.defaults = store
    }

    nonisolated init(wrappedValue: Value, _ key: String, store: UserDefaults?) where Value == URL {
        self.init(wrappedValue: wrappedValue, key)
        location.defaults = store
    }

    nonisolated init(wrappedValue: Value, _ key: String, store: UserDefaults?) where Value: RawRepresentable, Value.RawValue == String {
        self.init(wrappedValue: wrappedValue, key)
        location.defaults = store
    }

    nonisolated init(wrappedValue: Value, _ key: String, store: UserDefaults?) where Value: RawRepresentable, Value.RawValue == Int {
        self.init(wrappedValue: wrappedValue, key)
        location.defaults = store
    }

    nonisolated init(_ key: String, store: UserDefaults?) where Value == String? {
        self.init(key)
        location.defaults = store
    }

    nonisolated init(_ key: String, store: UserDefaults?) where Value == Bool? {
        self.init(key)
        location.defaults = store
    }

    nonisolated init(_ key: String, store: UserDefaults?) where Value == Int? {
        self.init(key)
        location.defaults = store
    }

    nonisolated init(_ key: String, store: UserDefaults?) where Value == Double? {
        self.init(key)
        location.defaults = store
    }

    nonisolated init(_ key: String, store: UserDefaults?) where Value == URL? {
        self.init(key)
        location.defaults = store
    }

    nonisolated init<R>(_ key: String, store: UserDefaults?) where Value == R?, R: RawRepresentable, R.RawValue == String {
        self.init(key)
        location.defaults = store
    }

    nonisolated init<R>(_ key: String, store: UserDefaults?) where Value == R?, R: RawRepresentable, R.RawValue == Int {
        self.init(key)
        location.defaults = store
    }
}

public extension View {
    /// The `UserDefaults` that `@AppStorage` in this view uses when it names none.
    func defaultAppStorage(_ store: UserDefaults) -> some View {
        environment(\.preferencesStore, UserDefaultsPreferencesStore.shared(for: store))
    }
}

public extension Scene {
    /// The `UserDefaults` that `@AppStorage` in this scene uses when it names none.
    func defaultAppStorage(_ store: UserDefaults) -> some Scene {
        environment(\.preferencesStore, UserDefaultsPreferencesStore.shared(for: store))
    }
}

extension AppStorage: StatePropertyInstallable, EnvironmentPropertyInstallable {
    @MainActor
    func installState(into node: ViewNode, slot: Int) {
        _ = slot
        location.setOwnerNode(node)
    }

    @MainActor
    func installEnvironment(_ values: EnvironmentValues) {
        if !hasExplicitStore, location.defaults == nil {
            location.setStore(values.preferencesStore)
        }
    }

    @MainActor
    func follow(_ values: EnvironmentValues) -> Bool {
        hasExplicitStore || location.defaults != nil || location.uses(values.preferencesStore)
    }
}

// The view's node is told of changes in the store.
extension AppStorage: _ComparedInput {
    func isSameInput(as other: Self) -> Bool {
        hasExplicitStore == other.hasExplicitStore && location.isSame(as: other.location, usesOwnStore: hasExplicitStore)
    }
}

extension SceneStorage: _ComparedInput {
    func isSameInput(as other: Self) -> Bool { location.isSame(as: other.location, usesOwnStore: false) }
}

// MARK: - @SceneStorage (Per-Window / Per-Scene State Persistence)

@propertyWrapper
public struct SceneStorage<Value> {
    private let location: AppStorageLocation<Value>

    @MainActor
    public var wrappedValue: Value {
        get { location.currentValue }
        nonmutating set { location.setValue(newValue) }
    }

    @MainActor
    public var projectedValue: Binding<Value> {
        let loc = location
        return Binding(
            origin: loc.bindingOrigin,
            get: { loc.readThroughBinding() },
            set: { loc.setValue($0) }
        )
    }

    nonisolated public init(wrappedValue: Value, _ key: String) where Value == Bool {
        self.location = AppStorageLocation(
            key: key,
            defaultValue: wrappedValue,
            store: nil,
            read: { $0.bool(forKey: $1) },
            write: { $0.set($1, forKey: $2) }
        )
    }

    nonisolated public init(wrappedValue: Value, _ key: String) where Value == Int {
        self.location = AppStorageLocation(
            key: key,
            defaultValue: wrappedValue,
            store: nil,
            read: { $0.integer(forKey: $1) },
            write: { $0.set($1, forKey: $2) }
        )
    }

    nonisolated public init(wrappedValue: Value, _ key: String) where Value == Double {
        self.location = AppStorageLocation(
            key: key,
            defaultValue: wrappedValue,
            store: nil,
            read: { $0.double(forKey: $1) },
            write: { $0.set($1, forKey: $2) }
        )
    }

    nonisolated public init(wrappedValue: Value, _ key: String) where Value == String {
        self.location = AppStorageLocation(
            key: key,
            defaultValue: wrappedValue,
            store: nil,
            read: { $0.string(forKey: $1) },
            write: { $0.set($1, forKey: $2) }
        )
    }

    nonisolated public init(wrappedValue: Value, _ key: String) where Value == URL {
        self.location = AppStorageLocation(
            key: key,
            defaultValue: wrappedValue,
            store: nil,
            read: { $0.string(forKey: $1).flatMap { URL(string: $0) } },
            write: { $0.set($1.absoluteString, forKey: $2) }
        )
    }

    nonisolated public init(wrappedValue: Value, _ key: String) where Value == Data {
        self.location = AppStorageLocation(
            key: key,
            defaultValue: wrappedValue,
            store: nil,
            read: { $0.string(forKey: $1).flatMap { Data(base64Encoded: $0) } },
            write: { $0.set($1.base64EncodedString(), forKey: $2) }
        )
    }

    nonisolated public init(wrappedValue: Value, _ key: String)
    where Value: RawRepresentable, Value.RawValue == String {
        self.location = AppStorageLocation(
            key: key,
            defaultValue: wrappedValue,
            store: nil,
            read: { store, key in store.string(forKey: key).flatMap { Value(rawValue: $0) } },
            write: { $0.set($1.rawValue, forKey: $2) }
        )
    }

    nonisolated public init(wrappedValue: Value, _ key: String)
    where Value: RawRepresentable, Value.RawValue == Int {
        self.location = AppStorageLocation(
            key: key,
            defaultValue: wrappedValue,
            store: nil,
            read: { store, key in store.integer(forKey: key).flatMap { Value(rawValue: $0) } },
            write: { $0.set($1.rawValue, forKey: $2) }
        )
    }

    nonisolated public init(_ key: String) where Value == String? {
        self.location = AppStorageLocation(
            key: key,
            defaultValue: nil,
            store: nil,
            read: { store, key in store.string(forKey: key) },
            write: { store, value, key in
                if let value { store.set(value, forKey: key) } else { store.removeValue(forKey: key) }
            }
        )
    }

    nonisolated public init(_ key: String) where Value == Bool? {
        self.location = AppStorageLocation(
            key: key,
            defaultValue: nil,
            store: nil,
            read: { store, key in store.bool(forKey: key) },
            write: { store, value, key in
                if let value { store.set(value, forKey: key) } else { store.removeValue(forKey: key) }
            }
        )
    }

    nonisolated public init(_ key: String) where Value == Int? {
        self.location = AppStorageLocation(
            key: key,
            defaultValue: nil,
            store: nil,
            read: { store, key in store.integer(forKey: key) },
            write: { store, value, key in
                if let value { store.set(value, forKey: key) } else { store.removeValue(forKey: key) }
            }
        )
    }

    nonisolated public init(_ key: String) where Value == Double? {
        self.location = AppStorageLocation(
            key: key,
            defaultValue: nil,
            store: nil,
            read: { store, key in store.double(forKey: key) },
            write: { store, value, key in
                if let value { store.set(value, forKey: key) } else { store.removeValue(forKey: key) }
            }
        )
    }

    nonisolated public init(_ key: String) where Value == URL? {
        self.location = AppStorageLocation(
            key: key,
            defaultValue: nil,
            store: nil,
            read: { store, key in store.string(forKey: key).flatMap(URL.init(string:)) },
            write: { store, value, key in
                if let value { store.set(value.absoluteString, forKey: key) } else { store.removeValue(forKey: key) }
            }
        )
    }

    nonisolated public init(_ key: String) where Value == Data? {
        self.location = AppStorageLocation(
            key: key,
            defaultValue: nil,
            store: nil,
            read: { store, key in store.string(forKey: key).flatMap { Data(base64Encoded: $0) } },
            write: { store, value, key in
                if let value { store.set(value.base64EncodedString(), forKey: key) } else { store.removeValue(forKey: key) }
            }
        )
    }

    nonisolated public init<R>(_ key: String)
    where Value == R?, R: RawRepresentable, R.RawValue == String {
        self.location = AppStorageLocation(
            key: key,
            defaultValue: nil,
            store: nil,
            read: { store, key in store.string(forKey: key).flatMap { R(rawValue: $0) } },
            write: { store, value, key in
                if let value { store.set(value.rawValue, forKey: key) } else { store.removeValue(forKey: key) }
            }
        )
    }

    nonisolated public init<R>(_ key: String)
    where Value == R?, R: RawRepresentable, R.RawValue == Int {
        self.location = AppStorageLocation(
            key: key,
            defaultValue: nil,
            store: nil,
            read: { store, key in store.integer(forKey: key).flatMap { R(rawValue: $0) } },
            write: { store, value, key in
                if let value { store.set(value.rawValue, forKey: key) } else { store.removeValue(forKey: key) }
            }
        )
    }
}

extension SceneStorage: StatePropertyInstallable, EnvironmentPropertyInstallable {
    @MainActor
    func installState(into node: ViewNode, slot: Int) {
        _ = slot
        location.setOwnerNode(node)
    }

    @MainActor
    func installEnvironment(_ values: EnvironmentValues) {
        location.setStore(values.sceneStorageStore)
    }

    @MainActor
    func follow(_ values: EnvironmentValues) -> Bool { location.uses(values.sceneStorageStore) }
}
