#if os(Linux) && canImport(CGTK4Adwaita)
import CGTK4Adwaita
import Foundation
import Testing
@testable import TepCore
@testable import TepGTK

@Observable
@MainActor
private final class Shown {
    var tab = 0
    var added = 0
    var query = ""
    var selection: TextSelection?
    var placement = AdaptableTabBarPlacement.automatic
    var alignment = ToolbarTitleAlignment.leading
}

private struct LibraryView: View {
    @Bindable var shown: Shown

    var body: some View {
        TabView(selection: $shown.tab) {
            Tab("Home", systemImage: "house", value: 0) { Color.blue }
            TabSection("Library") {
                Tab("Songs", systemImage: "music.note", value: 1) { Color.green }
            }
            .sectionActions { Button("Add") { shown.added += 1 } }
            Tab("About", systemImage: "info", value: 2) { Color.red }
        }
        .tabViewSidebarHeader { Text("Header").frame(maxWidth: .infinity) }
        .tabViewSidebarFooter { Text("Footer") }
        .tabViewSidebarBottomBar { Text("Bottom") }
        .defaultAdaptableTabBarPlacement(shown.placement)
    }
}

private struct PageView: View {
    @Bindable var shown: Shown

    var body: some View {
        NavigationStack {
            Text("found").searchable(text: $shown.query)
                .searchSelection($shown.selection)
                .searchToolbarBehavior(.minimize)
                .navigationTitle("Title")
                .toolbarTitleAlignment(shown.alignment)
                .toolbarTitleMenu { Button("Rename") {} }
        }
    }
}

extension GTK4LiveBackendTests {
    @MainActor
    private func widgets(_ backend: GTK4AdwaitaBackend, _ kind: WidgetKind) -> [WidgetHandle] {
        backend.liveWidgets.filter { $0.value.kind == kind }.map(\.key)
    }

    @MainActor
    private func settle(_ reconciler: Reconciler) async {
        for _ in 0..<20 {
            GTK4MainQueueBridge.iteratePendingMainLoopEvents()
            reconciler.flushIfNeeded()
            try? await Task.sleep(for: .milliseconds(17))
        }
    }

    @Test("A sidebar of tabs has titles, actions and views around its tabs, and a tab bar has none")
    func liveTabSidebar() async throws {
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend), shown = Shown()
        reconciler.mount(LibraryView(shown: shown))
        defer { reconciler.unmount() }
        let tabs = try #require(widgets(backend, .tabView).first)
        @MainActor func text(_ text: String) -> WidgetHandle? {
            widgets(backend, .text).first { backend.liveLabelText(for: $0) == text }
        }
        await backend.withLiveTestWindow(width: 700, height: 400) {
            await settle(reconciler)
            #expect((0..<3).map { backend.liveTabSectionTitle(for: tabs, at: $0) } == ["", "Library", ""])
            let places = [text("Header"), widgets(backend, .button).first, text("Footer"), text("Bottom")]
                .map { $0.map(backend.livePlace(of:)) ?? .zero }
            #expect(places.map(\.minY) == places.map(\.minY).sorted(), "\(places)")
            #expect(places.allSatisfy { $0.minX >= 12 }, "\(places)")
            let page = widgets(backend, .color).map(backend.livePlace(of:)).first ?? .zero
            #expect(page.width > 400 && page.height > 380, "\(page)")
            #expect(places[3].maxY > 380, "\(places)")
            #expect(places.allSatisfy { $0.width > 0 && $0.maxX < 260 }, "\(places)")
            if let button = widgets(backend, .button).first { backend.emitNativeClick(for: button) }
            #expect(shown.added == 1)
            backend.emitNativeTabSelect(for: tabs, index: 1)
            await settle(reconciler)
            #expect(shown.tab == 1)
            #expect(backend.liveTabSectionTitle(for: tabs, at: 1) == "Library")
            #expect(text("Header").map { backend.livePlace(of: $0).width > 0 } == true)
            shown.placement = .tabBar
            await settle(reconciler)
            #expect(backend.liveTabViewIsSidebar(for: tabs) == false)
            #expect(text("Header") == nil)
            shown.placement = .automatic
            await settle(reconciler)
            #expect(text("Bottom").map { backend.livePlace(of: $0).maxY > 380 } == true)
        }
    }

    @Test("The app hears when animations are turned off, until its window is closed")
    func liveAccessibilitySettings() async {
        struct Calm: View {
            @Environment(\.accessibilityReduceMotion) var isCalm
            var body: some View { Text(isCalm ? "calm" : "lively") }
        }
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        tepui_settings_set_animations(1) // the harness turns them off
        reconciler.mount(Calm())
        let observer = GTK4ColorSchemeObserver(reconciler: reconciler)
        func text() -> String? { backend.liveWidgets.values.compactMap(\.properties.text).first }
        #expect(text() == "lively")
        tepui_settings_set_animations(0)
        #expect(text() == "calm")
        await settle(reconciler)
        observer.stop()
        tepui_settings_set_animations(1)
        #expect(text() == "calm")
        reconciler.setAccessibility([])
        reconciler.unmount()
    }

    @Test("A page of a navigation has all the room, and what doesn't fill it is in the middle")
    func liveNavigationPageRoom() async {
        for isColor in [true, false] {
            let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
            guard backend.isLiveDisplayActive else { return }
            let reconciler = Reconciler(backend: backend)
            reconciler.mount(NavigationStack { if isColor { Color.red.navigationTitle("Title") } else { Text("Hello").navigationTitle("Title") } })
            defer { reconciler.unmount() }
            await backend.withLiveTestWindow(width: 400, height: 300) {
                await settle(reconciler)
                let place = widgets(backend, isColor ? .color : .text).first.map(backend.livePlace(of:)) ?? .zero
                if isColor {
                    #expect(place.width == 400 && place.height > 230, "\(place)")
                } else {
                    #expect(place.width < 200 && abs(place.midX - 200) < 3 && abs(place.midY - 173) < 6, "\(place)")
                }
            }
        }
    }

    @Test("A click on a title opens its menu, titles can lead, and a small search field is a button until it is used")
    func liveTitleAndSearch() async throws {
        let mouse = "/usr/bin/xdotool"
        try #require(FileManager.default.isExecutableFile(atPath: mouse), "install xdotool")
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend), shown = Shown()
        reconciler.mount(PageView(shown: shown))
        defer { reconciler.unmount() }
        let stack = try #require(widgets(backend, .navigationStack).first)
        let field = try #require(widgets(backend, .searchBar).first)
        await backend.withLiveTestWindow(width: 500, height: 300) {
            await settle(reconciler)
            #expect(backend.liveSearchIsButton(field))
            #expect(backend.liveTitle(of: stack).place.minX < 60, "\(backend.liveTitle(of: stack))")
            shown.alignment = .center
            await settle(reconciler)
            let place = backend.liveTitle(of: stack).place
            #expect(abs(place.midX - 250) < 40, "\(place)")
            for _ in 0..<4 where !backend.liveTitle(of: stack).isMenuOpen {
                let process = Process()
                process.executableURL = URL(fileURLWithPath: mouse)
                process.arguments = "mousemove \(Int(place.midX)) \(Int(place.midY)) sleep 0.1 click 1".split(separator: " ").map(String.init)
                try? process.run()
                await settle(reconciler)
            }
            #expect(backend.liveTitle(of: stack).isMenuOpen)

            backend.openLiveSearch(field)
            await settle(reconciler)
            #expect(!backend.liveSearchIsButton(field))
            shown.query = "pears"
            await settle(reconciler)
            backend.selectLiveText(of: field, 1..<3)
            await settle(reconciler)
            let start = shown.query.index(after: shown.query.startIndex)
            #expect(shown.selection == TextSelection(range: start..<shown.query.index(start, offsetBy: 2)))
        }
    }
}
#endif
