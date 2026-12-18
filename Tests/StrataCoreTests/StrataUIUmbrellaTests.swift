import StrataUI
import Testing

@Suite("StrataUI Platform Umbrella")
@MainActor
struct StrataUIUmbrellaTests {

    @Test("StrataUI identifies the active native platform")
    func platformIdentification() {
        #if (os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)) && canImport(SwiftUI) && !STRATA_FORCE_DESKTOP
        #expect(StrataPlatform.current == .apple)
        #elseif os(Windows)
        #expect(StrataPlatform.current == .windowsWinUI3)
        #elseif os(Linux)
        #expect(StrataPlatform.current == .linuxGTK4Adwaita)
        #else
        #expect(StrataPlatform.current == .desktopHeadless)
        #endif
    }

    @Test("Shared AdaptiveShell, AdaptiveTable, and AdaptiveActionBar compile identically via StrataUI")
    func fullAdaptiveSurfaceCompilesAgainstUmbrella() {
        enum Section: String, Hashable, Sendable {
            case items
            case settings
        }

        struct SampleItem: Identifiable {
            let id: String
            let title: String
            let count: Int
        }

        struct SampleAppView: View {
            @State private var selection: Section = .items

            private let rows = [
                SampleItem(id: "1", title: "Alpha", count: 4),
                SampleItem(id: "2", title: "Beta", count: 9),
            ]

            private let columns = [
                AdaptiveColumn<SampleItem>(id: "title", title: "Title", value: { $0.title }, comparator: { $0.title < $1.title }),
                AdaptiveColumn<SampleItem>(id: "count", title: "Count", value: { String($0.count) }, comparator: { $0.count < $1.count }),
            ]

            var body: some View {
                AdaptiveShell(
                    title: "StrataUI",
                    destinations: [
                        AdaptiveDestination(id: Section.items, title: "Items", systemImage: "list.bullet"),
                        AdaptiveDestination(id: Section.settings, title: "Settings", systemImage: "gear"),
                    ],
                    selection: $selection
                ) { section in
                    VStack(alignment: .leading, spacing: 12) {
                        AdaptiveActionBar(actions: [
                            AdaptiveAction(
                                id: "refresh",
                                title: "Refresh",
                                systemImage: "arrow.clockwise",
                                shortcut: KeyboardShortcutDescriptor(key: "r", modifiers: .command),
                                helpText: "Reload items"
                            ) {}
                        ])
                        if section == .items {
                            AdaptiveTable(rows: rows, columns: columns)
                        } else {
                            Text("Settings")
                        }
                    }
                }
            }
        }

        let view = SampleAppView()
        #expect(String(describing: type(of: view)) == "SampleAppView")
    }
}
