import StrataGTK
import Testing
@testable import StrataCore

@Suite("GTK4 + libadwaita Live Backend & Styling")
@MainActor
struct GTK4LiveBackendTests {

    @Test("GTK4StyleRenderer emits scoped CSS for font, foreground, and background modifiers")
    func cssRuleGeneration() {
        var props = WidgetProperties()
        props.font = Font.title.monospaced()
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

        #expect(css.hasPrefix(".strata-w-42 { "))
        #expect(css.contains("font-size: 28pt;"))
        #expect(css.contains("font-weight: 600;"))
        #expect(css.contains("font-family: monospace;"))
        #expect(css.contains("color: rgba("))
        #expect(css.contains("background-color: rgba(255, 255, 255, 1.0);"))
        #expect(css.contains("border: 2px solid rgba("))
        #expect(css.contains("border-radius: 8px;"))
        #expect(css.contains("box-shadow: 1px 2px 4px rgba("))
        #expect(css.contains("background-image: linear-gradient("))

        // Unstyled widget produces no CSS override so native Adwaita theme applies untouched
        let emptyCSS = GTK4StyleRenderer.cssRules(for: WidgetProperties(), handle: handle)
        #expect(emptyCSS.isEmpty)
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
        #expect(backend.liveWidgetTypeName(for: detailStack) == "GtkBox")

        let detailChildren = backend.children(of: detailStack)
        #expect(detailChildren.count == 4)
        let labelHandle = detailChildren[0]
        let buttonHandle = detailChildren[1]
        let switchHandle = detailChildren[2]
        let entryHandle = detailChildren[3]

        #expect(backend.liveWidgetTypeName(for: labelHandle) == "GtkLabel")
        #expect(backend.liveWidgetTypeName(for: buttonHandle) == "GtkButton")
        #expect(backend.liveWidgetTypeName(for: switchHandle) == "GtkSwitch")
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
    func liveGTK4DeepControls() {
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
        #expect(backend.liveWidgetTypeName(for: searchHandle) == "GtkSearchEntry")

        let stack = backend.children(of: searchHandle)[0]
        let controls = backend.children(of: stack)
        #expect(controls.count == 5)
        let statusLabel = controls[0]
        let pickerHandle = controls[1]
        let progressHandle = controls[2]
        let gaugeHandle = controls[3]
        let canvasHandle = controls[4]

        #expect(backend.liveWidgetTypeName(for: pickerHandle) == "GtkDropDown")
        #expect(backend.liveWidgetTypeName(for: progressHandle) == "GtkProgressBar")
        #expect(backend.liveWidgetTypeName(for: gaugeHandle) == "GtkLevelBar")
        #expect(backend.liveWidgetTypeName(for: canvasHandle) == "GtkDrawingArea")

        #expect(abs((backend.liveProgressFraction(for: progressHandle) ?? 0) - 0.75) < 0.01)
        #expect(abs((backend.liveLevelBarValue(for: gaugeHandle) ?? 0) - 60.0) < 0.01)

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
    #endif
}
