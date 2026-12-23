import Foundation
import Testing
@testable import TepCore

private struct Plant: Identifiable, Equatable {
    var id: Int
    var name: String
    var days: Int
    var favorite = false
}

private struct FavoritesFirst: SortComparator {
    var order: SortOrder = .forward
    func compare(_ lhs: Bool, _ rhs: Bool) -> ComparisonResult {
        if lhs == rhs { return .orderedSame }
        return lhs == (order == .forward) ? .orderedAscending : .orderedDescending
    }
}

@MainActor private final class Garden {
    var plants = [Plant(id: 1, name: "Rose", days: 30), Plant(id: 2, name: "Basil", days: 10, favorite: true), Plant(id: 3, name: "Fern", days: 20)]
    var order = [KeyPathComparator(\Plant.name)]
    var selection: Set<Int> = []
    var clicks: [String] = []
}

/// What apps use that TepUI lacked, found by compiling outside apps (strata-7i6).
@Suite("SwiftUI API that outside apps use") @MainActor
struct OutsideAppGapTests {
    private func mount(_ view: some View) -> (MockBackend, Reconciler) {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(view)
        return (backend, reconciler)
    }

    private struct GardenTable: View {
        let garden: Garden
        var body: some View {
            Table(
                selection: Binding(get: { garden.selection }, set: { garden.selection = $0 }),
                sortOrder: Binding(get: { garden.order }, set: { garden.order = $0 })
            ) {
                TableColumn("Name", value: \.name)
                TableColumn("Days", value: \.days) { Text("\($0.days)") }
                TableColumn("Favorite", value: \.favorite, comparator: FavoritesFirst()) { Text($0.favorite ? "yes" : "no") }
                TableColumn("Note") { _ in Text("-") }
            } rows: {
                Section {
                    ForEach(garden.plants.sorted(using: garden.order)) { plant in
                        TableRow(plant)
                    }
                }
                TableRow(Plant(id: 9, name: "Last", days: 0))
            }
        }
    }

    @Test("A table takes its rows from a builder and leaves sorting to the app")
    func table() throws {
        let garden = Garden()
        func shown() throws -> (names: [String], column: Int?, ascending: Bool?, click: (Double) -> Void, select: (Int) -> Void) {
            let (backend, reconciler) = mount(GardenTable(garden: garden))
            defer { withExtendedLifetime(reconciler) {} }
            let handle = try #require(backend.widgets.first { $0.value.descriptor.kind == .table }?.key)
            let table = try #require(backend.widgets[handle])
            let names = table.children.compactMap { row in
                backend.widgets[row]?.children.first.flatMap { backend.widgets[$0]?.descriptor.properties.text }
            }
            let properties = table.descriptor.properties
            return (names, properties.sortColumnIndex, properties.sortAscending,
                    { backend.setDoubleValue(handle, value: $0) }, { backend.selectOption(handle, index: $0) })
        }
        var table = try shown()
        #expect(table.names == ["Basil", "Fern", "Rose", "Last"])
        #expect(table.column == 0 && table.ascending == true)
        table.select(1)
        #expect(garden.selection == [3])

        table.click(0)
        table = try shown()
        #expect(table.names == ["Rose", "Fern", "Basil", "Last"])
        #expect(table.ascending == false)

        table.click(1)
        #expect(garden.order.map(\.keyPath) == [\Plant.days, \Plant.name], "the column before decides between equals")
        #expect(try shown().names == ["Basil", "Fern", "Rose", "Last"])

        table.click(2)
        table = try shown()
        #expect(table.names.first == "Basil")
        #expect(table.column == 2)

        let before = garden.order
        table.click(3)
        #expect(garden.order == before, "no value to sort by")
    }

    private struct Twice: PrimitiveButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            HStack {
                configuration.label
                Button("Both") {
                    configuration.trigger()
                    configuration.trigger()
                }
            }
        }
    }

    private struct Framed: PrimitiveButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            Button(configuration).buttonStyle(.bordered)
        }
    }

    private struct Mixed: View {
        let garden: Garden
        var plain: some PrimitiveButtonStyle { .plain }
        var body: some View {
            VStack {
                Button("Water") { garden.clicks.append("water") }.buttonStyle(Twice())
                Button("Delete", role: .destructive) { garden.clicks.append("delete") }.buttonStyle(Framed())
                Button("Plain") {}.buttonStyle(plain)
                Button("Off") { garden.clicks.append("off") }.buttonStyle(Framed()).disabled(true)
            }
        }
    }

    @Test("A primitive button style makes the button and decides when its action runs")
    func primitiveButtonStyle() throws {
        let garden = Garden()
        let (backend, reconciler) = mount(Mixed(garden: garden))
        defer { reconciler.unmount() }
        func button(_ title: String) throws -> (WidgetHandle, WidgetProperties) {
            let found = try #require(backend.widgets.first { $0.value.descriptor.kind == .button && $0.value.descriptor.properties.title == title })
            return (found.key, found.value.descriptor.properties)
        }
        backend.tap(try button("Both").0)
        #expect(garden.clicks == ["water", "water"])
        let delete = try button("Delete")
        #expect(delete.1.buttonStyleName == "bordered")
        #expect(delete.1.buttonRole == ButtonRole.destructive.rawValue)
        backend.tap(delete.0)
        #expect(garden.clicks.last == "delete")
        #expect(try button("Plain").1.buttonStyleName == "plain")
        backend.tap(try button("Off").0)
        #expect(garden.clicks.last == "delete")
    }

    private enum Place: String { case home, search, more }

    private struct Tabs: View {
        let shown: Binding<Place>
        var showsMore = true
        var body: some View {
            TabView(selection: shown) {
                Tab("Home", systemImage: "house", value: .home) { Text("At home") }
                    .customizationID("home")
                Tab(value: .search, role: .search) { Text("Searching") }
                if showsMore {
                    Text("More of it").tabItem { Text("More") }.tag(Place.more)
                }
            }
        }
    }

    @Test("A tab's value takes its type from the selection")
    func tabs() throws {
        var place = Place.search
        let (backend, reconciler) = mount(Tabs(shown: Binding(get: { place }, set: { place = $0 })))
        defer { reconciler.unmount() }
        let tabs = try #require(backend.widgets.first { $0.value.descriptor.kind == .tabView })
        #expect(tabs.value.descriptor.properties.selectedIndex == 1)
        backend.selectOption(tabs.key, index: 2)
        #expect(place == .more)
    }

    @MainActor private final class Store { static var opened = 0; init() { Self.opened += 1 } }

    private struct StoreApp: App {
        let store: Store
        init() { store = Store() }
        var body: some Scene { WindowGroup { Text("Store") } }
    }

    @Test("An app's init runs on the main actor, so it can open its store")
    func appInit() {
        func start<A: App>(_ app: A = A()) {}
        start(StoreApp())
        #expect(Store.opened == 1)
    }

    @Test("A picked photo loads as an Image")
    func photo() async throws {
        let item = TepPhotosPickerItem(data: Data([1, 2, 3]))
        #expect(try await item.loadTransferable(type: Image.self) != nil)
        #expect(try await TepPhotosPickerItem().loadTransferable(type: Image.self) == nil)
    }

    @Test("scaleEffect takes a size, and a shape can be only an outline")
    func shapes() throws {
        let (backend, reconciler) = mount(Capsule().stroke(lineWidth: 3).scaleEffect(CGSize(width: 2, height: 0.5)))
        defer { reconciler.unmount() }
        let shape = try #require(backend.widgets.values.first { $0.descriptor.kind == .shape }).descriptor.properties
        #expect(shape.scaleX == 2 && shape.scaleY == 0.5)
        #expect(shape.strokeWidth == 3)
    }

    @Test("A scroll anchor is for the nearest scroll view, not for those inside it")
    func scrollAnchor() throws {
        let (backend, reconciler) = mount(
            VStack {
                ScrollView { ScrollView(.horizontal) { Text("Inner") } }
                ScrollView { Text("Own") }.defaultScrollAnchor(nil)
                List { ScrollView { Text("Row") } }
            }
            .defaultScrollAnchor(.bottom))
        defer { reconciler.unmount() }
        let anchors = backend.findWidgets { $0.descriptor.kind == .scrollView }.map(\.descriptor.properties.scrollAnchor)
        #expect(anchors == [.bottom, nil, nil, nil])
        #expect(backend.findWidgets { $0.descriptor.kind == .list }.map(\.descriptor.properties.scrollAnchor) == [.bottom])
    }

    @Test("visualEffect gets the size and place of its view")
    func visualEffectSize() throws {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Text("moves").visualEffect { content, proxy in content.offset(x: proxy.size.width * 2) })
        let host = try #require(backend.findWidgets { $0.descriptor.properties.gestureKind == "geometry" }.first)
        backend.layOut(host.handle, size: CGSize(width: 30, height: 10))
        let text = try #require(backend.findFirst(kind: .text))
        #expect(text.descriptor.properties.offsetX == 60)
        let after = backend.findWidgets { $0.descriptor.properties.gestureKind == "geometry" }.first
        #expect(after?.descriptor.properties.offsetX == nil, "what is measured stays where it is")
    }

    @Test("Any view can be focused, not only a text field")
    func focusOnAnyView() throws {
        struct Page: View {
            @FocusState private var hasFocus: Bool
            var body: some View { Text(hasFocus ? "focused" : "not focused").focusable().focused($hasFocus) }
        }
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Page())
        let text = try #require(backend.findFirst(kind: .text)).handle
        backend.setFocused(text, isFocused: true)
        #expect(backend.findFirst(kind: .text)?.descriptor.properties.text == "focused")
        backend.setFocused(text, isFocused: false)
        #expect(backend.findFirst(kind: .text)?.descriptor.properties.text == "not focused")
    }

    @Test("A focused binding can be handed on")
    func focusedBinding() {
        struct Commands: View {
            @FocusedBinding(\.gapPlant) var plant: String?
            var body: some View { TextField("Name", text: Binding($plant, replacingNilWith: "")) }
        }
        var name = "Rose"
        FocusedValuesStore.shared.values.gapPlant = Binding(get: { name }, set: { name = $0 })
        defer { FocusedValuesStore.shared.values.gapPlant = nil }
        let commands = Commands()
        #expect(commands.$plant.wrappedValue == "Rose")
        commands.$plant.wrappedValue = "Fern"
        #expect(name == "Fern")
    }
}

private struct GapPlantKey: FocusedValueKey { typealias Value = Binding<String> }

private extension FocusedValues {
    var gapPlant: Binding<String>? {
        get { self[GapPlantKey.self] }
        set { self[GapPlantKey.self] = newValue }
    }
}

private extension Binding where Value == String {
    @MainActor init(_ source: Binding<String?>, replacingNilWith value: String) {
        self.init(get: { source.wrappedValue ?? value }, set: { source.wrappedValue = $0 })
    }
}

#if TEPUI_PREVIEW_MACROS
private struct SampleGarden: PreviewModifier {
    static func makeSharedContext() async throws -> Int { 3 }
    func body(content: Content, context: Int) -> some View { content.padding(CGFloat(context)) }
}

private extension PreviewTrait where T == Preview.ViewTraits {
    static var sampleGarden: Self { .modifier(SampleGarden()) }
}

#Preview(traits: .sampleGarden) { Text("Plants") }

@MainActor private var previewsMade = 0
@MainActor private func countPreview() -> some View {
    previewsMade += 1
    return Text("Counted")
}

#Preview("Named", traits: .sizeThatFitsLayout, .landscapeLeft) { countPreview() }

@Suite("Previews")
@MainActor
struct PreviewTests {
    @Test("Previews type-check, and nothing of them runs in the app")
    func previewsDoNotRun() { #expect(previewsMade == 0) }
}
#endif
