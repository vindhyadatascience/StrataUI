// Virtualized desktop-first `Table` and `TableColumn` views with SwiftUI-compatible syntax,
// single & multi-selection (`Set<ID>`), and column sorting (`SortOrder` / `TableSortDescriptor`).
//
// Only rows inside the active viewport window (`visibleRange`, defaulting to a bounded
// virtualized window) are reconciled into live native widgets, preventing O(N) widget
// allocation overhead on large datasets (10k+ rows).

public enum TableSortOrder: String, Equatable, Hashable, Sendable {
    case forward
    case reverse

    public mutating func toggle() {
        self = (self == .forward) ? .reverse : .forward
    }
}

public struct TableSortDescriptor<RowValue>: Equatable {
    public let columnTitle: String
    public var order: TableSortOrder
    private let areInIncreasingOrder: (RowValue, RowValue) -> Bool

    nonisolated public init(
        columnTitle: String,
        order: TableSortOrder = .forward,
        comparator: @escaping (RowValue, RowValue) -> Bool
    ) {
        self.columnTitle = columnTitle
        self.order = order
        self.areInIncreasingOrder = comparator
    }

    nonisolated public init<Value: Comparable>(
        _ keyPath: KeyPath<RowValue, Value>,
        columnTitle: String = "",
        order: TableSortOrder = .forward
    ) {
        self.columnTitle = columnTitle
        self.order = order
        self.areInIncreasingOrder = { lhs, rhs in
            lhs[keyPath: keyPath] < rhs[keyPath: keyPath]
        }
    }

    public func isOrderedBefore(_ lhs: RowValue, _ rhs: RowValue) -> Bool {
        switch order {
        case .forward:
            return areInIncreasingOrder(lhs, rhs)
        case .reverse:
            return areInIncreasingOrder(rhs, lhs)
        }
    }

    public static func == (lhs: TableSortDescriptor<RowValue>, rhs: TableSortDescriptor<RowValue>) -> Bool {
        lhs.columnTitle == rhs.columnTitle && lhs.order == rhs.order
    }
}

@MainActor
public struct TableColumn<RowValue> {
    public let title: String
    let cellView: @MainActor (RowValue) -> AnyView
    nonisolated(unsafe) let comparator: ((RowValue, RowValue) -> Bool)?

    nonisolated public init<Content: View>(
        _ title: String,
        @ViewBuilder content: @escaping @MainActor (RowValue) -> Content
    ) {
        self.title = title
        self.cellView = { row in AnyView(content(row)) }
        self.comparator = nil
    }

    nonisolated public init<Value: Comparable, Content: View>(
        _ title: String,
        value keyPath: KeyPath<RowValue, Value>,
        @ViewBuilder content: @escaping @MainActor (RowValue) -> Content
    ) {
        self.title = title
        self.cellView = { row in AnyView(content(row)) }
        self.comparator = { lhs, rhs in lhs[keyPath: keyPath] < rhs[keyPath: keyPath] }
    }

    nonisolated public init(_ title: String, value keyPath: KeyPath<RowValue, String>) {
        // KeyPaths are immutable; this one is shared by the main-actor cell closure and the
        // nonisolated comparator.
        nonisolated(unsafe) let keyPath = keyPath
        self.title = title
        self.cellView = { row in AnyView(Text(row[keyPath: keyPath])) }
        self.comparator = { lhs, rhs in lhs[keyPath: keyPath] < rhs[keyPath: keyPath] }
    }
}

// Only assembles an array, so (like SwiftUI's builders) it needs no actor isolation.
@resultBuilder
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

    private enum SelectionMode {
        case none
        case single(Binding<RowValue.ID?>)
        case multiple(Binding<Set<RowValue.ID>>)
    }

    nonisolated(unsafe) public let rows: [RowValue]
    public let columns: [TableColumn<RowValue>]
    private let selectionMode: SelectionMode
    private let sortOrder: Binding<[TableSortDescriptor<RowValue>]>?
    public let visibleRange: Range<Int>?
    public let defaultWindowSize: Int

    nonisolated public init(
        _ rows: [RowValue],
        selection: Binding<RowValue.ID?>? = nil,
        sortOrder: Binding<[TableSortDescriptor<RowValue>]>? = nil,
        visibleRange: Range<Int>? = nil,
        defaultWindowSize: Int = 50,
        @TableColumnBuilder<RowValue> columns: () -> [TableColumn<RowValue>]
    ) {
        self.rows = rows
        self.selectionMode = selection.map { .single($0) } ?? .none
        self.sortOrder = sortOrder
        self.visibleRange = visibleRange
        self.defaultWindowSize = max(1, defaultWindowSize)
        self.columns = columns()
    }

    nonisolated public init(
        _ rows: [RowValue],
        selection: Binding<Set<RowValue.ID>>,
        sortOrder: Binding<[TableSortDescriptor<RowValue>]>? = nil,
        visibleRange: Range<Int>? = nil,
        defaultWindowSize: Int = 50,
        @TableColumnBuilder<RowValue> columns: () -> [TableColumn<RowValue>]
    ) {
        self.rows = rows
        self.selectionMode = .multiple(selection)
        self.sortOrder = sortOrder
        self.visibleRange = visibleRange
        self.defaultWindowSize = max(1, defaultWindowSize)
        self.columns = columns()
    }

    private var effectiveRows: [RowValue] {
        guard let descriptors = sortOrder?.wrappedValue, !descriptors.isEmpty else {
            return rows
        }
        return rows.sorted { lhs, rhs in
            for desc in descriptors {
                if desc.isOrderedBefore(lhs, rhs) { return true }
                if desc.isOrderedBefore(rhs, lhs) { return false }
            }
            return false
        }
    }

    /// Computes the clamped virtualized slice of rows to materialize into live widgets.
    public var materializedRange: Range<Int> {
        let total = rows.count
        guard total > 0 else { return 0..<0 }
        if let visibleRange {
            let lo = min(max(0, visibleRange.lowerBound), total)
            let hi = min(max(lo, visibleRange.upperBound), total)
            return lo..<hi
        }
        return 0..<min(total, defaultWindowSize)
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        let orderedRows = effectiveRows
        let range = materializedRange
        var props = WidgetProperties()
        props.columnTitles = columns.map(\.title)
        props.totalRowCount = orderedRows.count
        props.visibleRowStart = range.lowerBound
        props.visibleRowEnd = range.upperBound

        if let primarySort = sortOrder?.wrappedValue.first {
            props.sortColumnIndex = columns.firstIndex(where: { $0.title == primarySort.columnTitle })
            props.sortAscending = (primarySort.order == .forward)
        }
        modifiers.applying(to: &props, environment: environment)

        let visibleRows = Array(orderedRows[range])

        let tableSelectionHandler: (@MainActor (Int) -> Void)?
        switch selectionMode {
        case .none:
            tableSelectionHandler = nil
        case .single(let binding):
            tableSelectionHandler = { visibleIdx in
                if visibleIdx >= 0 && visibleIdx < visibleRows.count {
                    binding.wrappedValue = visibleRows[visibleIdx].id
                }
            }
        case .multiple(let binding):
            tableSelectionHandler = { visibleIdx in
                guard visibleIdx >= 0 && visibleIdx < visibleRows.count else { return }
                let rowID = visibleRows[visibleIdx].id
                var next = binding.wrappedValue
                if next.contains(rowID) {
                    next.remove(rowID)
                } else {
                    next.insert(rowID)
                }
                binding.wrappedValue = next
            }
        }

        // Column header sort action on table widget (doubleChanged carries column index to toggle sort)
        let sortBinding = sortOrder
        let cols = columns
        let columnSortHandler: (@MainActor (Double) -> Void)? = if let sortBinding {
            { @MainActor rawIdx in
                let colIdx = Int(rawIdx.rounded())
                guard colIdx >= 0 && colIdx < cols.count, let comparator = cols[colIdx].comparator else { return }
                let colTitle = cols[colIdx].title
                if let current = sortBinding.wrappedValue.first, current.columnTitle == colTitle {
                    let toggled: TableSortOrder = (current.order == .forward) ? .reverse : .forward
                    sortBinding.wrappedValue = [TableSortDescriptor(columnTitle: colTitle, order: toggled, comparator: comparator)]
                } else {
                    sortBinding.wrappedValue = [TableSortDescriptor(columnTitle: colTitle, order: .forward, comparator: comparator)]
                }
            }
        } else {
            nil
        }

        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .table, properties: props),
            doubleChanged: columnSortHandler,
            selectionChanged: tableSelectionHandler
        )

        var rowNodes: [ViewNode] = []
        rowNodes.reserveCapacity(visibleRows.count)

        for row in visibleRows {
            let rowID = node.identity.appending(.explicit(AnyHashableSendable(row.id)))
            let isRowSelected: Bool
            let onSelect: (@MainActor () -> Void)?
            switch selectionMode {
            case .none:
                isRowSelected = false
                onSelect = nil
            case .single(let binding):
                isRowSelected = (binding.wrappedValue == row.id)
                onSelect = { binding.wrappedValue = row.id }
            case .multiple(let binding):
                isRowSelected = binding.wrappedValue.contains(row.id)
                onSelect = {
                    var next = binding.wrappedValue
                    if next.contains(row.id) {
                        next.remove(row.id)
                    } else {
                        next.insert(row.id)
                    }
                    binding.wrappedValue = next
                }
            }

            let rowView = _TableRowView(
                row: row,
                columns: columns,
                isSelected: isRowSelected,
                onSelect: onSelect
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
