import Foundation
@testable import TepCore
@testable import TepWinUI
import Testing

@Suite("Changes with and without an animation in tasks, on the wire")
@MainActor
struct TaskAnimationWireTests {
    @MainActor final class Changes { var plain: () -> Void = {}, animated: () -> Void = {} }

    private struct Dimmed: View {
        let name: String
        @Binding var opacity: Double
        var body: some View { Text(name).opacity(opacity) }
    }

    private struct Two: View {
        let changes: Changes
        @State private var still = 1.0
        @State private var moving = 1.0
        var body: some View {
            VStack { Dimmed(name: "still", opacity: $still); Dimmed(name: "moving", opacity: $moving) }
                .onAppear {
                    changes.plain = { still = 0.5 }
                    changes.animated = { withAnimation(.linear(duration: 1)) { moving = 0.5 } }
                }
        }
    }

    enum Order: CaseIterable { case animatedFirst, plainFirst }

    @Test("Only the animated one starts from where it was", arguments: Order.allCases, [true, false])
    func bothChanges(order: Order, inOneTask: Bool) throws {
        let registry = TepWinUISessionRegistry(), changes = Changes()
        let id = registry.createSession { Two(changes: changes) }
        _ = registry.drainBatchJSON(sessionID: id)
        let both = order == .animatedFirst ? [changes.animated, changes.plain] : [changes.plain, changes.animated]
        var tasks: [() -> Void] = inOneTask ? [{ for change in both { change() } }] : both
        let real = TepUIThread.runWaitingTasks
        TepUIThread.runWaitingTasks = { let now = tasks; tasks = []; for task in now { task() } }
        defer { TepUIThread.runWaitingTasks = real }
        let json = try #require(registry.drainBatchJSON(sessionID: id))
        #expect(tasks.isEmpty)
        let batch = try JSONDecoder().decode(WinUIMutationBatch.self, from: Data(json.utf8))
        var last: [String: Double] = [:]
        for widget in batch.mutations.compactMap(\.widget) where widget.kind == "text" { last[widget.text ?? ""] = widget.opacity ?? 1 }
        #expect(last == ["still": 0.5, "moving": 1.0], "\(last)")
        registry.destroySession(id: id)
    }
}
