import Foundation

/// Top-level command-line entrypoint for the `strata` cross-platform toolchain & build CLI.
public struct StrataCLI {
    public static let version = "0.2.0"

    private let host: StrataHostPlatform
    private let runner: any StrataCommandRunner
    private let writeOut: (String) -> Void
    private let writeErr: (String) -> Void

    public init(
        host: StrataHostPlatform = .current,
        runner: any StrataCommandRunner = FoundationCommandRunner(),
        writeOut: @escaping (String) -> Void = { print($0) },
        writeErr: @escaping (String) -> Void = { FileHandle.standardError.write(Data(($0 + "\n").utf8)) }
    ) {
        self.host = host
        self.runner = runner
        self.writeOut = writeOut
        self.writeErr = writeErr
    }

    @discardableResult
    public func run(arguments: [String]) -> Int32 {
        guard let subcommand = arguments.first else {
            writeOut(Self.helpText)
            return 0
        }
        let rest = Array(arguments.dropFirst())

        switch subcommand {
        case "-h", "--help", "help":
            writeOut(Self.helpText)
            return 0
        case "-V", "--version", "version":
            writeOut("strata \(Self.version)")
            return 0
        case "targets":
            return runTargets()
        case "doctor":
            return runDoctor(arguments: rest)
        case "sdk":
            return runSDK(arguments: rest)
        case "build":
            return runBuild(arguments: rest)
        case "package":
            return runPackage(arguments: rest)
        default:
            writeErr("error: unknown subcommand '\(subcommand)'\nRun `strata --help` for usage.")
            return 2
        }
    }

    private func runTargets() -> Int32 {
        var lines: [String] = [
            "StrataUI Cross-Platform Target Matrix (\(StrataTargetSpec.fullMatrix.count) triples, host: \(host.os.rawValue)/\(host.arch.rawValue)):",
            "",
        ]
        for spec in StrataTargetSpec.fullMatrix {
            let mode = spec.isNative(on: host) ? "native" : "cross"
            let sdk = spec.swiftSDKID ?? "Xcode/Apple SDK"
            lines.append("  \(spec.abiName.padding(toLength: 14, withPad: " ", startingAt: 0)) \(spec.swiftTriple.padding(toLength: 32, withPad: " ", startingAt: 0)) [\(mode.padding(toLength: 6, withPad: " ", startingAt: 0))] pkg=\(spec.packageFormat)  sdk=\(sdk)")
        }
        writeOut(lines.joined(separator: "\n"))
        return 0
    }

    private func runDoctor(arguments: [String]) -> Int32 {
        let jsonOutput = arguments.contains("--json")
        let report = StrataDoctor.run(host: host, runner: runner)
        if jsonOutput {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            if let data = try? encoder.encode(report),
               let text = String(data: data, encoding: .utf8) {
                writeOut(text)
            }
        } else {
            writeOut(report.formattedText())
        }
        let hasSwiftMissing = report.checks.contains { $0.id == "swift" && $0.status == .missing }
        return hasSwiftMissing ? 1 : 0
    }

    private func runSDK(arguments: [String]) -> Int32 {
        guard let action = arguments.first else {
            writeErr("usage: strata sdk <list|install> [target] [--dry-run] [--url <url>] [--checksum <sha256>]")
            return 2
        }
        let rest = Array(arguments.dropFirst())
        switch action {
        case "list":
            let installed = StrataDoctor.run(host: host, runner: runner).installedSwiftSDKs
            var lines = ["Available StrataUI Swift SDK targets:"]
            for art in StrataSDKCatalog.artifacts {
                let triples = art.supportedTriples.joined(separator: ", ")
                lines.append("  - \(art.id.padding(toLength: 8, withPad: " ", startingAt: 0)) (\(art.version)): \(triples)")
                lines.append("    \(art.notes)")
            }
            lines.append("")
            lines.append("Installed Swift SDKs: \(installed.isEmpty ? "none" : installed.joined(separator: ", "))")
            writeOut(lines.joined(separator: "\n"))
            return 0

        case "install":
            guard let targetID = rest.first, !targetID.hasPrefix("-") else {
                writeErr("error: specify an SDK target: android, linux, windows, or all")
                return 2
            }
            let flags = Array(rest.dropFirst())
            let dryRun = flags.contains("--dry-run")
            let urlOverride = value(forFlag: "--url", in: flags)
            let checksumOverride = value(forFlag: "--checksum", in: flags)

            let targetIDs: [String] = targetID.lowercased() == "all"
                ? StrataSDKCatalog.artifacts.map(\.id)
                : [targetID]

            var allCommands: [StrataPlannedCommand] = []
            for id in targetIDs {
                guard let cmds = StrataSDKCatalog.planInstall(
                    targetID: id,
                    urlOverride: urlOverride,
                    checksumOverride: checksumOverride
                ) else {
                    writeErr("error: unknown SDK target '\(id)' (expected android, linux, windows, or all)")
                    return 2
                }
                allCommands.append(contentsOf: cmds)
            }

            for cmd in allCommands {
                if dryRun {
                    writeOut("[dry-run] \(cmd.description)\n  \(cmd.displayString)")
                } else {
                    writeOut("==> \(cmd.description)")
                    let result = runner.run(executable: cmd.executable, arguments: cmd.arguments, environment: cmd.environment)
                    if !result.stdout.isEmpty { writeOut(result.stdout.trimmingCharacters(in: .whitespacesAndNewlines)) }
                    if !result.succeeded {
                        writeErr(result.stderr.isEmpty ? "command failed with exit code \(result.exitCode)" : result.stderr)
                        return result.exitCode
                    }
                }
            }
            return 0

        case "build-windows-sdk":
            let outDir = value(forFlag: "--out", in: rest) ?? "dist/windows-sdk"
            let swiftVersion = value(forFlag: "--swift-version", in: rest) ?? StrataSDKCatalog.defaultSwiftVersion
            let resourcesRoot = value(forFlag: "--resources", in: rest)
            let config = StrataWindowsSDKConfig(
                swiftVersion: swiftVersion,
                outputDirectory: outDir,
                swiftWindowsResourcesRoot: resourcesRoot
            )
            do {
                let result = try StrataWindowsSDKBuilder.generateBundle(config: config)
                writeOut("Generated Windows Swift SE-0387 SDK bundle: \(result.bundlePath)")
                writeOut("  Triples: \(result.triples.joined(separator: ", "))")
                writeOut("  Files: \(result.writtenFiles.count)")
                return 0
            } catch {
                writeErr("error: failed to generate Windows Swift SDK bundle: \(error)")
                return 1
            }

        default:
            writeErr("error: unknown sdk action '\(action)' (expected list, install, or build-windows-sdk)")
            return 2
        }
    }

    private func runBuild(arguments: [String]) -> Int32 {
        guard let targetRaw = value(forFlag: "--target", in: arguments) else {
            writeErr("error: missing --target <windows|linux|macos|ios|ios-simulator|android>")
            return 2
        }
        guard let targetOS = StrataTargetOS.parse(targetRaw) else {
            writeErr("error: unknown target OS '\(targetRaw)'")
            return 2
        }
        let arch: StrataArch
        if let archRaw = value(forFlag: "--arch", in: arguments) {
            guard let parsed = StrataArch.parse(archRaw) else {
                writeErr("error: unknown architecture '\(archRaw)' (expected arm64, x86_64, or universal)")
                return 2
            }
            arch = parsed
        } else {
            arch = targetOS.defaultArch
        }

        let options = StrataBuildOptions(
            targetOS: targetOS,
            arch: arch,
            configuration: value(forFlag: "--configuration", in: arguments) ?? value(forFlag: "-c", in: arguments) ?? "debug",
            product: value(forFlag: "--product", in: arguments),
            targetName: value(forFlag: "--target-name", in: arguments),
            scratchPath: value(forFlag: "--scratch-path", in: arguments),
            swiftSDKOverride: value(forFlag: "--swift-sdk", in: arguments),
            enableSwiftUIShim: arguments.contains("--swiftui-shim"),
            moduleAliasSwiftUI: arguments.contains("--module-alias-swiftui"),
            dryRun: arguments.contains("--dry-run")
        )

        let commands: [StrataPlannedCommand]
        do {
            commands = try StrataBuildPlanner.plan(options: options, host: host)
        } catch {
            writeErr("error: \(error)")
            return 2
        }

        for cmd in commands {
            if options.dryRun {
                writeOut("[dry-run] \(cmd.description)\n  \(cmd.displayString)")
            } else {
                writeOut("==> \(cmd.description)")
                let result = runner.run(executable: cmd.executable, arguments: cmd.arguments, environment: cmd.environment)
                if !result.stdout.isEmpty { writeOut(result.stdout.trimmingCharacters(in: .whitespacesAndNewlines)) }
                if !result.succeeded {
                    writeErr(result.stderr.isEmpty ? "build failed with exit code \(result.exitCode)" : result.stderr)
                    return result.exitCode
                }
            }
        }
        return 0
    }

    private func runPackage(arguments: [String]) -> Int32 {
        guard let targetRaw = value(forFlag: "--target", in: arguments) else {
            writeErr("error: missing --target <macos|ios|ios-simulator|android|linux|windows>")
            return 2
        }
        guard let targetOS = StrataTargetOS.parse(targetRaw) else {
            writeErr("error: unknown target OS '\(targetRaw)'")
            return 2
        }
        let arch: StrataArch
        if let archRaw = value(forFlag: "--arch", in: arguments) {
            guard let parsed = StrataArch.parse(archRaw) else {
                writeErr("error: unknown architecture '\(archRaw)' (expected arm64, x86_64, or universal)")
                return 2
            }
            arch = parsed
        } else {
            arch = targetOS.defaultArch
        }
        let format: StrataPackageFormat
        if let fmtRaw = value(forFlag: "--format", in: arguments) {
            guard let parsed = StrataPackageFormat.parse(fmtRaw) else {
                writeErr("error: unknown package format '\(fmtRaw)'")
                return 2
            }
            format = parsed
        } else {
            format = StrataPackageFormat.defaultFormat(for: targetOS)
        }

        let product = value(forFlag: "--product", in: arguments) ?? value(forFlag: "--scheme", in: arguments) ?? "StrataApp"
        let appName = value(forFlag: "--app-name", in: arguments) ?? product
        let options = StrataPackageOptions(
            targetOS: targetOS,
            arch: arch,
            format: format,
            configuration: value(forFlag: "--configuration", in: arguments) ?? value(forFlag: "-c", in: arguments) ?? "release",
            product: product,
            appName: appName,
            bundleID: value(forFlag: "--bundle-id", in: arguments) ?? "dev.strataui.\(appName.lowercased())",
            version: value(forFlag: "--version", in: arguments) ?? "0.2.0",
            outputDir: value(forFlag: "--out", in: arguments) ?? "dist",
            projectDir: value(forFlag: "--project", in: arguments),
            packagePath: value(forFlag: "--package-path", in: arguments) ?? ".",
            swiftToolchain: value(forFlag: "--swift-toolchain", in: arguments),
            signingIdentity: value(forFlag: "--sign", in: arguments),
            containerImage: value(forFlag: "--container", in: arguments),
            windowsHostPack: value(forFlag: "--host-pack", in: arguments),
            windowsEntrySymbol: value(forFlag: "--entry-symbol", in: arguments) ?? StrataWindowsRuntimePack.defaultEntrySymbol,
            windowsPublisher: value(forFlag: "--publisher", in: arguments) ?? "StrataUI",
            windowsIconPath: value(forFlag: "--icon", in: arguments),
            windowsSignCertPath: value(forFlag: "--sign-cert", in: arguments),
            windowsSignPassword: value(forFlag: "--sign-password", in: arguments),
            windowsTimestampURL: value(forFlag: "--timestamp-url", in: arguments) ?? "http://timestamp.digicert.com",
            prebuiltSwiftDLL: value(forFlag: "--swift-dll", in: arguments),
            dryRun: arguments.contains("--dry-run")
        )

        let plan: StrataPackagePlan
        do {
            plan = try StrataPackagePlanner.plan(options: options, host: host)
        } catch {
            writeErr("error: \(error)")
            return 2
        }

        if options.dryRun {
            writeOut("[dry-run] Package target: \(plan.targetOS.rawValue)/\(plan.arch.rawValue) (\(plan.format.rawValue)) -> \(plan.outputArtifactPath)")
            for file in plan.generatedFiles {
                writeOut("  [write] \(file.path)")
            }
            for cmd in plan.commands {
                writeOut("  [run] \(cmd.description)\n        \(cmd.displayString)")
            }
            return 0
        }

        do {
            try StrataPackager.execute(plan: plan, options: options, runner: runner, log: writeOut)
            writeOut("Packaged artifact: \(plan.outputArtifactPath)")
            return 0
        } catch {
            writeErr("error: \(error)")
            return 1
        }
    }

    private func value(forFlag flag: String, in arguments: [String]) -> String? {
        for index in arguments.indices {
            if arguments[index] == flag, index + 1 < arguments.count {
                return arguments[index + 1]
            }
            let prefix = "\(flag)="
            if arguments[index].hasPrefix(prefix) {
                return String(arguments[index].dropFirst(prefix.count))
            }
        }
        return nil
    }

    public static let helpText = """
    strata \(version) — StrataUI cross-platform SwiftUI toolchain & build CLI

    USAGE:
      strata <subcommand> [options]

    SUBCOMMANDS:
      targets                  List all 11 supported target triples (x86_64 + arm64)
      doctor [--json]          Check Swift toolchain, SE-0387 SDKs, NDK, NSIS, Xcode, GTK4
      sdk list                 Show available and installed Swift cross-compilation SDKs
      sdk install <target>     Install Swift SDK (android | linux | windows | all)
                               Flags: --dry-run, --url <override>, --checksum <sha256>
      build --target <os>      Build or cross-compile for windows, linux, macos, ios,
                               ios-simulator, or android
                               Flags: --arch <arm64|x86_64|universal>
                                      --product <name> | --target-name <name>
                                      -c, --configuration <debug|release>
                                      --swift-sdk <id> --scratch-path <dir>
                                      --module-alias-swiftui --swiftui-shim --dry-run
      package --target <os>    Package standalone app artifact (macOS .app/.dmg universal,
                               iOS/Simulator via xcodebuild, Android arm64-v8a/x86_64 APK/AAB,
                               Linux .deb/AppImage, Windows x64/arm64 NSIS Setup.exe or ZIP)
                               Flags: --arch <arm64|x86_64|universal>
                                      --format <app|dmg|ipa|apk|aab|deb|appimage|nsis|zip>
                                      --product <name> --app-name <Name> --bundle-id <id>
                                      --project <android-gradle-dir> --out <dir>
                                      -c <debug|release> --swift-toolchain <6.4.4>
                                      --host-pack <dir-or-zip> --entry-symbol <cdecl>
                                      --swift-dll <path> --publisher <Name> --icon <app.ico>
                                      --sign-cert <cert.pfx> --sign-password <pass>
                                      --container <docker-image> --dry-run
    """
}
