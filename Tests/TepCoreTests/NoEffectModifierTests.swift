import Testing
@testable import TepCore

@Suite("Modifiers that do nothing yet", .serialized) @MainActor
struct NoEffectModifierTests {
    @Test("A modifier with no effect is reported once, by name; one that works is not")
    func reportedOnce() {
        let messages = TepDiagnostics.collecting {
            for _ in 0 ..< 3 { _ = Text("Hi").blendMode(.multiply).opacity(0.5) }
        }
        #expect(messages.filter { $0.contains("opacity") }.isEmpty)
        #if DEBUG
        #expect(messages.filter { $0.hasPrefix(".blendMode(_:) has no effect") }.count == 1)
        #endif
    }

    @Test("scaledToFit and scaledToFill apply to any view, not only images")
    func scaled() throws {
        for (view, mode) in [(AnyView(Color.red.scaledToFit()), "fit"), (AnyView(Color.red.scaledToFill()), "fill")] {
            let backend = MockBackend()
            let reconciler = Reconciler(backend: backend)
            reconciler.mount(view)
            #expect(backend.widgets.values.contains { $0.descriptor.properties.aspectRatioContentMode == mode })
        }
    }
}
