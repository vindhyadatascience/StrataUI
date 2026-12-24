import Foundation
import Testing
@testable import TepCore

/// What a screen reader can do with a view.
@MainActor
@Suite("Screen reader actions")
struct ScreenReaderActionTests {
    private func mount<V: View>(_ view: V) -> (MockBackend, Reconciler) {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(view)
        return (backend, reconciler)
    }

    private func text(_ backend: MockBackend) throws -> MockBackend.WidgetRecord {
        try #require(backend.findWidgets { $0.descriptor.kind == .text }.first)
    }

    @Test("accessibilityActions takes the buttons that can be used, also in groups, conditions and ForEach")
    func actionsFromButtons() throws {
        struct Row: View {
            @State private var log = ""
            var body: some View {
                Text("row\(log)")
                    .accessibilityActions {
                        Button("Open") { log += " open" }
                        Button { log += " star" } label: { Label("Star", systemImage: "star") }
                        Button("Never") {}.disabled(true)
                        if log.isEmpty { Button("First") {} } else { Button("Later") {} }
                        ForEach(["A", "B"], id: \.self) { name in Button("Move to \(name)") { log += " \(name)" } }
                    }
                    .accessibilityActions(category: .edit) { Button("Delete", role: .destructive) { log = " gone" } }
                    .accessibilityAction(named: "Last") {}
            }
        }
        let (backend, reconciler) = mount(Row())
        defer { reconciler.unmount() }
        var row = try text(backend)
        #expect(row.descriptor.properties.accessibilityActions?.map(\.name) == ["Open", "Star", "First", "Move to A", "Move to B", "Delete", "Last"])
        backend.performAccessibilityAction(row.handle, at: 1)
        backend.performAccessibilityAction(row.handle, at: 4)
        row = try text(backend)
        #expect(row.descriptor.properties.text == "row star B")
        #expect(row.descriptor.properties.accessibilityActions?.map(\.name).contains("Later") == true)
        backend.performAccessibilityAction(row.handle, at: 5)
        #expect(try text(backend).descriptor.properties.text == "row gone")
    }

    @Test("Zooming and scrolling are actions, and the scroll status is the value")
    func zoomAndScroll() throws {
        var log: [String] = []
        let (backend, reconciler) = mount(
            Text("map")
                .accessibilityZoomAction { log.append("\($0.direction)") }
                .accessibilityScrollAction { log.append("\($0)") }
                .accessibilityScrollStatus("Page 2 of 5")
        )
        defer { reconciler.unmount() }
        let map = try text(backend)
        #expect(map.descriptor.properties.accessibilityActions?.map(\.name) == ["Zoom in", "Zoom out", ""])
        #expect(map.descriptor.properties.accessibilityValue == "Page 2 of 5")
        for (index, flag) in [(0, false), (1, false), (2, true), (2, false)] {
            backend.performAccessibilityAction(map.handle, at: index, increments: flag)
        }
        #expect(log == ["zoomIn", "zoomOut", "bottom", "top"])
    }

    @Test("Labels, hints and values that aren't enabled leave those there are")
    func enabled() throws {
        let (backend, reconciler) = mount(
            Text("text")
                .accessibilityLabel("inner").accessibilityHint("hint", isEnabled: true)
                .accessibilityLabel("outer", isEnabled: false).accessibilityValue("value", isEnabled: false)
        )
        defer { reconciler.unmount() }
        let properties = try text(backend).descriptor.properties
        #expect(properties.accessibilityLabel == "inner")
        #expect(properties.accessibilityHint == "hint")
        #expect(properties.accessibilityValue == nil)
    }

    @Test("accessibilityDefaultFocus asks for the screen reader's focus when the view comes")
    func defaultFocus() throws {
        enum Field: Hashable { case first, second }
        struct Form: View {
            @AccessibilityFocusState private var focus: Field?
            var body: some View {
                VStack {
                    Text("one").accessibilityFocused($focus, equals: .first)
                    Text("two").accessibilityFocused($focus, equals: .second)
                }
                .accessibilityDefaultFocus($focus, .second)
            }
        }
        let (backend, reconciler) = mount(Form())
        defer { reconciler.unmount() }
        let wanted = backend.findWidgets { $0.descriptor.kind == .text }.map { $0.descriptor.properties.accessibilityActions?.first?.name }
        #expect(wanted == ["false", "true"])
    }

    @Test("Rotors and the names for Apple's gestures are accepted")
    func accepted() throws {
        struct Mail: Identifiable { let id: Int, title: String }
        struct Unread: AccessibilityRotorContent {
            let mails: [Mail]
            var body: some AccessibilityRotorContent {
                ForEach(mails) { mail in AccessibilityRotorEntry(mail.title, id: mail.id) }
            }
        }
        struct Inbox: View {
            let mails = [Mail(id: 1, title: "Hello")]
            @Namespace private var names
            @Environment(\.legibilityWeight) private var weight
            var body: some View {
                Text(weight == .bold ? "bold" : "inbox")
                    .accessibilityRotor("Unread") {
                        ForEach(mails) { mail in
                            if mail.id > 0 { AccessibilityRotorEntry(mail.title, id: mail.id) }
                        }
                    }
                    .accessibilityRotor("Mine") { Unread(mails: mails) }
                    .accessibilityRotor(.headings, entries: mails, entryLabel: \.title)
                    .accessibilityRotorEntry(id: 1, in: names)
                    .accessibilityActivationPoint(.center)
                    .accessibilityDragPoint(.center, description: "Move")
                    .accessibilityDropPoint(.center, description: "Here")
                    .accessibilityDirectTouch(options: [.silentOnTouch])
                    .accessibilityRespondsToUserInteraction(false)
            }
        }
        let (backend, reconciler) = mount(Inbox().environment(\.legibilityWeight, .bold))
        defer { reconciler.unmount() }
        #expect(try text(backend).descriptor.properties.text == "bold")
    }
}
