import Testing
@testable import StrataCore

@Suite("SemanticSymbol lookup")
struct SemanticSymbolTests {
    private let placeholder = "\u{E946}"

    @Test func coversCommonSymbols() {
        #expect(SemanticSymbol.table.count >= 150)
        for name in ["tray", "heart", "bell", "calendar", "person.2", "envelope", "play", "photo", "cart", "lock"] {
            let symbol = SemanticSymbol.lookup(name)
            #expect(symbol.fluentGlyph != placeholder, "\(name) should have a Fluent glyph")
            #expect(symbol.materialIconName != "help_outline", "\(name) should have a Material icon")
        }
    }

    @Test func onlyInfoUsesThePlaceholderGlyph() {
        let users = SemanticSymbol.table.filter { $0.value.fluentGlyph == placeholder }.map(\.key)
        #expect(users == ["info.circle"])
    }

    @Test func variantsResolveToTheirBase() {
        #expect(SemanticSymbol.lookup("trash.fill").fluentGlyph == SemanticSymbol.lookup("trash").fluentGlyph)
        #expect(SemanticSymbol.lookup("plus.circle.fill").fluentGlyph == SemanticSymbol.lookup("plus").fluentGlyph)
        #expect(SemanticSymbol.lookup("bell.badge").materialIconName == "notifications")
        #expect(SemanticSymbol.lookup("person.fill.checkmark").fluentGlyph == SemanticSymbol.lookup("person").fluentGlyph)
        // An exact entry wins over its base.
        #expect(SemanticSymbol.lookup("heart.fill").fluentGlyph != SemanticSymbol.lookup("heart").fluentGlyph)
        // The requested name is kept.
        #expect(SemanticSymbol.lookup("trash.fill").sfSymbol == "trash.fill")
    }

    @Test func unknownNamesUseThePlaceholder() {
        let symbol = SemanticSymbol.lookup("definitely.not.a.symbol")
        #expect(symbol.fluentGlyph == placeholder)
        #expect(symbol.freedesktopIconName == "image-missing-symbolic")
        #expect(symbol.materialIconName == "help_outline")
    }
}
