import Foundation
import Testing
@testable import TepCore
@testable import TepWinUI

/// What the Windows host is told about the app's windows.
@MainActor
@Suite("Windows of the WinUI host")
struct WinUIWindowsTests {
    private struct Command: Decodable {
        struct State: Decodable {
            var canClose, canMinimize, canResize, staysAboveMainWindow, movesByBackground, fitsContent: Bool
        }
        var action: String
        var id: String
        var sessionID: UInt64?
        var window: State?
        var isLikeMain: Bool?
    }

    @MainActor private final class Host {
        let registry = TepWinUISessionRegistry()
        private(set) var main: UInt64 = 0

        init<A: App>(_ app: A) {
            registry.wakeHosts = {}
            registry.installMultiWindowHooks()
            main = registry.createAppSession(app)
        }

        func commands() throws -> [Command] {
            var commands: [Command] = []
            while let json = registry.popWindowCommandJSON() { commands.append(try JSONDecoder().decode(Command.self, from: Data(json.utf8))) }
            return commands
        }

        func end() {
            for id in 1...20 { registry.destroySession(id: UInt64(id)) }
            TepPlatformWindowManager.shared.reset()
            TepPlatformURLOpener.handler = nil
        }
    }

    @MainActor private final class Shared {
        static var open: OpenWindowAction?
        static var push: PushWindowAction?
        static var dismiss: DismissWindowAction?
        static var asks = false
    }

    private struct Main: View {
        @Environment(\.openWindow) private var openWindow
        @Environment(\.pushWindow) private var pushWindow
        @Environment(\.dismissWindow) private var dismissWindow
        var body: some View {
            Text("Main").onAppear { (Shared.open, Shared.push, Shared.dismiss) = (openWindow, pushWindow, dismissWindow) }
        }
    }

    private struct ProjectsApp: App {
        var body: some Scene {
            WindowGroup("Main", id: "main") { Main() }
            Window("Fixed", id: "fixed") {
                Text("Fixed").windowDismissBehavior(.disabled).windowMinimizeBehavior(.disabled).windowResizeBehavior(.disabled)
            }
            .windowBackgroundDragBehavior(.enabled)
            Window("Small", id: "small") { Text("Small") }.windowResizability(.contentSize)
            UtilityWindow("Tools", id: "tools") { Text("Tools") }
        }
    }

    private struct SingleApp: App {
        var body: some Scene {
            Window("Main", id: "main") { Main() }
            Window("Other", id: "other") { Text("Other") }
        }
    }

    @Test("What a window lets people do is said after the window is opened")
    func limits() throws {
        let host = Host(ProjectsApp())
        defer { host.end() }
        _ = try host.commands()
        Shared.open?(id: "fixed")
        Shared.open?(id: "small")
        Shared.open?(id: "tools")
        let commands = try host.commands()
        func state(_ id: String) throws -> Command.State {
            let open = try #require(commands.firstIndex { $0.action == "open" && $0.id == id })
            let last = try #require(commands.lastIndex { $0.action == "window" && $0.sessionID == commands[open].sessionID })
            #expect(open < last)
            return try #require(commands[last].window)
        }
        let fixed = try state("fixed")
        #expect(!fixed.canClose && !fixed.canMinimize && !fixed.canResize && fixed.movesByBackground && !fixed.staysAboveMainWindow && !fixed.fitsContent)
        let small = try state("small")
        #expect(small.canClose && small.canResize && small.fitsContent)
        #expect(try state("tools").staysAboveMainWindow)
    }

    @Test("A pushed window hides the one it came from until it closes")
    func push() throws {
        let host = Host(ProjectsApp())
        defer { host.end() }
        _ = try host.commands()
        Shared.push?(id: "small")
        let pushed = try host.commands()
        let opened = try #require(pushed.first { $0.action == "open" }?.sessionID)
        #expect(pushed.filter { $0.sessionID == host.main }.map(\.action) == ["hide"])
        // The person closes it.
        #expect(host.registry.canClose(sessionID: opened))
        host.registry.destroySession(id: opened)
        #expect(try host.commands().map(\.action) == ["show"])
        // It opens again, as it is not taken for open.
        Shared.open?(id: "small")
        #expect(try host.commands().first { $0.action == "open" }?.sessionID != opened)
    }

    @Test("The app closes its main window; tools don't keep it going, but other windows do")
    func closing() throws {
        let host = Host(ProjectsApp())
        defer { host.end() }
        Shared.open?(id: "tools")
        Shared.open?(id: "small")
        let opened = try host.commands().filter { $0.action == "open" }.compactMap(\.sessionID)
        try #require(opened.count == 2)
        Shared.dismiss?()
        #expect(try host.commands().map { "\($0.action) \($0.sessionID ?? 0)" } == ["hide \(host.main)"])
        host.registry.destroySession(id: opened[1])
        #expect(try host.commands().filter { $0.action == "close" }.map(\.sessionID) == [host.main, opened[0]])
    }

    private struct CountingApp: App {
        @MainActor final class Log { var starts = 0, ends = 0, isGone = false }
        @MainActor static var log = Log()
        /// Lives as long as the app's state does.
        @MainActor final class Model { deinit { MainActor.assumeIsolated { CountingApp.log.isGone = true } } }
        @State private var model = Model()
        struct Page: View {
            let model: Model
            var body: some View {
                Main().onAppear { CountingApp.log.starts += 1 }.onDisappear { CountingApp.log.ends += 1 }
            }
        }
        var body: some Scene {
            WindowGroup("Main", id: "main") { Page(model: model) }
            Window("Other", id: "other") { Text("Other") }
            Window("Third", id: "third") { Text("Third") }
        }
    }

    @Test("The app and what opens its windows outlive its first window, whose views go")
    func mainWindowGoesFirst() throws {
        CountingApp.log = CountingApp.Log()
        let log = CountingApp.log
        let host = Host(CountingApp())
        defer { host.end() }
        let registry = host.registry
        Shared.open?(id: "other")
        let other = try #require(try host.commands().first { $0.action == "open" }?.sessionID)
        // The person closes it.
        #expect(!registry.canClose(sessionID: host.main))
        #expect(try host.commands().map(\.action) == ["hide"])
        _ = registry.drainBatchJSON(sessionID: host.main)
        #expect(log.starts == 1 && log.ends == 1 && !log.isGone)
        // Another window still opens others, the first scene's too.
        Shared.open?(id: "third")
        let openedThird = try #require(try host.commands().first { $0.action == "open" }), third = try #require(openedThird.sessionID)
        #expect(openedThird.isLikeMain == nil)
        Shared.open?(id: "main")
        let opened = try #require(try host.commands().first { $0.action == "open" }), again = try #require(opened.sessionID)
        #expect(opened.isLikeMain == true && again != host.main && log.starts == 2 && !log.isGone)
        // It ends with the last window.
        for id in [other, third] {
            #expect(registry.canClose(sessionID: id))
            registry.destroySession(id: id)
        }
        #expect(try host.commands().isEmpty)
        #expect(registry.canClose(sessionID: again))
        registry.destroySession(id: again)
        #expect(try host.commands().map { "\($0.action) \($0.sessionID ?? 0)" } == ["close \(host.main)"])
        registry.destroySession(id: host.main)
        #expect(log.isGone)
    }

    @Test("An app whose first scene is a Window ends with it")
    func single() throws {
        let host = Host(SingleApp())
        defer { host.end() }
        Shared.open?(id: "other")
        let opened = try #require(try host.commands().first { $0.action == "open" }?.sessionID)
        host.registry.destroySession(id: host.main)
        #expect(try host.commands().filter { $0.action == "close" }.map(\.sessionID) == [opened])
    }

    private struct AskingApp: App {
        struct Page: View {
            @State private var asks = true
            var body: some View {
                Text("Page").dismissalConfirmationDialog("Close?", shouldPresent: asks) { Button("Yes") { asks = false } }
            }
        }
        var body: some Scene {
            WindowGroup("Main", id: "main") { Main() }
            Window("Page", id: "page") { Page() }
        }
    }

    @Test("A window that asks first stays when the app dismisses it")
    func asking() throws {
        let host = Host(AskingApp())
        defer { host.end() }
        Shared.open?(id: "page")
        let opened = try #require(try host.commands().first { $0.action == "open" }?.sessionID)
        Shared.dismiss?(id: "page")
        #expect(try host.commands().allSatisfy { $0.action != "dismiss" && $0.action != "close" })
        #expect(host.registry.session(id: opened) != nil)
    }

    private struct ResizeApp: App {
        static let log = Log()
        @MainActor final class Log { var lines: [Bool] = [] }
        var body: some Scene {
            WindowGroup { Text("Main").onInteractiveResizeChange { Self.log.lines.append($0) } }
                .defaultWindowPlacement { content, context in
                    let size = content.sizeThatFits(ProposedViewSize(width: 200, height: nil))
                    return WindowPlacement(.trailing, width: size.width + 10, height: context.defaultDisplay.visibleRect.height / 2)
                }
        }
    }

    @Test("Resizing is told as it starts and stops, and a scene's size is asked for")
    func resizing() {
        let host = Host(ResizeApp())
        defer { host.end() }
        host.registry.setResizing(sessionID: host.main, true)
        host.registry.setResizing(sessionID: host.main, false)
        #expect(ResizeApp.log.lines == [true, false])
        let display = DisplayProxy(bounds: CGRect(x: 0, y: 0, width: 1280, height: 800), visibleRect: CGRect(x: 0, y: 0, width: 1280, height: 760))
        var asked: [ProposedViewSize] = []
        let placed = host.registry.placed(sessionID: host.main, default: CGSize(width: 640, height: 480), frame: .zero, display: display) {
            asked.append($0)
            return CGSize(width: 150, height: 40)
        }
        #expect(placed.size == CGSize(width: 160, height: 380) && placed.x == 1120 && placed.y == 190)
        #expect(asked == [ProposedViewSize(width: 200, height: nil)])
    }
}
