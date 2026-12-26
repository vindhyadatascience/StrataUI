import Testing
@testable import TepCore

@MainActor
@Suite("A split view is sent only when it changes")
struct SplitViewUpdateTests {
    private struct Root: View {
        @State private var count = 0
        @State private var width = 200.0
        var body: some View {
            NavigationSplitView {
                List { Text("row") }.navigationSplitViewColumnWidth(width)
            } content: {
                Text("content").navigationSplitViewColumnWidth(300)
            } detail: {
                Text("count \(count)")
                Button("count") { count += 1 }
                Button("widen") { width = 250 }
            }
        }
    }

    @Test("Evaluating it again sends nothing of it, and a new width comes in one update")
    func updates() throws {
        let backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
        reconciler.mount(Root())
        defer { reconciler.unmount() }
        func split() throws -> WidgetProperties { try #require(backend.findFirst(kind: .navigationSplitView)).descriptor.properties }
        func updates(after title: String) throws -> Int {
            let button = try #require(backend.findWidgets { $0.descriptor.properties.title == title }.first).handle
            let before = backend.stats.updateCount
            backend.tap(button)
            return backend.stats.updateCount - before
        }
        let first = try split()
        #expect(first.sidebarWidth == 200 && first.contentColumnWidth == 300 && first.splitColumns == "sidebar+content+detail")
        // Only the text.
        #expect(try updates(after: "count") == 1)
        #expect(try split() == first)
        // The column and the split view.
        #expect(try updates(after: "widen") == 2)
        #expect(try split().sidebarWidth == 250)
    }
}
