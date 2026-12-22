import Foundation

// MARK: - Packaging Options & Formats

public enum TepPackageFormat: String, CaseIterable, Equatable, Hashable, Sendable, Codable {
    case app
    case dmg
    case ipa
    case apk
    case aab
    case deb
    case appimage
    case flatpak
    case nsis
    case zip

    public static func parse(_ raw: String) -> TepPackageFormat? {
        TepPackageFormat(rawValue: raw.lowercased())
    }

    public static func defaultFormat(for os: TepTargetOS) -> TepPackageFormat {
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

/// How a release build for Android is signed. The passwords come from `TEPUI_KEYSTORE_PASSWORD` and
/// `TEPUI_KEY_PASSWORD`, so that they are in no command line.
public enum TepAndroidSigning: Equatable, Sendable {
    /// With the key every Android SDK has, which devices accept but stores do not.
    case debug
    case keystore(path: String, alias: String)

    var gradleArguments: [String] {
        switch self {
        case .debug: ["-Ptepui.debugSigned=true"]
        case .keystore(let path, let alias):
            ["-Ptepui.keystore=\(URL(fileURLWithPath: path).standardizedFileURL.path)", "-Ptepui.keyAlias=\(alias)"]
        }
    }
}

public struct TepPackageOptions: Equatable, Sendable {
    public var targetOS: TepTargetOS
    public var arch: TepArch
    public var format: TepPackageFormat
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
    public var androidSigning: TepAndroidSigning?
    public var dryRun: Bool

    public init(
        targetOS: TepTargetOS,
        arch: TepArch? = nil,
        format: TepPackageFormat? = nil,
        configuration: String = "release",
        product: String = "TepApp",
        appName: String = "TepApp",
        bundleID: String = "dev.tepui.app",
        version: String = "0.2.0",
        outputDir: String = "dist",
        projectDir: String? = nil,
        packagePath: String = ".",
        swiftToolchain: String? = nil,
        signingIdentity: String? = nil,
        containerImage: String? = nil,
        windowsHostPack: String? = nil,
        windowsEntrySymbol: String = TepWindowsRuntimePack.defaultEntrySymbol,
        windowsPublisher: String = "TepUI",
        windowsIconPath: String? = nil,
        windowsSignCertPath: String? = nil,
        windowsSignPassword: String? = nil,
        windowsTimestampURL: String = "http://timestamp.digicert.com",
        prebuiltSwiftDLL: String? = nil,
        androidSigning: TepAndroidSigning? = nil,
        dryRun: Bool = false
    ) {
        self.targetOS = targetOS
        self.arch = arch ?? targetOS.defaultArch
        self.format = format ?? TepPackageFormat.defaultFormat(for: targetOS)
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
        self.androidSigning = androidSigning
        self.dryRun = dryRun
    }
}

public struct TepPackageFileWrite: Equatable, Sendable {
    public let path: String
    public let contents: String
    public let executable: Bool

    public init(path: String, contents: String, executable: Bool = false) {
        self.path = path
        self.contents = contents
        self.executable = executable
    }
}

public struct TepPackagePlan: Equatable, Sendable {
    public let targetOS: TepTargetOS
    public let arch: TepArch
    public let format: TepPackageFormat
    public let outputArtifactPath: String
    public let generatedFiles: [TepPackageFileWrite]
    public let commands: [TepPlannedCommand]

    public init(
        targetOS: TepTargetOS,
        arch: TepArch,
        format: TepPackageFormat,
        outputArtifactPath: String,
        generatedFiles: [TepPackageFileWrite],
        commands: [TepPlannedCommand]
    ) {
        self.targetOS = targetOS
        self.arch = arch
        self.format = format
        self.outputArtifactPath = outputArtifactPath
        self.generatedFiles = generatedFiles
        self.commands = commands
    }
}

public enum TepPackageError: Error, Equatable, CustomStringConvertible {
    case unsupportedFormat(os: TepTargetOS, format: TepPackageFormat)
    case appleTargetRequiresMacOSHost(os: TepTargetOS, host: TepHostPlatform)
    case unsupportedCombination(os: TepTargetOS, arch: TepArch)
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
            return "There is no Android project here. `tepui init` makes one in the app's Android folder; use --project <folder> for one elsewhere."
        case .missingRequiredTool(let msg):
            return msg
        case .commandFailed(let desc, let exitCode, let stderr):
            return "\(desc) failed (exit \(exitCode)): \(stderr)"
        }
    }
}

// MARK: - Package Planner (macOS Universal, iOS/Simulator, Android Multi-ABI, Linux deb/AppImage)

public enum TepPackagePlanner {
    public static func plan(
        options: TepPackageOptions,
        host: TepHostPlatform = .current
    ) throws -> TepPackagePlan {
        let specs = TepTargetSpec.resolve(os: options.targetOS, arch: options.arch)
        guard !specs.isEmpty else {
            throw TepPackageError.unsupportedCombination(os: options.targetOS, arch: options.arch)
        }
        if options.targetOS.isApple && host.os != .macos {
            throw TepPackageError.appleTargetRequiresMacOSHost(os: options.targetOS, host: host)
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
        options: TepPackageOptions,
        specs: [TepTargetSpec]
    ) throws -> TepPackagePlan {
        guard options.format == .app || options.format == .dmg else {
            throw TepPackageError.unsupportedFormat(os: .macos, format: options.format)
        }

        let appBundle = "\(options.outputDir)/\(options.appName).app"
        let contentsDir = "\(appBundle)/Contents"
        let macOSDir = "\(contentsDir)/MacOS"
        let resourcesDir = "\(contentsDir)/Resources"
        let finalBinary = "\(macOSDir)/\(options.appName)"
        let scratchRoot = "\(options.outputDir)/.tepui-scratch/macos"
        let plistPath = "\(contentsDir)/Info.plist"
        let iconPath = options.windowsIconPath?.isEmpty == false ? options.windowsIconPath : nil
        let iconPlistEntry = iconPath != nil
            ? "\n            <key>CFBundleIconFile</key>\n            <string>\(options.appName)</string>"
            : ""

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
            <string>1</string>\(iconPlistEntry)
            <key>LSMinimumSystemVersion</key>
            <string>14.0</string>
            <key>NSHighResolutionCapable</key>
            <true/>
        </dict>
        </plist>
        """

        var commands: [TepPlannedCommand] = []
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
            commands.append(TepPlannedCommand(
                executable: "swift",
                arguments: buildArgs,
                description: "Build macOS \(spec.arch.rawValue) binary for \(options.product)"
            ))
            sliceBinaries.append("\(sliceScratch)/\(spec.arch.rawValue)-apple-macosx/\(options.configuration)/\(options.product)")
        }

        commands.append(TepPlannedCommand(
            executable: "mkdir",
            arguments: iconPath != nil ? ["-p", macOSDir, resourcesDir] : ["-p", macOSDir],
            description: "Create macOS .app bundle directory structure"
        ))

        if let iconPath {
            commands.append(TepPlannedCommand(
                executable: "cp",
                arguments: ["-f", iconPath, "\(resourcesDir)/\(options.appName).icns"],
                description: "Bundle macOS application icon (\(options.appName).icns)"
            ))
        }

        if sliceBinaries.count > 1 {
            commands.append(TepPlannedCommand(
                executable: "lipo",
                arguments: ["-create"] + sliceBinaries + ["-output", finalBinary],
                description: "Combine arm64 and x86_64 slices into universal Mach-O binary"
            ))
        } else if let only = sliceBinaries.first {
            commands.append(TepPlannedCommand(
                executable: "cp",
                arguments: ["-f", only, finalBinary],
                description: "Copy macOS binary into .app bundle"
            ))
        }

        let identity = options.signingIdentity ?? "-"
        commands.append(TepPlannedCommand(
            executable: "codesign",
            arguments: ["--force", "--deep", "--sign", identity, appBundle],
            description: "Sign macOS .app bundle (\(identity == "-" ? "ad-hoc" : identity))"
        ))

        let artifactPath: String
        if options.format == .dmg {
            let dmgPath = "\(options.outputDir)/\(options.appName)-\(options.arch.rawValue).dmg"
            commands.append(TepPlannedCommand(
                executable: "hdiutil",
                arguments: ["create", "-volname", options.appName, "-srcfolder", appBundle, "-ov", "-format", "UDZO", dmgPath],
                description: "Create compressed macOS .dmg disk image"
            ))
            artifactPath = dmgPath
        } else {
            artifactPath = appBundle
        }

        return TepPackagePlan(
            targetOS: .macos,
            arch: options.arch,
            format: options.format,
            outputArtifactPath: artifactPath,
            generatedFiles: [TepPackageFileWrite(path: plistPath, contents: infoPlist)],
            commands: commands
        )
    }

    // MARK: - iOS Device & iOS Simulator (arm64 / x86_64 / universal via xcodebuild)

    private static func planIOS(
        options: TepPackageOptions,
        specs: [TepTargetSpec]
    ) throws -> TepPackagePlan {
        guard options.format == .app || options.format == .ipa else {
            throw TepPackageError.unsupportedFormat(os: options.targetOS, format: options.format)
        }

        let isSim = options.targetOS == .iosSimulator
        let destination = isSim ? "generic/platform=iOS Simulator" : "generic/platform=iOS"
        let archList = specs.map(\.arch.rawValue).joined(separator: " ")
        let xcodeConfig = options.configuration.lowercased() == "release" ? "Release" : "Debug"
        let derivedData = "\(options.outputDir)/.tepui-scratch/\(options.targetOS.rawValue)"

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

        return TepPackagePlan(
            targetOS: options.targetOS,
            arch: options.arch,
            format: options.format,
            outputArtifactPath: artifactPath,
            generatedFiles: [],
            commands: [
                TepPlannedCommand(
                    executable: "xcodebuild",
                    arguments: args,
                    description: "Build \(options.product) for \(options.targetOS.rawValue) (\(archList))"
                )
            ]
        )
    }

    // MARK: - Android Multi-ABI (arm64-v8a / x86_64 / universal APK & AAB)

    private static func planAndroid(
        options: TepPackageOptions,
        specs: [TepTargetSpec]
    ) throws -> TepPackagePlan {
        guard options.format == .apk || options.format == .aab else {
            throw TepPackageError.unsupportedFormat(os: .android, format: options.format)
        }
        guard let projectDir = options.projectDir, !projectDir.isEmpty else {
            throw TepPackageError.missingAndroidProjectDir
        }

        var commands: [TepPlannedCommand] = []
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
            let scratch = "\(options.outputDir)/.tepui-scratch/android-\(spec.abiName)"
            let args = swiftPrefixArgs + [
                "build",
                "--package-path", options.packagePath,
                "--scratch-path", scratch,
                "-c", options.configuration,
                "--swift-sdk", sdkID,
                "--product", options.product,
            ]
            commands.append(TepPlannedCommand(
                executable: swiftExec,
                arguments: args,
                environment: ["TEPUI_SWIFTUI_SHIM": "1"],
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
            artifactRelPath = "app/build/outputs/apk/release/app-release\(options.androidSigning == nil ? "-unsigned" : "").apk"
        case (_, false):
            gradleTask = "assembleDebug"
            artifactRelPath = "app/build/outputs/apk/debug/app-debug.apk"
        }

        let abiList = specs.map(\.abiName).joined(separator: ",")
        // Each architecture is built in a folder of its own, with its own copy of the dependencies.
        let checkout = URL(fileURLWithPath: "\(options.outputDir)/.tepui-scratch/android-\(specs.first?.abiName ?? "")/checkouts/TepUI")
            .standardizedFileURL.path
        commands.append(TepPlannedCommand(
            executable: TepAndroidProject.gradleExecutable(for: projectDir),
            arguments: [
                "--no-daemon", "--console=plain", "-p", projectDir, "-PtepuiAbis=\(abiList)",
                "-PtepuiCheckout=\(checkout)",
            ] + (isRelease ? options.androidSigning?.gradleArguments ?? [] : []) + [gradleTask],
            description: "Assemble Android \(options.format.rawValue.uppercased()) via Gradle (\(gradleTask))"
        ))

        let outFile = "\(options.outputDir)/\(options.appName)-\(options.arch.rawValue).\(options.format.rawValue)"
        commands.append(TepPlannedCommand(
            executable: "cp",
            arguments: ["-f", "\(projectDir)/\(artifactRelPath)", outFile],
            description: "Copy assembled Android \(options.format.rawValue.uppercased()) to \(outFile)"
        ))

        return TepPackagePlan(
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
        options: TepPackageOptions,
        specs: [TepTargetSpec],
        host: TepHostPlatform
    ) throws -> TepPackagePlan {
        guard options.format == .deb || options.format == .appimage || options.format == .flatpak else {
            throw TepPackageError.unsupportedFormat(os: .linux, format: options.format)
        }
        guard let spec = specs.first else {
            throw TepPackageError.unsupportedCombination(os: .linux, arch: options.arch)
        }

        let debArch = spec.arch == .arm64 ? "arm64" : "amd64"
        let pkgName = options.appName.lowercased().replacingOccurrences(of: " ", with: "-")
        let scratch = "\(options.outputDir)/.tepui-scratch/linux-\(spec.arch.rawValue)"
        var commands: [TepPlannedCommand] = []
        var generatedFiles: [TepPackageFileWrite] = []

        let iconPath = options.windowsIconPath?.isEmpty == false ? options.windowsIconPath : nil
        let absPackagePath = URL(fileURLWithPath: options.packagePath).standardizedFileURL.path
        if let image = options.containerImage, !image.isEmpty {
            let platform = spec.arch == .arm64 ? "linux/arm64" : "linux/amd64"
            commands.append(TepPlannedCommand(
                executable: "docker",
                arguments: [
                    "run", "--rm", "--platform", platform,
                    "-v", "\(absPackagePath):/workspace",
                    "-w", "/workspace",
                    image,
                    "swift", "build", "-c", options.configuration, "--product", options.product,
                ],
                description: "Build Linux \(spec.arch.rawValue) binary inside container '\(image)'"
            ))
        } else if spec.isNative(on: host) {
            commands.append(TepPlannedCommand(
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
            commands.append(TepPlannedCommand(
                executable: "swift",
                arguments: [
                    "build",
                    "--package-path", options.packagePath,
                    "--scratch-path", scratch,
                    "-c", options.configuration,
                    "--swift-sdk", sdkID,
                    "--product", options.product,
                ],
                environment: ["TEPUI_SWIFTUI_SHIM": "1"],
                description: "Cross-compile Linux \(spec.arch.rawValue) binary using Swift SDK '\(sdkID)'"
            ))
        }

        // The desktop goes by this ID, so apps that did not choose one must not share the default.
        let appID = options.bundleID == "dev.tepui.app"
            ? "dev.tepui.app." + pkgName.map { $0.isASCII && ($0.isLetter || $0.isNumber) ? String($0) : "_" }.joined()
            : options.bundleID
        let iconLine = iconPath != nil ? "\nIcon=\(options.format == .flatpak ? appID : pkgName)" : ""
        let desktopEntry = """
        [Desktop Entry]
        Type=Application
        Name=\(options.appName)
        Exec=\(pkgName)\(iconLine)
        StartupWMClass=\(appID)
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
            Maintainer: TepUI Packager
            Description: \(options.appName) built with TepUI (GTK4 + libadwaita)
            """
            let launcherScript = """
            #!/bin/sh
            export LD_LIBRARY_PATH="/usr/lib/\(pkgName):${LD_LIBRARY_PATH:-}"
            export TEPUI_APP_ID="\(appID)"
            exec "/usr/lib/\(pkgName)/\(pkgName)" "$@"
            """
            generatedFiles.append(TepPackageFileWrite(path: "\(stageDir)/DEBIAN/control", contents: controlContent + "\n"))
            generatedFiles.append(TepPackageFileWrite(path: "\(stageDir)/usr/bin/\(pkgName)", contents: launcherScript + "\n", executable: true))
            generatedFiles.append(TepPackageFileWrite(path: "\(stageDir)/usr/share/applications/\(appID).desktop", contents: desktopEntry + "\n"))
            artifactPath = "\(options.outputDir)/\(pkgName)_\(options.version)_\(debArch).deb"

            if let iconPath {
                let iconDir = "\(stageDir)/usr/share/icons/hicolor/512x512/apps"
                commands.append(TepPlannedCommand(
                    executable: "mkdir",
                    arguments: ["-p", iconDir],
                    description: "Create hicolor icon directory for Linux .deb"
                ))
                commands.append(TepPlannedCommand(
                    executable: "cp",
                    arguments: ["-f", iconPath, "\(iconDir)/\(pkgName).png"],
                    description: "Stage Linux application icon (\(pkgName).png)"
                ))
            }

            commands.append(TepPlannedCommand(
                executable: "dpkg-deb",
                arguments: ["--root-owner-group", "--build", stageDir, artifactPath],
                description: "Assemble Debian package \(artifactPath)"
            ))
        } else if options.format == .appimage {
            let appDir = "\(options.outputDir)/\(options.appName).AppDir"
            let appRun = """
            #!/bin/sh
            HERE="$(dirname "$(readlink -f "$0")")"
            export LD_LIBRARY_PATH="$HERE/usr/lib:${LD_LIBRARY_PATH:-}"
            export TEPUI_APP_ID="\(appID)"
            exec "$HERE/usr/bin/\(pkgName)" "$@"
            """
            generatedFiles.append(TepPackageFileWrite(path: "\(appDir)/AppRun", contents: appRun + "\n", executable: true))
            generatedFiles.append(TepPackageFileWrite(path: "\(appDir)/\(pkgName).desktop", contents: desktopEntry + "\n"))
            artifactPath = "\(options.outputDir)/\(options.appName)-\(spec.arch.rawValue).AppImage"

            if let iconPath {
                commands.append(TepPlannedCommand(
                    executable: "cp",
                    arguments: ["-f", iconPath, "\(appDir)/\(pkgName).png"],
                    description: "Stage Linux AppImage icon (\(pkgName).png)"
                ))
            }

            commands.append(TepPlannedCommand(
                executable: "appimagetool",
                arguments: [appDir, artifactPath],
                description: "Assemble Linux AppImage \(artifactPath)"
            ))
        } else {
            let stageDir = "\(options.outputDir)/\(pkgName)-flatpak"
            let manifestPath = "\(stageDir)/\(appID).flatpak.yml"
            let iconInstallLine = iconPath != nil
                ? "\n      - install -Dm644 icon.png /app/share/icons/hicolor/512x512/apps/\(appID).png"
                : ""
            let flatpakManifest = """
            app-id: \(appID)
            runtime: org.gnome.Platform
            runtime-version: '47'
            sdk: org.gnome.Sdk
            command: \(pkgName)
            finish-args:
              - --share=ipc
              - --socket=fallback-x11
              - --socket=wayland
              - --device=dri
            modules:
              - name: \(pkgName)
                buildsystem: simple
                build-commands:
                  - install -Dm755 bin/\(pkgName) /app/bin/\(pkgName)
                  - install -d /app/lib
                  - cp -af lib/lib*.so* /app/lib/
                  - install -Dm644 \(appID).desktop /app/share/applications/\(appID).desktop\(iconInstallLine)
                sources:
                  - type: dir
                    path: .
            """
            generatedFiles.append(TepPackageFileWrite(path: "\(stageDir)/\(appID).desktop", contents: desktopEntry + "\n"))
            generatedFiles.append(TepPackageFileWrite(path: manifestPath, contents: flatpakManifest + "\n"))
            artifactPath = "\(options.outputDir)/build-flatpak"

            if let iconPath {
                commands.append(TepPlannedCommand(
                    executable: "cp",
                    arguments: ["-f", iconPath, "\(stageDir)/icon.png"],
                    description: "Stage Linux Flatpak icon (\(appID).png)"
                ))
            }

            commands.append(TepPlannedCommand(
                executable: "flatpak-builder",
                arguments: ["--force-clean", artifactPath, manifestPath],
                description: "Build Linux Flatpak bundle \(appID)"
            ))
        }

        return TepPackagePlan(
            targetOS: .linux,
            arch: options.arch,
            format: options.format,
            outputArtifactPath: artifactPath,
            generatedFiles: generatedFiles,
            commands: commands
        )
    }

    // MARK: - Windows (.nsis / .zip, x86_64 & arm64 via prebuilt TepWinUI.Host + makensis)

    private static func planWindows(
        options: TepPackageOptions,
        specs: [TepTargetSpec],
        host: TepHostPlatform
    ) throws -> TepPackagePlan {
        guard options.format == .nsis || options.format == .zip else {
            throw TepPackageError.unsupportedFormat(os: .windows, format: options.format)
        }
        guard let spec = specs.first else {
            throw TepPackageError.unsupportedCombination(os: .windows, arch: options.arch)
        }

        let rid = TepWindowsRuntimePack.runtimeIdentifier(for: spec.arch)
        let scratch = "\(options.outputDir)/.tepui-scratch/windows-\(rid)"
        let stageDir = "\(options.outputDir)/.tepui-stage/windows-\(rid)/\(options.appName)"
        let dllName = "\(options.product).dll"

        var commands: [TepPlannedCommand] = []
        var generatedFiles: [TepPackageFileWrite] = []

        // 1. Build or cross-compile Swift app DLL unless caller supplied --swift-dll
        if let prebuilt = options.prebuiltSwiftDLL, !prebuilt.isEmpty {
            commands.append(TepPlannedCommand(
                executable: "mkdir",
                arguments: ["-p", stageDir],
                description: "Create Windows staging directory for \(rid)"
            ))
            commands.append(TepPlannedCommand(
                executable: "cp",
                arguments: ["-f", prebuilt, "\(stageDir)/\(dllName)"],
                description: "Stage prebuilt Swift app DLL (\(dllName))"
            ))
        } else if spec.isNative(on: host) {
            commands.append(TepPlannedCommand(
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
            let sdkID = spec.swiftSDKID ?? "tepui-windows-swift-sdk"
            let swiftExec = (options.swiftToolchain?.isEmpty == false) ? "swiftly" : "swift"
            let prefix = (options.swiftToolchain?.isEmpty == false) ? ["run", "+\(options.swiftToolchain!)", "swift"] : []
            commands.append(TepPlannedCommand(
                executable: swiftExec,
                arguments: prefix + [
                    "build",
                    "--package-path", options.packagePath,
                    "--scratch-path", scratch,
                    "-c", options.configuration,
                    "--swift-sdk", sdkID,
                    "--product", options.product,
                ],
                environment: ["TEPUI_SWIFTUI_SHIM": "1"],
                description: "Cross-compile \(options.product) for Windows \(rid) using Swift SDK '\(sdkID)'"
            ))
        }

        // 2. Stage prebuilt TepWinUI.Host runtime pack (local dir, local .zip, or downloaded release zip)
        commands.append(TepPlannedCommand(
            executable: "mkdir",
            arguments: ["-p", stageDir],
            description: "Ensure Windows staging directory exists"
        ))
        if let hostPack = options.windowsHostPack, !hostPack.isEmpty {
            if hostPack.lowercased().hasSuffix(".zip") {
                commands.append(TepPlannedCommand(
                    executable: "unzip",
                    arguments: ["-o", "-q", hostPack, "-d", stageDir],
                    description: "Extract local TepWinUI.Host runtime pack (\(hostPack))"
                ))
            } else {
                commands.append(TepPlannedCommand(
                    executable: "cp",
                    arguments: ["-rf", "\(hostPack)/.", stageDir],
                    description: "Copy local TepWinUI.Host runtime pack (\(hostPack))"
                ))
            }
        } else {
            let packZip = "\(options.outputDir)/.tepui-scratch/\(TepWindowsRuntimePack.archiveFileName(for: spec.arch))"
            let packURL = TepWindowsRuntimePack.defaultDownloadURL(for: spec.arch)
            commands.append(TepPlannedCommand(
                executable: "curl",
                arguments: ["-fSL", "-o", packZip, packURL],
                description: "Download prebuilt TepWinUI.Host runtime pack (\(rid))"
            ))
            commands.append(TepPlannedCommand(
                executable: "unzip",
                arguments: ["-o", "-q", packZip, "-d", stageDir],
                description: "Extract TepWinUI.Host runtime pack into staging directory"
            ))
        }

        // 3. Emit tepui-app.json launcher manifest
        let manifestJSON = TepWindowsRuntimePack.appManifestJSON(
            appName: options.appName,
            dllName: dllName,
            entrySymbol: options.windowsEntrySymbol
        )
        generatedFiles.append(TepPackageFileWrite(
            path: "\(stageDir)/tepui-app.json",
            contents: manifestJSON + "\n"
        ))

        let artifactPath: String
        if options.format == .zip {
            let zipOut = "\(options.outputDir)/\(options.appName)-\(rid).zip"
            let absZipOut = URL(fileURLWithPath: zipOut).standardizedFileURL.path
            let stageParent = "\(options.outputDir)/.tepui-stage/windows-\(rid)"
            commands.append(TepPlannedCommand(
                executable: "zip",
                arguments: ["-r", "-q", absZipOut, options.appName],
                description: "Create portable Windows ZIP archive (\(zipOut))",
                workingDirectory: stageParent
            ))
            artifactPath = zipOut
        } else {
            let unsignedInstaller = options.windowsSignCertPath != nil
                ? "\(options.outputDir)/\(options.appName)-\(rid)-Setup-unsigned.exe"
                : "\(options.outputDir)/\(options.appName)-\(rid)-Setup.exe"
            let finalInstaller = "\(options.outputDir)/\(options.appName)-\(rid)-Setup.exe"
            let nsiPath = "\(options.outputDir)/\(options.appName)-\(rid).nsi"

            let nsisScript = TepNSISGenerator.generateScript(TepNSISConfig(
                appName: options.appName,
                version: options.version,
                publisher: options.windowsPublisher,
                arch: spec.arch,
                stageDirectory: stageDir,
                outputInstallerPath: unsignedInstaller,
                iconPath: options.windowsIconPath
            ))
            generatedFiles.append(TepPackageFileWrite(path: nsiPath, contents: nsisScript + "\n"))

            commands.append(TepPlannedCommand(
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
                    commands.append(TepPlannedCommand(
                        executable: "signtool",
                        arguments: signArgs,
                        description: "Authenticode-sign installer via signtool"
                    ))
                    commands.append(TepPlannedCommand(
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
                    commands.append(TepPlannedCommand(
                        executable: "osslsigncode",
                        arguments: signArgs,
                        description: "Authenticode-sign Windows installer via osslsigncode (\(finalInstaller))"
                    ))
                }
            }
            artifactPath = finalInstaller
        }

        return TepPackagePlan(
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

public enum TepPackager {
    /// Executes a `TepPackagePlan` on disk, including automatic Android `.so` runtime staging
    /// for every built ABI (`arm64-v8a` and/or `x86_64`) before Gradle assembles the APK/AAB.
    public static func execute(
        plan: TepPackagePlan,
        options: TepPackageOptions,
        runner: any TepCommandRunner = FoundationCommandRunner(),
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

        let specs = TepTargetSpec.resolve(os: options.targetOS, arch: options.arch)
        var androidBuiltCount = 0

        // Auto-discover Android NDK / SDK / JDK when packaging for Android without manual env exports.
        var autoAndroidEnv: [String: String] = [:]
        if options.targetOS == .android {
            if runner.environmentValue(for: "ANDROID_NDK_HOME") == nil,
               let ndk = TepDoctor.discoverAndroidNDK(runner: runner) {
                autoAndroidEnv["ANDROID_NDK_HOME"] = ndk
            }
            if runner.environmentValue(for: "ANDROID_HOME") == nil,
               let sdk = TepDoctor.discoverAndroidHome(runner: runner) {
                autoAndroidEnv["ANDROID_HOME"] = sdk
            }
            if let jdk = TepDoctor.discoverJavaHome(runner: runner),
               runner.environmentValue(for: "JAVA_HOME") != jdk {
                autoAndroidEnv["JAVA_HOME"] = jdk
            }
        }

        for rawCmd in plan.commands {
            // Right before Gradle runs for Android, stage every compiled ABI's lib<Product>.so
            // + Swift runtime .so + NDK libc++_shared.so into <project>/app/src/main/jniLibs/<abi>/.
            if options.targetOS == .android, let projectDir = options.projectDir,
               rawCmd.executable == TepAndroidProject.gradleExecutable(for: projectDir) {
                try TepAndroidProject.prepareWrapper(in: projectDir, environment: autoAndroidEnv, runner: runner, log: log)
                try stageAndroidLibraries(options: options, specs: specs, runner: runner, log: log)
            }
            if options.targetOS == .windows && (rawCmd.executable == "makensis" || rawCmd.executable == "zip") && options.prebuiltSwiftDLL == nil {
                try stageWindowsSwiftDLLs(options: options, specs: specs, log: log)
            }
            if options.targetOS == .linux && (rawCmd.executable == "dpkg-deb" || rawCmd.executable == "appimagetool" || rawCmd.executable == "flatpak-builder") {
                try stageLinuxArtifacts(options: options, specs: specs, runner: runner, log: log)
            }

            // On Swift 6.4 SwiftBuild, executables can land under out/Products/<Config> instead of
            // <triple>/<config>, so resolve missing macOS slice binary paths dynamically before lipo/cp.
            var cmd = rawCmd
            if options.targetOS == .macos && (rawCmd.executable == "lipo" || rawCmd.executable == "cp") {
                let scratchRoot = "\(options.outputDir)/.tepui-scratch/macos"
                let resolvedArgs = rawCmd.arguments.map { arg -> String in
                    guard arg.hasPrefix(scratchRoot), !fm.fileExists(atPath: arg) else { return arg }
                    let parts = arg.dropFirst(scratchRoot.count + 1).split(separator: "/", maxSplits: 1)
                    if let archDir = parts.first,
                       let found = findBuilt(
                           options.product, configuration: options.configuration, under: "\(scratchRoot)/\(archDir)", executable: true
                       ) {
                        return found
                    }
                    return arg
                }
                cmd = TepPlannedCommand(
                    executable: rawCmd.executable,
                    arguments: resolvedArgs,
                    environment: rawCmd.environment,
                    description: rawCmd.description,
                    workingDirectory: rawCmd.workingDirectory
                )
            }

            var mergedEnv = cmd.environment
            if options.targetOS == .android && !autoAndroidEnv.isEmpty {
                for (k, v) in autoAndroidEnv where mergedEnv[k] == nil {
                    mergedEnv[k] = v
                }
            }

            log("==> \(cmd.description)")
            let result = runner.run(
                executable: cmd.executable,
                arguments: cmd.arguments,
                environment: mergedEnv,
                workingDirectory: cmd.workingDirectory
            )
            if !result.stdout.isEmpty {
                log(result.stdout.trimmingCharacters(in: .whitespacesAndNewlines))
            }
            if !result.succeeded {
                throw TepPackageError.commandFailed(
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

    static func stageLinuxArtifacts(
        options: TepPackageOptions,
        specs: [TepTargetSpec],
        runner: any TepCommandRunner,
        log: (String) -> Void
    ) throws {
        guard let spec = specs.first else { return }
        let fm = FileManager.default
        let debArch = spec.arch == .arm64 ? "arm64" : "amd64"
        let pkgName = options.appName.lowercased().replacingOccurrences(of: " ", with: "-")
        let scratch = "\(options.outputDir)/.tepui-scratch/linux-\(spec.arch.rawValue)"

        let searchRoots = [scratch, "\(options.packagePath)/.build"]
        var builtBinary: String?
        for root in searchRoots where fm.fileExists(atPath: root) {
            if let found = findBuilt(options.product, configuration: options.configuration, under: root, executable: true) {
                builtBinary = found
                break
            }
        }
        guard let binaryPath = builtBinary else {
            throw TepPackageError.missingRequiredTool(
                "Compiled Linux executable '\(options.product)' not found under \(scratch)"
            )
        }

        let binDest: String
        let libDir: String
        switch options.format {
        case .deb:
            let stageDir = "\(options.outputDir)/\(pkgName)_\(options.version)_\(debArch)"
            libDir = "\(stageDir)/usr/lib/\(pkgName)"
            binDest = "\(libDir)/\(pkgName)"
            #if !os(Windows)
            // dpkg-deb rejects DEBIAN directories whose permissions allow group/other write.
            try? fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: "\(stageDir)/DEBIAN")
            #endif
        case .appimage:
            let appDir = "\(options.outputDir)/\(options.appName).AppDir"
            binDest = "\(appDir)/usr/bin/\(pkgName)"
            libDir = "\(appDir)/usr/lib"
        case .flatpak:
            let stageDir = "\(options.outputDir)/\(pkgName)-flatpak"
            binDest = "\(stageDir)/bin/\(pkgName)"
            libDir = "\(stageDir)/lib"
        default:
            return
        }

        try fm.createDirectory(atPath: URL(fileURLWithPath: binDest).deletingLastPathComponent().path, withIntermediateDirectories: true)
        try fm.createDirectory(atPath: libDir, withIntermediateDirectories: true)
        try copyReplacing(from: binaryPath, to: binDest)
        #if !os(Windows)
        try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: binDest)
        #endif
        log("  staged Linux executable -> \(binDest)")

        // Discover the Swift toolchain's Linux runtime library directory and bundle all
        // toolchain-provided shared libraries (keeping system GTK4/libadwaita/libc dynamic).
        let runtimeDirs = discoverLinuxSwiftRuntimeDirs(runner: runner)
        var stagedCount = 0
        if !runtimeDirs.isEmpty {
            let lddResult = runner.run(executable: "ldd", arguments: [binaryPath], environment: [:], workingDirectory: nil)
            var libsToStage: [(src: String, name: String)] = []
            var seenNames: Set<String> = []

            if lddResult.succeeded {
                for line in lddResult.stdout.split(separator: "\n") {
                    guard let arrowRange = line.range(of: "=>") else { continue }
                    let soname = line[..<arrowRange.lowerBound].trimmingCharacters(in: .whitespaces)
                    let rhs = line[arrowRange.upperBound...].trimmingCharacters(in: .whitespaces)
                    guard let resolved = rhs.split(separator: " ").first.map(String.init),
                          resolved.hasPrefix("/") else { continue }
                    if runtimeDirs.contains(where: { resolved.hasPrefix($0) }),
                       !seenNames.contains(soname) {
                        seenNames.insert(soname)
                        libsToStage.append((resolved, soname))
                    }
                }
            }

            // Fallback when ldd isn't available or binary was cross-compiled: copy all lib*.so* from runtimeDirs.
            if libsToStage.isEmpty {
                for dir in runtimeDirs {
                    if let entries = try? fm.contentsOfDirectory(atPath: dir) {
                        for entry in entries.sorted() where entry.hasPrefix("lib") && entry.contains(".so") {
                            let full = "\(dir)/\(entry)"
                            var isDir: ObjCBool = false
                            if fm.fileExists(atPath: full, isDirectory: &isDir), !isDir.boolValue,
                               !seenNames.contains(entry) {
                                seenNames.insert(entry)
                                libsToStage.append((full, entry))
                            }
                        }
                    }
                }
            }

            for item in libsToStage {
                let realSrc = URL(fileURLWithPath: item.src).resolvingSymlinksInPath().path
                let dst = "\(libDir)/\(item.name)"
                try copyReplacing(from: realSrc, to: dst)
                stagedCount += 1
            }
        }
        log("  staged \(stagedCount) Swift runtime .so libraries -> \(libDir)")
    }

    static func discoverLinuxSwiftRuntimeDirs(runner: any TepCommandRunner) -> [String] {
        let fm = FileManager.default
        var dirs: [String] = []
        let targetInfo = runner.run(
            executable: "swiftc",
            arguments: ["-print-target-info"],
            environment: [:],
            workingDirectory: nil
        )
        if targetInfo.succeeded,
           let data = targetInfo.stdout.data(using: .utf8),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let paths = json["paths"] as? [String: Any],
           let runtimePaths = paths["runtimeLibraryPaths"] as? [String] {
            for p in runtimePaths where fm.fileExists(atPath: p) {
                if !dirs.contains(p) { dirs.append(p) }
            }
        }
        if dirs.isEmpty {
            let whichSwift = runner.run(executable: "which", arguments: ["swift"], environment: [:], workingDirectory: nil)
            let swiftPath = whichSwift.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
            if whichSwift.succeeded && !swiftPath.isEmpty {
                let resolved = URL(fileURLWithPath: swiftPath).resolvingSymlinksInPath()
                let candidate = resolved.deletingLastPathComponent().deletingLastPathComponent()
                    .appendingPathComponent("lib/swift/linux").path
                if fm.fileExists(atPath: candidate) {
                    dirs.append(candidate)
                }
            }
        }
        return dirs
    }

    static func stageAndroidLibraries(
        options: TepPackageOptions,
        specs: [TepTargetSpec],
        runner: any TepCommandRunner,
        log: (String) -> Void
    ) throws {
        guard let projectDir = options.projectDir else {
            throw TepPackageError.missingAndroidProjectDir
        }
        guard let ndkHome = TepDoctor.discoverAndroidNDK(runner: runner) else {
            throw TepPackageError.missingRequiredTool("ANDROID_NDK_HOME must point to an installed Android NDK (r27+).")
        }

        let fm = FileManager.default
        for spec in specs {
            let abi = spec.abiName
            let swiftLibDirName = spec.arch == .arm64 ? "swift-aarch64" : "swift-x86_64"
            let ndkTripleDir = spec.arch == .arm64 ? "aarch64-linux-android" : "x86_64-linux-android"
            let scratch = "\(options.outputDir)/.tepui-scratch/android-\(abi)"
            let libName = "lib\(options.product).so"

            guard let builtSo = findBuilt(libName, configuration: options.configuration, under: scratch) else {
                throw TepPackageError.missingRequiredTool("Compiled \(libName) not found under \(scratch)")
            }

            guard let runtimeDir = TepAndroidProject.swiftRuntimeDirectory(
                named: swiftLibDirName, toolchain: options.swiftToolchain, runner: runner
            ) else {
                throw TepPackageError.missingRequiredTool("Swift Android runtime directory (\(swiftLibDirName)/android) not found under SwiftPM swift-sdks.")
            }

            let jniOut = "\(projectDir)/app/src/main/jniLibs/\(abi)"
            try fm.createDirectory(atPath: jniOut, withIntermediateDirectories: true)

            if let existing = try? fm.contentsOfDirectory(atPath: jniOut) {
                for entry in existing where entry.hasSuffix(".so") {
                    try? fm.removeItem(atPath: "\(jniOut)/\(entry)")
                }
            }

            try copyReplacing(from: builtSo, to: "\(jniOut)/\(libName)")
            if spec == specs.first { try TepAndroidProject.stageResources(besides: builtSo, in: projectDir, log: log) }
            var stagedCount = 1

            var availableRuntime: [String: String] = [:]
            if let runtimeFiles = try? fm.contentsOfDirectory(atPath: runtimeDir) {
                for name in runtimeFiles where name.hasSuffix(".so") {
                    if name.hasPrefix("libTesting") || name.hasPrefix("libXCTest") || name.hasPrefix("lib_Testing") {
                        continue
                    }
                    availableRuntime[name] = "\(runtimeDir)/\(name)"
                }
            }
            let libcxxPath = findFile(
                endingWith: "sysroot/usr/lib/\(ndkTripleDir)/libc++_shared.so",
                under: "\(ndkHome)/toolchains/llvm/prebuilt"
            )
            if let libcxxPath {
                availableRuntime["libc++_shared.so"] = libcxxPath
            }

            let readelf = discoverAndroidReadelf(ndkHome: ndkHome, runner: runner)
            let neededClosure = readelf.flatMap { tool in
                resolveAndroidRuntimeClosure(
                    rootLibraryPath: builtSo,
                    availableRuntimeFiles: availableRuntime,
                    readelfExecutable: tool,
                    runner: runner
                )
            }

            let libsToStage: [String]
            if let neededClosure {
                libsToStage = neededClosure.sorted()
            } else {
                libsToStage = availableRuntime.keys.sorted()
            }

            for name in libsToStage {
                guard let src = availableRuntime[name] else { continue }
                try copyReplacing(from: src, to: "\(jniOut)/\(name)")
                stagedCount += 1
            }

            let prunedCount = availableRuntime.count - libsToStage.count
            if prunedCount > 0 {
                log("==> Staged \(stagedCount) Android \(abi) shared libraries into \(jniOut) (pruned \(prunedCount) unused runtime .so)")
            } else {
                log("==> Staged \(stagedCount) Android \(abi) shared libraries into \(jniOut)")
            }
        }
    }

    /// Parses `(NEEDED)` shared-library sonames from GNU `readelf -d` or LLVM `llvm-readelf -d` output.
    public static func parseELFNeededLibraries(from readelfOutput: String) -> [String] {
        var result: [String] = []
        for line in readelfOutput.split(whereSeparator: \.isNewline) {
            guard line.contains("(NEEDED)"),
                  let open = line.firstIndex(of: "["),
                  let close = line[line.index(after: open)...].firstIndex(of: "]") else {
                continue
            }
            let soname = String(line[line.index(after: open)..<close])
            if !soname.isEmpty && !result.contains(soname) {
                result.append(soname)
            }
        }
        return result
    }

    /// Computes the transitive `DT_NEEDED` closure of Swift/NDK runtime `.so` libraries required by
    /// `rootLibraryPath`. Returns `nil` if `readelf` cannot inspect `rootLibraryPath` so callers
    /// can fall back to staging all available runtime libraries safely.
    public static func resolveAndroidRuntimeClosure(
        rootLibraryPath: String,
        availableRuntimeFiles: [String: String],
        readelfExecutable: String,
        runner: any TepCommandRunner
    ) -> Set<String>? {
        let rootResult = runner.run(
            executable: readelfExecutable,
            arguments: ["-d", rootLibraryPath],
            environment: [:],
            workingDirectory: nil
        )
        guard rootResult.succeeded else { return nil }

        var needed: Set<String> = []
        var queue: [String] = []
        for dep in parseELFNeededLibraries(from: rootResult.stdout) {
            if availableRuntimeFiles[dep] != nil, needed.insert(dep).inserted {
                queue.append(dep)
            }
        }

        var idx = 0
        while idx < queue.count {
            let current = queue[idx]
            idx += 1
            guard let path = availableRuntimeFiles[current] else { continue }
            let depResult = runner.run(
                executable: readelfExecutable,
                arguments: ["-d", path],
                environment: [:],
                workingDirectory: nil
            )
            guard depResult.succeeded else { continue }
            for dep in parseELFNeededLibraries(from: depResult.stdout) {
                if availableRuntimeFiles[dep] != nil, needed.insert(dep).inserted {
                    queue.append(dep)
                }
            }
        }

        return needed
    }

    private static func discoverAndroidReadelf(
        ndkHome: String,
        runner: any TepCommandRunner
    ) -> String? {
        if let ndkReadelf = findFile(named: "llvm-readelf", under: "\(ndkHome)/toolchains/llvm/prebuilt") {
            return ndkReadelf
        }
        let hostCheck = runner.run(executable: "which", arguments: ["readelf"], environment: [:], workingDirectory: nil)
        let path = hostCheck.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
        if hostCheck.succeeded && !path.isEmpty {
            return path
        }
        return nil
    }

    static func stageWindowsSwiftDLLs(
        options: TepPackageOptions,
        specs: [TepTargetSpec],
        log: (String) -> Void
    ) throws {
        guard let spec = specs.first else { return }
        let rid = TepWindowsRuntimePack.runtimeIdentifier(for: spec.arch)
        let scratch = "\(options.outputDir)/.tepui-scratch/windows-\(rid)"
        let stageDir = "\(options.outputDir)/.tepui-stage/windows-\(rid)/\(options.appName)"
        let dllName = "\(options.product).dll"

        let fm = FileManager.default
        try fm.createDirectory(atPath: stageDir, withIntermediateDirectories: true)

        if let builtDLL = findBuilt(dllName, configuration: options.configuration, under: scratch) {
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

    /// A build product. Debug and release builds share a scratch folder, in folders such as `release`
    /// or `Release-android-aarch64`, and one must never be packaged as the other.
    static func findBuilt(
        _ filename: String, configuration: String, under root: String, executable: Bool = false
    ) -> String? {
        let fm = FileManager.default
        guard let enumerator = fm.enumerator(atPath: root) else { return nil }
        let wanted = configuration.lowercased()
        func configurations(in path: [String]) -> Set<String> {
            Set(["debug", "release"].filter { name in path.contains { $0 == name || $0.hasPrefix("\(name)-") } })
        }
        for case let relative as String in enumerator {
            let parts = relative.split(whereSeparator: { $0 == "/" || $0 == "\\" }).map(String.init)
            guard parts.last == filename, !parts.contains(where: { $0.hasSuffix(".dSYM") }) else { continue }
            let found = configurations(in: parts.dropLast().map { $0.lowercased() })
            guard found.isEmpty || found.contains(wanted) else { continue }
            let full = "\(root)/\(relative)"
            var isDirectory: ObjCBool = false
            guard fm.fileExists(atPath: full, isDirectory: &isDirectory), !isDirectory.boolValue,
                  !executable || fm.isExecutableFile(atPath: full) else { continue }
            return full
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
}
