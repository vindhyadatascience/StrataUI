import Testing
@testable import TepCore

@Suite("Tabs in the title bar") @MainActor
struct WindowTabsTests {
    @Test("The strip has the app's tabs, and what happens in it reaches the app")
    func wishes() throws {
        final class Log { var lines: [String] = [] }
        struct Documents: View {
            let log: Log
            @State var ids = ["a", "b", "c"]
            @State var selected = "b"
            var body: some View {
                Text("Shows \(selected)").windowTabs(
                    ids.map { WindowTab(id: $0, title: $0.uppercased(), isClosable: $0 != "a") }, selection: $selected,
                    add: { ids.append("d") }, close: { id in ids.removeAll { $0 == id } }, move: { log.lines.append("\($0) \($1)") }
                )
            }
        }
        let backend = MockBackend(autoFlush: true), log = Log()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Documents(log: log))
        let strip = try #require(backend.findWidgets { $0.descriptor.properties.windowTabs != nil }.first).handle
        func shown() -> WindowTabsDescriptor { backend.widgets[strip]!.descriptor.properties.windowTabs! }
        func wish(_ words: String) { backend.enterText(strip, text: words); reconciler.flushIfNeeded() }
        let keys = shown().tabs.map(\.key)
        #expect(Set(keys).count == 3 && shown().selected == keys[1])
        #expect(shown().tabs.map(\.title) == ["A", "B", "C"] && shown().tabs.map(\.isClosable) == [false, true, true])

        wish("select \(keys[2])")
        #expect(shown().selected == keys[2] && backend.widgets.values.contains { $0.descriptor.properties.text == "Shows c" })
        wish("close \(keys[0])")
        #expect(shown().tabs.count == 3, "a tab that can't be closed stays")
        wish("close \(keys[1])")
        #expect(shown().tabs.map(\.key) == [keys[0], keys[2]])
        wish("select \(keys[1])")
        #expect(shown().selected == keys[2], "a tab that is gone can't be chosen")
        wish("move \(keys[0]) 1")
        wish("move \(keys[0]) 2")
        #expect(log.lines == ["a 1"])
        backend.tap(strip)
        reconciler.flushIfNeeded()
        #expect(shown().tabs.map(\.title) == ["A", "C", "D"])
    }
}
