import Observation
import Testing
@testable import StrataCore

private struct AccentTagKey: EnvironmentKey {
    static let defaultValue: String = "default-tag"
}

private extension EnvironmentValues {
    var accentTag: String {
        get { self[AccentTagKey.self] }
        set { self[AccentTagKey.self] = newValue }
    }
}

@Observable
@MainActor
private final class ObservedStore {
    var username: String = "Ada"
    var unreadCount: Int = 3
}

@Suite("State, Binding, Environment & @Observable")
@MainActor
struct StateAndObservationTests {

    @Test("@State persists across parent updates and drives two-way @Binding controls")
    func stateAndBindings() {
        struct SettingsForm: View {
            @State private var enabled = false
            @State private var query = "alpha"
            @State private var theme = "System"

            var body: some View {
                VStack {
                    Toggle("Enable Alerts", isOn: $enabled)
                    TextField("Search items", text: $query)
                    Picker("Theme", selection: $theme, options: [
                        ("System", "System"),
                        ("Light", "Light"),
                        ("Dark", "Dark"),
                    ])
                    Text("\(enabled ? "ON" : "OFF")|\(query)|\(theme)")
                }
            }
        }

        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(SettingsForm())

        let toggle = backend.findFirst(kind: .toggle)!
        let textField = backend.findFirst(kind: .textField)!
        let picker = backend.findFirst(kind: .picker)!
        let summary = backend.findFirst(kind: .text)!

        #expect(summary.descriptor.properties.text == "OFF|alpha|System")

        backend.setToggle(toggle.handle, isOn: true)
        #expect(backend.widgets[summary.handle]?.descriptor.properties.text == "ON|alpha|System")

        backend.enterText(textField.handle, text: "beta")
        #expect(backend.widgets[summary.handle]?.descriptor.properties.text == "ON|beta|System")

        backend.selectOption(picker.handle, index: 2)
        #expect(backend.widgets[summary.handle]?.descriptor.properties.text == "ON|beta|Dark")
    }

    @Test("@Environment propagates custom keys and .disabled() down the tree")
    func environmentPropagation() {
        struct EnvConsumer: View {
            @Environment(\.accentTag) var tag
            @Environment(\.colorScheme) var scheme
            @Environment(\.isEnabled) var isEnabled
            let onTap: @MainActor () -> Void

            var body: some View {
                VStack {
                    Text("\(tag)-\(scheme.rawValue)-\(isEnabled)")
                    Button("Go", action: onTap)
                }
            }
        }

        var tapped = false
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)

        reconciler.mount(
            EnvConsumer(onTap: { tapped = true })
                .environment(\.accentTag, "strata")
                .environment(\.colorScheme, .dark)
                .disabled(true)
        )

        let text = backend.findFirst(kind: .text)!
        let button = backend.findFirst(kind: .button)!
        #expect(text.descriptor.properties.text == "strata-dark-false")
        #expect(button.descriptor.properties.isDisabled == true)

        // Disabled button ignores tap
        backend.tap(button.handle)
        #expect(tapped == false)
    }

    @Test("@Observable tracks fine-grained property reads and re-renders only observing views")
    func observableTracking() {
        struct UserHeader: View {
            var store: ObservedStore
            var body: some View {
                Text("User: \(store.username)")
            }
        }

        struct UnreadBadge: View {
            var store: ObservedStore
            var body: some View {
                Text("Unread: \(store.unreadCount)")
            }
        }

        struct Dashboard: View {
            var store: ObservedStore
            var body: some View {
                HStack {
                    UserHeader(store: store)
                    UnreadBadge(store: store)
                }
            }
        }

        let store = ObservedStore()
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Dashboard(store: store))

        let userText = backend.findWidgets { $0.descriptor.properties.text == "User: Ada" }.first!
        let unreadText = backend.findWidgets { $0.descriptor.properties.text == "Unread: 3" }.first!

        backend.resetStats()

        // Mutate ONLY unreadCount -> only UnreadBadge updates!
        store.unreadCount = 4
        reconciler.flushIfNeeded()

        #expect(backend.stats.updateCount == 1)
        #expect(backend.widgets[userText.handle]?.descriptor.properties.text == "User: Ada")
        #expect(backend.widgets[unreadText.handle]?.descriptor.properties.text == "Unread: 4")

        // Mutate username next -> observation re-armed automatically!
        backend.resetStats()
        store.username = "Grace"
        reconciler.flushIfNeeded()

        #expect(backend.stats.updateCount == 1)
        #expect(backend.widgets[userText.handle]?.descriptor.properties.text == "User: Grace")
    }

    @Test("Coalesced flush batches multiple @State mutations into one render pass")
    func deferredFlushCoalescing() {
        struct MultiStepView: View {
            @State private var a = 0
            @State private var b = 0
            var body: some View {
                VStack {
                    Text("\(a)+\(b)")
                    Button("Bump Both") {
                        a += 1
                        b += 2
                    }
                }
            }
        }

        let backend = MockBackend(autoFlush: false)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(MultiStepView())

        let initialPasses = reconciler.renderPassCount
        let button = backend.findFirst(kind: .button)!
        let text = backend.findFirst(kind: .text)!

        backend.resetStats()
        backend.tap(button.handle)

        // Not yet flushed while autoFlush is false
        #expect(backend.widgets[text.handle]?.descriptor.properties.text == "0+0")

        backend.drainFlushes()
        #expect(reconciler.renderPassCount == initialPasses + 1)
        #expect(backend.stats.updateCount == 1)
        #expect(backend.widgets[text.handle]?.descriptor.properties.text == "1+2")
    }
}
