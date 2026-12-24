import DropInSwiftUISample
import Foundation
import TepGTK
import Testing
@testable import TepCore

@Suite("SwiftUI Drop-In Baseline")
@MainActor
struct DropInSwiftUIBaselineTests {

    @Test("A DisclosureGroup without a binding starts collapsed and keeps its own state")
    func unboundDisclosureGroup() throws {
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(DisclosureGroup {
            Text("Body")
        } label: {
            Text("Label")
        })
        func shows(_ text: String) -> Bool { backend.widgets.values.contains { $0.descriptor.properties.text == text } }
        let group = try #require(backend.widgets.values.first { $0.descriptor.kind == .disclosureGroup })
        #expect(shows("Label") && !shows("Body"))
        for open in [true, false] {
            backend.setToggle(group.handle, isOn: open)
            reconciler.flushIfNeeded()
            #expect(shows("Label") && shows("Body") == open)
            #expect(backend.widgets[group.handle]?.descriptor.properties.isExpanded == open)
        }
    }

    @Test("Interactive Slider, Stepper, SecureField, DisclosureGroup, and custom-label Button work end-to-end")
    func dropInControlsAndModifiers() {
        struct FormScreen: View {
            @State private var secret = ""
            @State private var volume = 0.25
            @State private var count = 2
            @State private var expanded = false
            @State private var saved = false

            var body: some View {
                Form {
                    Section("Controls") {
                        SecureField("Token", text: $secret)
                        Slider(value: $volume, in: 0...1, step: 0.25)
                        Stepper("Count: \(count)", value: $count, in: 0...5)
                        DisclosureGroup("Details", isExpanded: $expanded) {
                            Text("Hidden Detail")
                        }
                        Button(role: .destructive, action: { saved = true }) {
                            Label("Commit", systemImage: "checkmark")
                        }
                        .buttonStyle(.borderedProminent)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        Text(verbatim: "\(secret)|\(volume)|\(count)|\(saved)")
                    }
                }
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        Button("Help") {}
                    }
                }
            }
        }

        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(FormScreen())

        // DisclosureGroup starts collapsed -> "Hidden Detail" not mounted yet
        #expect(backend.findWidgets { $0.descriptor.properties.text == "Hidden Detail" }.isEmpty)

        let secureField = backend.findFirst(kind: .secureField)!
        let slider = backend.findFirst(kind: .slider)!
        let stepper = backend.findFirst(kind: .stepper)!
        let disclosure = backend.findFirst(kind: .disclosureGroup)!
        let commitBtn = backend.findWidgets {
            $0.descriptor.kind == .button && $0.descriptor.properties.buttonRole == "destructive"
        }.first!
        let summary = backend.findWidgets {
            $0.descriptor.kind == .text && ($0.descriptor.properties.text?.contains("|") ?? false)
        }.first!

        #expect(commitBtn.descriptor.properties.buttonStyleName == "borderedProminent")
        #expect(commitBtn.descriptor.properties.cornerRadius == 8)
        #expect(commitBtn.children.count == 1) // Custom Label child mounted inside Button!

        backend.enterText(secureField.handle, text: "abc")
        backend.setDoubleValue(slider.handle, value: 0.75)
        backend.setDoubleValue(stepper.handle, value: 4)
        backend.tap(commitBtn.handle)
        #expect(backend.widgets[summary.handle]?.descriptor.properties.text == "abc|0.75|4|true")

        // Expand DisclosureGroup -> child mounts dynamically
        backend.setToggle(disclosure.handle, isOn: true)
        #expect(backend.findWidgets { $0.descriptor.properties.text == "Hidden Detail" }.count == 1)
    }

    @Test(".task launches async work, restarts on id change, and auto-cancels on unmount")
    func structuredTaskLifecycle() async {
        final class Tracker: @unchecked Sendable {
            var startedIDs: [Int] = []
            var cancelledCount = 0
        }
        let tracker = Tracker()

        struct TaskView: View {
            let taskKey: Int
            let tracker: Tracker

            var body: some View {
                Text("Key \(taskKey)")
                    .task(id: taskKey) {
                        tracker.startedIDs.append(taskKey)
                        do {
                            try await Task.sleep(nanoseconds: 60_000_000_000)
                        } catch {
                            tracker.cancelledCount += 1
                        }
                    }
            }
        }

        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)

        // A busy computer takes its time.
        func wait(_ isDone: () -> Bool) async {
            for _ in 0..<500 where !isDone() { try? await Task.sleep(nanoseconds: 10_000_000) }
        }

        reconciler.mount(TaskView(taskKey: 1, tracker: tracker))
        await wait { tracker.startedIDs == [1] }
        #expect(tracker.startedIDs == [1])

        // Changing id cancels task 1 and starts task 2
        reconciler.update(TaskView(taskKey: 2, tracker: tracker))
        await wait { tracker.startedIDs == [1, 2] && tracker.cancelledCount >= 1 }
        #expect(tracker.startedIDs == [1, 2])
        #expect(tracker.cancelledCount >= 1)

        // Unmounting cancels task 2
        reconciler.unmount()
        await wait { tracker.cancelledCount >= 2 }
        #expect(tracker.cancelledCount >= 2)
    }

    @Test("Unmodified `import SwiftUI` DropInSampleView builds everywhere and mounts natively on non-Apple")
    func unmodifiedDropInSwiftUISample() {
        let view = DropInSampleView()
        #expect(String(describing: type(of: view)) == "DropInSampleView")

        #if !os(macOS) && !os(iOS) && !os(tvOS) && !os(watchOS) && !os(visionOS)
        // On Linux and Windows, DropInSampleView IS a TepCore.View via the `SwiftUI` shim!
        let mock = MockBackend()
        let reconciler = Reconciler(backend: mock)
        reconciler.mount(view)
        #expect(mock.findFirst(kind: .navigationSplitView) != nil)
        #expect(mock.findFirst(kind: .secureField) != nil)
        #expect(mock.findFirst(kind: .slider) != nil)
        #expect(mock.findFirst(kind: .stepper) != nil)
        #expect(mock.findFirst(kind: .disclosureGroup) != nil)
        #expect(mock.findFirst(kind: .toolbar) != nil)
        #endif

        #if os(Linux)
        // On Linux with Xvfb, mount the exact unmodified `import SwiftUI` screen onto REAL GTK4 + libadwaita widgets!
        let gtkBackend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        if gtkBackend.isLiveDisplayActive {
            let gtkReconciler = Reconciler(backend: gtkBackend)
            gtkReconciler.mount(view)
            #expect(gtkBackend.currentRoot != nil)
            #expect(gtkBackend.liveWidgetTypeName(for: gtkBackend.currentRoot!) == "AdwNavigationSplitView")
        }
        #endif
    }
}
