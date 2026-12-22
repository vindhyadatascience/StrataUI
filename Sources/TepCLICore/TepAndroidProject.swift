import Foundation

/// The Gradle project that turns a package's dynamic library into an Android app.
public struct TepAndroidProject: Equatable, Sendable {
    public let directory: String
    public let applicationID: String?
    /// The Swift product the app loads, from `tepui.product` in its `gradle.properties`.
    public let product: String?

    /// The Gradle version for projects with a wrapper of ours: one the Android plugin works with.
    static let gradleVersion = "8.10.2"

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

    static func files(name: String, bundleID: String, root: String, tepuiPath: String?) -> [TepPackageFileWrite] {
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
            id("com.android.application") version "8.7.3"
            id("org.jetbrains.kotlin.android") version "2.1.0"
        }

        android {
            namespace = "\(id)"
            compileSdk = 35

            defaultConfig {
                applicationId = "\(id)"
                minSdk = 28
                targetSdk = 35
                versionCode = 1
                versionName = "1.0"
                ndk {
                    // Those that `tepui` has just built.
                    abiFilters += providers.gradleProperty("tepuiAbis").orNull?.split(",") ?: listOf("arm64-v8a", "x86_64")
                }
            }

            buildTypes {
                release {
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
        let manifest = """
        <manifest xmlns:android="http://schemas.android.com/apk/res/android">
            <uses-permission android:name="android.permission.INTERNET" />
            <application
                android:label="\(name)"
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
                    </intent-filter>
                </activity>
            </application>
        </manifest>
        """
        let activity = """
        package \(id)

        import dev.tepui.android.TepActivity

        /** Shows the interface in Sources/\(name)Bridge. */
        class MainActivity : TepActivity() {
            override val libraryName = "\(name)Bridge"
        }
        """
        let properties = """
        android.useAndroidX=true
        org.gradle.jvmargs=-Xmx2048m
        # The Swift product that `tepui run` and `tepui package` build for this app.
        tepui.product=\(name)Bridge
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
        let folder = "\(root)/Android"
        let sources = "\(folder)/app/src/main"
        return [
            ("\(folder)/settings.gradle.kts", settings),
            ("\(folder)/gradle.properties", properties),
            ("\(folder)/gradle/wrapper/gradle-wrapper.properties", wrapper),
            ("\(folder)/.gitignore", ignored),
            ("\(folder)/app/build.gradle.kts", build),
            ("\(sources)/AndroidManifest.xml", manifest),
            ("\(sources)/kotlin/\(id.replacingOccurrences(of: ".", with: "/"))/MainActivity.kt", activity),
        ].map { TepPackageFileWrite(path: $0.0, contents: $0.1 + "\n") }
    }
}
