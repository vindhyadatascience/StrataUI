import Foundation
import Testing
@testable import TepCore

private struct WindowNoteKey: FocusedValueKey { typealias Value = Int }
extension FocusedValues {
    fileprivate var windowNote: Int? {
        get { self[WindowNoteKey.self] }
        set { self[WindowNoteKey.self] = newValue }
    }
}

/// An app whose windows are all alike, each with a value of its own.
@MainActor
@Suite("Several windows of one app", .serialized)
struct SeveralWindowsTests {
    @MainActor private final class Log { var links: [String] = [], commands: [Int?] = [] }

    private struct NoteCommand: View {
        let log: Log
        @FocusedValue(\.windowNote) private var note
        var body: some View {
            Button("Print") { log.commands.append(note) }.disabled(note == 2)
        }
    }

    private struct Page: View {
        let number: Int
        let log: Log
        @Binding var count: Int
        @Environment(\.appearsActive) private var isActive
        @Environment(\.controlActiveState) private var controls
        @Environment(\.openWindow) private var openWindow
        var body: some View {
            Text("page \(number), \(count), \(isActive ? "active" : "inactive"), \(controls == .inactive ? "gray" : "color")")
                .focusedValue(\.windowNote, number)
                .onOpenURL { log.links.append("\(number) \($0.host ?? "")") }
            Button("Open") { openWindow(value: number + 1) }
            Button("Count") { count += 1 }
        }
    }

    private struct PagesApp: App {
        static var log = Log()
        @State private var count = 0
        var body: some Scene {
            WindowGroup(for: Int.self) { Page(number: $0.wrappedValue, log: Self.log, count: $count) } defaultValue: { 1 }
                .commands { CommandMenu("Page \(count)") { NoteCommand(log: Self.log) } }
            Settings { Text("settings") }
        }
    }

    /// The app with its first window and a second one.
    @MainActor private final class Windows {
        let log = Log()
        let backends = [MockBackend(autoFlush: true), MockBackend(autoFlush: true)]
        private(set) var reconcilers: [Reconciler] = []

        init() throws {
            PagesApp.log = log
            TepPlatformIncomingURLCenter.shared.reset()
            var requests: [TepWindowOpenRequest] = []
            TepPlatformWindowManager.shared.onOpenWindow = { requests.append($0); return true }
            reconcilers = backends.map { Reconciler(backend: $0) }
            reconcilers[0].mount(app: PagesApp())
            try tap("Open", in: 0)
            try reconcilers[1].mount(#require(requests.first).makeRootView())
        }

        func buttons(_ window: Int) -> [WidgetProperties] {
            backends[window].findWidgets { $0.descriptor.kind == .button }.map(\.descriptor.properties)
        }

        func menus(_ window: Int) -> [String] {
            backends[window].findWidgets { $0.descriptor.kind == .menu }.compactMap(\.descriptor.properties.title)
        }

        func page(_ window: Int) -> String? {
            backends[window].findWidgets { $0.descriptor.kind == .text }.compactMap(\.descriptor.properties.text).first { $0.hasPrefix("page") }
        }

        func tap(_ title: String, in window: Int) throws {
            try backends[window].tap(#require(backends[window].findWidgets {
                $0.descriptor.kind == .button && $0.descriptor.properties.title == title
            }.first).handle)
        }

        /// As the host tells every window.
        func activate(_ window: Int?) {
            for (index, reconciler) in reconcilers.enumerated() { reconciler.setWindowActive(index == window) }
        }

        func end() {
            reconcilers.reversed().forEach { $0.unmount() }
            TepPlatformWindowManager.shared.reset()
            TepPlatformIncomingURLCenter.shared.reset()
        }
    }

    @Test("Each window says whether it is the active one, and only what shows it is evaluated")
    func active() throws {
        let windows = try Windows()
        defer { windows.end() }
        #expect(windows.page(0) == "page 1, 0, active, color" && windows.page(1) == "page 2, 0, active, color")
        windows.activate(1)
        #expect(windows.page(0) == "page 1, 0, inactive, gray" && windows.page(1) == "page 2, 0, active, color")
        windows.activate(nil)
        #expect(windows.page(1) == "page 2, 0, inactive, gray")
        let before = windows.reconcilers[1].evaluationCount
        windows.activate(nil)
        #expect(windows.reconcilers[1].evaluationCount == before)
    }

    @Test("A link goes to the window that was active last, also while another program is in front")
    func links() throws {
        let windows = try Windows()
        defer { windows.end() }
        func open(_ name: String) { TepPlatformIncomingURLCenter.shared.deliver(URL(string: "app://\(name)")!) }
        open("a")
        windows.activate(1)
        open("b")
        windows.activate(nil)
        open("c")
        windows.activate(0)
        open("d")
        windows.activate(1)
        windows.reconcilers[1].unmount()
        open("e")
        #expect(windows.log.links == ["1 a", "2 b", "2 c", "1 d", "1 e"])
    }

    @Test("Commands act on the window in front, without a change of the focus")
    func commands() async throws {
        let windows = try Windows()
        defer { windows.end() }
        windows.activate(0)
        try windows.tap("Print", in: 0)
        #expect(windows.buttons(0).first { $0.title == "Print" }?.isDisabled != true)
        windows.activate(1)
        windows.reconcilers.forEach { $0.flushIfNeeded() }
        #expect(windows.buttons(1).first { $0.title == "Print" }?.isDisabled == true)
        windows.activate(0)
        windows.reconcilers.forEach { $0.flushIfNeeded() }
        try windows.tap("Print", in: 0)
        #expect(windows.log.commands == [1, 1])
    }

    @Test("A second window has the menus of the first, and follows the app's state")
    func state() throws {
        let windows = try Windows()
        defer { windows.end() }
        #expect(windows.menus(1).contains("Page 0") && windows.menus(1) == windows.menus(0))
        #expect(windows.buttons(1).contains { $0.title == "Settings…" })
        try windows.tap("Count", in: 1)
        windows.reconcilers.forEach { $0.flushIfNeeded() }
        #expect(windows.page(0) == "page 1, 1, active, color" && windows.page(1) == "page 2, 1, active, color")
        #expect(windows.menus(1).contains("Page 1"))
    }
}
