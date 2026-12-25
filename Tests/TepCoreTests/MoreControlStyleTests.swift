import Foundation
import Testing
@testable import TepCore
@testable import TepGTK

@MainActor
@Suite("Styles of control groups, editors, pages and arrangements")
struct MoreControlStyleTests {
    private func mount<V: View>(_ view: V) -> (MockBackend, Reconciler) {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(view)
        return (backend, reconciler)
    }

    private func texts(_ backend: MockBackend) -> Set<String> {
        Set(backend.findWidgets { $0.descriptor.kind == .text }.compactMap(\.descriptor.properties.text))
    }

    @Test("A control group is a row, a menu, or what the app's style makes of it")
    func controlGroups() throws {
        struct Boxed: ControlGroupStyle {
            func makeBody(configuration: Configuration) -> some View {
                VStack { configuration.label; ControlGroup(configuration) }
            }
        }
        let group = ControlGroup("Edit") { Button("Cut") {}; Button("Copy") {} }

        let (row, rowReconciler) = mount(group)
        defer { rowReconciler.unmount() }
        #expect(row.findWidgets { $0.descriptor.kind == .hStack }.first?.children.count == 2)
        #expect(!texts(row).contains("Edit"))

        let (menu, menuReconciler) = mount(group.controlGroupStyle(.menu))
        defer { menuReconciler.unmount() }
        let button = try #require(menu.findWidgets { $0.descriptor.kind == .menu }.first)
        #expect(texts(menu).contains("Edit") || button.descriptor.properties.title == "Edit")
        #expect(menu.findWidgets { $0.descriptor.kind == .hStack }.isEmpty)

        let (boxed, boxedReconciler) = mount(group.controlGroupStyle(Boxed()))
        defer { boxedReconciler.unmount() }
        #expect(texts(boxed).contains("Edit"))
        #expect(boxed.findWidgets { $0.descriptor.kind == .button }.count == 2)
    }

    @Test("A control group in a menu is its items")
    func controlGroupInMenu() throws {
        func items(_ content: some View) -> Int {
            let (backend, reconciler) = mount(Menu("More") { content })
            defer { reconciler.unmount() }
            return backend.findWidgets { $0.descriptor.kind == .button }.count
        }
        #expect(items(ControlGroup("Edit") { Button("Cut") {}; Button("Copy") {} }) == 2)
    }

    @Test("Text editors have a style of their own")
    func textEditors() throws {
        func style(_ view: some View) throws -> String? {
            let (backend, reconciler) = mount(view)
            defer { reconciler.unmount() }
            return try #require(backend.findWidgets { $0.descriptor.kind == .textEditor }.first).descriptor.properties.textFieldStyleName
        }
        let editor = TextEditor(text: .constant("text"))
        #expect(try style(editor) == nil)
        #expect(try style(editor.textEditorStyle(.plain)) == "plain")
        #expect(try style(editor.textEditorStyle(.automatic).textEditorStyle(.plain)) == nil)
        #expect(try style(VStack { editor }.textFieldStyle(.plain)) == nil)
        #expect(try style(VStack { editor }.textEditorStyle(.roundedBorder)) == "roundedBorder")
    }

    @Test("Pages have dots as the style says, and need no tab items")
    func pageDots() throws {
        func dots(_ view: some View) throws -> (String?, Int) {
            let (backend, reconciler) = mount(view)
            defer { reconciler.unmount() }
            let tabs = try #require(backend.findWidgets { $0.descriptor.kind == .tabView }.first)
            return (tabs.descriptor.properties.pageDots, tabs.descriptor.properties.options?.count ?? 0)
        }
        let two = TabView { Text("one"); Text("two") }, one = TabView { Text("one") }
        #expect(try dots(two.tabViewStyle(.page)) == ("always", 2))
        #expect(try dots(two.tabViewStyle(.page(indexDisplayMode: .never))) == ("never", 2))
        #expect(try dots(one.tabViewStyle(.page)) == ("never", 1))
        #expect(try dots(one.tabViewStyle(.page(indexDisplayMode: .always))) == ("always", 1))
        #expect(try dots(two.tabViewStyle(.page).indexViewStyle(.page(backgroundDisplayMode: .always))) == ("background", 2))
        #expect(try dots(two.tabViewStyle(.verticalPage)) == ("always", 2))
        #expect(try dots(TabView { Text("one").tabItem { Text("One") } }).0 == nil)
    }

    @Test("An arrangement splits the room or lies over, or is the app's own")
    func arrangements() throws {
        struct Reversed: ArrangementViewStyle {
            func makeBody(configuration: Configuration) -> some View {
                HStack { configuration.secondary; configuration.primary }
            }
        }
        func kinds(_ view: some View) -> Set<WidgetKind> {
            let (backend, reconciler) = mount(view)
            defer { reconciler.unmount() }
            #expect(texts(backend) == ["map", "list"])
            return Set(backend.widgets.values.map(\.descriptor.kind))
        }
        let both = ArrangementView { Text("map") } secondary: { Text("list") }
        #expect(kinds(both.arrangementViewStyle(.overlay)).contains(.zStack))
        #expect(kinds(both.arrangementViewStyle(Reversed())).contains(.hStack))
        _ = kinds(both)
        _ = kinds(both.arrangementViewStyle(.split.axes(.horizontal)))
    }

    @Test("A view whose widget becomes another kind gets a new one, with the views that were in it")
    func changedKind() throws {
        struct Turning: View {
            @State private var isWide = true
            var body: some View {
                VStack {
                    Button("Turn") { isWide.toggle() }
                    let layout = isWide ? AnyLayout(HStackLayout()) : AnyLayout(ZStackLayout())
                    layout { Text("one"); Text("two") }
                }
            }
        }
        let (backend, reconciler) = mount(Turning())
        defer { reconciler.unmount() }
        let row = try #require(backend.findWidgets { $0.descriptor.kind == .hStack }.first)
        let button = try #require(backend.findWidgets { $0.descriptor.kind == .button }.first)
        backend.tap(button.handle)
        reconciler.flushIfNeeded()
        let pile = try #require(backend.findWidgets { $0.descriptor.kind == .zStack }.first)
        #expect(pile.handle != row.handle && pile.children == row.children)
        #expect(backend.widgets[row.handle] == nil)
        #expect(backend.findWidgets { $0.descriptor.kind == .vStack }.first?.children == [button.handle, pile.handle])
    }

    @Test("Older names and those of single hosts are accepted")
    func names() throws {
        let (backend, reconciler) = mount(VStack {
            MenuButton("Old") { Button("Item") {} }.menuButtonStyle(BorderlessButtonMenuButtonStyle())
            PullDownButton("Older") { Button("Item") {} }
            Gauge(value: 0.5) { Text("g") }.gaugeStyle(.circular)
            Gauge(value: 0.5) { Text("g") }.gaugeStyle(.linear)
            TextField("name", text: .constant("")).textFieldStyle(.bordered)
            Rectangle().fill(.foreground)
            Text("t").foregroundStyle(.foreground).horizontalRadioGroupLayout()
                .presentedWindowStyle(.titleBar).presentedWindowToolbarStyle(.unified).toolbarForegroundStyle(.red, for: .automatic)
        }.navigationSplitViewStyle(.balanced))
        defer { reconciler.unmount() }
        #expect(backend.findWidgets { $0.descriptor.kind == .menu }.count == 2)
    }
}
