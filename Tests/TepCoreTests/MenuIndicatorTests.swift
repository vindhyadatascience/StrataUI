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

    @Test("A menu in the plain button style has no indicator unless it asks for one")
    func plainStyle() throws {
        let backend = MockBackend(autoFlush: true)
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(
            VStack {
                Menu("Only a label") { Button("A") {} }.buttonStyle(.plain)
                Menu("Asks for one") { Button("B") {} }.buttonStyle(.plain).menuIndicator(.visible)
                Menu("Bordered") { Button("C") {} }.buttonStyle(.bordered)
            }
        )
        func hides(_ title: String) throws -> Bool? {
            try #require(backend.widgets.values.first { $0.descriptor.kind == .menu && $0.descriptor.properties.title == title }).descriptor.properties.menuIndicatorHidden
        }
        #expect(try hides("Only a label") == true)
        #expect(try hides("Asks for one") == nil)
        #expect(try hides("Bordered") == nil)
    }
}
