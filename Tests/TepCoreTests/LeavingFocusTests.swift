import Testing
@testable import TepCore

@Suite("The focus of a view that goes away")
@MainActor
struct LeavingFocusTests {
    private struct Page: View {
        @FocusState private var one: Bool
        @FocusState private var many: String?
        @State private var isGone = false
        @State private var isSwapped = false

        var body: some View {
            VStack {
                if !isGone {
                    TextField("one", text: .constant("")).focused($one)
                    TextField("a", text: .constant("")).focused($many, equals: "a")
                }
                if isSwapped { TextField("new", text: .constant("")).focused($many, equals: "b") }
                else { TextField("old", text: .constant("")).focused($many, equals: "b") }
                Text("one \(one), many \(many ?? "none")")
                Button("remove") { isGone.toggle() }
                Button("swap") { isSwapped.toggle() }
                Button("remove and go on") { isGone = true; many = "b" }
            }
        }
    }

    private let backend = MockBackend(autoFlush: true)

    private func field(_ name: String) throws -> WidgetHandle {
        try #require(backend.findWidgets { $0.descriptor.properties.placeholder == name }.first).handle
    }

    private func press(_ title: String, _ reconciler: Reconciler) throws {
        backend.tap(try #require(backend.findWidgets { $0.descriptor.properties.title == title }.first).handle)
        reconciler.flushIfNeeded()
    }

    private func shows(_ text: String) -> Bool {
        !backend.findWidgets { $0.descriptor.properties.text == text }.isEmpty
    }

    @Test("Its state becomes false, and stays so when it is back")
    func removed() throws {
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Page())
        backend.setFocused(try field("one"), isFocused: true)
        reconciler.flushIfNeeded()
        #expect(shows("one true, many none"))
        try press("remove", reconciler)
        #expect(shows("one false, many none"))
        try press("remove", reconciler)
        #expect(shows("one false, many none"))
        backend.setFocused(try field("a"), isFocused: true)
        reconciler.flushIfNeeded()
        #expect(shows("one false, many a"))
        try press("remove", reconciler)
        #expect(shows("one false, many none"))
    }

    @Test("Another view with the same state doesn't take it over")
    func swapped() throws {
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Page())
        backend.setFocused(try field("old"), isFocused: true)
        reconciler.flushIfNeeded()
        #expect(shows("one false, many b"))
        try press("swap", reconciler)
        #expect(shows("one false, many none"))
        #expect(backend.findWidgets { $0.descriptor.properties.isFocused == true }.isEmpty)
    }

    @Test("The app can move it on in the same update")
    func movedOn() throws {
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Page())
        backend.setFocused(try field("a"), isFocused: true)
        reconciler.flushIfNeeded()
        try press("remove and go on", reconciler)
        #expect(shows("one false, many b"))
        #expect(backend.findWidgets { $0.descriptor.properties.isFocused == true }.map(\.descriptor.properties.placeholder) == ["old"])
    }
}
