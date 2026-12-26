import Foundation
import Testing
@testable import TepAndroid
@testable import TepCore
@testable import TepWinUI

@Suite("What an app asks of the system", .serialized)
@MainActor
struct PlatformServicesTests {
    @Test("The screen stays on while the app wants it to")
    func keepsScreenOn() async {
        let previous = TepPlatformScreen.onKeepsOnChanged
        final class Log { var values: [Bool] = [] }
        let log = Log()
        TepPlatformScreen.onKeepsOnChanged = nil
        defer {
            TepPlatformScreen.isIdleTimerDisabled = false
            TepPlatformScreen.onKeepsOnChanged = previous
        }
        TepPlatformScreen.isIdleTimerDisabled = true
        TepPlatformScreen.onKeepsOnChanged = { log.values.append($0) }
        #expect(log.values == [true], "a host that comes later is told")
        TepPlatformScreen.isIdleTimerDisabled = true
        TepPlatformScreen.activities += 1
        TepPlatformScreen.isIdleTimerDisabled = false
        #expect(log.values == [true] && TepPlatformScreen.keepsOn, "something else still wants it")
        TepPlatformScreen.activities -= 1
        #expect(log.values == [true, false])

        #if !canImport(Darwin)
        func settle(_ count: Int) async {
            for _ in 0..<500 where log.values.count < count { try? await Task.sleep(for: .milliseconds(5)) }
        }
        let info = ProcessInfo.processInfo
        let activity = info.beginActivity(options: [.userInitiated, .idleDisplaySleepDisabled], reason: "A film")
        await settle(3)
        #expect(log.values.last == true)
        info.endActivity(activity)
        info.endActivity(activity)
        info.endActivity(info.beginActivity(options: .userInitiated, reason: "Work"))
        await settle(4)
        #expect(log.values == [true, false, true, false] && TepPlatformScreen.activities == 0)
        #endif
    }

    @Test("Android: vibrations and the screen go to the windows")
    func android() throws {
        let registry = TepAndroidSessionRegistry.shared
        let openers = TepPlatformURLOpener.handler, screen = TepPlatformScreen.onKeepsOnChanged
        TepPlatformScreen.onKeepsOnChanged = nil
        registry.installHostCommands()
        let first = registry.createSession {
            Button("Go") {
                UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
                UINotificationFeedbackGenerator().notificationOccurred(.error)
                UISelectionFeedbackGenerator().selectionChanged()
                UIApplication.shared.isIdleTimerDisabled = true
            }
        }
        var ids = [first]
        defer {
            UIApplication.shared.isIdleTimerDisabled = false
            TepPlatformURLOpener.handler = openers
            TepPlatformScreen.onKeepsOnChanged = screen
            TepPlatformHaptics.handler = nil
            UIPasteboard.general.onWriteString = nil
            registry.connectsToSystem = false
            for id in ids { registry.destroySession(id: id) }
        }
        func commands(_ json: String?) throws -> [String] {
            try JSONDecoder().decode(WireMutationBatch.self, from: Data(#require(json).utf8)).mutations
                .filter { $0.handle == nil }.map { "\($0.op) \($0.text ?? $0.boolValue.map { "\($0)" } ?? "")" }
        }
        _ = registry.drainBatchJSON(sessionID: first)
        let button = try #require(registry.session(id: first)?.backend.currentRoot)
        #expect(try commands(registry.dispatchEventJSON(
            sessionID: first, eventJSON: #"{"type":"click","handle":\#(button.rawValue)}"#
        )) == ["haptic heavy", "haptic reject", "haptic tick", "keepScreenOn true"])
        ids.append(registry.createSession { Text("Another window") })
        #expect(try commands(registry.drainBatchJSON(sessionID: ids[1])).contains("keepScreenOn true"))
        UIApplication.shared.isIdleTimerDisabled = false
        for id in ids { #expect(try commands(registry.drainBatchJSON(sessionID: id)) == ["keepScreenOn false"]) }
    }

    @Test("Android: ImageRenderer has the host draw a session of its own")
    func androidPictures() {
        let registry = TepAndroidSessionRegistry.shared
        let previous = _ViewPictures.draw
        registry.pictureDrawer = { id, width, height, scale, pixelWidth, pixelHeight in
            let json = MainActor.assumeIsolated { TepAndroidSessionRegistry.shared.drainBatchJSON(sessionID: id) } ?? ""
            guard json.contains("In a picture"), width == 30, height == -1, scale == 2 else { return nil }
            pixelWidth?.pointee = 1
            pixelHeight?.pointee = 2
            let pixels = malloc(8)!.assumingMemoryBound(to: UInt8.self)
            for index in 0..<8 { pixels[index] = UInt8(index) }
            return pixels
        }
        defer {
            registry.pictureDrawer = nil
            _ViewPictures.draw = previous
        }
        let picture = _ViewPictures.draw?(AnyView(Text("In a picture")), ProposedViewSize(width: 30, height: nil), 2)
        #expect(picture?.width == 1 && picture?.height == 2 && picture.map { [UInt8]($0.rgba) } == Array(0..<8))
    }

    #if !canImport(AppKit)
    private final class Quitting: NSObject, NSApplicationDelegate {
        var answer = NSApplication.TerminateReply.terminateCancel
        var asked = 0
        func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply { asked += 1; return answer }
    }

    @Test("A sound is a file of the app, one of the system's, or nothing")
    func sounds() throws {
        let play = TepPlatformSounds.play, stop = TepPlatformSounds.stop
        let perform = TepPlatformSounds.perform
        TepPlatformSounds.perform = nil
        defer { (TepPlatformSounds.play, TepPlatformSounds.stop, TepPlatformSounds.perform) = (play, stop, perform) }
        final class Log { var played: [TepSound] = [], stopped: [TepSound] = [] }
        let log = Log()
        TepPlatformSounds.play = nil
        #expect(try !#require(NSSound(named: "Tink")).play(), "there is no host to play it")
        TepPlatformSounds.play = { log.played.append($0); return true }
        TepPlatformSounds.stop = { log.stopped.append($0) }

        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appendingPathComponent("Bell.wav")
        #expect(NSSound(contentsOf: file, byReference: true) == nil, "the file isn't there yet")
        try Data([0]).write(to: file)
        let own = try #require(NSSound(contentsOf: file, byReference: true)), tink = try #require(NSSound(named: "Tink"))
        #expect(own.play() && tink.play() && tink.stop())
        #expect(log.played == [.file(file), .system("Tink")] && log.stopped == [.system("Tink")])
        #expect(NSSound(named: "No such sound") == nil)
    }

    #if os(Windows)
    @Test("Windows has a sound of its own for each of the Mac's")
    func soundsOfWindows() throws {
        #expect(Set(WindowsSounds.files.keys) == NSSound.systemNames)
        #expect(Set(WindowsSounds.files.values).count == NSSound.systemNames.count, "they can be told apart")
        for name in NSSound.systemNames {
            let path = try #require(WindowsSounds.path(for: .system(name)))
            #expect(FileManager.default.fileExists(atPath: path), "\(name): \(path)")
        }
        #expect(WindowsSounds.path(for: .file(URL(fileURLWithPath: "C:/a.mp3"))) == nil)
    }
    #endif

    private struct ToolsApp: App {
        @MainActor static var open: OpenWindowAction?
        struct Main: View {
            @Environment(\.openWindow) private var openWindow
            var body: some View { Text("Main").onAppear { ToolsApp.open = openWindow } }
        }
        var body: some Scene {
            WindowGroup("Main", id: "main") { Main() }
            UtilityWindow("Tools", id: "tools") { Text("Tools") }
            Window("Other", id: "other") { Text("Other") }
        }
    }

    @Test("On Windows an app quits with the last window that keeps it going, though its tools are open")
    func quittingWithTools() throws {
        let registry = TepWinUISessionRegistry()
        let terminate = NSApplication.shared.onTerminate, hook = TepPlatformScreen.onKeepsOnChanged
        TepPlatformScreen.onKeepsOnChanged = nil
        registry.wakeHosts = {}
        registry.installMultiWindowHooks()
        registry.installApplicationHooks()
        let delegate = Quitting(), previous = NSApplication.shared.delegate
        NSApplication.shared.delegate = delegate
        final class Count: @unchecked Sendable { var value = 0 }
        let quits = Count()
        let observer = NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification, object: nil, queue: nil) { _ in quits.value += 1 }
        let main = registry.createAppSession(ToolsApp())
        defer {
            for id in 1...10 { registry.destroySession(id: UInt64(id)) }
            NSApplication.shared.delegate = previous
            NSApplication.shared.onTerminate = terminate
            TepPlatformScreen.onKeepsOnChanged = hook
            NotificationCenter.default.removeObserver(observer)
            TepPlatformWindowManager.shared.reset()
            TepPlatformURLOpener.handler = nil
        }
        func commands(_ action: String) -> [UInt64] {
            var found: [UInt64] = []
            while let command = registry.popWindowCommandJSON() {
                let fields = try? JSONSerialization.jsonObject(with: Data(command.utf8)) as? [String: Any]
                if fields?["action"] as? String == action, let id = fields?["sessionID"] as? UInt64 { found.append(id) }
            }
            return found
        }
        ToolsApp.open?(id: "tools")
        ToolsApp.open?(id: "other")
        let opened = commands("open")
        try #require(opened.count == 2)
        // The other window keeps the app going without its main one, and the tools can go at any time.
        #expect(!registry.canClose(sessionID: main) && registry.canClose(sessionID: opened[0]) && delegate.asked == 0)
        #expect(quits.value == 0 && commands("hide") == [main])
        #expect(!registry.canClose(sessionID: opened[1]) && delegate.asked == 1)
        delegate.answer = .terminateNow
        #expect(registry.canClose(sessionID: opened[1]) && delegate.asked == 2)
        registry.destroySession(id: opened[1])
        #expect(quits.value == 1 && commands("close") == [main, opened[0]])
        registry.destroySession(id: main)
        registry.destroySession(id: opened[0])
        #expect(quits.value == 1)
    }

    @Test("On Windows the app's delegate is asked about the last window, and about quitting")
    func quittingOnWindows() throws {
        let registry = TepWinUISessionRegistry()
        let terminate = NSApplication.shared.onTerminate, hook = TepPlatformScreen.onKeepsOnChanged
        TepPlatformScreen.onKeepsOnChanged = nil
        registry.installApplicationHooks()
        let delegate = Quitting(), previous = NSApplication.shared.delegate
        NSApplication.shared.delegate = delegate
        final class Count: @unchecked Sendable { var value = 0 }
        let quits = Count(), backgrounds = Count(), backgroundsAtQuit = Count()
        let observer = NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification, object: nil, queue: nil) { _ in
            quits.value += 1
            backgroundsAtQuit.value = backgrounds.value
        }
        let background = NotificationCenter.default.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: nil) { _ in backgrounds.value += 1 }
        defer {
            NSApplication.shared.delegate = previous
            NSApplication.shared.onTerminate = terminate
            TepPlatformScreen.onKeepsOnChanged = hook
            NotificationCenter.default.removeObserver(observer)
            NotificationCenter.default.removeObserver(background)
        }
        func closing() -> [UInt64] {
            var found: [UInt64] = []
            while let command = registry.popWindowCommandJSON() {
                let fields = try? JSONSerialization.jsonObject(with: Data(command.utf8)) as? [String: Any]
                if fields?["action"] as? String == "close", let id = fields?["sessionID"] as? UInt64 { found.append(id) }
            }
            return found
        }
        let first = registry.createSession { Text("x") }, second = registry.createSession { Text("y") }
        #expect(registry.canClose(sessionID: second) && delegate.asked == 0) // another window is left
        NSApplication.shared.terminate(nil)
        #expect(delegate.asked == 1 && closing().isEmpty)
        delegate.answer = .terminateNow
        NSApplication.shared.terminate(nil)
        #expect(closing() == [second, first])

        registry.destroySession(id: second)
        #expect(quits.value == 0)
        delegate.answer = .terminateCancel
        #expect(!registry.canClose(sessionID: first) && closing().isEmpty)
        delegate.answer = .terminateLater
        #expect(!registry.canClose(sessionID: first))
        NSApplication.shared.reply(toApplicationShouldTerminate: false)
        #expect(closing().isEmpty)
        #expect(!registry.canClose(sessionID: first))
        NSApplication.shared.reply(toApplicationShouldTerminate: true)
        #expect(closing() == [first])
        _ = registry.setScenePhaseJSON(sessionID: first, phase: .active)
        registry.destroySession(id: first)
        #expect(delegate.asked == 5 && quits.value == 1)
        #expect(backgroundsAtQuit.value == 1, "the views may save what they hold first")
    }

    @Test("On Windows the screen stays on for as long as the app asks")
    func screenOnWindows() {
        let registry = TepWinUISessionRegistry()
        let hook = TepPlatformScreen.onKeepsOnChanged, terminate = NSApplication.shared.onTerminate
        TepPlatformScreen.onKeepsOnChanged = nil
        defer {
            TepPlatformScreen.onKeepsOnChanged = hook
            NSApplication.shared.onTerminate = terminate
        }
        var told: [Bool] = []
        registry.keepScreenOn = { told.append($0) }
        registry.installApplicationHooks()
        UIApplication.shared.isIdleTimerDisabled = true
        UIApplication.shared.isIdleTimerDisabled = true
        UIApplication.shared.isIdleTimerDisabled = false
        #expect(told == [true, false])
    }

    @Test("The app's delegate decides whether the app quits, now or later")
    func quits() {
        final class Delegate: NSApplicationDelegate {
            var answer = NSApplication.TerminateReply.terminateCancel
            func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply { answer }
        }
        final class Log { var count = 0 }
        let delegate = Delegate(), previous = NSApplication.shared.delegate, log = Log()
        defer { NSApplication.shared.delegate = previous }
        func asks() -> Bool { TepAppTermination.canQuit { log.count += 1 } }
        NSApplication.shared.delegate = nil
        #expect(asks())
        NSApplication.shared.delegate = delegate
        #expect(!asks())
        delegate.answer = .terminateNow
        #expect(asks())
        delegate.answer = .terminateLater
        #expect(!asks())
        #expect(!asks(), "it is still deciding")
        NSApplication.shared.reply(toApplicationShouldTerminate: false)
        #expect(log.count == 0 && !asks())
        NSApplication.shared.reply(toApplicationShouldTerminate: true)
        NSApplication.shared.reply(toApplicationShouldTerminate: true)
        #expect(log.count == 1)
    }
    #endif
}
