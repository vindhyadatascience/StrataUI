// swift-tools-version: 6.2
import Foundation
import PackageDescription

let includeSwiftUIShim: Bool = {
    #if !os(macOS) && !os(iOS) && !os(tvOS) && !os(watchOS) && !os(visionOS)
    return true
    #else
    return ProcessInfo.processInfo.environment["STRATA_SWIFTUI_SHIM"] == "1"
    #endif
}()

var strataGTKDependencies: [Target.Dependency] = ["StrataCore"]
#if os(Linux)
strataGTKDependencies.append(.target(name: "CGTK4Adwaita", condition: .when(platforms: [.linux])))
#endif

var dropInSampleDependencies: [Target.Dependency] = [
    .target(name: "StrataUI", condition: .when(platforms: [.android, .windows, .linux])),
]
var dropInSampleSwiftSettings: [SwiftSetting] = [
    .unsafeFlags(
        ["-module-alias", "SwiftUI=StrataUI"],
        .when(platforms: [.android, .windows, .linux])
    ),
]
var testDependencies: [Target.Dependency] = [
    "StrataCore",
    "StrataAdaptive",
    "StrataAndroid",
    "StrataWinUI",
    "StrataGTK",
    "StrataUI",
    "StrataCLICore",
    "DropInSwiftUISample",
]
#if !os(macOS) && !os(iOS) && !os(tvOS) && !os(watchOS) && !os(visionOS)
testDependencies.append("Combine") // the Combine shim; Apple hosts use real Combine
#endif

var packageTargets: [Target] = [
    // Platform-agnostic SwiftUI API surface, declarative-to-imperative reconciler,
    // state/observation tracking, layout solver, and headless MockBackend.
    .target(
        name: "StrataCore",
        dependencies: ["CStrataRuntimeShims"],
        path: "Sources/StrataCore"
    ),
    // Tiny C shim exposing the Swift runtime's non-trapping executor-isolation query, used by
    // `StrataUIThread` to reject off-thread C-ABI calls instead of crashing the host process.
    .target(
        name: "CStrataRuntimeShims",
        path: "Sources/CStrataRuntimeShims"
    ),
    // Shared Layer-2 Adaptive Foundation for StrataCore (Windows/Linux/Android/headless):
    // PlatformCapabilities, AdaptiveShell, AdaptiveTable, AdaptiveActionBar.
    .target(
        name: "StrataAdaptive",
        dependencies: ["StrataCore"],
        path: "Sources/StrataAdaptive"
    ),
    // Windows WinUI 3 backend (pure Swift via curated swift-winrt projections + C-ABI WinUI 3 host).
    .target(
        name: "StrataWinUI",
        dependencies: ["StrataCore"],
        path: "Sources/StrataWinUI",
        exclude: ["README.md", "WinUIHost", "include"]
    ),
    // Linux GTK4 + libadwaita backend (pure Swift via direct C interop).
    .target(
        name: "StrataGTK",
        dependencies: strataGTKDependencies,
        path: "Sources/StrataGTK",
        exclude: ["README.md"]
    ),
    // Android Jetpack Compose (Material 3) backend (native Swift via Swift SDK for Android + batched JNI).
    .target(
        name: "StrataAndroid",
        dependencies: ["StrataCore"],
        path: "Sources/StrataAndroid",
        exclude: ["README.md", "Android", "include"]
    ),
    // Unified cross-platform umbrella:
    // - Apple (iOS/iPadOS/macOS): re-exports real Apple SwiftUI + Apple-native Adaptive views
    // - Android: re-exports StrataCore + StrataAdaptive + StrataAndroid (or SkipFuseUI interop)
    // - Windows / Linux: re-exports StrataCore + StrataAdaptive + native desktop backend
    .target(
        name: "StrataUI",
        dependencies: [
            "StrataCore",
            "StrataAdaptive",
            .target(name: "StrataAndroid", condition: .when(platforms: [.android])),
            .target(name: "StrataWinUI", condition: .when(platforms: [.windows])),
            .target(name: "StrataGTK", condition: .when(platforms: [.linux])),
        ],
        path: "Sources/StrataUI"
    ),
    // Unmodified `import SwiftUI` sample target:
    // - Compiles against real Apple SwiftUI on macOS/iOS
    // - Compiles against StrataUI (via -module-alias SwiftUI=StrataUI) on Linux, Windows, and Android,
    //   including when cross-compiled from macOS with `--swift-sdk`.
    .target(
        name: "DropInSwiftUISample",
        dependencies: dropInSampleDependencies,
        path: "Examples/DropInSwiftUISample",
        swiftSettings: dropInSampleSwiftSettings
    ),
    .executableTarget(
        name: "CounterDemo",
        dependencies: ["StrataCore", "StrataAdaptive"],
        path: "Examples/CounterDemo"
    ),
    // Cross-platform toolchain manager & build CLI (`strata doctor`, `strata sdk`, `strata build`).
    .target(
        name: "StrataCLICore",
        path: "Sources/StrataCLICore"
    ),
    .executableTarget(
        name: "strata",
        dependencies: ["StrataCLICore"],
        path: "Sources/StrataCLI"
    ),
    // Live dynamic-library demo exporting C-ABI symbols (`strata_winui_*`, `strata_android_*`,
    // and `strata_demo_create_*`) for end-to-end P/Invoke (Windows) and JNI (Linux/Android) tests.
    .target(
        name: "StrataApp",
        dependencies: ["StrataCore", "StrataWinUI", "StrataAndroid"],
        path: "Examples/StrataNativeDemo"
    ),
    .testTarget(
        name: "StrataCoreTests",
        dependencies: testDependencies,
        path: "Tests/StrataCoreTests"
    ),
]

if includeSwiftUIShim {
    packageTargets.append(
        .target(
            name: "SwiftUI",
            dependencies: ["StrataUI"],
            path: "Sources/SwiftUIShim"
        )
    )
    // Combine drop-in: ObservableObject / @Published for files that `import Combine` (strata-7f4.2).
    packageTargets.append(
        .target(
            name: "Combine",
            dependencies: ["StrataCore"],
            path: "Sources/CombineShim"
        )
    )
}

#if os(Linux)
packageTargets.append(
    .systemLibrary(
        name: "CGTK4Adwaita",
        path: "Sources/CGTK4Adwaita",
        pkgConfig: "libadwaita-1",
        providers: [
            .apt(["libgtk-4-dev", "libadwaita-1-dev"]),
            .yum(["gtk4-devel", "libadwaita-devel"]),
        ]
    )
)
packageTargets.append(
    .executableTarget(
        name: "GTK4Demo",
        dependencies: ["DropInSwiftUISample", "StrataGTK"],
        path: "Examples/GTK4Demo"
    )
)
#endif

var packageProducts: [Product] = [
    .library(name: "StrataUI", targets: ["StrataUI"]),
    .library(name: "StrataCore", targets: ["StrataCore"]),
    .library(name: "StrataAdaptive", targets: ["StrataAdaptive"]),
    .library(name: "StrataWinUI", targets: ["StrataWinUI"]),
    .library(name: "StrataGTK", targets: ["StrataGTK"]),
    .library(name: "StrataAndroid", targets: ["StrataAndroid"]),
    .library(name: "StrataApp", type: .dynamic, targets: ["StrataApp", "StrataWinUI", "StrataAndroid"]),
    .executable(name: "strata", targets: ["strata"]),
]

if includeSwiftUIShim {
    packageProducts.append(.library(name: "SwiftUI", targets: ["SwiftUI"]))
    packageProducts.append(.library(name: "Combine", targets: ["Combine"]))
}

let package = Package(
    name: "StrataUI",
    platforms: [
        .macOS(.v14),
        .iOS(.v17),
    ],
    products: packageProducts,
    targets: packageTargets
)
