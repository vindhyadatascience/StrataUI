# StrataUI

**Write real SwiftUI once. Ship genuinely native apps on Apple, Android, Windows (WinUI 3), and Linux (GTK4 + libadwaita).**

StrataUI unifies native UI across the mobile and desktop divide: **zero abstraction tax on Apple**, companion compatibility with **Skip** (Jetpack Compose) on Android, pure-Swift native **WinUI 3** on Windows, pure-Swift native **GTK4 + libadwaita** on Linux, and a shared **`StrataAdaptive`** layer that dramatically reduces `#if` per-platform UI rewrites.

## Platform Matrix

| Platform | UI Toolkit | Runtime | Status |
| :--- | :--- | :--- | :--- |
| **iOS / iPadOS / macOS** | Real Apple `SwiftUI` | Native Swift (zero wrapper) | Re-exported directly |
| **Android** | **Jetpack Compose** (Material 3) | Native Swift (`StrataAndroid` → batched JNI → Compose) or Skip interop | RFC-0002 + `ComposeBackend` + Kotlin Compose host |
| **Windows 10/11** | **WinUI 3** (Windows App SDK) | Pure Swift via curated `swift-winrt` projections | Backend adapter + `swift-winrt` pipeline |
| **Linux** | **GTK4 + libadwaita** (GNOME HIG) | Pure Swift via direct C interop (`CGTK4Adwaita`) | Live C interop wired for Linux |
| **Headless / Tests** | `MockBackend` (in-memory widget graph) | Native Swift (macOS, Linux, Windows) | Implemented & verified |

## Why StrataUI?

Cross-platform UI approaches usually force an uncomfortable trade-off:
1. **Canvas/WebView frameworks** (Electron, Flutter, Compose Multiplatform Desktop) duplicate or approximate platform look-and-feel, losing native menus, Fluent/Mica materials, GNOME adaptive navigation, accessibility, and OS conventions.
2. **Custom cross-platform Swift DSLs** (like `SwiftCrossUI`) achieve native desktop widgets, but diverge from Apple's `SwiftUI` API—forcing you to give up real SwiftUI on iOS/macOS and Skip on Android.
3. **Mobile-only bridges** leave desktop apps to be rewritten from scratch or cluttered with hundreds of `#if` platform forks.

**StrataUI** solves both halves of the problem:
- **Layer 1 (`StrataCore` + `StrataWinUI` + `StrataGTK`):** A SwiftUI-source-compatible desktop runtime with a shared declarative-to-imperative reconciler and layout engine driving native **WinUI 3** and **GTK4 + libadwaita**.
- **Layer 2 (`StrataAdaptive`):** A shared adaptive UI foundation (`PlatformCapabilities`, `AdaptiveShell`, `AdaptiveTable`, `AdaptiveCommandSurface`, `AdaptiveActionBar`) that adapts via runtime capabilities and size classes instead of scattering `#if SKIP` / `#if os(macOS)` / `#if os(Windows)` through every screen.

## Architecture Overview

```
                  ┌───────────────────────────────────────┐
                  │         Your Shared SwiftUI           │
                  │    (import StrataUI / StrataAdaptive) │
                  └───────────────────┬───────────────────┘
                                      │
        ┌─────────────────────────────┼─────────────────────────────┐
        ▼                             ▼                             ▼
┌───────────────┐             ┌───────────────┐           ┌───────────────────┐
│ Apple Targets │             │    Android    │           │  Windows & Linux  │
│ Real SwiftUI  │             │  SkipFuseUI   │           │    StrataCore     │
│ (0 overhead)  │             │   (Compose)   │           │  (Reconciler +    │
└───────────────┘             └───────────────┘           │   Layout Engine)  │
                                                          └─────────┬─────────┘
                                                                    │
                                               ┌────────────────────┼────────────────────┐
                                               ▼                    ▼                    ▼
                                      ┌────────────────┐   ┌────────────────┐   ┌────────────────┐
                                      │  StrataWinUI   │   │   StrataGTK    │   │  MockBackend   │
                                      │ WinUI 3 / WinRT│   │ GTK4+libadwaita│   │ (Headless CI)  │
                                      └────────────────┘   └────────────────┘   └────────────────┘
```

Read the full technical design in [docs/RFC-0001-Architecture.md](docs/RFC-0001-Architecture.md) and the control-by-control mapping in [docs/PlatformMappings.md](docs/PlatformMappings.md).

## Building & Testing

`StrataCore`, `StrataAdaptive`, `StrataWinUI`, `StrataGTK`, and `StrataUI` build and test natively with Swift 6.2+ (tested on Swift 6.4):

```bash
swift build
swift test
swift run CounterDemo
```

## Documentation

- [RFC-0001: Architecture & Design](docs/RFC-0001-Architecture.md)
- [RFC-0002: Harmonious Android / Jetpack Compose Architecture (`StrataAndroid`)](docs/RFC-0002-Android-Compose.md)
- [Platform Control & Modifier Mappings](docs/PlatformMappings.md)
- [Android Jetpack Compose Backend (`StrataAndroid`)](Sources/StrataAndroid/README.md)
- [WinUI 3 Backend & `swift-winrt` Pipeline (`StrataWinUI`)](Sources/StrataWinUI/README.md)
- [GTK4 + libadwaita Backend (`StrataGTK`)](Sources/StrataGTK/README.md)

## License & Attribution

Licensed under the **Apache License 2.0**. See [LICENSE](LICENSE) and [NOTICE](NOTICE) for acknowledgments of Skip, SwiftCrossUI, `swift-winrt`, and Adwaita for Swift. StrataUI is an independent project and is not affiliated with Skip Tools, Inc.
