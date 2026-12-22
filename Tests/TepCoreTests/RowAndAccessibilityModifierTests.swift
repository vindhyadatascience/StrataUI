import Testing
@testable import TepCore

@Suite("Row separators, accessibility elements, truncation and detents") @MainActor
struct RowAndAccessibilityModifierTests {
    private func properties<V: View>(of view: V, _ kind: WidgetKind) throws -> WidgetProperties {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(view)
        return try #require(backend.findFirst(kind: kind)).descriptor.properties
    }

    @Test("Traits add up; an ignored element keeps its text unless it has a label")
    func traits() throws {
        let title = try properties(of: Text("A").accessibilityAddTraits(.isHeader).accessibilityAddTraits(.isSelected), .text)
        #expect(title.accessibilityTraits == [.isHeader, .isSelected])
        let ignored = HStack { Text("A") }.accessibilityElement()
        #expect(try !properties(of: ignored, .hStack).readsOnlyItsLabel)
        #expect(try properties(of: ignored.accessibilityLabel("B"), .hStack).readsOnlyItsLabel)
    }

    @Test("listRowSeparator applies to the edges given, on the row's outermost widget")
    func separators() throws {
        let both = try properties(of: Text("A").listRowSeparator(.hidden), .text)
        #expect(both.hidesSeparatorAbove == true && both.hidesSeparatorBelow == true)
        let top = try properties(of: Text("A").listRowSeparator(.hidden, edges: .top), .text)
        #expect(top.hidesSeparatorAbove == true && top.hidesSeparatorBelow == nil)
        let boxed = Text("A").background(.red).padding(4).background(.blue).listRowSeparator(.hidden)
        #expect(try properties(of: boxed, .group).hidesSeparatorBelow == true)
        #expect(try properties(of: boxed, .text).hidesSeparatorBelow == nil)
    }

    @Test("Truncation is inherited, and detents stay on the content's outermost widget")
    func truncationAndDetents() throws {
        let text = try properties(of: VStack { Text("A") }.truncationMode(.middle), .text)
        #expect(text.truncationMode == .middle)
        #expect(try properties(of: VStack { Text("A") }.minimumScaleFactor(0.5), .text).minimumScaleFactor == 0.5)
        let boxed = Text("A").background(.red).padding(4).background(.blue).presentationDetents([.medium, .height(200)])
        let detents = try #require(try properties(of: boxed, .group).presentationDetents)
        #expect(Set(detents.compactMap(\.screenFraction)) == [0.5] && detents.compactMap(\.fixedHeight) == [200])
    }

    @Test("controlSize reaches the buttons inside, and the nearest one wins")
    func controlSize() throws {
        #expect(try properties(of: VStack { Button("A") {} }.controlSize(.large), .button).controlSize == .large)
        #expect(try properties(of: VStack { Button("A") {}.controlSize(.mini) }.controlSize(.large), .button).controlSize == .mini)
    }

    @Test("Field, scrolling and row modifiers reach the widgets they are for")
    func inputs() throws {
        let form = VStack { TextField("A", text: .constant("")) }.submitLabel(.next).textContentType(.emailAddress)
        let field = try properties(of: form, .textField)
        #expect(field.submitLabel == .next && field.textContentType == "emailAddress")
        #expect(try properties(of: VStack { Text("A") }.textSelection(.enabled), .text).isTextSelectable == true)
        let scroll = VStack { ScrollView { Text("A") } }.scrollDismissesKeyboard(.immediately)
        #expect(try properties(of: scroll, .scrollView).scrollDismissesKeyboard == .immediately)
        #expect(try properties(of: Text("A").toolbar(.hidden, for: .navigationBar), .text).navigationBarHidden == true)
        #expect(try properties(of: Text("A").toolbar(.hidden, for: .tabBar), .text).navigationBarHidden == nil)
        #expect(try properties(of: Text("A").listRowBackground(Color.red), .text).listRowBackground == Color.red.value)
    }

    @Test("sensoryFeedback asks for one vibration per change that qualifies")
    func feedback() throws {
        final class Model: ObservableObject { @Published var count = 0 }
        struct Screen: View {
            @ObservedObject var model: Model
            var body: some View {
                Text("\(model.count)").sensoryFeedback(.success, trigger: model.count) { $1.isMultiple(of: 2) }
            }
        }
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        let model = Model()
        reconciler.mount(Screen(model: model))
        func latest() throws -> SensoryFeedbackRequest? {
            reconciler.flushIfNeeded()
            return try #require(backend.findFirst(kind: .text)).descriptor.properties.sensoryFeedback
        }
        #expect(try latest() == nil)
        model.count = 1
        #expect(try latest() == nil)
        model.count = 2
        #expect(try latest() == SensoryFeedbackRequest(kind: .success, number: 1))
        model.count = 4
        #expect(try latest()?.number == 2)
    }
}
