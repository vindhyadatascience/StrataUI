import Foundation

// Combine-free SwiftUI-compatible ObservableObject, @Published, @StateObject,
// @ObservedObject, and @EnvironmentObject for drop-in migration of pre-iOS-17 SwiftUI apps
// across Linux, Windows, and Android.

// MARK: - ObservableObjectPublisher

public final class ObservableObjectPublisher: @unchecked Sendable {
    private let lock = NSLock()
    private var subscribers: [UUID: @MainActor () -> Void] = [:]

    public init() {}

    @discardableResult
    public func subscribe(_ handler: @escaping @MainActor () -> Void) -> UUID {
        let token = UUID()
        lock.lock()
        subscribers[token] = handler
        lock.unlock()
        return token
    }

    public func unsubscribe(_ token: UUID) {
        lock.lock()
        subscribers.removeValue(forKey: token)
        lock.unlock()
    }

    public func send() {
        lock.lock()
        let handlers = Array(subscribers.values)
        lock.unlock()

        guard !handlers.isEmpty else { return }
        if Thread.isMainThread {
            MainActor.assumeIsolated {
                for handler in handlers {
                    handler()
                }
            }
        } else {
            Task { @MainActor in
                for handler in handlers {
                    handler()
                }
            }
        }
    }
}

// MARK: - ObservableObject Protocol & Default Publisher Synthesis

private final class PublisherRegistry: @unchecked Sendable {
    static let shared = PublisherRegistry()
    private let lock = NSLock()
    private struct WeakBox {
        weak var object: AnyObject?
        let publisher: ObservableObjectPublisher
    }
    private var table: [ObjectIdentifier: WeakBox] = [:]

    func publisher(for object: AnyObject) -> ObservableObjectPublisher {
        let key = ObjectIdentifier(object)
        lock.lock()
        defer { lock.unlock() }
        if let existing = table[key], existing.object != nil {
            return existing.publisher
        }
        // Opportunistically prune dead entries
        if table.count > 128 {
            table = table.filter { $0.value.object != nil }
        }
        let created = ObservableObjectPublisher()
        table[key] = WeakBox(object: object, publisher: created)
        return created
    }
}

public protocol ObservableObject: AnyObject {
    associatedtype ObjectWillChangePublisher = ObservableObjectPublisher
    var objectWillChange: ObservableObjectPublisher { get }
}

public extension ObservableObject {
    var objectWillChange: ObservableObjectPublisher {
        PublisherRegistry.shared.publisher(for: self)
    }
}

// MARK: - @Published

@propertyWrapper
public final class Published<Value> {
    private var storage: Value

    public init(wrappedValue: Value) {
        self.storage = wrappedValue
    }

    public init(initialValue: Value) {
        self.storage = initialValue
    }

    public static subscript<EnclosingSelf: ObservableObject>(
        _enclosingInstance instance: EnclosingSelf,
        wrapped wrappedKeyPath: ReferenceWritableKeyPath<EnclosingSelf, Value>,
        storage storageKeyPath: ReferenceWritableKeyPath<EnclosingSelf, Published<Value>>
    ) -> Value {
        get {
            instance[keyPath: storageKeyPath].storage
        }
        set {
            instance[keyPath: storageKeyPath].storage = newValue
            instance.objectWillChange.send()
        }
    }

    @available(*, unavailable, message: "@Published can only be applied to properties of ObservableObject classes.")
    public var wrappedValue: Value {
        get { storage }
        set { storage = newValue }
    }
}

// MARK: - Dynamic Member Binding Wrapper for @StateObject / @ObservedObject / @EnvironmentObject

@dynamicMemberLookup
@MainActor
public struct ObservedObjectWrapper<ObjectType: ObservableObject> {
    public let root: ObjectType

    public init(_ root: ObjectType) {
        self.root = root
    }

    public subscript<Subject>(
        dynamicMember keyPath: ReferenceWritableKeyPath<ObjectType, Subject>
    ) -> Binding<Subject> {
        let target = root
        return Binding(
            get: { target[keyPath: keyPath] },
            set: { target[keyPath: keyPath] = $0 }
        )
    }
}

// MARK: - Subscription Box Stored on ViewNode

@MainActor
private final class ObjectSubscriptionBox {
    var subscribedObjectID: ObjectIdentifier?
    var unsubscribe: (() -> Void)?

    func subscribe<T: ObservableObject>(to object: T, node: ViewNode) {
        let objID = ObjectIdentifier(object)
        if subscribedObjectID == objID {
            return
        }
        unsubscribe?()
        let publisher = object.objectWillChange
        let token = publisher.subscribe { [weak node] in
            node?.markDirty()
        }
        subscribedObjectID = objID
        let cancel: () -> Void = {
            publisher.unsubscribe(token)
        }
        unsubscribe = cancel
        node.cleanupActions.append {
            cancel()
        }
    }
}

// MARK: - @StateObject

@MainActor
private final class StateObjectStorage<ObjectType: AnyObject> {
    let object: ObjectType
    let subscription = ObjectSubscriptionBox()

    init(_ object: ObjectType) {
        self.object = object
    }
}

@MainActor
private final class StateObjectLocation<ObjectType: AnyObject> {
    let thunk: @MainActor () -> ObjectType
    var storage: StateObjectStorage<ObjectType>?

    init(_ thunk: @escaping @MainActor () -> ObjectType) {
        self.thunk = thunk
    }

    func resolve() -> ObjectType {
        if let storage {
            return storage.object
        }
        let created = StateObjectStorage(thunk())
        self.storage = created
        return created.object
    }
}

@propertyWrapper
@MainActor
public struct StateObject<ObjectType: ObservableObject>: StatePropertyInstallable {
    private let location: StateObjectLocation<ObjectType>

    public init(wrappedValue thunk: @autoclosure @escaping @MainActor () -> ObjectType) {
        self.location = StateObjectLocation(thunk)
    }

    public var wrappedValue: ObjectType {
        location.resolve()
    }

    public var projectedValue: ObservedObjectWrapper<ObjectType> {
        ObservedObjectWrapper(wrappedValue)
    }

    func installState(into node: ViewNode, slot: Int) {
        let storage: StateObjectStorage<ObjectType>
        if let existing = node.stateBackings[slot] as? StateObjectStorage<ObjectType> {
            storage = existing
        } else {
            let created = StateObjectStorage(location.thunk())
            node.stateBackings[slot] = created
            storage = created
        }
        location.storage = storage
        storage.subscription.subscribe(to: storage.object, node: node)
    }
}

// MARK: - @ObservedObject

@propertyWrapper
@MainActor
public struct ObservedObject<ObjectType: ObservableObject>: StatePropertyInstallable {
    public var wrappedValue: ObjectType

    public init(wrappedValue: ObjectType) {
        self.wrappedValue = wrappedValue
    }

    public init(initialValue: ObjectType) {
        self.wrappedValue = initialValue
    }

    public var projectedValue: ObservedObjectWrapper<ObjectType> {
        ObservedObjectWrapper(wrappedValue)
    }

    func installState(into node: ViewNode, slot: Int) {
        let box: ObjectSubscriptionBox
        if let existing = node.stateBackings[slot] as? ObjectSubscriptionBox {
            box = existing
        } else {
            let created = ObjectSubscriptionBox()
            node.stateBackings[slot] = created
            box = created
        }
        box.subscribe(to: wrappedValue, node: node)
    }
}

// MARK: - @EnvironmentObject

@MainActor
private final class EnvironmentObjectLocation<ObjectType: AnyObject> {
    var object: ObjectType?
}

@propertyWrapper
@MainActor
public struct EnvironmentObject<ObjectType: ObservableObject>: StatePropertyInstallable, EnvironmentPropertyInstallable {
    private let location = EnvironmentObjectLocation<ObjectType>()

    public init() {}

    public var wrappedValue: ObjectType {
        guard let object = location.object else {
            fatalError("No ObservableObject of type \(ObjectType.self) found in EnvironmentValues. Inject it with .environmentObject(_:).")
        }
        return object
    }

    public var projectedValue: ObservedObjectWrapper<ObjectType> {
        ObservedObjectWrapper(wrappedValue)
    }

    func installEnvironment(_ values: EnvironmentValues) {
        location.object = values[ObjectType.self]
    }

    func installState(into node: ViewNode, slot: Int) {
        guard let object = location.object else { return }
        let box: ObjectSubscriptionBox
        if let existing = node.stateBackings[slot] as? ObjectSubscriptionBox {
            box = existing
        } else {
            let created = ObjectSubscriptionBox()
            node.stateBackings[slot] = created
            box = created
        }
        box.subscribe(to: object, node: node)
    }
}

public extension View {
    func environmentObject<T: ObservableObject>(_ object: T) -> EnvironmentModifierView<Self> {
        EnvironmentModifierView(content: self) { env in
            env[T.self] = object
        }
    }
}
