import Foundation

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

/// Which columns of a `Table(…, columnCustomization:)` the user has shown or hidden, keyed by each
/// column's `.customizationID`. Store it in `@State` (or `@SceneStorage`) to keep the choice.
public struct TableColumnCustomization<RowValue>: Equatable, Sendable {
    private var visibilityByID: [String: Visibility] = [:]

    nonisolated public init() {}

    /// The column's visibility as customized; `.automatic` means the column's default.
    public subscript(visibility id: String) -> Visibility {
        get { visibilityByID[id] ?? .automatic }
        set { visibilityByID[id] = newValue == .automatic ? nil : newValue }
    }

    public mutating func resetVisibility() { visibilityByID = [:] }
}

/// A column the user can show or hide (sent to backends for their column menu).
public struct TableColumnState: Hashable, Sendable {
    public let id: String
    public let title: String
    public let isVisible: Bool
}

/// Key paths never change, so they can be shared, which `KeyPath`'s type doesn't say.
private func sendable<Root, Value>(_ keyPath: KeyPath<Root, Value>) -> any KeyPath<Root, Value> & Sendable {
    unsafeBitCast(keyPath, to: (any KeyPath<Root, Value> & Sendable).self)
}

@MainActor
public struct TableColumn<RowValue> {
    public let title: String
    let cellView: @MainActor (RowValue) -> AnyView
    nonisolated(unsafe) let comparator: ((RowValue, RowValue) -> Bool)?
    /// For a table whose `sortOrder` is made of these, as in SwiftUI.
    nonisolated(unsafe) var keyPathComparator: KeyPathComparator<RowValue>?
    /// `.customizationID(_:)`: lets `TableColumnCustomization` show or hide the column.
    public var customizationID: String?
    /// `.defaultVisibility(_:)`: shown unless customized otherwise.
    public var defaultVisibility: Visibility = .automatic
    /// `.width(_:)` / `.width(min:ideal:max:)`: the column's width (nil shares the free width).
    public var width: Double?
    public var minWidth: Double?
    public var maxWidth: Double?

    var alignment: TableColumnAlignment = .automatic

    /// Of the cells in the column. Its title stays where the host puts titles.
    nonisolated public func alignment(_ alignment: TableColumnAlignment) -> TableColumn {
        var column = self
        column.alignment = alignment
        return column
    }

    func cell(for row: RowValue) -> AnyView {
        guard let side = alignment.horizontal else { return cellView(row) }
        return AnyView(cellView(row).frame(maxWidth: .infinity, alignment: Alignment(horizontal: side, vertical: .center)))
    }

    nonisolated public func customizationID(_ id: String) -> TableColumn {
        var column = self
        column.customizationID = id
        return column
    }

    nonisolated public func defaultVisibility(_ visibility: Visibility) -> TableColumn {
        var column = self
        column.defaultVisibility = visibility
        return column
    }

    nonisolated public func width(_ width: CGFloat) -> TableColumn {
        var column = self
        column.width = Double(width)
        return column
    }

    nonisolated public func width(min: CGFloat? = nil, ideal: CGFloat? = nil, max: CGFloat? = nil) -> TableColumn {
        var column = self
        column.minWidth = min.map(Double.init)
        column.width = ideal.map(Double.init)
        column.maxWidth = max.map(Double.init)
        return column
    }

    /// Shown, given the table's customization (only a column with a customizationID can be customized).
    func isVisible(in customization: TableColumnCustomization<RowValue>?) -> Bool {
        if let customizationID, let customization, customization[visibility: customizationID] != .automatic {
            return customization[visibility: customizationID] != .hidden
        }
        return defaultVisibility != .hidden
    }

    @_disfavoredOverload
    nonisolated public init<Content: View>(
        _ title: String,
        @ViewBuilder content: @escaping @MainActor (RowValue) -> Content
    ) {
        self.title = title
        self.cellView = { row in AnyView(content(row)) }
        self.comparator = nil
    }

    @_disfavoredOverload
    nonisolated public init<Value: Comparable, Content: View>(
        _ title: String,
        value keyPath: KeyPath<RowValue, Value>,
        @ViewBuilder content: @escaping @MainActor (RowValue) -> Content
    ) {
        self.title = title
        self.cellView = { row in AnyView(content(row)) }
        self.comparator = { lhs, rhs in lhs[keyPath: keyPath] < rhs[keyPath: keyPath] }
        self.keyPathComparator = if let text = keyPath as? KeyPath<RowValue, String> {
            KeyPathComparator(sendable(text))
        } else {
            KeyPathComparator(sendable(keyPath))
        }
    }

    /// A column sorted by a comparator of its own, for values that aren't `Comparable`.
    @_disfavoredOverload
    nonisolated public init<Value, Comparator: SortComparator, Content: View>(
        _ title: String,
        value keyPath: KeyPath<RowValue, Value>,
        comparator: Comparator,
        @ViewBuilder content: @escaping @MainActor (RowValue) -> Content
    ) where Comparator.Compared == Value {
        self.title = title
        self.cellView = { row in AnyView(content(row)) }
        self.comparator = { lhs, rhs in
            comparator.compare(lhs[keyPath: keyPath], rhs[keyPath: keyPath]) == .orderedAscending
        }
        self.keyPathComparator = KeyPathComparator(sendable(keyPath), comparator: comparator)
    }

    @_disfavoredOverload
    nonisolated public init(_ title: String, value keyPath: KeyPath<RowValue, String>) {
        // KeyPaths are immutable; this one is shared by the main-actor cell closure and the
        // nonisolated comparator.
        nonisolated(unsafe) let keyPath = keyPath
        self.title = title
        self.cellView = { row in AnyView(Text(row[keyPath: keyPath])) }
        self.comparator = { lhs, rhs in lhs[keyPath: keyPath] < rhs[keyPath: keyPath] }
        self.keyPathComparator = KeyPathComparator(sendable(keyPath))
    }
}

// Only assembles an array, so (like SwiftUI's builders) it needs no actor isolation.
@resultBuilder
public enum TableColumnBuilder<RowValue> {
    public static func buildExpression(_ expression: TableColumn<RowValue>) -> [TableColumn<RowValue>] { [expression] }
    public static func buildExpression<Data: RandomAccessCollection, ID: Hashable>(
        _ expression: TableColumnForEach<Data, ID, RowValue>
    ) -> [TableColumn<RowValue>] { expression.columns }

    public static func buildBlock(_ columns: [TableColumn<RowValue>]...) -> [TableColumn<RowValue>] { columns.flatMap { $0 } }
    public static func buildArray(_ components: [[TableColumn<RowValue>]]) -> [TableColumn<RowValue>] { components.flatMap { $0 } }
    public static func buildOptional(_ component: [TableColumn<RowValue>]?) -> [TableColumn<RowValue>] { component ?? [] }
    public static func buildEither(first component: [TableColumn<RowValue>]) -> [TableColumn<RowValue>] { component }
    public static func buildEither(second component: [TableColumn<RowValue>]) -> [TableColumn<RowValue>] { component }
    public static func buildLimitedAvailability(_ component: [TableColumn<RowValue>]) -> [TableColumn<RowValue>] { component }
}

/// Columns made from data.
public struct TableColumnForEach<Data: RandomAccessCollection, ID: Hashable, RowValue> {
    nonisolated(unsafe) let columns: [TableColumn<RowValue>]

    nonisolated public init(
        _ data: Data, id: KeyPath<Data.Element, ID>, @TableColumnBuilder<RowValue> content: (Data.Element) -> [TableColumn<RowValue>]
    ) {
        columns = data.flatMap { content($0) }
    }

    nonisolated public init(
        _ data: Data, @TableColumnBuilder<RowValue> content: (Data.Element) -> [TableColumn<RowValue>]
    ) where Data.Element: Identifiable, ID == Data.Element.ID {
        columns = data.flatMap { content($0) }
    }
}

public struct TableColumnAlignment: Hashable, Sendable {
    private let name: String
    public static let automatic = TableColumnAlignment(name: "automatic")
    public static let leading = TableColumnAlignment(name: "leading")
    public static let center = TableColumnAlignment(name: "center")
    public static let trailing = TableColumnAlignment(name: "trailing")
    public static let numeric = TableColumnAlignment(name: "numeric")
    public static func numeric(_ numberingSystem: Locale.NumberingSystem) -> TableColumnAlignment { .numeric }

    var horizontal: HorizontalAlignment? {
        switch name {
        case "leading": .leading
        case "center": .center
        case "trailing", "numeric": .trailing
        default: nil
        }
    }
}

public struct Table<RowValue: Identifiable>: _BuiltinView {
    public typealias Body = Never
    public var body: Never { fatalError() }

    enum SelectionMode {
        case none
        case single(Binding<RowValue.ID?>)
        case multiple(Binding<Set<RowValue.ID>>)
    }

    enum SortMode {
        case none
        /// The table sorts its rows.
        case descriptors(Binding<[TableSortDescriptor<RowValue>]>)
        /// The app sorts them, as in SwiftUI.
        case comparators(Binding<[KeyPathComparator<RowValue>]>)
    }

    /// Without those below rows that only the table itself opens.
    public var rows: [RowValue] { _TableRowEntry.shown(makeRows(), open: nil).map(\.value) }
    private let makeRows: @MainActor () -> [_TableRowEntry<RowValue>]
    public let columns: [TableColumn<RowValue>]
    private let selectionMode: SelectionMode
    private let sort: SortMode
    private let columnCustomization: Binding<TableColumnCustomization<RowValue>>?
    public let visibleRange: Range<Int>?
    public let defaultWindowSize: Int

    nonisolated public init(
        _ rows: [RowValue],
        selection: Binding<RowValue.ID?>? = nil,
        sortOrder: Binding<[TableSortDescriptor<RowValue>]>? = nil,
        columnCustomization: Binding<TableColumnCustomization<RowValue>>? = nil,
        visibleRange: Range<Int>? = nil,
        defaultWindowSize: Int = 50,
        @TableColumnBuilder<RowValue> columns: () -> [TableColumn<RowValue>]
    ) {
        nonisolated(unsafe) let rows = rows
        self.makeRows = { rows.map { _TableRowEntry(value: $0) } }
        self.selectionMode = selection.map { .single($0) } ?? .none
        self.sort = sortOrder.map { .descriptors($0) } ?? .none
        self.columnCustomization = columnCustomization
        self.visibleRange = visibleRange
        self.defaultWindowSize = max(1, defaultWindowSize)
        self.columns = columns()
    }

    nonisolated public init(
        _ rows: [RowValue],
        selection: Binding<Set<RowValue.ID>>,
        sortOrder: Binding<[TableSortDescriptor<RowValue>]>? = nil,
        columnCustomization: Binding<TableColumnCustomization<RowValue>>? = nil,
        visibleRange: Range<Int>? = nil,
        defaultWindowSize: Int = 50,
        @TableColumnBuilder<RowValue> columns: () -> [TableColumn<RowValue>]
    ) {
        nonisolated(unsafe) let rows = rows
        self.makeRows = { rows.map { _TableRowEntry(value: $0) } }
        self.selectionMode = .multiple(selection)
        self.sort = sortOrder.map { .descriptors($0) } ?? .none
        self.columnCustomization = columnCustomization
        self.visibleRange = visibleRange
        self.defaultWindowSize = max(1, defaultWindowSize)
        self.columns = columns()
    }

    nonisolated init<Rows: TableRowContent>(
        content: Rows, selection: SelectionMode, sort: SortMode,
        customization: Binding<TableColumnCustomization<RowValue>>?, columns: [TableColumn<RowValue>]
    ) where Rows.TableRowValue == RowValue {
        nonisolated(unsafe) let content = content
        self.makeRows = { content._tableRows }
        self.selectionMode = selection
        self.sort = sort
        self.columnCustomization = customization
        self.visibleRange = nil
        self.defaultWindowSize = 50
        self.columns = columns
    }

    private func sorted(_ rows: [_TableRowEntry<RowValue>]) -> [_TableRowEntry<RowValue>] {
        guard case .descriptors(let binding) = sort, case let descriptors = binding.wrappedValue, !descriptors.isEmpty else {
            return rows
        }
        return rows.sorted { lhs, rhs in
            for desc in descriptors {
                if desc.isOrderedBefore(lhs.value, rhs.value) { return true }
                if desc.isOrderedBefore(rhs.value, lhs.value) { return false }
            }
            return false
        }
    }

    /// Computes the clamped virtualized slice of rows to materialize into live widgets.
    public var materializedRange: Range<Int> { materializedRange(windowStart: 0, total: rows.count) }

    /// The slice to materialize: `visibleRange` if given, else `defaultWindowSize` rows from
    /// `windowStart`, which the backend moves as the table scrolls ("window:<start>"), or more if it
    /// needs them to fill the view ("window:<start>+<count>").
    func materializedRange(windowStart: Int, windowSize: Int = 0, total: Int) -> Range<Int> {
        guard total > 0 else { return 0..<0 }
        if let visibleRange {
            let lo = min(max(0, visibleRange.lowerBound), total)
            let hi = min(max(lo, visibleRange.upperBound), total)
            return lo..<hi
        }
        let size = min(total, max(defaultWindowSize, windowSize))
        let start = min(max(0, windowStart), total - size)
        return start..<(start + size)
    }

    func _reconcile(
        into node: ViewNode,
        reconciler: Reconciler,
        environment: EnvironmentValues,
        modifiers: ModifierContext
    ) {
        if environment.selectionMenu != nil { _hasNoEffectYet("contextMenu(forSelectionType:menu:primaryAction:) of a Table") }
        let window = (node.stateBackings[tableWindowSlot] as? TableWindowState) ?? {
            let state = TableWindowState()
            node.stateBackings[tableWindowSlot] = state
            return state
        }()
        let entries = makeRows()
        // Then all rows have room for an arrow.
        let isOutline = entries.contains { $0.children != nil }
        let shownRows = _TableRowEntry.shown(entries, open: window.open, sorted: sorted) { [weak node] in node?.markDirty() }
        let orderedRows = shownRows.map(\.value)
        let range = materializedRange(windowStart: window.start, windowSize: window.size, total: orderedRows.count)
        window.start = range.lowerBound
        let customization = columnCustomization?.wrappedValue
        let shownColumns = columns.filter { $0.isVisible(in: customization) }
        var props = WidgetProperties()
        props.columnTitles = shownColumns.map(\.title)
        if environment.hidesColumnHeaders { props.hidesColumnHeaders = true }
        props.tableColumnWidths = shownColumns.map { $0.width ?? 0 }
        props.tableColumnMinWidths = shownColumns.map { $0.minWidth ?? 0 }
        if columnCustomization != nil {
            props.tableColumnStates = columns.compactMap { column in
                column.customizationID.map {
                    TableColumnState(id: $0, title: column.title, isVisible: column.isVisible(in: customization))
                }
            }
        }
        props.totalRowCount = orderedRows.count
        props.visibleRowStart = range.lowerBound
        props.visibleRowEnd = range.upperBound
        switch selectionMode {
        case .none: break
        case .single: props.tableSelectionMode = "single"
        case .multiple: props.tableSelectionMode = "multiple"
        }

        switch sort {
        case .none: break
        case .descriptors(let binding):
            if let primary = binding.wrappedValue.first {
                props.sortColumnIndex = shownColumns.firstIndex(where: { $0.title == primary.columnTitle })
                props.sortAscending = primary.order == .forward
            }
        case .comparators(let binding):
            if let primary = binding.wrappedValue.first {
                props.sortColumnIndex = shownColumns.firstIndex { $0.keyPathComparator?.keyPath == primary.keyPath }
                props.sortAscending = primary.order == .forward
            }
        }
        modifiers.applying(to: &props, environment: environment)

        let visibleRows = shownRows[range]

        // selectionChanged carries a row index into the whole (sorted) table: single selection
        // selects it, multiple selection toggles it.
        let tableSelectionHandler: (@MainActor (Int) -> Void)?
        switch selectionMode {
        case .none:
            tableSelectionHandler = nil
        case .single(let binding):
            tableSelectionHandler = { index in
                if orderedRows.indices.contains(index) {
                    binding.wrappedValue = orderedRows[index].id
                }
            }
        case .multiple(let binding):
            tableSelectionHandler = { index in
                guard orderedRows.indices.contains(index) else { return }
                let rowID = orderedRows[index].id
                var next = binding.wrappedValue
                if next.contains(rowID) {
                    next.remove(rowID)
                } else {
                    next.insert(rowID)
                }
                binding.wrappedValue = next
            }
        }

        // Backend commands (textChanged): "window:<first row>[+<rows>]" as the table scrolls,
        // "select:<row>" to select exactly that row (arrow keys), "column:<customizationID>"
        // to show or hide a column from the column menu.
        let selection = selectionMode
        let customizationBinding = columnCustomization
        let allColumns = columns
        let commandHandler: @MainActor (String) -> Void = { [weak node] command in
            let parts = command.split(separator: ":", maxSplits: 1).map(String.init)
            guard parts.count == 2 else { return }
            switch parts[0] {
            case "window":
                let numbers = parts[1].split(separator: "+").map { Int($0) }
                guard let start = numbers.first ?? nil, let node else { return }
                let size = numbers.count > 1 ? numbers[1] ?? 0 : window.size
                guard start != window.start || size != window.size else { return }
                window.start = start
                window.size = size
                node.markDirty()
            case "select":
                guard let index = Int(parts[1]), orderedRows.indices.contains(index) else { return }
                switch selection {
                case .none: break
                case .single(let binding): binding.wrappedValue = orderedRows[index].id
                case .multiple(let binding): binding.wrappedValue = [orderedRows[index].id]
                }
            case "column":
                guard let customizationBinding,
                      let column = allColumns.first(where: { $0.customizationID == parts[1] }) else { return }
                var next = customizationBinding.wrappedValue
                next[visibility: parts[1]] = column.isVisible(in: next) ? .hidden : .visible
                customizationBinding.wrappedValue = next
            default:
                break
            }
        }

        // Column header sort action on table widget (doubleChanged carries column index to toggle sort)
        let cols = shownColumns
        let columnSortHandler: (@MainActor (Double) -> Void)? = switch sort {
        case .none: nil
        case .comparators(let binding):
            { @MainActor rawIdx in
                let index = Int(rawIdx.rounded())
                guard cols.indices.contains(index), var clicked = cols[index].keyPathComparator else { return }
                var order = binding.wrappedValue
                if let primary = order.first, primary.keyPath == clicked.keyPath {
                    clicked = primary
                    clicked.order = primary.order == .forward ? .reverse : .forward
                }
                // The columns clicked before decide between equal rows.
                order.removeAll { $0.keyPath == clicked.keyPath }
                binding.wrappedValue = [clicked] + order
            }
        case .descriptors(let sortBinding):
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
        }

        _ = reconciler.upsertWidget(
            on: node,
            descriptor: WidgetDescriptor(kind: .table, properties: props),
            textChanged: commandHandler,
            doubleChanged: columnSortHandler,
            selectionChanged: tableSelectionHandler
        )

        var rowNodes: [ViewNode] = []
        rowNodes.reserveCapacity(visibleRows.count)

        for shown in visibleRows {
            let row = shown.value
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
                extras: shown.extras,
                outline: isOutline ? (shown.depth, shown.isOpen, shown.toggle) : nil,
                columns: shownColumns,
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

/// The first row of a Table's materialized window, kept on its node across re-renders.
@MainActor
private final class TableWindowState {
    var start = 0
    /// How many rows the backend asked for; 0 if it has not.
    var size = 0
    let open = _OpenTableRows()
}

/// `ViewNode.stateBackings` key for a Table's window (outside the `@State` slot range).
private let tableWindowSlot = -0x7AB1E

private struct _TableRowView<RowValue>: _BuiltinView {
    typealias Body = Never
    var body: Never { fatalError() }

    let row: RowValue
    let extras: _TableRowExtras
    let outline: (depth: Int, isOpen: Bool?, toggle: (@MainActor () -> Void)?)?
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
        var modifiers = modifiers
        extras.apply(to: &modifiers, node: node, environment: environment)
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
                view: reconciler.tracked(node) {
                    var cell = col.cell(for: row)
                    if idx == 0, let outline {
                        cell = AnyView(_TableOutlineCell(depth: outline.depth, isOpen: outline.isOpen, toggle: outline.toggle, cell: cell))
                    }
                    return extras.menu?(cell) ?? cell
                },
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
