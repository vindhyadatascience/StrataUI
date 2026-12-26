import Testing
@testable import TepCore

/// What draws nothing lets touches through to what is behind it.
@MainActor
@Suite("Touches go through outlines")
struct TouchThroughTests {
    private struct Star: Shape {
        nonisolated func path(in rect: CGRect) -> Path { Path { $0.addEllipse(in: rect) } }
    }

    private func takesTouches<V: View>(_ view: V) -> Bool {
        let backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
        reconciler.mount(view)
        defer { reconciler.unmount() }
        return backend.widgets.values.allSatisfy { $0.descriptor.properties.allowsHitTesting != false }
    }

    @Test("Outlines and clear colors take no touches, unless they are filled or are asked to")
    func whatTakesTouches() {
        let box = RoundedRectangle(cornerRadius: 12)
        #expect(!takesTouches(box.stroke(Color.primary.opacity(0.08), lineWidth: 0.5)))
        #expect(!takesTouches(box.strokeBorder(Color.red)))
        #expect(!takesTouches(box.stroke(style: StrokeStyle(lineWidth: 1, dash: [2]))))
        #expect(!takesTouches(Star().stroke(Color.red)))
        #expect(!takesTouches(Path { $0.addLine(to: CGPoint(x: 9, y: 9)) }.stroke(Color.red)))
        #expect(!takesTouches(box.fill(Color.clear)))
        #expect(!takesTouches(Color.clear))
        #expect(takesTouches(box.stroke(Color.red).fill(Color.blue)))
        #expect(takesTouches(box.fill(Color.blue).stroke(Color.red)))
        #expect(takesTouches(box))
        #expect(takesTouches(Color.blue))
        #expect(takesTouches(Color.clear.draggable("text")))
    }
}
