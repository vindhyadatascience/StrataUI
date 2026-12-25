# AI Agent Adoption Guide for TepUI

This guide helps engineering teams and AI coding agents (Antigravity, Claude Code, Codex, Cursor, etc.) **adopt TepUI cleanly**—whether starting a new cross-platform SwiftUI app, bringing an existing iOS/macOS SwiftUI codebase to Android/Windows/Linux, or consolidating an existing Skip/Android fork onto a single minimally branched SwiftUI UI codebase.

---

## 1. Install the Portable `tepui-adopt` Agent Skill

TepUI ships an open-standard Agent Skill at [`.agents/skills/tepui-adopt/SKILL.md`](../.agents/skills/tepui-adopt/SKILL.md). Copy it into any downstream application repository so coding agents automatically follow TepUI's architecture, build commands, and cross-platform idioms:

```bash
# Project-local install (recommended — committed in your app repo for the whole team)
mkdir -p .agents/skills/tepui-adopt
cp -f /path/to/TepUI/.agents/skills/tepui-adopt/SKILL.md .agents/skills/tepui-adopt/SKILL.md

# Or install globally for all local sessions
mkdir -p ~/.agents/skills/tepui-adopt
cp -f /path/to/TepUI/.agents/skills/tepui-adopt/SKILL.md ~/.agents/skills/tepui-adopt/SKILL.md
```

> **Greenfield projects:** `tepui init <AppName>` automatically generates a tailored `AGENTS.md` in the root of every scaffolded app.

---

## 2. Copy-Pasteable `AGENTS.md` Template for Downstream TepUI Apps

Add the following section to your downstream repository's `AGENTS.md` (or `CLAUDE.md`) so every agent session follows the same rules:

```markdown
## TepUI Cross-Platform SwiftUI Guidelines

This app uses **TepUI** to compile one shared SwiftUI UI codebase natively across Apple (real SwiftUI), Android (Jetpack Compose Material 3), Windows 10/11 (WinUI 3), and Linux (GTK4 + libadwaita).

### Architecture Rules
- **Keep `Sources/<AppName>UI/` unbranched vanilla `import SwiftUI`.** Do not scatter `#if os(...)` or `#if SKIP` forks through SwiftUI views. Use `TepAdaptive` (`AdaptiveShell`, `AdaptiveTable`, `AdaptiveActionBar`, `PlatformCapabilities`) or `@Environment(\.horizontalSizeClass)` when mobile and desktop chrome should differ.
- **Never guard Apple-only code with `#if canImport(SwiftUI)`.** With TepUI, `canImport(SwiftUI)` is `true` on Android, Windows, and Linux. Always guard Apple-only APIs with `#if canImport(UIKit)`, `#if canImport(AppKit)`, or `#if os(macOS) || os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)`.
- **Isolate non-UI Apple frameworks behind `@Environment` protocols.** Keep Keychain (`Security`), `CryptoKit`, `AuthenticationServices`, `LocalAuthentication`, `CoreData`, `CloudKit`, in-app purchase billing (`StoreKit` products/transactions; note that `requestReview` is already shimmed via TepUI's `StoreKit` drop-in product), and platform host glue behind `Sendable` protocol interfaces exposed via `@Entry` on `EnvironmentValues`, with thin platform adapters injected at the host entry point.
- **Give every Apple-only framework a deliberate path.** Follow TepUI's `docs/AppleFrameworks.md`: a stand-in, a cross-platform package, plain SwiftUI, an optional service with one adapter per platform, or leaving the feature out and hiding it. Never add an empty stand-in just to make the build pass, and tell the team what each platform will lack.
- **Do not hack around missing standard SwiftUI APIs with app-side `#if` forks.** Check TepUI's `docs/PlatformMappings.md` first; if a standard SwiftUI API is genuinely missing, use an equivalent supported SwiftUI API and file an upstream TepUI issue.

### Build, Test & Packaging Commands
- Verify host toolchains: `tepui doctor`
- Run native macOS/host tests: `swift test`
- Verify Android ARM64 cross-compile of shared UI:
  `TEPUI_SWIFTUI_SHIM=1 tepui build --target android --arch arm64 --target-name <AppName>UI`
- Package or run on Android/macOS/Linux/Windows:
  `tepui package --target <android|macos|linux|windows> --arch <arm64|x86_64|universal> --dry-run`
```

---

## 3. Architectural Playbook: Adopting TepUI in an Existing SwiftUI App

Most SwiftUI views and modifiers compile on TepUI. How well each one works differs by platform: check the ones your app relies on in [COMPATIBILITY_MATRIX.md](conformance/COMPATIBILITY_MATRIX.md), which also lists known gaps. The API that compiles includes `@Observable`, `@Entry`, `#Preview`, stateful `ViewModifier`s (`@State`/`@Environment`), `onGeometryChange`, `NavigationStack`, `NavigationSplitView`, `TabView`/`Tab`/`TabSection`, `Table`, `List`, `Grid`, `PhaseAnimator`, `KeyframeAnimator`, `MeshGradient`, `Charts`, `Group(subviews:/sections:)`, `.searchable` with `\.isSearching`/`\.dismissSearch`, `TepCombine`, and more.

Much of the migration work is separating non-UI Apple frameworks from SwiftUI views.

If the app is an Xcode project, begin with `tepui adopt <folder> --dry-run`: it lists the frameworks without a counterpart and the files that import them. Without `--dry-run` it writes the package. See [From an Xcode project](GettingStarted.md#from-an-xcode-project).

### Step-by-Step Playbook for Agents

1. **Inventory non-UI imports in your UI target.**
   Scan your SwiftUI target for imports other than `SwiftUI`, `Foundation`, `Observation`, and `Combine`:

   ```bash
   grep -rn "^import " Sources/MyAppUI/ | grep -vE "SwiftUI|Foundation|Observation|Combine" | sort -u
   ```

2. **Categorize each platform seam.** The table covers the most common ones. [AppleFrameworks.md](AppleFrameworks.md) goes through the rest (MapKit, CoreLocation, StoreKit purchases, notifications, widgets, TipKit, media, machine learning) with sample code and what to use on each platform.

   | Apple Framework / Seam | Recommended Cross-Platform Strategy |
   | :--- | :--- |
   | `UniformTypeIdentifiers` (`UTType`), `OSLog` / `os` (`Logger`, `OSAllocatedUnfairLock`), `CoreGraphics` (`CGImage`, `CFData`), `CoreTransferable` (`Transferable`), `Accessibility` (`AXChartDescriptor`, `AccessibilityNotification`), `StoreKit` (`requestReview`), `Charts` (`TepCharts`), `AVKit` (`VideoPlayer`), `PhotosUI` (`PhotosPicker`), `CoreLocation` (`CLLocation`, `CLLocationCoordinate2D`; the manager always reports denied), `CoreMedia` (`CMTime`), `TipKit` (`TipView`, `popoverTip`, `#Rule`), `MapKit` (`Map`, `Marker`, `Annotation`) | Add TepUI's built-in non-Apple drop-in shim products (`UniformTypeIdentifiers`, `OSLog`, `os`, `CoreGraphics`, `CoreTransferable`, `Accessibility`, `StoreKit`, `Charts`, `AVKit`, `PhotosUI`, `CoreLocation`, `CoreMedia`, `TipKit`, `MapKit`) conditioned `.when(platforms: [.android, .windows, .linux])` — no code stripping needed! `TepCore` also polyfills `URL.applicationSupportDirectory` / `cachesDirectory` / `documentsDirectory`, `startAccessingSecurityScopedResource()`, `NSUserActivity`, `UndoManager`, `UIPasteboard.general` / `NSPasteboard.general`, and `autoreleasepool` on non-Apple targets; `TepWebKit` provides cross-platform `WebView`. |
   | `Security` / Keychain | `SecureStorageService` protocol via `@Entry` (Keychain on Apple, Android Keystore, Windows Credential Locker, Linux Secret Service) |
   | `AuthenticationServices` / `LocalAuthentication` | `AuthSessionService` / `BiometricService` protocol via `@Entry` |
   | `CryptoKit` | `swift-crypto` (`import Crypto`) — Apple-maintained, compiles natively on Apple, Android, Linux, and Windows |
   | `SwiftData` | TepUI's `SwiftData` drop-in product; see [SwiftData.md](SwiftData.md) for what it covers |
   | `CoreData` | Repository protocol via `@Entry` (or portable SQLite / GRDB / SQLiteData behind a pure-Swift store layer) |
   | `UIKit` / `AppKit` high-value helpers (`UIImage`/`NSImage`, `UIColor`/`NSColor`, `UIFont`/`NSFont`, `UIBezierPath`/`NSBezierPath`, `UIPasteboard`/`NSPasteboard`, haptics, `UIApplication.open`/`NSWorkspace.open`, `UIAccessibility`) | Built directly into `TepCore` (wired to real `Image`, `Color`, `Font`, `Path`, `InMemoryClipboard`, `TepPlatformHaptics`, and `TepPlatformURLOpener`) **without** breaking `#if canImport(UIKit)` / `#if canImport(AppKit)` guards. Legacy single-platform targets that literally `import UIKit` / `import AppKit` for this subset can also depend on `TepUIKit` / `TepAppKit` with per-target `-module-alias UIKit=TepUIKit` / `-module-alias AppKit=TepAppKit`. For full controllers/windows (`UIViewController`, `NSOpenPanel`, `UIActivityViewController`), replace with SwiftUI `.fileImporter`/`.fileExporter`, `ShareLink`, `@Environment(\.openURL)`/`\.openWindow`, or an `@Environment` service protocol. |
   | `Firebase*` / Analytics / Crash reporting | `TelemetryService` protocol via `@Entry` with no-op default for headless tests & desktop |

   If the code uses names that Xcode generates from catalogs (`Color.searchBox`, `Image(.truck)`,
   `String(localized: .welcomeTitle)`), don't rewrite them: add the `TepResourceSymbols` plugin to the target, as
   [GettingStarted.md](GettingStarted.md#colorsearchbox-imagetruck-and-stringlocalized-welcometitle) shows.

3. **Establish an Android ARM64 compile gate immediately.**
   Before touching Android Gradle or WinUI host glue, get your shared UI SwiftPM target compiling with:

   ```bash
   TEPUI_SWIFTUI_SHIM=1 tepui build --target android --arch arm64 --target-name MyAppUI
   ```

   Running this compile check after each refactor guarantees you don't re-introduce Apple-only imports or `#if canImport(SwiftUI)` mistakes.

4. **Add fast headless Swift Testing tests with `MockBackend`.**
   TepUI's `MockBackend` + `Reconciler` lets agents verify interactive view behavior (button taps, form input, search filtering, navigation pushes, sheets, alerts) in milliseconds on macOS, Linux, or Windows without launching an emulator.

---

## 4. Consolidating an Existing Skip or Jetpack Compose Android App

If you already maintain an Android app built with Skip (or handwritten Jetpack Compose), **migrate incrementally** rather than rewriting everything at once:

1. **Keep the existing Android Gradle shell and app manifest intact.**
2. **Add `TepAndroid` (`tepui-android`) and your native Swift bridge (`libMyAppBridge.so`)** alongside existing Kotlin/Compose screens.
3. **Host shared SwiftUI screens inside existing Compose routes** using `TepComposeHost(sessionFactory = "tepui_app_create_<feature>_session")`.
4. **Move one feature/tab at a time** from transpiled `#if SKIP` views to your unmodified shared SwiftUI target (`MyAppUI`), deleting `#if SKIP` UI branches as each screen switches over.
5. **Fix three common `#if` guard traps inherited from Skip codebases:**
   - Replace `#if !SKIP` around Apple-only imports (`Security`, `SwiftData`, `CryptoKit`, `AuthenticationServices`, `CoreGraphics`, `ImageIO`, `WebKit`, `StoreKit`, `OSLog`, `Network`) with `#if canImport(<Module>)` or `#if os(macOS) || os(iOS)`—under TepUI, `#if !SKIP` is `true` on Android, Windows, and Linux!
   - Replace `#if os(macOS) ... #else import UIKit #endif` with `#elseif canImport(UIKit)` so non-Apple platforms don't fall into the `UIKit` branch.
   - Guard any remaining Skip-transpiled Kotlin escapes (`ComposeView`, `androidx.compose.*`, `android.util.Log`) with `#if SKIP` rather than `#if os(Android)` while migrating incrementally.
6. **Reuse Android platform adapters** (Auth, Keystore, Billing, Intents) by exposing small C/JNI callbacks or service bridges into your `@Environment` service protocols—keeping all UI in SwiftUI and all Android SDK glue in one small adapter layer.
7. **Once screens are consolidated**, the exact same `MyAppUI` target compiles directly for **Windows 10/11 (WinUI 3)** and **Linux (GTK4 + libadwaita)** with minimal additional glue.

---

## 5. Extending UIKit / AppKit Compatibility Without Bloating TepUI

When an existing Apple app relies on UIKit or AppKit types beyond TepUI's built-in high-value shims (`UIImage`/`NSImage`, `UIColor`/`NSColor`, `UIFont`/`NSFont`, `UIBezierPath`/`NSBezierPath`, `UIPasteboard`/`NSPasteboard`, haptics, `UIApplication.open`/`NSWorkspace.open`, `UIAccessibility`), follow this 4-tier decision path:

1. **App-local extensible shim target (for niche helper APIs):** Create a tiny target inside your own app package (e.g., `MyAppUIKitShims` or `MyAppAppKitShims`) that `@_exported import TepUIKit` (or `TepAppKit`) and adds only the extra extensions or helper classes your app calls inside `#if !canImport(UIKit)` / `#if !canImport(AppKit)`. Legacy single-platform targets can alias `-module-alias UIKit=MyAppUIKitShims` locally without polluting `#if canImport(UIKit)` across the rest of your package graph.
2. **1-line declarative SwiftUI replacement (preferred for system pickers/actions):** Replace `NSOpenPanel`/`NSSavePanel`/`UIDocumentPickerViewController` with `.fileImporter`/`.fileExporter`, `UIActivityViewController`/`NSSharingServicePicker` with `ShareLink`, `UIApplication.open`/`NSWorkspace.open` with `@Environment(\.openURL)`, and haptics with `.sensoryFeedback(_:trigger:)`.
3. **`@Entry` service protocol (for non-UI OS frameworks):** Keep `Security`, `CloudKit`, `GameKit`, `CoreBluetooth`, `AVFoundation`, `AppIntents`, and `StoreKit` behind small Swift protocols injected via `@Entry`, with Apple implementations under `#if os(macOS) || os(iOS)` and no-op/platform-native implementations elsewhere.
4. **Custom native widgets (`TepNativeViewRepresentable`):** Keep `UIViewRepresentable`/`NSViewRepresentable` on Apple and pair them with `TepNativeViewRepresentable` for Android `AndroidView`/`@Composable`, WinUI 3 `UIElement`, and GTK4 `GtkWidget` escape hatches.

---

## 6. Related Documentation

- [`docs/AppleFrameworks.md`](AppleFrameworks.md) — What to use in place of each Apple-only framework, with sample code
- [`.agents/skills/tepui-adopt/SKILL.md`](../.agents/skills/tepui-adopt/SKILL.md) — Portable Agent Skill (concise reference for AI coding agents)
- [`docs/GettingStarted.md`](GettingStarted.md) — Prerequisites, `Package.swift` import strategies, and platform launch setup
- [`docs/Packaging.md`](Packaging.md) — Cross-platform packaging recipes (`tepui package`, APK/AAB, DMG, AppImage/DEB/Flatpak, Windows NSIS/ZIP)
- [`docs/PlatformMappings.md`](PlatformMappings.md) — Control, layout, and modifier mapping matrix across Apple, Android, Windows, and Linux
- [`docs/conformance/README.md`](conformance/README.md) — Cross-platform SwiftUI conformance suite (25 live scenarios)
- [`docs/conformance/COMPATIBILITY_MATRIX.md`](conformance/COMPATIBILITY_MATRIX.md) — What works on each platform, from checks that run in CI, with known gaps
