import Foundation
import Testing
@testable import TepCore

@Suite("Localization") @MainActor
struct LocalizationTests {
    /// A resource folder with a catalog, `.strings` and `.stringsdict`, deleted with the suite's value.
    private final class Folder {
        let path = FileManager.default.temporaryDirectory.appendingPathComponent("tepui-loc-\(UUID().uuidString)").path

        init() throws {
            func write(_ file: String, _ text: String) throws {
                let url = URL(fileURLWithPath: "\(path)/\(file)")
                try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                try Data(text.utf8).write(to: url)
            }
            try write("Localizable.xcstrings", #"""
            {"sourceLanguage": "en", "version": "1.0", "strings": {
              "Save": {"localizations": {
                "es": {"stringUnit": {"state": "translated", "value": "Guardar"}},
                "zh-Hans": {"stringUnit": {"state": "translated", "value": "保存"}},
                "ar": {"stringUnit": {"state": "translated", "value": "حفظ"}}}},
              "Only English": {},
              "greeting": {"localizations": {"en": {"stringUnit": {"state": "translated", "value": "Hello!"}}}},
              "%@ sent %lld files": {"localizations": {
                "es": {"stringUnit": {"state": "translated", "value": "%2$lld archivos de %1$@ (100%%)"}}}},
              "%lld items": {"localizations": {
                "en": {"variations": {"plural": {
                  "one": {"stringUnit": {"state": "translated", "value": "%lld item"}},
                  "other": {"stringUnit": {"state": "translated", "value": "%lld items"}}}}},
                "es": {"variations": {"plural": {
                  "zero": {"stringUnit": {"state": "translated", "value": "Nada"}},
                  "one": {"stringUnit": {"state": "translated", "value": "Un elemento"}},
                  "other": {"stringUnit": {"state": "translated", "value": "%lld elementos"}}}}}}},
              "%lld books on %lld shelves": {"localizations": {"en": {
                "stringUnit": {"state": "translated", "value": "%#@books@ on %#@shelves@"},
                "substitutions": {
                  "books": {"argNum": 1, "formatSpecifier": "lld", "variations": {"plural": {
                    "one": {"stringUnit": {"state": "translated", "value": "%arg book"}},
                    "other": {"stringUnit": {"state": "translated", "value": "%arg books"}}}}},
                  "shelves": {"argNum": 2, "formatSpecifier": "lld", "variations": {"plural": {
                    "one": {"stringUnit": {"state": "translated", "value": "%arg shelf"}},
                    "other": {"stringUnit": {"state": "translated", "value": "%arg shelves"}}}}}}}}}
            }}
            """#)
            // SwiftPM's native build system lowercases the folder.
            try write("zh-hans.lproj/Old.strings", #"/* title */ "Title" = "标题";"#)
            try write("en.lproj/Old.strings", #""Title" = "The \"title\"";"#)
            try write("en.lproj/Old.stringsdict", #"""
            <?xml version="1.0" encoding="UTF-8"?>
            <plist version="1.0"><dict><key>%lld days</key><dict>
            <key>NSStringLocalizedFormatKey</key><string>%#@days@ left</string>
            <key>days</key><dict><key>NSStringFormatSpecTypeKey</key><string>NSStringPluralRuleType</string>
            <key>NSStringFormatValueTypeKey</key><string>lld</string>
            <key>one</key><string>%lld day</string><key>other</key><string>%lld days</string></dict></dict></dict></plist>
            """#)
        }

        deinit { try? FileManager.default.removeItem(atPath: path) }
    }

    private let folder: Folder

    init() throws { folder = try Folder() }

    private func text(_ key: LocalizedStringKey, _ language: String, table: String? = nil) -> String {
        LocalizedText(format: key.format, table: table, roots: [folder.path]).string(for: Locale(identifier: language))
    }

    @Test("Finds the closest language, then the source language, then the key")
    func lookup() {
        #expect(text("Save", "es_MX") == "Guardar")
        #expect(text("Save", "zh_CN") == "保存")
        #expect(text("Save", "zh_TW") == "Save")
        #expect(text("greeting", "es") == "Hello!")
        #expect(text("Only English", "es") == "Only English")
        #expect(text("Not in the catalog: 100%", "es") == "Not in the catalog: 100%")
        #expect(Localization.bestMatch(for: ["de", "pt-PT"], in: ["en", "pt-BR"]) == "pt-BR")
        #expect(Localization.bestMatch(for: ["en-GB"], in: ["en", "en-AU", "en-GB"]) == "en-GB")
    }

    @Test("Interpolated values are placed, grouped and formatted for the language")
    func interpolation() {
        #expect(text("\("Ana") sent \(1234567) files", "es") == "1.234.567 archivos de Ana (100%)")
        #expect(text("\("Ana") sent \(1234) files", "en") == "Ana sent 1,234 files")
        #expect(text("100% of \(5)", "en") == "100% of 5")
        // What Apple's SwiftUI shows for the same.
        #expect(text("\(0.25)|\(CGFloat(1200))|\(2026, specifier: "%d")|\(1234.5, specifier: "%.2f")|\(255, specifier: "%x")", "en")
            == "0.250000|1,200.000000|2,026|1,234.50|ff")
        #expect(text("\(1.5, specifier: "%.2f") kg", "es") == "1,50 kg")
    }

    #if !canImport(Darwin)
    @Test("String(localized:) and LocalizedStringResource off Apple platforms")
    func strings() throws {
        let bundle = try #require(Bundle(path: folder.path))
        #expect(String(localized: "greeting", defaultValue: "Hi", bundle: bundle, locale: Locale(identifier: "en")) == "Hello!")
        #expect(String(localized: "missing", defaultValue: "Hi \(3)", bundle: bundle) == "Hi 3")
        #expect(String(localized: "\(1) items", bundle: bundle, comment: "count") == "1 item")
        let resource = LocalizedStringResource("greeting", bundle: .atURL(URL(fileURLWithPath: folder.path)))
        #expect(String(localized: resource) == "Hello!")
    }
    #endif

    @Test("Plurals, from catalogs and stringsdict files")
    func plurals() {
        #expect(text("\(1) items", "en") == "1 item")
        #expect(text("\(2) items", "en") == "2 items")
        #expect([0, 1, 5].map { text("\($0) items", "es") } == ["Nada", "Un elemento", "5 elementos"])
        #expect(text("\(1) books on \(3) shelves", "en") == "1 book on 3 shelves")
        #expect(text("\(1) days", "en", table: "Old") == "1 day left")
        #expect(text("\(4) days", "en", table: "Old") == "4 days left")
        #expect(text("Title", "zh-Hans", table: "Old") == "标题")
        #expect(text("Title", "en", table: "Old") == "The \"title\"")
    }

    @Test("Plural categories follow CLDR")
    func categories() {
        func categories(_ language: String, _ numbers: [Double]) -> [String] {
            numbers.map { PluralRules.category(of: $0, isWhole: true, language: language) }
        }
        #expect(categories("ru", [1, 2, 5, 11, 21, 112]) == ["one", "few", "many", "many", "one", "many"])
        #expect(categories("pl", [1, 3, 5, 21, 22]) == ["one", "few", "many", "many", "few"])
        #expect(categories("ar", [0, 1, 2, 3, 11, 100]) == ["zero", "one", "two", "few", "many", "other"])
        #expect(categories("fr", [0, 1, 2]) == ["one", "one", "other"])
        #expect(categories("ja", [1, 2]) == ["other", "other"])
        #expect(PluralRules.category(of: 1.5, isWhole: false, language: "en") == "other")
    }

    @Test("Reads the language from the POSIX environment")
    func environment() {
        #expect(Localization.languages(inEnvironment: ["LANG": "es_ES.UTF-8"]) == ["es-ES"])
        #expect(Localization.languages(inEnvironment: ["LANG": "de_DE.UTF-8", "LANGUAGE": "fr:de"]) == ["fr", "de", "de-DE"])
        #expect(Localization.languages(inEnvironment: ["LANG": "C.UTF-8"]).isEmpty)
        #expect(Localization.languages(inEnvironment: ["LANGUAGE": "ar-EG:en-US"]) == ["ar-EG", "en-US"])
    }

    @Test("A literal is a key; a variable is shown as it is")
    func overloads() {
        let variable = "5% off"
        // Shows which form was picked: only a key groups the digits and has a format.
        #expect(TepCore.Text("\(1234) files").content.contains("1") && TepCore.Text("\(1234) files").content != "1234 files")
        #expect(TepCore.Text(variable).content == "5% off")
        #expect(TepCore.Text(verbatim: "\(1234)").content == "1234")
        // These only have to compile: a string, a substring and a literal, with and without a main-actor closure.
        let plain: () -> Void = {}
        _ = TepCore.Button(variable) {}
        _ = TepCore.Button("Save") {}
        _ = TepCore.Button("Save", action: plain)
        _ = TepCore.Button(variable, action: plain)
        _ = TepCore.Button(variable.prefix(2) + "", action: plain)
        _ = TepCore.Text(variable.isEmpty ? "None" : "Some")
        _ = TepCore.Text(variable.prefix(2))
        _ = TepCore.Text("a" + variable)
        _ = TepCore.Section("Head") { TepCore.Text("x") }
        _ = TepCore.Section(variable) { TepCore.Text("x") }
        _ = TepCore.Toggle("On", isOn: .constant(true)).navigationTitle(variable).navigationTitle("Title").help("Help")
        _ = TepCore.Text("x").alert("Sure?", isPresented: .constant(false)) { TepCore.Button("OK") {} }
        _ = TepCore.Text("x").alert(variable, isPresented: .constant(false)) { TepCore.Button("OK") {} }
    }

    @Test(".environment(\\.locale) translates the texts below it")
    func environmentLocale() throws {
        struct Localized: View {
            let bundle: Bundle
            var body: some View { TepCore.Text("Save", bundle: bundle).environment(\.locale, Locale(identifier: "es")) }
        }
        let bundle = try #require(Bundle(path: folder.path))
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Localized(bundle: bundle))
        #expect(backend.findFirst(kind: .text)?.descriptor.properties.text == "Guardar")
        withExtendedLifetime(reconciler) {}
    }

    @Test(".environment(\\.locale) is used for the titles in the views below it")
    func environmentLocaleForTitles() {
        struct Files: View {
            var body: some View { TepCore.Button("\(1234) files") {}.navigationTitle("x") }
        }
        struct Rows: View {
            var body: some View {
                TepCore.VStack {
                    Files().environment(\.locale, Locale(identifier: "de"))
                    Files().environment(\.locale, Locale(identifier: "en_US"))
                    TepCore.ForEach([1], id: \.self) { _ in TepCore.Toggle("\(5678) rows", isOn: .constant(true)) }
                        .environment(\.locale, Locale(identifier: "de"))
                }
            }
        }
        let backend = MockBackend()
        let reconciler = Reconciler(backend: backend)
        reconciler.mount(Rows())
        let shown = backend.widgets.values.flatMap { [$0.descriptor.properties.title, $0.descriptor.properties.text] }.compactMap { $0 }
        for title in ["1.234 files", "1,234 files", "5.678 rows"] { #expect(shown.contains(title), "\(shown)") }
        #expect(Localization.viewLocale == nil)
        withExtendedLifetime(reconciler) {}
    }

    @Test("Share previews take keys and strings")
    func otherTitles() {
        let grouped = TepCore.LocalizedStringKey("\(1234) files").stringValue, variable = "5% off"
        #expect(grouped != "1234 files")
        #expect(TepCore.SharePreview("\(1234) files").title == grouped)
        #expect(TepCore.SharePreview(variable).title == variable)
    }

    #if !canImport(Darwin)
    @Test("NSLocalizedString reads string catalogs")
    func nsLocalizedString() throws {
        let bundle = try #require(Bundle(path: folder.path))
        #expect(NSLocalizedString("Save", bundle: bundle, comment: "") == String(localized: "Save", bundle: bundle))
        #expect(NSLocalizedString("Not there", comment: "") == "Not there")
    }
    #endif
}
