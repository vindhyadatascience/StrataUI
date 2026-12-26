import Foundation
import Testing
@testable import TepCLICore

@Suite("TepCLI Core: 11-Triple Matrix, Doctor Diagnostics, SDK Installer & Cross-Build Planner")
struct TepCLITests {
    private struct MockRunner: TepCommandRunner {
        let outputs: [String: TepCommandResult]
        let files: Set<String>
        let env: [String: String]

        func run(executable: String, arguments: [String], environment: [String: String]) -> TepCommandResult {
            _ = environment
            let key = ([executable] + arguments).joined(separator: " ")
            if let exact = outputs[key] { return exact }
            if let byExec = outputs[executable] { return byExec }
            return TepCommandResult(exitCode: 127, stdout: "", stderr: "not found")
        }

        func fileExists(atPath path: String) -> Bool {
            files.contains(path)
        }

        func environmentValue(for key: String) -> String? {
            env[key]
        }
    }

    @Test("A swift build that crashed itself is run once more, and nothing else is")
    func crashedBuildRunsAgain() {
        final class Runner: TepCommandRunner, @unchecked Sendable {
            var codes: [Int32], runs = 0
            init(_ codes: [Int32]) { self.codes = codes }
            func run(executable: String, arguments: [String], environment: [String: String]) -> TepCommandResult {
                defer { runs += 1 }
                return TepCommandResult(exitCode: codes[runs], stdout: "", stderr: "")
            }
            func fileExists(atPath path: String) -> Bool { false }
            func environmentValue(for key: String) -> String? { nil }
        }
        func result(_ codes: [Int32], _ executable: String = "swift", _ arguments: [String] = ["build"]) -> [Int32] {
            let runner = Runner(codes)
            let code = runner.run(TepPlannedCommand(executable: executable, arguments: arguments, description: ""), log: { _ in }).exitCode
            return [code, Int32(runner.runs)]
        }
        #expect(result([0]) == [0, 1])
        #expect(result([11, 0]) == [0, 2] && result([139, 0], "swiftly", ["run", "+6.4.4", "swift", "build"]) == [0, 2])
        #expect(result([11, 11]) == [11, 2] && result([11, 1]) == [1, 2])
        // Errors in the app's code, and other programs.
        #expect(result([1]) == [1, 1] && result([11], "gradle", ["build"]) == [11, 1] && result([11], "swift", ["sdk"]) == [11, 1])
    }

    @Test("Target matrix covers all 11 x86_64 and arm64 triples across Windows, Linux, macOS, iOS (+ Simulator), and Android")
    func fullTargetMatrix() {
        let matrix = TepTargetSpec.fullMatrix
        #expect(matrix.count == 11)
        let triples = Set(matrix.map(\.swiftTriple))
        #expect(triples.contains("x86_64-unknown-windows-msvc"))
        #expect(triples.contains("aarch64-unknown-windows-msvc"))
        #expect(triples.contains("x86_64-unknown-linux-gnu"))
        #expect(triples.contains("aarch64-unknown-linux-gnu"))
        #expect(triples.contains("arm64-apple-macosx"))
        #expect(triples.contains("x86_64-apple-macosx"))
        #expect(triples.contains("arm64-apple-ios"))
        #expect(triples.contains("arm64-apple-ios-simulator"))
        #expect(triples.contains("x86_64-apple-ios-simulator"))
        #expect(triples.contains("aarch64-unknown-linux-android28"))
        #expect(triples.contains("x86_64-unknown-linux-android28"))

        // Universal resolves to both arm64 + x86_64 slices on macOS, Android, Windows, Linux, and iOS Simulator
        #expect(TepTargetSpec.resolve(os: .macos, arch: .universal).count == 2)
        #expect(TepTargetSpec.resolve(os: .android, arch: .universal).count == 2)
        #expect(TepTargetSpec.resolve(os: .windows, arch: .universal).count == 2)
        #expect(TepTargetSpec.resolve(os: .linux, arch: .universal).count == 2)
        #expect(TepTargetSpec.resolve(os: .iosSimulator, arch: .universal).count == 2)
    }

    @Test("tepui doctor reports toolchain health cleanly in text and JSON modes")
    func doctorDiagnostics() throws {
        let runner = MockRunner(
            outputs: [
                "swift --version": TepCommandResult(exitCode: 0, stdout: "Apple Swift version 6.4.4\n"),
                "swift sdk list": TepCommandResult(exitCode: 0, stdout: "swift-6.4.4-RELEASE_android\ntepui-windows-sdk\n"),
                "makensis -VERSION": TepCommandResult(exitCode: 0, stdout: "v3.10\n"),
                "docker --version": TepCommandResult(exitCode: 0, stdout: "Docker version 28.0\n"),
                "xcodebuild -version": TepCommandResult(exitCode: 0, stdout: "Xcode 26.0\n"),
            ],
            files: ["/mock/ndk"],
            env: ["ANDROID_NDK_HOME": "/mock/ndk"]
        )

        var outLines: [String] = []
        var errLines: [String] = []
        let cli = TepCLI(
            host: TepHostPlatform(os: .macos, arch: .arm64),
            runner: runner,
            writeOut: { outLines.append($0) },
            writeErr: { errLines.append($0) }
        )

        let code = cli.run(arguments: ["doctor"])
        #expect(code == 0)
        #expect(errLines.isEmpty)
        let text = outLines.joined(separator: "\n")
        #expect(text.contains("[OK]"))
        #expect(text.contains("Apple Swift version 6.4.4"))
        #expect(text.contains("v3.10"))

        outLines.removeAll()
        let jsonCode = cli.run(arguments: ["doctor", "--json"])
        #expect(jsonCode == 0)
        let data = Data(outLines.joined(separator: "\n").utf8)
        let decoded = try JSONDecoder().decode(TepDoctorReport.self, from: data)
        #expect(decoded.host == TepHostPlatform(os: .macos, arch: .arm64))
        #expect(decoded.installedSwiftSDKs.count == 2)
        #expect(decoded.checks.allSatisfy { $0.status == .ok })
    }

    @Test("tepui sdk install and tepui build plan exact cross-compilation commands across all platforms")
    func sdkAndBuildPlanning() throws {
        let macHost = TepHostPlatform(os: .macos, arch: .arm64)
        let linuxHost = TepHostPlatform(os: .linux, arch: .x86_64)

        // Android arm64 + x86_64 universal cross-compile from macOS
        let androidCmds = try TepBuildPlanner.plan(
            options: TepBuildOptions(
                targetOS: .android,
                arch: .universal,
                configuration: "release",
                product: "TepApp",
                scratchPath: "/tmp/out",
                moduleAliasSwiftUI: true,
                dryRun: true
            ),
            host: macHost
        )
        #expect(androidCmds.count == 2)
        #expect(androidCmds[0].arguments.contains("aarch64-unknown-linux-android28"))
        #expect(androidCmds[1].arguments.contains("x86_64-unknown-linux-android28"))
        #expect(androidCmds[0].environment["TEPUI_SWIFTUI_SHIM"] == "1")
        #expect(androidCmds[0].arguments.contains("SwiftUI=TepUI"))
        #expect(androidCmds[0].arguments.contains("/tmp/out/arm64-v8a"))
        #expect(androidCmds[1].arguments.contains("/tmp/out/x86_64"))

        // Windows arm64 cross-compile from macOS
        let winCmds = try TepBuildPlanner.plan(
            options: TepBuildOptions(targetOS: .windows, arch: .arm64, product: "TepApp"),
            host: macHost
        )
        #expect(winCmds.count == 1)
        #expect(winCmds[0].arguments.contains("aarch64-unknown-windows-msvc"))
        #expect(winCmds[0].environment["TEPUI_SWIFTUI_SHIM"] == "1")

        // iOS Simulator x86_64 from macOS succeeds; from Linux fails cleanly
        let simCmds = try TepBuildPlanner.plan(
            options: TepBuildOptions(targetOS: .iosSimulator, arch: .x86_64, product: "TepUI"),
            host: macHost
        )
        #expect(simCmds.count == 1)
        #expect(simCmds[0].arguments.contains("x86_64-apple-ios-simulator"))

        #expect(throws: TepBuildPlannerError.appleTargetRequiresMacOSHost(os: .iosSimulator, host: linuxHost)) {
            _ = try TepBuildPlanner.plan(
                options: TepBuildOptions(targetOS: .iosSimulator, arch: .arm64),
                host: linuxHost
            )
        }

        // CLI dry-run smoke checks for `targets`, `sdk list`, `sdk install android --dry-run`, `build --dry-run`
        let runner = MockRunner(outputs: [:], files: [], env: [:])
        var out: [String] = []
        let cli = TepCLI(host: macHost, runner: runner, writeOut: { out.append($0) }, writeErr: { _ in })

        #expect(cli.run(arguments: ["targets"]) == 0)
        #expect(out.last?.contains("x86_64-apple-ios-simulator") == true)

        #expect(cli.run(arguments: ["sdk", "install", "android", "--dry-run"]) == 0)
        #expect(out.last?.contains("swift-6.4.4-RELEASE_android.artifactbundle.tar.gz") == true)
        #expect(out.last?.contains("--checksum") == true)

        #expect(cli.run(arguments: ["build", "--target", "windows", "--arch", "x86_64", "--product", "TepApp", "--dry-run"]) == 0)
        #expect(out.last?.contains("x86_64-unknown-windows-msvc") == true)
    }

    @Test("tepui package plans macOS universal .app/.dmg, iOS/Simulator universal, Android multi-ABI APK/AAB, and Linux .deb/AppImage")
    func packagePlanningAcrossMatrix() throws {
        let macHost = TepHostPlatform(os: .macos, arch: .arm64)
        let linuxHost = TepHostPlatform(os: .linux, arch: .x86_64)

        // 1. macOS universal .dmg (arm64 + x86_64 + lipo + Info.plist + icon + codesign + hdiutil)
        let macPlan = try TepPackagePlanner.plan(
            options: TepPackageOptions(
                targetOS: .macos,
                arch: .universal,
                format: .dmg,
                configuration: "release",
                product: "CounterDemo",
                appName: "CounterDemo",
                bundleID: "dev.tepui.counter",
                outputDir: "/tmp/dist",
                windowsIconPath: "Assets/TepUI.icns"
            ),
            host: macHost
        )
        #expect(macPlan.outputArtifactPath == "/tmp/dist/CounterDemo-universal.dmg")
        #expect(macPlan.generatedFiles.count == 1)
        #expect(macPlan.generatedFiles[0].contents.contains("dev.tepui.counter"))
        #expect(macPlan.generatedFiles[0].contents.contains("<key>CFBundleIconFile</key>"))
        #expect(macPlan.commands.contains { $0.executable == "cp" && $0.arguments.contains("/tmp/dist/CounterDemo.app/Contents/Resources/CounterDemo.icns") })
        #expect(macPlan.commands.contains { $0.executable == "lipo" })
        #expect(macPlan.commands.contains { $0.executable == "codesign" })
        #expect(macPlan.commands.contains { $0.executable == "hdiutil" })

        // 2. iOS Simulator universal (arm64 + x86_64 via xcodebuild)
        let simPlan = try TepPackagePlanner.plan(
            options: TepPackageOptions(
                targetOS: .iosSimulator,
                arch: .universal,
                product: "TepUI",
                outputDir: "/tmp/dist"
            ),
            host: macHost
        )
        #expect(simPlan.commands.count == 1)
        #expect(simPlan.commands[0].executable == "xcodebuild")
        #expect(simPlan.commands[0].arguments.contains("ARCHS=arm64 x86_64"))
        #expect(simPlan.commands[0].arguments.contains("ONLY_ACTIVE_ARCH=NO"))

        // 3. Android universal multi-ABI (arm64-v8a + x86_64) AAB
        let androidPlan = try TepPackagePlanner.plan(
            options: TepPackageOptions(
                targetOS: .android,
                arch: .universal,
                format: .aab,
                configuration: "release",
                product: "TepApp",
                appName: "TepDemo",
                outputDir: "/tmp/dist",
                projectDir: "Examples/AndroidDemo",
                swiftToolchain: "6.4.4"
            ),
            host: macHost
        )
        #expect(androidPlan.outputArtifactPath == "/tmp/dist/TepDemo-universal.aab")
        let androidSwifts = androidPlan.commands.filter { $0.executable == "swiftly" }
        #expect(androidSwifts.count == 2)
        #expect(androidSwifts[0].arguments.contains("aarch64-unknown-linux-android28"))
        #expect(androidSwifts[1].arguments.contains("x86_64-unknown-linux-android28"))
        #expect(androidPlan.commands.contains { $0.executable == "gradle" && $0.arguments.contains("bundleRelease") })

        // 4. Linux .deb (arm64 via container + icon) and AppImage (x86_64 native)
        let debPlan = try TepPackagePlanner.plan(
            options: TepPackageOptions(
                targetOS: .linux,
                arch: .arm64,
                format: .deb,
                product: "GTK4Demo",
                appName: "TepDemo",
                version: "1.0.0",
                outputDir: "/tmp/dist",
                containerImage: "swift:6.4.2-noble",
                windowsIconPath: "Assets/linux/tepui-512.png"
            ),
            host: macHost
        )
        #expect(debPlan.outputArtifactPath == "/tmp/dist/tepdemo_1.0.0_arm64.deb")
        #expect(debPlan.generatedFiles.contains { $0.path.hasSuffix("DEBIAN/control") && $0.contents.contains("Architecture: arm64") })
        #expect(debPlan.generatedFiles.contains { $0.path.hasSuffix(".desktop") && $0.contents.contains("Icon=tepdemo") })
        #expect(debPlan.commands.contains { $0.executable == "cp" && $0.arguments.contains("/tmp/dist/tepdemo_1.0.0_arm64/usr/share/icons/hicolor/512x512/apps/tepdemo.png") })
        #expect(debPlan.commands.contains { cmd in
            cmd.executable == "docker"
                && cmd.arguments.contains("linux/arm64")
                && cmd.arguments.contains("/tmp/dist:/tmp/dist") && cmd.arguments.contains("swift")
        })
        // From a Mac everything runs in the container, and nothing is built with the static SDK.
        #expect(debPlan.commands.contains { $0.executable == "docker" && $0.arguments.contains("dpkg-deb") && $0.arguments.contains("--root-owner-group") })
        #expect(!debPlan.commands.contains { $0.arguments.contains("--swift-sdk") })
        #expect(debPlan.generatedFiles.contains { $0.path.hasSuffix("DEBIAN/control") && $0.contents.contains("libgtk-4-1 (>= 4.10), libadwaita-1-0 (>= 1.5)") })
        #expect(debPlan.generatedFiles.contains { $0.path.hasSuffix(".metainfo.xml") && $0.contents.contains("version=\"1.0.0\"") })
        #expect(debPlan.generatedFiles.contains {
            $0.path.hasSuffix("/usr/bin/tepdemo") && $0.executable && $0.contents.contains("LD_LIBRARY_PATH=\"/usr/lib/tepdemo/lib:")
        })

        let appImagePlan = try TepPackagePlanner.plan(
            options: TepPackageOptions(
                targetOS: .linux,
                arch: .x86_64,
                format: .appimage,
                product: "GTK4Demo",
                appName: "TepDemo",
                outputDir: "/tmp/dist"
            ),
            host: linuxHost
        )
        #expect(appImagePlan.outputArtifactPath == "/tmp/dist/TepDemo-x86_64.AppImage")
        #expect(appImagePlan.generatedFiles.contains {
            $0.path.hasSuffix("/AppRun") && $0.executable && $0.contents.contains("LD_LIBRARY_PATH=\"$HERE/usr/lib:")
        })
        #expect(appImagePlan.commands.contains { $0.executable == "appimagetool" })

        let flatpakPlan = try TepPackagePlanner.plan(
            options: TepPackageOptions(
                targetOS: .linux,
                arch: .arm64,
                format: .flatpak,
                product: "GTK4Demo",
                appName: "TepDemo",
                bundleID: "org.tepui.Demo",
                outputDir: "/tmp/dist"
            ),
            host: TepHostPlatform(os: .linux, arch: .arm64)
        )
        #expect(flatpakPlan.generatedFiles.contains { $0.path.hasSuffix("/org.tepui.Demo.flatpak.yml") && $0.contents.contains("org.gnome.Platform") })
        #expect(flatpakPlan.commands.contains { $0.executable == "flatpak-builder" })
        #expect(flatpakPlan.generatedFiles.contains { $0.path.hasSuffix(".flatpak.yml") && $0.contents.contains("--share=network") })

        #expect(throws: TepPackageError.flatpakRequiresLinux) {
            try TepPackagePlanner.plan(options: TepPackageOptions(targetOS: .linux, format: .flatpak), host: macHost)
        }

        // 5. CLI dry-run smoke test for `tepui package`
        let runner = MockRunner(outputs: [:], files: [], env: [:])
        var out: [String] = []
        let cli = TepCLI(host: macHost, runner: runner, writeOut: { out.append($0) }, writeErr: { _ in })
        let code = cli.run(arguments: [
            "package", "--target", "android", "--arch", "universal",
            "--project", "Examples/AndroidDemo", "--product", "TepApp", "--dry-run",
        ])
        #expect(code == 0)
        let joined = out.joined(separator: "\n")
        #expect(joined.contains("aarch64-unknown-linux-android28"))
        #expect(joined.contains("x86_64-unknown-linux-android28"))
        #expect(!joined.contains("-Ptepui.version"), "the project's own version applies")

        // 6. Google Play tells uploads apart by the build number.
        func package(_ flags: String...) -> (code: Int32, out: String) {
            var out: [String] = []
            let cli = TepCLI(host: macHost, runner: runner, writeOut: { out.append($0) }, writeErr: { _ in })
            let arguments = ["package", "--target", "android", "--project", "Examples/AndroidDemo", "--dry-run"]
            return (cli.run(arguments: arguments + flags), out.joined(separator: "\n"))
        }
        let release = package("--version", "1.2.0", "--build-number", "12")
        #expect(release.code == 0)
        #expect(release.out.contains("-Ptepui.versionName=1.2.0") && release.out.contains("-Ptepui.versionCode=12"))
        #expect(package("--build-number", "1.2").code == 2)
        #expect(package("--build-number", "0").code == 2)
        let project = TepAndroidProject.files(name: "App", product: "AppBridge", bundleID: "com.example.app", root: "/tmp", tepuiPath: nil)
        #expect(project.contains { $0.path.hasSuffix("app/build.gradle.kts") && $0.contents.contains("targetSdk = 36") })
    }

    @Test("--url-scheme declares the links that open the app")
    func urlSchemeIsDeclared() throws {
        func file(_ suffix: String, in files: [TepPackageFileWrite]) throws -> String {
            try #require(files.first { $0.path.hasSuffix(suffix) }).contents
        }
        let mac = TepHostPlatform(os: .macos, arch: .arm64)
        let linuxHost = TepHostPlatform(os: .linux, arch: .arm64)
        for scheme in ["myapp", nil] {
            let android = TepAndroidProject.files(
                name: "App", product: "AppBridge", bundleID: "com.example.app", root: "/tmp", tepuiPath: nil, urlScheme: scheme
            )
            let manifest = try file("AndroidManifest.xml", in: android)
            #expect(manifest.contains("android:scheme=\"myapp\"") == (scheme != nil))
            #expect(manifest.contains("BROWSABLE") == (scheme != nil))

            let macApp = try TepPackagePlanner.plan(options: TepPackageOptions(targetOS: .macos, urlScheme: scheme), host: mac)
            #expect(try file("Info.plist", in: macApp.generatedFiles).contains("<string>myapp</string>") == (scheme != nil))

            for format in [TepPackageFormat.deb, .appimage, .flatpak] {
                let linux = try TepPackagePlanner.plan(options: TepPackageOptions(targetOS: .linux, arch: .arm64, format: format, urlScheme: scheme), host: linuxHost)
                let entry = try file(".desktop", in: linux.generatedFiles)
                #expect(entry.contains("\nMimeType=x-scheme-handler/myapp;\n") == (scheme != nil))
                #expect(entry.contains(" %u\n") == (scheme != nil))
            }
        }
    }

    @Test("--opens declares the files that open in the app")
    func openedFilesAreDeclared() throws {
        func file(_ suffix: String, in files: [TepPackageFileWrite]) throws -> String {
            try #require(files.first { $0.path.hasSuffix(suffix) }).contents
        }
        let kinds = ["text/plain", "image/png"]
        let android = TepAndroidProject.files(
            name: "App", product: "AppBridge", bundleID: "com.example.app", root: "/tmp", tepuiPath: nil, opens: kinds
        )
        let manifest = try file("AndroidManifest.xml", in: android)
        #expect(manifest.contains("android:scheme=\"content\"") && manifest.contains("android:mimeType=\"image/png\""))
        #expect(!manifest.contains("BROWSABLE"))

        let options = TepPackageOptions(targetOS: .linux, arch: .arm64, format: .deb, urlScheme: "myapp", opens: kinds)
        let linux = try TepPackagePlanner.plan(options: options, host: TepHostPlatform(os: .linux, arch: .arm64))
        let entry = try file(".desktop", in: linux.generatedFiles)
        #expect(entry.contains("\nMimeType=x-scheme-handler/myapp;text/plain;image/png;\n") && entry.contains(" %U\n"))

        let mac = try TepPackagePlanner.plan(
            options: TepPackageOptions(targetOS: .macos, opens: ["text/plain", "image/*"]), host: TepHostPlatform(os: .macos, arch: .arm64)
        )
        let plist = try file("Info.plist", in: mac.generatedFiles)
        #expect(plist.contains("CFBundleDocumentTypes") && plist.contains("<string>public.image</string>"))
        #if os(macOS) && canImport(UniformTypeIdentifiers)
        #expect(plist.contains("<string>public.plain-text</string>"))
        #endif
        let read = try PropertyListSerialization.propertyList(from: Data(plist.utf8), format: nil) as? [String: Any]
        #expect((read?["CFBundleDocumentTypes"] as? [Any])?.count == 1)

        for (target, wrong, reason) in [("linux", "image/*", "name each kind"), ("macos", "txt", "MIME types"), ("macos", "", "MIME types")] {
            var errors: [String] = []
            let cli = TepCLI(host: TepHostPlatform(os: .macos, arch: .arm64), writeOut: { _ in }, writeErr: { errors.append($0) })
            #expect(cli.run(arguments: ["package", "--target", target, "--dry-run", "--opens", wrong]) == 2)
            #expect(errors.first?.contains(reason) == true, "\(errors)")
        }
    }

    @Test("Windows Swift SE-0387 v4 SDK generator writes valid dual-arch artifactbundle (x86_64 + arm64)")
    func windowsSwiftSDKBundleGeneration() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("strata-win-sdk-test-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let result = try TepWindowsSDKBuilder.generateBundle(
            config: TepWindowsSDKConfig(
                bundleID: "tepui-windows-swift-sdk",
                swiftVersion: "6.4.4",
                architectures: [.x86_64, .arm64],
                outputDirectory: tempDir.path
            )
        )

        #expect(result.triples == ["x86_64-unknown-windows-msvc", "aarch64-unknown-windows-msvc"])
        #expect(FileManager.default.fileExists(atPath: "\(result.bundlePath)/info.json"))
        #expect(FileManager.default.fileExists(atPath: "\(result.bundlePath)/swift-windows/swift-sdk.json"))
        #expect(FileManager.default.fileExists(atPath: "\(result.bundlePath)/swift-windows/toolset-x86_64.json"))
        #expect(FileManager.default.fileExists(atPath: "\(result.bundlePath)/swift-windows/toolset-aarch64.json"))
        #expect(FileManager.default.fileExists(atPath: "\(result.bundlePath)/swift-windows/setup-windows-sdk.sh"))

        // Parse JSON files to guarantee strict schema validity
        let infoData = try Data(contentsOf: URL(fileURLWithPath: "\(result.bundlePath)/info.json"))
        let infoObj = try JSONSerialization.jsonObject(with: infoData) as? [String: Any]
        #expect(infoObj?["schemaVersion"] as? String == "1.0")

        let sdkData = try Data(contentsOf: URL(fileURLWithPath: "\(result.bundlePath)/swift-windows/swift-sdk.json"))
        let sdkObj = try JSONSerialization.jsonObject(with: sdkData) as? [String: Any]
        #expect(sdkObj?["schemaVersion"] as? String == "4.0")
        let triplesDict = sdkObj?["targetTriples"] as? [String: Any]
        #expect(triplesDict?["x86_64-unknown-windows-msvc"] != nil)
        #expect(triplesDict?["aarch64-unknown-windows-msvc"] != nil)

        let toolsetData = try Data(contentsOf: URL(fileURLWithPath: "\(result.bundlePath)/swift-windows/toolset-aarch64.json"))
        let toolsetObj = try JSONSerialization.jsonObject(with: toolsetData) as? [String: Any]
        let linker = toolsetObj?["linker"] as? [String: Any]
        #expect(linker?["path"] as? String == "lld-link")
    }

    @Test("Windows NSIS packager plans cross-compilation, host runtime pack, tepui-app.json, makensis, and Authenticode signing")
    func windowsNSISPackagingPlanAndScript() throws {
        let macHost = TepHostPlatform(os: .macos, arch: .arm64)
        let plan = try TepPackagePlanner.plan(
            options: TepPackageOptions(
                targetOS: .windows,
                arch: .x86_64,
                format: .nsis,
                product: "TepApp",
                appName: "SampleApp",
                version: "1.4.2",
                outputDir: "dist",
                windowsHostPack: "/opt/packs/TepWinUI-Host-win-x64.zip",
                windowsEntrySymbol: "tepui_demo_create_winui_showcase_session",
                windowsPublisher: "TepUI Project",
                windowsIconPath: "assets/app.ico",
                windowsSignCertPath: "certs/codesign.pfx",
                windowsSignPassword: "secret"
            ),
            host: macHost
        )

        #expect(plan.outputArtifactPath == "dist/SampleApp-win-x64-Setup.exe")
        #expect(plan.generatedFiles.count == 2)

        let manifestFile = try #require(plan.generatedFiles.first { $0.path.hasSuffix("tepui-app.json") })
        let manifestJSON = try JSONSerialization.jsonObject(with: Data(manifestFile.contents.utf8)) as? [String: Any]
        #expect(manifestJSON?["appName"] as? String == "SampleApp")
        #expect(manifestJSON?["dllName"] as? String == "TepApp.dll")
        #expect(manifestJSON?["entrySymbol"] as? String == "tepui_demo_create_winui_showcase_session")

        let nsiFile = try #require(plan.generatedFiles.first { $0.path.hasSuffix(".nsi") })
        #expect(nsiFile.contents.contains("Unicode True"))
        #expect(nsiFile.contents.contains("!include \"MUI2.nsh\""))
        #expect(nsiFile.contents.contains("VIProductVersion \"1.4.2.0\""))
        #expect(nsiFile.contents.contains("!define MUI_ICON \"assets/app.ico\""))
        #expect(nsiFile.contents.contains("TepWinUI.Launcher.exe"))
        #expect(nsiFile.contents.contains("Section \"Uninstall\""))

        #expect(plan.commands.contains { $0.executable == "swift" && $0.arguments.contains("--swift-sdk") })
        #expect(plan.commands.contains { $0.executable == "unzip" && $0.arguments.contains("/opt/packs/TepWinUI-Host-win-x64.zip") })
        #expect(plan.commands.contains { $0.executable == "makensis" })
        #expect(plan.commands.contains { $0.executable == "osslsigncode" && $0.arguments.contains("certs/codesign.pfx") })

        // ARM64 Windows target with default GitHub release runtime pack download and portable ZIP format
        let armZipPlan = try TepPackagePlanner.plan(
            options: TepPackageOptions(
                targetOS: .windows,
                arch: .arm64,
                format: .zip,
                product: "TepApp",
                appName: "SampleApp",
                outputDir: "dist"
            ),
            host: macHost
        )
        #expect(armZipPlan.outputArtifactPath == "dist/SampleApp-win-arm64.zip")
        #expect(armZipPlan.commands.contains { $0.executable == "curl" && $0.arguments.contains(where: { $0.contains("TepWinUI-Host-win-arm64.zip") }) })
        #expect(armZipPlan.commands.contains { $0.executable == "zip" && $0.workingDirectory == "dist/.tepui-stage/windows-win-arm64" && $0.arguments.last == "SampleApp" })

        // Native Windows host uses signtool when signing
        let winHost = TepHostPlatform(os: .windows, arch: .x86_64)
        let winSignPlan = try TepPackagePlanner.plan(
            options: TepPackageOptions(
                targetOS: .windows,
                arch: .x86_64,
                format: .nsis,
                product: "TepApp",
                appName: "SampleApp",
                outputDir: "dist",
                windowsHostPack: "C:\\packs\\win-x64",
                windowsSignCertPath: "C:\\certs\\app.pfx"
            ),
            host: winHost
        )
        #expect(winSignPlan.commands.contains { $0.executable == "signtool" })

        // Execute against a temp directory with MockCommandRunner to verify real manifest & .nsi writes
        let tempOut = FileManager.default.temporaryDirectory
            .appendingPathComponent("tepui-win-pkg-test-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tempOut) }

        let execOpts = TepPackageOptions(
            targetOS: .windows,
            arch: .x86_64,
            format: .nsis,
            product: "TepApp",
            appName: "SampleApp",
            outputDir: tempOut.path,
            windowsHostPack: "/tmp/mock-host-pack",
            prebuiltSwiftDLL: "/tmp/TepApp.dll"
        )
        let execPlan = try TepPackagePlanner.plan(options: execOpts, host: macHost)
        let mock = MockRunner(
            outputs: [
                "mkdir": TepCommandResult(exitCode: 0),
                "cp": TepCommandResult(exitCode: 0),
                "makensis": TepCommandResult(exitCode: 0),
            ],
            files: [],
            env: [:]
        )
        try TepPackager.execute(plan: execPlan, options: execOpts, runner: mock)
        #expect(FileManager.default.fileExists(atPath: "\(tempOut.path)/SampleApp-win-x64.nsi"))
        #expect(FileManager.default.fileExists(atPath: "\(tempOut.path)/.tepui-stage/windows-win-x64/SampleApp/tepui-app.json"))
    }

    @Test("tepui init scaffolds a cross-platform SwiftUI project and guards non-empty directories")
    func initScaffoldsCrossPlatformProject() throws {
        #expect(TepInitOptions.sanitizeIdentifier("my cool-app") == "MyCoolApp")
        #expect(TepInitOptions.sanitizeIdentifier("123demo") == "App123demo")

        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("tepui-init-test-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tempDir) }

        var output: [String] = []
        var errors: [String] = []
        let cli = TepCLI(
            host: TepHostPlatform(os: .macos, arch: .arm64),
            runner: MockRunner(outputs: [:], files: [], env: [:]),
            writeOut: { output.append($0) },
            writeErr: { errors.append($0) }
        )

        let code = cli.run(arguments: [
            "init", "WeatherDesk",
            "--dir", tempDir.path,
            "--bundle-id", "dev.example.weatherdesk",
            "--tepui-path", "../TepUI",
        ])
        #expect(code == 0)
        #expect(errors.isEmpty)
        #expect(FileManager.default.fileExists(atPath: "\(tempDir.path)/Package.swift"))
        #expect(FileManager.default.fileExists(atPath: "\(tempDir.path)/Sources/WeatherDeskUI/ContentView.swift"))
        #expect(FileManager.default.fileExists(atPath: "\(tempDir.path)/Sources/WeatherDeskBridge/Bridge.swift"))
        #expect(FileManager.default.fileExists(atPath: "\(tempDir.path)/Sources/WeatherDesk/AppMain.swift"))
        #expect(FileManager.default.fileExists(atPath: "\(tempDir.path)/AGENTS.md"))

        let agents = try String(contentsOfFile: "\(tempDir.path)/AGENTS.md", encoding: .utf8)
        #expect(agents.contains("Sources/WeatherDeskUI/"))
        #expect(agents.contains("WeatherDeskBridge"))
        #expect(agents.contains("canImport(SwiftUI)"))
        #expect(agents.contains("docs/AppleFrameworks.md"))

        let pkg = try String(contentsOfFile: "\(tempDir.path)/Package.swift", encoding: .utf8)
        #expect(pkg.contains("-module-alias"))
        #expect(pkg.contains("SwiftUI=TepUI"))
        #expect(pkg.contains("Combine=TepCombine"))
        #expect(pkg.contains("WeatherDeskBridge"))

        let main = try String(contentsOfFile: "\(tempDir.path)/Sources/WeatherDesk/AppMain.swift", encoding: .utf8)
        #expect(main.contains("#if os(macOS) || os(iOS) || os(Linux)"))

        // Second init without --force must fail cleanly
        let secondCode = cli.run(arguments: ["init", "WeatherDesk", "--dir", tempDir.path])
        #expect(secondCode == 1)

        // With --force it succeeds
        let forcedCode = cli.run(arguments: ["init", "WeatherDesk", "--dir", tempDir.path, "--force"])
        #expect(forcedCode == 0)
    }

    @Test("A scaffolded app has an Android project, which run and package use without being told")
    func scaffoldedAndroidProject() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("tepui-android-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        _ = try TepScaffolder.scaffold(options: TepInitOptions(
            appName: "Trail Log", outputDirectory: folder.path, bundleID: "com.example.trail-log.2go"
        ))
        let sources = folder.appendingPathComponent("Android/app/src/main")
        let activity = try String(
            contentsOf: sources.appendingPathComponent("kotlin/com/example/trail_log/a2go/MainActivity.kt"), encoding: .utf8
        )
        #expect(activity.contains("package com.example.trail_log.a2go\n"))
        #expect(activity.contains("libraryName = \"TrailLogBridge\""))

        let plan = try TepRunPlanner.plan(
            options: TepRunOptions(targetOS: .android, packagePath: folder.path), host: TepHostPlatform(os: .macos, arch: .arm64)
        )
        #expect(plan.packageOptions?.product == "TrailLogBridge")
        #expect(plan.launchCommands.last?.arguments.contains("com.example.trail_log.a2go/.MainActivity") == true)
        #expect(plan.packagePlan?.commands.contains { $0.executable.hasSuffix("/Android/gradlew") } == true)

        #expect(throws: TepPackageError.self) {
            try TepAndroidProject.find(packagePath: folder.appendingPathComponent("Sources").path)
        }
        let cli = TepCLI(runner: MockRunner(outputs: [:], files: [], env: [:]))
        #expect(cli.run(arguments: ["init", "Other", "--out", folder.path]) == 2)
    }

    @Test("The Swift toolchain for Android follows the installed SDK on a Mac with swiftly")
    func androidToolchain() {
        let ok = { (text: String) in TepCommandResult(exitCode: 0, stdout: text, stderr: "") }
        let runner = MockRunner(
            outputs: [
                "swiftly --version": ok("1.1.0"),
                "swift sdk list": ok("swift-6.3.2-RELEASE_android\nswift-6.4.4-RELEASE_android\nwasm\n"),
            ],
            files: [], env: [:]
        )
        let mac = TepHostPlatform(os: .macos, arch: .arm64)
        #expect(TepAndroidProject.matchingToolchain(host: mac, runner: runner) == "6.4.4")
        #expect(TepAndroidProject.matchingToolchain(host: TepHostPlatform(os: .linux, arch: .x86_64), runner: runner) == nil)
        #expect(TepAndroidProject.matchingToolchain(host: mac, runner: MockRunner(outputs: [:], files: [], env: [:])) == nil)
    }

    @Test("The Swift runtime for Android is found where Swift says the SDK is, for the toolchain in use")
    func androidRuntimeDirectory() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("tepui-sdks-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        var outputs = ["swift sdk list": TepCommandResult(
            exitCode: 0, stdout: "swift-6.4.4-RELEASE_android\nswift-6.5-RELEASE_android\n", stderr: ""
        )]
        for version in ["6.4.4", "6.5"] {
            let lib = root.appendingPathComponent("\(version)/usr/lib")
            try FileManager.default.createDirectory(
                at: lib.appendingPathComponent("swift-aarch64/android"), withIntermediateDirectories: true
            )
            outputs["swift sdk configure --show-configuration swift-\(version)-RELEASE_android"] = TepCommandResult(
                exitCode: 0, stdout: "sdkRootPath: /x\nswiftResourcesPath: \(lib.path)/swift-armv7\n", stderr: ""
            )
        }
        let runner = MockRunner(outputs: outputs, files: [], env: [:])
        func find(_ toolchain: String?) -> String? {
            TepAndroidProject.swiftRuntimeDirectory(named: "swift-aarch64", toolchain: toolchain, runner: runner)
        }
        #expect(find("6.4.4")?.hasSuffix("/6.4.4/usr/lib/swift-aarch64/android") == true)
        #expect(find(nil)?.hasSuffix("/6.5/usr/lib/swift-aarch64/android") == true)
    }

    private static func dump(libraries: [String]) -> [String: TepCommandResult] {
        let products = libraries.map { #"{"name":"\#($0)","type":{"library":["dynamic"]}}"# }.joined(separator: ",")
        let json = #"{"name":"Notes","products":[{"name":"NotesUI","type":{"library":["automatic"]}},\#(products)],"dependencies":[]}"#
            .replacingOccurrences(of: ",]", with: "]")
        return ["dump": TepCommandResult(exitCode: 0, stdout: json, stderr: "")]
    }

    @Test("An Android app is added to an existing package, with the app's own icon")
    func addAndroid() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("tepui-add-\(UUID().uuidString)")
        defer { try? fm.removeItem(at: root) }
        let icons = root.appendingPathComponent("Sources/NotesUI/Assets.xcassets/AppIcon.appiconset")
        try fm.createDirectory(at: icons, withIntermediateDirectories: true)
        func png(_ width: UInt8) -> Data { Data([0x89, 0x50, 0x4E, 0x47, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, width]) + Data(count: 8) }
        try png(200).write(to: icons.appendingPathComponent("a.png"))
        try png(60).write(to: icons.appendingPathComponent("b.png"))
        try Data("not an image, though long enough".utf8).write(to: icons.appendingPathComponent("c.png"))

        func add(_ libraries: [String], product: String? = nil, force: Bool = false) throws {
            let command = "swift package --package-path \(root.path) dump-package"
            let runner = MockRunner(outputs: [command: Self.dump(libraries: libraries)["dump"]!], files: [], env: [:])
            _ = try TepAndroidProject.add(
                toPackageAt: root.path, product: product, name: "Notes & More", bundleID: "com.example.notes", icon: nil,
                force: force, runner: runner
            )
        }
        #expect(throws: TepAndroidProject.AddError.self) { try add([]) }
        #expect(throws: TepAndroidProject.AddError.self) { try add([], product: "NotesUI") }
        #expect(throws: TepAndroidProject.AddError.self) { try add(["One", "Two"]) }
        #expect(!fm.fileExists(atPath: root.appendingPathComponent("Android").path))

        try add(["One", "Two"], product: "Two")
        let main = root.appendingPathComponent("Android/app/src/main")
        let manifest = try String(contentsOf: main.appendingPathComponent("AndroidManifest.xml"), encoding: .utf8)
        #expect(manifest.contains(#"android:label="Notes &amp; More""#))
        #expect(manifest.contains(#"android:icon="@mipmap/ic_launcher""#))
        #expect(try Data(contentsOf: main.appendingPathComponent("res/drawable-nodpi/app_icon.png")) == png(200))
        let project = try TepAndroidProject.find(packagePath: root.path, given: nil)
        #expect(project.product == "Two")
        #expect(project.applicationID == "com.example.notes")

        #expect(throws: TepAndroidProject.AddError.self) { try add(["Two"]) }
        try add(["Two"], force: true)
    }

    @Test("A release build for Android is signed with the key given, whose password is in no command")
    func androidSigning() throws {
        func plan(_ signing: TepAndroidSigning?, _ configuration: String = "release") throws -> String {
            try TepPackagePlanner.plan(options: TepPackageOptions(
                targetOS: .android, arch: .arm64, format: .apk, configuration: configuration, product: "App", appName: "App",
                outputDir: "dist", projectDir: "Android", packagePath: ".", androidSigning: signing, dryRun: true
            ), host: TepHostPlatform(os: .macos, arch: .arm64)).commands.map { ([$0.executable] + $0.arguments).joined(separator: " ") }.joined(separator: "\n")
        }
        let signed = try plan(.keystore(path: "/keys/my.jks", alias: "upload"))
        #expect(signed.contains("-Ptepui.keystore=/keys/my.jks -Ptepui.keyAlias=upload assembleRelease"))
        #expect(signed.contains("app-release.apk"))
        #expect(try plan(nil).contains("app-release-unsigned.apk"))
        #expect(try !plan(.debug, "debug").contains("tepui.debugSigned"))
    }

    @Test("A debug build is never packaged as a release one")
    func builtProductConfiguration() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("tepui-built-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        func add(_ path: String) throws {
            let url = root.appendingPathComponent(path)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data("x".utf8).write(to: url)
        }
        func find(_ configuration: String) -> String? {
            TepPackager.findBuilt("libApp.so", configuration: configuration, under: root.path)
        }
        try add("out/Products/Debug-android-aarch64/libApp.so")
        #expect(find("release") == nil)
        try add("out/Products/Release-android-aarch64/libApp.so")
        #expect(find("release")?.contains("Release-android") == true)
        #expect(find("debug")?.contains("Debug-android") == true)
    }

    @Test("tepui run plans Android adb install+launch and macOS swift run")
    func runPlansAndroidAndMacOSLaunch() throws {
        let macHost = TepHostPlatform(os: .macos, arch: .arm64)
        let androidPlan = try TepRunPlanner.plan(
            options: TepRunOptions(
                targetOS: .android,
                arch: .arm64,
                configuration: "debug",
                product: "TepApp",
                projectDir: "Examples/AndroidDemo",
                outputDir: "dist",
                deviceSerial: "ABC123",
                applicationID: "dev.tepui.demo",
                sessionFactory: "tepui_demo_create_android_dropin_session",
                dryRun: true
            ),
            host: macHost
        )
        #expect(androidPlan.packagePlan?.format == .apk)
        #expect(androidPlan.launchCommands.count == 2)
        #expect(androidPlan.launchCommands[0].arguments.contains("-s"))
        #expect(androidPlan.launchCommands[0].arguments.contains("ABC123"))
        #expect(androidPlan.launchCommands[0].arguments.contains("install"))
        #expect(androidPlan.launchCommands[1].arguments.contains("dev.tepui.demo/.MainActivity"))
        #expect(androidPlan.launchCommands[1].arguments.contains("tepui_demo_create_android_dropin_session"))

        let macPlan = try TepRunPlanner.plan(
            options: TepRunOptions(
                targetOS: .macos,
                product: "CounterDemo",
                dryRun: true
            ),
            host: macHost
        )
        #expect(macPlan.packagePlan == nil)
        #expect(macPlan.launchCommands.count == 1)
        #expect(macPlan.launchCommands[0].executable == "swift")
        #expect(macPlan.launchCommands[0].arguments == ["run", "-c", "debug", "CounterDemo"])

        // With no --product, `swift run` picks the package's own executable.
        let linuxPlan = try TepRunPlanner.plan(
            options: TepRunOptions(targetOS: .linux), host: TepHostPlatform(os: .linux, arch: .x86_64)
        )
        #expect(linuxPlan.launchCommands.map(\.arguments) == [["run", "-c", "debug"]])
        #expect(throws: TepRunError.self) {
            try TepRunPlanner.plan(options: TepRunOptions(targetOS: .linux), host: macHost)
        }
    }

    @Test("TepPackager prunes unused Android Swift runtime .so libraries via transitive DT_NEEDED ELF closure")
    func androidRuntimeClosurePrunesUnusedLibraries() {
        let appNeeded = """
         0x0000000000000001 (NEEDED)             Shared library: [libswiftCore.so]
         0x0000000000000001 (NEEDED)             Shared library: [libFoundation.so]
         0x0000000000000001 (NEEDED)             Shared library: [libc.so]
        """
        let foundationNeeded = """
         0x0000000000000001 (NEEDED)             Shared library: [lib_FoundationICU.so]
         0x0000000000000001 (NEEDED)             Shared library: [libswiftCore.so]
        """
        let icuNeeded = """
         0x0000000000000001 (NEEDED)             Shared library: [libc++_shared.so]
        """
        #expect(TepPackager.parseELFNeededLibraries(from: appNeeded) == [
            "libswiftCore.so",
            "libFoundation.so",
            "libc.so",
        ])

        let runner = MockRunner(
            outputs: [
                "llvm-readelf -d /build/libTepApp.so": TepCommandResult(exitCode: 0, stdout: appNeeded),
                "llvm-readelf -d /sdk/libFoundation.so": TepCommandResult(exitCode: 0, stdout: foundationNeeded),
                "llvm-readelf -d /sdk/lib_FoundationICU.so": TepCommandResult(exitCode: 0, stdout: icuNeeded),
                "llvm-readelf -d /sdk/libswiftCore.so": TepCommandResult(exitCode: 0, stdout: ""),
                "llvm-readelf -d /ndk/libc++_shared.so": TepCommandResult(exitCode: 0, stdout: ""),
            ],
            files: [],
            env: [:]
        )

        let available: [String: String] = [
            "libswiftCore.so": "/sdk/libswiftCore.so",
            "libFoundation.so": "/sdk/libFoundation.so",
            "lib_FoundationICU.so": "/sdk/lib_FoundationICU.so",
            "libc++_shared.so": "/ndk/libc++_shared.so",
            "libFoundationXML.so": "/sdk/libFoundationXML.so",
            "libswift_Differentiation.so": "/sdk/libswift_Differentiation.so",
        ]

        let closure = TepPackager.resolveAndroidRuntimeClosure(
            rootLibraryPath: "/build/libTepApp.so",
            availableRuntimeFiles: available,
            readelfExecutable: "llvm-readelf",
            runner: runner
        )
        #expect(closure == Set([
            "libswiftCore.so",
            "libFoundation.so",
            "lib_FoundationICU.so",
            "libc++_shared.so",
        ]))
        #expect(closure?.contains("libFoundationXML.so") == false)
        #expect(closure?.contains("libswift_Differentiation.so") == false)

        // Fallback to nil when readelf fails on the root library so callers copy all runtime .so safely
        let failingRunner = MockRunner(outputs: [:], files: [], env: [:])
        let fallback = TepPackager.resolveAndroidRuntimeClosure(
            rootLibraryPath: "/build/libTepApp.so",
            availableRuntimeFiles: available,
            readelfExecutable: "llvm-readelf",
            runner: failingRunner
        )
        #expect(fallback == nil)
    }
}
