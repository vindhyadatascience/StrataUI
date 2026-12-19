import Foundation

// Combine-unified ObservableObject, ObservableObjectPublisher, and @Published.
// Shared between `TepCore` (SwiftUI views) and the non-Apple `Combine` shim (`strata-7f4.15`)
// so every target shares ONE ObservableObject protocol and full `$property` publisher chains.

// MARK: - ObservableObjectPublisher

public final class ObservableObjectPublisher: Publisher, @unchecked Sendable {
    public typealias Output = Void
    public typealias Failure = Never

    private let lock = NSLock()
    private var subscribers: [UUID: @Sendable () -> Void] = [:]

    public init() {}

    public func receive<S: Subscriber>(subscriber: S) where S.Input == Void, S.Failure == Never {
        let box = AnySubscriber(subscriber)
        let token = subscribe {
            _ = box.receive(())
        }
        let sub = ClosureSubscription(onCancel: { [weak self] in
            self?.unsubscribe(token)
        })
        subscriber.receive(subscription: sub)
    }

    @discardableResult
    public func subscribe(_ handler: @escaping @Sendable () -> Void) -> UUID {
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

        for handler in handlers {
            handler()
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
    public struct Publisher: TepCombine.Publisher {
        public typealias Output = Value
        public typealias Failure = Never

        internal let subject: CurrentValueSubject<Value, Never>
        internal let onAssign: ((Value) -> Void)?
        internal let retainAssignment: (AnyCancellable) -> Void

        internal init(
            subject: CurrentValueSubject<Value, Never>,
            onAssign: ((Value) -> Void)? = nil,
            retainAssignment: @escaping (AnyCancellable) -> Void = { _ in }
        ) {
            self.subject = subject
            self.onAssign = onAssign
            self.retainAssignment = retainAssignment
        }

        public func receive<S: Subscriber>(subscriber: S) where S.Input == Value, S.Failure == Never {
            subject.receive(subscriber: subscriber)
        }
    }

    private var storage: Value
    private let subject: CurrentValueSubject<Value, Never>
    private let lock = NSLock()
    private var assignmentCancellable: AnyCancellable?
    private var notifyObjectWillChange: (() -> Void)?

    public init(wrappedValue: Value) {
        self.storage = wrappedValue
        self.subject = CurrentValueSubject(wrappedValue)
    }

    public init(initialValue: Value) {
        self.storage = initialValue
        self.subject = CurrentValueSubject(initialValue)
    }

    private func attachOwner<Owner: ObservableObject>(_ instance: Owner) {
        lock.lock()
        if notifyObjectWillChange == nil {
            notifyObjectWillChange = { [weak instance] in
                instance?.objectWillChange.send()
            }
        }
        lock.unlock()
    }

    private func applyAssignedValue(_ value: Value) {
        lock.lock()
        storage = value
        let notify = notifyObjectWillChange
        lock.unlock()
        notify?()
    }

    private func storeAssignment(_ token: AnyCancellable) {
        lock.lock()
        assignmentCancellable?.cancel()
        assignmentCancellable = token
        lock.unlock()
    }

    public static subscript<EnclosingSelf: ObservableObject>(
        _enclosingInstance instance: EnclosingSelf,
        wrapped wrappedKeyPath: ReferenceWritableKeyPath<EnclosingSelf, Value>,
        storage storageKeyPath: ReferenceWritableKeyPath<EnclosingSelf, Published<Value>>
    ) -> Value {
        get {
            let box = instance[keyPath: storageKeyPath]
            box.attachOwner(instance)
            return box.storage
        }
        set {
            let box = instance[keyPath: storageKeyPath]
            box.attachOwner(instance)
            box.storage = newValue
            instance.objectWillChange.send()
            box.subject.send(newValue)
        }
    }

    public static subscript<EnclosingSelf: ObservableObject>(
        _enclosingInstance instance: EnclosingSelf,
        projected projectedKeyPath: ReferenceWritableKeyPath<EnclosingSelf, Publisher>,
        storage storageKeyPath: ReferenceWritableKeyPath<EnclosingSelf, Published<Value>>
    ) -> Publisher {
        get {
            let box = instance[keyPath: storageKeyPath]
            box.attachOwner(instance)
            return Publisher(
                subject: box.subject,
                onAssign: { [weak box] value in
                    box?.applyAssignedValue(value)
                },
                retainAssignment: { [weak box] token in
                    box?.storeAssignment(token)
                }
            )
        }
        set {
            _ = newValue
        }
    }

    @available(*, unavailable, message: "@Published can only be applied to properties of ObservableObject classes.")
    public var wrappedValue: Value {
        get { storage }
        set { storage = newValue }
    }

    public var projectedValue: Publisher {
        get {
            Publisher(
                subject: subject,
                onAssign: { [weak self] value in
                    self?.applyAssignedValue(value)
                },
                retainAssignment: { [weak self] token in
                    self?.storeAssignment(token)
                }
            )
        }
        set {
            _ = newValue
        }
    }
}
