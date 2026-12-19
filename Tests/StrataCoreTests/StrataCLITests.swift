import Foundation
import Testing
import StrataCLICore

@Suite("StrataCLI Core: 11-Triple Matrix, Doctor Diagnostics, SDK Installer & Cross-Build Planner")
struct StrataCLITests {
    private struct MockRunner: StrataCommandRunner {
        let outputs: [String: StrataCommandResult]
        let files: Set<String>
        let env: [String: String]

        func run(executable: String, arguments: [String], environment: [String: String]) -> StrataCommandResult {
            _ = environment
            let key = ([executable] + arguments).joined(separator: " ")
            if let exact = outputs[key] { return exact }
            if let byExec = outputs[executable] { return byExec }
            return StrataCommandResult(exitCode: 127, stdout: "", stderr: "not found")
        }

        func fileExists(atPath path: String) -> Bool {
            files.contains(path)
        }

        func environmentValue(for key: String) -> String? {
            env[key]
        }
    }

    @Test("Target matrix covers all 11 x86_64 and arm64 triples across Windows, Linux, macOS, iOS (+ Simulator), and Android")
    func fullTargetMatrix() {
        let matrix = StrataTargetSpec.fullMatrix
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
        #expect(StrataTargetSpec.resolve(os: .macos, arch: .universal).count == 2)
        #expect(StrataTargetSpec.resolve(os: .android, arch: .universal).count == 2)
        #expect(StrataTargetSpec.resolve(os: .windows, arch: .universal).count == 2)
        #expect(StrataTargetSpec.resolve(os: .linux, arch: .universal).count == 2)
        #expect(StrataTargetSpec.resolve(os: .iosSimulator, arch: .universal).count == 2)
    }

    @Test("strata doctor reports toolchain health cleanly in text and JSON modes")
    func doctorDiagnostics() throws {
        let runner = MockRunner(
            outputs: [
                "swift --version": StrataCommandResult(exitCode: 0, stdout: "Apple Swift version 6.4.4\n"),
                "swift sdk list": StrataCommandResult(exitCode: 0, stdout: "swift-6.4.4-RELEASE_android\nstrata-windows-sdk\n"),
                "makensis -VERSION": StrataCommandResult(exitCode: 0, stdout: "v3.10\n"),
                "docker --version": StrataCommandResult(exitCode: 0, stdout: "Docker version 28.0\n"),
                "xcodebuild -version": StrataCommandResult(exitCode: 0, stdout: "Xcode 26.0\n"),
            ],
            files: ["/mock/ndk"],
            env: ["ANDROID_NDK_HOME": "/mock/ndk"]
        )

        var outLines: [String] = []
        var errLines: [String] = []
        let cli = StrataCLI(
            host: StrataHostPlatform(os: .macos, arch: .arm64),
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
        let decoded = try JSONDecoder().decode(StrataDoctorReport.self, from: data)
        #expect(decoded.host == StrataHostPlatform(os: .macos, arch: .arm64))
        #expect(decoded.installedSwiftSDKs.count == 2)
        #expect(decoded.checks.allSatisfy { $0.status == .ok })
    }

    @Test("strata sdk install and strata build plan exact cross-compilation commands across all platforms")
    func sdkAndBuildPlanning() throws {
        let macHost = StrataHostPlatform(os: .macos, arch: .arm64)
        let linuxHost = StrataHostPlatform(os: .linux, arch: .x86_64)

        // Android arm64 + x86_64 universal cross-compile from macOS
        let androidCmds = try StrataBuildPlanner.plan(
            options: StrataBuildOptions(
                targetOS: .android,
                arch: .universal,
                configuration: "release",
                product: "StrataApp",
                scratchPath: "/tmp/out",
                moduleAliasSwiftUI: true,
                dryRun: true
            ),
            host: macHost
        )
        #expect(androidCmds.count == 2)
        #expect(androidCmds[0].arguments.contains("aarch64-unknown-linux-android28"))
        #expect(androidCmds[1].arguments.contains("x86_64-unknown-linux-android28"))
        #expect(androidCmds[0].environment["STRATA_SWIFTUI_SHIM"] == "1")
        #expect(androidCmds[0].arguments.contains("SwiftUI=StrataUI"))
        #expect(androidCmds[0].arguments.contains("/tmp/out/arm64-v8a"))
        #expect(androidCmds[1].arguments.contains("/tmp/out/x86_64"))

        // Windows arm64 cross-compile from macOS
        let winCmds = try StrataBuildPlanner.plan(
            options: StrataBuildOptions(targetOS: .windows, arch: .arm64, product: "StrataApp"),
            host: macHost
        )
        #expect(winCmds.count == 1)
        #expect(winCmds[0].arguments.contains("aarch64-unknown-windows-msvc"))
        #expect(winCmds[0].environment["STRATA_SWIFTUI_SHIM"] == "1")

        // iOS Simulator x86_64 from macOS succeeds; from Linux fails cleanly
        let simCmds = try StrataBuildPlanner.plan(
            options: StrataBuildOptions(targetOS: .iosSimulator, arch: .x86_64, product: "StrataUI"),
            host: macHost
        )
        #expect(simCmds.count == 1)
        #expect(simCmds[0].arguments.contains("x86_64-apple-ios-simulator"))

        #expect(throws: StrataBuildPlannerError.appleTargetRequiresMacOSHost(os: .iosSimulator, host: linuxHost)) {
            _ = try StrataBuildPlanner.plan(
                options: StrataBuildOptions(targetOS: .iosSimulator, arch: .arm64),
                host: linuxHost
            )
        }

        // CLI dry-run smoke checks for `targets`, `sdk list`, `sdk install android --dry-run`, `build --dry-run`
        let runner = MockRunner(outputs: [:], files: [], env: [:])
        var out: [String] = []
        let cli = StrataCLI(host: macHost, runner: runner, writeOut: { out.append($0) }, writeErr: { _ in })

        #expect(cli.run(arguments: ["targets"]) == 0)
        #expect(out.last?.contains("x86_64-apple-ios-simulator") == true)

        #expect(cli.run(arguments: ["sdk", "install", "android", "--dry-run"]) == 0)
        #expect(out.last?.contains("swift-6.4.4-RELEASE_android.artifactbundle.tar.gz") == true)
        #expect(out.last?.contains("--checksum") == true)

        #expect(cli.run(arguments: ["build", "--target", "windows", "--arch", "x86_64", "--product", "StrataApp", "--dry-run"]) == 0)
        #expect(out.last?.contains("x86_64-unknown-windows-msvc") == true)
    }

    @Test("strata package plans macOS universal .app/.dmg, iOS/Simulator universal, Android multi-ABI APK/AAB, and Linux .deb/AppImage")
    func packagePlanningAcrossMatrix() throws {
        let macHost = StrataHostPlatform(os: .macos, arch: .arm64)
        let linuxHost = StrataHostPlatform(os: .linux, arch: .x86_64)

        // 1. macOS universal .dmg (arm64 + x86_64 + lipo + Info.plist + codesign + hdiutil)
        let macPlan = try StrataPackagePlanner.plan(
            options: StrataPackageOptions(
                targetOS: .macos,
                arch: .universal,
                format: .dmg,
                configuration: "release",
                product: "CounterDemo",
                appName: "CounterDemo",
                bundleID: "dev.strataui.counter",
                outputDir: "/tmp/dist"
            ),
            host: macHost
        )
        #expect(macPlan.outputArtifactPath == "/tmp/dist/CounterDemo-universal.dmg")
        #expect(macPlan.generatedFiles.count == 1)
        #expect(macPlan.generatedFiles[0].contents.contains("dev.strataui.counter"))
        #expect(macPlan.commands.contains { $0.executable == "lipo" })
        #expect(macPlan.commands.contains { $0.executable == "codesign" })
        #expect(macPlan.commands.contains { $0.executable == "hdiutil" })

        // 2. iOS Simulator universal (arm64 + x86_64 via xcodebuild)
        let simPlan = try StrataPackagePlanner.plan(
            options: StrataPackageOptions(
                targetOS: .iosSimulator,
                arch: .universal,
                product: "StrataUI",
                outputDir: "/tmp/dist"
            ),
            host: macHost
        )
        #expect(simPlan.commands.count == 1)
        #expect(simPlan.commands[0].executable == "xcodebuild")
        #expect(simPlan.commands[0].arguments.contains("ARCHS=arm64 x86_64"))
        #expect(simPlan.commands[0].arguments.contains("ONLY_ACTIVE_ARCH=NO"))

        // 3. Android universal multi-ABI (arm64-v8a + x86_64) AAB
        let androidPlan = try StrataPackagePlanner.plan(
            options: StrataPackageOptions(
                targetOS: .android,
                arch: .universal,
                format: .aab,
                configuration: "release",
                product: "StrataApp",
                appName: "StrataDemo",
                outputDir: "/tmp/dist",
                projectDir: "Examples/AndroidDemo",
                swiftToolchain: "6.4.4"
            ),
            host: macHost
        )
        #expect(androidPlan.outputArtifactPath == "/tmp/dist/StrataDemo-universal.aab")
        let androidSwifts = androidPlan.commands.filter { $0.executable == "swiftly" }
        #expect(androidSwifts.count == 2)
        #expect(androidSwifts[0].arguments.contains("aarch64-unknown-linux-android28"))
        #expect(androidSwifts[1].arguments.contains("x86_64-unknown-linux-android28"))
        #expect(androidPlan.commands.contains { $0.executable == "gradle" && $0.arguments.contains("bundleRelease") })

        // 4. Linux .deb (arm64 via container) and AppImage (x86_64 native)
        let debPlan = try StrataPackagePlanner.plan(
            options: StrataPackageOptions(
                targetOS: .linux,
                arch: .arm64,
                format: .deb,
                product: "GTK4Demo",
                appName: "StrataDemo",
                version: "1.0.0",
                outputDir: "/tmp/dist",
                containerImage: "swift:6.4.2-noble"
            ),
            host: macHost
        )
        #expect(debPlan.outputArtifactPath == "/tmp/dist/stratademo_1.0.0_arm64.deb")
        #expect(debPlan.generatedFiles.contains { $0.path.hasSuffix("DEBIAN/control") && $0.contents.contains("Architecture: arm64") })
        #expect(debPlan.commands.contains { $0.executable == "docker" && $0.arguments.contains("linux/arm64") })
        #expect(debPlan.commands.contains { $0.executable == "dpkg-deb" })

        let appImagePlan = try StrataPackagePlanner.plan(
            options: StrataPackageOptions(
                targetOS: .linux,
                arch: .x86_64,
                format: .appimage,
                product: "GTK4Demo",
                appName: "StrataDemo",
                outputDir: "/tmp/dist"
            ),
            host: linuxHost
        )
        #expect(appImagePlan.outputArtifactPath == "/tmp/dist/StrataDemo-x86_64.AppImage")
        #expect(appImagePlan.generatedFiles.contains { $0.path.hasSuffix("/AppRun") && $0.executable })
        #expect(appImagePlan.commands.contains { $0.executable == "appimagetool" })

        // 5. CLI dry-run smoke test for `strata package`
        let runner = MockRunner(outputs: [:], files: [], env: [:])
        var out: [String] = []
        let cli = StrataCLI(host: macHost, runner: runner, writeOut: { out.append($0) }, writeErr: { _ in })
        let code = cli.run(arguments: [
            "package", "--target", "android", "--arch", "universal",
            "--project", "Examples/AndroidDemo", "--product", "StrataApp", "--dry-run",
        ])
        #expect(code == 0)
        let joined = out.joined(separator: "\n")
        #expect(joined.contains("aarch64-unknown-linux-android28"))
        #expect(joined.contains("x86_64-unknown-linux-android28"))
    }

    @Test("Windows Swift SE-0387 v4 SDK generator writes valid dual-arch artifactbundle (x86_64 + arm64)")
    func windowsSwiftSDKBundleGeneration() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("strata-win-sdk-test-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let result = try StrataWindowsSDKBuilder.generateBundle(
            config: StrataWindowsSDKConfig(
                bundleID: "strata-windows-swift-sdk",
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

    @Test("Windows NSIS packager plans cross-compilation, host runtime pack, strata-app.json, makensis, and Authenticode signing")
    func windowsNSISPackagingPlanAndScript() throws {
        let macHost = StrataHostPlatform(os: .macos, arch: .arm64)
        let plan = try StrataPackagePlanner.plan(
            options: StrataPackageOptions(
                targetOS: .windows,
                arch: .x86_64,
                format: .nsis,
                product: "StrataApp",
                appName: "SampleApp",
                version: "1.4.2",
                outputDir: "dist",
                windowsHostPack: "/opt/packs/StrataWinUI-Host-win-x64.zip",
                windowsEntrySymbol: "strata_demo_create_winui_showcase_session",
                windowsPublisher: "StrataUI Project",
                windowsIconPath: "assets/app.ico",
                windowsSignCertPath: "certs/codesign.pfx",
                windowsSignPassword: "secret"
            ),
            host: macHost
        )

        #expect(plan.outputArtifactPath == "dist/SampleApp-win-x64-Setup.exe")
        #expect(plan.generatedFiles.count == 2)

        let manifestFile = try #require(plan.generatedFiles.first { $0.path.hasSuffix("strata-app.json") })
        let manifestJSON = try JSONSerialization.jsonObject(with: Data(manifestFile.contents.utf8)) as? [String: Any]
        #expect(manifestJSON?["appName"] as? String == "SampleApp")
        #expect(manifestJSON?["dllName"] as? String == "StrataApp.dll")
        #expect(manifestJSON?["entrySymbol"] as? String == "strata_demo_create_winui_showcase_session")

        let nsiFile = try #require(plan.generatedFiles.first { $0.path.hasSuffix(".nsi") })
        #expect(nsiFile.contents.contains("Unicode True"))
        #expect(nsiFile.contents.contains("!include \"MUI2.nsh\""))
        #expect(nsiFile.contents.contains("VIProductVersion \"1.4.2.0\""))
        #expect(nsiFile.contents.contains("!define MUI_ICON \"assets/app.ico\""))
        #expect(nsiFile.contents.contains("StrataWinUI.Launcher.exe"))
        #expect(nsiFile.contents.contains("Section \"Uninstall\""))

        #expect(plan.commands.contains { $0.executable == "swift" && $0.arguments.contains("--swift-sdk") })
        #expect(plan.commands.contains { $0.executable == "unzip" && $0.arguments.contains("/opt/packs/StrataWinUI-Host-win-x64.zip") })
        #expect(plan.commands.contains { $0.executable == "makensis" })
        #expect(plan.commands.contains { $0.executable == "osslsigncode" && $0.arguments.contains("certs/codesign.pfx") })

        // ARM64 Windows target with default GitHub release runtime pack download and portable ZIP format
        let armZipPlan = try StrataPackagePlanner.plan(
            options: StrataPackageOptions(
                targetOS: .windows,
                arch: .arm64,
                format: .zip,
                product: "StrataApp",
                appName: "SampleApp",
                outputDir: "dist"
            ),
            host: macHost
        )
        #expect(armZipPlan.outputArtifactPath == "dist/SampleApp-win-arm64.zip")
        #expect(armZipPlan.commands.contains { $0.executable == "curl" && $0.arguments.contains(where: { $0.contains("StrataWinUI-Host-win-arm64.zip") }) })
        #expect(armZipPlan.commands.contains { $0.executable == "zip" })

        // Native Windows host uses signtool when signing
        let winHost = StrataHostPlatform(os: .windows, arch: .x86_64)
        let winSignPlan = try StrataPackagePlanner.plan(
            options: StrataPackageOptions(
                targetOS: .windows,
                arch: .x86_64,
                format: .nsis,
                product: "StrataApp",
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
            .appendingPathComponent("strata-win-pkg-test-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tempOut) }

        let execOpts = StrataPackageOptions(
            targetOS: .windows,
            arch: .x86_64,
            format: .nsis,
            product: "StrataApp",
            appName: "SampleApp",
            outputDir: tempOut.path,
            windowsHostPack: "/tmp/mock-host-pack",
            prebuiltSwiftDLL: "/tmp/StrataApp.dll"
        )
        let execPlan = try StrataPackagePlanner.plan(options: execOpts, host: macHost)
        let mock = MockRunner(
            outputs: [
                "mkdir": StrataCommandResult(exitCode: 0),
                "cp": StrataCommandResult(exitCode: 0),
                "makensis": StrataCommandResult(exitCode: 0),
            ],
            files: [],
            env: [:]
        )
        try StrataPackager.execute(plan: execPlan, options: execOpts, runner: mock)
        #expect(FileManager.default.fileExists(atPath: "\(tempOut.path)/SampleApp-win-x64.nsi"))
        #expect(FileManager.default.fileExists(atPath: "\(tempOut.path)/.strata-stage/windows-win-x64/SampleApp/strata-app.json"))
    }
}
