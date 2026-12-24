#if os(Linux)
import CGTK4Adwaita
import Foundation
import Testing
import TepCharts
@testable import TepCore
@testable import TepGTK

extension GTK4LiveBackendTests {
    private final class ChartState {
        var x = 20.0, set: (Double) -> Void = { _ in }
        var value: Double?, range: ClosedRange<Double>?
    }

    private struct ScrollingChart: View {
        let seen: ChartState
        @State private var x = 20.0
        var body: some View {
            seen.x = x
            seen.set = { x = $0 }
            return Chart(0..<40, id: \.self) { index in
                BarMark(x: .value("x", Double(index) + 0.5), y: .value("y", 10.0), width: .ratio(1))
                    .foregroundStyle(index / 5 % 2 == 0 ? Color(red: 1, green: 0, blue: 0) : Color(red: 0, green: 0, blue: 1)).cornerRadius(0)
            }
            .chartXAxis(.hidden).chartYAxis(.hidden).chartXScale(domain: 0.0...40.0)
            .chartScrollableAxes(.horizontal).chartXVisibleDomain(length: 10.0).chartScrollPosition(x: $x)
        }
    }

    private struct SelectionChart: View {
        let seen: ChartState
        @State private var value: Double?
        @State private var range: ClosedRange<Double>?
        var body: some View {
            seen.value = value
            seen.range = range
            return Chart(0..<11, id: \.self) { LineMark(x: .value("x", Double($0)), y: .value("y", Double($0))) }
                .chartXAxis(.hidden).chartYAxis(.hidden)
                .chartXSelection(value: $value).chartXSelection(range: $range)
        }
    }

    @Test("A chart scrolls to where the app wants it, and tells how far the user has scrolled")
    func liveChartScrolls() async throws {
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend), seen = ChartState()
        reconciler.mount(ScrollingChart(seen: seen))
        defer { reconciler.unmount() }
        @MainActor func settle(_ rounds: Int = 30) async {
            for _ in 0..<rounds {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
            }
        }
        await backend.withLiveTestWindow(width: 426, height: 200) {
            // 40 wide for each bar, so that no edge lies between two pixels.
            await settle()
            let scroller = backend.liveWidgets.first { $0.value.kind == .scrollView }!.key
            @MainActor func colors() -> [Int?] { [0.12, 0.43, 0.62, 0.93].map { backend.liveColor(of: scroller, x: $0, y: 0.6) } }
            let red = 0xFF0000, blue = 0x0000FF
            // 20 to 30: the fifth group of five, and the sixth.
            #expect(colors() == [red, red, blue, blue], "\(colors())")
            #expect(seen.x == 20)
            seen.set(35)
            await settle()
            // The end of the plot comes first.
            #expect(colors() == [red, red, blue, blue], "\(colors())")
            seen.set(5)
            await settle()
            #expect(colors() == [blue, blue, red, red], "\(colors())")
            #expect(seen.x == 5)
            gtk_adjustment_set_value(gtk_scrolled_window_get_hadjustment(OpaquePointer(backend.nativePointers[scroller]!)), 0)
            await settle()
            #expect(seen.x < 0.01 && colors() == [red, red, blue, blue], "\(seen.x) \(colors())")
        }
    }

    @Test("Pointing at a chart selects a value, dragging a range, and a click takes the range back")
    func liveChartSelection() async throws {
        let mouse = "/usr/bin/xdotool"
        try #require(FileManager.default.isExecutableFile(atPath: mouse), "install xdotool")
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend), seen = ChartState()
        reconciler.mount(SelectionChart(seen: seen))
        defer { reconciler.unmount() }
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
        await backend.withLiveTestWindow(width: 426, height: 200) {
            // 12 and 14 at the sides, so 40 for each number.
            await run("mousemove 100 100")
            await run("mousemove 132 100")
            #expect(seen.value.map { abs($0 - 3) < 0.1 } == true, "\(String(describing: seen.value))")
            await run("mousemove 92 100 mousedown 1 mousemove 120 100 sleep 0.05 mousemove 212 100 sleep 0.05 mouseup 1")
            #expect(seen.range.map { abs($0.lowerBound - 2) < 0.1 && abs($0.upperBound - 5) < 0.1 } == true, "\(String(describing: seen.range))")
            await run("mousemove 300 100 click 1")
            #expect(seen.range == nil)
        }
    }
}
#endif
