import Foundation
import Testing
@testable import TepAndroid
@testable import TepCore
@testable import TepGTK
@testable import TepWinUI

@Suite("Styled text") @MainActor
struct StyledTextTests {
    private func shown(_ view: some View) throws -> (properties: WidgetProperties, backend: MockBackend, handle: WidgetHandle) {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(view)
        let text = try #require(backend.findFirst(kind: .text))
        return (text.descriptor.properties, backend, text.handle)
    }

    private func runs(_ view: some View) throws -> [TextRun] { try shown(view).properties.textRuns ?? [] }

    @Test("Markdown in a literal is shown, and in a string is not")
    func markdown() throws {
        let text = try shown(Text("a **b** _c_ `d` ~~e~~ [f](https://example.com)")).properties
        #expect(text.text == "a b c d e f")
        let runs = try #require(text.textRuns)
        #expect(runs.map(\.text) == ["a ", "b", " ", "c", " ", "d", " ", "e", " ", "f"])
        #expect(runs[1].weight == .bold && runs[3].isItalic == true && runs[5].isMonospaced == true)
        #expect(runs[7].isStruckThrough == true && runs[9].link == "https://example.com")
        #expect(runs[0].weight == nil && runs[0].link == nil)

        let string = "a **b**"
        for literal in [Text(string), Text(verbatim: "a **b**"), Text("\(string)")] {
            let text = try shown(literal).properties
            #expect(text.text == "a **b**" && text.textRuns == nil)
        }
        #expect(try shown(Text("2 * 3 * 4 and snake_case_name")).properties.textRuns == nil)
    }

    @Test("A literal is looked up in the app's translations")
    func literalsAreKeys() {
        guard case .localized(let text)? = TepCore.Text("Hello").source else {
            Issue.record("a literal isn't a key")
            return
        }
        #expect(text.format.key == "Hello")
        let string = "Hello"
        if TepCore.Text(string).source != nil { Issue.record("a variable is a key") }
    }

    @Test("The titles of controls don't show the marks of Markdown")
    func titles() throws {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        let name = "*x*"
        reconciler.mount(VStack { Button("**Save** \(name)") {}; Toggle("_On_ 2 * 3", isOn: .constant(true)) })
        #expect(backend.findFirst(kind: .button)?.descriptor.properties.title == "Save *x*")
        #expect(backend.findFirst(kind: .toggle)?.descriptor.properties.title == "On 2 * 3")
    }

    @Test("What is put into Markdown has its styles, and is not Markdown itself")
    func insertions() throws {
        let name = "*Rose*", id = 7
        let runs = try runs(Text("Dear **\(name)**, \(Text("see").italic()) [this](https://example.com/\(name)?id=\(id))"))
        #expect(runs.map(\.text) == ["Dear ", "*Rose*", ", ", "see", " ", "this"])
        #expect(runs[1].weight == .bold && runs[3].isItalic == true && runs[3].weight == nil)
        #expect(runs[5].link == "https://example.com/*Rose*?id=7")
    }

    @Test("Text + Text keeps each one's style, the nearest first")
    func joined() throws {
        let text = Text("one ").bold() + Text("two ").foregroundColor(.red) + (Text("three ") + Text("four").bold(false)).bold()
        let runs = try runs(text.italic())
        #expect(runs.map(\.text) == ["one ", "two ", "three ", "four"])
        #expect(runs.map(\.weight) == [.bold, nil, .bold, .regular])
        #expect(runs[1].foregroundColor == Color.red.value)
        #expect(try shown(text.italic()).properties.isItalic == true, "what is the same for all is the widget's")
    }

    @Test("A text with one style is a plain widget with that style")
    func oneStyle() throws {
        let text = try shown(Text("**all of it**").font(.title).foregroundStyle(.red)).properties
        #expect(text.text == "all of it" && text.textRuns == nil)
        #expect(text.isBold == true && text.font?.style == .title && text.foregroundColor == Color.red.value)
        #expect(try shown(Text("plain")).properties.textRuns == nil)
        let modified = try shown(Text("x").bold().padding().fontWeight(.light)).properties
        #expect(modified.isBold == true)
    }

    @Test("Lines under and through text, set on it or on what it is in")
    func lines() throws {
        #expect(try runs(Text("x").underline()).first?.isUnderlined == true)
        #expect(try runs(VStack { Text("x") }.strikethrough()).first?.isStruckThrough == true)
        #expect(try runs(VStack { Text("x").underline(false) }.underline()).isEmpty)
    }

    @Test("textCase and the language apply to every part")
    func textCase() throws {
        let text = try shown(Text("a **b**").textCase(.uppercase)).properties
        #expect(text.text == "A B" && text.textRuns?.map(\.text) == ["A ", "B"])
    }

    @Test("An AttributedString keeps its attributes")
    func attributedString() throws {
        var string = AttributedString("red link")
        let red = try #require(string.range(of: "red")), link = try #require(string.range(of: "link"))
        string[red][AttributeScopes.TepTextAttributes.ForegroundColorAttribute.self] = .red
        string[red][AttributeScopes.TepTextAttributes.UnderlineStyleAttribute.self] = .single
        string[link].link = URL(string: "https://example.com")
        let runs = try runs(Text(string))
        #expect(runs.map(\.text) == ["red", " ", "link"])
        #expect(runs[0].foregroundColor == Color.red.value && runs[0].isUnderlined == true)
        #expect(runs[2].link == "https://example.com")

        let markdown = try AttributedString(markdown: "a **b**")
        #expect(try self.runs(Text(markdown)).map(\.weight) == [nil, .bold])
    }

    @Test("A press on a link in a text goes through openURL")
    func link() throws {
        var opened: [String] = []
        let view = Text("see [this](app://item/1)").environment(\.openURL, OpenURLAction { url in
            opened.append(url.absoluteString)
            return .handled
        })
        let (_, backend, handle) = try shown(view)
        backend.enterText(handle, text: "app://item/1")
        #expect(opened == ["app://item/1"])
    }

    @Test("Android and Windows get the parts")
    func wire() throws {
        let descriptor = WidgetDescriptor(kind: .text, properties: try shown(Text("a [b](https://example.com)").bold()).properties)
        let android = try #require(WireWidgetPayload(descriptor: descriptor).textRuns)
        #expect(android.map(\.text) == ["a ", "b"] && android[1].link == "https://example.com")
        let windows = try #require(WinUIWidgetPayload(descriptor: descriptor).textRuns)
        #expect(windows.map(\.link) == [nil, "https://example.com"])
    }

    #if canImport(Darwin)
    @Test("Markdown is read as Foundation reads it")
    func likeFoundation() throws {
        for text in [
            "a **b** c", "_i_ and __b__", "***x***", "a*b*c", "snake_case_name", "2 * 3 * 4", "`co*d*e`", "`` a`b ``", "~~no~~", "~one~",
            "[t](https://e.com)", "[t](<https://e.com> \"ti\")", "see https://e.com/a_b. ok", "(www.e.com)", "<https://e.com>", "a@b.com.",
            "\\*no\\*", "# head", "- item", "line\nbreak", "two\n\nparas", "**open", "[t]", "[t](not a url)", "**a _b_ c**", "a ** b **",
            "&amp; &lt; &#39;", "1. one", "  lead  ", "a  \nb", "**a**b", "_a_b", "*a**b*", "🙂**a**", "\\a", "a \\\\ b", "[a [b](https://e.com) c](https://f.com)",
        ] {
            let theirs = try AttributedString(markdown: text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))
            let expected = theirs.runs.reduce(into: [InlineMarkdown.Run]()) { result, run in
                let intent = run.inlinePresentationIntent ?? []
                let run = InlineMarkdown.Run(
                    text: String(theirs[run.range].characters), isStrong: intent.contains(.stronglyEmphasized),
                    isEmphasized: intent.contains(.emphasized), isStruckThrough: intent.contains(.strikethrough),
                    isCode: intent.contains(.code), link: run.link?.absoluteString)
                if let last = result.last, last.hasStyle(of: run) { result[result.count - 1].text += run.text } else { result.append(run) }
            }
            #expect(InlineMarkdown.runs(in: text) == expected, "\(text)")
            #expect(InlineMarkdown.mayApply(to: text) || expected.count == 1)
        }
    }
    #endif

    @Test("An image in a text is a part of its own, also next to the same one")
    @MainActor
    func images() {
        let star = TepCore.Image(systemName: "star"), backend = MockBackend()
        Reconciler(backend: backend).mount(TepCore.VStack {
            TepCore.Text("\(star)\(star) Rated")
            TepCore.Text(star)
            TepCore.Text(verbatim: "a ") + TepCore.Text(star).foregroundColor(.red)
        })
        let runs = backend.findWidgets { $0.descriptor.kind == .text }.compactMap(\.descriptor.properties.textRuns)
        #expect(Set(runs.map { $0.map(\.image) }) == [
            [.systemSymbol("star"), .systemSymbol("star"), nil], [.systemSymbol("star")], [nil, .systemSymbol("star")],
        ])
        #expect(runs.contains { $0.last?.image != nil && $0.last?.foregroundColor == TepCore.Color.red.value })
    }

    @Test("Windows gets a symbol in a text as its glyphs, and an image as the stand-in")
    func windowsSymbols() throws {
        let text = Text(TepCore.Image(systemName: "trash")) + Text(" a ") + Text(TepCore.Image("logo"))
        let descriptor = WidgetDescriptor(kind: .text, properties: try shown(text).properties)
        let runs = try #require(WinUIWidgetPayload(descriptor: descriptor).textRuns)
        let trash = SemanticSymbol.lookup("trash")
        #expect(runs.map(\.fluentIcon) == [trash.fluentIconSpec, nil, nil] && trash.fluentIconSpec != nil)
        #expect(runs.map(\.fluentGlyph) == [trash.fluentGlyph, nil, nil])
        #expect(runs.map(\.text) == ["•", " a ", "•"])
    }
}
