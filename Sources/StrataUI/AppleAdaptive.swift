#if (os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)) && canImport(SwiftUI) && !STRATA_FORCE_DESKTOP
public import StrataAdaptive
public import StrataCore
import SwiftUI

// MARK: - Re-exported Value Types (Exact Source Parity with StrataAdaptive)

public typealias PlatformIdiom = StrataAdaptive.PlatformIdiom
public typealias PlatformCapabilities = StrataAdaptive.PlatformCapabilities
public typealias AdaptiveDestination<ID: Hashable & Sendable> = StrataAdaptive.AdaptiveDestination<ID>
public typealias AdaptiveAction = StrataAdaptive.AdaptiveAction
public typealias KeyboardShortcutDescriptor = StrataCore.KeyboardShortcutDescriptor
public typealias CommandMenuDescriptor = StrataCore.CommandMenuDescriptor
public typealias MenuCommandItem = StrataCore.MenuCommandItem

/// Column specification for Apple-native `AdaptiveTable` (API-identical to `StrataAdaptive.AdaptiveColumn`).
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

// MARK: - EnvironmentValues.platformCapabilities on Apple SwiftUI

private struct ApplePlatformCapabilitiesKey: SwiftUI.EnvironmentKey {
    static let defaultValue: PlatformCapabilities = {
        #if os(macOS)
        return .desktop
        #else
        return .phone
        #endif
    }()
}

public extension SwiftUI.EnvironmentValues {
    var platformCapabilities: PlatformCapabilities {
        get { self[ApplePlatformCapabilitiesKey.self] }
        set { self[ApplePlatformCapabilitiesKey.self] = newValue }
    }
}

// MARK: - AdaptiveShell (Apple Native)

/// Apple-native `AdaptiveShell` backed directly by `SwiftUI.NavigationSplitView`
/// and `SwiftUI.TabView`, source-compatible with `StrataAdaptive.AdaptiveShell`.
@MainActor
public struct AdaptiveShell<ID: Hashable & Sendable, Detail: SwiftUI.View>: SwiftUI.View {
    @SwiftUI.Environment(\.platformCapabilities) private var capabilities
    #if os(iOS)
    @SwiftUI.Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif

    public let title: String
    public let destinations: [AdaptiveDestination<ID>]
    @SwiftUI.Binding private var selection: ID
    private let detail: @MainActor (ID) -> Detail

    public init(
        title: String,
        destinations: [AdaptiveDestination<ID>],
        selection: SwiftUI.Binding<ID>,
        @SwiftUI.ViewBuilder detail: @escaping @MainActor (ID) -> Detail
    ) {
        self.title = title
        self.destinations = destinations
        self._selection = selection
        self.detail = detail
    }

    private var usesCompactChrome: Bool {
        #if os(iOS)
        return capabilities.prefersCompactNavigation || horizontalSizeClass == .compact
        #else
        return capabilities.prefersCompactNavigation
        #endif
    }

    public var body: some SwiftUI.View {
        if usesCompactChrome {
            SwiftUI.TabView(selection: $selection) {
                SwiftUI.ForEach(destinations) { dest in
                    SwiftUI.NavigationStack {
                        detail(dest.id)
                            .navigationTitle(dest.title)
                    }
                    .tabItem {
                        SwiftUI.Label(dest.title, systemImage: dest.systemImage)
                    }
                    .tag(dest.id)
                }
            }
        } else {
            SwiftUI.NavigationSplitView {
                SwiftUI.List(destinations) { dest in
                    SwiftUI.Button {
                        selection = dest.id
                    } label: {
                        SwiftUI.Label(dest.title, systemImage: dest.systemImage)
                    }
                    .buttonStyle(.plain)
                }
                .navigationTitle(title)
            } detail: {
                SwiftUI.NavigationStack {
                    detail(selection)
                }
            }
        }
    }
}

// MARK: - AdaptiveTable (Apple Native)

/// Apple-native `AdaptiveTable` providing sortable multi-column tabular layout on desktop/iPad
/// and stacked summary cards on compact phone widths, matching `StrataAdaptive.AdaptiveTable`.
@MainActor
public struct AdaptiveTable<Row: Identifiable>: SwiftUI.View {
    @SwiftUI.Environment(\.platformCapabilities) private var capabilities
    #if os(iOS)
    @SwiftUI.Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif

    @SwiftUI.State private var sortColumnID: String?
    @SwiftUI.State private var sortAscending: Bool = true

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
        #if os(iOS)
        return capabilities.prefersCompactNavigation || horizontalSizeClass == .compact
        #else
        return capabilities.prefersCompactNavigation
        #endif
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

    public var body: some SwiftUI.View {
        if isCompact {
            SwiftUI.List(sortedRows) { row in
                SwiftUI.VStack(alignment: .leading, spacing: 4) {
                    if let first = columns.first {
                        SwiftUI.Text(first.value(row))
                            .font(.headline)
                    }
                    if columns.count > 1 {
                        SwiftUI.Text(secondarySummary(for: row))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .contentShape(SwiftUI.Rectangle())
                .onTapGesture {
                    onSelect?(row)
                }
            }
        } else {
            SwiftUI.VStack(alignment: .leading, spacing: 6) {
                SwiftUI.HStack(spacing: 12) {
                    SwiftUI.ForEach(columns, id: \.id) { col in
                        SwiftUI.Button(headerLabel(for: col)) {
                            toggleSort(for: col.id)
                        }
                        .disabled(col.comparator == nil)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    if onSelect != nil {
                        SwiftUI.Spacer().frame(width: 60)
                    }
                }
                .padding(.horizontal, 12)
                SwiftUI.Divider()
                SwiftUI.List(sortedRows) { row in
                    SwiftUI.HStack(spacing: 12) {
                        SwiftUI.ForEach(columns, id: \.id) { col in
                            SwiftUI.Text(col.value(row))
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        if let onSelect {
                            SwiftUI.Button("Open") {
                                onSelect(row)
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

// MARK: - AdaptiveActionBar & Native Menu Bar Commands (Apple Native)

private func swiftUIModifiers(from modifiers: StrataCore.EventModifiers) -> SwiftUI.EventModifiers {
    var result: SwiftUI.EventModifiers = []
    if modifiers.contains(.shift) { result.insert(.shift) }
    if modifiers.contains(.control) { result.insert(.control) }
    if modifiers.contains(.option) { result.insert(.option) }
    if modifiers.contains(.command) { result.insert(.command) }
    return result
}

/// Apple-native `AdaptiveActionBar`, matching `StrataAdaptive.AdaptiveActionBar`.
@MainActor
public struct AdaptiveActionBar: SwiftUI.View {
    @SwiftUI.Environment(\.platformCapabilities) private var capabilities

    public let actions: [AdaptiveAction]

    public init(actions: [AdaptiveAction]) {
        self.actions = actions
    }

    public var body: some SwiftUI.View {
        SwiftUI.HStack(spacing: 8) {
            SwiftUI.ForEach(actions) { action in
                actionButton(for: action)
            }
        }
    }

    @SwiftUI.ViewBuilder
    private func actionButton(for action: AdaptiveAction) -> some SwiftUI.View {
        let base = SwiftUI.Button(action: action.handler) {
            if let icon = action.systemImage {
                SwiftUI.Label(action.title, systemImage: icon)
            } else {
                SwiftUI.Text(action.title)
            }
        }

        if capabilities.hasKeyboardShortcuts,
           let shortcut = action.shortcut,
           let firstChar = shortcut.key.first {
            base
                .keyboardShortcut(
                    SwiftUI.KeyEquivalent(firstChar),
                    modifiers: swiftUIModifiers(from: shortcut.modifiers)
                )
                .help(capabilities.hasPointerHover ? (action.helpText ?? action.title) : "")
                .disabled(action.isDisabled)
        } else if capabilities.hasPointerHover {
            base
                .help(action.helpText ?? action.title)
                .disabled(action.isDisabled)
        } else {
            base
                .disabled(action.isDisabled)
        }
    }
}

/// Projects `[AdaptiveAction]` directly into macOS / iPadOS native menu bar `Commands`.
public struct AdaptiveCommandMenu: SwiftUI.Commands {
    public let title: String
    public let actions: [AdaptiveAction]

    public init(_ title: String, actions: [AdaptiveAction]) {
        self.title = title
        self.actions = actions
    }

    public var body: some SwiftUI.Commands {
        SwiftUI.CommandMenu(title) {
            SwiftUI.ForEach(actions) { action in
                if let shortcut = action.shortcut, let firstChar = shortcut.key.first {
                    SwiftUI.Button(action.title, action: action.handler)
                        .keyboardShortcut(
                            SwiftUI.KeyEquivalent(firstChar),
                            modifiers: swiftUIModifiers(from: shortcut.modifiers)
                        )
                        .disabled(action.isDisabled)
                } else {
                    SwiftUI.Button(action.title, action: action.handler)
                        .disabled(action.isDisabled)
                }
            }
        }
    }
}
#endif
