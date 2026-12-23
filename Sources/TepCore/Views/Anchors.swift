// Places of views, handed up as preferences and read in the space of another view.

import Foundation

/// A place in a view, which `GeometryProxy` converts: `proxy[anchor]`.
public struct Anchor<Value> {
    /// The view it is in, in its window.
    let frame: CGRect
    let source: Source

    /// Which place in a view.
    public struct Source: Sendable {
        let place: @Sendable (CGRect) -> Value
    }

    nonisolated public static func _make(frame: CGRect, source: Source) -> Anchor<Value> {
        Anchor(frame: frame, source: source)
    }
}

extension Anchor: Equatable where Value: Equatable {
    nonisolated public static func == (lhs: Anchor, rhs: Anchor) -> Bool {
        lhs.source.place(lhs.frame) == rhs.source.place(rhs.frame)
    }
}

extension Anchor: @unchecked Sendable where Value: Sendable {}

public extension Anchor.Source where Value == CGRect {
    static var bounds: Self { Self { $0 } }
    /// A rectangle in the view's own space.
    static func rect(_ rect: CGRect) -> Self { Self { rect.offsetBy(dx: $0.minX, dy: $0.minY) } }
}

public extension Anchor.Source where Value == CGPoint {
    /// A point in the view's own space.
    static func point(_ point: CGPoint) -> Self { Self { CGPoint(x: $0.minX + point.x, y: $0.minY + point.y) } }
    static func unitPoint(_ point: UnitPoint) -> Self {
        Self { CGPoint(x: $0.minX + CGFloat(point.x) * $0.width, y: $0.minY + CGFloat(point.y) * $0.height) }
    }
    static var topLeading: Self { unitPoint(.topLeading) }
    static var top: Self { unitPoint(.top) }
    static var topTrailing: Self { unitPoint(.topTrailing) }
    static var leading: Self { unitPoint(.leading) }
    static var center: Self { unitPoint(.center) }
    static var trailing: Self { unitPoint(.trailing) }
    static var bottomLeading: Self { unitPoint(.bottomLeading) }
    static var bottom: Self { unitPoint(.bottom) }
    static var bottomTrailing: Self { unitPoint(.bottomTrailing) }
}

public extension GeometryProxy {
    /// The anchor's place in this view's space.
    subscript<T>(anchor: Anchor<T>) -> T {
        let own = frame(in: .global)
        return anchor.source.place(anchor.frame.offsetBy(dx: -own.minX, dy: -own.minY))
    }
}

/// `.anchorPreference` and `.transformAnchorPreference`: a group that knows where it is.
public struct _AnchorPreferenceView<Content: View, Key: PreferenceKey, Value>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated(unsafe) let content: Content
    let source: Anchor<Value>.Source
    /// Whether what is inside keeps its own values, which `change` then gets.
    let isTransform: Bool
    let change: @MainActor (inout Key.Value, Anchor<Value>) -> Void

    func _reconcile(
        into node: ViewNode, reconciler: Reconciler, environment: EnvironmentValues, modifiers: ModifierContext
    ) {
        let position = node.positionSource ?? PositionSource()
        node.positionSource = position
        position.spaces = environment.coordinateSpaces
        position.onChange = { [weak node] in node?.markDirty() }
        position.isBuilding = true
        let frame = CGRect(origin: position.origin(in: .global), size: node.laidOutSize ?? .zero)
        position.isBuilding = false

        let anchor = Anchor<Value>(frame: frame, source: source)
        if isTransform {
            let change = change
            let apply: @MainActor (inout Key.Value) -> Void = { change(&$0, anchor) }
            node.preferenceChanges[ObjectIdentifier(Key.self)] = apply
        } else {
            var value = Key.defaultValue
            change(&value, anchor)
            node.preferences[ObjectIdentifier(Key.self)] = value
        }

        var props = WidgetProperties()
        props.gestureKind = "geometry"
        modifiers.applying(to: &props, environment: environment)
        props.positionSources = (props.positionSources ?? []) + [position]
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .group, properties: props),
            geometryChanged: { [weak node] size in
                guard let node, node.laidOutSize != size else { return }
                node.laidOutSize = size
                node.markDirty()
            }
        )
        let childID = node.identity.appending(.slot(0))
        let child = reconciler.reconcile(
            view: content,
            existing: node.childrenByIdentity[childID],
            identity: childID,
            environment: environment,
            modifiers: ModifierContext(),
            parent: node
        )
        reconciler.attachChildren([child], to: node)

        node.reevaluateSelf = { [weak reconciler, weak node] in
            guard let reconciler, let node else { return }
            self._reconcile(into: node, reconciler: reconciler, environment: node.environment, modifiers: modifiers)
            reconciler.propagateChildAttachmentUpward(from: node)
        }
    }
}

/// `.transformPreference`: changes what the views inside hand up.
public struct _TransformPreferenceView<Content: View, Key: PreferenceKey>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    nonisolated(unsafe) let content: Content
    let change: @MainActor (inout Key.Value) -> Void

    func _reconcile(
        into node: ViewNode, reconciler: Reconciler, environment: EnvironmentValues, modifiers: ModifierContext
    ) {
        node.preferenceChanges[ObjectIdentifier(Key.self)] = change
        let childID = node.identity.appending(.slot(0))
        let child = reconciler.reconcile(
            view: content,
            existing: node.childrenByIdentity[childID],
            identity: childID,
            environment: environment,
            modifiers: modifiers,
            parent: node
        )
        reconciler.replaceChildren(of: node, with: [child])
    }
}

public extension View {
    /// Hands up a place in this view.
    nonisolated func anchorPreference<A, K: PreferenceKey>(
        key: K.Type = K.self,
        value: Anchor<A>.Source,
        transform: @escaping @MainActor (Anchor<A>) -> K.Value
    ) -> _AnchorPreferenceView<Self, K, A> {
        _AnchorPreferenceView(content: self, source: value, isTransform: false) { $0 = transform($1) }
    }

    /// Changes the value from inside this view, given a place in it.
    nonisolated func transformAnchorPreference<A, K: PreferenceKey>(
        key: K.Type = K.self,
        value: Anchor<A>.Source,
        transform: @escaping @MainActor (inout K.Value, Anchor<A>) -> Void
    ) -> _AnchorPreferenceView<Self, K, A> {
        _AnchorPreferenceView(content: self, source: value, isTransform: true, change: transform)
    }

    nonisolated func transformPreference<K: PreferenceKey>(
        _ key: K.Type = K.self,
        _ callback: @escaping @MainActor (inout K.Value) -> Void
    ) -> _TransformPreferenceView<Self, K> {
        _TransformPreferenceView(content: self, change: callback)
    }

    nonisolated func transformEnvironment<V>(
        _ keyPath: WritableKeyPath<EnvironmentValues, V>,
        transform: @escaping @MainActor (inout V) -> Void
    ) -> EnvironmentModifierView<Self> {
        nonisolated(unsafe) let keyPath = keyPath
        return EnvironmentModifierView(content: self) { transform(&$0[keyPath: keyPath]) }
    }
}

/// Apple's builds its content again only when it changed. That saves time and shows the same.
public struct EquatableView<Content: View & Equatable>: View {
    nonisolated(unsafe) public var content: Content

    nonisolated public init(content: Content) { self.content = content }

    public var body: some View { content }
}

public extension View where Self: Equatable {
    nonisolated func equatable() -> EquatableView<Self> { EquatableView(content: self) }
}
