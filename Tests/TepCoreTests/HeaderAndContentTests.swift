import Testing
@testable import TepCore

@MainActor
@Suite("Prominent headers and more for screen readers")
struct HeaderAndContentTests {
    private func shown(_ view: some View) -> [WidgetProperties] {
        let backend = MockBackend(autoFlush: true), reconciler = Reconciler(backend: backend)
        defer { reconciler.unmount() }
        reconciler.mount(view)
        return backend.widgets.values.map(\.descriptor.properties)
    }

    @Test("A prominent header is larger, with a title or a view, and only in a list")
    func headers() throws {
        func size(_ view: some View) -> Double? { shown(view).first { $0.text == "Fruit" }?.font.map { Double($0.pointSize) } }
        let large = Double(Font.title3.pointSize)
        #expect(size(List { Section("Fruit") { Text("Apple") } }.headerProminence(.increased)) == large)
        #expect(size(List { Section { Text("Apple") } header: { Text("Fruit") }.headerProminence(.increased) }) == large)
        #expect(size(List { Section { Text("Apple") } header: { Text("Fruit") } }) != large)
        #expect(shown(List { Section("Fruit") { Text("Apple") } }).contains { $0.title == "Fruit" }, "the platform's own")
    }

    @Test("Custom content is read with the view if it is important, and else is there on request")
    func content() throws {
        func first(_ view: some View) throws -> WidgetProperties { try #require(shown(view).first { $0.text == "Rex" }) }
        let both = try first(Text("Rex").accessibilityValue("a dog").accessibilityCustomContent("Color", "brown", importance: .high))
        #expect(both.accessibilityValue == "a dog, Color, brown")
        let two = try first(Text("Rex").accessibilityCustomContent("Color", "brown", importance: .high).accessibilityCustomContent("Age", "3", importance: .high))
        #expect(two.accessibilityValue == "Color, brown, Age, 3")
        let quiet = try first(Text("Rex").accessibilityCustomContent("Age", "3"))
        #expect(quiet.accessibilityHint == "Age, 3" && quiet.accessibilityValue == nil)
        let none = try first(Text("Rex").accessibilityCustomContent(AccessibilityCustomContentKey("Age"), nil as Text?))
        #expect(none.accessibilityHint == nil)
    }
}
