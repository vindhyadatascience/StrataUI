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
    let base: AnyHashable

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

/// A path from the root. Paths share the part above them, and each knows its hash, so to add a
/// component, to hash and to compare cost the same at any depth.
public struct ViewIdentity: Hashable, Sendable {
    private final class Step: Sendable {
        let component: IdentityComponent
        let parent: Step?
        let depth: Int
        let hash: Int

        init(_ component: IdentityComponent, below parent: Step?) {
            self.component = component
            self.parent = parent
            depth = (parent?.depth ?? 0) + 1
            var hasher = Hasher()
            hasher.combine(parent?.hash)
            hasher.combine(component)
            hash = hasher.finalize()
        }
    }

    private let step: Step?

    public static let root = ViewIdentity(components: [.root])

    public init(components: [IdentityComponent]) {
        step = components.reduce(nil) { Step($1, below: $0) }
    }

    private init(step: Step) {
        self.step = step
    }

    public func appending(_ component: IdentityComponent) -> ViewIdentity {
        ViewIdentity(step: Step(component, below: step))
    }

    public var components: [IdentityComponent] {
        sequence(first: step, next: { $0?.parent }).prefix { $0 != nil }.compactMap { $0?.component }.reversed()
    }

    var depth: Int { step?.depth ?? 0 }

    var last: IdentityComponent? { step?.component }

    /// The component right below the first `depth` ones. Nil if the path ends there.
    func component(below depth: Int) -> IdentityComponent? {
        var step = step
        while let current = step, current.depth > depth + 1 { step = current.parent }
        return step?.depth == depth + 1 ? step?.component : nil
    }

    public static func == (lhs: ViewIdentity, rhs: ViewIdentity) -> Bool {
        guard lhs.step?.hash == rhs.step?.hash, lhs.depth == rhs.depth else { return false }
        var (left, right) = (lhs.step, rhs.step)
        while let one = left, let other = right, one !== other {
            guard one.component == other.component else { return false }
            (left, right) = (one.parent, other.parent)
        }
        return true
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(step?.hash)
    }
}
