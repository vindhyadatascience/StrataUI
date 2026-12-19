import Foundation

// MARK: - Packaging Options & Formats

public enum StrataPackageFormat: String, CaseIterable, Equatable, Hashable, Sendable, Codable {
    case app
    case dmg
    case ipa
    case apk
    case aab
    case deb
    case appimage
    case nsis
    case zip

    public static func parse(_ raw: String) -> StrataPackageFormat? {
        StrataPackageFormat(rawValue: raw.lowercased())
    }

    public static func defaultFormat(for os: StrataTargetOS) -> StrataPackageFormat {
        switch os {
        case .macos: return .app
        case .ios: return .ipa
        case .iosSimulator: return .app
        case .android: return .apk
        case .linux: return .deb
        case .windows: return .nsis
        }
    }
}

public struct StrataPackageOptions: Equatable, Sendable {
    public var targetOS: StrataTargetOS
    public var arch: StrataArch
    public var format: StrataPackageFormat
    public var configuration: String
    public var product: String
    public var appName: String
    public var bundleID: String
    public var version: String
    public var outputDir: String
    public var projectDir: String?
    public var packagePath: String
    public var swiftToolchain: String?
    public var signingIdentity: String?
    public var containerImage: String?
    public var windowsHostPack: String?
    public var windowsEntrySymbol: String
    public var windowsPublisher: String
    public var windowsIconPath: String?
    public var windowsSignCertPath: String?
    public var windowsSignPassword: String?
    public var windowsTimestampURL: String
    public var prebuiltSwiftDLL: String?
    public var dryRun: Bool

    public init(
        targetOS: StrataTargetOS,
        arch: StrataArch? = nil,
        format: StrataPackageFormat? = nil,
        configuration: String = "release",
        product: String = "StrataApp",
        appName: String = "StrataApp",
        bundleID: String = "dev.strataui.app",
        version: String = "0.2.0",
        outputDir: String = "dist",
        projectDir: String? = nil,
        packagePath: String = ".",
        swiftToolchain: String? = nil,
        signingIdentity: String? = nil,
        containerImage: String? = nil,
        windowsHostPack: String? = nil,
        windowsEntrySymbol: String = StrataWindowsRuntimePack.defaultEntrySymbol,
        windowsPublisher: String = "StrataUI",
        windowsIconPath: String? = nil,
        windowsSignCertPath: String? = nil,
        windowsSignPassword: String? = nil,
        windowsTimestampURL: String = "http://timestamp.digicert.com",
        prebuiltSwiftDLL: String? = nil,
        dryRun: Bool = false
    ) {
        self.targetOS = targetOS
        self.arch = arch ?? targetOS.defaultArch
        self.format = format ?? StrataPackageFormat.defaultFormat(for: targetOS)
        self.configuration = configuration
        self.product = product
        self.appName = appName
        self.bundleID = bundleID
        self.version = version
        self.outputDir = outputDir
        self.projectDir = projectDir
        self.packagePath = packagePath
        self.swiftToolchain = swiftToolchain
        self.signingIdentity = signingIdentity
        self.containerImage = containerImage
        self.windowsHostPack = windowsHostPack
        self.windowsEntrySymbol = windowsEntrySymbol
        self.windowsPublisher = windowsPublisher
        self.windowsIconPath = windowsIconPath
        self.windowsSignCertPath = windowsSignCertPath
        self.windowsSignPassword = windowsSignPassword
        self.windowsTimestampURL = windowsTimestampURL
        self.prebuiltSwiftDLL = prebuiltSwiftDLL
        self.dryRun = dryRun
    }
}

public struct StrataPackageFileWrite: Equatable, Sendable {
    public let path: String
    public let contents: String
    public let executable: Bool

    public init(path: String, contents: String, executable: Bool = false) {
        self.path = path
        self.contents = contents
        self.executable = executable
    }
}

public struct StrataPackagePlan: Equatable, Sendable {
    public let targetOS: StrataTargetOS
    public let arch: StrataArch
    public let format: StrataPackageFormat
    public let outputArtifactPath: String
    public let generatedFiles: [StrataPackageFileWrite]
    public let commands: [StrataPlannedCommand]

    public init(
        targetOS: StrataTargetOS,
        arch: StrataArch,
        format: StrataPackageFormat,
        outputArtifactPath: String,
        generatedFiles: [StrataPackageFileWrite],
        commands: [StrataPlannedCommand]
    ) {
        self.targetOS = targetOS
        self.arch = arch
        self.format = format
        self.outputArtifactPath = outputArtifactPath
        self.generatedFiles = generatedFiles
        self.commands = commands
    }
}

public enum StrataPackageError: Error, Equatable, CustomStringConvertible {
    case unsupportedFormat(os: StrataTargetOS, format: StrataPackageFormat)
    case appleTargetRequiresMacOSHost(os: StrataTargetOS, host: StrataHostPlatform)
    case unsupportedCombination(os: StrataTargetOS, arch: StrataArch)
    case missingAndroidProjectDir
    case missingRequiredTool(String)
    case commandFailed(description: String, exitCode: Int32, stderr: String)

    public var description: String {
        switch self {
        case .unsupportedFormat(let os, let format):
            return "Package format '\(format.rawValue)' is not supported for target '\(os.rawValue)'"
        case .appleTargetRequiresMacOSHost(let os, let host):
            return "Packaging '\(os.rawValue)' requires a macOS host with Xcode (current host: \(host.os.rawValue)/\(host.arch.rawValue))"
        case .unsupportedCombination(let os, let arch):
            return "Architecture '\(arch.rawValue)' is not supported for target '\(os.rawValue)'"
        case .missingAndroidProjectDir:
            return "Android packaging requires --project <path-to-gradle-android-project>"
        case .missingRequiredTool(let msg):
            return msg
        case .commandFailed(let desc, let exitCode, let stderr):
            return "\(desc) failed (exit \(exitCode)): \(stderr)"
        }
    }
}

// MARK: - Package Planner (macOS Universal, iOS/Simulator, Android Multi-ABI, Linux deb/AppImage)

public enum StrataPackagePlanner {
    public static func plan(
        options: StrataPackageOptions,
        host: StrataHostPlatform = .current
    ) throws -> StrataPackagePlan {
        let specs = StrataTargetSpec.resolve(os: options.targetOS, arch: options.arch)
        guard !specs.isEmpty else {
            throw StrataPackageError.unsupportedCombination(os: options.targetOS, arch: options.arch)
        }
        if options.targetOS.isApple && host.os != .macos {
            throw StrataPackageError.appleTargetRequiresMacOSHost(os: options.targetOS, host: host)
        }

        switch options.targetOS {
        case .macos:
            return try planMacOS(options: options, specs: specs)
        case .ios, .iosSimulator:
            return try planIOS(options: options, specs: specs)
        case .android:
            return try planAndroid(options: options, specs: specs)
        case .linux:
            return try planLinux(options: options, specs: specs, host: host)
        case .windows:
            return try planWindows(options: options, specs: specs, host: host)
        }
    }

    // MARK: - macOS (.app / .dmg, arm64 / x86_64 / universal via lipo)

    private static func planMacOS(
        options: StrataPackageOptions,
        specs: [StrataTargetSpec]
    ) throws -> StrataPackagePlan {
        guard options.format == .app || options.format == .dmg else {
            throw StrataPackageError.unsupportedFormat(os: .macos, format: options.format)
        }

        let appBundle = "\(options.outputDir)/\(options.appName).app"
        let contentsDir = "\(appBundle)/Contents"
        let macOSDir = "\(contentsDir)/MacOS"
        let finalBinary = "\(macOSDir)/\(options.appName)"
        let scratchRoot = "\(options.outputDir)/.strata-scratch/macos"
        let plistPath = "\(contentsDir)/Info.plist"

        let infoPlist = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
        <dict>
            <key>CFBundleDevelopmentRegion</key>
            <string>en</string>
            <key>CFBundleExecutable</key>
            <string>\(options.appName)</string>
            <key>CFBundleIdentifier</key>
            <string>\(options.bundleID)</string>
            <key>CFBundleInfoDictionaryVersion</key>
            <string>6.0</string>
            <key>CFBundleName</key>
            <string>\(options.appName)</string>
            <key>CFBundlePackageType</key>
            <string>APPL</string>
            <key>CFBundleShortVersionString</key>
            <string>\(options.version)</string>
            <key>CFBundleVersion</key>
            <string>1</string>
            <key>LSMinimumSystemVersion</key>
            <string>14.0</string>
            <key>NSHighResolutionCapable</key>
            <true/>
        </dict>
        </plist>
        """

        var commands: [StrataPlannedCommand] = []
        var sliceBinaries: [String] = []

        for spec in specs {
            let sliceScratch = "\(scratchRoot)/\(spec.arch.rawValue)"
            let buildArgs = [
                "build",
                "--disable-sandbox",
                "--package-path", options.packagePath,
                "--scratch-path", sliceScratch,
                "-c", options.configuration,
                "--arch", spec.arch.rawValue,
                "--product", options.product,
            ]
            commands.append(StrataPlannedCommand(
                executable: "swift",
                arguments: buildArgs,
                description: "Build macOS \(spec.arch.rawValue) binary for \(options.product)"
            ))
            sliceBinaries.append("\(sliceScratch)/\(spec.arch.rawValue)-apple-macosx/\(options.configuration)/\(options.product)")
        }

        commands.append(StrataPlannedCommand(
            executable: "mkdir",
            arguments: ["-p", macOSDir],
            description: "Create macOS .app bundle directory structure"
        ))

        if sliceBinaries.count > 1 {
            commands.append(StrataPlannedCommand(
                executable: "lipo",
                arguments: ["-create"] + sliceBinaries + ["-output", finalBinary],
                description: "Combine arm64 and x86_64 slices into universal Mach-O binary"
            ))
        } else if let only = sliceBinaries.first {
            commands.append(StrataPlannedCommand(
                executable: "cp",
                arguments: ["-f", only, finalBinary],
                description: "Copy macOS binary into .app bundle"
            ))
        }

        let identity = options.signingIdentity ?? "-"
        commands.append(StrataPlannedCommand(
            executable: "codesign",
            arguments: ["--force", "--deep", "--sign", identity, appBundle],
            description: "Sign macOS .app bundle (\(identity == "-" ? "ad-hoc" : identity))"
        ))

        let artifactPath: String
        if options.format == .dmg {
            let dmgPath = "\(options.outputDir)/\(options.appName)-\(options.arch.rawValue).dmg"
            commands.append(StrataPlannedCommand(
                executable: "hdiutil",
                arguments: ["create", "-volname", options.appName, "-srcfolder", appBundle, "-ov", "-format", "UDZO", dmgPath],
                description: "Create compressed macOS .dmg disk image"
            ))
            artifactPath = dmgPath
        } else {
            artifactPath = appBundle
        }

        return StrataPackagePlan(
            targetOS: .macos,
            arch: options.arch,
            format: options.format,
            outputArtifactPath: artifactPath,
            generatedFiles: [StrataPackageFileWrite(path: plistPath, contents: infoPlist)],
            commands: commands
        )
    }

    // MARK: - iOS Device & iOS Simulator (arm64 / x86_64 / universal via xcodebuild)

    private static func planIOS(
        options: StrataPackageOptions,
        specs: [StrataTargetSpec]
    ) throws -> StrataPackagePlan {
        guard options.format == .app || options.format == .ipa else {
            throw StrataPackageError.unsupportedFormat(os: options.targetOS, format: options.format)
        }

        let isSim = options.targetOS == .iosSimulator
        let destination = isSim ? "generic/platform=iOS Simulator" : "generic/platform=iOS"
        let archList = specs.map(\.arch.rawValue).joined(separator: " ")
        let xcodeConfig = options.configuration.lowercased() == "release" ? "Release" : "Debug"
        let derivedData = "\(options.outputDir)/.strata-scratch/\(options.targetOS.rawValue)"

        var args = [
            "build",
            "-scheme", options.product,
            "-configuration", xcodeConfig,
            "-destination", destination,
            "-derivedDataPath", derivedData,
            "ARCHS=\(archList)",
        ]
        if specs.count > 1 {
            args.append("ONLY_ACTIVE_ARCH=NO")
        }
        if options.signingIdentity == nil {
            args.append("CODE_SIGNING_ALLOWED=NO")
        }

        let sdkSubdir = isSim ? "\(xcodeConfig)-iphonesimulator" : "\(xcodeConfig)-iphoneos"
        let artifactPath = "\(derivedData)/Build/Products/\(sdkSubdir)"

        return StrataPackagePlan(
            targetOS: options.targetOS,
            arch: options.arch,
            format: options.format,
            outputArtifactPath: artifactPath,
            generatedFiles: [],
            commands: [
                StrataPlannedCommand(
                    executable: "xcodebuild",
                    arguments: args,
                    description: "Build \(options.product) for \(options.targetOS.rawValue) (\(archList))"
                )
            ]
        )
    }

    // MARK: - Android Multi-ABI (arm64-v8a / x86_64 / universal APK & AAB)

    private static func planAndroid(
        options: StrataPackageOptions,
        specs: [StrataTargetSpec]
    ) throws -> StrataPackagePlan {
        guard options.format == .apk || options.format == .aab else {
            throw StrataPackageError.unsupportedFormat(os: .android, format: options.format)
        }
        guard let projectDir = options.projectDir, !projectDir.isEmpty else {
            throw StrataPackageError.missingAndroidProjectDir
        }

        var commands: [StrataPlannedCommand] = []
        let swiftExec: String
        let swiftPrefixArgs: [String]
        if let tc = options.swiftToolchain, !tc.isEmpty {
            swiftExec = "swiftly"
            swiftPrefixArgs = ["run", "+\(tc)", "swift"]
        } else {
            swiftExec = "swift"
            swiftPrefixArgs = []
        }

        for spec in specs {
            let sdkID = spec.swiftSDKID ?? spec.swiftTriple
            let scratch = "\(options.outputDir)/.strata-scratch/android-\(spec.abiName)"
            let args = swiftPrefixArgs + [
                "build",
                "--package-path", options.packagePath,
                "--scratch-path", scratch,
                "-c", options.configuration,
                "--swift-sdk", sdkID,
                "-Xlinker", "-z",
                "-Xlinker", "max-page-size=16384",
                "--product", options.product,
            ]
            commands.append(StrataPlannedCommand(
                executable: swiftExec,
                arguments: args,
                environment: ["STRATA_SWIFTUI_SHIM": "1"],
                description: "Cross-compile \(options.product) for Android \(spec.abiName) (\(sdkID))"
            ))
        }

        let isRelease = options.configuration.lowercased() == "release"
        let gradleTask: String
        let artifactRelPath: String
        switch (options.format, isRelease) {
        case (.aab, true):
            gradleTask = "bundleRelease"
            artifactRelPath = "app/build/outputs/bundle/release/app-release.aab"
        case (.aab, false):
            gradleTask = "bundleDebug"
            artifactRelPath = "app/build/outputs/bundle/debug/app-debug.aab"
        case (_, true):
            gradleTask = "assembleRelease"
            artifactRelPath = "app/build/outputs/apk/release/app-release-unsigned.apk"
        case (_, false):
            gradleTask = "assembleDebug"
            artifactRelPath = "app/build/outputs/apk/debug/app-debug.apk"
        }

        let abiList = specs.map(\.abiName).joined(separator: ",")
        commands.append(StrataPlannedCommand(
            executable: "gradle",
            arguments: ["--no-daemon", "--console=plain", "-p", projectDir, "-PstrataAbis=\(abiList)", gradleTask],
            description: "Assemble Android \(options.format.rawValue.uppercased()) via Gradle (\(gradleTask))"
        ))

        let outFile = "\(options.outputDir)/\(options.appName)-\(options.arch.rawValue).\(options.format.rawValue)"
        commands.append(StrataPlannedCommand(
            executable: "cp",
            arguments: ["-f", "\(projectDir)/\(artifactRelPath)", outFile],
            description: "Copy assembled Android \(options.format.rawValue.uppercased()) to \(outFile)"
        ))

        return StrataPackagePlan(
            targetOS: .android,
            arch: options.arch,
            format: options.format,
            outputArtifactPath: outFile,
            generatedFiles: [],
            commands: commands
        )
    }

    // MARK: - Linux (.deb / AppImage, x86_64 & arm64)

    private static func planLinux(
        options: StrataPackageOptions,
        specs: [StrataTargetSpec],
        host: StrataHostPlatform
    ) throws -> StrataPackagePlan {
        guard options.format == .deb || options.format == .appimage else {
            throw StrataPackageError.unsupportedFormat(os: .linux, format: options.format)
        }
        guard let spec = specs.first else {
            throw StrataPackageError.unsupportedCombination(os: .linux, arch: options.arch)
        }

        let debArch = spec.arch == .arm64 ? "arm64" : "amd64"
        let pkgName = options.appName.lowercased().replacingOccurrences(of: " ", with: "-")
        let scratch = "\(options.outputDir)/.strata-scratch/linux-\(spec.arch.rawValue)"
        var commands: [StrataPlannedCommand] = []
        var generatedFiles: [StrataPackageFileWrite] = []

        if let image = options.containerImage, !image.isEmpty {
            let platform = spec.arch == .arm64 ? "linux/arm64" : "linux/amd64"
            commands.append(StrataPlannedCommand(
                executable: "docker",
                arguments: [
                    "run", "--rm", "--platform", platform,
                    "-v", "\(options.packagePath):/workspace",
                    "-w", "/workspace",
                    image,
                    "swift", "build", "-c", options.configuration, "--product", options.product,
                ],
                description: "Build Linux \(spec.arch.rawValue) binary inside container '\(image)'"
            ))
        } else if spec.isNative(on: host) {
            commands.append(StrataPlannedCommand(
                executable: "swift",
                arguments: [
                    "build",
                    "--package-path", options.packagePath,
                    "--scratch-path", scratch,
                    "-c", options.configuration,
                    "--product", options.product,
                ],
                description: "Build native Linux \(spec.arch.rawValue) binary for \(options.product)"
            ))
        } else {
            let sdkID = spec.swiftSDKID ?? spec.swiftTriple
            commands.append(StrataPlannedCommand(
                executable: "swift",
                arguments: [
                    "build",
                    "--package-path", options.packagePath,
                    "--scratch-path", scratch,
                    "-c", options.configuration,
                    "--swift-sdk", sdkID,
                    "--product", options.product,
                ],
                environment: ["STRATA_SWIFTUI_SHIM": "1"],
                description: "Cross-compile Linux \(spec.arch.rawValue) binary using Swift SDK '\(sdkID)'"
            ))
        }

        let desktopEntry = """
        [Desktop Entry]
        Type=Application
        Name=\(options.appName)
        Exec=\(pkgName)
        Categories=Utility;
        Terminal=false
        """

        let artifactPath: String
        if options.format == .deb {
            let stageDir = "\(options.outputDir)/\(pkgName)_\(options.version)_\(debArch)"
            let controlContent = """
            Package: \(pkgName)
            Version: \(options.version)
            Section: utils
            Priority: optional
            Architecture: \(debArch)
            Depends: libgtk-4-1, libadwaita-1-0
            Maintainer: StrataUI Packager
            Description: \(options.appName) built with StrataUI (GTK4 + libadwaita)
            """
            generatedFiles.append(StrataPackageFileWrite(path: "\(stageDir)/DEBIAN/control", contents: controlContent + "\n"))
            generatedFiles.append(StrataPackageFileWrite(path: "\(stageDir)/usr/share/applications/\(pkgName).desktop", contents: desktopEntry + "\n"))
            artifactPath = "\(options.outputDir)/\(pkgName)_\(options.version)_\(debArch).deb"

            commands.append(StrataPlannedCommand(
                executable: "dpkg-deb",
                arguments: ["--build", stageDir, artifactPath],
                description: "Assemble Debian package \(artifactPath)"
            ))
        } else {
            let appDir = "\(options.outputDir)/\(options.appName).AppDir"
            let appRun = """
            #!/bin/sh
            HERE="$(dirname "$(readlink -f "$0")")"
            exec "$HERE/usr/bin/\(pkgName)" "$@"
            """
            generatedFiles.append(StrataPackageFileWrite(path: "\(appDir)/AppRun", contents: appRun + "\n", executable: true))
            generatedFiles.append(StrataPackageFileWrite(path: "\(appDir)/\(pkgName).desktop", contents: desktopEntry + "\n"))
            artifactPath = "\(options.outputDir)/\(options.appName)-\(spec.arch.rawValue).AppImage"

            commands.append(StrataPlannedCommand(
                executable: "appimagetool",
                arguments: [appDir, artifactPath],
                description: "Assemble Linux AppImage \(artifactPath)"
            ))
        }

        return StrataPackagePlan(
            targetOS: .linux,
            arch: options.arch,
            format: options.format,
            outputArtifactPath: artifactPath,
            generatedFiles: generatedFiles,
            commands: commands
        )
    }

    // MARK: - Windows (.nsis / .zip, x86_64 & arm64 via prebuilt StrataWinUI.Host + makensis)

    private static func planWindows(
        options: StrataPackageOptions,
        specs: [StrataTargetSpec],
        host: StrataHostPlatform
    ) throws -> StrataPackagePlan {
        guard options.format == .nsis || options.format == .zip else {
            throw StrataPackageError.unsupportedFormat(os: .windows, format: options.format)
        }
        guard let spec = specs.first else {
            throw StrataPackageError.unsupportedCombination(os: .windows, arch: options.arch)
        }

        let rid = StrataWindowsRuntimePack.runtimeIdentifier(for: spec.arch)
        let scratch = "\(options.outputDir)/.strata-scratch/windows-\(rid)"
        let stageDir = "\(options.outputDir)/.strata-stage/windows-\(rid)/\(options.appName)"
        let dllName = "\(options.product).dll"

        var commands: [StrataPlannedCommand] = []
        var generatedFiles: [StrataPackageFileWrite] = []

        // 1. Build or cross-compile Swift app DLL unless caller supplied --swift-dll
        if let prebuilt = options.prebuiltSwiftDLL, !prebuilt.isEmpty {
            commands.append(StrataPlannedCommand(
                executable: "mkdir",
                arguments: ["-p", stageDir],
                description: "Create Windows staging directory for \(rid)"
            ))
            commands.append(StrataPlannedCommand(
                executable: "cp",
                arguments: ["-f", prebuilt, "\(stageDir)/\(dllName)"],
                description: "Stage prebuilt Swift app DLL (\(dllName))"
            ))
        } else if spec.isNative(on: host) {
            commands.append(StrataPlannedCommand(
                executable: "swift",
                arguments: [
                    "build",
                    "--package-path", options.packagePath,
                    "--scratch-path", scratch,
                    "-c", options.configuration,
                    "--product", options.product,
                ],
                description: "Build native Windows \(rid) DLL for \(options.product)"
            ))
        } else {
            let sdkID = spec.swiftSDKID ?? "strata-windows-swift-sdk"
            let swiftExec = (options.swiftToolchain?.isEmpty == false) ? "swiftly" : "swift"
            let prefix = (options.swiftToolchain?.isEmpty == false) ? ["run", "+\(options.swiftToolchain!)", "swift"] : []
            commands.append(StrataPlannedCommand(
                executable: swiftExec,
                arguments: prefix + [
                    "build",
                    "--package-path", options.packagePath,
                    "--scratch-path", scratch,
                    "-c", options.configuration,
                    "--swift-sdk", sdkID,
                    "--product", options.product,
                ],
                environment: ["STRATA_SWIFTUI_SHIM": "1"],
                description: "Cross-compile \(options.product) for Windows \(rid) using Swift SDK '\(sdkID)'"
            ))
        }

        // 2. Stage prebuilt StrataWinUI.Host runtime pack (local dir, local .zip, or downloaded release zip)
        commands.append(StrataPlannedCommand(
            executable: "mkdir",
            arguments: ["-p", stageDir],
            description: "Ensure Windows staging directory exists"
        ))
        if let hostPack = options.windowsHostPack, !hostPack.isEmpty {
            if hostPack.lowercased().hasSuffix(".zip") {
                commands.append(StrataPlannedCommand(
                    executable: "unzip",
                    arguments: ["-o", "-q", hostPack, "-d", stageDir],
                    description: "Extract local StrataWinUI.Host runtime pack (\(hostPack))"
                ))
            } else {
                commands.append(StrataPlannedCommand(
                    executable: "cp",
                    arguments: ["-rf", "\(hostPack)/.", stageDir],
                    description: "Copy local StrataWinUI.Host runtime pack (\(hostPack))"
                ))
            }
        } else {
            let packZip = "\(options.outputDir)/.strata-scratch/\(StrataWindowsRuntimePack.archiveFileName(for: spec.arch))"
            let packURL = StrataWindowsRuntimePack.defaultDownloadURL(for: spec.arch)
            commands.append(StrataPlannedCommand(
                executable: "curl",
                arguments: ["-fSL", "-o", packZip, packURL],
                description: "Download prebuilt StrataWinUI.Host runtime pack (\(rid))"
            ))
            commands.append(StrataPlannedCommand(
                executable: "unzip",
                arguments: ["-o", "-q", packZip, "-d", stageDir],
                description: "Extract StrataWinUI.Host runtime pack into staging directory"
            ))
        }

        // 3. Emit strata-app.json launcher manifest
        let manifestJSON = StrataWindowsRuntimePack.appManifestJSON(
            appName: options.appName,
            dllName: dllName,
            entrySymbol: options.windowsEntrySymbol
        )
        generatedFiles.append(StrataPackageFileWrite(
            path: "\(stageDir)/strata-app.json",
            contents: manifestJSON + "\n"
        ))

        let artifactPath: String
        if options.format == .zip {
            let zipOut = "\(options.outputDir)/\(options.appName)-\(rid).zip"
            commands.append(StrataPlannedCommand(
                executable: "zip",
                arguments: ["-r", "-q", zipOut, stageDir],
                description: "Create portable Windows ZIP archive (\(zipOut))"
            ))
            artifactPath = zipOut
        } else {
            let unsignedInstaller = options.windowsSignCertPath != nil
                ? "\(options.outputDir)/\(options.appName)-\(rid)-Setup-unsigned.exe"
                : "\(options.outputDir)/\(options.appName)-\(rid)-Setup.exe"
            let finalInstaller = "\(options.outputDir)/\(options.appName)-\(rid)-Setup.exe"
            let nsiPath = "\(options.outputDir)/\(options.appName)-\(rid).nsi"

            let nsisScript = StrataNSISGenerator.generateScript(StrataNSISConfig(
                appName: options.appName,
                version: options.version,
                publisher: options.windowsPublisher,
                arch: spec.arch,
                stageDirectory: stageDir,
                outputInstallerPath: unsignedInstaller,
                iconPath: options.windowsIconPath
            ))
            generatedFiles.append(StrataPackageFileWrite(path: nsiPath, contents: nsisScript + "\n"))

            commands.append(StrataPlannedCommand(
                executable: "makensis",
                arguments: ["-V2", nsiPath],
                description: "Compile Windows NSIS installer via makensis (\(unsignedInstaller))"
            ))

            if let certPath = options.windowsSignCertPath, !certPath.isEmpty {
                if host.os == .windows {
                    var signArgs = ["sign", "/f", certPath]
                    if let pw = options.windowsSignPassword, !pw.isEmpty {
                        signArgs.append(contentsOf: ["/p", pw])
                    }
                    signArgs.append(contentsOf: ["/tr", options.windowsTimestampURL, "/td", "sha256", "/fd", "sha256", unsignedInstaller])
                    commands.append(StrataPlannedCommand(
                        executable: "signtool",
                        arguments: signArgs,
                        description: "Authenticode-sign installer via signtool"
                    ))
                    commands.append(StrataPlannedCommand(
                        executable: "mv",
                        arguments: ["-f", unsignedInstaller, finalInstaller],
                        description: "Finalize signed Windows installer (\(finalInstaller))"
                    ))
                } else {
                    var signArgs = ["sign", "-pkcs12", certPath]
                    if let pw = options.windowsSignPassword, !pw.isEmpty {
                        signArgs.append(contentsOf: ["-pass", pw])
                    }
                    signArgs.append(contentsOf: [
                        "-n", options.appName,
                        "-t", options.windowsTimestampURL,
                        "-h", "sha256",
                        "-in", unsignedInstaller,
                        "-out", finalInstaller,
                    ])
                    commands.append(StrataPlannedCommand(
                        executable: "osslsigncode",
                        arguments: signArgs,
                        description: "Authenticode-sign Windows installer via osslsigncode (\(finalInstaller))"
                    ))
                }
            }
            artifactPath = finalInstaller
        }

        return StrataPackagePlan(
            targetOS: .windows,
            arch: spec.arch,
            format: options.format,
            outputArtifactPath: artifactPath,
            generatedFiles: generatedFiles,
            commands: commands
        )
    }
}

// MARK: - Live Package Executor

public enum StrataPackager {
    /// Executes a `StrataPackagePlan` on disk, including automatic Android `.so` runtime staging
    /// for every built ABI (`arm64-v8a` and/or `x86_64`) before Gradle assembles the APK/AAB.
    public static func execute(
        plan: StrataPackagePlan,
        options: StrataPackageOptions,
        runner: any StrataCommandRunner = FoundationCommandRunner(),
        log: (String) -> Void = { _ in }
    ) throws {
        let fm = FileManager.default
        try fm.createDirectory(atPath: options.outputDir, withIntermediateDirectories: true)

        for file in plan.generatedFiles {
            let url = URL(fileURLWithPath: file.path)
            try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try file.contents.write(to: url, atomically: true, encoding: .utf8)
            if file.executable {
                #if !os(Windows)
                try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: file.path)
                #endif
            }
            log("  wrote \(file.path)")
        }

        let specs = StrataTargetSpec.resolve(os: options.targetOS, arch: options.arch)
        var androidBuiltCount = 0

        for rawCmd in plan.commands {
            // Right before Gradle runs for Android, stage every compiled ABI's lib<Product>.so
            // + Swift runtime .so + NDK libc++_shared.so into <project>/app/src/main/jniLibs/<abi>/.
            if options.targetOS == .android && rawCmd.executable == "gradle" {
                try stageAndroidLibraries(options: options, specs: specs, runner: runner, log: log)
            }
            if options.targetOS == .windows && (rawCmd.executable == "makensis" || rawCmd.executable == "zip") && options.prebuiltSwiftDLL == nil {
                try stageWindowsSwiftDLLs(options: options, specs: specs, log: log)
            }

            // On Swift 6.4 SwiftBuild, executables can land under out/Products/<Config> instead of
            // <triple>/<config>, so resolve missing macOS slice binary paths dynamically before lipo/cp.
            var cmd = rawCmd
            if options.targetOS == .macos && (rawCmd.executable == "lipo" || rawCmd.executable == "cp") {
                let scratchRoot = "\(options.outputDir)/.strata-scratch/macos"
                let resolvedArgs = rawCmd.arguments.map { arg -> String in
                    guard arg.hasPrefix(scratchRoot), !fm.fileExists(atPath: arg) else { return arg }
                    let parts = arg.dropFirst(scratchRoot.count + 1).split(separator: "/", maxSplits: 1)
                    if let archDir = parts.first,
                       let found = findExecutable(named: options.product, under: "\(scratchRoot)/\(archDir)") {
                        return found
                    }
                    return arg
                }
                cmd = StrataPlannedCommand(
                    executable: rawCmd.executable,
                    arguments: resolvedArgs,
                    environment: rawCmd.environment,
                    description: rawCmd.description
                )
            }

            log("==> \(cmd.description)")
            let result = runner.run(executable: cmd.executable, arguments: cmd.arguments, environment: cmd.environment)
            if !result.stdout.isEmpty {
                log(result.stdout.trimmingCharacters(in: .whitespacesAndNewlines))
            }
            if !result.succeeded {
                throw StrataPackageError.commandFailed(
                    description: cmd.description,
                    exitCode: result.exitCode,
                    stderr: result.stderr.trimmingCharacters(in: .whitespacesAndNewlines)
                )
            }
            if options.targetOS == .android && (cmd.executable == "swift" || cmd.executable == "swiftly") {
                androidBuiltCount += 1
            }
        }
        _ = androidBuiltCount
    }

    static func stageAndroidLibraries(
        options: StrataPackageOptions,
        specs: [StrataTargetSpec],
        runner: any StrataCommandRunner,
        log: (String) -> Void
    ) throws {
        guard let projectDir = options.projectDir else {
            throw StrataPackageError.missingAndroidProjectDir
        }
        guard let ndkHome = runner.environmentValue(for: "ANDROID_NDK_HOME")
            ?? runner.environmentValue(for: "ANDROID_NDK_LATEST_HOME"),
            runner.fileExists(atPath: ndkHome) else {
            throw StrataPackageError.missingRequiredTool("ANDROID_NDK_HOME must point to an installed Android NDK (r27+).")
        }

        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser.path
        let sdkSearchRoots = [
            "\(home)/Library/org.swift.swiftpm/swift-sdks",
            "\(home)/.swiftpm/swift-sdks",
        ]

        for spec in specs {
            let abi = spec.abiName
            let swiftLibDirName = spec.arch == .arm64 ? "swift-aarch64" : "swift-x86_64"
            let ndkTripleDir = spec.arch == .arm64 ? "aarch64-linux-android" : "x86_64-linux-android"
            let scratch = "\(options.outputDir)/.strata-scratch/android-\(abi)"
            let libName = "lib\(options.product).so"

            guard let builtSo = findFile(named: libName, under: scratch) else {
                throw StrataPackageError.missingRequiredTool("Compiled \(libName) not found under \(scratch)")
            }

            var swiftRuntimeDir: String?
            for root in sdkSearchRoots where fm.fileExists(atPath: root) {
                if let found = findDirectory(endingWith: "swift-android/swift-resources/usr/lib/\(swiftLibDirName)/android", under: root) {
                    swiftRuntimeDir = found
                    break
                }
            }
            guard let runtimeDir = swiftRuntimeDir else {
                throw StrataPackageError.missingRequiredTool("Swift Android runtime directory (\(swiftLibDirName)/android) not found under SwiftPM swift-sdks.")
            }

            let jniOut = "\(projectDir)/app/src/main/jniLibs/\(abi)"
            try fm.createDirectory(atPath: jniOut, withIntermediateDirectories: true)

            if let existing = try? fm.contentsOfDirectory(atPath: jniOut) {
                for entry in existing where entry.hasSuffix(".so") {
                    try? fm.removeItem(atPath: "\(jniOut)/\(entry)")
                }
            }

            try copyReplacing(from: builtSo, to: "\(jniOut)/\(libName)")
            var stagedCount = 1

            if let runtimeFiles = try? fm.contentsOfDirectory(atPath: runtimeDir) {
                for name in runtimeFiles where name.hasSuffix(".so") {
                    if name.hasPrefix("libTesting") || name.hasPrefix("libXCTest") || name.hasPrefix("lib_Testing") {
                        continue
                    }
                    try copyReplacing(from: "\(runtimeDir)/\(name)", to: "\(jniOut)/\(name)")
                    stagedCount += 1
                }
            }

            if let libcxx = findFile(endingWith: "sysroot/usr/lib/\(ndkTripleDir)/libc++_shared.so", under: "\(ndkHome)/toolchains/llvm/prebuilt") {
                try copyReplacing(from: libcxx, to: "\(jniOut)/libc++_shared.so")
                stagedCount += 1
            }

            log("==> Staged \(stagedCount) Android \(abi) shared libraries into \(jniOut)")
        }
    }

    static func stageWindowsSwiftDLLs(
        options: StrataPackageOptions,
        specs: [StrataTargetSpec],
        log: (String) -> Void
    ) throws {
        guard let spec = specs.first else { return }
        let rid = StrataWindowsRuntimePack.runtimeIdentifier(for: spec.arch)
        let scratch = "\(options.outputDir)/.strata-scratch/windows-\(rid)"
        let stageDir = "\(options.outputDir)/.strata-stage/windows-\(rid)/\(options.appName)"
        let dllName = "\(options.product).dll"

        let fm = FileManager.default
        try fm.createDirectory(atPath: stageDir, withIntermediateDirectories: true)

        if let builtDLL = findFile(named: dllName, under: scratch) {
            try copyReplacing(from: builtDLL, to: "\(stageDir)/\(dllName)")
            log("==> Staged \(dllName) into \(stageDir)")
        }
    }

    private static func copyReplacing(from src: String, to dst: String) throws {
        let fm = FileManager.default
        if fm.fileExists(atPath: dst) {
            try fm.removeItem(atPath: dst)
        }
        try fm.copyItem(atPath: src, toPath: dst)
    }

    private static func findFile(named filename: String, under root: String) -> String? {
        guard let enumerator = FileManager.default.enumerator(atPath: root) else { return nil }
        for case let relative as String in enumerator {
            if URL(fileURLWithPath: relative).lastPathComponent == filename {
                return "\(root)/\(relative)"
            }
        }
        return nil
    }

    private static func findExecutable(named filename: String, under root: String) -> String? {
        let fm = FileManager.default
        guard let enumerator = fm.enumerator(atPath: root) else { return nil }
        for case let relative as String in enumerator {
            if URL(fileURLWithPath: relative).lastPathComponent == filename {
                let full = "\(root)/\(relative)"
                var isDir: ObjCBool = false
                if fm.fileExists(atPath: full, isDirectory: &isDir), !isDir.boolValue, fm.isExecutableFile(atPath: full) {
                    return full
                }
            }
        }
        return nil
    }

    private static func findFile(endingWith suffix: String, under root: String) -> String? {
        guard let enumerator = FileManager.default.enumerator(atPath: root) else { return nil }
        for case let relative as String in enumerator {
            if relative.hasSuffix(suffix) {
                return "\(root)/\(relative)"
            }
        }
        return nil
    }

    private static func findDirectory(endingWith suffix: String, under root: String) -> String? {
        guard let enumerator = FileManager.default.enumerator(atPath: root) else { return nil }
        for case let relative as String in enumerator {
            if relative.hasSuffix(suffix) {
                return "\(root)/\(relative)"
            }
        }
        return nil
    }
}
