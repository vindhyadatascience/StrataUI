import Foundation
import Testing
@testable import TepCore

@Suite("Sections in stacks and grids")
@MainActor
struct StackSectionTests {
    private func mounted(_ view: some TepCore.View) -> (MockBackend, Reconciler) {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(view)
        return (backend, reconciler)
    }

    private func texts(in widget: MockBackend.WidgetRecord, _ backend: MockBackend) -> [String] {
        (widget.descriptor.properties.text.map { [$0] } ?? []) + widget.children.flatMap { backend.widgets[$0].map { texts(in: $0, backend) } ?? [] }
    }

    @Test("Their header, rows and footer are views like the others")
    func areFlat() throws {
        let (backend, reconciler) = mounted(TepCore.VStack {
            TepCore.Text("Top")
            TepCore.Section { TepCore.Text("a"); TepCore.Text("b") } header: { TepCore.Text("H") } footer: { TepCore.Text("F") }
            TepCore.Section("Title") { TepCore.Text("c") }
        })
        defer { reconciler.unmount() }
        let stack = try #require(backend.findWidgets { $0.descriptor.kind == .vStack }.first)
        #expect(stack.children.compactMap { backend.widgets[$0]?.descriptor.properties.text } == ["Top", "H", "a", "b", "F", "Title", "c"])
        #expect(backend.findWidgets { $0.descriptor.kind == .section }.isEmpty)
    }

    @Test("In lists and forms they stay what they are, also below a stack")
    func listsKeepThem() {
        let (backend, reconciler) = mounted(TepCore.VStack { TepCore.List { TepCore.Section("S") { TepCore.Text("a") } } })
        defer { reconciler.unmount() }
        #expect(backend.findWidgets { $0.descriptor.kind == .section }.count == 1)
    }

    @Test("Pinned views say so, and the rows between them are still built lazily")
    func pinned() throws {
        let backend = MockBackend(autoFlush: true)
        backend.buildsRowsLazily = true
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(TepCore.ScrollView {
            TepCore.LazyVStack(alignment: .leading, spacing: 4, pinnedViews: [.sectionHeaders]) {
                TepCore.Section { TepCore.ForEach(0..<100) { TepCore.Text("\($0)") } } header: { TepCore.Text("H") } footer: { TepCore.Text("F") }
            }
        })
        defer { reconciler.unmount() }
        let section = try #require(backend.findWidgets { $0.descriptor.properties.sectionPart == .section }.first)
        #expect(section.descriptor.kind == .vStack && section.descriptor.properties.spacing == 4)
        #expect(section.descriptor.properties.horizontalAlignment == .leading)
        #expect(section.children.map { backend.widgets[$0]?.descriptor.properties.sectionPart } == [.pinnedHeader, nil, .footer])
        #expect(texts(in: section, backend).count == 42, "40 rows, the header and the footer")
    }

    @Test("A grid has a line for each section, with a grid like it for the rows")
    func grids() throws {
        struct Grid: TepCore.View {
            @TepCore.State var isOpen = true
            var body: some TepCore.View {
                TepCore.LazyVGrid(columns: [TepCore.GridItem(), TepCore.GridItem()], spacing: 5, pinnedViews: .sectionFooters) {
                    TepCore.Section(isExpanded: $isOpen) { TepCore.Text("a"); TepCore.Text("b"); TepCore.Text("c") } header: {
                        TepCore.Button("Fold") { isOpen.toggle() }
                    }
                }
            }
        }
        let (backend, reconciler) = mounted(Grid())
        defer { reconciler.unmount() }
        let grids = backend.findWidgets { $0.descriptor.kind == .lazyVGrid }
        #expect(grids.count == 2 && Set(grids.map(\.descriptor.properties.gridColumnCount)) == [2])
        let inner = try #require(grids.first { $0.children.count == 3 })
        backend.tap(try #require(backend.findWidgets { $0.descriptor.kind == .button }.first).handle)
        #expect(backend.widgets[inner.handle]?.children.isEmpty != false, "folded")
    }
}
