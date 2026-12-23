import Foundation

/// Finds translations at run time in string catalogs (`.xcstrings`) and `.lproj` folders (`.strings`,
/// `.stringsdict`), which SwiftPM copies into resource bundles as they are.
enum Localization {
    /// The user's languages, best first.
    static let preferredLanguages: [String] = {
        #if !canImport(Darwin) && !os(Windows)
        // Foundation does not read these here. The Android host sets LANGUAGE.
        let fromEnvironment = languages(inEnvironment: ProcessInfo.processInfo.environment)
        if !fromEnvironment.isEmpty { return fromEnvironment }
        #endif
        return Locale.preferredLanguages
    }()

    /// While a view's `body` runs: the locale set for it with `.environment(\.locale, _)`.
    @TaskLocal static var viewLocale: Locale?

    /// How the user writes numbers and dates.
    static let locale: Locale = {
        #if !canImport(Darwin) && !os(Windows)
        let fromEnvironment = languages(inEnvironment: ProcessInfo.processInfo.environment)
        if let first = fromEnvironment.first { return Locale(identifier: first) }
        #endif
        return .current
    }()

    /// Whether the app is shown in a language that is written right to left.
    static let isRightToLeft: Bool = {
        let tables = Self.tables(named: "Localizable", in: defaultRoots)
        guard let language = bestMatch(for: preferredLanguages, in: tables.languages) else { return false }
        return Locale.Language(identifier: language).characterDirection == .rightToLeft
    }()

    static func languages(inEnvironment environment: [String: String]) -> [String] {
        func value(_ name: String) -> String? { environment[name].flatMap { $0.isEmpty ? nil : $0 } }
        guard let main = value("LC_ALL") ?? value("LC_MESSAGES") ?? value("LANG") ?? value("LANGUAGE") else { return [] }
        let list = value("LANGUAGE").map { $0.split(separator: ":").map(String.init) + [main] } ?? [main]
        var seen: Set<String> = []
        return list.compactMap { entry in
            // es_ES.UTF-8@euro
            let tag = String(entry.prefix { $0 != "." && $0 != "@" && $0 != ":" }).replacingOccurrences(of: "_", with: "-")
            return tag.isEmpty || tag == "C" || tag == "POSIX" || !seen.insert(tag).inserted ? nil : tag
        }
    }

    /// The available language closest to the first preferred one that has any.
    static func bestMatch(for preferred: [String], in available: Set<String>) -> String? {
        func parts(_ tag: String) -> (code: String?, script: String?, region: String?) {
            let given = Locale.Language(identifier: tag.replacingOccurrences(of: "_", with: "-"))
            let full = Locale.Language(identifier: given.maximalIdentifier)
            let code = full.languageCode?.identifier ?? given.languageCode?.identifier
            return (code == "no" ? "nb" : code, full.script?.identifier, given.region?.identifier)
        }
        let candidates = available.sorted().map { ($0, parts($0)) }
        for tag in preferred {
            let wanted = parts(tag)
            let matches = candidates.filter { $0.1.code == wanted.code && $0.1.script == wanted.script }
            if let match = matches.first(where: { $0.1.region == wanted.region })
                ?? matches.first(where: { $0.1.region == nil }) ?? matches.first {
                return match.0
            }
        }
        return nil
    }

    /// `format` in the best language there is. `languages` are the user's unless a view overrides them.
    static func string(
        _ format: LocalizedFormat, default defaultFormat: LocalizedFormat? = nil, table: String? = nil,
        roots: [String]? = nil, languages: [String]? = nil, locale: Locale? = nil
    ) -> String {
        let tables = Self.tables(named: table ?? "Localizable", in: roots ?? defaultRoots)
        let language = bestMatchCached(for: languages, in: tables)
        let shown = defaultFormat ?? format
        let locale = locale ?? Self.locale
        for candidate in [language, tables.sourceLanguage] {
            if let candidate, let entry = tables.entries[candidate]?[format.key] {
                return shown.string(using: entry, language: candidate, locale: locale)
            }
        }
        return shown.string(using: nil, language: tables.sourceLanguage ?? "en", locale: locale)
    }

    private static func bestMatchCached(for languages: [String]?, in tables: LocalizedTables) -> String? {
        guard let languages else { return tables.userLanguage }
        return bestMatch(for: languages, in: tables.languages)
    }

    // MARK: Finding files

    /// Where the app's own strings are. An Xcode app keeps them in its main bundle; a SwiftPM one in
    /// bundles next to the executable, and code written for the former names no bundle.
    static let defaultRoots: [String] = {
        let environment = ProcessInfo.processInfo.environment
        var roots = ["TEPUI_ASSETS_DIR", "PACKAGE_RESOURCE_BUNDLE_PATH"].compactMap { environment[$0] }.filter { !$0.isEmpty }
        roots += Self.roots(of: .main)
        for root in roots {
            let names = (try? FileManager.default.contentsOfDirectory(atPath: root)) ?? []
            for name in names.sorted() where name.hasSuffix(".resources") || name.hasSuffix(".bundle") {
                roots += ["\(root)/\(name)", "\(root)/\(name)/Contents/Resources"]
            }
        }
        var seen: Set<String> = []
        return roots.filter { seen.insert($0).inserted }
    }()

    static func roots(of bundle: Bundle) -> [String] {
        [bundle.resourcePath, bundle.bundlePath].compactMap { $0 }
    }

    private struct TableID: Hashable {
        let name: String
        let roots: [String]
    }

    private static let lock = NSLock()
    nonisolated(unsafe) private static var loaded: [TableID: LocalizedTables] = [:]

    static func tables(named name: String, in roots: [String]) -> LocalizedTables {
        let id = TableID(name: name, roots: roots)
        lock.lock()
        defer { lock.unlock() }
        if let tables = loaded[id] { return tables }
        var tables = LocalizedTables(named: name, in: roots)
        tables.userLanguage = bestMatch(for: preferredLanguages, in: tables.languages)
        loaded[id] = tables
        return tables
    }
}

/// The translations of one table, by language and key.
struct LocalizedTables: Sendable {
    private(set) var entries: [String: [String: LocalizedEntry]] = [:]
    /// The language the app is written in.
    private(set) var sourceLanguage: String?
    private(set) var languages: Set<String> = []
    fileprivate(set) var userLanguage: String?

    init(named name: String, in roots: [String]) {
        for root in roots {
            if let data = FileManager.default.contents(atPath: "\(root)/\(name).xcstrings") { addCatalog(data) }
            let folders = (try? FileManager.default.contentsOfDirectory(atPath: root)) ?? []
            for folder in folders.sorted() where folder.hasSuffix(".lproj") {
                addFolder("\(root)/\(folder)", language: String(folder.dropLast(6)), table: name, root: root)
            }
        }
        if let sourceLanguage { languages.insert(sourceLanguage) }
    }

    /// The first bundle to have a key wins.
    private mutating func add(_ entry: LocalizedEntry, for key: String, in language: String) {
        languages.insert(language)
        if entries[language]?[key] == nil { entries[language, default: [:]][key] = entry }
    }

    // MARK: String catalogs

    mutating func addCatalog(_ data: Data) {
        guard let catalog = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let strings = catalog["strings"] as? [String: Any] else { return }
        if sourceLanguage == nil { sourceLanguage = catalog["sourceLanguage"] as? String }
        for (key, item) in strings {
            let localizations = (item as? [String: Any])?["localizations"] as? [String: Any] ?? [:]
            for case (let language, let localization as [String: Any]) in localizations {
                guard let value = Self.value(in: localization) else { continue }
                var entry = LocalizedEntry(value: value)
                for case (let name, let item as [String: Any]) in localization["substitutions"] as? [String: Any] ?? [:] {
                    guard let value = Self.value(in: item) else { continue }
                    entry.substitutions[name] = .init(argument: (item["argNum"] as? Int).map { $0 - 1 }, value: value)
                }
                add(entry, for: key, in: language)
            }
        }
    }

    private static func value(in item: [String: Any]) -> LocalizedEntry.Value? {
        if let text = (item["stringUnit"] as? [String: Any])?["value"] as? String { return .text(text) }
        guard let variations = item["variations"] as? [String: Any] else { return nil }
        if let forms = variations["plural"] as? [String: [String: Any]] { return .plural(forms.compactMapValues(value(in:))) }
        let devices = variations["device"] as? [String: [String: Any]]
        return (devices?["other"] ?? devices?["mac"] ?? devices?.sorted { $0.key < $1.key }.first?.value).flatMap(value(in:))
    }

    // MARK: .lproj folders

    private mutating func addFolder(_ path: String, language: String, table: String, root: String) {
        func plist(_ file: String) -> [String: Any]? {
            guard let data = FileManager.default.contents(atPath: file) else { return nil }
            return (try? PropertyListSerialization.propertyList(from: data, options: [], format: nil)) as? [String: Any]
        }
        let plurals = plist("\(path)/\(table).stringsdict")
        let strings = plist("\(path)/\(table).strings")
        guard plurals != nil || strings != nil else { return }
        let info = plist("\(root)/Info.plist") ?? plist("\(root)/../Info.plist")
        let development = info?["CFBundleDevelopmentRegion"] as? String ?? "en"
        if sourceLanguage == nil { sourceLanguage = development }
        let language = language == "Base" ? sourceLanguage ?? development : language
        for case (let key, let item as [String: Any]) in plurals ?? [:] {
            guard let format = item["NSStringLocalizedFormatKey"] as? String else { continue }
            var entry = LocalizedEntry(value: .text(format))
            for case (let name, let forms as [String: Any]) in item {
                let texts = forms.filter { !$0.key.hasPrefix("NSString") }.compactMapValues { $0 as? String }
                entry.substitutions[name] = .init(argument: nil, value: .plural(texts.mapValues { .text($0) }))
            }
            add(entry, for: key, in: language)
        }
        for case (let key, let text as String) in strings ?? [:] { add(.init(value: .text(text)), for: key, in: language) }
    }
}
