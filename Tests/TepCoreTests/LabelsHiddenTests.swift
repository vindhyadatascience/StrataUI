@testable import TepCore
import Testing

private struct LabelsHiddenApp: App {
    init() {}
    var body: some Scene {
        WindowGroup("Labels") {
            VStack {
                VStack {
                    Picker("Sort", selection: .constant(1)) { Text("Median").tag(1) }
                }
                .labelsHidden()
                Toggle("Shown", isOn: .constant(true))
            }
        }
    }
}

@Suite("labelsHidden")
@MainActor
struct LabelsHiddenTests {
    @Test("It reaches the controls inside, which keep their title for assistive technologies")
    func reachesControlsInside() throws {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(app: LabelsHiddenApp())
        let widgets = backend.widgets.values.map(\.descriptor)
        let picker = try #require(widgets.first { $0.kind == .picker })
        #expect(picker.properties.labelsHidden == true && picker.properties.title == "Sort")
        let toggle = try #require(widgets.first { $0.kind == .toggle })
        #expect(toggle.properties.labelsHidden == nil)
    }
}

@Suite("labelsHidden on hosts that show every title")
@MainActor
struct HiddenLabelDescriptorTests {
    @Test("The title goes where only assistive technologies read it")
    func movesTitle() {
        var properties = WidgetProperties()
        properties.title = "Sort"
        #expect(WidgetDescriptor(kind: .picker, properties: properties).hidingLabel.properties.title == "Sort")
        properties.labelsHidden = true
        let hidden = WidgetDescriptor(kind: .picker, properties: properties).hidingLabel.properties
        #expect(hidden.title == "" && hidden.accessibilityLabel == "Sort")
        #expect(WidgetDescriptor(kind: .button, properties: properties).hidingLabel.properties.title == "Sort")
        properties.accessibilityLabel = "Order"
        #expect(WidgetDescriptor(kind: .picker, properties: properties).hidingLabel.properties.accessibilityLabel == "Order")
    }

    @Test("A label made of views isn't built, and its words name the control")
    func builtLabels() throws {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Toggle(isOn: .constant(true)) { Text("Loud") }.labelsHidden())
        let toggle = try #require(backend.findFirst(kind: .toggle))
        #expect(toggle.children.isEmpty && toggle.descriptor.properties.title == "Loud")
        withExtendedLifetime(reconciler) {}
    }
}
