#if os(Linux) && canImport(CGTK4Adwaita)
import CGTK4Adwaita
import Foundation
import Testing
@testable import TepCore
@testable import TepGTK

@MainActor
private final class Yard {
    var places: [String] = []
    var presses = 0
    var previews = 0
    var moves = 0
}

private struct Preview: View {
    let yard: Yard
    var body: some View {
        yard.previews += 1
        return Color.red.frame(width: 80, height: 40)
    }
}

private struct Plank: Identifiable { let id: String }

private struct YardView: View {
    let yard: Yard

    var body: some View {
        VStack(spacing: 0) {
            Color.green.frame(width: 300, height: 40).draggable("new") { Preview(yard: yard) }
            Button { yard.presses += 1 } label: { Color.blue.frame(width: 300, height: 40) }
                .buttonStyle(.plain).springLoadingBehavior(.enabled)
            List {
                ForEach(["a", "b"], id: \.self) { Text($0).frame(height: 40) }
                    .dropDestination(for: String.self) { items, index in yard.places.append("\(items.joined()) \(index)") }
            }
            .listStyle(.plain).frame(width: 300, height: 120)
            Table(of: Plank.self) {
                TableColumn("Name") { Text($0.id).frame(height: 40) }
            } rows: {
                TableRow(Plank(id: "x")).draggable("row x")
                    .dropDestination(for: String.self) { items in yard.places.append("\(items.joined()) on x") }
            }
            .frame(width: 300, height: 140)
        }
    }
}

extension GTK4LiveBackendTests {
    @Test("Things are dropped between rows and on rows of a table, and held over a button; a preview is under the mouse")
    func liveRowDrops() async throws {
        let mouse = "/usr/bin/xdotool"
        try #require(FileManager.default.isExecutableFile(atPath: mouse), "install xdotool")
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend), yard = Yard()
        reconciler.mount(YardView(yard: yard))
        defer { reconciler.unmount() }
        @MainActor func drag(_ y1: Int, _ y2: Int, holding: Double = 0.15) async {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: mouse)
            process.arguments = """
                mousemove 40 \(y1) mousedown 1 sleep 0.05 mousemove 52 \(y1) sleep 0.1 mousemove 60 \((y1 + y2) / 2) sleep 0.1 \
                mousemove 60 \(y2) sleep 0.1 mousemove 61 \(y2) sleep 0.1 mousemove 60 \(y2) sleep \(holding) mouseup 1
                """.split(separator: " ").map(String.init)
            try? process.run()
            var rounds = 30
            while rounds > 0 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
                if !process.isRunning { rounds -= 1 }
            }
        }
        // On a busy computer the button can be up again before GTK has begun the drag.
        @MainActor func drop(_ y1: Int, _ y2: Int) async -> String? {
            yard.places = []
            for _ in 0..<4 where yard.places.isEmpty { await drag(y1, y2) }
            return yard.places.first
        }
        await backend.withLiveTestWindow(width: 300, height: 340) {
            #expect(await drop(20, 88) == "new 0")
            #expect(yard.previews > 0)
            #expect(await drop(20, 126) == "new 1")
            #expect(await drop(20, 280) == "new on x")
            #expect(await drop(280, 88) == "row x 0")
            #expect(yard.presses == 0, "only passed over")
            for _ in 0..<4 where yard.presses == 0 { await drag(20, 60, holding: 1.2) }
            #expect(yard.presses == 1)
        }
    }

    @Test("A drag of a WindowDragGesture moves the window")
    func liveWindowDrag() async throws {
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let old = _WindowDragging.begin
        defer { _WindowDragging.begin = old }
        let yard = Yard()
        _WindowDragging.begin = {
            yard.moves += 1
            old?()
        }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Color.green.frame(width: 200, height: 100).gesture(WindowDragGesture()))
        defer { reconciler.unmount() }
        @MainActor func run(_ arguments: String) async -> String {
            let process = Process(), pipe = Pipe()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/xdotool")
            process.arguments = arguments.split(separator: " ").map(String.init)
            process.standardOutput = pipe
            try? process.run()
            var rounds = 20
            while rounds > 0 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
                if !process.isRunning { rounds -= 1 }
            }
            return String(decoding: pipe.fileHandleForReading.availableData, as: UTF8.self)
        }
        await backend.withLiveTestWindow(width: 200, height: 100) {
            let window = await run("mousemove 50 50 getmouselocation").split(separator: ":").last.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) } ?? ""
            let before = await run("getwindowgeometry \(window)")
            _ = await run("mousemove 50 50 mousedown 1 sleep 0.1 mousemove 60 50 sleep 0.1 mousemove 70 60 sleep 0.1 mousemove 90 80 sleep 0.1 mouseup 1")
            let after = await run("getwindowgeometry \(window)")
            #expect(yard.moves == 1)
            #expect(before.contains("Position") && before != after, "\(before) \(after)")
        }
    }
}
#endif
