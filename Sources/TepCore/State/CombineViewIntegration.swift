import Foundation
@_exported import TepCombine

// MARK: - SwiftUI View.onReceive(_:perform:)

@MainActor
private final class OnReceiveSubscriptionBox<Output> {
    var action: @MainActor (Output) -> Void
    var cancellable: AnyCancellable?
    /// Values that came while the views were being built, or behind such ones.
    private var waiting: [Output] = []
    private var isSubscribing = true

    /// At once, as in SwiftUI: a view told that the app quits has no later turn to act in.
    func receive(_ value: Output) {
        guard isSubscribing || !waiting.isEmpty else { return action(value) }
        waiting.append(value)
        if waiting.count == 1 { Task { @MainActor in self.deliverWaiting() } }
    }

    func subscribed() { isSubscribing = false }

    private func deliverWaiting() {
        while let value = waiting.first {
            action(value)
            waiting.removeFirst()
        }
    }

    init(action: @escaping @MainActor (Output) -> Void) {
        self.action = action
    }
}

private final class UncheckedValueBox<T>: @unchecked Sendable {
    let value: T
    init(_ value: T) { self.value = value }
}

public struct OnReceiveModifierView<Content: View, P: Publisher>: _BuiltinView where P.Failure == Never {
    public typealias Body = Never
    public var body: Never { fatalError("OnReceiveModifierView is reconciled directly.") }

    nonisolated(unsafe) public let content: Content
    nonisolated(unsafe) private let publisher: P
    private let action: @MainActor (P.Output) -> Void

    nonisolated public init(
        content: Content,
        publisher: P,
        perform action: @escaping @MainActor (P.Output) -> Void
    ) {
        self.content = content
        self.publisher = publisher
        self.action = action
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        let storageKey = -4096 // Dedicated negative slot distinct from @State slots (0...)
        if let existingBox = node.stateBackings[storageKey] as? OnReceiveSubscriptionBox<P.Output> {
            existingBox.action = action
        } else {
            let box = OnReceiveSubscriptionBox<P.Output>(action: action)
            let cancellable = publisher.sink { value in
                let wrapped = UncheckedValueBox(value)
                if TepUIThread.isMainActorContext {
                    MainActor.assumeIsolated { box.receive(wrapped.value) }
                } else {
                    Task { @MainActor in box.receive(wrapped.value) }
                }
            }
            box.subscribed()
            box.cancellable = cancellable
            node.stateBackings[storageKey] = box
            node.cleanupActions.append {
                cancellable.cancel()
            }
        }

        let childIdentity = node.identity.appending(.slot(0))
        let existing = node.childrenByIdentity[childIdentity]
        let childNode = reconciler.reconcile(
            view: content,
            existing: existing,
            identity: childIdentity,
            environment: environment,
            modifiers: modifiers,
            parent: node
        )
        reconciler.replaceChildren(of: node, with: [childNode])
    }
}

public extension View {
    nonisolated func onReceive<P: Publisher>(
        _ publisher: P,
        perform action: @escaping @MainActor (P.Output) -> Void
    ) -> OnReceiveModifierView<Self, P> where P.Failure == Never {
        OnReceiveModifierView(content: self, publisher: publisher, perform: action)
    }
}

extension OnReceiveModifierView: _OnceForSeveral {
    var alone: some View { OnReceiveModifierView<EmptyView, P>(content: EmptyView(), publisher: publisher, perform: action) }
}
