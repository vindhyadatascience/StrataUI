import Foundation
import Testing
@testable import TepCore

@Suite("Bars and tabs") @MainActor
struct BarsAndTabsTests {
    private func mounted(_ view: some View) -> (backend: MockBackend, reconciler: Reconciler) {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(view)
        return (backend, reconciler)
    }

    private enum Scope: String { case all, mine }

    @Test("Scopes are under a search field that is in use")
    func scopes() throws {
        var scope = Scope.all, text = ""
        func root(_ activation: SearchScopeActivation) -> some View {
            Text(verbatim: "content")
                .searchable(text: Binding(get: { text }, set: { text = $0 }))
                .searchScopes(Binding(get: { scope }, set: { scope = $0 }), activation: activation) {
                    Text("All").tag(Scope.all)
                    Text("Mine").tag(Scope.mine)
                }
        }
        let (backend, reconciler) = mounted(root(.automatic))
        #expect(backend.findFirst(kind: .picker) == nil)
        backend.setFocused(try #require(backend.findFirst(kind: .searchBar)).handle, isFocused: true)
        reconciler.flushIfNeeded()
        let picker = try #require(backend.findFirst(kind: .picker))
        #expect(picker.descriptor.properties.options == ["All", "Mine"] && picker.descriptor.properties.selectedIndex == 0)
        backend.selectOption(picker.handle, index: 1)
        #expect(scope == .mine)

        let (other, second) = mounted(root(.onTextEntry))
        other.setFocused(try #require(other.findFirst(kind: .searchBar)).handle, isFocused: true)
        second.flushIfNeeded()
        #expect(other.findFirst(kind: .picker) == nil)
        text = "a"
        second.mount(root(.onTextEntry))
        #expect(other.findFirst(kind: .picker) != nil)
    }

    private struct MoreTabs: TabContent {
        typealias TabValue = Int
        var body: some View { Tab("Third", systemImage: "star", value: 3) { Text(verbatim: "3") } }
    }

    @TabContentBuilder<Int> private func ownTabs(_ hasSecond: Bool) -> some TabContent<Int> {
        Tab("First", systemImage: "house", value: 1) { Text(verbatim: "1") }
        if hasSecond { Tab("Second", systemImage: "gear", value: 2) { Text(verbatim: "2") } }
        AnyTabContent(Tab("Fourth", systemImage: "bell", value: 4) { Text(verbatim: "4") })
    }

    @Test("Tabs can come from functions and types of the app's own")
    func tabContent() throws {
        let (backend, reconciler) = mounted(TabView(selection: .constant(2)) {
            ownTabs(true)
            MoreTabs()
        })
        withExtendedLifetime(reconciler) {
            let tabs = backend.findFirst(kind: .tabView)?.descriptor.properties
            #expect(tabs?.options == ["First", "Second", "Fourth", "Third"] && tabs?.selectedIndex == 1)
        }
    }

    @Test("A tab view's accessory is below each of its pages, but not in tab views inside")
    func accessory() {
        func root(_ isEnabled: Bool) -> some View {
            TabView(selection: .constant(1)) { ownTabs(false) }.tabViewBottomAccessory(isEnabled: isEnabled) { Text(verbatim: "playing") }
        }
        let (backend, reconciler) = mounted(root(true))
        #expect(backend.findWidgets { $0.descriptor.properties.text == "playing" }.count == 1)
        reconciler.mount(root(false))
        #expect(backend.findWidgets { $0.descriptor.properties.text == "playing" }.isEmpty)
    }

    @Test("Toolbars have menus for the title and for what is used less, and can leave items out")
    func toolbars() {
        let (backend, reconciler) = mounted(Text(verbatim: "x").toolbar {
            ToolbarItem { Button("Shown") {} }.visibilityPriority(.high)
            ToolbarItem { Button("Gone") {}.toolbarItemHidden() }
            DefaultToolbarItem(kind: .sidebarToggle)
        }.toolbarOverflowMenu { Button("Rare") {} }.toolbarTitleMenu { Button("Rename") {} })
        defer { reconciler.unmount() }
        #expect(backend.findWidgets { $0.descriptor.kind == .menu }.count == 2)
        let buttons = backend.findWidgets { $0.descriptor.kind == .button }
        #expect(buttons.map { $0.descriptor.properties.title } == ["Shown", "Rare", "Rename"])
    }
}
