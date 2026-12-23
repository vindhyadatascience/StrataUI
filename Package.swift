// swift-tools-version: 6.2
import Foundation
import CompilerPluginSupport
import PackageDescription

let includeSwiftUIShim: Bool = {
    #if !os(macOS) && !os(iOS) && !os(tvOS) && !os(watchOS) && !os(visionOS)
    return true
    #else
    return ProcessInfo.processInfo.environment["TEPUI_SWIFTUI_SHIM"] == "1"
    #endif
}()

// `#Preview` / `@Previewable` outside Apple platforms (strata-7f4.16): a macro plugin that expands
// to nothing and speaks the compiler's plugin protocol itself, so it needs no swift-syntax. Apple
// builds get the macros from SwiftUI.
var tepCoreDependencies: [Target.Dependency] = [
    "TepCombine",
    "CTepRuntimeShims",
    "TepUniformTypeIdentifiers",
    "TepCoreGraphics",
]
var tepCoreSwiftSettings: [SwiftSetting] = []
// On every platform, though Apple builds don't expand it in TepCore: with a condition, Xcode 27.2
// seems not to pass the plugin to TepSwiftData either (strata-wh7).
tepCoreDependencies.append("TepPreviewMacros")
if includeSwiftUIShim {
    tepCoreSwiftSettings.append(.define("TEPUI_PREVIEW_MACROS"))
} else {
    tepCoreSwiftSettings.append(
        .define("TEPUI_PREVIEW_MACROS", .when(platforms: [.android, .windows, .linux]))
    )
}

var tepGTKDependencies: [Target.Dependency] = ["TepCore"]
#if os(Linux)
tepGTKDependencies.append(.target(name: "CGTK4Adwaita", condition: .when(platforms: [.linux])))
#endif

var dropInSampleDependencies: [Target.Dependency] = [
    .target(name: "TepUI", condition: .when(platforms: [.android, .windows, .linux])),
    .target(name: "TepCombine", condition: .when(platforms: [.android, .windows, .linux])),
]
var dropInSampleSwiftSettings: [SwiftSetting] = [
    .unsafeFlags(
        ["-module-alias", "SwiftUI=TepUI", "-module-alias", "Combine=TepCombine"],
        .when(platforms: [.android, .windows, .linux])
    ),
]
var testDependencies: [Target.Dependency] = [
    "TepCore",
    "TepAdaptive",
    "TepAndroid",
    "TepWinUI",
    "TepGTK",
    "TepUI",
    "TepCLICore",
    "TepUniformTypeIdentifiers",
    "TepOSLog",
    "TepCoreGraphics",
    "TepWebKit",
    "TepCharts",
    "TepAVKit",
    "TepPhotosUI",
    "TepCoreLocation",
    "TepCoreMedia",
    "TepTipKit",
    "TepMapKit",
    "TepSwiftData",
    "TepPreviewMacros", // Xcode 27.2 doesn't find the plugin through TepSwiftData.
    "DropInSwiftUISample",
]
#if !os(macOS) && !os(iOS) && !os(tvOS) && !os(watchOS) && !os(visionOS)
testDependencies.append("Combine") // the Combine shim; Apple hosts use real Combine
testDependencies.append("os")
#endif

var packageTargets: [Target] = [
    // Pure-Swift Combine engine unified with ObservableObject / @Published (strata-7f4.15).
    // Re-exported by both `TepCore` (SwiftUI) and the non-Apple `Combine` shim so every target
    // shares one `ObservableObject` protocol with zero SwiftUI view leakage into model-only files.
    .target(
        name: "TepCombine",
        path: "Sources/TepCombine"
    ),
    // Pure-Swift Uniform Type Identifiers (`UTType`) shared by `TepCore` and the non-Apple
    // `UniformTypeIdentifiers` drop-in shim.
    .target(
        name: "TepUniformTypeIdentifiers",
        path: "Sources/TepUniformTypeIdentifiers"
    ),
    // Pure-Swift `Logger` / `OSLog` drop-in engine shared by the non-Apple `OSLog` and `os` shims.
    .target(
        name: "TepOSLog",
        path: "Sources/TepOSLog"
    ),
    // Pure-Swift in-memory `CGImage` / `CGDataProvider` / `CGColorSpace` engine for non-Apple
    // `CoreGraphics` drop-in compatibility.
    .target(
        name: "TepCoreGraphics",
        path: "Sources/TepCoreGraphics"
    ),
    // Cross-platform high-value UIKit & AppKit shims. Deliberately named `TepUIKit` / `TepAppKit`
    // (NOT `UIKit` / `AppKit`) so SwiftPM's shared build output directory never causes
    // `#if canImport(UIKit)` / `#if canImport(AppKit)` to flip `true` on Linux, Windows, or Android.
    // Legacy single-platform targets that literally `import UIKit` / `import AppKit` for the
    // supported subset can opt in per-target via `-module-alias UIKit=TepUIKit` or `AppKit=TepAppKit`,
    // which makes `canImport` true in that target.
    .target(
        name: "TepUIKit",
        dependencies: ["TepCore", "TepCoreGraphics"],
        path: "Sources/TepUIKit"
    ),
    .target(
        name: "TepAppKit",
        dependencies: ["TepCore", "TepCoreGraphics"],
        path: "Sources/TepAppKit"
    ),
    // Cross-platform native WebView (`WKWebView` on Apple, `WebView2` on Windows,
    // `android.webkit.WebView` on Android, and `WebKitGTK` via dlopen on Linux).
    .target(
        name: "TepWebKit",
        dependencies: ["TepCore"],
        path: "Sources/TepWebKit"
    ),
    // Pure-Swift Canvas-backed Swift Charts (`Charts` on Apple; `TepCore.Canvas` renderer on
    // Android, Windows, and Linux).
    .target(
        name: "TepCharts",
        dependencies: ["TepCore"],
        path: "Sources/TepCharts"
    ),
    // Cross-platform native VideoPlayer (`AVKit` on Apple; WinUI 3 `MediaPlayerElement`,
    // Android `VideoView`, Linux `GtkVideo`).
    .target(
        name: "TepAVKit",
        dependencies: ["TepCore"],
        path: "Sources/TepAVKit"
    ),
    // Cross-platform PhotosPicker (`PhotosUI` on Apple; native media/file picker on
    // Android, Windows, and Linux).
    .target(
        name: "TepPhotosUI",
        dependencies: ["TepCore"],
        path: "Sources/TepPhotosUI"
    ),
    // Coordinates and distances, and a location manager that says access was denied.
    .target(name: "TepCoreLocation", path: "Sources/TepCoreLocation"),
    // MapKit's views, with tiles from OpenStreetMap or another server.
    .target(name: "TepMapKit", dependencies: ["TepCore", "TepCoreLocation"], path: "Sources/TepMapKit"),
    // TipKit, drawn with TepCore's views.
    .target(name: "TepTipKit", dependencies: ["TepCore", "TepPreviewMacros"], path: "Sources/TepTipKit"),
    // `CMTime` and `CMTimeRange`.
    .target(name: "TepCoreMedia", path: "Sources/TepCoreMedia"),
    // Platform-agnostic SwiftUI API surface, declarative-to-imperative reconciler,
    // state/observation tracking, layout solver, and headless MockBackend.
    .target(
        name: "TepCore",
        dependencies: tepCoreDependencies,
        path: "Sources/TepCore",
        swiftSettings: tepCoreSwiftSettings,
        linkerSettings: [.linkedLibrary("log", .when(platforms: [.android]))]
    ),
    // Tiny C shim exposing the Swift runtime's non-trapping executor-isolation query, used by
    // `TepUIThread` to reject off-thread C-ABI calls instead of crashing the host process.
    .target(
        name: "CTepRuntimeShims",
        path: "Sources/CTepRuntimeShims"
    ),
    // Shared Layer-2 Adaptive Foundation for TepCore (Windows/Linux/Android/headless):
    // PlatformCapabilities, AdaptiveShell, AdaptiveTable, AdaptiveActionBar.
    .target(
        name: "TepAdaptive",
        dependencies: ["TepCore"],
        path: "Sources/TepAdaptive"
    ),
    // Windows WinUI 3 backend (pure Swift via curated swift-winrt projections + C-ABI WinUI 3 host).
    .target(
        name: "TepWinUI",
        dependencies: ["TepCore"],
        path: "Sources/TepWinUI",
        exclude: ["README.md", "WinUIHost", "include"]
    ),
    // Linux GTK4 + libadwaita backend (pure Swift via direct C interop).
    .target(
        name: "TepGTK",
        dependencies: tepGTKDependencies,
        path: "Sources/TepGTK",
        exclude: ["README.md"]
    ),
    // Android Jetpack Compose (Material 3) backend (native Swift via Swift SDK for Android + batched JNI).
    .target(
        name: "TepAndroid",
        dependencies: ["TepCore"],
        path: "Sources/TepAndroid",
        exclude: ["README.md", "Android", "include"]
    ),
    // Unified cross-platform umbrella:
    // - Apple (iOS/iPadOS/macOS): re-exports real Apple SwiftUI + Apple-native Adaptive views
    // - Android: re-exports TepCore + TepAdaptive + TepAndroid (or SkipFuseUI interop)
    // - Windows / Linux: re-exports TepCore + TepAdaptive + native desktop backend
    .target(
        name: "TepUI",
        dependencies: [
            "TepCore",
            "TepAdaptive",
            .target(name: "TepAndroid", condition: .when(platforms: [.android])),
            .target(name: "TepWinUI", condition: .when(platforms: [.windows])),
            .target(name: "TepGTK", condition: .when(platforms: [.linux])),
        ],
        path: "Sources/TepUI"
    ),
    // Unmodified `import SwiftUI` sample target:
    // - Compiles against real Apple SwiftUI on macOS/iOS
    // - Compiles against TepUI (via -module-alias SwiftUI=TepUI) on Linux, Windows, and Android,
    //   including when cross-compiled from macOS with `--swift-sdk`.
    .target(
        name: "DropInSwiftUISample",
        dependencies: dropInSampleDependencies,
        path: "Examples/DropInSwiftUISample",
        swiftSettings: dropInSampleSwiftSettings
    ),
    .executableTarget(
        name: "CounterDemo",
        dependencies: ["TepCore", "TepAdaptive"],
        path: "Examples/CounterDemo"
    ),
    // Cross-platform toolchain manager & build CLI (`tepui doctor`, `tepui sdk`, `tepui build`).
    .target(
        name: "TepCLICore",
        path: "Sources/TepCLICore"
    ),
    .executableTarget(
        name: "TepCLI",
        dependencies: ["TepCLICore"],
        path: "Sources/TepCLI"
    ),
    // Color.searchBox and the like, from an app's asset and string catalogs.
    .plugin(name: "TepResourceSymbols", capability: .buildTool(), dependencies: ["TepCLI"]),
    // Live dynamic-library demo exporting C-ABI symbols (`tepui_winui_*`, `tepui_android_*`,
    // and `tepui_demo_create_*`) for end-to-end P/Invoke (Windows) and JNI (Linux/Android) tests.
    .target(
        name: "TepApp",
        dependencies: [
            "TepCore",
            "TepWinUI",
            "TepAndroid",
            .target(name: "DropInSwiftUISample", condition: .when(platforms: [.android, .windows, .linux])),
        ],
        path: "Examples/TepNativeDemo"
    ),
    // SwiftData (`@Model`, `ModelContainer`, `@Query`) with a file store of its own.
    .target(
        name: "TepSwiftData",
        dependencies: ["TepCore", "TepPreviewMacros"],
        path: "Sources/TepSwiftData"
    ),
    .macro(
        name: "TepPreviewMacros",
        path: "Sources/TepPreviewMacros"
    ),
    .testTarget(
        name: "TepCoreTests",
        dependencies: testDependencies,
        path: "Tests/TepCoreTests",
        swiftSettings: tepCoreSwiftSettings // for the tests of the macros
    ),
]

if includeSwiftUIShim {
    packageTargets.append(
        .target(
            name: "SwiftUI",
            dependencies: ["TepUI"],
            path: "Sources/SwiftUIShim"
        )
    )
    // Combine drop-in: unified ObservableObject/@Published + publisher chains (strata-7f4.2, strata-7f4.15).
    packageTargets.append(
        .target(
            name: "Combine",
            dependencies: ["TepCombine"],
            path: "Sources/CombineShim"
        )
    )
    packageTargets.append(
        .target(
            name: "UniformTypeIdentifiers",
            dependencies: ["TepUniformTypeIdentifiers"],
            path: "Sources/UniformTypeIdentifiersShim"
        )
    )
    packageTargets.append(
        .target(
            name: "OSLog",
            dependencies: ["TepOSLog"],
            path: "Sources/OSLogShim"
        )
    )
    packageTargets.append(.target(name: "CTepAppleSubmodules", path: "Sources/CTepAppleSubmodules"))
    packageTargets.append(
        .target(
            name: "os",
            dependencies: ["TepOSLog", "CTepAppleSubmodules"],
            path: "Sources/OSShim"
        )
    )
    packageTargets.append(
        .target(
            name: "CoreGraphics",
            dependencies: ["TepCoreGraphics"],
            path: "Sources/CoreGraphicsShim"
        )
    )
    packageTargets.append(
        .target(
            name: "CoreTransferable",
            dependencies: ["TepCore"],
            path: "Sources/CoreTransferableShim"
        )
    )
    packageTargets.append(
        .target(
            name: "Accessibility",
            dependencies: ["TepCore"],
            path: "Sources/AccessibilityShim"
        )
    )
    packageTargets.append(
        .target(
            name: "StoreKit",
            dependencies: ["TepCore"],
            path: "Sources/StoreKitShim"
        )
    )
    packageTargets.append(
        .target(
            name: "Charts",
            dependencies: ["TepCharts"],
            path: "Sources/ChartsShim"
        )
    )
    packageTargets.append(
        .target(
            name: "AVKit",
            dependencies: ["TepAVKit"],
            path: "Sources/AVKitShim"
        )
    )
    packageTargets.append(
        .target(
            name: "PhotosUI",
            dependencies: ["TepPhotosUI"],
            path: "Sources/PhotosUIShim"
        )
    )
    packageTargets.append(
        .target(
            name: "CoreLocation",
            dependencies: ["TepCoreLocation"],
            path: "Sources/CoreLocationShim"
        )
    )
    packageTargets.append(
        .target(
            name: "CoreMedia",
            dependencies: ["TepCoreMedia"],
            path: "Sources/CoreMediaShim"
        )
    )
    packageTargets.append(
        .target(
            name: "TipKit",
            dependencies: ["TepTipKit"],
            path: "Sources/TipKitShim"
        )
    )
    packageTargets.append(
        .target(
            name: "MapKit",
            dependencies: ["TepMapKit"],
            path: "Sources/MapKitShim"
        )
    )
    packageTargets.append(
        .target(
            name: "SwiftData",
            dependencies: ["TepSwiftData"],
            path: "Sources/SwiftDataShim"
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
        dependencies: ["DropInSwiftUISample", "TepGTK"],
        path: "Examples/GTK4Demo"
    )
)
packageTargets.append(
    .executableTarget(
        name: "GTK4Harness",
        dependencies: ["TepApp", "TepGTK"],
        path: "Examples/GTK4Harness"
    )
)
#endif

var packageProducts: [Product] = [
    .library(name: "TepUI", targets: ["TepUI"]),
    .library(name: "TepCombine", targets: ["TepCombine"]),
    .library(name: "TepUniformTypeIdentifiers", targets: ["TepUniformTypeIdentifiers"]),
    .library(name: "TepOSLog", targets: ["TepOSLog"]),
    .library(name: "TepCoreGraphics", targets: ["TepCoreGraphics"]),
    .library(name: "TepUIKit", targets: ["TepUIKit"]),
    .library(name: "TepAppKit", targets: ["TepAppKit"]),
    .library(name: "TepWebKit", targets: ["TepWebKit"]),
    .library(name: "TepCharts", targets: ["TepCharts"]),
    .library(name: "TepAVKit", targets: ["TepAVKit"]),
    .library(name: "TepPhotosUI", targets: ["TepPhotosUI"]),
    .library(name: "TepCoreLocation", targets: ["TepCoreLocation"]),
    .library(name: "TepCoreMedia", targets: ["TepCoreMedia"]),
    .library(name: "TepMapKit", targets: ["TepMapKit"]),
    .library(name: "TepTipKit", targets: ["TepTipKit"]),
    .library(name: "TepSwiftData", targets: ["TepSwiftData"]),
    .library(name: "TepCore", targets: ["TepCore"]),
    .library(name: "TepAdaptive", targets: ["TepAdaptive"]),
    .library(name: "TepWinUI", targets: ["TepWinUI"]),
    .library(name: "TepGTK", targets: ["TepGTK"]),
    .library(name: "TepAndroid", targets: ["TepAndroid"]),
    .library(name: "TepApp", type: .dynamic, targets: ["TepApp", "TepWinUI", "TepAndroid"]),
    .executable(name: "tepui", targets: ["TepCLI"]),
    .plugin(name: "TepResourceSymbols", targets: ["TepResourceSymbols"]),
]

// Apple's own frameworks serve these imports on Apple platforms. The products still exist when a
// Mac resolves the package (backed by an empty target), because SwiftPM rejects a dependency on a
// missing product even when its platform condition is false.
let shimProducts = [
    "SwiftUI", "Combine", "UniformTypeIdentifiers", "OSLog", "os", "CoreGraphics",
    "CoreTransferable", "Accessibility", "StoreKit", "Charts", "AVKit", "PhotosUI", "SwiftData",
    "CoreLocation", "CoreMedia", "TipKit", "MapKit",
]
if !includeSwiftUIShim {
    packageTargets.append(.target(name: "TepAppleSDKStub", path: "Sources/TepAppleSDKStub"))
}
for name in shimProducts {
    packageProducts.append(.library(name: name, targets: [includeSwiftUIShim ? name : "TepAppleSDKStub"]))
}

let package = Package(
    name: "TepUI",
    platforms: [
        .macOS(.v14),
        .iOS(.v17),
    ],
    products: packageProducts,
    targets: packageTargets
)
