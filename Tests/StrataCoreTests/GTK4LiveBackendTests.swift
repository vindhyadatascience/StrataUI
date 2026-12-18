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

        let handle = WidgetHandle(rawValue: 42)
        let css = GTK4StyleRenderer.cssRules(for: props, handle: handle)

        #expect(css.hasPrefix(".strata-w-42 { "))
        #expect(css.contains("font-size: 28pt;"))
        #expect(css.contains("font-weight: 600;"))
        #expect(css.contains("font-family: monospace;"))
        #expect(css.contains("color: rgba("))
        #expect(css.contains("background-color: rgba(255, 255, 255, 1.0);"))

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
    #endif
}
