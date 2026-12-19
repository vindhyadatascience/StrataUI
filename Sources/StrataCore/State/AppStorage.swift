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
        get { self[PreferencesStoreKey.self] ?? InMemoryPreferencesStore.shared }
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
private final class AppStorageLocation<Value> {
    let key: String
    let defaultValue: Value
    let readFromStore: @MainActor (any PreferencesStore, String) -> Value?
    let writeToStore: @MainActor (any PreferencesStore, Value, String) -> Void

    var store: any PreferencesStore
    weak var ownerNode: ViewNode?

    init(
        key: String,
        defaultValue: Value,
        store: any PreferencesStore,
        read: @escaping @MainActor (any PreferencesStore, String) -> Value?,
        write: @escaping @MainActor (any PreferencesStore, Value, String) -> Void
    ) {
        self.key = key
        self.defaultValue = defaultValue
        self.store = store
        self.readFromStore = read
        self.writeToStore = write
    }

    var currentValue: Value {
        readFromStore(store, key) ?? defaultValue
    }

    func setValue(_ newValue: Value) {
        writeToStore(store, newValue, key)
        ownerNode?.markDirty()
    }
}

/// SwiftUI-compatible `@AppStorage` property wrapper backed by `PreferencesStore`.
/// Supports `Bool`, `Int`, `Double`, `String`, `URL`, and `RawRepresentable` (`String`/`Int`).
@propertyWrapper
@MainActor
public struct AppStorage<Value>: StatePropertyInstallable, EnvironmentPropertyInstallable {
    private let location: AppStorageLocation<Value>
    private let hasExplicitStore: Bool

    public var wrappedValue: Value {
        get { location.currentValue }
        nonmutating set { location.setValue(newValue) }
    }

    public var projectedValue: Binding<Value> {
        let loc = location
        return Binding(
            get: { loc.currentValue },
            set: { loc.setValue($0) }
        )
    }

    func installState(into node: ViewNode, slot: Int) {
        _ = slot
        location.ownerNode = node
    }

    func installEnvironment(_ values: EnvironmentValues) {
        if !hasExplicitStore {
            location.store = values.preferencesStore
        }
    }

    public init(wrappedValue: Value, _ key: String, store: (any PreferencesStore)? = nil) where Value == Bool {
        self.hasExplicitStore = store != nil
        self.location = AppStorageLocation(
            key: key,
            defaultValue: wrappedValue,
            store: store ?? InMemoryPreferencesStore(),
            read: { $0.bool(forKey: $1) },
            write: { $0.set($1, forKey: $2) }
        )
    }

    public init(wrappedValue: Value, _ key: String, store: (any PreferencesStore)? = nil) where Value == Int {
        self.hasExplicitStore = store != nil
        self.location = AppStorageLocation(
            key: key,
            defaultValue: wrappedValue,
            store: store ?? InMemoryPreferencesStore(),
            read: { $0.integer(forKey: $1) },
            write: { $0.set($1, forKey: $2) }
        )
    }

    public init(wrappedValue: Value, _ key: String, store: (any PreferencesStore)? = nil) where Value == Double {
        self.hasExplicitStore = store != nil
        self.location = AppStorageLocation(
            key: key,
            defaultValue: wrappedValue,
            store: store ?? InMemoryPreferencesStore(),
            read: { $0.double(forKey: $1) },
            write: { $0.set($1, forKey: $2) }
        )
    }

    public init(wrappedValue: Value, _ key: String, store: (any PreferencesStore)? = nil) where Value == String {
        self.hasExplicitStore = store != nil
        self.location = AppStorageLocation(
            key: key,
            defaultValue: wrappedValue,
            store: store ?? InMemoryPreferencesStore(),
            read: { $0.string(forKey: $1) },
            write: { $0.set($1, forKey: $2) }
        )
    }

    public init(wrappedValue: Value, _ key: String, store: (any PreferencesStore)? = nil) where Value == URL {
        self.hasExplicitStore = store != nil
        self.location = AppStorageLocation(
            key: key,
            defaultValue: wrappedValue,
            store: store ?? InMemoryPreferencesStore(),
            read: { $0.string(forKey: $1).flatMap(URL.init(string:)) },
            write: { $0.set($1.absoluteString, forKey: $2) }
        )
    }

    public init(wrappedValue: Value, _ key: String, store: (any PreferencesStore)? = nil)
    where Value: RawRepresentable, Value.RawValue == String {
        self.hasExplicitStore = store != nil
        self.location = AppStorageLocation(
            key: key,
            defaultValue: wrappedValue,
            store: store ?? InMemoryPreferencesStore(),
            read: { store, key in store.string(forKey: key).flatMap { Value(rawValue: $0) } },
            write: { $0.set($1.rawValue, forKey: $2) }
        )
    }

    public init(wrappedValue: Value, _ key: String, store: (any PreferencesStore)? = nil)
    where Value: RawRepresentable, Value.RawValue == Int {
        self.hasExplicitStore = store != nil
        self.location = AppStorageLocation(
            key: key,
            defaultValue: wrappedValue,
            store: store ?? InMemoryPreferencesStore(),
            read: { store, key in store.integer(forKey: key).flatMap { Value(rawValue: $0) } },
            write: { $0.set($1.rawValue, forKey: $2) }
        )
    }
}

// MARK: - @SceneStorage (Per-Window / Per-Scene State Persistence)

@propertyWrapper
@MainActor
public struct SceneStorage<Value>: StatePropertyInstallable, EnvironmentPropertyInstallable {
    private let location: AppStorageLocation<Value>

    public var wrappedValue: Value {
        get { location.currentValue }
        nonmutating set { location.setValue(newValue) }
    }

    public var projectedValue: Binding<Value> {
        let loc = location
        return Binding(
            get: { loc.currentValue },
            set: { loc.setValue($0) }
        )
    }

    func installState(into node: ViewNode, slot: Int) {
        _ = slot
        location.ownerNode = node
    }

    func installEnvironment(_ values: EnvironmentValues) {
        location.store = values.sceneStorageStore
    }

    public init(wrappedValue: Value, _ key: String) where Value == Bool {
        self.location = AppStorageLocation(
            key: key,
            defaultValue: wrappedValue,
            store: InMemoryPreferencesStore(),
            read: { $0.bool(forKey: $1) },
            write: { $0.set($1, forKey: $2) }
        )
    }

    public init(wrappedValue: Value, _ key: String) where Value == Int {
        self.location = AppStorageLocation(
            key: key,
            defaultValue: wrappedValue,
            store: InMemoryPreferencesStore(),
            read: { $0.integer(forKey: $1) },
            write: { $0.set($1, forKey: $2) }
        )
    }

    public init(wrappedValue: Value, _ key: String) where Value == Double {
        self.location = AppStorageLocation(
            key: key,
            defaultValue: wrappedValue,
            store: InMemoryPreferencesStore(),
            read: { $0.double(forKey: $1) },
            write: { $0.set($1, forKey: $2) }
        )
    }

    public init(wrappedValue: Value, _ key: String) where Value == String {
        self.location = AppStorageLocation(
            key: key,
            defaultValue: wrappedValue,
            store: InMemoryPreferencesStore(),
            read: { $0.string(forKey: $1) },
            write: { $0.set($1, forKey: $2) }
        )
    }

    public init(wrappedValue: Value, _ key: String) where Value == URL {
        self.location = AppStorageLocation(
            key: key,
            defaultValue: wrappedValue,
            store: InMemoryPreferencesStore(),
            read: { $0.string(forKey: $1).flatMap { URL(string: $0) } },
            write: { $0.set($1.absoluteString, forKey: $2) }
        )
    }

    public init(wrappedValue: Value, _ key: String)
    where Value: RawRepresentable, Value.RawValue == String {
        self.location = AppStorageLocation(
            key: key,
            defaultValue: wrappedValue,
            store: InMemoryPreferencesStore(),
            read: { store, key in store.string(forKey: key).flatMap { Value(rawValue: $0) } },
            write: { $0.set($1.rawValue, forKey: $2) }
        )
    }

    public init(wrappedValue: Value, _ key: String)
    where Value: RawRepresentable, Value.RawValue == Int {
        self.location = AppStorageLocation(
            key: key,
            defaultValue: wrappedValue,
            store: InMemoryPreferencesStore(),
            read: { store, key in store.integer(forKey: key).flatMap { Value(rawValue: $0) } },
            write: { $0.set($1.rawValue, forKey: $2) }
        )
    }

    public init(_ key: String) where Value == String? {
        self.location = AppStorageLocation(
            key: key,
            defaultValue: nil,
            store: InMemoryPreferencesStore(),
            read: { store, key in store.string(forKey: key) },
            write: { store, value, key in
                if let value { store.set(value, forKey: key) } else { store.removeValue(forKey: key) }
            }
        )
    }
}
