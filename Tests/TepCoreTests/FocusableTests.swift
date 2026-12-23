import Testing
@testable import TepCore

@Suite("focusable") @MainActor
struct FocusableTests {
    @Observable @MainActor
    fileprivate final class Model { var version = 0 }

    private struct Root: View {
        let model: Model
        var body: some View {
            VStack {
                Text(verbatim: "yes \(model.version)").focusable()
                Text(verbatim: "no").focusable(false)
            }
        }
    }

    @Test("A focusable view keeps the focus the user gave it through updates")
    func keepsFocus() throws {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        let model = Model()
        reconciler.mount(Root(model: model))
        func text(_ text: String) -> MockBackend.WidgetRecord? {
            backend.findWidgets { $0.descriptor.properties.text == text }.first
        }
        let view = try #require(text("yes 0"))
        #expect(view.descriptor.properties.isFocused == false && text("no")?.descriptor.properties.isFocused == nil)
        backend.setFocused(view.handle, isFocused: true)
        model.version = 1
        reconciler.flushIfNeeded()
        #expect(text("yes 1")?.descriptor.properties.isFocused == true)
        backend.setFocused(view.handle, isFocused: false)
        model.version = 2
        reconciler.flushIfNeeded()
        #expect(text("yes 2")?.descriptor.properties.isFocused == false)
    }
}
