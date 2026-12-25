import Foundation
import Testing
@testable import TepCLICore

@Suite("tepui adopt")
struct TepAdoptTests {
    private static let fixture = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("AdoptFixture")

    /// Runs with a copy of the fixture, whose path has no links.
    private func withCopy(_ body: (String) throws -> Void) throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("adopt-\(UUID().uuidString)")
        try FileManager.default.copyItem(at: Self.fixture, to: folder)
        defer { try? FileManager.default.removeItem(at: folder) }
        try body(folder.resolvingSymlinksInPath().path)
    }

    @Test("Property lists as Xcode writes them")
    func propertyLists() {
        var parser = PropertyListText(#"""
        // !$*UTF8*$!
        { a = b; /* a note */ "with space" = "a \"quote\" and \\ and\n"; list = (one, "two;", {x = 1.5; }, ); none = (); path = a/b_c.swift; }
        """#)
        let plist = parser.value() as? [String: Any]
        #expect(plist?["a"] as? String == "b")
        #expect(plist?["with space"] as? String == "a \"quote\" and \\ and\n")
        let list = plist?["list"] as? [Any]
        #expect(list?.count == 3 && list?[1] as? String == "two;" && (list?[2] as? [String: Any])?["x"] as? String == "1.5")
        #expect((plist?["none"] as? [Any])?.isEmpty == true && plist?["path"] as? String == "a/b_c.swift")
        var broken = PropertyListText("{ a = ; ")
        #expect(broken.value() == nil)
    }

    @Test("A project's targets have the files of their groups and folders")
    func targets() throws {
        try withCopy { root in
            let project = try TepXcodeProject(path: TepXcodeProject.find(at: root))
            func names(_ files: [String]?) -> [String] { (files ?? []).map { TepAdoption.relative($0, to: root) }.sorted() }
            let app = project.targets.first { $0.name == "Harvest" }, watch = project.targets.first { $0.name == "Harvest Watch" }
            #expect(names(app?.sources) == ["Harvest/Bridge.m", "Harvest/Crop.swift", "Harvest/HarvestApp.swift", "Pages/CropsPage.swift", "Pages/Shared.swift"])
            #expect(names(app?.resources) == [
                "Harvest/Assets.xcassets", "Harvest/de.lproj/Localizable.strings", "Harvest/en.lproj/Localizable.strings", "Pages/Assets.xcassets",
            ])
            // One file of a folder that belongs to the app.
            #expect(names(watch?.sources) == ["Pages/Shared.swift", "Watch/WatchApp.swift"])
            #expect(app?.setting("PRODUCT_BUNDLE_IDENTIFIER") == "org.example.Harvest" && app?.setting("SWIFT_VERSION") == "5.0")
            #expect(app?.dependencies == ["HarvestKit", "Harvest Watch"])
        }
    }

    @Test("The folder of files, also on a drive of Windows")
    func commonFolder() {
        #expect(TepAdoption.commonFolder(["/a/b/c.swift", "/a/b/d/e.swift"]) == "/a/b")
        #expect(TepAdoption.commonFolder(["D:/a/b/c.swift", "D:/a/b/d/e.swift"]) == "D:/a/b")
    }

    @Test("The package has what the project has, and leaves out the rest")
    func package() throws {
        try withCopy { root in
            let adoption = try TepAdoption(project: "\(root)/Harvest.xcodeproj")
            #expect(adoption.root == root && adoption.module == "Harvest" && adoption.isStarted && adoption.urlScheme == "harvest")
            let manifest = try #require(adoption.files.first { $0.path.hasSuffix("Package.swift") }).contents
            for line in [
                #".library(name: "HarvestBridge", type: .dynamic, targets: ["Harvest"])"#, #".executable(name: "Harvest", targets: ["HarvestLauncher"])"#,
                #".define("RIPE")"#, ".defaultIsolation(MainActor.self)", #""Pages/Draft.swift""#, #""Harvest/Old""#, #""Harvest/Bridge.m""#,
                #".process("Harvest/de.lproj")"#, "swiftLanguageModes: [.v5]", #"resources: [.process("Pages/Assets.xcassets")]"#,
            ] { #expect(manifest.contains(line), "\(line)") }
            #expect(!manifest.contains("DEBUG") && !manifest.contains("WidgetKit"))
            let entry = adoption.files.first { $0.path.hasSuffix("AppEntry.swift") }?.contents
            #expect(entry?.contains(#"let name = "Harvest Home""#) == true && entry?.contains("createAppSession(HarvestApp())") == true)
            #expect(adoption.notes.contains { $0.contains("Harvest/Bridge.m") } && adoption.notes.contains { $0.contains("Harvest Watch") })
            // It is only a mention behind `#if os(iOS)`.
            #expect(!adoption.notes.contains { $0.contains("WidgetKit") })
        }
    }

    @Test("A package that is there is not replaced")
    func existing() throws {
        try withCopy { root in
            var out: [String] = [], err: [String] = []
            let cli = TepCLI(writeOut: { out.append($0) }, writeErr: { err.append($0) })
            let file = "\(root)/Package.swift"
            try "// mine".write(toFile: file, atomically: true, encoding: .utf8)
            #expect(cli.run(arguments: ["adopt", root]) == 1)
            #expect(try String(contentsOfFile: file, encoding: .utf8) == "// mine")
            #expect(err.last?.contains("didn't write it") == true)
            #expect(cli.run(arguments: ["adopt", root, "--force", "--dry-run"]) == 0)
            #expect(try String(contentsOfFile: file, encoding: .utf8) == "// mine")
            #expect(cli.run(arguments: ["adopt", root, "--apple-only", "Nothing"]) == 1)
            #expect(cli.run(arguments: ["adopt", root, "--frobnicate"]) == 2)
        }
    }

    @Test("Local packages get TepUI at the end of their manifests, if that is asked for", arguments: ["\n", "\r\n"])
    func localPackages(lineEnd: String) throws {
        try withCopy { root in
            let project = "\(root)/Harvest.xcodeproj", manifests = ["Barn", "Weather"].map { "\(root)/Packages/\($0)/Package.swift" }
            for path in manifests {
                let text = try String(contentsOfFile: path, encoding: .utf8).replacingOccurrences(of: "\r\n", with: "\n")
                try text.replacingOccurrences(of: "\n", with: lineEnd).write(toFile: path, atomically: true, encoding: .utf8)
            }
            let careful = try TepAdoption(project: project)
            #expect(!careful.files.contains { manifests.contains($0.path) })
            #expect(careful.notes.contains { $0.contains("Packages/Barn, Packages/Weather") && $0.contains("--change-packages") })

            let adoption = try TepAdoption(project: project, tepuiPath: "../TepUI", changesPackages: true)
            #expect(!adoption.notes.contains { $0.contains("--change-packages") })
            let texts = manifests.map { path in adoption.files.first { $0.path == path }?.contents ?? "" }
            // `Stock` needs nothing, and `Weather` only what Foundation is made of elsewhere.
            #expect(texts[0].contains(#""Barn": ["Combine", "SwiftUI"],"#) && !texts[0].contains(#""Stock": ["#) && texts[1].contains(#""Weather": [],"#))
            #expect(texts.map { $0.contains(#"package.dependencies.append(.package(path: "../../../TepUI"))"#) } == [true, false])
            for (path, text) in zip(manifests, texts) {
                #expect(text.replacingOccurrences(of: lineEnd, with: "").contains(/[\r\n]/) == false)
                #expect(text.hasPrefix(try String(contentsOfFile: path, encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines)))
                try text.write(toFile: path, atomically: true, encoding: .utf8)
            }
            // Once is enough.
            let again = try TepAdoption(project: project, changesPackages: true)
            #expect(!again.files.contains { manifests.contains($0.path) } && !again.notes.contains { $0.contains("local package") })
        }
    }

    @Test("The targets that a manifest has, with their folders")
    func manifestTargets() {
        let targets = TepAdoption.LocalPackage.targets("""
        targets: [
            // .target(name: "Old"),
            .target(name: "A", dependencies: [.target(name: "B"), .target(name: "C", condition: .when(platforms: [.iOS]))], path: "Code/A"),
            .executableTarget(
                name: "B"
                , dependencies: []),
            .testTarget(name: "ATests", path: "Checks"), .binaryTarget(name: "D", path: "D.xcframework"),
            .target(name: "E"), .target(name: "C", resources: [.process("path: (")], path: "Code/C"),
        ]
        """)
        #expect(targets.map { "\($0.name) \($0.path ?? "-")" } == ["A Code/A", "B -", "E -", "C Code/C"])
    }

    @Test("Package requirements are as a manifest has them")
    func requirements() throws {
        let objects = """
        { objects = {
            P = {isa = PBXProject; targets = (T); };
            T = {isa = PBXNativeTarget; name = App; productType = "com.apple.product-type.application"; packageProductDependencies = (D1, D2, D3); };
            D1 = {isa = XCSwiftPackageProductDependency; package = R1; productName = One; };
            D2 = {isa = XCSwiftPackageProductDependency; package = R2; productName = Two; };
            D3 = {isa = XCSwiftPackageProductDependency; productName = Three; };
            R1 = {isa = XCRemoteSwiftPackageReference; repositoryURL = "https://example.org/one.git"; requirement = {kind = upToNextMajorVersion; minimumVersion = 1.2.0; }; };
            R2 = {isa = XCRemoteSwiftPackageReference; repositoryURL = "https://example.org/two"; requirement = {kind = versionRange; minimumVersion = 1.0.0; maximumVersion = 3.0.0; }; };
            R3 = {isa = XCRemoteSwiftPackageReference; repositoryURL = "https://example.org/three.git"; requirement = {kind = branch; branch = main; }; };
        }; rootObject = P; }
        """
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("req-\(UUID().uuidString)/App.xcodeproj")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder.deletingLastPathComponent()) }
        try objects.write(to: folder.appendingPathComponent("project.pbxproj"), atomically: true, encoding: .utf8)
        let products = try TepXcodeProject(path: folder.path).targets.first?.products
        #expect(products?.map(\.package) == [
            .remote(url: "https://example.org/one.git", requirement: #"from: "1.2.0""#),
            .remote(url: "https://example.org/two", requirement: #""1.0.0"..<"3.0.0""#),
            .remote(url: "https://example.org/three.git", requirement: #"branch: "main""#),
        ])
    }

    @Test("Which struct starts the app, and what a line imports")
    func scanning() throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("entry-\(UUID().uuidString).swift")
        defer { try? FileManager.default.removeItem(at: file) }
        for (text, name) in [
            ("@main\nstruct A: App {", "A"), ("@main // here\n@MainActor\npublic struct B: SwiftUI.App, Sendable {", "B"),
            ("@main\nclass D: UIResponder, UIApplicationDelegate {", nil), ("// @main\nstruct E: App {", nil),
        ] as [(String, String?)] {
            try text.write(to: file, atomically: true, encoding: .utf8)
            #expect(TepAdoption.entry(in: [file.path]) == name, "\(text)")
        }
        #expect(["import A", "@testable import B", "@preconcurrency import C.D", "public import struct E.F", "// import G", "let x = \"import H\""]
            .map(TepAdoption.Imports.module) == ["A", "B", "C", "E", nil, nil])
    }
}
