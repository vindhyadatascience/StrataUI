import Foundation

/// Top-level command-line entrypoint for the `tepui` cross-platform toolchain & build CLI.
public struct TepCLI {
    public static let version = "0.2.0"

    private let host: TepHostPlatform
    private let runner: any TepCommandRunner
    private let writeOut: (String) -> Void
    private let writeErr: (String) -> Void

    public init(
        host: TepHostPlatform = .current,
        runner: any TepCommandRunner = FoundationCommandRunner(),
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
            writeOut("tepui \(Self.version)")
            return 0
        case "init":
            return runInit(arguments: rest)
        case "adopt":
            return runAdopt(arguments: rest)
        case "add":
            return runAdd(arguments: rest)
        case "run":
            return runLaunch(arguments: rest)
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
        case "symbols":
            return runSymbols(arguments: rest)
        default:
            writeErr("error: unknown subcommand '\(subcommand)'\nRun `tepui --help` for usage.")
            return 2
        }
    }

    /// Also what the `TepResourceSymbols` build plugin runs.
    private func runSymbols(arguments: [String]) -> Int32 {
        var catalogs: [URL] = [], output: String?, bundle: String?
        var rest = arguments[...]
        while let argument = rest.popFirst() {
            switch argument {
            case "--out": output = rest.popFirst()
            case "--bundle": bundle = rest.popFirst()
            case let path where !path.hasPrefix("-"): catalogs.append(URL(fileURLWithPath: path))
            default:
                writeErr("error: unknown option '\(argument)' for tepui symbols (expected --out, --bundle)")
                return 2
            }
        }
        guard !catalogs.isEmpty else {
            writeErr("usage: tepui symbols <catalog or folder>... [--out <file.swift>] [--bundle Bundle.module]")
            return 2
        }
        do {
            let source = try TepResourceSymbols.generate(catalogs: catalogs, bundle: bundle)
            guard let output else {
                writeOut(source)
                return 0
            }
            try source.write(toFile: output, atomically: true, encoding: .utf8)
            return 0
        } catch {
            writeErr("error: \(error.localizedDescription)")
            return 1
        }
    }

    private func runTargets() -> Int32 {
        var lines: [String] = [
            "TepUI Cross-Platform Target Matrix (\(TepTargetSpec.fullMatrix.count) triples, host: \(host.os.rawValue)/\(host.arch.rawValue)):",
            "",
        ]
        for spec in TepTargetSpec.fullMatrix {
            let mode = spec.isNative(on: host) ? "native" : "cross"
            let sdk = spec.swiftSDKID ?? "Xcode/Apple SDK"
            lines.append("  \(spec.abiName.padding(toLength: 14, withPad: " ", startingAt: 0)) \(spec.swiftTriple.padding(toLength: 32, withPad: " ", startingAt: 0)) [\(mode.padding(toLength: 6, withPad: " ", startingAt: 0))] pkg=\(spec.packageFormat)  sdk=\(sdk)")
        }
        writeOut(lines.joined(separator: "\n"))
        return 0
    }

    private func runDoctor(arguments: [String]) -> Int32 {
        let jsonOutput = arguments.contains("--json")
        let report = TepDoctor.run(host: host, runner: runner)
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
            writeErr("usage: tepui sdk <list|install> [target] [--dry-run] [--url <url>] [--checksum <sha256>]")
            return 2
        }
        let rest = Array(arguments.dropFirst())
        switch action {
        case "list":
            let installed = TepDoctor.run(host: host, runner: runner).installedSwiftSDKs
            var lines = ["Available TepUI Swift SDK targets:"]
            for art in TepSDKCatalog.artifacts {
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
                ? TepSDKCatalog.artifacts.map(\.id)
                : [targetID]

            var allCommands: [TepPlannedCommand] = []
            for id in targetIDs {
                guard let cmds = TepSDKCatalog.planInstall(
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
            let swiftVersion = value(forFlag: "--swift-version", in: rest) ?? TepSDKCatalog.defaultSwiftVersion
            let resourcesRoot = value(forFlag: "--resources", in: rest)
            let config = TepWindowsSDKConfig(
                swiftVersion: swiftVersion,
                outputDirectory: outDir,
                swiftWindowsResourcesRoot: resourcesRoot
            )
            do {
                let result = try TepWindowsSDKBuilder.generateBundle(config: config)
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
        guard let targetOS = TepTargetOS.parse(targetRaw) else {
            writeErr("error: unknown target OS '\(targetRaw)'")
            return 2
        }
        let arch: TepArch
        if let archRaw = value(forFlag: "--arch", in: arguments) {
            guard let parsed = TepArch.parse(archRaw) else {
                writeErr("error: unknown architecture '\(archRaw)' (expected arm64, x86_64, or universal)")
                return 2
            }
            arch = parsed
        } else {
            arch = targetOS.defaultArch
        }

        let options = TepBuildOptions(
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

        let commands: [TepPlannedCommand]
        do {
            commands = try TepBuildPlanner.plan(options: options, host: host)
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
        guard let targetOS = TepTargetOS.parse(targetRaw) else {
            writeErr("error: unknown target OS '\(targetRaw)'")
            return 2
        }
        let arch: TepArch
        if let archRaw = value(forFlag: "--arch", in: arguments) {
            guard let parsed = TepArch.parse(archRaw) else {
                writeErr("error: unknown architecture '\(archRaw)' (expected arm64, x86_64, or universal)")
                return 2
            }
            arch = parsed
        } else {
            arch = targetOS.defaultArch
        }
        let format: TepPackageFormat
        if let fmtRaw = value(forFlag: "--format", in: arguments) {
            guard let parsed = TepPackageFormat.parse(fmtRaw) else {
                writeErr("error: unknown package format '\(fmtRaw)'")
                return 2
            }
            format = parsed
        } else {
            format = TepPackageFormat.defaultFormat(for: targetOS)
        }

        let packagePath = value(forFlag: "--package-path", in: arguments) ?? "."
        let givenProject = value(forFlag: "--project", in: arguments)
        let androidProject: TepAndroidProject?
        do {
            androidProject = targetOS == .android ? try .find(packagePath: packagePath, given: givenProject) : nil
        } catch {
            writeErr("error: \(error)")
            return 2
        }
        let product = value(forFlag: "--product", in: arguments) ?? value(forFlag: "--scheme", in: arguments)
            ?? androidProject?.product ?? "TepApp"
        let appName = value(forFlag: "--app-name", in: arguments) ?? product
        let givenBuildNumber = value(forFlag: "--build-number", in: arguments)
        let buildNumber = givenBuildNumber.flatMap { Int($0) }
        // Google Play's limits.
        if let givenBuildNumber, !(1...2_100_000_000).contains(buildNumber ?? 0) {
            writeErr("error: --build-number takes a whole number from 1 to 2100000000, not '\(givenBuildNumber)'")
            return 2
        }
        guard let urlScheme = urlScheme(in: arguments), let opens = opens(in: arguments, for: targetOS) else { return 2 }
        let options = TepPackageOptions(
            targetOS: targetOS,
            arch: arch,
            format: format,
            configuration: value(forFlag: "--configuration", in: arguments) ?? value(forFlag: "-c", in: arguments) ?? "release",
            product: product,
            appName: appName,
            bundleID: value(forFlag: "--bundle-id", in: arguments) ?? "dev.tepui.\(appName.lowercased())",
            version: value(forFlag: "--version", in: arguments) ?? "0.2.0",
            outputDir: value(forFlag: "--out", in: arguments) ?? "dist",
            projectDir: androidProject?.directory ?? givenProject,
            packagePath: packagePath,
            swiftToolchain: swiftToolchain(for: targetOS, in: arguments),
            signingIdentity: value(forFlag: "--sign", in: arguments),
            containerImage: value(forFlag: "--container", in: arguments),
            windowsHostPack: value(forFlag: "--host-pack", in: arguments),
            windowsEntrySymbol: value(forFlag: "--entry-symbol", in: arguments) ?? TepWindowsRuntimePack.defaultEntrySymbol,
            windowsPublisher: value(forFlag: "--publisher", in: arguments) ?? "TepUI",
            windowsIconPath: value(forFlag: "--icon", in: arguments),
            windowsSignCertPath: value(forFlag: "--sign-cert", in: arguments),
            windowsSignPassword: value(forFlag: "--sign-password", in: arguments),
            windowsTimestampURL: value(forFlag: "--timestamp-url", in: arguments) ?? "http://timestamp.digicert.com",
            prebuiltSwiftDLL: value(forFlag: "--swift-dll", in: arguments),
            androidSigning: value(forFlag: "--keystore", in: arguments).map {
                .keystore(path: $0, alias: value(forFlag: "--key-alias", in: arguments) ?? "upload")
            },
            buildNumber: buildNumber,
            isVersionGiven: value(forFlag: "--version", in: arguments) != nil,
            urlScheme: urlScheme,
            opens: opens,
            dryRun: arguments.contains("--dry-run")
        )

        let plan: TepPackagePlan
        do {
            plan = try TepPackagePlanner.plan(options: options, host: host)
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
            try TepPackager.execute(plan: plan, options: options, runner: runner, log: writeOut)
            writeOut("Packaged artifact: \(plan.outputArtifactPath)")
            return 0
        } catch {
            writeErr("error: \(error)")
            return 1
        }
    }

    private func runAdopt(arguments: [String]) -> Int32 {
        let path = arguments.first.flatMap { $0.hasPrefix("-") ? nil : $0 } ?? "."
        let flags = path == arguments.first ? Array(arguments.dropFirst()) : arguments
        let known: Set = ["--target", "--bundle-id", "--tepui-path", "--apple-only", "--change-packages", "--force", "--dry-run"]
        if let unknown = flags.first(where: { $0.hasPrefix("-") && !known.contains(String($0.prefix { $0 != "=" })) }) {
            writeErr("error: unknown option '\(unknown)' for tepui adopt (expected \(known.sorted().joined(separator: ", ")))")
            return 2
        }
        let force = flags.contains("--force")
        do {
            let adoption = try TepAdoption(
                project: TepXcodeProject.find(at: path), target: value(forFlag: "--target", in: flags),
                tepuiPath: value(forFlag: "--tepui-path", in: flags), bundleID: value(forFlag: "--bundle-id", in: flags),
                appleOnly: Set((value(forFlag: "--apple-only", in: flags) ?? "").split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }),
                changesPackages: flags.contains("--change-packages"), force: force
            )
            for line in adoption.summary { writeOut(line) }
            for file in adoption.files {
                writeOut("  [write] \(file.path)")
                if flags.contains("--dry-run") {
                    writeOut(file.contents)
                    continue
                }
                let url = URL(fileURLWithPath: file.path)
                try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                try Data(file.contents.utf8).write(to: url)
            }
            var notes = adoption.notes, hasAndroid = false
            if !flags.contains("--dry-run"), adoption.isStarted {
                let folder = "\(adoption.root)/Android"
                hasAndroid = FileManager.default.fileExists(atPath: folder)
                if !hasAndroid {
                    do {
                        let files = try TepAndroidProject.add(
                            toPackageAt: adoption.root, product: adoption.bridge, name: adoption.module, bundleID: adoption.bundleID,
                            icon: nil, urlScheme: adoption.urlScheme, force: false, runner: runner
                        )
                        writeOut("  [write] \(folder) (\(files.count) files)")
                        hasAndroid = true
                    } catch {
                        notes.append("There is no Android project yet: \(error) `tepui add android` makes it.")
                    }
                }
            }
            if !notes.isEmpty {
                writeOut("\nTo look at (docs/AppleFrameworks.md has ways to go for each framework):")
                for note in notes { writeOut("  - \(note)") }
            }
            guard !flags.contains("--dry-run") else { return 0 }
            writeOut("""

            Next, in \(adoption.root):
              swift build                              on Linux or Windows shows what is left to do
            \(hasAndroid ? "  tepui run --target android               opens the app on an attached device" : "")
            """)
            return 0
        } catch {
            writeErr("error: \(error)")
            return 1
        }
    }

    private func runAdd(arguments: [String]) -> Int32 {
        let flags = Array(arguments.dropFirst())
        guard arguments.first == "android" else {
            writeErr("usage: tepui add android [--product <library>] [--app-name <Name>] [--bundle-id <id>] [--icon <png>] [--url-scheme <name>] [--opens <kinds>] [--package-path <dir>] [--force]")
            return 2
        }
        guard let urlScheme = urlScheme(in: flags), let opens = opens(in: flags, for: .android) else { return 2 }
        do {
            let files = try TepAndroidProject.add(
                toPackageAt: value(forFlag: "--package-path", in: flags) ?? ".",
                product: value(forFlag: "--product", in: flags),
                name: value(forFlag: "--app-name", in: flags),
                bundleID: value(forFlag: "--bundle-id", in: flags),
                icon: value(forFlag: "--icon", in: flags),
                urlScheme: urlScheme,
                opens: opens,
                force: flags.contains("--force"),
                runner: runner
            )
            for file in files { writeOut("  [write] \(file)") }
            writeOut("Added an Android app. `tepui run --target android` opens it on an attached device.")
            return 0
        } catch {
            writeErr("error: \(error)")
            return 1
        }
    }

    /// The scheme asked for, or `.some(nil)` without one. `nil` after saying what is wrong with it.
    private func urlScheme(in arguments: [String]) -> String?? {
        guard arguments.contains("--url-scheme") else { return .some(nil) }
        let scheme = value(forFlag: "--url-scheme", in: arguments) ?? ""
        // Lowercase, as Android tells capitals apart in schemes.
        guard scheme.wholeMatch(of: /[a-z][a-z0-9+.\-]*/) != nil else {
            writeErr("error: --url-scheme takes the part of a link before '://', in lowercase, such as myapp, not '\(scheme)'")
            return nil
        }
        return scheme
    }

    /// The kinds of files asked for. `nil` after saying what is wrong with them.
    private func opens(in arguments: [String], for target: TepTargetOS) -> [String]? {
        guard arguments.contains("--opens") else { return [] }
        let kinds = (value(forFlag: "--opens", in: arguments) ?? "").split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        let wrong = kinds.first { $0.wholeMatch(of: /[a-z0-9]+\/([a-z0-9][a-z0-9.+_\-]*|\*)/) == nil }
        if kinds.isEmpty || wrong != nil {
            writeErr("error: --opens takes MIME types, separated by commas, such as text/plain,image/png, not '\(wrong ?? "")'")
            return nil
        }
        if target == .linux, let group = kinds.first(where: { $0.hasSuffix("/*") }) {
            writeErr("error: Linux desktops know no '\(group)': name each kind, such as image/png,image/jpeg")
            return nil
        }
        return kinds
    }

    private func swiftToolchain(for target: TepTargetOS, in arguments: [String]) -> String? {
        value(forFlag: "--swift-toolchain", in: arguments)
            ?? (target == .android ? TepAndroidProject.matchingToolchain(host: host, runner: runner) : nil)
    }

    private func runInit(arguments: [String]) -> Int32 {
        guard let appName = arguments.first, !appName.hasPrefix("-") else {
            writeErr("usage: tepui init <AppName> [--dir <path>] [--tepui-path <local-path>] [--bundle-id <id>] [--url-scheme <name>] [--opens <kinds>] [--force]")
            return 2
        }
        let flags = Array(arguments.dropFirst())
        let known: Set = ["--dir", "--bundle-id", "--tepui-path", "--url-scheme", "--opens", "--force"]
        if let unknown = flags.first(where: { $0.hasPrefix("-") && !known.contains($0) }) {
            writeErr("error: unknown option '\(unknown)' for tepui init (expected \(known.sorted().joined(separator: ", ")))")
            return 2
        }
        guard let urlScheme = urlScheme(in: flags), let opens = opens(in: flags, for: .android) else { return 2 }
        let options = TepInitOptions(
            appName: appName,
            outputDirectory: value(forFlag: "--dir", in: flags),
            bundleID: value(forFlag: "--bundle-id", in: flags),
            tepuiLocalPath: value(forFlag: "--tepui-path", in: flags),
            force: flags.contains("--force"),
            urlScheme: urlScheme,
            opens: opens
        )
        do {
            let result = try TepScaffolder.scaffold(options: options)
            writeOut("Scaffolded TepUI app '\(options.appName)' in \(result.rootDirectory):")
            for file in result.writtenFiles {
                writeOut("  [write] \(file)")
            }
            return 0
        } catch {
            writeErr("error: \(error)")
            return 1
        }
    }

    private func runLaunch(arguments: [String]) -> Int32 {
        guard let targetRaw = value(forFlag: "--target", in: arguments) else {
            writeErr("error: missing --target <android|macos|linux>")
            return 2
        }
        guard let targetOS = TepTargetOS.parse(targetRaw) else {
            writeErr("error: unknown target OS '\(targetRaw)'")
            return 2
        }
        let arch: TepArch
        if let archRaw = value(forFlag: "--arch", in: arguments) {
            guard let parsed = TepArch.parse(archRaw) else {
                writeErr("error: unknown architecture '\(archRaw)' (expected arm64, x86_64, or universal)")
                return 2
            }
            arch = parsed
        } else {
            arch = targetOS.defaultArch
        }

        let options = TepRunOptions(
            targetOS: targetOS,
            arch: arch,
            configuration: value(forFlag: "--configuration", in: arguments) ?? value(forFlag: "-c", in: arguments) ?? "debug",
            product: value(forFlag: "--product", in: arguments),
            packagePath: value(forFlag: "--package-path", in: arguments) ?? ".",
            projectDir: value(forFlag: "--project", in: arguments),
            outputDir: value(forFlag: "--out", in: arguments) ?? ".build/tepui-run",
            swiftToolchain: swiftToolchain(for: targetOS, in: arguments),
            deviceSerial: value(forFlag: "--device", in: arguments),
            applicationID: value(forFlag: "--application-id", in: arguments),
            activityName: value(forFlag: "--activity", in: arguments) ?? ".MainActivity",
            sessionFactory: value(forFlag: "--session", in: arguments),
            dryRun: arguments.contains("--dry-run")
        )

        let plan: TepRunPlan
        do {
            plan = try TepRunPlanner.plan(options: options, host: host)
        } catch {
            writeErr("error: \(error)")
            return 2
        }

        if options.dryRun {
            if let pkgPlan = plan.packagePlan {
                writeOut("[dry-run] Package: \(pkgPlan.outputArtifactPath)")
                for cmd in pkgPlan.commands {
                    writeOut("  [run] \(cmd.description)\n        \(cmd.displayString)")
                }
            }
            for cmd in plan.launchCommands {
                writeOut("  [run] \(cmd.description)\n        \(cmd.displayString)")
            }
            return 0
        }

        if let pkgPlan = plan.packagePlan, let pkgOptions = plan.packageOptions {
            do {
                try TepPackager.execute(plan: pkgPlan, options: pkgOptions, runner: runner, log: writeOut)
            } catch {
                writeErr("error: \(error)")
                return 1
            }
        }

        for cmd in plan.launchCommands {
            writeOut("==> \(cmd.description)")
            let result = runner.run(
                executable: cmd.executable,
                arguments: cmd.arguments,
                environment: cmd.environment,
                workingDirectory: cmd.workingDirectory
            )
            if !result.stdout.isEmpty {
                writeOut(result.stdout.trimmingCharacters(in: .whitespacesAndNewlines))
            }
            if !result.succeeded {
                writeErr(result.stderr.isEmpty ? "command failed with exit code \(result.exitCode)" : result.stderr)
                return result.exitCode
            }
        }
        return 0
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
    tepui \(version) — TepUI cross-platform SwiftUI toolchain & build CLI

    USAGE:
      tepui <subcommand> [options]

    SUBCOMMANDS:
      init <AppName>           Scaffold a ready-to-build cross-platform SwiftUI app
                               Flags: --dir <path> --tepui-path <local-path>
                                      --bundle-id <id> --url-scheme <name>
                                      --opens <text/plain,image/png> --force
      adopt [<App.xcodeproj>]  Write a Swift package beside an Xcode project that builds its app
                               for the other platforms, and list what has no counterpart there
                               Flags: --target <app> --bundle-id <id> --tepui-path <local-path>
                                      --apple-only <package products> --change-packages --force --dry-run
      add android              Add an Android app to an existing Swift package
                               Flags: --product <library> --app-name <Name> --bundle-id <id>
                                      --icon <png> --url-scheme <name>
                                      --opens <text/plain,image/png>
                                      --package-path <dir> --force
      run --target <os>        Build/package and launch on this Mac or Linux desktop, or an attached Android device
                               Flags: --arch <arm64|x86_64> -c <debug|release>
                                      --product <name> --project <android-gradle-dir>
                                      --device <adb-serial> --session <cdecl>
                                      --swift-toolchain <6.4.4> --dry-run
      symbols <folder>...      Write the Swift names Xcode generates from .xcassets and .xcstrings
                               Flags: --out <file> --bundle <expression, such as Bundle.module>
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
                                      --format <app|dmg|ipa|apk|aab|deb|appimage|flatpak|nsis|zip>
                                      --product <name> --app-name <Name> --bundle-id <id>
                                      --version <1.2.0> --build-number <n>
                                      --url-scheme <name> (links that open the app; macOS, Linux)
                                      --opens <text/plain,image/png> (files that open in it; the same)
                                      --project <android-gradle-dir> --out <dir>
                                      --keystore <file> --key-alias <name> (Android; passwords in
                                      TEPUI_KEYSTORE_PASSWORD and TEPUI_KEY_PASSWORD)
                                      -c <debug|release> --swift-toolchain <6.4.4>
                                      --host-pack <dir-or-zip> --entry-symbol <cdecl>
                                      --swift-dll <path> --publisher <Name> --icon <app.ico>
                                      --sign-cert <cert.pfx> --sign-password <pass>
                                      --container <docker-image> --dry-run
    """
}
