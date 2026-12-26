// The animation that belongs to a change of state.

import Foundation

public protocol TransactionKey {
    associatedtype Value
    static var defaultValue: Value { get }
}

/// Whether a scroll view moves along when its content changes size.
public struct ScrollContentOffsetAdjustmentBehavior {
    private let isAutomatic: Bool
    public static var automatic: ScrollContentOffsetAdjustmentBehavior { ScrollContentOffsetAdjustmentBehavior(isAutomatic: true) }
    public static var disabled: ScrollContentOffsetAdjustmentBehavior { ScrollContentOffsetAdjustmentBehavior(isAutomatic: false) }
}

public struct Transaction: Equatable, Hashable, @unchecked Sendable {
    public var animation: Animation?
    public var disablesAnimations: Bool
    /// Whether the change is one of many, as while a slider is dragged.
    public var isContinuous = false
    /// Whether the speed of the changes is kept for the animation that follows. Animations here always keep it.
    public var tracksVelocity = false
    /// A scroll position that the app sets ends what was still gliding here, whatever this says.
    public var scrollPositionUpdatePreservesVelocity = false
    /// Hosts leave the offset alone as content changes its size, unless `defaultScrollAnchor` says otherwise, so there
    /// is nothing to turn off.
    public var scrollContentOffsetAdjustmentBehavior = ScrollContentOffsetAdjustmentBehavior.automatic
    private var completions: [(criteria: AnimationCompletionCriteria, run: @MainActor () -> Void)] = []
    private var customValues: [ObjectIdentifier: Any] = [:]

    nonisolated public init(animation: Animation? = nil) {
        self.animation = animation
        self.disablesAnimations = false
    }

    /// `completion` runs when the animation of a `withTransaction` is over: at once without one.
    public mutating func addAnimationCompletion(
        criteria: AnimationCompletionCriteria = .logicallyComplete, _ completion: @escaping @MainActor () -> Void
    ) {
        completions.append((criteria, completion))
    }

    @MainActor
    func scheduleCompletions() {
        let animation = disablesAnimations ? nil : animation
        for completion in completions { animation.whenOver(completion.criteria, completion.run) }
    }

    public subscript<K: TransactionKey>(key: K.Type) -> K.Value {
        get { (customValues[ObjectIdentifier(key)] as? K.Value) ?? K.defaultValue }
        set { customValues[ObjectIdentifier(key)] = newValue }
    }

    public static func == (lhs: Transaction, rhs: Transaction) -> Bool {
        lhs.animation == rhs.animation && lhs.disablesAnimations == rhs.disablesAnimations
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(animation)
        hasher.combine(disablesAnimations)
    }
}

@MainActor
public final class TepAnimationContext {
    public static let shared = TepAnimationContext()
    /// That of the `withAnimation` or `withTransaction` that is running now.
    private(set) var currentTransaction: Transaction?
    public var currentAnimation: Animation? { currentTransaction?.animation }
    /// The animation of the last `withAnimation` / `withTransaction` since the backend last
    /// flushed. Hosts use it for what they animate themselves in the next batch: views that move
    /// because others changed, and transitions. (They read it with `takePendingBatchAnimation()`.)
    public private(set) var pendingBatchAnimation: Animation?

    /// The current one, for a change made on any thread. Other threads have none.
    nonisolated static var transactionHere: Transaction? {
        TepUIThread.isMainActorContext ? MainActor.assumeIsolated { shared.currentTransaction } : nil
    }

    /// Returns and clears the animation for the batch being flushed.
    public func takePendingBatchAnimation() -> Animation? {
        defer { pendingBatchAnimation = nil }
        return pendingBatchAnimation
    }

    /// Makes `transaction` the current one, and returns the one before.
    func begin(_ transaction: Transaction) -> Transaction? {
        defer { currentTransaction = transaction }
        if let animation = transaction.animation, !transaction.disablesAnimations { pendingBatchAnimation = animation }
        return currentTransaction
    }

    func end(restoring previous: Transaction?) { currentTransaction = previous }

    func perform<Result>(_ transaction: Transaction, _ body: () throws -> Result) rethrows -> Result {
        let previous = begin(transaction)
        defer {
            end(restoring: previous)
            transaction.scheduleCompletions()
        }
        return try body()
    }

    /// For what an update runs, such as `onAppear`: its changes aren't part of the one that led to it.
    func outsideTransaction<Result>(_ body: () throws -> Result) rethrows -> Result {
        let previous = currentTransaction
        currentTransaction = nil
        defer { currentTransaction = previous }
        return try body()
    }
}

@MainActor
public func withTransaction<Result>(_ transaction: Transaction, _ body: () throws -> Result) rethrows -> Result {
    try TepAnimationContext.shared.perform(transaction, body)
}

@MainActor
public func withTransaction<Value, Result>(
    _ keyPath: WritableKeyPath<Transaction, Value>, _ value: Value, _ body: () throws -> Result
) rethrows -> Result {
    var transaction = TepAnimationContext.shared.currentTransaction ?? Transaction()
    transaction[keyPath: keyPath] = value
    return try TepAnimationContext.shared.perform(transaction, body)
}

public struct AnimationCompletionCriteria: Equatable, Hashable, Sendable {
    public let rawValue: String

    nonisolated public init(_ rawValue: String) {
        self.rawValue = rawValue
    }

    nonisolated public static let logicallyComplete = AnimationCompletionCriteria("logicallyComplete")
    nonisolated public static let removed = AnimationCompletionCriteria("removed")
}

public func withAnimation<Result>(
    _ animation: Animation? = .default,
    _ body: () throws -> Result
) rethrows -> Result {
    // As in SwiftUI it can be called from anywhere, but only the main thread animates.
    guard TepUIThread.isMainActorContext else { return try body() }
    let previous = MainActor.assumeIsolated { TepAnimationContext.shared.begin(Transaction(animation: animation)) }
    defer { MainActor.assumeIsolated { TepAnimationContext.shared.end(restoring: previous) } }
    return try body()
}

/// `completion` runs when the animation is over: at once without one, and never if it repeats forever.
public func withAnimation<Result>(
    _ animation: Animation? = .default,
    completionCriteria: AnimationCompletionCriteria = .logicallyComplete,
    _ body: () throws -> Result,
    completion: @escaping @MainActor () -> Void
) rethrows -> Result {
    let result = try withAnimation(animation, body)
    animation.whenOver(completionCriteria, completion)
    return result
}

extension Animation? {
    nonisolated func whenOver(_ criteria: AnimationCompletionCriteria, _ completion: @escaping @MainActor () -> Void) {
        let duration = (criteria == .removed ? self?.duration : self?.logicalDuration) ?? 0
        guard duration.isFinite else { return }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(max(duration, 0) * 1_000_000_000))
            completion()
        }
    }
}

public extension Binding {
    /// Changes through this binding are animated.
    func animation(_ animation: Animation? = .default) -> Binding<Value> {
        transaction(Transaction(animation: animation))
    }

    func transaction(_ transaction: Transaction) -> Binding<Value> {
        Binding(get: { wrappedValue }, set: { value in withTransaction(transaction) { wrappedValue = value } })
    }
}

/// `.transaction { }`, `.animation(_:)` and `.animation(_:body:)`: changes what animates the
/// updates of the views in it.
public struct _TransactionView<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated(unsafe) let content: Content
    nonisolated(unsafe) let transform: (inout Transaction) -> Void
    /// With a value: only for the updates that change it. The first is nil.
    nonisolated(unsafe) var value: (any Equatable)?

    private func hasChanged(_ node: ViewNode) -> Bool {
        guard let value else { return true }
        func differs<V: Equatable>(_ value: V) -> Bool { node.previousObservedValue as? V != value }
        defer { node.previousObservedValue = value }
        return differs(value)
    }

    func _reconcile(
        into node: ViewNode, reconciler: Reconciler, environment: EnvironmentValues, modifiers: ModifierContext
    ) {
        var transaction = reconciler.transaction
        // A view isn't animated as it appears for the first time.
        if hasChanged(node), !node.children.isEmpty { transform(&transaction) }
        var modifiers = modifiers
        if transaction != reconciler.transaction { modifiers.animationName = transaction.animation?.name }
        reconciler.updating(with: transaction) {
            let identity = node.identity.appending(.slot(0))
            let child = reconciler.reconcile(
                view: content, existing: node.childrenByIdentity[identity], identity: identity,
                environment: environment, modifiers: modifiers, parent: node
            )
            reconciler.replaceChildren(of: node, with: [child])
        }
    }
}
