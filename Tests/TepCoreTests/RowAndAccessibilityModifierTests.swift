import Testing
@testable import TepAndroid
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

    @Test("Outer modifiers win over inner ones about traits; headings have levels; priorities are sent")
    func removedTraits() throws {
        #expect(try properties(of: Text("A").accessibilityAddTraits([.isHeader, .isSelected]).accessibilityRemoveTraits(.isHeader), .text)
            .accessibilityTraits == .isSelected)
        #expect(try properties(of: Text("A").accessibilityRemoveTraits(.isHeader).accessibilityAddTraits(.isHeader), .text)
            .accessibilityTraits == .isHeader)
        let heading = try properties(of: Text("A").accessibilityHeading(.h3).accessibilitySortPriority(2), .text)
        #expect(heading.accessibilityTraits == .isHeader && heading.headingLevel == 3 && heading.accessibilitySortPriority == 2)
    }

    @Test("A direction set for part of an app reaches every widget in it, and no others")
    func layoutDirection() {
        struct Direction: View {
            @Environment(\.layoutDirection) private var direction
            var body: some View { Text(verbatim: direction.rawValue) }
        }
        let backend = MockBackend()
        Reconciler(backend: backend).mount(VStack {
            Text("outside")
            HStack { Text("inside"); Direction() }.environment(\.layoutDirection, .rightToLeft)
        })
        func direction(_ kind: WidgetKind, _ text: String? = nil) -> LayoutDirection? {
            backend.findWidgets { $0.descriptor.kind == kind && $0.descriptor.properties.text == text }.first?.descriptor.properties.layoutDirection
        }
        #expect(direction(.vStack) == nil && direction(.text, "outside") == nil)
        #expect(direction(.hStack) == .rightToLeft && direction(.text, "inside") == .rightToLeft && direction(.text, "rightToLeft") == .rightToLeft)
    }

    @Test("Menus follow button styles, and menuStyle can take their border; a page can ask for a large title")
    func menuStylesAndLargeTitles() throws {
        let menu = Menu("M") { Button("A") {} }
        #expect(try properties(of: menu, .menu).buttonStyleName == nil)
        #expect(try properties(of: VStack { menu }.buttonStyle(.borderedProminent), .menu).buttonStyleName == "borderedProminent")
        #expect(try properties(of: VStack { menu }.buttonStyle(.borderedProminent).menuStyle(.borderlessButton), .menu).buttonStyleName == "borderless")
        #expect(try properties(of: menu.menuStyle(.button).buttonStyle(.plain), .menu).buttonStyleName == "plain")
        #expect(try properties(of: Text("A").navigationTitle("T").navigationBarTitleDisplayMode(.large), .text).hasLargeTitle == true)
        #expect(try properties(of: Text("A").navigationBarTitle("T", displayMode: .inline), .text).hasLargeTitle == false)
        #expect(try properties(of: Text("A").toolbarTitleDisplayMode(.automatic), .text).hasLargeTitle == nil)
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

private struct ActionRow: View {
    @State private var count = 1
    var body: some View {
        Text("count \(count)")
            .accessibilityAction(named: "Double") { count *= 2 }
            .accessibilityAdjustableAction { count += $0 == .increment ? 1 : -1 }
            .accessibilityAction(.escape) { count = 0 }
    }
}

@Suite("Screen reader actions") @MainActor
struct AccessibilityActionTests {
    @Test("Actions run with the view's current state")
    func actions() throws {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(ActionRow())
        let text = try #require(backend.findFirst(kind: .text)).handle
        let kinds = backend.widgets[text]?.descriptor.properties.accessibilityActions?.map(\.kind)
        #expect(kinds == [.named, .adjustable, .escape])
        func perform(_ index: Int, _ increments: Bool = false) -> String? {
            backend.performAccessibilityAction(text, at: index, increments: increments)
            reconciler.flushIfNeeded()
            return backend.widgets[text]?.descriptor.properties.text
        }
        #expect(perform(0) == "count 2")
        #expect(perform(0) == "count 4")
        #expect(perform(1, true) == "count 5")
        #expect(perform(1) == "count 4")
        #expect(perform(2) == "count 0")
    }

    @Test("Android hears them by place")
    func android() throws {
        let backend = ComposeBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(ActionRow())
        let batch = try #require(String(data: backend.drainEncodedBatchJSON(), encoding: .utf8))
        #expect(batch.contains(#""accessibilityActions":["named:Double","adjustable","escape"]"#))
        let root = try #require(backend.currentRoot)
        try backend.applyInboundEventJSON(Data(#"{"type":"accessibilityAction","handle":\#(root.rawValue),"intValue":1,"boolValue":true}"#.utf8))
        reconciler.flushIfNeeded()
        #expect(try #require(String(data: backend.drainEncodedBatchJSON(), encoding: .utf8)).contains("count 2"))
    }
}
