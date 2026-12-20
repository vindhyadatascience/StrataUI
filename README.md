<p align="center">
  <img src="Assets/TepUI-Banner.png" alt="TepUI — Write SwiftUI once. Ship native everywhere." width="100%" />
</p>

# TepUI

*Named after the Tepui Swift (`Streptoprocne phelpsi`).*

**Write real SwiftUI once. Ship genuinely native apps on Apple, Android (Jetpack Compose Material 3), Windows (WinUI 3), and Linux (GTK4 + libadwaita).**

TepUI unifies native UI across the mobile and desktop divide: **zero abstraction tax on Apple**, native Swift 6.4 → **Jetpack Compose Material 3** on Android (incrementally embeddable in existing Skip or Compose apps), native **WinUI 3** on Windows, pure-Swift native **GTK4 + libadwaita** on Linux, an **unmodified `import SwiftUI` drop-in shim**, and a shared **`TepAdaptive`** layer that dramatically reduces `#if` per-platform UI rewrites.

## Platform Matrix

| Platform | UI Toolkit | Runtime | Status |
| :--- | :--- | :--- | :--- |
| **iOS / iPadOS / macOS** | Real Apple `SwiftUI` | Native Swift (zero wrapper) | Re-exported directly + Apple `TepAdaptive` (CI-verified) |
| **Android (API 28+)** | **Jetpack Compose** (Material 3) | Native Swift 6.4 (`TepAndroid` → single-hop JNI → Compose M3) | Swift ARM64 cross-compile + Gradle/NDK/JUnit (CI-verified) |
| **Windows 10/11** | **WinUI 3** (Windows App SDK) | Native Swift 6.4 (`TepWinUI` → WinUI 3 Host + curated `swift-winrt` projections) | Windows App SDK 1.8 host; layout, navigation, toolbars, search, presentations, grids, theme, animation and SF Symbols checked in live windows by a 19-scenario CI harness ([status & gaps](Sources/TepWinUI/README.md#status-december-2026)) |
| **Linux** | **GTK4 + libadwaita** (GNOME HIG) | Pure Swift via direct C interop (`CGTK4Adwaita`) | Live GTK4/Adwaita widgets & GObject signals under Xvfb (CI-verified) |
| **Headless / Tests** | `MockBackend` (in-memory widget graph) | Native Swift (macOS, Linux, Windows) | Implemented & CI-verified |

## Why TepUI?

Cross-platform UI approaches usually force an uncomfortable trade-off:
1. **Canvas/WebView frameworks** (Electron, Flutter, Compose Multiplatform Desktop) duplicate or approximate platform look-and-feel, losing native menus, Fluent/Mica materials, GNOME adaptive navigation, accessibility, and OS conventions.
2. **Custom cross-platform Swift DSLs** (like `SwiftCrossUI`) achieve native desktop widgets, but diverge from Apple's `SwiftUI` API—forcing you to give up real SwiftUI on iOS/macOS.
3. **Mobile-only bridges** leave desktop apps to be rewritten from scratch or cluttered with hundreds of `#if` platform forks.

**TepUI** solves both halves of the problem:
- **Drop-In `import SwiftUI` Compatibility (`SwiftUI` shim / `-module-alias SwiftUI=TepUI`):** Bring existing SwiftUI screens across Apple, Android, Windows, and Linux with zero source modifications to establish an immediate native baseline. See [Examples/DropInSwiftUISample/DropInSampleView.swift](Examples/DropInSwiftUISample/DropInSampleView.swift).
- **Layer 1 (`TepCore` + `TepAndroid` + `TepWinUI` + `TepGTK`):** A SwiftUI-source-compatible reconciler, `@Observable` / `@AppStorage` / `@FocusState` state engine, 3-step stack layout solver, and virtualized `Table` driving authentic native toolkits on every OS.
- **Layer 2 (`TepAdaptive`):** A shared adaptive UI foundation (`PlatformCapabilities`, `AdaptiveShell`, `AdaptiveTable`, `AdaptiveActionBar`, `AdaptiveCommandMenu`) that adapts via runtime capabilities and size classes instead of scattering `#if os(...)` through every screen.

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

# On Linux with GTK4 + libadwaita installed, launch the native GNOME GUI demo:
swift run GTK4Demo
```

See **[docs/GettingStarted.md](docs/GettingStarted.md)** for `Package.swift` setup, drop-in `SwiftUI` shim vs. `-module-alias SwiftUI=TepUI`, and migration guidance.

## Documentation

- **[Getting Started & Migration Guide](docs/GettingStarted.md)** — `Package.swift` setup, drop-in `SwiftUI` shim, `-module-alias SwiftUI=TepUI`, and platform launch guides
- **[AI Agent Adoption Guide](docs/AgentAdoptionGuide.md)** & **[`tepui-adopt` Agent Skill](.agents/skills/tepui-adopt/SKILL.md)** — Drop-in `AGENTS.md` template, portable agent skill, `@Environment` service-boundary patterns, and incremental Skip/Android consolidation playbook
- **[Packaging & Distribution Recipes](docs/Packaging.md)** — `SwiftBundler`, Linux Flatpak & AppImage, Windows MSIX & unpackaged self-contained ZIP, and Android AAR / APK / AAB ([Packaging/](Packaging/))
- [RFC-0001: Architecture & Design](docs/RFC-0001-Architecture.md)
- [RFC-0002: Harmonious Android / Jetpack Compose Architecture (`TepAndroid`)](docs/RFC-0002-Android-Compose.md)
- [Platform Control & Modifier Mappings](docs/PlatformMappings.md)
- **[Conformance Cases](docs/conformance/README.md)**: platform-neutral SwiftUI behaviors every backend is scored against, with demo views and the WinUI 3 live-window harness
- [Android Jetpack Compose Backend (`TepAndroid`)](Sources/TepAndroid/README.md)
- [WinUI 3 Backend & `swift-winrt` Pipeline (`TepWinUI`)](Sources/TepWinUI/README.md)
- [GTK4 + libadwaita Backend (`TepGTK`)](Sources/TepGTK/README.md)

## License & Attribution

Licensed under the **Apache License 2.0**. See [LICENSE](LICENSE) and [NOTICE](NOTICE) for acknowledgments of Skip, SwiftCrossUI, `swift-winrt`, and Adwaita for Swift, and for the bundled Fluent UI System Icons (MIT). TepUI is an independent project and is not affiliated with Skip Tools, Inc.
