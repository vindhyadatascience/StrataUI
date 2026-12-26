import Foundation

/// Where a widget is in its window, as the host reports it, for `GeometryProxy.frame(in:)` and
/// `.coordinateSpace`. Hosts report only the widgets that have one of these.
///
/// Used on the main actor. `GeometryProxy.frame(in:)`, which reads it, is not isolated in SwiftUI.
public final class PositionSource: Hashable, @unchecked Sendable {
    private(set) var origin: CGPoint?
    /// Of a scroll view, once something asked for it.
    var size: CGSize?
    var onSizeUse: (@MainActor () -> Void)?
    /// Of the window the view is in.
    var windowSize: CGSize?
    /// Of the container around the view.
    var containerShape: _ContainerShape?
    /// The fold of the display that the window is on.
    var fold = TepFoldingFeature.flat
    var layoutDirection = LayoutDirection.leftToRight
    /// The named spaces around the view, by name.
    var spaces: [String: PositionSource] = [:]
    /// Whether anything asked for a position. Until then the host does not report it.
    private(set) var isUsed = false
    /// Set while the view that reads this is being built, which looks at `isUsed` afterwards.
    var isBuilding = false
    var onFirstUse: (@MainActor () -> Void)?
    var onChange: (@MainActor () -> Void)?
    private var spacesRead: Set<String> = []
    private var readers: [ObjectIdentifier: Reader] = [:]

    private struct Reader { weak var source: PositionSource? }

    /// Whether every position asked for so far has been reported.
    var isComplete: Bool {
        !isUsed || (origin != nil && spacesRead.allSatisfy { spaces[$0] == nil || spaces[$0]?.origin != nil })
    }

    @MainActor
    func update(_ newOrigin: CGPoint) {
        if let origin, abs(origin.x - newOrigin.x) < 0.25, abs(origin.y - newOrigin.y) < 0.25 { return }
        origin = newOrigin
        onChange?()
        readers = readers.filter { $0.value.source != nil }
        for reader in readers.values { reader.source?.onChange?() }
    }

    /// Has everyone who read a position in this space look again.
    @MainActor
    func notifyReaders() {
        for reader in readers.values { reader.source?.onChange?() }
    }

    /// The view's origin in its window or, with a name, in that space. A name no view around this
    /// one has means the window, as in SwiftUI.
    func origin(inSpaceNamed name: String?) -> CGPoint {
        if !isUsed {
            isUsed = true
            if !isBuilding, let onFirstUse { MainActor.assumeIsolated { onFirstUse() } }
        }
        guard let name else { return origin ?? .zero }
        spacesRead.insert(name)
        guard let space = spaces[name] else { return origin ?? .zero }
        space.readers[ObjectIdentifier(self)] = Reader(source: self)
        guard let origin, let spaceOrigin = space.origin else { return .zero }
        return CGPoint(x: origin.x - spaceOrigin.x, y: origin.y - spaceOrigin.y)
    }

    func origin(in space: CoordinateSpace) -> CGPoint {
        switch space {
        case .local: return .zero
        case .global: return origin(inSpaceNamed: nil)
        case .named(let name): return origin(inSpaceNamed: name.description)
        }
    }

    public static func == (lhs: PositionSource, rhs: PositionSource) -> Bool { lhs === rhs }
    public func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }
}

extension ViewNode {
    /// The source for a gesture's or a tap's location. Asks the host for positions if it is needed.
    func positionSource(for spaces: [CoordinateSpace], environment: EnvironmentValues, props: inout WidgetProperties) -> PositionSource {
        let source = positionSource ?? PositionSource()
        positionSource = source
        source.spaces = environment.coordinateSpaces
        source.isBuilding = true
        for space in spaces where space != .local { _ = source.origin(in: space) }
        source.isBuilding = false
        if source.isUsed { props.positionSources = (props.positionSources ?? []) + [source] }
        return source
    }
}

/// `.coordinateSpace(name:)`: the views inside can ask where they are in this one.
public struct CoordinateSpaceView<Content: View>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    let content: Content
    let name: String
    /// Made here, unless whoever made the view wants it too.
    var source: PositionSource?

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        let source = source ?? node.positionSource ?? PositionSource()
        node.positionSource = source
        var environment = environment
        environment.coordinateSpaces[name] = source
        var modifiers = modifiers
        modifiers.positionSources = (modifiers.positionSources ?? []) + [source]
        let childID = node.identity.appending(.slot(0))
        let childNode = reconciler.reconcile(
            view: content,
            existing: node.childrenByIdentity[childID],
            identity: childID,
            environment: environment,
            modifiers: modifiers,
            parent: node
        )
        reconciler.replaceChildren(of: node, with: [childNode])
    }
}
