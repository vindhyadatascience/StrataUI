@testable import TepCore
import Testing

@Suite("Section footer style")
@MainActor
struct SectionFooterStyleTests {
    private func text(_ string: String, in backend: MockBackend) -> WidgetProperties? {
        backend.widgets.values.first { $0.descriptor.kind == .text && $0.descriptor.properties.text == string }?.descriptor.properties
    }

    private func sections() -> some View {
        Group {
            Section { Text("Row") } footer: {
                VStack { Text("Note") }
            }
            Section { Text("Other row") } footer: {
                Text("Loud").font(.title).foregroundStyle(.red)
            }
        }
    }

    @Test("A list's or form's section footer is a small, secondary note", arguments: [true, false])
    func footerIsANote(inForm: Bool) throws {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        if inForm { reconciler.mount(Form { sections() }) } else { reconciler.mount(List { sections() }) }
        let note = try #require(text("Note", in: backend))
        #expect(note.font?.style == .footnote)
        #expect(note.foregroundColor == Color.secondary.value)
        #expect(text("Row", in: backend)?.font == nil && text("Row", in: backend)?.foregroundColor == nil)
        let loud = try #require(text("Loud", in: backend))
        #expect(loud.font?.style == .title && loud.foregroundColor == Color.red.value)
    }

    @Test("Outside a list or form the footer keeps the text around it")
    func footerElsewhereIsPlain() throws {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(VStack { sections() })
        let note = try #require(text("Note", in: backend))
        #expect(note.font == nil && note.foregroundColor == nil)
    }
}
