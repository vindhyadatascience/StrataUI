import Foundation
import Testing
@testable import TepCore

@Suite("Scrolling to a view") @MainActor
final class ScrollToTests {
    private var live: [Reconciler] = []

    private func mount<V: View>(_ view: V, lazily: Bool = false) -> MockBackend {
        let backend = MockBackend()
        backend.buildsRowsLazily = lazily
        let reconciler = Reconciler(backend: backend)
        live.append(reconciler)
        reconciler.mount(view)
        return backend
    }

    private func tap(_ backend: MockBackend) throws {
        backend.tap(try #require(backend.findFirst(kind: .button)).handle)
    }

    private func scrolledTo(_ backend: MockBackend) -> [String?] {
        backend.scrolls.map { backend.widgets[$0.handle]?.descriptor.properties.text }
    }

    private struct Chat: View {
        @TepCore.State private var count = 3
        var body: some View {
            TepCore.ScrollViewReader { proxy in
                TepCore.Button("send") {
                    count += 1
                    proxy.scrollTo(count - 1, anchor: .bottom)
                }
                TepCore.ScrollView {
                    TepCore.ForEach(0..<count, id: \.self) { TepCore.Text("message \($0)") }
                }
            }
        }
    }

    @Test("scrollTo reaches a row added by the same handler")
    func newRow() throws {
        let backend = mount(Chat())
        try tap(backend)
        #expect(scrolledTo(backend) == ["message 3"])
        #expect(backend.scrolls.first?.anchor == .bottom)
    }

    @Test("scrollTo builds a far row of a lazy list first, and ignores unknown ids")
    func lazyRow() throws {
        struct Long: View {
            @TepCore.State private var target = 900
            var body: some View {
                TepCore.ScrollViewReader { proxy in
                    TepCore.Button("go") { proxy.scrollTo(target); target = -1 }
                    TepCore.List { TepCore.ForEach(0..<1000, id: \.self) { TepCore.Text("row \($0)") } }
                }
            }
        }
        let backend = mount(Long(), lazily: true)
        #expect(backend.findWidgets { $0.descriptor.properties.text == "row 900" }.isEmpty)
        try tap(backend)
        #expect(scrolledTo(backend) == ["row 900"])
        #expect(backend.widgets.count < 200)
        try tap(backend)
        #expect(backend.scrolls.count == 1)
    }

    @Test("scrollTo in onAppear and to an .id")
    func onAppear() {
        let backend = mount(TepCore.ScrollViewReader { proxy in
            TepCore.ScrollView {
                TepCore.Text("top")
                TepCore.Text("end").id("bottom")
            }
            .onAppear { proxy.scrollTo("bottom") }
        })
        #expect(scrolledTo(backend) == ["end"])
    }

    @Test("The edges of a list are its first and last rows")
    func edges() throws {
        struct Edges: View {
            @TepCore.State private var position = TepCore.ScrollPosition()
            @TepCore.State private var edge = Edge.bottom
            var body: some View {
                TepCore.Button("go") { position.scrollTo(edge: edge); edge = .top }
                TepCore.List { TepCore.ForEach(0..<5, id: \.self) { TepCore.Text("row \($0)") } }
                    .scrollPosition($position)
            }
        }
        let backend = mount(Edges())
        try tap(backend)
        try tap(backend)
        #expect(scrolledTo(backend) == ["row 4", "row 0"])
        #expect(backend.scrolls.map(\.anchor) == [.bottom, .top])
    }

    @Test("scrollPosition scrolls when the app sets it, also twice to the same place")
    func position() throws {
        struct Positioned: View {
            @TepCore.State private var id: Int?
            @TepCore.State private var position = TepCore.ScrollPosition()
            var body: some View {
                TepCore.Button("go") { id = 2; position.scrollTo(id: 1, anchor: .top) }
                TepCore.ScrollView { TepCore.ForEach(0..<3, id: \.self) { TepCore.Text("a\($0)") } }
                    .scrollPosition(id: $id)
                TepCore.ScrollView { TepCore.ForEach(0..<3, id: \.self) { TepCore.Text("b\($0)") } }
                    .scrollPosition($position)
            }
        }
        let backend = mount(Positioned())
        #expect(backend.scrolls.isEmpty)
        try tap(backend)
        #expect(scrolledTo(backend) == ["a2", "b1"])
        try tap(backend)
        #expect(scrolledTo(backend) == ["a2", "b1", "b1"])
    }
}
