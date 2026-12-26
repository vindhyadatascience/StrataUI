#if os(Linux) && canImport(CGTK4Adwaita)
import CGTK4Adwaita
import Foundation
import Testing
@testable import TepCore
@testable import TepGTK

@MainActor
private final class Turns { var all: [(CGSize, CGPoint)] = [] }

extension GTK4LiveBackendTests {
    @Test("A view that takes the wheel is told of the pointer's place, and the page around it stays")
    func liveWheel() async throws {
        let mouse = "/usr/bin/xdotool"
        try #require(FileManager.default.isExecutableFile(atPath: mouse), "install xdotool")
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend), turns = Turns()
        reconciler.mount(ScrollView {
            VStack(spacing: 0) {
                Color.blue.frame(width: 300, height: 50)
                Color.red.frame(width: 200, height: 100)._onScrollWheel(at: { turns.all.append(($0, $1)) })
                Color.green.frame(width: 300, height: 900)
            }
        })
        defer { reconciler.unmount() }
        @MainActor func run(_ arguments: String, until isDone: () -> Bool) async {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: mouse)
            process.arguments = arguments.split(separator: " ").map(String.init)
            try? process.run()
            for _ in 0..<300 where process.isRunning || !isDone() {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
            }
        }
        await backend.withLiveTestWindow(width: 300, height: 300) {
            guard let page = backend.liveWidgets.first(where: { $0.value.kind == .scrollView })?.key else { return }
            // Button 4 is a notch away from the person, 5 one towards them. The red view starts at 50, 50.
            await run("mousemove 80 90 sleep 0.05 mousemove 100 110 sleep 0.05 click 4 sleep 0.05 click 5") { turns.all.count == 2 }
            #expect(turns.all.map(\.0.height) == [-1, 1], "\(turns.all)")
            #expect(turns.all.allSatisfy { abs($0.1.x - 50) < 2 && abs($0.1.y - 60) < 2 }, "\(turns.all)")
            #expect(backend.liveScrollOffset(for: page) == 0)
            // Beside it the page scrolls.
            await run("mousemove 100 250 sleep 0.05 click 5") { backend.liveScrollOffset(for: page) > 0 }
            #expect(backend.liveScrollOffset(for: page) > 0 && turns.all.count == 2)
        }
    }
}
#endif
