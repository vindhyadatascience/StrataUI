import TepCore
import Testing

@Suite("Interactive Navigation, TabView & @ViewBuilder Picker")
@MainActor
struct NavigationAndSelectionTests {
    // MARK: - NavigationPath & NavigationStack

    private struct RecordItem: Hashable {
        let id: Int
        let name: String
    }

    private struct DetailScreen: View {
        @Environment(\.dismiss) private var dismiss
        let title: String

        var body: some View {
            VStack {
                Text("Detail: \(title)")
                Button("Go Back") {
                    dismiss()
                }
            }
        }
    }

    private struct UnmanagedNavView: View {
        var body: some View {
            NavigationStack {
                VStack {
                    Text("Home Root")
                    NavigationLink("Open Summary") {
                        DetailScreen(title: "Summary")
                    }
                }
            }
        }
    }

    @Test("Unmanaged NavigationStack pushes NavigationLink destination and pops via dismiss or back action")
    func unmanagedNavigationPushAndPop() {
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(UnmanagedNavView())

        let navStack = backend.findWidgets(where: { $0.descriptor.kind == .navigationStack }).first
        #expect(navStack?.descriptor.properties.canGoBack == false)
        #expect(navStack?.descriptor.properties.navigationDepth == 0)
        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "Home Root" }).count == 1)

        // Tap NavigationLink to push destination
        let link = backend.findWidgets(where: { $0.descriptor.kind == .navigationLink }).first
        #expect(link != nil)
        backend.tap(link!.handle)
        reconciler.flushIfNeeded()

        let updatedStack = backend.findWidgets(where: { $0.descriptor.kind == .navigationStack }).first
        #expect(updatedStack?.descriptor.properties.canGoBack == true)
        #expect(updatedStack?.descriptor.properties.navigationDepth == 1)
        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "Detail: Summary" }).count == 1)
        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "Home Root" }).isEmpty)

        // Pop via Environment(\.dismiss)
        let backButton = backend.findWidgets(where: { $0.descriptor.properties.title == "Go Back" }).first
        #expect(backButton != nil)
        backend.tap(backButton!.handle)
        reconciler.flushIfNeeded()

        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "Home Root" }).count == 1)
        #expect(backend.findWidgets(where: { $0.descriptor.kind == .navigationStack }).first?.descriptor.properties.canGoBack == false)

        // Push again, then pop via native NavigationStack back button action
        let linkAgain = backend.findWidgets(where: { $0.descriptor.kind == .navigationLink }).first!
        backend.tap(linkAgain.handle)
        reconciler.flushIfNeeded()
        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "Detail: Summary" }).count == 1)

        backend.tap(updatedStack!.handle)
        reconciler.flushIfNeeded()
        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "Home Root" }).count == 1)
    }

    private struct PathDrivenNavView: View {
        @State private var path: NavigationPath

        init(initialPath: NavigationPath = NavigationPath()) {
            _path = State(initialValue: initialPath)
        }

        var body: some View {
            NavigationStack(path: $path) {
                VStack {
                    Text("Depth: \(path.count)")
                    NavigationLink("Inspect Alpha", value: RecordItem(id: 1, name: "Alpha"))
                    Button("Push Beta") {
                        path.append(RecordItem(id: 2, name: "Beta"))
                    }
                }
                .navigationDestination(for: RecordItem.self) { item in
                    VStack {
                        Text("Item #\(item.id): \(item.name)")
                        NavigationLink("Inspect Nested", value: RecordItem(id: item.id + 10, name: "\(item.name)+"))
                        Button("Pop One") {
                            path.removeLast()
                        }
                    }
                }
            }
        }
    }

    @Test("NavigationStack(path:) supports value NavigationLink, multi-level push/pop, and initial non-empty path")
    func pathDrivenNavigationStack() {
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(PathDrivenNavView())

        // Tap value-based NavigationLink
        let link = backend.findWidgets(where: {
            $0.descriptor.kind == .navigationLink && $0.descriptor.properties.title == "Inspect Alpha"
        }).first
        #expect(link != nil)
        backend.tap(link!.handle)
        reconciler.flushIfNeeded()

        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "Item #1: Alpha" }).count == 1)
        #expect(backend.findWidgets(where: { $0.descriptor.kind == .navigationStack }).first?.descriptor.properties.navigationDepth == 1)

        // Push a second level from inside the destination
        let nestedLink = backend.findWidgets(where: {
            $0.descriptor.kind == .navigationLink && $0.descriptor.properties.title == "Inspect Nested"
        }).first
        #expect(nestedLink != nil)
        backend.tap(nestedLink!.handle)
        reconciler.flushIfNeeded()

        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "Item #11: Alpha+" }).count == 1)
        #expect(backend.findWidgets(where: { $0.descriptor.kind == .navigationStack }).first?.descriptor.properties.navigationDepth == 2)

        // Pop back one level via path.removeLast()
        let popBtn = backend.findWidgets(where: { $0.descriptor.properties.title == "Pop One" }).first!
        backend.tap(popBtn.handle)
        reconciler.flushIfNeeded()
        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "Item #1: Alpha" }).count == 1)

        // Mount with an initial non-empty NavigationPath
        let deepBackend = MockBackend()
        let deepReconciler = Reconciler(backend: deepBackend)
        var initial = NavigationPath()
        initial.append(RecordItem(id: 42, name: "DeepLink"))
        deepReconciler.mount(PathDrivenNavView(initialPath: initial))

        #expect(deepBackend.findWidgets(where: { $0.descriptor.properties.text == "Item #42: DeepLink" }).count == 1)
    }

    private struct TypedArrayNavView: View {
        @State private var route: [String] = []

        var body: some View {
            NavigationStack(path: $route) {
                VStack {
                    Text("Typed Root")
                    NavigationLink("Go To Profile", value: "profile")
                }
                .navigationDestination(for: String.self) { slug in
                    Text("Slug: \(slug)")
                }
            }
        }
    }

    @Test("NavigationStack(path: Binding<[Data]>) supports typed array paths")
    func typedArrayNavigationPath() {
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(TypedArrayNavView())

        let link = backend.findWidgets(where: { $0.descriptor.kind == .navigationLink }).first!
        backend.tap(link.handle)
        reconciler.flushIfNeeded()

        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "Slug: profile" }).count == 1)
    }

    // MARK: - Interactive TabView(selection:) + .tabItem + .tag

    private enum AppTab: String, Hashable {
        case home
        case search
        case profile
    }

    private struct BoundTabHost: View {
        @State private var selected: AppTab = .home

        var body: some View {
            VStack {
                Text("Selected: \(selected.rawValue)")
                TabView(selection: $selected) {
                    Text("Home Pane")
                        .tabItem { Label("Home", systemImage: "house") }
                        .tag(AppTab.home)

                    Text("Search Pane")
                        .tag(AppTab.search)
                        .tabItem { Label("Search", systemImage: "magnifyingglass") }

                    Text("Profile Pane")
                        .tabItem {
                            Image(systemName: "person")
                            Text("Profile")
                        }
                        .tag(AppTab.profile)
                }
            }
        }
    }

    @Test("TabView(selection:) extracts .tabItem titles/icons, handles both .tag orders, and switches active pane")
    func boundTabViewSwitching() {
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(BoundTabHost())

        let tabWidget = backend.findWidgets(where: { $0.descriptor.kind == .tabView }).first
        #expect(tabWidget != nil)
        #expect(tabWidget?.descriptor.properties.options == ["Home", "Search", "Profile"])
        #expect(tabWidget?.descriptor.properties.tabIcons == ["house", "magnifyingglass", "person"])
        #expect(tabWidget?.descriptor.properties.selectedIndex == 0)
        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "Home Pane" }).count == 1)
        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "Search Pane" }).isEmpty)

        // Select second tab (uses .tag().tabItem() order)
        backend.selectOption(tabWidget!.handle, index: 1)
        reconciler.flushIfNeeded()

        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "Selected: search" }).count == 1)
        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "Search Pane" }).count == 1)
        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "Home Pane" }).isEmpty)

        // Select third tab (uses TupleView Image+Text in .tabItem)
        backend.selectOption(tabWidget!.handle, index: 2)
        reconciler.flushIfNeeded()

        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "Profile Pane" }).count == 1)
        #expect(backend.findWidgets(where: { $0.descriptor.kind == .tabView }).first?.descriptor.properties.selectedIndex == 2)
    }

    // MARK: - @ViewBuilder Picker + .tag

    private enum SortOrder: String, CaseIterable, Hashable {
        case name = "Name"
        case date = "Date"
        case size = "Size"
    }

    private struct PickerHost: View {
        @State private var sort: SortOrder = .name
        @State private var tier: Int = 1

        var body: some View {
            VStack {
                Text("Sort: \(sort.rawValue) | Tier: \(tier)")
                Picker("Sort By", selection: $sort) {
                    ForEach(SortOrder.allCases, id: \.self) { order in
                        Text(order.rawValue)
                    }
                }
                .pickerStyle(.segmented)

                Picker("Tier", selection: $tier) {
                    Text("Free").tag(0)
                    Text("Pro").tag(1)
                    Text("Enterprise").tag(2)
                }
                .pickerStyle(.menu)
            }
        }
    }

    private struct SectionedPickerHost: View {
        @State private var choice = "b"

        var body: some View {
            Picker("Choice", selection: $choice) {
                Text("All").tag("all")
                Section("Letters") {
                    ForEach(["a", "b"], id: \.self) { Text("Letter \($0)").tag($0) }
                }
                ForEach([1, 2], id: \.self) { group in
                    Section("Group \(group)") { Text("Number \(group)").tag("\(group)") }
                }
            }
        }
    }

    @Test("A Picker offers the options in its sections, in order")
    func pickerOffersOptionsInSections() throws {
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(SectionedPickerHost())
        let picker = try #require(backend.findWidgets(where: { $0.descriptor.kind == .picker }).first)
        #expect(picker.descriptor.properties.options == ["All", "Letter a", "Letter b", "Number 1", "Number 2"])
        #expect(picker.descriptor.properties.selectedIndex == 2)
    }

    @Test("@ViewBuilder Picker extracts ForEach implicit tags and explicit .tag values with two-way updates")
    func viewBuilderPickerExtractionAndSelection() {
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(PickerHost())

        let sortPicker = backend.findWidgets(where: {
            $0.descriptor.kind == .picker && $0.descriptor.properties.title == "Sort By"
        }).first
        #expect(sortPicker?.descriptor.properties.options == ["Name", "Date", "Size"])
        #expect(sortPicker?.descriptor.properties.selectedIndex == 0)
        #expect(sortPicker?.descriptor.properties.pickerStyleName == "segmented")

        let tierPicker = backend.findWidgets(where: {
            $0.descriptor.kind == .picker && $0.descriptor.properties.title == "Tier"
        }).first
        #expect(tierPicker?.descriptor.properties.options == ["Free", "Pro", "Enterprise"])
        #expect(tierPicker?.descriptor.properties.selectedIndex == 1)
        #expect(tierPicker?.descriptor.properties.pickerStyleName == "menu")

        // Change both pickers via backend selection callbacks
        backend.selectOption(sortPicker!.handle, index: 2)
        backend.selectOption(tierPicker!.handle, index: 2)
        reconciler.flushIfNeeded()

        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "Sort: Size | Tier: 2" }).count == 1)
    }
}
