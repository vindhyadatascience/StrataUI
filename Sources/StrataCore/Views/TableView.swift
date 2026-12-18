// Virtualized desktop-first `Table` and `TableColumn` views with SwiftUI-compatible syntax.
//
// Only rows inside the active viewport window (`visibleRange`, defaulting to a bounded
// virtualized window) are reconciled into live native widgets, preventing O(N) widget
// allocation overhead on large datasets (10k+ rows).

@MainActor
public struct TableColumn<RowValue> {
    public let title: String
    let cellView: @MainActor (RowValue) -> AnyView

    public init<Content: View>(
        _ title: String,
        @ViewBuilder content: @escaping @MainActor (RowValue) -> Content
    ) {
        self.title = title
        self.cellView = { row in AnyView(content(row)) }
    }

    public init(_ title: String, value keyPath: KeyPath<RowValue, String>) {
        self.title = title
        self.cellView = { row in AnyView(Text(row[keyPath: keyPath])) }
    }
}

@resultBuilder
@MainActor
public enum TableColumnBuilder<RowValue> {
    public static func buildExpression(_ expression: TableColumn<RowValue>) -> TableColumn<RowValue> {
        expression
    }

    public static func buildBlock(_ columns: TableColumn<RowValue>...) -> [TableColumn<RowValue>] {
        columns
    }

    public static func buildArray(_ components: [[TableColumn<RowValue>]]) -> [TableColumn<RowValue>] {
        components.flatMap { $0 }
    }
}

public struct Table<RowValue: Identifiable>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    public let rows: [RowValue]
    public let columns: [TableColumn<RowValue>]
    private let selection: Binding<RowValue.ID?>?
    public let visibleRange: Range<Int>?
    public let defaultWindowSize: Int

    public init(
        _ rows: [RowValue],
        selection: Binding<RowValue.ID?>? = nil,
        visibleRange: Range<Int>? = nil,
        defaultWindowSize: Int = 50,
        @TableColumnBuilder<RowValue> columns: () -> [TableColumn<RowValue>]
    ) {
        self.rows = rows
        self.selection = selection
        self.visibleRange = visibleRange
        self.defaultWindowSize = max(1, defaultWindowSize)
        self.columns = columns()
    }

    /// Computes the clamped virtualized slice of rows to materialize into live widgets.
    public var materializedRange: Range<Int> {
        guard !rows.isEmpty else { return 0..<0 }
        if let visibleRange {
            let lo = min(max(0, visibleRange.lowerBound), rows.count)
            let hi = min(max(lo, visibleRange.upperBound), rows.count)
            return lo..<hi
        }
        return 0..<min(rows.count, defaultWindowSize)
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        let range = materializedRange
        var props = WidgetProperties()
        props.columnTitles = columns.map(\.title)
        props.totalRowCount = rows.count
        props.visibleRowStart = range.lowerBound
        props.visibleRowEnd = range.upperBound
        modifiers.applying(to: &props, environment: environment)

        let selectedID = selection?.wrappedValue
        let selectionBinding = selection
        let visibleRows = Array(rows[range])

        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .table, properties: props),
            selectionChanged: selectionBinding.map { binding in
                { @MainActor visibleIdx in
                    if visibleIdx >= 0 && visibleIdx < visibleRows.count {
                        binding.wrappedValue = visibleRows[visibleIdx].id
                    }
                }
            }
        )

        var rowNodes: [ViewNode] = []
        rowNodes.reserveCapacity(visibleRows.count)

        for row in visibleRows {
            let rowID = node.identity.appending(.explicit(AnyHashableSendable(row.id)))
            let isRowSelected = (selectedID == row.id)
            let rowView = _TableRowView(
                row: row,
                columns: columns,
                isSelected: isRowSelected,
                onSelect: selectionBinding.map { binding in
                    { @MainActor in binding.wrappedValue = row.id }
                }
            )
            let rowNode = reconciler.reconcile(
                view: rowView,
                existing: node.childrenByIdentity[rowID],
                identity: rowID,
                environment: environment,
                modifiers: ModifierContext(),
                parent: node
            )
            rowNodes.append(rowNode)
        }

        reconciler.attachChildren(rowNodes, to: node)
    }
}

private struct _TableRowView<RowValue>: _BuiltinView {
    typealias Body = Never
    var body: Never { fatalError() }

    let row: RowValue
    let columns: [TableColumn<RowValue>]
    let isSelected: Bool
    let onSelect: (@MainActor () -> Void)?

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        var props = WidgetProperties()
        props.isSelected = isSelected
        modifiers.applying(to: &props, environment: environment)
        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .tableRow, properties: props),
            action: onSelect
        )

        var cellNodes: [ViewNode] = []
        cellNodes.reserveCapacity(columns.count)
        for (idx, col) in columns.enumerated() {
            let cellID = node.identity.appending(.slot(idx))
            let cellNode = reconciler.reconcile(
                view: col.cellView(row),
                existing: node.childrenByIdentity[cellID],
                identity: cellID,
                environment: environment,
                modifiers: ModifierContext(),
                parent: node
            )
            cellNodes.append(cellNode)
        }
        reconciler.attachChildren(cellNodes, to: node)
    }
}
