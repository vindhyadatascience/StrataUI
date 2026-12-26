import Testing
@testable import TepCore

@MainActor
@Suite("The order of onChange, onAppear and onDisappear in an update")
struct LifecycleOrderTests {
    private final class Log { var seen: [String] = []; var note = "" }

    private struct Page: View {
        let name: String
        let log: Log
        @State private var visits = 0
        var body: some View {
            Text(name)
                .onAppear { visits += 1; log.seen.append("\(name) appears\(log.note)") }
                .onDisappear { visits += 1; log.seen.append("\(name) gone after \(visits)") }
        }
    }

    private struct Arrangement: View {
        let isNarrow: Bool
        let log: Log
        var body: some View {
            Group {
                if isNarrow { VStack { Page(name: "narrow", log: log) } } else { HStack { Page(name: "wide", log: log) } }
            }
            .onChange(of: isNarrow) { log.note = " with a note"; log.seen.append("change") }
        }
    }

    private struct Window: View {
        let log: Log
        @State private var isNarrow = false
        @State private var taps = 0
        var body: some View {
            Button("turn") { isNarrow.toggle() }
            Button("turn, with another animation") { withAnimation { isNarrow.toggle() }; taps += 1 }
            Arrangement(isNarrow: isNarrow, log: log)
        }
    }

    private let expected = ["change", "narrow appears with a note", "wide gone after 2"]

    @Test("A change comes before the view that appears with it, and what goes comes last",
          arguments: ["turn", "turn, with another animation"])
    func byState(title: String) throws {
        let log = Log(), backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
        reconciler.mount(Window(log: log))
        defer { reconciler.unmount() }
        #expect(log.seen == ["wide appears"])
        log.seen = []
        backend.tap(try #require(backend.findWidgets { $0.descriptor.properties.title == title }.first).handle)
        #expect(log.seen == expected)
    }

    @Test("So it is when the root is given anew")
    func byRoot() {
        let log = Log(), reconciler = Reconciler(backend: MockBackend())
        reconciler.mount(Arrangement(isNarrow: false, log: log))
        log.seen = []
        reconciler.update(Arrangement(isNarrow: true, log: log))
        #expect(log.seen == expected)
        log.seen = []
        reconciler.unmount()
        #expect(log.seen == ["narrow gone after 2"])
    }

    @Test("What follows from a change comes before what appears, and an initial one goes with its view")
    func chained() {
        struct New: View {
            let log: Log
            var body: some View {
                Text("new").onChange(of: 1, initial: true) { log.seen.append("initial") }.onAppear { log.seen.append("new appears") }
            }
        }
        struct Chain: View {
            let value: Int
            let log: Log
            @State private var copy = 0
            var body: some View {
                VStack {
                    if copy > 0 { New(log: log) }
                    if value > 0 { Text("early").onAppear { log.seen.append("early appears") } }
                    Text("beside").onChange(of: value) { log.seen.append("beside") }
                }
                .onChange(of: value) { copy = value; log.seen.append("set") }
                .onChange(of: copy) { log.seen.append("copy") }
            }
        }
        let log = Log(), reconciler = Reconciler(backend: MockBackend())
        reconciler.mount(Chain(value: 0, log: log))
        reconciler.update(Chain(value: 1, log: log))
        #expect(log.seen == ["beside", "set", "copy", "early appears", "initial", "new appears"])
    }

    @Test("What a change sets is shown by the same update")
    func setByChange() {
        struct Counter: View {
            let value: Int
            @State private var shown = 0
            var body: some View { Text(verbatim: "shows \(shown)").onChange(of: value) { shown = value } }
        }
        let backend = MockBackend(), reconciler = Reconciler(backend: backend)
        reconciler.mount(Counter(value: 1))
        reconciler.update(Counter(value: 2))
        #expect(backend.findFirst(kind: .text)?.descriptor.properties.text == "shows 2")
    }
}
