import Foundation
import Observation
#if canImport(CGTK4Adwaita)
import CGTK4Adwaita
#endif
@testable import TepGTK
import TepMapKit
import Testing
@testable import TepCore

@Observable @MainActor
private final class SeveralRootViewsModel {
    var showsMore = false
}

@Suite("GTK4 + libadwaita Live Backend & Styling", .serialized)
@MainActor
struct GTK4LiveBackendTests {

    @Test("The scene phase is that of all windows together, and active until one has had the focus")
    func scenePhaseOfWindows() {
        let front = (isActive: true, isSuspended: false), behind = (isActive: false, isSuspended: false)
        let hidden = (isActive: false, isSuspended: true)
        var phases = GTK4ScenePhaseTracker()
        #expect(phases.update([behind]) == .active)
        #expect(phases.update([behind, front]) == .active)
        #expect(phases.update([behind, behind]) == .inactive)
        #expect(phases.update([hidden, behind]) == .inactive)
        #expect(phases.update([hidden, hidden]) == .background)
        #expect(phases.update([hidden, behind]) == .inactive)
        #expect(phases.update([hidden, front]) == .active)
    }

    @Test("GTK4StyleRenderer emits scoped CSS for font, foreground, and background modifiers")
    func cssRuleGeneration() {
        var props = WidgetProperties()
        props.font = Font.system(size: 28, weight: .semibold, design: .monospaced)
        props.foregroundColor = .blue
        props.backgroundColor = .white
        props.borderColor = .orange
        props.borderWidth = 2
        props.cornerRadius = 8
        props.shadowColor = .black
        props.shadowRadius = 4
        props.shadowX = 1
        props.shadowY = 2
        props.gradientStops = [
            GradientStop(color: ColorValue.blue, location: 0),
            GradientStop(color: ColorValue.purple, location: 1),
        ]

        let handle = WidgetHandle(rawValue: 42)
        let css = GTK4StyleRenderer.cssRules(for: props, handle: handle)

        #expect(css.hasPrefix(".tepui-w-42 { "))
        #expect(css.contains("font-size: 21pt;"))
        #expect(css.contains("font-weight: 600;"))
        #expect(css.contains("font-family: monospace;"))
        #expect(css.contains("color: rgba("))
        #expect(css.contains("background-color: rgba(255, 255, 255, 1.0);"))
        #expect(css.contains("border: 2px solid rgba("))
        #expect(css.contains("border-radius: 8px;"))
        #expect(css.contains("box-shadow: 1px 2px 4px rgba("))
        #expect(css.contains("background-image: linear-gradient("))

        // Semantic Font.TextStyle uses native libadwaita CSS classes instead of hardcoded Apple pt sizes
        var semanticFontProps = WidgetProperties()
        semanticFontProps.font = Font.title.monospaced()
        semanticFontProps.isMonospacedDigit = true
        semanticFontProps.foregroundColor = .secondary
        let adwClasses = GTK4StyleRenderer.adwaitaCSSClasses(for: semanticFontProps, kind: .text)
        #expect(adwClasses.contains("title-2"))
        #expect(adwClasses.contains("monospace"))
        #expect(adwClasses.contains("numeric"))
        #expect(adwClasses.contains("dimmed"))
        let semanticCSS = GTK4StyleRenderer.cssRules(for: semanticFontProps, handle: handle, kind: .text)
        #expect(!semanticCSS.contains("font-size:"))
        #expect(!semanticCSS.contains("color: alpha(@window_fg_color"))

        // Unstyled widget produces no CSS override so native Adwaita theme applies untouched
        let emptyCSS = GTK4StyleRenderer.cssRules(for: WidgetProperties(), handle: handle)
        #expect(emptyCSS.isEmpty)

        // Shape fill, stroke, circle border-radius, and directional gradient CSS
        var shapeProps = WidgetProperties()
        shapeProps.color = .green
        shapeProps.shapeKind = "circle"
        shapeProps.strokeColor = .orange
        shapeProps.strokeWidth = 3
        shapeProps.gradientStops = [
            GradientStop(color: ColorValue.blue, location: 0),
            GradientStop(color: ColorValue.purple, location: 1),
        ]
        shapeProps.gradientStart = .top
        shapeProps.gradientEnd = .bottom
        let shapeCSS = GTK4StyleRenderer.cssRules(for: shapeProps, handle: WidgetHandle(rawValue: 7))
        #expect(shapeCSS.contains("background-color: rgba("))
        #expect(shapeCSS.contains("border: 3px solid rgba("))
        #expect(shapeCSS.contains("border-radius: 9999px;"))
        #expect(shapeCSS.contains("linear-gradient(to bottom,"))
    }

    @Test("GTK4StyleRenderer maps theme-dependent semantic colors to libadwaita named CSS colors")
    func semanticThemeColorsMapToAdwaitaCSS() {
        #expect(GTK4StyleRenderer.cssColor(.primary) == "@window_fg_color")
        #expect(GTK4StyleRenderer.cssColor(.secondary) == "alpha(@window_fg_color, 0.55)")
        #expect(GTK4StyleRenderer.cssColor(.tertiary) == "alpha(@window_fg_color, 0.38)")
        #expect(GTK4StyleRenderer.cssColor(.accentColor) == "@accent_color")
        #expect(GTK4StyleRenderer.cssColor(.accentColor, role: .background) == "@accent_bg_color")
        #expect(GTK4StyleRenderer.cssColor(BackgroundStyle().resolvedColorValue!) == "@window_bg_color")
        #expect(GTK4StyleRenderer.cssColor(BackgroundStyle().secondary.resolvedColorValue!) == "@view_bg_color")
        #expect(GTK4StyleRenderer.cssColor(BackgroundStyle().tertiary.resolvedColorValue!) == "@card_bg_color")
        #expect(GTK4StyleRenderer.cssColor(Material.thinMaterial.resolvedColorValue!) == "alpha(@headerbar_bg_color, 0.85)")
        #expect(GTK4StyleRenderer.cssColor(SeparatorShapeStyle().resolvedColorValue!) == "@borders")

        // Fixed RGB colors stay literal rgba(...)
        #expect(GTK4StyleRenderer.cssColor(.blue).hasPrefix("rgba("))

        var cardProps = WidgetProperties()
        cardProps.foregroundColor = .secondary
        cardProps.backgroundColor = BackgroundStyle().secondary.resolvedColorValue
        cardProps.borderColor = SeparatorShapeStyle().resolvedColorValue
        cardProps.borderWidth = 1
        let css = GTK4StyleRenderer.cssRules(for: cardProps, handle: WidgetHandle(rawValue: 99))
        #expect(GTK4StyleRenderer.adwaitaCSSClasses(for: cardProps).contains("dimmed"))
        #expect(css.contains("background-color: @view_bg_color;"))
        #expect(css.contains("border: 1px solid @borders;"))

        // paddingInsideBackground emits CSS padding inside the background; outer padding uses margins instead
        var chipProps = WidgetProperties()
        chipProps.padding = EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12)
        chipProps.paddingInsideBackground = true
        chipProps.backgroundColor = .blue
        let chipCSS = GTK4StyleRenderer.cssRules(for: chipProps, handle: WidgetHandle(rawValue: 100))
        #expect(chipCSS.contains("padding: 8px 12px 8px 12px;"))

        var outerProps = WidgetProperties()
        outerProps.padding = EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12)
        outerProps.paddingInsideBackground = false
        outerProps.backgroundColor = .blue
        let outerCSS = GTK4StyleRenderer.cssRules(for: outerProps, handle: WidgetHandle(rawValue: 101))
        #expect(!outerCSS.contains("padding:"))

        #expect(GTK4StyleRenderer.toolbarSlot(for: "navigation") == "leading")
        #expect(GTK4StyleRenderer.toolbarSlot(for: "principal") == "principal")
        #expect(GTK4StyleRenderer.toolbarSlot(for: "primaryAction") == "trailing")
        #expect(GTK4StyleRenderer.toolbarSlot(for: "bottomBar") == "bottom")
        #expect(GTK4StyleRenderer.toolbarSlot(for: "keyboard") == "hidden")

        var tintedProps = WidgetProperties()
        tintedProps.tintColor = .orange
        let tintCSS = GTK4StyleRenderer.cssRules(for: tintedProps, handle: WidgetHandle(rawValue: 102))
        #expect(tintCSS.contains("--accent-bg-color: rgba("))
        #expect(tintCSS.contains(".tepui-w-102:checked"))
        #expect(tintCSS.contains(".tepui-w-102 switch:checked"))
        #expect(tintCSS.contains("background-color: rgba("))

        #expect(GTK4StyleRenderer.animationDurationMs(for: Animation.easeInOut(duration: 0.4).name) == 400)
        #expect(GTK4StyleRenderer.animationDurationMs(for: Animation.spring.name) == 500)
        #expect(GTK4StyleRenderer.animationDurationMs(for: Animation.default.name) == 350)

        var animatedProps = WidgetProperties()
        animatedProps.animationName = Animation.linear(duration: 1.0).name
        let animCSS = GTK4StyleRenderer.cssRules(for: animatedProps, handle: WidgetHandle(rawValue: 103))
        #expect(animCSS.contains("transition: opacity 1000ms linear, background-color 1000ms linear, color 1000ms linear;"))

        // paddingInsideFrame emits CSS padding inside the fixed frame
        var framedProps = WidgetProperties()
        framedProps.padding = EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8)
        framedProps.paddingInsideFrame = true
        let framedCSS = GTK4StyleRenderer.cssRules(for: framedProps, handle: WidgetHandle(rawValue: 104))
        #expect(framedCSS.contains("padding: 8px 8px 8px 8px;"))

        // lineSpacing emits unitless CSS line-height and chained fill+stroke emits both background-color and border
        var spacedProps = WidgetProperties()
        spacedProps.font = Font(pointSize: 16)
        spacedProps.lineSpacing = 8
        let spacedCSS = GTK4StyleRenderer.cssRules(for: spacedProps, handle: WidgetHandle(rawValue: 105), kind: .text)
        #expect(spacedCSS.contains("line-height: 1.50;"))

        var combinedShapeProps = WidgetProperties()
        combinedShapeProps.shapeKind = "roundedRectangle"
        combinedShapeProps.cornerRadius = 10
        combinedShapeProps.color = Color.blue.value
        combinedShapeProps.strokeColor = Color.orange.value
        combinedShapeProps.strokeWidth = 3
        let shapeCSS = GTK4StyleRenderer.cssRules(for: combinedShapeProps, handle: WidgetHandle(rawValue: 106), kind: .shape)
        #expect(shapeCSS.contains("background-color:"))
        #expect(shapeCSS.contains("border: 3px solid"))
        #expect(shapeCSS.contains("border-radius: 10px;"))

        // Table column widths resolve to fixed vs flexible GTK4 column specs
        var tableProps = WidgetProperties()
        tableProps.columnTitles = ["Name", "Size"]
        tableProps.tableColumnWidths = [0, 90]
        let cols = GTK4StyleRenderer.tableColumnLayout(for: tableProps)
        #expect(cols.count == 2)
        #expect(cols[0] == GTK4StyleRenderer.TableColumnSpec(title: "Name", fixedWidth: nil, isExpand: true))
        #expect(cols[1] == GTK4StyleRenderer.TableColumnSpec(title: "Size", fixedWidth: 90, isExpand: false))

        // Drop and hover handlers round-trip on GTK4AdwaitaBackend
        let gtk = GTK4AdwaitaBackend(enableLiveDisplay: false)
        var dropped: [String] = []
        var hovered = false
        let h = WidgetHandle(rawValue: 77)
        gtk.setDropReceived({ dropped = $0; return true }, for: h)
        gtk.setHoverChanged({ hovered = $0 }, for: h)
        gtk.dispatchHoverChange(true, on: h)
        #expect(hovered == true)
        #expect(gtk.dispatchDrop(["tepui payload"], on: h) == true)
        #expect(dropped == ["tepui payload"])
    }

    @Test("GTK4StyleRenderer partitions .commands host children into command menus and window content")
    func partitionCommandMenuHostSplitsMenusAndContent() {
        let fileMenuHandle = WidgetHandle(rawValue: 1)
        let toolsMenuHandle = WidgetHandle(rawValue: 2)
        let contentHandle = WidgetHandle(rawValue: 3)

        var fileProps = WidgetProperties()
        fileProps.title = "File"
        fileProps.isCommandMenu = true

        var toolsProps = WidgetProperties()
        toolsProps.title = "Tools"
        toolsProps.isCommandMenu = true

        var contentProps = WidgetProperties()
        contentProps.text = "Body"

        let descriptors: [WidgetHandle: WidgetDescriptor] = [
            fileMenuHandle: WidgetDescriptor(kind: .menu, properties: fileProps),
            toolsMenuHandle: WidgetDescriptor(kind: .menu, properties: toolsProps),
            contentHandle: WidgetDescriptor(kind: .text, properties: contentProps),
        ]

        let parts = GTK4StyleRenderer.partitionCommandMenuHost(
            children: [fileMenuHandle, toolsMenuHandle, contentHandle],
            descriptors: descriptors
        )
        #expect(parts.menus == [fileMenuHandle, toolsMenuHandle])
        #expect(parts.content == [contentHandle])
    }

    @Test("GTK4StyleRenderer emits radial-gradient, text-shadow, GTK accelerators, and lazy grid track plans")
    func styleRendererRadialGradientTextShadowAcceleratorAndLazyGridPlan() {
        var radialProps = WidgetProperties()
        radialProps.gradientStops = [
            GradientStop(color: ColorValue.red, location: 0),
            GradientStop(color: ColorValue.blue, location: 1),
        ]
        let radialCSS = GTK4StyleRenderer.cssRules(for: radialProps, handle: WidgetHandle(rawValue: 70), kind: .radialGradient)
        #expect(radialCSS.contains("radial-gradient("))

        var textShadowProps = WidgetProperties()
        textShadowProps.shadowRadius = 4
        textShadowProps.shadowX = 1
        textShadowProps.shadowY = 2
        textShadowProps.shadowColor = .black
        let textShadowCSS = GTK4StyleRenderer.cssRules(for: textShadowProps, handle: WidgetHandle(rawValue: 71), kind: .text)
        #expect(textShadowCSS.contains("text-shadow: 1px 2px 4px"))
        let boxShadowCSS = GTK4StyleRenderer.cssRules(for: textShadowProps, handle: WidgetHandle(rawValue: 72), kind: .vStack)
        #expect(boxShadowCSS.contains("box-shadow: 1px 2px 4px"))

        let accel = GTK4StyleRenderer.gtkAccelerator(
            for: KeyboardShortcutDescriptor(key: "r", modifiers: [.command, .shift])
        )
        #expect(accel == "<Control><Shift>r")
        let returnAccel = GTK4StyleRenderer.gtkAccelerator(
            for: KeyboardShortcutDescriptor(key: "\r", modifiers: .command)
        )
        #expect(returnAccel == "<Control>Return")
        for (key, name) in [(",", "comma"), ("-", "minus"), ("[", "bracketleft"), ("\u{F700}", "Up"), ("\u{F704}", "F1"), ("7", "7")] {
            #expect(GTK4StyleRenderer.gtkAccelerator(for: KeyboardShortcutDescriptor(key: key, modifiers: .command)) == "<Control>\(name)")
        }

        let adaptivePlan = GTK4StyleRenderer.lazyGridTrackPlan(
            specs: ["adaptive:80:160"],
            fallbackCount: nil,
            availableSize: 300,
            spacing: 8
        )
        #expect(adaptivePlan.trackCount == 3)
        #expect(adaptivePlan.isHomogeneous == true)

        let fixedPlan = GTK4StyleRenderer.lazyGridTrackPlan(
            specs: ["fixed:90", "flexible:10:10000"],
            fallbackCount: nil,
            availableSize: 300,
            spacing: 8
        )
        #expect(fixedPlan.trackCount == 2)
        #expect(fixedPlan.fixedTrackSizes == [90, nil])
        #expect(fixedPlan.isHomogeneous == false)
    }

    @Test("GTK4 nativeWidgetName maps ToggleStyle variants to GtkCheckButton, GtkToggleButton, and GtkSwitch")
    func gtk4ToggleStyleWidgetClassMapping() {
        var checkProps = WidgetProperties()
        checkProps.toggleStyleName = "checkbox"
        #expect(GTK4AdwaitaBackend.nativeWidgetName(for: WidgetDescriptor(kind: .toggle, properties: checkProps)) == "GtkCheckButton")

        var buttonProps = WidgetProperties()
        buttonProps.toggleStyleName = "button"
        #expect(GTK4AdwaitaBackend.nativeWidgetName(for: WidgetDescriptor(kind: .toggle, properties: buttonProps)) == "GtkToggleButton")

        #expect(GTK4AdwaitaBackend.nativeWidgetName(for: WidgetDescriptor(kind: .toggle, properties: WidgetProperties())) == "GtkSwitch")
    }

    #if os(Linux)
    @Test("Live GTK4 + libadwaita widgets mount, emit GObject signals, and patch state end-to-end")
    func liveGTK4SignalRoundTrip() {
        struct LiveGTKForm: View {
            @State private var count = 0
            @State private var enabled = false
            @State private var query = "init"

            var body: some View {
                NavigationSplitView {
                    Text("Sidebar")
                } detail: {
                    VStack(spacing: 10) {
                        Text("Count: \(count) | \(enabled ? "on" : "off") | \(query)")
                            .font(.title)
                            .foregroundStyle(.blue)
                        Button("Increment") {
                            count += 1
                        }
                        Toggle("Active", isOn: $enabled)
                        TextField("Query", text: $query)
                    }
                    .padding(12)
                }
            }
        }

        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else {
            // Headless environment without DISPLAY/Xvfb: skip live widget assertions gracefully.
            return
        }

        let reconciler = Reconciler(backend: backend)
        reconciler.mount(LiveGTKForm())

        let rootHandle = backend.currentRoot!
        #expect(backend.liveWidgetTypeName(for: rootHandle) == "AdwNavigationSplitView")

        let panes = backend.children(of: rootHandle)
        #expect(panes.count == 2)
        let detailStack = panes[1]
        #expect(backend.liveWidgetTypeName(for: detailStack) == "TepuiStackBox")

        let detailChildren = backend.children(of: detailStack)
        #expect(detailChildren.count == 4)
        let labelHandle = detailChildren[0]
        let buttonHandle = detailChildren[1]
        let switchHandle = detailChildren[2]
        let entryHandle = detailChildren[3]

        #expect(backend.liveWidgetTypeName(for: labelHandle) == "GtkLabel")
        #expect(backend.liveWidgetTypeName(for: buttonHandle) == "GtkButton")
        #expect(backend.liveWidgetTypeName(for: switchHandle) == "GtkBox")
        #expect(backend.liveToggleLabelText(for: switchHandle) == "Active")
        #expect(backend.liveWidgetTypeName(for: entryHandle) == "GtkEntry")

        #expect(backend.liveLabelText(for: labelHandle) == "Count: 0 | off | init")
        #expect(backend.liveButtonLabel(for: buttonHandle) == "Increment")
        #expect(backend.liveSwitchIsActive(for: switchHandle) == false)
        #expect(backend.liveEntryText(for: entryHandle) == "init")

        // 1. Fire real GTK4 "clicked" signal on GtkButton -> Swift @State -> live GtkLabel update
        backend.emitNativeClick(for: buttonHandle)
        #expect(backend.liveLabelText(for: labelHandle) == "Count: 1 | off | init")

        // 2. Toggle real GtkSwitch -> GTK "notify::active" -> Swift @Binding -> live GtkLabel update
        backend.emitNativeSwitchToggle(for: switchHandle, isOn: true)
        #expect(backend.liveLabelText(for: labelHandle) == "Count: 1 | on | init")

        // 3. Edit real GtkEntry -> GTK "changed" -> Swift @Binding -> live GtkLabel update
        backend.emitNativeTextEdit(for: entryHandle, text: "hello")
        #expect(backend.liveLabelText(for: labelHandle) == "Count: 1 | on | hello")
    }

    @Test("Live GTK4 deep controls: GtkDropDown Picker, GtkProgressBar, GtkLevelBar, GtkPaned, GtkSearchEntry, Cairo Canvas")
    func liveGTK4DeepControls() throws {
        struct DeepGTKView: View {
            @State private var env = "dev"
            @State private var search = ""

            var body: some View {
                HSplitView {
                    VStack {
                        Text("Env: \(env) | Search: \(search)")
                        Picker("Env", selection: $env) {
                            Text("Dev").tag("dev")
                            Text("Staging").tag("staging")
                            Text("Prod").tag("prod")
                        }
                        ProgressView("Upload", value: 0.75, total: 1.0)
                        Gauge(value: 60, in: 0...100) {
                            Text("Load")
                        }
                        Canvas { ctx, _ in
                            ctx.fill(Path(LayoutRect(x: 0, y: 0, width: 40, height: 20)), with: .color(.blue))
                        }
                    }
                    .searchable(text: $search, prompt: "Find")

                    Text("Secondary Pane")
                }
            }
        }

        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }

        let reconciler = Reconciler(backend: backend)
        reconciler.mount(DeepGTKView())

        let root = backend.currentRoot!
        #expect(backend.liveWidgetTypeName(for: root) == "GtkPaned")

        let panes = backend.children(of: root)
        #expect(panes.count == 2)
        let searchHandle = panes[0]
        #expect(backend.liveWidgetTypeName(for: searchHandle) == "GtkBox")
        #expect(backend.liveSearchEntryTypeName(for: searchHandle) == "GtkSearchEntry")
        #expect(backend.liveSearchPlaceholder(for: searchHandle) == "Find")
        #expect(backend.liveSearchContentChildCount(for: searchHandle) == 1)

        let stack = backend.children(of: searchHandle)[0]
        #expect(backend.liveWidgetHasNativeParent(for: stack) == true)
        let controls = backend.children(of: stack)
        #expect(controls.count == 5)
        let statusLabel = controls[0]
        let pickerHandle = controls[1]
        // Neither bar has a text of its own: the title of one is above it, and the label of the other beside it.
        #expect(backend.children(of: controls[2]).compactMap { backend.liveWidgets[$0]?.kind } == [.text, .progress])
        let progressHandle = try #require(backend.children(of: controls[2]).last)
        let gaugeHandle = try #require(backend.liveWidgets.first { $0.value.kind == .gauge }?.key)
        let canvasHandle = try #require(backend.children(of: controls[4]).first)

        #expect(backend.liveWidgetTypeName(for: pickerHandle) == "GtkBox")
        #expect(backend.livePickerControlTypeName(for: pickerHandle) == "GtkDropDown")
        #expect(backend.liveWidgetTypeName(for: progressHandle) == "GtkProgressBar")
        #expect(backend.liveWidgetTypeName(for: gaugeHandle) == "GtkLevelBar")
        #expect(backend.liveWidgetTypeName(for: canvasHandle) == "GtkDrawingArea")

        #expect(abs((backend.liveProgressFraction(for: progressHandle) ?? 0) - 0.75) < 0.01)
        #expect(abs((backend.liveLevelBarValue(for: gaugeHandle) ?? 0) - 0.6) < 0.01)

        // Select "Prod" (index 2) on live GtkDropDown -> notify::selected -> Swift @State -> live GtkLabel
        backend.emitNativeDropDownSelect(for: pickerHandle, index: 2)
        #expect(backend.liveDropDownSelected(for: pickerHandle) == 2)
        #expect(backend.liveLabelText(for: statusLabel) == "Env: prod | Search: ")

        // Edit live GtkSearchEntry -> changed -> Swift @Binding -> live GtkLabel
        backend.emitNativeTextEdit(for: searchHandle, text: "alpha")
        #expect(backend.liveLabelText(for: statusLabel) == "Env: prod | Search: alpha")
    }

    @Test("Live AdwStyleManager notify::dark syncs @Environment(\\.colorScheme) into a live GtkLabel")
    func liveGTK4ColorSchemeSync() {
        struct GTKThemeView: View {
            @Environment(\.colorScheme) private var colorScheme

            var body: some View {
                Text("GTK Theme: \(colorScheme == .dark ? "dark" : "light")")
            }
        }

        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }

        GTK4ColorSchemeObserver.setAdwaitaColorSchemeOverride(-1)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(GTKThemeView())
        let observer = GTK4ColorSchemeObserver(reconciler: reconciler)
        defer {
            observer.stop()
            GTK4ColorSchemeObserver.setAdwaitaColorSchemeOverride(0)
        }

        let labelHandle = backend.currentRoot!
        #expect(backend.liveLabelText(for: labelHandle) == "GTK Theme: light")

        GTK4ColorSchemeObserver.setAdwaitaColorSchemeOverride(1)
        #expect(backend.liveLabelText(for: labelHandle) == "GTK Theme: dark")

        GTK4ColorSchemeObserver.setAdwaitaColorSchemeOverride(-1)
        #expect(backend.liveLabelText(for: labelHandle) == "GTK Theme: light")
    }

    @Test("GTK4MainQueueBridge drains async .task updates via g_idle_add into a live GtkLabel")
    func liveGTK4AsyncTaskWakeupBridge() async {
        struct AsyncGTKView: View {
            @State private var status = "Loading..."

            var body: some View {
                Text("Async: \(status)")
                    .task {
                        try? await Task.sleep(for: .milliseconds(25))
                        status = "Ready"
                    }
            }
        }

        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }

        let reconciler = Reconciler(backend: backend)
        let wakeupBridge = GTK4MainQueueBridge(reconciler: reconciler)
        defer {
            wakeupBridge.stop()
            reconciler.unmount()
        }

        reconciler.mount(AsyncGTKView())
        let labelHandle = backend.currentRoot!
        #expect(backend.liveLabelText(for: labelHandle) == "Async: Loading...")

        // Wait for async .task completion and pump GLib's idle queue with zero user input
        for _ in 0..<40 {
            wakeupBridge.scheduleIdleFlush()
            GTK4MainQueueBridge.iteratePendingMainLoopEvents()
            if backend.liveLabelText(for: labelHandle) == "Async: Ready" {
                break
            }
            try? await Task.sleep(for: .milliseconds(25))
        }

        #expect(backend.liveLabelText(for: labelHandle) == "Async: Ready")
    }

    @Test("Live GTK4 TabView honors .tabViewStyle (sidebar default vs .tabBarOnly) and switches tabs on click")
    func liveGTK4AdaptiveTabViewStyle() {
        struct AdaptiveGTKTabView: View {
            @State private var selected = 0
            @State private var topOnly = false

            var body: some View {
                VStack {
                    Button("Toggle Style") { topOnly.toggle() }
                    if topOnly {
                        TabView(selection: $selected) {
                            Text("Tab Zero").tabItem { Label("Home", systemImage: "house") }.tag(0)
                            Text("Tab One").tabItem { Label("Settings", systemImage: "gear") }.tag(1)
                        }
                        .tabViewStyle(.tabBarOnly)
                    } else {
                        TabView(selection: $selected) {
                            Text("Tab Zero").tabItem { Label("Home", systemImage: "house") }.tag(0)
                            Text("Tab One").tabItem { Label("Settings", systemImage: "gear") }.tag(1)
                        }
                    }
                }
            }
        }

        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }

        let reconciler = Reconciler(backend: backend)
        reconciler.mount(AdaptiveGTKTabView())

        let root = backend.currentRoot!
        let children = backend.children(of: root)
        let toggleBtn = children[0]
        let defaultTabView = children[1]

        // Default on Linux desktop: sidebar (horizontal outer box)
        #expect(backend.liveTabViewIsSidebar(for: defaultTabView) == true)
        let firstLabel = backend.children(of: defaultTabView)[0]
        #expect(backend.liveLabelText(for: firstLabel) == "Tab Zero")

        // Click second native GTK tab button -> switches content to "Tab One"
        backend.emitNativeTabSelect(for: defaultTabView, index: 1)
        let secondLabel = backend.children(of: defaultTabView)[0]
        #expect(backend.liveLabelText(for: secondLabel) == "Tab One")

        // Flip to .tabViewStyle(.tabBarOnly) -> top tab bar (vertical outer box)
        backend.emitNativeClick(for: toggleBtn)
        let topBarTabView = backend.children(of: root)[1]
        #expect(backend.liveTabViewIsSidebar(for: topBarTabView) == false)
    }

    @Test("Live GTK4 fidelity: Image(data:) GdkTexture, horizontal ScrollView, GtkMenuButton, GtkGestureClick, and maxWidth: .infinity")
    func liveGTK4RendererFidelity() {
        let validPNG = Data([
            0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
            0x00, 0x00, 0x00, 0x08, 0x00, 0x00, 0x00, 0x08, 0x08, 0x06, 0x00, 0x00, 0x00, 0xC4, 0x0F, 0xBE,
            0x8B, 0x00, 0x00, 0x00, 0x96, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x15, 0xCA, 0xA1, 0x11, 0x02,
            0x51, 0x0C, 0x40, 0x41, 0x2A, 0xB9, 0x36, 0x68, 0x83, 0x36, 0x30, 0xA9, 0x21, 0x83, 0x39, 0x1F,
            0x81, 0xC1, 0x86, 0x0E, 0x6E, 0xD2, 0x00, 0x26, 0x06, 0x83, 0x8C, 0xC3, 0x47, 0xD0, 0x41, 0x78,
            0x7F, 0xF5, 0x9E, 0x36, 0xF9, 0xCD, 0x59, 0xBE, 0x73, 0x91, 0xCF, 0x5C, 0xE5, 0x35, 0x37, 0x39,
            0xE6, 0x21, 0xCF, 0x39, 0xE4, 0x3E, 0x6F, 0xD9, 0xE7, 0xB4, 0x29, 0x41, 0x09, 0x4A, 0x50, 0x82,
            0x12, 0x94, 0xA0, 0x04, 0x5D, 0xC1, 0x08, 0x46, 0x30, 0x82, 0x11, 0x8C, 0x60, 0x04, 0x23, 0xD8,
            0x0A, 0x4E, 0x70, 0x82, 0x13, 0x9C, 0xE0, 0x04, 0x27, 0x38, 0xC1, 0x57, 0x08, 0x42, 0x10, 0x82,
            0x10, 0x84, 0x20, 0x04, 0x21, 0x08, 0xB1, 0x42, 0x12, 0x92, 0x90, 0x84, 0x24, 0x24, 0x21, 0x09,
            0x49, 0xC8, 0x15, 0x8A, 0x50, 0x84, 0x22, 0x14, 0xA1, 0x08, 0x45, 0x28, 0x42, 0xAD, 0xD0, 0x84,
            0x26, 0x34, 0xA1, 0x09, 0x4D, 0x68, 0x42, 0x13, 0x7A, 0x9F, 0x3F, 0x0D, 0xDD, 0xB7, 0x41, 0xB6,
            0x4D, 0xF4, 0x82, 0x00, 0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
        ])

        struct FidelityGTKView: View {
            let pngData: Data
            @State private var taps = 0

            var body: some View {
                VStack(spacing: 8) {
                    Text("Taps: \(taps)")
                        .frame(maxWidth: .infinity)
                        .onTapGesture { taps += 1 }
                    Image(data: pngData)
                        .frame(width: 32, height: 32)
                    ScrollView(.horizontal) {
                        HStack {
                            Text("Chip A")
                            Text("Chip B")
                        }
                    }
                    Menu("Actions") {
                        Button("Boost") { taps += 10 }
                    }
                }
            }
        }

        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }

        let reconciler = Reconciler(backend: backend)
        reconciler.mount(FidelityGTKView(pngData: validPNG))

        let root = backend.currentRoot!
        let children = backend.children(of: root)
        #expect(children.count == 4)

        let tapGroup = children[0]
        let label = backend.children(of: tapGroup)[0]
        let imageHandle = children[1]
        let scrollHandle = children[2]
        let menuHandle = children[3]

        #expect(backend.liveWidgetHExpand(for: label) == true)
        #expect(backend.liveLabelText(for: label) == "Taps: 0")
        backend.emitNativeTapGesture(for: tapGroup)
        #expect(backend.liveLabelText(for: label) == "Taps: 1")

        #expect(backend.liveImageHasTexture(for: imageHandle) == true)
        #expect(backend.liveScrollAllowsHorizontal(for: scrollHandle) == true)
        #expect(backend.liveWidgetTypeName(for: menuHandle) == "GtkMenuButton")
    }

    @Test("Live GTK4 mounts theme-dependent semantic styles cleanly under Light and Dark AdwStyleManager")
    func liveGTK4SemanticThemeStyles() {
        struct SemanticGTKThemeView: View {
            var body: some View {
                VStack(spacing: 8) {
                    Text("Primary")
                    Text("Secondary").foregroundStyle(.secondary)
                    Text("Tertiary").foregroundStyle(.tertiary)
                    RoundedRectangle(cornerRadius: 8).fill(.background)
                    RoundedRectangle(cornerRadius: 8).fill(.background.secondary)
                    RoundedRectangle(cornerRadius: 8).fill(.thinMaterial)
                    Rectangle().fill(.separator)
                }
            }
        }

        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }

        let reconciler = Reconciler(backend: backend)
        reconciler.mount(SemanticGTKThemeView())

        let root = backend.currentRoot!
        let children = backend.children(of: root)
        #expect(children.count == 7)
        #expect(backend.liveLabelText(for: children[1]) == "Secondary")
        #expect(backend.liveLabelText(for: children[2]) == "Tertiary")
    }

    @Test("Live GTK4 mounts .commands scenes into a horizontal GtkBox menu bar above content")
    func liveGTK4CommandsMenuBar() {
        struct CommandsGTKApp: App {
            @State private var enabled = true
            var body: some Scene {
                WindowGroup("Commands") {
                    Text("Window Body")
                }
                .commands {
                    CommandMenu("Tools") {
                        Button("Run") {}
                    }
                    CommandGroup(after: .sidebar) {
                        Toggle("Show Sidebar", isOn: $enabled)
                    }
                }
            }
        }

        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }

        let reconciler = Reconciler(backend: backend)
        reconciler.mount(AppSceneView(CommandsGTKApp()))

        let root = backend.currentRoot!
        #expect(backend.liveCommandMenuBarIsHorizontal(for: root) == true)
        #expect(backend.liveCommandMenuBarCount(for: root) == 3)
    }

    @Test("Live GTK4 aligns fixed-frame labels and sizes Table header + fixed-width columns")
    func liveGTK4FrameAlignmentAndTableColumns() {
        struct TableItem: Identifiable {
            let id: Int
            let name: String
            let size: String
        }

        struct FrameAndTableView: View {
            let items = [TableItem(id: 0, name: "Item 0", size: "0 KB")]
            var body: some View {
                VStack {
                    Text("Framed center")
                        .padding(8)
                        .frame(width: 220, height: 60)
                    Text("Framed leading")
                        .frame(width: 220, height: 40, alignment: .leading)
                    Table(items) {
                        TableColumn("Name", value: \.name)
                        TableColumn("Size", value: \.size)
                            .width(90)
                    }
                }
            }
        }

        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }

        let reconciler = Reconciler(backend: backend)
        reconciler.mount(FrameAndTableView())

        let root = backend.currentRoot!
        let children = backend.children(of: root)
        #expect(children.count == 3)

        let centerLabel = children[0]
        let leadingLabel = children[1]
        let tableHandle = children[2]

        #expect(backend.liveLabelXAlign(for: centerLabel) == 0.5)
        #expect(backend.liveLabelXAlign(for: leadingLabel) == 0.0)
        #expect(backend.liveWidgetWidthRequest(for: centerLabel) == 220)
        #expect(backend.liveTableHeaderCount(for: tableHandle) == 2)

        let rows = backend.children(of: tableHandle)
        #expect(rows.count == 1)
        let cells = backend.children(of: rows[0])
        #expect(cells.count == 2)
        #expect(backend.liveWidgetWidthRequest(for: cells[1]) == 90)
    }

    @Test("Live GTK4 ZStack attaches base and overlay children into GtkOverlay")
    func liveGTK4ZStackOverlayAttachesChildren() {
        struct OverlayView: View {
            var body: some View {
                ZStack(alignment: .bottomTrailing) {
                    Text("Base Layer")
                    Text("Overlay Badge")
                    Text("Top Badge")
                }
            }
        }

        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }

        let reconciler = Reconciler(backend: backend)
        reconciler.mount(OverlayView())

        let root = backend.currentRoot!
        #expect(backend.liveWidgetTypeName(for: root) == "TepuiStackOverlay")
        #expect(backend.liveOverlayChildCount(for: root) == 3)
        for child in backend.children(of: root) {
            #expect(backend.liveWidgetHasNativeParent(for: child) == true)
        }
    }

    @Test("Live GTK4 .searchable preserves modified content, sets prompt, filters, and surfaces ancestor NavigationStack title")
    func liveGTK4SearchableAndNavigationHeader() {
        struct SearchNavView: View {
            @State private var query = ""
            private let fruits = ["Apple", "Apricot", "Banana", "Cherry", "Grape"]

            private var matches: [String] {
                query.isEmpty ? fruits : fruits.filter { $0.localizedCaseInsensitiveContains(query) }
            }

            var body: some View {
                NavigationStack {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Matches: \(matches.count)")
                        List(matches, id: \.self) { Text($0) }
                    }
                    .navigationTitle("Fruit")
                    .searchable(text: $query, prompt: "Search fruit")
                }
            }
        }

        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }

        let reconciler = Reconciler(backend: backend)
        reconciler.mount(SearchNavView())

        let navStack = backend.currentRoot!
        #expect(backend.liveNavStackHeaderVisible(for: navStack) == true)
        #expect(backend.liveNavStackTitle(for: navStack) == "Fruit")
        #expect(backend.liveNavStackBackButtonVisible(for: navStack) == false)

        let searchBar = backend.children(of: navStack)[0]
        #expect(backend.liveSearchEntryTypeName(for: searchBar) == "GtkSearchEntry")
        #expect(backend.liveSearchPlaceholder(for: searchBar) == "Search fruit")
        #expect(backend.liveSearchContentChildCount(for: searchBar) == 1)

        let vStack = backend.children(of: searchBar)[0]
        #expect(backend.liveWidgetHasNativeParent(for: vStack) == true)
        let matchesLabel = backend.children(of: vStack)[0]
        #expect(backend.liveLabelText(for: matchesLabel) == "Matches: 5")

        backend.emitNativeTextEdit(for: searchBar, text: "ap")
        #expect(backend.liveLabelText(for: matchesLabel) == "Matches: 3")
    }

    @Test("Live GTK4 .toolbar lays out leading/principal/trailing in GtkCenterBox, hides .keyboard, and puts .bottomBar in a horizontal bottom bar")
    func liveGTK4ToolbarPlacements() {
        struct ToolbarView: View {
            @State private var added = 0

            var body: some View {
                VStack {
                    Text("Rows: \(added + 3)")
                }
                .toolbar {
                    ToolbarItem(placement: .navigation) {
                        Button("Lead") {}
                    }
                    ToolbarItem(placement: .principal) {
                        Text("Principal")
                    }
                    ToolbarItem(placement: .primaryAction) {
                        Button("Add") { added += 1 }
                    }
                    ToolbarItemGroup(placement: .bottomBar) {
                        Button("Archive") {}
                        Button("Delete") {}
                    }
                    ToolbarItem(placement: .keyboard) {
                        Button("Done typing") {}
                    }
                    Button("Bare") {}
                }
            }
        }

        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }

        let reconciler = Reconciler(backend: backend)
        reconciler.mount(ToolbarView())

        let toolbar = backend.currentRoot!
        #expect(backend.liveToolbarHasTopBar(for: toolbar) == true)
        let slots = backend.liveToolbarTopSlotCounts(for: toolbar)
        #expect(slots?.leading == 1)
        #expect(slots?.principal == 1)
        #expect(slots?.trailing == 2) // primaryAction + bare automatic button
        #expect(backend.liveToolbarBottomCount(for: toolbar) == 1)
        #expect(backend.liveToolbarBottomIsHorizontal(for: toolbar) == true)

        // Click "Add" button inside the toolbar item and verify content updates
        let contentStack = backend.children(of: toolbar)[0]
        let rowsLabel = backend.children(of: contentStack)[0]
        #expect(backend.liveLabelText(for: rowsLabel) == "Rows: 3")
        let addBtn = findFirstWidget(in: backend, root: toolbar) {
            backend.descriptor(for: $0)?.kind == .button && backend.descriptor(for: $0)?.properties.title == "Add"
        }
        #expect(addBtn != nil)
        if let addBtn {
            backend.emitNativeClick(for: addBtn)
            #expect(backend.liveLabelText(for: rowsLabel) == "Rows: 4")
        }
    }

    @Test("Live GTK4 NavigationStack updates header title and Back button across push/pop, and NavigationSplitView resolves sidebar title")
    func liveGTK4NavigationStackAndSplitViewTitles() {
        struct NavDemo: View {
            var body: some View {
                NavigationSplitView {
                    Group {
                        Text("Sidebar list")
                    }
                    .navigationTitle("Menu")
                } detail: {
                    NavigationStack {
                        VStack {
                            Text("Inbox root")
                            NavigationLink("Open message", value: "Hello")
                        }
                        .navigationTitle("Inbox")
                        .navigationDestination(for: String.self) { subject in
                            Text("Message: \(subject)")
                                .navigationTitle("Message")
                        }
                    }
                }
            }
        }

        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }

        let reconciler = Reconciler(backend: backend)
        reconciler.mount(NavDemo())

        let splitView = backend.currentRoot!
        #expect(backend.liveSplitViewSidebarTitle(for: splitView) == "Menu")

        let navStack = backend.children(of: splitView)[1]
        #expect(backend.liveNavStackHeaderVisible(for: navStack) == true)
        #expect(backend.liveNavStackTitle(for: navStack) == "Inbox")
        #expect(backend.liveNavStackBackButtonVisible(for: navStack) == false)

        let linkHandle = findFirstWidget(in: backend, root: navStack) {
            backend.descriptor(for: $0)?.kind == .navigationLink
        }
        #expect(linkHandle != nil)
        backend.emitNativeClick(for: linkHandle!)

        #expect(backend.liveNavStackTitle(for: navStack) == "Message")
        #expect(backend.liveNavStackBackButtonVisible(for: navStack) == true)
        let destLabel = backend.children(of: navStack)[0]
        #expect(backend.liveLabelText(for: destLabel) == "Message: Hello")

        // Click Back button in the inline AdwHeaderBar -> pops back to Inbox
        backend.emitNativeNavStackBack(for: navStack)
        #expect(backend.liveNavStackTitle(for: navStack) == "Inbox")
        #expect(backend.liveNavStackBackButtonVisible(for: navStack) == false)
    }

    @Test("Live GTK4 ContentUnavailableView renders standard, search, and custom label/description/actions forms")
    func liveGTK4ContentUnavailableCustomAndStandard() {
        struct UnavailableView: View {
            @State private var retries = 0

            var body: some View {
                VStack(spacing: 0) {
                    ContentUnavailableView("No Mail", systemImage: "tray", description: Text("New messages appear here."))
                    ContentUnavailableView {
                        Label("Offline", systemImage: "wifi.slash")
                    } description: {
                        Text("Retries: \(retries)")
                    } actions: {
                        Button("Retry") { retries += 1 }
                    }
                    ContentUnavailableView.search(text: "zzz")
                }
            }
        }

        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }

        let reconciler = Reconciler(backend: backend)
        reconciler.mount(UnavailableView())

        let root = backend.currentRoot!
        let children = backend.children(of: root)
        #expect(children.count == 3)

        let standard = children[0]
        let custom = children[1]
        let search = children[2]

        #expect(backend.liveStatusPageTitle(for: standard) == "No Mail")
        #expect(backend.liveStatusPageHasCustomChild(for: standard) == false)

        #expect(backend.liveStatusPageHasCustomChild(for: custom) == true)
        let retryBtn = findFirstWidget(in: backend, root: custom) {
            backend.descriptor(for: $0)?.kind == .button && backend.descriptor(for: $0)?.properties.title == "Retry"
        }
        let retriesLabel = findFirstWidget(in: backend, root: custom) {
            backend.descriptor(for: $0)?.kind == .text && (backend.descriptor(for: $0)?.properties.text?.hasPrefix("Retries:") == true)
        }
        #expect(retryBtn != nil)
        #expect(retriesLabel != nil)
        #expect(backend.liveWidgetHasNativeParent(for: retryBtn!) == true)
        #expect(backend.liveLabelText(for: retriesLabel!) == "Retries: 0")
        backend.emitNativeClick(for: retryBtn!)
        #expect(backend.liveLabelText(for: retriesLabel!) == "Retries: 1")

        #expect(backend.liveStatusPageTitle(for: search) == "No Results for “zzz”")
    }

    @Test("Live GTK4 modal presentations: AdwAlertDialog, confirmationDialog, AdwDialog sheet, GtkPopover, and right-click contextMenu")
    func liveGTK4ModalPresentationsEndToEnd() {
        struct SheetBody: View {
            @Environment(\.dismiss) private var dismiss
            var body: some View {
                VStack {
                    Text("Sheet body")
                    Button("Done") { dismiss() }
                }
            }
        }

        struct PresentationsView: View {
            @State private var status = "Status: idle"
            @State private var showAlert = false
            @State private var showDialog = false
            @State private var showSheet = false
            @State private var showPopover = false
            @State private var sheetDismissals = 0

            var body: some View {
                VStack(spacing: 8) {
                    Text(status)
                    Text("Sheet dismissals: \(sheetDismissals)")
                    Text("Popover: \(showPopover ? "open" : "closed")")

                    Button("Show Alert") { showAlert = true }
                        .alert("Delete item?", isPresented: $showAlert) {
                            Button("Delete", role: .destructive) { status = "Status: deleted" }
                            Button("Cancel", role: .cancel) { status = "Status: kept" }
                        } message: {
                            Text("This cannot be undone.")
                        }

                    Button("Pick Color") { showDialog = true }
                        .confirmationDialog("Choose a color", isPresented: $showDialog) {
                            Button("Red") { status = "Status: Red" }
                            Button("Green") { status = "Status: Green" }
                            Button("Blue") { status = "Status: Blue" }
                            Button("Cancel", role: .cancel) {}
                        }

                    Button("Show Sheet") { showSheet = true }
                        .sheet(isPresented: $showSheet, onDismiss: { sheetDismissals += 1 }) {
                            SheetBody()
                        }

                    Button("Show Popover") { showPopover = true }
                        .popover(isPresented: $showPopover) {
                            Text("Popover body")
                        }

                    Text("Right-click target")
                        .contextMenu {
                            Button("Copy") { status = "Status: copied" }
                        }
                }
            }
        }

        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }

        let reconciler = Reconciler(backend: backend)
        defer { reconciler.unmount() }
        reconciler.mount(PresentationsView())

        let root = backend.currentRoot!
        let rows = backend.children(of: root)
        #expect(rows.count == 8)

        let statusLabel = rows[0]
        let dismissalsLabel = rows[1]
        let popoverLabel = rows[2]
        let alertHost = rows[3]
        let dialogHost = rows[4]
        let sheetHost = rows[5]
        let popoverHost = rows[6]
        let contextHost = rows[7]

        // present.inline-free: nothing presented leaks inline into the host boxes
        #expect(backend.liveHostInlineChildCount(for: alertHost) == 1)
        #expect(backend.liveHostInlineChildCount(for: dialogHost) == 1)
        #expect(backend.liveHostInlineChildCount(for: sheetHost) == 1)
        #expect(backend.liveHostInlineChildCount(for: popoverHost) == 1)
        #expect(backend.liveHostInlineChildCount(for: contextHost) == 1)
        #expect(backend.livePresentationIsDialogOpen(for: alertHost) == false)
        #expect(backend.livePresentationIsDialogOpen(for: dialogHost) == false)
        #expect(backend.livePresentationIsDialogOpen(for: sheetHost) == false)
        #expect(backend.livePopoverIsVisible(for: popoverHost) == false)

        // 1. present.alert.actions: AdwAlertDialog with Cancel first, Delete not default
        let showAlertBtn = backend.children(of: alertHost)[0]
        backend.emitNativeClick(for: showAlertBtn)
        #expect(backend.livePresentationIsDialogOpen(for: alertHost) == true)
        #expect(backend.livePresentationTypeName(for: alertHost) == "AdwAlertDialog")
        #expect(backend.liveHostInlineChildCount(for: alertHost) == 1)
        #expect(backend.liveAlertHeading(for: alertHost) == "Delete item?")
        #expect(backend.liveAlertBody(for: alertHost) == "This cannot be undone.")
        #expect(backend.liveAlertResponseLabels(for: alertHost) == ["Cancel", "Delete"])
        #expect(backend.liveAlertDefaultResponse(for: alertHost)?.isEmpty == true)

        backend.emitNativeAlertChoice(for: alertHost, label: "Delete")
        #expect(backend.liveLabelText(for: statusLabel) == "Status: deleted")
        #expect(backend.livePresentationIsDialogOpen(for: alertHost) == false)

        // 2. present.alert.escape: Escape closes without running any button action, and alert can reopen
        backend.emitNativeClick(for: showAlertBtn)
        #expect(backend.livePresentationIsDialogOpen(for: alertHost) == true)
        backend.emitNativeAlertEscape(for: alertHost)
        #expect(backend.livePresentationIsDialogOpen(for: alertHost) == false)
        #expect(backend.liveLabelText(for: statusLabel) == "Status: deleted")
        backend.emitNativeClick(for: showAlertBtn)
        #expect(backend.livePresentationIsDialogOpen(for: alertHost) == true)
        backend.emitNativeAlertEscape(for: alertHost)

        // 3. present.confirmation.many-choices
        let pickColorBtn = backend.children(of: dialogHost)[0]
        backend.emitNativeClick(for: pickColorBtn)
        #expect(backend.livePresentationTypeName(for: dialogHost) == "AdwAlertDialog")
        #expect(backend.liveAlertResponseLabels(for: dialogHost) == ["Cancel", "Red", "Green", "Blue"])
        backend.emitNativeAlertChoice(for: dialogHost, label: "Green")
        #expect(backend.liveLabelText(for: statusLabel) == "Status: Green")
        #expect(backend.livePresentationIsDialogOpen(for: dialogHost) == false)

        // 4. present.sheet.dismiss: programmatic dismiss() AND native close each run onDismiss once
        let showSheetBtn = backend.children(of: sheetHost)[0]
        backend.emitNativeClick(for: showSheetBtn)
        #expect(backend.livePresentationIsDialogOpen(for: sheetHost) == true)
        #expect(backend.livePresentationTypeName(for: sheetHost) == "AdwDialog")
        #expect(backend.liveHostInlineChildCount(for: sheetHost) == 1)
        let doneBtn = findFirstWidget(in: backend, root: sheetHost) {
            backend.descriptor(for: $0)?.kind == .button && backend.descriptor(for: $0)?.properties.title == "Done"
        }
        #expect(doneBtn != nil)
        backend.emitNativeClick(for: doneBtn!)
        #expect(backend.livePresentationIsDialogOpen(for: sheetHost) == false)
        #expect(backend.liveLabelText(for: dismissalsLabel) == "Sheet dismissals: 1")

        backend.emitNativeClick(for: showSheetBtn)
        #expect(backend.livePresentationIsDialogOpen(for: sheetHost) == true)
        backend.emitNativeDialogClose(for: sheetHost)
        #expect(backend.livePresentationIsDialogOpen(for: sheetHost) == false)
        #expect(backend.liveLabelText(for: dismissalsLabel) == "Sheet dismissals: 2")

        // 5. present.popover.anchor: GtkPopover opens and light-dismiss resets isPresented
        let showPopBtn = backend.children(of: popoverHost)[0]
        backend.emitNativeClick(for: showPopBtn)
        #expect(backend.livePresentationTypeName(for: popoverHost) == "GtkPopover")
        #expect(backend.livePopoverIsVisible(for: popoverHost) == true)
        #expect(backend.livePopoverHasChild(for: popoverHost) == true)
        #expect(backend.liveLabelText(for: popoverLabel) == "Popover: open")
        backend.emitNativePopoverDismiss(for: popoverHost)
        #expect(backend.livePopoverIsVisible(for: popoverHost) == false)
        #expect(backend.liveLabelText(for: popoverLabel) == "Popover: closed")

        // 6. contextMenu: menu items are in GtkPopover (not inline) and open on secondary click
        #expect(backend.livePopoverHasChild(for: contextHost) == nil, "the menu is made before it is opened")
        backend.emitNativeContextMenuOpen(for: contextHost)
        #expect(backend.livePresentationTypeName(for: contextHost) == "GtkPopover")
        #expect(backend.livePopoverHasChild(for: contextHost) == true)
        #expect(backend.livePopoverIsVisible(for: contextHost) == true)
    }

    @Test("Live GTK4 layout: axis-aware Spacer, stack alignment, label wrap/lineLimit, TextField hexpand, fill align, and overflow clip")
    func liveGTK4LayoutSpacersAlignmentWrapAndOverflow() {
        struct LayoutView: View {
            @State private var query = ""
            var body: some View {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .bottom) {
                        Text("Left")
                        Spacer(minLength: 24)
                        Text("Right")
                    }
                    Spacer(minLength: 32)
                    Text("Long wrapping text line")
                        .lineLimit(2)
                    TextField("Search", text: $query)
                    Text("Stretched")
                        .frame(maxWidth: .infinity, alignment: .leading)
                    VStack {
                        Text("Rounded card")
                    }
                    .cornerRadius(12)
                }
            }
        }

        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }

        let reconciler = Reconciler(backend: backend)
        reconciler.mount(LayoutView())

        let root = backend.currentRoot!
        let rows = backend.children(of: root)
        #expect(rows.count == 6)

        // HStack spacer expands horizontally only; children use bottom valign (3)
        let hStack = rows[0]
        let hKids = backend.children(of: hStack)
        #expect(hKids.count == 3)
        #expect(backend.liveWidgetHExpand(for: hKids[1]) == true)
        #expect(backend.liveWidgetVExpand(for: hKids[1]) == false)
        #expect(backend.liveWidgetWidthRequest(for: hKids[1]) == 24)
        #expect(backend.liveWidgetVAlignCode(for: hKids[0]) == 3)

        // VStack spacer expands vertically only with height_request == minLength
        let vSpacer = rows[1]
        #expect(backend.liveWidgetHExpand(for: vSpacer) == false)
        #expect(backend.liveWidgetVExpand(for: vSpacer) == true)
        #expect(backend.liveWidgetHeightRequest(for: vSpacer) == 32)

        // Label wrap + lineLimit + VStack leading cross-axis alignment (1)
        let wrappedLabel = rows[2]
        #expect(backend.liveLabelWrap(for: wrappedLabel) == true)
        #expect(backend.liveLabelLines(for: wrappedLabel) == 2)
        #expect(backend.liveWidgetHAlignCode(for: wrappedLabel) == 1)

        // TextField defaults to hexpand=true
        let textField = rows[3]
        #expect(backend.liveWidgetHExpand(for: textField) == true)

        // maxWidth: .infinity uses GTK_ALIGN_FILL (0)
        let stretched = rows[4]
        #expect(backend.liveWidgetHExpand(for: stretched) == true)
        #expect(backend.liveWidgetHAlignCode(for: stretched) == 0)

        // Rounded container clips overflow via GTK_OVERFLOW_HIDDEN (not invalid CSS overflow)
        let card = rows[5]
        #expect(backend.liveWidgetOverflowHidden(for: card) == true)
        #expect(backend.liveWidgetOverflowHidden(for: wrappedLabel) == false)
    }

    @Test("Live GTK4 Grid/GridRow and LazyVGrid attach children to real GtkGrid tracks")
    func liveGTK4GridAndLazyVGridPlacement() {
        struct GridsView: View {
            var body: some View {
                VStack {
                    Grid(horizontalSpacing: 10, verticalSpacing: 6) {
                        GridRow {
                            Text("A1")
                            Text("B1")
                        }
                        Divider()
                        GridRow {
                            Text("A2")
                            Text("B2")
                        }
                    }
                    LazyVGrid(columns: [
                        GridItem(.flexible()),
                        GridItem(.flexible()),
                        GridItem(.flexible())
                    ], spacing: 8) {
                        Text("0")
                        Text("1")
                        Text("2")
                        Text("3")
                    }
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 80))], spacing: 8) {
                        Text("X0")
                        Text("X1")
                        Text("X2")
                        Text("X3")
                    }
                    .frame(width: 300)
                }
            }
        }

        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }

        let reconciler = Reconciler(backend: backend)
        reconciler.mount(GridsView())

        let root = backend.currentRoot!
        let sections = backend.children(of: root)
        #expect(sections.count == 3)

        // 1. Static Grid with GridRows + spanning Divider
        let gridHandle = sections[0]
        #expect(backend.liveWidgetTypeName(for: gridHandle) == "GtkGrid")
        #expect(backend.liveGridChildCount(for: gridHandle) == 5)
        let gridRows = backend.children(of: gridHandle)
        let row0Cells = backend.children(of: gridRows[0])
        let dividerHandle = gridRows[1]
        let row2Cells = backend.children(of: gridRows[2])

        let posA1 = backend.liveGridQueryChild(row0Cells[0], in: gridHandle)
        let posB1 = backend.liveGridQueryChild(row0Cells[1], in: gridHandle)
        let posDiv = backend.liveGridQueryChild(dividerHandle, in: gridHandle)
        let posA2 = backend.liveGridQueryChild(row2Cells[0], in: gridHandle)
        let posB2 = backend.liveGridQueryChild(row2Cells[1], in: gridHandle)

        #expect(posA1?.col == 0 && posA1?.row == 0 && posA1?.width == 1)
        #expect(posB1?.col == 1 && posB1?.row == 0 && posB1?.width == 1)
        #expect(posDiv?.col == 0 && posDiv?.row == 1 && posDiv?.width == 2)
        #expect(posA2?.col == 0 && posA2?.row == 2 && posA2?.width == 1)
        #expect(posB2?.col == 1 && posB2?.row == 2 && posB2?.width == 1)

        // 2. LazyVGrid with 3 flexible columns
        let flexGrid = sections[1]
        #expect(backend.liveWidgetTypeName(for: flexGrid) == "GtkGrid")
        let flexKids = backend.children(of: flexGrid)
        #expect(backend.liveGridQueryChild(flexKids[0], in: flexGrid)?.col == 0)
        #expect(backend.liveGridQueryChild(flexKids[2], in: flexGrid)?.col == 2)
        let pos3 = backend.liveGridQueryChild(flexKids[3], in: flexGrid)
        #expect(pos3?.col == 0 && pos3?.row == 1)

        // 3. LazyVGrid with adaptive(minimum: 80) in 300pt width -> 3 columns
        let adaptiveGrid = sections[2]
        let adaptiveKids = backend.children(of: adaptiveGrid)
        let posX3 = backend.liveGridQueryChild(adaptiveKids[3], in: adaptiveGrid)
        #expect(posX3?.col == 0 && posX3?.row == 1)
    }

    @Test("Live GTK4 Table supports sortable headers, row selection highlight, keyboard navigation, and column customization")
    func liveGTK4TableSortSelectionKeyboardNavAndColumnCustomization() {
        struct Entry: Identifiable {
            let id: Int
            let name: String
            let size: Int
        }

        struct InteractiveTableView: View {
            let rows = [
                Entry(id: 1, name: "Charlie", size: 30),
                Entry(id: 2, name: "Alpha", size: 10),
                Entry(id: 3, name: "Bravo", size: 20),
            ]
            @State private var selection: Int? = nil
            @State private var sortOrder: [TableSortDescriptor<Entry>] = []
            @State private var customization = TableColumnCustomization<Entry>()

            var body: some View {
                VStack {
                    Text("Selected: \(selection.map(String.init) ?? "none")")
                    Table(rows, selection: $selection, sortOrder: $sortOrder, columnCustomization: $customization) {
                        TableColumn("Name", value: \.name)
                            .customizationID("name")
                        TableColumn("Size", value: \.size) { item in
                            Text("\(item.size) KB")
                        }
                        .width(min: 80)
                        .customizationID("size")
                    }
                }
            }
        }

        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }

        let reconciler = Reconciler(backend: backend)
        reconciler.mount(InteractiveTableView())

        let root = backend.currentRoot!
        let children = backend.children(of: root)
        let statusLabel = children[0]
        let tableHandle = children[1]

        // 1. Sortable headers start unsorted, click toggles ▲ then ▼
        #expect(backend.liveTableHeaderButtonLabels(for: tableHandle) == ["Name", "Size"])
        backend.emitNativeTableHeaderSort(for: tableHandle, columnIndex: 0)
        #expect(backend.liveTableHeaderButtonLabels(for: tableHandle) == ["Name ▲", "Size"])
        let sortedFirstRowCells = backend.children(of: backend.children(of: tableHandle)[0])
        #expect(backend.liveLabelText(for: sortedFirstRowCells[0]) == "Alpha")

        backend.emitNativeTableHeaderSort(for: tableHandle, columnIndex: 0)
        #expect(backend.liveTableHeaderButtonLabels(for: tableHandle) == ["Name ▼", "Size"])
        let descFirstRowCells = backend.children(of: backend.children(of: tableHandle)[0])
        #expect(backend.liveLabelText(for: descFirstRowCells[0]) == "Charlie")

        // 2. Row click selects row and adds accent highlight
        let rowHandles = backend.children(of: tableHandle)
        backend.emitNativeTableRowClick(for: rowHandles[0])
        #expect(backend.liveLabelText(for: statusLabel) == "Selected: 1")
        #expect(backend.liveTableRowHasSelectedStyle(for: backend.children(of: tableHandle)[0]) == true)

        // 3. Keyboard Down arrow moves selection to next row (Bravo -> id 3), End moves to last (Alpha -> id 2)
        #expect(backend.emitNativeTableKeyPress(for: tableHandle, keyval: 0xFF54) == true)
        #expect(backend.liveLabelText(for: statusLabel) == "Selected: 3")
        #expect(backend.emitNativeTableKeyPress(for: tableHandle, keyval: 0xFF57) == true)
        #expect(backend.liveLabelText(for: statusLabel) == "Selected: 2")
        #expect(backend.emitNativeTableKeyPress(for: tableHandle, keyval: 0xFF50) == true)
        #expect(backend.liveLabelText(for: statusLabel) == "Selected: 1")

        // 4. Column visibility customization toggles Size column off and back on
        backend.emitNativeTableColumnToggle(for: tableHandle, columnID: "size")
        #expect(backend.liveTableHeaderButtonLabels(for: tableHandle) == ["Name ▼"])
        backend.emitNativeTableColumnToggle(for: tableHandle, columnID: "size")
        #expect(backend.liveTableHeaderButtonLabels(for: tableHandle) == ["Name ▼", "Size"])
    }

    @Test("Live GTK4 accessibility sets label, description, dynamic value, widget name, and recursive hidden")
    func liveGTK4AccessibilityPropertiesAndRecursiveHidden() {
        struct A11yView: View {
            @State private var volume = 40
            var body: some View {
                VStack {
                    Button("Raise") { volume += 10 }
                        .accessibilityLabel("Volume control")
                        .accessibilityHint("Increases playback volume")
                        .accessibilityValue("\(volume)%")
                        .accessibilityIdentifier("vol_btn")
                    VStack {
                        Text("Decorative text")
                        Button("Decorative button") {}
                    }
                    .accessibilityHidden(true)
                }
            }
        }

        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }

        let reconciler = Reconciler(backend: backend)
        reconciler.mount(A11yView())

        let root = backend.currentRoot!
        let items = backend.children(of: root)
        let btn = items[0]
        let hiddenGroup = items[1]
        let hiddenKids = backend.children(of: hiddenGroup)

        #expect(backend.liveAccessibilityLabel(for: btn) == "Volume control")
        #expect(backend.liveAccessibilityDescription(for: btn) == "Increases playback volume")
        #expect(backend.liveAccessibilityValue(for: btn) == "40%")
        #expect(backend.liveAccessibilityIdentifier(for: btn) == "vol_btn")
        #expect(backend.liveAccessibilityHidden(for: btn) == false)

        backend.emitNativeClick(for: btn)
        #expect(backend.liveAccessibilityValue(for: btn) == "50%")

        #expect(backend.liveAccessibilityHidden(for: hiddenGroup) == true)
        #expect(backend.liveAccessibilityHidden(for: hiddenKids[0]) == true)
        #expect(backend.liveAccessibilityHidden(for: hiddenKids[1]) == true)
    }

    @Test("Live GTK4 widgets have the actions that a view offers to screen readers")
    func liveAccessibilityActions() throws {
        struct Mail: View {
            @State private var log = ""
            @State private var canArchive = true
            var body: some View {
                Text("mail\(log)")
                    .accessibilityActions {
                        Button("Reply") { log += " replied" }
                        if canArchive { Button("Archive") { log += " archived"; canArchive = false } }
                    }
                    .accessibilityAction { log += " opened" }
                    .accessibilityAdjustableAction { log += $0 == .increment ? " up" : " down" }
                    .accessibilityScrollAction { log += $0 == .bottom ? " on" : " back" }
            }
        }
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Mail())
        let text = try #require(backend.currentRoot)
        for name in ["Reply", "Archive", "Activate", "Increase", "Decrease", "Scroll forward", "Scroll back"] {
            #expect(backend.performLiveAccessibilityAction(name, for: text), "\(name)")
        }
        #expect(backend.descriptor(for: text)?.properties.text == "mail replied archived opened up down on back")
        #expect(!backend.performLiveAccessibilityAction("Archive", for: text))
        #expect(backend.performLiveAccessibilityAction("Reply", for: text))
        reconciler.unmount()
    }

    @Test("Live GTK4 arrangements split the longer side")
    func liveArrangements() async throws {
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(ArrangementView { Color.red } secondary: { Color.blue })
        let root = try #require(backend.currentRoot)
        // The size comes with the first frames.
        @MainActor func colors(_ places: (Double, Double)...) async -> [String] {
            for _ in 0..<10 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
            }
            return places.map { x, y in
                backend.liveColor(of: root, x: x, y: y).map { $0 >> 16 > $0 & 0xFF ? "red" : $0 & 0xFF > $0 >> 16 ? "blue" : "none" } ?? "none"
            }
        }
        await backend.withLiveTestWindow(width: 300, height: 150) {
            #expect(await colors((0.2, 0.2), (0.2, 0.8), (0.8, 0.2), (0.8, 0.8)) == ["red", "red", "blue", "blue"])
        }
        await backend.withLiveTestWindow(width: 150, height: 300) {
            #expect(await colors((0.2, 0.2), (0.8, 0.2), (0.2, 0.8), (0.8, 0.8)) == ["red", "red", "blue", "blue"])
        }
        reconciler.unmount()
    }

    @Test("Live GTK4 gestures of high priority take clicks from the views inside, and masks leave them out")
    func liveGesturePriorityAndMasks() async throws {
        // Real clicks: a gesture's own signals would pass by what this is about.
        let clicker = "/usr/bin/xdotool"
        try #require(FileManager.default.isExecutableFile(atPath: clicker), "install xdotool")
        @MainActor final class Log { var entries: [String] = [] }
        struct Screen: View {
            let log: Log
            func button(_ name: String) -> some View {
                Button(name) { log.entries.append("button") }.frame(width: 200, height: 60)
            }
            var tap: some Gesture<Void> { TapGesture().onEnded { log.entries.append("tap") } }
            var body: some View {
                VStack(spacing: 0) {
                    button("plain").highPriorityGesture(tap)
                    button("only").gesture(tap, including: .gesture)
                    button("inside").highPriorityGesture(tap, including: .subviews)
                    button("none").highPriorityGesture(tap, including: .none)
                    button("drag").highPriorityGesture(DragGesture().onEnded { _ in log.entries.append("drag") })
                }
            }
        }
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let log = Log(), reconciler = Reconciler(backend: backend)
        reconciler.mount(Screen(log: log))
        @MainActor func run(_ arguments: String) async -> [String] {
            log.entries = []
            let process = Process()
            process.executableURL = URL(fileURLWithPath: clicker)
            process.arguments = arguments.split(separator: " ").map(String.init)
            try? process.run()
            var rounds = 12
            while rounds > 0 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                try? await Task.sleep(for: .milliseconds(17))
                if !process.isRunning { rounds -= 1 }
            }
            return log.entries
        }
        await backend.withLiveTestWindow(width: 200, height: 300) {
            _ = await run("mousemove 5 5")
            #expect(await run("mousemove 100 30 click 1") == ["tap"])
            #expect(await run("mousemove 100 90 click 1") == ["tap"])
            #expect(await run("mousemove 100 150 click 1") == ["button"])
            #expect(await run("mousemove 100 210 click 1") == [])
            #expect(await run("mousemove 100 270 click 1") == ["button"])
            #expect(await run("mousemove 60 270 mousedown 1 mousemove 80 270 sleep 0.05 mousemove 120 270 sleep 0.05 mouseup 1") == ["drag"])
        }
        reconciler.unmount()
    }

    @Test("Live GTK4 controls: segmented/inline Picker, GtkPicture Image, TextEditor, Stepper, DisclosureGroup, SplitView, and List selection")
    func liveGTK4ControlsPickerStylesPictureTextEditorStepperDisclosureSplitAndList() {
        let png1x1 = Data([
            0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
            0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
            0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
            0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
            0x89, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x44, 0x41,
            0x54, 0x78, 0x9C, 0x63, 0xF8, 0xCF, 0xC0, 0xF0,
            0x1F, 0x00, 0x05, 0x00, 0x01, 0xFF, 0x89, 0x99,
            0x3D, 0x1D, 0x00, 0x00, 0x00, 0x00, 0x49, 0x45,
            0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
        ])

        struct RichControlsView: View {
            let png: Data
            @State private var seg = "a"
            @State private var radio = "one"
            @State private var notes = "Initial"
            @State private var stepVal = 2
            @State private var expanded = false
            @State private var splitVis: NavigationSplitViewVisibility = .detailOnly

            var body: some View {
                VStack {
                    Text("State: \(seg)|\(radio)|\(notes)|\(stepVal)|\(expanded ? "open" : "closed")")
                    Picker("Seg", selection: $seg) {
                        Text("A").tag("a")
                        Text("B").tag("b")
                    }
                    .pickerStyle(.segmented)
                    Picker("Radio", selection: $radio) {
                        Text("One").tag("one")
                        Text("Two").tag("two")
                    }
                    .pickerStyle(.inline)
                    Image(data: png)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                    TextEditor(text: $notes)
                    Stepper("Count: \(stepVal)", value: $stepVal, in: 0...10)
                    DisclosureGroup("Details", isExpanded: $expanded) {
                        Text("Inner body")
                    }
                    NavigationSplitView(columnVisibility: $splitVis) {
                        Text("Sidebar")
                    } content: {
                        Text("Middle")
                    } detail: {
                        Text("Detail")
                    }
                }
            }
        }

        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }

        let reconciler = Reconciler(backend: backend)
        reconciler.mount(RichControlsView(png: png1x1))

        let root = backend.currentRoot!
        let kids = backend.children(of: root)
        #expect(kids.count == 8)

        let summary = kids[0]
        let segPicker = kids[1]
        let radioPicker = kids[2]
        let picture = kids[3]
        let editor = kids[4]
        let stepper = kids[5]
        let disclosure = kids[6]
        let splitView = kids[7]

        #expect(backend.liveWidgetTypeName(for: segPicker) == "GtkBox")
        #expect(backend.livePickerChildCount(for: segPicker) == 2)
        #expect(backend.liveWidgetTypeName(for: radioPicker) == "GtkBox")
        #expect(backend.livePickerChildCount(for: radioPicker) == 2)
        #expect(backend.liveWidgetTypeName(for: picture) == "GtkPicture")
        #expect(backend.liveImageHasTexture(for: picture) == true)
        #expect(backend.liveImageContentFit(for: picture) == "cover")
        #expect(backend.liveWidgetTypeName(for: editor) == "GtkScrolledWindow")
        #expect(backend.liveTextEditorText(for: editor) == "Initial")
        #expect(backend.liveStepperValue(for: stepper) == 2.0)
        #expect(backend.liveDisclosureExpanded(for: disclosure) == false)
        #expect(backend.liveSplitViewCollapsed(for: splitView) == true)

        backend.emitNativePickerOptionSelect(for: segPicker, index: 1)
        backend.emitNativePickerOptionSelect(for: radioPicker, index: 1)
        backend.emitNativeTextEditorEdit(for: editor, text: "Updated")
        backend.emitNativeStepperValue(for: stepper, value: 5.0)
        backend.emitNativeDisclosureToggle(for: disclosure, expanded: true)

        #expect(backend.liveLabelText(for: summary) == "State: b|two|Updated|5|open")
        #expect(backend.liveDisclosureExpanded(for: disclosure) == true)
    }

    @Test("GTK4: an image has its own size unless it is resizable, and then fills its frame")
    func imageSizes() async throws {
        let png = Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAADwAAAAoCAIAAAAt2Q6oAAAAOklEQVR42u3OMQ0AAAgDsEnG/8NUcJA0qYBmM+9EWlpaWlpaWlpaWlpaWlpaWlpaWlpaWlpaWlr6UgETG3Fk24nL+AAAAABJRU5ErkJggg==")!
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("tepui-\(UUID().uuidString).png")
        try png.write(to: file)
        defer { try? FileManager.default.removeItem(at: file) }

        struct Images: View {
            let png: Data
            let path: String
            var body: some View {
                VStack(spacing: 0) {
                    Image(data: png)
                    Image(filePath: path)
                    HStack(spacing: 0) { Image(filePath: path) }
                    Image(filePath: path).frame(width: 200, height: 50)
                    Image(filePath: path).resizable().frame(width: 200, height: 50)
                    Image(filePath: path).resizable().scaledToFit().frame(width: 200, height: 50)
                    Image(filePath: path).resizable().scaledToFit().frame(height: 50)
                }
            }
        }
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Images(png: png, path: file.path))
        let kids = backend.children(of: backend.currentRoot!)
        await backend.withLiveTestWindow(width: 500, height: 600) {
            for _ in 0..<100 where backend.liveSize(of: kids[0]).width == 0 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                try? await Task.sleep(for: .milliseconds(20))
            }
            let own = CGSize(width: 60, height: 40)
            #expect(backend.liveSize(of: kids[0]) == own)
            #expect(backend.liveSize(of: kids[1]) == own)
            #expect(backend.children(of: kids[2]).map { backend.liveSize(of: $0) } == [own])
            for framed in kids[3...5] {
                #expect(backend.liveSize(of: framed) == CGSize(width: 200, height: 50))
            }
            #expect(kids[3...5].map { backend.liveImageContentFit(for: $0) } == ["own", "fill", "contain"])
            #expect(backend.liveSize(of: kids[6]) == CGSize(width: 75, height: 50))
        }
        withExtendedLifetime(reconciler) {}
    }

    @Test("GTK4: an image that is larger than its place keeps its size, and shows its middle")
    func largeImages() async throws {
        // Red, with 100 points of blue at its left and right.
        let pixels = Data((0..<300).flatMap { _ in (0..<400).flatMap { x in (100..<300).contains(x) ? [255, 0, 0, 255] : [0, 0, 255, 255] as [UInt8] } })
        let png = try #require(TepRasterImageEncoder.encodePNG(rgba: pixels, width: 400, height: 300, premultiplied: false))
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(VStack(spacing: 0) {
            Color.green.frame(width: 300, height: 100).overlay { Image(data: png).frame(width: 20, height: 20) }
            Image(data: png)
        })
        defer { reconciler.unmount() }
        await backend.withLiveTestWindow(width: 300, height: 300) {
            for _ in 0..<15 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
            }
            guard let root = backend.currentRoot, let large = backend.children(of: root).last else { return }
            #expect(backend.liveSize(of: large).width == 300)
            // 50 of the 100 points of blue are left on each side, in the image's own scale.
            let colors = [0.1, 0.2, 0.8, 0.9].map { backend.liveColor(of: large, x: $0, y: 0.5) }
            #expect(colors == [0x0000FF, 0xFF0000, 0xFF0000, 0x0000FF])
            #expect(backend.liveColor(of: root, x: 0.5, y: 0.02) == 0xFF0000, "drawn past its frame")
        }
    }

    @Test("GTK4: single-line text with minimumScaleFactor shrinks to fit inside a fixed-width HStack")
    func hStackConstrainedMinimumScaleFactorText() async throws {
        struct FixedWidthRow: View {
            var body: some View {
                VStack(spacing: 8) {
                    HStack(spacing: 8) {
                        Rectangle()
                            .fill(Color.blue)
                            .frame(width: 22, height: 22)
                        Text("Sign in with a Service")
                            .font(.system(size: 15, weight: .semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .padding(.horizontal, 10)
                    .frame(width: 198, height: 44)
                    .background(Color.white)
                }
            }
        }
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(FixedWidthRow())
        // The frame is on a group around the row.
        let row = backend.children(of: backend.currentRoot!)[0]
        let label = try #require(backend.liveWidgets.first { $0.value.kind == .text }?.key)
        await backend.withLiveTestWindow(width: 400, height: 200) {
            for _ in 0..<100 where backend.liveSize(of: row).width == 0 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                try? await Task.sleep(for: .milliseconds(20))
            }
            // gtk_widget_get_width returns the content box (excluding 10px left + 10px right CSS padding),
            // so a 198px fixed-width HStack with 10px horizontal padding has a 178px content box.
            let size = backend.liveSize(of: row)
            #expect(size.width == 178)
            #expect(size.height == 44)
            let fit = backend.liveTextFit(of: label)
            #expect(fit.scale < 1.0 && fit.scale >= 0.7)
            #expect(fit.isCut == false)
        }
        withExtendedLifetime(reconciler) {}
    }

    @Test("Live GTK4 shortcuts, drag/drop controllers, long-press, keyPress, and withAnimation batch CSS")
    func liveGTK4ShortcutsGesturesDragDropAndBatchAnimation() {
        struct MotionAndInputView: View {
            @State private var longPresses = 0
            @State private var keyHits = 0
            @State private var highlighted = false

            var body: some View {
                VStack {
                    Text("LP: \(longPresses) | Keys: \(keyHits) | Hi: \(highlighted ? "yes" : "no")")
                    Button("Refresh") {
                        withAnimation(.easeInOut(duration: 0.25)) {
                            highlighted.toggle()
                        }
                    }
                    .keyboardShortcut("r", modifiers: [.command, .shift])
                    Text("Drag me")
                        .draggable("payload-42")
                        .onLongPressGesture {
                            longPresses += 1
                        }
                    Text("Drop zone")
                        .dropDestination(for: String.self) { _, _ in true }
                        .onKeyPress { _ in
                            keyHits += 1
                            return .handled
                        }
                }
            }
        }

        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }

        let reconciler = Reconciler(backend: backend)
        reconciler.mount(MotionAndInputView())

        let root = backend.currentRoot!
        let kids = backend.children(of: root)
        let status = kids[0]
        let btn = kids[1]
        let longPressWrapper = kids[2]
        let dragTextNode = backend.children(of: longPressWrapper)[0]
        let keyPressWrapper = kids[3]
        let dropWrapper = backend.children(of: keyPressWrapper)[0]

        #expect(backend.liveShortcutAccel(for: btn) == "<Control><Shift>r")
        #expect(backend.liveDragPayload(for: dragTextNode) == "payload-42")
        #expect(backend.liveHasDropTarget(for: dropWrapper) == true)

        backend.emitNativeLongPress(for: longPressWrapper)
        #expect(backend.emitNativeKeyPress(for: keyPressWrapper, keyval: 0x0061) == true) // 'a'
        backend.emitNativeClick(for: btn)

        #expect(backend.liveLabelText(for: status) == "LP: 1 | Keys: 1 | Hi: yes")
    }

    @Test("Live GTK4 drop-in runtime: App.main() bootstrap, WindowGroup title, GTK4Clipboard, and interactive List EditButton/onDelete/onMove")
    func liveGTK4DropInRuntimeAndListEditing() {
        defer { TepAppLauncher.reset() }

        // 1. Weak-linked GTK4 bootstrap installs GTK4AppHost as default runner on Linux
        TepAppLauncher.reset()
        #expect(TepAppLauncher.runner == nil)
        #expect(TepAppLauncher.bootstrapDefaultLauncherIfAvailable() == true)
        #expect(TepAppLauncher.runner != nil)

        // 2. WindowGroup title propagates into App.main() launcher
        struct TitledLinuxApp: App {
            var body: some Scene {
                WindowGroup("Linux Notes") {
                    Text("Body")
                }
            }
        }
        var capturedTitle: String?
        TepAppLauncher.runner = { _, title in
            capturedTitle = title
        }
        TitledLinuxApp.main()
        #expect(capturedTitle == "Linux Notes")
        #expect(TepAppLauncher.registeredAppTitle == "Linux Notes")
        TepAppLauncher.reset()

        // 3. GTK4Clipboard round-trip on live display
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let clipboard = GTK4Clipboard()
        clipboard.setString("TepUI GTK4")
        #expect(clipboard.getString() == "TepUI GTK4")

        // 4. Interactive EditButton + ForEach .onDelete / .onMove
        struct EditableListView: View {
            @State private var items = ["Alpha", "Beta", "Gamma"]

            var body: some View {
                VStack {
                    EditButton()
                    Text("Order: \(items.joined(separator: ","))")
                    List {
                        ForEach(items, id: \.self) { item in
                            Text(item)
                        }
                        .onDelete { offsets in
                            items.remove(atOffsets: offsets)
                        }
                        .onMove { from, to in
                            items.move(fromOffsets: from, toOffset: to)
                        }
                    }
                }
            }
        }

        let reconciler = Reconciler(backend: backend)
        reconciler.mount(EditableListView())
        let root = backend.currentRoot!

        let orderLabel = findFirstWidget(in: backend, root: root) {
            backend.descriptor(for: $0)?.kind == .text &&
                (backend.descriptor(for: $0)?.properties.text?.hasPrefix("Order:") ?? false)
        }
        let editBtn = findFirstWidget(in: backend, root: root) {
            backend.descriptor(for: $0)?.kind == .button &&
                backend.descriptor(for: $0)?.properties.title == "Edit"
        }
        #expect(orderLabel != nil)
        #expect(editBtn != nil)
        #expect(backend.liveLabelText(for: orderLabel!) == "Order: Alpha,Beta,Gamma")

        // Initially not editing: no Delete buttons
        let deleteBefore = findFirstWidget(in: backend, root: root) {
            backend.descriptor(for: $0)?.kind == .button &&
                backend.descriptor(for: $0)?.properties.title == "Delete"
        }
        #expect(deleteBefore == nil)

        // Click Edit -> enters edit mode, button label flips to Done, reveals ↓ and Delete
        backend.emitNativeClick(for: editBtn!)
        #expect(backend.liveButtonLabel(for: editBtn!) == "Done")

        // Move row 0 ("Alpha") down -> Beta,Alpha,Gamma
        let moveDownBtn = findFirstWidget(in: backend, root: root) {
            backend.descriptor(for: $0)?.kind == .button &&
                backend.descriptor(for: $0)?.properties.title == "↓"
        }
        #expect(moveDownBtn != nil)
        backend.emitNativeClick(for: moveDownBtn!)
        #expect(backend.liveLabelText(for: orderLabel!) == "Order: Beta,Alpha,Gamma")

        // Delete row 0 ("Beta") -> Alpha,Gamma
        let deleteBtn = findFirstWidget(in: backend, root: root) {
            backend.descriptor(for: $0)?.kind == .button &&
                backend.descriptor(for: $0)?.properties.title == "Delete"
        }
        #expect(deleteBtn != nil)
        backend.emitNativeClick(for: deleteBtn!)
        #expect(backend.liveLabelText(for: orderLabel!) == "Order: Alpha,Gamma")

        // Click Done -> exits edit mode, Delete buttons vanish
        backend.emitNativeClick(for: editBtn!)
        #expect(backend.liveButtonLabel(for: editBtn!) == "Edit")
        let deleteAfter = findFirstWidget(in: backend, root: root) {
            backend.descriptor(for: $0)?.kind == .button &&
                backend.descriptor(for: $0)?.properties.title == "Delete"
        }
        #expect(deleteAfter == nil)
    }

    @Test("Live GTK4 reference-app APIs: presentationMode, legacy Alert, StackNavigationViewStyle, TimelineView, Cairo Canvas transforms, and .xcassets")
    func liveGTK4ReferenceAppAPIsCanvasAndXCAassets() throws {
        // 1. .xcassets colorset + imageset resolution
        let tmpCatalog = FileManager.default.temporaryDirectory
            .appendingPathComponent("tepui-xcassets-test-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tmpCatalog) }

        let colorsetDir = tmpCatalog.appendingPathComponent("brand/Sky.colorset")
        let imagesetDir = tmpCatalog.appendingPathComponent("brand/Logo.imageset")
        try FileManager.default.createDirectory(at: colorsetDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: imagesetDir, withIntermediateDirectories: true)

        let colorJSON = """
        {"colors":[{"color":{"color-space":"srgb","components":{"alpha":"1.000","blue":"0x80","green":"0.500","red":"0.250"}}}]}
        """
        try colorJSON.write(to: colorsetDir.appendingPathComponent("Contents.json"), atomically: true, encoding: .utf8)

        let png1x1 = Data([
            0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
            0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01, 0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
            0x89, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0xF8, 0xCF, 0xC0, 0xF0,
            0x1F, 0x00, 0x05, 0x00, 0x01, 0xFF, 0x89, 0x99, 0x3D, 0x1D, 0x00, 0x00, 0x00, 0x00, 0x49, 0x45,
            0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
        ])
        let imgFile = imagesetDir.appendingPathComponent("logo@2x.png")
        try png1x1.write(to: imgFile)
        let imgJSON = """
        {"images":[{"filename":"logo@2x.png","idiom":"universal","scale":"2x"}]}
        """
        try imgJSON.write(to: imagesetDir.appendingPathComponent("Contents.json"), atomically: true, encoding: .utf8)

        let prevEnv = ProcessInfo.processInfo.environment["TEPUI_ASSETS_DIR"]
        setenv("TEPUI_ASSETS_DIR", tmpCatalog.path, 1)
        defer {
            if let prevEnv {
                setenv("TEPUI_ASSETS_DIR", prevEnv, 1)
            } else {
                unsetenv("TEPUI_ASSETS_DIR")
            }
        }

        let skyColor = Color("brand/Sky", bundle: nil)
        #expect(abs(skyColor.value.red - 0.25) < 0.01)
        #expect(abs(skyColor.value.green - 0.5) < 0.01)
        #expect(abs(skyColor.value.blue - (128.0 / 255.0)) < 0.01)

        let logoImg = Image("brand/Logo", bundle: nil)
        if case .filePath(let resolvedPath) = logoImg.source {
            #expect(resolvedPath == imgFile.path)
        } else {
            Issue.record("Expected .filePath for .xcassets image, got \(logoImg.source)")
        }

        // 2. Live GTK4: Legacy Alert, presentationMode dismiss, TimelineView + Canvas transforms
        struct LegacySheetBody: View {
            @Environment(\.presentationMode) var presentationMode
            var body: some View {
                Button("Close Legacy Sheet") {
                    presentationMode.wrappedValue.dismiss()
                }
            }
        }

        struct RefAppView: View {
            @State private var showAlert = false
            @State private var showSheet = false
            @State private var status = "idle"
            @State private var query = ""

            var body: some View {
                NavigationView {
                    VStack {
                        Text("Status: \(status)")
                        TextField("Query", text: $query)
                            .disableAutocorrection(true)
                        Button("Open Legacy Alert") { showAlert = true }
                            .alert(isPresented: $showAlert) {
                                Alert(
                                    title: Text("Confirm?"),
                                    message: Text("Legacy alert body"),
                                    primaryButton: .destructive(Text("Confirm")) { status = "confirmed" },
                                    secondaryButton: .cancel()
                                )
                            }
                        Button("Open Legacy Sheet") { showSheet = true }
                            .sheet(isPresented: $showSheet) {
                                LegacySheetBody()
                            }
                        TimelineView(.animation(paused: true)) { _ in
                            Canvas { ctx, size in
                                let rect = CGRect(x: 0, y: 0, width: size.width, height: size.height)
                                ctx.fill(
                                    Path(rect),
                                    with: .radialGradient(
                                        Gradient(colors: [.yellow, .orange]),
                                        center: CGPoint(x: 50, y: 50),
                                        startRadius: 0,
                                        endRadius: 60
                                    )
                                )
                                ctx.drawLayer { layer in
                                    layer.translateBy(x: 10, y: 10)
                                    layer.rotate(by: .degrees(15))
                                    layer.scaleBy(x: 1.5, y: 1.5)
                                    layer.draw(Image("brand/Logo"), at: .zero)
                                }
                            }
                            .frame(width: 120, height: 80)
                        }
                    }
                    .toolbarBackground(Color.blue, for: .navigationBar)
                    .toolbarBackground(.visible, for: .navigationBar)
                    .toolbarColorScheme(.dark, for: .navigationBar)
                }
                .navigationViewStyle(StackNavigationViewStyle())
            }
        }

        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(RefAppView())

        let root = backend.currentRoot!
        let statusLbl = findFirstWidget(in: backend, root: root) {
            backend.descriptor(for: $0)?.kind == .text &&
                (backend.descriptor(for: $0)?.properties.text?.hasPrefix("Status:") ?? false)
        }
        let openAlertBtn = findFirstWidget(in: backend, root: root) {
            backend.descriptor(for: $0)?.kind == .button &&
                backend.descriptor(for: $0)?.properties.title == "Open Legacy Alert"
        }
        let alertHost = findFirstWidget(in: backend, root: root) {
            backend.descriptor(for: $0)?.kind == .alert
        }
        #expect(openAlertBtn != nil && alertHost != nil && statusLbl != nil)
        backend.emitNativeClick(for: openAlertBtn!)
        #expect(backend.livePresentationIsDialogOpen(for: alertHost!) == true)
        #expect(backend.liveAlertHeading(for: alertHost!) == "Confirm?")
        backend.emitNativeAlertChoice(for: alertHost!, label: "Confirm")
        #expect(backend.liveLabelText(for: statusLbl!) == "Status: confirmed")

        let openSheetBtn = findFirstWidget(in: backend, root: root) {
            backend.descriptor(for: $0)?.kind == .button &&
                backend.descriptor(for: $0)?.properties.title == "Open Legacy Sheet"
        }
        let sheetHost = findFirstWidget(in: backend, root: root) {
            backend.descriptor(for: $0)?.kind == .sheet
        }
        #expect(openSheetBtn != nil && sheetHost != nil)
        backend.emitNativeClick(for: openSheetBtn!)
        #expect(backend.livePresentationIsDialogOpen(for: sheetHost!) == true)
        let closeSheetBtn = findFirstWidget(in: backend, root: sheetHost!) {
            backend.descriptor(for: $0)?.kind == .button &&
                backend.descriptor(for: $0)?.properties.title == "Close Legacy Sheet"
        }
        #expect(closeSheetBtn != nil)
        backend.emitNativeClick(for: closeSheetBtn!)
        #expect(backend.livePresentationIsDialogOpen(for: sheetHost!) == false)

        let canvas = findFirstWidget(in: backend, root: root) {
            backend.descriptor(for: $0)?.kind == .canvas
        }
        #expect(canvas != nil)
        let cmds = backend.descriptor(for: canvas!)?.properties.canvasCommands ?? []
        #expect(cmds.contains { if case .fillRadialGradient = $0 { return true }; return false })
        #expect(cmds.contains(.save))
        #expect(cmds.contains(.restore))
    }

    @Test("Reference app polish APIs, ZStack overlay measurement, leading text xalign, and symbols (strata-9bo)")
    func liveGTK4ReferenceAppPolishAPIsAndOverlayLayout() {
        #expect(SemanticSymbol.lookup("arrowtriangle.up.circle").freedesktopIconName == "go-up-symbolic")
        #expect(SemanticSymbol.lookup("ellipses.bubble").freedesktopIconName == "chat-message-new-symbolic")

        let negAngle = -Angle.degrees(30)
        #expect(abs(negAngle.degrees - (-30)) < 1e-9)
        #expect(abs((Angle.degrees(10) + Angle.degrees(25)).degrees - 35) < 1e-9)
        #expect(abs((Angle.degrees(40) - Angle.degrees(15)).degrees - 25) < 1e-9)

        let transition = AnyTransition.scale(scale: 0.75, anchor: .bottom)
            .combined(with: .offset(y: -24))
            .animation(.easeInOut(duration: 0.3).delay(0.1).speed(1.5).repeatForever(autoreverses: true))
        #expect(transition.name.contains("scale(0.75"))
        #expect(transition.name.contains("offset(0.0,-24.0)"))

        let rectPath = Rectangle().path(in: CGRect(x: 0, y: 0, width: 40, height: 20))
        #expect(!rectPath.elements.isEmpty)

        struct PolishView: View {
            var body: some View {
                NavigationStack {
                    List {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Multi-line headline that defaults to leading alignment")
                            ZStack(alignment: Alignment(horizontal: .leading, vertical: .center)) {
                                Label("1,444", systemImage: "arrowtriangle.up.circle")
                                Label("382", systemImage: "ellipses.bubble")
                                    .padding(.leading, 96)
                            }
                            NavigationLink("Go Detail", destination: Text("Detail Body"))
                            NavigationLink(destination: Text("Custom Dest")) {
                                Text("Custom Label")
                            }
                        }
                    }
                    .listStyle(PlainListStyle())
                }
            }
        }

        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(PolishView())

        let root = backend.currentRoot!
        let headline = findFirstWidget(in: backend, root: root) {
            backend.descriptor(for: $0)?.kind == .text &&
                (backend.descriptor(for: $0)?.properties.text?.hasPrefix("Multi-line headline") ?? false)
        }
        #expect(headline != nil)
        #expect(backend.liveLabelXAlign(for: headline!) == 0.0)

        let navLink = findFirstWidget(in: backend, root: root) {
            backend.descriptor(for: $0)?.kind == .navigationLink &&
                backend.descriptor(for: $0)?.properties.title == "Go Detail"
        }
        #expect(navLink != nil)
    }

    @Test("Round-2 reference app APIs: ProgressViewStyle, ShapeStyle border, topBarLeading/Trailing, compositingGroup, Image.interpolation, and expanding ScrollView (strata-b7g)")
    func liveGTK4Round2ReferenceAppAPIs() {
        #expect(ToolbarItemPlacement.topBarLeading == .navigationBarLeading)
        #expect(ToolbarItemPlacement.topBarTrailing == .navigationBarTrailing)

        struct Round2View: View {
            var body: some View {
                NavigationStack {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 8) {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle())
                            ProgressView(value: 0.5)
                                .progressViewStyle(LinearProgressViewStyle(tint: .blue))
                            Image(systemName: "star")
                                .resizable()
                                .interpolation(.medium)
                                .antialiased(true)
                                .frame(width: 24, height: 24)
                                .border(.quaternary, width: 2)
                                .compositingGroup()
                                .drawingGroup()
                        }
                    }
                    .toolbar {
                        ToolbarItem(placement: .topBarLeading) {
                            Button("Back") {}
                        }
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Done") {}
                        }
                    }
                }
            }
        }

        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Round2View())

        let root = backend.currentRoot!
        let scroll = findFirstWidget(in: backend, root: root) {
            backend.descriptor(for: $0)?.kind == .scrollView
        }
        #expect(scroll != nil)
        let borderedImage = findFirstWidget(in: backend, root: root) {
            backend.descriptor(for: $0)?.kind == .image
        }
        #expect(borderedImage != nil)
        #expect(backend.descriptor(for: borderedImage!)?.properties.borderColor != nil)
        #expect(backend.descriptor(for: borderedImage!)?.properties.borderWidth == 2)
    }

    @Test("Live GTK4 ColorPicker GtkColorDialogButton, TextEditor height-frame fill, and ZStack background container fill (strata-ymu)")
    func liveGTK4ColorPickerTextEditorAndBackgroundZStack() {
        struct DemoControlsView: View {
            @State private var accent: Color = .blue
            @State private var notes: String = "Shared SwiftUI notes"

            var body: some View {
                VStack(alignment: .leading, spacing: 8) {
                    ColorPicker("Accent", selection: $accent)
                    Text("RGB: \(Int((accent.value.red * 255).rounded())),\(Int((accent.value.green * 255).rounded())),\(Int((accent.value.blue * 255).rounded()))")
                    GroupBox("Notes") {
                        TextEditor(text: $notes)
                            .frame(height: 80)
                    }
                    VStack(alignment: .leading) {
                        Text("Preview Row")
                    }
                    .background {
                        RoundedRectangle(cornerRadius: 8).fill(.clear)
                    }
                }
            }
        }

        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(DemoControlsView())

        let root = backend.currentRoot!
        let picker = findFirstWidget(in: backend, root: root) {
            backend.descriptor(for: $0)?.kind == .colorPicker
        }
        #expect(picker != nil)
        let pickerCSS = GTK4StyleRenderer.cssRules(
            for: backend.descriptor(for: picker!)!.properties,
            handle: picker!,
            kind: .colorPicker
        )
        #expect(!pickerCSS.contains("background-color:"))
        #expect(backend.liveColorPickerHex(for: picker!)?.hasPrefix("#") == true)

        backend.emitNativeColorChange(for: picker!, red: 1.0, green: 0.0, blue: 0.0, opacity: 1.0)
        let rgbLabel = findFirstWidget(in: backend, root: root) {
            backend.descriptor(for: $0)?.kind == .text &&
                (backend.descriptor(for: $0)?.properties.text?.hasPrefix("RGB:") ?? false)
        }
        #expect(rgbLabel != nil)
        #expect(backend.liveLabelText(for: rgbLabel!) == "RGB: 255,0,0")

        let editor = findFirstWidget(in: backend, root: root) {
            backend.descriptor(for: $0)?.kind == .textEditor
        }
        #expect(editor != nil)
        #expect(backend.liveTextEditorText(for: editor!) == "Shared SwiftUI notes")
    }

    @Test("Apple Sample Code & Basic-Car-Maintenance APIs: ToggleStyle, SidebarCommands, CGAffineTransform, gridColumnAlignment, localized Text, TextField label, ForEach(Range<Int>), Codable split visibility (strata-ahb)")
    func liveGTK4AppleSampleCodeParityAPIs() throws {
        // 1. Codable NavigationSplitViewVisibility (Apple NavigationCookbook)
        let encoded = try JSONEncoder().encode(NavigationSplitViewVisibility.doubleColumn)
        let decoded = try JSONDecoder().decode(NavigationSplitViewVisibility.self, from: encoded)
        #expect(decoded == .doubleColumn)

        // 2. CGAffineTransform + applying (Apple ComposingCustomLayouts MyRadialLayout)
        let rot = CGAffineTransform(rotationAngle: .pi / 2)
        let rotated = CGPoint(x: 10, y: 0).applying(rot)
        #expect(abs(rotated.x) < 1e-6)
        #expect(abs(rotated.y - 10) < 1e-6)
        let translated = CGPoint(x: 3, y: 4).applying(CGAffineTransform(translationX: 7, y: -2))
        #expect(abs(translated.x - 10) < 1e-6 && abs(translated.y - 2) < 1e-6)

        // 3. Standard Commands structs (Apple FocusCookbook)
        #expect(SidebarCommands().asCommandDescriptors().first?.title == "View")
        #expect(SidebarCommands().asCommandDescriptors().first?.items.first?.title == "Toggle Sidebar")
        #expect(TextEditingCommands().asCommandDescriptors().isEmpty)
        #expect(TextFormattingCommands().asCommandDescriptors().isEmpty)
        #expect(ToolbarCommands().asCommandDescriptors().isEmpty)
        #expect(InspectorCommands().asCommandDescriptors().isEmpty)

        // 4. Custom ToggleStyle + ContentTransition.symbolEffect + gridColumnAlignment + ForEach(Range<Int>) + Text(..., comment:) + TextField(text:prompt:label:)
        struct ChecklistStyle: ToggleStyle {
            func makeBody(configuration: Configuration) -> some View {
                Button {
                    configuration.isOn.toggle()
                } label: {
                    Image(systemName: configuration.isOn ? "checkmark.circle.fill" : "circle.dashed")
                        .contentTransition(.symbolEffect)
                }
            }
        }

        struct SampleParityView: View {
            @State private var checked = false
            @State private var title = ""

            var body: some View {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Maintenance Title", comment: "Localized label")
                    TextField(text: $title, prompt: Text("Event title", comment: "Placeholder")) {
                        Text("Title")
                    }
                    Toggle("Completed", isOn: $checked)
                        .toggleStyle(ChecklistStyle())
                    Grid(alignment: .leading) {
                        ForEach(1..<4) { rank in
                            GridRow {
                                Text("Band \(rank)")
                                    .gridColumnAlignment(.trailing)
                                    .gridCellColumns(1)
                            }
                        }
                    }
                }
            }
        }

        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(SampleParityView())

        let root = backend.currentRoot!
        let band3 = findFirstWidget(in: backend, root: root) {
            backend.descriptor(for: $0)?.kind == .text &&
                backend.descriptor(for: $0)?.properties.text == "Band 3"
        }
        #expect(band3 != nil)
        let field = findFirstWidget(in: backend, root: root) {
            backend.descriptor(for: $0)?.kind == .textField &&
                backend.descriptor(for: $0)?.properties.placeholder == "Event title"
        }
        #expect(field != nil)
    }

    @Test("Live GTK4 mounts ToggleStyle checkbox/button, ButtonRole.confirm, and RGBA raster Image")
    func liveGTK4ToggleStylesButtonRolesAndRGBAImage() {
        struct ParityControlsView: View {
            @State private var checked = true
            @State private var chipOn = false

            var body: some View {
                VStack(spacing: 8) {
                    Toggle("Check Item", isOn: $checked)
                        .toggleStyle(.checkbox)
                    Toggle("Chip Filter", isOn: $chipOn)
                        .toggleStyle(.button)
                    Button("Confirm", role: .confirm) {}
                    Image(rgba: Data([255, 0, 128, 255, 0, 128, 255, 255, 32, 200, 64, 255, 255, 200, 0, 255]), width: 2, height: 2)
                }
            }
        }

        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(ParityControlsView())

        let root = backend.currentRoot!
        let checkHandle = findFirstWidget(in: backend, root: root) {
            backend.descriptor(for: $0)?.kind == .toggle &&
                backend.descriptor(for: $0)?.properties.toggleStyleName == "checkbox"
        }
        let chipHandle = findFirstWidget(in: backend, root: root) {
            backend.descriptor(for: $0)?.kind == .toggle &&
                backend.descriptor(for: $0)?.properties.toggleStyleName == "button"
        }
        #expect(checkHandle != nil)
        #expect(chipHandle != nil)
        if let checkHandle {
            #expect(backend.liveWidgetTypeName(for: checkHandle) == "GtkCheckButton")
            #expect(backend.liveSwitchIsActive(for: checkHandle) == true)
            backend.emitNativeSwitchToggle(for: checkHandle, isOn: false)
            #expect(backend.liveSwitchIsActive(for: checkHandle) == false)
        }
        if let chipHandle {
            #expect(backend.liveWidgetTypeName(for: chipHandle) == "GtkToggleButton")
            #expect(backend.liveSwitchIsActive(for: chipHandle) == false)
            backend.emitNativeSwitchToggle(for: chipHandle, isOn: true)
            #expect(backend.liveSwitchIsActive(for: chipHandle) == true)
        }
    }

    @Test("Apple FocusCookbook APIs: LayoutDirection, isFocused env, defaultFocus, focusEffectDisabled, KeyPress alias, SceneStorage<Data?>, Shape.inset, LocalizedStringKey modifiers (strata-0q3)")
    func liveGTK4FocusCookbookParityAPIs() {
        struct FocusParityView: View {
            @Environment(\.layoutDirection) private var layoutDirection
            @Environment(\.isFocused) private var isFocused
            @SceneStorage("fc.model") private var savedData: Data?
            @FocusState private var activeField: String?

            var body: some View {
                NavigationStack {
                    VStack(alignment: .leading) {
                        Text("Dir: \(layoutDirection == .rightToLeft ? "RTL" : "LTR") Focused: \(isFocused ? "Y" : "N") Data: \(savedData?.count ?? 0)")
                        NavigationLink(LocalizedStringKey("Dessert"), value: "dessert")
                        ContainerRelativeShape()
                            .inset(by: -2)
                            .strokeBorder(AnyShapeStyle(.selection), lineWidth: 2)
                    }
                    .navigationTitle(LocalizedStringKey("Categories"))
                    .accessibilityLabel(LocalizedStringKey("Recipe categories"))
                    .defaultFocus($activeField, "search")
                    .focusEffectDisabled()
                    .onKeyPress(characters: .alphanumerics) { (_: KeyPress) -> KeyPress.Result in
                        .handled
                    }
                    .containerShape(.rect(cornerRadius: 20))
                }
                .environment(\.layoutDirection, .rightToLeft)
            }
        }

        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(FocusParityView().environment(\.layoutDirection, .rightToLeft))

        let root = backend.currentRoot!
        let dirLabel = findFirstWidget(in: backend, root: root) {
            backend.descriptor(for: $0)?.kind == .text &&
                (backend.descriptor(for: $0)?.properties.text?.hasPrefix("Dir:") ?? false)
        }
        #expect(dirLabel != nil)
        #expect(backend.liveLabelText(for: dirLabel!) == "Dir: RTL Focused: N Data: 0")
    }

    @Test("Harmony Wave 1: NavigationStack + toolbar unify into AdwToolbarView with single hoisted AdwHeaderBar (strata-5x6)")
    func liveGTK4UnifiedAdwToolbarViewAndHoisting() {
        struct UnifiedChromeView: View {
            var body: some View {
                NavigationStack {
                    VStack(alignment: .leading) {
                        Text("Headline")
                            .font(.title)
                            .monospacedDigit()
                        Text("Subtitle")
                            .foregroundStyle(.secondary)
                    }
                    .navigationTitle("Unified")
                    .toolbar {
                        ToolbarItem(placement: .navigation) {
                            Button("Lead") {}
                        }
                        ToolbarItem(placement: .primaryAction) {
                            Button("Save") {}
                        }
                        ToolbarItem(placement: .bottomBar) {
                            Button("Archive") {}
                        }
                    }
                }
            }
        }

        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(UnifiedChromeView())

        let root = backend.currentRoot!
        let navStack = findFirstWidget(in: backend, root: root) {
            backend.descriptor(for: $0)?.kind == .navigationStack
        }
        let toolbar = findFirstWidget(in: backend, root: root) {
            backend.descriptor(for: $0)?.kind == .toolbar
        }
        #expect(navStack != nil)
        #expect(toolbar != nil)
        if let navStack {
            #expect(backend.liveWidgetTypeName(for: navStack) == "AdwToolbarView")
            #expect(backend.liveNavStackTitle(for: navStack) == "Unified")
        }
        if let toolbar {
            #expect(backend.liveWidgetTypeName(for: toolbar) == "AdwToolbarView")
            #expect(backend.liveToolbarHasTopBar(for: toolbar) == true)
            let counts = backend.liveToolbarTopSlotCounts(for: toolbar)
            #expect(counts?.leading == 1)
            #expect(counts?.trailing == 1)
            #expect(backend.liveToolbarBottomCount(for: toolbar) == 1)
        }
    }

    @Test("Harmony Wave 2: AdwPreferencesGroup, AdwViewSwitcher, AdwOverlaySplitView, AdwToggleGroup, compact DatePicker, SecureField peek & verified Adwaita icons (strata-pus)")
    func liveGTK4HarmonyWave2NativeContainersAndControls() {
        struct Wave2View: View {
            @State private var selectedTab = 0
            @State private var showInspector = true
            @State private var secret = ""
            @State private var mode = "a"
            @State private var when = Date(timeIntervalSince1970: 1_766_275_200)
            @State private var notes = "Hello Wave 2"
            @State private var expanded = true

            var body: some View {
                VStack {
                    TabView(selection: $selectedTab) {
                        Form {
                            Section("General") {
                                SecureField("API Token", text: $secret)
                                Picker("Mode", selection: $mode) {
                                    Text("Alpha").tag("a")
                                    Text("Beta").tag("b")
                                }
                                .pickerStyle(.segmented)
                                DatePicker("Meeting", selection: $when, displayedComponents: [.date, .hourAndMinute])
                                GroupBox {
                                    TextEditor(text: $notes)
                                } label: {
                                    Text("Custom Header")
                                }
                                DisclosureGroup(isExpanded: $expanded) {
                                    Text("Revealed Body")
                                } label: {
                                    Text("Custom Disclosure")
                                }
                            }
                        }
                        .tabItem { Label("Settings", systemImage: "gear") }
                        .badge(3)
                        .tag(0)

                        Text("Second Tab")
                            .tabItem { Label("Inbox", systemImage: "tray") }
                            .tag(1)
                    }
                    .tabViewStyle(.tabBarOnly)
                    .inspector(isPresented: $showInspector) {
                        Text("Inspector Panel")
                    }
                }
            }
        }

        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Wave2View())

        let root = backend.currentRoot!
        let form = findFirstWidget(in: backend, root: root) { backend.descriptor(for: $0)?.kind == .form }
        let section = findFirstWidget(in: backend, root: root) { backend.descriptor(for: $0)?.kind == .section }
        let tabView = findFirstWidget(in: backend, root: root) { backend.descriptor(for: $0)?.kind == .tabView }
        let inspector = findFirstWidget(in: backend, root: root) { backend.descriptor(for: $0)?.kind == .inspector }
        let secure = findFirstWidget(in: backend, root: root) { backend.descriptor(for: $0)?.kind == .secureField }
        let picker = findFirstWidget(in: backend, root: root) { backend.descriptor(for: $0)?.kind == .picker }
        let datePicker = findFirstWidget(in: backend, root: root) { backend.descriptor(for: $0)?.kind == .datePicker }
        let groupBox = findFirstWidget(in: backend, root: root) { backend.descriptor(for: $0)?.kind == .groupBox }

        #expect(form != nil)
        #expect(backend.liveWidgetTypeName(for: form!) == "GtkScrolledWindow")
        #expect(section != nil)
        #expect(backend.liveWidgetTypeName(for: section!) == "AdwPreferencesGroup")
        #expect(backend.livePreferencesGroupTitle(for: section!) == "General")
        #expect(tabView != nil)
        #expect(backend.liveTabViewInnerTypeName(for: tabView!) == "AdwViewSwitcher")
        #expect(inspector != nil)
        #expect(backend.liveWidgetTypeName(for: inspector!) == "AdwOverlaySplitView")
        #expect(backend.liveInspectorShown(for: inspector!) == true)
        #expect(secure != nil)
        #expect(backend.livePasswordHasPeekIcon(for: secure!) == true)
        #expect(picker != nil)
        let pickerType = backend.livePickerControlTypeName(for: picker!)
        #expect(pickerType == "AdwToggleGroup" || pickerType == "GtkBox")
        #expect(datePicker != nil)
        #expect(backend.liveDatePickerButtonLabel(for: datePicker!)?.contains(":") == true)
        #expect(groupBox != nil)
        #expect(backend.liveWidgetTypeName(for: groupBox!) == "GtkBox")

        // Verified Adwaita icon fallbacks never return image-missing-symbolic
        for sf in ["tray", "fork.knife", "cup.and.saucer", "birthday.cake", "gear", "heart", "gauge", "gauge.with.needle", "list.dash.header.rectangle", "apps.iphone", "person.3.fill"] {
            let resolved = GTK4AdwaitaBackend.freedesktopIconName(for: sf)
            #expect(resolved != "image-missing-symbolic")
            #expect(!resolved.isEmpty)
        }
    }

    @Test("Nested NavigationSplitView + NavigationStack + chained toolbars + custom Link + Canvas sizing")
    func nestedSplitViewMultiToolbarCustomLinkAndCanvas() {
        struct AdoptionPatternView: View {
            @State var showAlert = false
            var body: some View {
                NavigationSplitView {
                    List {
                        Text("Dashboard")
                    }
                    .navigationTitle("App")
                } detail: {
                    NavigationStack {
                        VStack {
                            Canvas { ctx, size in
                                ctx.fill(
                                    Path(CGRect(x: 0, y: 0, width: size.width, height: size.height)),
                                    with: .color(.blue)
                                )
                            }
                            .frame(height: 180)
                            Link(destination: URL(string: "https://example.com")!) {
                                Label("GitHub Repo", systemImage: "doc.badge.plus")
                            }
                        }
                        .navigationTitle(Text("Dashboard"))
                        .alert(Text("Alert"), isPresented: $showAlert) {
                            Button("OK") { showAlert = false }
                        }
                        .toolbar {
                            ToolbarItemGroup(placement: .primaryAction) {
                                Menu {
                                    Button("All") {}
                                } label: {
                                    Image(systemName: "line.3.horizontal.decrease")
                                }
                                Button("Add") {}
                            }
                        }
                        .toolbar {
                            ToolbarItem(placement: .topBarLeading) {
                                Button("Share") {}
                            }
                        }
                    }
                }
            }
        }

        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(AdoptionPatternView())

        let root = backend.currentRoot!
        let split = findFirstWidget(in: backend, root: root) { backend.descriptor(for: $0)?.kind == .navigationSplitView }
        let navStack = findFirstWidget(in: backend, root: root) { backend.descriptor(for: $0)?.kind == .navigationStack }
        let canvas = findFirstWidget(in: backend, root: root) { backend.descriptor(for: $0)?.kind == .canvas }
        let link = findFirstWidget(in: backend, root: root) { backend.descriptor(for: $0)?.kind == .link }

        #expect(split != nil)
        #expect(backend.liveWidgetHExpand(for: split!) == true)
        #expect(navStack != nil)
        #expect(backend.liveNavStackTitle(for: navStack!) == "Dashboard")
        #expect(backend.liveNavStackHeaderVisible(for: navStack!) == true)
        #expect(canvas != nil)
        // Without a width of its own, what holds it takes the width there is.
        let holder = findFirstWidget(in: backend, root: root) { backend.children(of: $0).contains(canvas!) }
        #expect(backend.liveWidgetHExpand(for: holder!) == true)
        #expect(link != nil)
        #expect(!(backend.children(of: link!).isEmpty))
    }

    @Test("Live GTK4 scrollable List, scroll axes, transparent sheet expansion, spinner alignment, and re-entrant hover")
    func liveGTK4ScrollableListSheetExpansionSpinnerAndHover() {
        struct DetailSheetHostView: View {
            @State private var hovered = false
            @State private var showSheet = false

            var body: some View {
                VStack(alignment: .leading, spacing: 0) {
                    ScrollView(.horizontal) {
                        HStack(spacing: 8) {
                            Text("Tab A")
                            Text("Tab B")
                        }
                    }
                    ScrollView {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Row 1")
                            ProgressView()
                            ProgressView(value: 0.5)
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .sheet(isPresented: $showSheet) {
                    Text("Modal")
                }
                .frame(width: nil, alignment: .topLeading)
                .onHover { isHovering in
                    hovered = isHovering
                }
            }
        }

        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(DetailSheetHostView())

        let root = backend.currentRoot!
        // Re-updating hover handler in-place (simulating re-entrant hover state change) must stay safe.
        var hoverCount = 0
        backend.setHoverChanged({ _ in
            hoverCount += 1
            backend.setHoverChanged({ _ in hoverCount += 1 }, for: root)
        }, for: root)
        backend.dispatchHoverChange(true, on: root)
        backend.dispatchHoverChange(false, on: root)
        #expect(hoverCount == 2)

        // Sheet host with alignment-only .frame must inherit vertical expansion (vexpand=true, valign=FILL=0).
        let sheetHandle = findFirstWidget(in: backend, root: root) { backend.descriptor(for: $0)?.kind == .sheet }
        #expect(sheetHandle != nil)
        #expect(backend.liveWidgetVExpand(for: sheetHandle!) == true)
        #expect(backend.liveWidgetVAlignCode(for: sheetHandle!) == 0)

        // Horizontal-only ScrollView does not expand vertically; vertical ScrollView expands vertically.
        var scrollHandles: [WidgetHandle] = []
        func collectScrolls(_ h: WidgetHandle) {
            if backend.descriptor(for: h)?.kind == .scrollView { scrollHandles.append(h) }
            for c in backend.children(of: h) { collectScrolls(c) }
        }
        collectScrolls(root)
        #expect(scrollHandles.count == 2)
        let hScroll = scrollHandles[0]
        let vScroll = scrollHandles[1]
        #expect(backend.liveScrollAllowsHorizontal(for: hScroll) == true)
        #expect(backend.liveWidgetVExpand(for: hScroll) == false)
        #expect(backend.liveScrollAllowsHorizontal(for: vScroll) == false)
        #expect(backend.liveWidgetVExpand(for: vScroll) == true)

        // Circular ProgressView (GtkSpinner) stays centered (not stretched across VStack); linear ProgressBar fills.
        var progressHandles: [WidgetHandle] = []
        func collectProgress(_ h: WidgetHandle) {
            if backend.descriptor(for: h)?.kind == .progress { progressHandles.append(h) }
            for c in backend.children(of: h) { collectProgress(c) }
        }
        collectProgress(root)
        #expect(progressHandles.count == 2)
        #expect(backend.liveWidgetTypeName(for: progressHandles[0]) == "GtkSpinner")
        #expect(backend.liveWidgetTypeName(for: progressHandles[1]) == "GtkProgressBar")

        // List is wrapped in a GtkScrolledWindow so long lists scroll without stretching the window.
        let listHandle = backend.createWidget(WidgetDescriptor(kind: .list))
        #expect(backend.liveWidgetTypeName(for: listHandle) == "GtkScrolledWindow")
        backend.destroyWidget(listHandle)

        // Non-expanding HStack inside centered VStack stays centered (not stretched full width),
        // while an HStack containing a Spacer expands horizontally; untitled split sidebar hides its title.
        struct AlignmentAndSidebarView: View {
            var body: some View {
                NavigationSplitView {
                    List {
                        Text("Item")
                    }
                } detail: {
                    VStack(spacing: 8) {
                        HStack(spacing: 8) {
                            Text("Dot 1")
                            Text("Dot 2")
                        }
                        HStack {
                            Text("Left")
                            Spacer()
                            Text("Right")
                        }
                    }
                }
            }
        }
        let alignReconciler = Reconciler(backend: backend)
        alignReconciler.mount(AlignmentAndSidebarView())
        let alignRoot = backend.currentRoot!
        let splitHandle = findFirstWidget(in: backend, root: alignRoot) { backend.descriptor(for: $0)?.kind == .navigationSplitView }
        #expect(splitHandle != nil)
        #expect(backend.liveSplitViewSidebarTitle(for: splitHandle!) == "")
        var hStacks: [WidgetHandle] = []
        func collectHStacks(_ h: WidgetHandle) {
            if backend.descriptor(for: h)?.kind == .hStack { hStacks.append(h) }
            for c in backend.children(of: h) { collectHStacks(c) }
        }
        collectHStacks(alignRoot)
        #expect(hStacks.count == 2)
        #expect(backend.liveWidgetHExpand(for: hStacks[0]) == false)
        #expect(backend.liveWidgetHExpand(for: hStacks[1]) == true)
    }

    private func findFirstWidget(
        in backend: GTK4AdwaitaBackend,
        root: WidgetHandle,
        matching predicate: (WidgetHandle) -> Bool
    ) -> WidgetHandle? {
        if predicate(root) { return root }
        for child in backend.children(of: root) {
            if let found = findFirstWidget(in: backend, root: child, matching: predicate) {
                return found
            }
        }
        return nil
    }
    #endif

    @Test("GTK4 accentColorCSS uses WCAG linearized luminance for foreground contrast")
    func accentColorCSSLinearizedLuminanceContrast() {
        let midDarkAccent = TepAssetCatalog.AdaptiveColorSet(
            light: ColorValue(semantic: .custom, red: 0.71, green: 0.21, blue: 0.58, opacity: 1.0),
            dark: ColorValue(semantic: .custom, red: 0.88, green: 0.42, blue: 0.76, opacity: 1.0)
        )
        let lightCSS = GTK4AdwaitaBackend.accentColorCSS(for: midDarkAccent, isDark: false)
        #expect(lightCSS.contains("@define-color accent_fg_color #FFFFFF;"))

        let brightAccent = TepAssetCatalog.AdaptiveColorSet(
            light: ColorValue(semantic: .custom, red: 0.96, green: 0.90, blue: 0.38, opacity: 1.0),
            dark: ColorValue(semantic: .custom, red: 0.96, green: 0.90, blue: 0.38, opacity: 1.0)
        )
        let brightCSS = GTK4AdwaitaBackend.accentColorCSS(for: brightAccent, isDark: false)
        #expect(brightCSS.contains("@define-color accent_fg_color #1A0A14;"))
        // In the dark theme, text in a strong color is lighter, and what is on that color stays white.
        let strong = ColorValue(semantic: .custom, red: 0.85, green: 0.35, blue: 0.2, opacity: 1)
        let darkCSS = GTK4AdwaitaBackend.accentColorCSS(for: .init(light: strong, dark: strong), isDark: true)
        #expect(darkCSS.contains("accent_bg_color #D95933;") && darkCSS.contains("accent_color #E28164;"))
        #expect(darkCSS.contains("accent_fg_color #FFFFFF;"))
    }

    @Test("GTK4 rootContainsNavigationChrome traverses deep transparent wrapper chains")
    func rootContainsNavigationChromeTraversesDeepWrappers() {
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: false)
        let split = backend.createWidget(WidgetDescriptor(kind: .navigationSplitView))
        var current = split
        for _ in 0..<15 {
            let sheet = backend.createWidget(WidgetDescriptor(kind: .sheet))
            backend.setChildren([current], of: sheet)
            current = sheet
        }
        let vstack = backend.createWidget(WidgetDescriptor(kind: .vStack))
        backend.setChildren([current], of: vstack)
        let zstack = backend.createWidget(WidgetDescriptor(kind: .zStack))
        backend.setChildren([vstack], of: zstack)
        backend.setRoot(zstack)

        #expect(backend.rootContainsNavigationChrome() == true)

        let plainText = backend.createWidget(WidgetDescriptor(kind: .text))
        backend.setRoot(plainText)
        #expect(backend.rootContainsNavigationChrome() == false)
    }

    @Test("GTK4 geometry observer callback dispatches positive and single-axis zero sizes while ignoring 0x0")
    func geometryObserverCallbackDispatchesSizes() {
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: false)
        let box = backend.createWidget(WidgetDescriptor(kind: .group))
        var reported: [CGSize] = []
        backend.setGeometryChanged({ size in
            reported.append(size)
        }, for: box)

        backend.handleNativeGeometryChanged(box, width: 0, height: 0)
        backend.handleNativeGeometryChanged(box, width: 640, height: 0)
        backend.handleNativeGeometryChanged(box, width: 640, height: 480)
        #expect(reported == [CGSize(width: 640, height: 0), CGSize(width: 640, height: 480)])

        backend.destroyWidget(box)
        backend.handleNativeGeometryChanged(box, width: 800, height: 600)
        #expect(reported.count == 2)
    }

    @Test("Custom Layout slot propagates proposed slot width to child viewportSize")
    func customLayoutSlotPropagatesViewportWidth() {
        struct SplitTwoColumnLayout: Layout {
            func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
                let w = proposal.width ?? 600
                return CGSize(width: w, height: 200)
            }
            func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
                let colW = bounds.width / 2
                for (i, subview) in subviews.enumerated() {
                    subview.place(
                        at: CGPoint(x: bounds.minX + CGFloat(i) * colW, y: bounds.minY),
                        anchor: .topLeading,
                        proposal: ProposedViewSize(width: colW, height: bounds.height)
                    )
                }
            }
        }

        final class WidthBox { var measured: CGFloat = 0 }
        let captured = WidthBox()

        struct ProbeHost: View {
            let box: WidthBox
            var body: some View {
                SplitTwoColumnLayout {
                    GeometryReader { geo in
                        let _ = (box.measured = geo.size.width)
                        Text("Left")
                    }
                    Text("Right")
                }
                .frame(width: 800)
            }
        }

        let backend = GTK4AdwaitaBackend(enableLiveDisplay: false)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(ProbeHost(box: captured))
        reconciler.flushIfNeeded()
        #expect(abs(captured.measured - 400) < 1.0)
    }

    #if os(Linux)
    @Test("GTK4 ProgressView with title allocates labeled box while untitled stays GtkSpinner")
    func progressViewTitleBoxAndUntitledSpinner() {
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }

        var untitledProps = WidgetProperties()
        untitledProps.progressViewStyleName = "circular"
        let untitled = backend.createWidget(WidgetDescriptor(kind: .progress, properties: untitledProps))
        #expect(backend.liveWidgetTypeName(for: untitled) == "GtkSpinner")

        var titledProps = WidgetProperties()
        titledProps.progressViewStyleName = "circular"
        titledProps.title = "Loading records..."
        let titled = backend.createWidget(WidgetDescriptor(kind: .progress, properties: titledProps))
        #expect(backend.liveWidgetTypeName(for: titled) == "GtkBox")
    }

    @Test("scrollTo scrolls a real ScrollView to a row added by the same handler, and back")
    func scrollToNewRow() async {
        struct Log: View {
            @State private var count = 50
            var body: some View {
                ScrollViewReader { proxy in
                    VStack {
                        Button("Add") {
                            count += 1
                            proxy.scrollTo(count - 1, anchor: .bottom)
                        }
                        Button("Top") { proxy.scrollTo(0) }
                        ScrollView { VStack { ForEach(0..<count, id: \.self) { Text(verbatim: "row \($0)") } } }
                    }
                }
            }
        }
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        defer { reconciler.unmount() }
        reconciler.mount(Log())
        func handles(of kind: WidgetKind, in node: ViewNode?) -> [WidgetHandle] {
            guard let node else { return [] }
            let own = node.lastDescriptor?.kind == kind ? [node.widgetHandle].compactMap { $0 } : []
            return own + node.children.flatMap { handles(of: kind, in: $0) }
        }
        let buttons = handles(of: .button, in: reconciler.rootNode)
        guard let scroll = handles(of: .scrollView, in: reconciler.rootNode).first, buttons.count == 2 else {
            Issue.record("missing widgets")
            return
        }

        func wait(until done: (Double) -> Bool) async -> Double {
            for _ in 0..<100 where !done(backend.liveScrollOffset(for: scroll)) {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                try? await Task.sleep(for: .milliseconds(20))
            }
            return backend.liveScrollOffset(for: scroll)
        }
        await backend.withLiveTestWindow(width: 320, height: 300) {
            backend.emitNativeClick(for: buttons[0])
            reconciler.flushIfNeeded()
            #expect(await wait { $0 > 500 } > 500)
            backend.emitNativeClick(for: buttons[1])
            reconciler.flushIfNeeded()
            #expect(await wait { $0 == 0 } == 0)
        }
    }

    @Test("GTK4: a scroll view or list starts at its anchor and stays there until scrolled away", arguments: 0..<3)
    func scrollAnchor(container: Int) async throws {
        struct Chat: View {
            let container: Int
            @State private var count = 50
            var body: some View {
                VStack {
                    Button("Add") { count += 5 }
                    switch container {
                    case 0: ScrollView { VStack { ForEach(0..<count, id: \.self) { Text("Message \($0)") } } }
                    case 1: List(0..<count, id: \.self) { Text("Message \($0)") }
                    default: List(0..<(count * 20), id: \.self) { Text("Message \($0)") } // built near the view
                    }
                }
                .defaultScrollAnchor(.bottom)
            }
        }
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        defer { reconciler.unmount() }
        reconciler.mount(Chat(container: container))
        let root = try #require(backend.currentRoot)
        let scroll = try #require(findFirstWidget(in: backend, root: root) { [.scrollView, .list].contains(backend.descriptor(for: $0)?.kind) })
        let add = try #require(findFirstWidget(in: backend, root: root) { backend.descriptor(for: $0)?.kind == .button })
        func settled() async -> Double {
            for _ in 0..<15 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                try? await Task.sleep(for: .milliseconds(20))
            }
            return backend.liveScrollOffset(for: scroll)
        }
        await backend.withLiveTestWindow(width: 320, height: 300) {
            let start = await settled()
            #expect(start > 300, "starts at the bottom")
            backend.emitNativeClick(for: add)
            reconciler.flushIfNeeded()
            let grown = await settled()
            #expect(grown > start + 50, "follows what is added")
            backend.scrollLive(scroll, to: 100)
            backend.emitNativeClick(for: add)
            reconciler.flushIfNeeded()
            #expect(await settled() == 100, "stays where it was scrolled to")
        }
    }

    @Test("GTK4: a scroll view can start at one place, follow its end, and align what is small")
    func scrollAnchorRoles() async throws {
        struct Chat: View {
            @State private var count = 2
            var body: some View {
                VStack(spacing: 0) {
                    Button("Add") { count += 30 }
                    ScrollView { VStack(spacing: 0) { ForEach(0..<count, id: \.self) { Text("Message \($0)").frame(height: 20) } }.background(Color(red: 1, green: 0, blue: 0)) }
                        .defaultScrollAnchor(.bottom, for: .sizeChanges).defaultScrollAnchor(.bottom, for: .alignment)
                }
            }
        }
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        for isLong in [false, true] {
            let reconciler = Reconciler(backend: backend)
            defer { reconciler.unmount() }
            reconciler.mount(Chat())
            let root = try #require(backend.currentRoot)
            let add = try #require(findFirstWidget(in: backend, root: root) { backend.descriptor(for: $0)?.kind == .button })
            if isLong {
                backend.emitNativeClick(for: add)
                reconciler.flushIfNeeded()
            }
            let scroll = try #require(findFirstWidget(in: backend, root: root) { backend.descriptor(for: $0)?.kind == .scrollView })
            func settle() async {
                for _ in 0..<15 {
                    GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                    try? await Task.sleep(for: .milliseconds(20))
                }
            }
            await backend.withLiveTestWindow(width: 320, height: 300) {
                await settle()
                #expect(backend.liveScrollOffset(for: scroll) == 0, "starts at the top")
                // The scroll view is about 260 high, and two messages 40.
                @MainActor func isRed(_ y: Double) -> Bool { (0..<20).contains { backend.liveColor(of: scroll, x: 0.4 + Double($0) / 100, y: y) == 0xFF0000 } }
                #expect(isRed(0.98) && isRed(0.1) == isLong, "what is small is at the bottom")
                backend.emitNativeClick(for: add)
                reconciler.flushIfNeeded()
                await settle()
                let end = backend.liveScrollOffset(for: scroll)
                #expect(isLong ? end == 0 : end > 200, "follows only from the end, \(end)")
            }
        }
    }

    @Test("GTK4: a text field keeps the focus and its cursor when views around it come and go", arguments: 0..<10)
    func focusSurvivesSiblings(container: Int) async throws {
        final class Model: ObservableObject { @Published var step = 0; @Published var text = "abcdef" }
        struct Rows: View {
            @ObservedObject var model: Model
            var body: some View {
                Text("Kept")
                if model.step == 1 { Text("Before") }
                TextField("Name", text: $model.text)
                if model.step != 0 { Text("After") }
            }
        }
        struct Screen: View {
            let model: Model
            let container: Int
            @ViewBuilder var body: some View {
                switch container {
                case 0: VStack { Rows(model: model) }
                case 1: HStack { Rows(model: model) }
                case 2: ZStack { Rows(model: model) }
                case 3: List { Rows(model: model) }
                case 4: Form { Section("S") { Rows(model: model) } }
                case 5: Grid { Rows(model: model) }
                case 6: LazyVGrid(columns: [GridItem(), GridItem()]) { Rows(model: model) }
                case 7: ScrollView { VStack { Rows(model: model) } }
                case 8: Detail(model: model)
                default: Columns(model: model)
                }
            }
        }
        struct Columns: View {
            @ObservedObject var model: Model
            var body: some View {
                NavigationSplitView { Text("Side") } content: { TextField("Name", text: $model.text) } detail: {
                    if model.step == 0 { Text("None") } else { VStack { Text("Step \(model.step)") } }
                }
            }
        }
        struct Detail: View {
            @ObservedObject var model: Model
            var body: some View {
                NavigationSplitView { TextField("Name", text: $model.text) } detail: {
                    if model.step == 0 { Text("None") } else { VStack { Text("Step \(model.step)") } }
                }
            }
        }
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let model = Model()
        let reconciler = Reconciler(backend: backend)
        defer { reconciler.unmount() }
        reconciler.mount(Screen(model: model, container: container))
        func field(in node: ViewNode?) -> WidgetHandle? {
            guard let node else { return nil }
            if node.lastDescriptor?.kind == .textField { return node.widgetHandle }
            return node.children.lazy.compactMap { field(in: $0) }.first
        }
        let entry = try #require(field(in: reconciler.rootNode))
        await backend.withLiveTestWindow(width: 600, height: 400) {
            @MainActor func settle() async {
                for _ in 0..<5 {
                    GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                    try? await Task.sleep(for: .milliseconds(10))
                }
            }
            await settle()
            backend.focusLiveText(entry, at: 3)
            _ = backend.liveUnmapCount(of: entry)
            #expect(backend.liveFocusedPosition(in: entry) == 3)
            for step in [1, 2, 1, 0] {
                model.step = step
                reconciler.flushIfNeeded()
                await settle()
                #expect(field(in: reconciler.rootNode) == entry)
                #expect(backend.liveFocusedPosition(in: entry) == 3, "container \(container), step \(step)")
            }
            #expect(backend.liveUnmapCount(of: entry) == 0, "container \(container)")
        }
    }

    @Test("GTK4: rows that are added, removed and moved end up in order", arguments: 0..<5)
    func childrenStayInOrder(container: Int) throws {
        final class Model: ObservableObject { @Published var items = [1, 2, 3] }
        struct Screen: View {
            @ObservedObject var model: Model
            let container: Int
            var rows: some View { ForEach(model.items, id: \.self) { Text("\($0)") } }
            @ViewBuilder var body: some View {
                switch container {
                case 0: VStack { rows }
                case 1: HStack { rows }
                case 2: ZStack { rows }
                case 3: List { rows }
                default: Form { Section("S") { rows } }
                }
            }
        }
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let model = Model()
        let reconciler = Reconciler(backend: backend)
        defer { reconciler.unmount() }
        reconciler.mount(Screen(model: model, container: container))
        func rows(in node: ViewNode?) -> [String: WidgetHandle] {
            guard let node else { return [:] }
            var found = node.children.reduce(into: [:]) { $0.merge(rows(in: $1)) { a, _ in a } }
            if let text = node.lastDescriptor?.properties.text, Int(text) != nil { found[text] = node.widgetHandle }
            return found
        }
        var random = SystemRandomNumberGenerator()
        for _ in 0..<60 {
            model.items = Array((1...9).shuffled(using: &random).prefix(Int.random(in: 0...9, using: &random)))
            reconciler.flushIfNeeded()
            let found = rows(in: reconciler.rootNode)
            #expect(found.count == model.items.count)
            #expect(backend.liveIsInOrder(model.items.compactMap { found["\($0)"] }), "\(model.items)")
        }
    }

    @Test("GTK4: a long list builds the rows near the ones in view, and they stay in place", arguments: 0..<3)
    func longLists(container: Int) async throws {
        final class Model: ObservableObject { @Published var count = 5000; @Published var selected: Int? }
        struct Screen: View {
            @ObservedObject var model: Model
            let container: Int
            @ViewBuilder func row(_ number: Int) -> some View {
                Text(verbatim: "\(number)").frame(height: CGFloat(20 + number * 7 % 45))
            }
            @ViewBuilder var body: some View {
                switch container {
                case 0: List(0..<model.count, id: \.self, selection: $model.selected) { row($0).tag($0) }
                case 1:
                    ScrollView {
                        VStack {
                            Text("Title").frame(height: 90)
                            LazyVStack(spacing: 6) { ForEach(0..<model.count, id: \.self) { row($0) } }
                        }
                    }
                default: List { Section("S") { Text("Few") }; Section("T") { ForEach(0..<model.count, id: \.self) { row($0) } } }
                }
            }
        }
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let model = Model()
        let reconciler = Reconciler(backend: backend)
        defer { reconciler.unmount() }
        reconciler.mount(Screen(model: model, container: container))
        func all(in node: ViewNode?) -> [ViewNode] { node.map { [$0] + $0.children.flatMap { all(in: $0) } } ?? [] }
        func rows() -> [Int: WidgetHandle] {
            all(in: reconciler.rootNode).reduce(into: [:]) { found, node in
                if let number = node.lastDescriptor?.properties.text.flatMap({ Int($0) }) { found[number] = node.widgetHandle }
            }
        }
        let scroller = try #require(all(in: reconciler.rootNode).first {
            [.list, .scrollView].contains($0.lastDescriptor?.kind)
        }?.widgetHandle)
        func place(_ row: WidgetHandle) -> CGFloat { backend.livePick(centerOf: row, in: scroller).point.y }
        func visible() -> [Int: CGFloat] { rows().mapValues(place).filter { (0..<400).contains($0.value) } }
        @MainActor func settle(_ frames: Int = 8) async {
            for _ in 0..<frames {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
            }
        }
        await backend.withLiveTestWindow(width: 400, height: 400) {
            await settle()
            #expect(rows().count < 100)
            #expect(visible()[0] != nil)
            // Down in steps, as a wheel does: whatever is still in view has moved by just that much.
            var built = Set<Int>()
            for _ in 0..<15 {
                let before = visible()
                let offset = backend.liveScrollOffset(for: scroller)
                backend.scrollLive(scroller, to: offset + 280)
                await settle(5)
                let moved = backend.liveScrollOffset(for: scroller) - offset
                for (row, y) in visible() { if let old = before[row] { #expect(abs(old - y - moved) < 1.5, "row \(row)") } }
                #expect(visible().count >= 4)
                built.formUnion(rows().keys)
            }
            #expect(built.count > 70 && rows().count < 120)
            // Far away, back up from there, and the ends.
            for offset in [90_000.0, 89_700, 89_400, 89_100, 88_800, 1e9, 0] {
                let before = visible(), old = backend.liveScrollOffset(for: scroller)
                backend.scrollLive(scroller, to: offset)
                await settle()
                #expect(visible().count >= 4, "at \(offset)")
                #expect(rows().count < 120)
                if abs(old - offset) <= 300 {
                    let shifts = visible().compactMap { row, y in before[row].map { y - $0 } }
                    #expect(shifts.allSatisfy { abs($0 - (old - offset)) < 1.5 }, "at \(offset): \(shifts)")
                }
                if offset == 1e9 { #expect(visible()[4999] != nil) }
                if offset == 0 { #expect(visible()[0] != nil) }
            }
            if container == 0 {
                backend.scrollLive(scroller, to: 90_000)
                await settle()
                let index = 30
                guard rows().count > index else { return }
                let child = rows().keys.sorted()[index - 1]
                backend.emitNativeListSelect(for: scroller, index: index)
                #expect(model.selected == child)
            }
            model.count = 20
            await settle()
            #expect(rows().count == 20)
        }
    }

    @Test("GTK4: parts of a text have their own style, and links in it open")
    func styledText() async throws {
        var opened: [String] = []
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        defer { reconciler.unmount() }
        let small = Text("wide"), large = Text("wide").font(.largeTitle), bold = Text("wide").bold()
        reconciler.mount(
            VStack {
                small + Text(verbatim: " <&> ") + large + bold + Text(" [there](app://a?b=1&c=2)")
            }
            .environment(\.openURL, OpenURLAction { url in
                opened.append(url.absoluteString)
                return .handled
            })
        )
        let label = try #require(reconciler.rootNode?.collectWidgetHandles().first.flatMap { root in
            backend.children(of: root).first ?? root
        })
        #expect(backend.liveLabelText(for: label) == "wide <&> widewide there")
        await backend.withLiveTestWindow(width: 800, height: 400) {
            let plain = backend.liveTextWidth(of: label, bytes: 0..<4)
            #expect(plain > 5)
            #expect(backend.liveTextWidth(of: label, bytes: 9..<13) > plain * 1.5)
            #expect(backend.liveTextWidth(of: label, bytes: 13..<17) > plain)
        }
        backend.livePressLink("app://a?b=1&c=2", in: label)
        #expect(opened == ["app://a?b=1&c=2"])
    }

    @Test("GTK4: rows in the sections of a list are selected by their id")
    func selectsRowsInSections() throws {
        struct Plants: View {
            @State var plant: String? = "Fern"
            var body: some View {
                VStack {
                    Text(verbatim: "plant \(plant ?? "none")")
                    List(selection: $plant) {
                        ForEach(["Oak"], id: \.self) { Text($0) }
                        Section("Flowers") { ForEach(["Rose", "Aster"], id: \.self) { Text($0) } }
                        Section {
                            Text("no id")
                            ForEach(["Moss", "Fern"], id: \.self) { Text($0) }
                        } header: { Text("Others") } footer: { Text("end") }
                    }
                }
            }
        }
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        defer { reconciler.unmount() }
        reconciler.mount(Plants())
        func all(_ kind: WidgetKind, in node: ViewNode?) -> [WidgetHandle] {
            guard let node else { return [] }
            let own = node.lastDescriptor?.kind == kind ? [node.widgetHandle].compactMap { $0 } : []
            return own + node.children.flatMap { all(kind, in: $0) }
        }
        let list = try #require(all(.list, in: reconciler.rootNode).first)
        let sections = all(.section, in: reconciler.rootNode)
        try #require(sections.count == 2)
        var plant: String? {
            all(.text, in: reconciler.rootNode).compactMap { backend.liveLabelText(for: $0) }.first { $0.hasPrefix("plant ") }
        }
        func select(_ index: Int, in handle: WidgetHandle) -> [Int?] {
            backend.emitNativeListSelect(for: handle, index: index)
            reconciler.flushIfNeeded()
            return ([list] + sections).map { backend.liveSelectedRow(of: $0) }
        }
        #expect(([list] + sections).map { backend.liveSelectedRow(of: $0) } == [nil, nil, 2])
        #expect(select(1, in: sections[0]) == [nil, 1, nil] && plant == "plant Aster")
        #expect(select(0, in: sections[1]) == [nil, 1, nil] && plant == "plant Aster", "it has no id")
        #expect(select(1, in: sections[1]) == [nil, nil, 1] && plant == "plant Moss")
        #expect(select(0, in: list) == [0, nil, nil] && plant == "plant Oak")
        #expect(select(1, in: list) == [0, nil, nil] && plant == "plant Oak", "a section isn't a row")
    }

    @Test("GTK4: a list with a Set selection shows and changes all its selected rows")
    func selectsSeveralRows() throws {
        struct Plants: View {
            @State var plants: Set<String> = ["Oak", "Fern"]
            var body: some View {
                VStack {
                    Text(verbatim: "plants \(plants.sorted().joined(separator: ","))")
                    List(selection: $plants) {
                        ForEach(["Oak", "Elm", "Ash"], id: \.self) { Text($0) }
                        Section("Others") { ForEach(["Moss", "Fern"], id: \.self) { Text($0) } }
                    }
                }
            }
        }
        struct Tagged: View {
            @State var numbers: Set<Int> = [1, 2]
            var body: some View {
                List(selection: $numbers) { Text("a").tag(1); Text("b").tag(2); Text("c").tag(3) }
            }
        }
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        defer { reconciler.unmount() }
        @MainActor func all(_ kind: WidgetKind, in node: ViewNode?) -> [WidgetHandle] {
            guard let node else { return [] }
            let own = node.lastDescriptor?.kind == kind ? [node.widgetHandle].compactMap { $0 } : []
            return own + node.children.flatMap { all(kind, in: $0) }
        }
        reconciler.mount(Plants())
        let list = try #require(all(.list, in: reconciler.rootNode).first)
        let section = try #require(all(.section, in: reconciler.rootNode).first)
        @MainActor func plants() -> String? {
            all(.text, in: reconciler.rootNode).compactMap { backend.liveLabelText(for: $0) }.first { $0.hasPrefix("plants ") }
        }
        @MainActor func change(_ rows: [Int: Bool], in handle: WidgetHandle, adding: Bool) -> [[Int]] {
            backend.emitNativeRowsSelect(for: handle, rows, adding: adding)
            reconciler.flushIfNeeded()
            return [list, section].map { backend.liveSelectedRows(of: $0) }
        }
        #expect([list, section].map { backend.liveSelectedRows(of: $0) } == [[0], [1]])
        #expect(change([1: true], in: list, adding: true) == [[0, 1], [1]] && plants() == "plants Elm,Fern,Oak")
        #expect(change([0: false], in: list, adding: true) == [[1], [1]] && plants() == "plants Elm,Fern")
        #expect(change([0: true], in: section, adding: true) == [[1], [0, 1]] && plants() == "plants Elm,Fern,Moss")
        #expect(change([1: false, 2: true], in: list, adding: false) == [[2], []] && plants() == "plants Ash")
        #expect(change([1: true], in: section, adding: false) == [[], [1]] && plants() == "plants Fern")
        reconciler.unmount()

        reconciler.mount(Tagged())
        let tagged = try #require(all(.list, in: reconciler.rootNode).first)
        #expect(backend.liveSelectedRows(of: tagged) == [0, 1])
        backend.emitNativeRowsSelect(for: tagged, [0: false, 2: true], adding: true)
        reconciler.flushIfNeeded()
        #expect(backend.liveSelectedRows(of: tagged) == [1, 2])
        backend.emitNativeListSelect(for: tagged, index: 0)
        reconciler.flushIfNeeded()
        let descriptor = try #require(backend.liveWidgets[tagged])
        #expect(descriptor.properties.selectedIndices == [0, 1, 2], "GTK's own signal arrives")
    }

    @Test("GTK4: scrollTo gets to a row of a long list that was not built")
    func scrollToFarRow() async throws {
        final class Log: @unchecked Sendable { var proxy: ScrollViewProxy? }
        let log = Log()
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        defer { reconciler.unmount() }
        reconciler.mount(ScrollViewReader { proxy in
            List(0..<3000, id: \.self) { Text(verbatim: "\($0)").frame(height: CGFloat(20 + $0 * 7 % 45)) }
                .onAppear { log.proxy = proxy }
        })
        func find(_ node: ViewNode?, _ isWanted: @escaping (WidgetProperties, WidgetKind) -> Bool) -> WidgetHandle? {
            guard let node else { return nil }
            if let own = node.lastDescriptor, isWanted(own.properties, own.kind) { return node.widgetHandle }
            return node.children.lazy.compactMap { find($0, isWanted) }.first
        }
        let list = try #require(find(reconciler.rootNode) { $1 == .list })
        @MainActor func settle() async {
            for _ in 0..<20 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
            }
        }
        await backend.withLiveTestWindow(width: 400, height: 400) {
            await settle()
            for target in [2000, 150, 2999, 0] {
                log.proxy?.scrollTo(target, anchor: .center)
                await settle()
                let row = find(reconciler.rootNode) { properties, _ in properties.text == "\(target)" }
                let y = row.map { backend.livePick(centerOf: $0, in: list).point.y } ?? -1
                #expect([0, 2999].contains(target) ? (0..<400).contains(y) : abs(y - 200) < 2, "row \(target) is at \(y)")
            }
        }
    }

    @Test("GTK4: a page is still scrolled when coming back to it", arguments: [false, true])
    func pageKeepsItsPlace(isList: Bool) async throws {
        final class Model: ObservableObject { @Published var path: [Int] = [] }
        struct Screen: View {
            @ObservedObject var model: Model
            let isList: Bool
            var body: some View {
                NavigationStack(path: $model.path) {
                    Group {
                        if isList {
                            List(0..<60, id: \.self) { row($0) }
                        } else {
                            ScrollView { VStack { ForEach(0..<60, id: \.self) { row($0) } } }
                        }
                    }
                    .navigationDestination(for: Int.self) { Text(verbatim: "Page \($0)") }
                }
            }
            func row(_ index: Int) -> some View { Text(verbatim: "row \(index)").frame(height: 40) }
        }
        let model = Model()
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        defer { reconciler.unmount() }
        reconciler.mount(Screen(model: model, isList: isList))
        func find(_ node: ViewNode?, _ isWanted: @escaping (WidgetDescriptor) -> Bool) -> WidgetHandle? {
            guard let node else { return nil }
            if let own = node.lastDescriptor, isWanted(own) { return node.widgetHandle }
            return node.children.lazy.compactMap { find($0, isWanted) }.first
        }
        let scroller = try #require(find(reconciler.rootNode) { $0.kind == (isList ? .list : .scrollView) })
        let row = try #require(find(reconciler.rootNode) { $0.properties.text == "row 30" })
        @MainActor func settle() async {
            for _ in 0..<20 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
            }
        }
        await backend.withLiveTestWindow(width: 400, height: 400) {
            await settle()
            let start = backend.livePick(centerOf: row, in: scroller).point.y
            backend.scrollLive(scroller, to: 900)
            await settle()
            let scrolled = backend.livePick(centerOf: row, in: scroller).point.y
            #expect(scrolled < start - 800)
            model.path = [1]
            await settle()
            model.path = []
            await settle()
            #expect(abs(backend.livePick(centerOf: row, in: scroller).point.y - scrolled) < 2)
        }
    }

    @Test("GTK4: a long table loads its rows as it scrolls, and the arrow keys take it along")
    func longTable() async throws {
        struct Item: Identifiable { let id: Int; var name: String { "Row \(id)" } }
        final class Model: ObservableObject { @Published var selected: Int? }
        struct Screen: View {
            @ObservedObject var model: Model
            var windowSize = 50
            let items = (0..<2000).map(Item.init)
            var body: some View {
                Table(items, selection: $model.selected, defaultWindowSize: windowSize) {
                    TableColumn("ID") { item in Text(verbatim: "\(item.id)").frame(height: CGFloat(20 + item.id * 7 % 30)) }
                    TableColumn("Name", value: \.name)
                }
            }
        }
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let model = Model()
        let reconciler = Reconciler(backend: backend)
        defer { reconciler.unmount() }
        reconciler.mount(Screen(model: model))
        func all(in node: ViewNode?) -> [ViewNode] { node.map { [$0] + $0.children.flatMap { all(in: $0) } } ?? [] }
        let table = try #require(all(in: reconciler.rootNode).first { $0.lastDescriptor?.kind == .table }?.widgetHandle)
        func visible() -> [Int: CGFloat] {
            all(in: reconciler.rootNode).reduce(into: [:]) { found, node in
                guard let id = node.lastDescriptor?.properties.text.flatMap({ Int($0) }), let row = node.widgetHandle else { return }
                let y = backend.livePick(centerOf: row, in: table).point.y
                if (50..<400).contains(y) { found[id] = y }
            }
        }
        @MainActor func settle() async {
            for _ in 0..<10 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
            }
        }
        await backend.withLiveTestWindow(width: 500, height: 400) {
            await settle()
            #expect(visible()[0] != nil && visible()[60] == nil)
            for _ in 0..<12 {
                let before = visible(), offset = backend.liveScrollOffset(for: table)
                backend.scrollLive(table, to: offset + 250)
                await settle()
                let moved = backend.liveScrollOffset(for: table) - offset
                for (row, y) in visible() { if let old = before[row] { #expect(abs(old - y - moved) < 1.5, "row \(row)") } }
                #expect(visible().count >= 4)
            }
            #expect(visible().keys.min() ?? 0 > 50)
            backend.scrollLive(table, to: 1e9)
            await settle()
            #expect(visible()[1999] != nil)
            // Home, End and the arrows, and the end again by scrolling.
            for (key, row) in [(0xFF50, 0), (0xFF54, 1), (0xFF57, 1999), (0xFF52, 1998)] as [(UInt32, Int)] {
                #expect(backend.emitNativeTableKeyPress(for: table, keyval: key))
                await settle()
                #expect(model.selected == row)
                #expect(visible()[row] != nil, "row \(row)")
            }
            #expect(backend.emitNativeTableKeyPress(for: table, keyval: 0xFF50))
            await settle()
            backend.scrollLive(table, to: 1e9)
            await settle()
            #expect(visible()[1999] != nil)
        }
        // A view with room for more rows than the table starts with gets them.
        reconciler.mount(Screen(model: model, windowSize: 10))
        await backend.withLiveTestWindow(width: 500, height: 900) {
            await settle()
            let shown = all(in: reconciler.rootNode).filter { $0.lastDescriptor?.kind == .tableRow }.count
            #expect((20..<100).contains(shown), "\(shown)")
        }
    }

    @Test("GTK4: focus set by the app, and a window that rests while its geometry is watched")
    func focusStateAndIdleFrames() async throws {
        final class Model: ObservableObject { @Published var text = "abc"; @Published var size = CGSize.zero }
        struct Screen: View {
            @ObservedObject var model: Model
            @FocusState var isFocused: Bool
            var body: some View {
                VStack {
                    TextField("Name", text: $model.text).focused($isFocused)
                    TextField("Other", text: .constant(""))
                    Button("Leave") { isFocused = false }
                    GeometryReader { proxy in Text("G").onAppear {}.frame(width: proxy.frame(in: .global).minX + 20) }
                }
                .onGeometryChange(for: CGSize.self) { $0.size } action: { model.size = $0 }
                .onAppear { isFocused = true }
            }
        }
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let model = Model()
        let reconciler = Reconciler(backend: backend)
        defer { reconciler.unmount() }
        reconciler.mount(Screen(model: model))
        func all(_ kind: WidgetKind, in node: ViewNode?) -> [WidgetHandle] {
            guard let node else { return [] }
            return (node.lastDescriptor?.kind == kind ? [node.widgetHandle].compactMap { $0 } : [])
                + node.children.flatMap { all(kind, in: $0) }
        }
        let fields = all(.textField, in: reconciler.rootNode)
        let leave = try #require(all(.button, in: reconciler.rootNode).first)
        @MainActor func settle(_ rounds: Int = 10) async {
            for _ in 0..<rounds {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
            }
        }
        await backend.withLiveTestWindow(width: 400, height: 300) {
            await settle()
            #expect(model.size.width > 0)
            #expect(backend.liveFocusedPosition(in: fields[0]) != nil)
            // Typing updates the field; its text must not get selected, or the next key replaces it.
            backend.focusLiveText(fields[0], at: 3)
            model.text = "abcd"
            await settle(3)
            #expect(backend.liveSelectionLength(in: fields[0]) == 0)
            // The user moves on, and updates leave the focus there.
            backend.focusLiveText(fields[1], at: 0)
            await settle(3)
            model.text = "abcde"
            await settle(3)
            #expect(backend.liveFocusedPosition(in: fields[1]) != nil)
            backend.focusLiveText(fields[0], at: 0)
            await settle(3)
            backend.emitNativeClick(for: leave)
            await settle(3)
            #expect(backend.liveFocusedPosition(in: fields[0]) == nil)

            await settle(30)
            let frames = backend.liveFrameCount(of: fields[0])
            await settle(30)
            #expect(backend.liveFrameCount(of: fields[0]) - frames <= 5)
        }
    }

    @Test("Heights of rows that are not built")
    func lazyRowHeights() {
        var heights = LazyRowHeights(total: 100, width: 300, estimate: 50)
        heights[10] = 80
        #expect(heights.sum(0..<20) == 19 * 50 + 80)
        #expect(heights.row(at: 540, from: 0) == 10.5)
        #expect(heights.fitLeading(20, to: 19 * 40 + 80) == 0)
        #expect(heights.sum(0..<20) == 19 * 40 + 80 && heights[30] == 50)
        #expect(heights.fitLeading(20, to: 60) == 60 - 80 - 19 * 4)
        heights.total = 102
        #expect(heights[10] == 80 && heights[101] == 50)

        let span = LazyRowsSpan(group: 1, first: 0, count: 100, builtFirst: 100, builtCount: 40, builtWidgets: 40, total: 1000)
        let geometry = LazyRowsGeometry(
            hiddenTop: 20, builtTop: 5020, builtBottom: 7020, heights: LazyRowHeights(total: 1000, width: 300, estimate: 50)
        )
        #expect(geometry.neededRows(in: 5770..<6270, span) == nil)
        #expect(geometry.neededRows(in: 6520..<7020, span) == 115..<155)
        #expect(geometry.neededRows(in: 20..<520, span) == 0..<25)
        #expect(geometry.neededRows(in: 49520..<50020, span) == 975..<1000)
        // Far too many, built when their heights were still guessed, are let go.
        for (count, expected) in [(200, 0..<25), (80, nil), (25, nil)] as [(Int, Range<Int>?)] {
            var many = span
            many.builtFirst = 0
            many.builtCount = count
            let top = LazyRowsGeometry(hiddenTop: 20, builtTop: 20, builtBottom: 20 + Double(count) * 50, heights: geometry.heights)
            #expect(top.neededRows(in: 20..<520, many) == expected)
        }
    }

    @Test("GTK4: clicks pass through a view without hit testing, and position puts a view's center")
    func hitTestingAndPosition() async throws {
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        defer { reconciler.unmount() }
        reconciler.mount(ZStack {
            Button("Behind") {}.frame(width: 200, height: 100)
            Text("Front").frame(width: 200, height: 100).allowsHitTesting(false)
            Text("P").frame(width: 40, height: 20).position(x: 60, y: 30).allowsHitTesting(false)
            Text("Q").frame(width: 40, height: 20).position(x: 5, y: 150).allowsHitTesting(false)
        }.frame(width: 300, height: 200))
        func find(_ text: String, in node: ViewNode?) -> WidgetHandle? {
            guard let node else { return nil }
            let own = node.lastDescriptor?.properties
            if own?.text == text || own?.title == text { return node.widgetHandle }
            return node.children.lazy.compactMap { find(text, in: $0) }.first
        }
        let root = try #require(backend.currentRoot)
        let behind = try #require(find("Behind", in: reconciler.rootNode))
        let front = try #require(find("Front", in: reconciler.rootNode))
        let placed = try #require(find("P", in: reconciler.rootNode))
        let overEdge = try #require(find("Q", in: reconciler.rootNode))
        func isPassedThrough() -> Bool { backend.livePick(centerOf: front, in: root).hit.contains(behind) }
        func isPlaced() -> Bool {
            let point = backend.livePick(centerOf: placed, in: root).point
            let edge = backend.livePick(centerOf: overEdge, in: root).point
            return abs(point.x - 60) < 1.5 && abs(point.y - 30) < 1.5 && abs(edge.x - 5) < 1.5 && abs(edge.y - 150) < 1.5
        }
        func settle() async {
            for _ in 0..<100 where !(isPassedThrough() && isPlaced()) {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(20))
            }
        }
        await backend.withLiveTestWindow(width: 300, height: 200) {
            await settle()
            #expect(isPassedThrough())
            #expect(isPlaced(), "\([placed, overEdge].map { backend.livePick(centerOf: $0, in: root).point })")
        }
    }

    @Test("GTK4: a sheet that must not be dismissed, and selectable text")
    func lockedSheetAndSelection() throws {
        final class Lock: ObservableObject { @Published var isOn = true }
        struct Screen: View {
            @ObservedObject var lock: Lock
            var body: some View {
                VStack { Text("A").textSelection(.enabled); Text("B") }.sheet(isPresented: .constant(true)) {
                    VStack { Text("C").interactiveDismissDisabled(lock.isOn) }
                }
            }
        }
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        defer { reconciler.unmount() }
        let lock = Lock()
        reconciler.mount(Screen(lock: lock))
        var handles: [String: WidgetHandle] = [:]
        func visit(_ node: ViewNode) {
            if let descriptor = node.lastDescriptor, let handle = node.widgetHandle {
                handles[descriptor.kind == .sheet ? "sheet" : descriptor.properties.text ?? ""] = handle
            }
            node.children.forEach(visit)
        }
        visit(try #require(reconciler.rootNode))
        let sheet = try #require(handles["sheet"])
        let selectable = try #require(handles["A"]), plain = try #require(handles["B"])
        #expect(backend.liveIsSelectable(selectable))
        #expect(!backend.liveIsSelectable(plain))
        #expect(!backend.liveDialogCanClose(of: sheet))
        lock.isOn = false
        reconciler.flushIfNeeded()
        #expect(backend.liveDialogCanClose(of: sheet))
    }

    @Test("GTK4: a view reports where it is in its window and in a named space")
    func coordinateSpaces() async throws {
        final class Log: @unchecked Sendable { var global: CGFloat?; var named: CGFloat? }
        let log = Log()
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        defer { reconciler.unmount() }
        reconciler.mount(VStack(spacing: 0) {
            Color.red.frame(width: 100, height: 40)
            VStack(spacing: 0) {
                Color.green.frame(width: 100, height: 30)
                Text("A").onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { log.global = $0.minY }
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("part")) } action: { log.named = $0.minY }
            }.coordinateSpace(name: "part")
        }.frame(width: 200, height: 200, alignment: .top))
        // The window is taller than the content, which may be centered in it.
        await backend.withLiveTestWindow(width: 200, height: 200) {
            for _ in 0..<100 where log.named == nil || log.global == nil {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(10))
            }
        }
        #expect(log.named == 30)
        #expect(log.global == 70)
    }

    @Test("GTK4: a double tap waits for the second press and says where it was")
    func doubleTap() throws {
        final class Log: @unchecked Sendable { var places: [CGPoint] = [] }
        let log = Log()
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        defer { reconciler.unmount() }
        reconciler.mount(Text("A").onTapGesture(count: 2) { log.places.append($0) })
        let host = try #require(reconciler.rootNode?.collectWidgetHandles().first)
        backend.emitNativeTapGesture(for: host, press: 1, at: CGPoint(x: 3, y: 4))
        #expect(log.places.isEmpty)
        backend.emitNativeTapGesture(for: host, press: 2, at: CGPoint(x: 3, y: 4))
        #expect(log.places == [CGPoint(x: 3, y: 4)])
    }

    @Test("GTK4: only continuous hover hears the pointer move")
    func pointerMotion() throws {
        final class Log: @unchecked Sendable { var places: [CGPoint] = []; var hovers = 0 }
        let log = Log()
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        defer { reconciler.unmount() }
        reconciler.mount(VStack {
            Text("A").onContinuousHover { if case .active(let p) = $0 { log.places.append(p) } }
            Text("B").onHover { _ in log.hovers += 1 }
        })
        func hosts(in node: ViewNode?) -> [WidgetHandle] {
            guard let node else { return [] }
            let own = node.lastDescriptor?.properties.gestureKind == "hover" ? [node.widgetHandle].compactMap { $0 } : []
            return own + node.children.flatMap(hosts)
        }
        let hovered = hosts(in: reconciler.rootNode)
        #expect(hovered.count == 2)
        for host in hovered {
            backend.emitNativePointerMotion(for: host, at: CGPoint(x: 5, y: 6))
        }
        #expect(log.places == [CGPoint(x: 5, y: 6)])
        #expect(log.hovers == 0)
    }

    @Test("GTK4: a single line of text shrinks to fit, no further than allowed, and grows back")
    func shrinkingText() async throws {
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        defer { reconciler.unmount() }
        struct Page: View {
            @State private var isWide = false
            var body: some View {
                VStack {
                    Text("Twelve letters").lineLimit(1).minimumScaleFactor(0.3).frame(width: isWide ? 300 : 60)
                    Text("Twelve letters and quite a few more").lineLimit(1).minimumScaleFactor(0.8).frame(width: 60)
                    Text("Short").lineLimit(1).minimumScaleFactor(0.5)
                    Button("Widen") { isWide = true }
                }
            }
        }
        reconciler.mount(Page())
        func handles(of kind: WidgetKind, in node: ViewNode?) -> [WidgetHandle] {
            guard let node else { return [] }
            let own = node.lastDescriptor?.kind == kind ? [node.widgetHandle].compactMap { $0 } : []
            return own + node.children.flatMap { handles(of: kind, in: $0) }
        }
        let texts = handles(of: .text, in: reconciler.rootNode)
        let button = try #require(handles(of: .button, in: reconciler.rootNode).first)
        try #require(texts.count == 3)
        func settle(until done: () -> Bool) async {
            for _ in 0..<100 where !done() {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                try? await Task.sleep(for: .milliseconds(10))
            }
        }
        await backend.withLiveTestWindow(width: 400, height: 300) {
            await settle { backend.liveTextFit(of: texts[0]).scale < 1 }
            let first = backend.liveTextFit(of: texts[0]), second = backend.liveTextFit(of: texts[1])
            #expect(first.scale < 0.95 && first.scale > 0.3 && !first.isCut, "\(first)")
            #expect(second.scale == 0.8 && second.isCut, "\(second)")
            #expect(backend.liveTextFit(of: texts[2]).scale == 1)
            backend.emitNativeClick(for: button)
            reconciler.flushIfNeeded()
            await settle { backend.liveTextFit(of: texts[0]).scale == 1 }
            #expect(backend.liveTextFit(of: texts[0]).scale == 1)
        }
    }

    @Test("GTK4: text is no wider than its frame, and wraps in it")
    func textInFrame() async throws {
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        defer { reconciler.unmount() }
        let long = "A sentence that is a good deal longer than the frame around it"
        reconciler.mount(VStack {
            Text(long)
            Text(long).frame(width: 100)
            Text(long).frame(maxWidth: 150)
            Text("Hi").frame(maxWidth: 150)
            Text(long).lineLimit(1).frame(width: 100)
        })
        func texts(in node: ViewNode?) -> [WidgetHandle] {
            guard let node else { return [] }
            let own = node.lastDescriptor?.kind == .text ? [node.widgetHandle].compactMap { $0 } : []
            return own + node.children.flatMap { texts(in: $0) }
        }
        let labels = texts(in: reconciler.rootNode)
        try #require(labels.count == 5)
        await backend.withLiveTestWindow(width: 700, height: 500) {
            for _ in 0..<100 where backend.liveSize(of: labels[4]).width == 0 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                try? await Task.sleep(for: .milliseconds(10))
            }
            let sizes = labels.map { backend.liveSize(of: $0) }
            #expect(sizes[0].width > 200)
            #expect(sizes[1].width == 100 && sizes[1].height > sizes[0].height * 2, "\(sizes)")
            #expect(sizes[2].width <= 150 && sizes[2].height > sizes[0].height, "\(sizes)")
            #expect(sizes[3].width == 150, "\(sizes)")
            #expect(sizes[4].width == 100 && sizes[4].height == sizes[0].height, "\(sizes)")
            #expect(backend.liveTextFit(of: labels[4]).isCut)
        }
    }

    @Test("GTK4: a file dialog offers the allowed types, gives the file chosen, and can be cancelled")
    func fileDialogs() throws {
        guard GTK4AdwaitaBackend(enableLiveDisplay: true).isLiveDisplayActive else { return }
        func pump(_ rounds: Int) { for _ in 0..<rounds { tepui_harness_pump(1); usleep(5_000) } }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("tepui-\(UUID().uuidString).txt")
        try Data("Hello".utf8).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        let handler = GTK4FileDialogHandler()

        func answer(_ accepts: Bool, _ prepare: (UnsafeMutablePointer<GtkWidget>) -> Void = { _ in }) throws {
            var chooser: UnsafeMutablePointer<GtkWidget>?
            for _ in 0..<200 where chooser == nil {
                pump(1)
                chooser = tepui_gtk_open_file_chooser()
            }
            let dialog = try #require(chooser, "no dialog opened")
            // GTK's path bar removes its buttons twice if a file is chosen while the first folder still loads.
            pump(60)
            prepare(dialog)
            pump(60)
            tepui_gtk_file_chooser_answer(dialog, accepts ? 1 : 0)
            pump(20)
        }

        var results: [Result<[URL], any Error>] = []
        handler.present(FileDialogRequest(mode: .open, allowedContentTypes: [.plainText])) { results.append($0) }
        try answer(true) { tepui_gtk_file_chooser_select($0, url.path) }
        #expect(try results.last?.get().map(\.path) == [url.path])

        var labelled = FileDialogRequest(mode: .open, allowedContentTypes: [.plainText])
        labelled.message = "Which notes?"
        handler.present(labelled) { results.append($0) }
        try answer(false) { dialog in
            #expect(tepui_window_title(dialog).map { String(cString: $0) } == "Which notes?")
        }
        #expect(results.count == 2)
        #expect(throws: FileDialogError.cancelled) { try results.last?.get() }

        let copy = url.deletingPathExtension().lastPathComponent + "-copy.txt"
        var saved: Result<URL, any Error>?
        handler.save(Data("Saved".utf8), FileDialogRequest(mode: .save, allowedContentTypes: [.plainText], defaultFilename: copy)) { saved = $0 }
        try answer(true) { dialog in
            let name = tepui_gtk_file_chooser_name(dialog)
            #expect(name.map { String(cString: $0) } == copy)
            g_free(name)
            tepui_gtk_file_chooser_select(dialog, url.path)
        }
        for _ in 0..<200 where saved == nil { pump(1) }
        #expect(tepui_gtk_open_file_chooser() == nil, "the dialog is still open")
        let place = try #require(try saved?.get())
        defer { try? FileManager.default.removeItem(at: place) }
        #expect(place.path == url.deletingLastPathComponent().appendingPathComponent(copy).path)
        #expect(try Data(contentsOf: place) == Data("Saved".utf8))
    }

    @Test("GTK4: a link goes through the environment's openURL")
    func link() throws {
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        defer { reconciler.unmount() }
        var opened: [String] = []
        reconciler.mount(
            Link("Item", destination: URL(string: "app://item/1")!)
                .environment(\.openURL, OpenURLAction { url in
                    opened.append(url.absoluteString)
                    return .handled
                })
        )
        backend.emitNativeClick(for: try #require(backend.currentRoot))
        #expect(opened == ["app://item/1"])
    }

    @Test("GTK4: controlSize changes the height of buttons")
    func controlSizes() throws {
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        defer { reconciler.unmount() }
        reconciler.mount(VStack {
            ForEach(ControlSize.allCases, id: \.self) { size in Button(size.rawValue) {}.controlSize(size) }
        })
        var heights: [Int] = []
        func visit(_ node: ViewNode) {
            if node.lastDescriptor?.kind == .button, let handle = node.widgetHandle {
                heights.append(backend.liveNaturalHeight(of: handle))
            }
            node.children.forEach(visit)
        }
        visit(try #require(reconciler.rootNode))
        #expect(heights.count == 5 && heights == heights.sorted() && Set(heights).count == 5, "\(heights)")
    }

    @Test("GTK4: truncation modes, and a sheet as tall as its detent")
    func truncationAndDetents() throws {
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        defer { reconciler.unmount() }
        reconciler.mount(VStack {
            Text("A").lineLimit(1)
            Text("B").lineLimit(1).truncationMode(.middle)
            Text("C").truncationMode(.head)
        }.sheet(isPresented: .constant(true)) { VStack { Text("D").presentationDetents([.medium, .height(240)]) } })
        func find(_ node: ViewNode?, _ matches: @escaping (WidgetDescriptor) -> Bool) throws -> WidgetHandle {
            func search(_ node: ViewNode) -> WidgetHandle? {
                if let descriptor = node.lastDescriptor, matches(descriptor) { return node.widgetHandle }
                return node.children.lazy.compactMap(search).first
            }
            return try #require(node.flatMap(search))
        }
        let root = reconciler.rootNode
        let modes = try ["A", "B", "C"].map { text in backend.liveTruncation(of: try find(root) { $0.properties.text == text }) }
        #expect(modes == [2, 1, -1])
        #expect(backend.livePresentedDialogHeight(of: try find(root) { $0.kind == .sheet }) == 240)
    }

    @Test("GTK4: a sheet has the size its content asks for", arguments: [
        (AutomaticPresentationSizing() as any PresentationSizing & Sendable, 560...560), (FormPresentationSizing(), 560...560), (PagePresentationSizing(), 760...760), (FittedPresentationSizing(), 20...150),
    ])
    func sheetSizes(sizing: any PresentationSizing & Sendable, heights: ClosedRange<Int>) throws {
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        defer { reconciler.unmount() }
        reconciler.mount(Text("A").sheet(isPresented: .constant(true)) { VStack { Text("D") }.presentationSizing(sizing) })
        let sheet = try #require(backend.liveWidgets.first { $0.value.kind == .sheet }?.key)
        #expect(heights.contains(backend.livePresentedDialogHeight(of: sheet)))
    }

    @Test("GTK4: headings, labels that stand for what is inside, and rows without separators")
    func accessibilityElementsAndSeparators() throws {
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        defer { reconciler.unmount() }
        reconciler.mount(VStack {
            Text("Title").accessibilityAddTraits(.isHeader)
            HStack { Text("Detail") }.accessibilityElement(children: .ignore).accessibilityLabel("Summary")
            List {
                Text("A")
                Text("B").listRowSeparator(.hidden, edges: .bottom)
                Text("C")
                Text("D").listRowSeparator(.hidden, edges: .top)
            }
        })
        func find(_ text: String, in node: ViewNode?) throws -> WidgetHandle {
            func search(_ node: ViewNode) -> WidgetHandle? {
                if node.lastDescriptor?.properties.text == text { return node.widgetHandle }
                return node.children.lazy.compactMap(search).first
            }
            return try #require(node.flatMap(search))
        }
        let root = reconciler.rootNode
        #expect(backend.liveAccessibility(of: try find("Title", in: root)) == (true, false))
        #expect(backend.liveAccessibility(of: try find("Detail", in: root)) == (false, true))
        let hidden = try ["A", "B", "C"].map { backend.liveRowHidesSeparator(try find($0, in: root)) }
        #expect(hidden == [false, true, true])
    }

    @Test("GTK4 vertical ScrollView top-aligns short full-width content")
    func verticalScrollViewTopAlignsShortChild() {
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }

        var svProps = WidgetProperties()
        svProps.scrollAxes = .vertical
        let sv = backend.createWidget(WidgetDescriptor(kind: .scrollView, properties: svProps))

        var childProps = WidgetProperties()
        childProps.frame = FrameConstraints(maxWidth: .infinity, alignment: .center)
        let child = backend.createWidget(WidgetDescriptor(kind: .vStack, properties: childProps))
        backend.setChildren([child], of: sv)
        // Re-apply properties after attachment to ensure alignment remains top-anchored (GTK_ALIGN_START = 1).
        backend.updateWidget(child, descriptor: WidgetDescriptor(kind: .vStack, properties: childProps))
        #expect(backend.liveWidgetVAlignCode(for: child) == 1)
    }

    @Test("GTK4 transparent sheet wrapper preserves compact Menu alignment and switch Toggle fills width")
    func sheetWrappedMenuStaysCompactAndToggleSwitchFills() {
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }

        var menuProps = WidgetProperties()
        menuProps.title = "Actions"
        let menu = backend.createWidget(WidgetDescriptor(kind: .menu, properties: menuProps))
        let sheet = backend.createWidget(WidgetDescriptor(kind: .sheet))
        backend.setChildren([menu], of: sheet)

        var toggleProps = WidgetProperties()
        toggleProps.title = "Enable Feature"
        toggleProps.isOn = true
        let toggle = backend.createWidget(WidgetDescriptor(kind: .toggle, properties: toggleProps))

        var stackProps = WidgetProperties()
        stackProps.horizontalAlignment = .leading
        let stack = backend.createWidget(WidgetDescriptor(kind: .vStack, properties: stackProps))
        backend.setChildren([sheet, toggle], of: stack)

        // Sheet-wrapped Menu should align leading (1), not stretch full width (0).
        #expect(backend.liveWidgetHAlignCode(for: sheet) == 1)
        // Switch-style Toggle should fill width (0) so its switch sits on the trailing edge.
        #expect(backend.liveWidgetHAlignCode(for: toggle) == 0)
    }

    @Test("GTK4 3-column NavigationSplitView refreshes detail header title when detail subtree swaps")
    func threeColumnSplitViewRefreshesDetailTitle() {
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }

        let sidebar = backend.createWidget(WidgetDescriptor(kind: .vStack))
        let middle = backend.createWidget(WidgetDescriptor(kind: .vStack))
        let detailHost = backend.createWidget(WidgetDescriptor(kind: .group))

        var firstProps = WidgetProperties()
        firstProps.navigationTitle = "First Section"
        let firstView = backend.createWidget(WidgetDescriptor(kind: .vStack, properties: firstProps))
        backend.setChildren([firstView], of: detailHost)

        let split = backend.createWidget(WidgetDescriptor(kind: .navigationSplitView))
        backend.setChildren([sidebar, middle, detailHost], of: split)
        #expect(backend.liveSplitViewContentTitle(for: split) == "First Section")

        var secondProps = WidgetProperties()
        secondProps.navigationTitle = "Second Section"
        let secondView = backend.createWidget(WidgetDescriptor(kind: .vStack, properties: secondProps))
        backend.setChildren([secondView], of: detailHost)
        #expect(backend.liveSplitViewContentTitle(for: split) == "Second Section")

        // When a cached ZStack layer transitions to opacity 0, its stale navigationTitle must be ignored
        // so the visible middle/detail title takes over immediately.
        var midProps = WidgetProperties()
        midProps.navigationTitle = "Fallback List Title"
        backend.updateWidget(middle, descriptor: WidgetDescriptor(kind: .vStack, properties: midProps))
        var hiddenProps = secondProps
        hiddenProps.opacity = 0.0
        backend.updateWidget(secondView, descriptor: WidgetDescriptor(kind: .vStack, properties: hiddenProps))
        #expect(backend.liveSplitViewContentTitle(for: split) == "Fallback List Title")
    }
    #endif

    @Test("Multi-column LazyVGrid narrows child viewportSize so ViewThatFits chooses compact fallback")
    func multiColumnLazyVGridNarrowsViewportForViewThatFits() {
        struct WideCardView: View {
            var body: some View {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 16) {
                    ViewThatFits(in: .horizontal) {
                        Text("Inline Wide").frame(width: 500)
                        Text("Scroll Fallback")
                    }
                    Text("Second Column")
                }
                .frame(width: 680)
            }
        }

        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.setViewportSize(CGSize(width: 1280, height: 800))
        reconciler.mount(WideCardView())
        reconciler.flushIfNeeded()

        let texts = backend.widgets.values.compactMap { $0.descriptor.properties.text }
        #expect(texts.contains("Scroll Fallback"))
        #expect(!texts.contains("Inline Wide"))
    }

    @Test("SemanticSymbol maps lungs and cross.case to dedicated symbolic icons")
    func semanticSymbolMappingsAvoidHelpFallback() {
        #expect(SemanticSymbol.lookup("lungs").freedesktopIconName == "emoji-body-symbolic")
        #expect(SemanticSymbol.lookup("cross.case").freedesktopIconName == "applications-science-symbolic")
    }

    #if os(Linux) && canImport(CGTK4Adwaita)
    @Test("GTK knows the key of every shortcut, and the app's come before the text zoom")
    func shortcutKeys() throws {
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        for key in ["r", "0", ",", "+", "-", "=", "?", "[", "]", "/", "\\", ";", "'", "`", "!", "é", "\u{F700}", "\u{F728}", "\u{F739}", "\u{F70F}"] {
            let accelerator = GTK4StyleRenderer.gtkAccelerator(for: KeyboardShortcutDescriptor(key: key, modifiers: .command))
            let trigger = gtk_shortcut_trigger_parse_string(accelerator)
            #expect(trigger != nil, "\(accelerator)")
            if let trigger { g_object_unref(UnsafeMutableRawPointer(trigger)) }
        }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Button("Fit") {}.keyboardShortcut("0"))
        #expect(!backend.handleWindowZoomKeyPress(keyval: 0x30, state: 0x4) && backend.handleWindowZoomKeyPress(keyval: 0x3d, state: 0x4))
        #expect(abs(backend.textZoomScale - 1.1) < 0.001)
    }
    #endif

    @Test("GTK4 text zoom responds to Ctrl +/-/0 shortcuts, scales explicit font CSS, and updates DynamicTypeSize")
    func textZoomShortcutsAndDynamicTypeSize() {
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }

        #expect(backend.textZoomScale == 1.0)
        #expect(GTK4AdwaitaBackend.textZoomCSS(scale: 1.0).isEmpty)
        #expect(GTK4AdwaitaBackend.textZoomCSS(scale: 1.3) == "window, dialog, popover { font-size: 130%; }")

        var observed: [(Double, DynamicTypeSize)] = []
        backend.onTextZoomChanged = { scale, dt in
            observed.append((scale, dt))
        }

        // Unmodified '=' or Alt+Ctrl+'=' must not trigger zoom.
        #expect(backend.handleWindowZoomKeyPress(keyval: 0x003d, state: 0) == false)
        #expect(backend.handleWindowZoomKeyPress(keyval: 0x003d, state: 0x4 | 0x8) == false)
        #expect(backend.textZoomScale == 1.0)

        // Ctrl+= and Ctrl+KP_Add zoom in; explicit font CSS scales accordingly.
        #expect(backend.handleWindowZoomKeyPress(keyval: 0x003d, state: 0x4) == true)
        #expect(backend.handleWindowZoomKeyPress(keyval: 0xffab, state: 0x4) == true)
        #expect(abs(backend.textZoomScale - 1.2) < 0.001)
        #expect(observed.last?.1 == .xxLarge)

        var fontProps = WidgetProperties()
        fontProps.font = .system(size: 15, weight: .medium)
        let scaledCSS = GTK4StyleRenderer.cssRules(for: fontProps, handle: WidgetHandle(rawValue: 1), kind: .text, textZoomScale: backend.textZoomScale)
        #expect(scaledCSS.contains("font-size: 13.5pt;"))

        // Ctrl+- zooms out; Ctrl+0 resets to 1.0 (.large).
        #expect(backend.handleWindowZoomKeyPress(keyval: 0x002d, state: 0x4) == true)
        #expect(abs(backend.textZoomScale - 1.1) < 0.001)
        #expect(backend.handleWindowZoomKeyPress(keyval: 0x0030, state: 0x4) == true)
        #expect(abs(backend.textZoomScale - 1.0) < 0.001)
        #expect(observed.last?.1 == .large)

        // Clamping at min/max bounds.
        backend.setTextZoomScale(5.0)
        #expect(abs(backend.textZoomScale - GTK4AdwaitaBackend.maxTextZoomScale) < 0.001)
        backend.setTextZoomScale(0.1)
        #expect(abs(backend.textZoomScale - GTK4AdwaitaBackend.minTextZoomScale) < 0.001)

        // Reconciler.setDynamicTypeSize updates environment live without losing state.
        final class SizeProbe { var current: DynamicTypeSize = .large }
        let probe = SizeProbe()
        struct ProbeView: View {
            @Environment(\.dynamicTypeSize) var dynamicTypeSize
            let probe: SizeProbe
            var body: some View {
                let _ = (probe.current = dynamicTypeSize)
                Text("Scaled")
            }
        }
        let reconciler = Reconciler(backend: MockBackend(autoFlush: true))
        reconciler.mount(ProbeView(probe: probe))
        #expect(probe.current == .large)
        reconciler.setDynamicTypeSize(.xxxLarge)
        #expect(probe.current == .xxxLarge)
    }

    @Test("onOpenURL dispatches buffered and live URLs and GTK4AppHost filters URI arguments")
    @MainActor
    func onOpenURLAndGTK4URIArgumentFiltering() {
        TepPlatformIncomingURLCenter.shared.reset()
        defer { TepPlatformIncomingURLCenter.shared.reset() }

        let filtered = GTK4AppHost.filterOpenURIArguments([
            "/usr/bin/demo-app",
            "--skip-intro",
            "myapp://auth/callback?code=123",
            "com.example.oauth.client:/oauth2redirect?code=456",
            "plain-positional",
            "https://example.com/item"
        ])
        #expect(filtered == [
            "/usr/bin/demo-app",
            "myapp://auth/callback?code=123",
            "com.example.oauth.client:/oauth2redirect?code=456",
            "https://example.com/item"
        ])

        final class URLCollector { var received: [String] = [] }
        let collector = URLCollector()
        struct URLReceiverView: View {
            let collector: URLCollector
            var body: some View {
                Text("Receiver")
                    .onOpenURL { url in
                        collector.received.append(url.absoluteString)
                    }
            }
        }

        // URL delivered before mount is buffered and drained once mounted.
        TepPlatformIncomingURLCenter.shared.deliver(URL(string: "myapp://launch/first")!)
        #expect(collector.received.isEmpty)

        let reconciler = Reconciler(backend: MockBackend(autoFlush: true))
        reconciler.mount(URLReceiverView(collector: collector))
        #expect(collector.received == ["myapp://launch/first"])

        // Live URL delivered while mounted arrives immediately.
        TepPlatformIncomingURLCenter.shared.deliver(URL(string: "myapp://auth/done#token=ok")!)
        #expect(collector.received == ["myapp://launch/first", "myapp://auth/done#token=ok"])

        // After unmount, handler is removed and no longer receives URLs.
        reconciler.unmount()
        TepPlatformIncomingURLCenter.shared.deliver(URL(string: "myapp://after/unmount")!)
        #expect(collector.received == ["myapp://launch/first", "myapp://auth/done#token=ok"])
    }

    #if os(Linux) && canImport(CGTK4Adwaita)
    @Test("Part of an app can go from right to left, and back")
    @MainActor
    func liveGTK4LayoutDirection() throws {
        struct Probe: View {
            @State private var turned = true
            var body: some View {
                HStack { Text("first"); Text("second") }.environment(\.layoutDirection, turned ? .rightToLeft : .leftToRight)
                HStack { Text("third"); Text("fourth") }
                Text("Chapter").accessibilityHeading(.h3)
                Button("Turn") { turned.toggle() }
            }
        }
        let session = GTK4HarnessSession(title: "DirectionProbe", width: 400, height: 300)
        defer { session.close() }
        guard session.backend.isLiveDisplayActive else { return }
        session.mountAndPresent(VStack { Probe() })
        session.pump(ticks: 10)
        func handle(_ matches: (WidgetDescriptor) -> Bool) throws -> WidgetHandle {
            try #require(session.backend.liveWidgets.first { matches($0.value) }?.key)
        }
        func left(_ text: String) throws -> Double {
            try #require(session.bounds(of: handle { $0.properties.text == text })).origin.x
        }
        #expect(try left("second") < left("first") && left("third") < left("fourth"))
        #expect(try session.backend.liveAccessibility(of: handle { $0.properties.text == "Chapter" }).isHeading)
        session.backend.emitNativeClick(for: try handle { $0.kind == .button })
        session.pump(ticks: 10)
        #expect(try left("first") < left("second"))
    }
    #endif

    @Test("Path.fill emits vector Canvas, Shape.fill preserves LinearGradient, textCase/tracking apply, image shadow uses drop-shadow, and window bridge toggles titlebar")
    @MainActor
    func splashAndMenuParityPrimitives() {
        // 1. Path.fill emits .canvas with vector commands, RoundedRectangle.fill(LinearGradient) keeps gradientStops.
        let mock = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: mock)

        struct VectorAndTypographyView: View {
            var body: some View {
                ZStack {
                    Path { p in
                        p.move(to: CGPoint(x: 0, y: 100))
                        p.addLine(to: CGPoint(x: 50, y: 20))
                        p.addLine(to: CGPoint(x: 100, y: 100))
                        p.closeSubpath()
                    }
                    .fill(Color(red: 0.1, green: 0.2, blue: 0.4).opacity(0.8))

                    RoundedRectangle(cornerRadius: 24)
                        .fill(LinearGradient(
                            colors: [Color.blue, Color.purple],
                            startPoint: .top,
                            endPoint: .bottom
                        ))
                        .frame(width: 140, height: 140)

                    Text("Native Analysis")
                        .tracking(1.5)
                        .textCase(.uppercase)
                }
            }
        }

        reconciler.mount(VectorAndTypographyView())
        let allWidgets = mock.widgets.values.map(\.descriptor)
        let canvasWidget = allWidgets.first { $0.kind == .canvas }
        #expect(canvasWidget != nil)
        #expect((canvasWidget?.properties.canvasCommands?.count ?? 0) == 1)

        let shapeWidget = allWidgets.first { $0.kind == .shape }
        #expect(shapeWidget != nil)
        #expect(shapeWidget?.properties.gradientStops?.count == 2)
        #expect(shapeWidget?.properties.gradientStart == UnitPoint.top)
        #expect(shapeWidget?.properties.gradientEnd == UnitPoint.bottom)

        let textWidget = allWidgets.first { $0.kind == .text }
        #expect(textWidget?.properties.text == "NATIVE ANALYSIS")
        #expect(textWidget?.properties.tracking == 1.5)

        // 2. GTK4StyleRenderer emits filter: drop-shadow for image shadows; text tracking uses Pango attributes.
        let textCSS = GTK4StyleRenderer.cssRules(
            for: textWidget!.properties,
            handle: WidgetHandle(rawValue: 901),
            kind: .text
        )
        #expect(!textCSS.contains("letter-spacing:"))

        var imgProps = WidgetProperties()
        imgProps.shadowColor = Color(red: 0.8, green: 0.4, blue: 0.7).opacity(0.25).value
        imgProps.shadowRadius = 12
        imgProps.shadowX = 0
        imgProps.shadowY = 0
        let imgCSS = GTK4StyleRenderer.cssRules(
            for: imgProps,
            handle: WidgetHandle(rawValue: 902),
            kind: .image
        )
        #expect(imgCSS.contains("filter: drop-shadow("))
        #expect(!imgCSS.contains("box-shadow:"))

        // 3. TepPlatformWindowBridge.isTitleBarHidden notifies observers on change.
        TepPlatformWindowBridge.shared.reset()
        defer { TepPlatformWindowBridge.shared.reset() }
        var observed: [Bool] = []
        TepPlatformWindowBridge.shared.onTitleBarHiddenChanged = { observed.append($0) }
        TepPlatformWindowBridge.shared.isTitleBarHidden = true
        TepPlatformWindowBridge.shared.isTitleBarHidden = true
        TepPlatformWindowBridge.shared.isTitleBarHidden = false
        #expect(observed == [true, false])

        #if os(Linux)
        // 4. Live GTK4 harness verifies bounded GtkPicture VStack spacing (no Spacer starvation),
        // single-line tracked labels, and menu popover click dismissal.
        let tinyPNG = Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==")!
        let session = GTK4HarnessSession(title: "SplashLayoutProbe", width: 1280, height: 800)
        guard session.backend.isLiveDisplayActive else { return }
        defer { session.close() }
        var clicked = false
        let mounted = session.mountAndPresent(
            ZStack {
                LinearGradient(colors: [.blue, .purple], startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea()
                VStack(spacing: 0) {
                    Spacer()
                    VStack(spacing: 22) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 31)
                                .fill(LinearGradient(colors: [.blue, .purple], startPoint: .top, endPoint: .bottom))
                            Image(data: tinyPNG)
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(width: 140, height: 140)
                                .scaleEffect(0.62)
                        }
                        .frame(width: 140, height: 140)
                        .clipShape(RoundedRectangle(cornerRadius: 31))
                        .shadow(color: .purple.opacity(0.4), radius: 28, y: 4)

                        VStack(spacing: 8) {
                            Text("BrandName")
                                .font(.system(size: 44, weight: .bold))
                                .foregroundStyle(.white)
                            Text("Native desktop analysis")
                                .font(.system(size: 14, weight: .medium))
                                .tracking(1.5)
                                .textCase(.uppercase)
                                .foregroundStyle(.white.opacity(0.55))
                        }
                    }
                    Spacer()
                    VStack(spacing: 12) {
                        Image(data: tinyPNG)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(height: 56)
                            .shadow(color: .pink.opacity(0.25), radius: 12, y: 0)

                        VStack(spacing: 4) {
                            HStack(spacing: 6) {
                                RoundedRectangle(cornerRadius: 2).fill(.white).frame(width: 20, height: 1)
                                Text("DEVELOPED BY")
                                    .font(.system(size: 9, weight: .semibold))
                                    .tracking(2.0)
                                RoundedRectangle(cornerRadius: 2).fill(.white).frame(width: 20, height: 1)
                            }
                            Text("Studio Name")
                            Menu("More") {
                                Button("Settings") { clicked = true }
                            }
                        }
                    }
                    .padding(.bottom, 48)
                }
                .ignoresSafeArea(edges: .vertical)
            }
        )
        #expect(mounted == true)
        session.pump(ticks: 10)
        let root = session.backend.currentRoot!

        // Bounded GtkPictures inside VStacks keep exact spacing instead of expanding to starve Spacers.
        let brandHandle = findFirstWidget(in: session.backend, root: root) {
            session.backend.descriptor(for: $0)?.kind == .text &&
                session.backend.descriptor(for: $0)?.properties.text == "BrandName"
        }
        let iconTileHandle = findFirstWidget(in: session.backend, root: root) {
            // The group around the stack has the frame.
            session.backend.descriptor(for: $0)?.kind == .group &&
                session.backend.descriptor(for: $0)?.properties.frame?.width == 140
        }
        let footerLogoHandle = findFirstWidget(in: session.backend, root: root) {
            session.backend.descriptor(for: $0)?.kind == .image &&
                session.backend.descriptor(for: $0)?.properties.frame?.height == 56
        }
        let devByHandle = findFirstWidget(in: session.backend, root: root) {
            session.backend.descriptor(for: $0)?.kind == .text &&
                session.backend.descriptor(for: $0)?.properties.text == "DEVELOPED BY"
        }
        let taglineHandle = findFirstWidget(in: session.backend, root: root) {
            session.backend.descriptor(for: $0)?.kind == .text &&
                session.backend.descriptor(for: $0)?.properties.text == "NATIVE DESKTOP ANALYSIS"
        }
        #expect(brandHandle != nil && iconTileHandle != nil && footerLogoHandle != nil && devByHandle != nil && taglineHandle != nil)

        if let iconB = session.bounds(of: iconTileHandle!),
           let brandB = session.bounds(of: brandHandle!) {
            let gap = brandB.origin.y - (iconB.origin.y + iconB.size.height)
            #expect(abs(gap - 22.0) < 4.0)
        }
        if let logoB = session.bounds(of: footerLogoHandle!),
           let devB = session.bounds(of: devByHandle!) {
            let gap = devB.origin.y - (logoB.origin.y + logoB.size.height)
            #expect(abs(gap - 12.0) < 4.0)
            #expect(devB.size.height < 22.0)
        }
        if let tagB = session.bounds(of: taglineHandle!) {
            #expect(tagB.size.height < 28.0)
        }

        let settingsBtn = findFirstWidget(in: session.backend, root: root) {
            session.backend.descriptor(for: $0)?.kind == .button &&
                session.backend.descriptor(for: $0)?.properties.title == "Settings"
        }
        #expect(settingsBtn != nil)
        session.backend.emitNativeClick(for: settingsBtn!)
        #expect(clicked == true)
        #endif
    }

    @Test("GTK4: bundled icon search path registration discovers hicolor symbolic SVGs")
    func bundledIconSearchPathDiscoversSymbolicSVG() throws {
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }

        let tempRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("tepui-icon-search-test-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tempRoot) }

        let iconDir = tempRoot.appendingPathComponent("hicolor/symbolic/apps")
        try FileManager.default.createDirectory(at: iconDir, withIntermediateDirectories: true)

        let indexTheme = """
        [Icon Theme]
        Name=Hicolor
        Directories=symbolic/apps

        [symbolic/apps]
        Size=16
        MinSize=8
        MaxSize=512
        Type=Scalable
        """
        try indexTheme.write(
            to: tempRoot.appendingPathComponent("hicolor/index.theme"),
            atomically: true,
            encoding: .utf8
        )

        let customName = "tepui-test-bundled-\(UUID().uuidString.lowercased())-symbolic"
        let svg = """
        <svg xmlns="http://www.w3.org/2000/svg" width="16" height="16" viewBox="0 0 16 16">
          <rect x="2" y="2" width="12" height="12" fill="#2e3436"/>
        </svg>
        """
        try svg.write(
            to: iconDir.appendingPathComponent("\(customName).svg"),
            atomically: true,
            encoding: .utf8
        )

        #expect(!GTK4AdwaitaBackend.hasThemeIcon(customName))
        GTK4AdwaitaBackend.registerBundledIconSearchPaths(additionalPaths: [tempRoot.path])
        #expect(GTK4AdwaitaBackend.hasThemeIcon(customName))
    }

    @Test("GTK4: every SemanticSymbol Freedesktop icon resolves without falling through to image-missing")
    func allSemanticSymbolsHaveValidFallbackChains() {
        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }

        for (sfName, entry) in SemanticSymbol.table {
            let resolved = GTK4AdwaitaBackend.freedesktopIconName(for: sfName)
            #expect(!resolved.isEmpty, "empty icon for \(sfName)")
            if entry.freedesktopIconName != "image-missing-symbolic" {
                #expect(resolved != "image-missing-symbolic", "image-missing for \(sfName)")
            }
            if entry.freedesktopIconName != "dialog-information-symbolic"
                && entry.freedesktopIconName != "help-about-symbolic"
                && entry.freedesktopIconName != "image-missing-symbolic" {
                #expect(
                    resolved != "dialog-information-symbolic",
                    "unexpected info fallback for \(sfName) (raw=\(entry.freedesktopIconName))"
                )
            }
        }
    }

    #if canImport(CGTK4Adwaita)
    @Test("GTK4: fixed-width card buttons wrap descendant Text instead of overflowing their frame")
    func fixedWidthCardButtonsWrapDescendantText() async throws {
        final class Model: ObservableObject {
            @Published var cardWidth: CGFloat = 150
        }
        struct CardRow: View {
            @ObservedObject var model: Model
            let titles = [
                ("Primary Summary", "Long descriptive subtitle that must wrap inside the card"),
                ("Comparison View", "Another multi-word caption for horizontal fit"),
                ("Reference Index", "Catalog browse, search, and compare tools"),
            ]
            var body: some View {
                HStack(alignment: .top, spacing: 12) {
                    ForEach(Array(titles.enumerated()), id: \.offset) { item in
                        Button {} label: {
                            VStack(spacing: 6) {
                                Image(systemName: "star")
                                    .font(.title2)
                                ZStack(alignment: .top) {
                                    Text("\n").font(.headline).lineLimit(2, reservesSpace: true).hidden()
                                    Text(item.element.0).font(.headline)
                                }
                                ZStack(alignment: .top) {
                                    Text("\n").font(.caption).lineLimit(2, reservesSpace: true).hidden()
                                    Text(item.element.1).font(.caption)
                                }
                            }
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity, alignment: .top)
                            .padding(.vertical, 12)
                            .padding(.horizontal, 10)
                            .background(Color.accentColor.opacity(0.08))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.accentColor.opacity(0.3), lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                        .frame(width: model.cardWidth)
                    }
                }
            }
        }

        let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
        guard backend.isLiveDisplayActive else { return }
        let model = Model()
        let reconciler = Reconciler(backend: backend)
        defer { reconciler.unmount() }
        reconciler.mount(CardRow(model: model))

        func findButtons(_ node: ViewNode?) -> [WidgetHandle] {
            guard let node else { return [] }
            var out: [WidgetHandle] = []
            if node.lastDescriptor?.kind == .button, let handle = node.widgetHandle { out.append(handle) }
            for c in node.children { out.append(contentsOf: findButtons(c)) }
            return out
        }

        @MainActor func settle() async {
            for _ in 0..<8 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(16))
            }
        }

        await backend.withLiveTestWindow(width: 900, height: 400) {
            await settle()
            let buttons = findButtons(reconciler.rootNode)
            #expect(buttons.count == 3)
            for btn in buttons {
                let w = backend.liveSize(of: btn).width
                #expect(abs(w - 150) <= 2, "expected card width ~150, got \(w)")
            }
            // Dynamically narrow and widen the card frame and confirm wrapping tracks it.
            model.cardWidth = 130
            await settle()
            for btn in findButtons(reconciler.rootNode) {
                let w = backend.liveSize(of: btn).width
                #expect(abs(w - 130) <= 2, "expected resized card width ~130, got \(w)")
            }
            model.cardWidth = 220
            await settle()
            for btn in findButtons(reconciler.rootNode) {
                let w = backend.liveSize(of: btn).width
                #expect(abs(w - 220) <= 2, "expected widened card width ~220, got \(w)")
            }
        }
    }

    @Test("Lines end as their style says")
    func lineEnds() async {
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        func line(_ cap: LineCap) -> some View {
            Path { $0.move(to: CGPoint(x: 20, y: 10)); $0.addLine(to: CGPoint(x: 40, y: 10)) }
                .stroke(TepCore.Color(red: 1, green: 0, blue: 0), style: TepCore.StrokeStyle(lineWidth: 12, lineCap: cap))
                .frame(width: 60, height: 20).accessibilityIdentifier(cap.rawValue)
        }
        reconciler.mount(VStack { line(.butt); line(.round); line(.square) })
        await backend.withLiveTestWindow(width: 200, height: 200) {
            for _ in 0..<15 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
            }
            /// Beside the end in the middle, and near the line's edge.
            @MainActor func beyond(_ name: String) -> [Bool] {
                let line = backend.liveWidgets.first { $0.value.properties.accessibilityIdentifier == name }?.key
                return [0.5, 0.25].map { y in line.flatMap { backend.liveColor(of: $0, x: 16.0 / 60, y: y) } == 0xFF0000 }
            }
            #expect(beyond("butt") == [false, false])
            #expect(beyond("round") == [true, false])
            #expect(beyond("square") == [true, true])
        }
    }

    @Test("A field that is disabled or taken out loses the focus for good, and no other gets it")
    func disabledFocus() async throws {
        final class Seen { var states: [Bool] = [] }
        struct Page: View {
            let seen: Seen
            @FocusState private var hasFocus: Bool
            @State private var isLocked = false
            @State private var isGone = false
            var body: some View {
                VStack {
                    TextField("other", text: .constant(""))
                    if !isGone { TextField("held", text: .constant("")).focused($hasFocus).disabled(isLocked) }
                    TextField("last", text: .constant(""))
                    Button("Lock") { isLocked.toggle() }
                    Button("Remove") { isGone.toggle() }
                }.onChange(of: hasFocus) { seen.states.append(hasFocus) }
            }
        }
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let seen = Seen(), reconciler = Reconciler(backend: backend)
        reconciler.mount(Page(seen: seen))
        func widget(_ name: String) -> WidgetHandle? {
            backend.liveWidgets.first { $0.value.properties.placeholder == name || $0.value.properties.title == name }?.key
        }
        func focused() -> [String] { ["other", "held", "last"].filter { widget($0).map(backend.liveHasFocus) ?? false } }
        @MainActor func settle() async {
            for _ in 0..<12 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                try? await Task.sleep(for: .milliseconds(17))
            }
        }
        await backend.withLiveTestWindow(width: 300, height: 300) {
            await settle()
            for _ in 0..<2 {
                seen.states = []
                widget("held").map(backend.focusLive)
                await settle()
                #expect(focused() == ["held"] && seen.states == [true], "\(focused()) \(seen.states)")
                widget("Lock").map(backend.emitNativeClick)
                await settle()
                #expect(focused() == [] && seen.states == [true, false], "disabled: \(focused()) \(seen.states)")
                widget("Lock").map(backend.emitNativeClick)
                await settle()
                #expect(focused() == [] && seen.states == [true, false], "enabled again: \(focused()) \(seen.states)")
            }
            seen.states = []
            widget("held").map(backend.focusLive)
            await settle()
            widget("Remove").map(backend.emitNativeClick)
            await settle()
            #expect(focused() == [] && seen.states == [true, false], "gone: \(focused()) \(seen.states)")
        }
        reconciler.unmount()
    }

    @Test("The buttons of a menu and of swipe actions are made when they show, and act")
    func filledWhenOpened() async throws {
        struct Rows: View {
            @State private var action = "none"
            var body: some View {
                VStack {
                    Text(verbatim: "did \(action)")
                    Text(verbatim: "row")
                        .swipeActions { Button("Toss") { action = "toss" } }
                        .contextMenu { Button("Copy") { action = "copy" }; Button("Paste") { action = "paste" } }
                }
            }
        }
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Rows())
        func button(_ title: String) -> WidgetHandle? { backend.liveWidgets.first { $0.value.kind == .button && $0.value.properties.title == title }?.key }
        func did(_ action: String) -> Bool { backend.liveWidgets.contains { $0.value.properties.text == "did \(action)" } }
        @MainActor func settle() async {
            for _ in 0..<15 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                try? await Task.sleep(for: .milliseconds(17))
            }
        }
        #expect(button("Copy") == nil && button("Toss") == nil)
        let menu = try #require(backend.liveWidgets.first { $0.value.kind == .contextMenu }?.key)
        let swipe = try #require(backend.liveWidgets.first { $0.value.kind == .swipeActions }?.key)
        await backend.withLiveTestWindow(width: 300, height: 200) {
            await settle()
            for _ in 0..<2 { // the second time it is there already
                backend.emitNativeContextMenuOpen(for: menu)
                #expect(backend.livePopoverIsVisible(for: menu) == true && backend.livePopoverHasChild(for: menu) == true)
                await settle()
                if let copy = button("Copy") { backend.emitNativeClick(for: copy) }
                await settle()
                #expect(did("copy") && button("Paste") != nil)
                #expect(backend.livePopoverIsVisible(for: menu) == false)
            }
            backend.emitNativePointerEnter(for: swipe)
            await settle()
            let toss = button("Toss")
            #expect(toss.map { backend.isMappedLive($0) } == true, "the actions don't show")
            if let toss { backend.emitNativeClick(for: toss) }
            await settle()
            #expect(did("toss"))
        }
        reconciler.unmount()
    }

    @Test("A row with a selection menu opens it, is selected by its place, and acts on a double click")
    func selectionMenu() async throws {
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        final class Seen { var selection: Set<String> = []; var opened: [Set<String>] = [] }
        let seen = Seen()
        reconciler.mount(
            List(selection: Binding(get: { seen.selection }, set: { seen.selection = $0 })) { ForEach(["a", "b"], id: \.self) { Text($0) } }
                .contextMenu(forSelectionType: String.self) { _ in Button("Delete") {} } primaryAction: { seen.opened.append($0) })
        let row = try #require(backend.liveWidgets.filter { $0.value.kind == .contextMenu }.map(\.key).max { $0.rawValue < $1.rawValue })
        await backend.withLiveTestWindow(width: 300, height: 200) {
            for _ in 0..<15 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                try? await Task.sleep(for: .milliseconds(17))
            }
            backend.emitNativeTapGesture(for: row, press: 1, at: CGPoint(x: 5, y: 5))
            #expect(seen.opened.isEmpty)
            backend.emitNativeTapGesture(for: row, press: 2, at: CGPoint(x: 5, y: 5))
            #expect(seen.opened == [["b"]])
            backend.emitNativeContextMenuOpen(for: row)
            #expect(backend.livePopoverIsVisible(for: row) == true)
        }
    }

    @Observable final class Apart { var spacing = -10.0 }

    private struct Overlapping: View {
        let model: Apart

        var body: some View {
            VStack {
                HStack(spacing: model.spacing) { parts }.accessibilityIdentifier("row")
                VStack(spacing: model.spacing) { parts }.accessibilityIdentifier("column")
            }
        }

        @ViewBuilder private var parts: some View {
            Color(red: 1, green: 0, blue: 0).frame(width: 30, height: 30)
            Color(red: 0, green: 0, blue: 1).frame(width: 30, height: 30)
        }
    }

    @Test("A text has images and symbols between its words, in their colors")
    func imagesInText() async throws {
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".ppm")
        defer { try? FileManager.default.removeItem(at: file) }
        try "P3 40 20 255 \(String(repeating: "255 0 0 ", count: 800))".write(to: file, atomically: true, encoding: .utf8)
        let image = TepCore.Image(filePath: file.path), symbol = TepCore.Image(systemName: "stop.fill")
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(VStack {
            Text("\(image)\(image)").accessibilityIdentifier("images")
            Text(symbol).font(.system(size: 40)).foregroundColor(Color(red: 0, green: 0, blue: 1)).accessibilityIdentifier("symbol")
            Text("\(image) word").accessibilityIdentifier("both")
            Text(verbatim: " word").accessibilityIdentifier("word")
        })
        await backend.withLiveTestWindow(width: 300, height: 300) {
            for _ in 0..<15 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
            }
            @MainActor func handle(_ name: String) -> WidgetHandle? {
                backend.liveWidgets.first { $0.value.properties.accessibilityIdentifier == name }?.key
            }
            guard let images = handle("images"), let symbol = handle("symbol"), let both = handle("both"), let word = handle("word") else {
                Issue.record("a text is missing")
                return
            }
            #expect(backend.liveSize(of: images).width == 80)
            #expect(backend.liveColor(of: images, x: 0.1, y: 0.5) == 0xFF0000 && backend.liveColor(of: images, x: 0.9, y: 0.5) == 0xFF0000)
            #expect(backend.liveColor(of: symbol, x: 0.5, y: 0.6) == 0x0000FF)
            #expect(backend.liveSize(of: both).width - backend.liveSize(of: word).width == 40)
        }
    }

    @Test("A canvas stretches images into a rectangle, centers them at a point, and keeps the moves of a copy apart")
    func canvasImages() async throws {
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let halves = folder.appendingPathComponent("halves.ppm"), square = folder.appendingPathComponent("square.ppm")
        let red = "255 0 0 ", blue = "0 0 255 "
        try "P3 40 10 255 \(String(repeating: String(repeating: red, count: 20) + String(repeating: blue, count: 20), count: 10))".write(to: halves, atomically: true, encoding: .utf8)
        try "P3 40 40 255 \(String(repeating: red, count: 1600))".write(to: square, atomically: true, encoding: .utf8)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(VStack {
            Canvas { context, _ in
                context.draw(TepCore.Image(filePath: halves.path), in: CGRect(x: 0, y: 0, width: 100, height: 60))
            }.frame(width: 100, height: 60).accessibilityIdentifier("stretched")
            Canvas { context, _ in
                var copy = context
                copy.translateBy(x: 1000, y: 0)
                copy.draw(TepCore.Image(filePath: square.path), at: .zero)
                context.draw(TepCore.Image(filePath: square.path), at: CGPoint(x: 50, y: 30))
            }.frame(width: 100, height: 60).accessibilityIdentifier("centered")
        })
        await backend.withLiveTestWindow(width: 200, height: 200) {
            for _ in 0..<15 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
            }
            @MainActor func color(_ name: String, _ x: Double, _ y: Double) -> Int? {
                backend.liveWidgets.first { $0.value.properties.accessibilityIdentifier == name }.flatMap { backend.liveColor(of: $0.key, x: x, y: y) }
            }
            #expect([0.1, 0.9].map { color("stretched", 0.2, $0) } == [0xFF0000, 0xFF0000])
            #expect([0.1, 0.9].map { color("stretched", 0.8, $0) } == [0x0000FF, 0x0000FF])
            #expect(color("centered", 0.35, 0.25) == 0xFF0000 && color("centered", 0.65, 0.75) == 0xFF0000)
            #expect(color("centered", 0.25, 0.5) != 0xFF0000 && color("centered", 0.75, 0.5) != 0xFF0000)
        }
    }

    @Test("A gradient colors a text and a symbol, and only them")
    func gradientForegrounds() async throws {
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        func fade(_ start: UnitPoint, _ end: UnitPoint) -> LinearGradient { LinearGradient(colors: [.red, .blue], startPoint: start, endPoint: end) }
        reconciler.mount(VStack(spacing: 0) {
            Text("██████").foregroundStyle(fade(.leading, .trailing)).accessibilityIdentifier("text")
            // The gradient is as wide as the text, and not as its frame.
            Text("███").foregroundStyle(fade(.leading, .trailing)).frame(width: 200).accessibilityIdentifier("framed")
            Text("██████").foregroundStyle(EllipticalGradient(colors: [.red, .blue])).accessibilityIdentifier("ellipse")
            Text("██████").foregroundStyle(AngularGradient(colors: [.red, .blue], center: .center)).accessibilityIdentifier("sweep")
            Image(systemName: "stop.fill").font(.system(size: 40)).foregroundStyle(fade(.top, .bottom)).accessibilityIdentifier("symbol")
            Text("██").foregroundColor(.green).accessibilityIdentifier("plain")
        }.font(.system(size: 30)))
        await backend.withLiveTestWindow(width: 240, height: 360) {
            for _ in 0..<15 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
            }
            /// How red and how blue, from 0 to 9.
            @MainActor func color(_ name: String, _ x: Double, _ y: Double = 0.5) -> String {
                backend.liveWidgets.first { $0.value.properties.accessibilityIdentifier == name }.flatMap { backend.liveColor(of: $0.key, x: x, y: y) }
                    .map { $0 >> 16 > 2 * ($0 & 0xFF) ? "red" : $0 & 0xFF > 2 * ($0 >> 16) ? "blue" : "\(String($0, radix: 16))" } ?? "none"
            }
            #expect([color("text", 0.05), color("text", 0.95)] == ["red", "blue"])
            let framed = stride(from: 0.02, to: 1, by: 0.04).map { color("framed", $0) }
            #expect(framed.first == framed.last && framed.first != "red" && framed.contains("red") && framed.contains("blue"), "\(framed)")
            #expect([color("ellipse", 0.5), color("ellipse", 0.03), color("ellipse", 0.97)] == ["red", "blue", "blue"])
            #expect([color("sweep", 0.9, 0.55), color("sweep", 0.9, 0.45)] == ["red", "blue"])
            let symbol = stride(from: 0.05, to: 1, by: 0.05).map { color("symbol", 0.5, $0) }
            #expect((symbol.firstIndex(of: "red") ?? 99) < (symbol.lastIndex(of: "blue") ?? -1), "\(symbol)")
        }
    }

    @Test("The caps of an image keep their size, and tiles repeat from the corner")
    func resizedImages() async throws {
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        // Green says the column, red the row.
        func pixels(_ scale: Int) -> Data {
            var data = Data()
            for y in 0..<12 * scale { for x in 0..<12 * scale { data.append(contentsOf: [UInt8(20 * (y / scale)), UInt8(20 * (x / scale)), 0, 255]) } }
            return data
        }
        let image = Image(decorativeRGBA: pixels(1), width: 12, height: 12).interpolation(.none)
        let sharp = Image(decorativeRGBA: pixels(2), width: 24, height: 24, scale: 2).interpolation(.none)
        let caps = EdgeInsets(top: 2, leading: 3, bottom: 4, trailing: 5)
        reconciler.mount(VStack(spacing: 0) {
            image.resizable(resizingMode: .tile).frame(width: 30, height: 20).accessibilityIdentifier("tile")
            image.resizable(capInsets: caps).frame(width: 30, height: 20).accessibilityIdentifier("caps")
            sharp.resizable(capInsets: caps, resizingMode: .tile).frame(width: 30, height: 20).accessibilityIdentifier("both")
            Rectangle().fill(ImagePaint(image: image, sourceRect: CGRect(x: 0.25, y: 0.5, width: 0.5, height: 0.5)))
                .frame(width: 30, height: 20).accessibilityIdentifier("part")
            Rectangle().fill(ImagePaint(image: image, scale: 2)).frame(width: 30, height: 20).accessibilityIdentifier("large")
        })
        await backend.withLiveTestWindow(width: 100, height: 140) {
            for _ in 0..<15 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
            }
            /// The column of the image that is in each column of the view, and the same of rows.
            @MainActor func parts(_ name: String) -> [[Int]] {
                guard let handle = backend.liveWidgets.first(where: { $0.value.properties.accessibilityIdentifier == name })?.key else { return [] }
                @MainActor func part(_ x: Double, _ y: Double, _ shift: Int) -> Int {
                    backend.liveColor(of: handle, x: x, y: y).map { (($0 >> shift & 0xFF) + 10) / 20 } ?? -1
                }
                let across = (0..<30).map { part((Double($0) + 0.5) / 30, 0.51, 8) }
                return [across, (0..<20).map { part(0.51, (Double($0) + 0.5) / 20, 16) }]
            }
            // All of these are what SwiftUI draws on macOS 27.
            func expected(_ across: (Int) -> Int, _ down: (Int) -> Int) -> [[Int]] { [(0..<30).map(across), (0..<20).map(down)] }
            #expect(parts("tile") == expected({ $0 % 12 }, { $0 % 12 }))
            // Of these, one pixel's middle is just between two of the image.
            let stretched = [0, 1, 2, 3, 3, 3, 3, 3, 4, 4, 4, 4, 4, 4, 5, 5, 5, 5, 5, 6, 6, 6, 6, 6, 6, 7, 8, 9, 10, 11]
            let caps = parts("caps")
            #expect(zip(caps.first ?? [], stretched).filter { $0 != $1 }.count <= 3, "\(caps)")
            #expect(caps.last == [0, 1, 2, 2, 3, 3, 3, 4, 4, 5, 5, 6, 6, 6, 7, 7, 8, 9, 10, 11])
            #expect(parts("both") == expected(
                { $0 < 3 ? $0 : $0 < 25 ? 3 + ($0 - 3) % 4 : $0 - 18 }, { $0 < 2 ? $0 : $0 < 16 ? 2 + ($0 - 2) % 6 : $0 - 8 }
            ))
            #expect(parts("part") == expected({ 3 + ($0 + 3) % 6 }, { 6 + $0 % 6 }))
            #expect(parts("large") == expected({ $0 / 2 % 12 }, { $0 / 2 }))
        }
    }

    @Test("An asset has its size in points and its file for the appearance, and a template the foreground color")
    func assetImages() async throws {
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend), assets = AssetImageTests.Assets()
        try assets.picture("Assets.xcassets/logo.imageset/light.png", 60, [255, 0, 0, 255])
        try assets.picture("Assets.xcassets/logo.imageset/dark.png", 60, [0, 0, 255, 255])
        try assets.set("logo", [
            ["idiom": "universal", "scale": "3x", "filename": "light.png"],
            ["idiom": "universal", "scale": "3x", "filename": "dark.png", "appearances": [["appearance": "luminosity", "value": "dark"]]],
        ])
        let logo = Image("logo", bundle: assets.bundle)
        reconciler.mount(VStack(spacing: 0) {
            logo.accessibilityIdentifier("logo")
            logo.environment(\.colorScheme, .dark).accessibilityIdentifier("dark")
            logo.renderingMode(.template).foregroundStyle(Color(red: 0, green: 1, blue: 0)).accessibilityIdentifier("template")
            logo.renderingMode(.template).resizable().frame(width: 40, height: 30).foregroundStyle(Color(red: 0, green: 1, blue: 0))
                .accessibilityIdentifier("large")
        })
        await backend.withLiveTestWindow(width: 200, height: 200) {
            for _ in 0..<15 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
            }
            for (name, width, height, color) in [
                ("logo", 20.0, 20.0, 0xFF0000), ("dark", 20, 20, 0x0000FF), ("template", 20, 20, 0x00FF00), ("large", 40, 30, 0x00FF00),
            ] {
                guard let handle = backend.liveWidgets.first(where: { $0.value.properties.accessibilityIdentifier == name })?.key else {
                    Issue.record("no \(name)")
                    continue
                }
                let size = backend.liveSize(of: handle)
                #expect(size == CGSize(width: width, height: height), "\(name): \(size)")
                #expect(backend.liveColor(of: handle, x: 0.5, y: 0.5) == color, "\(name)")
            }
        }
    }

    @Test("A mesh gradient follows its points, also as the fill of a shape")
    func meshGradients() async throws {
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        let red = Color(red: 1, green: 0, blue: 0), blue = Color(red: 0, green: 0, blue: 1)
        func mesh(_ middle: Float) -> MeshGradient {
            MeshGradient(width: 3, height: 2, points: [[0, 0], [middle, 0], [1, 0], [0, 1], [middle, 1], [1, 1]], colors: [red, blue, red, red, blue, red])
        }
        reconciler.mount(VStack(spacing: 0) {
            mesh(0.2).frame(width: 100, height: 60).accessibilityIdentifier("left")
            mesh(0.8).frame(width: 100, height: 60).accessibilityIdentifier("right")
            Circle().fill(mesh(0.5)).frame(width: 100, height: 100).accessibilityIdentifier("circle")
        })
        await backend.withLiveTestWindow(width: 100, height: 220) {
            for _ in 0..<15 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
            }
            /// How blue, in percent.
            @MainActor func blue(_ name: String, _ x: Double, _ y: Double = 0.5) -> Int? {
                backend.liveWidgets.first { $0.value.properties.accessibilityIdentifier == name }.flatMap { backend.liveColor(of: $0.key, x: x, y: y) }
                    .map { ($0 & 0xFF) * 100 / 255 }
            }
            func isNear(_ value: Int?, _ expected: Int) -> Bool { value.map { abs($0 - expected) < 6 } ?? false }
            // What SwiftUI has at each tenth: 53, 100, 96, 84, 68, 50, 32, 16, 4.
            let left = stride(from: 0.105, to: 1, by: 0.2).map { blue("left", $0) }
            #expect(zip(left, [54, 96, 68, 32, 4]).allSatisfy(isNear), "\(left)")
            #expect(isNear(blue("right", 0.8), 100) && isNear(blue("right", 0.5), 68))
            #expect(isNear(blue("circle", 0.5), 100) && blue("circle", 0.02, 0.02) == blue("circle", 0.98, 0.98))
        }
    }

    @Test("A canvas fills and strokes with a mesh, as Apple's")
    func meshShading() throws {
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let red = Color(red: 1, green: 0, blue: 0), blue = Color(red: 0, green: 0, blue: 1), green = Color(red: 0, green: 1, blue: 0)
        func mesh(_ side: Float, _ back: Color = .clear) -> MeshGradient {
            MeshGradient(width: 2, height: 2, points: [[0, 0], [side, 0], [0, side], [side, side]], colors: [red, blue, red, blue], background: back, smoothsColors: false)
        }
        let box = Path(CGRect(x: 50, y: 20, width: 100, height: 60))
        func look(_ draw: @escaping (GraphicsContext) -> Void) throws -> [[Int]] {
            let view = Canvas { context, _ in draw(context) }.frame(width: 200, height: 100)
            let picture = try #require(_ViewPictures.draw?(AnyView(view), .unspecified, 1))
            return [5, 52, 100, 148, 195].map { x in
                let at = (50 * picture.width + x) * 4
                return (0..<4).map { Int(picture.rgba[picture.rgba.startIndex + at + $0]) }
            }
        }
        func isNear(_ seen: [[Int]], _ expected: [[Int]]) -> Bool { zip(seen, expected).allSatisfy { zip($0, $1).allSatisfy { abs($0 - $1) < 6 } } }
        let none = [0, 0, 0, 0]
        let placed = try look { $0.fill(box, with: .style(mesh(1))) }
        #expect(isNear(placed, [none, [249, 0, 7, 255], [126, 0, 128, 255], [4, 0, 252, 255], none]), "\(placed)")
        let fixed = try look { $0.fill(box, with: .meshGradient(mesh(200))) }
        #expect(isNear(fixed, [none, [188, 0, 68, 255], [127, 0, 128, 255], [66, 0, 190, 255], none]), "\(fixed)")
        let backed = try look { $0.fill(box, with: .meshGradient(mesh(80, green))) }
        #expect(isNear([backed[0], backed[2], backed[3]], [none, [0, 255, 0, 255], [0, 255, 0, 255]]), "\(backed)")
        let line = Path { $0.move(to: CGPoint(x: 50, y: 50)); $0.addLine(to: CGPoint(x: 150, y: 50)) }
        let stroked = try look { $0.stroke(line, with: .meshGradient(mesh(200)), lineWidth: 20) }
        #expect(isNear(stroked, [none, [188, 0, 68, 255], [127, 0, 128, 255], [66, 0, 190, 255], none]), "\(stroked)")
    }

    @Test("Views overlap in a stack with negative spacing, the later ones in front")
    func negativeSpacing() async throws {
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        let model = Apart()
        reconciler.mount(Overlapping(model: model))
        func stack(_ name: String) throws -> WidgetHandle {
            try #require(backend.liveWidgets.first { $0.value.properties.accessibilityIdentifier == name }?.key)
        }
        let row = try stack("row"), column = try stack("column")
        await backend.withLiveTestWindow(width: 200, height: 200) {
            @MainActor func settle() async {
                for _ in 0..<15 {
                    GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                    reconciler.flushIfNeeded()
                    try? await Task.sleep(for: .milliseconds(17))
                }
            }
            await settle()
            #expect(backend.liveSize(of: row) == CGSize(width: 50, height: 30))
            #expect(backend.liveSize(of: column) == CGSize(width: 30, height: 50))
            #expect([0.3, 0.5, 0.9].map { backend.liveColor(of: row, x: $0, y: 0.5) } == [0xFF0000, 0x0000FF, 0x0000FF])
            #expect([0.3, 0.5, 0.9].map { backend.liveColor(of: column, x: 0.5, y: $0) } == [0xFF0000, 0x0000FF, 0x0000FF])
            model.spacing = 10
            await settle()
            #expect(backend.liveSize(of: row) == CGSize(width: 70, height: 30))
            model.spacing = -20
            await settle()
            #expect(backend.liveSize(of: row) == CGSize(width: 40, height: 30))
        }
    }

    private struct Lockable: View {
        @TepCore.State private var isLocked = true
        var body: some View {
            VStack {
                Button("Lock") { isLocked.toggle() }
                VStack {
                    ScrollView { Text("a") }
                    List { Text("b") }
                }
                .scrollDisabled(isLocked)
                ScrollView { Text("c") }.accessibilityIdentifier("free")
            }
        }
    }

    @Test("scrollDisabled stops the wheel in every scroll view below it, until it is taken back")
    func scrollDisabled() throws {
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Lockable())
        func scrolls() -> [String: Bool] {
            Dictionary(uniqueKeysWithValues: backend.liveWidgets.filter { [.scrollView, .list].contains($0.value.kind) }.map {
                ($0.value.properties.accessibilityIdentifier ?? "\($0.value.kind)", backend.liveWheelScrolls($0.key))
            })
        }
        #expect(scrolls() == ["scrollView": false, "list": false, "free": true])
        backend.emitNativeClick(for: try #require(backend.liveWidgets.first { $0.value.kind == .button }?.key))
        reconciler.flushIfNeeded()
        #expect(scrolls() == ["scrollView": true, "list": true, "free": true])
    }

    @Test("A click on the empty room of a stack goes to what is behind it")
    func emptyRoomLetsClicksThrough() async throws {
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        func layers(_ name: String, @ViewBuilder _ front: () -> some View) -> some View {
            ZStack {
                Color.red.frame(width: 100, height: 100).accessibilityIdentifier("behind " + name)
                front()
            }
            .frame(width: 100, height: 100)
        }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(HStack {
            layers("empty") { VStack { Spacer().accessibilityIdentifier("empty"); Text("low") }.frame(width: 100, height: 100) }
            layers("filled") { VStack { Spacer().accessibilityIdentifier("filled"); Text("low") }.frame(width: 100, height: 100).background(Color.blue) }
            layers("tapped") { VStack { Spacer().accessibilityIdentifier("tapped"); Text("low") }.frame(width: 100, height: 100).onTapGesture {} }
        }.accessibilityIdentifier("all"))
        func handle(_ name: String) throws -> WidgetHandle {
            try #require(backend.liveWidgets.first { $0.value.properties.accessibilityIdentifier == name }?.key)
        }
        let root = try handle("all")
        await backend.withLiveTestWindow(width: 400, height: 200) {
            @MainActor func reachesBehind(_ name: String) -> Bool? {
                guard let spacer = try? handle(name), let behind = try? handle("behind " + name) else { return nil }
                return backend.livePick(centerOf: spacer, in: root).hit.contains(behind)
            }
            for _ in 0..<15 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
            }
            #expect(backend.liveSize(of: root).height >= 100)
            #expect(reachesBehind("empty") == true)
            #expect(reachesBehind("filled") == false)
            #expect(reachesBehind("tapped") == false)
        }
    }

    @Test("A frame places what is smaller than it, with its own background")
    func frameAlignment() async throws {
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        let red = Color(red: 1, green: 0, blue: 0), blue = Color(red: 0, green: 0, blue: 1)
        let names = ["bottom", "top", "center", "text", "shape", "across"]
        func column(_ name: String, @ViewBuilder _ content: () -> some View) -> some View {
            content().frame(width: 60, height: 200).background(Color(red: 0, green: 1, blue: 0))
        }
        func stack() -> some View { VStack(spacing: 0) { red.frame(width: 20, height: 20); blue.frame(width: 20, height: 20) } }
        reconciler.mount(HStack(spacing: 0) {
            column("bottom") { VStack(spacing: 0) { stack().frame(height: 100, alignment: .bottom); Color.clear.frame(height: 100) } }
            column("top") { VStack(spacing: 0) { Color.clear.frame(height: 100); stack().frame(height: 100, alignment: .top) } }
            column("center") { stack().frame(height: 200) }
            column("text") { Text(verbatim: "i").background(red).frame(height: 200, alignment: .top) }
            column("shape") { Text(verbatim: "i").background(RoundedRectangle(cornerRadius: 1).fill(red)).frame(height: 200, alignment: .bottom) }
            column("across") { stack().frame(width: 60, alignment: .trailing) }
        }.accessibilityIdentifier("row"))
        await backend.withLiveTestWindow(width: 360, height: 200) {
            for _ in 0..<15 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
            }
            /// The colors from top to bottom, every 10 points, and from side to side.
            @MainActor func colors(_ name: String, across: Bool = false) -> String {
                guard let handle = backend.liveWidgets.first(where: { $0.value.properties.accessibilityIdentifier == "row" })?.key,
                      let column = names.firstIndex(of: name) else { return "gone" }
                return stride(from: 5.0, to: across ? 60 : 200, by: 10).map { place in
                    switch backend.liveColor(of: handle, x: (Double(column) + (across ? place / 60 : 0.5)) / 6, y: across ? 0.45 : place / 200) {
                    case 0xFF0000?: "r"
                    case 0x0000FF?: "b"
                    case 0x00FF00?: "."
                    default: "t"
                    }
                }.joined()
            }
            #expect(colors("bottom") == "......rrbb..........")
            #expect(colors("top") == "..........rrbb......")
            #expect(colors("center") == "........rrbb........")
            #expect(colors("text").hasSuffix(".................") && !colors("text").hasPrefix("."), "\(colors("text"))")
            #expect(colors("shape").hasPrefix(".................") && !colors("shape").hasSuffix("."), "\(colors("shape"))")
            #expect(colors("across", across: true) == "....rr")
        }
    }

    @Test("A map shows its tiles, a marker, a shape and the credit")
    func map() async throws {
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("tile-\(UUID().uuidString).png")
        try #require(Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGNg+P8fAAMBAf+2EqLVAAAAAElFTkSuQmCC")).write(to: file)
        defer { try? FileManager.default.removeItem(at: file) }
        let middle = CLLocationCoordinate2D(latitude: 10, longitude: 20)
        reconciler.mount(
            Map(initialPosition: .region(MKCoordinateRegion(center: middle, latitudinalMeters: 144_000, longitudinalMeters: 144_000))) {
                MapCircle(center: middle, radius: 28_800).foregroundStyle(Color(red: 1, green: 0, blue: 0))
                Marker("Falls", coordinate: middle).tint(Color(red: 0, green: 0, blue: 1))
            }
            .mapTileSource(MapTileSource(urlTemplate: file.absoluteString, credit: "© Test maps", creditURL: URL(string: "https://example.com")))
            .frame(width: 400, height: 400).accessibilityIdentifier("map"))
        await backend.withLiveTestWindow(width: 400, height: 400) {
            @MainActor func color(_ x: Double, _ y: Double) -> Int? {
                backend.liveWidgets.first { $0.value.properties.accessibilityIdentifier == "map" }
                    .flatMap { backend.liveColor(of: $0.key, x: x / 400, y: y / 400) }
            }
            for _ in 0..<120 where color(40, 40) != 0x00FFFF {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
            }
            // The tiles, the circle of 80 points around the middle, and the balloon above it.
            let found = [color(40, 40), color(360, 330), color(200, 262), color(145, 200), color(189, 178)]
            #expect(found == [0x00FFFF, 0x00FFFF, 0xFF0000, 0xFF0000, 0x0000FF], "\(found.map { $0.map { String($0, radix: 16) } ?? "nil" })")
            // The tiles are larger than the map here, and still meet. The zoom buttons are at the top right.
            var gaps: [String] = []
            for along in stride(from: 10.0, to: 350, by: 20) {
                let places: [(x: Double, y: Double)] = [(10, along), (along, 10), (along, 340), (390, along)]
                for place in places where !(place.x > 340 && place.y < 90) {
                    if color(place.x, place.y) != 0x00FFFF { gaps.append("\(place)") }
                }
            }
            #expect(gaps.isEmpty, "\(gaps)")
            let credit = try? #require(backend.liveWidgets.first { $0.value.kind == .link }?.key)
            #expect(credit.map { backend.liveSize(of: $0).height } ?? 99 <= 24)
        }
    }

    @Test("clipShape cuts to the outline of any shape")
    func clipsToOutlines() async throws {
        struct Triangle: Shape {
            nonisolated func path(in rect: CGRect) -> Path {
                var path = Path()
                path.move(to: CGPoint(x: rect.midX, y: rect.minY))
                path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
                path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
                path.closeSubpath()
                return path
            }
        }
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        let red = Color(red: 1, green: 0, blue: 0)
        func swatch(_ view: some View, _ name: String) -> some View {
            view.frame(width: 120, height: 60).accessibilityIdentifier(name)
        }
        reconciler.mount(VStack {
            swatch(red.clipShape(Triangle()), "triangle")
            swatch(red.clipShape(Circle()), "circle")
            swatch(red.clipShape(Ellipse()), "ellipse")
            swatch(red.clipShape(UnevenRoundedRectangle(topLeadingRadius: 40)), "uneven")
        })
        await backend.withLiveTestWindow(width: 300, height: 400) {
            for _ in 0..<15 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
            }
            @MainActor func isRed(_ name: String, _ x: Double, _ y: Double) -> Bool? {
                guard let handle = backend.liveWidgets.first(where: { $0.value.properties.accessibilityIdentifier == name })?.key
                else { return nil }
                return backend.liveColor(of: handle, x: x, y: y) == 0xFF0000
            }
            #expect(isRed("triangle", 0.5, 0.6) == true && isRed("triangle", 0.1, 0.2) == false && isRed("triangle", 0.9, 0.2) == false)
            #expect(isRed("circle", 0.5, 0.5) == true && isRed("circle", 0.15, 0.5) == false && isRed("circle", 0.3, 0.5) == true)
            #expect(isRed("ellipse", 0.05, 0.5) == true && isRed("ellipse", 0.05, 0.1) == false)
            #expect(isRed("uneven", 0.03, 0.06) == false && isRed("uneven", 0.97, 0.06) == true && isRed("uneven", 0.03, 0.94) == true)
        }
    }

    @Test("Masks, color effects and grid cells are drawn")
    func masksEffectsAndCells() async throws {
        let red = Color(red: 1, green: 0, blue: 0), blue = Color(red: 0, green: 0, blue: 1)
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(VStack(spacing: 0) {
            blue.frame(width: 100, height: 40).overlay {
                Color.clear.overlay(alignment: .trailing) { Color.white.frame(width: 10, height: 10) }
                red.mask(alignment: .leading) { Rectangle().frame(width: 50, height: 40) }
            }
            .accessibilityIdentifier("mask")
            VStack(alignment: .leading, spacing: 0) {
                Color.white.frame(width: 100, height: 10)
                red.frame(width: 20, height: 10)
            }
            .fixedSize().accessibilityIdentifier("leading")
            red.frame(width: 100, height: 40).colorInvert().accessibilityIdentifier("inverted")
            Grid(alignment: .leading, horizontalSpacing: 0, verticalSpacing: 0) {
                GridRow { red.frame(width: 80, height: 20); red.frame(width: 20, height: 20) }
                GridRow { red.frame(width: 20, height: 20); blue.frame(width: 10, height: 20).gridColumnAlignment(.trailing) }
                GridRow { blue.frame(width: 20, height: 20).gridCellColumns(2).gridCellAnchor(.trailing) }
            }
            .fixedSize().background(Color.white).accessibilityIdentifier("grid")
        })
        await backend.withLiveTestWindow(width: 300, height: 200) {
            for _ in 0..<12 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
            }
            @MainActor func color(_ name: String, _ x: Double, _ y: Double) -> Int? {
                backend.liveWidgets.first { $0.value.properties.accessibilityIdentifier == name }.flatMap { backend.liveColor(of: $0.key, x: x, y: y) }
            }
            #expect(color("mask", 0.25, 0.5) == 0xFF0000 && color("mask", 0.75, 0.5) == 0x0000FF)
            #expect(color("mask", 0.95, 0.5) == 0xFFFFFF)
            #expect(color("leading", 0.1, 0.75) == 0xFF0000 && color("leading", 0.5, 0.75) != 0xFF0000)
            #expect(color("inverted", 0.5, 0.5) == 0x00FFFF)
            // 100 wide: columns of 80 and 20, rows of 20.
            #expect(color("grid", 0.7, 0.17) == 0xFF0000)
            #expect(color("grid", 0.1, 0.5) == 0xFF0000 && color("grid", 0.5, 0.5) != 0xFF0000)
            #expect(color("grid", 0.95, 0.5) == 0x0000FF && color("grid", 0.85, 0.5) != 0x0000FF)
            #expect(color("grid", 0.9, 0.83) == 0x0000FF && color("grid", 0.5, 0.83) != 0x0000FF)
        }
    }

    @Test("A row's insets replace the list's own")
    func rowInsets() async throws {
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        defer { reconciler.unmount() }
        reconciler.mount(List {
            Color(red: 1, green: 0, blue: 0).frame(height: 30).listRowInsets(EdgeInsets())
            Color(red: 0, green: 0, blue: 1).frame(height: 30)
            Color(red: 0, green: 1, blue: 0).frame(height: 30).listRowInsets(EdgeInsets(top: 0, leading: 100, bottom: 0, trailing: 0))
        }.listStyle(.plain))
        await backend.withLiveTestWindow(width: 300, height: 300) {
            for _ in 0..<12 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
            }
            let list = backend.liveWidgets.first { $0.value.kind == .list }!.key
            @MainActor func colors(at x: Double) -> Set<Int> {
                Set((0..<100).compactMap { backend.liveColor(of: list, x: x / 300, y: Double($0) / 100) })
            }
            #expect(colors(at: 5).isDisjoint(with: [0x0000FF, 0x00FF00]) && colors(at: 5).contains(0xFF0000))
            #expect(colors(at: 50).isSuperset(of: [0xFF0000, 0x0000FF]) && !colors(at: 50).contains(0x00FF00))
            #expect(colors(at: 150).isSuperset(of: [0xFF0000, 0x0000FF, 0x00FF00]))
        }
    }

    @Test("The rows of a list are at least as high as the environment says")
    func minRowHeight() async throws {
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        defer { reconciler.unmount() }
        reconciler.mount(VStack {
            List { Text("usual") }
            List { Text("high") }.environment(\.defaultMinListRowHeight, 90)
        })
        await backend.withLiveTestWindow(width: 300, height: 500) {
            for _ in 0..<12 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
            }
            @MainActor func row(_ text: String) -> Double {
                guard let handle = backend.liveWidgets.first(where: { $0.value.properties.text == text })?.key else { return 0 }
                return Double(backend.liveSize(of: handle).height)
            }
            #expect(row("high") == 74 && row("usual") < 40, "\(row("high")) and \(row("usual"))")
        }
    }

    @Test("A view behind a row is as wide as the list")
    func rowBackgroundViews() async throws {
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        defer { reconciler.unmount() }
        reconciler.mount(List {
            ForEach(0..<2, id: \.self) { Text(verbatim: "row \($0)") }.listRowBackground(HStack(spacing: 0) { Color(red: 1, green: 0, blue: 0); Color(red: 0, green: 0, blue: 1) })
        }.listStyle(.plain))
        await backend.withLiveTestWindow(width: 300, height: 300) {
            for _ in 0..<12 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
            }
            let list = backend.liveWidgets.first { $0.value.kind == .list }!.key
            #expect(backend.liveColor(of: list, x: 0.01, y: 0.05) == 0xFF0000)
            #expect(backend.liveColor(of: list, x: 0.98, y: 0.05) == 0x0000FF)
        }
    }

    @Test("A GTK widget of the app's own is shown, and told about changes")
    func ownWidget() async throws {
        final class Bar: TepGTKWidget {
            let gtkWidget = UnsafeMutableRawPointer(gtk_progress_bar_new()!)
            var bar: OpaquePointer { OpaquePointer(gtkWidget) }
        }
        struct Loading: TepNativeViewRepresentable {
            let share: Double
            func makeNativeView(context: TepNativeViewContext<Void>) -> Bar { Bar() }
            func updateNativeView(_ view: Bar, context: TepNativeViewContext<Void>) {
                gtk_progress_bar_set_fraction(view.bar, share)
            }
        }
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        defer { reconciler.unmount() }
        func screen(_ share: Double) -> some View { VStack { Loading(share: share).frame(width: 200, height: 30) } }
        reconciler.mount(screen(0.25))
        await backend.withLiveTestWindow(width: 300, height: 200) {
            for _ in 0..<12 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                try? await Task.sleep(for: .milliseconds(17))
            }
            let host = backend.nativePointers[backend.liveWidgets.first { $0.value.kind == .nativeHost }!.key]!
            let bar = gtk_widget_get_first_child(host)
            #expect(gtk_progress_bar_get_fraction(OpaquePointer(bar)) == 0.25)
            #expect(gtk_widget_get_width(bar) == 200)
            reconciler.update(screen(0.5))
            #expect(gtk_progress_bar_get_fraction(OpaquePointer(bar)) == 0.5)
            #expect(gtk_widget_get_next_sibling(bar) == nil)
        }
    }

    @Test("Rows, bars and lists have the colors they are given")
    func surfaceColors() async throws {
        let red = Color(red: 1, green: 0, blue: 0), blue = Color(red: 0, green: 0, blue: 1)
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(NavigationStack {
            List {
                Text("a").listRowBackground(red)
                Text("b")
            }
            .scrollContentBackground(.hidden).background(blue)
            .navigationTitle("Title").navigationSubtitle("Below").toolbarBackground(red, for: .navigationBar)
        })
        await backend.withLiveTestWindow(width: 300, height: 300) {
            for _ in 0..<12 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
            }
            let list = backend.liveWidgets.first { $0.value.kind == .list }!.key
            let stack = backend.liveWidgets.first { $0.value.kind == .navigationStack }!.key
            let colors = (0..<50).map { backend.liveColor(of: list, x: 0.9, y: Double($0) / 50) }
            #expect(colors.contains(0xFF0000) && colors.last == 0x0000FF && !colors.contains(0xFFFFFF), "\(colors)")
            #expect(backend.liveColor(of: stack, x: 0.03, y: 0.03) == 0xFF0000)
        }
    }

    @Test("alignmentGuide moves a view in what aligns it")
    func alignmentGuides() async throws {
        let red = Color(red: 1, green: 0, blue: 0)
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(VStack(spacing: 0) {
            Color.white.frame(width: 100, height: 40).overlay(alignment: .topLeading) {
                red.frame(width: 20, height: 20)
                    .alignmentGuide(.leading) { $0.width - 60 }.alignmentGuide(.top) { _ in -20 }.alignmentGuide(.trailing) { _ in 500 }
            }
            .accessibilityIdentifier("overlay")
        })
        await backend.withLiveTestWindow(width: 200, height: 100) {
            for _ in 0..<14 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
            }
            let overlay = backend.liveWidgets.first { $0.value.properties.accessibilityIdentifier == "overlay" }!.key
            // 40 to the right and 20 down: 40..<60 across, 20..<40 down.
            #expect(backend.liveColor(of: overlay, x: 0.5, y: 0.75) == 0xFF0000)
            #expect(backend.liveColor(of: overlay, x: 0.1, y: 0.25) == 0xFFFFFF)
            #expect(backend.liveColor(of: overlay, x: 0.35, y: 0.75) == 0xFFFFFF)
        }
    }

    @Test("A scroll view stops at pages or views", arguments: [true, false])
    func scrollSnapping(isPaging: Bool) async throws {
        struct Screen: View {
            let isPaging: Bool
            var rows: some View {
                ScrollView { VStack(spacing: 0) { ForEach(0..<40, id: \.self) { _ in Color.red.frame(height: 50) } }.scrollTargetLayout() }
            }
            var body: some View {
                if isPaging { rows.scrollTargetBehavior(.paging) } else { rows.scrollTargetBehavior(.viewAligned) }
            }
        }
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Screen(isPaging: isPaging))
        @MainActor func settle(_ frames: Int) async {
            for _ in 0..<frames {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
            }
        }
        await backend.withLiveTestWindow(width: 300, height: 220) {
            await settle(12)
            let scroller = backend.liveWidgets.first { $0.value.kind == .scrollView }!.key
            // Down a little goes on to the next; up from there, back.
            for (offset, end) in isPaging ? [(30.0, 220.0), (400, 440), (420, 220)] : [(12, 50), (240, 250), (238, 200)] {
                backend.scrollLive(scroller, to: offset)
                await settle(30)
                #expect(abs(backend.liveScrollOffset(for: scroller) - end) < 1, "\(offset): \(backend.liveScrollOffset(for: scroller))")
            }
        }
    }

    @Test("Views stop with their anchor at the scroll view's, and one at a time if asked")
    func scrollSnappingAnchors() async throws {
        for (behavior, stops) in [
            (ViewAlignedScrollTargetBehavior(anchor: .center), [(12.0, 15.0), (240, 215)]),
            (ViewAlignedScrollTargetBehavior(anchor: .bottom), [(12, 30), (240, 230)]),
            (ViewAlignedScrollTargetBehavior(limitBehavior: .alwaysByOne), [(12, 50), (240, 100), (20, 50)]),
        ] {
            let backend = GTK4AdwaitaBackend()
            guard backend.isLiveDisplayActive else { return }
            let reconciler = Reconciler(backend: backend)
            reconciler.mount(ScrollView {
                VStack(spacing: 0) { ForEach(0..<40, id: \.self) { _ in Color.red.frame(height: 50) } }.scrollTargetLayout()
            }.scrollTargetBehavior(behavior))
            @MainActor func settle(_ frames: Int) async {
                for _ in 0..<frames {
                    GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                    reconciler.flushIfNeeded()
                    try? await Task.sleep(for: .milliseconds(17))
                }
            }
            await backend.withLiveTestWindow(width: 300, height: 220) {
                await settle(12)
                let scroller = backend.liveWidgets.first { $0.value.kind == .scrollView }!.key
                for (offset, end) in stops {
                    backend.scrollLive(scroller, to: offset)
                    await settle(30)
                    #expect(abs(backend.liveScrollOffset(for: scroller) - end) < 1, "\(behavior) \(offset): \(backend.liveScrollOffset(for: scroller))")
                }
            }
            reconciler.unmount()
        }
    }

    @Test("A view keeps the container's margins")
    func containerMargins() async throws {
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        final class Seen { var frames: [String: CGRect] = [:] }
        let seen = Seen(), reconciler = Reconciler(backend: backend)
        func bar(_ name: String) -> some View {
            Color.red.frame(height: 20).onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { seen.frames[name] = $0 }
        }
        reconciler.mount(VStack(spacing: 0) {
            bar("whole")
            bar("kept").contentMargins(for: .container)
            bar("inset").contentMargins(for: .container).padding(.horizontal, 10)
            bar("far").contentMargins(for: .container).padding(.horizontal, 40)
        })
        // The window of these tests doesn't tell its size.
        reconciler.setViewportSize(CGSize(width: 300, height: 220))
        await backend.withLiveTestWindow(width: 300, height: 220) {
            for _ in 0..<40 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
            }
            guard let whole = seen.frames["whole"] else { Issue.record("not laid out"); return }
            for (name, distance) in [("kept", 16.0), ("inset", 16), ("far", 40)] {
                let frame = seen.frames[name] ?? .zero
                #expect(abs(frame.minX - whole.minX - distance) < 1 && abs(whole.maxX - frame.maxX - distance) < 1, "\(name) \(frame) of \(whole)")
            }
        }
    }

    @Test("Scroll bars show for a moment when the app asks")
    func flashingBars() async throws {
        final class Asked { var again: () -> Void = {} }
        struct Screen: View {
            let asked: Asked
            @State private var count = 0
            var body: some View {
                ScrollView { Color.red.frame(height: 2000) }.scrollIndicatorsFlash(trigger: count).onAppear { asked.again = { count += 1 } }
            }
        }
        let backend = GTK4AdwaitaBackend(), asked = Asked()
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Screen(asked: asked))
        await backend.withLiveTestWindow(width: 300, height: 220) {
            let scroller = backend.liveWidgets.first { $0.value.kind == .scrollView }!.key
            @MainActor func wait(for isShown: Bool) async -> Bool {
                for _ in 0..<250 {
                    GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                    reconciler.flushIfNeeded()
                    if (backend.liveBarOpacity(for: scroller) > 0.5) == isShown { return true }
                    try? await Task.sleep(for: .milliseconds(17))
                }
                return false
            }
            #expect(await wait(for: false))
            asked.again()
            #expect(await wait(for: true))
            #expect(await wait(for: false))
        }
    }

    @Test("Views in a scroll view know how much of them shows")
    func scrollTransitions() async throws {
        final class Seen { var visible = Set<Int>() }
        let seen = Seen()
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(ScrollView {
            VStack(spacing: 0) {
                ForEach(0..<10, id: \.self) { row in
                    Text(verbatim: "\(row)").frame(width: 100, height: 100)
                        .scrollTransition { effect, phase in effect.opacity(phase.isIdentity ? 1 : 0).offset(x: phase.value * 40) }
                        .onScrollVisibilityChange { isVisible in if isVisible { seen.visible.insert(row) } else { seen.visible.remove(row) } }
                }
            }
        })
        @MainActor func settle() async {
            for _ in 0..<14 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
            }
        }
        @MainActor func opacity(_ row: Int) -> Double {
            backend.liveWidgets.values.first { $0.properties.text == "\(row)" }?.properties.opacity ?? 1
        }
        await backend.withLiveTestWindow(width: 300, height: 250) {
            await settle()
            #expect(seen.visible == [0, 1, 2], "\(seen.visible)")
            #expect(opacity(0) == 1 && abs(opacity(2) - 0.5) < 0.02 && opacity(5) == 0, "\((0..<6).map(opacity))")
            let scroller = backend.liveWidgets.first { $0.value.kind == .scrollView }!.key
            backend.scrollLive(scroller, to: 175)
            await settle()
            #expect(seen.visible == [2, 3], "\(seen.visible)")
            #expect(abs(opacity(1) - 0.25) < 0.02 && opacity(2) == 1 && abs(opacity(4) - 0.25) < 0.02, "\((0..<6).map(opacity))")
        }
    }

    @Test("Several views in a window are stacked, also when they come and go")
    func severalRootViews() throws {
        struct Root: View {
            let model: SeveralRootViewsModel
            var body: some View {
                Text(verbatim: "one")
                if model.showsMore { Text(verbatim: "two") }
            }
        }
        guard GTK4AdwaitaBackend().isLiveDisplayActive else { return }
        let model = SeveralRootViewsModel()
        let session = GTK4HarnessSession(title: "several", width: 300, height: 200)
        session.mountAndPresent(Root(model: model))
        func place(_ text: String) -> CGRect? {
            let label = session.backend.liveWidgets.first { $0.value.kind == .text && $0.value.properties.text == text }
            guard let label, let found = session.bounds(of: label.key) else { return nil }
            return CGRect(x: found.origin.x, y: found.origin.y, width: found.size.width, height: found.size.height)
        }
        for _ in 0..<2 {
            #expect((place("one")?.height ?? 0) > 0 && place("two") == nil)
            model.showsMore = true
            session.pump()
            let one = try #require(place("one")), two = try #require(place("two"))
            #expect(one.height > 0 && two.height > 0 && two.minY >= one.maxY, "\(one) \(two)")
            #expect(abs(one.midX - two.midX) <= 1, "\(one) \(two)")
            model.showsMore = false
            session.pump()
        }
        #expect((place("one")?.height ?? 0) > 0 && session.backend.liveWidgets.count == 1)
    }

    @Test("Back buttons and column headers can be hidden, and shown again")
    func hiddenBackButtonAndHeaders() throws {
        struct Item: Identifiable { let id: Int }
        struct Root: View {
            let hides: Bool
            var body: some View {
                NavigationStack(path: .constant([1])) {
                    Text(verbatim: "root").navigationDestination(for: Int.self) { _ in
                        Table([Item(id: 1)]) {
                            TableColumn("A") { (item: Item) in Text(verbatim: "a\(item.id)") }
                            TableColumn("B") { (item: Item) in Text(verbatim: "b\(item.id)") }
                        }
                        .tableColumnHeaders(hides ? .hidden : .visible)
                        .navigationBarBackButtonHidden(hides)
                    }
                }
            }
        }
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Root(hides: true))
        let stack = try #require(backend.liveWidgets.first { $0.value.kind == .navigationStack }?.key)
        let table = try #require(backend.liveWidgets.first { $0.value.kind == .table }?.key)
        for hides in [true, false, true] {
            reconciler.update(Root(hides: hides))
            reconciler.flushIfNeeded()
            #expect(backend.liveNavStackBackButtonVisible(for: stack) == !hides)
            #expect(backend.liveTableHeaderCount(for: table) == (hides ? nil : 2))
        }
    }

    @Test("A pointer style, a tooltip and a hidden focus effect come and go")
    func pointerStyles() throws {
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        defer { reconciler.unmount() }
        for style in [PointerStyle.link, .columnResize(directions: .leading), nil, .rectSelection] {
            let expected = style.map { $0 == .link ? "pointer" : $0 == .columnResize ? "col-resize" : "crosshair" }
            reconciler.update(Text(verbatim: "a").pointerStyle(style).focusEffectDisabled(style != nil).help(style == nil ? "" : "why"))
            reconciler.flushIfNeeded()
            let text = try #require(backend.liveWidgets.first { $0.value.kind == .text }.flatMap { backend.nativePointers[$0.key] })
            #expect(tepui_widget_cursor_name(text).map { String(cString: $0) } == expected)
            #expect((gtk_widget_get_tooltip_text(text) != nil) == (style != nil))
            #expect((tepui_widget_has_css_class_named(text, "tepui-no-focus-effect") != 0) == (style != nil))
        }
    }

    @Test("Every other row of a list and of a table has a tint")
    func alternatingRows() throws {
        struct Item: Identifiable { let id: Int }
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        defer { reconciler.unmount() }
        for behavior in [AlternatingRowBackgroundBehavior.enabled, .disabled, .enabled] {
            reconciler.update(VStack {
                Table((0..<4).map(Item.init)) { TableColumn("A") { (item: Item) in Text(verbatim: "a\(item.id)") } }
                List { ForEach(0..<4, id: \.self) { Text(verbatim: "row \($0)") } }
            }.alternatingRowBackgrounds(behavior))
            reconciler.flushIfNeeded()
            let rows = backend.liveWidgets.filter { $0.value.kind == .tableRow }.keys.sorted { $0.rawValue < $1.rawValue }
            let tinted = try rows.map { try tepui_widget_has_css_class_named(#require(backend.nativePointers[$0]), "tepui-alternate") != 0 }
            #expect(tinted == (behavior == .enabled ? [false, true, false, true] : [false, false, false, false]))
            let list = try #require(backend.liveWidgets.first { $0.value.kind == .list }?.key)
            #expect(try (tepui_widget_has_css_class_named(#require(backend.nativePointers[list]), "tepui-alternating") != 0) == (behavior == .enabled))
        }

        /// The colors beside the texts, from top to bottom, without repetitions.
        func stripes(_ view: some View) throws -> Set<[UInt8]> {
            let image = try #require(ImageRenderer(content: view.frame(width: 200, height: 200)).cgImage)
            return Set((20..<150).map { y in
                let start = (y * image.width + 150) * 4
                return Array(image.rgbaData[start..<(start + 4)])
            })
        }
        let list = List { ForEach(0..<4, id: \.self) { Text(verbatim: "row \($0)") } }.listStyle(.plain)
        #expect(try stripes(list.alternatingRowBackgrounds()).count > stripes(list).count)
        let table = Table((0..<4).map(Item.init)) { TableColumn("A") { (item: Item) in Text(verbatim: "a\(item.id)") } }
        #expect(try stripes(table.alternatingRowBackgrounds()).count > stripes(table).count)
    }

    @Test("Suggestions show while the search field has the focus, and not its content")
    func searchSuggestionsFollowTheField() async throws {
        struct Root: View {
            var body: some View {
                TextField("Inside", text: .constant(""))
                    .searchable(text: .constant(""))
                    .searchSuggestions { Text(verbatim: "try this") }
            }
        }
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Root())
        @MainActor func settle(_ rounds: Int = 40) async {
            for _ in 0..<rounds {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
            }
        }
        @MainActor func suggests() -> Bool { backend.liveWidgets.values.contains { $0.properties.text == "try this" } }
        let bar = try #require(backend.liveWidgets.first { $0.value.kind == .searchBar }?.key)
        let field = try #require(backend.liveWidgets.first { $0.value.kind == .textField }?.key)
        await backend.withLiveTestWindow(width: 300, height: 300) {
            backend.focusLiveText(field, at: 0)
            await settle()
            #expect(!suggests())
            backend.focusLiveSearchField(bar)
            await settle()
            #expect(suggests())
            backend.focusLiveText(field, at: 0)
            await settle()
            #expect(!suggests())
        }
    }

    @Test("Sections of lists and forms are as far apart as asked", arguments: [true, false])
    func sectionSpacing(inList: Bool) throws {
        struct Root: View {
            let inList: Bool
            let spacing: CGFloat
            var body: some View {
                Group {
                    if inList {
                        List { Section("A") { Text(verbatim: "a") }; Section("B") { Text(verbatim: "b") } }
                    } else {
                        Form { Section("A") { Text(verbatim: "a") }; Section("B") { Text(verbatim: "b") } }
                    }
                }
                .listSectionSpacing(spacing)
            }
        }
        guard GTK4AdwaitaBackend().isLiveDisplayActive else { return }
        func distance(_ spacing: CGFloat) throws -> Double {
            let session = GTK4HarnessSession(title: "sections", width: 400, height: 500)
            session.mountAndPresent(Root(inList: inList, spacing: 5))
            session.reconciler.update(Root(inList: inList, spacing: spacing))
            session.pump()
            func top(_ text: String) throws -> Double {
                let label = try #require(session.backend.liveWidgets.first { $0.value.properties.text == text }?.key)
                return try #require(session.bounds(of: label)).origin.y
            }
            return try top("b") - top("a")
        }
        let near = try distance(0), far = try distance(40)
        #expect(abs(far - near - 40) <= 1, "\(near) \(far)")
    }

    @Test("Texts and stacks that are focusable take the focus, from the app and with Tab")
    func focusableViews() async throws {
        final class Seen { var isFocused = false }
        struct Root: View {
            let seen: Seen
            @FocusState private var isFocused: Bool
            @State private var version = 0
            var body: some View {
                seen.isFocused = isFocused
                return VStack {
                    Text(verbatim: "plain")
                    Text(verbatim: "text \(version)").focusable()
                    HStack { Text(verbatim: "in"); Button("inner") { isFocused = true } }.focusable()
                    Text(verbatim: "asked").focusable().focused($isFocused)
                    Text(verbatim: "not").focusable(false)
                    Button("Update") { version += 1 }
                }
            }
        }
        let seen = Seen()
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Root(seen: seen))
        @MainActor func settle() async {
            for _ in 0..<15 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
            }
        }
        func find(_ matches: (WidgetDescriptor) -> Bool) throws -> WidgetHandle {
            try #require(backend.liveWidgets.first { matches($0.value) }?.key)
        }
        let text = try find { $0.properties.text == "text 0" }, stack = try find { $0.kind == .hStack }
        let inner = try find { $0.properties.title == "inner" }, asked = try find { $0.properties.text == "asked" }
        let update = try find { $0.properties.title == "Update" }
        let order = [text, stack, inner, asked, update]
        await backend.withLiveTestWindow(width: 300, height: 300) {
            await settle()
            @MainActor func focused() -> [Int] { order.indices.filter { backend.liveHasFocus(order[$0]) } }
            // The window starts at its first control.
            for _ in 0..<order.count where focused() != [0] { backend.pressLiveTab(in: text) }
            #expect(focused() == [0])
            for next in 1..<order.count {
                backend.pressLiveTab(in: text)
                #expect(focused() == [next])
            }
            for previous in (0..<order.count - 1).reversed() {
                backend.pressLiveTab(in: text, backward: true)
                #expect(focused() == [previous])
            }
            await settle()
            // An update leaves the focus where the user put it.
            backend.emitNativeClick(for: update)
            await settle()
            #expect(backend.liveWidgets[text]?.properties.text == "text 1" && focused() == [0])
            backend.emitNativeClick(for: inner)
            await settle()
            #expect(focused() == [3] && seen.isFocused)
            backend.pressLiveTab(in: text)
            await settle()
            #expect(focused() == [4] && !seen.isFocused)
        }
    }

    @Test("End, Home and the page keys reach rows of a list that aren't built")
    func keysReachUnbuiltRows() async throws {
        final class Seen { var row: Int? }
        struct Rows: View {
            let seen: Seen
            @State var row: Int? = 0
            var body: some View {
                seen.row = row
                return List(0..<1000, id: \.self, selection: $row) { Text(verbatim: "row \($0)") }
            }
        }
        let seen = Seen()
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Rows(seen: seen))
        @MainActor func settle(_ rounds: Int = 30) async {
            for _ in 0..<rounds {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
            }
        }
        let list = try #require(backend.liveWidgets.first { $0.value.kind == .list }?.key)
        await backend.withLiveTestWindow(width: 300, height: 300) {
            await settle()
            backend.moveLiveCursor(in: list, pages: false, 1)
            await settle()
            #expect(backend.liveFocusedRowText(in: list) == "row 999" && seen.row == 999, "\(String(describing: seen.row))")
            backend.moveLiveCursor(in: list, pages: false, -1)
            await settle()
            #expect(backend.liveFocusedRowText(in: list) == "row 0" && seen.row == 0, "\(String(describing: seen.row))")
            var last = 0
            for _ in 0..<12 {
                backend.moveLiveCursor(in: list, pages: true, 1)
                await settle(12)
                let row = seen.row ?? -1
                #expect(row > last && row - last < 20 && backend.liveFocusedRowText(in: list) == "row \(row)", "\(last) to \(row)")
                last = row
            }
            #expect(last > 60, "\(last)")
        }
    }

    @Test("What is in view stays in place while sections above it are built and are taller than estimated")
    func sectionsAboveGrowInPlace() async throws {
        struct Rows: View {
            var body: some View {
                List {
                    ForEach(0..<40, id: \.self) { section in
                        Section("section \(section)") {
                            ForEach(0..<5, id: \.self) { row in Text(verbatim: "row \(section * 10 + row)").frame(height: row == 0 ? 20 : 60) }
                        }
                    }
                }
            }
        }
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Rows())
        defer { reconciler.unmount() }
        @MainActor func settle(_ rounds: Int) async {
            for _ in 0..<rounds {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
            }
        }
        /// Where the rows are in the window, by their texts.
        @MainActor func places() -> [String: Double] {
            var result: [String: Double] = [:]
            for (handle, widget) in backend.liveWidgets where widget.properties.text?.hasPrefix("row ") == true {
                guard let pointer = backend.nativePointers[handle], let root = gtk_widget_get_root(pointer) else { continue }
                var x = 0.0, y = 0.0
                if tepui_widget_compute_bounds_in(pointer, UnsafeMutablePointer<GtkWidget>(root), &x, &y, nil, nil) != 0 { result[widget.properties.text!] = y }
            }
            return result
        }
        await backend.withLiveTestWindow(width: 300, height: 300) {
            await settle(20)
            guard let row = backend.liveWidgets.first(where: { $0.value.properties.text == "row 0" })?.key else { return }
            tepui_scroll_content_by(backend.nativePointers[row], 100_000)
            await settle(30)
            var most = 0.0, steps = 0
            for _ in 0..<60 {
                let before = places()
                tepui_scroll_content_by(backend.nativePointers[row], -40)
                await settle(5)
                let after = places()
                // Every row that was and is in view has moved by the same 40 points.
                for (name, y) in before where y > 0 && y < 240 {
                    guard let now = after[name] else { continue }
                    most = max(most, abs(now - y - 40))
                    steps += 1
                }
            }
            #expect(steps > 60 && most < 2, "\(most) in \(steps)")
        }
    }

    @Test("Short sections far down a list are built as they come near what shows")
    func shortSectionsComeIntoView() async throws {
        final class Seen { var scroll: (Int) -> Void = { _ in } }
        struct Rows: View {
            let seen: Seen
            var body: some View {
                ScrollViewReader { proxy in
                    List {
                        ForEach(0..<40, id: \.self) { section in
                            Section("section \(section)") {
                                ForEach(0..<5, id: \.self) { Text(verbatim: "row \($0)").id(section * 10 + $0).tag(section) }
                            }
                        }
                    }
                    .onAppear { seen.scroll = { proxy.scrollTo($0, anchor: .top) } }
                }
            }
        }
        let seen = Seen(), backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Rows(seen: seen))
        @MainActor func settle(_ rounds: Int = 30) async {
            for _ in 0..<rounds {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
            }
        }
        func rows() -> Int { backend.liveWidgets.values.filter { $0.properties.text?.hasPrefix("row ") == true }.count }
        func waiting() -> Int { backend.liveWidgets.values.filter { $0.properties.lazyRows != nil }.count }
        #expect(rows() == 72 && waiting() == 32)
        await backend.withLiveTestWindow(width: 300, height: 300) {
            await settle()
            #expect(rows() == 72 && waiting() == 32, "\(rows()) \(waiting())")
            // Its first row is there from the start, and the others come.
            seen.scroll(200)
            await settle()
            let near = 32 - waiting()
            #expect((1...6).contains(near) && rows() == 72 + near * 4, "\(rows()) \(waiting())")
            seen.scroll(300)
            await settle()
            #expect(32 - waiting() > near && waiting() > 15 && rows() == 200 - waiting() * 4, "\(rows()) \(waiting())")
            // One that isn't there yet, by a name that nobody knows.
            seen.scroll(384)
            await settle()
            #expect(rows() == 200 && waiting() == 0, "\(rows()) \(waiting())")
        }
        reconciler.unmount()
    }

    @Test("A view put under the others in a ZStack leaves their widgets, focus and cursor alone")
    func viewUnderOthers() async throws {
        final class Seen { var toggle: () -> Void = {}; var focus: [Bool] = [] }
        struct Layers: View {
            let seen: Seen
            @State var isOn = false
            @FocusState var isFocused: Bool
            var body: some View {
                seen.toggle = { isOn.toggle() }
                return VStack {
                    TextField("other", text: .constant("other"))
                    ZStack {
                        if isOn { Text("below") }
                        TextField("field", text: .constant("typed")).focused($isFocused)
                    }
                    .onChange(of: isFocused) { _, new in seen.focus.append(new) }
                }
            }
        }
        let seen = Seen()
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Layers(seen: seen))
        @MainActor func settle() async {
            for _ in 0..<10 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
            }
        }
        let field = try #require(backend.liveWidgets.filter { $0.value.kind == .textField }.keys.max { $0.rawValue < $1.rawValue })
        await backend.withLiveTestWindow(width: 300, height: 200) {
            await settle()
            backend.focusLiveText(field, at: 3)
            await settle()
            let widget = backend.nativePointers[field]
            for count in [1, 0] {
                seen.toggle()
                await settle()
                #expect(backend.liveWidgets.values.filter { $0.kind == .text }.count == count)
                #expect(backend.nativePointers[field] == widget && backend.liveFocusedPosition(in: field) == 3)
            }
            #expect(seen.focus == [true], "the app hears nothing of it: \(seen.focus)")
        }
    }

    @Test("scrollPosition follows the user, and scrolls to points")
    func scrollPositions() async throws {
        final class Seen { var id: Int?; var position = ScrollPosition(); var scroll: ((inout ScrollPosition) -> Void) -> Void = { _ in }; var jump: (Int) -> Void = { _ in } }
        struct Rows: View {
            let seen: Seen
            @State var id: Int?
            @State var position = ScrollPosition(y: 300)
            var body: some View {
                seen.id = id
                seen.position = position
                seen.scroll = { $0(&position) }
                seen.jump = { id = $0 }
                return HStack {
                    ScrollView {
                        LazyVStack(spacing: 0) { ForEach(0..<30, id: \.self) { Text(verbatim: "a\($0)").frame(width: 100, height: 100) } }
                            .scrollTargetLayout()
                    }
                    .scrollPosition(id: $id)
                    ScrollView {
                        VStack(spacing: 0) { ForEach(0..<30, id: \.self) { Text(verbatim: "b\($0)").frame(width: 100, height: 100) } }
                            .scrollTargetLayout()
                    }
                    .scrollPosition($position, anchor: .bottom)
                }
            }
        }
        let seen = Seen()
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Rows(seen: seen))
        @MainActor func settle(_ rounds: Int = 20) async {
            for _ in 0..<rounds {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
            }
        }
        await backend.withLiveTestWindow(width: 400, height: 250) {
            await settle()
            let scrollers = backend.liveWidgets.filter { $0.value.kind == .scrollView }.keys.sorted { $0.rawValue < $1.rawValue }
            let offset = { (index: Int) in backend.liveScrollOffset(for: scrollers[index]) }
            #expect(seen.id == nil && offset(0) == 0, "nothing was scrolled")
            #expect(abs(offset(1) - 300) < 2 && !seen.position.isPositionedByUser, "a point: \(offset(1))")
            await settle(40)

            backend.scrollLive(scrollers[0], to: 420)
            backend.scrollLive(scrollers[1], to: 420)
            await settle()
            #expect(seen.id == 4 && abs(offset(0) - 420) < 2, "\(String(describing: seen.id)) \(offset(0))")
            #expect(seen.position.viewID(type: Int.self) == 6 && seen.position.isPositionedByUser, "\(seen.position)")
            #expect(abs(offset(1) - 420) < 2, "telling doesn't scroll: \(offset(1))")

            seen.jump(20)
            seen.scroll { $0.scrollTo(y: 1000) }
            await settle(40)
            #expect(seen.id == 20 && offset(0) > 1700, "\(String(describing: seen.id)) \(offset(0))")
            #expect(abs(offset(1) - 1000) < 2 && !seen.position.isPositionedByUser, "\(offset(1)) \(seen.position)")

            backend.scrollLive(scrollers[0], to: 0)
            await settle()
            #expect(seen.id == 0)
        }
    }

    @Test("A font with digits of equal width is still that font")
    func monospacedDigitsInFonts() async throws {
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        defer { reconciler.unmount() }
        reconciler.mount(VStack(alignment: .leading) {
            Text(verbatim: "words mostly 1").font(.body.monospacedDigit())
            Text(verbatim: "words mostly 1").font(.body)
            Text(verbatim: "words mostly 1").font(.body.monospaced())
            VStack { Text(verbatim: "11111111"); Text(verbatim: "88888888") }.font(.body.monospacedDigit().weight(.bold))
        })
        await backend.withLiveTestWindow(width: 400, height: 300) {
            for _ in 0..<10 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                try? await Task.sleep(for: .milliseconds(17))
            }
            let widths = backend.liveWidgets.filter { $0.value.kind == .text }.keys.sorted { $0.rawValue < $1.rawValue }.map { backend.liveSize(of: $0).width }
            #expect(widths.count == 5 && abs(widths[0] - widths[1]) < 4 && widths[2] > widths[1] + 8 && widths[3] == widths[4], "\(widths)")
        }
    }

    // Measured in SwiftUI on macOS 27.3.
    @Test("Padding is part of a least size around it, and outside of one within it")
    func paddingInLeastSize() async throws {
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        defer { reconciler.unmount() }
        reconciler.mount(HStack(spacing: 0) {
            VStack(spacing: 0) { Color.red.frame(width: 10, height: 10).padding(20).frame(minWidth: 100, minHeight: 80) }
            VStack(spacing: 0) { Color.red.frame(width: 90, height: 70).padding(20).frame(minWidth: 100, minHeight: 80) }
            VStack(spacing: 0) { Color.red.frame(width: 10, height: 10).frame(minWidth: 100, minHeight: 80).padding(20) }
        })
        await backend.withLiveTestWindow(width: 400, height: 600) {
            for _ in 0..<12 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
            }
            let stacks = backend.liveWidgets.filter { $0.value.kind == .vStack }.keys.sorted { $0.rawValue < $1.rawValue }
            let sizes = stacks.map { backend.liveSize(of: $0) }
            #expect(sizes.map(\.width) == [100, 130, 140] && sizes.map(\.height) == [80, 110, 120], "\(sizes)")
        }
    }

    #if os(Linux) && canImport(CGTK4Adwaita)
    @Test("Views of a fixed ratio fit what a stack, a frame or a scroll view offers")
    func aspectRatios() throws {
        func sizes<V: View>(_ view: V, _ labels: [String]) throws -> [String] {
            let session = GTK4HarnessSession(title: "RatioProbe", width: 400, height: 400)
            defer { session.close() }
            guard session.backend.isLiveDisplayActive else { return labels }
            session.mountAndPresent(view.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading))
            session.pump(ticks: 40)
            return try labels.map { label in
                let name = String(label.prefix { $0 != " " })
                let handle = try #require(session.backend.liveWidgets.first { $0.value.properties.accessibilityLabel == name }?.key, "\(name)")
                let box = try #require(session.bounds(of: handle))
                return "\(name) \(Int(box.size.width.rounded()))x\(Int(box.size.height.rounded()))"
            }
        }
        func expect<V: View>(_ labels: String..., @ViewBuilder of view: () -> V) throws {
            let found = try sizes(view(), labels)
            #expect(found == labels, "\(found)")
        }
        let canvas = Canvas { context, size in context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.red)) }

        try expect("square 120x120") {
            VStack(spacing: 0) { canvas.accessibilityLabel("square").aspectRatio(1, contentMode: .fit); Spacer() }.frame(width: 120, height: 200)
        }
        try expect("inRow 120x120") {
            HStack(spacing: 0) { canvas.accessibilityLabel("inRow").aspectRatio(1, contentMode: .fit); Spacer() }.frame(width: 200, height: 120)
        }
        try expect("reader 120x120") {
            VStack(spacing: 0) {
                GeometryReader { _ in Color.red }.accessibilityLabel("reader").aspectRatio(1, contentMode: .fit)
                Spacer()
            }.frame(width: 120, height: 200)
        }
        try expect("share 100x100", "rest 120x100") {
            VStack(spacing: 0) {
                Color.green.accessibilityLabel("share").aspectRatio(1, contentMode: .fit)
                Color.orange.accessibilityLabel("rest")
            }.frame(width: 120, height: 200)
        }
        try expect("framed 60x60") {
            Color.red.accessibilityLabel("framed").aspectRatio(1, contentMode: .fit).frame(width: 120, height: 60)
        }
        try expect("scrolled 300x150") {
            ScrollView { canvas.accessibilityLabel("scrolled").aspectRatio(2, contentMode: .fit) }.frame(width: 300, height: 200)
        }
    }

    @Test("An inspector has its width, scopes are under the search field, and an accessory is under the page")
    func barsAndTabs() throws {
        let session = GTK4HarnessSession(title: "BarsProbe", width: 900, height: 500)
        defer { session.close() }
        guard session.backend.isLiveDisplayActive else { return }
        session.mountAndPresent(TabView(selection: .constant(1)) {
            Tab("One", systemImage: "star", value: 1) {
                Text(verbatim: "page").frame(maxWidth: .infinity, maxHeight: .infinity)
                    .searchable(text: .constant("query"))
                    .searchScopes(.constant(0)) { Text("All").tag(0); Text("Mine").tag(1) }
                    .inspector(isPresented: .constant(true)) {
                        Text(verbatim: "panel").frame(maxWidth: .infinity).inspectorColumnWidth(410)
                    }
            }
        }.tabViewBottomAccessory { Text(verbatim: "playing") })
        session.pump(ticks: 40)
        func box(_ matches: (WidgetDescriptor) -> Bool) throws -> LayoutRect {
            let handle = try #require(session.backend.liveWidgets.first { matches($0.value) }?.key)
            return try #require(session.bounds(of: handle))
        }
        let panel = try box { $0.properties.text == "panel" }, page = try box { $0.properties.text == "page" }
        #expect(abs(panel.size.width - 410) < 12, "\(panel)")
        let search = try box { $0.kind == .searchBar }, scopes = try box { $0.kind == .picker }
        #expect(scopes.origin.y > search.origin.y && scopes.origin.y + scopes.size.height <= page.origin.y + 1, "\(search) \(scopes) \(page)")
        let playing = try box { $0.properties.text == "playing" }
        #expect(playing.origin.y >= page.origin.y + page.size.height)
    }

    @Test("The fields of an alert are in it, and its button waits for them")
    func alertFields() throws {
        let session = GTK4HarnessSession(title: "AlertProbe", width: 500, height: 400)
        defer { session.close() }
        let backend = session.backend
        guard backend.isLiveDisplayActive else { return }
        final class Model: ObservableObject {
            @Published var name = ""
            @Published var isSuppressed = false
            @Published var isShown = true
            var renamed: String?
        }
        struct Root: View {
            @ObservedObject var model: Model
            var body: some View {
                Text(verbatim: "base").alert("Rename", isPresented: $model.isShown) {
                    TextField("Name", text: $model.name)
                    Button("Rename") { model.renamed = model.name }.disabled(model.name.isEmpty)
                    Button("Cancel", role: .cancel) {}
                } message: { Text("Give it a name") }
                    .dialogSuppressionToggle("Never ask", isSuppressed: $model.isSuppressed)
            }
        }
        let model = Model()
        session.mountAndPresent(Root(model: model))
        session.pump(ticks: 30)
        func handle(_ kind: WidgetKind) throws -> WidgetHandle { try #require(backend.liveWidgets.first { $0.value.kind == kind }?.key) }
        let alert = try handle(.alert)
        let field = try handle(.textField), toggle = try handle(.toggle)
        #expect(backend.liveAlertShows(field, in: alert) && backend.liveAlertShows(toggle, in: alert))
        #expect(backend.liveAlertButtonIsEnabled("Rename", in: alert) == false)
        backend.emitNativeTextEdit(for: field, text: "new")
        session.pump(ticks: 10)
        #expect(model.name == "new" && backend.liveAlertButtonIsEnabled("Rename", in: alert) == true)
        backend.emitNativeAlertChoice(for: alert, label: "Rename")
        session.pump(ticks: 10)
        #expect(model.renamed == "new" && !model.isShown)
        // Its fields can be shown again.
        model.isShown = true
        session.pump(ticks: 30)
        let again = try handle(.textField)
        #expect(backend.liveAlertShows(again, in: alert))
    }

    @Test("A view that tells its size takes no room from a Spacer beside it")
    func measuredBesideSpacer() throws {
        let session = GTK4HarnessSession(title: "MeasuredProbe", width: 500, height: 200)
        defer { session.close() }
        guard session.backend.isLiveDisplayActive else { return }
        var told = CGSize.zero
        session.mountAndPresent(HStack {
            Text(verbatim: "left").onGeometryChange(for: CGSize.self, of: { $0.size }) { told = $0 }
            Spacer()
            Text(verbatim: "right")
        }.frame(width: 400))
        session.pump(ticks: 20)
        #expect(told.width > 0 && told.width < 60, "\(told)")
    }

    private enum MiddleOfTitle: AlignmentID {
        static func defaultValue(in context: ViewDimensions) -> CGFloat { context[.top] }
    }

    @Test("Views deep inside of two columns line up by an alignment of the app's")
    func customAlignment() throws {
        let middle = VerticalAlignment(MiddleOfTitle.self)
        let session = GTK4HarnessSession(title: "AlignmentProbe", width: 500, height: 400)
        defer { session.close() }
        guard session.backend.isLiveDisplayActive else { return }
        session.mountAndPresent(HStack(alignment: middle) {
            VStack {
                Text(verbatim: "above").frame(height: 70)
                Text(verbatim: "left").alignmentGuide(middle) { $0[VerticalAlignment.center] }
            }
            Spacer()
            VStack {
                Text(verbatim: "right").font(.largeTitle).alignmentGuide(middle) { $0[VerticalAlignment.center] }
                Text(verbatim: "below")
            }
            Text(verbatim: "plain")
        }.frame(width: 400))
        session.pump(ticks: 20)
        func box(_ text: String) throws -> CGRect {
            let handle = try #require(session.backend.liveWidgets.first { $0.value.properties.text == text }?.key)
            let bounds = try #require(session.bounds(of: handle))
            return CGRect(x: bounds.origin.x, y: bounds.origin.y, width: bounds.size.width, height: bounds.size.height)
        }
        let left = try box("left"), right = try box("right"), plain = try box("plain")
        #expect(abs(left.midY - right.midY) < 2, "\(left) \(right)")
        #expect(abs(plain.minY - left.midY) < 2, "\(plain) \(left)")
        // The spacer still takes what is left of the 400.
        let above = try box("above")
        #expect(abs(plain.maxX - min(above.minX, left.minX) - 400) < 3, "\(plain) \(above) \(left)")
    }
    #endif

    @Test("The selection of a field and of an editor is told and set", arguments: [false, true])
    func textSelectionBothWays(inEditor: Bool) async throws {
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        defer { reconciler.unmount() }
        let text = "a🙂 word"
        var selection: TextSelection?
        let binding = Binding<TextSelection?>(get: { selection }, set: { selection = $0 })
        @MainActor @ViewBuilder func root() -> some View {
            if inEditor { TextEditor(text: .constant(text), selection: binding) } else { TextField("f", text: .constant(text), selection: binding) }
        }
        reconciler.mount(root())
        await backend.withLiveTestWindow(width: 300, height: 200) {
            @MainActor func settle() async {
                for _ in 0..<8 {
                    GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                    reconciler.flushIfNeeded()
                    try? await Task.sleep(for: .milliseconds(17))
                }
            }
            await settle()
            guard let field = backend.liveWidgets.first(where: { $0.value.kind == (inEditor ? .textEditor : .textField) })?.key else { Issue.record("no field"); return }
            backend.selectLiveText(of: field, 1..<2)
            await settle()
            #expect(selection == TextSelection(range: text.range(of: "🙂")!))
            selection = TextSelection(range: text.range(of: "word")!)
            reconciler.mount(root())
            await settle()
            let now = backend.liveWidgets.first { $0.value.kind == (inEditor ? .textEditor : .textField) }!.key
            #expect(backend.liveTextSelection(of: now) == 3..<7)
            #expect(selection == TextSelection(range: text.range(of: "word")!))
        }
    }

    @Test("Control-C copies, Return searches, and held keys are told")
    func focusAndCommands() async throws {
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let system = _Clipboard.system
        _Clipboard.system = InMemoryClipboard()
        defer { _Clipboard.system = system; _HeldModifierKeys.shared.keys = [] }
        let reconciler = Reconciler(backend: backend)
        defer { reconciler.unmount() }
        var searches = 0
        reconciler.mount(VStack {
            Text(verbatim: "card").modifierKeyAlternate(.option) { Text(verbatim: "other") }.copyable(["copied"])
            Text(verbatim: "content").searchable(text: .constant("")).onSubmit(of: .search) { searches += 1 }
        })
        await backend.withLiveTestWindow(width: 400, height: 400) {
            @MainActor func settle() async {
                for _ in 0..<8 {
                    GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                    reconciler.flushIfNeeded()
                    try? await Task.sleep(for: .milliseconds(17))
                }
            }
            await settle()
            let group = backend.liveWidgets.first { $0.value.properties.gestureKind == "keyPress" }?.key
            let bar = backend.liveWidgets.first { $0.value.kind == .searchBar }?.key
            guard let group, let bar else { Issue.record("no views"); return }
            #expect(!backend.emitNativeKeyPress(for: group, keyval: 0x63))
            #expect(backend.emitNativeKeyPress(for: group, keyval: 0x63, state: 4))
            await _Clipboard.finishCopying()
            #expect(_Clipboard.system.getString() == "copied")
            backend.emitSearchSubmit(for: bar)
            #expect(searches == 1)
            backend.emitHeldModifiers(state: 8, around: group)
            await settle()
            #expect(backend.liveWidgets.values.contains { $0.properties.text == "other" })
        }
    }

    // Measured in SwiftUI on macOS 27.3.
    @Test("A view that fills leaves a Spacer only its least length")
    func spacerYields() async throws {
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        defer { reconciler.unmount() }
        reconciler.mount(VStack {
            VStack(spacing: 0) { Color.red; Spacer(minLength: 0) }.frame(width: 40, height: 100)
            VStack(spacing: 0) { Color.red; Spacer(minLength: 20) }.frame(width: 40, height: 100)
            VStack(spacing: 0) { Color.red; Color.blue; Spacer(minLength: 0) }.frame(width: 40, height: 100)
            HStack(spacing: 0) { TextField("", text: .constant("")); Spacer(minLength: 0) }.frame(width: 200)
        })
        await backend.withLiveTestWindow(width: 400, height: 600) {
            for _ in 0..<12 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
            }
            @MainActor func sizes(_ kind: WidgetKind) -> [CGSize] {
                backend.liveWidgets.filter { $0.value.kind == kind }.keys.sorted { $0.rawValue < $1.rawValue }.map { backend.liveSize(of: $0) }
            }
            let heights = sizes(.color).map(\.height)
            #expect(heights == [100, 80, 50, 50], "\(heights)")
            // An entry tells its width without its padding, so the spacer beside it is looked at.
            #expect(sizes(.spacer).last?.width == 0 && sizes(.spacer).map(\.height).prefix(3) == [0, 20, 0], "\(sizes(.spacer))")
        }
    }

    @Test("Rows of a list and of a section keep the row spacing, and lines have the color asked for")
    func rowSpacingAndTint() async throws {
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        defer { reconciler.unmount() }
        let blue = Color(red: 0, green: 0, blue: 1)
        reconciler.mount(List {
            ForEach(0..<2, id: \.self) { _ in Color(red: 1, green: 0, blue: 0).frame(height: 30).listRowInsets(EdgeInsets()).listRowSeparatorTint(blue) }
        }
        .listStyle(.insetGrouped).listRowSpacing(20))
        await backend.withLiveTestWindow(width: 200, height: 200) {
            for _ in 0..<15 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
            }
            let list = backend.liveWidgets.first { $0.value.kind == .list }!.key
            let colors = (0..<100).map { backend.liveColor(of: list, x: 0.5, y: (Double($0) + 0.5) / Double(backend.liveSize(of: list).height)) }
            let red = colors.indices.filter { colors[$0] == 0xFF0000 }
            #expect(colors.contains(0x0000FF), "\(colors.map { String($0 ?? 0, radix: 16) })")
            let second = zip(red, red.dropFirst()).first { $1 - $0 > 5 }
            #expect(second.map { (20...22).contains($1 - $0 - 1) } == true, "\(red)")
        }
    }

    @Test("A scroll target behavior of the app's own, visible targets, and hidden scroll bars")
    func ownScrollBehavior() async throws {
        struct Every70: ScrollTargetBehavior {
            let seen: Seen
            func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {
                seen.velocities.append(context.velocity.dy)
                seen.axes = context.axes
                target.rect.origin.y = (target.rect.minY / 70).rounded(.up) * 70
            }
        }
        final class Seen { var velocities: [CGFloat] = []; var axes: Axis.Set = []; var ids: [[Int]] = [] }
        let seen = Seen()
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(ScrollView {
            VStack(spacing: 0) { ForEach(0..<40, id: \.self) { _ in Color.red.frame(height: 50) } }.scrollTargetLayout()
        }
        .scrollTargetBehavior(Every70(seen: seen))
        .onScrollTargetVisibilityChange(idType: Int.self, threshold: 0.8) { seen.ids.append($0) }
        .scrollIndicators(.hidden))
        @MainActor func settle(_ rounds: Int = 20) async {
            for _ in 0..<rounds {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
            }
        }
        await backend.withLiveTestWindow(width: 300, height: 200) {
            await settle()
            let scroller = backend.liveWidgets.first { $0.value.kind == .scrollView }!.key
            #expect(seen.velocities.isEmpty, "nothing scrolled")
            #expect(seen.ids.last == [0, 1, 2, 3], "\(seen.ids)")
            #expect(tepui_widget_has_css_class_named(backend.nativePointers[scroller]!, "tepui-no-bars") != 0)
            backend.scrollLive(scroller, to: 150)
            await settle(60)
            #expect(abs(backend.liveScrollOffset(for: scroller) - 210) < 2, "\(backend.liveScrollOffset(for: scroller))")
            #expect(seen.velocities.count == 1 && seen.velocities[0] > 0 && seen.axes == .vertical, "\(seen.velocities) \(seen.axes)")
            #expect(seen.ids.last == [4, 5, 6, 7], "80 percent of row 4 shows: \(seen.ids)")
        }
    }

    @Test("onScrollGeometryChange follows a scroll view", arguments: [false, true])
    func scrollGeometry(isLazy: Bool) async throws {
        final class Seen { var last: ScrollGeometry?; var count = 0; var phases: [ScrollPhase] = [] }
        let seen = Seen()
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(ScrollView {
            if isLazy {
                LazyVStack(spacing: 0) { ForEach(0..<100, id: \.self) { _ in Color.red.frame(height: 20) } }
            } else {
                VStack(spacing: 0) { ForEach(0..<100, id: \.self) { _ in Color.red.frame(height: 20) } }
            }
        }
        .onScrollGeometryChange(for: ScrollGeometry.self, of: { $0 }) { _, new in seen.last = new; seen.count += 1 }
        .onScrollPhaseChange { _, new in seen.phases.append(new) })
        @MainActor func settle() async {
            for _ in 0..<12 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                reconciler.flushIfNeeded()
                try? await Task.sleep(for: .milliseconds(17))
            }
        }
        await backend.withLiveTestWindow(width: 300, height: 200) {
            await settle()
            #expect(seen.last?.contentOffset == .zero && seen.last?.containerSize == CGSize(width: 300, height: 200), "\(seen.last as Any)")
            #expect(abs((seen.last?.contentSize.height ?? 0) - 2000) < (isLazy ? 400 : 1))
            #expect(seen.phases.isEmpty, "nothing scrolled")
            let scroller = backend.liveWidgets.first { $0.value.kind == .scrollView }!.key
            backend.scrollLive(scroller, to: 150)
            await settle()
            await settle()
            #expect(seen.phases == [.interacting, .idle])
            #expect(seen.last?.contentOffset.y == 150 && seen.last?.visibleRect.minY == 150, "\(seen.last as Any)")
            let count = seen.count
            await settle()
            #expect(seen.count == count, "nothing moved")
        }
    }

    @Test("A style of the app shows a pressed button")
    func pressedButton() async throws {
        struct Pressing: ButtonStyle {
            func makeBody(configuration: Configuration) -> some View {
                (configuration.isPressed ? Color(red: 1, green: 0, blue: 0) : Color(red: 0, green: 0, blue: 1)).frame(width: 80, height: 40)
            }
        }
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(VStack { Button("go") {}.buttonStyle(Pressing()) })
        let button = try #require(backend.liveWidgets.first { $0.value.kind == .button }?.key)
        await backend.withLiveTestWindow(width: 300, height: 200) {
            @MainActor func color() async -> Int? {
                for _ in 0..<8 {
                    GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                    reconciler.flushIfNeeded()
                    try? await Task.sleep(for: .milliseconds(17))
                }
                return backend.liveColor(of: button, x: 0.5, y: 0.5)
            }
            for isPressed in [false, true, false, true] {
                backend.setLivePressed(button, isPressed)
                #expect(await color() == (isPressed ? 0xFF0000 : 0x0000FF))
            }
        }
    }

    @Observable @MainActor fileprivate final class Presence { var shows = false }

    private struct Slider: View {
        let presence: Presence
        var body: some View {
            ZStack {
                Color(red: 0, green: 0, blue: 1)
                if presence.shows { Color(red: 1, green: 0, blue: 0).transition(.move(edge: .trailing)) }
            }
            .frame(width: 200, height: 40)
        }
    }

    @Test("A view comes and goes with its transition")
    func transitionFrames() async throws {
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        var time = 10.0
        reconciler.animator.isAutomatic = false
        reconciler.animator.clock = { time }
        let presence = Presence()
        reconciler.mount(VStack { Slider(presence: presence) })
        let stack = try #require(backend.liveWidgets.first { $0.value.kind == .zStack }?.key)
        await backend.withLiveTestWindow(width: 300, height: 200) {
            @MainActor func colors(after seconds: Double) async -> [Int?] {
                time += seconds
                for _ in 0..<8 {
                    reconciler.animator.showFrame()
                    GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                    reconciler.flushIfNeeded()
                    try? await Task.sleep(for: .milliseconds(17))
                }
                return [0.1, 0.9].map { backend.liveColor(of: stack, x: $0, y: 0.5) }
            }
            let red = 0xFF0000, blue = 0x0000FF
            #expect(await colors(after: 0) == [blue, blue])
            withAnimation(.linear(duration: 1)) { presence.shows.toggle() }
            reconciler.flushIfNeeded()
            #expect(await colors(after: 0.5) == [blue, red])
            #expect(await colors(after: 1) == [red, red])
            withAnimation(.linear(duration: 1)) { presence.shows.toggle() }
            reconciler.flushIfNeeded()
            #expect(await colors(after: 0.5) == [blue, red], "on its way out")
            #expect(await colors(after: 1) == [blue, blue])
        }
    }

    /// Comes from the left and leaves to the right.
    private struct Passing: Transition {
        func body(content: Content, phase: TransitionPhase) -> some View { content.offset(x: 200 * phase.value) }
    }

    /// Moves by a part of its own width.
    private struct Push: GeometryEffect {
        var part: Double
        var animatableData: Double {
            get { part }
            set { part = newValue }
        }
        func effectValue(size: CGSize) -> ProjectionTransform { ProjectionTransform(CGAffineTransform(translationX: size.width * part, y: 0)) }
    }

    private struct OwnMotion: View {
        let presence: Presence
        var body: some View {
            VStack(spacing: 0) {
                ZStack {
                    Color(red: 0, green: 0, blue: 1)
                    if presence.shows { Color(red: 1, green: 0, blue: 0).transition(Passing()) }
                }
                .frame(width: 200, height: 40).clipped().accessibilityIdentifier("passing")
                ZStack {
                    Color(red: 0, green: 0, blue: 1)
                    Color(red: 1, green: 0, blue: 0).modifier(Push(part: presence.shows ? 1 : 0))
                }
                .frame(width: 200, height: 40).clipped().accessibilityIdentifier("pushed")
            }
        }
    }

    @Test("Cells of a lazy grid are where their GridItem says, and a section is as wide as the grid")
    func gridCellPlaces() async throws {
        struct Cells: View {
            var body: some View {
                LazyVGrid(columns: [GridItem(.flexible(), alignment: .leading), GridItem(), GridItem(.flexible(), alignment: .trailing)], spacing: 0) {
                    ForEach(0..<3) { Color.red.frame(width: 20, height: 20).accessibilityIdentifier("cell \($0)") }
                    Section { Color.red.frame(height: 20).accessibilityIdentifier("row") } header: { Color.red.frame(height: 20).accessibilityIdentifier("header") }
                }
                .frame(width: 300)
            }
        }
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Cells())
        await backend.withLiveTestWindow(width: 300, height: 200) {
            @MainActor func place(_ name: String) -> [Double] {
                guard let cell = backend.liveWidgets.first(where: { $0.value.properties.accessibilityIdentifier == name })?.key else { return [] }
                return [backend.liveLeft(of: cell) ?? -1, backend.liveSize(of: cell).width]
            }
            let names = ["cell 0", "cell 1", "cell 2", "header", "row"]
            let expected: [[Double]] = [[0, 20], [140, 20], [280, 20], [0, 300], [0, 100]]
            for _ in 0..<120 where names.map(place) != expected {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                try? await Task.sleep(for: .milliseconds(10))
            }
            #expect(names.map(place) == expected, "\(names.map(place))")
        }
        reconciler.unmount()
    }

    @Test("Headers and footers of sections stay in view while their section is")
    func pinnedSectionParts() async throws {
        struct Sections: View {
            var body: some View {
                ScrollView {
                    LazyVStack(spacing: 0, pinnedViews: [.sectionHeaders, .sectionFooters]) {
                        ForEach(0..<3) { index in
                            Section {
                                Button("Row \(index)") {}.frame(maxWidth: .infinity).frame(height: 400)
                            } header: {
                                Text("Header \(index)").frame(maxWidth: .infinity, minHeight: 40, maxHeight: 40).background(Color(red: 1, green: 0, blue: 0))
                            } footer: {
                                Color(red: 0, green: 0, blue: 1).frame(height: 20)
                            }
                        }
                    }
                }
            }
        }
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Sections())
        let scroll = try #require(backend.liveWidgets.first { $0.value.kind == .scrollView }?.key)
        await backend.withLiveTestWindow(width: 300, height: 200) {
            @MainActor func colors(at offset: Double, _ expected: [String]) async -> [String] {
                backend.scrollLive(scroll, to: offset)
                var seen: [String] = []
                for _ in 0..<120 where seen != expected {
                    GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                    try? await Task.sleep(for: .milliseconds(10))
                    seen = [5, 35, 60, 170, 195].map { y in
                        switch backend.liveColor(of: scroll, x: 0.02, y: Double(y) / 200) {
                        case 0xFF0000: "red"
                        case 0x0000FF: "blue"
                        default: "other"
                        }
                    }
                }
                return seen
            }
            // Each section is 460 high: a header of 40, a row of 400 and a footer of 20.
            for (offset, expected) in [
                (0, ["red", "red", "other", "other", "blue"]),
                (200, ["red", "red", "other", "other", "blue"]),
                // 40 of the first section are left: its footer has pushed half of its header out.
                (420, ["red", "blue", "red", "other", "blue"]),
                (460, ["red", "red", "other", "other", "blue"]),
                (0, ["red", "red", "other", "other", "blue"]),
            ] as [(Double, [String])] {
                #expect(await colors(at: offset, expected) == expected, "at \(offset)")
            }
        }
        reconciler.unmount()
    }

    @Test("The tabs of a window show what the app says, and tell it what a person wants")
    func windowTabs() async throws {
        struct Editor: View {
            @State private var notes = ["Alpha", "Beta", "Gamma"]
            @State private var selected = "Alpha"
            var body: some View {
                VStack {
                    Text("Shows \(selected)")
                    Text("Order \(notes.joined(separator: " "))")
                }
                .windowTabs(
                    (notes + ["Locked"]).map { WindowTab(id: $0, title: $0, isClosable: $0 != "Alpha") },
                    selection: Binding(get: { selected }, set: { if $0 != "Locked" { selected = $0 } }),
                    add: { notes.append("New"); selected = "New" },
                    close: { note in
                        notes.removeAll { $0 == note }
                        if selected == note { selected = notes.last! }
                    },
                    move: { note, index in
                        notes.removeAll { $0 == note }
                        notes.insert(note, at: min(index, notes.count))
                    }
                )
            }
        }
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Editor())
        let strip = try #require(backend.liveWidgets.first { $0.value.properties.windowTabs != nil }?.key)
        await backend.withLiveTestWindow(width: 600, height: 300) {
            @MainActor func after(_ action: GTK4AdwaitaBackend.WindowTabAction?) async -> String {
                if let action { backend.emitWindowTabAction(action, for: strip) }
                for _ in 0..<12 {
                    GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                    reconciler.flushIfNeeded()
                    try? await Task.sleep(for: .milliseconds(10))
                }
                return backend.liveWindowTabs(of: strip)
            }
            @MainActor func shows(_ text: String) -> Bool { backend.liveWidgets.values.contains { $0.properties.text == text } }
            #expect(await after(nil) == "[Alpha] Beta Gamma Locked +, 1 fixed")
            #expect(await after(.choose(1)) == "Alpha [Beta] Gamma Locked +, 1 fixed" && shows("Shows Beta"))
            #expect(await after(.choose(3)) == "Alpha [Beta] Gamma Locked +, 1 fixed", "the app won't have it")
            #expect(await after(.move(1, to: 0)) == "[Beta] Alpha Gamma Locked +, 1 fixed" && shows("Order Beta Alpha Gamma"))
            #expect(await after(.close(1)) == "[Beta] Alpha Gamma Locked +, 1 fixed", "it can't be closed")
            #expect(await after(.close(0)) == "Alpha [Gamma] Locked +, 1 fixed" && shows("Shows Gamma"))
            #expect(await after(.add) == "Alpha Gamma [New] Locked +, 1 fixed" && shows("Shows New"))
            #expect(backend.liveSize(of: strip).width == 600)
        }
        reconciler.unmount()
    }

    @Test("Two fingers that turn give an angle, also beyond half a turn")
    func rotationGesture() throws {
        final class Log: @unchecked Sendable { var values: [String] = [] }
        let session = GTK4HarnessSession(title: "Rotation", width: 200, height: 200)
        defer { session.close() }
        guard session.backend.isLiveDisplayActive else { return }
        let log = Log()
        session.mountAndPresent(Color.red.gesture(
            RotateGesture().onChanged { log.values.append("\(Int($0.rotation.degrees.rounded()))") }
                .onEnded { log.values.append("end \(Int($0.rotation.degrees.rounded()))") }
        ))
        session.pump(ticks: 10)
        let host = try #require(session.backend.liveWidgets.first { $0.value.properties.gestureKind == "magnification" }?.key)
        session.backend.emitNativeRotation(for: host, [0.5 * .pi, 0.9 * .pi, -0.9 * .pi])
        #expect(log.values == ["90", "162", "198", "end 198"])
        log.values = []
        session.backend.emitNativeRotation(for: host, [-0.25 * .pi])
        #expect(log.values == ["-45", "end -45"], "from the start again")
    }

    @Test("A transition and a geometry effect of an app's own move their views")
    func ownMotion() async throws {
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let reconciler = Reconciler(backend: backend)
        var time = 10.0
        reconciler.animator.isAutomatic = false
        reconciler.animator.clock = { time }
        let presence = Presence()
        reconciler.mount(VStack { OwnMotion(presence: presence) })
        await backend.withLiveTestWindow(width: 300, height: 200) {
            /// The colors of the transition, then of the effect. The clock stands still, but GTK lays out in its own time.
            @MainActor func colors(after seconds: Double, until expected: [Int?]) async -> [Int?] {
                time += seconds
                var colors: [Int?] = []
                for frame in 0..<120 where frame < 8 || colors != expected {
                    reconciler.animator.showFrame()
                    GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                    reconciler.flushIfNeeded()
                    try? await Task.sleep(for: .milliseconds(17))
                    colors = ["passing", "pushed"].flatMap { name -> [Int?] in
                        guard let handle = backend.liveWidgets.first(where: { $0.value.properties.accessibilityIdentifier == name })?.key else { return [nil] }
                        return [0.1, 0.9].map { backend.liveColor(of: handle, x: $0, y: 0.5) }
                    }
                }
                return colors
            }
            @MainActor func expect(_ expected: [Int?], after seconds: Double, _ comment: Comment? = nil) async {
                let colors = await colors(after: seconds, until: expected)
                #expect(colors == expected, comment)
            }
            let red = 0xFF0000, blue = 0x0000FF
            await expect([blue, blue, red, red], after: 0)
            withAnimation(.linear(duration: 1)) { presence.shows.toggle() }
            reconciler.flushIfNeeded()
            await expect([red, blue, blue, red], after: 0.5)
            await expect([red, red, blue, blue], after: 1)
            withAnimation(.linear(duration: 1)) { presence.shows.toggle() }
            reconciler.flushIfNeeded()
            await expect([blue, red, blue, red], after: 0.5, "on its way out")
            await expect([blue, blue, red, red], after: 1)
        }
    }

    @Test("Colors, shapes and gradients fill the room that stacks have for them")
    func fillingViews() async {
        func named(_ view: some View, _ name: String) -> some View { view.accessibilityIdentifier(name) }
        /// The sizes in a window of 300 x 200.
        func sizes(_ view: some View) async -> [String: CGSize]? {
            let backend = GTK4AdwaitaBackend()
            guard backend.isLiveDisplayActive else { return nil }
            let reconciler = Reconciler(backend: backend)
            reconciler.mount(view)
            var result: [String: CGSize] = [:]
            await backend.withLiveTestWindow(width: 300, height: 200) {
                for _ in 0..<12 {
                    GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                    reconciler.flushIfNeeded()
                    try? await Task.sleep(for: .milliseconds(17))
                }
                for (handle, descriptor) in backend.liveWidgets {
                    if let name = descriptor.properties.accessibilityIdentifier { result[name] = backend.liveSize(of: handle) }
                }
            }
            return result
        }
        let gradient = LinearGradient(colors: [.red, .blue], startPoint: .top, endPoint: .bottom)
        guard let column = await sizes(VStack(spacing: 0) { named(Color.red, "a"); named(gradient, "b") }) else { return }
        #expect(column == ["a": CGSize(width: 300, height: 100), "b": CGSize(width: 300, height: 100)])

        let row = await sizes(HStack(spacing: 0) { named(Color.red, "a"); named(Rectangle().fill(.blue), "b") })
        #expect(row == ["a": CGSize(width: 150, height: 200), "b": CGSize(width: 150, height: 200)])

        let lines = await sizes(HStack(spacing: 0) {
            named(Color.red.frame(width: 4), "vertical")
            VStack(spacing: 0) { named(Color.red.frame(height: 4), "horizontal"); named(Color.blue, "rest") }
        })
        #expect(lines == [
            "vertical": CGSize(width: 4, height: 200), "horizontal": CGSize(width: 296, height: 4), "rest": CGSize(width: 296, height: 196),
        ])

        // What is behind or in front of a view doesn't make it larger.
        let backdrops = await sizes(VStack {
            named(Text("x").background { Color.red }, "background")
            named(Text("x").overlay { Rectangle().stroke(.red) }, "overlay")
            named(Text("x"), "text")
        })
        #expect(backdrops?["background"] == backdrops?["text"] && backdrops?["overlay"] == backdrops?["text"])
    }

    /// The colors are the ones that Apple's SwiftUI draws at these places.
    @Test("Gradients fill and outline shapes, and shapes may leave their frame")
    func shapePaints() throws {
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let red = Color(red: 1, green: 0, blue: 0), blue = Color(red: 0, green: 0, blue: 1), colors = [red, blue]
        /// Red, blue and opacity at places of a view of 100 x 60.
        func look(_ view: some View, _ places: (Int, Int)...) throws -> [[Int]] {
            let image = try #require(ImageRenderer(content: view.frame(width: 100, height: 60)).cgImage)
            #expect(image.width == 100 && image.height == 60)
            return places.map { place in
                let at = (place.1 * image.width + place.0) * 4
                return [Int(image.rgbaData[at]), Int(image.rgbaData[at + 2]), Int(image.rgbaData[at + 3])]
            }
        }
        func isNear(_ a: [[Int]], _ b: [[Int]]) -> Bool { a.count == b.count && zip(a, b).allSatisfy { zip($0, $1).allSatisfy { abs($0 - $1) <= 6 } } }
        func check() throws {
            let half = try look(AngularGradient(colors: colors, center: .center, startAngle: .zero, endAngle: .degrees(180)), (90, 32), (50, 55), (10, 28), (46, 5), (54, 5))
            #expect(isNear(half, [[253, 2, 255], [128, 128, 255], [0, 255, 255], [0, 255, 255], [255, 0, 255]]), "\(half)")
            let ellipse = try look(EllipticalGradient(colors: colors), (50, 30), (75, 30), (50, 45), (99, 59))
            #expect(isNear(ellipse, [[253, 2, 255], [128, 128, 255], [128, 128, 255], [0, 255, 255]]), "\(ellipse)")
            let across = LinearGradient(colors: colors, startPoint: .leading, endPoint: .trailing)
            let line = try look(Rectangle().stroke(across, lineWidth: 10), (2, 30), (50, 3), (97, 30), (50, 30))
            #expect(isNear(line, [[250, 5, 255], [127, 128, 255], [6, 249, 255], [0, 0, 0]]), "\(line)")
            let ring = try look(Circle().stroke(AngularGradient(colors: colors, center: .center), lineWidth: 10), (75, 32), (50, 55), (75, 27), (50, 30))
            #expect(isNear([ring[0], ring[1], ring[2]], [[251, 4, 255], [191, 64, 255], [5, 250, 255]]) && ring[3][2] == 0, "\(ring)")
            let hole = Path { $0.addRect(CGRect(x: 0, y: 0, width: 100, height: 60)); $0.addRect(CGRect(x: 40, y: 20, width: 20, height: 20)) }
            #expect(try look(hole.fill(red, style: FillStyle(eoFill: true)), (10, 10), (50, 30)) == [[255, 0, 255], [0, 0, 0]])
            #expect(try look(Rectangle().inset(by: 10).fill(red), (5, 30), (12, 30)) == [[0, 0, 0], [255, 0, 255]])
            let moved = HStack(spacing: 0) { Rectangle().offset(x: 20).fill(red).frame(width: 40); Color.clear }
            let places = try look(moved, (10, 30), (30, 30), (55, 30), (65, 30))
            #expect(places == [[0, 0, 0], [255, 0, 255], [255, 0, 255], [0, 0, 0]], "\(places)")
            let inner = ConcentricRectangle().fill(red).containerShape(RoundedRectangle(cornerRadius: 30))
            #expect(try look(inner, (5, 5), (12, 12)) == [[0, 0, 0], [255, 0, 255]])
        }
        try check()
    }

    @Test("Corners follow the container's, also when they move in it")
    func containerCorners() async throws {
        struct Boxes: View {
            let margin: CGFloat
            func box(_ name: String, @ViewBuilder _ inner: () -> some View) -> some View {
                inner().padding(margin).frame(width: 200, height: 200).background(.white).containerShape(.rect(cornerRadius: 60)).accessibilityIdentifier(name)
            }
            var body: some View {
                let red = Color(red: 1, green: 0, blue: 0)
                HStack(spacing: 0) {
                    box("filled") { ConcentricRectangle().fill(red) }
                    box("clipped") { red.clipShape(ConcentricRectangle()) }
                    box("relative") { ContainerRelativeShape().fill(red) }
                }
            }
        }
        for (margin, inside, outside) in [(CGFloat(40), 48.0, 42.0), (10, 30, 20)] {
            let backend = GTK4AdwaitaBackend()
            guard backend.isLiveDisplayActive else { return }
            let reconciler = Reconciler(backend: backend)
            reconciler.mount(Boxes(margin: margin))
            await backend.withLiveTestWindow(width: 600, height: 200) {
                for _ in 0..<25 {
                    GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                    reconciler.flushIfNeeded()
                    try? await Task.sleep(for: .milliseconds(17))
                }
                for name in ["filled", "clipped", "relative"] {
                    guard let box = backend.liveWidgets.first(where: { $0.value.properties.accessibilityIdentifier == name })?.key else {
                        Issue.record("no \(name)"); continue
                    }
                    #expect(backend.liveColor(of: box, x: inside / 200, y: inside / 200) == 0xFF0000, "\(name) \(margin)")
                    #expect(backend.liveColor(of: box, x: outside / 200, y: outside / 200) == 0xFFFFFF, "\(name) \(margin)")
                }
            }
            reconciler.unmount()
        }
    }

    @Test("A canvas draws views as symbols, at the sizes and places of Apple's")
    func liveCanvasSymbols() async throws {
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        let red = Color(red: 1, green: 0, blue: 0), green = Color(red: 0, green: 1, blue: 0)
        var sizes: [String: CGSize] = [:]
        let canvas = Canvas { context, _ in
            for id in ["color", "text", "box", "long", "circle", "padded", "none"] { sizes[id] = context.resolveSymbol(id: id)?.size }
            guard let box = context.resolveSymbol(id: "box"), let moved = context.resolveSymbol(id: "moved") else { return }
            context.draw(box, at: CGPoint(x: 100, y: 50))
            context.draw(box, at: .zero, anchor: .topLeading)
            context.draw(moved, at: CGPoint(x: 40, y: 80))
            var half = context
            half.opacity = 0.5
            half.draw(box, in: CGRect(x: 150, y: 0, width: 40, height: 40))
            half.opacity = 1
            half.translateBy(x: 150, y: 50)
            half.scaleBy(x: 2, y: 4)
            half.draw(box, at: .zero, anchor: .topLeading)
        } symbols: {
            red.tag("color")
            Text(verbatim: "Hello").tag("text")
            red.frame(width: 20, height: 10).tag("box")
            Text(verbatim: String(repeating: "long text ", count: 20)).tag("long")
            Circle().tag("circle")
            red.frame(width: 20, height: 10).tag("padded").padding(10)
            green.frame(width: 10, height: 10).offset(x: 10).tag("moved")
        }.frame(width: 200, height: 100)
        func check() throws {
            let image = try #require(ImageRenderer(content: canvas).cgImage)
            #expect(sizes["color"] == CGSize(width: 200, height: 100), "\(sizes)")
            #expect(sizes["box"] == CGSize(width: 20, height: 10) && sizes["padded"] == CGSize(width: 40, height: 30), "\(sizes)")
            #expect(sizes["circle"]?.height == 100, "\(sizes)")
            #expect(sizes["none"] == nil && (sizes["text"]?.width ?? 0) > 20 && (sizes["text"]?.width ?? 0) < 60, "\(sizes)")
            #expect((sizes["long"]?.width ?? 0) <= 200 && (sizes["long"]?.height ?? 0) > 40, "\(sizes)")
            func look(_ x: Int, _ y: Int) -> [Int] { let at = (y * image.width + x) * 4; return image.rgbaData[at..<(at + 4)].map(Int.init) }
            for (x, y) in [(100, 50), (91, 46), (108, 53), (1, 1), (18, 8), (151, 52), (188, 88)] { #expect(look(x, y) == [255, 0, 0, 255], "\(x), \(y): \(look(x, y))") }
            for (x, y) in [(88, 46), (112, 50), (22, 5), (43, 80), (148, 60), (192, 60), (170, 92)] { #expect(look(x, y)[3] == 0, "\(x), \(y): \(look(x, y))") }
            for (x, y) in [(47, 78), (53, 82)] { #expect(look(x, y) == [0, 255, 0, 255], "what is drawn beside the view's place: \(look(x, y))") }
            let half = look(170, 20)
            #expect(half[0] == 255 && abs(half[3] - 128) <= 2, "\(half)")
        }
        try check() // without a window
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(canvas)
        var failure: (any Error)?
        await backend.withLiveTestWindow(width: 200, height: 100) {
            do { try check() } catch { failure = error }
        }
        reconciler.unmount()
        if let failure { throw failure }
    }

    @Test("ImageRenderer draws the view, at its size and scale")
    func drawsOffScreen() async throws {
        let backend = GTK4AdwaitaBackend()
        guard backend.isLiveDisplayActive else { return }
        func pixel(_ image: CGImage, _ x: Int, _ y: Int) -> [UInt8] {
            Array(image.rgbaData[((y * image.width + x) * 4)..<((y * image.width + x) * 4 + 4)])
        }
        let red = Color(red: 1, green: 0, blue: 0), blue = Color(red: 0, green: 0, blue: 1)
        func check() throws {
            let renderer = ImageRenderer(content: HStack(spacing: 0) {
                red.frame(width: 20, height: 10)
                Circle().fill(blue).frame(width: 30, height: 10)
            })
            renderer.scale = 2
            let image = try #require(renderer.cgImage)
            #expect(image.width == 100 && image.height == 20)
            #expect(pixel(image, 10, 10) == [255, 0, 0, 255])
            #expect(pixel(image, 70, 10) == [0, 0, 255, 255], "a shape that is drawn at its size")
            #expect(pixel(image, 45, 10)[3] == 0, "nothing is transparent")
            renderer.isOpaque = true
            #expect(try pixel(#require(renderer.cgImage), 45, 10) == [0, 0, 0, 255])
            #expect(renderer.uiImage?.size == CGSize(width: 50, height: 10) && renderer.nsImage?.size == CGSize(width: 50, height: 10))
            var drawn: CGImage?
            renderer.render(rasterizationScale: 1) { size, draw in
                guard size == CGSize(width: 50, height: 10), let context = CGContext(
                    data: nil, width: 50, height: 10, bitsPerComponent: 8, bytesPerRow: 200,
                    space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                ) else { return }
                draw(context)
                drawn = context.makeImage()
            }
            #expect(try pixel(#require(drawn), 5, 5) == [255, 0, 0, 255])

            let filling = ImageRenderer(content: red)
            #expect(try #require(filling.cgImage).width == 10)
            filling.proposedSize = ProposedViewSize(width: 40, height: 30)
            let filled = try #require(filling.cgImage)
            #expect(filled.width == 40 && filled.height == 30 && pixel(filled, 39, 29) == [255, 0, 0, 255])

            let text = try #require(ImageRenderer(content: Text("Hello").foregroundStyle(red)).cgImage)
            #expect(text.width > 20 && text.width < 100 && text.height > 10 && text.height < 40)
            #expect((0..<text.width * text.height).contains { text.rgbaData[$0 * 4 + 3] == 255 && text.rgbaData[$0 * 4] == 255 })
            #expect(ImageRenderer(content: EmptyView()).cgImage == nil)
        }
        try check() // without a window
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Text("window"))
        var failure: (any Error)?
        await backend.withLiveTestWindow(width: 200, height: 100) {
            do { try check() } catch { failure = error }
            for _ in 0..<5 {
                GTK4MainQueueBridge.iteratePendingMainLoopEvents()
                try? await Task.sleep(for: .milliseconds(17))
            }
        }
        if let failure { throw failure }
    }
    #endif
}
