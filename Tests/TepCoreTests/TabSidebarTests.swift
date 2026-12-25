import Foundation
import Testing
@testable import TepCore

@MainActor
@Suite("Sidebars of tabs, bars and search fields")
struct TabSidebarTests {
    enum Place: Hashable { case home, songs, albums, about, search }

    @Observable final class Model {
        var place = Place.home
        var added = 0
        var query = ""
        var selection: TextSelection?
        var placement = AdaptableTabBarPlacement.automatic
    }

    struct Placement: View {
        @Environment(\.tabBarPlacement) private var placement
        @Environment(\.isTabViewSidebarAvailable) private var hasSidebar
        var body: some View { Text("sidebar \(placement == .sidebar) \(hasSidebar)") }
    }

    struct Tabs: View {
        @Bindable var model: Model

        var body: some View {
            TabView(selection: $model.place) {
                Tab("Home", systemImage: "house", value: .home) { Placement() }
                TabSection("Library") {
                    Tab("Songs", systemImage: "music.note", value: .songs) { Text("songs") }
                    Tab("Albums", systemImage: "square.stack", value: .albums) { Text("albums") }
                        .tabPlacement(.sidebarOnly)
                }
                .sectionActions { Button("Add") { model.added += 1 } }
                Tab("About", systemImage: "info", value: .about) { Text("about") }
                Tab("Search", systemImage: "magnifyingglass", value: .search, role: .search) {
                    Text("found").searchable(text: $model.query)
                }
            }
            .tabViewSidebarHeader { Text("Header") }
            .tabViewSidebarFooter { Text("Footer") }
            .tabViewSidebarBottomBar { Text("Bottom") }
            .defaultAdaptableTabBarPlacement(model.placement)
            .tabViewSearchActivation(.searchTabSelection)
            .tabBarMinimizeBehavior(.onScrollDown)
        }
    }

    private func only(_ kind: WidgetKind, _ backend: MockBackend) throws -> (handle: WidgetHandle, properties: WidgetProperties) {
        let found = try #require(backend.widgets.first { $0.value.descriptor.kind == kind })
        return (found.key, found.value.descriptor.properties)
    }

    private func shows(_ text: String, _ backend: MockBackend) -> Bool {
        backend.widgets.values.contains { $0.descriptor.properties.text == text }
    }

    @Test("A sidebar has titles above its sections, their actions, and views around the tabs")
    func sidebar() throws {
        let backend = MockBackend(autoFlush: true), model = Model()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Tabs(model: model))
        let tabs = try only(.tabView, backend).properties
        #expect(tabs.options == ["Home", "Songs", "Albums", "About", "Search"])
        #expect(tabs.tabBarMinimizes == "onScrollDown")
        #expect(shows("sidebar true true", backend))
        #if !os(Windows) // strata-9r6d.56
        #expect(tabs.tabSections == ["", "Library", "", " ", ""])
        #expect(tabs.tabParts == ["header", "footer", "bottomBar", "actions:1"])
        #expect(shows("Header", backend) && shows("Bottom", backend))
        backend.tap(try only(.button, backend).handle)
        #expect(model.added == 1)
        #endif
    }

    @Test("An app that starts with a tab bar has one, without what belongs in a sidebar")
    func tabBar() throws {
        let backend = MockBackend(autoFlush: true), model = Model()
        model.placement = .tabBar
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Tabs(model: model))
        let tabs = try only(.tabView, backend).properties
        #expect(tabs.tabViewStyleName == "tabBarOnly")
        #expect(tabs.options == ["Home", "Songs", "About", "Search"])
        #expect(tabs.tabParts == nil && tabs.tabSections == nil)
        #expect(shows("sidebar false false", backend))
    }

    @Test("Choosing the search tab moves the focus to its field, again each time")
    func searchTab() throws {
        let backend = MockBackend(autoFlush: true), model = Model()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Tabs(model: model))
        for _ in 0..<2 {
            model.place = .search
            reconciler.flushIfNeeded()
            let field = try only(.searchBar, backend)
            #expect(field.properties.isFocused == true)
            backend.setFocused(field.handle, isFocused: true)
            backend.setFocused(field.handle, isFocused: false)
            reconciler.flushIfNeeded()
            #expect(try only(.searchBar, backend).properties.isFocused != true)
            model.place = .home
            reconciler.flushIfNeeded()
        }
    }

    @Test("A search field tells what is selected in it, and can be a button")
    func searchField() throws {
        let backend = MockBackend(autoFlush: true), model = Model()
        model.query = "pears"
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(
            Text("found").searchable(text: Binding { model.query } set: { model.query = $0 })
                .searchSelection(Binding { model.selection } set: { model.selection = $0 })
                .searchToolbarBehavior(.minimize)
        )
        let field = try only(.searchBar, backend)
        #expect(field.properties.isSearchMinimized == true)
        #expect(field.properties.textSelection != nil)
        backend.selectText(field.handle, 1..<3)
        #expect(model.selection == TextSelection(range: model.query.index(after: model.query.startIndex)..<model.query.index(model.query.startIndex, offsetBy: 3)))
    }

    @Test("The bar of a page is told where its title is and when to go away")
    func bar() {
        let backend = MockBackend()
        let shown = Reconciler(backend: backend)
        shown.mount(
            NavigationStack {
                Text("page").navigationTitle("Title")
                    .toolbarTitleAlignment(.leading)
                    .toolbarMinimizationBehavior(.onScrollDown, for: .navigationBar)
                    .toolbar {
                        ToolbarItem { Button("Hidden") {} }.defaultCustomization(.hidden)
                        ToolbarItem { Button("Kept") {} }.defaultCustomization(.hidden, options: .alwaysAvailable)
                        ToolbarItemGroup { Button("Grouped") {} } label: { Text("Group") }
                    }
                    .toolbarTitleMenu { Button("Rename") {} }
            }
        )
        let all = backend.widgets.values.map(\.descriptor.properties)
        #expect(all.contains { $0.titleAlignment == "leading" })
        #expect(all.contains { $0.barMinimizes == "onScrollDown" })
        #if !os(Windows) // strata-9r6d.56
        #expect(all.contains { $0.toolbarPlacement == "titleMenu" })
        #endif
        #expect(all.contains { $0.title == "Kept" } && all.contains { $0.title == "Grouped" })
        #expect(!all.contains { $0.title == "Hidden" })
    }

    private struct MyTabs: TabContent {
        var body: some TabContent<Int> {
            TabSection { Tab("One", systemImage: "1.circle", value: 1) { Text("one") } } header: { Text("Mine") }
        }
    }

    @Test("Sections are tab content, and names of the parts of standard views can be written")
    func types() {
        func isTabContent<T: TabContent>(_ content: T) -> Bool where T.TabValue == Int { true }
        #expect(isTabContent(TabSection("S") { Tab("One", systemImage: "1.circle", value: 1) { Text("one") } }))
        #expect(isTabContent(MyTabs()))
        let tab: Tab<Int, Text, DefaultTabLabel> = Tab("One", systemImage: "1.circle", value: 1) { Text("one") }
        #expect(tab.title == "One")
        typealias Search = SearchUnavailableContent
        let empty: ContentUnavailableView<Search.Label, Search.Description, Search.Actions> = .search(text: "x")
        #expect(empty.title.contains("x"))
    }
}
