import Foundation
import TepCore
import Testing

@Suite("Desktop Ergonomics: 3-Col SplitView, Inspector, Searchable, Multi-Select Table & Commands")
@MainActor
struct DesktopErgonomicsTests {
    // MARK: - 3-Column NavigationSplitView + Column Visibility

    private struct ThreeColumnHost: View {
        @State private var visibility: NavigationSplitViewVisibility = .all

        var body: some View {
            VStack {
                HStack {
                    Button("Detail Only") { visibility = .detailOnly }
                    Button("Double") { visibility = .doubleColumn }
                    Button("All") { visibility = .all }
                }
                NavigationSplitView(columnVisibility: $visibility) {
                    Text("Sidebar Pane")
                } content: {
                    Text("Content List Pane")
                } detail: {
                    Text("Detail Inspector Pane")
                }
            }
        }
    }

    @Test("3-column NavigationSplitView mounts sidebar, content, and detail respecting columnVisibility")
    func threeColumnSplitViewAndVisibility() {
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(ThreeColumnHost())

        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "Sidebar Pane" }).count == 1)
        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "Content List Pane" }).count == 1)
        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "Detail Inspector Pane" }).count == 1)

        // Switch to .doubleColumn -> hides sidebar, keeps content + detail
        let doubleBtn = backend.findWidgets(where: { $0.descriptor.properties.title == "Double" }).first!
        backend.tap(doubleBtn.handle)
        reconciler.flushIfNeeded()
        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "Sidebar Pane" }).isEmpty)
        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "Content List Pane" }).count == 1)
        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "Detail Inspector Pane" }).count == 1)

        // Switch to .detailOnly -> only detail remains
        let detailBtn = backend.findWidgets(where: { $0.descriptor.properties.title == "Detail Only" }).first!
        backend.tap(detailBtn.handle)
        reconciler.flushIfNeeded()
        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "Content List Pane" }).isEmpty)
        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "Detail Inspector Pane" }).count == 1)
    }

    // MARK: - .inspector, HSplitView/VSplitView, openWindow/openURL, .background { View }

    private struct DesktopChromeHost: View {
        @Environment(\.openWindow) private var openWindow
        @Environment(\.openURL) private var openURL
        @State private var showInspector = false
        @State private var query = ""

        var body: some View {
            HSplitView {
                VSplitView {
                    Text("Query: \(query)")
                    Button("Toggle Inspector") { showInspector.toggle() }
                    Button("New Window") { openWindow(id: "inspector", value: 42) }
                    Button("Open Docs") { openURL(URL(string: "https://example.com/docs")!) }
                }
                .searchable(text: $query, prompt: "Filter workspace")
                .background {
                    RoundedRectangle(cornerRadius: 6).fill(.gray)
                }
            }
            .inspector(isPresented: $showInspector) {
                Text("Inspector Properties")
            }
        }
    }

    @Test("Inspector, HSplitView/VSplitView, two-way .searchable, openWindow/openURL, and view .background work")
    func inspectorSplitSearchAndEnvironmentActions() {
        var openedWindow: (String?, AnyHashable?) = (nil, nil)
        var openedURL: URL?

        var env = EnvironmentValues()
        env.openWindow = OpenWindowAction { id, value in openedWindow = (id, value) }
        env.openURL = OpenURLAction { url in
            openedURL = url
            return .handled
        }

        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend, environment: env)
        reconciler.mount(DesktopChromeHost())

        #expect(backend.findWidgets(where: { $0.descriptor.kind == .hSplitView }).count == 1)
        #expect(backend.findWidgets(where: { $0.descriptor.kind == .vSplitView }).count == 1)
        #expect(backend.findWidgets(where: { $0.descriptor.kind == .shape }).count == 1)
        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "Inspector Properties" }).isEmpty)

        // Two-way .searchable updates $query live
        let searchBar = backend.findWidgets(where: { $0.descriptor.kind == .searchBar }).first!
        #expect(searchBar.descriptor.properties.placeholder == "Filter workspace")
        backend.enterText(searchBar.handle, text: "metrics")
        reconciler.flushIfNeeded()
        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "Query: metrics" }).count == 1)

        // Toggle inspector panel on
        let toggleInspector = backend.findWidgets(where: { $0.descriptor.properties.title == "Toggle Inspector" }).first!
        backend.tap(toggleInspector.handle)
        reconciler.flushIfNeeded()
        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "Inspector Properties" }).count == 1)

        // Environment openWindow & openURL invoke host handlers
        let winBtn = backend.findWidgets(where: { $0.descriptor.properties.title == "New Window" }).first!
        let urlBtn = backend.findWidgets(where: { $0.descriptor.properties.title == "Open Docs" }).first!
        backend.tap(winBtn.handle)
        backend.tap(urlBtn.handle)
        #expect(openedWindow.0 == "inspector")
        #expect(openedWindow.1 == AnyHashable(42))
        #expect(openedURL?.absoluteString == "https://example.com/docs")
    }

    // MARK: - List(selection:), .swipeActions, .refreshable

    private struct SelectableListHost: View {
        @State private var selected: Set<String> = []
        @State private var archived = false
        @State private var refreshCount = 0

        var body: some View {
            VStack {
                Text("Selected: \(selected.sorted().joined(separator: ",")) | Archived: \(archived) | Refreshed: \(refreshCount)")
                List(selection: $selected) {
                    Text("Alpha").tag("a")
                        .swipeActions(edge: .trailing) {
                            Button("Archive") { archived = true }
                        }
                    Text("Beta").tag("b")
                }
                .refreshable {
                    refreshCount += 1
                }
            }
        }
    }

    @Test("List(selection: Set), .swipeActions, and .refreshable work interactively")
    func listSelectionSwipeAndRefreshable() async {
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(SelectableListHost())

        let list = backend.findWidgets(where: { $0.descriptor.kind == .list }).first!
        backend.selectOption(list.handle, index: 0)
        backend.selectOption(list.handle, index: 1)
        reconciler.flushIfNeeded()
        #expect(backend.findWidgets(where: {
            $0.descriptor.properties.text == "Selected: a,b | Archived: false | Refreshed: 0"
        }).count == 1)

        // Tap swipe action button
        let archiveBtn = backend.findWidgets(where: { $0.descriptor.properties.title == "Archive" }).first!
        backend.tap(archiveBtn.handle)
        reconciler.flushIfNeeded()

        // Trigger refreshable action
        let refreshNode = backend.findWidgets(where: { $0.descriptor.kind == .group && $0.descriptor.properties.title == "Refresh" }).first!
        backend.tap(refreshNode.handle)
        for _ in 0..<100 {
            reconciler.flushIfNeeded()
            if backend.findWidgets(where: {
                $0.descriptor.properties.text == "Selected: a,b | Archived: true | Refreshed: 1"
            }).count == 1 {
                break
            }
            try? await Task.sleep(for: .milliseconds(10))
        }
        reconciler.flushIfNeeded()

        #expect(backend.findWidgets(where: {
            $0.descriptor.properties.text == "Selected: a,b | Archived: true | Refreshed: 1"
        }).count == 1)
    }

    // MARK: - Table Multi-Selection & Interactive Column Sorting

    private struct TaskRow: Identifiable {
        let id: String
        let name: String
        let priority: Int
    }

    private struct SortableTableHost: View {
        let rows: [TaskRow] = [
            TaskRow(id: "2", name: "Beta", priority: 2),
            TaskRow(id: "3", name: "Gamma", priority: 1),
            TaskRow(id: "1", name: "Alpha", priority: 3),
        ]

        @State private var selection: Set<String> = []
        @State private var sortOrder: [TableSortDescriptor<TaskRow>] = [
            TableSortDescriptor(\.name, columnTitle: "Name", order: .forward)
        ]

        var body: some View {
            VStack {
                Text("Picked: \(selection.sorted().joined(separator: ","))")
                Table(rows, selection: $selection, sortOrder: $sortOrder) {
                    TableColumn("Name", value: \.name)
                    TableColumn("Priority", value: \.priority) { row in
                        Text("P\(row.priority)")
                    }
                }
            }
        }
    }

    @Test("Table supports Set<ID> multi-selection and interactive column sort toggling")
    func tableMultiSelectAndSorting() {
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(SortableTableHost())

        // Initially sorted by Name forward: Alpha, Beta, Gamma
        let initialCells = backend.findWidgets(where: {
            $0.descriptor.kind == .text && ["Alpha", "Beta", "Gamma"].contains($0.descriptor.properties.text ?? "")
        }).compactMap(\.descriptor.properties.text)
        #expect(initialCells == ["Alpha", "Beta", "Gamma"])

        // Multi-select rows 0 (Alpha, id=1) and 2 (Gamma, id=3)
        let table = backend.findWidgets(where: { $0.descriptor.kind == .table }).first!
        backend.selectOption(table.handle, index: 0)
        backend.selectOption(table.handle, index: 2)
        reconciler.flushIfNeeded()
        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "Picked: 1,3" }).count == 1)

        // Toggle sort on column 0 ("Name") -> reverses to Gamma, Beta, Alpha
        backend.setDoubleValue(table.handle, value: 0)
        reconciler.flushIfNeeded()
        let reversedCells = backend.findWidgets(where: {
            $0.descriptor.kind == .text && ["Alpha", "Beta", "Gamma"].contains($0.descriptor.properties.text ?? "")
        }).compactMap(\.descriptor.properties.text)
        #expect(reversedCells == ["Gamma", "Beta", "Alpha"])

        // Click column 1 ("Priority") -> sorts by priority forward: Gamma(P1), Beta(P2), Alpha(P3)
        backend.setDoubleValue(table.handle, value: 1)
        reconciler.flushIfNeeded()
        let priorityCells = backend.findWidgets(where: {
            $0.descriptor.kind == .text && ["Alpha", "Beta", "Gamma"].contains($0.descriptor.properties.text ?? "")
        }).compactMap(\.descriptor.properties.text)
        #expect(priorityCells == ["Gamma", "Beta", "Alpha"])
    }

    @Test("WindowGroup .commands builder extracts CommandMenu items declaratively")
    func commandsBuilderDSL() {
        let window = WindowGroup("Demo") {
            Text("Body")
        }.commands {
            CommandMenu("File") {
                Button("New Document") {}
                Button("Open...") {}
            }
        }
        #expect(window.commandMenus.count == 1)
        #expect(window.commandMenus[0].title == "File")
        #expect(window.commandMenus[0].items.map(\.title) == ["New Document", "Open..."])
    }
}
