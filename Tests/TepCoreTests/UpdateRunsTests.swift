import Observation
import Testing
@testable import TepCore

@MainActor
@Suite("Changes with different animations are updates of their own")
struct UpdateRunsTests {
    private final class Log { var seen: [String] = []; var count = 0, most = 0 }

    private struct Faded: View {
        let name: String
        @Binding var opacity: Double
        var body: some View { Text(name).opacity(opacity) }
    }

    private struct Screen: View {
        let log: Log
        @State private var moving = 0.0
        @State private var still = 0.0
        @State private var changes = 0

        var body: some View {
            log.seen.append("\(moving) \(still)")
            return VStack {
                Faded(name: "moving", opacity: $moving)
                Faded(name: "still", opacity: $still)
                Text(verbatim: "\(moving) \(still) \(changes)")
                Button("animated first") { withAnimation(.linear(duration: 1)) { moving = 1 }; still = 1 }
                Button("animated last") { still = 1; withAnimation(.linear(duration: 1)) { moving = 1 } }
                Button("both ways") { moving = 0.5; withAnimation(.linear(duration: 1)) { moving = 1 }; still = moving }
                Button("alike") { withAnimation(.linear(duration: 1)) { moving = 1 }; withAnimation(.linear(duration: 1)) { still = 1 } }
            }
            .onChange(of: moving) { changes += 1; log.seen.append("changed with \(still)") }
        }
    }

    private func tapped(_ title: String) throws -> (opacities: [Double?], seen: [String], text: String?) {
        let log = Log(), backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
        reconciler.mount(Screen(log: log))
        log.seen = []
        defer { reconciler.unmount() }
        backend.tap(try #require(backend.findWidgets { $0.descriptor.properties.title == title }.first).handle)
        func shown(_ text: String) -> Double? { backend.findWidgets { $0.descriptor.properties.text == text }.first?.descriptor.properties.opacity }
        return (["moving", "still"].map(shown), log.seen, backend.findWidgets { $0.descriptor.properties.text?.hasSuffix(" 1") == true }.first?.descriptor.properties.text)
    }

    @Test("Only what was changed with an animation moves, whichever came first", arguments: ["animated first", "animated last"])
    func order(title: String) throws {
        let result = try tapped(title)
        #expect(result.opacities == [0, 1], "\(result)")
        #expect(result.seen == [title == "animated first" ? "1.0 0.0" : "0.0 1.0", "1.0 1.0", "changed with 1.0", "1.0 1.0"], "\(result)")
        #expect(result.text == "1.0 1.0 1", "\(result)")
    }

    @Test("A value that was changed in both goes from the first to the last")
    func sameValue() throws {
        let result = try tapped("both ways")
        #expect(result.opacities == [0.5, 1] && result.seen.first == "0.5 0.0", "\(result)")
    }

    @Test("A view that appears with an animation sees what was changed after it")
    func appearing() throws {
        struct Root: View {
            let log: Log
            @State private var isShown = false
            @State private var chosen = "none"
            var body: some View {
                VStack {
                    if isShown { Text("detail").onAppear { log.seen.append(chosen) } }
                    Button("show") { withAnimation { isShown = true }; chosen = "one" }
                }
            }
        }
        let log = Log(), backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
        reconciler.mount(Root(log: log))
        defer { reconciler.unmount() }
        backend.tap(try #require(backend.findFirst(kind: .button)).handle)
        #expect(log.seen == ["one"])
    }

    @Observable final class Model { var moving = 0.0; var still = 0.0 }

    @Test("Changes of a model too, where different views read them", arguments: [true, false])
    func models(animatedFirst: Bool) throws {
        struct Moving: View { let model: Model; var body: some View { Text("moving").opacity(model.moving) } }
        struct Still: View { let model: Model; var body: some View { Text("still").opacity(model.still) } }
        let model = Model(), backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
        reconciler.mount(VStack {
            Moving(model: model)
            Still(model: model)
            Button("go") {
                if !animatedFirst { model.still = 1 }
                withAnimation(.linear(duration: 1)) { model.moving = 1 }
                if animatedFirst { model.still = 1 }
            }
        })
        defer { reconciler.unmount() }
        backend.tap(try #require(backend.findFirst(kind: .button)).handle)
        reconciler.flushIfNeeded()
        let opacities = ["moving", "still"].map { text in backend.findWidgets { $0.descriptor.properties.text == text }.first?.descriptor.properties.opacity }
        #expect(opacities == [0, 1])
    }

    @Test("What a loop sets on the way isn't kept, and each update has its last value")
    func loop() throws {
        final class Piece { let kept: Log; init(_ log: Log) { kept = log; log.count += 1 }; deinit { kept.count -= 1 } }
        struct Filling: View {
            let log: Log
            @State private var piece: Piece?
            @State private var number = 0
            var body: some View {
                log.seen.append("\(number)")
                return Button("fill") {
                    withAnimation { for _ in 1...50 { piece = Piece(log); number += 1 } }
                    for _ in 1...50 { piece = Piece(log); number += 1 }
                    log.most = log.count
                }
            }
        }
        let log = Log(), backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
        reconciler.mount(Filling(log: log))
        defer { reconciler.unmount() }
        backend.tap(try #require(backend.findFirst(kind: .button)).handle)
        #expect(log.seen == ["0", "50", "100"])
        #expect(log.most <= 3 && log.count == 1, "\(log.most) \(log.count)")
    }

    @Test("Equal animations are one update")
    func alike() throws {
        let result = try tapped("alike")
        #expect(result.opacities == [0, 0] && result.seen.first == "1.0 1.0", "\(result)")
    }
}
