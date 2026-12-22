import Foundation
import Testing
@testable import TepCLICore
@testable import TepCore

@Suite("Symbols for asset and string catalogs")
struct ResourceSymbolTests {
    // What Xcode 27.3's actool and xcstringstool make of these names.
    @Test("Assets are named as Xcode names them", arguments: [
        ("AccentColor", "accent"), ("Search Box", "searchBox"), ("card-background", "cardBackground"), ("my_color", "my"),
        ("2023 Trip", "_2023Trip"), ("URLColor", "URL"), ("HTTPServerColor", "httpServer"), ("HTTP2Server", "http2Server"),
        ("color", "color"), ("ColorColor", "color"), ("Color 1", "color1"), ("Nested.dot", "nestedDot"), ("ABC", "ABC"), ("x1y2", "x1Y2"),
        ("iPhone", "iPhone"), ("iOS App", "iOSApp"), ("URL card", "urlCard"), ("card URL", "cardURL"), ("openURLNow", "openURLNow"),
        ("colorful", "colorful"), ("BGColor", "BG"), ("aBC", "aBC"), ("Ünder", "ünder"), ("1", "_1"), ("it's", "itS"), ("dollar$sign", "dollarSign"),
    ])
    func assets(name: String, symbol: String) {
        #expect(TepResourceSymbols.assetSymbol(name, dropping: "color") == symbol)
    }

    @Test("Strings are named as Xcode names them", arguments: [
        ("2023TripName", "_2023TripName"), ("Hello, World!", "helloWorld"), ("welcome.title", "welcomeTitle"), ("greeting %@", "greeting"),
        ("snake_case_key", "snakeCaseKey"), ("UPPER", "upper"), ("URL", "url"), ("HTTPServer", "httpserver"), ("openURL", "openURL"),
        ("open URL now", "openUrlNow"), ("myHTTPServer", "myHTTPServer"), ("2x", "_2X"), ("x1y2", "x1Y2"), ("ABC DEF", "abcDef"),
        ("iPhone", "iPhone"), ("é title", "éTitle"), ("a.b.c", "aBC"), ("Item2Name", "item2Name"), ("foo%@bar", "fooBar"),
        ("%lld items", "items"), ("don't stop", "dontStop"), ("A", "a"), ("aB", "aB"), ("emoji 😀 ok", "emoji😀Ok"), ("_2023TripName", "_2023TripName"),
    ])
    func strings(key: String, symbol: String) {
        #expect(TepResourceSymbols.stringSymbol(key) == symbol)
    }

    private func write(_ json: Any, _ url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONSerialization.data(withJSONObject: json).write(to: url)
    }

    private func color(_ red: String) -> [String: Any] {
        ["colors": [["idiom": "universal", "color": ["color-space": "srgb", "components": ["red": red, "green": "0", "blue": "0", "alpha": "1"]]]]]
    }

    @Test("A catalog's symbols: namespaces, plain folders, Color's own names")
    func catalog() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("symbols-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let assets = folder.appendingPathComponent("Theme.xcassets")
        try write([:], assets.appendingPathComponent("Contents.json"))
        try write(color("1"), assets.appendingPathComponent("red.colorset/Contents.json"))
        try write([:], assets.appendingPathComponent("Plain folder/Contents.json"))
        try write(color("0.5"), assets.appendingPathComponent("Plain folder/Search Box.colorset/Contents.json"))
        try write(["properties": ["provides-namespace": true]], assets.appendingPathComponent("Brand/Contents.json"))
        try write(color("0.25"), assets.appendingPathComponent("Brand/Deep Blue.colorset/Contents.json"))
        try write(["images": []], assets.appendingPathComponent("header image.imageset/Contents.json"))
        let source = try TepResourceSymbols.generate(catalogs: [folder], bundle: "Bundle.module")
        #expect(source.contains(#"static var searchBox: ColorResource { ColorResource(name: "Search Box", bundle: resourceBundle) }"#))
        #expect(source.contains(#"static var red: ColorResource"#))
        #expect(!source.contains("static var red: Color {"))
        #expect(source.contains("static var searchBox: Color { Color.searchBox }"))
        #expect(source.contains("    enum Brand {\n        static var deepBlue: Color { Color(ColorResource(name: \"Brand/Deep Blue\""))
        #expect(source.contains(#"static var header: ImageResource { ImageResource(name: "header image""#))

        #if !os(Windows)
        // The names lead to the assets at run time.
        setenv("TEPUI_ASSETS_DIR", folder.path, 1)
        defer { unsetenv("TEPUI_ASSETS_DIR") }
        #expect(TepAssetCatalog.resolveColor(named: "Search Box")?.red == 0.5)
        #expect(TepAssetCatalog.resolveColor(named: "Brand/Deep Blue")?.red == 0.25)
        #expect(TepAssetCatalog.resolveColor(named: "Deep Blue") == nil)
        #endif
    }

    @Test("A string catalog's symbols: arguments, plurals, only strings added by hand")
    func stringCatalog() throws {
        func string(_ value: String) -> [String: Any] {
            ["extractionState": "manual", "localizations": ["en": ["stringUnit": ["state": "translated", "value": value]]]]
        }
        func unit(_ value: String) -> [String: Any] { ["stringUnit": ["state": "translated", "value": value]] }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("symbols-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        try write(["sourceLanguage": "en", "version": "1.0", "strings": [
            "class": string("Class"), "extracted": ["localizations": ["en": unit("x")]], "self": string("no"), "hex": string("%x"),
            "count": ["extractionState": "manual", "localizations": ["en": ["variations": ["plural": ["one": unit("%lld item"), "other": unit("%lld items")]]]]],
            "double": string("%.2f and %d and %%"), "order": string("%2$@ then %1$lld"), "named": string("Hi %(name)@, %(age)lld"),
            "twice": string("%1$@ %1$@"), "keyIs %@": ["extractionState": "manual"],
            "trips": ["extractionState": "manual", "localizations": ["en": [
                "stringUnit": ["state": "translated", "value": "%#@trips@ in %2$@"],
                "substitutions": ["trips": ["argNum": 1, "formatSpecifier": "lld", "variations": ["plural": ["other": unit("%arg trips")]]]],
            ]]],
        ] as [String: Any]], folder.appendingPathComponent("Localizable.xcstrings"))
        try write(["sourceLanguage": "en", "version": "1.0", "strings": ["name": string("Name")]], folder.appendingPathComponent("my table-2.xcstrings"))
        let source = try TepResourceSymbols.generate(catalogs: [folder], bundle: nil)
        for line in [
            "static var `class`: LocalizedStringResource { LocalizedStringResource(\"class\", table: \"Localizable\", bundle: resourceStrings) }",
            #"static func count(_ arg1: Int) -> LocalizedStringResource { LocalizedStringResource("count", defaultValue: "\(arg1, specifier: "%lld")", table"#,
            #"static func double(_ arg1: Float, _ arg2: Int32) -> LocalizedStringResource { LocalizedStringResource("double", defaultValue: "\(arg1, specifier: "%.2f")\(arg2, specifier: "%d")""#,
            "static func order(_ arg1: Int, _ arg2: String)", "static func named(name: String, age: Int)", "static func twice(_ arg1: String)",
            "static func keyIs(_ arg1: String)", "static func trips(trips: Int, _ arg2: String)", "    enum MyTable2 {\n        static var name:",
        ] { #expect(source.contains(line), "\(line)") }
        for name in ["extracted", "self", "hex"] { #expect(!source.contains(" \(name)") && !source.contains("`\(name)`"), "\(name)") }
    }
}
