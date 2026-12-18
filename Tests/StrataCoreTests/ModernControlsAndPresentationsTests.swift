import Foundation
import Observation
import StrataCore
import Testing

@Suite("Modern SwiftUI State, Interactive Dialogs, Menus & Controls")
@MainActor
struct ModernControlsAndPresentationsTests {
    // MARK: - @Bindable & Type-Based @Environment(T.self)

    @Observable
    @MainActor
    final class WorkspaceProfile {
        var title: String
        var enabled: Bool

        init(title: String = "Initial", enabled: Bool = false) {
            self.title = title
            self.enabled = enabled
        }
    }

    private struct ProfileEditorView: View {
        @Environment(WorkspaceProfile.self) private var profile

        var body: some View {
            @Bindable var boundProfile = profile
            VStack {
                Text("Profile: \(profile.title) (\(profile.enabled ? "ON" : "OFF"))")
                TextField("Title", text: $boundProfile.title)
                Toggle("Enabled", isOn: $boundProfile.enabled)
            }
        }
    }

    private struct OptionalEnvProbe: View {
        @Environment(WorkspaceProfile.self) private var profile: WorkspaceProfile?

        var body: some View {
            Text(profile?.title ?? "None")
        }
    }

    @Test("@Environment(T.self) injects @Observable models and @Bindable drives two-way edits")
    func bindableAndTypeBasedEnvironment() {
        let model = WorkspaceProfile(title: "Alpha", enabled: false)
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)

        reconciler.mount(
            VStack {
                ProfileEditorView()
                OptionalEnvProbe()
            }
            .environment(model)
        )

        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "Profile: Alpha (OFF)" }).count == 1)
        #expect(backend.findWidgets(where: { $0.descriptor.kind == .text && $0.descriptor.properties.text == "Alpha" }).count == 1)

        let field = backend.findWidgets(where: { $0.descriptor.kind == .textField }).first!
        let toggle = backend.findWidgets(where: { $0.descriptor.kind == .toggle }).first!
        backend.enterText(field.handle, text: "Beta")
        backend.setToggle(toggle.handle, isOn: true)
        reconciler.flushIfNeeded()

        #expect(model.title == "Beta")
        #expect(model.enabled == true)
        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "Profile: Beta (ON)" }).count == 1)

        // Optional @Environment(T.self) returns nil gracefully when not injected
        let emptyBackend = MockBackend()
        let emptyReconciler = Reconciler(backend: emptyBackend)
        emptyReconciler.mount(OptionalEnvProbe())
        #expect(emptyBackend.findWidgets(where: { $0.descriptor.properties.text == "None" }).count == 1)
    }

    // MARK: - .sheet(item:onDismiss:), .popover, .alert, .confirmationDialog, .contextMenu

    private struct InspectorItem: Identifiable {
        let id: String
        let summary: String
    }

    private struct ItemSheetBody: View {
        @Environment(\.dismiss) private var dismiss
        let item: InspectorItem

        var body: some View {
            VStack {
                Text("Inspecting \(item.summary)")
                Button("Close Item") {
                    dismiss()
                }
            }
        }
    }

    private struct PresentationsHost: View {
        @State private var selectedItem: InspectorItem? = nil
        @State private var dismissCount = 0
        @State private var showAlert = false
        @State private var showConfirm = false
        @State private var showPopover = false
        @State private var log = "idle"

        var body: some View {
            VStack {
                Text("Log: \(log) | Dismisses: \(dismissCount)")
                Button("Open Item") {
                    selectedItem = InspectorItem(id: "r1", summary: "Record One")
                }
                Button("Trigger Alert") { showAlert = true }
                Button("Trigger Confirm") { showConfirm = true }
                Button("Trigger Popover") { showPopover = true }
            }
            .contextMenu {
                Button("Copy Row") { log = "copied" }
            }
            .sheet(item: $selectedItem, onDismiss: { dismissCount += 1 }) { item in
                ItemSheetBody(item: item)
            }
            .popover(isPresented: $showPopover) {
                Text("Popover Details")
            }
            .alert("Delete Record?", isPresented: $showAlert) {
                Button("Delete", role: .destructive) { log = "deleted" }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This cannot be undone.")
            }
            .confirmationDialog("Export Format", isPresented: $showConfirm) {
                Button("CSV") { log = "exported-csv" }
                Button("Cancel", role: .cancel) {}
            }
        }
    }

    @Test("Interactive .sheet(item:), .alert actions, .confirmationDialog, .popover, and .contextMenu work end-to-end")
    func interactivePresentationsAndMenus() {
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(PresentationsHost())

        // 1. Context menu item is mounted and interactive
        let copyBtn = backend.findWidgets(where: { $0.descriptor.properties.title == "Copy Row" }).first
        #expect(copyBtn != nil)
        backend.tap(copyBtn!.handle)
        reconciler.flushIfNeeded()
        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "Log: copied | Dismisses: 0" }).count == 1)

        // 2. .sheet(item:) mounts item view, dismiss clears item and fires onDismiss
        let openItemBtn = backend.findWidgets(where: { $0.descriptor.properties.title == "Open Item" }).first!
        backend.tap(openItemBtn.handle)
        reconciler.flushIfNeeded()
        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "Inspecting Record One" }).count == 1)

        let closeItemBtn = backend.findWidgets(where: { $0.descriptor.properties.title == "Close Item" }).first!
        backend.tap(closeItemBtn.handle)
        reconciler.flushIfNeeded()
        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "Inspecting Record One" }).isEmpty)
        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "Log: copied | Dismisses: 1" }).count == 1)

        // 3. .alert mounts action buttons & message, and tapping an alert button auto-dismisses it
        let alertBtn = backend.findWidgets(where: { $0.descriptor.properties.title == "Trigger Alert" }).first!
        backend.tap(alertBtn.handle)
        reconciler.flushIfNeeded()

        let alertWidget = backend.findWidgets(where: { $0.descriptor.kind == .alert }).first
        #expect(alertWidget?.descriptor.properties.isPresented == true)
        #expect(alertWidget?.descriptor.properties.alertMessage == "This cannot be undone.")
        let deleteBtn = backend.findWidgets(where: { $0.descriptor.properties.title == "Delete" }).first!
        backend.tap(deleteBtn.handle)
        reconciler.flushIfNeeded()
        #expect(backend.findWidgets(where: { $0.descriptor.kind == .alert }).first?.descriptor.properties.isPresented == false)
        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "Log: deleted | Dismisses: 1" }).count == 1)

        // 4. .confirmationDialog mounts actions and auto-dismisses on tap
        let confirmBtn = backend.findWidgets(where: { $0.descriptor.properties.title == "Trigger Confirm" }).first!
        backend.tap(confirmBtn.handle)
        reconciler.flushIfNeeded()
        let csvBtn = backend.findWidgets(where: { $0.descriptor.properties.title == "CSV" }).first!
        backend.tap(csvBtn.handle)
        reconciler.flushIfNeeded()
        #expect(backend.findWidgets(where: { $0.descriptor.kind == .confirmationDialog }).first?.descriptor.properties.isPresented == false)
        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "Log: exported-csv | Dismisses: 1" }).count == 1)

        // 5. .popover mounts popover content
        let popBtn = backend.findWidgets(where: { $0.descriptor.properties.title == "Trigger Popover" }).first!
        backend.tap(popBtn.handle)
        reconciler.flushIfNeeded()
        #expect(backend.findWidgets(where: { $0.descriptor.kind == .popover }).first?.descriptor.properties.isPresented == true)
        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "Popover Details" }).count == 1)
    }

    // MARK: - DatePicker, ColorPicker, Determinate ProgressView, LazyVGrid, ScrollViewReader, .onSubmit

    private struct ModernControlsHost: View {
        @State private var date = Date(timeIntervalSince1970: 1_700_000_000)
        @State private var color = Color.blue
        @State private var query = ""
        @State private var submittedQuery = ""
        @State private var progress = 0.4
        @State private var lastScrolled = ""

        var body: some View {
            ScrollViewReader { proxy in
                VStack {
                    Text("Submitted: \(submittedQuery) | Scrolled: \(lastScrolled)")
                    TextField("Search", text: $query)
                        .onSubmit {
                            submittedQuery = query
                        }
                    DatePicker(
                        "Deadline",
                        selection: $date,
                        in: Date(timeIntervalSince1970: 1_600_000_000)...Date(timeIntervalSince1970: 1_800_000_000),
                        displayedComponents: [.date]
                    )
                    ColorPicker("Accent", selection: $color, supportsOpacity: false)
                    ProgressView("Upload", value: progress, total: 1.0)
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.fixed(120)), GridItem(.adaptive(minimum: 80))], spacing: 10) {
                        Text("Cell A").id("a")
                        Text("Cell B").id("b")
                    }
                    Button("Jump to B") {
                        proxy.scrollTo("b", anchor: .top)
                        lastScrolled = proxy.record.targetID?.description ?? ""
                    }
                }
            }
        }
    }

    @Test("DatePicker, ColorPicker, determinate ProgressView, LazyVGrid, ScrollViewReader, and .onSubmit work end-to-end")
    func modernControlsAndGrids() {
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(ModernControlsHost())

        // .onSubmit fires when TextField submits
        let field = backend.findWidgets(where: { $0.descriptor.kind == .textField }).first!
        backend.enterText(field.handle, text: "swiftui")
        reconciler.flushIfNeeded()
        backend.tap(field.handle)
        reconciler.flushIfNeeded()

        // ScrollViewReader records scrollTo target
        let jumpBtn = backend.findWidgets(where: { $0.descriptor.properties.title == "Jump to B" }).first!
        backend.tap(jumpBtn.handle)
        reconciler.flushIfNeeded()
        #expect(backend.findWidgets(where: { $0.descriptor.properties.text == "Submitted: swiftui | Scrolled: b" }).count == 1)

        // DatePicker clamps within range
        let datePicker = backend.findWidgets(where: { $0.descriptor.kind == .datePicker }).first!
        #expect(datePicker.descriptor.properties.options == ["date"])
        backend.setDoubleValue(datePicker.handle, value: 2_000_000_000) // above upper bound
        reconciler.flushIfNeeded()
        #expect(backend.findWidgets(where: { $0.descriptor.kind == .datePicker }).first?.descriptor.properties.doubleValue == 1_800_000_000)

        // ColorPicker parses hex and enforces supportsOpacity == false
        let colorPicker = backend.findWidgets(where: { $0.descriptor.kind == .colorPicker }).first!
        backend.enterText(colorPicker.handle, text: "#80FF0000")
        reconciler.flushIfNeeded()
        let updatedColor = backend.findWidgets(where: { $0.descriptor.kind == .colorPicker }).first?.descriptor.properties.color
        #expect(updatedColor?.red == 1.0)
        #expect(updatedColor?.green == 0.0)
        #expect(updatedColor?.opacity == 1.0)

        // Determinate ProgressView
        let progressWidget = backend.findWidgets(where: { $0.descriptor.kind == .progress }).first!
        #expect(progressWidget.descriptor.properties.doubleValue == 0.4)
        #expect(progressWidget.descriptor.properties.rangeUpper == 1.0)

        // LazyVGrid exposes column count
        let gridWidget = backend.findWidgets(where: { $0.descriptor.kind == .lazyVGrid }).first!
        #expect(gridWidget.descriptor.properties.gridColumnCount == 3)
    }
}
