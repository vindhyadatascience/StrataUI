import Testing
@testable import TepCore

@Suite("Back buttons, column headers, background styles and container shapes") @MainActor
struct BarTableAndShapeModifierTests {
    private struct Item: Identifiable { let id: Int }

    private func widgets(of view: some View) -> [WidgetDescriptor] {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(view)
        defer { reconciler.unmount() }
        return backend.widgets.values.map(\.descriptor)
    }

    @Test("A page can hide its Back button")
    func backButton() {
        let page = widgets(of: Text(verbatim: "page").navigationBarBackButtonHidden())
        #expect(page.contains { $0.properties.hidesBackButton == true })
        let shown = widgets(of: Text(verbatim: "page").navigationBarBackButtonHidden(false))
        #expect(shown.contains { $0.properties.hidesBackButton == false })
    }

    @Test("A table can hide its headers and keeps its columns")
    func headers() {
        func table(_ visibility: Visibility) -> WidgetProperties? {
            widgets(of: VStack {
                Table([Item(id: 1)]) { TableColumn("Number") { (item: Item) in Text(verbatim: "\(item.id)") } }
            }.tableColumnHeaders(visibility)).first { $0.kind == .table }?.properties
        }
        #expect(table(.hidden)?.hidesColumnHeaders == true && table(.hidden)?.columnTitles == ["Number"])
        #expect(table(.visible)?.hidesColumnHeaders == nil)
    }

    @Test("Rows alternate as the style or the modifier says, in lists and tables")
    func alternatingRows() {
        func alternates(_ view: some View) -> [Bool?] {
            widgets(of: view).filter { $0.kind == .list || $0.kind == .table }.map(\.properties.alternatesRows)
        }
        let table = Table([Item(id: 1)]) { TableColumn("Number") { (item: Item) in Text(verbatim: "\(item.id)") } }
        let list = List { Text(verbatim: "a") }
        #expect(alternates(VStack { table; list }) == [nil, nil])
        #expect(alternates(VStack { table; list }.alternatingRowBackgrounds()) == [true, true])
        #expect(alternates(table.tableStyle(.bordered(alternatesRowBackgrounds: true))) == [true])
        #expect(alternates(table.alternatingRowBackgrounds(.disabled).tableStyle(.inset(alternatesRowBackgrounds: true))) == [false])
        #expect(alternates(list.listStyle(.inset(alternatesRowBackgrounds: true))) == [true])
        #expect(widgets(of: table.tableStyle(.bordered)).first { $0.kind == .table }?.properties.isBordered == true)
    }

    @Test("A background style is what .background means inside")
    func backgroundStyle() {
        let views = VStack {
            Text(verbatim: "a").background(.background)
            Rectangle().fill(.background)
            Text(verbatim: "b").background(TepCore.Color.blue)
        }
        let styled = widgets(of: views.backgroundStyle(TepCore.Color.red))
        #expect(styled.first { $0.properties.text == "a" }?.properties.backgroundColor?.semantic == .red)
        #expect(styled.first { $0.kind == .shape }?.properties.color?.semantic == .red)
        #expect(styled.first { $0.properties.text == "b" }?.properties.backgroundColor?.semantic == .blue)
        #expect(widgets(of: views).first { $0.properties.text == "a" }?.properties.backgroundColor?.semantic == .background)
    }

    @Test("A container-relative shape has the shape of its container")
    func containerShape() {
        func shape(_ view: some View) -> WidgetProperties? { widgets(of: view).first { $0.kind == .shape }?.properties }
        let rounded = RoundedRectangle(cornerRadius: 20)
        #expect(shape(ContainerRelativeShape().containerShape(rounded))?.cornerRadius == 20)
        var environment = EnvironmentValues()
        environment.containerShape = _ContainerShape(kind: "roundedRectangle", cornerRadius: 20)
        let inset = ContainerRelativeShape().inset(by: 6)
        #expect(inset.isDrawn(in: nil) && inset.resolved(in: environment).cornerRadius == 14)
        #expect(inset.path(in: CGRect(x: 0, y: 0, width: 100, height: 60), environment: environment).boundingRect == CGRect(x: 6, y: 6, width: 88, height: 48))
        #expect(shape(ContainerRelativeShape().fill(TepCore.Color.red).containerShape(Capsule()))?.shapeKind == "capsule")
        #expect(shape(ContainerRelativeShape())?.cornerRadius == 12)
    }
}
