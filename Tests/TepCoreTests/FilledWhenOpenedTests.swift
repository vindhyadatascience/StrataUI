import Testing
@testable import TepCore

@Suite("Menus and swipe actions are filled when they open")
@MainActor
struct FilledWhenOpenedTests {
    private func mount(_ view: some View, waits: Bool = true) -> (MockBackend, Reconciler) {
        let backend = MockBackend(autoFlush: true)
        backend.fillsWhenOpened = waits
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(view)
        return (backend, reconciler)
    }

    private struct Rows: View {
        @State private var picked = "none"
        @State private var title = "Pick"

        var body: some View {
            VStack {
                Text(verbatim: "picked \(picked)")
                Button("Rename") { title = "Take" }
                ForEach(0..<3, id: \.self) { row in
                    Text(verbatim: "row \(row)")
                        .swipeActions { Button("Delete \(row)") { picked = "delete \(row)" } }
                        .contextMenu { Button("\(title) \(row)") { picked = "\(title) \(row)" } }
                }
            }
        }
    }

    private func titles(_ backend: MockBackend) -> [String] {
        backend.findWidgets { $0.descriptor.kind == .button }.compactMap(\.descriptor.properties.title).sorted()
    }

    @Test("Their content is made for the row that is opened, stays, and follows the app")
    func opening() throws {
        let (backend, reconciler) = mount(Rows())
        #expect(titles(backend) == ["Rename"])
        let menus = backend.findWidgets { $0.descriptor.kind == .contextMenu }.sorted { $0.handle.rawValue < $1.handle.rawValue }
        #expect(menus.count == 3 && menus.allSatisfy { $0.descriptor.properties.fillsWhenOpened == true && $0.children.count == 1 })

        backend.setToggle(menus[1].handle, isOn: true)
        #expect(titles(backend) == ["Pick 1", "Rename"], "it is there as soon as the host has told")
        let menu = try #require(backend.widgets[menus[1].handle])
        #expect(menu.descriptor.properties.fillsWhenOpened == nil && menu.children.count == 2)
        let swipe = try #require(backend.widgets[menus[1].children[0]])
        #expect(swipe.descriptor.kind == .swipeActions && swipe.children == backend.widgets[swipe.handle]?.children, "the row was made again")

        let rename = try #require(backend.findWidgets { $0.descriptor.properties.title == "Rename" }.first)
        backend.tap(rename.handle)
        reconciler.flushIfNeeded()
        #expect(titles(backend) == ["Rename", "Take 1"])
        let take = try #require(backend.findWidgets { $0.descriptor.properties.title == "Take 1" }.first)
        backend.tap(take.handle)
        reconciler.flushIfNeeded()
        #expect(backend.findWidgets { $0.descriptor.properties.text == "picked Take 1" }.count == 1)

        backend.setToggle(swipe.handle, isOn: true)
        #expect(titles(backend) == ["Delete 1", "Rename", "Take 1"])
        reconciler.unmount()
    }

    @Test("Without anything in it there is no menu, and other hosts get all at once")
    func others() {
        let isShown = false
        let (backend, reconciler) = mount(VStack {
            Text(verbatim: "a").contextMenu { if isShown { Button("x") {} } }
            Text(verbatim: "b").contextMenu { EmptyView(); ForEach([Int](), id: \.self) { Text(verbatim: "\($0)") } }
        })
        #expect(backend.findWidgets { $0.descriptor.properties.fillsWhenOpened == true }.isEmpty)
        reconciler.unmount()

        let (atOnce, other) = mount(Rows(), waits: false)
        #expect(titles(atOnce) == ["Delete 0", "Delete 1", "Delete 2", "Pick 0", "Pick 1", "Pick 2", "Rename"])
        #expect(atOnce.findWidgets { $0.descriptor.properties.fillsWhenOpened != nil }.isEmpty)
        other.unmount()
    }
}
