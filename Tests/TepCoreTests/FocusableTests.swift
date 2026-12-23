import Testing
@testable import TepCore

@Suite("focusable") @MainActor
struct FocusableTests {
    @Test("The screen reader's focus follows its state, and the state follows it")
    func screenReaderFocus() throws {
        enum Field { case name, mail }
        struct Root: View {
            @AccessibilityFocusState var field: Field?
            var body: some View {
                Button("Check") { field = .mail }
                Text(verbatim: "at \(field.map { "\($0)" } ?? "none")")
                Text(verbatim: "Name").accessibilityFocused($field, equals: .name)
                Text(verbatim: "Mail").accessibilityFocused($field, equals: .mail)
            }
        }
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Root())
        func wanted() -> [String] {
            backend.findWidgets { $0.descriptor.properties.accessibilityActions != nil }
                .sorted { $0.handle.rawValue < $1.handle.rawValue }.compactMap { $0.descriptor.properties.accessibilityActions?.first?.name }
        }
        func isShown(_ text: String) -> Bool { !backend.findWidgets { $0.descriptor.properties.text == text }.isEmpty }
        let name = try #require(backend.findWidgets { $0.descriptor.properties.text == "Name" }.first?.handle)
        #expect(wanted() == ["false", "false"])
        backend.tap(try #require(backend.findFirst(kind: .button)?.handle))
        reconciler.flushIfNeeded()
        #expect(wanted() == ["false", "true"] && isShown("at mail"))
        // The person moves it.
        backend.performAccessibilityAction(name, at: 0, increments: true)
        reconciler.flushIfNeeded()
        #expect(wanted() == ["true", "false"] && isShown("at name"))
        backend.performAccessibilityAction(name, at: 0, increments: false)
        reconciler.flushIfNeeded()
        #expect(wanted() == ["false", "false"] && isShown("at none"))
    }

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
