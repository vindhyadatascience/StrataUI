import DropInSwiftUISample
import Foundation
import StrataAndroid
import Testing
@testable import StrataCore

@Suite("StrataAndroid Batched Wire Protocol & C-ABI Bridge")
@MainActor
struct StrataAndroidBridgeTests {

    @Test("C-ABI single-hop dispatch handles click, toggle, text, slider, focus, and table selection")
    func fullCAbiJsonRoundTrip() throws {
        #expect(strata_android_abi_version() == 1)

        struct Row: Identifiable {
            let id: String
            let name: String
        }

        struct AndroidScreen: View {
            @State private var clicks = 0
            @State private var enabled = false
            @State private var query = "init"
            @State private var level = 0.25
            @State private var selectedRow: String?
            @FocusState private var queryFocused: Bool

            let rows = [
                Row(id: "r1", name: "First"),
                Row(id: "r2", name: "Second"),
            ]

            var body: some View {
                VStack(spacing: 12) {
                    Text("\(clicks)|\(enabled)|\(query)|\(level)|\(queryFocused)|\(selectedRow ?? "none")")
                        .font(.title.monospaced())
                        .bold()
                    Button("Increment", systemImage: "plus") {
                        clicks += 1
                    }
                    Toggle("Enabled", isOn: $enabled)
                    TextField("Search", text: $query)
                        .focused($queryFocused)
                    Slider(value: $level, in: 0...1, step: 0.25)
                    Table(rows, selection: $selectedRow) {
                        TableColumn("Name", value: \.name)
                    }
                }
                .padding(16)
            }
        }

        let sessionID = StrataAndroidSessionRegistry.shared.createSession {
            AndroidScreen()
        }
        defer { strata_android_destroy_session(sessionID) }

        // 1. Drain initial creation batch through C-ABI
        guard let initialPtr = strata_android_drain_batch(sessionID) else {
            Issue.record("Expected initial batch JSON from strata_android_drain_batch")
            return
        }
        let initialJSON = String(cString: initialPtr)
        strata_android_string_free(initialPtr)

        let initialBatch = try JSONDecoder().decode(WireMutationBatch.self, from: Data(initialJSON.utf8))
        #expect(initialBatch.abiVersion == 1)
        #expect(initialBatch.mutations.contains { $0.op == "setRoot" && $0.handle != nil })

        // Locate handles from wire create ops just like Kotlin StrataStore does
        func handleFor(kind: String) -> UInt64 {
            initialBatch.mutations.first { $0.op == "create" && $0.widget?.kind == kind }!.handle!
        }

        let textHandle = handleFor(kind: "text")
        let buttonHandle = handleFor(kind: "button")
        let toggleHandle = handleFor(kind: "toggle")
        let fieldHandle = handleFor(kind: "textField")
        let sliderHandle = handleFor(kind: "slider")
        let tableHandle = handleFor(kind: "table")

        // Verify Material icon resolution on wire payload ("plus" -> "add")
        let buttonPayload = initialBatch.mutations.first { $0.op == "create" && $0.handle == buttonHandle }!.widget!
        #expect(buttonPayload.materialIcon == "add")

        let tablePayload = initialBatch.mutations.first { $0.op == "create" && $0.handle == tableHandle }!.widget!
        #expect(tablePayload.columnTitles == ["Name"])

        // Helper to invoke single-hop C-ABI event dispatch and decode resulting diff batch
        func send(_ event: WireInboundEvent) throws -> WireMutationBatch {
            let encoded = try String(decoding: JSONEncoder().encode(event), as: UTF8.self)
            let diffPtr = encoded.withCString { cStr in
                strata_android_dispatch_event(sessionID, cStr)
            }
            guard let diffPtr else {
                throw NSError(domain: "StrataAndroidBridgeTests", code: 1)
            }
            let diffJSON = String(cString: diffPtr)
            strata_android_string_free(diffPtr)
            return try JSONDecoder().decode(WireMutationBatch.self, from: Data(diffJSON.utf8))
        }

        // 2. Click Button -> single minimal update on Text widget
        let clickDiff = try send(WireInboundEvent(type: .click, handle: buttonHandle))
        #expect(clickDiff.mutations.count == 1)
        #expect(clickDiff.mutations[0].op == "update")
        #expect(clickDiff.mutations[0].handle == textHandle)
        #expect(clickDiff.mutations[0].widget?.text == "1|false|init|0.25|false|none")

        // 3. Toggle Switch -> updates Switch + Text
        let toggleDiff = try send(WireInboundEvent(type: .boolChanged, handle: toggleHandle, boolValue: true))
        let toggleText = toggleDiff.mutations.first { $0.handle == textHandle }?.widget?.text
        #expect(toggleText == "1|true|init|0.25|false|none")

        // 4. Edit TextField
        let textDiff = try send(WireInboundEvent(type: .textChanged, handle: fieldHandle, textValue: "strata"))
        let editedText = textDiff.mutations.first { $0.handle == textHandle }?.widget?.text
        #expect(editedText == "1|true|strata|0.25|false|none")

        // 5. Slide Slider
        let sliderDiff = try send(WireInboundEvent(type: .doubleChanged, handle: sliderHandle, doubleValue: 0.75))
        let slidText = sliderDiff.mutations.first { $0.handle == textHandle }?.widget?.text
        #expect(slidText == "1|true|strata|0.75|false|none")

        // 6. Focus TextField
        let focusDiff = try send(WireInboundEvent(type: .focusChanged, handle: fieldHandle, boolValue: true))
        let focusedText = focusDiff.mutations.first { $0.handle == textHandle }?.widget?.text
        #expect(focusedText == "1|true|strata|0.75|true|none")

        // 7. Select Table Row 1 ("r2")
        let selectDiff = try send(WireInboundEvent(type: .selectionChanged, handle: tableHandle, intValue: 1))
        let selectedText = selectDiff.mutations.first { $0.handle == textHandle }?.widget?.text
        #expect(selectedText == "1|true|strata|0.75|true|r2")

        // 8. Destroy session cleanly -> subsequent calls return nil safely
        strata_android_destroy_session(sessionID)
        #expect(strata_android_drain_batch(sessionID) == nil)
    }

    #if !os(macOS) && !os(iOS) && !os(tvOS) && !os(watchOS) && !os(visionOS)
    @Test("Unmodified `import SwiftUI` DropInSampleView serializes cleanly through StrataAndroid wire protocol")
    func dropInSampleSerializesForAndroidCompose() throws {
        let sessionID = StrataAndroidSessionRegistry.shared.createSession {
            DropInSampleView()
        }
        defer { strata_android_destroy_session(sessionID) }

        let rawPtr = strata_android_drain_batch(sessionID)
        #expect(rawPtr != nil)
        if let rawPtr {
            let json = String(cString: rawPtr)
            strata_android_string_free(rawPtr)
            let batch = try JSONDecoder().decode(WireMutationBatch.self, from: Data(json.utf8))
            #expect(batch.mutations.contains { $0.widget?.kind == "navigationSplitView" })
            #expect(batch.mutations.contains { $0.widget?.kind == "table" })
            #expect(batch.mutations.contains { $0.widget?.kind == "slider" })
            #expect(batch.mutations.contains { $0.widget?.kind == "secureField" })
        }
    }
    #endif
}
