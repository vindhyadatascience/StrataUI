import Foundation
import Testing
@testable import TepCore
@testable import TepWinUI

private final class Log: @unchecked Sendable {
    private let lock = NSLock()
    private var entries: [String] = []
    func add(_ entry: String) { lock.withLock { entries.append(entry) } }
    func take() -> [String] { lock.withLock { defer { entries = [] }; return entries.sorted() } }
}

@Suite("Wake-ups with several windows") @MainActor
struct WakeupTests {
    @Test("Every window is woken, and closing one leaves the others")
    func registry() {
        let log = Log()
        let registry = WakeupRegistry { log.add($0 ? "start" : "stop") }
        let first = registry.add { log.add("first") }
        #expect(log.take() == ["start"])
        let second = registry.add { log.add("second") }
        registry.wakeAll()
        #expect(log.take() == ["first", "second"])
        registry.remove(second)
        #expect(log.take() == ["first"], "for work the closed window had been woken for")
        registry.wakeAll()
        #expect(log.take() == ["first"])
        registry.remove(first)
        registry.remove(first)
        #expect(log.take() == ["stop"])
    }

    @Test("A host's callback replaces only its own")
    func host() {
        let log = Log()
        let registry = WakeupRegistry { log.add($0 ? "start" : "stop") }
        let window = registry.add { log.add("window") }
        registry.setHost { log.add("old") }
        registry.setHost { log.add("new") }
        _ = log.take()
        registry.wakeAll()
        #expect(log.take() == ["new", "window"])
        registry.setHost(nil)
        registry.setHost(nil)
        #expect(log.take() == ["window"])
        registry.remove(window)
        #expect(log.take() == ["stop"])
    }

    private final class Shared {
        var binding: Binding<Bool>?
    }

    private struct Main: View {
        let shared: Shared
        @State private var isOn = false
        var body: some View {
            shared.binding = $isOn
            return Text(isOn ? "On" : "Off")
        }
    }

    @Test("A click that changes another window's state has that window collect it")
    func otherWindow() throws {
        let registry = TepWinUISessionRegistry.shared
        let shared = Shared()
        let main = registry.createSession { Main(shared: shared) }
        let settings = registry.createSession { Button("Turn on") { shared.binding?.wrappedValue = true } }
        let own = registry.createSession { Button("Nothing") {} }
        let previous = registry.wakeHosts
        defer {
            registry.wakeHosts = previous
            [main, settings, own].forEach(registry.destroySession)
        }
        for id in [main, settings, own] { _ = registry.drainBatchJSON(sessionID: id) }
        var wakes = 0
        registry.wakeHosts = { wakes += 1 }
        func click(_ id: UInt64) throws {
            let button = try #require(registry.session(id: id)?.backend.currentRoot)
            _ = registry.dispatchEventJSON(sessionID: id, eventJSON: #"{"type":"click","handle":\#(button.rawValue)}"#)
        }
        try click(own)
        #expect(wakes == 0)
        try click(settings)
        #expect(wakes == 1)
        #expect(registry.drainBatchJSON(sessionID: main)?.contains("On") == true)
    }
}
