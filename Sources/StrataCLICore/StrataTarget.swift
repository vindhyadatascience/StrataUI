import Foundation

/// Supported target operating systems in the StrataUI cross-platform build matrix.
public enum StrataTargetOS: String, CaseIterable, Equatable, Hashable, Sendable, Codable {
    case windows
    case linux
    case macos
    case ios
    case iosSimulator = "ios-simulator"
    case android

    public var isApple: Bool {
        switch self {
        case .macos, .ios, .iosSimulator: return true
        case .windows, .linux, .android: return false
        }
    }

    public var defaultArch: StrataArch {
        switch self {
        case .windows: return .x86_64
        case .linux: return .x86_64
        case .macos: return .arm64
        case .ios: return .arm64
        case .iosSimulator: return .arm64
        case .android: return .arm64
        }
    }

    public var supportedArchitectures: [StrataArch] {
        switch self {
        case .windows: return [.x86_64, .arm64]
        case .linux: return [.x86_64, .arm64]
        case .macos: return [.arm64, .x86_64, .universal]
        case .ios: return [.arm64]
        case .iosSimulator: return [.arm64, .x86_64]
        case .android: return [.arm64, .x86_64]
        }
    }

    public var defaultPackageFormat: String {
        switch self {
        case .windows: return "nsis"
        case .linux: return "deb/appimage"
        case .macos: return "app/dmg"
        case .ios: return "ipa"
        case .iosSimulator: return "app"
        case .android: return "apk/aab"
        }
    }

    public static func parse(_ raw: String) -> StrataTargetOS? {
        switch raw.lowercased() {
        case "windows", "win", "winui": return .windows
        case "linux", "gtk", "gtk4": return .linux
        case "macos", "mac", "osx": return .macos
        case "ios", "iphoneos": return .ios
        case "ios-simulator", "iossimulator", "iphonesimulator", "simulator": return .iosSimulator
        case "android": return .android
        default: return nil
        }
    }
}

/// Supported CPU architectures across the StrataUI target matrix.
public enum StrataArch: String, CaseIterable, Equatable, Hashable, Sendable, Codable {
    case arm64
    case x86_64
    case universal

    public static func parse(_ raw: String) -> StrataArch? {
        switch raw.lowercased() {
        case "arm64", "aarch64", "arm64-v8a": return .arm64
        case "x86_64", "x64", "amd64": return .x86_64
        case "universal", "fat", "all": return .universal
        default: return nil
        }
    }
}

/// Host machine OS and CPU architecture detected at runtime (injectable for tests).
public struct StrataHostPlatform: Equatable, Hashable, Sendable, Codable {
    public let os: StrataTargetOS
    public let arch: StrataArch

    public init(os: StrataTargetOS, arch: StrataArch) {
        self.os = os
        self.arch = arch
    }

    public static var current: StrataHostPlatform {
        let hostOS: StrataTargetOS
        #if os(macOS)
        hostOS = .macos
        #elseif os(Windows)
        hostOS = .windows
        #elseif os(Linux)
        hostOS = .linux
        #elseif os(Android)
        hostOS = .android
        #else
        hostOS = .linux
        #endif

        let hostArch: StrataArch
        #if arch(arm64)
        hostArch = .arm64
        #else
        hostArch = .x86_64
        #endif

        return StrataHostPlatform(os: hostOS, arch: hostArch)
    }
}

/// Concrete target descriptor representing one entry in the 11-triple StrataUI matrix.
public struct StrataTargetSpec: Equatable, Hashable, Sendable, Codable {
    public let os: StrataTargetOS
    public let arch: StrataArch
    public let swiftTriple: String
    public let swiftSDKID: String?
    public let abiName: String
    public let packageFormat: String

    public init(
        os: StrataTargetOS,
        arch: StrataArch,
        swiftTriple: String,
        swiftSDKID: String?,
        abiName: String,
        packageFormat: String
    ) {
        self.os = os
        self.arch = arch
        self.swiftTriple = swiftTriple
        self.swiftSDKID = swiftSDKID
        self.abiName = abiName
        self.packageFormat = packageFormat
    }

    /// The full 11-triple StrataUI cross-platform matrix (x86_64 + arm64 across
    /// Windows, Linux, macOS, iOS device + Simulator, and Android).
    public static let fullMatrix: [StrataTargetSpec] = [
        StrataTargetSpec(
            os: .windows,
            arch: .x86_64,
            swiftTriple: "x86_64-unknown-windows-msvc",
            swiftSDKID: "x86_64-unknown-windows-msvc",
            abiName: "win-x64",
            packageFormat: "nsis"
        ),
        StrataTargetSpec(
            os: .windows,
            arch: .arm64,
            swiftTriple: "aarch64-unknown-windows-msvc",
            swiftSDKID: "aarch64-unknown-windows-msvc",
            abiName: "win-arm64",
            packageFormat: "nsis"
        ),
        StrataTargetSpec(
            os: .linux,
            arch: .x86_64,
            swiftTriple: "x86_64-unknown-linux-gnu",
            swiftSDKID: "x86_64-swift-linux-musl",
            abiName: "linux-x86_64",
            packageFormat: "deb/appimage"
        ),
        StrataTargetSpec(
            os: .linux,
            arch: .arm64,
            swiftTriple: "aarch64-unknown-linux-gnu",
            swiftSDKID: "aarch64-swift-linux-musl",
            abiName: "linux-arm64",
            packageFormat: "deb/appimage"
        ),
        StrataTargetSpec(
            os: .macos,
            arch: .arm64,
            swiftTriple: "arm64-apple-macosx",
            swiftSDKID: nil,
            abiName: "macos-arm64",
            packageFormat: "app/dmg"
        ),
        StrataTargetSpec(
            os: .macos,
            arch: .x86_64,
            swiftTriple: "x86_64-apple-macosx",
            swiftSDKID: nil,
            abiName: "macos-x86_64",
            packageFormat: "app/dmg"
        ),
        StrataTargetSpec(
            os: .ios,
            arch: .arm64,
            swiftTriple: "arm64-apple-ios",
            swiftSDKID: nil,
            abiName: "ios-arm64",
            packageFormat: "ipa"
        ),
        StrataTargetSpec(
            os: .iosSimulator,
            arch: .arm64,
            swiftTriple: "arm64-apple-ios-simulator",
            swiftSDKID: nil,
            abiName: "ios-sim-arm64",
            packageFormat: "app"
        ),
        StrataTargetSpec(
            os: .iosSimulator,
            arch: .x86_64,
            swiftTriple: "x86_64-apple-ios-simulator",
            swiftSDKID: nil,
            abiName: "ios-sim-x86_64",
            packageFormat: "app"
        ),
        StrataTargetSpec(
            os: .android,
            arch: .arm64,
            swiftTriple: "aarch64-unknown-linux-android28",
            swiftSDKID: "aarch64-unknown-linux-android28",
            abiName: "arm64-v8a",
            packageFormat: "apk/aab"
        ),
        StrataTargetSpec(
            os: .android,
            arch: .x86_64,
            swiftTriple: "x86_64-unknown-linux-android28",
            swiftSDKID: "x86_64-unknown-linux-android28",
            abiName: "x86_64",
            packageFormat: "apk/aab"
        ),
    ]

    public static func resolve(os: StrataTargetOS, arch: StrataArch) -> [StrataTargetSpec] {
        if arch == .universal {
            switch os {
            case .macos:
                return fullMatrix.filter { $0.os == .macos }
            case .iosSimulator:
                return fullMatrix.filter { $0.os == .iosSimulator }
            case .android:
                return fullMatrix.filter { $0.os == .android }
            case .windows:
                return fullMatrix.filter { $0.os == .windows }
            case .linux:
                return fullMatrix.filter { $0.os == .linux }
            case .ios:
                return fullMatrix.filter { $0.os == .ios }
            }
        }
        return fullMatrix.filter { $0.os == os && $0.arch == arch }
    }

    public func isNative(on host: StrataHostPlatform) -> Bool {
        os == host.os && arch == host.arch
    }
}
