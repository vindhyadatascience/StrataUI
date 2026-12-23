// swift-tools-version: 6.2
import Foundation
import PackageDescription

// The folder of TepUI, whose name SwiftPM uses for the package.
let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../..").standardizedFileURL
let tepui = folder.lastPathComponent

let package = Package(
    name: "GPUDemo",
    platforms: [
        .macOS(.v14),
        .iOS(.v17),
    ],
    products: [
        .library(name: "GPUDemoUI", targets: ["GPUDemoUI"]),
        .library(name: "GPUDemoBridge", type: .dynamic, targets: ["GPUDemoBridge"]),
        .executable(name: "GPUDemo", targets: ["GPUDemo"]),
    ],
    dependencies: [
        .package(path: folder.path),
        .package(path: ".."),
    ],
    targets: [
        // 100% unmodified `import SwiftUI` shared UI module:
        // - Apple platforms compile directly against Apple's SwiftUI & Combine.
        // - Android, Windows, and Linux compile against TepUI & TepCombine via module aliases.
        .target(
            name: "GPUDemoUI",
            dependencies: [
                .product(name: "TepWebGPU", package: "WebGPU"),
                .product(name: "TepGTK", package: tepui, condition: .when(platforms: [.linux])),
                .product(name: "TepUI", package: tepui, condition: .when(platforms: [.android, .windows, .linux])),
                .product(name: "TepCombine", package: tepui, condition: .when(platforms: [.android, .windows, .linux])),
                .product(name: "TepSwiftData", package: tepui, condition: .when(platforms: [.android, .windows, .linux])),
                .product(name: "TepUniformTypeIdentifiers", package: tepui, condition: .when(platforms: [.android, .windows, .linux])),
                .product(name: "TepPhotosUI", package: tepui, condition: .when(platforms: [.android, .windows, .linux])),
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
            name: "GPUDemoBridge",
            dependencies: [
                "GPUDemoUI",
                .product(name: "TepCore", package: tepui, condition: .when(platforms: [.android, .windows, .linux])),
                .product(name: "TepAndroid", package: tepui, condition: .when(platforms: [.android, .linux])),
                .product(name: "TepWinUI", package: tepui, condition: .when(platforms: [.windows])),
            ]
        ),
        .executableTarget(
            name: "GPUDemo",
            dependencies: [
                "GPUDemoUI",
                .product(name: "TepUI", package: tepui, condition: .when(platforms: [.linux])),
                .product(name: "TepGTK", package: tepui, condition: .when(platforms: [.linux])),
            ],
            swiftSettings: [
                .unsafeFlags(["-module-alias", "SwiftUI=TepUI"], .when(platforms: [.linux])),
            ]
        ),
    ]
)
