---
name: tepui-adopt
description: Adopt, build, test, and package cross-platform native SwiftUI apps with TepUI across Apple (real SwiftUI), Android (Jetpack Compose Material 3), Windows (WinUI 3), and Linux (GTK4 + libadwaita). Use when scaffolding a TepUI app, migrating an existing SwiftUI codebase, consolidating a Skip/Android UI fork onto a single unbranched SwiftUI codebase, replacing Apple-only frameworks (MapKit, CoreLocation, StoreKit purchases, UserNotifications, WidgetKit, TipKit, AuthenticationServices, Firebase and others), designing @Environment service boundaries, or debugging TepUI cross-compilation and packaging.
---

# Adopting & Building with TepUI

TepUI compiles **real Swift 6.4 SwiftUI views** natively across Apple (zero-wrapper Apple `SwiftUI`), Android (single-hop JNI → Jetpack Compose Material 3), Windows 10/11 (single-hop C-ABI/P/Invoke → WinUI 3), and Linux (pure-Swift GTK4 + libadwaita).

Your goal as an agent adopting TepUI is to keep the **UI layer minimally branched, idiomatic SwiftUI** and push platform differences into thin, injectable service boundaries rather than `#if` view forks.

---

## 1. Core Architectural Rules

1. **Keep SwiftUI views unbranched.**
   - Write standard `import SwiftUI` views. Do **not** scatter `#if os(Android)`, `#if os(Windows)`, `#if os(Linux)`, or `#if SKIP` throughout view bodies.
   - When layout or chrome should differ across mobile vs. desktop, prefer `TepAdaptive` (`AdaptiveShell`, `AdaptiveTable`, `AdaptiveActionBar`, `AdaptiveCommandMenu`, `PlatformCapabilities`) and standard `@Environment(\.horizontalSizeClass)` over `#if os(...)`.
2. **Never use `#if canImport(SwiftUI)` to guard Apple-only code.**
   - With TepUI's `SwiftUI` shim or `-module-alias SwiftUI=TepUI`, `canImport(SwiftUI)` is `true` on Android, Windows, and Linux!
   - Guard Apple-only imports/APIs with `#if canImport(UIKit)`, `#if canImport(AppKit)`, or `#if os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)`.
3. **Separate UI from non-UI Apple frameworks via `@Environment` + `@Entry`.**
   - In real production SwiftUI apps, ~99% of UI code compiles directly with TepUI; the real cross-platform boundaries are non-UI Apple frameworks (`Security`/Keychain, `CryptoKit`, `AuthenticationServices`, `LocalAuthentication`, `SwiftData`/`CoreData`, `CloudKit`, `StoreKit`, `FoundationModels`, Firebase, `AppKit`/`UIKit` host glue).
   - Define small `Sendable` service protocols in a pure-Swift core/UI module, expose them via `@Entry` on `EnvironmentValues` (supported on all TepUI platforms via `TepPreviewMacros`), and inject platform implementations at the app entry point (`AppMain.swift` / `Bridge.swift`).
4. **Never add ugly `#if` workarounds for missing standard SwiftUI APIs without checking first.**
   - Check TepUI's `docs/PlatformMappings.md` and `docs/conformance/README.md`.
   - If a standard SwiftUI type/modifier is genuinely missing in TepUI, prefer using an equivalent supported SwiftUI API temporarily and filing a concise upstream issue/PR in TepUI rather than forking entire screens.

---

## 2. Choosing the Right `Package.swift` Import Strategy

Pick **one** strategy per target:

### Strategy A — Drop-In `SwiftUI` & Ecosystem Shim Products (Recommended for Libraries & Existing Apps)
Use when targets are reusable SwiftPM libraries (no `.unsafeFlags` required). TepUI vends 16 drop-in non-Apple shims (`SwiftUI`, `Combine`, `Charts`, `PhotosUI`, `AVKit`, `UniformTypeIdentifiers`, `OSLog`, `os`, `CoreGraphics`, `CoreTransferable`, `Accessibility`, `CoreLocation` for coordinates, `CoreMedia` for `CMTime`, `TipKit`, `MapKit` for maps, and `StoreKit` for `requestReview`), plus cross-platform `TepWebKit` (`WebView`) and `TepUIKit` / `TepAppKit`:

```swift
.target(
    name: "MySharedUI",
    dependencies: [
        .product(name: "SwiftUI", package: "TepUI", condition: .when(platforms: [.android, .windows, .linux])),
        .product(name: "Combine", package: "TepUI", condition: .when(platforms: [.android, .windows, .linux])),
        // Optional non-Apple drop-in shims when existing SwiftUI files import these frameworks:
        .product(name: "Charts", package: "TepUI", condition: .when(platforms: [.android, .windows, .linux])),
        .product(name: "PhotosUI", package: "TepUI", condition: .when(platforms: [.android, .windows, .linux])),
        .product(name: "AVKit", package: "TepUI", condition: .when(platforms: [.android, .windows, .linux])),
        .product(name: "UniformTypeIdentifiers", package: "TepUI", condition: .when(platforms: [.android, .windows, .linux])),
        .product(name: "OSLog", package: "TepUI", condition: .when(platforms: [.android, .windows, .linux])),
        .product(name: "os", package: "TepUI", condition: .when(platforms: [.android, .windows, .linux])),
        .product(name: "CoreGraphics", package: "TepUI", condition: .when(platforms: [.android, .windows, .linux])),
        .product(name: "CoreTransferable", package: "TepUI", condition: .when(platforms: [.android, .windows, .linux])),
        .product(name: "Accessibility", package: "TepUI", condition: .when(platforms: [.android, .windows, .linux])),
        .product(name: "StoreKit", package: "TepUI", condition: .when(platforms: [.android, .windows, .linux])),
    ]
)
```

> **Important when cross-compiling from macOS:** Set `TEPUI_SWIFTUI_SHIM=1` in the environment when running `swift build` on macOS for Android/Linux/Windows targets so TepUI's `Package.swift` exposes the non-Apple `SwiftUI` and `Combine` shim products (`tepui build` and `tepui package` set this automatically).

### Strategy B — `-module-alias SwiftUI=TepUI` (Best for Top-Level App Packages / `tepui init`)
Use for top-level app packages that are not depended on by versioned downstream packages:

```swift
.target(
    name: "MyAppUI",
    dependencies: [
        .product(name: "TepUI", package: "TepUI", condition: .when(platforms: [.android, .windows, .linux])),
        .product(name: "TepCombine", package: "TepUI", condition: .when(platforms: [.android, .windows, .linux])),
    ],
    swiftSettings: [
        .unsafeFlags(
            ["-module-alias", "SwiftUI=TepUI", "-module-alias", "Combine=TepCombine"],
            .when(platforms: [.android, .windows, .linux])
        ),
    ]
)
```

**Never** pass `-module-alias SwiftUI=TepUI` on Apple targets (macOS/iOS should compile directly against Apple's real `SwiftUI` with zero wrapper).

### Strategy C — Direct `import TepUI` (Greenfield Adaptive Apps)
Import `TepUI` directly when you want `TepAdaptive` (`AdaptiveShell`, `AdaptiveTable`, `AdaptiveActionBar`, `PlatformCapabilities`) on every platform including Apple (where `TepUI` re-exports real Apple `SwiftUI` plus Apple-native `TepAdaptive` views).

---

## 3. Recommended Module Layout for a Multiplatform App

Structure the app into 4 clean layers so shared UI stays completely free of platform SDK dependencies:

```text
Package.swift
Sources/
  MyAppCore/        # Pure Swift models + Sendable service protocols (no UIKit/AppKit/Android)
  MyAppUI/          # 100% unmodified `import SwiftUI` views using @Environment service protocols
  MyAppBridge/      # Dynamic library (.so / .dll) exporting @_cdecl session entry points for Android & WinUI 3
  MyApp/            # Apple SwiftUI @main App + Linux GTK4 @main launcher
```

### Example: Isolating Non-UI Platform Services with `@Entry`

```swift
// In MyAppCore (pure Swift)
public protocol SecureStorageService: Sendable {
    func readToken(forKey key: String) async throws -> String?
    func writeToken(_ value: String, forKey key: String) async throws
}

public struct InMemorySecureStorage: SecureStorageService {
    public init() {}
    public func readToken(forKey key: String) async throws -> String? { nil }
    public func writeToken(_ value: String, forKey key: String) async throws {}
}

// In MyAppUI (unmodified `import SwiftUI`)
import SwiftUI
import MyAppCore

public extension EnvironmentValues {
    @Entry var secureStorage: any SecureStorageService = InMemorySecureStorage()
}
```

Inject the real Keychain implementation on Apple, Android Keystore implementation on Android, Windows Credential Locker on Windows, and Secret Service / libsecret on Linux at the host root with `.environment(\.secureStorage, platformStorage)`.

### C-ABI Entry Points (`MyAppBridge`)

Android (`TepAndroid`) and Windows (`TepWinUI`) host apps load a single dynamic library and invoke a `@_cdecl` session factory. Keep the `App` struct public in the shared UI library (`MyAppUI`), so that every platform starts from it; `@main` stays in the Apple and Linux executable, which calls `MyApp.main()`:

```swift
#if os(Android)
import TepCore
import TepAndroid
import MyAppUI

@_cdecl("tepui_app_create_android_session")
public func tepui_app_create_android_session() -> UInt64 {
    TepUIThread.withUIThread {
        TepAndroidSessionRegistry.shared.createAppSession(MyApp())
    } ?? 0
}
#elseif os(Windows)
import TepCore
import TepWinUI
import MyAppUI

@_cdecl("tepui_app_create_winui_session")
public func tepui_app_create_winui_session() -> UInt64 {
    TepUIThread.withUIThread {
        TepWinUISessionRegistry.shared.createAppSession(MyApp())
    } ?? 0
}
#endif
```

---

## 4. Incremental Migration from an Existing SwiftUI or Skip Android App

Do **not** attempt a big-bang rewrite. If the app is an Xcode project, start with `tepui adopt`, not a manifest written by hand:

```bash
tepui adopt path/to/project --dry-run   # nothing is written; read the notes first
tepui adopt path/to/project             # --target <app>, --bundle-id <id>, --apple-only <package products>, --change-packages
```

It writes `Package.swift` (Strategy A, one target for the app and one for each framework), `TepUI/App/AppEntry.swift`,
`TepUI/Launcher` and an `Android` project beside the `.xcodeproj`, and changes no source file. The app's `@main` stays.
Its notes list what needs work: frameworks without a counterpart and the files that import them, files in other languages,
extensions. Package products that only build for Apple platforms go in `--apple-only`, with their imports behind
`#if canImport(<Module>)`. `--force` writes `Package.swift` again and drops edits made to it, so ask before using it on a
package that the command didn't write.

Then follow this phased sequence:

1. **Audit non-UI imports first.**
   - List every non-`SwiftUI`/non-`Foundation` import in the UI target (`UIKit`, `AppKit`, `Security`, `CryptoKit`, `SwiftData`, `AuthenticationServices`, `Firebase*`, etc.).
   - Move non-UI logic into service protocols injected via `@Environment` (`@Entry`).
2. **Audit `#if` guards.**
   - Replace `#if canImport(SwiftUI)` with `#if canImport(UIKit)` / `#if canImport(AppKit)` / `#if os(...)` where Apple-only APIs are used.
   - Delete `#if SKIP` UI workarounds as each screen moves onto TepUI.
3. **Compile the shared UI module against Android ARM64 early.**
   - Use `tepui build --target android --arch arm64 --target-name MyAppUI` (or `TEPUI_SWIFTUI_SHIM=1 swift build --swift-sdk aarch64-unknown-linux-android28 --target MyAppUI`) as a fast compiler feedback loop.
   - Fix any remaining non-UI platform imports or Swift 6 concurrency warnings until the shared UI target compiles cleanly with zero errors.
4. **Embed incrementally in an existing Android Compose / Skip app.**
   - Add the `tepui-android` AAR/module and staged `jniLibs/<abi>/*.so` (`libMyAppBridge.so` + Swift Android runtime `.so`s + `libc++_shared.so`).
   - Host individual TepUI screens directly inside existing Jetpack Compose routes via `TepComposeHost(sessionFactory = "tepui_app_create_android_session")` (or per-screen factory symbols).
   - Migrate screen-by-screen or tab-by-tab until the entire UI runs from one shared SwiftUI codebase, then retire duplicated Skip UI branches.
5. **Expand to Windows & Linux desktop.**
   - Wire the same `ContentView()` (or `AppSceneView(MyApp())`) into `TepWinUISessionRegistry` (WinUI 3) and `TepGTK` (GTK4 + libadwaita), adding `NavigationSplitView` / `.commands` / `Table` or `TepAdaptive` where desktop density helps.
   - On Windows, subclass `TepWinUIApplication` (overriding `NativeLibraryName` if your DLL is not named `TepApp.dll`) or run `TepWinUI.Launcher.exe --dll MyAppBridge.dll --entry tepui_app_create_winui_session`. `TepWinUIApplication.OpenSessionWindow` automatically wires live window resize (`@Environment(\.viewportSize)` & size classes), theme sync (`@Environment(\.colorScheme)`), native multi-window (`Window` / `Settings` / `openWindow`), `openURL` (`Windows.System.Launcher`), and Windows Clipboard.

### Replacing Apple-only frameworks

TepUI provides SwiftUI, not the rest of Apple's SDK. For each framework, take the first of these that fits:

1. A TepUI stand-in product (section 2, Strategy A).
2. A Swift package that runs everywhere: `CryptoKit` → `swift-crypto`, sockets in `Network` → SwiftNIO.
3. Plain SwiftUI: `ShareLink`, `Link`, `.fileImporter`, `PhotosPicker`, `Canvas`.
4. A service protocol in the environment with one adapter per platform. Make it optional, `nil` by default, and show the
   feature only when there is one.
5. Leave the feature out on that platform, and hide the way in to it.

| Framework | Path |
| --- | --- |
| CoreLocation | 4, and own `Coordinate` type in models. Android `LocationManager`, Windows `Windows.Devices.Geolocation`, Linux GeoClue |
| MapKit | the `MapKit` product: `import MapKit` stays. Tiles come from OpenStreetMap unless `.mapTileSource` names another server. Ask the developer which provider they want; TepUI favors none. No `MKLocalSearch`, `MKDirections` or `MKMapView` |
| AuthenticationServices | 4. Browser sign-in through `openURL` and `.onOpenURL` with `--url-scheme` for `tepui init`, `add android` and `package`; on Windows, `linkSchemes` in `tepui-app.json` and a scheme that the installer registers |
| Security, LocalAuthentication | 4 |
| UserNotifications | 4. Android `NotificationManager`, Windows `AppNotificationManager`, Linux `GNotification`; push has no Linux counterpart |
| StoreKit purchases | 4. Google Play Billing, `Windows.Services.Store`; none on Linux. `requestReview` has a stand-in |
| Firebase, analytics | 4, doing nothing by default. The Swift SDK is for Apple platforms |
| TipKit | the `TipKit` product: `import TipKit` stays |
| WidgetKit, ActivityKit, AppIntents | 5: Apple-only target; share the models |
| AVFoundation, Vision, CoreML, Speech, HealthKit, CoreBluetooth | 4 |
| PDFKit, QuickLook | open the file in the system's viewer; 4 to make a PDF |
| RealityKit, ARKit, GroupActivities | 5 |

Working code and the names to start from on each platform:
<https://github.com/vindhyadatascience/TepUI/blob/main/docs/AppleFrameworks.md>

How to go about it:

- **Shared models first.** One `CLLocation` in a model breaks every screen that uses it. Fix those, rebuild, and only then
  judge what is left. Many of the remaining errors will have been knock-on effects.
- **Count errors with `-Xswiftc -continue-building-after-errors`.** Without it the compiler can stop early, and files it
  never reached look clean.
- **Don't invent an empty stand-in to get a build through**, such as a fake `Map` or a `Product` that returns nothing.
  It compiles and then does nothing in front of the user. Use an optional service.
- **Keep the Apple app working after every step**, and don't drop a feature without telling the user. List what each
  platform will lack, and ask when it matters to the product: purchases, sign-in, notifications.
- **Say what you ran.** Compiling isn't proof that an adapter works; try it on the platform or report it as untried.

---

## 5. `tepui` CLI Workflow

Run `tepui doctor` first to inspect installed SDKs and tools on the current host.

```bash
# 1. Inspect host toolchains, SE-0387 SDKs, Android NDK, NSIS, Xcode, GTK4
tepui doctor
tepui targets
tepui sdk list

# 2. Scaffold a new multiplatform SwiftUI app (includes Package.swift, UI, Bridge, and AGENTS.md)
tepui init MyApp --bundle-id com.example.myapp

# or write a package beside an existing Xcode project
tepui adopt path/to/project --dry-run

# 3. Install cross-compilation SDKs (if missing)
tepui sdk install android
tepui sdk install linux

# 4. Cross-compile for target platforms
tepui build --target android --arch arm64 --product MyAppBridge --swift-toolchain 6.4.4
tepui build --target linux --arch arm64 --product MyApp
tepui build --target windows --arch x86_64 --product MyAppBridge

# 5. One-command build, stage, install, and launch on macOS or attached Android device
tepui run --target macos --product MyApp
tepui run --target android --arch arm64 --product MyAppBridge --project AndroidApp --swift-toolchain 6.4.4

# 6. Package distributable artifacts (add --dry-run to inspect commands first)
tepui package --target macos --arch universal --format dmg --product MyApp
tepui package --target android --arch arm64 --format apk --project AndroidApp --product MyAppBridge --swift-toolchain 6.4.4
tepui package --target linux --arch x86_64 --format appimage --product MyApp
tepui package --target windows --arch x86_64 --format nsis --product MyAppBridge
```

---

## 6. Fast Headless UI Testing (`MockBackend`)

You can test SwiftUI state transitions, button taps, text entry, search (`@Environment(\.isSearching)` / `\.dismissSearch`), navigation, sheets, and alerts on macOS, Linux, or Windows in milliseconds without a simulator or emulator:

```swift
import Testing
@testable import TepCore

@Test("Counter increments on tap")
@MainActor
func counterIncrements() {
    let backend = MockBackend(autoFlush: true)
    let reconciler = Reconciler(backend: backend)
    reconciler.mount(CounterView())

    let button = backend.widgets.values.first {
        $0.descriptor.kind == .button && $0.descriptor.properties.title == "Increment"
    }!
    backend.tap(button.handle)

    #expect(backend.widgets.values.contains {
        $0.descriptor.kind == .text && $0.descriptor.properties.text == "Count: 1"
    })
}
```

---

## 7. Common Pitfalls & Quick Fixes

| Symptom | Cause | Fix |
| :--- | :--- | :--- |
| `no such module 'SwiftUI'` during Android/Linux/Windows cross-build from macOS | `TEPUI_SWIFTUI_SHIM=1` not set when using Strategy A (`SwiftUI` product) | Set `TEPUI_SWIFTUI_SHIM=1` (or use `tepui build` / `tepui package`, which sets it automatically) |
| Apple-only API fails on Android/Linux/Windows inside `#if canImport(SwiftUI)` | `canImport(SwiftUI)` is `true` on all TepUI targets | Change guard to `#if canImport(UIKit)` / `#if canImport(AppKit)` / `#if os(macOS) \|\| os(iOS)` |
| `View` property or closure triggers Swift 6 actor-isolation error | `View`, `@State`, and `View.body` are `@MainActor`-isolated in Swift 6 | Mark view helper methods `@MainActor`; keep pure data models `Sendable`; avoid `nonisolated` access to `@State` |
| Missing `libc++_shared.so` or `UnsatisfiedLinkError` on Android launch | Swift Android runtime `.so`s or NDK `libc++_shared.so` not staged into `jniLibs/<abi>` | Use `tepui package --target android` / `tepui run --target android` (auto-stages all runtime `.so`s) or run `stage-swift-libs.sh` |
| `@Observable` or `Observation` missing on non-Apple target | Explicit `import Observation` omitted on a model file | `TepUI` re-exports `Observation` automatically; in pure non-UI targets, add `import Observation` |
| `#Preview` macros fail to compile | Target compiled without TepUI macro plugin | Depend on `TepUI` (or `SwiftUI` shim product), which brings `TepPreviewMacros` automatically with zero `swift-syntax` dependency |
| `String(localized:)` / `LocalizedStringResource` fails on non-Apple | Missing `TepCore`/`SwiftUI` import in non-UI file | Import `TepCore` or `SwiftUI` shim (TepCore provides non-Apple `String(localized:)` and `LocalizedStringResource` polyfills) |
| `#if !SKIP` block fails with `no such module 'Security'` / `'SwiftData'` / `'CryptoKit'` / `'UIKit'` | Existing Skip app used `#if !SKIP` to mean "Apple platforms", which is `true` on native TepUI Android/Windows/Linux | Replace `#if !SKIP` around Apple-only SDKs with `#if canImport(<Module>)` or `#if os(macOS) \|\| os(iOS)`, and replace `#if os(macOS) ... #else import UIKit` with `#elseif canImport(UIKit)` |
| `#if os(Android)` block fails with `cannot find 'ComposeView'` / `'androidx'` / `'android'` | Existing Skip app put Kotlin-transpiled escapes under `#if os(Android)` instead of `#if SKIP` | Guard Skip-transpiled Kotlin escapes with `#if SKIP` (not `#if os(Android)`) during incremental migration |
| `URL.applicationSupportDirectory` / `URL.cachesDirectory` missing on Android/Linux | Non-UI file doesn't import `TepCore` / `SwiftUI` | Import `TepCore` (which polyfills `URL.applicationSupportDirectory`, `cachesDirectory`, `documentsDirectory`, `UndoManager`, and `autoreleasepool` on non-Apple), or use `FileManager.default.urls(for:in:).first` in pure Foundation targets |

---

## 8. High-Value UIKit & AppKit Compatibility & Conversion Patterns

Rebuilding all of `UIKit` or `AppKit` cross-platform is neither practical nor desirable; instead, TepUI combines **high-value drop-in shims** (already built into `TepCore`) with **1-line SwiftUI replacements** and **opt-in `UIKit`/`AppKit` shim products**:

| Legacy UIKit / AppKit Pattern | Drop-In or Recommended Migration |
| :--- | :--- |
| `UIColor` / `NSColor` (`Color(uiColor:)`, `Color(nsColor:)`, semantic colors, `dynamicProvider`, `withAlphaComponent`) | **Works out-of-the-box via `TepCore`** (no rewrite needed). |
| `UIImage` / `NSImage` (`init(data:)`, `init(cgImage:)`, `init(systemName:)`, `pngData()`, `Image(uiImage:)`, `Image(nsImage:)`) | **Works out-of-the-box via `TepCore`** (real PNG/JPEG dimension parsing + PNG encoding). For new code, prefer `Image(data:)` / `Image(rgba:width:height:)` / `Image(systemName:)`. |
| `UIFont` / `NSFont` (`Font(_ uiFont:)`, `Font(_ nsFont:)`, `UIFontMetrics`) | **Works out-of-the-box via `TepCore`**. Prefer `Font.system(...)` for new views. |
| `UIBezierPath` / `NSBezierPath` (`Path(_:)`) & `UIEdgeInsets` / `NSEdgeInsets` (`EdgeInsets(_:)`) | **Works out-of-the-box via `TepCore`**. Prefer SwiftUI `Path` & `EdgeInsets` directly. |
| `UIPasteboard.general` / `NSPasteboard.general` | **Works out-of-the-box via `TepCore`** (synced with `InMemoryClipboard.shared` and `PasteButton`). Wire native clipboard hooks on host launch. |
| `UIImpactFeedbackGenerator` / `UINotificationFeedbackGenerator` / `UISelectionFeedbackGenerator` / `NSHapticFeedbackManager` | **Works out-of-the-box via `TepCore`** (dispatches to `TepPlatformHaptics.handler`). Prefer `.sensoryFeedback(_:trigger:)` in SwiftUI views. |
| `UIApplication.shared.open(_:)` / `NSWorkspace.shared.open(_:)` | **Works out-of-the-box via `TepCore`** (dispatches to `TepPlatformURLOpener.handler`). Prefer `@Environment(\.openURL)` in views. |
| `UIAccessibility` flags & `.post(notification:argument:)` | **Works out-of-the-box via `TepCore`** (hookable via `UIAccessibility.onPost`). Prefer `@Environment(\.accessibilityVoiceOverEnabled)` / `\.accessibilityReduceMotion`. |
| `NSOpenPanel` / `NSSavePanel` / `UIDocumentPickerViewController` | Replace with SwiftUI `.fileImporter(...)` and `.fileExporter(...)` (works on Apple platforms, Android and Linux; on Windows, set your own `\.fileDialogHandler` until TepUI has one). |
| `UIActivityViewController` / `NSSharingServicePicker` | Replace with SwiftUI `ShareLink(item:)`. |
| `UIViewRepresentable` / `NSViewRepresentable` / `UIWindowScene` / `NSWindow` | Keep behind `#if canImport(UIKit)` / `#if canImport(AppKit)` or extract an `@Environment` service seam (or `TepNativeViewRepresentable` for custom native widgets). |

> **Opt-in `TepUIKit` & `TepAppKit` products (zero `canImport` pollution):** TepUI deliberately names these libraries `TepUIKit` and `TepAppKit` (not `UIKit`/`AppKit`) so SwiftPM's module search path never causes multiplatform `#if canImport(UIKit)` / `#if canImport(AppKit)` guards to flip `true` on Android, Windows, or Linux. For a legacy single-platform target that literally writes `import UIKit` or `import AppKit` only for the high-value subset above, depend on `TepUIKit` / `TepAppKit` and pass per-target `.unsafeFlags(["-module-alias", "UIKit=TepUIKit"], .when(platforms: [.android, .windows, .linux]))` (or `"AppKit=TepAppKit"`), which scopes the alias strictly to that target. In that target `canImport(UIKit)` is then `true` off Apple platforms as well: guard Apple-only code there with `#if os(iOS)`. App delegates keep working with their adaptor; see `docs/AppleFrameworks.md`.
