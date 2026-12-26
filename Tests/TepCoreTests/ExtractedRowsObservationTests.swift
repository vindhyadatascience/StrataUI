import Observation
import Testing
@testable import TepCore

@Observable
@MainActor
private final class Counter { var steps = 0 }

/// `ViewThatFits` and a custom `Layout` make the rows of a `ForEach` themselves, after the `body` it is in.
/// What the rows read still has to update them.
@Suite("Rows made by ViewThatFits and custom layouts follow what they read")
@MainActor
struct ExtractedRowsObservationTests {
    enum Container: CaseIterable { case fitsWidth, fitsHeight, layout }

    private struct Column: Layout {
        func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
            CGSize(width: 100, height: 20 * subviews.count)
        }
        func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
            for (row, subview) in subviews.enumerated() { subview.place(at: CGPoint(x: 0, y: 20 * row), proposal: .unspecified) }
        }
    }

    private struct Rows: View {
        var counter: Counter
        var container: Container
        var body: some View {
            let rows = ForEach([0], id: \.self) { _ in Text("steps \(counter.steps)") }
            switch container {
            case .fitsWidth: ViewThatFits(in: .horizontal) { rows }
            case .fitsHeight: ViewThatFits(in: .vertical) { rows }
            case .layout: Column { rows }
            }
        }
    }

    private func texts(_ backend: MockBackend) -> [String] {
        backend.widgets.values.filter { $0.descriptor.kind == .text }.compactMap(\.descriptor.properties.text)
    }

    @Test("A row shows each change", arguments: Container.allCases)
    func rowFollows(container: Container) {
        let backend = MockBackend(), counter = Counter()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Rows(counter: counter, container: container))
        #expect(texts(backend) == ["steps 0"])
        for step in 1...2 {
            counter.steps = step
            reconciler.flushIfNeeded()
            #expect(texts(backend) == ["steps \(step)"])
        }
    }

    /// Reads in its own body, so only the measuring tells `ViewThatFits` that the size depends on it.
    private struct Growing: View {
        var counter: Counter
        var body: some View { Text(String(repeating: "wide ", count: counter.steps)) }
    }

    @Test("A choice that did not fit is taken once it does")
    func choiceFollows() {
        let backend = MockBackend(), counter = Counter()
        counter.steps = 400
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(ViewThatFits(in: .horizontal) { Growing(counter: counter); Text("short") })
        #expect(texts(backend) == ["short"])
        counter.steps = 1
        reconciler.flushIfNeeded()
        #expect(texts(backend) == ["wide "])
        counter.steps = 400
        reconciler.flushIfNeeded()
        #expect(texts(backend) == ["short"])
    }
}
