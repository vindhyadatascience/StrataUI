@testable import TepCore
import Testing

private struct TextCaseApp: App {
    init() {}
    var body: some Scene {
        WindowGroup("Text case") {
            VStack {
                Text("Section").tracking(2)
                Text("As Written").textCase(nil)
                Text("Quiet").textCase(.lowercase)
            }
            .textCase(.uppercase)
            .kerning(1)
        }
    }
}

@Suite("Text case and letter spacing")
@MainActor
struct TextCaseTests {
    @Test("Containers pass them on, and a text's own setting wins")
    func ownSettingWins() {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(app: TextCaseApp())
        var spacing: [String: Double?] = [:]
        for widget in backend.widgets.values where widget.descriptor.kind == .text {
            spacing[widget.descriptor.properties.text ?? ""] = widget.descriptor.properties.tracking
        }
        #expect(spacing == ["SECTION": 2, "As Written": 1, "quiet": 1])
    }
}
