import Foundation

// MARK: - Project Scaffolder (`tepui init`)

public struct TepInitOptions: Equatable, Sendable {
    public let appName: String
    public let outputDirectory: String
    public let bundleID: String
    public let tepuiLocalPath: String?
    public let force: Bool
    /// The `myapp` of links such as `myapp://…` that open the app.
    public let urlScheme: String?
    /// The kinds of files that other apps can open with this one, such as "text/plain".
    public let opens: [String]

    public init(
        appName: String,
        outputDirectory: String? = nil,
        bundleID: String? = nil,
        tepuiLocalPath: String? = nil,
        force: Bool = false,
        urlScheme: String? = nil,
        opens: [String] = []
    ) {
        let sanitized = Self.sanitizeIdentifier(appName)
        self.appName = sanitized
        self.outputDirectory = outputDirectory ?? sanitized
        self.bundleID = bundleID ?? "dev.tepui.\(sanitized.lowercased())"
        self.tepuiLocalPath = tepuiLocalPath
        self.force = force
        self.urlScheme = urlScheme
        self.opens = opens
    }

    public static func sanitizeIdentifier(_ raw: String) -> String {
        let parts = raw
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
        let joined = parts.map { part in
            part.prefix(1).uppercased() + part.dropFirst()
        }.joined()
        if joined.isEmpty { return "TepSampleApp" }
        if joined.first?.isNumber == true { return "App\(joined)" }
        return joined
    }
}

public struct TepInitResult: Equatable, Sendable {
    public let rootDirectory: String
    public let writtenFiles: [String]
}

public enum TepInitError: Error, CustomStringConvertible {
    case directoryNotEmpty(String)

    public var description: String {
        switch self {
        case .directoryNotEmpty(let path):
            return "Directory '\(path)' already exists and is not empty (pass --force to overwrite)."
        }
    }
}

public enum TepScaffolder {
    public static func planFiles(options: TepInitOptions) -> [TepPackageFileWrite] {
        let name = options.appName
        let root = options.outputDirectory
        let tepuiPackageDecl: String
        let tepuiPackageName: String
        if let localPath = options.tepuiLocalPath {
            let escaped = localPath.replacingOccurrences(of: "\\", with: "\\\\")
            tepuiPackageDecl = ".package(path: \"\(escaped)\")"
            tepuiPackageName = URL(fileURLWithPath: localPath).lastPathComponent
        } else {
            tepuiPackageDecl = ".package(url: \"https://github.com/vindhyadatascience/TepUI.git\", branch: \"main\")"
            tepuiPackageName = "TepUI"
        }

        let packageSwift = """
        // swift-tools-version: 6.2
        import PackageDescription

        let package = Package(
            name: "\(name)",
            platforms: [
                .macOS(.v14),
                .iOS(.v17),
            ],
            products: [
                .library(name: "\(name)UI", targets: ["\(name)UI"]),
                .library(name: "\(name)Bridge", type: .dynamic, targets: ["\(name)Bridge"]),
                .executable(name: "\(name)", targets: ["\(name)"]),
            ],
            dependencies: [
                \(tepuiPackageDecl),
            ],
            targets: [
                // 100% unmodified `import SwiftUI` shared UI module:
                // - Apple platforms compile directly against Apple's SwiftUI & Combine.
                // - Android, Windows, and Linux compile against TepUI & TepCombine via module aliases.
                .target(
                    name: "\(name)UI",
                    dependencies: [
                        .product(name: "TepUI", package: "\(tepuiPackageName)", condition: .when(platforms: [.android, .windows, .linux])),
                        .product(name: "TepCombine", package: "\(tepuiPackageName)", condition: .when(platforms: [.android, .windows, .linux])),
                        .product(name: "TepSwiftData", package: "\(tepuiPackageName)", condition: .when(platforms: [.android, .windows, .linux])),
                        .product(name: "TepUniformTypeIdentifiers", package: "\(tepuiPackageName)", condition: .when(platforms: [.android, .windows, .linux])),
                        .product(name: "TepPhotosUI", package: "\(tepuiPackageName)", condition: .when(platforms: [.android, .windows, .linux])),
                    ],
                    swiftSettings: [
                        .unsafeFlags(
                            [
                                "-module-alias", "SwiftUI=TepUI", "-module-alias", "Combine=TepCombine",
                                "-module-alias", "SwiftData=TepSwiftData",
                                "-module-alias", "UniformTypeIdentifiers=TepUniformTypeIdentifiers",
                                "-module-alias", "PhotosUI=TepPhotosUI",
                                // On Apple platforms, files that import only Foundation can use these too.
                                "-Xfrontend", "-import-module", "-Xfrontend", "Observation",
                                "-Xfrontend", "-import-module", "-Xfrontend", "FoundationNetworking",
                                "-Xfrontend", "-import-module", "-Xfrontend", "TepCombine",
                                "-Xfrontend", "-import-module", "-Xfrontend", "TepUI",
                            ],
                            .when(platforms: [.android, .windows, .linux])
                        ),
                    ]
                ),
                // Native dynamic library exporting C-ABI session entry points for Android JNI & WinUI 3 P/Invoke.
                .target(
                    name: "\(name)Bridge",
                    dependencies: [
                        "\(name)UI",
                        .product(name: "TepCore", package: "\(tepuiPackageName)", condition: .when(platforms: [.android, .windows, .linux])),
                        .product(name: "TepAndroid", package: "\(tepuiPackageName)", condition: .when(platforms: [.android, .linux])),
                        .product(name: "TepWinUI", package: "\(tepuiPackageName)", condition: .when(platforms: [.windows])),
                    ]
                ),
                .executableTarget(
                    name: "\(name)",
                    dependencies: [
                        "\(name)UI",
                        .product(name: "TepUI", package: "\(tepuiPackageName)", condition: .when(platforms: [.linux])),
                        .product(name: "TepGTK", package: "\(tepuiPackageName)", condition: .when(platforms: [.linux])),
                    ],
                    swiftSettings: [
                        .unsafeFlags(["-module-alias", "SwiftUI=TepUI"], .when(platforms: [.linux])),
                    ]
                ),
            ]
        )
        """

        let contentViewSwift = """
        import Foundation
        import SwiftUI

        /// Unmodified vanilla SwiftUI view shared across Apple (macOS/iOS), Android (Compose Material 3),
        /// Windows (WinUI 3), and Linux (GTK4 + libadwaita).
        public struct ContentView: View {
            @State private var count = 0
            @State private var note = ""
            @State private var alertsEnabled = true

            public init() {}

            public var body: some View {
                NavigationSplitView {
                    List {
                        Label("Overview", systemImage: "house")
                        Label("Settings", systemImage: "gear")
                    }
                    .navigationTitle("\(name)")
                } detail: {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Welcome to \(name)")
                            .font(.title2)
                            .bold()
                        Text("Count: \\(count)")
                            .font(.headline)
                        HStack(spacing: 12) {
                            Button("Increment") {
                                count += 1
                            }
                            .buttonStyle(.borderedProminent)
                            Button("Reset") {
                                count = 0
                            }
                            .buttonStyle(.bordered)
                        }
                        TextField("Quick note", text: $note)
                            .textFieldStyle(.roundedBorder)
                        Toggle("Notifications", isOn: $alertsEnabled)
                        Spacer()
                    }
                    .padding(16)
                }
            }
        }
        """

        let appSwift = """
        import SwiftUI

        /// The app on every platform. The \(name) target starts it on macOS, iOS and Linux, and
        /// \(name)Bridge on Android and Windows.
        public struct \(name)App: App {
            public init() {}

            public var body: some Scene {
                WindowGroup("\(name)") {
                    ContentView()
                }
            }
        }
        """

        let bridgeSwift = """
        #if os(Android)
        import TepCore
        import TepAndroid
        import \(name)UI

        @_cdecl("tepui_app_create_android_session")
        public func tepui_app_create_android_session() -> UInt64 {
            TepUIThread.withUIThread {
                TepAndroidSessionRegistry.shared.createAppSession(\(name)App())
            } ?? 0
        }
        #elseif os(Windows)
        import TepCore
        import TepWinUI
        import \(name)UI

        @_cdecl("tepui_app_create_winui_session")
        public func tepui_app_create_winui_session() -> UInt64 {
            TepUIThread.withUIThread {
                TepWinUISessionRegistry.shared.createAppSession(\(name)App())
            } ?? 0
        }
        #else
        public enum \(name)BridgeInfo {
            public static let bundleID = "\(options.bundleID)"
        }
        #endif
        """

        let appMainSwift = """
        #if os(macOS) || os(iOS) || os(Linux)
        import SwiftUI
        import \(name)UI

        @main
        struct \(name)Launcher {
            @MainActor static func main() {
                \(name)App.main()
            }
        }
        #else
        import Foundation
        import \(name)UI

        @main
        struct \(name)Launcher {
            static func main() {
                print("\(name) runs from its host app here, which loads the \(name)Bridge library.")
            }
        }
        #endif
        """

        let readme = """
        # \(name)

        Cross-platform native SwiftUI app scaffolded with `tepui init`.

        - **Bundle ID:** `\(options.bundleID)`
        - **App:** `Sources/\(name)UI/\(name)App.swift`, the same on every platform
        - **Shared UI:** `Sources/\(name)UI/ContentView.swift` (unmodified `import SwiftUI`)

        ## Quick Commands

        ```bash
        # Build & run natively on the Mac or Linux desktop you are on
        swift run \(name)

        # Build, install and open on an attached Android device or emulator
        tepui run --target android

        # Package an APK
        tepui package --target android

        # Package macOS universal .app/.dmg
        tepui package --target macos --arch universal --format dmg --product \(name)
        ```
        """

        let agentsMD = """
        # Agent Instructions — \(name) (TepUI)

        This project uses **TepUI** to compile one shared SwiftUI UI codebase (`Sources/\(name)UI/`) natively across Apple (real SwiftUI), Android (Jetpack Compose Material 3), Windows 10/11 (WinUI 3), and Linux (GTK4 + libadwaita).

        ## Core Rules
        - **Keep `Sources/\(name)UI/` unbranched vanilla `import SwiftUI`.** Avoid `#if os(...)` or `#if SKIP` forks inside views; use `TepAdaptive` (`AdaptiveShell`, `AdaptiveTable`, `AdaptiveActionBar`, `PlatformCapabilities`) or `@Environment(\\.horizontalSizeClass)` when mobile and desktop layouts should differ.
        - **Never use `#if canImport(SwiftUI)` to guard Apple-only code.** With TepUI, `canImport(SwiftUI)` is `true` on Android, Windows, and Linux. Guard Apple-only APIs with `#if canImport(UIKit)`, `#if canImport(AppKit)`, or `#if os(macOS) || os(iOS)`.
        - **Isolate non-UI platform SDKs behind `@Environment` protocols.** Keep Keychain (`Security`), `AuthenticationServices`, `LocalAuthentication`, persistence, and platform glue behind `Sendable` protocol interfaces exposed via `@Entry` on `EnvironmentValues`, injected at `Sources/\(name)UI/\(name)App.swift`.
        - **Give every Apple-only framework a deliberate path.** Before you import MapKit, CoreLocation, StoreKit, UserNotifications or similar, read https://github.com/vindhyadatascience/TepUI/blob/main/docs/AppleFrameworks.md. Use an optional service that is `nil` where a platform has no counterpart, and hide the feature there; never add an empty stand-in just to make the build pass.
        - **Respect Swift 6 concurrency.** `View`, `@State`, and `View.body` are `@MainActor`-isolated; keep models and service protocols `Sendable`.

        ## Common Commands
        ```bash
        # Check installed toolchains & cross-compilation SDKs
        tepui doctor

        # Build & test natively on host
        swift build
        swift test

        # Cross-compile shared UI & native bridge for Android ARM64
        tepui build --target android --arch arm64 --product \(name)Bridge

        # Package distributable artifacts (add --dry-run to inspect steps)
        tepui package --target macos --arch universal --format dmg --product \(name) --dry-run
        tepui package --target windows --arch x86_64 --format nsis --product \(name)Bridge --dry-run
        tepui package --target linux --arch x86_64 --format appimage --product \(name) --dry-run
        ```

        For full migration guidance (including consolidating existing SwiftUI or Skip Android apps), see TepUI's `docs/AgentAdoptionGuide.md` and `.agents/skills/tepui-adopt/SKILL.md`.
        """

        return [
            TepPackageFileWrite(path: "\(root)/Package.swift", contents: packageSwift),
            TepPackageFileWrite(path: "\(root)/Sources/\(name)UI/ContentView.swift", contents: contentViewSwift),
            TepPackageFileWrite(path: "\(root)/Sources/\(name)UI/\(name)App.swift", contents: appSwift),
            TepPackageFileWrite(path: "\(root)/Sources/\(name)Bridge/Bridge.swift", contents: bridgeSwift),
            TepPackageFileWrite(path: "\(root)/Sources/\(name)/AppMain.swift", contents: appMainSwift),
            TepPackageFileWrite(path: "\(root)/README.md", contents: readme),
            TepPackageFileWrite(path: "\(root)/AGENTS.md", contents: agentsMD),
            TepPackageFileWrite(path: "\(root)/.gitignore", contents: ".DS_Store\n.build/\ndist/\n"),
        ] + TepAndroidProject.files(
            name: name, product: "\(name)Bridge", bundleID: options.bundleID, root: root, tepuiPath: options.tepuiLocalPath,
            urlScheme: options.urlScheme, opens: options.opens
        )
    }

    public static func scaffold(options: TepInitOptions) throws -> TepInitResult {
        let fm = FileManager.default
        let root = options.outputDirectory
        if fm.fileExists(atPath: root), !options.force {
            let contents = (try? fm.contentsOfDirectory(atPath: root)) ?? []
            if !contents.isEmpty {
                throw TepInitError.directoryNotEmpty(root)
            }
        }

        let files = planFiles(options: options)
        var written: [String] = []
        for file in files {
            let url = URL(fileURLWithPath: file.path)
            try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(file.contents.utf8).write(to: url)
            written.append(file.path)
        }
        return TepInitResult(rootDirectory: root, writtenFiles: written)
    }
}

// MARK: - One-Command Run Planner (`tepui run`)

public struct TepRunOptions: Equatable, Sendable {
    public let targetOS: TepTargetOS
    public let arch: TepArch
    public let configuration: String
    /// The product to run; `nil` runs the package's only executable.
    public let product: String?
    public let packagePath: String
    public let projectDir: String?
    public let outputDir: String
    public let swiftToolchain: String?
    public let deviceSerial: String?
    /// `nil` takes it from the Gradle project, as with `product`.
    public let applicationID: String?
    public let activityName: String
    public let sessionFactory: String?
    public let dryRun: Bool

    public init(
        targetOS: TepTargetOS,
        arch: TepArch? = nil,
        configuration: String = "debug",
        product: String? = nil,
        packagePath: String = ".",
        projectDir: String? = nil,
        outputDir: String = ".build/tepui-run",
        swiftToolchain: String? = nil,
        deviceSerial: String? = nil,
        applicationID: String? = nil,
        activityName: String = ".MainActivity",
        sessionFactory: String? = nil,
        dryRun: Bool = false
    ) {
        self.targetOS = targetOS
        self.arch = arch ?? targetOS.defaultArch
        self.configuration = configuration
        self.product = product
        self.packagePath = packagePath
        self.projectDir = projectDir
        self.outputDir = outputDir
        self.swiftToolchain = swiftToolchain
        self.deviceSerial = deviceSerial
        self.applicationID = applicationID
        self.activityName = activityName
        self.sessionFactory = sessionFactory
        self.dryRun = dryRun
    }
}

public struct TepRunPlan: Equatable, Sendable {
    public let targetOS: TepTargetOS
    public let packagePlan: TepPackagePlan?
    public var packageOptions: TepPackageOptions?
    public let launchCommands: [TepPlannedCommand]
}

public enum TepRunError: Error, CustomStringConvertible {
    case unsupportedTarget(TepTargetOS)
    case needsHost(TepTargetOS)

    public var description: String {
        switch self {
        case .unsupportedTarget(let os):
            return "`tepui run` currently supports --target android, macos and linux (got '\(os.rawValue)')."
        case .needsHost(let os):
            return "`tepui run --target \(os.rawValue)` needs a \(os.rawValue) computer. `tepui package` can build for it from here."
        }
    }
}

public enum TepRunPlanner {
    public static func discoverAdbPath(
        runner: any TepCommandRunner = FoundationCommandRunner()
    ) -> String {
        if let androidHome = TepDoctor.discoverAndroidHome(runner: runner) {
            let candidate = URL(fileURLWithPath: androidHome)
                .appendingPathComponent("platform-tools/adb").path
            if runner.fileExists(atPath: candidate) {
                return candidate
            }
        }
        return "adb"
    }

    public static func plan(
        options: TepRunOptions,
        host: TepHostPlatform = .current,
        runner: any TepCommandRunner = FoundationCommandRunner()
    ) throws -> TepRunPlan {
        switch options.targetOS {
        case .android:
            let project = try TepAndroidProject.find(packagePath: options.packagePath, given: options.projectDir)
            let product = options.product ?? project.product ?? "TepApp"
            let applicationID = options.applicationID ?? project.applicationID ?? "dev.tepui.demo"
            let pkgOptions = TepPackageOptions(
                targetOS: .android,
                arch: options.arch,
                format: .apk,
                configuration: options.configuration,
                product: product,
                appName: product,
                outputDir: options.outputDir,
                projectDir: project.directory,
                packagePath: options.packagePath,
                swiftToolchain: options.swiftToolchain,
                androidSigning: .debug,
                dryRun: options.dryRun
            )
            let pkgPlan = try TepPackagePlanner.plan(options: pkgOptions, host: host)
            let adb = discoverAdbPath(runner: runner)
            var adbPrefix: [String] = []
            if let serial = options.deviceSerial, !serial.isEmpty {
                adbPrefix += ["-s", serial]
            }

            let installCmd = TepPlannedCommand(
                executable: adb,
                arguments: adbPrefix + ["install", "-r", pkgPlan.outputArtifactPath],
                description: "Install APK onto Android device via adb"
            )

            var startArgs = adbPrefix + [
                "shell", "am", "start", "-W", "-S",
                "-n", "\(applicationID)/\(options.activityName)",
            ]
            if let session = options.sessionFactory, !session.isEmpty {
                startArgs += ["--es", "session", session]
            }
            let launchCmd = TepPlannedCommand(
                executable: adb,
                arguments: startArgs,
                description: "Launch \(applicationID)/\(options.activityName) on Android device"
            )
            return TepRunPlan(
                targetOS: .android,
                packagePlan: pkgPlan,
                packageOptions: pkgOptions,
                launchCommands: [installCmd, launchCmd]
            )

        case .macos, .linux:
            guard options.targetOS == host.os else {
                throw TepRunError.needsHost(options.targetOS)
            }
            let system = options.targetOS == .macos ? "macOS" : "Linux"
            var args = ["run", "-c", options.configuration]
            if options.packagePath != "." {
                args += ["--package-path", options.packagePath]
            }
            if let product = options.product { args.append(product) }
            let runCmd = TepPlannedCommand(
                executable: "swift",
                arguments: args,
                description: "Build and run \(options.product ?? "the app") on \(system)"
            )
            return TepRunPlan(
                targetOS: options.targetOS,
                packagePlan: nil,
                launchCommands: [runCmd]
            )

        default:
            throw TepRunError.unsupportedTarget(options.targetOS)
        }
    }
}
