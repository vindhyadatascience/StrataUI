import Foundation

/// What `tepui adopt` needs to know of an `.xcodeproj`.
struct TepXcodeProject {
    /// The folder that has the project, without links.
    let directory: String
    let targets: [Target]
    let developmentRegion: String?

    struct Target {
        var id: String
        var name: String
        /// Such as "application" or "app-extension".
        var kind: String
        /// Full paths.
        var sources: [String] = []
        var resources: [String] = []
        /// The names of targets of the same project.
        var dependencies: [String] = []
        var products: [PackageProduct] = []
        /// Those of a release.
        var settings: [String: String] = [:]
    }

    struct PackageProduct: Equatable {
        var name: String
        var package: Package?
    }

    enum Package: Equatable {
        /// The requirement is as a package manifest has it.
        case remote(url: String, requirement: String)
        case local(path: String)
    }

    enum ReadError: Error, CustomStringConvertible {
        case noProject(String)
        case severalProjects([String])
        case unreadable(String)

        var description: String {
            switch self {
            case .noProject(let path): "There is no .xcodeproj in \(path). If a tool such as XcodeGen or Tuist makes it, run that first."
            case .severalProjects(let paths): "Say which project: \(paths.joined(separator: ", "))"
            case .unreadable(let path): "\(path) can't be read as an Xcode project. If a tool such as XcodeGen or Tuist makes it, run that first."
            }
        }
    }

    /// The project at a path, or the only one in the folder there.
    static func find(at path: String) throws -> String {
        if path.hasSuffix(".xcodeproj") || path.hasSuffix(".xcodeproj/") { return path }
        let found = ((try? FileManager.default.contentsOfDirectory(atPath: path)) ?? []).filter { $0.hasSuffix(".xcodeproj") }.sorted()
        guard let first = found.first else { throw ReadError.noProject(path) }
        guard found.count == 1 else { throw ReadError.severalProjects(found.map { "\(path)/\($0)" }) }
        return "\(path)/\(first)"
    }

    init(path: String) throws {
        let project = URL(fileURLWithPath: path).resolvingSymlinksInPath().standardizedFileURL
        guard let text = try? String(contentsOf: project.appendingPathComponent("project.pbxproj"), encoding: .utf8) else {
            throw ReadError.unreadable(path)
        }
        var parser = PropertyListText(text)
        guard let plist = parser.value() as? [String: Any], let objects = plist["objects"] as? [String: [String: Any]],
              let rootID = plist["rootObject"] as? String, let root = objects[rootID] else { throw ReadError.unreadable(path) }
        directory = project.deletingLastPathComponent().path
        let reader = Reader(objects: objects, root: root, directory: directory)
        developmentRegion = root["developmentRegion"] as? String
        targets = (root["targets"] as? [String] ?? []).compactMap(reader.target)
    }

    /// Follows the references between the objects of a project.
    private final class Reader {
        let objects: [String: [String: Any]]
        let root: [String: Any]
        let directory: String
        /// The paths of files and folders by their ids.
        private var paths: [String: String] = [:]
        private var children: [String: [String]] = [:]
        private var localPackages: [String] = []

        init(objects: [String: [String: Any]], root: [String: Any], directory: String) {
            (self.objects, self.root, self.directory) = (objects, root, directory)
            let source = (root["projectDirPath"] as? String).flatMap { $0.isEmpty ? nil : "\(directory)/\($0)" } ?? directory
            if let main = root["mainGroup"] as? String { place(main, in: source, source) }
            for (id, object) in objects where object["isa"] as? String == "XCLocalSwiftPackageReference" {
                guard let path = object["relativePath"] as? String else { continue }
                paths[id] = Self.standard("\(directory)/\(path)")
            }
            let folders = Set(paths.values).sorted()
            localPackages = folders.filter { FileManager.default.fileExists(atPath: "\($0)/Package.swift") }
        }

        static func standard(_ path: String) -> String { URL(fileURLWithPath: path).standardizedFileURL.path }

        private func place(_ id: String, in parent: String, _ source: String) {
            guard let object = objects[id], paths[id] == nil else { return }
            let own = object["path"] as? String
            let base = switch object["sourceTree"] as? String {
            case "SOURCE_ROOT": source
            case "<absolute>": ""
            default: parent
            }
            let path = own.map { $0.hasPrefix("/") || $0.dropFirst().hasPrefix(":/") ? $0 : Self.standard("\(base)/\($0)") } ?? base
            paths[id] = path
            children[id] = object["children"] as? [String]
            for child in children[id] ?? [] { place(child, in: path, source) }
        }

        func target(_ id: String) -> Target? {
            guard let object = objects[id], let name = object["name"] as? String else { return nil }
            var target = Target(
                id: id, name: name, kind: (object["productType"] as? String ?? "").replacingOccurrences(of: "com.apple.product-type.", with: "")
            )
            var productIDs = object["packageProductDependencies"] as? [String] ?? []
            for phaseID in object["buildPhases"] as? [String] ?? [] {
                guard let phase = objects[phaseID] else { continue }
                let files = (phase["files"] as? [String] ?? []).compactMap { objects[$0] }
                productIDs += files.compactMap { $0["productRef"] as? String }
                let found = files.compactMap { $0["fileRef"] as? String }.flatMap(files(of:))
                switch phase["isa"] as? String {
                case "PBXSourcesBuildPhase": target.sources += found
                case "PBXResourcesBuildPhase": target.resources += found
                default: break
                }
            }
            for file in synchronized(with: id, object) {
                if Self.isSource(file) { target.sources.append(file) } else { target.resources.append(file) }
            }
            target.sources = Self.unique(target.sources)
            target.resources = Self.unique(target.resources)
            for dependency in object["dependencies"] as? [String] ?? [] {
                if let other = objects[dependency]?["target"] as? String, let name = objects[other]?["name"] as? String {
                    target.dependencies.append(name)
                } else if let product = objects[dependency]?["productRef"] as? String {
                    productIDs.append(product)
                }
            }
            target.products = Self.unique(productIDs).compactMap(product).reduce(into: []) { all, product in
                if !all.contains(where: { $0.name == product.name }) { all.append(product) }
            }
            target.settings = settings(of: root).merging(settings(of: object)) { project, own in
                own.replacingOccurrences(of: "$(inherited)", with: project)
            }
            return target
        }

        private static func unique(_ all: [String]) -> [String] {
            var seen: Set<String> = []
            return all.filter { seen.insert($0).inserted }
        }

        static func isSource(_ path: String) -> Bool {
            ["swift", "m", "mm", "c", "cc", "cpp", "metal", "s"].contains(URL(fileURLWithPath: path).pathExtension.lowercased())
        }

        /// A file, or those of a group with one for each language.
        private func files(of id: String) -> [String] {
            if let children = children[id] { return children.flatMap(files(of:)) }
            return paths[id].map { [$0] } ?? []
        }

        // MARK: Folders whose files belong to a target without being listed

        private func synchronized(with target: String, _ object: [String: Any]) -> [String] {
            let own = object["fileSystemSynchronizedGroups"] as? [String] ?? []
            return objects.keys.sorted().flatMap { id -> [String] in
                guard let group = objects[id], group["isa"] as? String == "PBXFileSystemSynchronizedRootGroup", let folder = paths[id] else { return [] }
                let exceptions = (group["exceptions"] as? [String] ?? []).compactMap { objects[$0] }
                    .filter { $0["target"] as? String == target }.flatMap { $0["membershipExceptions"] as? [String] ?? [] }
                    .map { "\(folder)/\($0)" }
                if own.contains(id) {
                    return Self.contents(of: folder).filter { file in
                        !exceptions.contains { file == $0 || file.hasPrefix("\($0)/") }
                    }
                }
                // The exceptions of a folder that belongs to another target are what this one has of it.
                return exceptions.flatMap { path in
                    let isFolder = Self.isFolder(path) && !Self.isOneFile(path)
                    return isFolder ? Self.contents(of: path) : FileManager.default.fileExists(atPath: path) ? [path] : []
                }
            }
        }

        private static func isFolder(_ path: String) -> Bool {
            var isFolder: ObjCBool = false
            return FileManager.default.fileExists(atPath: path, isDirectory: &isFolder) && isFolder.boolValue
        }

        /// A folder that Xcode shows as one file.
        private static func isOneFile(_ path: String) -> Bool {
            ["xcassets", "bundle", "xcdatamodeld", "icon", "docc", "framework", "xcframework", "xcmappingmodel"]
                .contains(URL(fileURLWithPath: path).pathExtension.lowercased())
        }

        private static func contents(of folder: String) -> [String] {
            let names = ((try? FileManager.default.contentsOfDirectory(atPath: folder)) ?? []).filter { !$0.hasPrefix(".") }.sorted()
            return names.flatMap { name -> [String] in
                let path = "\(folder)/\(name)"
                return isFolder(path) && !isOneFile(path) ? contents(of: path) : [path]
            }
        }

        // MARK: Packages

        private func product(_ id: String) -> PackageProduct? {
            guard let object = objects[id], let raw = object["productName"] as? String else { return nil }
            let name = raw.hasPrefix("plugin:") ? String(raw.dropFirst("plugin:".count)) : raw
            if let packageID = object["package"] as? String, let package = objects[packageID] {
                if let url = package["repositoryURL"] as? String {
                    return PackageProduct(name: name, package: .remote(url: url, requirement: Self.requirement(package["requirement"] as? [String: Any] ?? [:])))
                }
                if let path = paths[packageID] { return PackageProduct(name: name, package: .local(path: path)) }
            }
            let folder = localPackages.first { folder in
                (try? String(contentsOfFile: "\(folder)/Package.swift", encoding: .utf8))?.contains("\"\(name)\"") == true
            }
            if let folder { return PackageProduct(name: name, package: .local(path: folder)) }
            // Xcode loses the reference at times; a package often has the name of its product.
            let remote = objects.keys.sorted().compactMap { objects[$0] }.first { object in
                guard let url = object["repositoryURL"] as? String else { return false }
                return URL(fileURLWithPath: url).lastPathComponent.replacingOccurrences(of: ".git", with: "").lowercased() == name.lowercased()
            }
            guard let remote, let url = remote["repositoryURL"] as? String else { return PackageProduct(name: name) }
            return PackageProduct(name: name, package: .remote(url: url, requirement: Self.requirement(remote["requirement"] as? [String: Any] ?? [:])))
        }

        static func requirement(_ requirement: [String: Any]) -> String {
            func value(_ key: String) -> String { "\"\(requirement[key] as? String ?? "1.0.0")\"" }
            return switch requirement["kind"] as? String {
            case "branch": "branch: \(value("branch"))"
            case "revision": "revision: \(value("revision"))"
            case "exactVersion": "exact: \(value("version"))"
            case "versionRange": "\(value("minimumVersion"))..<\(value("maximumVersion"))"
            case "upToNextMinorVersion": ".upToNextMinor(from: \(value("minimumVersion")))"
            default: "from: \(value("minimumVersion"))"
            }
        }

        // MARK: Settings

        private func settings(of object: [String: Any]) -> [String: String] {
            guard let list = (object["buildConfigurationList"] as? String).flatMap({ objects[$0] }) else { return [:] }
            let all = (list["buildConfigurations"] as? [String] ?? []).compactMap { objects[$0] }
            guard let chosen = all.first(where: { $0["name"] as? String == "Release" })
                ?? all.first(where: { $0["name"] as? String == list["defaultConfigurationName"] as? String }) ?? all.first else { return [:] }
            var settings: [String: String] = [:]
            if let file = (chosen["baseConfigurationReference"] as? String).flatMap({ paths[$0] }) { settings = Self.configuration(file) }
            for (key, value) in chosen["buildSettings"] as? [String: Any] ?? [:] {
                settings[key] = (value as? String) ?? (value as? [Any])?.compactMap { $0 as? String }.joined(separator: " ")
            }
            return settings
        }

        /// The settings of an `.xcconfig` file and those it includes.
        private static func configuration(_ path: String, depth: Int = 0) -> [String: String] {
            guard depth < 8, let text = try? String(contentsOfFile: path, encoding: .utf8) else { return [:] }
            var settings: [String: String] = [:]
            for line in text.split(whereSeparator: \.isNewline) {
                let line = line.trimmingCharacters(in: .whitespaces)
                if line.hasPrefix("#include"), let name = line.split(separator: "\"").dropFirst().first {
                    let file = URL(fileURLWithPath: path).deletingLastPathComponent().appendingPathComponent(String(name)).path
                    settings.merge(configuration(file, depth: depth + 1)) { $1 }
                } else if !line.hasPrefix("//"), let equals = line.firstIndex(of: "=") {
                    let value = line[line.index(after: equals)...].components(separatedBy: "//")[0]
                    settings[line[..<equals].trimmingCharacters(in: .whitespaces)] = value.trimmingCharacters(in: .whitespaces)
                }
            }
            return settings
        }
    }
}

extension TepXcodeProject.Target {
    /// A setting with the settings it names filled in. Nil if it is empty or names one that isn't known.
    func setting(_ name: String) -> String? {
        guard let value = settings[name].map({ expand($0, depth: 0) }), !value.isEmpty, !value.contains("$(") else { return nil }
        return value
    }

    private func expand(_ value: String, depth: Int) -> String {
        guard depth < 8 else { return value }
        return value.replacing(/\$[({]([A-Za-z0-9_]+)(?::([A-Za-z0-9]+))?[)}]/) { match in
            let key = String(match.1)
            let found: String
            if ["TARGET_NAME", "TARGETNAME"].contains(key) {
                found = name
            } else if key == "inherited" {
                found = ""
            } else if let value = settings[key] {
                found = expand(value, depth: depth + 1)
            } else {
                return "$(\(key))"
            }
            switch match.2 {
            case "c99extidentifier": return Self.identifier(found)
            case "rfc1034identifier": return String(found.map { $0.isLetter || $0.isNumber || "-.".contains($0) ? $0 : "-" })
            default: return found
            }
        }
    }

    static func identifier(_ name: String) -> String {
        let name = String(name.map { $0.isLetter || $0.isNumber || $0 == "_" ? $0 : "_" })
        return name.first?.isNumber == true ? "_\(name)" : name
    }

    /// What the target's code is imported as.
    var module: String { Self.identifier(setting("PRODUCT_MODULE_NAME") ?? setting("PRODUCT_NAME") ?? name) }
}

/// The old text form of property lists, in which Xcode writes projects. Foundation reads it only on Apple platforms.
struct PropertyListText {
    private let text: [UInt8]
    private var index = 0

    init(_ text: String) { self.text = Array(text.utf8) }

    /// A string, a `[Any]` or a `[String: Any]`. Nil if the text is something else.
    mutating func value() -> Any? {
        skipSpace()
        guard index < text.count else { return nil }
        switch text[index] {
        case UInt8(ascii: "{"):
            index += 1
            var result: [String: Any] = [:]
            while !take("}") {
                guard let key = string(), take("="), let value = value(), take(";") else { return nil }
                result[key] = value
            }
            return result
        case UInt8(ascii: "("):
            index += 1
            var result: [Any] = []
            while !take(")") {
                guard let value = value() else { return nil }
                result.append(value)
                if !take(",") {
                    guard take(")") else { return nil }
                    break
                }
            }
            return result
        default: return string()
        }
    }

    private mutating func take(_ character: Character) -> Bool {
        skipSpace()
        guard index < text.count, text[index] == character.asciiValue else { return false }
        index += 1
        return true
    }

    private mutating func skipSpace() {
        while index < text.count {
            if text[index] <= 32 {
                index += 1
            } else if text[index...].starts(with: Array("/*".utf8)) {
                index += 2
                while index < text.count, !text[index...].starts(with: Array("*/".utf8)) { index += 1 }
                index = min(index + 2, text.count)
            } else if text[index...].starts(with: Array("//".utf8)) {
                while index < text.count, text[index] != 10 { index += 1 }
            } else {
                return
            }
        }
    }

    private mutating func string() -> String? {
        skipSpace()
        guard index < text.count else { return nil }
        var result: [UInt8] = []
        let quote = text[index]
        guard quote == UInt8(ascii: "\"") || quote == UInt8(ascii: "'") else {
            while index < text.count, !Array(" \t\r\n;,=(){}\"".utf8).contains(text[index]) {
                result.append(text[index])
                index += 1
            }
            return result.isEmpty ? nil : String(decoding: result, as: UTF8.self)
        }
        index += 1
        while index < text.count, text[index] != quote {
            if text[index] == UInt8(ascii: "\\"), index + 1 < text.count {
                index += 1
                switch text[index] {
                case UInt8(ascii: "n"): result.append(10)
                case UInt8(ascii: "t"): result.append(9)
                case UInt8(ascii: "U"):
                    let digits = String(decoding: text[(index + 1)..<min(index + 5, text.count)], as: UTF8.self)
                    if let scalar = UInt32(digits, radix: 16).flatMap(Unicode.Scalar.init) { result += Array(String(scalar).utf8) }
                    index += 4
                default: result.append(text[index])
                }
            } else {
                result.append(text[index])
            }
            index += 1
        }
        guard index < text.count else { return nil }
        index += 1
        return String(decoding: result, as: UTF8.self)
    }
}
