import Foundation
@testable import TepCore
@testable import TepWinUI
import Testing

@Suite("App accent color")
struct AppAccentColorTests {
    private func catalog(_ colorsJSON: String) throws -> URL {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("tep-accent-\(UUID().uuidString)")
        let set = root.appendingPathComponent("AccentColor.colorset")
        try FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
        try Data(#"{"colors":\#(colorsJSON),"info":{"author":"xcode","version":1}}"#.utf8)
            .write(to: set.appendingPathComponent("Contents.json"))
        return root
    }

    @Test("The AccentColor set's light and dark variants reach the WinUI host")
    func lightAndDarkVariants() throws {
        let root = try catalog(#"""
        [{"color":{"color-space":"srgb","components":{"alpha":"1.000","blue":"0x94","green":"0x36","red":"0xB5"}},"idiom":"universal"},
         {"appearances":[{"appearance":"luminosity","value":"dark"}],"color":{"color-space":"srgb","components":{"alpha":"1.000","blue":"0xA2","green":"0x42","red":"0xC4"}},"idiom":"universal"}]
        """#)
        defer { try? FileManager.default.removeItem(at: root) }
        let bundle = try #require(Bundle(path: root.path))
        #expect(winUIAccentColorsJSON(bundle: bundle) == ##"{"light":"#FFB53694","dark":"#FFC442A2"}"##)
    }

    @Test("A single-color set serves both themes; no set keeps the system accent")
    func singleColorAndMissing() throws {
        let root = try catalog(#"[{"color":{"color-space":"srgb","components":{"alpha":"1.000","blue":"0.500","green":"0.250","red":"0.000"}},"idiom":"universal"}]"#)
        defer { try? FileManager.default.removeItem(at: root) }
        let bundle = try #require(Bundle(path: root.path))
        #expect(winUIAccentColorsJSON(bundle: bundle) == ##"{"light":"#FF004080","dark":"#FF004080"}"##)
        let empty = FileManager.default.temporaryDirectory.appendingPathComponent("tep-no-accent-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: empty, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: empty) }
        #expect(TepAssetCatalog.resolveColorAppearances(named: "NoSuchAccent", bundle: try #require(Bundle(path: empty.path))) == nil)
    }

    @Test("accentColor follows the host's accent brush, keeping its opacity")
    func accentIsAThemeBrush() {
        #expect(WinUI3StyleRenderer.fluentColorSpec(.accentColor) == "theme:AccentFillColorDefaultBrush")
        var faint = ColorValue.accentColor
        faint.opacity = 0.1
        #expect(WinUI3StyleRenderer.fluentColorSpec(faint) == "theme:AccentFillColorDefaultBrush@0.1000")
    }
}
