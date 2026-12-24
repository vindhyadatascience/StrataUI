#if os(Linux) && canImport(CGTK4Adwaita)
import CGTK4Adwaita
import Foundation
import Testing
@testable import TepCore
@testable import TepGTK

private struct Letter: Identifiable { var id: String }

@Observable
@MainActor
private final class Letters {
    var rows = ["a", "b", "c"].map(Letter.init(id:))
    var cells = ["1", "2", "3", "4"].map(Letter.init(id:))
    var selection: String?
}

private struct LettersView: View {
    @Bindable var letters: Letters

    var body: some View {
        VStack(spacing: 0) {
            List(selection: $letters.selection) {
                ForEach(letters.rows) { Text($0.id) }.onMove { letters.rows.move(fromOffsets: $0, toOffset: $1) }
            }
            .frame(width: 300, height: 160)
            HStack(spacing: 0) {
                ForEach(letters.cells) { Text($0.id).frame(width: 60, height: 40) }.reorderable()
            }
            .reorderContainer(for: Letter.self) { difference in
                let moving = letters.cells.filter { difference.sources.contains($0.id) }
                letters.cells.removeAll { difference.sources.contains($0.id) }
                var place = letters.cells.endIndex
                if case .before(let id) = difference.destination.position { place = letters.cells.firstIndex { $0.id == id } ?? place }
                letters.cells.insert(contentsOf: moving, at: place)
            }
        }
    }
}

extension GTK4LiveBackendTests {
    @Test("Rows and other items are dragged to new places with the mouse, and a click still selects")
    func liveReordering() async throws {
        let mouse = "/usr/bin/xdotool"
        try #require(FileManager.default.isExecutableFile(atPath: mouse), "install xdotool")
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend), letters = Letters()
        reconciler.mount(LettersView(letters: letters))
        defer { reconciler.unmount() }
        @MainActor func run(_ arguments: String) async {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: mouse)
            process.arguments = arguments.split(separator: " ").map(String.init)
            try? process.run()
            var rounds = 20
            while rounds > 0 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
                if !process.isRunning { rounds -= 1 }
            }
        }
        @MainActor func drag(_ x1: Int, _ y1: Int, _ x2: Int, _ y2: Int) async {
            let before = (letters.cells + letters.rows).map(\.id)
            // On a busy computer the button can be up again before GTK has begun the drag, and nothing comes of it.
            for _ in 0..<4 where (letters.cells + letters.rows).map(\.id) == before { await dragOnce(x1, y1, x2, y2) }
        }
        @MainActor func dragOnce(_ x1: Int, _ y1: Int, _ x2: Int, _ y2: Int) async {
            await run("""
                mousemove \(x1) \(y1) mousedown 1 sleep 0.05 mousemove \((x1 * 2 + x2) / 3) \((y1 * 2 + y2) / 3) sleep 0.1 \
                mousemove \((x1 + x2 * 2) / 3) \((y1 + y2 * 2) / 3) sleep 0.1 mousemove \(x2) \(y2) sleep 0.1 \
                mousemove \(x2 + 1) \(y2) sleep 0.1 mousemove \(x2) \(y2) sleep 0.15 mouseup 1
                """)
        }
        await backend.withLiveTestWindow(width: 300, height: 200) {
            await drag(60, 180, 180, 180)
            #expect(letters.cells.map(\.id).joined() == "2314")
            await drag(240, 180, 120, 180)
            #expect(letters.cells.map(\.id).joined() == "2431")
            await drag(6, 6, 6, 94)
            #expect(letters.rows.map(\.id).joined() == "bca")
            await run("mousemove 40 20 click 1")
            #expect(letters.selection == "b")
        }
    }
}
#endif
