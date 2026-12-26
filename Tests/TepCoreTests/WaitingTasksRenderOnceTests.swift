import Foundation
@testable import TepCore
@testable import TepWinUI
import Testing

/// strata-66uq: several tasks that waited on the main queue cost one render, not one each.
@Suite("One render for the tasks that wait")
@MainActor
struct WaitingTasksRenderOnceTests {
    final class Counter {
        var bodies = 0
        /// What waits on the main queue.
        var tasks: [@MainActor () -> Void] = []
    }

    private struct Loading: View {
        let counter: Counter
        @State private var first = 0
        @State private var second = 0
        @State private var third = 0

        var body: some View {
            counter.bodies += 1
            return Text("\(first) \(second) \(third)")
                .onAppear { counter.tasks = [{ first = 1 }, { second = 2 }, { third = 3 }] }
        }
    }

    private func texts(_ json: String?) throws -> [String] {
        try JSONDecoder().decode(WinUIMutationBatch.self, from: Data(#require(json).utf8)).mutations.compactMap { $0.widget?.text }
    }

    private enum Call: CaseIterable { case drain, event, viewport, colorScheme, scenePhase }

    @Test("The tasks of a new view, in the window that asks and in another one", arguments: Call.allCases)
    private func tasksOfNewViews(call: Call) throws {
        let registry = TepWinUISessionRegistry()
        let counters = [Counter(), Counter()]
        let ids = counters.map { counter in registry.createSession { Loading(counter: counter) } }
        for id in ids { _ = registry.drainBatchJSON(sessionID: id) }
        #expect(counters.map(\.tasks.count) == [3, 3])
        let empties = TepUIThread.runWaitingTasks
        defer { TepUIThread.runWaitingTasks = empties }
        TepUIThread.runWaitingTasks = {
            for counter in counters {
                let tasks = counter.tasks
                counter.tasks = []
                for task in tasks { task() }
            }
        }
        let before = counters.map(\.bodies)

        let json = switch call {
        case .drain: registry.drainBatchJSON(sessionID: ids[0])
        case .event: registry.dispatchEventJSON(sessionID: ids[0], eventJSON: "[]")
        case .viewport: registry.setViewportSizeJSON(sessionID: ids[0], width: 700, height: 500)
        case .colorScheme: registry.setColorSchemeJSON(sessionID: ids[0], isDark: true)
        case .scenePhase: registry.setScenePhaseJSON(sessionID: ids[0], phase: .inactive)
        }
        #expect(counters[1].bodies == before[1] + 1)
        // The call itself may render this one again.
        #expect(counters[0].bodies <= before[0] + (call == .drain || call == .event ? 1 : 2))
        #expect(try texts(json).last == "1 2 3")
        #expect(try texts(registry.drainBatchJSON(sessionID: ids[1])).last == "1 2 3")
        for id in ids { registry.destroySession(id: id) }
    }
}
