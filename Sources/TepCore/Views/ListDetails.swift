// Spacing and colors between list rows, rows that can be edited through a binding, and section actions.

import Foundation

private struct ListRowSpacingKey: EnvironmentKey { static var defaultValue: CGFloat? { nil } }
private struct MinListHeaderHeightKey: EnvironmentKey { static var defaultValue: CGFloat? { nil } }
private struct ListSectionMarginsKey: EnvironmentKey { static var defaultValue: EdgeInsets? { nil } }
private struct HidesSectionIndexKey: EnvironmentKey { static var defaultValue: Bool { false } }
private struct SidebarRowSizeKey: EnvironmentKey { static var defaultValue: SidebarRowSize { .medium } }

public enum SidebarRowSize: Hashable, Sendable { case small, medium, large }

public extension EnvironmentValues {
    internal(set) var listRowSpacing: CGFloat? {
        get { self[ListRowSpacingKey.self] }
        set { self[ListRowSpacingKey.self] = newValue }
    }
    /// The least height of the headers in lists.
    var defaultMinListHeaderHeight: CGFloat? {
        get { self[MinListHeaderHeightKey.self] }
        set { self[MinListHeaderHeightKey.self] = newValue }
    }
    /// The space around the sections of a list, beside what they have in any case.
    internal var listSectionMargins: EdgeInsets? {
        get { self[ListSectionMarginsKey.self] }
        set { self[ListSectionMarginsKey.self] = newValue }
    }
    internal var hidesSectionIndex: Bool {
        get { self[HidesSectionIndexKey.self] }
        set { self[HidesSectionIndexKey.self] = newValue }
    }
    /// No other platform has a setting for this.
    var sidebarRowSize: SidebarRowSize {
        get { self[SidebarRowSizeKey.self] }
        set { self[SidebarRowSizeKey.self] = newValue }
    }
}

/// The color of the icons in a list's labels.
public struct ListItemTint: Sendable {
    let color: Color
    public static func fixed(_ tint: Color) -> ListItemTint { ListItemTint(color: tint) }
    public static func preferred(_ tint: Color) -> ListItemTint { ListItemTint(color: tint) }
    public static let monochrome = ListItemTint(color: .primary)
}

private struct ListItemTintKey: EnvironmentKey { static var defaultValue: ListItemTint? { nil } }

extension EnvironmentValues {
    var listItemTint: ListItemTint? {
        get { self[ListItemTintKey.self] }
        set { self[ListItemTintKey.self] = newValue }
    }
}

public extension View {
    /// The space between the rows of the lists in this view.
    nonisolated func listRowSpacing(_ spacing: CGFloat?) -> some View {
        #if os(Windows)
        _hasNoEffectYet()
        #endif
        return transformEnvironment(\.listRowSpacing) { $0 = spacing }
    }

    /// The color of the lines above and below a row, where the list's style has lines.
    nonisolated func listRowSeparatorTint(_ color: Color?, edges: VerticalEdge.Set = .all) -> ModifierView<Self> {
        #if os(Windows)
        _hasNoEffectYet()
        #endif
        return ModifierView(content: self) {
            if edges.contains(.top) { $0.separatorTintAbove = $0.separatorTintAbove ?? color?.value }
            if edges.contains(.bottom) { $0.separatorTintBelow = $0.separatorTintBelow ?? color?.value }
        }
    }

    /// No platform draws lines around sections, so there is nothing to color.
    nonisolated func listSectionSeparatorTint(_ color: Color?, edges: VerticalEdge.Set = .all) -> Self { self }

    nonisolated func listItemTint(_ tint: ListItemTint?) -> some View { transformEnvironment(\.listItemTint) { $0 = tint } }

    @_disfavoredOverload
    nonisolated func listItemTint(_ tint: Color?) -> some View { listItemTint(tint.map { .fixed($0) }) }

    /// The space around sections in a list. Without a length they have that of the list's style.
    nonisolated func listSectionMargins(_ edges: Edge.Set = .all, _ length: CGFloat?) -> some View {
        transformEnvironment(\.listSectionMargins) { margins in
            // The innermost one counts, and it is evaluated last.
            var all = margins ?? .zero
            if edges.contains(.top) { all.top = length ?? 0 }
            if edges.contains(.leading) { all.leading = length ?? 0 }
            if edges.contains(.bottom) { all.bottom = length ?? 0 }
            if edges.contains(.trailing) { all.trailing = length ?? 0 }
            margins = all == .zero ? nil : all
        }
    }

    /// Lists whose sections have labels show them unless this is `.hidden`, on Android as on the iPhone. Desktops have no such index.
    nonisolated func listSectionIndexVisibility(_ visibility: Visibility) -> some View {
        transformEnvironment(\.hidesSectionIndex) { $0 = visibility == .hidden }
    }

    /// What stands for a section in the index at the side of its list.
    nonisolated func sectionIndexLabel(_ label: Text?) -> ModifierView<Self> { sectionIndexLabel(label?.content) }
    @_disfavoredOverload
    nonisolated func sectionIndexLabel<S: StringProtocol>(_ label: S?) -> ModifierView<Self> {
        let label = label.map { String($0) }
        return ModifierView(content: self) { if $0.sectionIndexLabel == nil { $0.sectionIndexLabel = label } }
    }

    nonisolated func typeSelectEquivalent(_ text: Text?) -> Self {
        if text != nil { _hasNoEffectYet() }
        return self
    }

    @_disfavoredOverload
    nonisolated func typeSelectEquivalent<S: StringProtocol>(_ string: S) -> Self { typeSelectEquivalent(Text(verbatim: String(string))) }

    /// `.swipeActions` works in any container here, so there is nothing to turn on.
    nonisolated func swipeActionsContainer() -> Self { self }

    /// For sections, which `Section.sectionActions` handles.
    @_disfavoredOverload
    nonisolated func sectionActions<Actions: View>(@ViewBuilder content: () -> Actions) -> Self {
        _hasNoEffectYet()
        return self
    }
}

/// The rows of a section, and its actions below them.
public struct _RowsAndActions<Rows: View, Actions: View>: View {
    nonisolated(unsafe) let rows: Rows
    nonisolated(unsafe) let actions: Actions

    public var body: some View {
        rows
        actions
    }
}

public extension Section {
    /// Actions are rows at the end of the section, as on iOS.
    nonisolated func sectionActions<Actions: View>(
        @ViewBuilder content actions: () -> Actions
    ) -> Section<Parent, _RowsAndActions<Content, Actions>, Footer> {
        replacingContent { _RowsAndActions(rows: $0, actions: actions()) }
    }
}

// MARK: - Editing through a binding

/// A view made of data, such as `ForEach`.
public protocol DynamicViewContent<Data>: View {
    associatedtype Data: Collection
    @MainActor var data: Data { get }
}

extension ForEach: DynamicViewContent {}
extension OnDeleteModifierView: DynamicViewContent where Content: DynamicViewContent {
    public var data: Content.Data { content.data }
}
extension OnMoveModifierView: DynamicViewContent where Content: DynamicViewContent {
    public var data: Content.Data { content.data }
}

/// How the rows of a list or a `ForEach` over a binding can be edited.
public struct EditActions<Data>: OptionSet, Sendable {
    public let rawValue: Int
    nonisolated public init(rawValue: Int) { self.rawValue = rawValue }
    nonisolated public static var delete: EditActions { EditActions(rawValue: 1) }
    nonisolated public static var move: EditActions { EditActions(rawValue: 2) }
    nonisolated public static var all: EditActions { [.delete, .move] }
}

public typealias _EditableRows<Items: MutableCollection & RandomAccessCollection, ID: Hashable, Row: View> =
    OnMoveModifierView<OnDeleteModifierView<ForEach<[_IndexedBindingElement<Items.Index, ID>], ID, Row>>>

nonisolated private func editableRows<Items: MutableCollection & RandomAccessCollection & RangeReplaceableCollection, ID: Hashable, Row: View>(
    _ items: Binding<Items>, id: KeyPath<Items.Element, ID>, _ actions: EditActions<Items>, row: @escaping (Binding<Items.Element>) -> Row
) -> _EditableRows<Items, ID, Row> {
    let delete: @MainActor (IndexSet) -> Void = { places in
        var kept = Items()
        for (place, item) in items.wrappedValue.enumerated() where !places.contains(place) { kept.append(item) }
        items.wrappedValue = kept
    }
    let move: @MainActor (IndexSet, Int) -> Void = { places, destination in
        let all = Array(items.wrappedValue)
        let others = all.indices.filter { !places.contains($0) }
        var moved = Items()
        for place in others where place < destination { moved.append(all[place]) }
        for place in places { moved.append(all[place]) }
        for place in others where place >= destination { moved.append(all[place]) }
        items.wrappedValue = moved
    }
    return OnMoveModifierView(
        content: OnDeleteModifierView(content: ForEach(items, id: id, content: row), action: actions.contains(.delete) ? delete : nil),
        action: actions.contains(.move) ? move : nil)
}

public extension ForEach {
    /// Rows that people can delete and move, which changes the collection.
    nonisolated init<Items: MutableCollection & RandomAccessCollection & RangeReplaceableCollection, ItemID: Hashable, Row: View>(
        _ data: Binding<Items>, id: KeyPath<Items.Element, ItemID>, editActions: EditActions<Items>,
        @ViewBuilder content: @escaping (Binding<Items.Element>) -> Row
    ) where Data == CollectionOfOne<Int>, ID == Int, Content == _EditableRows<Items, ItemID, Row> {
        nonisolated(unsafe) let rows = editableRows(data, id: id, editActions, row: content)
        self.init(CollectionOfOne(0), id: \.self) { _ in rows }
    }

    nonisolated init<Items: MutableCollection & RandomAccessCollection & RangeReplaceableCollection, Row: View>(
        _ data: Binding<Items>, editActions: EditActions<Items>, @ViewBuilder content: @escaping (Binding<Items.Element>) -> Row
    ) where Items.Element: Identifiable, Data == CollectionOfOne<Int>, ID == Int, Content == _EditableRows<Items, Items.Element.ID, Row> {
        self.init(data, id: \.id, editActions: editActions, content: content)
    }
}

public extension List {
    nonisolated init<Items: MutableCollection & RandomAccessCollection & RangeReplaceableCollection, Row: View>(
        _ data: Binding<Items>, editActions: EditActions<Items>, @ViewBuilder rowContent: @escaping (Binding<Items.Element>) -> Row
    ) where SelectionValue == Never, Items.Element: Identifiable, Content == _EditableRows<Items, Items.Element.ID, Row> {
        self.init { editableRows(data, id: \.id, editActions, row: rowContent) }
    }

    nonisolated init<Items: MutableCollection & RandomAccessCollection & RangeReplaceableCollection, ID: Hashable, Row: View>(
        _ data: Binding<Items>, id: KeyPath<Items.Element, ID>, editActions: EditActions<Items>,
        @ViewBuilder rowContent: @escaping (Binding<Items.Element>) -> Row
    ) where SelectionValue == Never, Content == _EditableRows<Items, ID, Row> {
        self.init { editableRows(data, id: id, editActions, row: rowContent) }
    }

    nonisolated init<Items: MutableCollection & RandomAccessCollection & RangeReplaceableCollection, Row: View>(
        _ data: Binding<Items>, editActions: EditActions<Items>, selection: Binding<SelectionValue?>,
        @ViewBuilder rowContent: @escaping (Binding<Items.Element>) -> Row
    ) where Items.Element: Identifiable, Content == _EditableRows<Items, Items.Element.ID, Row> {
        self.init(selection: selection) { editableRows(data, id: \.id, editActions, row: rowContent) }
    }

    nonisolated init<Items: MutableCollection & RandomAccessCollection & RangeReplaceableCollection, Row: View>(
        _ data: Binding<Items>, editActions: EditActions<Items>, selection: Binding<Set<SelectionValue>>,
        @ViewBuilder rowContent: @escaping (Binding<Items.Element>) -> Row
    ) where Items.Element: Identifiable, Content == _EditableRows<Items, Items.Element.ID, Row> {
        self.init(selection: selection) { editableRows(data, id: \.id, editActions, row: rowContent) }
    }
}
