#if os(Linux) && canImport(CGTK4Adwaita)
import CGTK4Adwaita
import Foundation
import Testing
@testable import TepCore
@testable import TepGTK

private struct SearchView: View {
    @State var text = ""
    @State var isPresented = false

    var body: some View {
        VStack {
            Button("First") {}
            Text(verbatim: "presented \(isPresented)")
            Button("Search") { isPresented = true }
            Button("End") { isPresented = false }
            Text(verbatim: "found").searchable(text: $text, isPresented: $isPresented)
        }
    }
}

extension GTK4LiveBackendTests {
    @MainActor
    private func settle(_ reconciler: Reconciler) async {
        for _ in 0..<20 {
            GTK4MainQueueBridge.iteratePendingMainLoopEvents()
            reconciler.flushIfNeeded()
            try? await Task.sleep(for: .milliseconds(17))
        }
    }

    @Test("GTK4: colors are multiplied, brightness becomes opacity, and a gradient is a background")
    func colorLayers() async {
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        let magenta = Color(red: 1, green: 0, blue: 1), yellow = Color(red: 1, green: 1, blue: 0)
        reconciler.mount(VStack(spacing: 0) {
            magenta.frame(width: 100, height: 50).colorMultiply(yellow)
            Color.clear.frame(width: 100, height: 50).background(magenta).colorMultiply(yellow)
            Color(red: 0, green: 0, blue: 1).frame(width: 100, height: 50)
                .overlay { Color.white.luminanceToAlpha() }
            Color(red: 0, green: 0, blue: 1).frame(width: 100, height: 50)
                .overlay { Color.black.luminanceToAlpha() }
            Color.clear.frame(width: 100, height: 50)
                .background(LinearGradient(colors: [Color(red: 1, green: 0, blue: 0), Color(red: 0, green: 0, blue: 1)], startPoint: .leading, endPoint: .trailing))
        })
        defer { reconciler.unmount() }
        await backend.withLiveTestWindow(width: 100, height: 250) {
            await settle(reconciler)
            guard let root = backend.currentRoot else { return }
            @MainActor func color(_ row: Double, x: Double = 0.5) -> Int { backend.liveColor(of: root, x: x, y: (row + 0.5) / 5) ?? -1 }
            #expect(color(0) == 0xFF0000)
            #expect(color(1) == 0xFF0000)
            #expect(color(2) == 0x000000) // opaque, without a color
            #expect(color(3) == 0x0000FF) // clear
            #expect(color(4, x: 0.05) >> 16 > 0xE0 && color(4, x: 0.95) & 0xFF > 0xE0, "\(color(4, x: 0.05)) \(color(4, x: 0.95))")
        }
    }

    @Test("GTK4: the app shows a search and ends it")
    func presentedSearch() async throws {
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(SearchView())
        defer { reconciler.unmount() }
        await backend.withLiveTestWindow(width: 300, height: 400) {
            await settle(reconciler)
            @MainActor func button(_ title: String) -> WidgetHandle? { backend.liveWidgets.first { $0.value.properties.title == title }?.key }
            guard let bar = backend.liveWidgets.first(where: { $0.value.kind == .searchBar })?.key,
                  let search = button("Search"), let end = button("End") else { Issue.record("not shown"); return }
            #expect(!backend.liveHasFocus(bar))
            backend.emitNativeClick(for: search)
            await settle(reconciler)
            #expect(backend.liveHasFocus(bar))
            backend.emitNativeClick(for: end)
            await settle(reconciler)
            #expect(!backend.liveHasFocus(bar))
            #expect(backend.liveWidgets.contains { $0.value.properties.text == "presented false" })
        }
    }
}
#endif
