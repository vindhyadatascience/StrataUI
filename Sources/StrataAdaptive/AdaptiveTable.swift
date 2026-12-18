import StrataCore

/// Column specification for `AdaptiveTable`.
public struct AdaptiveColumn<Row> {
    public let id: String
    public let title: String
    public let value: @MainActor (Row) -> String
    public let comparator: (@MainActor (Row, Row) -> Bool)?

    public init(
        id: String,
        title: String,
        value: @escaping @MainActor (Row) -> String,
        comparator: (@MainActor (Row, Row) -> Bool)? = nil
    ) {
        self.id = id
        self.title = title
        self.value = value
        self.comparator = comparator
    }
}

/// Adaptive data table that renders:
/// - **Desktop / Regular width:** Sortable multi-column header bar + aligned tabular rows.
/// - **Phone / Compact width:** Stacked mobile cards displaying the primary column as headline
///   and secondary columns as concise metadata lines—avoiding separate iOS/Android vs desktop views.
public struct AdaptiveTable<Row: Identifiable>: View {
    @Environment(\.platformCapabilities) private var capabilities
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var sortColumnID: String?
    @State private var sortAscending: Bool = true

    public let rows: [Row]
    public let columns: [AdaptiveColumn<Row>]
    public let onSelect: (@MainActor (Row) -> Void)?

    public init(
        rows: [Row],
        columns: [AdaptiveColumn<Row>],
        onSelect: (@MainActor (Row) -> Void)? = nil
    ) {
        self.rows = rows
        self.columns = columns
        self.onSelect = onSelect
    }

    private var isCompact: Bool {
        capabilities.prefersCompactNavigation || horizontalSizeClass == .compact
    }

    private var sortedRows: [Row] {
        guard let sortColumnID,
              let column = columns.first(where: { $0.id == sortColumnID }),
              let comparator = column.comparator else {
            return rows
        }
        return rows.sorted { lhs, rhs in
            sortAscending ? comparator(lhs, rhs) : comparator(rhs, lhs)
        }
    }

    public var body: some View {
        if isCompact {
            List {
                ForEach(sortedRows) { row in
                    VStack(alignment: .leading, spacing: 4) {
                        if let first = columns.first {
                            Text(first.value(row))
                                .font(.headline)
                        }
                        if columns.count > 1 {
                            Text(secondarySummary(for: row))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(8)
                }
            }
        } else {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 12) {
                    ForEach(columns, id: \.id) { col in
                        Button(headerLabel(for: col)) {
                            toggleSort(for: col.id)
                        }
                        .disabled(col.comparator == nil)
                    }
                }
                Divider()
                List {
                    ForEach(sortedRows) { row in
                        HStack(spacing: 12) {
                            ForEach(columns, id: \.id) { col in
                                Text(col.value(row))
                            }
                            if let onSelect {
                                Button("Open") {
                                    onSelect(row)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private func headerLabel(for column: AdaptiveColumn<Row>) -> String {
        guard sortColumnID == column.id else { return column.title }
        return sortAscending ? "\(column.title) ▲" : "\(column.title) ▼"
    }

    private func toggleSort(for columnID: String) {
        if sortColumnID == columnID {
            sortAscending.toggle()
        } else {
            sortColumnID = columnID
            sortAscending = true
        }
    }

    private func secondarySummary(for row: Row) -> String {
        columns.dropFirst()
            .map { "\($0.title): \($0.value(row))" }
            .joined(separator: " • ")
    }
}
