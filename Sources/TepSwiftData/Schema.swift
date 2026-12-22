import Foundation

public struct SwiftDataError: Error, Hashable, CustomStringConvertible {
    public let description: String

    init(_ description: String) { self.description = description }
}

/// The model types a container stores, including the ones they refer to.
public final class Schema: @unchecked Sendable, Hashable {
    public struct Version: Hashable, Comparable, Codable, Sendable, CustomStringConvertible {
        public let major: Int
        public let minor: Int
        public let patch: Int

        public init(_ major: Int, _ minor: Int, _ patch: Int) {
            self.major = major
            self.minor = minor
            self.patch = patch
        }

        public static func < (lhs: Version, rhs: Version) -> Bool {
            (lhs.major, lhs.minor, lhs.patch) < (rhs.major, rhs.minor, rhs.patch)
        }

        public var description: String { "\(major).\(minor).\(patch)" }
    }

    public final class Entity: @unchecked Sendable {
        public let name: String
        let type: any PersistentModel.Type
        let properties: [PropertyMetadata]
        let byName: [String: PropertyMetadata]
        let relationships: [PropertyMetadata]
        let uniqueConstraints: [[PropertyMetadata]]

        init(_ type: any PersistentModel.Type) {
            self.type = type
            name = Schema._entityName(type)
            properties = type.schemaMetadata
            byName = Dictionary(uniqueKeysWithValues: properties.map { ($0.name, $0) })
            relationships = properties.filter { $0.relation != nil }
            let single = properties.filter { ($0.metadata as? Attribute)?.options.contains(.unique) == true }.map { [$0] }
            let properties = properties
            uniqueConstraints = single + type._$uniqueConstraints.map { paths in
                paths.compactMap { path in properties.first { $0.keypath == path } }
            }
        }

        private static let lock = NSLock()
        nonisolated(unsafe) private static var known: [ObjectIdentifier: Entity] = [:]

        static func of(_ type: any PersistentModel.Type) -> Entity {
            let key = ObjectIdentifier(type)
            if let entity = lock.withLock({ known[key] }) { return entity }
            let entity = Entity(type)
            return lock.withLock {
                if let first = known[key] { return first }
                known[key] = entity
                return entity
            }
        }

        /// The property on the other model that mirrors `property`: the one either side names, or
        /// the only candidate.
        func inverse(of property: PropertyMetadata) -> PropertyMetadata? {
            guard let target = property.relation?.target else { return nil }
            let other = Entity.of(target)
            if let path = (property.metadata as? Relationship)?.inverse {
                return other.relationships.first { $0.keypath == path }
            }
            func pointsBack(_ candidate: PropertyMetadata) -> Bool {
                candidate.relation.map { ObjectIdentifier($0.target) == ObjectIdentifier(type) } == true
            }
            if let named = other.relationships.first(where: {
                pointsBack($0) && ($0.metadata as? Relationship)?.inverse == property.keypath
            }) { return named }
            func isFree(_ candidate: PropertyMetadata) -> Bool { (candidate.metadata as? Relationship)?.inverse == nil }
            let back = other.relationships.filter { pointsBack($0) && isFree($0) && $0.keypath != property.keypath }
            let mine = relationships.filter {
                $0.relation.map { ObjectIdentifier($0.target) } == ObjectIdentifier(target) && isFree($0)
            }
            return back.count == 1 && mine.count == 1 ? back[0] : nil
        }
    }

    public let version: Version
    public let entities: [Entity]
    public let entitiesByName: [String: Entity]

    public init(_ types: [any PersistentModel.Type], version: Version = Version(1, 0, 0)) {
        self.version = version
        var entities: [Entity] = []
        var seen: Set<ObjectIdentifier> = []
        var queue = types
        while let type = queue.popLast() {
            guard seen.insert(ObjectIdentifier(type)).inserted else { continue }
            let entity = Entity.of(type)
            entities.append(entity)
            queue += entity.relationships.compactMap { $0.relation?.target }
        }
        self.entities = entities.sorted { $0.name < $1.name }
        entitiesByName = Dictionary(self.entities.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })
    }

    public convenience init(_ types: any PersistentModel.Type..., version: Version = Version(1, 0, 0)) {
        self.init(types, version: version)
    }

    public convenience init(versionedSchema: any VersionedSchema.Type) {
        self.init(versionedSchema.models, version: versionedSchema.versionIdentifier)
    }

    public func entity<T: PersistentModel>(for type: T.Type) -> Entity? {
        entities.first { ObjectIdentifier($0.type) == ObjectIdentifier(type) }
    }

    public static func entityName<T: PersistentModel>(for type: T.Type) -> String { _entityName(type) }

    static func _entityName(_ type: any PersistentModel.Type) -> String { String(describing: type) }

    public static func == (lhs: Schema, rhs: Schema) -> Bool {
        lhs.version == rhs.version && lhs.entities.map { ObjectIdentifier($0.type) } == rhs.entities.map { ObjectIdentifier($0.type) }
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(version)
        hasher.combine(entities.map(\.name))
    }
}

public protocol SchemaProperty {
    var originalName: String? { get }
}

extension Schema {
    public final class Attribute: SchemaProperty {
        /// `unique` and `ephemeral` change what is stored; the others are Apple services or
        /// storage hints with no counterpart here.
        public struct Option: Hashable, Sendable {
            let name: String
            public static let unique = Option(name: "unique")
            public static let ephemeral = Option(name: "ephemeral")
            public static let externalStorage = Option(name: "externalStorage")
            public static let allowsCloudEncryption = Option(name: "allowsCloudEncryption")
            public static let preserveValueOnDeletion = Option(name: "preserveValueOnDeletion")
            public static let spotlight = Option(name: "spotlight")
        }

        public let options: [Option]
        public let originalName: String?

        public init(_ options: Option..., originalName: String? = nil, hashModifier: String? = nil) {
            self.options = options
            self.originalName = originalName
        }
    }

    public final class Relationship: SchemaProperty {
        public enum DeleteRule: String, Codable, Sendable { case noAction, nullify, cascade, deny }

        public struct Option: Hashable, Sendable {
            let name: String
            public static let unique = Option(name: "unique")
        }

        public let deleteRule: DeleteRule
        public let originalName: String?
        public let inverse: AnyKeyPath?
        public let minimumModelCount: Int?
        public let maximumModelCount: Int?

        public init(
            _ options: Option..., deleteRule: DeleteRule = .nullify, minimumModelCount: Int? = 0,
            maximumModelCount: Int? = 0, originalName: String? = nil, inverse: AnyKeyPath? = nil,
            hashModifier: String? = nil
        ) {
            self.deleteRule = deleteRule
            self.minimumModelCount = minimumModelCount
            self.maximumModelCount = maximumModelCount
            self.originalName = originalName
            self.inverse = inverse
        }
    }

    /// One stored property of a model, with type-erased access to its storage.
    public struct PropertyMetadata {
        struct Relation {
            let target: any PersistentModel.Type
            let isToMany: Bool
            /// Whether the property can hold no model.
            let canBeEmpty: Bool
            let get: (any PersistentModel) -> [any PersistentModel]
            let set: (any PersistentModel, [any PersistentModel]) -> Void
        }

        public let name: String
        public let keypath: AnyKeyPath
        public let metadata: (any SchemaProperty)?
        let relation: Relation?
        let isFault: (any PersistentModel) -> Bool
        let refault: (any PersistentModel) -> Void
        /// Announces a change to observers around `change`.
        let mutate: (any PersistentModel, () -> Void) -> Void
        /// Attributes only; relationships are stored as identifiers by the context.
        let encode: (any PersistentModel) throws -> String
        /// Sets the property from its stored form; `nil` means the record has none.
        let decode: (any PersistentModel, String?) -> Void
        let copy: (_ from: any PersistentModel, _ to: any PersistentModel) -> Void
        let hashableValue: (any PersistentModel) -> AnyHashable?

        var isStored: Bool { (metadata as? Attribute)?.options.contains(.ephemeral) != true }
    }
}

// MARK: - Versions and migration

public protocol VersionedSchema {
    static var versionIdentifier: Schema.Version { get }
    static var models: [any PersistentModel.Type] { get }
}

public protocol SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { get }
    static var stages: [MigrationStage] { get }
}

public enum MigrationStage: @unchecked Sendable {
    /// New properties take their default value and `originalName` finds renamed ones, so a
    /// lightweight stage has nothing to do.
    case lightweight(fromVersion: any VersionedSchema.Type, toVersion: any VersionedSchema.Type)
    case custom(
        fromVersion: any VersionedSchema.Type, toVersion: any VersionedSchema.Type,
        willMigrate: ((ModelContext) throws -> Void)?, didMigrate: ((ModelContext) throws -> Void)?
    )
}
