import Foundation
import Testing
@testable import TepCore

@Suite("Text details") @MainActor
struct TextDetailsTests {
    private struct Selecting: View {
        @State var text = "a🙂 word"
        @State var selection: TextSelection?
        var inEditor = false
        var body: some View {
            VStack {
                if inEditor {
                    TextEditor(text: $text, selection: $selection)
                } else {
                    TextField("field", text: $text, selection: $selection)
                }
                Text(verbatim: "selected \(selected)")
                Button("Word") { if let range = text.range(of: "word") { selection = TextSelection(range: range) } }
                Button("Shorten") { text = "a" }
            }
        }
        var selected: String {
            guard let selection, case .selection(let range) = selection.indices, range.upperBound <= text.endIndex else { return "nothing" }
            return selection.isInsertion ? "at \(text.distance(from: text.startIndex, to: range.lowerBound))" : String(text[range])
        }
    }

    @Test("A field's selection is told and set, also past an emoji", arguments: [false, true])
    func selection(inEditor: Bool) throws {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Selecting(inEditor: inEditor))
        func field() throws -> MockBackend.WidgetRecord { try #require(backend.findFirst(kind: inEditor ? .textEditor : .textField)) }
        func offsets() throws -> [Int]? { try field().descriptor.properties.textSelection?.offsets }
        func shows(_ text: String) -> Bool { !backend.findWidgets { $0.descriptor.properties.text == text }.isEmpty }
        func tap(_ title: String) throws {
            backend.tap(try #require(backend.findWidgets { $0.descriptor.properties.title == title }.first?.handle))
            reconciler.flushIfNeeded()
        }
        #expect(try offsets() == [])
        backend.selectText(try field().handle, 1..<3)
        reconciler.flushIfNeeded()
        #expect(shows("selected 🙂"))
        try tap("Word")
        #expect(try offsets() == [4, 8] && shows("selected word"))
        backend.selectText(try field().handle, 3..<3)
        reconciler.flushIfNeeded()
        #expect(shows("selected at 2"))
        try tap("Shorten")
        #expect(try offsets() == [1, 1], "an index past the end is the end")
    }

    @Test("Suggestions show while a field is in use, and one fills it in")
    func suggestions() async throws {
        struct Root: View {
            @State var text = ""
            var body: some View {
                TextField("fruit", text: $text)
                    .textInputSuggestions(["apple", "apricot"].filter { text.isEmpty || $0.hasPrefix(text) }, id: \.self) {
                        Text(verbatim: "try " + $0).textInputCompletion($0)
                    }
            }
        }
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Root())
        func offered() -> [String] { backend.findWidgets { $0.descriptor.properties.text?.hasPrefix("try ") == true }.compactMap(\.descriptor.properties.text).sorted() }
        func field() throws -> MockBackend.WidgetRecord { try #require(backend.findFirst(kind: .textField)) }
        #expect(offered().isEmpty)
        backend.setFocused(try field().handle, isFocused: true)
        reconciler.flushIfNeeded()
        #expect(offered() == ["try apple", "try apricot"])
        backend.enterText(try field().handle, text: "apr")
        reconciler.flushIfNeeded()
        #expect(offered() == ["try apricot"])
        backend.tap(try #require(backend.findFirst(kind: .button)?.handle))
        reconciler.flushIfNeeded()
        #expect(try field().descriptor.properties.text == "apricot" && offered().isEmpty)
    }

    @Test("Suggestions show for a field that the app gives the focus")
    func suggestionsForFocusState() async throws {
        struct Root: View {
            @State var text = ""
            @FocusState var isUsed: Bool
            var body: some View {
                Button("Use") { isUsed = true }
                TextField("fruit", text: $text).focused($isUsed)
                    .textInputSuggestions(["apple"], id: \.self) { Text(verbatim: "try " + $0).textInputCompletion($0) }
            }
        }
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Root())
        func isOffered() -> Bool { !backend.findWidgets { $0.descriptor.properties.text == "try apple" }.isEmpty }
        backend.tap(try #require(backend.findFirst(kind: .button)?.handle))
        for _ in 0..<200 where !isOffered() {
            try await Task.sleep(for: .milliseconds(10))
            reconciler.flushIfNeeded()
        }
        #expect(isOffered())
    }

    @Test("Text can be selected, or not")
    func selectability() throws {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(VStack { Text(verbatim: "yes").textSelection(.enabled); Text(verbatim: "no").textSelection(.disabled) })
        let texts = backend.findWidgets { $0.descriptor.kind == .text }.sorted { $0.descriptor.properties.text! > $1.descriptor.properties.text! }
        #expect(texts.map(\.descriptor.properties.isTextSelectable) == [true, false])
        withExtendedLifetime(reconciler) {}
    }

    @Test("Text fields with a border can be capsules")
    func capsules() {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(VStack {
            TextField("a", text: .constant(""))
            TextField("b", text: .constant("")).textFieldStyle(.plain)
            SecureField("c", text: .constant(""))
            TextField("d", text: .constant("")).textInputBorderShape(.roundedRectangle)
        }.textInputBorderShape(.capsule))
        let fields = backend.findWidgets { [.textField, .secureField].contains($0.descriptor.kind) }.map(\.descriptor.properties)
        let styles = Dictionary(uniqueKeysWithValues: fields.map { ($0.placeholder ?? "", $0.textFieldStyleName ?? "") })
        #expect(styles == ["a": "capsule", "b": "plain", "c": "capsule", "d": ""])
        #expect(!TextInputBorderShape.capsule.path(in: CGRect(x: 0, y: 0, width: 40, height: 20)).contains(CGPoint(x: 1, y: 1)))
        #expect(TextInputBorderShape.capsule != .automatic && TextInputBorderShape.roundedRectangle != .automatic)
        withExtendedLifetime(reconciler) {}
    }
}
