import Foundation
import Testing
@testable import TepCore

@Suite("SemanticSymbol lookup")
struct SemanticSymbolTests {
    private let placeholder = "\u{E946}"

    @Test func coversCommonSymbols() {
        #expect(SemanticSymbol.table.count >= 800)
        for name in ["tray", "heart", "bell", "calendar", "person.2", "envelope", "play", "photo", "cart", "lock", "fork.knife", "cup.and.saucer", "birthday.cake", "wifi.slash", "terminal", "flask", "atom", "touchid", "storefront", "server.rack", "puzzlepiece", "mountain.2", "curlybraces", "brain", "airplane.departure", "wallet.pass", "macwindow", "command", "arrow.triangle.branch", "paintpalette", "chart.xyaxis.line", "graduationcap", "trophy", "stethoscope", "cloud.sun", "faceid", "diamond", "dumbbell", "soccerball", "wineglass", "chevron.left.forwardslash.chevron.right", "0.circle", "9.circle", "visionpro"] {
            let symbol = SemanticSymbol.lookup(name)
            #expect(symbol.fluentIconSpec != nil, "\(name) should have a Fluent UI System Icon")
            #expect(symbol.materialIconName != "help_outline", "\(name) should have a Material icon")
        }
    }

    @Test func everyPlaceholderSegoeEntryHasAFluentSystemIcon() {
        // Entries with no faithful Segoe Fluent Icons glyph draw from the bundled Fluent UI System Icons font instead.
        let placeholderUsers = SemanticSymbol.table.filter { $0.value.fluentGlyph == placeholder }
        for (name, symbol) in placeholderUsers {
            #expect(symbol.fluentIconSpec != nil, "\(name) uses Segoe placeholder without a Fluent UI System Icon")
        }
        #expect(SemanticSymbol.lookup("info.circle").fluentGlyph == placeholder)
    }

    @Test func everySymbolHasAFluentSystemIcon() {
        let missing = SemanticSymbol.table.filter { $0.value.fluentIconSpec == nil }.map(\.key)
        #expect(missing.isEmpty, "no Fluent UI System Icons glyph: \(missing)")
        #expect(SemanticSymbol.lookup("heart").fluentIconSpec?.hasPrefix("r:") == true)
        #expect(SemanticSymbol.lookup("heart.fill").fluentIconSpec?.hasPrefix("f:") == true)
        // A .fill variant without its own entry uses the base symbol's filled form.
        #expect(SemanticSymbol.lookup("bell.fill").fluentIconSpec?.hasPrefix("f:") == true)
        #expect(SemanticSymbol.lookup("bell.fill").fluentIconFilled == SemanticSymbol.lookup("bell").fluentIconFilled)
        #expect(SemanticSymbol.lookup("definitely.not.a.symbol").fluentIconSpec == nil)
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

    @Test func compoundNamesHaveTheirOwnIcon() {
        // Each would otherwise fall back to its first component, a different icon (or none).
        let compounds = ["circle.hexagongrid.fill": "circle", "circle.grid.2x2": "circle", "square.grid.3x2": "square",
                         "plus.circle": "plus", "minus.circle": "minus", "plus.rectangle": "plus", "chart.bar.xaxis": "chart.bar",
                         "waveform.path": "waveform", "xmark.octagon.fill": "xmark", "doc.slash": "doc"]
        for (name, base) in compounds {
            #expect(SemanticSymbol.lookup(name).fluentIconRegular != SemanticSymbol.lookup(base).fluentIconRegular, "\(name)")
        }
        for name in ["safari", "testtube.2", "figure.child", "sparkle", "character.textbox",
                     "checkerboard.rectangle", "target", "text.bubble", "chevron.backward", "forward", "speedometer"] {
            #expect(SemanticSymbol.table[name]?.fluentIconSpec != nil, "\(name)")
        }
    }

    @Test func regularAndFilledIconsAreTheSamePicture() throws {
        // The two icon fonts number their glyphs differently, so a code copied from one to the
        // other can be another picture. Tools/symbols holds each font's own names.
        let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("Tools/symbols")
        func names(_ style: String) throws -> [UInt32: Set<String>] {
            let data = try Data(contentsOf: folder.appendingPathComponent("FluentSystemIcons-\(style).json"))
            var result: [UInt32: Set<String>] = [:]
            for (name, code) in try JSONDecoder().decode([String: Int].self, from: data) {
                // ic_fluent_storage_20_regular -> ic_fluent_storage
                result[UInt32(code), default: []].insert(name.split(separator: "_").dropLast(2).joined(separator: "_"))
            }
            return result
        }
        let regular = try names("Regular"), filled = try names("Filled")
        for (name, symbol) in SemanticSymbol.table {
            guard let r = symbol.fluentIconRegular, let f = symbol.fluentIconFilled else { continue }
            #expect(!regular[r, default: []].isDisjoint(with: filled[f, default: []]), "\(name)")
        }
    }

    @Test func unknownNamesUseThePlaceholder() {
        let symbol = SemanticSymbol.lookup("definitely.not.a.symbol")
        #expect(symbol.fluentGlyph == placeholder)
        #expect(symbol.freedesktopIconName == "image-missing-symbolic")
        #expect(symbol.materialIconName == "help_outline")
    }
}
