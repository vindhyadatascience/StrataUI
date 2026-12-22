import Foundation

public struct ModelConfiguration: Identifiable, Hashable, Sendable {
    /// iCloud sync has no counterpart off Apple platforms; every choice stores locally.
    public struct CloudKitDatabase: Hashable, Sendable {
        let name: String
        public static let automatic = CloudKitDatabase(name: "automatic")
        public static let none = CloudKitDatabase(name: "none")
        public static func `private`(_ name: String) -> CloudKitDatabase { CloudKitDatabase(name: name) }
    }

    public struct GroupContainer: Hashable, Sendable {
        let identifier: String?
        public static let automatic = GroupContainer(identifier: nil)
        public static let none = GroupContainer(identifier: nil)
        public static func identifier(_ name: String) -> GroupContainer { GroupContainer(identifier: name) }
    }

    public let name: String
    public let url: URL
    public var schema: Schema?
    public let allowsSave: Bool
    public let isStoredInMemoryOnly: Bool
    public let groupContainer: GroupContainer
    public let cloudKitDatabase: CloudKitDatabase

    public var id: URL { url }

    public init(
        _ name: String? = nil, schema: Schema? = nil, isStoredInMemoryOnly: Bool = false, allowsSave: Bool = true,
        groupContainer: GroupContainer = .automatic, cloudKitDatabase: CloudKitDatabase = .automatic
    ) {
        self.name = name ?? "default"
        self.schema = schema
        self.isStoredInMemoryOnly = isStoredInMemoryOnly
        self.allowsSave = allowsSave
        self.groupContainer = groupContainer
        self.cloudKitDatabase = cloudKitDatabase
        url = Self.directory(group: groupContainer.identifier).appendingPathComponent("\(self.name).store")
    }

    public init(
        _ name: String? = nil, schema: Schema? = nil, url: URL, allowsSave: Bool = true,
        cloudKitDatabase: CloudKitDatabase = .automatic
    ) {
        self.name = name ?? url.deletingPathExtension().lastPathComponent
        self.schema = schema
        self.url = url
        self.allowsSave = allowsSave
        self.cloudKitDatabase = cloudKitDatabase
        isStoredInMemoryOnly = false
        groupContainer = .none
    }

    public init(isStoredInMemoryOnly: Bool = false) {
        self.init(nil, schema: nil, isStoredInMemoryOnly: isStoredInMemoryOnly)
    }

    public init(for types: any PersistentModel.Type..., isStoredInMemoryOnly: Bool = false) {
        self.init(schema: Schema(types), isStoredInMemoryOnly: isStoredInMemoryOnly)
    }

    /// The app's own directory in the user's data directory (on Android that is private already).
    private static func directory(group: String?) -> URL {
        let data = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        if let group { return data.appendingPathComponent(group) }
        #if os(Android)
        return data
        #else
        return data.appendingPathComponent(Bundle.main.bundleIdentifier ?? ProcessInfo.processInfo.processName)
        #endif
    }
}

public final class ModelContainer: Equatable, @unchecked Sendable {
    public let schema: Schema
    public let configurations: Set<ModelConfiguration>
    public let migrationPlan: (any SchemaMigrationPlan.Type)?
    let stores: [Store]
    let storesByEntity: [String: Store]
    @MainActor private var _mainContext: ModelContext?

    /// The context views use. It saves by itself.
    @MainActor public var mainContext: ModelContext {
        if let context = _mainContext { return context }
        let context = ModelContext(self, isMain: true)
        context.autosaveEnabled = true
        _mainContext = context
        return context
    }

    public init(
        for schema: Schema, migrationPlan: (any SchemaMigrationPlan.Type)? = nil, configurations: [ModelConfiguration]
    ) throws {
        let configurations = configurations.isEmpty ? [ModelConfiguration(schema: schema)] : configurations
        self.schema = schema
        self.configurations = Set(configurations)
        self.migrationPlan = migrationPlan
        var stores: [Store] = []
        var byEntity: [String: Store] = [:]
        for configuration in configurations {
            let store = try Store.open(
                configuration.isStoredInMemoryOnly ? nil : configuration.url, allowsSave: configuration.allowsSave
            )
            stores.append(store)
            for entity in (configuration.schema ?? schema).entities where byEntity[entity.name] == nil {
                byEntity[entity.name] = store
            }
        }
        // Entities that no configuration names go in the first store.
        for entity in schema.entities where byEntity[entity.name] == nil { byEntity[entity.name] = stores[0] }
        self.stores = stores
        storesByEntity = byEntity
        try migrate()
    }

    public convenience init(
        for schema: Schema, migrationPlan: (any SchemaMigrationPlan.Type)? = nil, configurations: ModelConfiguration...
    ) throws {
        try self.init(for: schema, migrationPlan: migrationPlan, configurations: configurations)
    }

    public convenience init(
        for types: any PersistentModel.Type..., migrationPlan: (any SchemaMigrationPlan.Type)? = nil,
        configurations: ModelConfiguration...
    ) throws {
        // The version of the plan's schema with these models.
        let version = migrationPlan?.schemas.first { $0.models.contains { model in types.contains { $0 == model } } }
        let schema = version.map { Schema(types, version: $0.versionIdentifier) } ?? Schema(types)
        try self.init(for: schema, migrationPlan: migrationPlan, configurations: configurations)
    }

    /// Another version's view of the same stores, for a migration stage.
    private init(viewing container: ModelContainer, as schema: Schema) {
        self.schema = schema
        configurations = container.configurations
        migrationPlan = nil
        stores = container.stores
        storesByEntity = Dictionary(uniqueKeysWithValues: schema.entities.map {
            ($0.name, container.storesByEntity[$0.name] ?? container.stores[0])
        })
    }

    private func migrate() throws {
        for store in stores where store.allowsSave && store.schemaVersion != schema.version {
            if let version = store.schemaVersion, version < schema.version, !store.isEmpty {
                for case .custom(let from, let to, let willMigrate, let didMigrate) in migrationPlan?.stages ?? []
                where from.versionIdentifier >= version && to.versionIdentifier <= schema.version {
                    for (schema, step) in [(from, willMigrate), (to, didMigrate)] {
                        guard let step else { continue }
                        let context = ModelContext(ModelContainer(viewing: self, as: Schema(versionedSchema: schema)))
                        try step(context)
                        try context.save()
                    }
                    try store.commit(StoreTransaction(schema: to.versionIdentifier), from: nil)
                }
            }
            try store.commit(StoreTransaction(schema: schema.version), from: nil)
        }
    }

    public static func == (lhs: ModelContainer, rhs: ModelContainer) -> Bool { lhs === rhs }

    @MainActor public func deleteAllData() {
        do {
            for store in stores {
                let everything = storesByEntity.filter { $0.value === store }.keys.flatMap { entity in
                    store.all(entity).map { StoreTransaction.Key(entity: entity, key: $0.key) }
                }
                try store.commit(StoreTransaction(delete: everything), from: nil)
            }
        } catch { report("deleteAllData failed: \(error)") }
    }
}

// MARK: - Model actors

public protocol ModelExecutor: AnyObject, Sendable {
    var modelContext: ModelContext { get }
}

public final class DefaultSerialModelExecutor: ModelExecutor {
    public let modelContext: ModelContext
    public init(modelContext: ModelContext) { self.modelContext = modelContext }
}

public protocol ModelActor: Actor {
    nonisolated var modelContainer: ModelContainer { get }
    nonisolated var modelExecutor: any ModelExecutor { get }
}

extension ModelActor {
    public var modelContext: ModelContext { modelExecutor.modelContext }

    public subscript<T: PersistentModel>(id: PersistentIdentifier, as type: T.Type) -> T? {
        let model = modelContext.model(for: id) as? T
        return model?.isDeleted == true ? nil : model
    }
}
