import Testing
@testable import TepCore

@Suite("Label styles") @MainActor
final class LabelStyleTests {
    private var live: [Reconciler] = []

    private func mount<V: View>(_ view: V) -> MockBackend {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        live.append(reconciler)
        reconciler.mount(view)
        return backend
    }

    private struct TrailingIcon: LabelStyle {
        @Environment(\.isEnabled) private var isEnabled
        func makeBody(configuration: Configuration) -> some View {
            VStack { configuration.title; if isEnabled { configuration.icon } }
        }
    }

    private struct Framed: LabelStyle {
        func makeBody(configuration: Configuration) -> some View { VStack { Label(configuration) } }
    }

    private func count(_ backend: MockBackend, _ kind: WidgetKind) -> Int {
        backend.findWidgets { $0.descriptor.kind == kind }.count
    }

    @Test("titleOnly and iconOnly show one part; an icon keeps its name for screen readers")
    func parts() throws {
        let title = mount(VStack { Label("Save", systemImage: "star") }.labelStyle(.titleOnly))
        #expect(count(title, .text) == 1 && count(title, .image) == 0)
        let icon = mount(VStack { Label("Save", systemImage: "star") }.labelStyle(.iconOnly))
        #expect(count(icon, .text) == 0)
        #expect(try #require(icon.findFirst(kind: .image)).descriptor.properties.accessibilityLabel == "Save")
        let both = mount(VStack { Label("Save", systemImage: "star").labelStyle(.titleAndIcon) }.labelStyle(.iconOnly))
        #expect(count(both, .text) == 1 && count(both, .image) == 1)
    }

    @Test("Buttons with a title and an image follow the style")
    func buttons() throws {
        let icon = mount(Button("Save", systemImage: "star") {}.labelStyle(.iconOnly))
        let properties = try #require(icon.findFirst(kind: .button)).descriptor.properties
        #expect(properties.title == nil && properties.systemImage == "star" && properties.accessibilityLabel == "Save")
        let title = mount(Button("Save", systemImage: "star") {}.labelStyle(.titleOnly))
        #expect(try #require(title.findFirst(kind: .button)).descriptor.properties.systemImage == nil)
        let plain = mount(Button("Save") {}.labelStyle(.iconOnly))
        #expect(try #require(plain.findFirst(kind: .button)).descriptor.properties.title == "Save")
    }

    @Test("An app's own style arranges labels, reads the environment, and may reuse the standard label")
    func custom() {
        let backend = mount(Label("Save", systemImage: "star").labelStyle(TrailingIcon()))
        #expect(count(backend, .vStack) == 1 && count(backend, .hStack) == 0 && count(backend, .image) == 1)
        let disabled = mount(Label("Save", systemImage: "star").labelStyle(TrailingIcon()).disabled(true))
        #expect(count(disabled, .image) == 0)
        let framed = mount(Label("Save", systemImage: "star").labelStyle(Framed()))
        #expect(count(framed, .vStack) == 1 && count(framed, .hStack) == 1)
        let button = mount(Button("Save", systemImage: "star") {}.labelStyle(TrailingIcon()))
        #expect(count(button, .vStack) == 1 && count(button, .text) == 1)
    }
}
