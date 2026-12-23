// swift-tools-version: 6.2
import Foundation
import PackageDescription

let here = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
func exists(_ path: String) -> Bool { FileManager.default.fileExists(atPath: here.appendingPathComponent(path).path) }

// The libraries that setup.sh made. A computer has only those that it can build for.
var libraries: [Target] = [], links: [Target.Dependency] = []
if exists("Binaries/wgpu.artifactbundle") {
    libraries.append(.binaryTarget(name: "wgpu", path: "Binaries/wgpu.artifactbundle"))
    links.append(.target(name: "wgpu", condition: .when(platforms: [.linux, .android, .windows])))
}
if exists("Binaries/wgpuApple.xcframework") {
    libraries.append(.binaryTarget(name: "wgpuApple", path: "Binaries/wgpuApple.xcframework"))
    links.append(.target(name: "wgpuApple", condition: .when(platforms: [.macOS, .iOS])))
}
if libraries.isEmpty { fatalError("Run Packages/TepWebGPU/setup.sh first, which downloads wgpu-native.") }

// TepUI's folder, whose name SwiftPM uses for the package.
let tepui = here.deletingLastPathComponent().deletingLastPathComponent()
let others: TargetDependencyCondition? = .when(platforms: [.linux, .android, .windows])

let package = Package(
    name: "TepWebGPU",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [.library(name: "TepWebGPU", targets: ["TepWebGPU"])],
    dependencies: [.package(path: "../..")],
    targets: libraries + [
        .target(name: "CWebGPU", dependencies: links, linkerSettings: [
            .linkedLibrary("android", .when(platforms: [.android])), .linkedLibrary("log", .when(platforms: [.android])),
            .linkedLibrary("m", .when(platforms: [.linux])),
            .linkedFramework("Metal", .when(platforms: [.macOS, .iOS])), .linkedFramework("QuartzCore", .when(platforms: [.macOS, .iOS])),
        ]),
        .target(name: "TepWebGPU", dependencies: [
            "CWebGPU",
            .product(name: "TepUI", package: tepui.lastPathComponent, condition: others),
            .product(name: "TepGTK", package: tepui.lastPathComponent, condition: .when(platforms: [.linux])),
        ]),
        .testTarget(name: "TepWebGPUTests", dependencies: ["TepWebGPU"]),
    ]
)
