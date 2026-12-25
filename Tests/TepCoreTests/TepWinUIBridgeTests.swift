import DropInSwiftUISample
import Foundation
import TepWinUI
import Testing
@testable import TepCore

@Suite("TepWinUI Fluent Styling, Wire Protocol & C-ABI Bridge")
@MainActor
struct TepWinUIBridgeTests {

    @Test("WinUI3StyleRenderer maps Fluent typography, AccentButtonStyle, hex colors, and Cmd->Ctrl shortcuts")
    func fluentStyleMappings() {
        #expect(WinUI3StyleRenderer.fluentFontFamily(for: .default) == "Segoe UI Variable")
        #expect(WinUI3StyleRenderer.fluentFontFamily(for: .monospaced) == "Cascadia Mono")
        #expect(WinUI3StyleRenderer.fluentFontFamily(for: .serif) == "Georgia")

        #expect(WinUI3StyleRenderer.fluentFontWeight(for: .semibold) == "SemiBold")
        #expect(WinUI3StyleRenderer.fluentFontWeight(for: .bold) == "Bold")

        #expect(WinUI3StyleRenderer.fluentButtonStyleResource(styleName: "borderedProminent", role: nil) == "AccentButtonStyle")
        #expect(WinUI3StyleRenderer.fluentButtonStyleResource(styleName: "bordered", role: nil) == "DefaultButtonStyle")
        #expect(WinUI3StyleRenderer.fluentButtonStyleResource(styleName: nil, role: "destructive") == nil) // role only recolors
        #expect(WinUI3StyleRenderer.fluentButtonStyleResource(styleName: "borderedProminent", role: "destructive") == "AccentButtonStyle")
        #expect(WinUI3StyleRenderer.fluentButtonStyleResource(styleName: "plain", role: nil) == WinUI3StyleRenderer.plainButtonStyleKey)
        #expect(WinUI3StyleRenderer.fluentButtonStyleResource(styleName: "borderless", role: nil) == WinUI3StyleRenderer.plainButtonStyleKey)

        #expect(WinUI3StyleRenderer.fluentColorHex(.white) == "#FFFFFFFF")
        // Theme-dependent styles travel as Fluent theme brush keys (strata-637.15).
        #expect(WinUI3StyleRenderer.fluentColorSpec(.secondary) == "theme:TextFillColorSecondaryBrush")
        #expect(WinUI3StyleRenderer.fluentColorSpec(BackgroundStyle().resolvedColorValue!) == "theme:SolidBackgroundFillColorTertiaryBrush")
        #expect(WinUI3StyleRenderer.fluentColorSpec(Material.thinMaterial.resolvedColorValue!) == "theme:AcrylicInAppFillColorDefaultBrush")
        // Named colors carry their Dark Mode form too, with the same opacity; others are fixed.
        #expect(WinUI3StyleRenderer.fluentColorSpec(.red) == WinUI3StyleRenderer.fluentColorHex(.red) + "|#FFFF453A")
        #expect(WinUI3StyleRenderer.fluentColorSpec(Color.blue.opacity(0.5).value) == "#801A73F2|#800A84FF")
        #expect(WinUI3StyleRenderer.fluentColorSpec(ColorValue(semantic: .blue, red: 1)) == "#FFFF0000")
        #expect(WinUI3StyleRenderer.fluentColorSpec(.white) == "#FFFFFFFF")
        // A theme style made translucent keeps that fraction of the theme brush.
        #expect(WinUI3StyleRenderer.fluentColorSpec(Color.secondary.opacity(0.1).value) == "theme:TextFillColorSecondaryBrush@0.1000")
    // Text styles take the Fluent desktop ramp on Windows; explicit sizes are kept.
    #expect(WinUI3StyleRenderer.fluentFontSize(for: .headline) == 14)
    #expect(WinUI3StyleRenderer.fluentFontSize(for: .largeTitle) == 28)
    #expect(WinUI3StyleRenderer.fluentFontSize(for: .caption) == 12)
    #expect(WinUI3StyleRenderer.fluentFontSize(for: .headline.weight(.bold)) == 14)
    #expect(WinUI3StyleRenderer.fluentFontSize(for: .system(size: 31)) == 31)
        #expect(WinUI3StyleRenderer.fluentColorHex(.black) == "#FF000000")

        // SwiftUI .command translates to Windows Control accelerator!
        #expect(WinUI3StyleRenderer.windowsAcceleratorModifiers(from: .command) == ["Control"])
        #expect(WinUI3StyleRenderer.windowsAcceleratorModifiers(from: [.command, .shift]) == ["Control", "Shift"])
        #expect(WinUI3StyleRenderer.windowsAcceleratorModifiers(from: .option) == ["Menu"])

        #expect(WinUI3StyleRenderer.micaBackdropXAML.contains("MicaBackdrop"))
    }

    @Test("WinUI 3 C-ABI single-hop dispatch handles click, toggle, text, slider, focus, and table selection")
    func fullWinUICAbiJsonRoundTrip() throws {
        #expect(tepui_winui_abi_version() == 1)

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
                    Text(verbatim: "\(clicks)|\(enabled)|\(query)|\(level)|\(queryFocused)|\(selectedRow ?? "none")")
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

        let sessionID = TepWinUISessionRegistry.shared.createSession {
            WinUIScreen()
        }
        defer { tepui_winui_destroy_session(sessionID) }

        guard let initialPtr = tepui_winui_drain_batch(sessionID) else {
            Issue.record("Expected initial batch JSON from tepui_winui_drain_batch")
            return
        }
        let initialJSON = String(cString: initialPtr)
        tepui_winui_string_free(initialPtr)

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
                tepui_winui_dispatch_event(sessionID, cStr)
            }
            guard let diffPtr else {
                throw NSError(domain: "TepWinUIBridgeTests", code: 1)
            }
            let diffJSON = String(cString: diffPtr)
            tepui_winui_string_free(diffPtr)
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

        tepui_winui_destroy_session(sessionID)
        #expect(tepui_winui_drain_batch(sessionID) == nil)
    }

    @Test("WinUI wire protocol encodes finite/infinite frames, alignments, shapes, bitmaps, and scroll axes")
    func winUIWireFidelityFramesShapesBitmapsAndAlignments() throws {
        let pngHeader = Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])

        struct WinUIFidelityScreen: View {
            let pngData: Data

            var body: some View {
                ScrollView(.horizontal) {
                    VStack(alignment: .trailing, spacing: 8) {
                        HStack(alignment: .top, spacing: 6) {
                            Text("Aligned")
                                .multilineTextAlignment(.trailing)
                                .frame(minWidth: 50, maxWidth: .infinity, minHeight: 20, maxHeight: 100)
                            Spacer()
                        }
                        Color.red
                            .frame(width: 40, height: 20)
                        Circle()
                            .fill(.blue)
                            .frame(width: 24, height: 24)
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(.green, lineWidth: 3)
                            .frame(width: 80, height: 40)
                        Image(data: pngData)
                            .frame(width: 48, height: 48)
                    }
                }
            }
        }

        let sessionID = TepWinUISessionRegistry.shared.createSession {
            WinUIFidelityScreen(pngData: pngHeader)
        }
        defer { tepui_winui_destroy_session(sessionID) }

        guard let ptr = tepui_winui_drain_batch(sessionID) else {
            Issue.record("Expected non-nil JSON batch for WinUIFidelityScreen")
            return
        }
        let json = String(cString: ptr)
        tepui_winui_string_free(ptr)

        let batch = try JSONDecoder().decode(WinUIMutationBatch.self, from: Data(json.utf8))
        let widgets = batch.mutations.compactMap(\.widget)

        let scroll = try #require(widgets.first { $0.kind == "scrollView" })
        #expect(scroll.scrollAxes == "horizontal")

        let vStack = try #require(widgets.first { $0.kind == "vStack" })
        #expect(vStack.horizontalAlignment == "trailing")

        let hStack = try #require(widgets.first { $0.kind == "hStack" })
        #expect(hStack.verticalAlignment == "top")

        let text = try #require(widgets.first { $0.kind == "text" })
        #expect(text.textAlignment == "trailing")
        #expect(text.minWidth == 50)
        #expect(text.maxWidth == nil)
        #expect(text.fillMaxWidth == true)
        #expect(text.minHeight == 20)
        #expect(text.maxHeight == 100)

        let colorWidget = try #require(widgets.first { $0.kind == "color" })
        #expect(colorWidget.fillHex != nil)

        let circle = try #require(widgets.first { $0.kind == "shape" && $0.shapeKind == "circle" })
        #expect(circle.fillHex != nil)

        let rounded = try #require(widgets.first { $0.kind == "shape" && $0.shapeKind == "roundedRectangle" })
        #expect(rounded.strokeHex != nil)
        #expect(rounded.strokeWidth == 3)
        #expect(rounded.cornerRadius == 12)

        let image = try #require(widgets.first { $0.kind == "image" })
        #expect(image.imageDataBase64 == pngHeader.base64EncodedString())
    }

    @Test("tepui_winui_set_color_scheme updates @Environment(\\.colorScheme) live without losing @State")
    func liveWinUIColorSchemeSyncViaCAbi() throws {
        struct WinUIThemeView: View {
            @Environment(\.colorScheme) private var colorScheme
            @State private var count = 0

            var body: some View {
                VStack {
                    Text("WinUI: \(colorScheme == .dark ? "dark" : "light") | \(count)")
                    Button("Inc") { count += 1 }
                }
            }
        }

        let sessionID = TepWinUISessionRegistry.shared.createSession {
            WinUIThemeView()
        }
        defer { tepui_winui_destroy_session(sessionID) }

        let initialPtr = try #require(tepui_winui_drain_batch(sessionID))
        let initialJSON = String(cString: initialPtr)
        tepui_winui_string_free(initialPtr)
        let initialBatch = try JSONDecoder().decode(WinUIMutationBatch.self, from: Data(initialJSON.utf8))
        let buttonHandle = try #require(initialBatch.mutations.first { $0.widget?.kind == "button" }?.handle)
        #expect(initialJSON.contains("WinUI: light | 0"))

        let clickEvent = try String(decoding: JSONEncoder().encode(WinUIInboundEvent(type: .click, handle: buttonHandle)), as: UTF8.self)
        let clickPtr = try #require(clickEvent.withCString { tepui_winui_dispatch_event(sessionID, $0) })
        tepui_winui_string_free(clickPtr)

        let darkPtr = try #require(tepui_winui_set_color_scheme(sessionID, 1))
        let darkJSON = String(cString: darkPtr)
        tepui_winui_string_free(darkPtr)
        #expect(darkJSON.contains("WinUI: dark | 1"))

        let lightPtr = try #require(tepui_winui_set_color_scheme(sessionID, 0))
        let lightJSON = String(cString: lightPtr)
        tepui_winui_string_free(lightPtr)
        #expect(lightJSON.contains("WinUI: light | 1"))
    }

    @Test("tepui_winui_set_text_measurer: canvases ask the host for the size of a text, once, and send its styles and colors")
    func canvasTextsViaCAbi() throws {
        nonisolated(unsafe) var asked: [String] = []
        CanvasAsking.note = { asked.append($0) }
        tepui_winui_set_text_measurer { text in
            CanvasAsking.note?(text.map { String(cString: $0) } ?? "")
            // "é👋x" counted in UTF-16
            tepui_winui_answer_text(#"{"width":30,"height":20,"isTruncated":false,"lines":[{"start":0,"end":4,"x":1,"baseline":15,"width":30,"ascent":15,"descent":5,"edges":[1,8,8,21,31]}]}"#)
        }
        defer { tepui_winui_set_text_measurer(nil) }
        let backend = WinUI3Backend(), text = CanvasText(runs: [.init(text: "é👋x", size: 14)])
        let layout = try #require(backend.layout(text))
        #expect(layout.lines[0].edges == [1, 8, 21, 31])
        var red = text
        red.runs[0].color = Color.red.value
        #expect(backend.layout(red) == layout)
        #expect(asked.count == 1)
        #expect(asked[0].contains("é👋x"))
        let session = TepWinUISessionRegistry.shared.createSession {
            Canvas { context, _ in
                context.draw(Text(verbatim: "a ") + Text(verbatim: "b").italic().foregroundColor(Color(red: 1, green: 0, blue: 0)), at: .zero)
            }
            .frame(width: 50, height: 50)
        }
        defer { tepui_winui_destroy_session(session) }
        let batch = try #require(tepui_winui_drain_batch(session)), json = String(cString: batch)
        tepui_winui_string_free(batch)
        #expect(json.contains("styledText"))
        let canvas = try #require(JSONDecoder().decode(WinUIMutationBatch.self, from: Data(json.utf8)).mutations.compactMap(\.widget).first { $0.kind == "canvas" })
        #expect(canvas.canvasColors == ["theme:TextFillColorPrimaryBrush", "#FFFF0000"])
        tepui_winui_set_text_measurer(nil)
        #expect(backend.layout(text) == nil)
    }

    @Test("An editor's selection goes to the host and comes back, after the text")
    func textSelection() throws {
        final class Page { var text = AttributedString("a bold end"), selection = AttributedTextSelection() }
        let page = Page()
        let session = TepWinUISessionRegistry.shared.createSession {
            TextEditor(text: Binding(get: { page.text }, set: { page.text = $0 }), selection: Binding(get: { page.selection }, set: { page.selection = $0 }))
        }
        defer { tepui_winui_destroy_session(session) }
        let batch = try #require(tepui_winui_drain_batch(session)), json = String(cString: batch)
        tepui_winui_string_free(batch)
        let editor = try #require(JSONDecoder().decode(WinUIMutationBatch.self, from: Data(json.utf8)).mutations.first { $0.widget?.kind == "textEditor" })
        #expect(editor.widget?.showsTextRuns == true)
        #expect(editor.widget?.textSelection == [])
        let handle = try #require(editor.handle)
        for event in [#""type":"textChanged","textValue":"a bolder end""#, #""type":"textSelectionChanged","intValue":2,"endValue":8"#, #""type":"textSelectionChanged","intValue":8,"endValue":2"#] {
            if let answer = tepui_winui_dispatch_event(session, "{\(event),\"handle\":\(handle)}") { tepui_winui_string_free(answer) }
        }
        #expect(String(page.text.characters) == "a bolder end")
        #expect(page.selection.offsets(in: page.text) == 2..<8)
    }

    private enum CanvasAsking { nonisolated(unsafe) static var note: ((String) -> Void)? }

    @Test("tepui_winui_set_accessibility tells the windows there are, and later ones before their first view")
    func accessibilitySettingsViaCAbi() throws {
        struct Shown: View {
            @Environment(\.accessibilityReduceMotion) private var isCalm
            @State private var first: Bool?
            var body: some View {
                Text(verbatim: "calm \(isCalm), first \(first ?? false)").onAppear { first = isCalm }
            }
        }
        func drained(_ session: UInt64) throws -> String {
            let batch = try #require(tepui_winui_drain_batch(session))
            defer { tepui_winui_string_free(batch) }
            return String(cString: batch)
        }
        let early = TepWinUISessionRegistry.shared.createSession { Shown() }
        defer { tepui_winui_set_accessibility(0) }
        defer { tepui_winui_destroy_session(early) }
        #expect(try drained(early).contains("calm false, first false"))
        tepui_winui_set_accessibility(2)
        #expect(try drained(early).contains("calm true, first false"))
        let late = TepWinUISessionRegistry.shared.createSession { Shown() }
        defer { tepui_winui_destroy_session(late) }
        #expect(try drained(late).contains("calm true, first true"))
    }

    @Test("tepui_winui_set_scene_phase updates @Environment(\\.scenePhase) and runs what follows from it")
    func liveWinUIScenePhaseViaCAbi() throws {
        struct PhaseView: View {
            @Environment(\.scenePhase) private var phase
            @State private var saves = 0

            var body: some View {
                Text("\(phase.rawValue) | \(saves)")
                    .onChange(of: phase) { _, new in if new == .background { saves += 1 } }
            }
        }
        let sessionID = TepWinUISessionRegistry.shared.createSession { PhaseView() }
        defer { tepui_winui_destroy_session(sessionID) }
        func text(_ pointer: UnsafeMutablePointer<CChar>?) throws -> String {
            let pointer = try #require(pointer)
            defer { tepui_winui_string_free(pointer) }
            return String(cString: pointer)
        }
        // Before the window opens, so that an app sees itself become active.
        #expect(try text(tepui_winui_drain_batch(sessionID)).contains("inactive | 0"))
        #expect(try text(tepui_winui_set_scene_phase(sessionID, 2)).contains("\"active | 0"))
        #expect(try text(tepui_winui_set_scene_phase(sessionID, 1)).contains("inactive | 0"))
        #expect(try text(tepui_winui_set_scene_phase(sessionID, 0)).contains("background | 1"))
    }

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
        #expect(payload(.nativeHost) { $0.nativeViewData = ["place": "Oslo"] }.nativeViewData == ["place": "Oslo"])
        #expect(payload(.scrollView) { $0.scrollDisabled = true }.scrollDisabled == true)
        #expect(payload(.spacer) { $0.minLength = 40 }.minLength == 40)
        #expect(payload(.spacer) { $0.minLength = .infinity }.minLength == nil)
        #expect(payload(.lazyVGrid) { $0.gridColumnSpecs = ["fixed:80.0", "adaptive:60.0:inf"] }.gridColumnSpecs == ["fixed:80.0", "adaptive:60.0:inf"])
        #expect(payload(.grid) { $0.gridHorizontalSpacing = 12 }.gridHorizontalSpacing == 12)
        let sorted = payload(.table) { $0.sortColumnIndex = 1; $0.sortAscending = false }
        #expect(sorted.sortColumnIndex == 1 && sorted.sortAscending == false)
        #expect(payload(.tabView) { $0.tabViewStyleName = "tabBarOnly" }.tabViewStyle == "tabBarOnly")
        #expect(payload(.tabView) { $0.tabViewStyleName = "sidebarAdaptable" }.tabViewStyle == "sidebarAdaptable")
        #expect(payload(.text) { $0.lineSpacing = 8 }.lineSpacing == 8)

        let combinedShape = payload(.shape) {
            $0.shapeKind = "roundedRectangle"
            $0.cornerRadius = 12
            $0.color = Color.blue.value
            $0.strokeColor = Color.orange.value
            $0.strokeWidth = 3
        }
        #expect(combinedShape.fillHex != nil)
        #expect(combinedShape.strokeHex != nil)
        #expect(combinedShape.strokeWidth == 3)
        #expect(combinedShape.cornerRadius == 12)

        #expect(payload(.toggle) { $0.toggleStyleName = "checkbox" }.toggleStyle == "checkbox")
        #expect(payload(.toggle) { $0.toggleStyleName = "button" }.toggleStyle == "button")
        #expect(payload(.button) { $0.buttonRole = "confirm" }.fluentButtonStyle == "AccentButtonStyle")
        #expect(payload(.button) { $0.buttonRole = "close" }.fluentButtonStyle == "DefaultButtonStyle")
    }

    #if !os(macOS) && !os(iOS) && !os(tvOS) && !os(watchOS) && !os(visionOS)
    @Test("Unmodified `import SwiftUI` DropInSampleView serializes cleanly through TepWinUI wire protocol")
    func dropInSampleSerializesForWinUI3() throws {
        let sessionID = TepWinUISessionRegistry.shared.createSession {
            DropInSampleView()
        }
        defer { tepui_winui_destroy_session(sessionID) }

        let rawPtr = tepui_winui_drain_batch(sessionID)
        #expect(rawPtr != nil)
        if let rawPtr {
            let json = String(cString: rawPtr)
            tepui_winui_string_free(rawPtr)
            let batch = try JSONDecoder().decode(WinUIMutationBatch.self, from: Data(json.utf8))
            #expect(batch.mutations.contains { $0.widget?.nativeControl == "Microsoft.UI.Xaml.Controls.NavigationView" })
            #expect(batch.mutations.contains { $0.widget?.nativeControl == "Microsoft.UI.Xaml.Controls.PasswordBox" })
            #expect(batch.mutations.contains { $0.widget?.nativeControl == "Microsoft.UI.Xaml.Controls.Slider" })
        }
    }
    #endif
}
