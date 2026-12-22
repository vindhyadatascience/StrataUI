@testable import TepCore
import Testing

private struct FilledPathApp: App {
    init() {}
    var body: some Scene {
        WindowGroup("Paths") {
            Path { path in
                path.move(to: LayoutPoint(x: 0, y: 10))
                path.addLine(to: LayoutPoint(x: 20, y: 0))
                path.addLine(to: LayoutPoint(x: 40, y: 10))
                path.closeSubpath()
            }
            .fill(Color.red)
        }
    }
}

@Suite("Filled paths")
@MainActor
struct FilledPathTests {
    @Test("A filled path keeps its outline")
    func filledPathKeepsItsOutline() throws {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(app: FilledPathApp())
        #expect(!backend.widgets.values.contains { $0.descriptor.kind == .shape })
        let canvas = try #require(backend.widgets.values.first { $0.descriptor.kind == .canvas }?.descriptor.properties)
        guard case .fill(let elements, let color)? = canvas.canvasCommands?.first else {
            Issue.record("expected a fill command")
            return
        }
        #expect(elements.count == 4)
        #expect(color == Color.red.resolvedColorValue)
    }
}
