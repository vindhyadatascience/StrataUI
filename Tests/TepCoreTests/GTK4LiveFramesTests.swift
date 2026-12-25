#if os(Linux) && canImport(CGTK4Adwaita)
import CGTK4Adwaita
import Foundation
import Testing
@testable import TepCore
@testable import TepGTK

extension GTK4LiveBackendTests {
    @Test("What moves is drawn for each frame of the window, and the last one ends it")
    func liveFrames() async throws {
        struct Mover: View {
            @State var isAway = false
            var body: some View {
                Button("go") { withAnimation(.linear(duration: 0.5)) { isAway = true } }
                Text("a").offset(x: isAway ? 100 : 0)
            }
        }
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        defer { reconciler.unmount() }
        reconciler.mount(VStack { Mover() })
        // Without the window's frames, the core would show one in ten minutes.
        reconciler.animator.patience = .seconds(600)
        func x() -> Double { backend.liveWidgets.values.first { $0.properties.text == "a" }?.properties.offsetX ?? -1 }
        var places: Set<Double> = []
        await backend.withLiveTestWindow(width: 300, height: 200) {
            guard let button = backend.liveWidgets.first(where: { $0.value.kind == .button })?.key else { return }
            backend.emitNativeClick(for: button)
            for _ in 0..<600 where x() < 100 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                places.insert(x())
                try? await Task.sleep(for: .milliseconds(3))
            }
            #expect(x() == 100 && places.count > 8, "\(places.sorted())")
            #expect(!backend.hasFrames)
        }
    }
}
#endif
