import Foundation
import Testing
@testable import TepCore
@testable import TepAndroid
@testable import TepWinUI

@Suite("Window, Settings, SidebarCommands & Tier-1 UI/NSWindow + SplitViewController Shims")
@MainActor
struct WindowAndSplitViewShimTests {

    private func descriptors(in backend: MockBackend) -> [WidgetDescriptor] {
        backend.widgets.values.map(\.descriptor)
    }

    private func buttonHandle(titled title: String, in backend: MockBackend) -> WidgetHandle? {
        backend.widgets.first { $0.value.descriptor.kind == .button && $0.value.descriptor.properties.title == title }?.key
    }

    private func hasText(_ text: String, in backend: MockBackend) -> Bool {
        backend.widgets.values.contains { $0.descriptor.kind == .text && $0.descriptor.properties.text == text }
    }

    private func firstDescriptor(of kind: WidgetKind, in backend: MockBackend) -> WidgetDescriptor? {
        backend.widgets.values.first { $0.descriptor.kind == kind }?.descriptor
    }

    // MARK: - SwiftUI Window, Settings, openWindow, openSettings, dismissWindow

    struct MultiSceneApp: App {
        struct MainContent: View {
            @State var counter = 0
            @Environment(\.openWindow) var openWindow
            @Environment(\.dismissWindow) var dismissWindow
            @Environment(\.openSettings) var openSettings

            var body: some View {
                VStack {
                    Text("Count: \(counter)")
                    Button("Increment") { counter += 1 }
                    Button("Open Inspector") { openWindow(id: "inspector") }
                    Button("Close Inspector") { dismissWindow(id: "inspector") }
                    Button("Open Settings") { openSettings() }
                }
            }
        }

        struct InspectorContent: View {
            @Environment(\.dismiss) var dismiss
            var body: some View {
                VStack {
                    Text("Inspector Window Body")
                    Button("Close Self") { dismiss() }
                }
            }
        }

        struct SettingsContent: View {
            var body: some View {
                Text("Preferences Pane")
            }
        }

        var body: some Scene {
            WindowGroup("Main App") {
                MainContent()
            }
            .commands {
                SidebarCommands()
            }
            Window("Inspector", id: "inspector") {
                InspectorContent()
            }
            .defaultSize(width: 420, height: 320)
            Settings {
                SettingsContent()
            }
            .defaultSize(width: 500, height: 360)
        }
    }

    @Test("Window & Settings scenes open as native sheets when no multi-window host is installed and preserve primary @State")
    func auxiliaryScenesFallbackToSheetAndPreserveState() {
        TepPlatformWindowManager.shared.reset()
        defer { TepPlatformWindowManager.shared.reset() }

        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(app: MultiSceneApp())

        // Settings command item and SidebarCommands item are both emitted in command menus
        #expect(buttonHandle(titled: "Settings…", in: backend) != nil)
        #expect(buttonHandle(titled: "Toggle Sidebar", in: backend) != nil)

        // Mutate primary @State before opening auxiliary window
        let incHandle = buttonHandle(titled: "Increment", in: backend)
        #expect(incHandle != nil)
        backend.tap(incHandle!)
        #expect(hasText("Count: 1", in: backend))

        // Open Window("Inspector", id: "inspector")
        let openInspector = buttonHandle(titled: "Open Inspector", in: backend)
        backend.tap(openInspector!)

        let sheet = descriptors(in: backend).first { $0.kind == .sheet && $0.properties.isPresented == true }
        #expect(sheet?.properties.title == "Inspector")
        #expect(sheet?.properties.windowSceneID == "inspector")
        #expect(sheet?.properties.frame?.width == 420)
        #expect(sheet?.properties.frame?.height == 320)
        #expect(hasText("Inspector Window Body", in: backend))
        // Primary @State preserved!
        #expect(hasText("Count: 1", in: backend))

        // Dismiss via @Environment(\.dismiss) inside the auxiliary Window
        let closeSelf = buttonHandle(titled: "Close Self", in: backend)
        #expect(closeSelf != nil)
        backend.tap(closeSelf!)
        #expect(!descriptors(in: backend).contains { $0.kind == .sheet && $0.properties.isPresented == true })
        #expect(hasText("Count: 1", in: backend))

        // Open Settings via @Environment(\.openSettings)
        let openSettingsBtn = buttonHandle(titled: "Open Settings", in: backend)
        backend.tap(openSettingsBtn!)
        let settingsSheet = descriptors(in: backend).first { $0.kind == .sheet && $0.properties.isPresented == true }
        #expect(settingsSheet?.properties.title == "Settings")
        #expect(settingsSheet?.properties.windowSceneID == TepSceneIDs.settings)
        #expect(hasText("Preferences Pane", in: backend))
    }

    @Test("TepPlatformWindowManager delegates openWindow, openSettings, and dismissWindow to native desktop hosts")
    func nativeMultiWindowDelegation() {
        TepPlatformWindowManager.shared.reset()
        defer { TepPlatformWindowManager.shared.reset() }

        var openedRequests: [TepWindowOpenRequest] = []
        var dismissedIDs: [String] = []
        TepPlatformWindowManager.shared.onOpenWindow = { req in
            openedRequests.append(req)
            return true
        }
        TepPlatformWindowManager.shared.onDismissWindow = { id in
            dismissedIDs.append(id)
            return true
        }

        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(app: MultiSceneApp())

        let openInspector = buttonHandle(titled: "Open Inspector", in: backend)
        backend.tap(openInspector!)
        #expect(openedRequests.count == 1)
        #expect(openedRequests[0].id == "inspector")
        #expect(openedRequests[0].title == "Inspector")
        #expect(openedRequests[0].defaultWidth == 420)
        // Not presented as an in-app sheet because native host handled it
        #expect(!descriptors(in: backend).contains { $0.kind == .sheet && $0.properties.isPresented == true })

        let closeInspector = buttonHandle(titled: "Close Inspector", in: backend)
        backend.tap(closeInspector!)
        #expect(dismissedIDs == ["inspector"])

        let openSettingsBtn = buttonHandle(titled: "Open Settings", in: backend)
        backend.tap(openSettingsBtn!)
        #expect(openedRequests.count == 2)
        #expect(openedRequests[1].id == TepSceneIDs.settings)
        #expect(openedRequests[1].kind == "settings")
    }

    // MARK: - SidebarCommands & NavigationSplitView Width

    struct SplitHostApp: App {
        var body: some Scene {
            WindowGroup("Split App") {
                NavigationSplitView {
                    Text("Sidebar Pane")
                        .navigationSplitViewColumnWidth(min: 200, ideal: 280, max: 360)
                } detail: {
                    Text("Detail Pane")
                }
            }
            .commands {
                SidebarCommands()
            }
        }
    }

    @Test("SidebarCommands toggles NavigationSplitView live and propagates .navigationSplitViewColumnWidth")
    func sidebarCommandsTogglesSplitView() {
        TepSidebarRegistry.shared.reset()
        defer { TepSidebarRegistry.shared.reset() }

        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(app: SplitHostApp())

        let splitBefore = firstDescriptor(of: .navigationSplitView, in: backend)
        #expect(splitBefore?.properties.columnVisibility == "automatic")
        #expect(splitBefore?.properties.sidebarWidth == 280)
        #expect(hasText("Sidebar Pane", in: backend))

        let toggleBtn = buttonHandle(titled: "Toggle Sidebar", in: backend)
        #expect(toggleBtn != nil)
        backend.tap(toggleBtn!)

        let splitHidden = firstDescriptor(of: .navigationSplitView, in: backend)
        #expect(splitHidden?.properties.columnVisibility == "detailOnly")
        #expect(!hasText("Sidebar Pane", in: backend))
        #expect(hasText("Detail Pane", in: backend))

        // Toggle back open
        backend.tap(toggleBtn!)
        let splitShown = firstDescriptor(of: .navigationSplitView, in: backend)
        #expect(splitShown?.properties.columnVisibility == "all")
        #expect(hasText("Sidebar Pane", in: backend))
    }

    // MARK: - NavigationView

    private struct Garden: View {
        var body: some View {
            NavigationView {
                VStack {
                    NavigationLink("Rose", destination: Text("Rose page"))
                    NavigationLink("Fern", destination: Text("Fern page"))
                }
                Text("Pick a plant")
            }
        }
    }

    @Test("NavigationView shows two views as columns, or only the first in a stack or a narrow window")
    func navigationViewColumns() throws {
        func mount(_ view: some View, _ size: UserInterfaceSizeClass = .regular) -> (MockBackend, Reconciler) {
            let backend = MockBackend(autoFlush: true)
            var environment = EnvironmentValues()
            environment.horizontalSizeClass = size
            let reconciler = Reconciler(backend: backend, environment: environment)
            reconciler.mount(view)
            return (backend, reconciler)
        }
        func press(_ title: String, in backend: MockBackend) throws {
            backend.tap(try #require(backend.widgets.first {
                $0.value.descriptor.kind == .navigationLink && $0.value.descriptor.properties.title == title
            }?.key))
        }
        let (columns, reconciler) = mount(Garden())
        defer { withExtendedLifetime(reconciler) {} }
        #expect(firstDescriptor(of: .navigationSplitView, in: columns)?.properties.splitColumns == "sidebar+detail")
        #expect(hasText("Pick a plant", in: columns))
        // A link in the sidebar takes the place of what the detail showed.
        try press("Rose", in: columns)
        #expect(hasText("Rose page", in: columns))
        try press("Fern", in: columns)
        #expect(hasText("Fern page", in: columns) && !hasText("Rose page", in: columns))
        #expect(columns.widgets.values.compactMap(\.descriptor.properties.navigationDepth).max() == 1)

        for (backend, reconciler) in [mount(Garden(), .compact), mount(Garden().navigationViewStyle(.stack))] {
            defer { withExtendedLifetime(reconciler) {} }
            #expect(firstDescriptor(of: .navigationSplitView, in: backend) == nil)
            #expect(!hasText("Pick a plant", in: backend))
            try press("Rose", in: backend)
            #expect(hasText("Rose page", in: backend))
        }
    }

    // MARK: - One column at a time

    private struct Mail: View {
        @State var folder: String?
        @State var letter: String?
        var preferred: Binding<NavigationSplitViewColumn>?

        var body: some View {
            let folders = VStack {
                List(["In", "Out"], id: \.self, selection: $folder) { Text($0) }
                NavigationLink("About", destination: Text("About page"))
                Button("Forget") { folder = nil }
            }
            let letters = List(["First", "Second"], id: \.self, selection: $letter) { Text($0) }
            let detail = Text("letter \(letter ?? "none")")
            if let preferred {
                NavigationSplitView(preferredCompactColumn: preferred) { folders } content: { letters } detail: { detail }
            } else {
                NavigationSplitView { folders } content: { letters } detail: { detail }
            }
        }
    }

    @Test("In a narrow window a split view starts with the sidebar, and a selection or a link shows the next column")
    func compactColumns() throws {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        defer { withExtendedLifetime(reconciler) {} }
        reconciler.mount(Mail())
        var column: Int? { firstDescriptor(of: .navigationSplitView, in: backend)?.properties.compactColumn }
        func handle(_ matches: (WidgetDescriptor) -> Bool) throws -> WidgetHandle {
            try #require(backend.widgets.first { matches($0.value.descriptor) }?.key)
        }
        func back() throws { backend.tap(try handle { $0.kind == .navigationSplitView }) }
        func select(_ index: Int, inListWith text: String) throws {
            let list = try #require(backend.widgets.first { widget in
                widget.value.descriptor.kind == .list && texts(under: widget.key, in: backend).contains(text)
            }?.key)
            backend.selectOption(list, index: index)
        }
        #expect(column == 0)
        try select(0, inListWith: "In")
        #expect(column == 1)
        try select(1, inListWith: "First")
        #expect(column == 2 && hasText("letter Second", in: backend))
        // Back gives the selection up, so that the same row can be picked again.
        try back()
        #expect(column == 1 && hasText("letter none", in: backend))
        try select(1, inListWith: "First")
        #expect(column == 2)
        try back()
        try back()
        #expect(column == 0)
        // A page from a link in the sidebar goes back to the sidebar.
        backend.tap(try handle { $0.kind == .navigationLink })
        #expect(column == 2 && hasText("About page", in: backend))
        backend.tap(try handle { $0.kind == .navigationStack && $0.properties.canGoBack == true })
        #expect(column == 0 && !hasText("About page", in: backend))
        // So does giving the selection up in the app.
        try select(1, inListWith: "In")
        #expect(column == 1)
        backend.tap(try #require(buttonHandle(titled: "Forget", in: backend)))
        #expect(column == 0)
    }

    @Test("In a narrow window a split view shows what is selected at the start, or the column that the app prefers")
    func compactColumnAtTheStart() throws {
        func mount(_ view: some View) -> (MockBackend, Reconciler) {
            let backend = MockBackend(autoFlush: true)
            let reconciler = Reconciler(backend: backend)
            reconciler.mount(view)
            return (backend, reconciler)
        }
        func column(_ backend: MockBackend) -> Int? {
            firstDescriptor(of: .navigationSplitView, in: backend)?.properties.compactColumn
        }
        let (folder, first) = mount(Mail(folder: "In"))
        let (letter, second) = mount(Mail(folder: "In", letter: "First"))
        #expect(column(folder) == 1 && column(letter) == 2)
        var preferred = NavigationSplitViewColumn.detail
        let (chosen, third) = mount(Mail(preferred: Binding(get: { preferred }, set: { preferred = $0 })))
        #expect(column(chosen) == 2)
        chosen.tap(try #require(chosen.widgets.first { $0.value.descriptor.kind == .navigationSplitView }?.key))
        #expect(preferred == .content)
        withExtendedLifetime((first, second, third)) {}
    }

    private func texts(under handle: WidgetHandle, in backend: MockBackend) -> [String] {
        guard let widget = backend.widgets[handle] else { return [] }
        return [widget.descriptor.properties.text].compactMap { $0 } + widget.children.flatMap { texts(under: $0, in: backend) }
    }

    // MARK: - Three-column split

    private struct ThreeColumnView: View {
        @State private var columns: NavigationSplitViewVisibility = .all

        var body: some View {
            NavigationSplitView(columnVisibility: $columns) {
                Text("Sections")
            } content: {
                Text("Items").navigationSplitViewColumnWidth(260)
            } detail: {
                VStack {
                    Text("Item Detail")
                    Button("Focus") { columns = .doubleColumn }
                    Button("Detail Only") { columns = .detailOnly }
                }
            }
        }
    }

    @Test("NavigationSplitView names the columns it sends and the content column's width")
    func splitViewReportsColumnRoles() throws {
        TepSidebarRegistry.shared.reset()
        defer { TepSidebarRegistry.shared.reset() }
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(ThreeColumnView())

        var split = firstDescriptor(of: .navigationSplitView, in: backend)
        #expect(split?.properties.splitColumns == "sidebar+content+detail")
        #expect(split?.properties.contentColumnWidth == 260)
        #expect(split.map { WinUIWidgetPayload(descriptor: $0).splitColumns } == "sidebar+content+detail")

        backend.tap(try #require(buttonHandle(titled: "Focus", in: backend)))
        split = firstDescriptor(of: .navigationSplitView, in: backend)
        #expect(split?.properties.splitColumns == "content+detail")

        backend.tap(try #require(buttonHandle(titled: "Detail Only", in: backend)))
        split = firstDescriptor(of: .navigationSplitView, in: backend)
        #expect(split?.properties.splitColumns == "detail")
        #expect(hasText("Item Detail", in: backend))
    }

    // MARK: - Wire Serialization (WinUI 3 + Android Compose + Multi-Window Registry)

    @Test("WinUI 3 and Android Compose wire protocols serialize columnVisibility, sidebarWidth, and windowSceneID")
    func wireProtocolsSerializeSplitAndWindowFields() throws {
        TepPlatformWindowManager.shared.reset()
        TepSidebarRegistry.shared.reset()
        defer {
            TepPlatformWindowManager.shared.reset()
            TepSidebarRegistry.shared.reset()
        }

        let winuiBackend = WinUI3Backend()
        let winuiRec = Reconciler(backend: winuiBackend)
        winuiRec.mount(app: SplitHostApp())
        let winuiJSON = String(data: try winuiBackend.drainEncodedBatchJSON(), encoding: .utf8) ?? ""
        #expect(winuiJSON.contains("\"columnVisibility\""))
        #expect(winuiJSON.contains("\"sidebarWidth\""))

        let androidBackend = ComposeBackend()
        let androidRec = Reconciler(backend: androidBackend)
        androidRec.mount(app: SplitHostApp())
        let androidJSON = String(data: try androidBackend.drainEncodedBatchJSON(), encoding: .utf8) ?? ""
        #expect(androidJSON.contains("\"columnVisibility\""))
        #expect(androidJSON.contains("\"sidebarWidth\""))

        // Verify WinUI multi-window session registry queues open & dismiss commands
        TepWinUISessionRegistry.shared.installMultiWindowHooks()
        // Other tests, such as those that copy text, leave commands in the same queue.
        while TepWinUISessionRegistry.shared.popWindowCommandJSON() != nil {}
        let okOpen = TepPlatformWindowManager.shared.openWindow(
            TepWindowOpenRequest(id: "aux-1", title: "Aux", kind: "window", defaultWidth: 500, defaultHeight: 400) {
                AnyView(Text("Secondary WinUI Window"))
            }
        )
        #expect(okOpen == true)
        let openCmd = TepWinUISessionRegistry.shared.popWindowCommandJSON() ?? ""
        #expect(openCmd.contains("\"action\":\"open\""))
        #expect(openCmd.contains("\"id\":\"aux-1\""))

        let okDismiss = TepPlatformWindowManager.shared.dismissWindow(id: "aux-1")
        #expect(okDismiss == true)
        let dismissCmd = TepWinUISessionRegistry.shared.popWindowCommandJSON() ?? ""
        #expect(dismissCmd.contains("\"action\":\"dismiss\""))
        #expect(dismissCmd.contains("\"id\":\"aux-1\""))
    }

    // MARK: - Tier-1 UIKit Window & SplitViewController Shims (macOS, Linux, Windows, Android)

    #if !((os(iOS) || os(tvOS) || os(visionOS) || os(watchOS) || targetEnvironment(macCatalyst)) && canImport(UIKit))
    struct SplitIntrospectHelper: UIViewControllerRepresentable {
        final class Box {
            var capturedSplit: UISplitViewController?
            var capturedWindow: UIWindow?
        }
        let box: Box

        func makeUIViewController(context: Context) -> UIViewController {
            UIViewController()
        }

        func updateUIViewController(_ uiViewController: UIViewController, context: Context) {
            box.capturedSplit = uiViewController.splitViewController
            box.capturedWindow = uiViewController.view.window
        }
    }

    @Test("UIWindow, UIWindowScene, UIViewControllerRepresentable & UISplitViewController drive live NavigationSplitView")
    func uiKitWindowAndSplitViewControllerShims() {
        TepPlatformWindowBridge.shared.reset()
        TepSidebarRegistry.shared.reset()
        defer {
            TepPlatformWindowBridge.shared.reset()
            TepSidebarRegistry.shared.reset()
        }

        var observedTitle: String?
        TepPlatformWindowBridge.shared.onTitleChanged = { observedTitle = $0 }
        let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene
        #expect(scene != nil)
        scene?.title = "Cross-Platform UIKit Title"
        #expect(observedTitle == "Cross-Platform UIKit Title")
        #expect(UIApplication.shared.keyWindow != nil)
        #expect(!UIApplication.shared.windows.isEmpty)

        let box = SplitIntrospectHelper.Box()
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(
            NavigationSplitView {
                Text("UIKit Sidebar")
            } detail: {
                VStack {
                    Text("UIKit Detail")
                    SplitIntrospectHelper(box: box)
                }
            }
        )

        #expect(box.capturedWindow === UIWindow.primary)
        #expect(box.capturedSplit != nil)

        // Drive live NavigationSplitView via UISplitViewController shim
        box.capturedSplit?.preferredPrimaryColumnWidth = 310
        let widened = firstDescriptor(of: .navigationSplitView, in: backend)
        #expect(widened?.properties.sidebarWidth == 310)

        box.capturedSplit?.hide(.primary)
        let hidden = firstDescriptor(of: .navigationSplitView, in: backend)
        #expect(hidden?.properties.columnVisibility == "detailOnly")
        #expect(box.capturedSplit?.displayMode == .secondaryOnly)

        box.capturedSplit?.show(.primary)
        let shown = firstDescriptor(of: .navigationSplitView, in: backend)
        #expect(shown?.properties.columnVisibility == "all")
        #expect(box.capturedSplit?.displayMode == .oneBesideSecondary)
    }
    #endif

    // MARK: - Tier-1 AppKit Window & SplitViewController Shims (Linux, Windows, Android, iOS)

    #if !(os(macOS) && !targetEnvironment(macCatalyst) && canImport(AppKit))
    struct AppKitIntrospectHelper: NSViewControllerRepresentable {
        final class Box {
            var capturedWindow: NSWindow?
        }
        let box: Box

        func makeNSViewController(context: Context) -> NSViewController {
            NSViewController()
        }

        func updateNSViewController(_ nsViewController: NSViewController, context: Context) {
            box.capturedWindow = nsViewController.view.window
        }
    }

    @Test("NSWindow, NSApplication, NSViewControllerRepresentable & NSSplitViewController drive live NavigationSplitView")
    func appKitWindowAndSplitViewControllerShims() {
        TepPlatformWindowBridge.shared.reset()
        TepSidebarRegistry.shared.reset()
        defer {
            TepPlatformWindowBridge.shared.reset()
            TepSidebarRegistry.shared.reset()
        }

        var toggledFullScreen = false
        TepPlatformWindowBridge.shared.onToggleFullScreenRequested = { toggledFullScreen = true }
        NSApplication.shared.keyWindow?.title = "Cross-Platform AppKit Title"
        #expect(TepPlatformWindowBridge.shared.title == "Cross-Platform AppKit Title")
        NSApplication.shared.keyWindow?.toggleFullScreen(nil)
        #expect(toggledFullScreen == true)

        let box = AppKitIntrospectHelper.Box()
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(
            NavigationSplitView {
                Text("AppKit Sidebar")
            } detail: {
                VStack {
                    Text("AppKit Detail")
                    AppKitIntrospectHelper(box: box)
                }
            }
        )

        #expect(box.capturedWindow === NSWindow.primary)

        let splitVC = NSSplitViewController.active
        let sidebarItem = NSSplitViewItem.sidebar(withViewController: NSViewController())
        splitVC.addSplitViewItem(sidebarItem)
        sidebarItem.minimumThickness = 295
        #expect(firstDescriptor(of: .navigationSplitView, in: backend)?.properties.sidebarWidth == 295)

        splitVC.toggleSidebar(nil)
        #expect(firstDescriptor(of: .navigationSplitView, in: backend)?.properties.columnVisibility == "detailOnly")
        #expect(sidebarItem.isCollapsed == true)

        _ = NSApplication.shared.sendAction("toggleSidebar:", to: nil, from: nil)
        #expect(firstDescriptor(of: .navigationSplitView, in: backend)?.properties.columnVisibility == "all")
    }
    #endif

    // MARK: - WinUI Viewport Resize, openURL, Clipboard & Remaining L1->L3 Promotions

    @Test("Reconciler.setViewportSize and TepWinUISessionRegistry sync size classes, openURL, and clipboard host commands")
    func winUIVersionViewportAndHostCommands() throws {
        TepPlatformWindowManager.shared.reset()
        TepPlatformWindowBridge.shared.reset()
        let systemClipboardText = TepWinUISessionRegistry.shared.systemClipboardText
        defer {
            TepPlatformWindowManager.shared.reset()
            TepPlatformWindowBridge.shared.reset()
            TepPlatformURLOpener.handler = nil
            TepWinUISessionRegistry.shared.systemClipboardText = systemClipboardText
            UIPasteboard.general.onReadString = nil
            UIPasteboard.general.onWriteLocalString = nil
        }
        var systemText: String?
        TepWinUISessionRegistry.shared.systemClipboardText = { systemText }

        struct ResponsiveView: View {
            @Environment(\.horizontalSizeClass) var hClass
            @Environment(\.viewportSize) var vp
            @Environment(\.openURL) var openURL
            @Environment(\.clipboard) var clipboard
            var body: some View {
                VStack {
                    Text(verbatim: "\(hClass == .compact ? "compact" : "regular")-\(Int(vp.width))x\(Int(vp.height))")
                    Button("Go") { openURL(URL(string: "https://example.com")!) }
                    Button("Copy") { clipboard.setString("copied-on-winui") }
                }
            }
        }

        TepWinUISessionRegistry.shared.installMultiWindowHooks()
        let sid = TepWinUISessionRegistry.shared.createSession {
            ResponsiveView()
        }
        defer { TepWinUISessionRegistry.shared.destroySession(id: sid) }

        _ = TepWinUISessionRegistry.shared.drainBatchJSON(sessionID: sid)
        let compactDiff = TepWinUISessionRegistry.shared.setViewportSizeJSON(sessionID: sid, width: 480, height: 700) ?? ""
        #expect(compactDiff.contains("compact-480x700"))
        #expect(TepPlatformWindowBridge.shared.frame.size.width == 480)

        let regularDiff = TepWinUISessionRegistry.shared.setViewportSizeJSON(sessionID: sid, width: 1200, height: 800) ?? ""
        #expect(regularDiff.contains("regular-1200x800"))

        // Enqueue openURL & clipboard host commands
        while TepWinUISessionRegistry.shared.popWindowCommandJSON() != nil {} // left by other tests
        TepWinUISessionRegistry.shared.enqueueOpenURL(URL(string: "https://example.com/docs")!)
        let urlCmd = TepWinUISessionRegistry.shared.popWindowCommandJSON() ?? ""
        #expect(urlCmd.contains("\"action\":\"openURL\""))
        #expect(urlCmd.contains("https:\\/\\/example.com\\/docs") || urlCmd.contains("https://example.com/docs"))

        TepWinUISessionRegistry.shared.enqueueClipboardCopy("win-clip-42")
        let clipCmd = TepWinUISessionRegistry.shared.popWindowCommandJSON() ?? ""
        #expect(clipCmd.contains("\"action\":\"copyClipboard\""))
        #expect(clipCmd.contains("win-clip-42"))

        // The UIKit and AppKit pasteboards reach the system clipboard too.
        UIPasteboard.general.string = "from-uikit"
        #expect(TepWinUISessionRegistry.shared.popWindowCommandJSON()?.contains("from-uikit") == true)
        #if !(os(macOS) && !targetEnvironment(macCatalyst) && canImport(AppKit))
        NSPasteboard.general.clearContents()
        #expect(NSPasteboard.general.setString("from-appkit", forType: .string))
        #expect(TepWinUISessionRegistry.shared.popWindowCommandJSON()?.contains("from-appkit") == true)
        #endif
        // What another program copied since is what pasting gives, unless a copy is still on its way.
        systemText = "from-elsewhere"
        #expect(UIPasteboard.general.string == "from-elsewhere")
        UIPasteboard.general.string = "newest"
        #expect(UIPasteboard.general.string == "newest")
        #expect(TepWinUISessionRegistry.shared.popWindowCommandJSON()?.contains("newest") == true)
        #expect(TepWinUISessionRegistry.shared.popWindowCommandJSON() == nil)

        UIPasteboard.general.setItems([["public.plain-text": "for-here"]], options: [.localOnly: true])
        let local = TepWinUISessionRegistry.shared.popWindowCommandJSON() ?? ""
        #expect(local.contains("for-here") && local.contains("\"clipboardIsLocal\":true"))
        UIPasteboard.general.string = nil
        #expect(TepWinUISessionRegistry.shared.popWindowCommandJSON()?.contains("\"clipboardText\":\"\"") == true)
    }

    @Test("A file dialog asks the WinUI host and gives its answer to the view that asked")
    func winUIFileDialogs() throws {
        defer {
            TepPlatformWindowManager.shared.reset()
            TepPlatformWindowBridge.shared.reset()
            TepPlatformURLOpener.handler = nil
            UIPasteboard.general.onReadString = nil
        }
        final class Asker { var dialogs: (any FileDialogHandler)? }
        struct AskingView: View {
            let asker: Asker
            @Environment(\.fileDialogHandler) var dialogs
            var body: some View {
                asker.dialogs = dialogs
                return Text("Files")
            }
        }
        struct Command: Decodable {
            let action: String
            let sessionID: UInt64
            let files: WireWindowsFileRequest
        }
        let registry = TepWinUISessionRegistry.shared
        registry.installMultiWindowHooks()
        let askers = [Asker(), Asker()]
        let sessions = askers.map { asker in registry.createSession { AskingView(asker: asker) } }
        defer { sessions.forEach { registry.destroySession(id: $0) } }

        func ask(_ index: Int, _ request: FileDialogRequest, _ done: @escaping @MainActor (Result<[URL], any Error>) -> Void) throws -> WireWindowsFileRequest {
            try #require(askers[index].dialogs).present(request, completion: done)
            let command = try JSONDecoder().decode(Command.self, from: Data(#require(registry.popWindowCommandJSON()).utf8))
            #expect(command.action == "chooseFiles" && command.sessionID == sessions[index])
            return command.files
        }

        // Two windows ask at once; each hears of its own.
        var first: Result<[URL], any Error>?, second: Result<[URL], any Error>?
        var request = FileDialogRequest(mode: .open, allowedContentTypes: [.image], allowsMultipleSelection: true)
        request.message = "Pick some"
        let photos = try ask(0, request) { first = $0 }
        #expect(photos.kind == .open && photos.mimeTypes == ["image/*"] && photos.allowsMultiple && photos.message == "Pick some")
        let folder = try ask(1, FileDialogRequest(mode: .open, allowedContentTypes: [.folder])) { second = $0 }
        #expect(folder.kind == .folder && folder.suffixes.isEmpty)
        registry.answerFiles(json: #"{"id":\#(folder.id),"paths":[],"error":null}"#)
        #expect(throws: FileDialogError.cancelled) { try second?.get() }
        #expect(first == nil)
        registry.answerFiles(json: #"{"id":\#(photos.id),"paths":["/tmp/a.png","/tmp/b.png"]}"#)
        #expect(try first?.get().map(\.lastPathComponent) == ["a.png", "b.png"])

        let save = try ask(0, FileDialogRequest(mode: .save, allowedContentTypes: [.json], defaultFilename: "Data")) { first = $0 }
        #expect(save.kind == .save && save.suffixes == ["json"] && save.name == "Data")
        registry.answerFiles(json: #"{"id":\#(save.id),"paths":[],"error":"No space"}"#)
        #expect(throws: CocoaError.self) { try first?.get() }

        // One dialog can't show both, so it asks for the files.
        let both = try ask(1, FileDialogRequest(mode: .open, allowedContentTypes: [.json, .folder], allowsMultipleSelection: true)) { second = $0 }
        #expect(both.kind == .open && both.suffixes == ["json"] && both.mimeTypes == ["application/json"] && both.allowsMultiple)
        registry.answerFiles(json: #"{"id":\#(both.id),"paths":["/tmp/a.json"]}"#)
        #expect(try second?.get().map(\.lastPathComponent) == ["a.json"])
    }

    struct NamespaceAndVisualEffectView: View {
        @Namespace private var heroNS
        @State var tick = 0
        var body: some View {
            VStack {
                Text("Hero \(tick)")
                    .matchedGeometryEffect(id: "badge", in: heroNS)
                    .visualEffect { content, proxy in
                        content
                            .opacity(proxy.size.width > 500 ? 0.85 : 0.5)
                            .scaleEffect(1.25)
                            .offset(x: 10, y: -4)
                            .blur(radius: 2)
                    }
                Button("Tick") { tick += 1 }
            }
        }
    }

    @Test("@Namespace persists ID across re-renders, .matchedGeometryEffect wires ID, and .visualEffect applies live transforms")
    func namespaceMatchedGeometryAndVisualEffect() {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.setViewportSize(CGSize(width: 900, height: 600))
        reconciler.mount(NamespaceAndVisualEffectView())

        let firstHero = backend.widgets.values.first { $0.descriptor.kind == .text && ($0.descriptor.properties.text?.hasPrefix("Hero") ?? false) }?.descriptor
        let firstID = firstHero?.properties.matchedGeometryID
        #expect(firstID != nil)
        #expect(firstID?.hasSuffix(":badge") == true)
        #expect(firstHero?.properties.opacity == 0.85)
        #expect(firstHero?.properties.scaleX == 1.25)
        #expect(firstHero?.properties.offsetX == 10)
        #expect(firstHero?.properties.offsetY == -4)
        #expect(firstHero?.properties.blurRadius == 2)

        // Mutate @State and confirm @Namespace keeps the exact same stable UUID across re-renders!
        let tickBtn = buttonHandle(titled: "Tick", in: backend)!
        backend.tap(tickBtn)
        let secondHero = backend.widgets.values.first { $0.descriptor.kind == .text && $0.descriptor.properties.text == "Hero 1" }?.descriptor
        #expect(secondHero?.properties.matchedGeometryID == firstID)
    }

    struct SampleTextDocument: FileDocument {
        static let readableContentTypes: [UTType] = [.plainText]
        var text: String
        init(text: String = "Initial Doc") { self.text = text }
        init(configuration: ReadConfiguration) throws {
            self.text = configuration.file.regularFileContents.flatMap { String(data: $0, encoding: .utf8) } ?? ""
        }
        func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
            FileWrapper(regularFileWithContents: Data(text.utf8))
        }
    }

    struct DocAndMenuBarApp: App {
        var body: some Scene {
            DocumentGroup(newDocument: { SampleTextDocument() }) { config in
                Text(config.document.text)
            }
            MenuBarExtra("Status", systemImage: "star.fill") {
                Button("Quick Ping") {}
            }
        }
    }

    @Test("DocumentGroup mounts editor with File Open/Save commands and MenuBarExtra mounts as live command menu")
    func documentGroupAndMenuBarExtraScenes() {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(app: DocAndMenuBarApp())

        #expect(hasText("Initial Doc", in: backend))
        #expect(buttonHandle(titled: "Open...", in: backend) != nil)
        #expect(buttonHandle(titled: "Save", in: backend) != nil)
        #expect(buttonHandle(titled: "Quick Ping", in: backend) != nil)
        #expect(descriptors(in: backend).contains { $0.kind == .menu && $0.properties.title == "Status" && $0.properties.isCommandMenu == true })
    }

    @Test("PhaseAnimator advances phases on trigger change")
    func phaseAnimatorAdvancesOnTrigger() {
        struct TriggeredPhaseView: View {
            @State var trigger = 0
            var body: some View {
                VStack {
                    PhaseAnimator(["idle", "pulse", "settle"], trigger: trigger) { phase in
                        Text("Phase: \(phase)")
                    }
                    Button("Go") { trigger += 1 }
                }
            }
        }

        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(TriggeredPhaseView())

        #expect(hasText("Phase: idle", in: backend))
        let goBtn = buttonHandle(titled: "Go", in: backend)!
        backend.tap(goBtn)
        #expect(hasText("Phase: pulse", in: backend))
    }

    // MARK: - Live DragGesture, MagnificationGesture / MagnifyGesture & @GestureState

    @Test("DragGesture updates @GestureState live, resets on end, and commits @State via .onEnded")
    func dragGestureWithGestureStateAndCallbacks() {
        struct DraggableCard: View {
            @GestureState private var liveDX: CGFloat = 0
            @State private var committedDX: CGFloat = 0

            var body: some View {
                Text("dx=\(Int(committedDX + liveDX)) live=\(Int(liveDX))")
                    .gesture(
                        DragGesture()
                            .updating($liveDX) { value, state, _ in
                                state = value.translation.width
                            }
                            .onEnded { value in
                                committedDX += value.translation.width
                            }
                    )
            }
        }

        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(DraggableCard())

        let dragHost = backend.widgets.first { $0.value.descriptor.kind == .group && $0.value.descriptor.properties.gestureKind == "drag" }?.key
        #expect(dragHost != nil)
        #expect(hasText("dx=0 live=0", in: backend))

        // Mid-drag: @GestureState liveDX updates & re-renders immediately
        backend.sendGestureEvent(dragHost!, event: GestureEvent(kind: .drag, phase: .changed, startX: 10, startY: 10, x: 55, y: 20))
        #expect(hasText("dx=45 live=45", in: backend))

        // Drag end: @GestureState resets to 0 while @State commits +45
        backend.sendGestureEvent(dragHost!, event: GestureEvent(kind: .drag, phase: .ended, startX: 10, startY: 10, x: 55, y: 20))
        #expect(hasText("dx=45 live=0", in: backend))
    }

    @Test("DragGesture .onEnded runs before @GestureState reset notifies .onChange observers")
    func dragGestureOnEndedRunsBeforeGestureStateResetOnChange() {
        final class ScratchBox: @unchecked Sendable {
            var startX: Double?
        }
        struct TapOrDragSurface: View {
            @GestureState private var isTouching = false
            @State private var committedText = "idle"
            let box: ScratchBox

            var body: some View {
                Text(committedText)
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .updating($isTouching) { _, state, _ in
                                state = true
                            }
                            .onChanged { value in
                                if box.startX == nil {
                                    box.startX = value.startLocation.x
                                }
                            }
                            .onEnded { value in
                                if let startX = box.startX {
                                    committedText = "committed:\(Int(startX))->\(Int(value.location.x))"
                                } else {
                                    committedText = "lost-start"
                                }
                                box.startX = nil
                            }
                    )
                    .onChange(of: isTouching) { _, active in
                        if !active {
                            box.startX = nil
                        }
                    }
            }
        }

        let box = ScratchBox()
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(TapOrDragSurface(box: box))

        let dragHost = backend.widgets.first { $0.value.descriptor.kind == .group && $0.value.descriptor.properties.gestureKind == "drag" }?.key
        #expect(dragHost != nil)

        backend.sendGestureEvent(dragHost!, event: GestureEvent(kind: .drag, phase: .changed, startX: 20, startY: 30, x: 20, y: 30))
        #expect(box.startX == 20)

        backend.sendGestureEvent(dragHost!, event: GestureEvent(kind: .drag, phase: .ended, startX: 20, startY: 30, x: 80, y: 30))
        #expect(hasText("committed:20->80", in: backend))
        #expect(box.startX == nil)

        // Cancelled gesture still resets @GestureState and triggers onChange cleanup.
        backend.sendGestureEvent(dragHost!, event: GestureEvent(kind: .drag, phase: .changed, startX: 15, startY: 15, x: 15, y: 15))
        #expect(box.startX == 15)
        backend.sendGestureEvent(dragHost!, event: GestureEvent(kind: .drag, phase: .cancelled, startX: 15, startY: 15, x: 15, y: 15))
        #expect(box.startX == nil)
    }

    @Test("MagnificationGesture & MagnifyGesture dispatch across WinUI 3 and Android Compose inbound JSON events")
    func magnificationAndDragInboundWireEvents() throws {
        struct ZoomableCanvas: View {
            @State var zoomPercent = 100
            var body: some View {
                Text("Zoom \(zoomPercent)%")
                    .gesture(
                        MagnificationGesture()
                            .onChanged { scale in
                                zoomPercent = Int((Double(scale) * 100.0).rounded())
                            }
                    )
            }
        }

        let winuiBackend = WinUI3Backend()
        let winuiRec = Reconciler(backend: winuiBackend)
        winuiRec.mount(ZoomableCanvas())
        let winuiBatch = String(data: try winuiBackend.drainEncodedBatchJSON(), encoding: .utf8) ?? ""
        #expect(winuiBatch.contains("\"gestureKind\":\"magnification\""))

        let winuiZoomHandle = winuiBackend.currentRoot!
        let winuiZoomJSON = Data("{\"type\":\"magnification\",\"handle\":\(winuiZoomHandle.rawValue),\"textValue\":\"changed\",\"scale\":1.75}".utf8)
        try winuiBackend.applyInboundEventJSON(winuiZoomJSON)
        winuiRec.flushIfNeeded()
        let winuiDiff = String(data: try winuiBackend.drainEncodedBatchJSON(), encoding: .utf8) ?? ""
        #expect(winuiDiff.contains("Zoom 175%"))

        let androidBackend = ComposeBackend()
        let androidRec = Reconciler(backend: androidBackend)
        androidRec.mount(ZoomableCanvas())
        _ = try androidBackend.drainEncodedBatchJSON()
        let androidZoomHandle = androidBackend.currentRoot!
        let androidZoomJSON = Data("{\"type\":\"magnification\",\"handle\":\(androidZoomHandle.rawValue),\"textValue\":\"changed\",\"scale\":2.25}".utf8)
        try androidBackend.applyInboundEventJSON(androidZoomJSON)
        androidRec.flushIfNeeded()
        let androidDiff = String(data: try androidBackend.drainEncodedBatchJSON(), encoding: .utf8) ?? ""
        #expect(androidDiff.contains("Zoom 225%"))
        #expect(ImportFromDevicesCommands().asCommandDescriptors().isEmpty)
    }

    @Test("AppSceneView refreshes scene command menus when an offered FocusedValue changes")
    func appSceneCommandsRefreshWhenFocusedValueChanges() throws {
        struct DocumentCommands: Commands {
            @FocusedValue(\.testCanSaveDocument) var canSave: Bool?
            var body: some Commands {
                CommandGroup(replacing: .newItem) {
                    Button("Save Document") {}
                        .disabled(canSave != true)
                }
            }
        }
        struct EditorView: View {
            @State var dirty = false
            var body: some View {
                Button("Make Dirty") { dirty = true }
                    .focusedSceneValue(\.testCanSaveDocument, dirty)
            }
        }
        struct TestApp: App {
            var body: some Scene {
                WindowGroup { EditorView() }
                    .commands { DocumentCommands() }
            }
        }

        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        defer { withExtendedLifetime(reconciler) {} }
        reconciler.mount(AppSceneView(TestApp()))

        func saveButtonDisabled() throws -> Bool {
            let handle = try #require(buttonHandle(titled: "Save Document", in: backend))
            return backend.widgets[handle]?.descriptor.properties.isDisabled == true
        }

        #expect(try saveButtonDisabled() == true)
        backend.tap(try #require(buttonHandle(titled: "Make Dirty", in: backend)))
        reconciler.flushIfNeeded()
        #expect(try saveButtonDisabled() == false)
    }
}

private struct TestDocumentSaveKey: FocusedValueKey {
    typealias Value = Bool
}

private extension FocusedValues {
    var testCanSaveDocument: Bool? {
        get { self[TestDocumentSaveKey.self] }
        set { self[TestDocumentSaveKey.self] = newValue }
    }
}
