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

private struct Card: Codable, Identifiable, Transferable {
    var id: Int
    static var transferRepresentation: some TransferRepresentation { CodableRepresentation(contentType: .json) }
}

@MainActor
private final class Table {
    var got: [Int] = []
    var refused = 0
    var drags: [String] = []
    var drops: [String] = []
}

private struct CardsView: View {
    let table: Table

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                ForEach(1..<4) { Text("\($0)").frame(width: 60, height: 40).draggable(containerItemID: $0) }
            }
            .dragContainer(for: Card.self) { (ids: [Int]) in ids.filter { $0 != 2 }.map { Card(id: $0) } }
            .dragContainerSelection([1, 3])
            .onDragSessionUpdated { table.drags.append("\($0.phase)") }
            Color.blue.frame(width: 180, height: 60)
                .dropDestination(for: Card.self) { items, _ in table.got = items.map(\.id) }
                .onDropSessionUpdated { table.drops.append("\($0.phase)") }
            Color.red.frame(width: 180, height: 60)
                .dropDestination(for: Card.self) { _, _ in table.refused += 1 }
                .dropConfiguration { _ in DropConfiguration(operation: .forbidden) }
        }
    }
}

extension GTK4LiveBackendTests {
    @Test("Several items of a type of the app's are dragged with the mouse, and sessions tell of it")
    func liveDragSessions() async throws {
        let mouse = "/usr/bin/xdotool"
        try #require(FileManager.default.isExecutableFile(atPath: mouse), "install xdotool")
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend), table = Table()
        reconciler.mount(CardsView(table: table))
        defer { reconciler.unmount() }
        @MainActor func drag(_ x1: Int, _ y1: Int, _ x2: Int, _ y2: Int) async {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: mouse)
            process.arguments = """
                mousemove \(x1) \(y1) mousedown 1 sleep 0.05 mousemove \((x1 * 2 + x2) / 3) \((y1 * 2 + y2) / 3) sleep 0.1 \
                mousemove \((x1 + x2 * 2) / 3) \((y1 + y2 * 2) / 3) sleep 0.1 mousemove \(x2) \(y2) sleep 0.1 \
                mousemove \(x2 + 1) \(y2) sleep 0.1 mousemove \(x2) \(y2) sleep 0.15 mouseup 1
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
        await backend.withLiveTestWindow(width: 180, height: 160) {
            // On a busy computer the button can be up again before GTK has begun the drag.
            for _ in 0..<4 where table.got.isEmpty {
                table.drags = []
                table.drops = []
                await drag(20, 20, 90, 60)
            }
            #expect(table.got == [1, 3])
            #expect(table.drags.first == "initial")
            #expect(table.drags.last == "dataTransferCompleted")
            #expect(table.drops.first == "entering", "\(table.drops) \(table.drags)")
            #expect(table.drops.filter { $0 == "entering" }.count == 1, "the mouse alone is no drag: \(table.drops)")
            #expect(table.drops.contains("active"))
            #expect(table.drops.last == "dataTransferCompleted")

            table.drags = []
            await drag(90, 20, 90, 60)
            #expect(table.drags.isEmpty)

            for _ in 0..<4 where table.drags.isEmpty { await drag(20, 20, 90, 130) }
            #expect(table.refused == 0)
            #expect(table.drags.last?.hasPrefix("ended") == true)
            #expect(table.drags.last?.contains("cancel") == true)
        }
    }
}
#endif
