import Foundation

/// The Gradle project that turns a package's dynamic library into an Android app.
public struct TepAndroidProject: Equatable, Sendable {
    public let directory: String
    public let applicationID: String?
    /// The Swift product the app loads, from `tepui.product` in its `gradle.properties`.
    public let product: String?

    /// The Gradle version for projects with a wrapper of ours: one the Android plugin works with.
    static let gradleVersion = "8.14.9"
    /// The first Android Gradle plugin releases that know Android 16, which Google Play requires, need it.
    static let androidPluginVersion = "8.13.2"

    public init(directory: String) {
        self.directory = directory
        func read(_ file: String) -> String {
            (try? String(contentsOfFile: "\(directory)/\(file)", encoding: .utf8)) ?? ""
        }
        func value(_ name: String, in text: String) -> String? {
            for line in text.split(whereSeparator: \.isNewline) {
                let parts = line.split(separator: "=", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
                if parts.count == 2, parts[0] == name { return parts[1].trimmingCharacters(in: CharacterSet(charactersIn: "\"")) }
            }
            return nil
        }
        applicationID = value("applicationId", in: read("app/build.gradle.kts"))
        product = value("tepui.product", in: read("gradle.properties"))
    }

    /// The project to use for the package at `packagePath`: the one given, else its `Android` folder,
    /// else this repository's demo.
    public static func find(packagePath: String, given: String? = nil) throws -> TepAndroidProject {
        if let given { return TepAndroidProject(directory: given) }
        for folder in ["Android", "Examples/AndroidDemo"] {
            let directory = packagePath == "." ? folder : "\(packagePath)/\(folder)"
            if FileManager.default.fileExists(atPath: "\(directory)/settings.gradle.kts") {
                return TepAndroidProject(directory: directory)
            }
        }
        throw TepPackageError.missingAndroidProjectDir
    }

    // MARK: Gradle

    private static func path(_ directory: String, _ file: String) -> String {
        URL(fileURLWithPath: directory).appendingPathComponent(file).standardizedFileURL.path
    }

    /// The command that builds the project: its own wrapper, which may have yet to be made, or `gradle`.
    static func gradleExecutable(for directory: String) -> String {
        let fm = FileManager.default
        let usesWrapper = fm.fileExists(atPath: path(directory, "gradlew"))
            || fm.fileExists(atPath: path(directory, "gradle/wrapper/gradle-wrapper.properties"))
        return usesWrapper ? path(directory, "gradlew") : "gradle"
    }

    /// Makes the wrapper with any installed Gradle, as its script and jar cannot be generated as text.
    static func prepareWrapper(
        in directory: String, environment: [String: String], runner: any TepCommandRunner, log: (String) -> Void
    ) throws {
        let fm = FileManager.default
        if let build = try? String(contentsOfFile: path(directory, "app/build.gradle.kts"), encoding: .utf8),
           build.contains("id(\"com.android.application\") version \"8.7.3\"") {
            log("""
                note: \(directory) was made by an older TepUI. In app/build.gradle.kts set the version of \
                com.android.application to \(androidPluginVersion), and compileSdk and targetSdk to 36; in \
                gradle/wrapper/gradle-wrapper.properties set Gradle to \(gradleVersion).
                """)
        }
        guard gradleExecutable(for: directory) != "gradle", !fm.fileExists(atPath: path(directory, "gradlew")) else { return }
        log("==> Setting up Gradle \(gradleVersion) for \(directory)")
        // In a folder of its own: the installed Gradle may be too new to load the project.
        let scratch = fm.temporaryDirectory.appendingPathComponent("tepui-gradle-\(UUID().uuidString)").path
        try fm.createDirectory(atPath: scratch, withIntermediateDirectories: true)
        defer { try? fm.removeItem(atPath: scratch) }
        try Data().write(to: URL(fileURLWithPath: "\(scratch)/settings.gradle.kts"))
        let result = runner.run(
            executable: "gradle",
            arguments: ["--no-daemon", "-q", "-p", scratch, "wrapper", "--gradle-version", gradleVersion],
            environment: environment
        )
        guard result.succeeded else {
            throw TepPackageError.missingRequiredTool(
                "Gradle is needed once to set up \(directory) (for example `brew install gradle`), or open that folder in Android Studio. \(result.stderr)"
            )
        }
        for file in ["gradlew", "gradlew.bat", "gradle/wrapper/gradle-wrapper.jar", "gradle/wrapper/gradle-wrapper.properties"] {
            let target = path(directory, file)
            try fm.createDirectory(
                at: URL(fileURLWithPath: target).deletingLastPathComponent(), withIntermediateDirectories: true
            )
            if fm.fileExists(atPath: target) { try fm.removeItem(atPath: target) }
            try fm.copyItem(atPath: "\(scratch)/\(file)", toPath: target)
        }
    }

    /// Puts the resource bundles built next to `library` into the app, which unpacks them when it starts.
    static func stageResources(besides library: String, in directory: String, log: (String) -> Void) throws {
        let fm = FileManager.default
        func isBundle(_ name: String) -> Bool { name.hasSuffix(".resources") || name.hasSuffix(".bundle") }
        let assets = "\(directory)/app/src/main/assets"
        for old in (try? fm.contentsOfDirectory(atPath: assets)) ?? [] where isBundle(old) {
            try fm.removeItem(atPath: "\(assets)/\(old)")
        }
        let products = URL(fileURLWithPath: library).deletingLastPathComponent().path
        let bundles = ((try? fm.contentsOfDirectory(atPath: products)) ?? []).filter(isBundle)
        guard !bundles.isEmpty else { return }
        try fm.createDirectory(atPath: assets, withIntermediateDirectories: true)
        for bundle in bundles { try fm.copyItem(atPath: "\(products)/\(bundle)", toPath: "\(assets)/\(bundle)") }
        log("==> Staged \(bundles.count) resource bundle(s) into \(assets)")
    }

    // MARK: Toolchain

    /// The swiftly toolchain that matches the installed Android SDK, on a Mac: Xcode's own Swift
    /// cannot read the SDK's modules, being another build of the compiler.
    static func matchingToolchain(host: TepHostPlatform, runner: any TepCommandRunner) -> String? {
        guard host.os == .macos, runner.run(executable: "swiftly", arguments: ["--version"], environment: [:]).succeeded else {
            return nil
        }
        return swiftSDKs(runner: runner).first?.split(separator: "-").dropFirst().first.map(String.init)
    }

    /// The installed Swift SDKs for Android, newest first.
    private static func swiftSDKs(runner: any TepCommandRunner) -> [String] {
        runner.run(executable: "swift", arguments: ["sdk", "list"], environment: [:]).stdout
            .split(whereSeparator: \.isWhitespace).map(String.init)
            .filter { $0.hasSuffix("_android") && $0.hasPrefix("swift-") }
            .sorted { $0.compare($1, options: .numeric) == .orderedDescending }
    }

    /// The Swift runtime libraries for one architecture (`name` is `swift-aarch64` or `swift-x86_64`)
    /// in the SDK for `toolchain`, else the newest. Swift knows where SwiftPM keeps its SDKs, which
    /// depends on the system and on `XDG_CONFIG_HOME`.
    static func swiftRuntimeDirectory(named name: String, toolchain: String?, runner: any TepCommandRunner) -> String? {
        let sdks = swiftSDKs(runner: runner)
        let matching = sdks.filter { sdk in toolchain.map { sdk.hasPrefix("swift-\($0)-") } ?? true }
        for sdk in matching + sdks {
            let configuration = runner.run(
                executable: "swift", arguments: ["sdk", "configure", "--show-configuration", sdk], environment: [:]
            ).stdout
            for line in configuration.split(whereSeparator: \.isNewline) where line.hasPrefix("swiftResourcesPath: ") {
                // Of one of the SDK's architectures; the others are next to it.
                let path = line.dropFirst("swiftResourcesPath: ".count).trimmingCharacters(in: .whitespaces)
                let folder = URL(fileURLWithPath: path).deletingLastPathComponent().path + "/\(name)/android"
                if FileManager.default.fileExists(atPath: folder) { return folder }
            }
        }
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let config = runner.environmentValue(for: "XDG_CONFIG_HOME").flatMap { $0.isEmpty ? nil : $0 } ?? "\(home)/.config"
        for root in ["\(home)/Library/org.swift.swiftpm", "\(home)/.swiftpm", "\(config)/swiftpm"].map({ "\($0)/swift-sdks" }) {
            let bundles = (try? FileManager.default.contentsOfDirectory(atPath: root)) ?? []
            for bundle in bundles.sorted(by: >) {
                let folder = "\(root)/\(bundle)/swift-android/swift-resources/usr/lib/\(name)/android"
                if FileManager.default.fileExists(atPath: folder) { return folder }
            }
        }
        return nil
    }

    // MARK: Scaffolding

    /// `id` as an Android application id: dot-separated Java identifiers.
    static func applicationID(from id: String) -> String {
        id.split(separator: ".").map { part in
            let name = String(part.map { $0.isASCII && ($0.isLetter || $0.isNumber) ? $0 : "_" })
            return name.first?.isLetter == true ? name : "a\(name)"
        }.joined(separator: ".")
    }

    /// The project's files, for an app that loads `product`.
    static func files(
        name: String, product: String, bundleID: String, root: String, tepuiPath: String?, hasIcon: Bool = false,
        urlScheme: String? = nil, opens: [String] = []
    ) -> [TepPackageFileWrite] {
        let id = applicationID(from: bundleID)
        let local = tepuiPath.map { URL(fileURLWithPath: $0).standardizedFileURL.path }
        let candidates = (local.map { ["\"\($0)\""] } ?? []) + ["\"../.build/checkouts/TepUI\""]
        let settings = """
        pluginManagement {
            repositories {
                google()
                mavenCentral()
                gradlePluginPortal()
            }
        }

        dependencyResolutionManagement {
            repositoriesMode.set(RepositoriesMode.FAIL_ON_PROJECT_REPOS)
            repositories {
                google()
                mavenCentral()
            }
        }

        rootProject.name = "\(name)"
        include(":app")

        // TepUI's Android library is part of its Swift package, which SwiftPM has downloaded.
        val tepui = listOfNotNull(
            providers.gradleProperty("tepuiCheckout").orNull,
            \(candidates.joined(separator: ",\n    ")),
        ).map { file("$it/Sources/TepAndroid/Android") }.firstOrNull { it.isDirectory }
            ?: error("TepUI is not downloaded yet. Run `swift package resolve` in the folder above, or `tepui run --target android`.")
        includeBuild(tepui)
        """
        let build = """
        plugins {
            id("com.android.application") version "\(androidPluginVersion)"
            id("org.jetbrains.kotlin.android") version "2.1.21"
        }

        android {
            namespace = "\(id)"
            compileSdk = 36

            defaultConfig {
                applicationId = "\(id)"
                minSdk = 28
                targetSdk = 36
                // `tepui package --build-number --version` give these. Google Play wants a higher code each time.
                versionCode = providers.gradleProperty("tepui.versionCode").orNull?.toInt() ?: 1
                versionName = providers.gradleProperty("tepui.versionName").orNull ?: "1.0"
                ndk {
                    // Names in the crash reports of Google Play. They are not part of the download.
                    debugSymbolLevel = "SYMBOL_TABLE"
                    // Those that `tepui` has just built.
                    abiFilters += providers.gradleProperty("tepuiAbis").orNull?.split(",") ?: listOf("arm64-v8a", "x86_64")
                }
            }

            // Given by `tepui package --keystore`, or set these yourself.
            val keystore = providers.gradleProperty("tepui.keystore").orNull
            if (keystore != null) {
                signingConfigs.create("release") {
                    storeFile = file(keystore)
                    storePassword = System.getenv("TEPUI_KEYSTORE_PASSWORD")
                    keyAlias = providers.gradleProperty("tepui.keyAlias").orNull
                    keyPassword = System.getenv("TEPUI_KEY_PASSWORD") ?: storePassword
                }
            }

            buildTypes {
                release {
                    signingConfig = signingConfigs.findByName("release")
                        // `tepui run -c release`, for a device of your own.
                        ?: signingConfigs.getByName("debug").takeIf { providers.gradleProperty("tepui.debugSigned").isPresent }
                    isMinifyEnabled = true
                    isShrinkResources = true
                    proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"))
                }
            }

            compileOptions {
                sourceCompatibility = JavaVersion.VERSION_17
                targetCompatibility = JavaVersion.VERSION_17
            }

            kotlinOptions {
                jvmTarget = "17"
            }
        }

        dependencies {
            implementation("dev.tepui:tepui-android:0.1.0")
        }
        """
        let label = [("&", "&amp;"), ("<", "&lt;"), ("\"", "&quot;"), ("'", "\\'")]
            .reduce(name) { $0.replacingOccurrences(of: $1.0, with: $1.1) }
        let links = urlScheme.map { """

                    <intent-filter>
                        <action android:name="android.intent.action.VIEW" />
                        <category android:name="android.intent.category.DEFAULT" />
                        <category android:name="android.intent.category.BROWSABLE" />
                        <data android:scheme="\($0)" />
                    </intent-filter>
        """ } ?? ""
        let documents = opens.isEmpty ? "" : """

                    <intent-filter>
                        <action android:name="android.intent.action.VIEW" />
                        <category android:name="android.intent.category.DEFAULT" />
                        <data android:scheme="content" />
        \(opens.map { "                <data android:mimeType=\"\($0)\" />" }.joined(separator: "\n"))
                    </intent-filter>
        """
        let manifest = """
        <manifest xmlns:android="http://schemas.android.com/apk/res/android">
            <uses-permission android:name="android.permission.INTERNET" />
            <application
                android:label="\(label)"\(hasIcon ? "\n        android:icon=\"@mipmap/ic_launcher\"" : "")
                android:supportsRtl="true"
                android:theme="@android:style/Theme.Material.Light.NoActionBar">
                <activity
                    android:name=".MainActivity"
                    android:configChanges="density|fontScale|keyboard|keyboardHidden|layoutDirection|navigation|orientation|screenLayout|screenSize|smallestScreenSize|uiMode"
                    android:exported="true"
                    android:launchMode="singleTop">
                    <intent-filter>
                        <action android:name="android.intent.action.MAIN" />
                        <category android:name="android.intent.category.LAUNCHER" />
                    </intent-filter>\(links)\(documents)
                </activity>
            </application>
        </manifest>
        """
        let activity = """
        package \(id)

        import dev.tepui.android.TepActivity

        /** Shows the interface that the Swift library \(product) starts. */
        class MainActivity : TepActivity() {
            override val libraryName = "\(product)"
        }
        """
        let properties = """
        android.useAndroidX=true
        org.gradle.jvmargs=-Xmx2048m
        # The Swift product that `tepui run` and `tepui package` build for this app.
        tepui.product=\(product)
        """
        let wrapper = """
        distributionBase=GRADLE_USER_HOME
        distributionPath=wrapper/dists
        distributionUrl=https\\://services.gradle.org/distributions/gradle-\(gradleVersion)-bin.zip
        zipStoreBase=GRADLE_USER_HOME
        zipStorePath=wrapper/dists
        """
        let ignored = """
        .gradle/
        .kotlin/
        build/
        local.properties
        # Put here by `tepui`.
        app/src/main/jniLibs/
        app/src/main/assets/*.bundle/
        app/src/main/assets/*.resources/
        """
        // The icon fills the part of an adaptive icon that shows; the rest is for motion effects.
        let icon = """
        <?xml version="1.0" encoding="utf-8"?>
        <adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
            <background android:drawable="@android:color/white" />
            <foreground>
                <inset android:drawable="@drawable/app_icon" android:inset="16.67%" />
            </foreground>
        </adaptive-icon>
        """
        let folder = "\(root)/Android"
        let sources = "\(folder)/app/src/main"
        return [
            ("\(folder)/settings.gradle.kts", settings),
            ("\(folder)/gradle.properties", properties),
            ("\(folder)/gradle/wrapper/gradle-wrapper.properties", wrapper),
            ("\(folder)/.gitignore", ignored),
            ("\(folder)/app/build.gradle.kts", build),
            ("\(sources)/AndroidManifest.xml", manifest),
            (hasIcon ? "\(sources)/res/mipmap-anydpi/ic_launcher.xml" : "", icon),
            ("\(sources)/kotlin/\(id.replacingOccurrences(of: ".", with: "/"))/MainActivity.kt", activity),
        ].filter { !$0.0.isEmpty }.map { TepPackageFileWrite(path: $0.0, contents: $0.1 + "\n") }
    }

    // MARK: Existing packages

    struct Package {
        let name: String
        let dynamicLibraries: [String]
        /// Where TepUI is, if the package refers to a local copy.
        let tepuiPath: String?

        init?(path: String, runner: any TepCommandRunner) {
            let result = runner.run(
                executable: "swift", arguments: ["package", "--package-path", path, "dump-package"], environment: [:]
            )
            guard let json = try? JSONSerialization.jsonObject(with: Data(result.stdout.utf8)) as? [String: Any],
                  let name = json["name"] as? String else { return nil }
            self.name = name
            dynamicLibraries = (json["products"] as? [[String: Any]] ?? []).compactMap { product in
                let kinds = (product["type"] as? [String: Any])?["library"] as? [String]
                return kinds == ["dynamic"] ? product["name"] as? String : nil
            }
            tepuiPath = (json["dependencies"] as? [[String: Any]] ?? [])
                .flatMap { $0["fileSystem"] as? [[String: Any]] ?? [] }.compactMap { $0["path"] as? String }
                .first { FileManager.default.fileExists(atPath: "\($0)/Sources/TepAndroid/Android") }
        }
    }

    enum AddError: Error, CustomStringConvertible {
        case noPackage(String)
        case exists(String)
        case noLibrary(name: String)
        case severalLibraries([String])
        case badIcon(String)

        var description: String {
            switch self {
            case .noPackage(let path): "There is no Swift package in \(path)."
            case .exists(let path): "\(path) already exists (pass --force to overwrite its files)."
            case .severalLibraries(let names): "Say which library starts the app, with --product: \(names.joined(separator: ", "))."
            case .badIcon(let path): "\(path) is not a PNG image."
            case .noLibrary(let name):
                """
                \(name) has no dynamic library for the Android app to load. Add one to Package.swift:

                    products: [.library(name: "\(name)Bridge", type: .dynamic, targets: ["\(name)Bridge"])],
                    targets: [.target(name: "\(name)Bridge", dependencies: [
                        "<your views' target>",
                        .product(name: "TepCore", package: "TepUI", condition: .when(platforms: [.android])),
                        .product(name: "TepAndroid", package: "TepUI", condition: .when(platforms: [.android])),
                    ])]

                and Sources/\(name)Bridge/Bridge.swift:

                    #if os(Android)
                    import TepAndroid
                    import TepCore
                    import <your views' target>

                    @_cdecl("tepui_app_create_android_session")
                    public func tepui_app_create_android_session() -> UInt64 {
                        TepUIThread.withUIThread {
                            TepAndroidSessionRegistry.shared.createAppSession(MyApp())
                        } ?? 0
                    }
                    #endif

                Then run this again.
                """
            }
        }
    }

    /// Adds an `Android` folder to an existing package and returns the files written.
    static func add(
        toPackageAt path: String, product: String?, name: String?, bundleID: String?, icon: String?, urlScheme: String? = nil,
        opens: [String] = [], force: Bool,
        runner: any TepCommandRunner
    ) throws -> [String] {
        let fm = FileManager.default
        guard let package = Package(path: path, runner: runner) else { throw AddError.noPackage(path) }
        let given = product != nil
        let folder = "\(path)/Android"
        if !force, fm.fileExists(atPath: folder) { throw AddError.exists(folder) }
        let libraries = package.dynamicLibraries
        guard !libraries.isEmpty, let product = product ?? libraries.first else { throw AddError.noLibrary(name: package.name) }
        guard libraries.contains(product), libraries.count == 1 || given else { throw AddError.severalLibraries(libraries) }
        if let icon, pngWidth(icon) == nil { throw AddError.badIcon(icon) }
        let icon = icon ?? appIcon(in: path)
        let name = name ?? package.name
        let id = bundleID ?? "dev.tepui.\(TepInitOptions.sanitizeIdentifier(name).lowercased())"
        let files = files(
            name: name, product: product, bundleID: id, root: path, tepuiPath: package.tepuiPath, hasIcon: icon != nil,
            urlScheme: urlScheme, opens: opens
        )
        for file in files {
            let url = URL(fileURLWithPath: file.path)
            try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(file.contents.utf8).write(to: url)
        }
        guard let icon else { return files.map(\.path) }
        let target = URL(fileURLWithPath: "\(folder)/app/src/main/res/drawable-nodpi/app_icon.png")
        try fm.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(contentsOf: URL(fileURLWithPath: icon)).write(to: target)
        return files.map(\.path) + ["\(folder)/app/src/main/res/drawable-nodpi/app_icon.png (from \(icon))"]
    }

    /// The width of a PNG file in pixels.
    static func pngWidth(_ path: String) -> Int? {
        guard let file = FileHandle(forReadingAtPath: path), let head = try? file.read(upToCount: 24),
              head.count == 24, head.prefix(8).elementsEqual([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]) else { return nil }
        return head.dropFirst(16).prefix(4).reduce(0) { $0 << 8 | Int($1) }
    }

    /// The largest image of the first `AppIcon` in the package's asset catalogs.
    static func appIcon(in path: String) -> String? {
        guard let files = FileManager.default.enumerator(atPath: path) else { return nil }
        var icons: [String] = []
        for case let file as String in files {
            let name = URL(fileURLWithPath: file).lastPathComponent
            if name == ".build" || name == "node_modules" || name == "build" { files.skipDescendants() }
            if file.hasSuffix(".appiconset") { icons.append("\(path)/\(file)") }
        }
        let set = icons.sorted().first { $0.hasSuffix("/AppIcon.appiconset") } ?? icons.sorted().first
        guard let set, let images = try? FileManager.default.contentsOfDirectory(atPath: set) else { return nil }
        return images.sorted().map { "\(set)/\($0)" }.compactMap { file in pngWidth(file).map { (file, $0) } }
            .max { $0.1 < $1.1 }?.0
    }
}
