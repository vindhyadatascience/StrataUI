<p align="center">
  <img src="Assets/TepUI-Banner.png" alt="TepUI — Write SwiftUI once. Ship native everywhere." width="100%" />
</p>

# TepUI

*Named after the Tepui Swift (`Streptoprocne phelpsi`).*

**Write SwiftUI once. Get native apps on Apple, Android (Jetpack Compose), Windows (WinUI 3) and Linux (GTK4 + libadwaita).**

On Apple platforms your app uses Apple's own SwiftUI, with nothing in between. Elsewhere TepUI runs the same Swift code and shows it with the system's own controls: no web view, and no imitation of another platform's look.

> **Status: early.** New apps are the best fit today. Existing apps usually need some changes first, mostly around frameworks that only Apple has, such as StoreKit and HealthKit. The API can still change, and there are no tagged releases yet.

## Platforms

| Platform | Shown with | State |
| :--- | :--- | :--- |
| **iOS, iPadOS, macOS** | Apple's SwiftUI | Your code, unchanged |
| **Linux** | GTK4 + libadwaita | Checked in CI against live widgets ([details](Sources/TepGTK/README.md)) |
| **Android 9 and later** | Jetpack Compose, Material 3 | Checked in CI with Compose, and with a release app on emulators ([details](Sources/TepAndroid/README.md)) |
| **Windows 10 and 11** | WinUI 3 | Checked in CI against live controls. File dialogs and links that open the app are still missing ([details](Sources/TepWinUI/README.md#status-december-2026)) |

**[What works where](docs/conformance/COMPATIBILITY_MATRIX.md)** goes through 165 parts of SwiftUI on each platform. Every claim there names a check, and CI fails if that check didn't run and pass. It also lists the known gaps, what is untested, and how much of 14 existing apps compiles unchanged.

## Start a new app

```bash
git clone https://github.com/vindhyadatascience/TepUI.git && cd TepUI
swift run tepui doctor                          # what is installed, and what is missing
swift run tepui init MyApp --dir ../MyApp       # an app for all platforms
cd ../MyApp && swift run
```

**[Getting Started](docs/GettingStarted.md)** covers what each platform needs and how to run the app there.

## Bring an existing app

Files that say `import SwiftUI` can stay as they are: off Apple platforms, TepUI provides modules of that name and of others, such as `Combine`, `Charts`, `SwiftData` and `PhotosUI`. How much else has to change depends mostly on the other frameworks that the app uses.

```bash
swift run tepui adopt ../MyApp --dry-run     # reads MyApp.xcodeproj and says what would be made, and what needs work
swift run tepui adopt ../MyApp               # a Package.swift and an Android project beside it; no source file changes
```

1. Look up your app's imports in **[Moving off Apple-only frameworks](docs/AppleFrameworks.md)**, which has a path and sample code for each.
2. Follow **[Getting Started](docs/GettingStarted.md#3-choosing-your-import-strategy)**, or give a coding agent the **[`tepui-adopt` skill](.agents/skills/tepui-adopt/SKILL.md)** and its [guide](docs/AgentAdoptionGuide.md).
3. Run a debug build. It says in the console when a modifier is accepted but does nothing yet.

## Why TepUI?

Cross-platform UI approaches usually force an uncomfortable trade-off:
1. **Canvas/WebView frameworks** (Electron, Flutter, Compose Multiplatform Desktop) duplicate or approximate platform look-and-feel, losing native menus, Fluent/Mica materials, GNOME adaptive navigation, accessibility, and OS conventions.
2. **Custom cross-platform Swift DSLs** (like `SwiftCrossUI`) achieve native desktop widgets, but diverge from Apple's `SwiftUI` API—forcing you to give up real SwiftUI on iOS/macOS.
3. **Mobile-only bridges** leave desktop apps to be rewritten from scratch or cluttered with hundreds of `#if` platform forks.

**TepUI** keeps SwiftUI on Apple platforms and native controls everywhere else:
- **`import SwiftUI` stays:** Off Apple platforms, TepUI provides `SwiftUI`, `SwiftData`, `Combine`, `Charts`, `PhotosUI`, `AVKit`, `UniformTypeIdentifiers`, `OSLog`, `os`, `CoreGraphics`, `CoreTransferable`, `Accessibility`, `CoreLocation`, `CoreMedia`, `TipKit`, `MapKit` and `StoreKit` modules, each covering part of the original, plus `TepWebKit`, `TepUIKit` and `TepAppKit`. See [an example](Examples/DropInSwiftUISample/DropInSampleView.swift).
- **Layer 1 (`TepCore` + `TepAndroid` + `TepWinUI` + `TepGTK`):** A SwiftUI-source-compatible reconciler with stateful `ViewModifier`s, `@Observable` / `@AppStorage` / `@FocusState` / `@FocusedValue` / `PreferenceKey` state engine, `onGeometryChange`, 3-step stack layout solver, `Canvas`/`Charts`, and virtualized `Table` driving authentic native toolkits on every OS.
- **Layer 2 (`TepAdaptive`):** A shared adaptive UI foundation (`PlatformCapabilities`, `AdaptiveShell`, `AdaptiveTable`, `AdaptiveActionBar`, `AdaptiveCommandMenu`) that adapts via runtime capabilities and size classes instead of scattering `#if os(...)` through every screen.
- **Built-In Toolchain & Packager CLI (`tepui`):** `tepui doctor`, `tepui init`, `tepui adopt`, `tepui sdk`, `tepui build`, `tepui run`, and `tepui package` manage cross-compilation SDKs and produce native `.dmg`, `.apk`/`.aab`, `.deb`/Flatpak/AppImage, and Windows NSIS/ZIP artifacts.

## Architecture Overview

```
                   ┌──────────────────────────────────────────────┐
                   │             Your Shared SwiftUI              │
                   │  (unmodified `import SwiftUI` or `TepUI`) │
                   └──────────────────────┬───────────────────────┘
                                          │
          ┌───────────────────────────────┴───────────────────────────────┐
          ▼                                                               ▼
┌───────────────────┐                                       ┌───────────────────────────┐
│   Apple Targets   │                                       │  Android, Windows, Linux  │
│   Real SwiftUI    │                                       │        TepCore         │
│  (0 overhead) +   │                                       │  (Reconciler, Layout,     │
│  Apple Adaptive   │                                       │   State, TepAdaptive)  │
└───────────────────┘                                       └─────────────┬─────────────┘
                                                                          │
                        ┌────────────────────────┬────────────────────────┴────────────────────────┐
                        ▼                        ▼                        ▼                        ▼
               ┌─────────────────┐      ┌─────────────────┐      ┌─────────────────┐      ┌─────────────────┐
               │  TepAndroid  │      │   TepWinUI   │      │    TepGTK    │      │   MockBackend   │
               │ Compose M3 /JNI │      │ WinUI 3 / WinRT │      │ GTK4+libadwaita │      │  (Headless CI)  │
               │ (+Skip Interop) │      │ (Fluent / Mica) │      │   (GNOME HIG)   │      │                 │
               └─────────────────┘      └─────────────────┘      └─────────────────┘      └─────────────────┘
```

## Build TepUI itself

With Swift 6.2 or later (CI uses 6.3 and 6.4):

```bash
swift build
swift test
swift run CounterDemo

# On Linux with GTK4 + libadwaita installed, launch the native GNOME GUI demo:
swift run GTK4Demo
```

## Documentation

- **[Getting Started & Migration Guide](docs/GettingStarted.md)** — `Package.swift` setup, drop-in `SwiftUI` & ecosystem shims, `-module-alias SwiftUI=TepUI`, and platform launch guides
- **[AI Agent Adoption Guide](docs/AgentAdoptionGuide.md)** & **[`tepui-adopt` Agent Skill](.agents/skills/tepui-adopt/SKILL.md)** — Drop-in `AGENTS.md` template, portable agent skill, `@Environment` service-boundary patterns, and incremental Skip/Android consolidation playbook
- **[Moving off Apple-only frameworks](docs/AppleFrameworks.md)** — MapKit, CoreLocation, StoreKit, notifications, widgets, Firebase and more: what to use on each platform, with sample code
- **[What works where](docs/conformance/COMPATIBILITY_MATRIX.md)** — Per platform, from checks that run in CI, with known gaps and what is untested
- **[Conformance Suite](docs/conformance/README.md)** — 25 shared live scenarios across GTK4, WinUI 3, and Android Jetpack Compose M3
- **[Platform Control & Modifier Mappings](docs/PlatformMappings.md)** — Native toolkit mappings across Apple, Android, Windows, and Linux
- **[Packaging & Distribution Recipes](docs/Packaging.md)** — `tepui package`, `SwiftBundler`, Linux `.deb`/Flatpak/AppImage, Windows NSIS/MSIX/ZIP, and Android AAR/APK/AAB ([Packaging/](Packaging/))
- [RFC-0001: Architecture & Design](docs/RFC-0001-Architecture.md)
- [RFC-0002: Harmonious Android / Jetpack Compose Architecture (`TepAndroid`)](docs/RFC-0002-Android-Compose.md)
- [Android Jetpack Compose Backend (`TepAndroid`)](Sources/TepAndroid/README.md)
- [WinUI 3 Backend & `swift-winrt` Pipeline (`TepWinUI`)](Sources/TepWinUI/README.md)
- [GTK4 + libadwaita Backend (`TepGTK`)](Sources/TepGTK/README.md)

## License & Attribution

Licensed under the **Apache License 2.0**. See [LICENSE](LICENSE) and [NOTICE](NOTICE) for acknowledgments of Skip, SwiftCrossUI, `swift-winrt`, and Adwaita for Swift, and for the bundled Fluent UI System Icons (MIT). TepUI is an independent project and is not affiliated with Skip Tools, Inc.
