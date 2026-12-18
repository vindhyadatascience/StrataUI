import StrataCore

/// Semantic top-level destination descriptor shared across desktop sidebars
/// and compact mobile navigation bars.
public struct AdaptiveDestination<ID: Hashable & Sendable>: Identifiable, Equatable, Hashable, Sendable {
    public let id: ID
    public let title: String
    public let systemImage: String

    public init(id: ID, title: String, systemImage: String) {
        self.id = id
        self.title = title
        self.systemImage = systemImage
    }
}

/// Adaptive primary navigation shell that automatically renders:
/// - **Desktop / Regular width:** `NavigationSplitView` (sidebar `List` + detail pane,
///   mapping to WinUI 3 `NavigationView` on Windows and `AdwNavigationSplitView` on Linux).
/// - **Phone / Compact width:** `TabView` + `NavigationStack` with compact destination switcher.
///
/// Feature screens declare destinations and detail content once with zero `#if` platform forks.
public struct AdaptiveShell<ID: Hashable & Sendable, Detail: View>: View {
    @Environment(\.platformCapabilities) private var capabilities
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    public let title: String
    public let destinations: [AdaptiveDestination<ID>]
    private let selection: Binding<ID>
    private let detail: @MainActor (ID) -> Detail

    public init(
        title: String,
        destinations: [AdaptiveDestination<ID>],
        selection: Binding<ID>,
        @ViewBuilder detail: @escaping @MainActor (ID) -> Detail
    ) {
        self.title = title
        self.destinations = destinations
        self.selection = selection
        self.detail = detail
    }

    private var usesCompactChrome: Bool {
        capabilities.prefersCompactNavigation || horizontalSizeClass == .compact
    }

    public var body: some View {
        if usesCompactChrome {
            TabView {
                NavigationStack {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            ForEach(destinations) { dest in
                                Button(dest.title, systemImage: dest.systemImage) {
                                    selection.wrappedValue = dest.id
                                }
                                .accessibilityLabel(dest.title)
                            }
                        }
                        Divider()
                        detail(selection.wrappedValue)
                    }
                    .navigationTitle(title)
                }
            }
        } else {
            NavigationSplitView {
                List {
                    Section(title) {
                        ForEach(destinations) { dest in
                            Button(dest.title, systemImage: dest.systemImage) {
                                selection.wrappedValue = dest.id
                            }
                            .accessibilityLabel(dest.title)
                        }
                    }
                }
            } detail: {
                NavigationStack {
                    detail(selection.wrappedValue)
                        .navigationTitle(activeTitle)
                }
            }
        }
    }

    private var activeTitle: String {
        destinations.first(where: { $0.id == selection.wrappedValue })?.title ?? title
    }
}
