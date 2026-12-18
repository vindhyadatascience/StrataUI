import StrataAndroid
import StrataGTK
import StrataWinUI
import Testing
@testable import StrataCore

@Suite("Adaptive Navigation, Desktop Chrome & Backend Mappings")
@MainActor
struct NavigationAndDesktopTests {

    @Test("NavigationSplitView mounts sidebar and detail children cleanly")
    func navigationSplitView() {
        struct AdaptiveAppView: View {
            var body: some View {
                NavigationSplitView {
                    List {
                        Text("Projects")
                        Text("Saved")
                    }
                } detail: {
                    NavigationStack {
                        Text("Detail Content")
                            .navigationTitle("Overview")
                    }
                }
            }
        }

        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(AdaptiveAppView())

        let split = backend.findFirst(kind: .navigationSplitView)!
        #expect(split.children.count == 2)
        #expect(backend.widgets[split.children[0]]?.descriptor.kind == .list)
        #expect(backend.widgets[split.children[1]]?.descriptor.kind == .navigationStack)

        let detailText = backend.findWidgets { $0.descriptor.properties.text == "Detail Content" }.first!
        #expect(detailText.descriptor.properties.navigationTitle == "Overview")
    }

    @Test("Sheet presentation mounts modal content and wires Environment.dismiss")
    func sheetPresentationAndDismiss() {
        struct SheetBody: View {
            @Environment(\.dismiss) var dismiss
            var body: some View {
                Button("Close Sheet") {
                    dismiss()
                }
            }
        }

        struct HostView: View {
            @State private var showSheet = false
            var body: some View {
                Button("Open Sheet") {
                    showSheet = true
                }
                .sheet(isPresented: $showSheet) {
                    SheetBody()
                }
            }
        }

        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(HostView())

        let sheetContainer = backend.findFirst(kind: .sheet)!
        #expect(sheetContainer.descriptor.properties.isPresented == false)
        #expect(sheetContainer.children.count == 1)

        // Tap Open Sheet -> modal content mounts
        let openButton = backend.findWidgets { $0.descriptor.properties.title == "Open Sheet" }.first!
        backend.tap(openButton.handle)
        #expect(backend.widgets[sheetContainer.handle]?.descriptor.properties.isPresented == true)
        #expect(backend.widgets[sheetContainer.handle]?.children.count == 2)

        // Tap Close Sheet (invokes @Environment(\.dismiss)) -> modal content unmounts
        let closeButton = backend.findWidgets { $0.descriptor.properties.title == "Close Sheet" }.first!
        backend.tap(closeButton.handle)
        #expect(backend.widgets[sheetContainer.handle]?.descriptor.properties.isPresented == false)
        #expect(backend.widgets[sheetContainer.handle]?.children.count == 1)
    }

    @Test("Desktop WindowGroup commands and keyboard shortcuts are preserved in descriptors")
    func desktopCommandsAndShortcuts() {
        let menu = CommandMenuDescriptor(
            title: "File",
            items: [
                MenuCommandItem(
                    title: "New Window",
                    shortcut: KeyboardShortcutDescriptor(key: "n", modifiers: .command)
                )
            ]
        )

        let scene = WindowGroup("StrataApp", id: "workspace") {
            Button("Export") {}
                .keyboardShortcut("e", modifiers: [.command, .shift])
                .help("Export current figure")
                .accessibilityLabel("Export Figure")
        }.commands([menu])

        #expect(scene.id == "workspace")
        #expect(scene.commandMenus.count == 1)
        #expect(scene.commandMenus[0].items[0].shortcut?.key == "n")

        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        scene.mount(into: reconciler)

        let exportBtn = backend.findFirst(kind: .button)!
        #expect(exportBtn.descriptor.properties.keyboardShortcut == KeyboardShortcutDescriptor(key: "e", modifiers: [.command, .shift]))
        #expect(exportBtn.descriptor.properties.helpText == "Export current figure")
        #expect(exportBtn.descriptor.properties.accessibilityLabel == "Export Figure")
    }

    @Test("WinUI 3 and GTK4+libadwaita backends mount trees and map semantic controls & icons")
    func backendNativeMappingsAndMounting() {
        #expect(WinUI3Backend.nativeControlName(for: .navigationSplitView) == "Microsoft.UI.Xaml.Controls.NavigationView")
        #expect(WinUI3Backend.nativeControlName(for: .sheet) == "Microsoft.UI.Xaml.Controls.ContentDialog")
        #expect(WinUI3Backend.fluentIconGlyph(for: "magnifyingglass") == "\u{E721}")

        #expect(GTK4AdwaitaBackend.nativeWidgetName(for: .navigationSplitView) == "AdwNavigationSplitView")
        #expect(GTK4AdwaitaBackend.nativeWidgetName(for: .sheet) == "AdwDialog")
        #expect(GTK4AdwaitaBackend.freedesktopIconName(for: "magnifyingglass") == "system-search-symbolic")

        // Verify both backend implementations drive the reconciler end-to-end
        let winBackend = WinUI3Backend()
        let winReconciler = Reconciler(backend: winBackend)
        winReconciler.mount(VStack { Text("Hello Windows"); Button("OK") {} })
        #expect(winBackend.currentRoot != nil)
        #expect(winBackend.children(of: winBackend.currentRoot!).count == 2)

        let gtkBackend = GTK4AdwaitaBackend()
        let gtkReconciler = Reconciler(backend: gtkBackend)
        gtkReconciler.mount(VStack { Text("Hello Linux"); Button("OK") {} })
        #expect(gtkBackend.currentRoot != nil)
        #expect(gtkBackend.children(of: gtkBackend.currentRoot!).count == 2)
    }

    @Test("Android ComposeBackend batches mutations and dispatches JNI interaction callbacks")
    func androidComposeBackendMutationsAndEvents() {
        #expect(ComposeBackend.nativeComposableName(for: .navigationSplitView) == "androidx.compose.material3.adaptive.NavigationSuiteScaffold")
        #expect(ComposeBackend.nativeComposableName(for: .sheet) == "androidx.compose.material3.ModalBottomSheet")
        #expect(ComposeBackend.materialIconName(for: "magnifyingglass") == "search")

        struct TapCounter: View {
            @State private var count = 0
            var body: some View {
                VStack {
                    Text("Count: \(count)")
                    Button("Tap") { count += 1 }
                }
            }
        }

        let composeBackend = ComposeBackend()
        let reconciler = Reconciler(backend: composeBackend)
        reconciler.mount(TapCounter())

        let initialBatch = composeBackend.drainMutationBatch()
        // create VStack + create Text + create Button + setChildren + setRoot = 5 mutations
        #expect(initialBatch.count == 5)
        #expect(composeBackend.currentRoot != nil)

        // Dispatch click from Kotlin Compose side -> only the Text widget emits an update mutation!
        let buttonHandle = composeBackend.children(of: composeBackend.currentRoot!)[1]
        composeBackend.dispatchClick(handle: buttonHandle)

        let updateBatch = composeBackend.drainMutationBatch()
        #expect(updateBatch.count == 1)
        if case .update(_, let descriptor) = updateBatch[0] {
            #expect(descriptor.properties.text == "Count: 1")
        } else {
            Issue.record("Expected single .update mutation after click")
        }
    }
}
