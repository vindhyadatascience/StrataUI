// `.listRowBackground` with a view that isn't a plain color, which hosts draw themselves.

private struct RowBackgroundKey: EnvironmentKey {
    static var defaultValue: AnyView? { nil }
}

extension EnvironmentValues {
    /// Behind the next views that are rows, and not wrappers around rows.
    var rowBackground: AnyView? {
        get { self[RowBackgroundKey.self] }
        set { self[RowBackgroundKey.self] = newValue }
    }
}

/// A view that shows nothing of its own, and may stand for any number of rows.
@MainActor
protocol _RowsWrapper {
    var _holdsRows: Bool { get }
    /// The modifiers of a list's row that are on the row's view, inside a `listRowBackground`.
    func _rowModifiers() -> ModifierContext
}

extension _RowsWrapper {
    var _holdsRows: Bool { true }
    func _rowModifiers() -> ModifierContext { ModifierContext() }
}

extension TupleView: _RowsWrapper {}
extension ForEach: _RowsWrapper {}
extension Section: _RowsWrapper {}
extension Group: _RowsWrapper {}
extension EmptyView: _RowsWrapper {}
extension AnyView: _RowsWrapper {}
extension OptionalView: _RowsWrapper {}
extension ConditionalView: _RowsWrapper {}
extension Optional: _RowsWrapper where Wrapped: View {}
/// The list looks for the tag of a row on its way to it.
extension TaggedView: _RowsWrapper {}

extension ModifierView: _RowsWrapper {
    var _holdsRows: Bool { (content as? any _RowsWrapper)?._holdsRows == true }
    func _rowModifiers() -> ModifierContext {
        var own = (content as? any _RowsWrapper)?._rowModifiers() ?? ModifierContext()
        transform(&own)
        return own
    }
}

extension EnvironmentModifierView: _RowsWrapper {
    var _holdsRows: Bool { (content as? any _RowsWrapper)?._holdsRows == true }
    func _rowModifiers() -> ModifierContext { (content as? any _RowsWrapper)?._rowModifiers() ?? ModifierContext() }
}

/// A row that is as wide as its list, with the space around its content that the host would leave.
struct _RowWithBackground: _BuiltinView {
    typealias Body = Never
    var body: Never { fatalError() }

    let content: AnyView
    let background: AnyView
    let ownModifiers: ModifierContext

    #if os(Android)
    private static let insets = EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16)
    private static let minHeight: CGFloat? = 48
    #else
    private static let insets = EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12)
    private static let minHeight: CGFloat? = nil
    #endif

    func _reconcile(
        into node: ViewNode, reconciler: Reconciler, environment: EnvironmentValues, modifiers: ModifierContext
    ) {
        var environment = environment, modifiers = modifiers
        environment.rowBackground = nil
        let minHeight = environment.minListRowHeight.map { CGFloat($0) } ?? Self.minHeight
        let insets = ownModifiers.listRowInsets ?? modifiers.listRowInsets ?? Self.insets
        modifiers.listRowInsets = EdgeInsets()
        modifiers.hidesSeparatorAbove = ownModifiers.hidesSeparatorAbove ?? modifiers.hidesSeparatorAbove
        modifiers.hidesSeparatorBelow = ownModifiers.hidesSeparatorBelow ?? modifiers.hidesSeparatorBelow
        modifiers.separatorTintAbove = ownModifiers.separatorTintAbove ?? modifiers.separatorTintAbove
        modifiers.separatorTintBelow = ownModifiers.separatorTintBelow ?? modifiers.separatorTintBelow
        let row = ZStack(alignment: .leading, sizedBy: "last") {
            background
            content.padding(insets).frame(maxWidth: .infinity, minHeight: minHeight, alignment: .leading)
        }
        let id = node.identity.appending(.slot(91))
        let child = reconciler.reconcile(
            view: row, existing: node.childrenByIdentity[id], identity: id,
            environment: environment, modifiers: modifiers, parent: node
        )
        reconciler.replaceChildren(of: node, with: [child])
    }
}
