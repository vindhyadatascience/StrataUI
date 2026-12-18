# Getting Started with StrataUI

StrataUI lets you write standard SwiftUI once and ship genuinely native apps across **macOS/iOS (Apple SwiftUI)**, **Android (Jetpack Compose Material 3)**, **Windows 10/11 (WinUI 3)**, and **Linux (GTK4 + libadwaita)**.

---

## 1. Prerequisites

| Platform | Toolchain & Dependencies |
| :--- | :--- |
| **macOS / iOS** | Xcode 16+ / Swift 6.2+ (tested on Swift 6.4). Zero third-party runtime dependencies. |
| **Linux (Ubuntu 24.04 / Fedora)** | Swift 6.2+ (tested on 6.4.2), `pkg-config`, GTK4 & libadwaita dev headers:<br>`sudo apt-get install -y pkg-config libgtk-4-dev libadwaita-1-dev` (Ubuntu/Debian)<br>`sudo dnf install -y pkgconfig gtk4-devel libadwaita-devel` (Fedora) |
| **Windows 10 / 11** | Official Swift 6.2+ Windows toolchain (tested on 6.4.2), Visual Studio 2022 Build Tools (C++ & Windows 10/11 SDK), and .NET 8 SDK for the `StrataWinUI.Host` WinUI 3 host. |
| **Android (API 28+)** | Swift 6.4.4 Linux/macOS toolchain + official Swift SDK for Android (`aarch64-unknown-linux-android28`), Android NDK r27+, JDK 17+, and Gradle 8.10+. |

---

## 2. Adding StrataUI to `Package.swift`

Add `StrataUI` as a package dependency:

```swift
dependencies: [
    .package(url: "https://github.com/vindhyadatascience/StrataUI.git", branch: "main"),
]
```

Then choose **one of three import strategies** depending on whether you are bringing an existing SwiftUI codebase or starting fresh.

---

## 3. Choosing Your Import Strategy

### Option A (Recommended for Existing SwiftUI Apps): Drop-In `SwiftUI` Shim

StrataUI vends a non-Apple `SwiftUI` library product (`Sources/SwiftUIShim/SwiftUI.swift`) that re-exports `StrataUI` on Linux, Windows, and Android, and is omitted on Apple platforms.

This lets **100% unmodified `import SwiftUI` source files** compile with zero compiler flags:

```swift
.target(
    name: "MySharedUI",
    dependencies: [
        // On Apple platforms, `import SwiftUI` resolves to Apple's SDK SwiftUI.
        // On Linux, Windows, and Android, it resolves to StrataUI's drop-in SwiftUI shim.
        .product(
            name: "SwiftUI",
            package: "StrataUI",
            condition: .when(platforms: [.linux, .windows, .android])
        ),
    ]
)
```

See [Examples/DropInSwiftUISample/DropInSampleView.swift](../Examples/DropInSwiftUISample/DropInSampleView.swift) for a complete, CI-verified screen with zero `StrataUI` imports and zero `#if` guards that compiles on macOS, Linux, Windows, and ARM64 Android.

---

### Option B (Zero Target Manifest Changes): Swift `-module-alias SwiftUI=StrataUI`

If your build system or SwiftPM target already depends directly on `StrataUI` (rather than the `SwiftUI` shim product) and you want `import SwiftUI` in source files to bind to `StrataUI` on non-Apple targets, use Swift's built-in `-module-alias` compiler flag:

#### Via CLI (`swift build` / `swift test`)

```bash
# On Linux or Windows:
swift build -Xswiftc -module-alias -Xswiftc SwiftUI=StrataUI

# Cross-compiling for Android:
swift build \
  --swift-sdk aarch64-unknown-linux-android28 \
  -Xswiftc -module-alias -Xswiftc SwiftUI=StrataUI
```

#### Via `Package.swift` (for app targets that don't need to be consumed as SwiftPM dependencies)

```swift
.target(
    name: "MyAppUI",
    dependencies: [
        .product(name: "StrataUI", package: "StrataUI"),
    ],
    swiftSettings: [
        .unsafeFlags(
            ["-module-alias", "SwiftUI=StrataUI"],
            .when(platforms: [.linux, .windows, .android])
        ),
    ]
)
```

> **When to prefer Option A vs. Option B:**
> - Use **Option A (`SwiftUI` shim product)** for reusable SwiftPM libraries—SwiftPM forbids packages that use `.unsafeFlags` from being depended on by versioned downstream packages.
> - Use **Option B (`-module-alias SwiftUI=StrataUI`)** for top-level app executables, CMake/Bazel builds, or quick prototyping where you want to test an existing `import SwiftUI` target against `StrataUI` directly from the command line without editing `Package.swift`.
> - **Never pass `-module-alias SwiftUI=StrataUI` on Apple platforms** unless you also define `-DSTRATA_FORCE_DESKTOP` for headless testing; on macOS/iOS you want Apple's real `SwiftUI` framework with zero abstraction overhead.

---

### Option C (Recommended for New Cross-Platform Apps): `import StrataUI` + `StrataAdaptive`

If you want shared adaptive UI components (`AdaptiveShell`, `AdaptiveTable`, `AdaptiveActionBar`, `PlatformCapabilities`) that automatically adapt between desktop sidebars/tables/command bars and mobile tab/navigation chrome without `#if` forks:

```swift
import StrataUI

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

On Apple platforms, `StrataUI` re-exports Apple's real `SwiftUI` alongside Apple-native implementations of `AdaptiveShell`, `AdaptiveTable`, `AdaptiveActionBar`, and `AdaptiveCommandMenu` (`Sources/StrataUI/AppleAdaptive.swift`).

---

## 4. Important Portability Rule: `#if os(...)` vs `#if canImport(SwiftUI)`

Once your non-Apple targets compile with the `SwiftUI` shim or `-module-alias SwiftUI=StrataUI`, **`#if canImport(SwiftUI)` evaluates to `true` on Linux, Windows, and Android!**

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

Use a standard SwiftUI `@main struct MyApp: App` in Xcode or SwiftPM. StrataUI adds zero runtime layer on Apple platforms.

### Linux (GTK4 + libadwaita)

Mount any `View` (including an unmodified `import SwiftUI` view) inside `GTK4AppHost`:

```swift
import DropInSwiftUISample
import StrataGTK

@main
@MainActor
struct LinuxAppMain {
    static func main() {
        let host = GTK4AppHost(
            applicationID: "dev.strataui.demo",
            title: "StrataUI Demo",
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

1. Compile your Swift target as a dynamic library linking `StrataWinUI` and expose a session initializer calling `StrataWinUIRuntime.shared.createSession { MyRootView() }`.
2. Launch `StrataWinUIWindow` in `Sources/StrataWinUI/WinUIHost/StrataWinUI.Host` passing the session ID and your Swift DLL name to `StrataWinUIBridge`.
3. Every UI interaction runs a single-hop C-ABI call (`strata_winui_dispatch_event`) that mutates Swift state, reconciles minimal diffs, and updates authentic `Microsoft.UI.Xaml` controls on WinUI's `DispatcherQueue`.

Or, to bypass .NET entirely and build pure-Swift WinRT bindings, run [Tools/winui-projections/generate-winrt.ps1](../Tools/winui-projections/generate-winrt.ps1) against your installed Windows App SDK NuGet package.

### Android (Jetpack Compose Material 3)

1. Expose a session initializer from Swift calling `StrataAndroidRuntime.shared.createSession { MyRootView() }`.
2. Cross-compile with the official Swift 6.4 Android SDK:
   ```bash
   swift build --swift-sdk aarch64-unknown-linux-android28 -c release
   ```
3. Mount `StrataComposeHost(store, bridge)` inside any Jetpack Compose `ComponentActivity`, `NavHost`, or existing Skip screen.

---

## 6. Recommended Migration Path for Existing SwiftUI Apps

1. **Baseline Compile:** Add the conditional `SwiftUI` shim product (Option A) and run `swift build` on Linux/Windows/Android to identify Apple-only framework imports (`AppKit`, `UIKit`, `CoreData`, etc.).
2. **Isolate Platform Services:** Keep pure Swift domain models, networking, persistence (`@AppStorage`), and state (`@Observable`) shared across all 5 platforms.
3. **Adopt `StrataAdaptive` Incrementally:** Replace heavily `#if os(...)`-branched navigation containers, toolbars, and wide-screen data tables with `AdaptiveShell`, `AdaptiveActionBar`, and `AdaptiveTable`.
4. **Package & Ship:** Follow [docs/Packaging.md](Packaging.md) to build signed macOS `.app`, Windows MSIX / self-contained ZIP, Linux Flatpak / AppImage, and Android AAR / APK bundles.
