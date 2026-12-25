import Foundation

extension TepAdoption {
    /// A package that is in the app's repository, which Xcode's project or another such package uses. It has to depend
    /// on TepUI itself, or `import SwiftUI` finds nothing in it off Apple platforms.
    struct LocalPackage {
        let folder: String
        let manifest: String
        /// The modules that stand in for Apple's, by target. A target with none needs only the compiler's flags.
        private(set) var modules: [String: [String]] = [:]
        /// Its imports that nothing stands in for.
        private(set) var apple: [String: [String]] = [:]

        /// Those at `folders`, and the local ones that they use.
        static func all(at folders: [String]) -> [LocalPackage] {
            var found: [LocalPackage] = [], queue = folders, seen: Set<String> = []
            while !queue.isEmpty {
                let folder = TepAdoption.withoutDots(queue.removeFirst())
                guard seen.insert(folder).inserted, let package = LocalPackage(folder) else { continue }
                found.append(package)
                queue += package.manifest.matches(of: /\.package\(\s*(?:name:\s*"[^"]*",\s*)?path:\s*"([^"]+)"/).map { match in
                    match.1.hasPrefix("/") ? String(match.1) : "\(folder)/\(match.1)"
                }
            }
            return found
        }

        private init?(_ folder: String) {
            guard let text = try? String(contentsOfFile: "\(folder)/Package.swift", encoding: .utf8) else { return nil }
            (self.folder, manifest) = (folder, text)
            // Whether it is TepUI itself, or knows of it.
            guard !text.contains("TepUI") else { return }
            for (name, place) in Self.targets(text) {
                let source = "\(folder)/\(place ?? "Sources/\(name)")"
                let files = FileManager.default.enumerator(atPath: source)?.compactMap { $0 as? String }
                    .filter { $0.hasSuffix(".swift") }.sorted().map { "\(source)/\($0)" } ?? []
                let imports = Imports(files)
                var needed = imports.all.intersection(TepAdoption.standIns)
                let native = ["UIKit", "AppKit"].filter { imports.unguarded[$0] != nil }.map { "Tep\($0)" }
                if !needed.isEmpty || !native.isEmpty { needed.formUnion(["SwiftUI", "Combine"]) }
                if !needed.isEmpty {
                    modules[name] = needed.sorted() + native
                } else if !imports.all.contains("FoundationNetworking"), files.contains(where: Self.usesNetwork) {
                    modules[name] = []
                }
                for (module, files) in imports.unguarded where TepAdoption.isApple(module) { apple[module, default: []] += files }
            }
        }

        private static func usesNetwork(_ file: String) -> Bool {
            (try? String(contentsOfFile: file, encoding: .utf8))?.contains(/\bURL(?:Session|Request|Cache|Credential)\b/) == true
        }

        /// The targets that a manifest spells out, with their `path`.
        static func targets(_ manifest: String) -> [(name: String, path: String?)] {
            // The two characters that end a line on Windows are one `Character`.
            let text = manifest.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
                .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }.joined(separator: "\n")
            var found: [(name: String, path: String?, isBare: Bool)] = []
            for start in text.matches(of: /\.(?:target|executableTarget)\(\s*name:\s*"([^"]+)"/) {
                let own = arguments(text[start.range.upperBound...]), name = String(start.1)
                // A target names one that it depends on in the same way, but with a condition at most.
                guard !own.contains("condition:") else { continue }
                let path = own.firstMatch(of: /\bpath:\s*"([^"]+)"/).map { String($0.1) }, isBare = own.allSatisfy(\.isWhitespace)
                if let index = found.firstIndex(where: { $0.name == name }) {
                    if found[index].isBare { found[index] = (name, path, isBare) }
                } else {
                    found.append((name, path, isBare))
                }
            }
            return found.map { ($0.name, $0.path) }
        }

        /// The rest of a call, without what is in brackets inside it.
        private static func arguments(_ text: Substring) -> String {
            var depth = 0, isText = false, isEscaped = false, result = ""
            for character in text {
                if isText {
                    if depth == 0 { result.append(character) }
                    if isEscaped { isEscaped = false } else if character == "\\" { isEscaped = true } else if character == "\"" { isText = false }
                    continue
                }
                if ")]}".contains(character) {
                    if depth == 0 { break }
                    depth -= 1
                    continue
                }
                if depth == 0, !"([{".contains(character) { result.append(character) }
                if character == "\"" { isText = true }
                if "([{".contains(character) { depth += 1 }
            }
            return result
        }

        /// The manifest with TepUI, which comes after all that is there.
        func changed(tepui: String, named package: String) -> String {
            let targets = modules.sorted { $0.key < $1.key }.map { name, modules in
                "        \(TepAdoption.quoted(name)): [\(modules.map(TepAdoption.quoted).joined(separator: ", "))],\n"
            }.joined()
            let needsTepUI = modules.values.contains { !$0.isEmpty }
            let added = """


            // \(TepAdoption.mark): TepUI's modules stand in for Apple's on Linux, Windows and Android.
            // The app for Apple platforms is built as before.
            \(needsTepUI ? "package.dependencies.append(\(tepui))\n" : "")do {
                let others: [Platform] = [.linux, .windows, .android]
                let modules: [String: [String]] = [
            \(targets)    ]
                for target in package.targets {
                    guard let names = modules[target.name] else { continue }
                    target.dependencies += names.map { .product(name: $0, package: \(TepAdoption.quoted(package)), condition: .when(platforms: others)) }
                    // Files that import only Foundation can use these too, as on Apple platforms.
                    let shared = ["Observation", "FoundationNetworking"] + names.filter { ["Combine", "SwiftUI"].contains($0) }
                    let aliases = ["UIKit", "AppKit"].filter { names.contains("Tep\\($0)") }
                    target.swiftSettings = (target.swiftSettings ?? []) + [.unsafeFlags(
                        shared.flatMap { ["-Xfrontend", "-import-module", "-Xfrontend", $0] } + aliases.flatMap { ["-module-alias", "\\($0)=Tep\\($0)"] },
                        .when(platforms: others)
                    )]
                }
            }

            """
            return manifest.trimmingCharacters(in: .whitespacesAndNewlines)
                + (manifest.contains("\r\n") ? added.replacingOccurrences(of: "\n", with: "\r\n") : added)
        }
    }
}
