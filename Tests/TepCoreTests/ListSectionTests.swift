import Testing
@testable import TepCore

@MainActor
@Suite("Margins and headers of sections in lists")
struct ListSectionTests {
    private func shown(_ view: some View) -> MockBackend {
        let backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
        reconciler.mount(view)
        return backend
    }

    private func sections(_ backend: MockBackend) -> [MockBackend.WidgetRecord] {
        let parent = backend.findFirst(kind: .list) ?? backend.findFirst(kind: .form)
        return (parent?.children ?? []).compactMap { backend.widgets[$0] }.filter { $0.descriptor.kind == .section }
    }

    @Test("Margins are those of the sections they are set for")
    func margins() {
        let backend = shown(List {
            Section("one") { Text("1") }
            Section("two") { Text("2") }.listSectionMargins(.horizontal, 40).listSectionMargins(.all, 10)
            Group { Section("three") { Text("3") } }.listSectionMargins(.top, 5)
            Section("four") { Text("4") }.listSectionMargins(.all, nil)
        }.listSectionMargins(.all, 99))
        #expect(sections(backend).map(\.descriptor.properties.padding) == [
            nil, EdgeInsets(top: 10, leading: 40, bottom: 10, trailing: 40), EdgeInsets(top: 5), nil,
        ])
        #expect(backend.findWidgets { $0.descriptor.kind == .text }.allSatisfy { $0.descriptor.properties.padding == nil })
        let stack = shown(VStack { Section("one") { Text("1") }.listSectionMargins(.all, 40) })
        #expect(stack.widgets.values.allSatisfy { $0.descriptor.properties.padding == nil })
    }

    @Test("Sections tell what stands for them in the index, which a list can hide")
    func index() {
        func list(_ visibility: Visibility) -> MockBackend {
            shown(List {
                Section("a") { Text("1") }.sectionIndexLabel("A")
                Section("b") { Text("2") }.sectionIndexLabel(Text("B"))
                Section("c") { Text("3") }
            }.listSectionIndexVisibility(visibility))
        }
        #expect(sections(list(.automatic)).map(\.descriptor.properties.sectionIndexLabel) == ["A", "B", nil])
        #expect(list(.visible).findFirst(kind: .list)?.descriptor.properties.hidesSectionIndex == nil)
        #expect(list(.hidden).findFirst(kind: .list)?.descriptor.properties.hidesSectionIndex == true)
    }

    @Test("Headers get the least height of the environment, and titles too")
    func headerHeight() throws {
        func headers(_ height: CGFloat?) -> [FrameConstraints?] {
            let backend = shown(List {
                Section("title") { Text("1") }
                Section { Text("2") } header: { HStack { Text("view"); Image(systemName: "star") } }
                Section { Text("3") }
            }.environment(\.defaultMinListHeaderHeight, height))
            return sections(backend).map { section in
                guard section.descriptor.properties.sectionHasHeaderView == true else { return nil }
                return section.children.first.flatMap { backend.widgets[$0]?.descriptor.properties.frame }
            }
        }
        #expect(headers(nil).allSatisfy { $0?.minHeight == nil })
        let framed = headers(80)
        #expect(framed.map { $0?.minHeight } == [80, 80, nil])
        #expect(framed.compactMap { $0?.alignment } == [.bottomLeading, .bottomLeading], "\(framed)")
    }
}
