// Table rows with rows below them, and the arrows in the first column that open them.

import Foundation

/// A row of a table, before it is known which rows are open.
public struct _TableRowEntry<Value: Identifiable> {
    let value: Value
    /// Nil if there can't be any below it.
    var children: (@MainActor () -> [_TableRowEntry])?
    /// The app's. The table keeps it for rows without one.
    var isExpanded: Binding<Bool>?
    var extras = _TableRowExtras()
}

/// One that shows.
struct _ShownTableRow<Value> {
    let value: Value
    let extras: _TableRowExtras
    let depth: Int
    /// Nil if it has no arrow.
    let isOpen: Bool?
    let toggle: (@MainActor () -> Void)?
}

/// Which rows without a binding are open. They are closed at first, as in SwiftUI.
@MainActor
final class _OpenTableRows {
    fileprivate var ids: Set<AnyHashable> = []
}

extension _TableRowEntry {
    /// The rows that show, from top to bottom. `sorted` puts those next to each other in order.
    @MainActor
    static func shown(
        _ entries: [_TableRowEntry], open: _OpenTableRows?, depth: Int = 0, sorted: ([_TableRowEntry]) -> [_TableRowEntry] = { $0 },
        changed: @escaping @MainActor () -> Void = {}
    ) -> [_ShownTableRow<Value>] {
        sorted(entries).flatMap { entry -> [_ShownTableRow<Value>] in
            guard let children = entry.children else { return [_ShownTableRow(value: entry.value, extras: entry.extras, depth: depth, isOpen: nil, toggle: nil)] }
            let id = AnyHashable(entry.value.id), binding = entry.isExpanded
            let isOpen = binding?.wrappedValue ?? open?.ids.contains(id) ?? false
            let row = _ShownTableRow(value: entry.value, extras: entry.extras, depth: depth, isOpen: isOpen) {
                if let binding { return binding.wrappedValue = !isOpen }
                if isOpen { open?.ids.remove(id) } else { open?.ids.insert(id) }
                changed()
            }
            return [row] + (isOpen ? shown(children(), open: open, depth: depth + 1, sorted: sorted, changed: changed) : [])
        }
    }

    @MainActor
    static func tree<Data: RandomAccessCollection>(_ data: Data, children: KeyPath<Value, Data?>) -> [_TableRowEntry]
    where Data.Element == Value {
        var rows: [_TableRowEntry] = []
        for value in data {
            var row = _TableRowEntry(value: value)
            if let below = value[keyPath: children] { row.children = { tree(below, children: children) } }
            rows.append(row)
        }
        return rows
    }
}

/// What is in the first column of a table with such rows.
struct _TableOutlineCell: View {
    static let step = 16.0
    let depth: Int
    let isOpen: Bool?
    let toggle: (@MainActor () -> Void)?
    let cell: AnyView

    var body: some View {
        HStack(spacing: 4) {
            Group {
                if let isOpen, let toggle {
                    Button(action: toggle) {
                        Image(systemName: isOpen ? "chevron.down" : "chevron.forward").font(.system(size: 11, weight: .semibold))
                            .frame(width: Self.step, height: Self.step)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(isOpen ? "Collapse" : "Expand")
                } else {
                    Color.clear.frame(width: Self.step, height: Self.step)
                }
            }
            .padding(.leading, Double(depth) * Self.step)
            cell
        }
    }
}

/// A row with rows below it that show while it is expanded.
public struct DisclosureTableRow<Label: TableRowContent, Content: TableRowContent>: View, TableRowContent
    where Label.TableRowValue == Content.TableRowValue {
    nonisolated(unsafe) let label: Label
    nonisolated(unsafe) let content: () -> Content
    /// It is a view only so that `ForEach` can hold it.
    public var body: some View { EmptyView() }
    let isExpanded: Binding<Bool>?

    nonisolated public init<Value: Identifiable>(
        _ value: Value, isExpanded: Binding<Bool>? = nil, @TableRowBuilder<Value> content: @escaping () -> Content
    ) where Label == TableRow<Value>, Value == Content.TableRowValue {
        self.label = TableRow(value)
        self.content = content
        self.isExpanded = isExpanded
    }

    public var _tableRows: [_TableRowEntry<Label.TableRowValue>] {
        label._tableRows.map { row in
            var row = row
            nonisolated(unsafe) let content = content
            row.children = { content()._tableRows }
            row.isExpanded = isExpanded
            return row
        }
    }
}

public extension Table {
    /// Rows whose `children` aren't nil have an arrow that shows those below them.
    nonisolated init<Data: RandomAccessCollection>(
        _ data: Data, children: KeyPath<RowValue, Data?>,
        columnCustomization: Binding<TableColumnCustomization<RowValue>>? = nil,
        @TableColumnBuilder<RowValue> columns: () -> [TableColumn<RowValue>]
    ) where Data.Element == RowValue {
        self.init(tree: data, children: children, selection: .none, sort: .none, customization: columnCustomization, columns: columns())
    }

    nonisolated init<Data: RandomAccessCollection>(
        _ data: Data, children: KeyPath<RowValue, Data?>, selection: Binding<RowValue.ID?>,
        columnCustomization: Binding<TableColumnCustomization<RowValue>>? = nil,
        @TableColumnBuilder<RowValue> columns: () -> [TableColumn<RowValue>]
    ) where Data.Element == RowValue {
        self.init(tree: data, children: children, selection: .single(selection), sort: .none, customization: columnCustomization, columns: columns())
    }

    nonisolated init<Data: RandomAccessCollection>(
        _ data: Data, children: KeyPath<RowValue, Data?>, selection: Binding<Set<RowValue.ID>>,
        columnCustomization: Binding<TableColumnCustomization<RowValue>>? = nil,
        @TableColumnBuilder<RowValue> columns: () -> [TableColumn<RowValue>]
    ) where Data.Element == RowValue {
        self.init(tree: data, children: children, selection: .multiple(selection), sort: .none, customization: columnCustomization, columns: columns())
    }

    nonisolated init<Data: RandomAccessCollection>(
        _ data: Data, children: KeyPath<RowValue, Data?>, sortOrder: Binding<[KeyPathComparator<RowValue>]>,
        columnCustomization: Binding<TableColumnCustomization<RowValue>>? = nil,
        @TableColumnBuilder<RowValue> columns: () -> [TableColumn<RowValue>]
    ) where Data.Element == RowValue {
        self.init(tree: data, children: children, selection: .none, sort: .comparators(sortOrder), customization: columnCustomization, columns: columns())
    }

    nonisolated init<Data: RandomAccessCollection>(
        _ data: Data, children: KeyPath<RowValue, Data?>, selection: Binding<RowValue.ID?>,
        sortOrder: Binding<[KeyPathComparator<RowValue>]>,
        columnCustomization: Binding<TableColumnCustomization<RowValue>>? = nil,
        @TableColumnBuilder<RowValue> columns: () -> [TableColumn<RowValue>]
    ) where Data.Element == RowValue {
        self.init(
            tree: data, children: children, selection: .single(selection), sort: .comparators(sortOrder),
            customization: columnCustomization, columns: columns())
    }

    nonisolated init<Data: RandomAccessCollection>(
        _ data: Data, children: KeyPath<RowValue, Data?>, selection: Binding<Set<RowValue.ID>>,
        sortOrder: Binding<[KeyPathComparator<RowValue>]>,
        columnCustomization: Binding<TableColumnCustomization<RowValue>>? = nil,
        @TableColumnBuilder<RowValue> columns: () -> [TableColumn<RowValue>]
    ) where Data.Element == RowValue {
        self.init(
            tree: data, children: children, selection: .multiple(selection), sort: .comparators(sortOrder),
            customization: columnCustomization, columns: columns())
    }

    nonisolated internal init<Data: RandomAccessCollection>(
        tree data: Data, children: KeyPath<RowValue, Data?>, selection: SelectionMode, sort: SortMode,
        customization: Binding<TableColumnCustomization<RowValue>>?, columns: [TableColumn<RowValue>]
    ) where Data.Element == RowValue {
        nonisolated(unsafe) let data = data, children = children
        self.init(
            content: _TableRows { _TableRowEntry.tree(data, children: children) }, selection: selection, sort: sort,
            customization: customization, columns: columns)
    }
}
