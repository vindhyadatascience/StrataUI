import Observation
import StrataAdaptive
import StrataCore

@Observable
@MainActor
final class CounterModel {
    var count: Int = 0
}

enum DemoSection: String, Hashable, Sendable {
    case counter
    case settings
}

struct CounterView: View {
    @State private var selectedSection: DemoSection = .counter
    @State private var step = 1
    var model: CounterModel

    private let destinations: [AdaptiveDestination<DemoSection>] = [
        AdaptiveDestination(id: .counter, title: "Counter", systemImage: "plus"),
        AdaptiveDestination(id: .settings, title: "Settings", systemImage: "gear"),
    ]

    var body: some View {
        AdaptiveShell(
            title: "StrataUI Demo",
            destinations: destinations,
            selection: $selectedSection
        ) { section in
            switch section {
            case .counter:
                VStack(alignment: .leading, spacing: 12) {
                    Text("Count: \(model.count)")
                        .font(.title)
                    AdaptiveActionBar(actions: [
                        AdaptiveAction(
                            id: "inc",
                            title: "Increment",
                            systemImage: "plus",
                            shortcut: KeyboardShortcutDescriptor(key: "+", modifiers: .command),
                            helpText: "Increase counter by step"
                        ) {
                            model.count += step
                        },
                        AdaptiveAction(
                            id: "reset",
                            title: "Reset",
                            shortcut: KeyboardShortcutDescriptor(key: "r", modifiers: .command)
                        ) {
                            model.count = 0
                        },
                    ])
                }
                .padding(16)
            case .settings:
                Text("Step size: \(step)")
                    .padding(16)
            }
        }
    }
}

@main
@MainActor
struct CounterDemoMain {
    static func main() {
        let model = CounterModel()
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)

        let window = WindowGroup("StrataUI Counter", id: "main") {
            CounterView(model: model)
        }
        window.mount(into: reconciler)

        print("Mounted root widget: \(String(describing: backend.rootHandle))")
        print("Initial widgets created: \(backend.stats.createCount)")

        if let incrementButton = backend.findWidgets(where: {
            $0.descriptor.kind == .button && $0.descriptor.properties.title == "Increment"
        }).first {
            backend.tap(incrementButton.handle)
            reconciler.flushIfNeeded()
        }

        if let countText = backend.findWidgets(where: {
            $0.descriptor.kind == .text && ($0.descriptor.properties.text?.hasPrefix("Count:") ?? false)
        }).first {
            print("After tap -> \(countText.descriptor.properties.text ?? "")")
            print("Minimal updates performed: \(backend.stats.updateCount)")
        }
    }
}
