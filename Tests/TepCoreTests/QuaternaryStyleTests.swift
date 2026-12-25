@testable import TepCore
@testable import TepWinUI
import Testing

@Suite("Quaternary style")
struct QuaternaryStyleTests {
    @Test("The faintest style is as light as on the platform it stands for")
    func opacity() throws {
        #if os(Android)
        let expected = 0.18
        #else
        let expected = 0.10
        #endif
        #expect(HierarchicalShapeStyle.quaternary.resolvedColorValue?.opacity == expected)
        #expect(FillShapeStyle().resolvedColorValue?.opacity == expected)
        #if !canImport(AppKit) && !canImport(UIKit)
        #expect(NSColor.quaternaryLabelColor.colorValue.opacity == 0.10)
        #expect(UIColor.quaternaryLabel.colorValue.opacity == 0.18)
        #endif
    }

    #if !os(Android)
    @Test("Half of it behind a card keeps a ninth of the theme's tertiary brush")
    func brush() throws {
        let card = try #require(HierarchicalShapeStyle.quaternary.opacity(0.5).resolvedColorValue)
        #expect(WinUI3StyleRenderer.fluentColorSpec(card) == "theme:TextFillColorTertiaryBrush@0.1111")
    }
    #endif
}
