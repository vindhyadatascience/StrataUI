import Foundation
import Testing
@testable import TepCore

@Suite("Search suggestions") @MainActor
struct SearchSuggestionsTests {
    @Observable @MainActor
    fileprivate final class Model {
        var query = ""
        var searched: [String] = []
    }

    private struct Root: View {
        let model: Model
        var body: some View {
            List { Text(verbatim: "results for \(model.query)") }
                .searchable(text: Binding(get: { model.query }, set: { model.query = $0 }))
                .searchSuggestions {
                    ForEach(["apple", "apricot", "pear"].filter { $0.hasPrefix(model.query) }, id: \.self) { fruit in
                        Text(verbatim: "try \(fruit)").searchCompletion(fruit)
                    }
                }
                .onSubmit(of: .search) { model.searched.append(model.query) }
        }
    }

    private func texts(_ backend: MockBackend) -> Set<String> {
        Set(backend.widgets.values.compactMap(\.descriptor.properties.text).filter { $0.hasPrefix("try") })
    }

    @Test("They go when the search starts, and there is no panel without any")
    func submitting() throws {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        let model = Model()
        reconciler.mount(Root(model: model))
        let bar = try #require(backend.findFirst(kind: .searchBar)).handle
        let without = backend.widgets.count
        backend.setFocused(bar, isFocused: true)
        backend.enterText(bar, text: "ap")
        reconciler.flushIfNeeded()
        #expect(texts(backend) == ["try apple", "try apricot"])
        backend.tap(bar)
        reconciler.flushIfNeeded()
        #expect(texts(backend).isEmpty && backend.widgets.count == without)
        backend.enterText(bar, text: "x")
        reconciler.flushIfNeeded()
        #expect(model.query == "x" && backend.widgets.count == without)
    }

    @Test("They show while the field is used, follow the text, and complete it")
    func suggestions() async throws {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        let model = Model()
        reconciler.mount(Root(model: model))
        let bar = try #require(backend.findFirst(kind: .searchBar)).handle
        #expect(texts(backend).isEmpty)
        backend.setFocused(bar, isFocused: true)
        reconciler.flushIfNeeded()
        #expect(texts(backend) == ["try apple", "try apricot", "try pear"])
        backend.enterText(bar, text: "ap")
        reconciler.flushIfNeeded()
        #expect(texts(backend) == ["try apple", "try apricot"])

        // A click takes the focus away before it arrives.
        backend.setFocused(bar, isFocused: false)
        reconciler.flushIfNeeded()
        let button = try #require(backend.widgets.values.first { record in
            record.descriptor.kind == .button && record.children.contains { backend.widgets[$0]?.descriptor.properties.text == "try apricot" }
        })
        backend.tap(button.handle)
        reconciler.flushIfNeeded()
        #expect(model.query == "apricot" && model.searched == ["apricot"] && texts(backend).isEmpty)

        backend.setFocused(bar, isFocused: true)
        reconciler.flushIfNeeded()
        #expect(texts(backend) == ["try apricot"])
        backend.setFocused(bar, isFocused: false)
        for _ in 0..<200 where !texts(backend).isEmpty {
            try await Task.sleep(for: .milliseconds(50))
            reconciler.flushIfNeeded()
        }
        #expect(texts(backend).isEmpty)
    }
}
