<p align="center">
  <img src="Assets/TepUI-Banner.png" alt="TepUI — Write SwiftUI once. Ship native everywhere." width="100%" />
</p>

# TepUI

*Named after the Tepui Swift (`Streptoprocne phelpsi`).*

**Write real SwiftUI once. Ship genuinely native apps on Apple, Android (Jetpack Compose Material 3), Windows (WinUI 3), and Linux (GTK4 + libadwaita).**

TepUI unifies native UI across the mobile and desktop divide: **zero abstraction tax on Apple**, native Swift 6.4 → **Jetpack Compose Material 3** on Android (incrementally embeddable in existing Skip or Compose apps), native **WinUI 3** on Windows, pure-Swift native **GTK4 + libadwaita** on Linux, an **unmodified `import SwiftUI` drop-in shim**, and a shared **`TepAdaptive`** layer that dramatically reduces `#if` per-platform UI rewrites.

## Platform Matrix

| Platform | UI Toolkit | Runtime | Conformance & Status |
| :--- | :--- | :--- | :--- |
| **iOS / iPadOS / macOS** | Real Apple `SwiftUI` | Native Swift (zero wrapper) | Re-exported directly + Apple `TepAdaptive` |
| **Android (API 28+)** | **Jetpack Compose** (Material 3) | Native Swift 6.4 (`TepAndroid` → single-hop JNI → Compose M3) | [What works](docs/conformance/COMPATIBILITY_MATRIX.md); M3 typography, hoisted `TopAppBar`/`BottomAppBar`, full `Canvas`/`TepCharts`, Pickers, `SwipeToDismissBox`, adaptive Phone/Tablet/Desktop (`TepComposeConformanceTest`, and a release app driven on emulators in CI) ([details](Sources/TepAndroid/README.md)) |
| **Windows 10/11** | **WinUI 3** (Windows App SDK 1.8) | Native Swift 6.4 (`TepWinUI` → WinUI 3 Host + curated `swift-winrt` projections) | [What works](docs/conformance/COMPATIBILITY_MATRIX.md); live `TepWinUI.Harness`, `TepWinUIApplication` / `TepWinUI.Launcher`, multi-window, live resize, `onGeometryChange`, `DragGesture`/`MagnificationGesture`, CI-verified ([status & gaps](Sources/TepWinUI/README.md#status-december-2026)) |
| **Linux** | **GTK4 + libadwaita** (GNOME HIG) | Pure Swift via direct C interop (`CGTK4Adwaita`) | [What works](docs/conformance/COMPATIBILITY_MATRIX.md); unified `AdwToolbarView`/`AdwHeaderBar` chrome, Adwaita typography & theme tokens, native libadwaita containers/controls, Dark-Mode PangoCairo Canvas, 25-scenario live `GTK4Harness` under Xvfb ([details](Sources/TepGTK/README.md)) |
| **Headless / Tests** | `MockBackend` (in-memory widget graph) | Native Swift (macOS, Linux, Windows) | Swift Testing suites that CI runs on all three |

See **[docs/conformance/COMPATIBILITY_MATRIX.md](docs/conformance/COMPATIBILITY_MATRIX.md)** for what works on each platform. Every claim there names a check, and CI fails if that check does not run and pass. It also lists known gaps, what is untested, and how much of 14 existing apps compiles unchanged.

## Why TepUI?

Cross-platform UI approaches usually force an uncomfortable trade-off:
1. **Canvas/WebView frameworks** (Electron, Flutter, Compose Multiplatform Desktop) duplicate or approximate platform look-and-feel, losing native menus, Fluent/Mica materials, GNOME adaptive navigation, accessibility, and OS conventions.
2. **Custom cross-platform Swift DSLs** (like `SwiftCrossUI`) achieve native desktop widgets, but diverge from Apple's `SwiftUI` API—forcing you to give up real SwiftUI on iOS/macOS.
3. **Mobile-only bridges** leave desktop apps to be rewritten from scratch or cluttered with hundreds of `#if` platform forks.

**TepUI** solves both halves of the problem:
- **Drop-In `import SwiftUI` & Apple Ecosystem Shims:** Bring existing SwiftUI screens across Apple, Android, Windows, and Linux with zero source modifications via conditional non-Apple shim products (`SwiftUI`, `Combine`, `Charts`, `PhotosUI`, `AVKit`, `UniformTypeIdentifiers`, `OSLog`, `os`, `CoreGraphics`, `CoreTransferable`, `Accessibility`, `StoreKit`) or `-module-alias SwiftUI=TepUI`, plus cross-platform `TepWebKit`, `TepUIKit`, and `TepAppKit`. See [Examples/DropInSwiftUISample/DropInSampleView.swift](Examples/DropInSwiftUISample/DropInSampleView.swift).
- **Layer 1 (`TepCore` + `TepAndroid` + `TepWinUI` + `TepGTK`):** A SwiftUI-source-compatible reconciler with stateful `ViewModifier`s, `@Observable` / `@AppStorage` / `@FocusState` / `@FocusedValue` / `PreferenceKey` state engine, `onGeometryChange`, 3-step stack layout solver, `Canvas`/`Charts`, and virtualized `Table` driving authentic native toolkits on every OS.
- **Layer 2 (`TepAdaptive`):** A shared adaptive UI foundation (`PlatformCapabilities`, `AdaptiveShell`, `AdaptiveTable`, `AdaptiveActionBar`, `AdaptiveCommandMenu`) that adapts via runtime capabilities and size classes instead of scattering `#if os(...)` through every screen.
- **Built-In Toolchain & Packager CLI (`tepui`):** `tepui doctor`, `tepui init`, `tepui sdk`, `tepui build`, `tepui run`, and `tepui package` manage cross-compilation SDKs and produce native `.dmg`, `.apk`/`.aab`, `.deb`/Flatpak/AppImage, and Windows NSIS/ZIP artifacts.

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

## Quick Start

`TepCore`, `TepAdaptive`, `TepAndroid`, `TepWinUI`, `TepGTK`, `TepUI`, and the unmodified `DropInSwiftUISample` build and test natively with Swift 6.2+ (CI-verified on Swift 6.4):

```bash
swift build
swift test
swift run CounterDemo
swift run tepui doctor

# On Linux with GTK4 + libadwaita installed, launch the native GNOME GUI demo:
swift run GTK4Demo
```

See **[docs/GettingStarted.md](docs/GettingStarted.md)** for `Package.swift` setup, drop-in shim products vs. `-module-alias SwiftUI=TepUI`, and platform launch guides.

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
