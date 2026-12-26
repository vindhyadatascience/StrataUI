# Getting Started with TepUI

TepUI lets you write standard SwiftUI once and ship genuinely native apps across **macOS/iOS (Apple SwiftUI)**, **Android (Jetpack Compose Material 3)**, **Windows 10/11 (WinUI 3)**, and **Linux (GTK4 + libadwaita)**.

> **Using an AI coding agent or migrating an existing SwiftUI / Skip codebase?** See **[AgentAdoptionGuide.md](AgentAdoptionGuide.md)** and install the portable **[`tepui-adopt` Agent Skill](../.agents/skills/tepui-adopt/SKILL.md)**.

---

## 1. Prerequisites

| Platform | Toolchain & Dependencies |
| :--- | :--- |
| **macOS / iOS** | Xcode 16+ / Swift 6.2+ (tested on Swift 6.4). Zero third-party runtime dependencies. |
| **Linux (Ubuntu 24.04 / Fedora)** | Swift 6.2+ (tested on 6.4.2), `pkg-config`, GTK4 & libadwaita dev headers:<br>`sudo apt-get install -y pkg-config libgtk-4-dev libadwaita-1-dev` (Ubuntu/Debian)<br>`sudo dnf install -y pkgconfig gtk4-devel libadwaita-devel` (Fedora) |
| **Windows 10 / 11** | Official Swift 6.2+ Windows toolchain (tested on 6.4.2 and 6.4.3), Visual Studio 2022 Build Tools (C++ & Windows 10/11 SDK), and .NET 10 SDK for the `TepWinUI.Host` WinUI 3 host. See [Windows build tips](#windows-build-tips). |
| **Android (API 28+)** | Swift 6.4.4 Linux/macOS toolchain + official Swift SDK for Android (`aarch64-unknown-linux-android28`), Android NDK r27+, JDK 17+, and Gradle 8.10+. |

---

## 2. Adding TepUI to `Package.swift`

Add `TepUI` as a package dependency:

```swift
dependencies: [
    .package(url: "https://github.com/vindhyadatascience/TepUI.git", branch: "main"),
]
```

Then choose **one of three import strategies** depending on whether you are bringing an existing SwiftUI codebase or starting fresh.

---

### From an Xcode project

`tepui adopt` reads an `.xcodeproj` and writes the package for you, with Option A below:

```bash
tepui adopt ../MyApp --dry-run    # prints the files and the notes, and writes nothing
tepui adopt ../MyApp              # --target <app> if the project has several
cd ../MyApp && swift build        # on Linux or Windows: shows what is left to do
tepui run --target android        # from a Mac or Linux, once that builds
```

Your source files and the Xcode project stay as they are, and Xcode goes on building the Apple app. You get:

- `Package.swift`, with a target for the app and one for each of its frameworks. They have the project's files, resources,
  package dependencies, compilation conditions and Swift language mode, and TepUI's modules for the frameworks that the
  files import.
- `TepUI/App/AppEntry.swift` and `TepUI/Launcher`, which start the app on each platform. Your `@main` stays where it is.
- `Android`, the Gradle project, with the app's bundle identifier and link scheme.

After adding files or packages in Xcode, run it again with `--force`. That writes `Package.swift` anew, so changes you made
to it are lost.

What it leaves to you, and names in its notes:

- **Frameworks that only Apple has.** [Moving off Apple-only frameworks](AppleFrameworks.md) has a way for each.
- **Packages that are for Apple platforms only**, such as those with a binary framework. Name their products with
  `--apple-only Sparkle,Lottie`, and guard their imports with `#if canImport(Sparkle)`.
- **Packages in the app's own repository** that import SwiftUI or another framework TepUI stands in for. They need TepUI
  as well. `--change-packages` adds it at the end of each one's `Package.swift`, for Linux, Windows and Android only; without
  it the command names them and leaves them alone. Xcode then fetches TepUI with the project's packages, but builds the
  Apple app without it.
- **Extensions and watch apps**, which are left out, and Objective-C, C and Metal files.
- **An app that starts from an app delegate** or a storyboard instead of a SwiftUI `App`: it needs an `App` first.
- **A project that a tool writes** (XcodeGen, Tuist): run that tool first.

On Windows, build the `<App>Bridge` library and open it as in [WinUI 3](#windows-winui-3) below, with the entry point
`tepui_app_create_winui_session`.

---

## 3. Choosing Your Import Strategy

### Option A (Recommended for Existing SwiftUI Apps): Drop-In `SwiftUI` & Ecosystem Shims

TepUI vends conditional non-Apple drop-in library products (`SwiftUI`, `Combine`, `Charts`, `PhotosUI`, `AVKit`, `UniformTypeIdentifiers`, `OSLog`, `os`, `CoreGraphics`, `CoreTransferable`, `Accessibility`, `StoreKit`, `CoreLocation`, `CoreMedia`, `TipKit`, `MapKit`, and `SwiftData`) on Linux, Windows, and Android, and keeps them empty on Apple platforms so Apple targets compile directly against Apple's real SDK frameworks.

This lets **100% unmodified `import SwiftUI` source files** compile with zero compiler flags:

```swift
.target(
    name: "MySharedUI",
    dependencies: [
        // On Apple platforms, `import SwiftUI` resolves to Apple's SDK SwiftUI.
        // On Linux, Windows, and Android, it resolves to TepUI's drop-in SwiftUI shim.
        .product(
            name: "SwiftUI",
            package: "TepUI",
            condition: .when(platforms: [.linux, .windows, .android])
        ),
        // Add any additional non-Apple drop-in shims your views import:
        .product(name: "Combine", package: "TepUI", condition: .when(platforms: [.linux, .windows, .android])),
        .product(name: "Charts", package: "TepUI", condition: .when(platforms: [.linux, .windows, .android])),
        .product(name: "UniformTypeIdentifiers", package: "TepUI", condition: .when(platforms: [.linux, .windows, .android])),
        .product(name: "OSLog", package: "TepUI", condition: .when(platforms: [.linux, .windows, .android])),
        .product(name: "os", package: "TepUI", condition: .when(platforms: [.linux, .windows, .android])),
        .product(name: "CoreGraphics", package: "TepUI", condition: .when(platforms: [.linux, .windows, .android])),
        .product(name: "CoreTransferable", package: "TepUI", condition: .when(platforms: [.linux, .windows, .android])),
        .product(name: "Accessibility", package: "TepUI", condition: .when(platforms: [.linux, .windows, .android])),
        .product(name: "StoreKit", package: "TepUI", condition: .when(platforms: [.linux, .windows, .android])),
        .product(name: "AVKit", package: "TepUI", condition: .when(platforms: [.linux, .windows, .android])),
        .product(name: "PhotosUI", package: "TepUI", condition: .when(platforms: [.linux, .windows, .android])),
        .product(name: "SwiftData", package: "TepUI", condition: .when(platforms: [.linux, .windows, .android])),
    ]
)
```

> **Cross-compiling from macOS:** Set `TEPUI_SWIFTUI_SHIM=1` in the environment when running `swift build --swift-sdk ...` on macOS so `Package.swift` fills in these non-Apple shim products (`tepui build` and `tepui package` set this automatically).

Cross-platform `TepWebKit` (`WebView`), `TepUIKit`, and `TepAppKit` are opt-in products. They leave `#if canImport(UIKit)` and `#if canImport(AppKit)` false.

#### Files that say `import UIKit` or `import AppKit`

Add `TepUIKit` or `TepAppKit` to the target, and `-module-alias UIKit=TepUIKit` or `-module-alias AppKit=TepAppKit` to its
flags. In a target with the flag, `#if canImport(UIKit)` is **true** off Apple platforms too, so code behind it is compiled
as well; guard code that must stay on Apple platforms with `#if os(iOS)`. What the modules have, and what an app delegate
does, is in [Apple frameworks](AppleFrameworks.md#uikit-and-appkit).

See [Examples/DropInSwiftUISample/DropInSampleView.swift](../Examples/DropInSwiftUISample/DropInSampleView.swift) for a complete, CI-verified screen with zero `TepUI` imports and zero `#if` guards that compiles on macOS, Linux, Windows, and ARM64 Android.

`#Preview` blocks (with a name, `traits:`, and `@Previewable` state) and `PreviewProvider` compile
too. Previews only run in Xcode, so outside Apple platforms TepUI type-checks their bodies and then
drops them. The `#Preview` macro comes from a small TepUI compiler plugin (`TepPreviewMacros`) that
needs no swift-syntax dependency, so it adds only a few seconds to a clean build.

#### Files that import only `Foundation`

On Apple platforms, `import Foundation` also gives a file `@Observable`, `ObservableObject`, `@Published` and
`URLSession`, and types such as `LocalizedStringResource` and `NSItemProvider`. Elsewhere it doesn't, so such a file
fails with "unknown attribute 'Observable'", "'URLSession' is unavailable" or "cannot find 'LocalizedStringResource'". Add the imports to the file (`import Observation`, `import Combine`, `import SwiftUI`, and `FoundationNetworking` inside
`#if canImport(FoundationNetworking)`), or have the compiler add them to every file of the target:

```swift
swiftSettings: [
    .unsafeFlags(
        ["Observation", "FoundationNetworking", "Combine", "SwiftUI"].flatMap { ["-Xfrontend", "-import-module", "-Xfrontend", $0] },
        .when(platforms: [.linux, .windows, .android])
    ),
]
```

With `-module-alias Combine=TepCombine`, name `TepCombine` here instead, and `TepUI` with `SwiftUI=TepUI`. `tepui init` sets this up for new apps.

#### `Color.searchBox`, `Image(.truck)` and `String(localized: .welcomeTitle)`

Xcode generates these names from asset catalogs (`.xcassets`) and from the strings added by hand to string catalogs
(`.xcstrings`). `swift build` doesn't, so code that uses them fails with "type 'Color' has no member 'searchBox'". Add
TepUI's plugin to the target that has the catalogs, and list them as resources:

```swift
.target(
    name: "MyAppUI",
    dependencies: [/* … */],
    resources: [.process("Assets.xcassets"), .process("Localizable.xcstrings")],
    plugins: [.plugin(name: "TepResourceSymbols", package: "TepUI")]
)
```

The names are the ones Xcode makes. On a Mac they come from Xcode, or from `swift build` with Swift 6.4 or later; with an
older one, build there with Xcode. On Linux, SwiftPM warns that it has "no rule to process" the catalogs; it copies
them, which is what TepUI needs. For another build system, run `tepui symbols <folder> --out Symbols.swift` and compile
the result. Not generated: the `UIColor`, `NSColor`, `UIImage` and `NSImage` variants.

---

### Option B (Zero Target Manifest Changes): Swift `-module-alias SwiftUI=TepUI`

If your build system or SwiftPM target already depends directly on `TepUI` (rather than the `SwiftUI` shim product) and you want `import SwiftUI` in source files to bind to `TepUI` on non-Apple targets, use Swift's built-in `-module-alias` compiler flag:

#### Via CLI (`swift build` / `swift test`)

```bash
# On Linux or Windows:
swift build -Xswiftc -module-alias -Xswiftc SwiftUI=TepUI

# Cross-compiling for Android:
swift build \
  --swift-sdk aarch64-unknown-linux-android28 \
  -Xswiftc -module-alias -Xswiftc SwiftUI=TepUI
```

#### Via `Package.swift` (for app targets that don't need to be consumed as SwiftPM dependencies)

```swift
.target(
    name: "MyAppUI",
    dependencies: [
        .product(name: "TepUI", package: "TepUI"),
    ],
    swiftSettings: [
        .unsafeFlags(
            ["-module-alias", "SwiftUI=TepUI"],
            .when(platforms: [.linux, .windows, .android])
        ),
    ]
)
```

> **When to prefer Option A vs. Option B:**
> - Use **Option A (`SwiftUI` shim product)** for reusable SwiftPM libraries—SwiftPM forbids packages that use `.unsafeFlags` from being depended on by versioned downstream packages.
> - Use **Option B (`-module-alias SwiftUI=TepUI`)** for top-level app executables, CMake/Bazel builds, or quick prototyping where you want to test an existing `import SwiftUI` target against `TepUI` directly from the command line without editing `Package.swift`.
> - **Never pass `-module-alias SwiftUI=TepUI` on Apple platforms** unless you also define `-DTEPUI_FORCE_DESKTOP` for headless testing; on macOS/iOS you want Apple's real `SwiftUI` framework with zero abstraction overhead.

---

### Option C (Recommended for New Cross-Platform Apps): `import TepUI` + `TepAdaptive`

If you want shared adaptive UI components (`AdaptiveShell`, `AdaptiveTable`, `AdaptiveActionBar`, `PlatformCapabilities`) that automatically adapt between desktop sidebars/tables/command bars and mobile tab/navigation chrome without `#if` forks:

```swift
import TepUI

struct WorkspaceView: View {
    @State private var selection: SectionID = .overview

    var body: some View {
        AdaptiveShell(
            title: "Workspace",
            destinations: [
                AdaptiveDestination(id: .overview, title: "Overview", systemImage: "house"),
                AdaptiveDestination(id: .settings, title: "Settings", systemImage: "gear"),
            ],
            selection: $selection
        ) { section in
            switch section {
            case .overview:
                Text("Overview")
            case .settings:
                Text("Settings")
            }
        }
    }
}
```

On Apple platforms, `TepUI` re-exports Apple's real `SwiftUI` alongside Apple-native implementations of `AdaptiveShell`, `AdaptiveTable`, `AdaptiveActionBar`, and `AdaptiveCommandMenu` (`Sources/TepUI/AppleAdaptive.swift`).

---

## 4. Important Portability Rule: `#if os(...)` vs `#if canImport(SwiftUI)`

Once your non-Apple targets compile with the `SwiftUI` shim or `-module-alias SwiftUI=TepUI`, **`#if canImport(SwiftUI)` evaluates to `true` on Linux, Windows, and Android!**

If you need Apple-only code (such as `AppKit` or `UIKit` interop), guard on the Apple OS rather than `canImport(SwiftUI)`:

```swift
// Good: explicitly targets Apple platforms
#if os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)
import AppKit // or UIKit
#endif

// Avoid: also matches Linux/Windows/Android when using the SwiftUI shim
#if canImport(SwiftUI)
// ...
#endif
```

---

## 5. Launching Your App on Each Platform

### macOS & iOS

Use a standard SwiftUI `@main struct MyApp: App` in Xcode or SwiftPM. TepUI adds zero runtime layer on Apple platforms.

### Linux (GTK4 + libadwaita)

Any standard `@main struct MyApp: App` target linking the `SwiftUI` (or `TepUI`) product automatically bootstraps `GTK4AppHost` on Linux when `App.main()` runs—no `TepGTK` imports or platform entry-point wrapper required:

```swift
import SwiftUI

@main
struct MyApp: App {
    var body: some Scene {
        WindowGroup("My App") {
            ContentView()
        }
    }
}
```

> **Note for Linux model/ViewModel files:** Every file with `import SwiftUI` automatically receives `TepCombine` (`ObservableObject`, `@Published`) and `FoundationNetworking` (`URLSession`) on Linux. Pure `import Foundation` model or ViewModel files that rely on Apple's implicit SDK re-exports should explicitly import `Combine` (via TepUI's `Combine` product), `Observation`, or `FoundationNetworking` where needed.

If you want explicit window geometry or application ID customization, you can also mount any `View` inside `GTK4AppHost` directly:

```swift
import DropInSwiftUISample
import TepGTK

@main
@MainActor
struct LinuxAppMain {
    static func main() {
        let host = GTK4AppHost(
            applicationID: "dev.tepui.demo",
            title: "TepUI Demo",
            defaultWidth: 1024,
            defaultHeight: 700
        )
        _ = host.run {
            DropInSampleView()
        }
    }
}
```

Run the included Linux demo directly:

```bash
swift run GTK4Demo
```

In headless CI (without Wayland/X11), run tests under `xvfb-run`:

```bash
xvfb-run -a swift test
```

### Windows (WinUI 3)

1. Compile your Swift target as a dynamic library linking `TepWinUI` and expose a session initializer. Wrap it in `TepUIThread.withUIThread`, not `MainActor.assumeIsolated` (see [Threading contract for native hosts](#threading-contract-for-native-hosts)):
   ```swift
   @_cdecl("my_app_create_session")
   public func my_app_create_session() -> UInt64 {
       TepUIThread.withUIThread {
           TepWinUISessionRegistry.shared.createAppSession(MyApp())  // or createSession { MyRootView() }
       } ?? 0
   }
   ```
2. On the WinUI UI thread, either subclass `TepWinUIApplication` (overriding `NativeLibraryName` for your DLL) or run the prebuilt `TepWinUI.Launcher.exe --dll MyApp.dll --entry my_app_create_session`. Both call `TepWinUINativeBridge.Preload()` on the UI thread, wire `RegisterWakeupCallback` to `DispatcherQueue.TryEnqueue(() => bridge.DrainPending())` for `.task`/`AsyncImage`/`Task { @MainActor }`, and connect live resize (`viewportSize`, `onGeometryChange`), theme sync, multi-window (`openWindow`), `openURL`, and Windows Clipboard automatically.
3. Every UI interaction runs a single-hop C-ABI call (`tepui_winui_dispatch_event`) that mutates Swift state, reconciles minimal diffs, and updates authentic `Microsoft.UI.Xaml` controls on WinUI's `DispatcherQueue`.

Or, to bypass .NET entirely and build pure-Swift WinRT bindings, run [Tools/winui-projections/generate-winrt.ps1](../Tools/winui-projections/generate-winrt.ps1) against your installed Windows App SDK NuGet package.

### Android (Jetpack Compose Material 3)

An app made with `tepui init` has a Gradle project in its `Android` folder. To add one to a Swift package you
already have:

```bash
tepui add android --app-name "My App" --bundle-id com.example.myapp
```

The package needs a dynamic library that starts the interface; without one, the command prints the code to add.
The app icon is the largest PNG in the package's `AppIcon` set, or the one given with `--icon`.

```bash
tepui run --target android        # build, install and open on an attached device or emulator
tepui package --target android    # a release APK in dist/ (--format aab for Google Play)
```

Both find the Android SDK, NDK and a JDK, pick the Swift toolchain that matches the installed Android SDK
(on a Mac through [swiftly](https://www.swift.org/install/), as Xcode's Swift cannot use it), and set up
Gradle. The app's resource bundles are included. The interface starts in `MainActivity`, a subclass of
`TepActivity`; `tepui.product` in `gradle.properties` names the Swift product to build.

The release APK is unsigned unless you name a key. The passwords are read from the environment:

```bash
export TEPUI_KEYSTORE_PASSWORD=...   # and TEPUI_KEY_PASSWORD, if the key has its own
tepui package --target android --format aab --keystore upload.jks --key-alias upload
```

To show TepUI views inside an Android app of your own instead:

1. Expose a session initializer from Swift calling `TepAndroidSessionRegistry.shared.createSession { MyRootView() }` inside `TepUIThread.withUIThread { ... } ?? 0`.
2. Cross-compile with the official Swift 6.4 Android SDK (or run [Examples/AndroidDemo/stage-swift-libs.sh](../Examples/AndroidDemo/stage-swift-libs.sh) to build and stage `libTepApp.so` + Swift runtime `.so`s):
   ```bash
   swift build --swift-sdk aarch64-unknown-linux-android28 -Xlinker -z -Xlinker max-page-size=16384 -c release
   ```
3. In your `ComponentActivity.onCreate` (on the Main Looper thread), load the library and create the Swift session with zero custom C/C++ JNI glue:
   ```kotlin
   TepJniBridge.loadNativeLibraries("TepApp")
   val sessionId = TepJniBridge.createSession("tepui_demo_create_android_session")
   val bridge = TepJniBridge(sessionId, store)
   bridge.syncInitialTree()
   ```
   Then mount `TepComposeHost(store, bridge)` inside any Jetpack Compose `ComponentActivity`, `NavHost`, or existing Skip screen. `TepComposeHost` automatically wires `bridge.startAsyncWakeups()` / `stopAsyncWakeups()` to Android's Main `Looper` so Swift `.task` and `Task { @MainActor }` continuations flush to Compose automatically without user input. See [Examples/AndroidDemo](../Examples/AndroidDemo/app/src/main/kotlin/dev/tepui/demo/MainActivity.kt) for a complete runnable APK.

### Threading contract for native hosts

Tep's UI state is `@MainActor`-isolated. When a Swift library is loaded into a .NET (WinUI 3) or ART (Android) process, the Swift runtime decides which thread is "main" itself. On Windows, that is **whichever thread first loads the Swift runtime DLLs**, not necessarily the WinUI UI thread. Two rules follow:

1. **Load the library on the UI thread first.** On Windows, call `TepWinUINativeBridge.Preload()` on the UI thread before any background work (thread-pool tasks, async initialization) can P/Invoke into it. On Android, call `System.loadLibrary` from the main thread.
2. **Call `tepui_*` functions only from the UI thread.** Marshal other calls with `DispatcherQueue.TryEnqueue` (Windows) or `Handler(Looper.getMainLooper())` (Android).

If either rule is broken, the C-ABI entry points return NULL (or 0 for session creation) and write a one-time diagnostic to stderr. Before this guard, the process crashed with `0xC000001D` (Illegal Instruction). `TepWinUINativeBridge` also throws `InvalidOperationException` when it is used from a thread other than the one that created it. When you write your own `@_cdecl` entry points, use `TepUIThread.withUIThread` instead of `MainActor.assumeIsolated` so they follow the same rules.

### Windows build tips

- **Short scratch path.** CI builds with `swift build --scratch-path C:\tepui\build`. Building in a long or space-containing path (for example under `C:\Users\<First Last>\Documents`) works, but keeping `.build` short avoids `MAX_PATH` trouble in dependencies.
- **Transient "permission denied" on first build.** A clean build can fail once with `failed file status check: could not access path ...\.build\out\v5\units\...: permission denied`. This is a file-locking race in the index store between parallel compile jobs, sometimes made worse by antivirus scanning. Re-run the build. If it recurs, exclude the scratch path from real-time scanning.
- **`wchar_t` warning noise.** Swift 6.4.x on Windows prints `reference to type 'wchar_t' broken by a context change` warnings for `WinSDK`. They come from the toolchain and can be ignored.

---

## 6. Recommended Migration Path for Existing SwiftUI Apps

1. **Baseline Compile:** Add the conditional `SwiftUI` shim product (Option A) and run `swift build` on Linux/Windows/Android to identify Apple-only framework imports (`AppKit`, `UIKit`, `CoreData`, etc.).
2. **Isolate Platform Services:** Work through [Moving off Apple-only frameworks](AppleFrameworks.md) for each import that has no stand-in. Keep pure Swift domain models, networking, persistence (`@AppStorage`), and state (`@Observable`) shared across all 5 platforms.
3. **Adopt `TepAdaptive` Incrementally:** Replace heavily `#if os(...)`-branched navigation containers, toolbars, and wide-screen data tables with `AdaptiveShell`, `AdaptiveActionBar`, and `AdaptiveTable`.
4. **Package & Ship:** Follow [docs/Packaging.md](Packaging.md) to build signed macOS `.app`, Windows MSIX / self-contained ZIP, Linux Flatpak / AppImage, and Android AAR / APK bundles.
