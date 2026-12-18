import StrataAdaptive
import Testing
@testable import StrataCore

private struct ItemRecord: Identifiable {
    let id: String
    let name: String
    let score: Double
}

@Suite("StrataAdaptive Shared UI Foundation")
@MainActor
struct AdaptiveUITests {

    @Test("AdaptiveShell uses NavigationSplitView on desktop and TabView on compact phone")
    func adaptiveShellSwitchesByCapabilities() {
        enum Tab: String, Hashable, Sendable {
            case overview
            case cohorts
        }

        struct ShellHost: View {
            @State private var selected: Tab = .overview
            let destinations = [
                AdaptiveDestination(id: Tab.overview, title: "Overview", systemImage: "chart.bar"),
                AdaptiveDestination(id: Tab.cohorts, title: "Cohorts", systemImage: "list.bullet"),
            ]

            var body: some View {
                AdaptiveShell(title: "StrataApp", destinations: destinations, selection: $selected) { tab in
                    Text("Active: \(tab.rawValue)")
                }
            }
        }

        // Desktop profile -> NavigationSplitView
        let desktopBackend = MockBackend()
        let desktopReconciler = Reconciler(backend: desktopBackend)
        desktopReconciler.mount(
            ShellHost().environment(\.platformCapabilities, .desktop)
        )

        #expect(desktopBackend.findFirst(kind: .navigationSplitView) != nil)
        #expect(desktopBackend.findFirst(kind: .tabView) == nil)
        #expect(desktopBackend.findWidgets { $0.descriptor.properties.text == "Active: overview" }.count == 1)

        // Tap "Cohorts" in sidebar -> detail switches without any #if platform code
        let cohortsBtn = desktopBackend.findWidgets {
            $0.descriptor.kind == .button && $0.descriptor.properties.title == "Cohorts"
        }.first!
        desktopBackend.tap(cohortsBtn.handle)
        #expect(desktopBackend.findWidgets { $0.descriptor.properties.text == "Active: cohorts" }.count == 1)

        // Phone profile -> TabView + NavigationStack (no NavigationSplitView)
        let phoneBackend = MockBackend()
        let phoneReconciler = Reconciler(backend: phoneBackend)
        phoneReconciler.mount(
            ShellHost().environment(\.platformCapabilities, .phone)
        )

        #expect(phoneBackend.findFirst(kind: .tabView) != nil)
        #expect(phoneBackend.findFirst(kind: .navigationSplitView) == nil)
        #expect(phoneBackend.findWidgets { $0.descriptor.properties.text == "Active: overview" }.count == 1)
    }

    @Test("AdaptiveTable renders sortable columns on desktop and compact summary cards on phone")
    func adaptiveTableDesktopAndCompact() {
        let rows = [
            ItemRecord(id: "1", name: "Gamma", score: 8.2),
            ItemRecord(id: "2", name: "Alpha", score: 12.5),
            ItemRecord(id: "3", name: "Beta", score: 4.1),
        ]

        let columns = [
            AdaptiveColumn<ItemRecord>(
                id: "name",
                title: "Name",
                value: { $0.name },
                comparator: { $0.name < $1.name }
            ),
            AdaptiveColumn<ItemRecord>(
                id: "score",
                title: "Score",
                value: { String($0.score) },
                comparator: { $0.score < $1.score }
            ),
        ]

        // Desktop: sortable column headers
        let desktopBackend = MockBackend()
        let desktopReconciler = Reconciler(backend: desktopBackend)
        desktopReconciler.mount(
            AdaptiveTable(rows: rows, columns: columns)
                .environment(\.platformCapabilities, .desktop)
        )

        let nameHeader = desktopBackend.findWidgets {
            $0.descriptor.kind == .button && $0.descriptor.properties.title == "Name"
        }.first!

        // Click "Name" header -> sorts ascending (Alpha first)
        desktopBackend.tap(nameHeader.handle)
        let sortedHeader = desktopBackend.findWidgets {
            $0.descriptor.kind == .button && $0.descriptor.properties.title == "Name ▲"
        }.first
        #expect(sortedHeader != nil)

        let desktopTexts = desktopBackend.findWidgets { $0.descriptor.kind == .text }
            .compactMap { $0.descriptor.properties.text }
        #expect(desktopTexts.first == "Alpha")

        // Click again -> sorts descending (Gamma first)
        desktopBackend.tap(sortedHeader!.handle)
        let descTexts = desktopBackend.findWidgets { $0.descriptor.kind == .text }
            .compactMap { $0.descriptor.properties.text }
        #expect(descTexts.first == "Gamma")

        // Phone: compact stacked cards with summary metadata
        let phoneBackend = MockBackend()
        let phoneReconciler = Reconciler(backend: phoneBackend)
        phoneReconciler.mount(
            AdaptiveTable(rows: rows, columns: columns)
                .environment(\.platformCapabilities, .phone)
        )

        let summaries = phoneBackend.findWidgets {
            $0.descriptor.kind == .text && ($0.descriptor.properties.text?.contains("Score:") ?? false)
        }
        #expect(summaries.count == 3)
    }

    @Test("AdaptiveActionBar projects commands to menus and gates shortcuts/tooltips by capability")
    func adaptiveActionBarCapabilities() {
        var exported = false
        let actions = [
            AdaptiveAction(
                id: "export",
                title: "Export PNG",
                systemImage: "square.and.arrow.up",
                shortcut: KeyboardShortcutDescriptor(key: "e", modifiers: .command),
                helpText: "Save current figure as PNG"
            ) {
                exported = true
            }
        ]

        let menu = actions.asCommandMenu(title: "File")
        #expect(menu.title == "File")
        #expect(menu.items.count == 1)
        #expect(menu.items[0].title == "Export PNG")
        #expect(menu.items[0].shortcut?.key == "e")

        // Desktop: shortcut + tooltip attached
        let desktopBackend = MockBackend()
        let desktopReconciler = Reconciler(backend: desktopBackend)
        desktopReconciler.mount(
            AdaptiveActionBar(actions: actions)
                .environment(\.platformCapabilities, .desktop)
        )

        let desktopBtn = desktopBackend.findFirst(kind: .button)!
        #expect(desktopBtn.descriptor.properties.keyboardShortcut == KeyboardShortcutDescriptor(key: "e", modifiers: .command))
        #expect(desktopBtn.descriptor.properties.helpText == "Save current figure as PNG")

        desktopBackend.tap(desktopBtn.handle)
        #expect(exported == true)

        // Phone: no keyboard shortcut or hover tooltip attached
        let phoneBackend = MockBackend()
        let phoneReconciler = Reconciler(backend: phoneBackend)
        phoneReconciler.mount(
            AdaptiveActionBar(actions: actions)
                .environment(\.platformCapabilities, .phone)
        )

        let phoneBtn = phoneBackend.findFirst(kind: .button)!
        #expect(phoneBtn.descriptor.properties.keyboardShortcut == nil)
        #expect(phoneBtn.descriptor.properties.helpText == nil)
    }
}
