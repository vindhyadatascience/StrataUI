import Foundation
import Testing
@testable import TepCore

private typealias Attributes = AttributeScopes.TepTextAttributes

/// Only red text or none in color, and no size of its own.
private struct RedOnly: AttributedTextFormattingDefinition {
    typealias Scope = AttributeScopes.TepTextAttributes
    struct NoLinesUnderRed: AttributedTextValueConstraint {
        typealias Scope = AttributeScopes.TepTextAttributes
        typealias AttributeKey = Attributes.UnderlineStyleAttribute
        func constrain(_ container: inout Self.Attributes) {
            if container.foregroundColor == .red { container.underlineStyle = nil }
        }
    }
    var body: some AttributedTextFormattingDefinition<Scope> {
        ValueConstraint(for: \.foregroundColor, values: [nil, .red], default: .red)
        NoLinesUnderRed()
    }
}

@MainActor
@Suite("Editing text with attributes")
struct RichTextTests {
    @MainActor private final class Page {
        var text: AttributedString, selection = AttributedTextSelection()
        let backend = MockBackend(autoFlush: true), reconciler: Reconciler
        init(_ text: AttributedString, _ formats: (some AttributedTextFormattingDefinition)? = nil as RedOnly?) {
            self.text = text
            reconciler = Reconciler(backend: backend)
            let editor = TextEditor(
                text: Binding(get: { self.text }, set: { self.text = $0 }), selection: Binding(get: { self.selection }, set: { self.selection = $0 }))
            if let formats { reconciler.mount(editor.attributedTextFormattingDefinition(formats)) } else { reconciler.mount(editor) }
        }
        var editor: MockBackend.WidgetRecord { backend.findFirst(kind: .textEditor)! }
        func type(_ new: String) { backend.enterText(editor.handle, text: new) }
        /// Each part with its marks: b for bold, i for italic, u for underlined, r for red.
        var shape: String {
            text.runs.map { run in
                let marks = [
                    run[Attributes.FontAttribute.self]?.fontWeight == .bold ? "b" : "", run[Attributes.FontAttribute.self]?.isItalic == true ? "i" : "",
                    run[Attributes.UnderlineStyleAttribute.self] == nil ? "" : "u", run[Attributes.ForegroundColorAttribute.self] == .red ? "r" : "",
                ].joined()
                return String(text[run.range].characters) + (marks.isEmpty ? "" : "[\(marks)]")
            }.joined(separator: "|")
        }
    }

    private static func sample() -> AttributedString {
        var bold = AttributedString("bold")
        bold[Attributes.FontAttribute.self] = .body.bold()
        return AttributedString("a ") + bold + AttributedString(" end")
    }

    @Test("What is typed looks like the text before it, and the rest keeps its attributes")
    func typing() {
        let page = Page(Self.sample())
        #expect(page.editor.descriptor.properties.text == "a bold end")
        #expect(page.editor.descriptor.properties.textRuns?.map(\.text) == ["a ", "bold", " end"])
        #expect(page.editor.descriptor.properties.textRuns?[1].weight == .bold)
        page.type("a bolder end")
        #expect(page.shape == "a |bolder[b]| end")
        page.type("Xa bolder end")
        #expect(page.shape == "Xa |bolder[b]| end")
        page.type("Xa end")
        #expect(page.shape == "Xa end")
        page.type("")
        page.type("new 👋🏽")
        #expect(page.shape == "new 👋🏽")
        #expect(page.selection.offsets(in: page.text) == 8..<8)
    }

    @Test("Attributes change for what is selected, or for what is typed next")
    func transforming() {
        let page = Page(Self.sample())
        page.backend.selectText(page.editor.handle, 0..<4)
        #expect(page.selection.offsets(in: page.text) == 0..<4)
        #expect(page.selection.attributes(in: page.text)[Attributes.FontAttribute.self].map { $0 != nil } == [false, true])
        page.text.transformAttributes(in: &page.selection) { $0[Attributes.UnderlineStyleAttribute.self] = .single }
        #expect(page.shape == "a [u]|bo[bu]|ld[b]| end")

        page.backend.selectText(page.editor.handle, 10..<10)
        page.text.transformAttributes(in: &page.selection) { $0[Attributes.FontAttribute.self] = .body.italic() }
        #expect(page.shape == "a [u]|bo[bu]|ld[b]| end", "nothing is selected")
        page.type("a bold end!")
        #expect(page.shape == "a [u]|bo[bu]|ld[b]| end|![i]")
        page.backend.selectText(page.editor.handle, 11..<11)
        page.type("a bold end!?")
        #expect(page.shape == "a [u]|bo[bu]|ld[b]| end|!?[i]")
    }

    @Test("One of several equal letters is put in where the cursor is")
    func equalLetters() {
        var text = AttributedString("oo")
        text[text.startIndex..<text.index(atUTF16: 1)][Attributes.FontAttribute.self] = .body.bold()
        let page = Page(text)
        page.backend.selectText(page.editor.handle, 1..<1)
        page.type("ooo")
        #expect(page.shape == "oo[b]|o")
    }

    @Test("A definition of formats changes what isn't allowed, also in what is shown")
    func formats() {
        var text = AttributedString("green")
        text[Attributes.ForegroundColorAttribute.self] = .green
        text[Attributes.UnderlineStyleAttribute.self] = .single
        let page = Page(AttributedString("plain ") + text, RedOnly())
        let run = page.editor.descriptor.properties.textRuns?.last
        #expect(run?.foregroundColor == Color.red.value)
        #expect(run?.isUnderlined == nil)
        page.type("plain greener")
        #expect(page.shape == "plain |greener[r]")
        var container = AttributeContainer()
        container[Attributes.ForegroundColorAttribute.self] = .blue
        RedOnly().constrain(&container)
        #expect(container[Attributes.ForegroundColorAttribute.self] == .red)
    }

    @Test("A selection stays on its text when the text changes, and can be replaced")
    func replacing() {
        var text = Self.sample()
        var selection = AttributedTextSelection(range: text.index(atUTF16: 2)..<text.index(atUTF16: 6))
        text.transform(updating: &selection) { $0.insert(AttributedString(">> "), at: $0.startIndex) }
        #expect(selection.offsets(in: text) == 5..<9)
        text.replaceSelection(&selection, withCharacters: "new")
        #expect(String(text.characters) == ">> a new end")
        #expect(selection.offsets(in: text) == 8..<8)
        #expect(selection.typingAttributes(in: text)[Attributes.FontAttribute.self]?.fontWeight == .bold)
    }

    @Test("What is typed after a link isn't a part of it")
    func links() {
        var link = AttributedString("site")
        link.link = URL(string: "https://example.com")
        let page = Page(link)
        page.type("site!")
        #expect(page.text.runs.map { $0.link != nil } == [true, false])
        page.type("si-te!")
        #expect(page.text.runs.map { $0.link != nil } == [true, false], "inside it is")
    }
}
