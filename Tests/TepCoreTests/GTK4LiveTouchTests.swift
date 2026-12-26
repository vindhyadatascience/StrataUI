#if os(Linux) && canImport(CGTK4Adwaita)
import CGTK4Adwaita
import Testing
@testable import TepCore
@testable import TepGTK

extension GTK4LiveBackendTests {
    @Test("A button under an outline or a clear color gets the clicks, and one under a filled shape doesn't")
    func liveTouchesGoThroughOutlines() async throws {
        let box = RoundedRectangle(cornerRadius: 12)
        let cases: [(name: String, view: AnyView, isReached: Bool)] = [
            ("outline", AnyView(box.stroke(Color.primary.opacity(0.1), lineWidth: 0.5)), true),
            ("dashed", AnyView(Capsule().stroke(Color.red, style: StrokeStyle(lineWidth: 1, dash: [3]))), true),
            ("clear", AnyView(GeometryReader { _ in Color.clear }), true),
            ("filled", AnyView(box.fill(Color.red)), false),
        ]
        for (name, over, isReached) in cases {
            let backend = GTK4AdwaitaBackend(enableLiveDisplay: true)
            guard backend.isLiveDisplayActive else { return }
            let reconciler = Reconciler(backend: backend)
            reconciler.mount(Button("Press") {}.frame(width: 200, height: 100).overlay { over })
            defer { reconciler.unmount() }
            let handle = try #require(backend.liveWidgets.first { $0.value.kind == .button }?.key)
            await backend.withLiveTestWindow(width: 400, height: 300) {
                @MainActor func isButtonPicked() -> Bool {
                    guard let button = backend.liveNativePointer(for: handle), let root = gtk_widget_get_root(button) else { return false }
                    let window = UnsafeMutableRawPointer(root).assumingMemoryBound(to: GtkWidget.self)
                    var place = graphene_rect_t()
                    guard gtk_widget_compute_bounds(button, window, &place) != 0,
                          let picked = gtk_widget_pick(
                              window, Double(place.origin.x + place.size.width / 2), Double(place.origin.y + place.size.height / 2), GTK_PICK_DEFAULT)
                    else { return false }
                    return picked == button || gtk_widget_is_ancestor(picked, button) != 0
                }
                for _ in 0..<20 where isButtonPicked() != isReached { try? await Task.sleep(for: .milliseconds(50)) }
                #expect(isButtonPicked() == isReached, Comment(rawValue: name))
            }
        }
    }
}
#endif
