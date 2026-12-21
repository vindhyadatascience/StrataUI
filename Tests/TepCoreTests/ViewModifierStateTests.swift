import Foundation
import TepCore
import Testing

private struct MeasuredWidthKey: EnvironmentKey { static let defaultValue: Double = 0 }

private extension EnvironmentValues {
    var measuredWidth: Double {
        get { self[MeasuredWidthKey.self] }
        set { self[MeasuredWidthKey.self] = newValue }
    }
}

/// Measures the view it modifies and publishes the width to everything inside it.
private struct PublishesMeasuredWidth: ViewModifier {
    @State private var width: Double = 0

    func body(content: Content) -> some View {
        content
            .environment(\.measuredWidth, width)
            .onGeometryChange(for: Double.self, of: { $0.size.width }) { width = $0 }
    }
}

/// Reads an environment value from inside a modifier.
private struct LabelsMeasuredWidth: ViewModifier {
    @Environment(\.measuredWidth) private var width

    func body(content: Content) -> some View {
        VStack {
            content
            Text("modifier sees \(Int(width))")
        }
    }
}

private struct ShowsMeasuredWidth: View {
    @Environment(\.measuredWidth) private var width
    var body: some View { Text("view sees \(Int(width))") }
}

private struct MeasuredScreen: View {
    @State private var showsPanel = true

    var body: some View {
        ShowsMeasuredWidth()
            .modifier(LabelsMeasuredWidth())
            .sheet(isPresented: $showsPanel) { ShowsMeasuredWidth() }
            .modifier(PublishesMeasuredWidth())
    }
}

@Suite("ViewModifier dynamic properties")
@MainActor
struct ViewModifierStateTests {
    @Test("A modifier's @State and @Environment update its body, the content and presented sheets")
    func modifierStateReachesContentAndSheets() {
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(MeasuredScreen())

        let host = backend.findWidgets(where: { $0.descriptor.properties.gestureKind == "geometry" }).first
        #expect(host != nil)
        if let host { backend.layOut(host.handle, size: CGSize(width: 839, height: 509)) }
        reconciler.flushIfNeeded()

        let labels = backend.findWidgets(where: { ($0.descriptor.properties.text ?? "").contains(" sees ") })
            .compactMap { $0.descriptor.properties.text }
            .sorted()
        #expect(labels == ["modifier sees 839", "view sees 839", "view sees 839"])
    }
}
