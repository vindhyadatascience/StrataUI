import Foundation
import Observation
import Testing
@testable import TepCore

// SwiftUI behavior that apps rely on without thinking about it. Each case failed before
// strata-roi (December 2026).

private struct Counter: View {
    @State private var count = 0
    let name: String
    var body: some View { TepCore.Button("\(name)=\(count)") { count += 1 } }
}

@Observable private final class Model {
    var name = "old"
    var other = 0
    var isShown = false
}

@MainActor private final class Log { var entries: [String] = [] }

@Suite("SwiftUI core semantics") @MainActor
final class CoreSemanticsTests {
    /// Keeps each test's reconcilers alive: nodes hold theirs weakly.
    private var live: [Reconciler] = []

    private func mount<V: View>(_ view: V) -> (MockBackend, Reconciler) {
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(view)
        live.append(reconciler)
        return (backend, reconciler)
    }

    private func all(_ backend: MockBackend) -> [MockBackend.WidgetRecord] { backend.findWidgets { _ in true } }

    private func labels(_ backend: MockBackend) -> [String] {
        all(backend).compactMap { $0.descriptor.properties.title ?? $0.descriptor.properties.text }
    }

    private func tap(_ backend: MockBackend, _ title: String) throws {
        let button = try #require(backend.findWidgets { $0.descriptor.properties.title == title }.first, "no \(title)")
        backend.tap(button.handle)
    }

    /// Observation reports changes through a main actor task.
    private func settle(_ reconciler: Reconciler) async throws {
        for _ in 0..<5 { await Task.yield() }
        try await Task.sleep(for: .milliseconds(20))
        reconciler.flushIfNeeded()
    }

    // MARK: Observation outside `body`

    @Test("A ForEach row updates when only the row reads the changed property")
    func rowObservation() async throws {
        struct Rows: View {
            let models: [Model]
            var body: some View {
                TepCore.VStack { TepCore.ForEach(models.indices, id: \.self) { TepCore.Text(models[$0].name) } }
            }
        }
        let models = [Model(), Model()]
        let (backend, reconciler) = mount(Rows(models: models))
        models[1].name = "new"
        try await settle(reconciler)
        #expect(labels(backend) == ["old", "new"])
        models[1].name = "newer" // tracking is renewed by each update
        try await settle(reconciler)
        #expect(labels(backend) == ["old", "newer"])
    }

    @Test("Bindings to a model drive a sheet and a text field")
    func bindingObservation() async throws {
        struct Screen: View {
            @TepCore.Bindable var model: Model
            var body: some View {
                TepCore.VStack {
                    TepCore.Toggle("t", isOn: $model.isShown)
                    TepCore.Text("base").sheet(isPresented: $model.isShown) { TepCore.Text(model.name) }
                }
            }
        }
        let model = Model()
        let (backend, reconciler) = mount(Screen(model: model))
        model.isShown = true
        try await settle(reconciler)
        #expect(labels(backend).contains("old"))
        #expect(backend.findFirst(kind: .toggle)?.descriptor.properties.isOn == true)
        model.name = "new"
        try await settle(reconciler)
        #expect(labels(backend).contains("new"))
    }

    @Test("A property nobody reads updates nothing")
    func unreadProperty() async throws {
        let model = Model()
        let (backend, reconciler) = mount(TepCore.VStack { TepCore.ForEach([1], id: \.self) { _ in TepCore.Text(model.name) } })
        backend.resetStats()
        model.other += 1
        try await settle(reconciler)
        #expect(backend.stats == MockBackend.MutationStats())
    }

    // MARK: State lifetime

    @Test("A tab keeps its state while another is shown, and disappears and appears")
    func tabState() throws {
        struct Tabs: View {
            @TepCore.State private var tab = 0
            let log: Log
            var body: some View {
                TepCore.VStack {
                    TepCore.Button("first") { tab = 0 }
                    TepCore.Button("second") { tab = 1 }
                    TepCore.TabView(selection: $tab) {
                        Counter(name: "A").onAppear { log.entries.append("+A") }.onDisappear { log.entries.append("-A") }
                            .tabItem { TepCore.Text("A") }.tag(0)
                        Counter(name: "B").onAppear { log.entries.append("+B") }.onDisappear { log.entries.append("-B") }
                            .tabItem { TepCore.Text("B") }.tag(1)
                    }
                }
            }
        }
        let log = Log()
        let (backend, _) = mount(Tabs(log: log))
        try tap(backend, "A=0")
        try tap(backend, "second")
        #expect(labels(backend).contains("B=0"))
        #expect(!labels(backend).contains("A=1"))
        try tap(backend, "first")
        #expect(labels(backend).contains("A=1"))
        #expect(!labels(backend).contains("B=0"))
        #expect(log.entries.sorted() == ["+A", "+A", "+B", "-A", "-B"])
    }

    @Test("Rows with the same id each keep a widget")
    func duplicateIDs() throws {
        struct Rows: View {
            @TepCore.State private var count = 0
            var body: some View {
                TepCore.VStack {
                    TepCore.Button("more") { count += 1 }
                    TepCore.ForEach(["a", "a", "a"], id: \.self) { TepCore.Text("\($0)\(count)") }
                }
            }
        }
        let (backend, _) = mount(Rows())
        try tap(backend, "more")
        try tap(backend, "more")
        #expect(labels(backend) == ["more", "a2", "a2", "a2"])
        let handles = all(backend).map(\.handle)
        #expect(Set(handles).count == handles.count)
        #expect(backend.widgets.count == handles.count)
    }

    @Test("A handler that writes several states renders once, with all of them")
    func batching() throws {
        struct Pair: View {
            @TepCore.State private var first = 0
            @TepCore.State private var second = 0
            let log: Log
            var body: some View {
                let _ = log.entries.append("\(first)\(second)")
                TepCore.Button("both") {
                    first += 1
                    second += 1
                    second += 1
                }
            }
        }
        let log = Log()
        let (backend, _) = mount(Pair(log: log))
        try tap(backend, "both")
        #expect(log.entries == ["00", "12"])
    }

    // MARK: onChange

    @Test("onChange(initial: true) runs on mount; without it a non-nil optional does not")
    func onChangeInitial() {
        let log = Log()
        _ = mount(TepCore.Text("x").onChange(of: 1, initial: true) { log.entries.append("initial") })
        let optional: Int? = 3
        _ = mount(TepCore.Text("x").onChange(of: optional) { _, _ in log.entries.append("optional") })
        #expect(log.entries == ["initial"])
    }

    // MARK: Modifier order

    @Test("Padding outside a background stays outside it")
    func paddingAroundBackground() throws {
        let (backend, _) = mount(TepCore.Text("x").padding(8).background(TepCore.Color.blue).padding(20))
        let box = try #require(all(backend).first)
        let text = try #require(backend.findFirst(kind: .text))
        #expect(box.descriptor.properties.padding?.top == 20)
        #expect(box.descriptor.properties.backgroundColor == TepCore.Color.blue.value)
        #expect(box.descriptor.properties.paddingInsideBackground != true)
        #expect(text.descriptor.properties.padding?.top == 8)
        #expect(text.descriptor.properties.backgroundColor == nil)
    }

    @Test("Two backgrounds nest")
    func nestedBackgrounds() throws {
        let (backend, _) = mount(
            TepCore.Text("x").background(TepCore.Color.red).padding(4).background(TepCore.Color.blue)
        )
        let backgrounds = all(backend).map(\.descriptor.properties.backgroundColor)
        #expect(backgrounds == [TepCore.Color.blue.value, TepCore.Color.red.value])
        #expect(all(backend).first?.descriptor.properties.paddingInsideBackground == true)
    }

    @Test("A wide frame around a colored label does not widen the color")
    func frameAroundBackground() throws {
        let (backend, _) = mount(
            TepCore.Text("x").padding(4).background(TepCore.Color.red).frame(maxWidth: .infinity)
        )
        let text = try #require(backend.findFirst(kind: .text))
        #expect(all(backend).first?.descriptor.properties.frame?.maxWidth == .infinity)
        #expect(text.descriptor.properties.frame == nil)
        #expect(text.descriptor.properties.backgroundColor == TepCore.Color.red.value)
    }

    @Test("Nor that of a view with a height of its own, or of one of the app's", arguments: [true, false])
    func frameAroundOwnHeight(isOfApp: Bool) throws {
        struct Row: View { var body: some View { TepCore.HStack { TepCore.Text("x") } } }
        let color = TepCore.Color.red
        let (backend, _) = isOfApp ? mount(Row().background(color).frame(width: 200, height: 80))
            : mount(TepCore.Color.clear.frame(height: 40).background(color).frame(width: 200, height: 80))
        let (box, inside) = (all(backend)[0].descriptor.properties, all(backend)[1].descriptor.properties)
        #expect(box.frame?.width == 200 && box.frame?.height == 80 && box.backgroundColor == nil)
        #expect(inside.frame?.height == (isOfApp ? nil : 40) && inside.backgroundColor == color.value)
    }

    @Test("Ordinary chains still use one widget")
    func simpleChainsStayFlat() {
        let (backend, _) = mount(
            TepCore.Text("x").font(.title).padding(8).background(TepCore.Color.blue).cornerRadius(6)
                .shadow(radius: 2).padding(4).opacity(0.5)
        )
        #expect(backend.widgets.count <= 2)
        let (plain, _) = mount(TepCore.Text("x").padding(8).background(TepCore.Color.blue).cornerRadius(6))
        #expect(plain.widgets.count == 1)
    }

    @Test("Offsets and opacities add up")
    func accumulatingEffects() {
        let (backend, _) = mount(TepCore.Text("x").offset(x: 3, y: 1).offset(x: 4).opacity(0.5).opacity(0.5))
        let properties = backend.findFirst(kind: .text)?.descriptor.properties
        #expect(properties?.offsetX == 7)
        #expect(properties?.offsetY == 1)
        #expect(properties?.opacity == 0.25)
    }

    @Test("A box that comes and goes leaves no widget behind and keeps state")
    func conditionalBox() throws {
        struct Toggling: View {
            @TepCore.State private var on = false
            var body: some View {
                TepCore.VStack {
                    TepCore.Button("flip") { on.toggle() }
                    Counter(name: "c").background(TepCore.Color.red).padding(4).background(on ? TepCore.Color.blue : nil)
                }
            }
        }
        let (backend, _) = mount(Toggling())
        try tap(backend, "c=0")
        let before = backend.widgets.count
        try tap(backend, "flip")
        #expect(labels(backend) == ["flip", "c=1"])
        #expect(backend.widgets.count == before + 1)
        try tap(backend, "flip")
        #expect(labels(backend) == ["flip", "c=1"])
        #expect(backend.widgets.count == before)
    }

    // MARK: Inheritance

    @Test("Text styles on a container reach its children, which can override them")
    func containerStyles() throws {
        let (backend, _) = mount(
            TepCore.VStack {
                TepCore.Text("inherits")
                TepCore.HStack { TepCore.Text("overrides").font(.caption).foregroundStyle(TepCore.Color.green) }
                TepCore.Button("go") {}
            }
            .font(.title).foregroundStyle(TepCore.Color.red).lineLimit(2).buttonStyle(.bordered)
        )
        let texts = backend.findWidgets { $0.descriptor.kind == .text }.map(\.descriptor.properties)
        #expect(texts.map(\.font) == [.title, .caption])
        #expect(texts.map(\.foregroundColor) == [TepCore.Color.red.value, TepCore.Color.green.value])
        #expect(texts.map(\.lineLimit) == [2, 2])
        #expect(backend.findFirst(kind: .button)?.descriptor.properties.buttonStyleName == "bordered")
    }

    // MARK: Custom styles

    private struct Loud: TepCore.ButtonStyle {
        @TepCore.Environment(\.isEnabled) private var isEnabled
        func makeBody(configuration: Configuration) -> some View {
            TepCore.HStack {
                TepCore.Text(isEnabled ? "on" : "off")
                configuration.label
            }
            .background(TepCore.Color.orange)
        }
    }

    @Test("A custom ButtonStyle draws the button, also from a container")
    func customButtonStyle() throws {
        let log = Log()
        let (backend, _) = mount(
            TepCore.VStack {
                TepCore.Button("go") { log.entries.append("tapped") }
                TepCore.Button("no") {}.disabled(true)
                TepCore.Button("native") {}.buttonStyle(.bordered)
            }.buttonStyle(Loud())
        )
        let buttons = backend.findWidgets { $0.descriptor.kind == .button }
        #expect(buttons.map(\.descriptor.properties.buttonStyleName) == ["plain", "plain", "bordered"])
        #expect(buttons.first?.descriptor.properties.accessibilityLabel == "go")
        #expect(backend.findWidgets { $0.descriptor.kind == .text }.map(\.descriptor.properties.text) == ["on", "go", "off", "no"])
        backend.tap(try #require(buttons.first).handle)
        #expect(log.entries == ["tapped"])
    }

    @Test("A custom ButtonStyle knows when the button is pressed")
    func pressedButton() throws {
        struct Pressing: TepCore.ButtonStyle {
            func makeBody(configuration: Configuration) -> some View {
                configuration.label.opacity(configuration.isPressed ? 0.5 : 1)
            }
        }
        let (backend, _) = mount(TepCore.VStack {
            TepCore.Button("go") {}.buttonStyle(Pressing())
            TepCore.Button("native") {}
        })
        let button = try #require(backend.findWidgets { $0.descriptor.kind == .button }.first)
        #expect(button.descriptor.properties.tracksPresses == true)
        func opacity() -> Double? { backend.findFirst(kind: .text)?.descriptor.properties.opacity }
        backend.setToggle(button.handle, isOn: true)
        backend.drainFlushes()
        #expect(opacity() == 0.5)
        backend.setToggle(button.handle, isOn: false)
        backend.drainFlushes()
        #expect(opacity() == 1)
        #expect(backend.findWidgets { $0.descriptor.properties.title == "native" }.first?.descriptor.properties.tracksPresses == nil)
    }

    @Test("A custom ToggleStyle draws the toggle")
    func customToggleStyle() throws {
        struct Check: TepCore.ToggleStyle {
            func makeBody(configuration: Configuration) -> some View {
                TepCore.Button(configuration.isOn ? "checked" : "unchecked") { configuration.isOn.toggle() }
            }
        }
        struct Screen: View {
            @TepCore.State private var on = false
            var body: some View { TepCore.Toggle("t", isOn: $on).toggleStyle(Check()) }
        }
        let (backend, _) = mount(Screen())
        #expect(backend.findFirst(kind: .toggle) == nil)
        try tap(backend, "unchecked")
        #expect(labels(backend) == ["checked"])
    }
}
