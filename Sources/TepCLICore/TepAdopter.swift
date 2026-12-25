import Foundation

/// `tepui adopt`: a Swift package beside an Xcode project that builds the project's app for the other platforms.
/// It moves and changes no file of the app, but for the manifests of its local packages if told to.
struct TepAdoption {
    /// Where the package goes.
    let root: String
    /// The module of the app's code.
    let module: String
    let bundleID: String?
    /// Of links that open the app.
    let urlScheme: String?
    let files: [TepPackageFileWrite]
    /// What was taken over.
    let summary: [String]
    /// What someone has to look at.
    let notes: [String]

    /// Whether something starts the app.
    let isStarted: Bool

    var bridge: String { "\(module)Bridge" }

    enum AdoptError: Error, CustomStringConvertible {
        case noApp(String)
        case severalApps([String])
        case unknownTarget(String, [String])
        case unknownProduct(String, [String])
        case hasPackage(String, isOurs: Bool)

        var description: String {
            switch self {
            case .noApp(let path): "\(path) has no app with Swift sources."
            case .severalApps(let names): "The project has several apps. Say which one, with --target: \(names.joined(separator: ", "))"
            case .unknownTarget(let name, let names): "There is no app '\(name)' in the project, only: \(names.joined(separator: ", "))"
            case .unknownProduct(let name, let names): "The app uses no package product '\(name)', only: \(names.joined(separator: ", "))"
            case .hasPackage(let path, let isOurs):
                isOurs
                    ? "\(path) is from an earlier `tepui adopt`. --force writes it again, without the changes made to it since."
                    : """
                    \(path) is there already, and `tepui adopt` didn't write it. Add the app to that package by hand, with \
                    --dry-run --force to see what it needs, or move the package to a folder of its own. --force replaces it.
                    """
            }
        }
    }

    /// Imports that TepUI has something for, off Apple platforms.
    static let standIns: Set = [
        "SwiftUI", "Combine", "UniformTypeIdentifiers", "OSLog", "os", "CoreGraphics", "CoreTransferable", "Accessibility", "StoreKit",
        "Charts", "AVKit", "PhotosUI", "SwiftData", "CoreLocation", "CoreMedia", "TipKit", "MapKit",
    ]
    /// Imports that need nothing.
    static let everywhere: Set = [
        "Swift", "Foundation", "FoundationEssentials", "FoundationNetworking", "FoundationXML", "Observation", "Dispatch", "RegexBuilder",
        "Synchronization", "Testing", "XCTest", "_Concurrency", "Distributed", "TepCore", "TepUI", "TepAdaptive",
    ]

    static let mark = "Written by `tepui adopt`"

    // MARK: Planning

    /// - Parameters:
    ///   - appleOnly: package products that can't be built for the other platforms.
    ///   - changesPackages: whether the manifests of the app's local packages get TepUI too.
    init(
        project path: String, target name: String? = nil, tepuiPath: String? = nil, bundleID: String? = nil, appleOnly: Set<String> = [], changesPackages: Bool = false,
        force: Bool = false
    ) throws {
        let project = try TepXcodeProject(path: path)
        let apps = project.targets.filter { target in
            let system = "\(target.setting("SDKROOT") ?? "") \(target.setting("SUPPORTED_PLATFORMS") ?? "")"
            let isSmall = ["watchos", "appletvos"].contains { system.contains($0) } && !system.contains("iphoneos") && !system.contains("macosx")
            return target.kind == "application" && !isSmall && target.sources.contains { $0.hasSuffix(".swift") }
        }
        let app: TepXcodeProject.Target
        if let name {
            guard let named = apps.first(where: { $0.name == name }) else { throw AdoptError.unknownTarget(name, apps.map(\.name)) }
            app = named
        } else {
            guard let first = apps.first else { throw AdoptError.noApp(path) }
            guard apps.count == 1 else { throw AdoptError.severalApps(apps.map(\.name)) }
            app = first
        }

        // The app and the frameworks it is made of.
        var parts = [app], queue = app.dependencies, notes: [String] = []
        while !queue.isEmpty {
            let name = queue.removeFirst()
            guard !parts.contains(where: { $0.name == name }), let other = project.targets.first(where: { $0.name == name }) else { continue }
            if ["framework", "framework.static", "library.static", "library.dynamic"].contains(other.kind) {
                parts.append(other)
                queue += other.dependencies
            } else {
                notes.append("\(name) (\(other.kind)) belongs to the app on Apple platforms only and is left out.")
            }
        }

        let all = parts.flatMap(\.sources).filter { $0.hasSuffix(".swift") } + [project.directory + "/x"]
        let root = Self.commonFolder(all)
        let existing = "\(root)/Package.swift"
        if !force, FileManager.default.fileExists(atPath: existing) {
            throw AdoptError.hasPackage(existing, isOurs: (try? String(contentsOfFile: existing, encoding: .utf8))?.contains(Self.mark) == true)
        }
        self.root = root
        let info = Self.information(app, in: project.directory)
        let appName = app.setting("INFOPLIST_KEY_CFBundleDisplayName") ?? info["CFBundleDisplayName"] as? String ?? app.setting("PRODUCT_NAME") ?? app.name
        urlScheme = (info["CFBundleURLTypes"] as? [[String: Any]] ?? []).flatMap { $0["CFBundleURLSchemes"] as? [String] ?? [] }
            .first { $0.wholeMatch(of: /[a-z][a-z0-9+.\-]*/) != nil }
        module = app.module
        isStarted = Self.entry(in: app.sources) != nil
        self.bundleID = bundleID ?? app.setting("PRODUCT_BUNDLE_IDENTIFIER")

        let products = Set(parts.flatMap(\.products).map(\.name))
        if let unknown = appleOnly.subtracting(products).sorted().first { throw AdoptError.unknownProduct(unknown, products.sorted()) }
        var manifest = Manifest(name: app.module, appleOnly: appleOnly, language: app.setting("SWIFT_VERSION"), region: project.developmentRegion)
        if let tepuiPath {
            manifest.tepuiPackage = URL(fileURLWithPath: tepuiPath).standardizedFileURL.lastPathComponent
            manifest.dependencies = [".package(path: \(Self.quoted(tepuiPath)))"]
        } else {
            manifest.dependencies = [".package(url: \"https://github.com/vindhyadatascience/TepUI.git\", branch: \"main\")"]
        }

        let entry = Self.entry(in: app.sources)
        let modules = Set(parts.map(\.module))
        var apple: [String: [String]] = [:], sourceCount = 0, written: [TepPackageFileWrite] = []
        let layouts = parts.map { Layout($0, root: root) }
        // Folders that aren't there yet.
        var coming = zip(parts, layouts).flatMap { part, layout in layout.others.indices.map { "TepUI/\(part.module)Resources\($0 + 2)" } }
        if entry != nil { coming += ["Android", "TepUI/App", "TepUI/Launcher"] }
        for (part, layout) in zip(parts, layouts) {
            sourceCount += layout.swiftFiles.count
            let imports = Imports(layout.swiftFiles.map { "\(root)/\($0)" })
            for (name, files) in imports.unguarded where !Self.standIns.contains(name) && !Self.everywhere.contains(name) {
                if !modules.contains(name), !["UIKit", "AppKit"].contains(name) { apple[name, default: []] += files }
            }
            notes += layout.notes
            // A target can't have two resources of one name, so another one has the second.
            var more: [String] = []
            for (index, resource) in layout.others.enumerated() {
                let name = "\(part.module)Resources\(index + 2)", folder = "TepUI/\(name)"
                more.append(name)
                manifest.targets.append(manifest.resourceTarget(name, resource, exclude: Layout.others(than: [folder, resource], root: root, coming: coming)))
                written.append(TepPackageFileWrite(path: "\(root)/\(folder)/\(name).swift", contents: "// \(Self.mark), for \(resource).\n"))
                if resource.hasSuffix(".xcassets") {
                    notes.append("Names such as Color.accent and Image(.logo) are only made for the first of the catalogs, not for \(resource).")
                }
            }
            let start = part.id == app.id && entry != nil ? ["TepUI/App"] : []
            let exclude = Layout.others(than: layout.swiftFiles + layout.resources + start, root: root, coming: coming)
            manifest.targets.append(manifest.target(part, layout, imports, isApp: part.id == app.id, among: parts, others: more, exclude: exclude))
            for product in part.products {
                switch product.package {
                case .remote(let url, let requirement): manifest.depend(".package(url: \(Self.quoted(url)), \(requirement))")
                case .local(let path): manifest.depend(".package(path: \(Self.quoted(Self.relative(path, to: root))))")
                case nil: notes.append("The package of \(product.name) wasn't found in the project; add it to Package.swift.")
                }
            }
        }
        // The app's own packages, but for those that only have products of the Apple app.
        let folders = parts.flatMap(\.products).compactMap { product -> String? in
            if case .local(let path) = product.package, !appleOnly.contains(product.name) { path } else { nil }
        }
        let local = LocalPackage.all(at: folders)
        for package in local {
            for (name, files) in package.apple { apple[name, default: []] += files }
        }
        let missing = local.filter { !$0.modules.isEmpty }
        for package in missing where changesPackages {
            var tepui = manifest.dependencies[0]
            if let tepuiPath, !tepuiPath.hasPrefix("/"), !tepuiPath.contains(":") {
                tepui = ".package(path: \(Self.quoted(Self.relative(Self.withoutDots("\(root)/\(tepuiPath)"), to: package.folder))))"
            }
            written.append(TepPackageFileWrite(path: "\(package.folder)/Package.swift", contents: package.changed(tepui: tepui, named: manifest.tepuiPackage)))
        }
        if !changesPackages, !missing.isEmpty {
            let names = missing.map { Self.relative($0.folder, to: root) }.joined(separator: ", ")
            notes.append("""
            \(missing.count == 1 ? "A local package needs" : "\(missing.count) local packages need") TepUI's modules too: \(names). With --change-packages this command \
            adds them at the end of \(missing.count == 1 ? "its" : "each") Package.swift.
            """)
        }

        // A package's modules can have other names than its products, so say only what is Apple's for sure.
        for (name, files) in apple.sorted(by: { ($1.value.count, $0.key) < ($0.value.count, $1.key) }) where Self.isApple(name) {
            let more = files.count > 1 ? " and \(files.count - 1) more" : ""
            notes.append("\(name) has no counterpart: \(Self.relative(files.sorted()[0], to: root))\(more).")
        }

        if let entry {
            manifest.hasLauncher = true
            written += [
                TepPackageFileWrite(path: "\(root)/TepUI/App/AppEntry.swift", contents: Self.entryFile(entry, name: appName)),
                TepPackageFileWrite(path: "\(root)/TepUI/Launcher/Launcher.swift", contents: Self.launcherFile(app.module)),
            ]
        } else {
            notes.insert("There is no `@main struct …: App`, so nothing starts the app on other platforms. Give it one, then run this again.", at: 0)
        }
        written.insert(TepPackageFileWrite(path: "\(root)/Package.swift", contents: manifest.text), at: 0)
        files = written
        let packages = products.subtracting(appleOnly).sorted()
        summary = [
            "\(app.name): \(sourceCount) Swift files in \(parts.count == 1 ? "one module" : "\(parts.count) modules (\(parts.map(\.module).joined(separator: ", ")))")",
        ] + (packages.isEmpty ? [] : [
            "Package products: \(packages.joined(separator: ", "))",
            "Those that can't be built for other platforms (Apple binaries, or views of their own) go in --apple-only <names>.",
        ])
        self.notes = notes
    }

    /// The target's Info.plist, without the entries that name a setting that isn't known.
    private static func information(_ target: TepXcodeProject.Target, in directory: String) -> [String: Any] {
        guard let file = target.setting("INFOPLIST_FILE"), let data = FileManager.default.contents(atPath: "\(directory)/\(file)"),
              let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any] else { return [:] }
        return plist.filter { ($0.value as? String)?.contains("$(") != true }
    }

    // MARK: Paths

    static func commonFolder(_ files: [String]) -> String {
        var common = files.first.map { Array($0.split(separator: "/").dropLast()) } ?? []
        for file in files.dropFirst() {
            common = Array(zip(common, file.split(separator: "/").dropLast()).prefix { $0 == $1 }.map(\.0))
        }
        // On Windows paths begin with the drive.
        return (files.first?.hasPrefix("/") == false ? "" : "/") + common.joined(separator: "/")
    }

    static func relative(_ path: String, to root: String) -> String {
        let path = path.split(separator: "/"), root = root.split(separator: "/")
        let shared = zip(path, root).prefix { $0 == $1 }.count
        let parts = Array(repeating: "..", count: root.count - shared) + path.dropFirst(shared).map(String.init)
        return parts.isEmpty ? "." : parts.joined(separator: "/")
    }

    /// Foundation's own way also leaves out the `/private` of macOS's temporary folders, which other paths then have.
    static func withoutDots(_ path: String) -> String {
        var parts: [Substring] = []
        for part in path.split(separator: "/") where part != "." {
            if part == "..", !parts.isEmpty { parts.removeLast() } else { parts.append(part) }
        }
        return (path.hasPrefix("/") ? "/" : "") + parts.joined(separator: "/")
    }

    static func quoted(_ text: String) -> String {
        "\"" + text.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\""
    }

    // MARK: Files that are written

    private static func entryFile(_ app: String, name: String) -> String {
        """
        // \(mark): starts the app where Xcode's project doesn't.

        #if os(Android)
        import TepAndroid
        import TepCore

        @_cdecl("tepui_app_create_android_session")
        public func tepui_app_create_android_session() -> UInt64 {
            TepUIThread.withUIThread {
                TepAppLauncher.appName = TepAppEntry.name
                return TepAndroidSessionRegistry.shared.createAppSession(\(app)())
            } ?? 0
        }
        #elseif os(Windows)
        import TepCore
        import TepWinUI

        @_cdecl("tepui_app_create_winui_session")
        public func tepui_app_create_winui_session() -> UInt64 {
            TepUIThread.withUIThread {
                TepAppLauncher.appName = TepAppEntry.name
                return TepWinUISessionRegistry.shared.createAppSession(\(app)())
            } ?? 0
        }
        #elseif os(Linux)
        import TepCore
        #else
        import SwiftUI
        #endif

        public enum TepAppEntry {
            nonisolated static let name = \(quoted(name))

            #if os(Android) || os(Windows)
            public static func main() { print("\\(name) runs from its host here, which loads its library.") }
            #else
            @MainActor public static func main() {
                #if os(Linux)
                TepAppLauncher.appName = name
                #endif
                \(app).main()
            }
            #endif
        }

        """
    }

    private static func launcherFile(_ module: String) -> String {
        """
        // Written by `tepui adopt`.

        import \(module)

        @main
        struct Launcher {
            @MainActor static func main() { TepAppEntry.main() }
        }

        """
    }

    /// The name of the app's `App`.
    static func entry(in sources: [String]) -> String? {
        for file in sources where file.hasSuffix(".swift") {
            guard let text = try? String(contentsOfFile: file, encoding: .utf8), text.contains("@main") else { continue }
            let pattern = /(?m)^\s*@main\b(?:\s|@\w+(?:\([^)]*\))?|\/\/[^\n]*|public|internal|final)*(?:struct|class|enum)\s+(\w+)\s*:\s*([^{]*)\{/
            for match in text.matches(of: pattern) {
                let kinds = match.2.split { !$0.isLetter && !$0.isNumber && $0 != "." }
                if kinds.contains(where: { ["App", "SwiftUI.App"].contains($0) }) { return String(match.1) }
            }
        }
        return nil
    }

    static func isApple(_ module: String) -> Bool { appleModules.contains(module) }

    private static let appleModules: Set = [
        "ARKit", "AVFAudio", "AVFoundation", "Accelerate", "ActivityKit", "AdServices", "AlarmKit", "AppIntents", "AppTrackingTransparency", "AudioToolbox",
        "AuthenticationServices", "BackgroundTasks", "CallKit", "Carbon", "CarPlay", "ClockKit", "CloudKit", "Cocoa", "CommonCrypto", "Contacts", "ContactsUI",
        "CoreAudio", "CoreBluetooth", "CoreData", "CoreFoundation", "CoreHaptics", "CoreImage", "CoreML", "CoreMotion", "CoreNFC", "CoreServices",
        "CoreSpotlight", "CoreTelephony", "CoreText", "CoreVideo", "CryptoKit", "DeviceActivity", "EventKit", "EventKitUI", "FamilyControls",
        "FileProvider", "FoundationModels", "GameController", "GameKit", "HealthKit", "HomeKit", "IOKit", "ImageIO", "ImagePlayground", "Intents",
        "IntentsUI", "JavaScriptCore", "LocalAuthentication", "MLKit", "MediaPlayer", "MessageUI", "Messages", "Metal", "MetalKit", "MultipeerConnectivity",
        "MusicKit", "NaturalLanguage", "Network", "NetworkExtension", "NotificationCenter", "ObjectiveC", "PDFKit", "PassKit", "PencilKit", "Photos",
        "QuartzCore", "QuickLook", "QuickLookThumbnailing", "RealityKit", "SafariServices", "SceneKit", "Security", "ServiceManagement", "SharedWithYou",
        "ShazamKit", "Speech", "SpriteKit", "SystemConfiguration", "Translation", "UserNotifications", "Vision", "VisionKit", "WatchConnectivity",
        "WatchKit", "WeatherKit", "WebKit", "WidgetKit", "WorkoutKit", "Darwin",
    ]
}

// MARK: - Imports

extension TepAdoption {
    /// The modules that files import, with the files.
    struct Imports {
        /// Also those behind a condition.
        var all: Set<String> = []
        /// Those of every platform.
        var unguarded: [String: [String]] = [:]

        init(_ files: [String]) {
            for file in files {
                guard let text = try? String(contentsOfFile: file, encoding: .utf8) else { continue }
                var depth = 0, own: Set<String> = []
                for line in text.split(whereSeparator: \.isNewline) {
                    let line = line.trimmingCharacters(in: .whitespaces)
                    if line.hasPrefix("#if") { depth += 1 } else if line.hasPrefix("#endif") { depth = max(depth - 1, 0) }
                    guard line.contains("import "), let name = Self.module(line) else { continue }
                    all.insert(name)
                    if depth == 0 { own.insert(name) }
                }
                for name in own { unguarded[name, default: []].append(file) }
            }
        }

        static func module(_ line: String) -> String? {
            let pattern = /^(?:@\w+(?:\([^)]*\))?\s+)*(?:(?:public|internal|package|private|fileprivate)\s+)?import\s+(?:(?:struct|class|enum|protocol|func|var|let|typealias|actor)\s+)?(\w+)/
            return line.prefixMatch(of: pattern).map { String($0.1) }
        }
    }
}

// MARK: - Which files a target has

extension TepAdoption {
    /// The files of a target as a package manifest says them. All paths are from the root.
    struct Layout {
        var swiftFiles: [String]
        var resources: [String] = []
        /// Resources with the name of an earlier one.
        var others: [String] = []
        var notes: [String] = []

        init(_ target: TepXcodeProject.Target, root: String) {
            let fm = FileManager.default
            let isInside = { (path: String) in path.hasPrefix(root + "/") }
            swiftFiles = target.sources.filter { $0.hasSuffix(".swift") && isInside($0) && fm.fileExists(atPath: $0) }.map { TepAdoption.relative($0, to: root) }
            let foreign = target.sources.filter { path in !["swift", "docc", "xcdatamodel", "xcdatamodeld"].contains(URL(fileURLWithPath: path).pathExtension) }
            if !foreign.isEmpty {
                let kinds = Set(foreign.map { URL(fileURLWithPath: $0).pathExtension }).sorted().joined(separator: ", ")
                notes.append("\(foreign.count == 1 ? "A file" : "\(foreign.count) files") in other languages (.\(kinds)) \(foreign.count == 1 ? "is" : "are") left out: \(TepAdoption.relative(foreign[0], to: root))\(foreign.count > 1 ? " …" : "")")
            }

            // Resources, each name once.
            var names: Set<String> = []
            for path in target.resources where isInside(path) && fm.fileExists(atPath: path) {
                let url = URL(fileURLWithPath: path), kind = url.pathExtension.lowercased()
                if ["xcdatamodeld", "storyboard", "xib", "intentdefinition", "icon"].contains(kind) {
                    if kind != "icon" { notes.append("\(TepAdoption.relative(path, to: root)) only works on Apple platforms.") }
                    continue
                }
                if ["plist", "entitlements", "xcconfig", "xcprivacy", "md", "docc", "h", "pch", "modulemap", "xctestplan", "storekit"].contains(kind),
                   kind != "plist" || url.lastPathComponent.hasSuffix("Info.plist") { continue }
                // A language is a folder.
                let language = url.deletingLastPathComponent()
                let resource = language.pathExtension == "lproj" ? language.path : path
                let relative = TepAdoption.relative(resource, to: root)
                guard !resources.contains(relative) else { continue }
                let name = language.pathExtension == "lproj" ? "\(language.lastPathComponent)/\(url.lastPathComponent)" : url.lastPathComponent
                guard names.insert(name).inserted else {
                    others.append(relative)
                    continue
                }
                resources.append(relative)
            }

            swiftFiles.sort()
        }

        /// All that is in the folder of the package besides these files and folders. (A manifest can name the folders
        /// of its sources instead, but not if resources are in them.)
        static func others(than kept: [String], root: String, coming: [String]) -> [String] {
            let kept = Set(kept)
            var folders: Set<String> = []
            for path in kept {
                var parts = path.split(separator: "/").dropLast()
                while !parts.isEmpty {
                    folders.insert(parts.joined(separator: "/"))
                    parts = parts.dropLast()
                }
            }
            func others(in folder: String) -> [String] {
                let names = Set((try? FileManager.default.contentsOfDirectory(atPath: "\(root)/\(folder)")) ?? [])
                    .union(coming.filter { folder.isEmpty || $0.hasPrefix(folder + "/") }.map { path in
                        String(path.dropFirst(folder.isEmpty ? 0 : folder.count + 1).split(separator: "/")[0])
                    })
                return names.sorted().flatMap { name -> [String] in
                    let path = folder.isEmpty ? name : "\(folder)/\(name)"
                    if name.hasPrefix(".") || path == "Package.swift" || path == "Package.resolved" || kept.contains(path) { return [] }
                    return folders.contains(path) ? others(in: path) : [path]
                }
            }
            return others(in: "")
        }
    }
}

// MARK: - Package.swift

extension TepAdoption {
    struct Manifest {
        var name: String
        var appleOnly: Set<String> = []
        var language: String?
        var region: String?
        var tepuiPackage = "TepUI"
        var dependencies: [String] = []
        var targets: [String] = []
        var hasLauncher = false

        mutating func depend(_ dependency: String) {
            if !dependencies.contains(dependency) { dependencies.append(dependency) }
        }

        private func list(_ values: [String], indent: Int) -> String {
            let space = String(repeating: " ", count: indent)
            return values.isEmpty ? "[]" : "[\n" + values.map { "\(space)    \($0),\n" }.joined() + "\(space)]"
        }

        func resourceTarget(_ name: String, _ resource: String, exclude: [String]) -> String {
            """
            .target(
                        name: \(TepAdoption.quoted(name)),
                        path: ".",
                        exclude: \(list(exclude.map(TepAdoption.quoted), indent: 12)),
                        resources: [.process(\(TepAdoption.quoted(resource)))]
                    )
            """
        }

        func target(
            _ part: TepXcodeProject.Target, _ layout: Layout, _ imports: Imports, isApp: Bool, among parts: [TepXcodeProject.Target], others: [String], exclude: [String]
        ) -> String {
            var dependencies = part.dependencies.compactMap { name in parts.first { $0.name == name }.map { TepAdoption.quoted($0.module) } }
            dependencies += others.map(TepAdoption.quoted)
            for product in part.products {
                guard let package = product.package else { continue }
                let folder = switch package {
                case .remote(let url, _): URL(fileURLWithPath: url).lastPathComponent
                case .local(let path): URL(fileURLWithPath: path).lastPathComponent
                }
                let identity = folder.hasSuffix(".git") ? String(folder.dropLast(4)) : folder
                dependencies.append(".product(name: \(TepAdoption.quoted(product.name)), package: \(TepAdoption.quoted(identity))\(appleOnly.contains(product.name) ? ", condition: onApple" : ""))")
            }
            let standIns = imports.all.intersection(TepAdoption.standIns).union(["SwiftUI", "Combine"]).sorted()
            dependencies += standIns.map { ".product(name: \"\($0)\", package: \"\(tepuiPackage)\", condition: elsewhere)" }
            let native = ["UIKit", "AppKit"].filter { imports.unguarded[$0] != nil }
            dependencies += native.map { ".product(name: \"Tep\($0)\", package: \"\(tepuiPackage)\", condition: elsewhere)" }
            if isApp {
                dependencies += [
                    ".product(name: \"TepCore\", package: \"\(tepuiPackage)\", condition: elsewhere)",
                    ".product(name: \"TepAndroid\", package: \"\(tepuiPackage)\", condition: .when(platforms: [.android]))",
                    ".product(name: \"TepWinUI\", package: \"\(tepuiPackage)\", condition: .when(platforms: [.windows]))",
                ]
            }

            var settings = (part.setting("SWIFT_ACTIVE_COMPILATION_CONDITIONS") ?? "").split(separator: " ").map(String.init)
                .filter { $0 != "DEBUG" && TepXcodeProject.Target.identifier($0) == $0 }.map { ".define(\"\($0)\")" }
            if part.setting("SWIFT_DEFAULT_ACTOR_ISOLATION") == "MainActor" { settings.append(".defaultIsolation(MainActor.self)") }
            if part.setting("SWIFT_APPROACHABLE_CONCURRENCY") == "YES" {
                settings += ["InferIsolatedConformances", "NonisolatedNonsendingByDefault"].map { ".enableUpcomingFeature(\"\($0)\")" }
            }
            settings.append("filesImport")
            for name in native { settings.append(".unsafeFlags([\"-module-alias\", \"\(name)=Tep\(name)\"], .when(platforms: others))") }
            // The launcher has the `main` of the program.
            if isApp { settings.append(".unsafeFlags([\"-Xfrontend\", \"-entry-point-function-name\", \"-Xfrontend\", \"\(part.module)_app_main\"])") }

            var lines = ["name: \(TepAdoption.quoted(part.module))", "dependencies: \(list(dependencies, indent: 12))", "path: \".\""]
            if !exclude.isEmpty { lines.append("exclude: \(list(exclude.map(TepAdoption.quoted), indent: 12))") }
            if !layout.resources.isEmpty {
                lines.append("resources: \(list(layout.resources.map { ".process(\(TepAdoption.quoted($0)))" }, indent: 12))")
            }
            lines.append("swiftSettings: \(list(settings, indent: 12))")
            if layout.resources.contains(where: { $0.hasSuffix(".xcassets") || $0.hasSuffix(".xcstrings") }) {
                lines.append("plugins: [.plugin(name: \"TepResourceSymbols\", package: \"\(tepuiPackage)\")]")
            }
            return ".target(\n            " + lines.joined(separator: ",\n            ") + "\n        )"
        }

        var text: String {
            var products = [".library(name: \"\(name)Bridge\", type: .dynamic, targets: [\"\(name)\"])"]
            var targets = targets
            if hasLauncher {
                products.append(".executable(name: \"\(name)\", targets: [\"\(name)Launcher\"])")
                targets.append(".executableTarget(name: \"\(name)Launcher\", dependencies: [\"\(name)\"], path: \"TepUI/Launcher\")")
            }
            let old = language.flatMap { Double($0.split(separator: ".").prefix(1).joined()) }.map { $0 < 6 } ?? true
            return """
            // swift-tools-version: 6.2
            // Written by `tepui adopt` from the Xcode project, which still builds the app for Apple platforms.
            import PackageDescription

            let others: [Platform] = [.linux, .windows, .android]
            /// TepUI's modules stand in for Apple's there.
            let elsewhere = TargetDependencyCondition.when(platforms: others)
            let onApple = TargetDependencyCondition.when(platforms: [.macOS, .iOS])
            /// On Apple platforms, files that import only Foundation can use these too.
            let filesImport = SwiftSetting.unsafeFlags(
                ["Observation", "FoundationNetworking", "Combine", "SwiftUI"].flatMap { ["-Xfrontend", "-import-module", "-Xfrontend", $0] },
                .when(platforms: others)
            )

            let package = Package(
                name: \(TepAdoption.quoted(name)),
                defaultLocalization: \(TepAdoption.quoted(region.flatMap { $0 == "English" ? "en" : $0 } ?? "en")),
                platforms: [.macOS(.v14), .iOS(.v17)],
                products: \(list(products, indent: 4)),
                dependencies: \(list(dependencies, indent: 4)),
                targets: \(list(targets, indent: 4)),
                swiftLanguageModes: [\(old ? ".v5" : ".v6")]
            )

            """
        }
    }
}
