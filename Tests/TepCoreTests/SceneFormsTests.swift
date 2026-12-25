import Foundation
import Testing
@testable import TepCore

@MainActor private var sceneLog: [String] = []

private struct WatchingApp: App {
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup { Text("Main") }
            .onChange(of: phase) { old, new in sceneLog.append("\(old) to \(new)") }
            .onChange(of: phase, initial: true) { sceneLog.append("changed") }
        Window("Other", id: "other") { Text("Other") }
            .onChange(of: phase) { sceneLog.append("other") }
    }
}

private struct MenuApp: App {
    var body: some Scene {
        WindowGroup { Text("Main") }
            .commands { CommandMenu("Old") { Button("A") {} } }
            .commandsReplaced { CommandMenu("New") { Button("B") {} } }
    }
}

private struct PlainApp: App {
    var body: some Scene {
        WindowGroup { Text("Main") }
            .commands { CommandMenu("Old") { Button("A") {} } }
            .commandsRemoved()
    }
}

private struct ExtraApp: App {
    var isInserted = true

    var body: some Scene {
        WindowGroup { Text("Main") }
        MenuBarExtra("Extra", systemImage: "star", isInserted: .constant(isInserted)) { Button("C") {} }
    }
}

private struct Person: Identifiable {
    let id: Int
    let name: String
}

@Suite("Forms of scenes and tables", .serialized)
@MainActor
struct SceneFormsTests {
    @Test("A scene hears of changes once, also those of windows that aren't open")
    func watching() {
        sceneLog = []
        let reconciler = Reconciler(backend: MockBackend(autoFlush: true))
        reconciler.mount(AppSceneView(WatchingApp()))
        #expect(sceneLog == ["changed"])
        sceneLog = []
        reconciler.setScenePhase(.background)
        reconciler.flushIfNeeded()
        #expect(sceneLog.sorted() == ["active to background", "changed", "other"])
        reconciler.unmount()
    }

    private func menus<A: App>(of app: A) -> [String] {
        var collected = _CollectedScenes()
        app.body._collectAllScenes(into: &collected)
        #expect(collected.primaryView != nil)
        return collected.primaryCommandMenus.map(\.title)
    }

    @Test("Commands are left out or replaced")
    func commands() {
        #expect(menus(of: MenuApp()) == ["New"])
        #expect(menus(of: PlainApp()).isEmpty)
        #expect(menus(of: ExtraApp(isInserted: true)) == ["Extra"])
        #expect(menus(of: ExtraApp(isInserted: false)).isEmpty)
    }

    @Test("A column of text sorts as the comparator says")
    func columns() throws {
        let column = TableColumn<Person>("Name", value: \.name, comparator: .localizedStandard)
        let compare = try #require(column.comparator)
        #expect(compare(Person(id: 1, name: "file 2"), Person(id: 2, name: "file 10")))
        let plain = try #require(TableColumn<Person>(Text("Name"), value: \.name).comparator)
        #expect(!plain(Person(id: 1, name: "file 2"), Person(id: 2, name: "file 10")))
    }
}
