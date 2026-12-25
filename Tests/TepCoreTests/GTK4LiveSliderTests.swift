#if os(Linux) && canImport(CGTK4Adwaita)
import CGTK4Adwaita
import Foundation
import Testing
@testable import TepCore
@testable import TepGTK

@Observable
@MainActor
private final class Levels {
    var stepped = 0.0
    var bent = 8.0
    var events: [Bool] = []
    var count = 0
}

private struct SlidersView: View {
    @Bindable var levels: Levels

    var body: some View {
        VStack(spacing: 0) {
            Slider(value: $levels.stepped, in: 0...1, step: 0.25) { levels.events.append($0) }.frame(width: 300, height: 40)
            Slider(value: $levels.bent, in: 0...10, neutralValue: 5, enabledBounds: 2...9) { EmptyView() } ticks: { SliderTick("Five", 5) }
                .sliderThumbVisibility(.hidden).tint(Color(red: 1, green: 0, blue: 0)).frame(width: 300, height: 60)
            Button("More") { levels.count += 1 }.buttonRepeatBehavior(.enabled).frame(width: 300, height: 40)
        }
    }
}

extension GTK4LiveBackendTests {
    @Test("A slider moves in steps, tells when it is held, and is filled from its neutral value")
    func liveSliders() async throws {
        let mouse = "/usr/bin/xdotool"
        try #require(FileManager.default.isExecutableFile(atPath: mouse), "install xdotool")
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend), levels = Levels()
        reconciler.mount(SlidersView(levels: levels))
        defer { reconciler.unmount() }
        /// Gives a busy machine time.
        @MainActor func wait(_ isDone: () -> Bool) async {
            for _ in 0..<300 where !isDone() {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
            }
        }
        @MainActor func run(_ arguments: String) async {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: mouse)
            process.arguments = arguments.split(separator: " ").map(String.init)
            try? process.run()
            var rounds = 12
            while rounds > 0 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
                if !process.isRunning { rounds -= 1 }
            }
        }
        await backend.withLiveTestWindow(width: 300, height: 140) {
            // The window has to know of the pointer before the button is pressed.
            await run("mousemove 14 20")
            await run("mousedown 1 sleep 0.05 mousemove 40 20 sleep 0.05 mousemove 90 20 sleep 0.05")
            await wait { levels.stepped == 0.25 }
            #expect(levels.stepped == 0.25 && levels.events == [true], "\(levels.stepped) \(levels.events)")
            await run("mousemove 215 20 sleep 0.05 mouseup 1")
            await wait { levels.events.count == 2 }
            #expect(levels.stepped == 0.75 && levels.events == [true, false], "\(levels.stepped) \(levels.events)")

            let sliders = backend.liveWidgets.filter { $0.value.kind == .slider }.map(\.key).sorted { $0.rawValue < $1.rawValue }
            guard let second = sliders.last else { return }
            // Somewhere in the height of the track.
            @MainActor func isRed(_ part: Double) -> Bool {
                stride(from: 0.05, to: 0.9, by: 0.02).contains { backend.liveColor(of: second, x: 0.04 + 0.92 * part, y: $0) == 0xFF0000 }
            }
            #expect(!isRed(0.3) && isRed(0.6) && isRed(0.75) && !isRed(0.9))
            levels.bent = 3
            await run("mousemove 299 99")
            #expect(isRed(0.4) && !isRed(0.6) && !isRed(0.2))

            await run("mousemove 150 120 click 1")
            #expect(levels.count == 1)
            await run("mousedown 1 sleep 1.2 mouseup 1")
            #expect((4...12).contains(levels.count), "\(levels.count)")
        }
    }
}
#endif
