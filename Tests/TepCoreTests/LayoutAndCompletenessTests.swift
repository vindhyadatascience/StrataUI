import Foundation
import Testing
@testable import TepCore

private struct DiagonalStaggerLayout: Layout {
    let stepX: CGFloat
    let stepY: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
        _ = proposal
        return CGSize(
            width: CGFloat(max(1, subviews.count)) * stepX + 80,
            height: CGFloat(max(1, subviews.count)) * stepY + 30
        )
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
        _ = proposal
        for (index, subview) in subviews.enumerated() {
            subview.place(
                at: CGPoint(x: bounds.minX + CGFloat(index) * stepX, y: bounds.minY + CGFloat(index) * stepY),
                anchor: .topLeading,
                proposal: .unspecified
            )
        }
    }
}

private struct TotalScorePreferenceKey: PreferenceKey {
    static let defaultValue: Int = 0
    static func reduce(value: inout Int, nextValue: () -> Int) {
        value += nextValue()
    }
}

private struct ActiveDocumentTitleKey: FocusedValueKey {
    typealias Value = String
}

private struct ActiveEditorTextBindingKey: FocusedValueKey {
    typealias Value = Binding<String>
}

private extension FocusedValues {
    var activeDocumentTitle: String? {
        get { self[ActiveDocumentTitleKey.self] }
        set { self[ActiveDocumentTitleKey.self] = newValue }
    }

    var activeEditorText: Binding<String>? {
        get { self[ActiveEditorTextBindingKey.self] }
        set { self[ActiveEditorTextBindingKey.self] = newValue }
    }
}

private struct SampleTextDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.plainText] }
    var text: String

    init(text: String = "Initial") {
        self.text = text
    }

    init(configuration: ReadConfiguration) throws {
        self.text = configuration.file.regularFileContents.flatMap { String(data: $0, encoding: .utf8) } ?? ""
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(text.utf8))
    }
}

private struct OutlineNode: Identifiable {
    let id: String
    let title: String
    let children: [OutlineNode]?
}

@Suite("Layout Execution, ViewThatFits, PreferenceKey, FocusedValue & Pass 11 Completeness (strata-epf, strata-9qg)", .serialized)
struct LayoutAndCompletenessTests {

    @Test("Custom Layout executes sizeThatFits & placeSubviews and AnyLayout switches stack kinds")
    @MainActor
    func customLayoutAndAnyLayoutExecution() throws {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)

        reconciler.mount(
            DiagonalStaggerLayout(stepX: 40, stepY: 20) {
                Text("First")
                Text("Second")
                Text("Third")
            }
        )

        let texts = backend.widgets.values.filter { $0.descriptor.kind == .text }
        #expect(texts.count == 3)
        let first = try #require(texts.first { $0.descriptor.properties.text == "First" })
        let second = try #require(texts.first { $0.descriptor.properties.text == "Second" })
        let third = try #require(texts.first { $0.descriptor.properties.text == "Third" })
        #expect(first.descriptor.properties.offsetX == 0 && first.descriptor.properties.offsetY == 0)
        #expect(second.descriptor.properties.offsetX == 40 && second.descriptor.properties.offsetY == 20)
        #expect(third.descriptor.properties.offsetX == 80 && third.descriptor.properties.offsetY == 40)

        let vLayout = AnyLayout(VStackLayout(spacing: 12))
        let vBackend = MockBackend(autoFlush: true)
        let vReconciler = Reconciler(backend: vBackend)
        vReconciler.mount(vLayout { Text("A"); Text("B") })
        #expect(vBackend.widgets.values.contains { $0.descriptor.kind == .vStack && $0.descriptor.properties.spacing == 12 })

        let hLayout = AnyLayout(HStackLayout(spacing: 6))
        let hBackend = MockBackend(autoFlush: true)
        let hReconciler = Reconciler(backend: hBackend)
        hReconciler.mount(hLayout { Text("A"); Text("B") })
        #expect(hBackend.widgets.values.contains { $0.descriptor.kind == .hStack && $0.descriptor.properties.spacing == 6 })
    }

    @Test("ViewThatFits selects first candidate fitting available width and falls back when constrained")
    @MainActor
    func sizeAwareViewThatFits() {
        let wideBackend = MockBackend(autoFlush: true)
        let wideReconciler = Reconciler(backend: wideBackend)
        wideReconciler.mount(
            ViewThatFits(in: .horizontal) {
                Text("Wide Variant").frame(width: 400, height: 30)
                Text("Compact Variant").frame(width: 90, height: 30)
            }
            .frame(width: 500)
        )
        #expect(wideBackend.widgets.values.contains { $0.descriptor.properties.text == "Wide Variant" })
        #expect(!wideBackend.widgets.values.contains { $0.descriptor.properties.text == "Compact Variant" })

        let narrowBackend = MockBackend(autoFlush: true)
        let narrowReconciler = Reconciler(backend: narrowBackend)
        narrowReconciler.mount(
            ViewThatFits(in: .horizontal) {
                Text("Wide Variant").frame(width: 400, height: 30)
                Text("Compact Variant").frame(width: 90, height: 30)
            }
            .frame(width: 120)
        )
        #expect(!narrowBackend.widgets.values.contains { $0.descriptor.properties.text == "Wide Variant" })
        #expect(narrowBackend.widgets.values.contains { $0.descriptor.properties.text == "Compact Variant" })
    }

    @Test("PreferenceKey bubbles upward across sibling subtrees into onPreferenceChange and overlayPreferenceValue")
    @MainActor
    func preferenceKeyUpwardBubbling() {
        var observedScores: [Int] = []
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)

        reconciler.mount(
            VStack {
                Text("Item A").preference(key: TotalScorePreferenceKey.self, value: 15)
                Text("Item B").preference(key: TotalScorePreferenceKey.self, value: 27)
            }
            .overlayPreferenceValue(TotalScorePreferenceKey.self) { total in
                Text("Total=\(total)")
            }
            .onPreferenceChange(TotalScorePreferenceKey.self) { total in
                observedScores.append(total)
            }
        )

        #expect(observedScores == [42])
        #expect(backend.widgets.values.contains { $0.descriptor.properties.text == "Total=42" })
    }

    @Test("@FocusedValue and @FocusedBinding read and mutate live focused values and clean up on unmount")
    @MainActor
    func focusedValueAndBindingLiveRouting() {
        struct InspectorReader: View {
            @FocusedValue(\.activeDocumentTitle) var title
            @FocusedBinding(\.activeEditorText) var editorText

            var body: some View {
                VStack {
                    Text("Doc:\(title ?? "none")")
                    Button("Append") {
                        editorText = (editorText ?? "") + "!"
                    }
                }
            }
        }

        var backingText = "Hello"
        let binding = Binding(get: { backingText }, set: { backingText = $0 })
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)

        reconciler.mount(
            VStack {
                Text("Editor")
                    .focusedValue(\.activeDocumentTitle, "Report.md")
                    .focusedValue(\.activeEditorText, binding)
                InspectorReader()
            }
        )

        #expect(backend.widgets.values.contains { $0.descriptor.properties.text == "Doc:Report.md" })
        let appendBtn = backend.widgets.values.first { $0.descriptor.kind == .button && $0.descriptor.properties.title == "Append" }
        #expect(appendBtn != nil)
        backend.tap(appendBtn!.handle)
        #expect(backingText == "Hello!")

        reconciler.unmount()
        #expect(FocusedValuesStore.shared.values.activeDocumentTitle == nil)

        // Views that go without being unmounted offer nothing either, nor do those that get their addresses.
        for index in 0..<50 {
            let dropped = Reconciler(backend: MockBackend())
            dropped.mount(Text("Editor").focusedValue(\.activeDocumentTitle, "Dropped"))
            if index.isMultiple(of: 2) { dropped.unmount() }
        }
        #expect(FocusedValuesStore.shared.values.activeDocumentTitle == nil)
    }

    @Test("OutlineGroup, MultiDatePicker, RenameButton, DocumentGroup & MenuBarExtra work end-to-end")
    @MainActor
    func pass11ScenesAndControls() throws {
        // 1. OutlineGroup recursive tree
        let tree = [
            OutlineNode(
                id: "root",
                title: "Folder",
                children: [
                    OutlineNode(id: "leaf1", title: "File A", children: nil),
                    OutlineNode(id: "leaf2", title: "File B", children: nil),
                ]
            )
        ]
        var selectedDates: Set<DateComponents> = []
        let datesBinding = Binding(get: { selectedDates }, set: { selectedDates = $0 })
        var renamedCount = 0

        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(
            VStack {
                OutlineGroup(tree, children: \.children) { node in
                    Text(node.title)
                }
                MultiDatePicker("Event Dates", selection: datesBinding)
                RenameButton()
                    .renameAction {
                        renamedCount += 1
                    }
            }
        )

        // A branch starts collapsed, as in SwiftUI; opening it shows its children.
        let folder = try #require(backend.widgets.values.first { $0.descriptor.kind == .disclosureGroup })
        #expect(!backend.widgets.values.contains { $0.descriptor.properties.text == "File A" })
        backend.setToggle(folder.handle, isOn: true)
        #expect(backend.widgets.values.contains { $0.descriptor.properties.text == "File A" })
        // The days of a month, each a button that chooses it or takes it back.
        let day = try #require(backend.widgets.values.first { $0.descriptor.properties.text == "15" })
        let tappable = try #require(
            backend.widgets.values.first { $0.descriptor.properties.gestureKind == "tap" && $0.children.contains(day.handle) }
        )
        backend.tap(tappable.handle)
        #expect(selectedDates.map(\.day) == [15] && selectedDates.first?.month == Calendar.current.component(.month, from: Date()))
        backend.tap(tappable.handle)
        #expect(selectedDates.isEmpty)

        let renameBtn = try #require(
            backend.widgets.values.first { $0.descriptor.kind == .button && $0.descriptor.properties.title == "Rename" }
        )
        backend.tap(renameBtn.handle)
        #expect(renamedCount == 1)

        // 2. DocumentGroup & MenuBarExtra scenes
        let docScene = DocumentGroup(newDocument: { SampleTextDocument(text: "Draft") }) { config in
            Text(config.document.text)
        }
        let docBackend = MockBackend(autoFlush: true)
        let docReconciler = Reconciler(backend: docBackend)
        docReconciler.mount(docScene.makeRootView())
        #expect(docBackend.widgets.values.contains { $0.descriptor.properties.text == "Draft" })

        let extraScene = MenuBarExtra("Status", systemImage: "menubar.rectangle") {
            Button("Quit") {}
        }
        .menuBarExtraStyle(.menu)
        #expect(extraScene.title == "Status")
        #expect(extraScene.systemImage == "menubar.rectangle")
    }
}
