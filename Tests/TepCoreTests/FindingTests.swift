import Foundation
import Testing
@testable import TepCore

@MainActor
@Suite("The find bar")
struct FindingTests {
    private final class Page: TepCore.ObservableObject {
        @TepCore.Published var text = "One apple, two Apples"
        @TepCore.Published var rich = AttributedString("a red pear")
        @TepCore.Published var isFinding = false
        var selected: TextSelection?
    }

    private struct Root: View {
        @ObservedObject var page: Page
        var isRich = false
        var cannotFind = false
        var cannotReplace = false

        var body: some View {
            Group {
                if isRich {
                    TextEditor(text: $page.rich)
                } else {
                    TextEditor(text: $page.text, selection: Binding(get: { page.selected }, set: { page.selected = $0 }))
                }
            }
            .replaceDisabled(cannotReplace)
            .findDisabled(cannotFind)
            .findNavigator(isPresented: $page.isFinding)
        }
    }

    @MainActor
    private struct Shown {
        let backend = MockBackend(autoFlush: true)
        let reconciler: Reconciler

        init(_ root: Root) {
            reconciler = Reconciler(backend: backend)
            reconciler.mount(root)
        }

        func editor() throws -> MockBackend.WidgetRecord { try #require(backend.findFirst(kind: .textEditor)) }
        /// The marked parts; the current one in brackets.
        func marked() throws -> [String] {
            try (editor().descriptor.properties.textRuns ?? []).filter { $0.backgroundColor != nil }
                .map { $0.backgroundColor?.green == 0.6 ? "[\($0.text)]" : $0.text }
        }
        func selected() throws -> [Int] { try editor().descriptor.properties.textSelection?.offsets ?? [] }
        func shows(_ text: String) -> Bool { !backend.findWidgets { $0.descriptor.properties.text == text }.isEmpty }
        func fields() -> [MockBackend.WidgetRecord] { backend.findWidgets { $0.descriptor.kind == .textField } }

        func press(_ title: String) throws {
            let button = try #require(backend.findWidgets { $0.descriptor.kind == .button && ($0.descriptor.properties.title == title || $0.descriptor.properties.accessibilityLabel == title) }.first, "\(title)")
            backend.tap(button.handle)
            reconciler.flushIfNeeded()
        }

        func type(_ text: String, in placeholder: String) throws {
            let field = try #require(fields().first { $0.descriptor.properties.placeholder == placeholder || $0.descriptor.properties.title == placeholder })
            backend.enterText(field.handle, text: text)
            reconciler.flushIfNeeded()
        }

        func wait(until isSo: () -> Bool) async {
            for _ in 0..<500 where !isSo() {
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(10))
            }
        }
    }

    @Test("It marks what it finds, and goes from one to the next and around")
    func find() async throws {
        let page = Page(), shown = Shown(Root(page: page))
        #expect(shown.fields().isEmpty)
        page.isFinding = true
        await shown.wait { shown.fields().count == 2 }
        #expect(shown.fields().count == 2)
        try shown.type("APPLE", in: "Find")
        #expect(try shown.marked() == ["[apple]", "Apple"])
        #expect(try shown.selected() == [4, 9])
        #expect(shown.shows("1 of 2"))
        try shown.press("Next")
        #expect(try shown.marked() == ["apple", "[Apple]"] && shown.selected() == [15, 20])
        try shown.press("Next")
        #expect(try shown.selected() == [4, 9])
        try shown.press("Previous")
        #expect(try shown.selected() == [15, 20] && shown.shows("2 of 2"))
        // From where the person put the cursor.
        shown.backend.selectText(try shown.editor().handle, 0..<0)
        shown.reconciler.flushIfNeeded()
        try shown.press("Next")
        #expect(try shown.selected() == [4, 9])
        try shown.type("plum", in: "Find")
        #expect(try shown.marked().isEmpty && shown.shows("No results"))
        try shown.press("Done")
        #expect(!page.isFinding && shown.fields().isEmpty)
        #expect(try shown.editor().descriptor.properties.textRuns == nil)
    }

    @Test("It replaces one and goes on behind it, or all, and follows a text that changes")
    func replace() async throws {
        let page = Page(), shown = Shown(Root(page: page))
        page.isFinding = true
        await shown.wait { shown.fields().count == 2 }
        try shown.type("apple", in: "Find")
        try shown.type("apple 🍏", in: "Replace with")
        try shown.press("Replace")
        #expect(page.text == "One apple 🍏, two Apples")
        #expect(try shown.marked() == ["apple", "[Apple]"])
        try shown.press("All")
        #expect(page.text == "One apple 🍏 🍏, two apple 🍏s")
        shown.backend.enterText(try shown.editor().handle, text: "an apple")
        await shown.wait { shown.shows("1 of 1") }
        #expect(shown.shows("1 of 1"))
    }

    @Test("It can be turned off, all of it or replacing")
    func disabled() async throws {
        let page = Page(), shown = Shown(Root(page: page, cannotReplace: true))
        page.isFinding = true
        await shown.wait { shown.fields().count == 1 }
        #expect(shown.fields().count == 1)
        let none = Shown(Root(page: page, cannotFind: true))
        for _ in 0..<5 { try await Task.sleep(for: .milliseconds(10)); none.reconciler.flushIfNeeded() }
        #expect(none.fields().isEmpty)
    }

    @Test("Text keeps its attributes under a mark and in a replacement")
    func rich() async throws {
        let page = Page()
        let red = try #require(page.rich.range(of: "red"))
        page.rich[red].font = TepCore.Font.system(size: 30)
        let shown = Shown(Root(page: page, isRich: true))
        page.isFinding = true
        await shown.wait { shown.fields().count == 2 }
        try shown.type("red p", in: "Find")
        let marked = try #require(shown.editor().descriptor.properties.textRuns)
        #expect(marked.map(\.text) == ["a ", "red", " p", "ear"])
        #expect(marked.map { $0.backgroundColor != nil } == [false, true, true, false])
        #expect(marked.map { $0.pointSize == 30 } == [false, true, false, false])
        try shown.type("red", in: "Find")
        try shown.type("green", in: "Replace with")
        try shown.press("Replace")
        #expect(String(page.rich.characters) == "a green pear")
        let green = try #require(page.rich.range(of: "green"))
        #expect(page.rich[green].font == TepCore.Font.system(size: 30))
    }

    @Test("A view finds the bar around it")
    func context() {
        struct Inner: View {
            @Environment(\.findContext) private var context
            var body: some View {
                Button("\(context == nil ? "none" : context!.supportsReplace ? "replaces" : "finds")") { context?.isPresented?.wrappedValue = true }
            }
        }
        let page = Page(), backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
        reconciler.mount(VStack {
            Inner()
            Inner().replaceDisabled().findNavigator(isPresented: Binding(get: { page.isFinding }, set: { page.isFinding = $0 }))
        })
        let buttons = backend.findWidgets { $0.descriptor.kind == .button }
        #expect(buttons.compactMap(\.descriptor.properties.title).sorted() == ["finds", "none"])
        for button in buttons { backend.tap(button.handle) }
        #expect(page.isFinding)
    }
}
