import Foundation
import Testing
@testable import TepCore

@MainActor
@Suite("Attributed strings put into a text")
struct AttributedInterpolationTests {
    private var words: AttributedString {
        var words = AttributedString("one two")
        words[AttributeScopes.TepTextAttributes.BackgroundColorAttribute.self] = .yellow
        words.link = URL(string: "https://example.com/a")
        return words
    }

    private func runs(_ text: Text) -> [TextRun] {
        let backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
        reconciler.mount(text)
        defer { reconciler.unmount() }
        return backend.findWidgets(where: { $0.descriptor.kind == .text }).first?.descriptor.properties.textRuns ?? []
    }

    @Test("They keep their attributes, and the words around them have none")
    func whole() {
        let shown = runs(Text("Say \(words) now"))
        #expect(shown.map(\.text) == ["Say ", "one two", " now"])
        #expect(shown.map { $0.backgroundColor != nil } == [false, true, false])
        #expect(shown.map(\.link) == [nil, "https://example.com/a", nil])
    }

    @Test("So does a part of one")
    func part() {
        let words = words
        let shown = runs(Text("Say \(words[words.startIndex..<words.index(words.startIndex, offsetByCharacters: 3)]) now"))
        #expect(shown.map(\.text) == ["Say ", "one", " now"])
        #expect(shown.map { $0.backgroundColor != nil } == [false, true, false])
    }

    @Test("Marks of Markdown in them are shown as they are")
    func marks() {
        #expect(runs(Text("*Say* \(AttributedString("*this*"))")).map(\.text).joined() == "Say *this*")
    }

    @Test("A string takes only the words")
    func string() {
        #expect(String(localized: "Say \(words) now") == "Say one two now")
        #expect(LocalizedStringKey("Say \(words) now").stringValue == "Say one two now")
    }
}
