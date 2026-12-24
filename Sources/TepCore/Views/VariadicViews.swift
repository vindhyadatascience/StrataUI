// _VariadicView, which apps used to take a view builder's content apart before SwiftUI had
// `Group(subviews:)`. It isn't documented by Apple, but common.

public protocol _ViewTraitKey {
    associatedtype Value
    static var defaultValue: Value { get }
}

public extension View {
    /// A value for the `_VariadicView` that this view is a child of.
    nonisolated func _trait<K: _ViewTraitKey>(_ key: K.Type, _ value: K.Value) -> ContainerValueModifierView<Self> {
        nonisolated(unsafe) let value = value
        return ContainerValueModifierView(content: self) { $0.traits[ObjectIdentifier(key)] = value }
    }
}

/// The views in a `_VariadicView.Tree`, one by one.
public struct _VariadicView_Children: RandomAccessCollection, View {
    public struct Element: View, Identifiable {
        nonisolated(unsafe) var subview: Subview

        nonisolated public var id: AnyHashable { AnyHashable(subview.id) }

        /// The ID of the `ForEach` element that this view is for, if it is of this type.
        public func id<ID: Hashable>(as type: ID.Type = ID.self) -> ID? {
            for case .explicit(let id) in subview.id.path.reversed() {
                if let id = id.base.base as? ID { return id }
            }
            return nil
        }

        public subscript<K: _ViewTraitKey>(key: K.Type) -> K.Value {
            get { subview.containerValues.traits[ObjectIdentifier(key)] as? K.Value ?? K.defaultValue }
            set { subview.containerValues.traits[ObjectIdentifier(key)] = newValue }
        }

        public var body: some View { subview }
    }

    nonisolated(unsafe) let subviews: SubviewsCollection

    nonisolated public var startIndex: Int { subviews.startIndex }
    nonisolated public var endIndex: Int { subviews.endIndex }
    nonisolated public subscript(index: Int) -> Element { Element(subview: subviews[index]) }

    public var body: some View { subviews }
}

public protocol _VariadicView_Root {}

/// Makes one view, or several, of the children of a `_VariadicView.Tree`.
public protocol _VariadicView_ViewRoot: _VariadicView_Root {
    associatedtype Body: View
    @ViewBuilder @MainActor func body(children: _VariadicView.Children) -> Body
}

public protocol _VariadicView_UnaryViewRoot: _VariadicView_ViewRoot {}
public protocol _VariadicView_MultiViewRoot: _VariadicView_ViewRoot {}

public enum _VariadicView {
    public typealias Root = _VariadicView_Root
    public typealias ViewRoot = _VariadicView_ViewRoot
    public typealias UnaryViewRoot = _VariadicView_UnaryViewRoot
    public typealias MultiViewRoot = _VariadicView_MultiViewRoot
    public typealias Children = _VariadicView_Children

    public struct Tree<Root: _VariadicView_ViewRoot, Content: View>: View {
        nonisolated(unsafe) public var root: Root
        nonisolated(unsafe) public var content: Content

        nonisolated public init(root: Root, content: Content) {
            self.root = root
            self.content = content
        }

        nonisolated public init(_ root: Root, @ViewBuilder content: () -> Content) {
            self.init(root: root, content: content())
        }

        public var body: some View {
            root.body(children: _VariadicView_Children(subviews: _extractSubviewsCollection(from: content)))
        }
    }
}
