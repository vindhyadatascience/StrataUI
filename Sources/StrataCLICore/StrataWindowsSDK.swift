import Foundation

// MARK: - SE-0387 v4 Windows Swift Cross-Compilation SDK Bundle Generator (x86_64 + arm64)

public struct StrataWindowsSDKConfig: Equatable, Sendable {
    public var bundleID: String
    public var swiftVersion: String
    public var architectures: [StrataArch]
    public var outputDirectory: String
    public var swiftWindowsResourcesRoot: String?

    public init(
        bundleID: String = "strata-windows-swift-sdk",
        swiftVersion: String = StrataSDKCatalog.defaultSwiftVersion,
        architectures: [StrataArch] = [.x86_64, .arm64],
        outputDirectory: String = "dist/windows-sdk",
        swiftWindowsResourcesRoot: String? = nil
    ) {
        self.bundleID = bundleID
        self.swiftVersion = swiftVersion
        self.architectures = architectures.filter { $0 == .x86_64 || $0 == .arm64 }
        self.outputDirectory = outputDirectory
        self.swiftWindowsResourcesRoot = swiftWindowsResourcesRoot
    }
}

public struct StrataWindowsSDKBundleResult: Equatable, Sendable {
    public let bundlePath: String
    public let triples: [String]
    public let writtenFiles: [String]
}

public enum StrataWindowsSDKBuilder {
    public static func triple(for arch: StrataArch) -> String {
        switch arch {
        case .arm64: return "aarch64-unknown-windows-msvc"
        default: return "x86_64-unknown-windows-msvc"
        }
    }

    public static func xwinArch(for arch: StrataArch) -> String {
        switch arch {
        case .arm64: return "aarch64"
        default: return "x86_64"
        }
    }

    public static func renderInfoJSON(bundleID: String, version: String) -> String {
        """
        {
          "schemaVersion": "1.0",
          "artifacts": {
            "\(bundleID)": {
              "type": "swiftSDK",
              "version": "\(version)",
              "variants": [
                {
                  "path": "swift-windows"
                }
              ]
            }
          }
        }
        """
    }

    public static func renderSwiftSDKJSON(architectures: [StrataArch]) -> String {
        let entries = architectures.map { arch -> String in
            let tripleStr = triple(for: arch)
            let archName = arch == .arm64 ? "aarch64" : "x86_64"
            return """
                "\(tripleStr)": {
                  "sdkRootPath": "windows-sysroot",
                  "swiftResourcesPath": "swift-resources/usr/lib/swift-\(archName)",
                  "swiftStaticResourcesPath": "swift-resources/usr/lib/swift_static-\(archName)",
                  "toolsetPaths": [ "toolset-\(archName).json" ]
                }
            """
        }.joined(separator: ",\n")

        return """
        {
          "schemaVersion": "4.0",
          "targetTriples": {
        \(entries)
          }
        }
        """
    }

    public static func renderToolsetJSON(for arch: StrataArch) -> String {
        let xwinDir = xwinArch(for: arch)
        return """
        {
          "schemaVersion": "1.0",
          "cCompiler": {
            "extraCLIOptions": [
              "-fms-extensions",
              "-fms-compatibility",
              "-Wno-nonportable-include-path"
            ]
          },
          "swiftCompiler": {
            "extraCLIOptions": [
              "-Xclang-linker", "-fuse-ld=lld",
              "-Xcc", "-Wno-nonportable-include-path",
              "-Xlinker", "/LIBPATH:windows-sysroot/crt/lib/\(xwinDir)",
              "-Xlinker", "/LIBPATH:windows-sysroot/sdk/lib/ucrt/\(xwinDir)",
              "-Xlinker", "/LIBPATH:windows-sysroot/sdk/lib/um/\(xwinDir)"
            ]
          },
          "linker": {
            "path": "lld-link",
            "extraCLIOptions": [
              "/OPT:REF",
              "/OPT:ICF"
            ]
          }
        }
        """
    }

    public static func renderSetupScript() -> String {
        """
        #!/usr/bin/env bash
        set -euo pipefail

        # Populates the local Windows CRT + WinSDK sysroot inside this installed Swift SDK bundle
        # using `xwin` (https://github.com/Jake-Shadle/xwin) so Microsoft's proprietary SDK headers
        # are downloaded directly under your local license acceptance rather than redistributed.

        SDK_DIR="$(cd "$(dirname "$0")" && pwd)"
        SYSROOT="$SDK_DIR/windows-sysroot"

        if ! command -v xwin >/dev/null 2>&1; then
          echo "ERROR: 'xwin' not found on PATH." >&2
          echo "Install via: cargo install --locked xwin  (or brew install xwin)" >&2
          exit 1
        fi

        echo "==> Fetching Windows CRT & SDK sysroot (x86_64 + aarch64) into $SYSROOT..."
        mkdir -p "$SYSROOT"
        xwin --accept-license --arch x86_64,aarch64 splat --preserve-ms-arch-notation --output "$SYSROOT"
        echo "==> Windows sysroot ready for x86_64-unknown-windows-msvc and aarch64-unknown-windows-msvc."
        """
    }

    /// Generates a spec-compliant SE-0387 v4 `.artifactbundle` directory on disk containing
    /// `info.json`, `swift-windows/swift-sdk.json`, per-arch `toolset-*.json`, placeholder
    /// resource/sysroot directories, and `setup-windows-sdk.sh`.
    public static func generateBundle(config: StrataWindowsSDKConfig) throws -> StrataWindowsSDKBundleResult {
        let fm = FileManager.default
        let bundlePath = "\(config.outputDirectory)/\(config.bundleID).artifactbundle"
        let sdkRoot = "\(bundlePath)/swift-windows"
        let sysrootDir = "\(sdkRoot)/windows-sysroot"

        try fm.createDirectory(atPath: sysrootDir, withIntermediateDirectories: true)

        var writtenFiles: [String] = []
        var triples: [String] = []

        func writeFile(_ path: String, _ content: String, executable: Bool = false) throws {
            let url = URL(fileURLWithPath: path)
            try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try (content + "\n").write(to: url, atomically: true, encoding: .utf8)
            if executable {
                #if !os(Windows)
                try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: path)
                #endif
            }
            writtenFiles.append(path)
        }

        try writeFile("\(bundlePath)/info.json", renderInfoJSON(bundleID: config.bundleID, version: config.swiftVersion))
        try writeFile("\(sdkRoot)/swift-sdk.json", renderSwiftSDKJSON(architectures: config.architectures))
        try writeFile("\(sdkRoot)/setup-windows-sdk.sh", renderSetupScript(), executable: true)

        for arch in config.architectures {
            let archName = arch == .arm64 ? "aarch64" : "x86_64"
            triples.append(triple(for: arch))
            try writeFile("\(sdkRoot)/toolset-\(archName).json", renderToolsetJSON(for: arch))
            try fm.createDirectory(atPath: "\(sdkRoot)/swift-resources/usr/lib/swift-\(archName)", withIntermediateDirectories: true)
            try fm.createDirectory(atPath: "\(sdkRoot)/swift-resources/usr/lib/swift_static-\(archName)", withIntermediateDirectories: true)
        }

        if let resourcesRoot = config.swiftWindowsResourcesRoot, fm.fileExists(atPath: resourcesRoot) {
            let dst = "\(sdkRoot)/swift-resources"
            if fm.fileExists(atPath: dst) {
                try fm.removeItem(atPath: dst)
            }
            try fm.copyItem(atPath: resourcesRoot, toPath: dst)
        }

        return StrataWindowsSDKBundleResult(
            bundlePath: bundlePath,
            triples: triples,
            writtenFiles: writtenFiles
        )
    }
}
