/// Structural identity for a node in the live `ViewNode` reconciler tree.
///
/// Matches SwiftUI's identity rules:
/// - Same structural path + same concrete view type → reuse node & preserve `@State` and native widget handle.
/// - Different branch (`if`/`else`), different explicit `.id(...)`, or different `ForEach` element ID
///   → tear down old subtree and mount fresh state + widget.
public enum IdentityComponent: Hashable, Sendable {
    case root
    case slot(Int)
    case branch(Bool)
    case explicit(AnyHashableSendable)
}

/// Sendable type-erased wrapper for explicit `.id(...)` and `ForEach` element keys.
public struct AnyHashableSendable: Hashable, @unchecked Sendable {
    private let base: AnyHashable

    public init<H: Hashable>(_ value: H) {
        self.base = AnyHashable(value)
    }

    var description: String { String(describing: base.base) }

    public static func == (lhs: AnyHashableSendable, rhs: AnyHashableSendable) -> Bool {
        lhs.base == rhs.base
    }

    public func hash(into hasher: inout Hasher) {
        base.hash(into: &hasher)
    }
}

public struct ViewIdentity: Hashable, Sendable {
    public let components: [IdentityComponent]

    public static let root = ViewIdentity(components: [.root])

    public init(components: [IdentityComponent]) {
        self.components = components
    }

    public func appending(_ component: IdentityComponent) -> ViewIdentity {
        ViewIdentity(components: components + [component])
    }
}
