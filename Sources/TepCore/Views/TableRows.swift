// The rows of a `Table(…) { columns } rows: { … }`, as in SwiftUI: `TableRow`s, on their own or in a
// `ForEach` or `Section`.
import Foundation
#if (os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)) && canImport(UniformTypeIdentifiers)
import UniformTypeIdentifiers
#endif

public protocol TableRowContent<TableRowValue> {
    associatedtype TableRowValue: Identifiable
    @MainActor var _tableRowValues: [TableRowValue] { get }
}

/// A row for one value. It is a view only so that `ForEach` and `Section` can hold it.
public struct TableRow<Value: Identifiable>: View, TableRowContent {
    nonisolated(unsafe) let value: Value

    nonisolated public init(_ value: Value) {
        self.value = value
    }

    public var body: some View { EmptyView() }
    public var _tableRowValues: [Value] { [value] }

    public func itemProvider(_ action: (() -> NSItemProvider?)?) -> Self {
        _ = action
        _hasNoEffectYet()
        return self
    }

    public func draggable<T: Transferable>(_ payload: @autoclosure @escaping () -> T) -> Self {
        _ = payload
        _hasNoEffectYet()
        return self
    }

    public func contextMenu<M: View>(@ViewBuilder menuItems: () -> M) -> Self {
        _ = menuItems
        _hasNoEffectYet()
        return self
    }
}

extension ForEach: TableRowContent where Content: TableRowContent {
    public var _tableRowValues: [Content.TableRowValue] { data.flatMap { content($0)._tableRowValues } }
}

/// The rows are shown; a table has no place for the header and footer yet.
extension Section: TableRowContent where Content: TableRowContent {
    public var _tableRowValues: [Content.TableRowValue] { content._tableRowValues }
}

public extension ForEach {
    /// Dropping between rows isn't there yet.
    func onInsert(of supportedContentTypes: [UTType], perform action: @escaping (Int, [NSItemProvider]) -> Void) -> Self {
        _ = (supportedContentTypes, action)
        _hasNoEffectYet()
        return self
    }
}

/// What a `TableRowBuilder` makes of several rows.
public struct _TableRows<TableRowValue: Identifiable>: TableRowContent {
    let values: @MainActor () -> [TableRowValue]
    public var _tableRowValues: [TableRowValue] { values() }
}

@resultBuilder
public enum TableRowBuilder<Value: Identifiable> {
    public static func buildExpression<Rows: TableRowContent>(_ rows: Rows) -> _TableRows<Value> where Rows.TableRowValue == Value {
        nonisolated(unsafe) let rows = rows
        return _TableRows { rows._tableRowValues }
    }

    public static func buildBlock(_ parts: _TableRows<Value>...) -> _TableRows<Value> { joined(parts) }
    public static func buildArray(_ parts: [_TableRows<Value>]) -> _TableRows<Value> { joined(parts) }
    public static func buildOptional(_ part: _TableRows<Value>?) -> _TableRows<Value> { part ?? joined([]) }
    public static func buildEither(first part: _TableRows<Value>) -> _TableRows<Value> { part }
    public static func buildEither(second part: _TableRows<Value>) -> _TableRows<Value> { part }
    public static func buildLimitedAvailability(_ part: _TableRows<Value>) -> _TableRows<Value> { part }

    private static func joined(_ parts: [_TableRows<Value>]) -> _TableRows<Value> {
        nonisolated(unsafe) let parts = parts
        return _TableRows { parts.flatMap { $0.values() } }
    }
}

public extension Table {
    nonisolated init<Rows: TableRowContent>(
        of valueType: RowValue.Type = RowValue.self,
        selection: Binding<RowValue.ID?>? = nil,
        columnCustomization: Binding<TableColumnCustomization<RowValue>>? = nil,
        @TableColumnBuilder<RowValue> columns: () -> [TableColumn<RowValue>],
        @TableRowBuilder<RowValue> rows: () -> Rows
    ) where Rows.TableRowValue == RowValue {
        self.init(
            content: rows(), selection: selection.map { .single($0) } ?? .none, sort: .none,
            customization: columnCustomization, columns: columns())
    }

    nonisolated init<Rows: TableRowContent>(
        of valueType: RowValue.Type = RowValue.self,
        selection: Binding<Set<RowValue.ID>>,
        columnCustomization: Binding<TableColumnCustomization<RowValue>>? = nil,
        @TableColumnBuilder<RowValue> columns: () -> [TableColumn<RowValue>],
        @TableRowBuilder<RowValue> rows: () -> Rows
    ) where Rows.TableRowValue == RowValue {
        self.init(
            content: rows(), selection: .multiple(selection), sort: .none,
            customization: columnCustomization, columns: columns())
    }

    nonisolated init<Rows: TableRowContent>(
        of valueType: RowValue.Type = RowValue.self,
        selection: Binding<RowValue.ID?>? = nil,
        sortOrder: Binding<[KeyPathComparator<RowValue>]>,
        columnCustomization: Binding<TableColumnCustomization<RowValue>>? = nil,
        @TableColumnBuilder<RowValue> columns: () -> [TableColumn<RowValue>],
        @TableRowBuilder<RowValue> rows: () -> Rows
    ) where Rows.TableRowValue == RowValue {
        self.init(
            content: rows(), selection: selection.map { .single($0) } ?? .none, sort: .comparators(sortOrder),
            customization: columnCustomization, columns: columns())
    }

    nonisolated init<Rows: TableRowContent>(
        of valueType: RowValue.Type = RowValue.self,
        selection: Binding<Set<RowValue.ID>>,
        sortOrder: Binding<[KeyPathComparator<RowValue>]>,
        columnCustomization: Binding<TableColumnCustomization<RowValue>>? = nil,
        @TableColumnBuilder<RowValue> columns: () -> [TableColumn<RowValue>],
        @TableRowBuilder<RowValue> rows: () -> Rows
    ) where Rows.TableRowValue == RowValue {
        self.init(
            content: rows(), selection: .multiple(selection), sort: .comparators(sortOrder),
            customization: columnCustomization, columns: columns())
    }

    /// The rows are shown in the order given: as in SwiftUI, the app sorts them by `sortOrder`.
    nonisolated init<Data: RandomAccessCollection>(
        _ data: Data,
        selection: Binding<RowValue.ID?>? = nil,
        sortOrder: Binding<[KeyPathComparator<RowValue>]>,
        columnCustomization: Binding<TableColumnCustomization<RowValue>>? = nil,
        @TableColumnBuilder<RowValue> columns: () -> [TableColumn<RowValue>]
    ) where Data.Element == RowValue {
        nonisolated(unsafe) let rows = Array(data)
        self.init(
            content: _TableRows { rows }, selection: selection.map { .single($0) } ?? .none,
            sort: .comparators(sortOrder), customization: columnCustomization, columns: columns())
    }

    nonisolated init<Data: RandomAccessCollection>(
        _ data: Data,
        selection: Binding<Set<RowValue.ID>>,
        sortOrder: Binding<[KeyPathComparator<RowValue>]>,
        columnCustomization: Binding<TableColumnCustomization<RowValue>>? = nil,
        @TableColumnBuilder<RowValue> columns: () -> [TableColumn<RowValue>]
    ) where Data.Element == RowValue {
        nonisolated(unsafe) let rows = Array(data)
        self.init(
            content: _TableRows { rows }, selection: .multiple(selection),
            sort: .comparators(sortOrder), customization: columnCustomization, columns: columns())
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

    /// The table has no arrow to open the row with yet: without a binding, the rows below it always show.
    nonisolated public init<Value: Identifiable>(
        _ value: Value, isExpanded: Binding<Bool>? = nil, @TableRowBuilder<Value> content: @escaping () -> Content
    ) where Label == TableRow<Value>, Value == Content.TableRowValue {
        if isExpanded == nil { _hasNoEffectYet("DisclosureTableRow") }
        self.label = TableRow(value)
        self.content = content
        self.isExpanded = isExpanded
    }

    public var _tableRowValues: [Label.TableRowValue] {
        label._tableRowValues + (isExpanded?.wrappedValue ?? true ? content()._tableRowValues : [])
    }
}

public struct EmptyTableRowContent<Value: Identifiable>: TableRowContent {
    nonisolated public init() {}
    public var _tableRowValues: [Value] { [] }
}
