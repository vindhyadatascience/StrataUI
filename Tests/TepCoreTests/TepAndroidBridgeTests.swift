import DropInSwiftUISample
import Foundation
import TepAndroid
import Testing
@testable import TepCore

@Suite("TepAndroid Batched Wire Protocol & C-ABI Bridge")
@MainActor
struct TepAndroidBridgeTests {

    @Test("Android: a link that opens the app reaches onOpenURL, also when it comes before the view")
    func linkReachesOnOpenURL() throws {
        struct Receiver: View {
            @State private var links = ""
            var body: some View { Text(verbatim: "links\(links)").onOpenURL { links += " \($0.absoluteString)" } }
        }
        TepPlatformIncomingURLCenter.shared.reset()
        defer { TepPlatformIncomingURLCenter.shared.reset() }
        TepPlatformIncomingURLCenter.shared.deliver(URL(string: "myapp://early")!)
        let sessionID = TepAndroidSessionRegistry.shared.createSession { Receiver() }
        defer { tepui_android_destroy_session(sessionID) }
        let first = try #require(tepui_android_drain_batch(sessionID))
        defer { tepui_android_string_free(first) }

        let diff = try #require("myapp://signed-in?code=1&state=2".withCString { tepui_android_deliver_open_url(sessionID, $0) })
        defer { tepui_android_string_free(diff) }
        let text = String(cString: diff).replacingOccurrences(of: "\\/", with: "/")
        #expect(text.contains("links myapp://early myapp://signed-in?code=1&state=2"))
    }

    @Test("C-ABI single-hop dispatch handles click, toggle, text, slider, focus, and table selection")
    func fullCAbiJsonRoundTrip() throws {
        #expect(tepui_android_abi_version() == 1)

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
                    Text(verbatim: "\(clicks)|\(enabled)|\(query)|\(level)|\(queryFocused)|\(selectedRow ?? "none")")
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

        let sessionID = TepAndroidSessionRegistry.shared.createSession {
            AndroidScreen()
        }
        defer { tepui_android_destroy_session(sessionID) }

        // 1. Drain initial creation batch through C-ABI
        guard let initialPtr = tepui_android_drain_batch(sessionID) else {
            Issue.record("Expected initial batch JSON from tepui_android_drain_batch")
            return
        }
        let initialJSON = String(cString: initialPtr)
        tepui_android_string_free(initialPtr)

        let initialBatch = try JSONDecoder().decode(WireMutationBatch.self, from: Data(initialJSON.utf8))
        #expect(initialBatch.abiVersion == 1)
        #expect(initialBatch.mutations.contains { $0.op == "setRoot" && $0.handle != nil })

        // Locate handles from wire create ops just like Kotlin TepStore does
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
                tepui_android_dispatch_event(sessionID, cStr)
            }
            guard let diffPtr else {
                throw NSError(domain: "TepAndroidBridgeTests", code: 1)
            }
            let diffJSON = String(cString: diffPtr)
            tepui_android_string_free(diffPtr)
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
        tepui_android_destroy_session(sessionID)
        #expect(tepui_android_drain_batch(sessionID) == nil)
    }

    @Test("Wire protocol encodes finite/infinite frames, alignments, shapes, bitmaps, and scroll axes without throwing")
    func wireFidelityFramesShapesBitmapsAndAlignments() throws {
        let pngHeader = Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])

        struct FidelityScreen: View {
            let pngData: Data

            var body: some View {
                ScrollView(.horizontal) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(alignment: .bottom, spacing: 6) {
                            Text("Centered")
                                .multilineTextAlignment(.center)
                                .accessibilityLabel("Centered Header")
                                .frame(minWidth: 40, maxWidth: .infinity, minHeight: 24, maxHeight: 120)
                            Spacer()
                        }
                        Color.blue
                            .frame(width: 32, height: 16)
                        Circle()
                            .fill(.green)
                            .frame(width: 24, height: 24)
                        RoundedRectangle(cornerRadius: 10)
                            .stroke(.orange, lineWidth: 2)
                            .frame(width: 60, height: 30)
                        Image(data: pngData)
                            .frame(width: 48, height: 48)
                    }
                }
            }
        }

        let sessionID = TepAndroidSessionRegistry.shared.createSession {
            FidelityScreen(pngData: pngHeader)
        }
        defer { tepui_android_destroy_session(sessionID) }

        guard let ptr = tepui_android_drain_batch(sessionID) else {
            Issue.record("Expected non-nil JSON batch for FidelityScreen")
            return
        }
        let json = String(cString: ptr)
        tepui_android_string_free(ptr)

        let batch = try JSONDecoder().decode(WireMutationBatch.self, from: Data(json.utf8))
        let widgets = batch.mutations.compactMap(\.widget)

        let scroll = try #require(widgets.first { $0.kind == "scrollView" })
        #expect(scroll.scrollAxes == "horizontal")

        let vStack = try #require(widgets.first { $0.kind == "vStack" })
        #expect(vStack.horizontalAlignment == "leading")

        let hStack = try #require(widgets.first { $0.kind == "hStack" })
        #expect(hStack.verticalAlignment == "bottom")

        let text = try #require(widgets.first { $0.kind == "text" })
        #expect(text.textAlignment == "center")
        #expect(text.accessibilityLabel == "Centered Header")
        #expect(text.minWidth == 40)
        #expect(text.maxWidth == nil)
        #expect(text.fillMaxWidth == true)
        #expect(text.minHeight == 24)
        #expect(text.maxHeight == 120)

        let colorWidget = try #require(widgets.first { $0.kind == "color" })
        #expect(colorWidget.fillColor != nil)
        #expect(colorWidget.width == 32)
        #expect(colorWidget.height == 16)

        let circle = try #require(widgets.first { $0.kind == "shape" && $0.shapeKind == "circle" })
        #expect(circle.fillColor != nil)

        let rounded = try #require(widgets.first { $0.kind == "shape" && $0.shapeKind == "roundedRectangle" })
        #expect(rounded.strokeColor != nil)
        #expect(rounded.strokeWidth == 2)
        #expect(rounded.cornerRadius == 10)

        let image = try #require(widgets.first { $0.kind == "image" })
        #expect(image.imageDataBase64 == pngHeader.base64EncodedString())
    }

    @Test("tepui_android_set_color_scheme updates @Environment(\\.colorScheme) live without losing @State")
    func liveColorSchemeSyncViaCAbi() throws {
        struct ThemeAwareView: View {
            @Environment(\.colorScheme) private var colorScheme
            @State private var taps = 0

            var body: some View {
                VStack {
                    Text("Scheme: \(colorScheme == .dark ? "dark" : "light") | Taps: \(taps)")
                    Button("Tap") { taps += 1 }
                }
            }
        }

        let sessionID = TepAndroidSessionRegistry.shared.createSession {
            ThemeAwareView()
        }
        defer { tepui_android_destroy_session(sessionID) }

        let initialPtr = try #require(tepui_android_drain_batch(sessionID))
        let initialJSON = String(cString: initialPtr)
        tepui_android_string_free(initialPtr)
        let initialBatch = try JSONDecoder().decode(WireMutationBatch.self, from: Data(initialJSON.utf8))
        let buttonHandle = try #require(initialBatch.mutations.first { $0.widget?.kind == "button" }?.handle)
        #expect(initialJSON.contains("Scheme: light | Taps: 0"))

        // Bump @State first so we prove colorScheme switch preserves state
        let clickEvent = try String(decoding: JSONEncoder().encode(WireInboundEvent(type: .click, handle: buttonHandle)), as: UTF8.self)
        let clickPtr = try #require(clickEvent.withCString { tepui_android_dispatch_event(sessionID, $0) })
        tepui_android_string_free(clickPtr)

        // Switch to Dark Mode via C-ABI
        let darkPtr = try #require(tepui_android_set_color_scheme(sessionID, 1))
        let darkJSON = String(cString: darkPtr)
        tepui_android_string_free(darkPtr)
        #expect(darkJSON.contains("Scheme: dark | Taps: 1"))

        // Switch back to Light Mode via C-ABI
        let lightPtr = try #require(tepui_android_set_color_scheme(sessionID, 0))
        let lightJSON = String(cString: lightPtr)
        tepui_android_string_free(lightPtr)
        #expect(lightJSON.contains("Scheme: light | Taps: 1"))
    }

    @Test("TabViewStyle (.sidebarAdaptable, .tabBarOnly, .page, environment default) and gestureKind serialize to Android wire payload")
    func tabViewStyleAndGestureKindWirePayload() throws {
        struct TabStyleScreen: View {
            @State private var tab = 0
            @State private var taps = 0

            var body: some View {
                VStack {
                    TabView(selection: $tab) {
                        Text("One").tabItem { Label("One", systemImage: "house") }.tag(0)
                        Text("Two").tabItem { Label("Two", systemImage: "gear") }.tag(1)
                    }
                    .tabViewStyle(.tabBarOnly)

                    TabView {
                        Text("A").tabItem { Label("A", systemImage: "star") }.tag(0)
                    }
                    .tabViewStyle(.sidebarAdaptable)

                    TabView {
                        Text("Env").tabItem { Label("Env", systemImage: "doc") }.tag(0)
                    }
                    .tepDefaultTabViewStyle(.page)

                    Text("Tap me")
                        .onTapGesture { taps += 1 }
                }
            }
        }

        let sessionID = TepAndroidSessionRegistry.shared.createSession {
            TabStyleScreen()
        }
        defer { tepui_android_destroy_session(sessionID) }

        let ptr = try #require(tepui_android_drain_batch(sessionID))
        let json = String(cString: ptr)
        tepui_android_string_free(ptr)

        let batch = try JSONDecoder().decode(WireMutationBatch.self, from: Data(json.utf8))
        let tabViews = batch.mutations.compactMap(\.widget).filter { $0.kind == "tabView" }
        #expect(tabViews.map(\.tabViewStyle) == ["tabBarOnly", "sidebarAdaptable", "page"])

        let tapGroup = try #require(batch.mutations.compactMap(\.widget).first { $0.kind == "group" && $0.gestureKind == "tap" })
        #expect(tapGroup.gestureKind == "tap")
    }

    @Test("Android wire protocol encodes gradient direction, shadows, and full accessibility semantics")
    func gradientDirectionShadowAndAccessibilityWirePayload() throws {
        struct VisualAuditScreen: View {
            var body: some View {
                VStack {
                    LinearGradient(
                        colors: [.blue, .purple],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .shadow(color: .black, radius: 6)
                    Text("Metric")
                        .accessibilityLabel("CPU Load")
                        .accessibilityValue("42%")
                        .accessibilityHint("Current utilization")
                        .accessibilityIdentifier("metric.cpu")
                    Text("Decorative")
                        .accessibilityHidden(true)
                }
            }
        }

        let sessionID = TepAndroidSessionRegistry.shared.createSession {
            VisualAuditScreen()
        }
        defer { tepui_android_destroy_session(sessionID) }

        let ptr = try #require(tepui_android_drain_batch(sessionID))
        let json = String(cString: ptr)
        tepui_android_string_free(ptr)

        let batch = try JSONDecoder().decode(WireMutationBatch.self, from: Data(json.utf8))
        let widgets = batch.mutations.compactMap(\.widget)

        let grad = try #require(widgets.first { $0.kind == "linearGradient" })
        #expect(grad.gradientStartX == 0.5)
        #expect(grad.gradientStartY == 0.0)
        #expect(grad.gradientEndX == 0.5)
        #expect(grad.gradientEndY == 1.0)
        #expect(grad.shadowRadius == 6)
        #expect(grad.shadowColor != nil)

        let metric = try #require(widgets.first { $0.text == "Metric" })
        #expect(metric.accessibilityLabel == "CPU Load")
        #expect(metric.accessibilityValue == "42%")
        #expect(metric.accessibilityHint == "Current utilization")
        #expect(metric.accessibilityIdentifier == "metric.cpu")

        let hidden = try #require(widgets.first { $0.text == "Decorative" })
        #expect(hidden.accessibilityHidden == true)
    }

    @Test("Android wire protocol tags theme-dependent semantic colors while omitting semantic on fixed colors")
    func themeDependentSemanticColorWireTokens() throws {
        struct ThemeWireView: View {
            var body: some View {
                VStack {
                    Text("Primary")
                    Text("Secondary").foregroundStyle(.secondary)
                    Text("Tertiary").foregroundStyle(.tertiary)
                    RoundedRectangle(cornerRadius: 8).fill(.background)
                    RoundedRectangle(cornerRadius: 8).fill(.background.secondary)
                    RoundedRectangle(cornerRadius: 8).fill(.background.tertiary)
                    RoundedRectangle(cornerRadius: 8).fill(.thinMaterial)
                    Rectangle().fill(.separator)
                    Rectangle().fill(.blue)
                }
            }
        }

        let sessionID = TepAndroidSessionRegistry.shared.createSession {
            ThemeWireView()
        }
        defer { tepui_android_destroy_session(sessionID) }

        let ptr = try #require(tepui_android_drain_batch(sessionID))
        let json = String(cString: ptr)
        tepui_android_string_free(ptr)

        let batch = try JSONDecoder().decode(WireMutationBatch.self, from: Data(json.utf8))
        let widgets = batch.mutations.compactMap(\.widget)

        let primaryText = try #require(widgets.first { $0.text == "Primary" })
        #expect(primaryText.foreground == nil)

        let secondaryText = try #require(widgets.first { $0.text == "Secondary" })
        #expect(secondaryText.foreground?.semantic == "secondary")

        let tertiaryText = try #require(widgets.first { $0.text == "Tertiary" })
        #expect(tertiaryText.foreground?.semantic == "tertiary")

        let shapes = widgets.filter { $0.kind == "shape" }
        #expect(shapes.count == 6)
        #expect(shapes[0].fillColor?.semantic == "background")
        #expect(shapes[1].fillColor?.semantic == "secondaryBackground")
        #expect(shapes[2].fillColor?.semantic == "tertiaryBackground")
        #expect(shapes[3].fillColor?.semantic == "material")
        #expect(shapes[3].fillColor?.a == 0.85)
        #expect(shapes[4].fillColor?.semantic == "separator")
        #expect(shapes[5].fillColor?.semantic == nil)
    }

    @Test("Android wire protocol encodes paddingInsideBackground, toolbarPlacement, spacer minLength, grid specs, and table sort")
    func conformancePass2WireFields() throws {
        struct Row: Identifiable {
            let id: String
            let name: String
        }
        struct ConformanceWireView: View {
            @State private var sortOrder: [TableSortDescriptor<Row>] = [
                TableSortDescriptor(columnTitle: "Name", order: .reverse) { $0.name < $1.name }
            ]
            let rows = [Row(id: "a", name: "Alpha"), Row(id: "b", name: "Beta")]

            var body: some View {
                VStack {
                    Text("Chip")
                        .padding(10)
                        .background(Color.blue.opacity(0.3))
                        .cornerRadius(8)
                    Spacer(minLength: 40)
                    Grid(horizontalSpacing: 12, verticalSpacing: 6) {
                        GridRow {
                            Text("K")
                            Text("V")
                        }
                    }
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 80))], spacing: 8) {
                        Text("Tile 1")
                    }
                    Table(rows, sortOrder: $sortOrder) {
                        TableColumn("Name", value: \.name)
                    }
                }
                .toolbar {
                    ToolbarItem(placement: .navigation) { Button("Lead") {} }
                    ToolbarItem(placement: .bottomBar) { Button("Bottom") {} }
                }
            }
        }

        let sessionID = TepAndroidSessionRegistry.shared.createSession { ConformanceWireView() }
        defer { tepui_android_destroy_session(sessionID) }

        let ptr = try #require(tepui_android_drain_batch(sessionID))
        let json = String(cString: ptr)
        tepui_android_string_free(ptr)

        let batch = try JSONDecoder().decode(WireMutationBatch.self, from: Data(json.utf8))
        let widgets = batch.mutations.compactMap(\.widget)

        let chip = try #require(widgets.first { $0.text == "Chip" })
        #expect(chip.paddingInsideBackground == true)

        let spacer = try #require(widgets.first { $0.kind == "spacer" })
        #expect(spacer.minLength == 40)

        let grid = try #require(widgets.first { $0.kind == "grid" })
        #expect(grid.gridHorizontalSpacing == 12)

        let lazyGrid = try #require(widgets.first { $0.kind == "lazyVGrid" })
        #expect(lazyGrid.gridColumnSpecs?.first?.hasPrefix("adaptive:80") == true)

        let table = try #require(widgets.first { $0.kind == "table" })
        #expect(table.sortColumnIndex == 0)
        #expect(table.sortAscending == false)

        #expect(widgets.contains { $0.toolbarPlacement == "navigation" })
        #expect(widgets.contains { $0.toolbarPlacement == "bottomBar" })
    }

    @Test("Android wire protocol encodes .commands host bar, command menus, and keyboard shortcuts")
    func commandsWirePayloadEncodesMenuBarAndShortcuts() throws {
        struct CommandsWireApp: App {
            @State private var showSidebar = true
            var body: some Scene {
                WindowGroup("Commands") {
                    Text("Body")
                }
                .commands {
                    CommandMenu("Tools") {
                        Button("Run Tool") {}
                            .keyboardShortcut("r", modifiers: [.command, .shift])
                        Divider()
                        Menu("More") {
                            Button("Deep Tool") {}
                        }
                    }
                    CommandGroup(after: .sidebar) {
                        Toggle("Show Sidebar", isOn: $showSidebar)
                    }
                }
            }
        }

        let sessionID = TepAndroidSessionRegistry.shared.createAppSession(CommandsWireApp())
        defer { tepui_android_destroy_session(sessionID) }

        let ptr = try #require(tepui_android_drain_batch(sessionID))
        let json = String(cString: ptr)
        tepui_android_string_free(ptr)

        let batch = try JSONDecoder().decode(WireMutationBatch.self, from: Data(json.utf8))
        let widgets = batch.mutations.compactMap(\.widget)

        let host = try #require(widgets.first { $0.commandMenuRole == "bar" })
        #expect(host.kind == "vStack")

        let menus = widgets.filter { $0.commandMenuRole == "menu" }
        #expect(menus.contains { $0.title == "Tools" })
        #expect(menus.contains { $0.title == "View" })

        let runTool = try #require(widgets.first { $0.title == "Run Tool" })
        #expect(runTool.acceleratorKey == "r")
        #expect(runTool.acceleratorModifiers == ["Ctrl", "Shift"])

        let deepSubmenu = try #require(widgets.first { $0.kind == "menu" && $0.title == "More" })
        #expect(deepSubmenu.commandMenuRole == nil)
    }

    @Test("Android wire protocol encodes textFieldStyle, listStyle, tabBadges, badgeText, tint, and named Image")
    func stylesTintBadgesAndNamedImageWirePayload() throws {
        struct StylesWireView: View {
            @State private var text = ""
            @State private var isOn = true

            var body: some View {
                TabView {
                    VStack {
                        TextField("Plain", text: $text).textFieldStyle(.plain)
                        List {
                            Text("Inbox").badge(3)
                        }
                        .listStyle(.inset)
                        Toggle("Tinted", isOn: $isOn).tint(.orange)
                        Image("tepui-sample")
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    }
                    .tabItem { Label("Controls", systemImage: "slider.horizontal.3") }
                    .badge(2)
                    Text("Other")
                        .tabItem { Label("Other", systemImage: "star") }
                }
            }
        }

        let sessionID = TepAndroidSessionRegistry.shared.createSession { StylesWireView() }
        defer { tepui_android_destroy_session(sessionID) }

        let ptr = try #require(tepui_android_drain_batch(sessionID))
        let json = String(cString: ptr)
        tepui_android_string_free(ptr)

        let batch = try JSONDecoder().decode(WireMutationBatch.self, from: Data(json.utf8))
        let widgets = batch.mutations.compactMap(\.widget)

        let tab = try #require(widgets.first { $0.kind == "tabView" })
        #expect(tab.tabBadges == ["2", ""])

        let field = try #require(widgets.first { $0.kind == "textField" })
        #expect(field.textFieldStyle == "plain")

        let list = try #require(widgets.first { $0.kind == "list" })
        #expect(list.listStyle == "inset")

        let inbox = try #require(widgets.first { $0.text == "Inbox" })
        #expect(inbox.badgeText == "3")

        let toggle = try #require(widgets.first { $0.kind == "toggle" })
        #expect(toggle.tint != nil)

        let img = try #require(widgets.first { $0.kind == "image" })
        #expect(img.imageName == "tepui-sample")
        #expect(img.imageResizable == true)
        #expect(img.imageContentMode == "fill")
    }

    @Test("Android wire protocol encodes animations, transitions, drag/drop, fixed-frame alignment, and table columns")
    func motionFrameAlignmentAndTableWirePayload() throws {
        struct RowItem: Identifiable, Hashable {
            let id: Int
            let name: String
            let size: String
        }

        struct MotionTableWireView: View {
            @State private var dimmed = false
            @State private var dropped = "none"
            @State private var hovered = false
            @State private var selection: Int? = nil
            @State private var customization = TableColumnCustomization<RowItem>()
            let rows = [
                RowItem(id: 0, name: "Alpha", size: "1 KB"),
                RowItem(id: 1, name: "Beta", size: "2 KB"),
            ]

            var body: some View {
                VStack {
                    Button("Toggle") {
                        withAnimation(.easeInOut(duration: 0.4)) {
                            dimmed.toggle()
                        }
                    }
                    Text("Card")
                        .padding(12)
                        .frame(width: 200, height: 60, alignment: .bottomTrailing)
                        .opacity(dimmed ? 0.3 : 1.0)
                        .animation(.easeInOut(duration: 0.4))
                        .transition(.scale)
                        .draggable("payload-1")
                    Text("Dropped: \(dropped) | Hover: \(hovered)")
                        .dropDestination(for: String.self, action: { items, _ in
                            dropped = items.first ?? "empty"
                            return true
                        }, isTargeted: { hovered = $0 })
                    Table(rows, selection: $selection, columnCustomization: $customization) {
                        TableColumn("Name", value: \.name)
                            .customizationID("name")
                        TableColumn("Size", value: \.size)
                            .width(90)
                            .customizationID("size")
                    }
                }
            }
        }

        let sessionID = TepAndroidSessionRegistry.shared.createSession { MotionTableWireView() }
        defer { tepui_android_destroy_session(sessionID) }

        let initialPtr = try #require(tepui_android_drain_batch(sessionID))
        let initialJSON = String(cString: initialPtr)
        tepui_android_string_free(initialPtr)
        let initialBatch = try JSONDecoder().decode(WireMutationBatch.self, from: Data(initialJSON.utf8))
        let widgets = initialBatch.mutations.compactMap(\.widget)

        let card = try #require(widgets.first { $0.text == "Card" })
        #expect(card.paddingInsideFrame == true)
        #expect(card.frameHorizontalAlignment == "trailing")
        #expect(card.frameVerticalAlignment == "bottom")
        #expect(card.animationName == nil, "nothing is animated as it appears for the first time")
        #expect(card.transitionName == "scale")
        #expect(card.dragPayload == "payload-1")

        let dropMutation = try #require(initialBatch.mutations.first { $0.widget?.acceptsDrop == true })
        let dropHandle = try #require(dropMutation.handle)

        let table = try #require(widgets.first { $0.kind == "table" })
        #expect(table.tableColumnWidths == [0, 90])
        #expect(table.tableColumnIDs == ["name", "size"])
        #expect(table.tableColumnTitles == ["Name", "Size"])
        #expect(table.tableColumnShown == [true, true])
        #expect(table.tableSelectionMode == "single")
        #expect(table.totalRowCount == 2)

        // Click button that wraps @State mutation in withAnimation(.easeInOut(duration: 0.4))
        let toggleHandle = try #require(initialBatch.mutations.first { $0.widget?.kind == "button" }?.handle)
        let clickEvent = try String(decoding: JSONEncoder().encode(WireInboundEvent(type: .click, handle: toggleHandle)), as: UTF8.self)
        let animPtr = try #require(clickEvent.withCString { tepui_android_dispatch_event(sessionID, $0) })
        let animJSON = String(cString: animPtr)
        tepui_android_string_free(animPtr)
        let animBatch = try JSONDecoder().decode(WireMutationBatch.self, from: Data(animJSON.utf8))
        #expect(animBatch.animationName == "easeInOut(0.4)")

        // Dispatch inbound drop and hoverChanged events
        let dropEvent = try String(
            decoding: JSONEncoder().encode(WireInboundEvent(type: .drop, handle: dropHandle, textValues: ["hello-drop"])),
            as: UTF8.self
        )
        let dropPtr = try #require(dropEvent.withCString { tepui_android_dispatch_event(sessionID, $0) })
        let dropResp = String(cString: dropPtr)
        tepui_android_string_free(dropPtr)
        #expect(dropResp.contains("Dropped: hello-drop"))

        let hoverEvent = try String(
            decoding: JSONEncoder().encode(WireInboundEvent(type: .hoverChanged, handle: dropHandle, boolValue: true)),
            as: UTF8.self
        )
        let hoverPtr = try #require(hoverEvent.withCString { tepui_android_dispatch_event(sessionID, $0) })
        let hoverResp = String(cString: hoverPtr)
        tepui_android_string_free(hoverPtr)
        #expect(hoverResp.contains("Hover: true"))
    }

    @Test("Android wire encodes shadowX/shadowY, shapeKind, stepped Slider, ScrollView(.both), and split views")
    func androidWireEncodesShadowOffsetsSteppedSliderAndSplits() throws {
        struct WireFixProbe: View {
            @State private var slider = 20.0
            var body: some View {
                VStack {
                    Text("Drop Shadow")
                        .shadow(color: .black, radius: 6, x: 3, y: 5)
                    Circle()
                        .fill(Color.blue)
                        .frame(width: 48, height: 48)
                        .shadow(color: .black, radius: 4, x: 1, y: 2)
                    Slider(value: $slider, in: 0...100, step: 10)
                    ScrollView([.horizontal, .vertical]) {
                        Text("Both axes")
                    }
                    HSplitView {
                        Text("Left")
                        Text("Right")
                    }
                    VSplitView {
                        Text("Top")
                        Text("Bottom")
                    }
                }
            }
        }

        let sessionID = TepAndroidSessionRegistry.shared.createSession {
            WireFixProbe()
        }
        defer { tepui_android_destroy_session(sessionID) }

        let rawPtr = try #require(tepui_android_drain_batch(sessionID))
        let json = String(cString: rawPtr)
        tepui_android_string_free(rawPtr)
        let batch = try JSONDecoder().decode(WireMutationBatch.self, from: Data(json.utf8))
        let widgets = batch.mutations.compactMap(\.widget)

        let text = try #require(widgets.first { $0.text == "Drop Shadow" })
        #expect(text.shadowRadius == 6)
        #expect(text.shadowX == 3)
        #expect(text.shadowY == 5)

        let circle = try #require(widgets.first { $0.kind == "shape" && $0.shapeKind == "circle" })
        #expect(circle.shadowRadius == 4)
        #expect(circle.shadowX == 1)
        #expect(circle.shadowY == 2)

        let slider = try #require(widgets.first { $0.kind == "slider" })
        #expect(slider.stepValue == 10)
        #expect(slider.rangeLower == 0)
        #expect(slider.rangeUpper == 100)

        let scroll = try #require(widgets.first { $0.kind == "scrollView" })
        #expect(scroll.scrollAxes == "both")

        #expect(widgets.contains { $0.kind == "hSplitView" })
        #expect(widgets.contains { $0.kind == "vSplitView" })
    }

    @Test("tepui_android_set_size_class syncs horizontal/vertical size classes live without losing @State and wire encodes helpText")
    func androidSizeClassSyncAndHelpText() throws {
        struct AdaptiveProbe: View {
            @Environment(\.horizontalSizeClass) private var hClass
            @Environment(\.verticalSizeClass) private var vClass
            @State private var count = 0

            var body: some View {
                VStack {
                    Text("Size: \(hClass == .regular ? "R" : "C")/\(vClass == .regular ? "R" : "C") Count:\(count)")
                    Button("Bump") { count += 1 }
                        .help("Increment counter")
                }
            }
        }

        let sessionID = TepAndroidSessionRegistry.shared.createSession(
            environment: {
                var env = EnvironmentValues()
                env.horizontalSizeClass = .compact
                env.verticalSizeClass = .regular
                return env
            }()
        ) {
            AdaptiveProbe()
        }
        defer { tepui_android_destroy_session(sessionID) }

        let initialPtr = try #require(tepui_android_drain_batch(sessionID))
        let initialJSON = String(cString: initialPtr)
        tepui_android_string_free(initialPtr)
        let initialBatch = try JSONDecoder().decode(WireMutationBatch.self, from: Data(initialJSON.utf8))
        let buttonMutation = try #require(initialBatch.mutations.first { $0.widget?.kind == "button" })
        #expect(buttonMutation.widget?.helpText == "Increment counter")
        #expect(initialBatch.mutations.contains { $0.widget?.text == "Size: C/R Count:0" })

        // Bump @State before resizing
        let clickEvent = try String(
            decoding: JSONEncoder().encode(WireInboundEvent(type: .click, handle: try #require(buttonMutation.handle))),
            as: UTF8.self
        )
        let clickPtr = try #require(clickEvent.withCString { tepui_android_dispatch_event(sessionID, $0) })
        let clickJSON = String(cString: clickPtr)
        tepui_android_string_free(clickPtr)
        let clickBatch = try JSONDecoder().decode(WireMutationBatch.self, from: Data(clickJSON.utf8))
        #expect(clickBatch.mutations.contains { $0.widget?.text == "Size: C/R Count:1" })

        // Resize to tablet/desktop (regular x regular) -> @State Count:1 must survive!
        let regularPtr = try #require(tepui_android_set_size_class(sessionID, 1, 1))
        let regularJSON = String(cString: regularPtr)
        tepui_android_string_free(regularPtr)
        let regularBatch = try JSONDecoder().decode(WireMutationBatch.self, from: Data(regularJSON.utf8))
        #expect(regularBatch.mutations.contains { $0.widget?.text == "Size: R/R Count:1" })

        // Resize to phone landscape (regular x compact)
        let landscapePtr = try #require(tepui_android_set_size_class(sessionID, 1, 0))
        let landscapeJSON = String(cString: landscapePtr)
        tepui_android_string_free(landscapePtr)
        let landscapeBatch = try JSONDecoder().decode(WireMutationBatch.self, from: Data(landscapeJSON.utf8))
        #expect(landscapeBatch.mutations.contains { $0.widget?.text == "Size: R/C Count:1" })
    }

    @Test("Pass 8 Android wire encodes keyboardType, autocapitalization, multiline TextField(axis:), transforms, fullScreenCover, and non-Sendable Button callbacks")
    func pass8DropInModifiersAndTransformsEncodeOnAndroidWire() throws {
        struct Pass8Probe: View {
            @State private var amount = ""
            @State private var notes = ""
            @State private var showCover = false
            let onConfirm: () -> Void

            var body: some View {
                VStack {
                    TextField("Amount", text: $amount)
                        .keyboardType(.decimalPad)
                        .textInputAutocapitalization(.never)
                    TextField("Notes", text: $notes, axis: .vertical)
                        .autocapitalization(.words)
                        .lineLimit(4)
                    Text("Rotated Badge")
                        .rotationEffect(.degrees(15))
                        .scaleEffect(x: 1.2, y: 0.9)
                        .offset(x: 8, y: -4)
                        .redacted(reason: .placeholder)
                        .privacySensitive()
                        .layoutPriority(1)
                        .blur(radius: 0)
                        .sensoryFeedback(.success, trigger: showCover)
                    Button(action: onConfirm) {
                        Text("Confirm")
                    }
                    .focusSection()
                }
                .navigationBarBackButtonHidden(true)
                .toolbarTitleDisplayMode(.inline)
                .fullScreenCover(isPresented: $showCover) {
                    Text("Cover Body")
                }
            }
        }

        var confirmed = false
        let sessionID = TepAndroidSessionRegistry.shared.createSession {
            Pass8Probe { confirmed = true }
        }
        defer { tepui_android_destroy_session(sessionID) }

        let rawPtr = try #require(tepui_android_drain_batch(sessionID))
        let json = String(cString: rawPtr)
        tepui_android_string_free(rawPtr)
        let batch = try JSONDecoder().decode(WireMutationBatch.self, from: Data(json.utf8))
        let widgets = batch.mutations.compactMap(\.widget)

        let amountField = try #require(widgets.first { $0.placeholder == "Amount" })
        #expect(amountField.keyboardType == "decimalPad")
        #expect(amountField.autocapitalization == "never")
        #expect(amountField.isMultiline == nil)

        let notesField = try #require(widgets.first { $0.placeholder == "Notes" })
        #expect(notesField.isMultiline == true)
        #expect(notesField.autocapitalization == "words")
        #expect(notesField.lineLimit == 4)

        let rotated = try #require(widgets.first { $0.text == "Rotated Badge" })
        #expect(abs((rotated.rotationDegrees ?? 0) - 15) < 0.001)
        // Scaled and moved after it was turned, so by another widget: one widget scales first.
        let scaled = try #require(widgets.first { $0.scaleX == 1.2 })
        #expect(scaled.scaleY == 0.9)
        #expect(scaled.offsetX == 8)
        #expect(scaled.offsetY == -4)

        #expect(widgets.contains { $0.kind == "sheet" })

        let confirmButton = try #require(batch.mutations.first { $0.widget?.kind == "button" })
        let clickEvent = try String(
            decoding: JSONEncoder().encode(WireInboundEvent(type: .click, handle: try #require(confirmButton.handle))),
            as: UTF8.self
        )
        let clickPtr = try #require(clickEvent.withCString { tepui_android_dispatch_event(sessionID, $0) })
        tepui_android_string_free(clickPtr)
        #expect(confirmed == true)
    }

    @Test("Android wire protocol encodes lineSpacing and chained shape fill+stroke")
    func androidWireEncodesLineSpacingAndChainedShapeFillStroke() throws {
        let sessionID = TepAndroidSessionRegistry.shared.createSession {
            VStack {
                Text("Spaced Paragraph")
                    .lineSpacing(8)
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color.blue)
                    .stroke(Color.white, lineWidth: 2)
            }
        }
        defer { tepui_android_destroy_session(sessionID) }

        let rawPtr = try #require(tepui_android_drain_batch(sessionID))
        let json = String(cString: rawPtr)
        tepui_android_string_free(rawPtr)

        let batch = try JSONDecoder().decode(WireMutationBatch.self, from: Data(json.utf8))
        let widgets = batch.mutations.compactMap(\.widget)

        let textWidget = try #require(widgets.first { $0.text == "Spaced Paragraph" })
        #expect(textWidget.lineSpacing == 8)

        let shapeWidget = try #require(widgets.first { $0.kind == "shape" })
        #expect(shapeWidget.shapeKind == "roundedRectangle")
        #expect(shapeWidget.fillColor == WireRGBA(Color.blue.value))
        #expect(shapeWidget.strokeColor == WireRGBA(Color.white.value))
        #expect(shapeWidget.strokeWidth == 2)
    }

    @Test("Android wire protocol encodes toggleStyle (.checkbox/.button), segmented pickerStyle, and ButtonRole (.close/.confirm)")
    func androidWireEncodesToggleStyleAndModernButtonRoles() throws {
        let sessionID = TepAndroidSessionRegistry.shared.createSession {
            VStack {
                Toggle("Agree", isOn: Binding.constant(true))
                    .toggleStyle(.checkbox)
                Toggle("Starred", isOn: Binding.constant(false))
                    .toggleStyle(.button)
                Picker("View", selection: Binding.constant(0)) {
                    Text("Grid").tag(0)
                    Text("List").tag(1)
                }
                .pickerStyle(SegmentedPickerStyle())
                Button(role: .close) {}
                Button(role: .confirm) {}
            }
        }
        defer { tepui_android_destroy_session(sessionID) }

        let rawPtr = try #require(tepui_android_drain_batch(sessionID))
        let json = String(cString: rawPtr)
        tepui_android_string_free(rawPtr)

        let batch = try JSONDecoder().decode(WireMutationBatch.self, from: Data(json.utf8))
        let widgets = batch.mutations.compactMap(\.widget)

        let checkboxToggle = try #require(widgets.first { $0.kind == "toggle" && $0.title == "Agree" })
        #expect(checkboxToggle.toggleStyle == "checkbox")

        let buttonToggle = try #require(widgets.first { $0.kind == "toggle" && $0.title == "Starred" })
        #expect(buttonToggle.toggleStyle == "button")

        let segmentedPicker = try #require(widgets.first { $0.kind == "picker" })
        #expect(segmentedPicker.pickerStyle == "segmented")

        let closeBtn = try #require(widgets.first { $0.kind == "button" && $0.buttonRole == "close" })
        #expect(closeBtn.title == "Close")

        let confirmBtn = try #require(widgets.first { $0.kind == "button" && $0.buttonRole == "confirm" })
        #expect(confirmBtn.title == "Confirm")
    }

    @Test("tepui_android_set_viewport_size syncs live GeometryReader viewport dimensions")
    func viewportSizeUpdatesGeometryReaderLive() throws {
        struct ViewportProbe: View {
            var body: some View {
                GeometryReader { proxy in
                    Text("VP:\(Int(proxy.size.width))x\(Int(proxy.size.height))")
                }
                .frame(height: 28)
            }
        }

        let sessionID = TepAndroidSessionRegistry.shared.createSession {
            ViewportProbe()
        }
        defer { tepui_android_destroy_session(sessionID) }

        if let initialPtr = tepui_android_drain_batch(sessionID) {
            tepui_android_string_free(initialPtr)
        }

        let resizedPtr = try #require(tepui_android_set_viewport_size(sessionID, 412, 915))
        let resizedJSON = String(cString: resizedPtr)
        tepui_android_string_free(resizedPtr)
        let batch = try JSONDecoder().decode(WireMutationBatch.self, from: Data(resizedJSON.utf8))
        #expect(batch.mutations.contains { $0.widget?.text == "VP:412x28" })
    }

    @Test("Harmony Wave 3: Font.TextStyle, FontWeight, font.italic() & monospacedDigit serialize on Android wire (strata-nhz)")
    func harmonyWave3TypographyWireSerialization() throws {
        struct TypeScreen: View {
            var body: some View {
                VStack {
                    Text("Display")
                        .font(.largeTitle)
                    Text("Counter")
                        .font(.headline.italic())
                        .monospacedDigit()
                    Text("Light Caption")
                        .font(.caption.weight(.light))
                }
            }
        }

        let sessionID = TepAndroidSessionRegistry.shared.createSession { TypeScreen() }
        defer { tepui_android_destroy_session(sessionID) }

        let rawPtr = try #require(tepui_android_drain_batch(sessionID))
        let json = String(cString: rawPtr)
        tepui_android_string_free(rawPtr)

        let batch = try JSONDecoder().decode(WireMutationBatch.self, from: Data(json.utf8))
        let texts = batch.mutations.compactMap(\.widget).filter { $0.kind == "text" }

        let display = try #require(texts.first { $0.text == "Display" })
        #expect(display.fontTextStyle == "largeTitle")

        let counter = try #require(texts.first { $0.text == "Counter" })
        #expect(counter.fontTextStyle == "headline")
        #expect(counter.isItalic == true)
        #expect(counter.isMonospacedDigit == true)

        let caption = try #require(texts.first { $0.text == "Light Caption" })
        #expect(caption.fontTextStyle == "caption")
        #expect(caption.fontWeight == "light")
    }

    @Test("Android C-ABI round-trips 4-byte UTF-8 emojis and supplementary Unicode across Text and TextField")
    func androidWireRoundTripsEmojiAndUnicode() throws {
        struct EmojiScreen: View {
            @State private var note = "🚀 Launch"
            var body: some View {
                VStack {
                    Text("Status: \(note)")
                    TextField("Note", text: $note)
                }
            }
        }

        let sessionID = TepAndroidSessionRegistry.shared.createSession { EmojiScreen() }
        defer { tepui_android_destroy_session(sessionID) }

        let initialPtr = try #require(tepui_android_drain_batch(sessionID))
        let initialJSON = String(cString: initialPtr)
        tepui_android_string_free(initialPtr)
        let initialBatch = try JSONDecoder().decode(WireMutationBatch.self, from: Data(initialJSON.utf8))
        #expect(initialBatch.mutations.contains { $0.widget?.text == "Status: 🚀 Launch" })
        let fieldHandle = try #require(initialBatch.mutations.first { $0.widget?.kind == "textField" }?.handle)

        let inbound = try String(
            decoding: JSONEncoder().encode(WireInboundEvent(type: .textChanged, handle: fieldHandle, textValue: "🎉 Ready — 日本語")),
            as: UTF8.self
        )
        let diffPtr = try #require(inbound.withCString { tepui_android_dispatch_event(sessionID, $0) })
        let diffJSON = String(cString: diffPtr)
        tepui_android_string_free(diffPtr)
        let diffBatch = try JSONDecoder().decode(WireMutationBatch.self, from: Data(diffJSON.utf8))
        #expect(diffBatch.mutations.contains { $0.widget?.text == "Status: 🎉 Ready — 日本語" })
    }

    @Test("Android wire protocol encodes raster point size, interpolation quality, stackSizedBy, and coalesced sizeChanged batches")
    func rasterPointSizeInterpolationOverlayAndCoalescedGeometryEvents() throws {
        struct GeometryAndRasterView: View {
            @State private var measuredA = CGSize.zero
            @State private var measuredB = CGSize.zero

            private var rgbaData: Data {
                Data(repeating: 0xFF, count: 60 * 30 * 4)
            }

            var body: some View {
                VStack {
                    Image(rgba: rgbaData, width: 60, height: 30, scale: 3.0)
                        .interpolation(.none)
                    Text("Decorated")
                        .overlay { Color.blue }
                        .background { Color.gray }
                    Text("A: \(Int(measuredA.width))x\(Int(measuredA.height))")
                        .onGeometryChange(for: CGSize.self, of: { $0.size }) { measuredA = $0 }
                    Text("B: \(Int(measuredB.width))x\(Int(measuredB.height))")
                        .onGeometryChange(for: CGSize.self, of: { $0.size }) { measuredB = $0 }
                }
            }
        }

        let sessionID = TepAndroidSessionRegistry.shared.createSession {
            GeometryAndRasterView()
        }
        defer { tepui_android_destroy_session(sessionID) }

        let initialPtr = try #require(tepui_android_drain_batch(sessionID))
        let initialJSON = String(cString: initialPtr)
        tepui_android_string_free(initialPtr)
        let initialBatch = try JSONDecoder().decode(WireMutationBatch.self, from: Data(initialJSON.utf8))

        let imagePayload = try #require(initialBatch.mutations.compactMap(\.widget).first { $0.kind == "image" })
        #expect(imagePayload.imagePointWidth == 20.0)
        #expect(imagePayload.imagePointHeight == 10.0)
        #expect(imagePayload.imageInterpolation == "none")

        let zStacks = initialBatch.mutations.compactMap(\.widget).filter { $0.kind == "zStack" }
        #expect(zStacks.contains { $0.stackSizedBy == "first" })
        #expect(zStacks.contains { $0.stackSizedBy == "last" })

        let geomHandles = initialBatch.mutations
            .filter { $0.widget?.kind == "group" && $0.widget?.gestureKind == "geometry" }
            .compactMap(\.handle)
        #expect(geomHandles.count == 2)

        // Dispatch both laid-out sizes in a single JSON array and verify one coalesced diff updates both texts.
        let events = [
            WireInboundEvent(type: .sizeChanged, handle: geomHandles[0], doubleValue: 320, heightValue: 180),
            WireInboundEvent(type: .sizeChanged, handle: geomHandles[1], doubleValue: 640, heightValue: 240),
        ]
        let arrayJSON = try String(decoding: JSONEncoder().encode(events), as: UTF8.self)
        let diffPtr = try #require(arrayJSON.withCString { tepui_android_dispatch_event(sessionID, $0) })
        let diffJSON = String(cString: diffPtr)
        tepui_android_string_free(diffPtr)
        let diffBatch = try JSONDecoder().decode(WireMutationBatch.self, from: Data(diffJSON.utf8))

        #expect(diffBatch.mutations.contains { $0.widget?.text == "A: 320x180" })
        #expect(diffBatch.mutations.contains { $0.widget?.text == "B: 640x240" })
    }

    #if !os(macOS) && !os(iOS) && !os(tvOS) && !os(watchOS) && !os(visionOS)
    @Test("CGImage shouldInterpolate == false propagates nearest-neighbor interpolation to Android wire payload")
    func cgImageShouldInterpolatePropagatesToWirePayload() throws {
        let pixels = Data(repeating: 0xFF, count: 40 * 20 * 4)
        let provider = try #require(CGDataProvider(data: pixels))
        let cgImage = try #require(CGImage(
            width: 40,
            height: 20,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: 40 * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue),
            provider: provider,
            shouldInterpolate: false
        ))

        #expect(cgImage.shouldInterpolate == false)
        let img = Image(decorative: cgImage, scale: 2.0)
        #expect(img.imageInterpolation == Image.Interpolation.none)

        let sessionID = TepAndroidSessionRegistry.shared.createSession {
            img
        }
        defer { tepui_android_destroy_session(sessionID) }

        let ptr = try #require(tepui_android_drain_batch(sessionID))
        let json = String(cString: ptr)
        tepui_android_string_free(ptr)
        let batch = try JSONDecoder().decode(WireMutationBatch.self, from: Data(json.utf8))
        let imagePayload = try #require(batch.mutations.compactMap(\.widget).first { $0.kind == "image" })
        #expect(imagePayload.imagePointWidth == 20.0)
        #expect(imagePayload.imagePointHeight == 10.0)
        #expect(imagePayload.imageInterpolation == "none")
    }

    @Test("Custom Layout reads LayoutValueKey values and PlainButtonStyle normalizes to plain")
    func layoutValueKeyAndPlainButtonStyleNormalization() throws {
        struct TrailingColumnKey: LayoutValueKey {
            static let defaultValue = false
        }

        struct TwoColumnTestLayout: Layout {
            func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
                CGSize(width: proposal.width ?? 600, height: 200)
            }

            func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
                for subview in subviews {
                    let x: CGFloat = subview[TrailingColumnKey.self] ? 320 : 20
                    subview.place(at: CGPoint(x: x, y: 10), proposal: ProposedViewSize(width: 260, height: nil))
                }
            }
        }

        let sessionID = TepAndroidSessionRegistry.shared.createSession {
            TwoColumnTestLayout {
                Button("Left") {}
                    .buttonStyle(PlainButtonStyle())
                Text("Right")
                    .layoutValue(key: TrailingColumnKey.self, value: true)
            }
        }
        defer { tepui_android_destroy_session(sessionID) }

        let ptr = try #require(tepui_android_drain_batch(sessionID))
        let json = String(cString: ptr)
        tepui_android_string_free(ptr)
        let batch = try JSONDecoder().decode(WireMutationBatch.self, from: Data(json.utf8))
        let widgets = batch.mutations.compactMap(\.widget)

        let leftBtn = try #require(widgets.first { $0.kind == "button" && $0.title == "Left" })
        #expect(leftBtn.buttonStyle == "plain")
        #expect(widgets.contains { $0.offsetX == 20.0 })
        #expect(widgets.contains { $0.offsetX == 320.0 })
    }

    @Test("ViewThatFits candidate probing suppresses onAppear and task side effects")
    func viewThatFitsProbingSuppressesLifecycleSideEffects() throws {
        final class ProbeCounter {
            var appearCount = 0
        }
        let counter = ProbeCounter()

        let sessionID = TepAndroidSessionRegistry.shared.createSession {
            ViewThatFits(in: .horizontal) {
                Text("Candidate A")
                    .onAppear { counter.appearCount += 1 }
                Text("Candidate B")
                    .onAppear { counter.appearCount += 10 }
            }
        }
        defer { tepui_android_destroy_session(sessionID) }

        #expect(counter.appearCount == 1)
    }

    @Test(".tint propagates through EnvironmentValues to descendants and Color.accentColor")
    func tintPropagatesToDescendantsAndAccentColor() throws {
        let brand = Color(red: 0.71, green: 0.21, blue: 0.58)
        let sessionID = TepAndroidSessionRegistry.shared.createSession {
            VStack {
                Text("Accented")
                    .foregroundStyle(Color.accentColor)
                Button("Action") {}
            }
            .tint(brand)
        }
        defer { tepui_android_destroy_session(sessionID) }

        let ptr = try #require(tepui_android_drain_batch(sessionID))
        let json = String(cString: ptr)
        tepui_android_string_free(ptr)
        let batch = try JSONDecoder().decode(WireMutationBatch.self, from: Data(json.utf8))
        let widgets = batch.mutations.compactMap(\.widget)

        let text = try #require(widgets.first { $0.text == "Accented" })
        #expect(abs((text.foreground?.r ?? 0) - 0.71) < 0.02)
        #expect(abs((text.foreground?.b ?? 0) - 0.58) < 0.02)

        let btn = try #require(widgets.first { $0.kind == "button" && $0.title == "Action" })
        #expect(abs((btn.tint?.r ?? 0) - 0.71) < 0.02)
    }

    @Test("TepAssetCatalog parses Xcode AccentColor.colorset light and dark appearances")
    func assetCatalogParsesXcodeAdaptiveAccentColorSet() throws {
        let json = """
        {
          "colors" : [
            {
              "color" : {
                "color-space" : "srgb",
                "components" : { "alpha" : "1.000", "red" : "0xB5", "green" : "0x36", "blue" : "0x94" }
              },
              "idiom" : "universal"
            },
            {
              "appearances" : [ { "appearance" : "luminosity", "value" : "dark" } ],
              "color" : {
                "color-space" : "srgb",
                "components" : { "alpha" : "1.000", "red" : "0xC4", "green" : "0x42", "blue" : "0xA2" }
              },
              "idiom" : "universal"
            }
          ]
        }
        """
        let parsed = try #require(TepAssetCatalog.parseAdaptiveColorSet(data: Data(json.utf8)))
        #expect(abs(parsed.light.red - (181.0 / 255.0)) < 0.01)
        #expect(abs(parsed.light.green - (54.0 / 255.0)) < 0.01)
        #expect(abs(parsed.light.blue - (148.0 / 255.0)) < 0.01)
        #expect(abs(parsed.dark.red - (196.0 / 255.0)) < 0.01)
        #expect(abs(parsed.dark.green - (66.0 / 255.0)) < 0.01)
        #expect(abs(parsed.dark.blue - (162.0 / 255.0)) < 0.01)
    }

    @Test("Button action spawning an async Task mutating TabView @State updates selection via wakeup/drain")
    func asyncTaskFromButtonActionMutatesTabViewState() async throws {
        enum SampleTab: Hashable { case first, second }
        struct ChildView: View {
            var onTrigger: () -> Void
            var body: some View {
                Button("Trigger Async") {
                    onTrigger()
                }
                .buttonStyle(.plain)
            }
        }
        struct RootTabHost: View {
            @State private var selectedTab: SampleTab = .first
            var body: some View {
                TabView(selection: $selectedTab) {
                    ChildView {
                        Task { await switchToSecond() }
                    }
                    .tabItem { Label("First", systemImage: "house") }
                    .tag(SampleTab.first)

                    Text("Second Tab Body")
                        .tabItem { Label("Second", systemImage: "chart.bar") }
                        .tag(SampleTab.second)
                }
            }

            func switchToSecond() async {
                selectedTab = .second
            }
        }

        let sessionID = TepAndroidSessionRegistry.shared.createSession {
            RootTabHost()
        }
        defer { tepui_android_destroy_session(sessionID) }

        let initialPtr = try #require(tepui_android_drain_batch(sessionID))
        let initialJSON = String(cString: initialPtr)
        tepui_android_string_free(initialPtr)
        let initialBatch = try JSONDecoder().decode(WireMutationBatch.self, from: Data(initialJSON.utf8))
        let buttonHandle = try #require(initialBatch.mutations.first { $0.widget?.kind == "button" }?.handle)

        let clickEvent = try String(
            decoding: JSONEncoder().encode(WireInboundEvent(type: .click, handle: buttonHandle)),
            as: UTF8.self
        )
        let clickPtr = try #require(clickEvent.withCString { tepui_android_dispatch_event(sessionID, $0) })
        let clickJSON = String(cString: clickPtr)
        tepui_android_string_free(clickPtr)

        var allMutations = (try JSONDecoder().decode(WireMutationBatch.self, from: Data(clickJSON.utf8))).mutations
        for _ in 0..<20 {
            if allMutations.contains(where: { $0.widget?.text == "Second Tab Body" }) {
                break
            }
            await Task.yield()
            try await Task.sleep(for: .milliseconds(10))
            if let drainPtr = tepui_android_drain_batch(sessionID) {
                let drainJSON = String(cString: drainPtr)
                tepui_android_string_free(drainPtr)
                allMutations.append(contentsOf: (try JSONDecoder().decode(WireMutationBatch.self, from: Data(drainJSON.utf8))).mutations)
            }
        }
        #expect(allMutations.contains(where: { $0.widget?.text == "Second Tab Body" }))
    }

    @Test("Chained .padding() accumulates edges and chained .frame() preserves outer centering container")
    func chainedPaddingAndFramesPreserveLayoutConstraints() throws {
        struct ChainedHeader: View {
            var body: some View {
                Text("Header Banner")
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                    .padding(.bottom, 12)
                    .frame(maxWidth: 960, alignment: .leading)
                    .frame(maxWidth: .infinity)
            }
        }

        let sessionID = TepAndroidSessionRegistry.shared.createSession {
            ChainedHeader()
        }
        defer { tepui_android_destroy_session(sessionID) }

        let rawPtr = try #require(tepui_android_drain_batch(sessionID))
        let json = String(cString: rawPtr)
        tepui_android_string_free(rawPtr)
        let batch = try JSONDecoder().decode(WireMutationBatch.self, from: Data(json.utf8))
        let widgets = batch.mutations.compactMap(\.widget)

        let outerCenter = try #require(widgets.first { $0.kind == "group" && $0.fillMaxWidth == true })
        #expect(outerCenter.frameHorizontalAlignment == "center")

        let textWidget = try #require(widgets.first { $0.kind == "text" && $0.text == "Header Banner" })
        #expect(textWidget.maxWidth == 960)
        #expect(textWidget.frameHorizontalAlignment == "leading")
        #expect(textWidget.padding?.leading == 20)
        #expect(textWidget.padding?.trailing == 20)
        #expect(textWidget.padding?.top == 8)
        #expect(textWidget.padding?.bottom == 12)
    }
    #endif

    #if !os(macOS) && !os(iOS) && !os(tvOS) && !os(watchOS) && !os(visionOS)
    @Test("Unmodified `import SwiftUI` DropInSampleView serializes cleanly through TepAndroid wire protocol")
    func dropInSampleSerializesForAndroidCompose() throws {
        let sessionID = TepAndroidSessionRegistry.shared.createSession {
            DropInSampleView()
        }
        defer { tepui_android_destroy_session(sessionID) }

        let rawPtr = tepui_android_drain_batch(sessionID)
        #expect(rawPtr != nil)
        if let rawPtr {
            let json = String(cString: rawPtr)
            tepui_android_string_free(rawPtr)
            let batch = try JSONDecoder().decode(WireMutationBatch.self, from: Data(json.utf8))
            #expect(batch.mutations.contains { $0.widget?.kind == "navigationSplitView" })
            #expect(batch.mutations.contains { $0.widget?.kind == "table" })
            #expect(batch.mutations.contains { $0.widget?.kind == "slider" })
            #expect(batch.mutations.contains { $0.widget?.kind == "secureField" })
        }
    }

    @Test("TepAndroid delivers incoming URLs to onOpenURL and forwards outgoing openURL requests")
    func androidIncomingAndOutgoingURLBridge() throws {
        TepPlatformIncomingURLCenter.shared.reset()
        TepPlatformURLOpener.handler = nil
        defer {
            TepPlatformIncomingURLCenter.shared.reset()
            TepPlatformURLOpener.handler = nil
            tepui_android_set_open_url_callback(nil, nil)
        }

        final class Collector {
            var incoming: [String] = []
            var outgoing: [String] = []
        }
        let collector = Collector()
        let box = Unmanaged.passRetained(collector)
        defer { box.release() }

        tepui_android_set_open_url_callback({ cURL, rawCtx in
            guard let cURL, let rawCtx else { return }
            let target = Unmanaged<Collector>.fromOpaque(rawCtx).takeUnretainedValue()
            target.outgoing.append(String(cString: cURL))
        }, box.toOpaque())

        struct URLBridgeTestView: View {
            @Environment(\.openURL) private var openURL
            let collector: Collector
            var body: some View {
                Button("Launch External") {
                    openURL(URL(string: "https://example.com/auth")!)
                }
                .onOpenURL { url in
                    collector.incoming.append(url.absoluteString)
                }
            }
        }

        let sessionID = TepAndroidSessionRegistry.shared.createSession {
            URLBridgeTestView(collector: collector)
        }
        defer { tepui_android_destroy_session(sessionID) }

        let initialRaw = tepui_android_drain_batch(sessionID)
        let initialJSON = try #require(initialRaw.map { String(cString: $0) })
        tepui_android_string_free(initialRaw)
        let initialBatch = try JSONDecoder().decode(WireMutationBatch.self, from: Data(initialJSON.utf8))
        let buttonHandle = try #require(initialBatch.mutations.first { $0.widget?.kind == "button" }?.handle)

        // Tap button -> triggers @Environment(\.openURL) -> C callback receives URL.
        let clickEvent = "{\"type\":\"click\",\"handle\":\(buttonHandle)}"
        let clickDiff = clickEvent.withCString { tepui_android_dispatch_event(sessionID, $0) }
        tepui_android_string_free(clickDiff)
        #expect(collector.outgoing == ["https://example.com/auth"])

        // Incoming URL delivered from host -> triggers SwiftUI .onOpenURL handler.
        let incomingDiff = "demoapp://callback?code=42".withCString {
            tepui_android_deliver_open_url(sessionID, $0)
        }
        #expect(incomingDiff != nil)
        tepui_android_string_free(incomingDiff)
        #expect(collector.incoming == ["demoapp://callback?code=42"])
    }
    #endif
}
