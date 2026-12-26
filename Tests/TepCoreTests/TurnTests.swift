import Observation
import Testing
@testable import TepCore

@MainActor
@Suite("Changes in tasks are rendered together")
struct TurnTests {
    @Observable final class Model { var items: [String] = []; var selected: Int? }

    private final class Log { var seen: [String] = [] }

    private struct Screen: View {
        let log: Log
        let model: Model
        let act: (@escaping () -> Void) -> Void
        @TepCore.State private var isLoading = true
        @TepCore.State private var count = 0

        var body: some View {
            log.seen.append("\(isLoading) \(count) \(model.selected.map { model.items[$0] } ?? "-")")
            act { isLoading = false; count = 2 }
            return TepCore.Button("\(count)") { count += 1 }
        }
    }

    private func mounted(_ model: Model = Model()) -> (log: Log, change: () -> Void, backend: MockBackend, reconciler: Reconciler) {
        let log = Log(), backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
        var change: () -> Void = {}
        reconciler.mount(Screen(log: log, model: model) { change = $0 })
        log.seen = []
        return (log, change, backend, reconciler)
    }

    @Test("A task that sets one state after the other is never seen halfway")
    func states() {
        let (log, change, backend, reconciler) = mounted()
        TepUIThread.renderingOnce {
            change()
            #expect(log.seen.isEmpty)
        }
        #expect(log.seen == ["false 2 -"] && backend.findFirst(kind: .button)?.descriptor.properties.title == "2")
        // Outside of such a turn a change shows at once, as before.
        log.seen = []
        reconciler.batched { change() }
        #expect(!TepUIThread.isInTurn)
    }

    @Test("Nor is a model between two of its changes")
    func models() async {
        let model = Model()
        let (log, change, _, reconciler) = mounted(model)
        TepUIThread.renderingOnce {
            change()
            // The other way around there is no such item yet.
            model.selected = 0
            model.items = ["first"]
        }
        #expect(log.seen == ["false 2 first"])
        reconciler.unmount()
    }

    @Test("What a task changes with an animation is an update of its own")
    func animations() {
        let (log, change, backend, reconciler) = mounted()
        TepUIThread.renderingOnce {
            withAnimation {
                change()
                #expect(log.seen.isEmpty)
            }
            #expect(log.seen == ["false 2 -"])
            change()
            #expect(log.seen.count == 1)
            withAnimation { #expect(log.seen.count == 2) }
        }
        #expect(log.seen.count == 2 && backend.findFirst(kind: .button) != nil)
        reconciler.unmount()
    }

    @Test("An event during a task shows at once: a dialog may wait for it there")
    func events() {
        let (log, _, backend, reconciler) = mounted()
        TepUIThread.renderingOnce {
            backend.findFirst(kind: .button).map { backend.tap($0.handle) }
            #expect(log.seen == ["true 1 -"])
        }
        #expect(log.seen == ["true 1 -"])
        reconciler.unmount()
    }
}
