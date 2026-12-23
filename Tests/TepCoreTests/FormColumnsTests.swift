import Testing
@testable import TepCore

@Suite("formStyle(.columns)") @MainActor
struct FormColumnsTests {
    private struct Settings: View {
        var style = FormStyleDescriptor.columns
        var body: some View {
            Form {
                TextField("Name", text: .constant("Ada"))
                TextField("Mail", text: .constant(""), prompt: Text("you@example.com")).disabled(true)
                Section("Look") {
                    Picker("Color", selection: .constant("red")) { Text("red").tag("red") }
                    LabeledContent("Version", value: "1.2")
                    Toggle("Sounds", isOn: .constant(true))
                }
                ForEach([1, 2], id: \.self) { Text("note \($0)") }
                HStack { TextField("Inside", text: .constant("")) }
            }
            .formStyle(style)
        }
    }

    /// The rows as "label | control".
    private func rows(_ backend: MockBackend) -> [String] {
        func describe(_ handle: WidgetHandle) -> String {
            guard let widget = backend.widgets[handle] else { return "?" }
            let p = widget.descriptor.properties
            if widget.descriptor.kind == .text { return p.text ?? "" }
            let inside = widget.children.map(describe).joined(separator: " ")
            return "\(widget.descriptor.kind)" + (p.labelsHidden == true ? "" : "(\(p.title ?? p.placeholder ?? ""))") + (inside.isEmpty ? "" : "[\(inside)]")
        }
        let grid = backend.widgets.values.first { $0.descriptor.kind == .grid }
        return (grid?.children ?? []).map { row in backend.widgets[row]!.children.map(describe).joined(separator: " | ") }
    }

    @Test("Controls are in a column after their labels, and other views in it too")
    func columns() throws {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Settings())
        #expect(backend.widgets.values.allSatisfy { $0.descriptor.kind != .form && $0.descriptor.kind != .section })
        #expect(rows(backend) == [
            "Name | textField", "Mail | textField", " | Look", "Color | picker", "Version | 1.2",
            " | toggle(Sounds)", " | note 1", " | note 2", " | hStack()[textField(Inside)]",
        ], "\(rows(backend))")
        let fields = backend.widgets.values.map(\.descriptor).filter { $0.kind == .textField }.map(\.properties)
        let name = try #require(fields.first { $0.text == "Ada" })
        #expect(name.accessibilityLabel == "Name" && (name.placeholder ?? "").isEmpty)
        #expect(fields.contains { $0.placeholder == "you@example.com" && $0.isDisabled == true && $0.accessibilityLabel == "Mail" })
        withExtendedLifetime(reconciler) {}
    }

    @Test("Other forms are grouped")
    func grouped() {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Settings(style: .grouped))
        #expect(backend.findFirst(kind: .form) != nil && backend.findFirst(kind: .grid) == nil)
        withExtendedLifetime(reconciler) {}
    }
}
