import Foundation
import Testing
@testable import TepCore

private struct Row: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { CGSize(width: 50 * subviews.count, height: 20) }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (index, subview) in subviews.enumerated() { subview.place(at: CGPoint(x: 50 * index, y: 0), proposal: .unspecified) }
    }
}

/// Several views, how many of them being its own state.
private struct Several: View {
    @State private var count = 2
    var body: some View {
        ForEach(0..<count, id: \.self) { index in Button("B\(index)") { count += 1 } }
    }
}

private struct Around: View { var body: some View { Several() } }

private struct One: View { var body: some View { VStack { Text("a"); Text("b") } } }

private struct Counted<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        Group(subviews: content) { subviews in
            Text("\(subviews.count) views")
            ForEach(subviews) { $0 }
        }
    }
}

private struct Parts: View {
    var body: some View {
        Section("One") { Text("a") }
        Section("Two") { Text("b"); Text("c") }
    }
}

private struct Switching: View {
    @State private var isShown = true
    var body: some View {
        Button("Switch") { isShown.toggle() }
        Row { if isShown { Several() } }
    }
}

@Suite("Views whose body is several views")
@MainActor
struct SeveralViewsTests {
    private func mount(_ view: some View) -> (MockBackend, Reconciler) {
        let backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
        reconciler.mount(view)
        return (backend, reconciler)
    }

    private func texts(_ backend: MockBackend) -> [String] { backend.findWidgets { $0.descriptor.kind == .text }.compactMap(\.descriptor.properties.text) }
    private func buttons(_ backend: MockBackend) -> [MockBackend.WidgetRecord] {
        backend.findWidgets { $0.descriptor.kind == .button && $0.descriptor.properties.title?.hasPrefix("B") == true }
            .sorted { $0.descriptor.properties.title! < $1.descriptor.properties.title! }
    }

    @Test("A layout places each of them, also after their number changed")
    func layout() throws {
        let (backend, reconciler) = mount(Row { Around(); One() })
        #expect(buttons(backend).map(\.descriptor.properties.offsetX) == [0, 50])
        backend.tap(try #require(buttons(backend).first).handle)
        reconciler.flushIfNeeded()
        #expect(buttons(backend).map(\.descriptor.properties.offsetX) == [0, 50, 100])
        backend.tap(try #require(buttons(backend).last).handle)
        reconciler.flushIfNeeded()
        #expect(buttons(backend).count == 4)
    }

    @Test("Group(subviews:) and Group(sections:) find them")
    func groups() throws {
        let (backend, reconciler) = mount(Counted { Several(); One(); Text("c") })
        #expect(texts(backend).contains("4 views"))
        backend.tap(try #require(buttons(backend).first).handle)
        reconciler.flushIfNeeded()
        #expect(texts(backend).contains("5 views") && buttons(backend).count == 3)

        struct Sections: View {
            var body: some View { Group(sections: Parts()) { Text(verbatim: $0.map { "\($0.content.count)" }.joined(separator: " ")) } }
        }
        let (other, kept) = mount(Sections())
        #expect(texts(other) == ["1 2"])
        withExtendedLifetime(kept) {}
    }

    @Test("Their state goes when they go")
    func state() throws {
        let (backend, reconciler) = mount(Switching())
        backend.tap(try #require(buttons(backend).first).handle)
        reconciler.flushIfNeeded()
        #expect(buttons(backend).count == 3)
        let button = backend.findWidgets { $0.descriptor.properties.title == "Switch" }
        for count in [0, 2] {
            backend.tap(try #require(button.first).handle)
            reconciler.flushIfNeeded()
            #expect(buttons(backend).count == count)
        }
    }
}
