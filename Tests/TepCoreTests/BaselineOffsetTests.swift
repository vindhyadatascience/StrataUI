import Testing
@testable import TepCore

@Suite("baselineOffset of a view")
@MainActor
struct BaselineOffsetTests {
    @Test("All texts in the view have it, except those with one of their own")
    func inherited() {
        let backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
        reconciler.mount(VStack {
            VStack {
                Text("a")
                Text("b").baselineOffset(2)
                Text("c").padding(1).baselineOffset(4)
            }
            .baselineOffset(6)
            Text("d")
        })
        withExtendedLifetime(reconciler) {
            @MainActor func offset(_ text: String) -> Double? {
                backend.findWidgets { $0.descriptor.properties.text == text }.first?.descriptor.properties.textRuns?.first?.baselineOffset
            }
            #expect(["a", "b", "c", "d"].map(offset) == [6, 2, 4, nil])
        }
    }
}
