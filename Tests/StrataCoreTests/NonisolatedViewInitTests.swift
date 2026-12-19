// SwiftUI's view initializers are nonisolated, so apps build views in plain structs, static
// properties and nonisolated helpers (strata-7f4.4). This file is the regression test: it only
// compiles if these initializers stay nonisolated.
import StrataCore
import Testing

private struct ErrorType {
    // From MyToDos (conformance corpus): a view stored in a plain, nonisolated struct.
    let button: Button<Text>
    init() { button = Button("OK", role: .cancel) {} }
}

private enum Row: String, CaseIterable, Identifiable, Hashable {
    case a, b
    var id: String { rawValue }
}

nonisolated private func buildViews() -> Int {
    var built = 0
    func keep<V: View>(_ v: V) { _ = v; built += 1 }
    let flag = Binding.constant(true)
    let text = Binding.constant("")
    let value = Binding.constant(0.5)
    let choice = Binding.constant(Row.a)

    keep(Text("Hello"))
    keep(Button("Tap") {})
    keep(Button(role: .destructive) {} label: { Text("Delete") })
    keep(VStack { Text("A"); Text("B") })
    keep(HStack(spacing: 4) { Text("A"); Spacer() })
    keep(ZStack { Text("A") })
    keep(Spacer(minLength: 8))
    keep(Divider())
    keep(Image(systemName: "star"))
    keep(Label("Star", systemImage: "star"))
    keep(Toggle("On", isOn: flag))
    keep(TextField("Name", text: text))
    keep(SecureField("Password", text: text))
    keep(Slider(value: value))
    keep(ProgressView())
    keep(Picker("Pick", selection: choice) { ForEach(Row.allCases) { Text($0.rawValue).tag($0) } })
    keep(ForEach(0..<3, id: \.self) { Text("\($0)") })
    keep(ForEach(Row.allCases) { Text($0.rawValue) })
    keep(List { Text("Row") })
    keep(Form { Section("S") { Text("In section") } })
    keep(ScrollView { Text("Scrolled") })
    keep(NavigationStack { Text("Root") })
    keep(NavigationLink("Next") { Text("Destination") })
    keep(NavigationLink("By value", value: Row.b))
    keep(NavigationSplitView { Text("Sidebar") } detail: { Text("Detail") })
    keep(TabView { Text("Tab") })
    keep(Grid { GridRow { Text("A"); Text("B") } })
    keep(LazyVGrid(columns: [GridItem(.adaptive(minimum: 80))]) { Text("Cell") })
    keep(Gauge(value: 0.5) { Text("Gauge") })
    keep(Table([Row.a]) { TableColumn("Name", value: \Row.rawValue) })
    keep(Text("x").padding().frame(maxWidth: .infinity).tag(Row.a))
    keep(Text("Base").alert("Title", isPresented: flag) { Button("OK") {} })
    keep(Text("Base").sheet(isPresented: flag) { Text("Sheet") })
    keep(ErrorType().button)
    // Added on main in "Wave A" (strata-7f4.7/.8/.9) and Pass 7.
    keep(List(Row.allCases) { Text($0.rawValue) })
    keep(List(Row.allCases, id: \.self) { Text($0.rawValue) })
    keep(Text(0.25, format: .percent))
    keep(Color(red: 1, green: 0, blue: 0))
    return built
}

@Suite("Nonisolated view initializers")
struct NonisolatedViewInitTests {
    @Test func viewsBuildOutsideTheMainActor() async {
        // Run off the main actor to prove construction needs no isolation.
        let count = await Task.detached { buildViews() }.value
        #expect(count == 38)
    }
}
