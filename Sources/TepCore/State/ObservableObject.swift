import Foundation
import TepCombine

public typealias ObservableObject = TepCombine.ObservableObject
public typealias Published = TepCombine.Published
public typealias ObservableObjectPublisher = TepCombine.ObservableObjectPublisher

// SwiftUI property wrappers (`@StateObject`, `@ObservedObject`, `@EnvironmentObject`) backed by
// `TepCombine`'s unified `ObservableObject`, `ObservableObjectPublisher`, and `@Published`.

// MARK: - Dynamic Member Binding Wrapper for @StateObject / @ObservedObject / @EnvironmentObject

@dynamicMemberLookup
@MainActor
public struct ObservedObjectWrapper<ObjectType: TepCombine.ObservableObject> {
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
final class ObjectSubscriptionBox {
    var subscribedObjectID: ObjectIdentifier?
    var unsubscribe: (() -> Void)?

    func cancel() {
        unsubscribe?()
        unsubscribe = nil
        subscribedObjectID = nil
    }

    func subscribe<T: TepCombine.ObservableObject>(to object: T, node: ViewNode) {
        let objID = ObjectIdentifier(object)
        if subscribedObjectID == objID {
            return
        }
        unsubscribe?()
        let publisher = object.objectWillChange
        let nodeID = node.nodeID
        let reconciler = node.reconciler
        let token = publisher.subscribe { [weak reconciler] in
            reconciler?.enqueueDirtyNodeFromAnyThread(nodeID)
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
private final class StateObjectStorage<ObjectType: AnyObject>: LastingState {
    let object: ObjectType
    let subscription = ObjectSubscriptionBox()

    init(_ object: ObjectType) {
        self.object = object
    }

    /// `installState` subscribes for the new node.
    func attach(to node: ViewNode) { subscription.subscribedObjectID = nil }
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
public struct StateObject<ObjectType: TepCombine.ObservableObject>: StatePropertyInstallable {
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
public struct ObservedObject<ObjectType: TepCombine.ObservableObject>: StatePropertyInstallable {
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
public struct EnvironmentObject<ObjectType: TepCombine.ObservableObject>: StatePropertyInstallable, EnvironmentPropertyInstallable {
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

    func follow(_ values: EnvironmentValues) -> Bool { location.object === values[ObjectType.self] }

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
    func environmentObject<T: TepCombine.ObservableObject>(_ object: T) -> EnvironmentModifierView<Self> {
        EnvironmentModifierView(content: self) { env in
            env[T.self] = object
        }
    }
}
