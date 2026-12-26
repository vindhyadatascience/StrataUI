import Foundation
import Testing
@testable import TepCore

/// What people and the app can do with windows.
@MainActor
@Suite("Window management")
struct WindowManagementTests {
    /// A host with windows of its own, which keeps what it is asked to open.
    @MainActor private final class Host {
        var requests: [TepWindowOpenRequest] = []
        var dismissed: [(id: String, withoutAsking: Bool)] = []
        /// What the main window was told.
        var main: [String] = []
        let window: TepHostWindow
        let backend = MockBackend(autoFlush: true)
        private(set) var reconciler: Reconciler!

        init<A: App>(_ app: A, hasWindows: Bool = true) {
            let log = Log()
            window = TepHostWindow(setTitle: { _ in }, present: { log.lines.append("forward") })
            window.close = { log.lines.append($0 ? "close at once" : "close") }
            window.setHidden = { log.lines.append($0 ? "hide" : "show") }
            self.log = log
            var environment = EnvironmentValues()
            environment.hostWindow = window
            if hasWindows {
                let manager = TepPlatformWindowManager.shared
                manager.onOpenWindow = { [unowned self] in requests.append($0); return true }
                manager.onDismissWindow = { [unowned self] in
                    dismissed.append(($0, manager.dismissesWithoutAsking))
                    return true
                }
            }
            reconciler = Reconciler(backend: backend, environment: environment)
            reconciler.mount(app: app)
        }

        private final class Log { var lines: [String] = [] }
        private let log: Log
        var mainLog: [String] { log.lines }

        /// What a window that was opened shows.
        func content(_ index: Int) -> MockBackend {
            let backend = MockBackend(autoFlush: true)
            let reconciler = Reconciler(backend: backend)
            reconciler.mount(requests[index].makeRootView())
            opened.append(reconciler)
            return backend
        }
        private var opened: [Reconciler] = []

        func end() {
            for reconciler in opened { reconciler.unmount() }
            reconciler.unmount()
            window.didClose()
            TepPlatformWindowManager.shared.reset()
        }
    }

    private func texts(_ backend: MockBackend) -> [String] {
        backend.findWidgets { $0.descriptor.kind == .text }.compactMap(\.descriptor.properties.text)
    }

    private func tap(_ title: String, in backend: MockBackend, sourceLocation: SourceLocation = #_sourceLocation) throws {
        let labels = backend.findWidgets { $0.descriptor.kind == .text && $0.descriptor.properties.text == title }.map(\.handle)
        let button = backend.findWidgets {
            $0.descriptor.kind == .button && ($0.descriptor.properties.title == title || $0.children.contains(where: labels.contains))
        }.first
        try backend.tap(#require(button, "no button \(title)", sourceLocation: sourceLocation).handle)
    }

    // MARK: - Windows that show a value

    private struct NotesApp: App {
        struct Main: View {
            @Environment(\.openWindow) private var openWindow
            @Environment(\.pushWindow) private var pushWindow
            @Environment(\.dismissWindow) private var dismissWindow
            @Environment(\.supportsMultipleWindows) private var hasWindows
            var body: some View {
                Text(hasWindows ? "many windows" : "one window")
                Button("Three") { openWindow(value: 3) }
                Button("Four") { openWindow(id: "note", value: 4) }
                Button("Word") { openWindow(value: "word") }
                Button("Another") { openWindow(id: "main") }
                Button("Push") { pushWindow(value: 5) }
                Button("Close three") { dismissWindow(value: 3) }
                Button("Close notes") { dismissWindow(id: "note") }
                Button("Close this") { dismissWindow() }
            }
        }
        var body: some Scene {
            WindowGroup("Notes", id: "main") { Main() }
            WindowGroup("Note", id: "note", for: Int.self) { number in
                Text("note \(number.wrappedValue ?? -1)")
                Button("Next") { number.wrappedValue = (number.wrappedValue ?? 0) + 1 }
            }
            WindowGroup(for: String.self) { word in Text(word.wrappedValue) } defaultValue: { "none" }
        }
    }

    @Test("A window group opens a window for each value, and the same one for the same value")
    func valueWindows() throws {
        let host = Host(NotesApp())
        defer { host.end() }
        #expect(texts(host.backend).contains("many windows"))
        try tap("Three", in: host.backend)
        try tap("Four", in: host.backend)
        try tap("Three", in: host.backend)
        try tap("Word", in: host.backend)
        #expect(host.requests.map(\.id) == ["note 3", "note 4", "note 3", "WindowGroup String \"word\""])
        let three = host.content(0)
        #expect(texts(three) == ["note 3"])
        try tap("Next", in: three)
        #expect(texts(three) == ["note 4"])
        #expect(texts(host.content(3)) == ["word"])

        try tap("Close three", in: host.backend)
        #expect(host.dismissed.map(\.id) == ["note 3"])
        try tap("Close notes", in: host.backend)
        #expect(host.dismissed.map(\.id) == ["note 3", "note 4"])
        try tap("Close this", in: host.backend)
        #expect(host.mainLog == ["close"])
    }

    @Test("openWindow of a window group without a value opens another window each time")
    func moreWindows() throws {
        let host = Host(NotesApp())
        defer { host.end() }
        try tap("Another", in: host.backend)
        try tap("Another", in: host.backend)
        #expect(host.requests.map(\.id) == ["main", "main (2)"])
        host.requests[0].onDidClose()
        try tap("Another", in: host.backend)
        #expect(host.requests.last?.id == "main")
    }

    @Test("pushWindow hides the window it is called in until the new one closes")
    func pushed() throws {
        let host = Host(NotesApp())
        defer { host.end() }
        try tap("Push", in: host.backend)
        #expect(host.requests.map(\.id) == ["note 5"])
        #expect(host.mainLog == ["hide"])
        host.requests[0].onDidClose()
        #expect(host.mainLog == ["hide", "show"])
    }

    @Test("Where an app has one window, that of a value covers it")
    func valueSheet() throws {
        let host = Host(NotesApp(), hasWindows: false)
        defer { host.end() }
        #expect(texts(host.backend).contains("one window"))
        try tap("Three", in: host.backend)
        #expect(texts(host.backend).contains("note 3"))
        try tap("Four", in: host.backend)
        #expect(texts(host.backend).contains("note 4") && !texts(host.backend).contains("note 3"))
        try tap("Close notes", in: host.backend)
        #expect(!texts(host.backend).contains { $0.hasPrefix("note") })
    }

    // MARK: - Which one the app starts with

    private struct WelcomeApp: App {
        var body: some Scene {
            UtilityWindow("Tools", id: "tools") { Text("tools") }
            WindowGroup("Project", id: "project") { Text("project") }
                .defaultLaunchBehavior(.suppressed)
            Window("Notes", id: "notes") { Text("notes") }
            Window("Welcome", id: "welcome") { Text("welcome") }
                .defaultLaunchBehavior(.presented)
                .defaultSize(width: 300, height: 200)
                .commands { CommandMenu("Extra") { Button("More") {} } }
        }
    }

    private struct SuppressedApp: App {
        var body: some Scene {
            UtilityWindow("Tools", id: "tools") { Text("tools") }
            WindowGroup("Project") { Text("project") }.defaultLaunchBehavior(.suppressed)
            Window("Notes", id: "notes") { Text("notes") }
        }
    }

    @Test("An app starts with the scene that is presented, or the first that isn't suppressed")
    func launchBehavior() {
        let welcome = Host(WelcomeApp())
        #expect(texts(welcome.backend).contains("welcome"))
        #expect(welcome.backend.findWidgets { $0.descriptor.properties.isCommandMenu == true }.compactMap(\.descriptor.properties.title).sorted()
            == ["Edit", "Extra", "File", "View", "Window"])
        #expect(TepAppLauncher.primaryTitle(of: WelcomeApp()) == "Welcome")
        #expect(TepAppLauncher.primaryWindowSize(of: WelcomeApp()) == CGSize(width: 300, height: 200))
        #expect(!welcome.window.endsApp)
        welcome.end()

        let notes = Host(SuppressedApp())
        #expect(texts(notes.backend) == ["notes"])
        #expect(notes.window.endsApp)
        notes.end()
    }

    // MARK: - What a window allows

    private struct StrictApp: App {
        struct Main: View {
            @State private var isBusy = true
            @State private var isShown = true
            var body: some View {
                Button("Done") { isBusy = false }
                Button("Leave") { isShown = false }
                if isShown {
                    Text("work")
                        .windowDismissBehavior(isBusy ? .disabled : .automatic)
                        .windowResizeBehavior(.disabled)
                        .windowMinimizeBehavior(.enabled)
                }
            }
        }
        var body: some Scene {
            WindowGroup { Main() }
                .windowBackgroundDragBehavior(.enabled)
                .windowLevel(.floating)
        }
    }

    @Test("Views and scenes say what people can do with a window")
    func traits() throws {
        let host = Host(StrictApp())
        defer { host.end() }
        var expected = TepWindowTraits()
        expected.movesByBackground = true
        expected.staysAboveMainWindow = true
        expected.canResize = false
        expected.canClose = false
        #expect(host.window.traits == expected)
        try tap("Done", in: host.backend)
        expected.canClose = true
        #expect(host.window.traits == expected)
        try tap("Leave", in: host.backend)
        expected.canResize = true
        #expect(host.window.traits == expected)
    }

    private struct PlacedApp: App {
        var body: some Scene {
            WindowGroup { Text("placed") }
                .defaultWindowPlacement { content, context in
                    let size = content.sizeThatFits(.unspecified)
                    return WindowPlacement(.topTrailing, width: size.width * 2, height: context.defaultDisplay.visibleRect.height / 2)
                }
        }
    }

    @Test("A scene can size its window from the content and the display")
    func placement() {
        let host = Host(PlacedApp())
        defer { host.end() }
        let display = DisplayProxy(bounds: CGRect(x: 0, y: 0, width: 1000, height: 800), visibleRect: CGRect(x: 0, y: 0, width: 1000, height: 700))
        let size = host.window.placedSize(default: CGSize(width: 10, height: 10), display: display) { _ in CGSize(width: 120, height: 30) }
        #expect(size == CGSize(width: 240, height: 350))
        // Its top trailing corner is in that of the display without the bars, its title bar and edges included.
        let below = DisplayProxy(bounds: CGRect(x: 0, y: 0, width: 1000, height: 800), visibleRect: CGRect(x: 60, y: 40, width: 940, height: 700))
        let placed = host.window.placed(default: CGSize(width: 10, height: 10), frame: CGSize(width: 10, height: 50), display: below) { _ in CGSize(width: 120, height: 30) }
        #expect(placed.x == 750 && placed.y == 40)
    }

    private struct PositionedApp: App {
        var body: some Scene { WindowGroup { Text("placed") }.defaultPosition(.bottom) }
    }

    private struct PointApp: App {
        var body: some Scene {
            WindowGroup { Text("placed") }
                .defaultPosition(.bottom)
                .defaultWindowPlacement { _, context in WindowPlacement(x: context.defaultDisplay.visibleRect.minX + 30) }
        }
    }

    @Test("A scene can say where its window goes, on its own or with the size")
    func position() {
        let display = DisplayProxy(bounds: CGRect(x: 0, y: 0, width: 1000, height: 800), visibleRect: CGRect(x: 60, y: 40, width: 940, height: 700))
        func placed(_ window: TepHostWindow, _ width: CGFloat = 200) -> (size: CGSize?, x: CGFloat?, y: CGFloat?) {
            window.placed(default: CGSize(width: width, height: 100), frame: CGSize(width: 0, height: 40), display: display) { _ in .zero }
        }
        let host = Host(PositionedApp())
        let bottom = placed(host.window), wide = placed(host.window, 3000)
        host.end()
        #expect(bottom.size == nil && bottom.x == 430 && bottom.y == 600)
        #expect(wide.x == 60) // larger than the display
        let other = Host(PointApp())
        let point = placed(other.window)
        other.end()
        #expect(point.size == CGSize(width: 200, height: 100) && point.x == 90 && point.y == nil)
    }

    @Test("onInteractiveResizeChange tells once when resizing starts, and once when it stops")
    func resizing() async throws {
        let window = TepHostWindow(setTitle: { _ in }, present: {})
        defer { window.didClose() }
        var environment = EnvironmentValues()
        environment.hostWindow = window
        var told: [Bool] = []
        let reconciler = Reconciler(backend: MockBackend(autoFlush: true), environment: environment)
        reconciler.mount(Text("size").onInteractiveResizeChange { told.append($0) })
        window.isResized()
        window.isResized()
        #expect(told == [true])
        for _ in 0..<100 where told.count < 2 { try await Task.sleep(for: .milliseconds(50)) }
        #expect(told == [true, false])
        reconciler.unmount()
        window.isResized()
        #expect(told.count == 2)
    }

    private struct ForgetfulApp: App {
        struct Main: View {
            @SceneStorage("count") private var count = 0
            var body: some View { Button("Count \(count)") { count += 1 } }
        }
        let behavior: SceneRestorationBehavior
        init() { self.init(.automatic) }
        init(_ behavior: SceneRestorationBehavior) { self.behavior = behavior }
        var body: some Scene { WindowGroup { Main() }.restorationBehavior(behavior) }
    }

    @Test("A scene that isn't restored keeps its storage only while its window is there")
    func restoration() throws {
        for (behavior, kept) in [(SceneRestorationBehavior.automatic, "Count 1"), (.disabled, "Count 0")] {
            var environment = EnvironmentValues()
            environment.sceneStorageStore = InMemoryPreferencesStore()
            for expected in ["Count 0", kept] {
                let backend = MockBackend(autoFlush: true)
                let reconciler = Reconciler(backend: backend, environment: environment)
                reconciler.mount(app: ForgetfulApp(behavior))
                try tap(expected, in: backend)
                if expected == "Count 0" { try tap("Count 1", in: backend); try? tap("Count 2", in: backend) }
                reconciler.unmount()
                if behavior == .automatic { (environment.sceneStorageStore as? InMemoryPreferencesStore)?.set(1, forKey: "count") }
            }
        }
    }

    // MARK: - Links and alerts

    private struct LinksApp: App {
        @State private var isAsking = false
        struct Main: View {
            @Binding var isAsking: Bool
            @Environment(\.dismissWindow) private var dismissWindow
            var body: some View {
                SettingsLink()
                SettingsLink { Text("Options") }
                WindowVisibilityToggle(windowID: "tools")
                HelpLink { isAsking = true }
                Button("Close at once") {
                    withTransaction(\.dismissBehavior, .destructive) { dismissWindow(id: "tools") }
                }
            }
        }
        var body: some Scene {
            AlertScene("Lost?", isPresented: $isAsking) { Button("Yes") {} } message: { Text("Ask someone.") }
            WindowGroup { Main(isAsking: $isAsking) }
            UtilityWindow("Tools", id: "tools") { Text("tools") }
            Settings { Text("settings") }
        }
    }

    private struct ShortcutsApp: App {
        var body: some Scene {
            WindowGroup { Text("main") }
            WindowGroup("Note", id: "note") { Text("note") }.keyboardShortcut("n", modifiers: [.command, .shift])
            Window("Log", id: "log") { Text("log") }.keyboardShortcut("0").defaultSize(width: 300, height: 200)
            Window("Plain", id: "plain") { Text("plain") }
            Window("Hidden", id: "hidden") { Text("hidden") }.keyboardShortcut("h").commandsRemoved()
            UtilityWindow("Tools", id: "tools") { Text("tools") }.keyboardShortcut("t")
            Settings { Text("settings") }.keyboardShortcut(nil)
        }
    }

    @Test("A window's command opens it with its shortcut")
    func shortcuts() throws {
        let host = Host(ShortcutsApp())
        defer { host.end() }
        func shortcut(_ title: String) throws -> KeyboardShortcutDescriptor? {
            try #require(host.backend.widgets.values.filter { $0.descriptor.kind == .button }.first { $0.descriptor.properties.title == title }).descriptor.properties.keyboardShortcut
        }
        #expect(try shortcut("Log") == KeyboardShortcutDescriptor(key: "0", modifiers: .command))
        #expect(try shortcut("New Note Window") == KeyboardShortcutDescriptor(key: "n", modifiers: [.command, .shift]))
        #expect(try shortcut("Plain") == nil && shortcut("Settings…") == nil)
        #expect(!host.backend.widgets.values.filter { $0.descriptor.kind == .button }.contains { $0.descriptor.properties.title == "Hidden" })
        for title in ["Log", "New Note Window", "New Note Window", "Plain", "Show Tools"] { try tap(title, in: host.backend) }
        #expect(host.requests.map(\.id) == ["log", "note", "note (2)", "plain", "tools"])
        #expect(host.requests.first?.defaultWidth == 300)
    }

    @Test("Links open settings and windows, and say whether a window is open")
    func links() throws {
        let host = Host(LinksApp())
        defer { host.end() }
        try tap("Settings…", in: host.backend)
        try tap("Options", in: host.backend)
        #expect(host.requests.map(\.kind) == ["settings", "settings"])
        try tap("Show Tools", in: host.backend)
        #expect(host.requests.last?.id == "tools")
        #expect(host.requests.last?.kind == "utility")
        host.reconciler.flushIfNeeded()
        try tap("Hide Tools", in: host.backend)
        host.reconciler.flushIfNeeded()
        try tap("Show Tools", in: host.backend)
        try tap("Close at once", in: host.backend)
        host.reconciler.flushIfNeeded()
        #expect(host.dismissed.map(\.id) == ["tools", "tools"])
        #expect(host.dismissed.map(\.withoutAsking) == [false, true])
        try tap("Show Tools", in: host.backend)
    }

    @Test("An alert of the app is shown in its main window")
    func alertScene() throws {
        let host = Host(LinksApp())
        defer { host.end() }
        let alert = { host.backend.findWidgets { $0.descriptor.kind == .alert && $0.descriptor.properties.isPresented == true }.first }
        #expect(alert() == nil)
        let help = host.backend.findWidgets { $0.descriptor.kind == .button && $0.descriptor.properties.accessibilityLabel == "Help" }.first
        try host.backend.tap(#require(help).handle)
        #expect(alert()?.descriptor.properties.alertTitle == "Lost?")
    }
}
