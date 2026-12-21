import Foundation
@testable import TepCore
@testable import TepWinUI
import Testing

@Suite("Overlay and background sizing")
@MainActor
struct OverlaySizingTests {
    @Test("An overlay or background stack names the child that sizes it")
    func overlayAndBackgroundNameTheirSizingChild() throws {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(
            VStack {
                Text("Overlaid").overlay(alignment: .trailing) { LinearGradient(colors: [.clear, .primary], startPoint: .leading, endPoint: .trailing) }
                Text("Backed").background { Color.red }
                ZStack { Text("Plain") }
            }
        )
        func stack(containing text: String) throws -> WidgetDescriptor {
            let handle = try #require(backend.widgets.values.first { $0.descriptor.properties.text == text }).handle
            return try #require(backend.widgets.values.first { $0.descriptor.kind == .zStack && $0.children.contains(handle) }).descriptor
        }
        #expect(try stack(containing: "Overlaid").properties.stackSizedBy == "first")
        #expect(try stack(containing: "Backed").properties.stackSizedBy == "last")
        #expect(try stack(containing: "Plain").properties.stackSizedBy == nil)
        #expect(WinUIWidgetPayload(descriptor: try stack(containing: "Overlaid")).stackSizedBy == "first")
    }
}
