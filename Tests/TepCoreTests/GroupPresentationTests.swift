import TepCore
import Testing

/// A presentation attached to several views at once: the first holds it, the rest stay beside it.
@Suite("Presentations attached to a group of views")
@MainActor
struct GroupPresentationTests {
    struct Page: View {
        @State private var extra = false
        @State private var asking = false

        var body: some View {
            Form {
                Section("Before") { Text("zero") }
                Group {
                    Section("One") { Button("More") { extra.toggle() } }
                    Section("Two") { Button("Ask") { asking = true } }
                    if extra { Section("Three") { Text("three") } }
                }
                .confirmationDialog("Leave?", isPresented: .constant(false)) { Button("Leave") {} }
                .alert("Delete?", isPresented: $asking) { Button("Delete") {} }
                Section("After") { Text("four") }
            }
        }
    }

    /// The form's rows by section title, looking inside presentations, and the alert's own children.
    private func rows(_ backend: MockBackend) -> [String] {
        func title(_ handle: WidgetHandle) -> String {
            let record = backend.widgets[handle]!
            let kind = record.descriptor.kind
            guard kind == .alert || kind == .confirmationDialog else { return record.descriptor.properties.title ?? "?" }
            return "\(kind)(" + record.children.map(title).joined(separator: ",") + ")"
        }
        return backend.findWidgets { $0.descriptor.kind == .form }.first!.children.map(title)
    }

    private func press(_ name: String, _ backend: MockBackend) {
        backend.tap(backend.findWidgets { $0.descriptor.kind == .button && $0.descriptor.properties.title == name }.first!.handle)
    }

    @Test("Every section stays in the form, in order, as sections come and go")
    func sectionsStayInTheForm() {
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Page())
        #expect(rows(backend) == ["Before", "alert(confirmationDialog(One))", "Two", "After"])
        press("More", backend)
        #expect(rows(backend) == ["Before", "alert(confirmationDialog(One))", "Two", "Three", "After"])
        press("More", backend)
        #expect(rows(backend) == ["Before", "alert(confirmationDialog(One))", "Two", "After"])
        // Presented: the alert gains its button, not the other sections.
        press("Ask", backend)
        #expect(rows(backend) == ["Before", "alert(confirmationDialog(One),Delete)", "Two", "After"])
    }

    @Test("A menu or sheet attached to one view holds just that view")
    func oneViewIsUnchanged() {
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(VStack {
            Text("a").contextMenu { Button("b") {} }
            Text("c").sheet(isPresented: .constant(true)) { Text("d"); Text("e") }
        })
        #expect(backend.findWidgets { $0.descriptor.kind == .contextMenu }.first!.children.count == 2)
        let sheet = backend.findWidgets { $0.descriptor.kind == .sheet }.first!
        #expect(sheet.children.count == 2) // c, and a stack of d and e
        #expect(backend.widgets[sheet.children[1]]?.children.count == 2)
        #expect(backend.findWidgets { $0.descriptor.kind == .vStack }.first!.children.count == 2)
    }
}
