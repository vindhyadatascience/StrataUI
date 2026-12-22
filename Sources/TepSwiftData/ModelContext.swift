import Foundation
import Observation
#if !canImport(Darwin)
import class TepCore.UndoManager // Foundation has it on Apple platforms only
#endif

public struct FetchDescriptor<T: PersistentModel>: @unchecked Sendable {
    public var predicate: Predicate<T>?
    public var sortBy: [SortDescriptor<T>]
    public var fetchLimit: Int?
    public var fetchOffset: Int?
    public var includePendingChanges = true
    /// Hints with no effect here: properties are read when first used.
    public var propertiesToFetch: [PartialKeyPath<T>] = []
    public var relationshipKeyPathsForPrefetching: [PartialKeyPath<T>] = []

    public init(predicate: Predicate<T>? = nil, sortBy: [SortDescriptor<T>] = []) {
        self.predicate = predicate
        self.sortBy = sortBy
    }
}

/// Lets a view that runs a query observe the models it could return.
private final class ChangeSignal: Observable {
    private let registrar = ObservationRegistrar()
    private(set) var revision = 0

    func observe() -> Int {
        registrar.access(self, keyPath: \.revision)
        return revision
    }

    func fire() { registrar.withMutation(of: self, keyPath: \.revision) { revision += 1 } }
}

/// The models one actor works with. As in SwiftData, use it only where it was made.
public final class ModelContext: Equatable, @unchecked Sendable {
    public static let willSave = Notification.Name("ModelContext.willSave")
    public static let didSave = Notification.Name("ModelContext.didSave")

    public enum NotificationKey: String {
        case queryGeneration, invalidatedAllIdentifiers, insertedIdentifiers, updatedIdentifiers, deletedIdentifiers
    }

    public let container: ModelContainer
    public var autosaveEnabled = false { didSet { scheduleAutosave() } }
    public var author: String?
    /// Kept for the app; changes are not registered with it.
    public var undoManager: UndoManager?

    private(set) var isFetching = false
    private var models: [PersistentIdentifier: any PersistentModel] = [:]
    private var inserted: [PersistentIdentifier: any PersistentModel] = [:]
    private var changed: [PersistentIdentifier: any PersistentModel] = [:]
    private var deleted: [PersistentIdentifier: any PersistentModel] = [:]
    private let isMain: Bool
    private var isAutosaveScheduled = false
    private var signals: [String: ChangeSignal] = [:]
    private let anyChange = ChangeSignal()
    private let externalLock = NSLock()
    private var externalChanges: Set<StoreTransaction.Key> = []

    public convenience init(_ container: ModelContainer) { self.init(container, isMain: false) }

    init(_ container: ModelContainer, isMain: Bool) {
        self.container = container
        self.isMain = isMain
        for store in container.stores { store.add(self) }
    }

    deinit {
        // Models related to each other would otherwise keep one another alive.
        for model in models.values {
            for property in model._entity.relationships { property.refault(model) }
        }
    }

    public static func == (lhs: ModelContext, rhs: ModelContext) -> Bool { lhs === rhs }

    // MARK: Observation

    /// Observes what could change the result of a query over `entity`; the revision changes with it.
    func observe(_ entity: String, dependsOnValues: Bool) -> Int {
        dependsOnValues ? anyChange.observe() : signal(entity).observe()
    }

    private func signal(_ entity: String) -> ChangeSignal {
        if let signal = signals[entity] { return signal }
        let signal = ChangeSignal()
        signals[entity] = signal
        return signal
    }

    private func modelsChanged(_ entity: String) {
        signals[entity]?.fire()
        anyChange.fire()
        scheduleAutosave()
    }

    // MARK: Pending changes

    public var hasChanges: Bool { !inserted.isEmpty || !changed.isEmpty || !deleted.isEmpty }
    public var insertedModelsArray: [any PersistentModel] { ordered(inserted) }
    public var changedModelsArray: [any PersistentModel] { ordered(changed) }
    public var deletedModelsArray: [any PersistentModel] { ordered(deleted) }

    private func ordered(_ models: [PersistentIdentifier: any PersistentModel]) -> [any PersistentModel] {
        models.values.sorted { $0._$swiftData.order < $1._$swiftData.order }
    }

    func isPending(_ model: any PersistentModel) -> Bool {
        let id = model.persistentModelID
        return inserted[id] != nil || changed[id] != nil || deleted[id] != nil
    }

    func didChange(_ model: any PersistentModel) {
        let id = model.persistentModelID
        if inserted[id] == nil, deleted[id] == nil { changed[id] = model }
        anyChange.fire()
        scheduleAutosave()
    }

    private func scheduleAutosave() {
        guard isMain, autosaveEnabled, hasChanges, !isAutosaveScheduled else { return }
        isAutosaveScheduled = true
        Task { @MainActor [weak self] in
            // Long enough to put a burst of typing in one save.
            try? await Task.sleep(for: .milliseconds(100))
            guard let self else { return }
            isAutosaveScheduled = false
            guard autosaveEnabled else { return }
            do { try save() } catch { report("autosave failed: \(error)") }
        }
    }

    // MARK: Insert and delete

    public func insert<T: PersistentModel>(_ model: T) { _insert(model) }

    func _insert(_ model: any PersistentModel) {
        var queue = [model]
        while let model = queue.popLast() {
            let state = model._$swiftData
            let id = model.persistentModelID
            if state.context === self {
                guard state.isDeleted else { continue }
                state.isDeleted = false // deleted, then inserted again
                if deleted.removeValue(forKey: id) != nil { changed[id] = model } else { inserted[id] = model }
            } else {
                precondition(state.context == nil, "\(type(of: model)) already belongs to another ModelContext.")
                state.isDeleted = false
                state.order = store(for: id.entityName).takeOrder()
                inserted[id] = model
            }
            state.context = self
            models[id] = model
            let entity = model._entity
            for property in entity.relationships {
                let related = model._related(property)
                queue += related.filter { $0._$swiftData.context == nil }
                model._updateInverse(of: property, from: [], to: related)
            }
            modelsChanged(entity.name)
        }
    }

    private func store(for entity: String) -> Store {
        guard let store = container.storesByEntity[entity] else {
            fatalError("\(entity) is not in this container's schema. Add it to .modelContainer(for:).")
        }
        return store
    }

    public func delete<T: PersistentModel>(_ model: T) { _delete(model) }

    private func _delete(_ model: any PersistentModel) {
        let state = model._$swiftData
        guard state.context === self, !state.isDeleted else { return }
        let entity = model._entity
        for property in entity.properties where property.relation == nil { model._load(property) }
        let related = entity.relationships.map { ($0, model._related($0)) }
        state.isDeleted = true
        let id = model.persistentModelID
        changed[id] = nil
        if inserted.removeValue(forKey: id) == nil {
            deleted[id] = model
        } else {
            models[id] = nil
            state.context = nil
        }
        for (property, others) in related {
            if (property.metadata as? Schema.Relationship)?.deleteRule == .cascade {
                for other in others { _delete(other) }
            } else if let inverse = entity.inverse(of: property) {
                for other in others where !other._$swiftData.isDeleted {
                    other._setRelated(inverse, other._related(inverse).filter { $0 !== model })
                }
            }
        }
        modelsChanged(entity.name)
    }

    public func delete<T: PersistentModel>(
        model: T.Type, where predicate: Predicate<T>? = nil, includeSubclasses: Bool = true
    ) throws {
        for model in try fetch(FetchDescriptor(predicate: predicate)) { _delete(model) }
    }

    // MARK: Fetch

    public func fetch<T: PersistentModel>(_ descriptor: FetchDescriptor<T>) throws -> [T] {
        let entity = Schema._entityName(T.self)
        guard let store = container.storesByEntity[entity] else {
            throw SwiftDataError("\(entity) is not in this container's schema.")
        }
        mergeExternalChanges()
        let wasFetching = isFetching
        isFetching = true
        defer { isFetching = wasFetching }

        var found: [T] = store.all(entity).compactMap { record in
            guard let model = register(record) as? T, !model.isDeleted else { return nil }
            return model
        }
        if descriptor.includePendingChanges { found += inserted.values.compactMap { $0 as? T } }
        found.sort { $0._$swiftData.order < $1._$swiftData.order }
        if let predicate = descriptor.predicate { found = try found.filter { try predicate.evaluate($0) } }
        if !descriptor.sortBy.isEmpty { found = found.sorted(using: descriptor.sortBy) }
        if let offset = descriptor.fetchOffset { found = Array(found.dropFirst(offset)) }
        if let limit = descriptor.fetchLimit, limit > 0 { found = Array(found.prefix(limit)) }
        return found
    }

    public func fetchCount<T: PersistentModel>(_ descriptor: FetchDescriptor<T>) throws -> Int {
        try fetch(descriptor).count
    }

    public func fetchIdentifiers<T: PersistentModel>(_ descriptor: FetchDescriptor<T>) throws -> [PersistentIdentifier] {
        try fetch(descriptor).map(\.persistentModelID)
    }

    public func enumerate<T: PersistentModel>(
        _ fetch: FetchDescriptor<T>, batchSize: Int = 5000, allowEscapingMutations: Bool = false,
        block: (_ model: T) throws -> Void
    ) throws {
        for model in try self.fetch(fetch) { try block(model) }
    }

    /// The object for a stored record; its properties are read when first used.
    private func register(_ record: Record) -> (any PersistentModel)? {
        let id = PersistentIdentifier(entityName: record.entity, key: record.key)
        if let model = models[id] { return model }
        guard let entity = container.schema.entitiesByName[record.entity] else { return nil }
        let model = entity.type.init(_$faults: _$Faults())
        model._$swiftData.id = id
        model._$swiftData.context = self
        model._$swiftData.record = record
        model._$swiftData.order = record.order
        models[id] = model
        return model
    }

    func registered(key: String, entityName: String) -> (any PersistentModel)? {
        let id = PersistentIdentifier(entityName: entityName, key: key)
        if let model = models[id] { return model._$swiftData.isDeleted ? nil : model }
        return container.storesByEntity[entityName]?.record(entityName, key).flatMap(register)
    }

    public func registeredModel<T: PersistentModel>(for persistentModelID: PersistentIdentifier) -> T? {
        models[persistentModelID] as? T
    }

    /// The model with this identifier. Check `isDeleted`: it is true if there is none any more.
    public func model(for persistentModelID: PersistentIdentifier) -> any PersistentModel {
        let name = persistentModelID.entityName
        if let model = models[persistentModelID] ?? registered(key: persistentModelID.id.key, entityName: name) { return model }
        guard let entity = container.schema.entitiesByName[name] else {
            fatalError("\(name) is not in this container's schema. Add it to .modelContainer(for:).")
        }
        let missing = entity.type.init(_$faults: _$Faults())
        missing._$swiftData.id = persistentModelID
        missing._$swiftData.isDeleted = true
        return missing
    }

    // MARK: Save

    public func transaction(block: () throws -> Void) throws {
        try block()
        try save()
    }

    public func processPendingChanges() { mergeExternalChanges() }

    public func save() throws {
        guard hasChanges else { return }
        NotificationCenter.default.post(name: Self.willSave, object: self)
        try checkDenyRules()
        try mergeDuplicates()

        var transactions: [ObjectIdentifier: (store: Store, transaction: StoreTransaction)] = [:]
        func add(_ entity: String, _ change: (inout StoreTransaction) -> Void) {
            let store = store(for: entity)
            change(&transactions[ObjectIdentifier(store), default: (store, StoreTransaction())].transaction)
        }
        var records: [(any PersistentModel, Record)] = []
        for model in ordered(inserted) + ordered(changed) {
            let record = try record(of: model)
            records.append((model, record))
            add(record.entity) { $0.put.append(record) }
        }
        for id in deleted.keys {
            add(id.entityName) { $0.delete.append(.init(entity: id.entityName, key: id.id.key)) }
        }
        for (store, transaction) in transactions.values { try store.commit(transaction, from: self) }

        for (model, record) in records { model._$swiftData.record = record }
        for (id, model) in deleted {
            models[id] = nil
            model._$swiftData.context = nil
        }
        let info: [AnyHashable: Any] = [
            NotificationKey.insertedIdentifiers.rawValue: Array(inserted.keys),
            NotificationKey.updatedIdentifiers.rawValue: Array(changed.keys),
            NotificationKey.deletedIdentifiers.rawValue: Array(deleted.keys),
        ]
        inserted = [:]
        changed = [:]
        deleted = [:]
        NotificationCenter.default.post(name: Self.didSave, object: self, userInfo: info)
    }

    private func record(of model: any PersistentModel) throws -> Record {
        let id = model.persistentModelID
        let old = model._$swiftData.record
        var fields = old?.fields ?? [:]
        for property in model._entity.properties where property.isStored {
            if property.isFault(model) { continue }
            if let original = property.metadata?.originalName { fields[original] = nil }
            if property.relation != nil {
                let keys = model._related(property).filter { !$0._$swiftData.isDeleted }.map(\.persistentModelID.id.key)
                fields[property.name] = try FieldCoding.encode(keys)
            } else {
                fields[property.name] = try property.encode(model)
            }
        }
        return Record(entity: id.entityName, key: id.id.key, order: model._$swiftData.order, fields: fields)
    }

    private func checkDenyRules() throws {
        for model in deleted.values {
            for property in model._entity.relationships
            where (property.metadata as? Schema.Relationship)?.deleteRule == .deny {
                if let other = model._related(property).first(where: { !$0._$swiftData.isDeleted }) {
                    throw SwiftDataError("Cannot delete a \(type(of: model)): a \(type(of: other)) in \(property.name) still uses it.")
                }
            }
        }
    }

    /// A new model with a unique value that is already stored updates the stored one instead.
    private func mergeDuplicates() throws {
        for name in Set(inserted.keys.map(\.entityName)) {
            guard let entity = container.schema.entitiesByName[name] else { continue }
            for constraint in entity.uniqueConstraints {
                func key(_ model: any PersistentModel) -> [AnyHashable]? {
                    var values: [AnyHashable] = []
                    for property in constraint {
                        model._load(property)
                        guard let value = property.hashableValue(model) else { return nil }
                        values.append(value)
                    }
                    return values
                }
                var owners: [[AnyHashable]: any PersistentModel] = [:]
                for record in store(for: name).all(name) {
                    if let model = register(record), !model._$swiftData.isDeleted, let key = key(model) { owners[key] = model }
                }
                for model in ordered(inserted) where model.persistentModelID.entityName == name {
                    guard let key = key(model) else { continue }
                    if let owner = owners[key], owner !== model { merge(model, into: owner) } else { owners[key] = model }
                }
            }
        }
    }

    private func merge(_ new: any PersistentModel, into owner: any PersistentModel) {
        for property in new._entity.properties {
            if property.relation == nil {
                property.mutate(owner) { property.copy(new, owner) }
            } else {
                let related = new._related(property)
                let old = owner._related(property)
                new._setRelated(property, [])
                new._updateInverse(of: property, from: related, to: [])
                guard !related.isEmpty else { continue }
                owner._setRelated(property, related)
                owner._updateInverse(of: property, from: old, to: related)
            }
        }
        didChange(owner)
        let id = new.persistentModelID
        inserted[id] = nil
        models[id] = nil
        new._$swiftData.context = nil
        modelsChanged(id.entityName)
    }

    public func rollback() {
        let entities = Set((Array(inserted.keys) + Array(changed.keys) + Array(deleted.keys)).map(\.entityName))
        for (id, model) in inserted {
            models[id] = nil
            model._$swiftData.context = nil
        }
        let restored = Array(changed.values) + Array(deleted.values)
        inserted = [:]
        changed = [:]
        deleted = [:]
        for model in restored {
            model._$swiftData.isDeleted = false
            refresh(model)
        }
        for entity in entities { modelsChanged(entity) }
    }

    private func refresh(_ model: any PersistentModel) {
        for property in model._entity.properties where property.isStored {
            property.mutate(model) { property.refault(model) }
        }
    }

    // MARK: Changes saved by other contexts

    func noteExternalChanges(_ keys: [StoreTransaction.Key]) {
        externalLock.withLock { externalChanges.formUnion(keys) }
        if isMain { Task { @MainActor [weak self] in self?.mergeExternalChanges() } }
    }

    private func mergeExternalChanges() {
        let keys = externalLock.withLock {
            defer { externalChanges = [] }
            return externalChanges
        }
        guard !keys.isEmpty else { return }
        for key in keys {
            let id = PersistentIdentifier(entityName: key.entity, key: key.key)
            // Changes made here win over the ones made elsewhere.
            guard let model = models[id], !isPending(model) else { continue }
            if let record = container.storesByEntity[key.entity]?.record(key.entity, key.key) {
                model._$swiftData.record = record
                refresh(model)
            } else {
                for property in model._entity.properties { model._load(property) }
                model._$swiftData.isDeleted = true
                model._$swiftData.context = nil
                models[id] = nil
            }
        }
        for entity in Set(keys.map(\.entity)) { modelsChanged(entity) }
    }
}
