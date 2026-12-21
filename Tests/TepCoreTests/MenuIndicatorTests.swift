import Foundation
@testable import TepCore
@testable import TepWinUI
import Testing

@Suite("Menu indicator")
@MainActor
struct MenuIndicatorTests {
    @Test("menuIndicator(.hidden) reaches the menu widget and the WinUI payload")
    func hiddenIndicatorIsSent() throws {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(
            VStack {
                Menu("Plain") { Button("A") {} }
                Menu("Own chevron") { Button("B") {} }.menuIndicator(.hidden)
                Menu("Shown") { Button("C") {} }.menuIndicator(.visible)
            }
        )
        let menus = backend.widgets.values.filter { $0.descriptor.kind == .menu }.map(\.descriptor.properties)
        let hidden = try #require(menus.first { $0.title == "Own chevron" })
        #expect(hidden.menuIndicatorHidden == true)
        #expect(menus.first { $0.title == "Plain" }?.menuIndicatorHidden == nil)
        #expect(menus.first { $0.title == "Shown" }?.menuIndicatorHidden == nil)
        let payload = WinUIWidgetPayload(descriptor: WidgetDescriptor(kind: .menu, properties: hidden))
        #expect(payload.menuIndicatorHidden == true)
    }
}
