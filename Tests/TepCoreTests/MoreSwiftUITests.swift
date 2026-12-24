import Foundation
import Testing
@testable import TepCore

@Suite("Parts of SwiftUI that need nothing new from the hosts")
@MainActor
struct MoreSwiftUITests {
    private struct Problem: Identifiable { let id: String }

    private struct AlertPage: View {
        @TepCore.State private var problem: Problem?
        var body: some View {
            Button("Break") { problem = Problem(id: "disk") }
                .alert(item: $problem) { Alert(title: Text(verbatim: "Broken " + $0.id)) }
        }
    }

    @Test("alert(item:) shows the alert of the item, and takes the item away when it closes")
    func alertItem() throws {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(AlertPage())
        func shown() -> String? { backend.widgets.values.first { $0.descriptor.kind == .alert && $0.descriptor.properties.isPresented == true }?.descriptor.properties.alertTitle }
        #expect(shown() == nil)
        try backend.tap(#require(backend.findFirst(kind: .button)).handle)
        #expect(shown() == "Broken disk")
        try backend.tap(#require(backend.findWidgets { $0.descriptor.kind == .button && $0.descriptor.properties.title == "OK" }.first).handle)
        #expect(shown() == nil)
    }

    private struct Stacked: LabeledContentStyle {
        func makeBody(configuration: Configuration) -> some View {
            VStack { configuration.content; LabeledContent(configuration) }.accessibilityIdentifier("stacked")
        }
    }

    @Test("A LabeledContentStyle draws every labeled content below it")
    func labeledContentStyle() {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(VStack { LabeledContent("Name", value: "Ada") }.labeledContentStyle(Stacked()))
        let texts = backend.findWidgets { $0.descriptor.kind == .text }.compactMap(\.descriptor.properties.text)
        #expect(texts.sorted() == ["Ada", "Ada", "Name"])
        #expect(backend.findWidgets { $0.descriptor.properties.accessibilityIdentifier == "stacked" }.count == 1)
    }

    private struct Field: View {
        @FocusState<String?>.Binding var focus: String?
        var body: some View {
            Button("Go") { focus = "name" }
            Text(verbatim: focus ?? "nowhere")
        }
    }

    private struct Fields: View {
        @FocusState private var focus: String?
        var body: some View { Field(focus: $focus) }
    }

    @Test("A child view changes the focus through FocusState.Binding")
    func focusBinding() throws {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Fields())
        try backend.tap(#require(backend.findFirst(kind: .button)).handle)
        #expect(!backend.findWidgets { $0.descriptor.properties.text == "name" }.isEmpty)
    }

    @Test("withAnimation runs its body off the main thread too, and puts the animation back")
    func animationAnywhere() async {
        #expect(await Task.detached { TepCore.withAnimation(.linear) { 7 } }.value == 7)
        let inside = TepCore.withAnimation(.linear(duration: 3)) { TepAnimationContext.shared.currentAnimation }
        #expect(inside?.duration == 3)
        #expect(TepAnimationContext.shared.currentAnimation == nil)
    }

    @Test("Older names mean the same")
    func olderNames() {
        var values = EnvironmentValues()
        values.sizeCategory = .accessibilityLarge
        #expect(values.dynamicTypeSize == .accessibility2)
        #expect(values.sizeCategory.isAccessibilityCategory && values.sizeCategory > .large)
        let stops = [Gradient.Stop(color: Color.red, location: 0), Gradient.Stop(color: Color.blue, location: 0.2)]
        #expect(LinearGradient(stops: stops, startPoint: .top, endPoint: .bottom).gradient.stops.map(\.location) == [0, 0.2])
        #expect(RoundedRectangle(cornerSize: CGSize(width: 4, height: 6)).cornerRadius == 4)
    }
}
