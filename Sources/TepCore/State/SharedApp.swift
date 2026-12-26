// One `App` for all windows of a process, also when no window is there the whole time.

/// Holds the `App`'s state, which belongs to no window. Each window evaluates the app's scenes for itself, and is
/// told when the state changes.
@MainActor
public final class _SharedApp {
    private static var all: [ObjectIdentifier: (app: Any, shared: _SharedApp)] = [:]

    private let owner = Reconciler(backend: MockBackend())
    let node: ViewNode
    private var windows: [ObjectIdentifier: @MainActor () -> Void] = [:]

    private init() {
        node = owner.allocateNode(identity: ViewIdentity.root, viewTypeID: ObjectIdentifier(Self.self), parent: nil)
        node.passesOnDirt = { [weak self] in self?.windows.values.forEach { $0() } }
        node.reevaluateSelf = { [weak node] in node?.markDirty() }
    }

    /// Has a window follow the app's state, for as long as `view` is there.
    func follow(from view: ViewNode) {
        let id = ObjectIdentifier(view)
        guard windows.updateValue({ [weak view] in view?.markDirty() }, forKey: id) == nil else { return }
        view.cleanupActions.append { [weak self] in self?.windows[id] = nil }
    }

    /// The scenes of the one app of this type, which is made if there is none yet.
    public static func view<A: App>(of make: () -> A) -> AppSceneView<A> {
        if let (app, shared) = all[ObjectIdentifier(A.self)], let app = app as? A { return AppSceneView(app, shared: shared) }
        let app = make(), shared = _SharedApp()
        all[ObjectIdentifier(A.self)] = (app, shared)
        return AppSceneView(app, shared: shared)
    }

    /// Passes on at once what objects of an app have announced.
    public static func update() {
        for (_, shared) in all.values { shared.owner.flushIfNeeded() }
    }

    /// The next window starts the app anew.
    public static func reset() { all.removeAll() }
}
