// swift-tools-version: 6.0
import Foundation
import PackageDescription
// The folder of libwgpu_native for the platform that is built: setup.sh prints it.
let lib = ProcessInfo.processInfo.environment["WGPU_LIB"] ?? "/run-setup.sh-first"
let package = Package(name: "TepWebGPU", platforms: [.macOS(.v14), .iOS(.v17)], products: [.library(name: "TepWebGPU", targets: ["TepWebGPU"])], targets: [
    .target(name: "CWebGPU"),
    .target(name: "TepWebGPU", dependencies: ["CWebGPU"], linkerSettings: [
        .unsafeFlags(["-L\(lib)", "-lwgpu_native"]),
        .linkedFramework("Metal", .when(platforms: [.macOS])), .linkedFramework("QuartzCore", .when(platforms: [.macOS])),
        .linkedFramework("CoreGraphics", .when(platforms: [.macOS])), .linkedFramework("Foundation", .when(platforms: [.macOS])),
        .linkedLibrary("android", .when(platforms: [.android])), .linkedLibrary("log", .when(platforms: [.android])),
    ]),
    .executableTarget(name: "gpucheck", dependencies: ["TepWebGPU"]),
])
