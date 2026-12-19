import DropInSwiftUISample
import Foundation
import StrataWinUI
import Testing
@testable import StrataCore

@Suite("StrataWinUI Fluent Styling, Wire Protocol & C-ABI Bridge")
@MainActor
struct StrataWinUIBridgeTests {

    @Test("WinUI3StyleRenderer maps Fluent typography, AccentButtonStyle, hex colors, and Cmd->Ctrl shortcuts")
    func fluentStyleMappings() {
        #expect(WinUI3StyleRenderer.fluentFontFamily(for: .default) == "Segoe UI Variable")
        #expect(WinUI3StyleRenderer.fluentFontFamily(for: .monospaced) == "Cascadia Mono")
        #expect(WinUI3StyleRenderer.fluentFontFamily(for: .serif) == "Georgia")

        #expect(WinUI3StyleRenderer.fluentFontWeight(for: .semibold) == "SemiBold")
        #expect(WinUI3StyleRenderer.fluentFontWeight(for: .bold) == "Bold")

        #expect(WinUI3StyleRenderer.fluentButtonStyleResource(styleName: "borderedProminent", role: nil) == "AccentButtonStyle")
        #expect(WinUI3StyleRenderer.fluentButtonStyleResource(styleName: "bordered", role: nil) == "DefaultButtonStyle")
        #expect(WinUI3StyleRenderer.fluentButtonStyleResource(styleName: nil, role: "destructive") == "AccentButtonStyle")

        #expect(WinUI3StyleRenderer.fluentColorHex(.white) == "#FFFFFFFF")
        #expect(WinUI3StyleRenderer.fluentColorHex(.black) == "#FF000000")

        // SwiftUI .command translates to Windows Control accelerator!
        #expect(WinUI3StyleRenderer.windowsAcceleratorModifiers(from: .command) == ["Control"])
        #expect(WinUI3StyleRenderer.windowsAcceleratorModifiers(from: [.command, .shift]) == ["Control", "Shift"])
        #expect(WinUI3StyleRenderer.windowsAcceleratorModifiers(from: .option) == ["Menu"])

        #expect(WinUI3StyleRenderer.micaBackdropXAML.contains("MicaBackdrop"))
    }

    @Test("WinUI 3 C-ABI single-hop dispatch handles click, toggle, text, slider, focus, and table selection")
    func fullWinUICAbiJsonRoundTrip() throws {
        #expect(strata_winui_abi_version() == 1)

        struct Row: Identifiable {
            let id: String
            let label: String
        }

        struct WinUIScreen: View {
            @State private var clicks = 0
            @State private var enabled = false
            @State private var query = "init"
            @State private var level = 0.5
            @State private var selectedRow: String?
            @FocusState private var queryFocused: Bool

            let rows = [
                Row(id: "w1", label: "Primary"),
                Row(id: "w2", label: "Secondary"),
            ]

            var body: some View {
                VStack(spacing: 10) {
                    Text("\(clicks)|\(enabled)|\(query)|\(level)|\(queryFocused)|\(selectedRow ?? "none")")
                        .font(.title.monospaced())
                        .foregroundStyle(.blue)
                    Button("Save", systemImage: "plus") {
                        clicks += 1
                    }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut("s", modifiers: .command)
                    .help("Save workspace")
                    .accessibilityLabel("Save Workspace Button")

                    Toggle("Enabled", isOn: $enabled)
                    TextField("Search", text: $query)
                        .focused($queryFocused)
                    Slider(value: $level, in: 0...1, step: 0.25)
                    Table(rows, selection: $selectedRow) {
                        TableColumn("Label", value: \.label)
                    }
                }
                .padding(16)
            }
        }

        let sessionID = StrataWinUISessionRegistry.shared.createSession {
            WinUIScreen()
        }
        defer { strata_winui_destroy_session(sessionID) }

        guard let initialPtr = strata_winui_drain_batch(sessionID) else {
            Issue.record("Expected initial batch JSON from strata_winui_drain_batch")
            return
        }
        let initialJSON = String(cString: initialPtr)
        strata_winui_string_free(initialPtr)

        let initialBatch = try JSONDecoder().decode(WinUIMutationBatch.self, from: Data(initialJSON.utf8))
        #expect(initialBatch.abiVersion == 1)
        #expect(initialBatch.mutations.contains { $0.op == "setRoot" && $0.handle != nil })

        func handleFor(kind: String) -> UInt64 {
            initialBatch.mutations.first { $0.op == "create" && $0.widget?.kind == kind }!.handle!
        }

        let textHandle = handleFor(kind: "text")
        let buttonHandle = handleFor(kind: "button")
        let toggleHandle = handleFor(kind: "toggle")
        let fieldHandle = handleFor(kind: "textField")
        let sliderHandle = handleFor(kind: "slider")
        let tableHandle = handleFor(kind: "table")

        // Verify Fluent payload enrichment
        let btnPayload = initialBatch.mutations.first { $0.op == "create" && $0.handle == buttonHandle }!.widget!
        #expect(btnPayload.fluentGlyph == "\u{E710}")
        #expect(btnPayload.fluentButtonStyle == "AccentButtonStyle")
        #expect(btnPayload.acceleratorKey == "s")
        #expect(btnPayload.acceleratorModifiers == ["Control"])
        #expect(btnPayload.tooltipText == "Save workspace")
        #expect(btnPayload.automationName == "Save Workspace Button")

        let textPayload = initialBatch.mutations.first { $0.op == "create" && $0.handle == textHandle }!.widget!
        #expect(textPayload.fluentFontFamily == "Cascadia Mono")
        #expect(textPayload.foregroundHex != nil)

        func send(_ event: WinUIInboundEvent) throws -> WinUIMutationBatch {
            let encoded = try String(decoding: JSONEncoder().encode(event), as: UTF8.self)
            let diffPtr = encoded.withCString { cStr in
                strata_winui_dispatch_event(sessionID, cStr)
            }
            guard let diffPtr else {
                throw NSError(domain: "StrataWinUIBridgeTests", code: 1)
            }
            let diffJSON = String(cString: diffPtr)
            strata_winui_string_free(diffPtr)
            return try JSONDecoder().decode(WinUIMutationBatch.self, from: Data(diffJSON.utf8))
        }

        let clickDiff = try send(WinUIInboundEvent(type: .click, handle: buttonHandle))
        #expect(clickDiff.mutations.count == 1)
        #expect(clickDiff.mutations[0].widget?.text == "1|false|init|0.5|false|none")

        let toggleDiff = try send(WinUIInboundEvent(type: .boolChanged, handle: toggleHandle, boolValue: true))
        #expect(toggleDiff.mutations.first { $0.handle == textHandle }?.widget?.text == "1|true|init|0.5|false|none")

        let textDiff = try send(WinUIInboundEvent(type: .textChanged, handle: fieldHandle, textValue: "fluent"))
        #expect(textDiff.mutations.first { $0.handle == textHandle }?.widget?.text == "1|true|fluent|0.5|false|none")

        let sliderDiff = try send(WinUIInboundEvent(type: .doubleChanged, handle: sliderHandle, doubleValue: 0.75))
        #expect(sliderDiff.mutations.first { $0.handle == textHandle }?.widget?.text == "1|true|fluent|0.75|false|none")

        let focusDiff = try send(WinUIInboundEvent(type: .focusChanged, handle: fieldHandle, boolValue: true))
        #expect(focusDiff.mutations.first { $0.handle == textHandle }?.widget?.text == "1|true|fluent|0.75|true|none")

        let selectDiff = try send(WinUIInboundEvent(type: .selectionChanged, handle: tableHandle, intValue: 1))
        #expect(selectDiff.mutations.first { $0.handle == textHandle }?.widget?.text == "1|true|fluent|0.75|true|w2")

        strata_winui_destroy_session(sessionID)
        #expect(strata_winui_drain_batch(sessionID) == nil)
    }

    #if !os(macOS) && !os(iOS) && !os(tvOS) && !os(watchOS) && !os(visionOS)
    @Test("WinUI payload carries stack alignment, ZStack alignment, and the gesture kind of .group wrappers")
    func layoutAndGestureFieldsReachWinUIPayload() {
        func payload(_ kind: WidgetKind, _ configure: (inout WidgetProperties) -> Void) -> WinUIWidgetPayload {
            var props = WidgetProperties()
            configure(&props)
            return WinUIWidgetPayload(descriptor: WidgetDescriptor(kind: kind, properties: props))
        }

        let leadingVStack = payload(.vStack) { $0.horizontalAlignment = .leading }
        #expect(leadingVStack.horizontalAlignment == "leading")
        #expect(leadingVStack.verticalAlignment == nil)

        let topHStack = payload(.hStack) { $0.verticalAlignment = .firstTextBaseline }
        #expect(topHStack.verticalAlignment == "top")

        let zStack = payload(.zStack) { $0.alignment = .bottomTrailing }
        #expect(zStack.horizontalAlignment == "trailing")
        #expect(zStack.verticalAlignment == "bottom")

        #expect(payload(.group) { $0.gestureKind = "tap" }.gestureKind == "tap")
        #expect(payload(.nativeHost) { $0.nativeViewType = "MapView" }.nativeViewType == "MapView")
    }

    @Test("Unmodified `import SwiftUI` DropInSampleView serializes cleanly through StrataWinUI wire protocol")
    func dropInSampleSerializesForWinUI3() throws {
        let sessionID = StrataWinUISessionRegistry.shared.createSession {
            DropInSampleView()
        }
        defer { strata_winui_destroy_session(sessionID) }

        let rawPtr = strata_winui_drain_batch(sessionID)
        #expect(rawPtr != nil)
        if let rawPtr {
            let json = String(cString: rawPtr)
            strata_winui_string_free(rawPtr)
            let batch = try JSONDecoder().decode(WinUIMutationBatch.self, from: Data(json.utf8))
            #expect(batch.mutations.contains { $0.widget?.nativeControl == "Microsoft.UI.Xaml.Controls.NavigationView" })
            #expect(batch.mutations.contains { $0.widget?.nativeControl == "Microsoft.UI.Xaml.Controls.PasswordBox" })
            #expect(batch.mutations.contains { $0.widget?.nativeControl == "Microsoft.UI.Xaml.Controls.Slider" })
        }
    }
    #endif
}
