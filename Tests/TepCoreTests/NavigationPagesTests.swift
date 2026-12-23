import Foundation
@testable import TepCore
import Testing

@Suite("Navigation pages")
@MainActor
struct NavigationPagesTests {
    private final class Log { var events: [String] = [] }

    private struct Root: View {
        let log: Log
        @State private var count = 0
        var body: some View {
            VStack {
                Text("Count \(count)")
                Button("Add") { count += 1 }
                NavigationLink("Open", value: 1)
            }
            .onAppear { log.events.append("root appears") }
            .onDisappear { log.events.append("root disappears") }
            .navigationDestination(for: Int.self) { Page(level: $0, log: log) }
        }
    }

    private struct Page: View {
        let level: Int
        let log: Log
        @State private var count = 0
        var body: some View {
            VStack {
                Text("Page \(level) count \(count)")
                Button("Add on \(level)") { count += 1 }
                NavigationLink("Deeper from \(level)", value: level + 1)
            }
            .onDisappear { log.events.append("page \(level) disappears") }
        }
    }

    /// The titles and texts on screen: covered pages are mounted but not among them.
    private func shown(_ backend: MockBackend) -> [String] {
        func texts(_ handle: WidgetHandle) -> [String] {
            guard let record = backend.widgets[handle] else { return [] }
            let own = [record.descriptor.properties.text, record.descriptor.properties.title].compactMap { $0 }
            return own + record.children.flatMap(texts)
        }
        return backend.rootHandle.map(texts) ?? []
    }

    private func press(_ title: String, _ backend: MockBackend) throws {
        backend.tap(try #require(backend.widgets.values.first { $0.descriptor.properties.title == title }).handle)
    }

    private func goBack(_ backend: MockBackend) throws {
        backend.tap(try #require(backend.widgets.values.first {
            $0.descriptor.kind == .navigationStack && $0.descriptor.properties.canGoBack == true
        }).handle)
    }

    @Test("Pages under the top one keep their state and disappear and appear")
    func pagesKeepTheirState() throws {
        let log = Log()
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(NavigationStack { Root(log: log) })
        try press("Add", backend)
        try press("Open", backend)
        #expect(shown(backend).contains("Page 1 count 0") && !shown(backend).contains("Count 1"))
        #expect(log.events == ["root appears", "root disappears"])

        try press("Add on 1", backend)
        try press("Deeper from 1", backend)
        #expect(shown(backend).contains("Page 2 count 0") && !shown(backend).contains("Page 1 count 1"))
        try goBack(backend)
        #expect(shown(backend).contains("Page 1 count 1"))
        #expect(!backend.widgets.values.contains { $0.descriptor.properties.text == "Page 2 count 0" })
        try goBack(backend)
        #expect(shown(backend).contains("Count 1"))
        #expect(log.events == ["root appears", "root disappears", "page 1 disappears", "page 2 disappears", "root appears", "page 1 disappears"])
        reconciler.unmount()
        #expect(backend.widgets.isEmpty)
    }

    private struct Split: View {
        let log: Log
        @State private var selection: String? = "A"
        var body: some View {
            NavigationSplitView {
                List(selection: $selection) {
                    ForEach(["A", "B"], id: \.self) { NavigationLink($0, value: $0) }
                }
            } detail: {
                VStack {
                    Text("Detail \(selection ?? "none")")
                    Root(log: log)
                }
            }
        }
    }

    @Test("A split view's detail column pushes links, and a new selection starts it over")
    func detailColumnPushes() throws {
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Split(log: Log()))
        defer { reconciler.unmount() }
        #expect(!backend.widgets.values.contains { $0.descriptor.kind == .navigationStack })
        try press("Add", backend)
        try press("Open", backend)
        #expect(shown(backend).contains("Page 1 count 0") && !shown(backend).contains("Detail A"))
        #expect(shown(backend).contains("A") && shown(backend).contains("B")) // the sidebar stays
        try goBack(backend)
        #expect(shown(backend).contains("Detail A") && shown(backend).contains("Count 1"))
        #expect(!backend.widgets.values.contains { $0.descriptor.kind == .navigationStack })

        try press("Open", backend)
        try press("B", backend)
        #expect(shown(backend).contains("Detail B") && !shown(backend).contains("Page 1 count 0"))
    }

    @Observable @MainActor
    fileprivate final class Model {
        var owner = "o1"
        var push: (@MainActor () -> Void)?
    }

    /// Its pages show what the owner of the stack has, and what the root has.
    private struct Owner: View {
        let model: Model
        let log: Log
        var body: some View {
            let owner = model.owner
            NavigationStack {
                Inner(owner: owner, model: model, log: log)
            }
        }
    }

    private struct Inner: View {
        let owner: String
        let model: Model
        let log: Log
        @State private var count = 0
        var body: some View {
            VStack {
                NavigationLink("By value", value: 1)
                NavigationLink("Inline") { Text("inline \(owner) \(count)") }
            }
            .onAppear { log.events.append("appears"); model.push = { count += 1 } }
            .onDisappear { log.events.append("disappears") }
            .task { log.events.append("task") }
            .navigationDestination(for: Int.self) { _ in Text("value \(owner) \(count)") }
        }
    }

    @Test("The page on top follows the views under it", arguments: [("By value", "value"), ("Inline", "inline")])
    func pagesFollow(link: String, kind: String) async throws {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        let model = Model(), log = Log()
        reconciler.mount(Owner(model: model, log: log))
        func settle() async {
            for _ in 0..<5 { await Task.yield(); reconciler.flushIfNeeded() }
        }
        await settle()
        #expect(log.events == ["appears", "task"])
        try press(link, backend)
        #expect(shown(backend).contains("\(kind) o1 0"), "\(shown(backend))")
        model.owner = "o2"
        await settle()
        #expect(shown(backend).contains("\(kind) o2 0"), "\(shown(backend))")
        model.push?() // the state of the covered root
        await settle()
        #expect(shown(backend).contains("\(kind) o2 1"), "\(shown(backend))")
        // The root stays covered: it neither appears nor starts its task until it is back.
        #expect(log.events == ["appears", "task", "disappears"], "\(log.events)")
        try goBack(backend)
        await settle()
        #expect(log.events == ["appears", "task", "disappears", "appears", "task"], "\(log.events)")
        withExtendedLifetime(reconciler) {}
    }
}
