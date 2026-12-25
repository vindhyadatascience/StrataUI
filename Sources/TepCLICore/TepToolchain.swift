import Foundation
#if canImport(Dispatch)
import Dispatch
#endif

// MARK: - Process Execution Abstraction (Testable & Cross-Platform)

public struct TepCommandResult: Equatable, Sendable {
    public let exitCode: Int32
    public let stdout: String
    public let stderr: String

    public init(exitCode: Int32, stdout: String = "", stderr: String = "") {
        self.exitCode = exitCode
        self.stdout = stdout
        self.stderr = stderr
    }

    public var succeeded: Bool { exitCode == 0 }
}

public struct TepPlannedCommand: Equatable, Sendable, Codable {
    public let executable: String
    public let arguments: [String]
    public let environment: [String: String]
    public let description: String
    public let workingDirectory: String?

    public init(
        executable: String,
        arguments: [String],
        environment: [String: String] = [:],
        description: String,
        workingDirectory: String? = nil
    ) {
        self.executable = executable
        self.arguments = arguments
        self.environment = environment
        self.description = description
        self.workingDirectory = workingDirectory
    }

    public var displayString: String {
        let envPrefix = environment
            .sorted { $0.key < $1.key }
            .map { "\($0.key)=\($0.value)" }
            .joined(separator: " ")
        let cmd = ([executable] + arguments).map { arg in
            arg.contains(" ") ? "\"\(arg)\"" : arg
        }.joined(separator: " ")
        return envPrefix.isEmpty ? cmd : "\(envPrefix) \(cmd)"
    }
}

public protocol TepCommandRunner: Sendable {
    func run(
        executable: String,
        arguments: [String],
        environment: [String: String]
    ) -> TepCommandResult
    func run(
        executable: String,
        arguments: [String],
        environment: [String: String],
        workingDirectory: String?
    ) -> TepCommandResult
    func fileExists(atPath path: String) -> Bool
    func environmentValue(for key: String) -> String?
}

public extension TepCommandRunner {
    func run(
        executable: String,
        arguments: [String],
        environment: [String: String],
        workingDirectory: String?
    ) -> TepCommandResult {
        _ = workingDirectory
        return run(executable: executable, arguments: arguments, environment: environment)
    }

    /// Runs a step of a plan. `swift build` of Swift 6.4 on Linux crashes now and then, in its own event loop. What it
    /// has built is kept, so it is run once more. A compiler that crashes on an app's code ends the build with 1 instead.
    func run(_ command: TepPlannedCommand, log: (String) -> Void) -> TepCommandResult {
        func once() -> TepCommandResult {
            run(
                executable: command.executable, arguments: command.arguments,
                environment: command.environment, workingDirectory: command.workingDirectory
            )
        }
        let result = once()
        // The number of the signal, or that and 128 from a shell or `swiftly` in between.
        let segmentationFault: [Int32] = [11, 139]
        guard ["swift", "swiftly"].contains(command.executable), command.arguments.contains("build"),
              segmentationFault.contains(result.exitCode) else { return result }
        log("==> `swift build` itself crashed; running it once more")
        return once()
    }
}

public struct FoundationCommandRunner: TepCommandRunner {
    public init() {}

    public func run(
        executable: String,
        arguments: [String],
        environment: [String: String] = [:]
    ) -> TepCommandResult {
        run(executable: executable, arguments: arguments, environment: environment, workingDirectory: nil)
    }

    public func run(
        executable: String,
        arguments: [String],
        environment: [String: String] = [:],
        workingDirectory: String?
    ) -> TepCommandResult {
        #if os(macOS) || os(Linux) || os(Windows)
        let process = Process()
        if let workingDirectory, !workingDirectory.isEmpty {
            process.currentDirectoryURL = URL(fileURLWithPath: workingDirectory)
        }
        #if os(Windows)
        if executable.contains("\\") || executable.contains("/") {
            process.executableURL = URL(fileURLWithPath: executable)
            process.arguments = arguments
        } else {
            process.executableURL = URL(fileURLWithPath: "C:\\Windows\\System32\\cmd.exe")
            process.arguments = ["/c", executable] + arguments
        }
        #else
        if executable.hasPrefix("/") {
            process.executableURL = URL(fileURLWithPath: executable)
            process.arguments = arguments
        } else {
            process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
            process.arguments = [executable] + arguments
        }
        #endif

        if !environment.isEmpty {
            var merged = ProcessInfo.processInfo.environment
            for (k, v) in environment {
                merged[k] = v
            }
            process.environment = merged
        }

        let outPipe = Pipe()
        let errPipe = Pipe()
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = outPipe
        process.standardError = errPipe

        do {
            try process.run()
            // Drain stdout and stderr concurrently to avoid pipe-buffer deadlocks.
            final class DataBox: @unchecked Sendable {
                var data = Data()
            }
            let outBox = DataBox()
            let errBox = DataBox()
            let group = DispatchGroup()
            group.enter()
            DispatchQueue.global(qos: .userInitiated).async {
                outBox.data = outPipe.fileHandleForReading.readDataToEndOfFile()
                group.leave()
            }
            group.enter()
            DispatchQueue.global(qos: .userInitiated).async {
                errBox.data = errPipe.fileHandleForReading.readDataToEndOfFile()
                group.leave()
            }
            process.waitUntilExit()
            group.wait()
            return TepCommandResult(
                exitCode: process.terminationStatus,
                stdout: String(data: outBox.data, encoding: .utf8) ?? "",
                stderr: String(data: errBox.data, encoding: .utf8) ?? ""
            )
        } catch {
            return TepCommandResult(exitCode: 127, stdout: "", stderr: error.localizedDescription)
        }
        #else
        _ = (executable, arguments, environment)
        return TepCommandResult(exitCode: 127, stdout: "", stderr: "Process execution is not supported on this platform")
        #endif
    }

    public func fileExists(atPath path: String) -> Bool {
        FileManager.default.fileExists(atPath: path)
    }

    public func environmentValue(for key: String) -> String? {
        ProcessInfo.processInfo.environment[key]
    }
}

// MARK: - Doctor Diagnostics

public enum TepCheckStatus: String, Equatable, Sendable, Codable {
    case ok
    case warning
    case missing
}

public struct TepDoctorCheck: Equatable, Sendable, Codable {
    public let id: String
    public let title: String
    public let status: TepCheckStatus
    public let detail: String
    public let hint: String?

    public init(id: String, title: String, status: TepCheckStatus, detail: String, hint: String? = nil) {
        self.id = id
        self.title = title
        self.status = status
        self.detail = detail
        self.hint = hint
    }
}

public struct TepDoctorReport: Equatable, Sendable, Codable {
    public let host: TepHostPlatform
    public let installedSwiftSDKs: [String]
    public let checks: [TepDoctorCheck]

    public init(host: TepHostPlatform, installedSwiftSDKs: [String], checks: [TepDoctorCheck]) {
        self.host = host
        self.installedSwiftSDKs = installedSwiftSDKs
        self.checks = checks
    }

    public func formattedText() -> String {
        var lines: [String] = []
        lines.append("TepUI Toolchain Doctor — host: \(host.os.rawValue)/\(host.arch.rawValue)")
        lines.append("")
        for check in checks {
            let icon: String
            switch check.status {
            case .ok: icon = "[OK]"
            case .warning: icon = "[WARN]"
            case .missing: icon = "[MISSING]"
            }
            lines.append("  \(icon.padding(toLength: 9, withPad: " ", startingAt: 0)) \(check.title): \(check.detail)")
            if let hint = check.hint, check.status != .ok {
                lines.append("            -> \(hint)")
            }
        }
        return lines.joined(separator: "\n")
    }
}

public enum TepDoctor {
    public static func run(
        host: TepHostPlatform = .current,
        runner: any TepCommandRunner = FoundationCommandRunner()
    ) -> TepDoctorReport {
        var checks: [TepDoctorCheck] = []

        // 1. Swift toolchain
        let swiftVer = runner.run(executable: "swift", arguments: ["--version"], environment: [:])
        if swiftVer.succeeded {
            let firstLine = swiftVer.stdout.split(separator: "\n").first.map(String.init)?.trimmingCharacters(in: .whitespaces) ?? "installed"
            checks.append(TepDoctorCheck(id: "swift", title: "Swift Toolchain", status: .ok, detail: firstLine))
        } else {
            checks.append(TepDoctorCheck(
                id: "swift",
                title: "Swift Toolchain",
                status: .missing,
                detail: "swift not found on PATH",
                hint: "Install Swift 6.4+ from https://swift.org/install or via swiftly"
            ))
        }

        // 2. Installed Swift SE-0387 SDKs (check swiftly +6.4.4 fallback as well as default swift)
        let sdkResult = runner.run(executable: "swift", arguments: ["sdk", "list"], environment: [:])
        var sdks = parseSDKList(sdkResult.stdout)
        if sdks.isEmpty {
            let swiftlySDKs = runner.run(executable: "swiftly", arguments: ["run", "+6.4.4", "swift", "sdk", "list"], environment: [:])
            if swiftlySDKs.succeeded {
                sdks = parseSDKList(swiftlySDKs.stdout)
            }
        }

        let hasAndroidSDK = sdks.contains { $0.lowercased().contains("android") }
        let hasLinuxSDK = sdks.contains { $0.lowercased().contains("linux") && !$0.lowercased().contains("android") }
        let hasWindowsSDK = sdks.contains { $0.lowercased().contains("windows") }

        checks.append(TepDoctorCheck(
            id: "swift-sdks",
            title: "Swift Cross-Compilation SDKs",
            status: sdks.isEmpty ? .warning : .ok,
            detail: sdks.isEmpty ? "none installed" : sdks.joined(separator: ", "),
            hint: sdks.isEmpty ? "Run `tepui sdk install android` (or windows / linux)" : nil
        ))

        // 3. Android NDK + Gradle + JDK (checks env vars first, then standard SDK locations)
        let ndkPath = discoverAndroidNDK(runner: runner)
        let ndkPresent = ndkPath != nil
        checks.append(TepDoctorCheck(
            id: "android",
            title: "Android Cross-Build (arm64-v8a / x86_64)",
            status: (hasAndroidSDK && ndkPresent) ? .ok : (hasAndroidSDK || ndkPresent ? .warning : .missing),
            detail: "Swift Android SDK: \(hasAndroidSDK ? "installed" : "missing"), Android NDK: \(ndkPath ?? "missing")",
            hint: "Run `tepui sdk install android` and install Android NDK r27+ (or export ANDROID_NDK_HOME)"
        ))

        // 4. Windows cross-packaging (makensis + Windows Swift SDK or native Windows host)
        let makensis = runner.run(executable: "makensis", arguments: ["-VERSION"], environment: [:])
        let nsisVersion = makensis.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
        let windowsReady = (host.os == .windows) || hasWindowsSDK
        checks.append(TepDoctorCheck(
            id: "windows",
            title: "Windows Target (x86_64 / arm64 + NSIS)",
            status: (windowsReady && makensis.succeeded) ? .ok : (windowsReady || makensis.succeeded ? .warning : .missing),
            detail: "Compiler: \(host.os == .windows ? "native Windows" : (hasWindowsSDK ? "Swift Windows SDK" : "SDK not installed")), makensis: \(makensis.succeeded ? (nsisVersion.isEmpty ? "installed" : nsisVersion) : "missing")",
            hint: "Install NSIS (`brew install makensis` / `apt install nsis`) and run `tepui sdk install windows`"
        ))

        // 5. Linux GTK4 / cross-build
        if host.os == .linux {
            let pkgCfg = runner.run(executable: "pkg-config", arguments: ["--modversion", "libadwaita-1"], environment: [:])
            checks.append(TepDoctorCheck(
                id: "linux",
                title: "Linux GTK4 + libadwaita (x86_64 / arm64)",
                status: pkgCfg.succeeded ? .ok : .missing,
                detail: pkgCfg.succeeded ? "libadwaita \(pkgCfg.stdout.trimmingCharacters(in: .whitespacesAndNewlines))" : "libadwaita-1 pkg-config not found",
                hint: "Install libgtk-4-dev and libadwaita-1-dev"
            ))
        } else {
            let docker = runner.run(executable: "docker", arguments: ["--version"], environment: [:])
            let linuxStatus: TepCheckStatus = (hasLinuxSDK || docker.succeeded) ? .ok : .warning
            checks.append(TepDoctorCheck(
                id: "linux",
                title: "Linux Target (x86_64 / arm64)",
                status: linuxStatus,
                detail: "Swift Linux SDK: \(hasLinuxSDK ? "installed" : "not installed"), container runtime: \(docker.succeeded ? "docker" : "missing")",
                hint: "Run `tepui sdk install linux` or install Docker/container for GTK4 sysroot builds"
            ))
        }

        // 6. Apple macOS / iOS (+ Simulator) tools on macOS hosts
        if host.os == .macos {
            let xcode = runner.run(executable: "xcodebuild", arguments: ["-version"], environment: [:])
            let xcodeLine = xcode.stdout.split(separator: "\n").first.map(String.init) ?? "missing"
            checks.append(TepDoctorCheck(
                id: "apple",
                title: "Apple macOS & iOS / Simulator (arm64 / x86_64)",
                status: xcode.succeeded ? .ok : .warning,
                detail: xcode.succeeded ? xcodeLine : "xcodebuild not available (Xcode not selected)",
                hint: "Install Xcode and run `xcode-select` for iOS / Simulator builds"
            ))
        }

        return TepDoctorReport(host: host, installedSwiftSDKs: sdks, checks: checks)
    }

    static func parseSDKList(_ output: String) -> [String] {
        output
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { line in
                !line.isEmpty
                    && !line.lowercased().hasPrefix("no swift sdks")
                    && !line.hasPrefix("error:")
            }
    }

    /// Discovers an installed `ANDROID_HOME` / Android SDK root from env vars or standard locations.
    public static func discoverAndroidHome(runner: any TepCommandRunner = FoundationCommandRunner()) -> String? {
        for key in ["ANDROID_HOME", "ANDROID_SDK_ROOT"] {
            if let value = runner.environmentValue(for: key), !value.isEmpty, runner.fileExists(atPath: value) {
                return value
            }
        }
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let candidates = [
            "/opt/homebrew/share/android-commandlinetools",
            "/usr/local/share/android-commandlinetools",
            "\(home)/Library/Android/sdk",
            "\(home)/Android/Sdk",
        ]
        for path in candidates where runner.fileExists(atPath: path) {
            return path
        }
        return nil
    }

    /// Discovers an installed Android NDK r27+ root from env vars or `<ANDROID_HOME>/ndk/<newest>`.
    public static func discoverAndroidNDK(runner: any TepCommandRunner = FoundationCommandRunner()) -> String? {
        for key in ["ANDROID_NDK_HOME", "ANDROID_NDK_LATEST_HOME", "ANDROID_NDK_ROOT"] {
            if let value = runner.environmentValue(for: key), !value.isEmpty, runner.fileExists(atPath: value) {
                return value
            }
        }
        guard let sdkRoot = discoverAndroidHome(runner: runner) else { return nil }
        let ndkParent = "\(sdkRoot)/ndk"
        guard runner.fileExists(atPath: ndkParent),
              let entries = try? FileManager.default.contentsOfDirectory(atPath: ndkParent) else {
            return nil
        }
        let versions = entries
            .filter { !$0.hasPrefix(".") }
            .sorted { $0.compare($1, options: .numeric) == .orderedDescending }
        for version in versions {
            let candidate = "\(ndkParent)/\(version)"
            if runner.fileExists(atPath: candidate) {
                return candidate
            }
        }
        return nil
    }

    /// Discovers a JDK 17+ home for Gradle when `JAVA_HOME` is unset or points to an older JDK (< 17).
    public static func discoverJavaHome(runner: any TepCommandRunner = FoundationCommandRunner()) -> String? {
        if let value = runner.environmentValue(for: "JAVA_HOME"), !value.isEmpty,
           runner.fileExists(atPath: value),
           isJava17OrNewer(javaHome: value) {
            return value
        }
        let candidates = [
            "/opt/homebrew/opt/openjdk@21/libexec/openjdk.jdk/Contents/Home",
            "/opt/homebrew/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home",
            "/usr/local/opt/openjdk@21/libexec/openjdk.jdk/Contents/Home",
            "/usr/local/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home",
        ]
        for path in candidates where runner.fileExists(atPath: path) {
            return path
        }
        return nil
    }

    static func isJava17OrNewer(javaHome: String) -> Bool {
        let releasePath = "\(javaHome)/release"
        guard let contents = try? String(contentsOfFile: releasePath, encoding: .utf8) else {
            return true // Unknown layout (e.g. mock path in tests): respect caller's JAVA_HOME
        }
        for line in contents.split(whereSeparator: \.isNewline) {
            if line.hasPrefix("JAVA_VERSION=") {
                let raw = line.dropFirst("JAVA_VERSION=".count).trimmingCharacters(in: CharacterSet(charactersIn: "\"' "))
                let majorStr = raw.split(separator: ".").first.map(String.init) ?? ""
                if let major = Int(majorStr) {
                    return major >= 17
                }
            }
        }
        return true
    }
}

// MARK: - SDK Catalog & Installer

public struct TepSDKArtifact: Equatable, Sendable, Codable {
    public let id: String
    public let targetOS: TepTargetOS
    public let version: String
    public let downloadURL: String
    public let sha256: String?
    public let supportedTriples: [String]
    public let notes: String

    public init(
        id: String,
        targetOS: TepTargetOS,
        version: String,
        downloadURL: String,
        sha256: String?,
        supportedTriples: [String],
        notes: String
    ) {
        self.id = id
        self.targetOS = targetOS
        self.version = version
        self.downloadURL = downloadURL
        self.sha256 = sha256
        self.supportedTriples = supportedTriples
        self.notes = notes
    }
}

public enum TepSDKCatalog {
    public static let defaultSwiftVersion = "6.4.4"

    public static let artifacts: [TepSDKArtifact] = [
        TepSDKArtifact(
            id: "android",
            targetOS: .android,
            version: "6.4.4-RELEASE",
            downloadURL: "https://download.swift.org/swift-6.4.4-release/android-sdk/swift-6.4.4-RELEASE/swift-6.4.4-RELEASE_android.artifactbundle.tar.gz",
            sha256: "02cbb6152920de71709c135d21e4b6797ee136825f834ed68396246f4a20f770",
            supportedTriples: [
                "aarch64-unknown-linux-android28",
                "x86_64-unknown-linux-android28",
            ],
            notes: "Official Swift 6.4.4 Android SDK (arm64-v8a + x86_64 emulator). Requires ANDROID_NDK_HOME."
        ),
        TepSDKArtifact(
            id: "linux",
            targetOS: .linux,
            version: "6.4.4-RELEASE",
            downloadURL: "https://download.swift.org/swift-6.4.4-release/static-sdk/swift-6.4.4-RELEASE/swift-6.4.4-RELEASE_static-linux-0.1.0.artifactbundle.tar.gz",
            sha256: nil,
            supportedTriples: [
                "x86_64-swift-linux-musl",
                "aarch64-swift-linux-musl",
            ],
            notes: "Official Swift 6.4.4 Static Linux SDK (x86_64 + aarch64). GTK4/libadwaita dynamic linking also uses a Linux sysroot or container."
        ),
        TepSDKArtifact(
            id: "windows",
            targetOS: .windows,
            version: "6.4.4-tepui",
            downloadURL: "https://github.com/vindhyadatascience/TepUI/releases/latest/download/tepui-windows-swift-sdk.artifactbundle.tar.gz",
            sha256: nil,
            supportedTriples: [
                "x86_64-unknown-windows-msvc",
                "aarch64-unknown-windows-msvc",
            ],
            notes: "TepUI Windows SE-0387 SDK (xwin CRT/WinSDK + lld-link) for x86_64 & arm64 Windows. Pass --url to install a custom bundle."
        ),
    ]

    public static func artifact(for targetID: String) -> TepSDKArtifact? {
        let key = targetID.lowercased()
        return artifacts.first { $0.id == key || $0.targetOS.rawValue == key }
    }

    public static func planInstall(
        targetID: String,
        urlOverride: String? = nil,
        checksumOverride: String? = nil,
        swiftExecutable: String = "swift"
    ) -> [TepPlannedCommand]? {
        guard let artifact = artifact(for: targetID) else { return nil }
        let url = urlOverride ?? artifact.downloadURL
        let checksum = checksumOverride ?? (urlOverride == nil ? artifact.sha256 : nil)

        var installArgs = ["sdk", "install", url]
        if let checksum, !checksum.isEmpty {
            installArgs.append(contentsOf: ["--checksum", checksum])
        }

        return [
            TepPlannedCommand(
                executable: swiftExecutable,
                arguments: installArgs,
                environment: [:],
                description: "Install Swift SDK bundle for \(artifact.id) (\(artifact.version))"
            )
        ]
    }
}

// MARK: - Cross-Platform Build Planner

public struct TepBuildOptions: Equatable, Sendable {
    public var targetOS: TepTargetOS
    public var arch: TepArch
    public var configuration: String
    public var product: String?
    public var targetName: String?
    public var scratchPath: String?
    public var swiftSDKOverride: String?
    public var enableSwiftUIShim: Bool
    public var moduleAliasSwiftUI: Bool
    public var dryRun: Bool

    public init(
        targetOS: TepTargetOS,
        arch: TepArch? = nil,
        configuration: String = "debug",
        product: String? = nil,
        targetName: String? = nil,
        scratchPath: String? = nil,
        swiftSDKOverride: String? = nil,
        enableSwiftUIShim: Bool = false,
        moduleAliasSwiftUI: Bool = false,
        dryRun: Bool = false
    ) {
        self.targetOS = targetOS
        self.arch = arch ?? targetOS.defaultArch
        self.configuration = configuration
        self.product = product
        self.targetName = targetName
        self.scratchPath = scratchPath
        self.swiftSDKOverride = swiftSDKOverride
        self.enableSwiftUIShim = enableSwiftUIShim
        self.moduleAliasSwiftUI = moduleAliasSwiftUI
        self.dryRun = dryRun
    }
}

public enum TepBuildPlannerError: Error, Equatable, CustomStringConvertible {
    case unsupportedCombination(os: TepTargetOS, arch: TepArch)
    case appleTargetRequiresMacOSHost(os: TepTargetOS, host: TepHostPlatform)

    public var description: String {
        switch self {
        case .unsupportedCombination(let os, let arch):
            return "Architecture '\(arch.rawValue)' is not supported for target '\(os.rawValue)' (supported: \(os.supportedArchitectures.map(\.rawValue).joined(separator: ", ")))"
        case .appleTargetRequiresMacOSHost(let os, let host):
            return "Target '\(os.rawValue)' requires a macOS host with Xcode (current host: \(host.os.rawValue)/\(host.arch.rawValue))"
        }
    }
}

public enum TepBuildPlanner {
    public static func plan(
        options: TepBuildOptions,
        host: TepHostPlatform = .current
    ) throws -> [TepPlannedCommand] {
        let specs = TepTargetSpec.resolve(os: options.targetOS, arch: options.arch)
        guard !specs.isEmpty else {
            throw TepBuildPlannerError.unsupportedCombination(os: options.targetOS, arch: options.arch)
        }
        if options.targetOS.isApple && host.os != .macos {
            throw TepBuildPlannerError.appleTargetRequiresMacOSHost(os: options.targetOS, host: host)
        }

        var commands: [TepPlannedCommand] = []
        for spec in specs {
            var env: [String: String] = [:]
            if !spec.os.isApple && (options.enableSwiftUIShim || host.os == .macos) {
                env["TEPUI_SWIFTUI_SHIM"] = "1"
            }

            if spec.os == .ios || spec.os == .iosSimulator {
                let sdkName = spec.os == .ios ? "iphoneos" : "iphonesimulator"
                var args = [
                    "build",
                    "-c", options.configuration,
                    "--triple", spec.swiftTriple,
                    "-Xswiftc", "-sdk",
                    "-Xswiftc", "$(xcrun --sdk \(sdkName) --show-sdk-path)",
                ]
                appendCommonBuildFlags(to: &args, options: options, spec: spec, multiSlice: specs.count > 1)
                commands.append(TepPlannedCommand(
                    executable: "swift",
                    arguments: args,
                    environment: env,
                    description: "Build \(spec.abiName) (\(spec.swiftTriple))"
                ))
            } else if spec.isNative(on: host) && options.swiftSDKOverride == nil {
                var args = ["build", "-c", options.configuration]
                appendCommonBuildFlags(to: &args, options: options, spec: spec, multiSlice: specs.count > 1)
                commands.append(TepPlannedCommand(
                    executable: "swift",
                    arguments: args,
                    environment: env,
                    description: "Build native \(spec.abiName) (\(spec.swiftTriple))"
                ))
            } else if spec.os == .macos && host.os == .macos {
                var args = [
                    "build",
                    "-c", options.configuration,
                    "--arch", spec.arch.rawValue,
                ]
                appendCommonBuildFlags(to: &args, options: options, spec: spec, multiSlice: specs.count > 1)
                commands.append(TepPlannedCommand(
                    executable: "swift",
                    arguments: args,
                    environment: env,
                    description: "Build macOS slice \(spec.abiName) (\(spec.swiftTriple))"
                ))
            } else {
                let sdkID = options.swiftSDKOverride ?? spec.swiftSDKID ?? spec.swiftTriple
                var args = [
                    "build",
                    "-c", options.configuration,
                    "--swift-sdk", sdkID,
                ]
                appendCommonBuildFlags(to: &args, options: options, spec: spec, multiSlice: specs.count > 1)
                commands.append(TepPlannedCommand(
                    executable: "swift",
                    arguments: args,
                    environment: env,
                    description: "Cross-compile \(spec.abiName) (\(spec.swiftTriple)) using Swift SDK '\(sdkID)'"
                ))
            }
        }
        return commands
    }

    private static func appendCommonBuildFlags(
        to args: inout [String],
        options: TepBuildOptions,
        spec: TepTargetSpec,
        multiSlice: Bool
    ) {
        if let scratch = options.scratchPath {
            let sliceScratch = multiSlice ? "\(scratch)/\(spec.abiName)" : scratch
            args.append(contentsOf: ["--scratch-path", sliceScratch])
        }
        if let product = options.product {
            args.append(contentsOf: ["--product", product])
        } else if let targetName = options.targetName {
            args.append(contentsOf: ["--target", targetName])
        }
        if options.moduleAliasSwiftUI && !spec.os.isApple {
            args.append(contentsOf: ["-Xswiftc", "-module-alias", "-Xswiftc", "SwiftUI=TepUI"])
        }
    }
}
