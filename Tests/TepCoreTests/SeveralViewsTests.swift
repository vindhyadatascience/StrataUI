import Testing
@testable import TepCore

@Suite("Several views where one goes") @MainActor
struct SeveralViewsTests {
    private struct Two: View {
        var body: some View { Text(verbatim: "a"); Text(verbatim: "b") }
    }

    @Observable @MainActor
    final class Model {
        var showsMore = false
    }

    private struct Root: View {
        let model: Model
        var body: some View {
            Text(verbatim: "a")
            if model.showsMore { Text(verbatim: "b") }
        }
    }

    private func tree(_ handle: WidgetHandle?, in backend: MockBackend) -> String {
        guard let handle, let widget = backend.widgets[handle] else { return "?" }
        if widget.descriptor.kind == .text { return widget.descriptor.properties.text ?? "" }
        return "\(widget.descriptor.kind)(\(widget.children.map { tree($0, in: backend) }.joined(separator: " ")))"
    }

    private func tree(of view: some View) -> String {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(view)
        defer { reconciler.unmount() }
        return tree(backend.rootHandle, in: backend)
    }

    @Test("They are stacked in presentations, columns, pages and tabs")
    func containers() {
        let base = Text(verbatim: "base")
        #expect(tree(of: base.sheet(isPresented: .constant(true)) { Two() }) == "sheet(base vStack(a b))")
        #expect(tree(of: base.popover(isPresented: .constant(true)) { Two() }) == "popover(base vStack(a b))")
        #expect(tree(of: Two().inspector(isPresented: .constant(true)) { Two() }) == "inspector(vStack(a b) vStack(a b))")
        #expect(tree(of: NavigationSplitView { Two() } detail: { Two() }) == "navigationSplitView(vStack(a b) vStack(a b))")
        #expect(tree(of: NavigationStack { Two() }) == "navigationStack(vStack(a b))")
        #expect(tree(of: TabView { Two().tabItem { Text(verbatim: "T") } }) == "tabView(vStack(a b))")
        #expect(tree(of: Two().sheet(isPresented: .constant(true)) { base }) == "vStack(sheet(a base) b)")
    }

    @Test("One view is not put in a stack")
    func one() {
        #expect(tree(of: Text(verbatim: "a")) == "a")
        #expect(tree(of: NavigationStack { Text(verbatim: "a") }) == "navigationStack(a)")
    }

    @Test("The stack comes and goes with the views, which stay")
    func changes() {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        let model = Model()
        reconciler.mount(Root(model: model))
        let first = backend.rootHandle
        #expect(tree(first, in: backend) == "a")
        model.showsMore = true
        reconciler.flushIfNeeded()
        #expect(tree(backend.rootHandle, in: backend) == "vStack(a b)")
        #expect(backend.rootHandle.flatMap { backend.widgets[$0]?.children.first } == first)
        model.showsMore = false
        reconciler.flushIfNeeded()
        #expect(backend.rootHandle == first && backend.widgets.count == 1)
        model.showsMore = true
        reconciler.flushIfNeeded()
        reconciler.unmount()
        #expect(backend.widgets.isEmpty)
    }
}
