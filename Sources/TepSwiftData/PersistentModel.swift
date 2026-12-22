import Foundation
import Observation

public struct PersistentIdentifier: Hashable, Identifiable, Comparable, Codable, Sendable {
    public struct ID: Hashable, Codable, Sendable { let key: String }

    public let id: ID
    public let entityName: String

    init(entityName: String, key: String = UUID().uuidString) {
        self.entityName = entityName
        id = ID(key: key)
    }

    public static func < (lhs: Self, rhs: Self) -> Bool {
        (lhs.entityName, lhs.id.key) < (rhs.entityName, rhs.id.key)
    }
}

/// Conformed to by `@Model` classes.
public protocol PersistentModel: AnyObject, Observable, Hashable, Identifiable {
    var _$swiftData: _$ModelState { get }
    init(_$faults: _$Faults)
    static var schemaMetadata: [Schema.PropertyMetadata] { get }
    static var _$uniqueConstraints: [[AnyKeyPath]] { get }
}

/// Selects the initializer that leaves every property to be read from the store.
public struct _$Faults { init() {} }

public enum _$PersistedValue<Value> {
    case loaded(Value)
    /// In the store, not read yet.
    case fault

    public init(_ value: Value) { self = .loaded(value) }

    public var isFault: Bool { if case .fault = self { true } else { false } }

    public var value: Value {
        guard case .loaded(let value) = self else { fatalError("Read a SwiftData property before it was loaded.") }
        return value
    }
}

/// What the context knows about one model object.
public final class _$ModelState: @unchecked Sendable {
    let registrar = ObservationRegistrar()
    var id: PersistentIdentifier?
    weak var context: ModelContext?
    var isDeleted = false
    var record: Record?
    var order = 0

    public init() {}
}

extension PersistentModel {
    public var persistentModelID: PersistentIdentifier {
        if let id = _$swiftData.id { return id }
        let id = PersistentIdentifier(entityName: Schema._entityName(Self.self))
        _$swiftData.id = id
        return id
    }

    public var id: PersistentIdentifier { persistentModelID }
    public var modelContext: ModelContext? { _$swiftData.context }
    public var isDeleted: Bool { _$swiftData.isDeleted }
    public var hasChanges: Bool { modelContext?.isPending(self) ?? false }

    public static func == (lhs: Self, rhs: Self) -> Bool { lhs === rhs || lhs.persistentModelID == rhs.persistentModelID }
    public func hash(into hasher: inout Hasher) { hasher.combine(persistentModelID) }

    var _entity: Schema.Entity { .of(Self.self) }

    // MARK: Called by the accessors `@Model` generates

    public func _$willRead<Value>(_ name: String, _ keyPath: KeyPath<Self, Value>, isFault: Bool) {
        if isFault { _load(_entity.byName[name]!) }
        // A fetch reads properties to filter and sort; the query observes the context instead.
        if _$swiftData.context?.isFetching != true { _$swiftData.registrar.access(self, keyPath: keyPath) }
    }

    public func _$willChange<Value>(_ name: String, _ keyPath: KeyPath<Self, Value>) -> [any PersistentModel] {
        let related = _entity.byName[name].map { $0.relation == nil ? [] : _related($0) } ?? []
        _$swiftData.registrar.willSet(self, keyPath: keyPath)
        return related
    }

    public func _$didChange<Value>(_ name: String, _ keyPath: KeyPath<Self, Value>, from old: [any PersistentModel]) {
        _$swiftData.registrar.didSet(self, keyPath: keyPath)
        _$swiftData.context?.didChange(self)
        guard let property = _entity.byName[name], property.relation != nil else { return }
        _updateInverse(of: property, from: old, to: _related(property))
    }

    // MARK: Relationships

    func _load(_ property: Schema.PropertyMetadata) {
        guard property.isFault(self) else { return }
        let field = _$swiftData.record?.value(of: property)
        guard let relation = property.relation else { return property.decode(self, field) }
        let context = _$swiftData.context
        let keys = field.flatMap { try? JSONDecoder().decode([String].self, from: Data($0.utf8)) } ?? []
        let name = Schema._entityName(relation.target)
        relation.set(self, keys.compactMap { context?.registered(key: $0, entityName: name) })
    }

    func _related(_ property: Schema.PropertyMetadata) -> [any PersistentModel] {
        _load(property)
        return property.relation?.get(self) ?? []
    }

    func _setRelated(_ property: Schema.PropertyMetadata, _ models: [any PersistentModel]) {
        guard let relation = property.relation, !models.isEmpty || relation.canBeEmpty else { return }
        _load(property)
        property.mutate(self) { relation.set(self, models) }
        _$swiftData.context?.didChange(self)
    }

    /// Mirrors a change on the other side, and brings new relatives into the same context.
    func _updateInverse(of property: Schema.PropertyMetadata, from old: [any PersistentModel], to new: [any PersistentModel]) {
        for model in new {
            if let context = _$swiftData.context, model._$swiftData.context == nil { context._insert(model) }
            if let context = model._$swiftData.context, _$swiftData.context == nil { context._insert(self) }
        }
        guard let inverse = _entity.inverse(of: property), let relation = inverse.relation else { return }
        let before = Set(old.map { ObjectIdentifier($0) })
        let after = Set(new.map { ObjectIdentifier($0) })
        for model in old where !after.contains(ObjectIdentifier(model)) {
            let back = model._related(inverse)
            if back.contains(where: { $0 === self }) { model._setRelated(inverse, back.filter { $0 !== self }) }
        }
        for model in new where !before.contains(ObjectIdentifier(model)) {
            let back = model._related(inverse)
            if back.contains(where: { $0 === self }) { continue }
            if relation.isToMany {
                model._setRelated(inverse, back + [self])
            } else {
                model._setRelated(inverse, [self])
                // It belonged to another model until now.
                for previous in back {
                    previous._setRelated(property, previous._related(property).filter { $0 !== model })
                }
            }
        }
    }
}

// MARK: - Property metadata built by `@Model`

extension Schema.PropertyMetadata {
    private static func make<Model: PersistentModel, Value>(
        _ name: String, _ keyPath: KeyPath<Model, Value>,
        _ storage: ReferenceWritableKeyPath<Model, _$PersistedValue<Value>>, _ metadata: (any SchemaProperty)?,
        relation: Relation?, encode: @escaping (Value) throws -> String, decode: @escaping (String?) -> Value
    ) -> Self {
        func model(_ any: any PersistentModel) -> Model { unsafeDowncast(any, to: Model.self) }
        return Self(
            name: name, keypath: keyPath, metadata: metadata, relation: relation,
            isFault: { model($0)[keyPath: storage].isFault },
            refault: { model($0)[keyPath: storage] = .fault },
            mutate: { any, change in
                let model = model(any)
                model._$swiftData.registrar.willSet(model, keyPath: keyPath)
                change()
                model._$swiftData.registrar.didSet(model, keyPath: keyPath)
            },
            encode: { try encode(model($0)[keyPath: storage].value) },
            decode: { model($0)[keyPath: storage] = .loaded(decode($1)) },
            copy: { from, to in model(to)[keyPath: storage] = model(from)[keyPath: storage] },
            hashableValue: { model($0)[keyPath: storage].value as? AnyHashable }
        )
    }

    private static func related<Model: PersistentModel, Value, Target: PersistentModel>(
        _ name: String, _ keyPath: KeyPath<Model, Value>,
        _ storage: ReferenceWritableKeyPath<Model, _$PersistedValue<Value>>, _ metadata: (any SchemaProperty)?,
        to target: Target.Type, isToMany: Bool, canBeEmpty: Bool = true,
        get: @escaping (Value) -> [Target], make: @escaping ([Target]) -> Value
    ) -> Self {
        self.make(
            name, keyPath, storage, metadata,
            relation: Relation(
                target: target, isToMany: isToMany, canBeEmpty: canBeEmpty,
                get: { get(unsafeDowncast($0, to: Model.self)[keyPath: storage].value) },
                set: { model, related in
                    unsafeDowncast(model, to: Model.self)[keyPath: storage] = .loaded(make(related.compactMap { $0 as? Target }))
                }
            ),
            encode: { _ in "" }, decode: { _ in make([]) }
        )
    }

    @_disfavoredOverload
    public static func _$property<Model: PersistentModel, Value: Codable>(
        _ name: String, _ keyPath: KeyPath<Model, Value>,
        _ storage: ReferenceWritableKeyPath<Model, _$PersistedValue<Value>>,
        default fallback: (() -> Value)?, _ metadata: (any SchemaProperty)?
    ) -> Self {
        make(
            name, keyPath, storage, metadata, relation: nil, encode: { try FieldCoding.encode($0) },
            decode: { field in
                if let field {
                    do { return try FieldCoding.decode(Value.self, from: field) } catch {
                        report("\(Model.self).\(name) holds a value that is not a \(Value.self): \(error)")
                    }
                }
                if let fallback { return fallback() }
                fatalError("The store has no \(name) for a \(Model.self). Give the property a default value or migrate it.")
            }
        )
    }

    public static func _$property<Model: PersistentModel, Target: PersistentModel>(
        _ name: String, _ keyPath: KeyPath<Model, Target>,
        _ storage: ReferenceWritableKeyPath<Model, _$PersistedValue<Target>>,
        default fallback: (() -> Target)?, _ metadata: (any SchemaProperty)?
    ) -> Self {
        related(
            name, keyPath, storage, metadata, to: Target.self, isToMany: false, canBeEmpty: false, get: { [$0] },
            make: { related in
                guard let target = related.first ?? fallback?() else {
                    fatalError("\(Model.self).\(name) refers to a \(Target.self) that was deleted. Make it optional.")
                }
                return target
            }
        )
    }

    public static func _$property<Model: PersistentModel, Target: PersistentModel>(
        _ name: String, _ keyPath: KeyPath<Model, Target?>,
        _ storage: ReferenceWritableKeyPath<Model, _$PersistedValue<Target?>>,
        default fallback: (() -> Target?)?, _ metadata: (any SchemaProperty)?
    ) -> Self {
        related(name, keyPath, storage, metadata, to: Target.self, isToMany: false, get: { $0.map { [$0] } ?? [] }, make: \.first)
    }

    public static func _$property<Model: PersistentModel, Target: PersistentModel>(
        _ name: String, _ keyPath: KeyPath<Model, [Target]>,
        _ storage: ReferenceWritableKeyPath<Model, _$PersistedValue<[Target]>>,
        default fallback: (() -> [Target])?, _ metadata: (any SchemaProperty)?
    ) -> Self {
        related(name, keyPath, storage, metadata, to: Target.self, isToMany: true, get: { $0 }, make: { $0 })
    }

    public static func _$property<Model: PersistentModel, Target: PersistentModel>(
        _ name: String, _ keyPath: KeyPath<Model, [Target]?>,
        _ storage: ReferenceWritableKeyPath<Model, _$PersistedValue<[Target]?>>,
        default fallback: (() -> [Target]?)?, _ metadata: (any SchemaProperty)?
    ) -> Self {
        related(name, keyPath, storage, metadata, to: Target.self, isToMany: true, get: { $0 ?? [] }, make: { $0 })
    }
}

func report(_ message: String) {
    FileHandle.standardError.write(Data("SwiftData: \(message)\n".utf8))
}
