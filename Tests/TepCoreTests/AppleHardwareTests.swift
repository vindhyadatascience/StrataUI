import Foundation
import Testing
@testable import TepCore

@Suite("Names for Apple's hardware")
@MainActor
struct AppleHardwareTests {
    @Test("Modifiers for a pencil, a watch and Assistive Access leave a view as it is")
    func modifiers() throws {
        struct Drawing: View {
            @Environment(\.preferredPencilSqueezeAction) private var squeeze
            @Environment(\.isSceneCaptured) private var isCaptured

            var body: some View {
                Text(squeeze == .ignore && !isCaptured ? "nothing" : "something")
                    .onPencilDoubleTap { value in _ = value.hoverPose?.altitude }
                    .onPencilSqueeze { phase in if case .ended(let value) = phase { _ = value.hoverPose } }
                    .handGestureShortcut(.primaryAction)
                    .interactionActivityTrackingTag("drawing")
                    .assistiveAccessNavigationIcon(systemImage: "pencil")
            }
        }
        let backend = MockBackend(autoFlush: true)
        Reconciler(backend: backend).mount(Drawing())
        #expect(backend.findWidgets { $0.descriptor.properties.text == "nothing" }.count == 1)
    }

    @Test("The scene for Assistive Access is never the app's window")
    func scene() {
        @SceneBuilder var scenes: some Scene {
            AssistiveAccess { Text("simple") }
            WindowGroup("Main") { Text("main") }
        }
        var collected = _CollectedScenes()
        scenes._collectAllScenes(into: &collected)
        #expect(collected.primaryTitle == "Main" && collected.primaryView != nil)
    }
}
