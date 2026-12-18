# RFC-0002: Harmonious Android / Jetpack Compose Architecture (`StrataAndroid`)

- **Status:** Draft / Active Architecture
- **Companion to:** [RFC-0001: StrataUI Architecture](RFC-0001-Architecture.md)

## 1. The Problem with Current Swift-on-Android UI Bridges

Skip pioneered bringing Swift and SwiftUI to Android, and proved that native Jetpack Compose rendering beats canvas/WebView wrappers. However, building a large, adaptive multi-platform app with Skip today exposes two structural friction points—especially when desktop platforms (macOS, Windows, Linux) join the codebase:

1. **Skip Lite (Swift → Kotlin Transpilation) Divergence:**
   - Transpiling Swift into Kotlin constrains Swift language features (macros, parameter packs, strict Swift 6 concurrency/actors, Foundation edge cases) and introduces hundreds of `#if SKIP` / `#if !SKIP` forks across UI and service layers.
   - `SkipUI` marks hundreds of desktop-relevant SwiftUI APIs (`Scene.commands`, `keyboardShortcut`, `WindowGroup(id:)`, `Settings`, `Table.contextMenu`) `@available(*, unavailable)`, making a single adaptive mobile+desktop UI hard to share cleanly.
2. **Skip Fuse (`SkipFuseUI` → Kotlin `SkipUI`) Duplication:**
   - Even in Skip Fuse (where Swift compiles natively via the official Swift SDK for Android), `SkipFuseUI` still bridges every SwiftUI view individually across JNI into a ~67,000-line Kotlin reimplementation of SwiftUI (`SkipUI`).
   - That means Android maintains an entirely separate SwiftUI semantic engine from desktop (`StrataCore`), causing subtle behavioral drift in `@State`, `@Environment`, `@Observable`, layout negotiation, and adaptive containers (`AdaptiveShell`, `AdaptiveTable`, `AdaptiveActionBar`).

---

## 2. The StrataUI Unification: One Reconciler for Android, Windows, and Linux

`StrataCore` already solves SwiftUI state (`@State`, `@Binding`, `@Environment`, `@Observable`), structural identity, `ForEach` diffing, adaptive containers (`StrataAdaptive`), and layout negotiation in **100% pure, platform-agnostic Swift 6**.

With the official **Swift SDK for Android**, Android does **not** need a Swift-to-Kotlin transpiler or a 67k-line Kotlin SwiftUI clone. Instead, Android plugs into the **exact same `StrataBackend` protocol** as WinUI 3 (`StrataWinUI`) and GTK4+libadwaita (`StrataGTK`):

```
                    ┌──────────────────────────────────────────┐
                    │       Your Shared SwiftUI 6.4 App        │
                    │     (import StrataUI / StrataAdaptive)   │
                    └────────────────────┬─────────────────────┘
                                         │
          ┌──────────────────────────────┼──────────────────────────────┐
          ▼                              ▼                              ▼
  ┌───────────────┐            ┌───────────────────┐          ┌───────────────────┐
  │ Apple Targets │            │   StrataCore +    │          │  Optional Skip    │
  │ Real SwiftUI  │            │  StrataAdaptive   │          │   Interop Seam    │
  │ (0 overhead)  │            │ (100% Native Swift│          │ (Incremental      │
  └───────────────┘            │  Reconciler)      │          │  Migration)       │
                               └─────────┬─────────┘          └───────────────────┘
                                         │ Minimal StrataBackend mutation diffs
                      ┌──────────────────┼──────────────────┐
                      ▼                  ▼                  ▼
             ┌────────────────┐ ┌────────────────┐ ┌────────────────┐
             │ StrataAndroid  │ │  StrataWinUI   │ │   StrataGTK    │
             │ JNI → Compose  │ │ WinUI 3 / WinRT│ │ GTK4+libadwaita│
             │ (Material 3)   │ │ (Fluent)       │ │ (GNOME HIG)    │
             └────────────────┘ └────────────────┘ └────────────────┘
```

### Why `StrataCore` + Jetpack Compose Is Uniquely Clean

Unlike WinUI 3 and GTK4 (which require imperative widget patching), **Jetpack Compose is already reactive**:
1. On the Swift side (`StrataAndroid`), `ComposeBackend` batches `createWidget`, `updateWidget`, `setChildren`, and `destroyWidget` calls into a compact mutation batch (`[ComposeMutation]`).
2. At the end of each reconciler pass (`flush`), a single batched JNI / C-ABI call delivers only the changed widget descriptors to Kotlin—**avoiding chatty per-property JNI round trips**.
3. On the Kotlin side (`StrataComposeHost.kt`), a `SnapshotStateMap<Long, StrataWidgetState>` holds the live widget records. Applying the mutation batch updates only the changed entries, and **Jetpack Compose automatically recomposes only the affected Composables**.
4. User interactions (button clicks, switch toggles, text changes, picker selections) call a lightweight `@JvmStatic external fun` back into Swift on the main thread (`Handler(Looper.getMainLooper())`), updating `@State` / `@Observable` and triggering the next minimal diff.

---

## 3. Adaptive Material 3 Control Mappings (`StrataAndroid`)

| StrataCore / StrataAdaptive | Android Phone (Compact) | Android Tablet / Foldable (Expanded) |
| :--- | :--- | :--- |
| `AdaptiveShell` / `NavigationSplitView` | `Scaffold` + Material 3 `NavigationBar` | `Row` + Material 3 `NavigationRail` / `PermanentNavigationDrawer` |
| `NavigationStack` | `TopAppBar` + back navigation + `AnimatedContent` | `TopAppBar` + split detail pane |
| `AdaptiveTable` | `LazyColumn` of Material 3 `ElevatedCard` summaries | `LazyColumn` multi-column sortable table with sticky header |
| `AdaptiveActionBar` | `TopAppBar` actions / overflow `DropdownMenu` | `TopAppBar` actions + hardware keyboard shortcut support |
| `.sheet` | `ModalBottomSheet` | Centered `Dialog` / `ModalBottomSheet` |
| `.alert` | Material 3 `AlertDialog` | Material 3 `AlertDialog` |
| `Text` / `Button` / `Toggle` / `TextField` | `Text` / `Button` / `Switch` / `OutlinedTextField` | Same (with Material You dynamic color & TalkBack semantics) |
| `Image(systemName:)` | `Icon(Icons.Rounded.*)` via `SemanticSymbol.materialIconName` | Same |

---

## 4. Harmonious Interoperability with Skip

`StrataAndroid` is designed to **leverage Skip's strengths and ease migration**, not force a big-bang rewrite:

1. **Tooling Reuse:** Projects can reuse Skip's Android Swift SDK management / Gradle packaging conventions (or standard `swift-android-sdk` + Gradle NDK/JNI packaging) to bundle `libStrataApp.so` inside an APK/AAB.
2. **Composable Embedding:** `StrataComposeHost(rootHandle)` is a standard `@Composable` function—meaning an existing Skip or Kotlin/Compose app can embed a StrataUI screen inside any existing `Activity` or `NavHost` screen-by-screen!
3. **Zero `#if SKIP` in Feature Views:** Because `StrataCore` and `StrataAdaptive` run as compiled native Swift 6.4 on Android (just like on Windows and Linux), shared screens compile with **no transpiler caveats**, using `@Environment(\.platformCapabilities)` (`.phone` / `.tablet`) instead of `#if SKIP`.
4. **Native Escape Hatch:** Platform-specific Android views (Google Sign-In, Play Billing, CameraX, custom `AndroidView`) plug into a leaf `PlatformViewRepresentable` slot without leaking Android imports into shared UI code.
