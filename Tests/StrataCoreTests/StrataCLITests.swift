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
}
