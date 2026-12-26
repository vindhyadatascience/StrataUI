import Testing
@testable import TepCore

@Suite("Window .commands menu bar")
@MainActor
struct CommandMenuHostTests {
    @Test("CommandGroup placements go to their standard menus")
    func groupMenuTitles() {
        #expect(CommandGroupPlacement.newItem.menuTitle == "File")
        #expect(CommandGroupPlacement.pasteboard.menuTitle == "Edit")
        #expect(CommandGroupPlacement.sidebar.menuTitle == "View")
        #expect(CommandGroupPlacement.windowList.menuTitle == "Window")
        #expect(CommandGroupPlacement.help.menuTitle == "Help")
        let group = CommandGroup(after: .saveItem) { Button("Export") {} }.asDescriptor()
        #expect(group.title == "File")
        #expect(group.placement == .saveItem)
        #expect(group.content != nil)
    }

    @Test("Menus merge by title and order File, Edit, View, custom, Window, Help")
    func mergedOrder() {
        let window = WindowGroup { Text("Body") }.commands {
            CommandGroup(replacing: .help) { Button("Docs") {} }
            CommandMenu("Tools") { Button("Run") {} }
            CommandGroup(after: .newItem) { Button("New") {} }
            CommandMenu("Debug") { Button("Step") {} }
            CommandGroup(before: .saveItem) { Button("Save All") {} }
            CommandGroup(after: .pasteboard) { Button("Paste Plain") {} }
        }
        let merged = _CommandMenuHost.merged(window.commandMenus)
        #expect(merged.map(\.title) == ["File", "Edit", "Tools", "Debug", "Help"])
        #expect(merged.first?.contents.count == 2) // both File groups
    }

    @Test("A WindowGroup without commands mounts its content directly")
    func noCommandsNoHost() {
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(AppSceneView(PlainApp()))
        #expect(!backend.widgets.values.contains { $0.descriptor.properties.hostsCommandMenus == true })
    }

    @Test("A WindowGroup with commands mounts a menu host with one menu per title")
    func commandsMountHost() {
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(AppSceneView(MenuApp()))
        let menus = backend.widgets.values.filter { $0.descriptor.properties.isCommandMenu == true }
        #expect(backend.widgets.values.contains { $0.descriptor.properties.hostsCommandMenus == true })
        #expect(Set(menus.compactMap(\.descriptor.properties.title)) == ["File", "Edit", "Tools"])
    }

    @Test("A Commands type of the app opens a window through its @Environment")
    func commandsEnvironment() throws {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(AppSceneView(GuideApp()))
        func isOpen() -> Bool { backend.widgets.values.contains { $0.descriptor.properties.text == "The guide" } }
        #expect(!isOpen())
        let item = try #require(backend.widgets.values.first { $0.descriptor.properties.title == "Show Guide" })
        backend.tap(item.handle)
        reconciler.flushIfNeeded()
        #expect(isOpen())
    }
}

private struct GuideCommands: Commands {
    @Environment(\.openWindow) private var openWindow
    var body: some Commands {
        CommandGroup(replacing: .help) { Button("Show Guide") { openWindow(id: "guide") } }
    }
}

private struct GuideApp: App {
    var body: some Scene {
        WindowGroup { Text("Plain") }.commands { GuideCommands() }
        Window("Guide", id: "guide") { Text("The guide") }
    }
}

private struct PlainApp: App {
    var body: some Scene { WindowGroup { Text("Plain") } }
}

private struct MenuApp: App {
    var body: some Scene {
        WindowGroup { Text("Menus") }.commands {
            CommandMenu("Tools") { Button("Run") {} }
            CommandGroup(after: .newItem) { Button("New") {} }
        }
    }
}
