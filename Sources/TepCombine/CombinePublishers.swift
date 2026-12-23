import Foundation
#if canImport(Dispatch)
import Dispatch
#endif

// Pure-Swift, zero-dependency, Swift 6 concurrency-safe Combine implementation for TepCore
// and the non-Apple `Combine` shim (`strata-7f4.15`).
//
// Unifies directly with TepCore's `ObservableObject`, `ObservableObjectPublisher`, and `@Published`
// so apps never hit a two-protocol split across Linux, Windows, and Android.

// MARK: - Cancellable & AnyCancellable

public protocol Cancellable {
    func cancel()
}

public final class AnyCancellable: Cancellable, Hashable, @unchecked Sendable {
    private let lock = NSLock()
    private var cancelClosure: (() -> Void)?

    public init(_ cancel: @escaping () -> Void) {
        self.cancelClosure = cancel
    }

    public init<C: Cancellable>(_ cancellable: C) {
        self.cancelClosure = { cancellable.cancel() }
    }

    deinit {
        cancel()
    }

    public func cancel() {
        lock.lock()
        let action = cancelClosure
        cancelClosure = nil
        lock.unlock()
        action?()
    }

    public static func == (lhs: AnyCancellable, rhs: AnyCancellable) -> Bool {
        ObjectIdentifier(lhs) == ObjectIdentifier(rhs)
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(ObjectIdentifier(self))
    }

    public func store(in set: inout Set<AnyCancellable>) {
        set.insert(self)
    }

    public func store<C: RangeReplaceableCollection>(in collection: inout C) where C.Element == AnyCancellable {
        collection.append(self)
    }
}

public extension Cancellable {
    func store(in set: inout Set<AnyCancellable>) {
        AnyCancellable(self).store(in: &set)
    }

    func store<C: RangeReplaceableCollection>(in collection: inout C) where C.Element == AnyCancellable {
        AnyCancellable(self).store(in: &collection)
    }
}

// MARK: - Subscribers & Subscriptions

public enum Subscribers {
    public enum Completion<Failure: Error> {
        case finished
        case failure(Failure)
    }

    public struct Demand: Equatable, Comparable, Hashable, Sendable {
        private let rawValue: Int? // nil == .unlimited

        private init(rawValue: Int?) {
            self.rawValue = rawValue
        }

        public static let unlimited = Demand(rawValue: nil)
        public static let none = Demand(rawValue: 0)

        public static func max(_ value: Int) -> Demand {
            precondition(value >= 0, "Subscribers.Demand.max cannot be negative")
            return Demand(rawValue: value)
        }

        public var max: Int? { rawValue }

        public static func < (lhs: Demand, rhs: Demand) -> Bool {
            switch (lhs.rawValue, rhs.rawValue) {
            case (nil, _): return false
            case (.some, nil): return true
            case let (l?, r?): return l < r
            }
        }

        public static func + (lhs: Demand, rhs: Demand) -> Demand {
            switch (lhs.rawValue, rhs.rawValue) {
            case (nil, _), (_, nil): return .unlimited
            case let (l?, r?):
                let (sum, overflow) = l.addingReportingOverflow(r)
                return overflow ? .unlimited : .max(sum)
            }
        }

        public static func += (lhs: inout Demand, rhs: Demand) {
            lhs = lhs + rhs
        }

        public static func - (lhs: Demand, rhs: Demand) -> Demand {
            switch (lhs.rawValue, rhs.rawValue) {
            case (nil, _): return .unlimited
            case (.some, nil): return .none
            case let (l?, r?): return .max(Swift.max(0, l - r))
            }
        }

        public static func -= (lhs: inout Demand, rhs: Demand) {
            lhs = lhs - rhs
        }

        public static func + (lhs: Demand, rhs: Int) -> Demand {
            guard let l = lhs.rawValue else { return .unlimited }
            return .max(Swift.max(0, l + rhs))
        }

        public static func - (lhs: Demand, rhs: Int) -> Demand {
            guard let l = lhs.rawValue else { return .unlimited }
            return .max(Swift.max(0, l - rhs))
        }
    }

    public final class Sink<Input, Failure: Error>: Subscriber, Cancellable, @unchecked Sendable {
        private let lock = NSLock()
        private var receiveCompletionClosure: ((Subscribers.Completion<Failure>) -> Void)?
        private var receiveValueClosure: ((Input) -> Void)?
        private var subscription: (any Subscription)?

        public init(
            receiveCompletion: @escaping (Subscribers.Completion<Failure>) -> Void,
            receiveValue: @escaping (Input) -> Void
        ) {
            self.receiveCompletionClosure = receiveCompletion
            self.receiveValueClosure = receiveValue
        }

        public func receive(subscription: any Subscription) {
            lock.lock()
            if self.subscription != nil || receiveValueClosure == nil {
                lock.unlock()
                subscription.cancel()
                return
            }
            self.subscription = subscription
            lock.unlock()
            subscription.request(.unlimited)
        }

        public func receive(_ input: Input) -> Subscribers.Demand {
            lock.lock()
            let handler = receiveValueClosure
            lock.unlock()
            handler?(input)
            return .none
        }

        public func receive(completion: Subscribers.Completion<Failure>) {
            lock.lock()
            let handler = receiveCompletionClosure
            receiveCompletionClosure = nil
            receiveValueClosure = nil
            subscription = nil
            lock.unlock()
            handler?(completion)
        }

        public func cancel() {
            lock.lock()
            let sub = subscription
            subscription = nil
            receiveCompletionClosure = nil
            receiveValueClosure = nil
            lock.unlock()
            sub?.cancel()
        }
    }

    public final class Assign<Root, Input>: Subscriber, Cancellable, @unchecked Sendable {
        public typealias Failure = Never

        private let lock = NSLock()
        private var object: Root?
        private let keyPath: ReferenceWritableKeyPath<Root, Input>
        private var subscription: (any Subscription)?

        public init(object: Root, keyPath: ReferenceWritableKeyPath<Root, Input>) {
            self.object = object
            self.keyPath = keyPath
        }

        public func receive(subscription: any Subscription) {
            lock.lock()
            if self.subscription != nil || object == nil {
                lock.unlock()
                subscription.cancel()
                return
            }
            self.subscription = subscription
            lock.unlock()
            subscription.request(.unlimited)
        }

        public func receive(_ input: Input) -> Subscribers.Demand {
            lock.lock()
            let target = object
            lock.unlock()
            if let target {
                target[keyPath: keyPath] = input
            }
            return .none
        }

        public func receive(completion: Subscribers.Completion<Never>) {
            cancel()
        }

        public func cancel() {
            lock.lock()
            let sub = subscription
            subscription = nil
            object = nil
            lock.unlock()
            sub?.cancel()
        }
    }
}

extension Subscribers.Completion: Equatable where Failure: Equatable {
    public static func == (lhs: Self, rhs: Self) -> Bool {
        switch (lhs, rhs) {
        case (.finished, .finished): return true
        case let (.failure(l), .failure(r)): return l == r
        default: return false
        }
    }
}

extension Subscribers.Completion: Sendable where Failure: Sendable {}

public protocol Subscription: Cancellable {
    func request(_ demand: Subscribers.Demand)
}

public enum Subscriptions {
    private final class EmptySubscription: Subscription, @unchecked Sendable {
        func request(_ demand: Subscribers.Demand) {}
        func cancel() {}
    }

    public static var empty: any Subscription {
        EmptySubscription()
    }
}

internal final class ClosureSubscription: Subscription, @unchecked Sendable {
    private let lock = NSLock()
    private var onRequest: ((Subscribers.Demand) -> Void)?
    private var onCancel: (() -> Void)?

    init(
        onRequest: @escaping (Subscribers.Demand) -> Void = { _ in },
        onCancel: @escaping () -> Void = {}
    ) {
        self.onRequest = onRequest
        self.onCancel = onCancel
    }

    func request(_ demand: Subscribers.Demand) {
        lock.lock()
        let fn = onRequest
        lock.unlock()
        fn?(demand)
    }

    func cancel() {
        lock.lock()
        let fn = onCancel
        onCancel = nil
        onRequest = nil
        lock.unlock()
        fn?()
    }
}

// MARK: - Core Subscriber, Publisher, Subject, ConnectablePublisher

public protocol Subscriber<Input, Failure>: AnyObject {
    associatedtype Input
    associatedtype Failure: Error
    func receive(subscription: any Subscription)
    func receive(_ input: Input) -> Subscribers.Demand
    func receive(completion: Subscribers.Completion<Failure>)
}

public protocol Publisher<Output, Failure> {
    associatedtype Output
    associatedtype Failure: Error
    func receive<S: Subscriber>(subscriber: S) where S.Input == Output, S.Failure == Failure
}

public extension Publisher {
    func subscribe<S: Subscriber>(_ subscriber: S) where S.Input == Output, S.Failure == Failure {
        receive(subscriber: subscriber)
    }

    func subscribe<S: Subject>(_ subject: S) -> AnyCancellable where S.Output == Output, S.Failure == Failure {
        let sink = Subscribers.Sink<Output, Failure>(
            receiveCompletion: { subject.send(completion: $0) },
            receiveValue: { subject.send($0) }
        )
        receive(subscriber: sink)
        return AnyCancellable(sink)
    }
}

public protocol Subject<Output, Failure>: AnyObject, Publisher {
    func send(_ value: Output)
    func send(completion: Subscribers.Completion<Failure>)
    func send(subscription: any Subscription)
}

public extension Subject where Output == Void {
    func send() {
        send(())
    }
}

public protocol ConnectablePublisher<Output, Failure>: Publisher {
    func connect() -> any Cancellable
}

public extension ConnectablePublisher {
    func autoconnect() -> Publishers.Autoconnect<Self> {
        Publishers.Autoconnect(upstream: self)
    }
}

// MARK: - Type-Erased Subscriber & AnyPublisher

public final class AnySubscriber<Input, Failure: Error>: Subscriber, @unchecked Sendable {
    private let _receiveSubscription: (any Subscription) -> Void
    private let _receiveValue: (Input) -> Subscribers.Demand
    private let _receiveCompletion: (Subscribers.Completion<Failure>) -> Void

    public init<S: Subscriber>(_ subscriber: S) where S.Input == Input, S.Failure == Failure {
        self._receiveSubscription = { subscriber.receive(subscription: $0) }
        self._receiveValue = { subscriber.receive($0) }
        self._receiveCompletion = { subscriber.receive(completion: $0) }
    }

    public init(
        receiveSubscription: ((any Subscription) -> Void)? = nil,
        receiveValue: ((Input) -> Subscribers.Demand)? = nil,
        receiveCompletion: ((Subscribers.Completion<Failure>) -> Void)? = nil
    ) {
        self._receiveSubscription = receiveSubscription ?? { $0.request(.unlimited) }
        self._receiveValue = receiveValue ?? { _ in .none }
        self._receiveCompletion = receiveCompletion ?? { _ in }
    }

    public func receive(subscription: any Subscription) {
        _receiveSubscription(subscription)
    }

    public func receive(_ input: Input) -> Subscribers.Demand {
        _receiveValue(input)
    }

    public func receive(completion: Subscribers.Completion<Failure>) {
        _receiveCompletion(completion)
    }
}

public struct AnyPublisher<Output, Failure: Error>: Publisher, @unchecked Sendable {
    private let _subscribe: (AnySubscriber<Output, Failure>) -> Void

    public init<P: Publisher>(_ publisher: P) where P.Output == Output, P.Failure == Failure {
        self._subscribe = { subscriber in
            publisher.receive(subscriber: subscriber)
        }
    }

    public func receive<S: Subscriber>(subscriber: S) where S.Input == Output, S.Failure == Failure {
        _subscribe(AnySubscriber(subscriber))
    }
}

public extension Publisher {
    func eraseToAnyPublisher() -> AnyPublisher<Output, Failure> {
        AnyPublisher(self)
    }
}

// MARK: - Subjects

public final class PassthroughSubject<Output, Failure: Error>: Subject, @unchecked Sendable {
    private let lock = NSLock()
    private var subscribers: [UUID: AnySubscriber<Output, Failure>] = [:]
    private var completion: Subscribers.Completion<Failure>?

    public init() {}

    public func receive<S: Subscriber>(subscriber: S) where S.Input == Output, S.Failure == Failure {
        let id = UUID()
        let box = AnySubscriber(subscriber)
        lock.lock()
        if let completion {
            lock.unlock()
            subscriber.receive(subscription: Subscriptions.empty)
            subscriber.receive(completion: completion)
            return
        }
        subscribers[id] = box
        lock.unlock()

        let sub = ClosureSubscription(onCancel: { [weak self] in
            self?.removeSubscriber(id)
        })
        subscriber.receive(subscription: sub)
    }

    public func send(_ value: Output) {
        lock.lock()
        guard completion == nil else {
            lock.unlock()
            return
        }
        let targets = Array(subscribers.values)
        lock.unlock()
        for target in targets {
            _ = target.receive(value)
        }
    }

    public func send(completion: Subscribers.Completion<Failure>) {
        lock.lock()
        guard self.completion == nil else {
            lock.unlock()
            return
        }
        self.completion = completion
        let targets = Array(subscribers.values)
        subscribers.removeAll()
        lock.unlock()
        for target in targets {
            target.receive(completion: completion)
        }
    }

    public func send(subscription: any Subscription) {
        subscription.request(.unlimited)
    }

    private func removeSubscriber(_ id: UUID) {
        lock.lock()
        subscribers.removeValue(forKey: id)
        lock.unlock()
    }
}

public final class CurrentValueSubject<Output, Failure: Error>: Subject, @unchecked Sendable {
    private let lock = NSLock()
    private var _value: Output
    private var subscribers: [UUID: AnySubscriber<Output, Failure>] = [:]
    private var completion: Subscribers.Completion<Failure>?

    public var value: Output {
        get {
            lock.lock()
            defer { lock.unlock() }
            return _value
        }
        set {
            send(newValue)
        }
    }

    public init(_ value: Output) {
        self._value = value
    }

    public func receive<S: Subscriber>(subscriber: S) where S.Input == Output, S.Failure == Failure {
        let id = UUID()
        let box = AnySubscriber(subscriber)
        lock.lock()
        if let completion {
            lock.unlock()
            subscriber.receive(subscription: Subscriptions.empty)
            subscriber.receive(completion: completion)
            return
        }
        let current = _value
        subscribers[id] = box
        lock.unlock()

        var sentInitial = false
        let sub = ClosureSubscription(
            onRequest: { demand in
                guard demand > .none, !sentInitial else { return }
                sentInitial = true
                _ = box.receive(current)
            },
            onCancel: { [weak self] in
                self?.removeSubscriber(id)
            }
        )
        subscriber.receive(subscription: sub)
    }

    public func send(_ value: Output) {
        lock.lock()
        guard completion == nil else {
            lock.unlock()
            return
        }
        _value = value
        let targets = Array(subscribers.values)
        lock.unlock()
        for target in targets {
            _ = target.receive(value)
        }
    }

    public func send(completion: Subscribers.Completion<Failure>) {
        lock.lock()
        guard self.completion == nil else {
            lock.unlock()
            return
        }
        self.completion = completion
        let targets = Array(subscribers.values)
        subscribers.removeAll()
        lock.unlock()
        for target in targets {
            target.receive(completion: completion)
        }
    }

    public func send(subscription: any Subscription) {
        subscription.request(.unlimited)
    }

    private func removeSubscriber(_ id: UUID) {
        lock.lock()
        subscribers.removeValue(forKey: id)
        lock.unlock()
    }
}

// MARK: - Fundamental Publishers (Just, Empty, Fail, Deferred, Future)

public struct Just<Output>: Publisher {
    public typealias Failure = Never
    public let output: Output

    public init(_ output: Output) {
        self.output = output
    }

    public func receive<S: Subscriber>(subscriber: S) where S.Input == Output, S.Failure == Never {
        var delivered = false
        let sub = ClosureSubscription(onRequest: { demand in
            guard demand > .none, !delivered else { return }
            delivered = true
            _ = subscriber.receive(output)
            subscriber.receive(completion: .finished)
        })
        subscriber.receive(subscription: sub)
    }
}

public struct Empty<Output, Failure: Error>: Publisher {
    public let completeImmediately: Bool

    public init(completeImmediately: Bool = true) {
        self.completeImmediately = completeImmediately
    }

    public init(completeImmediately: Bool = true, outputType: Output.Type, failureType: Failure.Type) {
        self.completeImmediately = completeImmediately
    }

    public func receive<S: Subscriber>(subscriber: S) where S.Input == Output, S.Failure == Failure {
        subscriber.receive(subscription: Subscriptions.empty)
        if completeImmediately {
            subscriber.receive(completion: .finished)
        }
    }
}

public struct Fail<Output, Failure: Error>: Publisher {
    public let error: Failure

    public init(error: Failure) {
        self.error = error
    }

    public init(outputType: Output.Type, failure: Failure) {
        self.error = failure
    }

    public func receive<S: Subscriber>(subscriber: S) where S.Input == Output, S.Failure == Failure {
        subscriber.receive(subscription: Subscriptions.empty)
        subscriber.receive(completion: .failure(error))
    }
}

public struct Deferred<DeferredPublisher: Publisher>: Publisher {
    public typealias Output = DeferredPublisher.Output
    public typealias Failure = DeferredPublisher.Failure

    public let createPublisher: () -> DeferredPublisher

    public init(createPublisher: @escaping () -> DeferredPublisher) {
        self.createPublisher = createPublisher
    }

    public func receive<S: Subscriber>(subscriber: S) where S.Input == Output, S.Failure == Failure {
        createPublisher().receive(subscriber: subscriber)
    }
}

public final class Future<Output, Failure: Error>: Publisher, @unchecked Sendable {
    public typealias Promise = (Result<Output, Failure>) -> Void

    private let lock = NSLock()
    private var result: Result<Output, Failure>?
    private var waiting: [UUID: AnySubscriber<Output, Failure>] = [:]

    public init(_ attemptToFulfill: @escaping (@escaping Promise) -> Void) {
        attemptToFulfill { [weak self] outcome in
            self?.fulfill(outcome)
        }
    }

    private func fulfill(_ outcome: Result<Output, Failure>) {
        lock.lock()
        guard result == nil else {
            lock.unlock()
            return
        }
        result = outcome
        let targets = Array(waiting.values)
        waiting.removeAll()
        lock.unlock()

        for target in targets {
            deliver(outcome, to: target)
        }
    }

    private func deliver(_ outcome: Result<Output, Failure>, to subscriber: AnySubscriber<Output, Failure>) {
        switch outcome {
        case .success(let value):
            _ = subscriber.receive(value)
            subscriber.receive(completion: .finished)
        case .failure(let error):
            subscriber.receive(completion: .failure(error))
        }
    }

    public func receive<S: Subscriber>(subscriber: S) where S.Input == Output, S.Failure == Failure {
        let id = UUID()
        let box = AnySubscriber(subscriber)
        lock.lock()
        if let outcome = result {
            lock.unlock()
            var delivered = false
            let sub = ClosureSubscription(onRequest: { [weak self] demand in
                guard demand > .none, !delivered else { return }
                delivered = true
                self?.deliver(outcome, to: box)
            })
            subscriber.receive(subscription: sub)
            return
        }
        waiting[id] = box
        lock.unlock()

        let sub = ClosureSubscription(onCancel: { [weak self] in
            self?.lock.lock()
            self?.waiting.removeValue(forKey: id)
            self?.lock.unlock()
        })
        subscriber.receive(subscription: sub)
    }
}

// MARK: - Schedulers

public protocol SchedulerTimeIntervalConvertible {
    static func seconds(_ s: Int) -> Self
    static func seconds(_ s: Double) -> Self
    static func milliseconds(_ ms: Int) -> Self
    static func microseconds(_ us: Int) -> Self
    static func nanoseconds(_ ns: Int) -> Self
}

public struct TepSchedulerStride: SchedulerTimeIntervalConvertible, ExpressibleByFloatLiteral, SignedNumeric, Comparable, Hashable, Sendable {
    public typealias IntegerLiteralType = Int64
    public typealias Magnitude = UInt64

    public var nanoseconds: Int64

    public init(nanoseconds: Int64) {
        self.nanoseconds = nanoseconds
    }

    /// Plain numbers are seconds, as in Combine: `.debounce(for: 1, scheduler: RunLoop.main)`.
    public init(integerLiteral value: Int64) {
        self.nanoseconds = value * 1_000_000_000
    }

    public init(floatLiteral value: Double) {
        self = .seconds(value)
    }

    public init?<T: BinaryInteger>(exactly source: T) {
        guard let v = Int64(exactly: source) else { return nil }
        self.nanoseconds = v
    }

    public var magnitude: UInt64 {
        nanoseconds.magnitude
    }

    public var timeInterval: TimeInterval {
        Double(nanoseconds) / 1_000_000_000.0
    }

    public static func seconds(_ s: Int) -> Self {
        Self(nanoseconds: Int64(s) * 1_000_000_000)
    }

    public static func seconds(_ s: Double) -> Self {
        Self(nanoseconds: Int64((s * 1_000_000_000.0).rounded()))
    }

    public static func milliseconds(_ ms: Int) -> Self {
        Self(nanoseconds: Int64(ms) * 1_000_000)
    }

    public static func microseconds(_ us: Int) -> Self {
        Self(nanoseconds: Int64(us) * 1_000)
    }

    public static func nanoseconds(_ ns: Int) -> Self {
        Self(nanoseconds: Int64(ns))
    }

    public static func < (lhs: Self, rhs: Self) -> Bool {
        lhs.nanoseconds < rhs.nanoseconds
    }

    public static func + (lhs: Self, rhs: Self) -> Self {
        Self(nanoseconds: lhs.nanoseconds &+ rhs.nanoseconds)
    }

    public static func - (lhs: Self, rhs: Self) -> Self {
        Self(nanoseconds: lhs.nanoseconds &- rhs.nanoseconds)
    }

    public static func * (lhs: Self, rhs: Self) -> Self {
        Self(nanoseconds: lhs.nanoseconds &* rhs.nanoseconds)
    }

    public static func *= (lhs: inout Self, rhs: Self) {
        lhs = lhs * rhs
    }
}

public struct TepSchedulerTimeType: Strideable, Hashable, Sendable {
    public typealias Stride = TepSchedulerStride
    public let date: Date

    public init(_ date: Date = Date()) {
        self.date = date
    }

    public func distance(to other: Self) -> TepSchedulerStride {
        .seconds(other.date.timeIntervalSince(date))
    }

    public func advanced(by n: TepSchedulerStride) -> Self {
        Self(date.addingTimeInterval(n.timeInterval))
    }
}

public protocol Scheduler {
    associatedtype SchedulerTimeType: Strideable where SchedulerTimeType.Stride: SchedulerTimeIntervalConvertible
    associatedtype SchedulerOptions

    var now: SchedulerTimeType { get }
    var minimumTolerance: SchedulerTimeType.Stride { get }

    func schedule(options: SchedulerOptions?, _ action: @escaping () -> Void)
    func schedule(
        after date: SchedulerTimeType,
        tolerance: SchedulerTimeType.Stride,
        options: SchedulerOptions?,
        _ action: @escaping () -> Void
    )
    func schedule(
        after date: SchedulerTimeType,
        interval: SchedulerTimeType.Stride,
        tolerance: SchedulerTimeType.Stride,
        options: SchedulerOptions?,
        _ action: @escaping () -> Void
    ) -> any Cancellable
}

public extension Scheduler {
    func schedule(_ action: @escaping () -> Void) {
        schedule(options: nil, action)
    }

    func schedule(after date: SchedulerTimeType, _ action: @escaping () -> Void) {
        schedule(after: date, tolerance: minimumTolerance, options: nil, action)
    }

    func schedule(
        after date: SchedulerTimeType,
        interval: SchedulerTimeType.Stride,
        _ action: @escaping () -> Void
    ) -> any Cancellable {
        schedule(after: date, interval: interval, tolerance: minimumTolerance, options: nil, action)
    }

    /// Schedules a one-shot delayed action that can be cancelled cleanly (used by `.debounce` / `.delay`).
    internal func scheduleCancellable(
        after date: SchedulerTimeType,
        tolerance: SchedulerTimeType.Stride,
        options: SchedulerOptions?,
        _ action: @escaping () -> Void
    ) -> any Cancellable {
        let cancelled = LockedBox(false)
        schedule(after: date, tolerance: tolerance, options: options) {
            guard !cancelled.get() else { return }
            action()
        }
        return AnyCancellable {
            cancelled.set(true)
        }
    }
}

private final class LockedBox<T>: @unchecked Sendable {
    private let lock = NSLock()
    private var value: T

    init(_ value: T) {
        self.value = value
    }

    func get() -> T {
        lock.lock()
        defer { lock.unlock() }
        return value
    }

    func set(_ newValue: T) {
        lock.lock()
        value = newValue
        lock.unlock()
    }

    func withLock<R>(_ body: (inout T) -> R) -> R {
        lock.lock()
        defer { lock.unlock() }
        return body(&value)
    }
}

private final class UncheckedActionBox: @unchecked Sendable {
    let action: () -> Void
    init(_ action: @escaping () -> Void) {
        self.action = action
    }
}

/// Schedules work onto `@MainActor` via Swift Concurrency so delayed/repeating Combine pipelines
/// (`debounce`, `throttle`, `Timer.publish`, `receive(on: DispatchQueue.main)`) run reliably in both
/// live GUI event loops (WinUI/GTK4/Android) and headless `swift test` runners on all OSes.
@discardableResult
private func launchMainActorTask(
    delayNanoseconds: UInt64,
    intervalNanoseconds: UInt64? = nil,
    action: @escaping () -> Void
) -> Task<Void, Never> {
    let box = UncheckedActionBox(action)
    return Task {
        if delayNanoseconds > 0 {
            try? await Task.sleep(nanoseconds: delayNanoseconds)
        }
        guard !Task.isCancelled else { return }
        await MainActor.run {
            box.action()
        }
        if let interval = intervalNanoseconds, interval > 0 {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: interval)
                guard !Task.isCancelled else { break }
                await MainActor.run {
                    box.action()
                }
            }
        }
    }
}

private func scheduleMainActorTask(
    delayNanoseconds: UInt64,
    intervalNanoseconds: UInt64? = nil,
    action: @escaping () -> Void
) -> AnyCancellable {
    let task = launchMainActorTask(
        delayNanoseconds: delayNanoseconds,
        intervalNanoseconds: intervalNanoseconds,
        action: action
    )
    return AnyCancellable {
        task.cancel()
    }
}

#if !(os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS))
#if canImport(Dispatch)
extension DispatchQueue: Scheduler {
    public typealias SchedulerTimeType = TepSchedulerTimeType
    public typealias SchedulerOptions = Never

    public var now: TepSchedulerTimeType { TepSchedulerTimeType() }
    public var minimumTolerance: TepSchedulerStride { .nanoseconds(0) }

    public func schedule(options: Never?, _ action: @escaping () -> Void) {
        if self === DispatchQueue.main {
            launchMainActorTask(delayNanoseconds: 0, action: action)
        } else {
            let box = UncheckedActionBox(action)
            self.async {
                box.action()
            }
        }
    }

    public func schedule(
        after date: TepSchedulerTimeType,
        tolerance: TepSchedulerStride,
        options: Never?,
        _ action: @escaping () -> Void
    ) {
        let delaySec = max(0, date.date.timeIntervalSinceNow)
        let delayNs = UInt64((delaySec * 1_000_000_000.0).rounded())
        if self === DispatchQueue.main {
            launchMainActorTask(delayNanoseconds: delayNs, action: action)
        } else {
            let box = UncheckedActionBox(action)
            self.asyncAfter(deadline: .now() + delaySec) {
                box.action()
            }
        }
    }

    public func schedule(
        after date: TepSchedulerTimeType,
        interval: TepSchedulerStride,
        tolerance: TepSchedulerStride,
        options: Never?,
        _ action: @escaping () -> Void
    ) -> any Cancellable {
        let delaySec = max(0, date.date.timeIntervalSinceNow)
        let delayNs = UInt64((delaySec * 1_000_000_000.0).rounded())
        let intervalNs = UInt64(max(1, interval.nanoseconds))
        if self === DispatchQueue.main {
            return scheduleMainActorTask(
                delayNanoseconds: delayNs,
                intervalNanoseconds: intervalNs,
                action: action
            )
        }
        let box = UncheckedActionBox(action)
        let queue = self
        let task = Task {
            if delayNs > 0 {
                try? await Task.sleep(nanoseconds: delayNs)
            }
            while !Task.isCancelled {
                queue.async { box.action() }
                try? await Task.sleep(nanoseconds: intervalNs)
            }
        }
        return AnyCancellable { task.cancel() }
    }
}
#endif

extension RunLoop: Scheduler {
    public typealias SchedulerTimeType = TepSchedulerTimeType
    public typealias SchedulerOptions = Never

    public var now: TepSchedulerTimeType { TepSchedulerTimeType() }
    public var minimumTolerance: TepSchedulerStride { .nanoseconds(0) }

    public func schedule(options: Never?, _ action: @escaping () -> Void) {
        launchMainActorTask(delayNanoseconds: 0, action: action)
    }

    public func schedule(
        after date: TepSchedulerTimeType,
        tolerance: TepSchedulerStride,
        options: Never?,
        _ action: @escaping () -> Void
    ) {
        let delaySec = max(0, date.date.timeIntervalSinceNow)
        let delayNs = UInt64((delaySec * 1_000_000_000.0).rounded())
        launchMainActorTask(delayNanoseconds: delayNs, action: action)
    }

    public func schedule(
        after date: TepSchedulerTimeType,
        interval: TepSchedulerStride,
        tolerance: TepSchedulerStride,
        options: Never?,
        _ action: @escaping () -> Void
    ) -> any Cancellable {
        let delaySec = max(0, date.date.timeIntervalSinceNow)
        let delayNs = UInt64((delaySec * 1_000_000_000.0).rounded())
        let intervalNs = UInt64(max(1, interval.nanoseconds))
        return scheduleMainActorTask(
            delayNanoseconds: delayNs,
            intervalNanoseconds: intervalNs,
            action: action
        )
    }
}
#endif

/// Cross-platform MainActor-backed scheduler that executes identically on macOS, Linux, Windows,
/// and Android (used directly by `TepTimerPublisher` and available in tests on all hosts).
public struct TepMainScheduler: Scheduler, Sendable {
    public typealias SchedulerTimeType = TepSchedulerTimeType
    public typealias SchedulerOptions = Never

    public static let shared = TepMainScheduler()

    public var now: TepSchedulerTimeType { TepSchedulerTimeType() }
    public var minimumTolerance: TepSchedulerStride { .nanoseconds(0) }

    public func schedule(options: Never?, _ action: @escaping () -> Void) {
        launchMainActorTask(delayNanoseconds: 0, action: action)
    }

    public func schedule(
        after date: TepSchedulerTimeType,
        tolerance: TepSchedulerStride,
        options: Never?,
        _ action: @escaping () -> Void
    ) {
        let delaySec = max(0, date.date.timeIntervalSinceNow)
        let delayNs = UInt64((delaySec * 1_000_000_000.0).rounded())
        launchMainActorTask(delayNanoseconds: delayNs, action: action)
    }

    public func schedule(
        after date: TepSchedulerTimeType,
        interval: TepSchedulerStride,
        tolerance: TepSchedulerStride,
        options: Never?,
        _ action: @escaping () -> Void
    ) -> any Cancellable {
        let delaySec = max(0, date.date.timeIntervalSinceNow)
        let delayNs = UInt64((delaySec * 1_000_000_000.0).rounded())
        let intervalNs = UInt64(max(1, interval.nanoseconds))
        return scheduleMainActorTask(
            delayNanoseconds: delayNs,
            intervalNanoseconds: intervalNs,
            action: action
        )
    }
}

/// Immediate synchronous scheduler useful for deterministic unit tests and in-place delivery.
public struct ImmediateScheduler: Scheduler, Sendable {
    public typealias SchedulerTimeType = TepSchedulerTimeType
    public typealias SchedulerOptions = Never

    public static let shared = ImmediateScheduler()

    public var now: TepSchedulerTimeType { TepSchedulerTimeType() }
    public var minimumTolerance: TepSchedulerStride { .nanoseconds(0) }

    public func schedule(options: Never?, _ action: @escaping () -> Void) {
        action()
    }

    public func schedule(
        after date: TepSchedulerTimeType,
        tolerance: TepSchedulerStride,
        options: Never?,
        _ action: @escaping () -> Void
    ) {
        action()
    }

    public func schedule(
        after date: TepSchedulerTimeType,
        interval: TepSchedulerStride,
        tolerance: TepSchedulerStride,
        options: Never?,
        _ action: @escaping () -> Void
    ) -> any Cancellable {
        action()
        return AnyCancellable {}
    }
}

// MARK: - Publishers Namespace & Operators

public enum Publishers {
    public struct Sequence<Elements: Swift.Sequence, Failure: Error>: Publisher {
        public typealias Output = Elements.Element
        public let sequence: Elements

        public init(sequence: Elements) {
            self.sequence = sequence
        }

        public func receive<S: Subscriber>(subscriber: S) where S.Input == Output, S.Failure == Failure {
            var delivered = false
            let cancelled = LockedBox(false)
            let sub = ClosureSubscription(
                onRequest: { demand in
                    guard demand > .none, !delivered else { return }
                    delivered = true
                    for element in sequence {
                        if cancelled.get() { return }
                        _ = subscriber.receive(element)
                    }
                    if !cancelled.get() {
                        subscriber.receive(completion: .finished)
                    }
                },
                onCancel: { cancelled.set(true) }
            )
            subscriber.receive(subscription: sub)
        }
    }

    public struct Map<Upstream: Publisher, Output>: Publisher {
        public typealias Failure = Upstream.Failure
        public let upstream: Upstream
        public let transform: (Upstream.Output) -> Output

        public func receive<S: Subscriber>(subscriber: S) where S.Input == Output, S.Failure == Failure {
            let inner = AnySubscriber<Upstream.Output, Failure>(
                receiveSubscription: { subscriber.receive(subscription: $0) },
                receiveValue: { subscriber.receive(transform($0)) },
                receiveCompletion: { subscriber.receive(completion: $0) }
            )
            upstream.receive(subscriber: inner)
        }
    }

    public struct TryMap<Upstream: Publisher, Output>: Publisher {
        public typealias Failure = any Error
        public let upstream: Upstream
        public let transform: (Upstream.Output) throws -> Output

        public func receive<S: Subscriber>(subscriber: S) where S.Input == Output, S.Failure == any Error {
            let upstreamSub = LockedBox<(any Subscription)?>(nil)
            let finished = LockedBox(false)
            let inner = AnySubscriber<Upstream.Output, Upstream.Failure>(
                receiveSubscription: { sub in
                    upstreamSub.set(sub)
                    subscriber.receive(subscription: sub)
                },
                receiveValue: { value in
                    guard !finished.get() else { return .none }
                    do {
                        return subscriber.receive(try transform(value))
                    } catch {
                        finished.set(true)
                        upstreamSub.get()?.cancel()
                        subscriber.receive(completion: .failure(error))
                        return .none
                    }
                },
                receiveCompletion: { completion in
                    guard !finished.get() else { return }
                    finished.set(true)
                    switch completion {
                    case .finished:
                        subscriber.receive(completion: .finished)
                    case .failure(let err):
                        subscriber.receive(completion: .failure(err))
                    }
                }
            )
            upstream.receive(subscriber: inner)
        }
    }

    public struct CompactMap<Upstream: Publisher, Output>: Publisher {
        public typealias Failure = Upstream.Failure
        public let upstream: Upstream
        public let transform: (Upstream.Output) -> Output?

        public func receive<S: Subscriber>(subscriber: S) where S.Input == Output, S.Failure == Failure {
            let inner = AnySubscriber<Upstream.Output, Failure>(
                receiveSubscription: { subscriber.receive(subscription: $0) },
                receiveValue: { value in
                    if let mapped = transform(value) {
                        return subscriber.receive(mapped)
                    }
                    return .none
                },
                receiveCompletion: { subscriber.receive(completion: $0) }
            )
            upstream.receive(subscriber: inner)
        }
    }

    public struct Filter<Upstream: Publisher>: Publisher {
        public typealias Output = Upstream.Output
        public typealias Failure = Upstream.Failure
        public let upstream: Upstream
        public let isIncluded: (Output) -> Bool

        public func receive<S: Subscriber>(subscriber: S) where S.Input == Output, S.Failure == Failure {
            let inner = AnySubscriber<Output, Failure>(
                receiveSubscription: { subscriber.receive(subscription: $0) },
                receiveValue: { value in
                    isIncluded(value) ? subscriber.receive(value) : .none
                },
                receiveCompletion: { subscriber.receive(completion: $0) }
            )
            upstream.receive(subscriber: inner)
        }
    }

    public struct RemoveDuplicates<Upstream: Publisher>: Publisher {
        public typealias Output = Upstream.Output
        public typealias Failure = Upstream.Failure
        public let upstream: Upstream
        public let predicate: (Output, Output) -> Bool

        public func receive<S: Subscriber>(subscriber: S) where S.Input == Output, S.Failure == Failure {
            let last = LockedBox<Output?>(nil)
            let inner = AnySubscriber<Output, Failure>(
                receiveSubscription: { subscriber.receive(subscription: $0) },
                receiveValue: { value in
                    let shouldEmit = last.withLock { prev -> Bool in
                        if let prev, predicate(prev, value) {
                            return false
                        }
                        prev = value
                        return true
                    }
                    return shouldEmit ? subscriber.receive(value) : .none
                },
                receiveCompletion: { subscriber.receive(completion: $0) }
            )
            upstream.receive(subscriber: inner)
        }
    }

    public struct Drop<Upstream: Publisher>: Publisher {
        public typealias Output = Upstream.Output
        public typealias Failure = Upstream.Failure
        public let upstream: Upstream
        public let count: Int

        public func receive<S: Subscriber>(subscriber: S) where S.Input == Output, S.Failure == Failure {
            let remaining = LockedBox(Swift.max(0, count))
            let inner = AnySubscriber<Output, Failure>(
                receiveSubscription: { subscriber.receive(subscription: $0) },
                receiveValue: { value in
                    let emit = remaining.withLock { rem -> Bool in
                        if rem > 0 {
                            rem -= 1
                            return false
                        }
                        return true
                    }
                    return emit ? subscriber.receive(value) : .none
                },
                receiveCompletion: { subscriber.receive(completion: $0) }
            )
            upstream.receive(subscriber: inner)
        }
    }

    public struct OutputPrefix<Upstream: Publisher>: Publisher {
        public typealias Output = Upstream.Output
        public typealias Failure = Upstream.Failure
        public let upstream: Upstream
        public let maxLength: Int

        public func receive<S: Subscriber>(subscriber: S) where S.Input == Output, S.Failure == Failure {
            if maxLength <= 0 {
                subscriber.receive(subscription: Subscriptions.empty)
                subscriber.receive(completion: .finished)
                return
            }
            let remaining = LockedBox(maxLength)
            let upstreamSub = LockedBox<(any Subscription)?>(nil)
            let inner = AnySubscriber<Output, Failure>(
                receiveSubscription: { sub in
                    upstreamSub.set(sub)
                    subscriber.receive(subscription: sub)
                },
                receiveValue: { value in
                    let state = remaining.withLock { rem -> (emit: Bool, finish: Bool) in
                        guard rem > 0 else { return (false, false) }
                        rem -= 1
                        return (true, rem == 0)
                    }
                    if state.emit {
                        _ = subscriber.receive(value)
                    }
                    if state.finish {
                        upstreamSub.get()?.cancel()
                        subscriber.receive(completion: .finished)
                    }
                    return .none
                },
                receiveCompletion: { completion in
                    if remaining.get() > 0 {
                        subscriber.receive(completion: completion)
                    }
                }
            )
            upstream.receive(subscriber: inner)
        }
    }

    public struct Scan<Upstream: Publisher, Output>: Publisher {
        public typealias Failure = Upstream.Failure
        public let upstream: Upstream
        public let initialResult: Output
        public let nextPartialResult: (Output, Upstream.Output) -> Output

        public func receive<S: Subscriber>(subscriber: S) where S.Input == Output, S.Failure == Failure {
            let acc = LockedBox(initialResult)
            let inner = AnySubscriber<Upstream.Output, Failure>(
                receiveSubscription: { subscriber.receive(subscription: $0) },
                receiveValue: { value in
                    let next = acc.withLock { current -> Output in
                        current = nextPartialResult(current, value)
                        return current
                    }
                    return subscriber.receive(next)
                },
                receiveCompletion: { subscriber.receive(completion: $0) }
            )
            upstream.receive(subscriber: inner)
        }
    }

    public struct FlatMap<NewPublisher: Publisher, Upstream: Publisher>: Publisher where NewPublisher.Failure == Upstream.Failure {
        public typealias Output = NewPublisher.Output
        public typealias Failure = Upstream.Failure
        public let upstream: Upstream
        public let transform: (Upstream.Output) -> NewPublisher

        public func receive<S: Subscriber>(subscriber: S) where S.Input == Output, S.Failure == Failure {
            let lock = NSLock()
            var upstreamSub: (any Subscription)?
            var childSubs: [UUID: any Subscription] = [:]
            var upstreamFinished = false
            var terminated = false

            let downstreamSub = ClosureSubscription(
                onRequest: { demand in
                    lock.lock()
                    let sub = upstreamSub
                    lock.unlock()
                    sub?.request(demand)
                },
                onCancel: {
                    lock.lock()
                    terminated = true
                    let uSub = upstreamSub
                    let cSubs = Array(childSubs.values)
                    upstreamSub = nil
                    childSubs.removeAll()
                    lock.unlock()
                    uSub?.cancel()
                    cSubs.forEach { $0.cancel() }
                }
            )

            let inner = AnySubscriber<Upstream.Output, Failure>(
                receiveSubscription: { sub in
                    lock.lock()
                    upstreamSub = sub
                    lock.unlock()
                    subscriber.receive(subscription: downstreamSub)
                },
                receiveValue: { value in
                    let childID = UUID()
                    let childPub = transform(value)
                    let childSubscriber = AnySubscriber<Output, Failure>(
                        receiveSubscription: { sub in
                            lock.lock()
                            if terminated {
                                lock.unlock()
                                sub.cancel()
                                return
                            }
                            childSubs[childID] = sub
                            lock.unlock()
                            sub.request(.unlimited)
                        },
                        receiveValue: { childValue in
                            lock.lock()
                            let isDead = terminated
                            lock.unlock()
                            guard !isDead else { return .none }
                            return subscriber.receive(childValue)
                        },
                        receiveCompletion: { completion in
                            lock.lock()
                            childSubs.removeValue(forKey: childID)
                            if terminated {
                                lock.unlock()
                                return
                            }
                            switch completion {
                            case .failure(let err):
                                terminated = true
                                let uSub = upstreamSub
                                let rest = Array(childSubs.values)
                                upstreamSub = nil
                                childSubs.removeAll()
                                lock.unlock()
                                uSub?.cancel()
                                rest.forEach { $0.cancel() }
                                subscriber.receive(completion: .failure(err))
                            case .finished:
                                let shouldFinish = upstreamFinished && childSubs.isEmpty
                                if shouldFinish { terminated = true }
                                lock.unlock()
                                if shouldFinish {
                                    subscriber.receive(completion: .finished)
                                }
                            }
                        }
                    )
                    childPub.receive(subscriber: childSubscriber)
                    return .none
                },
                receiveCompletion: { completion in
                    lock.lock()
                    if terminated {
                        lock.unlock()
                        return
                    }
                    switch completion {
                    case .failure(let err):
                        terminated = true
                        let rest = Array(childSubs.values)
                        childSubs.removeAll()
                        lock.unlock()
                        rest.forEach { $0.cancel() }
                        subscriber.receive(completion: .failure(err))
                    case .finished:
                        upstreamFinished = true
                        let shouldFinish = childSubs.isEmpty
                        if shouldFinish { terminated = true }
                        lock.unlock()
                        if shouldFinish {
                            subscriber.receive(completion: .finished)
                        }
                    }
                }
            )
            upstream.receive(subscriber: inner)
        }
    }

    public struct Debounce<Upstream: Publisher, Context: Scheduler>: Publisher {
        public typealias Output = Upstream.Output
        public typealias Failure = Upstream.Failure

        public let upstream: Upstream
        public let dueTime: Context.SchedulerTimeType.Stride
        public let scheduler: Context
        public let options: Context.SchedulerOptions?

        public func receive<S: Subscriber>(subscriber: S) where S.Input == Output, S.Failure == Failure {
            let lock = NSLock()
            var latestValue: Output?
            var generation: UInt64 = 0
            var pendingTimer: (any Cancellable)?
            var upstreamSub: (any Subscription)?
            var cancelled = false

            let downstreamSub = ClosureSubscription(
                onRequest: { demand in
                    lock.lock()
                    let sub = upstreamSub
                    lock.unlock()
                    sub?.request(demand)
                },
                onCancel: {
                    lock.lock()
                    cancelled = true
                    let sub = upstreamSub
                    let timer = pendingTimer
                    upstreamSub = nil
                    pendingTimer = nil
                    latestValue = nil
                    lock.unlock()
                    timer?.cancel()
                    sub?.cancel()
                }
            )

            let inner = AnySubscriber<Output, Failure>(
                receiveSubscription: { sub in
                    lock.lock()
                    upstreamSub = sub
                    lock.unlock()
                    subscriber.receive(subscription: downstreamSub)
                },
                receiveValue: { value in
                    lock.lock()
                    guard !cancelled else {
                        lock.unlock()
                        return .none
                    }
                    generation &+= 1
                    let expectedGen = generation
                    latestValue = value
                    let previousTimer = pendingTimer
                    let fireAt = scheduler.now.advanced(by: dueTime)
                    let timer = scheduler.scheduleCancellable(
                        after: fireAt,
                        tolerance: scheduler.minimumTolerance,
                        options: options
                    ) {
                        lock.lock()
                        guard !cancelled, generation == expectedGen, let toEmit = latestValue else {
                            lock.unlock()
                            return
                        }
                        latestValue = nil
                        pendingTimer = nil
                        lock.unlock()
                        _ = subscriber.receive(toEmit)
                    }
                    pendingTimer = timer
                    lock.unlock()
                    previousTimer?.cancel()
                    return .none
                },
                receiveCompletion: { completion in
                    lock.lock()
                    let previousTimer = pendingTimer
                    pendingTimer = nil
                    let pendingVal = latestValue
                    latestValue = nil
                    let isCancelled = cancelled
                    lock.unlock()
                    previousTimer?.cancel()
                    guard !isCancelled else { return }
                    scheduler.schedule(options: options) {
                        if case .finished = completion, let pendingVal {
                            _ = subscriber.receive(pendingVal)
                        }
                        subscriber.receive(completion: completion)
                    }
                }
            )
            upstream.receive(subscriber: inner)
        }
    }

    public struct Throttle<Upstream: Publisher, Context: Scheduler>: Publisher {
        public typealias Output = Upstream.Output
        public typealias Failure = Upstream.Failure

        public let upstream: Upstream
        public let interval: Context.SchedulerTimeType.Stride
        public let scheduler: Context
        public let latest: Bool

        public func receive<S: Subscriber>(subscriber: S) where S.Input == Output, S.Failure == Failure {
            let lock = NSLock()
            var windowOpen = true
            var buffered: Output?
            var timer: (any Cancellable)?
            var upstreamSub: (any Subscription)?
            var cancelled = false

            let downstreamSub = ClosureSubscription(
                onRequest: { demand in
                    lock.lock()
                    let sub = upstreamSub
                    lock.unlock()
                    sub?.request(demand)
                },
                onCancel: {
                    lock.lock()
                    cancelled = true
                    let sub = upstreamSub
                    let t = timer
                    upstreamSub = nil
                    timer = nil
                    buffered = nil
                    lock.unlock()
                    t?.cancel()
                    sub?.cancel()
                }
            )

            func openWindowAndStartTimer() {
                let fireAt = scheduler.now.advanced(by: interval)
                let nextTimer = scheduler.scheduleCancellable(
                    after: fireAt,
                    tolerance: scheduler.minimumTolerance,
                    options: nil
                ) {
                    lock.lock()
                    guard !cancelled else {
                        lock.unlock()
                        return
                    }
                    if let pending = buffered {
                        buffered = nil
                        openWindowAndStartTimer()
                        lock.unlock()
                        _ = subscriber.receive(pending)
                    } else {
                        windowOpen = true
                        timer = nil
                        lock.unlock()
                    }
                }
                timer = nextTimer
            }

            let inner = AnySubscriber<Output, Failure>(
                receiveSubscription: { sub in
                    lock.lock()
                    upstreamSub = sub
                    lock.unlock()
                    subscriber.receive(subscription: downstreamSub)
                },
                receiveValue: { value in
                    lock.lock()
                    guard !cancelled else {
                        lock.unlock()
                        return .none
                    }
                    if windowOpen {
                        windowOpen = false
                        openWindowAndStartTimer()
                        lock.unlock()
                        return subscriber.receive(value)
                    } else {
                        if latest || buffered == nil {
                            buffered = value
                        }
                        lock.unlock()
                        return .none
                    }
                },
                receiveCompletion: { completion in
                    lock.lock()
                    let t = timer
                    timer = nil
                    buffered = nil
                    let isCancelled = cancelled
                    lock.unlock()
                    t?.cancel()
                    if !isCancelled {
                        subscriber.receive(completion: completion)
                    }
                }
            )
            upstream.receive(subscriber: inner)
        }
    }

    public struct Delay<Upstream: Publisher, Context: Scheduler>: Publisher {
        public typealias Output = Upstream.Output
        public typealias Failure = Upstream.Failure

        public let upstream: Upstream
        public let interval: Context.SchedulerTimeType.Stride
        public let tolerance: Context.SchedulerTimeType.Stride
        public let scheduler: Context
        public let options: Context.SchedulerOptions?

        public func receive<S: Subscriber>(subscriber: S) where S.Input == Output, S.Failure == Failure {
            let cancelled = LockedBox(false)
            let upstreamSub = LockedBox<(any Subscription)?>(nil)
            let downstreamSub = ClosureSubscription(
                onRequest: { upstreamSub.get()?.request($0) },
                onCancel: {
                    cancelled.set(true)
                    upstreamSub.get()?.cancel()
                }
            )
            let inner = AnySubscriber<Output, Failure>(
                receiveSubscription: { sub in
                    upstreamSub.set(sub)
                    subscriber.receive(subscription: downstreamSub)
                },
                receiveValue: { value in
                    let fireAt = scheduler.now.advanced(by: interval)
                    scheduler.schedule(after: fireAt, tolerance: tolerance, options: options) {
                        guard !cancelled.get() else { return }
                        _ = subscriber.receive(value)
                    }
                    return .none
                },
                receiveCompletion: { completion in
                    let fireAt = scheduler.now.advanced(by: interval)
                    scheduler.schedule(after: fireAt, tolerance: tolerance, options: options) {
                        guard !cancelled.get() else { return }
                        subscriber.receive(completion: completion)
                    }
                }
            )
            upstream.receive(subscriber: inner)
        }
    }

    public struct ReceiveOn<Upstream: Publisher, Context: Scheduler>: Publisher {
        public typealias Output = Upstream.Output
        public typealias Failure = Upstream.Failure

        public let upstream: Upstream
        public let scheduler: Context
        public let options: Context.SchedulerOptions?

        public func receive<S: Subscriber>(subscriber: S) where S.Input == Output, S.Failure == Failure {
            let cancelled = LockedBox(false)
            let upstreamSub = LockedBox<(any Subscription)?>(nil)
            let downstreamSub = ClosureSubscription(
                onRequest: { upstreamSub.get()?.request($0) },
                onCancel: {
                    cancelled.set(true)
                    upstreamSub.get()?.cancel()
                }
            )
            let inner = AnySubscriber<Output, Failure>(
                receiveSubscription: { sub in
                    upstreamSub.set(sub)
                    subscriber.receive(subscription: downstreamSub)
                },
                receiveValue: { value in
                    scheduler.schedule(options: options) {
                        guard !cancelled.get() else { return }
                        _ = subscriber.receive(value)
                    }
                    return .none
                },
                receiveCompletion: { completion in
                    scheduler.schedule(options: options) {
                        guard !cancelled.get() else { return }
                        subscriber.receive(completion: completion)
                    }
                }
            )
            upstream.receive(subscriber: inner)
        }
    }

    public struct SubscribeOn<Upstream: Publisher, Context: Scheduler>: Publisher {
        public typealias Output = Upstream.Output
        public typealias Failure = Upstream.Failure

        public let upstream: Upstream
        public let scheduler: Context
        public let options: Context.SchedulerOptions?

        public func receive<S: Subscriber>(subscriber: S) where S.Input == Output, S.Failure == Failure {
            scheduler.schedule(options: options) {
                upstream.receive(subscriber: subscriber)
            }
        }
    }

    public struct CombineLatest<A: Publisher, B: Publisher>: Publisher where A.Failure == B.Failure {
        public typealias Output = (A.Output, B.Output)
        public typealias Failure = A.Failure

        public let a: A
        public let b: B

        public func receive<S: Subscriber>(subscriber: S) where S.Input == Output, S.Failure == Failure {
            let lock = NSLock()
            var latestA: A.Output?
            var latestB: B.Output?
            var finishedA = false
            var finishedB = false
            var terminated = false
            var subA: (any Subscription)?
            var subB: (any Subscription)?

            let downstreamSub = ClosureSubscription(
                onRequest: { demand in
                    lock.lock()
                    let sa = subA
                    let sb = subB
                    lock.unlock()
                    sa?.request(demand)
                    sb?.request(demand)
                },
                onCancel: {
                    lock.lock()
                    terminated = true
                    let sa = subA
                    let sb = subB
                    subA = nil
                    subB = nil
                    lock.unlock()
                    sa?.cancel()
                    sb?.cancel()
                }
            )

            subscriber.receive(subscription: downstreamSub)

            a.receive(subscriber: AnySubscriber<A.Output, Failure>(
                receiveSubscription: { sub in
                    lock.lock()
                    subA = sub
                    let dead = terminated
                    lock.unlock()
                    if dead { sub.cancel() } else { sub.request(.unlimited) }
                },
                receiveValue: { val in
                    lock.lock()
                    guard !terminated else { lock.unlock(); return .none }
                    latestA = val
                    let pair = latestB.map { (val, $0) }
                    lock.unlock()
                    if let pair { _ = subscriber.receive(pair) }
                    return .none
                },
                receiveCompletion: { completion in
                    lock.lock()
                    guard !terminated else { lock.unlock(); return }
                    switch completion {
                    case .failure(let err):
                        terminated = true
                        let sb = subB
                        lock.unlock()
                        sb?.cancel()
                        subscriber.receive(completion: .failure(err))
                    case .finished:
                        finishedA = true
                        let done = finishedA && finishedB
                        if done { terminated = true }
                        lock.unlock()
                        if done { subscriber.receive(completion: .finished) }
                    }
                }
            ))

            b.receive(subscriber: AnySubscriber<B.Output, Failure>(
                receiveSubscription: { sub in
                    lock.lock()
                    subB = sub
                    let dead = terminated
                    lock.unlock()
                    if dead { sub.cancel() } else { sub.request(.unlimited) }
                },
                receiveValue: { val in
                    lock.lock()
                    guard !terminated else { lock.unlock(); return .none }
                    latestB = val
                    let pair = latestA.map { ($0, val) }
                    lock.unlock()
                    if let pair { _ = subscriber.receive(pair) }
                    return .none
                },
                receiveCompletion: { completion in
                    lock.lock()
                    guard !terminated else { lock.unlock(); return }
                    switch completion {
                    case .failure(let err):
                        terminated = true
                        let sa = subA
                        lock.unlock()
                        sa?.cancel()
                        subscriber.receive(completion: .failure(err))
                    case .finished:
                        finishedB = true
                        let done = finishedA && finishedB
                        if done { terminated = true }
                        lock.unlock()
                        if done { subscriber.receive(completion: .finished) }
                    }
                }
            ))
        }
    }

    public struct MergeMany<Upstream: Publisher>: Publisher {
        public typealias Output = Upstream.Output
        public typealias Failure = Upstream.Failure
        public let publishers: [Upstream]

        public init(_ publishers: [Upstream]) {
            self.publishers = publishers
        }

        public init(_ publishers: Upstream...) {
            self.publishers = publishers
        }

        public func receive<S: Subscriber>(subscriber: S) where S.Input == Output, S.Failure == Failure {
            if publishers.isEmpty {
                subscriber.receive(subscription: Subscriptions.empty)
                subscriber.receive(completion: .finished)
                return
            }
            let lock = NSLock()
            var subs: [any Subscription] = []
            var remaining = publishers.count
            var terminated = false

            let downstreamSub = ClosureSubscription(
                onCancel: {
                    lock.lock()
                    terminated = true
                    let all = subs
                    subs.removeAll()
                    lock.unlock()
                    all.forEach { $0.cancel() }
                }
            )
            subscriber.receive(subscription: downstreamSub)

            for pub in publishers {
                pub.receive(subscriber: AnySubscriber<Output, Failure>(
                    receiveSubscription: { sub in
                        lock.lock()
                        if terminated {
                            lock.unlock()
                            sub.cancel()
                            return
                        }
                        subs.append(sub)
                        lock.unlock()
                        sub.request(.unlimited)
                    },
                    receiveValue: { value in
                        lock.lock()
                        let dead = terminated
                        lock.unlock()
                        return dead ? .none : subscriber.receive(value)
                    },
                    receiveCompletion: { completion in
                        lock.lock()
                        guard !terminated else { lock.unlock(); return }
                        switch completion {
                        case .failure(let err):
                            terminated = true
                            let all = subs
                            subs.removeAll()
                            lock.unlock()
                            all.forEach { $0.cancel() }
                            subscriber.receive(completion: .failure(err))
                        case .finished:
                            remaining -= 1
                            let done = remaining == 0
                            if done { terminated = true }
                            lock.unlock()
                            if done { subscriber.receive(completion: .finished) }
                        }
                    }
                ))
            }
        }
    }

    public struct Zip<A: Publisher, B: Publisher>: Publisher where A.Failure == B.Failure {
        public typealias Output = (A.Output, B.Output)
        public typealias Failure = A.Failure

        public let a: A
        public let b: B

        public func receive<S: Subscriber>(subscriber: S) where S.Input == Output, S.Failure == Failure {
            let lock = NSLock()
            var queueA: [A.Output] = []
            var queueB: [B.Output] = []
            var finishedA = false
            var finishedB = false
            var terminated = false
            var subA: (any Subscription)?
            var subB: (any Subscription)?

            let downstreamSub = ClosureSubscription(onCancel: {
                lock.lock()
                terminated = true
                let sa = subA
                let sb = subB
                subA = nil
                subB = nil
                lock.unlock()
                sa?.cancel()
                sb?.cancel()
            })
            subscriber.receive(subscription: downstreamSub)

            func drainPair() -> (pair: Output?, shouldFinish: Bool) {
                if !queueA.isEmpty && !queueB.isEmpty {
                    let pair = (queueA.removeFirst(), queueB.removeFirst())
                    let done = (finishedA && queueA.isEmpty) || (finishedB && queueB.isEmpty)
                    if done { terminated = true }
                    return (pair, done)
                }
                let done = (finishedA && queueA.isEmpty) || (finishedB && queueB.isEmpty)
                if done { terminated = true }
                return (nil, done)
            }

            a.receive(subscriber: AnySubscriber<A.Output, Failure>(
                receiveSubscription: { sub in
                    lock.lock()
                    subA = sub
                    let dead = terminated
                    lock.unlock()
                    if dead { sub.cancel() } else { sub.request(.unlimited) }
                },
                receiveValue: { val in
                    lock.lock()
                    guard !terminated else { lock.unlock(); return .none }
                    queueA.append(val)
                    let step = drainPair()
                    lock.unlock()
                    if let pair = step.pair { _ = subscriber.receive(pair) }
                    if step.shouldFinish { subscriber.receive(completion: .finished) }
                    return .none
                },
                receiveCompletion: { completion in
                    lock.lock()
                    guard !terminated else { lock.unlock(); return }
                    switch completion {
                    case .failure(let err):
                        terminated = true
                        let sb = subB
                        lock.unlock()
                        sb?.cancel()
                        subscriber.receive(completion: .failure(err))
                    case .finished:
                        finishedA = true
                        let step = drainPair()
                        lock.unlock()
                        if step.shouldFinish { subscriber.receive(completion: .finished) }
                    }
                }
            ))

            b.receive(subscriber: AnySubscriber<B.Output, Failure>(
                receiveSubscription: { sub in
                    lock.lock()
                    subB = sub
                    let dead = terminated
                    lock.unlock()
                    if dead { sub.cancel() } else { sub.request(.unlimited) }
                },
                receiveValue: { val in
                    lock.lock()
                    guard !terminated else { lock.unlock(); return .none }
                    queueB.append(val)
                    let step = drainPair()
                    lock.unlock()
                    if let pair = step.pair { _ = subscriber.receive(pair) }
                    if step.shouldFinish { subscriber.receive(completion: .finished) }
                    return .none
                },
                receiveCompletion: { completion in
                    lock.lock()
                    guard !terminated else { lock.unlock(); return }
                    switch completion {
                    case .failure(let err):
                        terminated = true
                        let sa = subA
                        lock.unlock()
                        sa?.cancel()
                        subscriber.receive(completion: .failure(err))
                    case .finished:
                        finishedB = true
                        let step = drainPair()
                        lock.unlock()
                        if step.shouldFinish { subscriber.receive(completion: .finished) }
                    }
                }
            ))
        }
    }

    public struct ReplaceError<Upstream: Publisher>: Publisher {
        public typealias Output = Upstream.Output
        public typealias Failure = Never
        public let upstream: Upstream
        public let output: Output

        public func receive<S: Subscriber>(subscriber: S) where S.Input == Output, S.Failure == Never {
            upstream.receive(subscriber: AnySubscriber<Output, Upstream.Failure>(
                receiveSubscription: { subscriber.receive(subscription: $0) },
                receiveValue: { subscriber.receive($0) },
                receiveCompletion: { completion in
                    if case .failure = completion {
                        _ = subscriber.receive(output)
                    }
                    subscriber.receive(completion: .finished)
                }
            ))
        }
    }

    public struct Catch<Upstream: Publisher, NewPublisher: Publisher>: Publisher where Upstream.Output == NewPublisher.Output {
        public typealias Output = Upstream.Output
        public typealias Failure = NewPublisher.Failure
        public let upstream: Upstream
        public let handler: (Upstream.Failure) -> NewPublisher

        public func receive<S: Subscriber>(subscriber: S) where S.Input == Output, S.Failure == Failure {
            let lock = NSLock()
            var activeSub: (any Subscription)?
            var cancelled = false

            let downstreamSub = ClosureSubscription(
                onRequest: { demand in
                    lock.lock()
                    let sub = activeSub
                    lock.unlock()
                    sub?.request(demand)
                },
                onCancel: {
                    lock.lock()
                    cancelled = true
                    let sub = activeSub
                    activeSub = nil
                    lock.unlock()
                    sub?.cancel()
                }
            )

            upstream.receive(subscriber: AnySubscriber<Output, Upstream.Failure>(
                receiveSubscription: { sub in
                    lock.lock()
                    activeSub = sub
                    let dead = cancelled
                    lock.unlock()
                    if dead {
                        sub.cancel()
                    } else {
                        subscriber.receive(subscription: downstreamSub)
                    }
                },
                receiveValue: { subscriber.receive($0) },
                receiveCompletion: { completion in
                    switch completion {
                    case .finished:
                        subscriber.receive(completion: .finished)
                    case .failure(let err):
                        lock.lock()
                        let dead = cancelled
                        lock.unlock()
                        guard !dead else { return }
                        handler(err).receive(subscriber: AnySubscriber<Output, Failure>(
                            receiveSubscription: { recoverySub in
                                lock.lock()
                                if cancelled {
                                    lock.unlock()
                                    recoverySub.cancel()
                                    return
                                }
                                activeSub = recoverySub
                                lock.unlock()
                                recoverySub.request(.unlimited)
                            },
                            receiveValue: { subscriber.receive($0) },
                            receiveCompletion: { subscriber.receive(completion: $0) }
                        ))
                    }
                }
            ))
        }
    }

    public struct MapError<Upstream: Publisher, Failure: Error>: Publisher {
        public typealias Output = Upstream.Output
        public let upstream: Upstream
        public let transform: (Upstream.Failure) -> Failure

        public func receive<S: Subscriber>(subscriber: S) where S.Input == Output, S.Failure == Failure {
            upstream.receive(subscriber: AnySubscriber<Output, Upstream.Failure>(
                receiveSubscription: { subscriber.receive(subscription: $0) },
                receiveValue: { subscriber.receive($0) },
                receiveCompletion: { completion in
                    switch completion {
                    case .finished:
                        subscriber.receive(completion: .finished)
                    case .failure(let err):
                        subscriber.receive(completion: .failure(transform(err)))
                    }
                }
            ))
        }
    }

    public struct SetFailureType<Upstream: Publisher, Failure: Error>: Publisher where Upstream.Failure == Never {
        public typealias Output = Upstream.Output
        public let upstream: Upstream

        public func receive<S: Subscriber>(subscriber: S) where S.Input == Output, S.Failure == Failure {
            upstream.receive(subscriber: AnySubscriber<Output, Never>(
                receiveSubscription: { subscriber.receive(subscription: $0) },
                receiveValue: { subscriber.receive($0) },
                receiveCompletion: { _ in subscriber.receive(completion: .finished) }
            ))
        }
    }

    public struct HandleEvents<Upstream: Publisher>: Publisher {
        public typealias Output = Upstream.Output
        public typealias Failure = Upstream.Failure

        public let upstream: Upstream
        public let receiveSubscription: ((any Subscription) -> Void)?
        public let receiveOutput: ((Output) -> Void)?
        public let receiveCompletion: ((Subscribers.Completion<Failure>) -> Void)?
        public let receiveCancel: (() -> Void)?
        public let receiveRequest: ((Subscribers.Demand) -> Void)?

        public func receive<S: Subscriber>(subscriber: S) where S.Input == Output, S.Failure == Failure {
            upstream.receive(subscriber: AnySubscriber<Output, Failure>(
                receiveSubscription: { sub in
                    receiveSubscription?(sub)
                    let wrapped = ClosureSubscription(
                        onRequest: { demand in
                            receiveRequest?(demand)
                            sub.request(demand)
                        },
                        onCancel: {
                            receiveCancel?()
                            sub.cancel()
                        }
                    )
                    subscriber.receive(subscription: wrapped)
                },
                receiveValue: { value in
                    receiveOutput?(value)
                    return subscriber.receive(value)
                },
                receiveCompletion: { completion in
                    receiveCompletion?(completion)
                    subscriber.receive(completion: completion)
                }
            ))
        }
    }

    public struct Prepend<Upstream: Publisher>: Publisher {
        public typealias Output = Upstream.Output
        public typealias Failure = Upstream.Failure
        public let upstream: Upstream
        public let elements: [Output]

        public func receive<S: Subscriber>(subscriber: S) where S.Input == Output, S.Failure == Failure {
            var prepended = false
            upstream.receive(subscriber: AnySubscriber<Output, Failure>(
                receiveSubscription: { sub in
                    let wrapped = ClosureSubscription(
                        onRequest: { demand in
                            if !prepended, demand > .none {
                                prepended = true
                                for el in elements {
                                    _ = subscriber.receive(el)
                                }
                            }
                            sub.request(demand)
                        },
                        onCancel: { sub.cancel() }
                    )
                    subscriber.receive(subscription: wrapped)
                },
                receiveValue: { subscriber.receive($0) },
                receiveCompletion: { subscriber.receive(completion: $0) }
            ))
        }
    }

    public final class Share<Upstream: Publisher>: Publisher, @unchecked Sendable {
        public typealias Output = Upstream.Output
        public typealias Failure = Upstream.Failure

        private let upstream: Upstream
        private let subject = PassthroughSubject<Output, Failure>()
        private let lock = NSLock()
        private var upstreamCancellable: AnyCancellable?

        public init(upstream: Upstream) {
            self.upstream = upstream
        }

        public func receive<S: Subscriber>(subscriber: S) where S.Input == Output, S.Failure == Failure {
            subject.receive(subscriber: subscriber)
            lock.lock()
            let shouldConnect = upstreamCancellable == nil
            if shouldConnect {
                let sub = upstream.subscribe(subject)
                upstreamCancellable = sub
            }
            lock.unlock()
        }
    }

    public final class Autoconnect<Upstream: ConnectablePublisher>: Publisher, @unchecked Sendable {
        public typealias Output = Upstream.Output
        public typealias Failure = Upstream.Failure

        public let upstream: Upstream
        private let lock = NSLock()
        private var refCount = 0
        private var connection: (any Cancellable)?

        public init(upstream: Upstream) {
            self.upstream = upstream
        }

        public func receive<S: Subscriber>(subscriber: S) where S.Input == Output, S.Failure == Failure {
            lock.lock()
            refCount += 1
            let shouldConnect = refCount == 1
            lock.unlock()

            let inner = AnySubscriber<Output, Failure>(
                receiveSubscription: { [weak self] sub in
                    let wrapped = ClosureSubscription(
                        onRequest: { sub.request($0) },
                        onCancel: {
                            sub.cancel()
                            self?.decrement()
                        }
                    )
                    subscriber.receive(subscription: wrapped)
                },
                receiveValue: { subscriber.receive($0) },
                receiveCompletion: { [weak self] completion in
                    subscriber.receive(completion: completion)
                    self?.decrement()
                }
            )
            upstream.receive(subscriber: inner)

            if shouldConnect {
                let conn = upstream.connect()
                lock.lock()
                if refCount > 0 {
                    connection = conn
                } else {
                    lock.unlock()
                    conn.cancel()
                    return
                }
                lock.unlock()
            }
        }

        private func decrement() {
            lock.lock()
            refCount = Swift.max(0, refCount - 1)
            let conn = refCount == 0 ? connection : nil
            if refCount == 0 { connection = nil }
            lock.unlock()
            conn?.cancel()
        }
    }
}

// MARK: - Publisher Operator Extensions

public extension Publisher {
    func sink(
        receiveCompletion: @escaping (Subscribers.Completion<Failure>) -> Void,
        receiveValue: @escaping (Output) -> Void
    ) -> AnyCancellable {
        let subscriber = Subscribers.Sink<Output, Failure>(
            receiveCompletion: receiveCompletion,
            receiveValue: receiveValue
        )
        receive(subscriber: subscriber)
        return AnyCancellable(subscriber)
    }

    func map<T>(_ transform: @escaping (Output) -> T) -> Publishers.Map<Self, T> {
        Publishers.Map(upstream: self, transform: transform)
    }

    func map<T>(_ keyPath: KeyPath<Output, T>) -> Publishers.Map<Self, T> {
        Publishers.Map(upstream: self) { $0[keyPath: keyPath] }
    }

    func tryMap<T>(_ transform: @escaping (Output) throws -> T) -> Publishers.TryMap<Self, T> {
        Publishers.TryMap(upstream: self, transform: transform)
    }

    func compactMap<T>(_ transform: @escaping (Output) -> T?) -> Publishers.CompactMap<Self, T> {
        Publishers.CompactMap(upstream: self, transform: transform)
    }

    func filter(_ isIncluded: @escaping (Output) -> Bool) -> Publishers.Filter<Self> {
        Publishers.Filter(upstream: self, isIncluded: isIncluded)
    }

    func removeDuplicates(by predicate: @escaping (Output, Output) -> Bool) -> Publishers.RemoveDuplicates<Self> {
        Publishers.RemoveDuplicates(upstream: self, predicate: predicate)
    }

    func dropFirst(_ count: Int = 1) -> Publishers.Drop<Self> {
        Publishers.Drop(upstream: self, count: count)
    }

    func prefix(_ maxLength: Int) -> Publishers.OutputPrefix<Self> {
        Publishers.OutputPrefix(upstream: self, maxLength: maxLength)
    }

    func first() -> Publishers.OutputPrefix<Self> {
        prefix(1)
    }

    func first(where predicate: @escaping (Output) -> Bool) -> Publishers.OutputPrefix<Publishers.Filter<Self>> {
        filter(predicate).prefix(1)
    }

    func scan<T>(_ initialResult: T, _ nextPartialResult: @escaping (T, Output) -> T) -> Publishers.Scan<Self, T> {
        Publishers.Scan(upstream: self, initialResult: initialResult, nextPartialResult: nextPartialResult)
    }

    func flatMap<P: Publisher>(
        maxPublishers: Subscribers.Demand = .unlimited,
        _ transform: @escaping (Output) -> P
    ) -> Publishers.FlatMap<P, Self> where P.Failure == Failure {
        _ = maxPublishers
        return Publishers.FlatMap(upstream: self, transform: transform)
    }

    func debounce<S: Scheduler>(
        for dueTime: S.SchedulerTimeType.Stride,
        scheduler: S,
        options: S.SchedulerOptions? = nil
    ) -> Publishers.Debounce<Self, S> {
        Publishers.Debounce(upstream: self, dueTime: dueTime, scheduler: scheduler, options: options)
    }

    func throttle<S: Scheduler>(
        for interval: S.SchedulerTimeType.Stride,
        scheduler: S,
        latest: Bool
    ) -> Publishers.Throttle<Self, S> {
        Publishers.Throttle(upstream: self, interval: interval, scheduler: scheduler, latest: latest)
    }

    func delay<S: Scheduler>(
        for interval: S.SchedulerTimeType.Stride,
        tolerance: S.SchedulerTimeType.Stride? = nil,
        scheduler: S,
        options: S.SchedulerOptions? = nil
    ) -> Publishers.Delay<Self, S> {
        Publishers.Delay(
            upstream: self,
            interval: interval,
            tolerance: tolerance ?? scheduler.minimumTolerance,
            scheduler: scheduler,
            options: options
        )
    }

    func receive<S: Scheduler>(
        on scheduler: S,
        options: S.SchedulerOptions? = nil
    ) -> Publishers.ReceiveOn<Self, S> {
        Publishers.ReceiveOn(upstream: self, scheduler: scheduler, options: options)
    }

    func subscribe<S: Scheduler>(
        on scheduler: S,
        options: S.SchedulerOptions? = nil
    ) -> Publishers.SubscribeOn<Self, S> {
        Publishers.SubscribeOn(upstream: self, scheduler: scheduler, options: options)
    }

    func combineLatest<P: Publisher>(_ other: P) -> Publishers.CombineLatest<Self, P> where P.Failure == Failure {
        Publishers.CombineLatest(a: self, b: other)
    }

    func combineLatest<P: Publisher, T>(
        _ other: P,
        _ transform: @escaping (Output, P.Output) -> T
    ) -> Publishers.Map<Publishers.CombineLatest<Self, P>, T> where P.Failure == Failure {
        Publishers.CombineLatest(a: self, b: other).map(transform)
    }

    func combineLatest<P: Publisher, Q: Publisher>(
        _ publisher1: P,
        _ publisher2: Q
    ) -> Publishers.Map<Publishers.CombineLatest<Publishers.CombineLatest<Self, P>, Q>, (Output, P.Output, Q.Output)>
    where P.Failure == Failure, Q.Failure == Failure {
        combineLatest(publisher1).combineLatest(publisher2).map { ($0.0.0, $0.0.1, $0.1) }
    }

    func merge(with other: Self) -> Publishers.MergeMany<Self> {
        Publishers.MergeMany([self, other])
    }

    func zip<P: Publisher>(_ other: P) -> Publishers.Zip<Self, P> where P.Failure == Failure {
        Publishers.Zip(a: self, b: other)
    }

    func replaceError(with output: Output) -> Publishers.ReplaceError<Self> {
        Publishers.ReplaceError(upstream: self, output: output)
    }

    func `catch`<P: Publisher>(_ handler: @escaping (Failure) -> P) -> Publishers.Catch<Self, P> where P.Output == Output {
        Publishers.Catch(upstream: self, handler: handler)
    }

    func mapError<E: Error>(_ transform: @escaping (Failure) -> E) -> Publishers.MapError<Self, E> {
        Publishers.MapError(upstream: self, transform: transform)
    }

    func handleEvents(
        receiveSubscription: ((any Subscription) -> Void)? = nil,
        receiveOutput: ((Output) -> Void)? = nil,
        receiveCompletion: ((Subscribers.Completion<Failure>) -> Void)? = nil,
        receiveCancel: (() -> Void)? = nil,
        receiveRequest: ((Subscribers.Demand) -> Void)? = nil
    ) -> Publishers.HandleEvents<Self> {
        Publishers.HandleEvents(
            upstream: self,
            receiveSubscription: receiveSubscription,
            receiveOutput: receiveOutput,
            receiveCompletion: receiveCompletion,
            receiveCancel: receiveCancel,
            receiveRequest: receiveRequest
        )
    }

    func prepend(_ elements: Output...) -> Publishers.Prepend<Self> {
        Publishers.Prepend(upstream: self, elements: elements)
    }

    func share() -> Publishers.Share<Self> {
        Publishers.Share(upstream: self)
    }
}

public extension Publisher where Output: Equatable {
    func removeDuplicates() -> Publishers.RemoveDuplicates<Self> {
        removeDuplicates(by: ==)
    }
}

public extension Publisher where Failure == Never {
    func sink(receiveValue: @escaping (Output) -> Void) -> AnyCancellable {
        sink(receiveCompletion: { _ in }, receiveValue: receiveValue)
    }

    func assign<Root>(to keyPath: ReferenceWritableKeyPath<Root, Output>, on object: Root) -> AnyCancellable {
        let subscriber = Subscribers.Assign(object: object, keyPath: keyPath)
        receive(subscriber: subscriber)
        return AnyCancellable(subscriber)
    }

    func assign(to published: inout Published<Output>.Publisher) {
        let subject = published.subject
        let onAssign = published.onAssign
        let token = sink { value in
            onAssign?(value)
            subject.send(value)
        }
        published.retainAssignment(token)
    }

    func setFailureType<E: Error>(to failureType: E.Type) -> Publishers.SetFailureType<Self, E> {
        Publishers.SetFailureType(upstream: self)
    }
}

public extension Publisher {
    func replaceNil<T>(with output: T) -> Publishers.Map<Self, T> where Output == T? {
        map { $0 ?? output }
    }
}

// MARK: - Timer & NotificationCenter Publishers

public final class TepTimerPublisher: ConnectablePublisher, @unchecked Sendable {
    public typealias Output = Date
    public typealias Failure = Never

    public let interval: TimeInterval
    public let tolerance: TimeInterval?
    public let runLoop: RunLoop
    public let mode: RunLoop.Mode

    private let subject = PassthroughSubject<Date, Never>()
    private let lock = NSLock()
    private var timerCancellable: (any Cancellable)?

    public init(
        interval: TimeInterval,
        tolerance: TimeInterval? = nil,
        runLoop: RunLoop = .main,
        mode: RunLoop.Mode = .common
    ) {
        self.interval = max(0.001, interval)
        self.tolerance = tolerance
        self.runLoop = runLoop
        self.mode = mode
    }

    public func receive<S: Subscriber>(subscriber: S) where S.Input == Date, S.Failure == Never {
        subject.receive(subscriber: subscriber)
    }

    public func connect() -> any Cancellable {
        let intervalStride = TepSchedulerStride.seconds(interval)
        let scheduler = TepMainScheduler.shared
        let start = scheduler.now.advanced(by: intervalStride)
        let cancellable = scheduler.schedule(
            after: start,
            interval: intervalStride,
            tolerance: tolerance.map(TepSchedulerStride.seconds) ?? scheduler.minimumTolerance,
            options: nil
        ) { [weak self] in
            self?.subject.send(Date())
        }
        lock.lock()
        timerCancellable?.cancel()
        timerCancellable = cancellable
        lock.unlock()
        return AnyCancellable { [weak self] in
            cancellable.cancel()
            self?.lock.lock()
            self?.timerCancellable = nil
            self?.lock.unlock()
        }
    }
}

public struct TepNotificationCenterPublisher: Publisher, @unchecked Sendable {
    public typealias Output = Notification
    public typealias Failure = Never

    public let center: NotificationCenter
    public let name: Notification.Name
    public let object: AnyObject?

    public init(center: NotificationCenter, name: Notification.Name, object: AnyObject? = nil) {
        self.center = center
        self.name = name
        self.object = object
    }

    public func receive<S: Subscriber>(subscriber: S) where S.Input == Notification, S.Failure == Never {
        let box = AnySubscriber(subscriber)
        let observer = center.addObserver(forName: name, object: object, queue: nil) { notification in
            _ = box.receive(notification)
        }
        let sub = ClosureSubscription(onCancel: {
            center.removeObserver(observer)
        })
        subscriber.receive(subscription: sub)
    }
}

#if !(os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS))
public extension Timer {
    typealias TimerPublisher = TepTimerPublisher

    static func publish(
        every interval: TimeInterval,
        tolerance: TimeInterval? = nil,
        on runLoop: RunLoop,
        in mode: RunLoop.Mode,
        options: RunLoop.SchedulerOptions? = nil
    ) -> TepTimerPublisher {
        _ = options
        return TepTimerPublisher(interval: interval, tolerance: tolerance, runLoop: runLoop, mode: mode)
    }
}

public extension NotificationCenter {
    typealias Publisher = TepNotificationCenterPublisher

    func publisher(
        for name: Notification.Name,
        object: AnyObject? = nil
    ) -> TepNotificationCenterPublisher {
        TepNotificationCenterPublisher(center: self, name: name, object: object)
    }
}

public extension Sequence {
    var publisher: Publishers.Sequence<Self, Never> {
        Publishers.Sequence(sequence: self)
    }
}
#endif
