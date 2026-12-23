import Testing
@testable import TepCore

@Suite("Views behind the rows of a list") @MainActor
struct RowBackgroundTests {
    private func rows(_ content: some View) throws -> [WidgetProperties] {
        let backend = MockBackend()
        Reconciler(backend: backend).mount(List { content })
        return backend.findWidgets { $0.descriptor.kind == .zStack && $0.descriptor.properties.stackSizedBy == "last" }
            .sorted { $0.handle.rawValue < $1.handle.rawValue }.map(\.descriptor.properties)
    }

    @Test("Each row gets the background, and keeps its insets and separators")
    func wrapsEachRow() throws {
        let gradient = LinearGradient(colors: [.red, .blue], startPoint: .leading, endPoint: .trailing)
        #expect(try rows(ForEach(0..<3, id: \.self) { Text(verbatim: "\($0)") }.listRowBackground(gradient)).count == 3)
        #expect(try rows(Group { Text(verbatim: "a"); if true { Text(verbatim: "b") } }.listRowBackground(Circle())).count == 2)
        let section = Section { Text(verbatim: "a") } header: { Text(verbatim: "head") } footer: { Text(verbatim: "foot") }
        #expect(try rows(section.listRowBackground(Circle())).count == 1)
        let row = try #require(rows(Text(verbatim: "a").listRowSeparator(.hidden).font(.title).listRowBackground(Circle())).first)
        #expect(row.hidesSeparatorAbove == true && row.hidesSeparatorBelow == true && row.listRowInsets == EdgeInsets())
        #expect(try rows(Text(verbatim: "a").listRowBackground(TepCore.Color.red)).isEmpty)
    }

    @Test("Badges are as prominent as the views around them ask, and a page's background fills it")
    func badgesAndPages() throws {
        let backend = MockBackend()
        Reconciler(backend: backend).mount(VStack {
            Text(verbatim: "a").badge(1).badgeProminence(.increased)
            Text(verbatim: "b").badge(2)
            Text(verbatim: "c")
        }.badgeProminence(.decreased).containerBackground(TepCore.Color.red, for: .window))
        let texts = backend.findWidgets { $0.descriptor.kind == .text }.map(\.descriptor.properties)
        #expect(Dictionary(uniqueKeysWithValues: texts.map { ($0.text, $0.badgeProminence) }) == ["a": "increased", "b": "decreased", "c": nil])
        let page = try #require(backend.findFirst(kind: .zStack)?.descriptor.properties)
        #expect(page.stackSizedBy == "last")
        #expect(backend.findFirst(kind: .shape)?.descriptor.properties.color == TepCore.Color.red.value)
    }

    @Test("lineLimit(nil) lifts the limit of a container")
    func noLineLimit() {
        struct Limit: View {
            @Environment(\.lineLimit) private var limit
            @Environment(\.allowsTightening) private var tightens
            var body: some View { Text(verbatim: "limit \(limit ?? -1) \(tightens)") }
        }
        let backend = MockBackend()
        Reconciler(backend: backend).mount(VStack {
            Text(verbatim: "limited")
            Text(verbatim: "free").lineLimit(nil)
            VStack { Text(verbatim: "inside"); Limit() }.lineLimit(nil).allowsTightening(true)
        }.lineLimit(2))
        let limits = backend.findWidgets { $0.descriptor.kind == .text }.map { ($0.descriptor.properties.text ?? "", $0.descriptor.properties.lineLimit) }
        #expect(Dictionary(uniqueKeysWithValues: limits) == ["limited": 2, "free": nil, "inside": nil, "limit -1 true": nil])
    }

    @Test("A row keeps its state when its background comes and goes")
    func keepsState() throws {
        struct Counter: View {
            @State private var count = 0
            var body: some View { Button("count \(count)") { count += 1 } }
        }
        struct Root: View {
            let isMarked: Bool
            var body: some View { List { Counter().listRowBackground(isMarked ? Circle() : nil) } }
        }
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Root(isMarked: false))
        backend.tap(try #require(backend.findFirst(kind: .button)?.handle))
        reconciler.flushIfNeeded()
        reconciler.update(Root(isMarked: true))
        reconciler.flushIfNeeded()
        #expect(backend.findFirst(kind: .button)?.descriptor.properties.title == "count 1")
        #expect(backend.findFirst(kind: .shape) != nil)
    }
}
