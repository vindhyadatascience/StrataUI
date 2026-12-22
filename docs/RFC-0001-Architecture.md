# RFC-0001: TepUI Architecture

- **Status:** Draft / Active Foundation (v0.1)
- **License:** Apache-2.0
- **Minimum Toolchain:** Swift 6.2+ (CI verified on Swift 6.4)

## 1. Motivation & Design Goals

Modern multi-platform applications increasingly span **five** user-facing platforms: **iOS/iPadOS, macOS, Android, Windows, and Linux**. Today, Swift teams face an architectural split:

- On **Apple platforms**, SwiftUI is the native declarative framework.
- On **Android**, [Skip](https://skip.tools) (`SkipFuseUI` / `SkipUI`) compiles Swift natively and maps SwiftUI onto **Jetpack Compose**.
- On **Windows and Linux**, teams must either drop native feel (Compose Multiplatform Desktop / Electron / WebViews), abandon Apple SwiftUI compatibility (`SwiftCrossUI`), or rewrite and maintain separate native C#/C++ UI codebases per OS.

**TepUI** closes this gap with five explicit design goals:

1. **Zero Abstraction Tax on Apple:** On iOS, iPadOS, and macOS, `import TepUI` re-exports Apple's `SwiftUI` directly. No wrapper views, no runtime overhead.
2. **First-Class Skip Compatibility:** API signatures, property wrappers, and modifiers align with Apple SwiftUI and `SkipFuseUI`, so shared views work across Apple, Android (via Skip), Windows, and Linux.
3. **Genuinely Native Desktop Toolkits:**
   - **Windows 10/11:** Native **WinUI 3** (Windows App SDK) in pure Swift via curated `swift-winrt` projections—delivering authentic Fluent Design, Mica/Acrylic materials, native accessibility (UI Automation), and unpackaged self-contained or MSIX deployment.
   - **Linux:** Native **GTK4 + libadwaita** via direct Swift C interop—delivering authentic GNOME HIG adaptive navigation, native header bars, dialogs, theming, and AT-SPI accessibility.
4. **Adaptive Mobile ↔ Desktop Semantics:** Treat SwiftUI's semantic containers (`NavigationSplitView`, `NavigationStack`, `TabView`, `.sheet`, `.toolbar`, `CommandGroup`, `WindowGroup`, `Table`, `.keyboardShortcut`) as **semantic intent** mapped onto each OS's idiomatic desktop counterparts rather than pixel-identical cloning.
5. **Single Reconciler, Thin Backends:** Solve declarative-to-imperative reconciliation, observation tracking, structural identity, and layout negotiation **once** in platform-independent Swift (`TepCore`), keeping `TepWinUI` and `TepGTK` thin, testable, and maintainable.

---

## 2. Why Desktop Requires a Reconciler (Skip on Android vs. Desktop)

Skip's Android UI layer (`SkipUI`) benefits from a major structural tailwind: **Jetpack Compose is already declarative and reactive**. `SkipUI` emits `@Composable` functions and bridges `@Observable` reads into Compose's snapshot state system.

**WinUI 3 and GTK4 are retained-mode, imperative widget trees.** Destroying and recreating live `UIElement` or `GtkWidget` subtrees on every state mutation loses keyboard focus, scroll offsets, text cursor selection, and native animations.

Therefore, `TepCore` implements a clean **Declarative-to-Imperative Reconciler**:

```
SwiftUI View Value Tree (ephemeral structs)
            │
            ▼
  ┌──────────────────────────────────────────────────────┐
  │                 TepCore                      │
  │  1. Structural Identity (Path + Explicit .id)        │
  │  2. State & Environment Storage (@State, @Environment)│
  │  3. Observation Tracking (@Observable)               │
  │  4. View Graph Diffing (Mount / Patch / Unmount)     │
  │  5. 3-Step Propose-and-Report Layout Solver          │
  └─────────────────────────┬────────────────────────────┘
                            │ Minimal imperative mutations
                            ▼
                 DesktopBackend Protocol
              ┌─────────────┴─────────────┐
              ▼                           ▼
      TepWinUI (WinUI 3)        TepGTK (GTK4+Adw)
```

### Core Reconciler Invariants

1. **Main-Actor Isolation:** All `View`, `Reconciler`, `ViewNode`, and `DesktopBackend` APIs are `@MainActor`-isolated, aligning with Swift 6 SwiftUI, WinUI's `DispatcherQueue`, and GTK4's main loop (`GLib.MainContext`).
2. **Structural Identity:** Every node in the live `ViewNode` tree carries a stable `ViewIdentity` path (parent path + child slot + type discriminator + optional explicit `.id(...)` / `ForEach` element ID).
   - Same identity + same concrete view type → **update in place** (preserves `@State`, widget handle, focus, scroll position).
   - Changed identity or changed view type (e.g. `if/else` branch flip) → **unmount old subtree** (releases native widget + state) and **mount new subtree**.
3. **Minimal Imperative Patching:** Primitive leaf and container descriptors (`WidgetDescriptor`) are `Equatable`. During reconciliation, the reconciler compares the previous and next descriptor and invokes `backend.updateWidget(handle, descriptor:)` **only when properties actually changed**.
4. **Fine-Grained Invalidation:**
   - `@State` mutations mark only the owning `ViewNode` dirty.
   - `@Observable` reads during `body` evaluation are captured inside `Observation.withObservationTracking`, subscribing only the reading `ViewNode` to re-render when tracked properties change.
   - Dirty nodes are coalesced and flushed in top-down tree order via the backend's frame/main-loop scheduler (`scheduleFlush`).
5. **Avoid Heavy Existential Dispatch on Hot Paths (Windows Safety):**
   - Prefer generic concrete types (`TupleView`, `ConditionalView`, `ModifiedContent`, `ForEach`) over `AnyView` type erasure. Beyond matching Apple SwiftUI's structural identity rules, this avoids known Swift-on-Windows existential witness-table pitfalls and improves performance.

---

## 3. State, Environment, and Reactivity

Informed by real-world Swift 6 + Skip applications (where modern `@State`, `@Binding`, `@AppStorage`, `@Environment`, `@FocusState`, `@Observable`, and `@Bindable` account for virtually 100% of state management):

| Property Wrapper | Reconciler Mechanism |
| :--- | :--- |
| `@State` | Stored in `ViewNode.stateSlots` keyed by property order, preserved across updates with identical `ViewIdentity`. Setting `wrappedValue` triggers node invalidation. |
| `@Binding` | Lightweight `(get, set)` value wrapper; reads/writes flow through to the owning `@State` or `@Observable` model without duplicating storage. |
| `@Environment` | Inherited `EnvironmentValues` copy-on-write dictionary propagated top-down during mount/update; supports built-in keys (`colorScheme`, `dismiss`, `isEnabled`, `font`, `horizontalSizeClass`, `openURL`) and custom `EnvironmentKey`s. |
| `@Observable` / `@Bindable` | Uses standard Swift `Observation.withObservationTracking` around each composite `ViewNode`'s `body` evaluation. On `onChange`, schedules an `@MainActor` dirty mark on that exact node. |
| `@AppStorage` | Backed by a pluggable `PreferencesStore`. The default, `UserDefaultsPreferencesStore`, persists through Foundation `UserDefaults` as SwiftUI does (a plist in `%LOCALAPPDATA%` on Windows, `~/.config` on Linux, the app's own files on Android); `.environment(\.preferencesStore, ...)` substitutes another, e.g. `InMemoryPreferencesStore` in tests. |
| `@FocusState` | Bridged to `Control.Focus(...)` (WinUI 3) and `gtk_widget_grab_focus(...)` (GTK4). |

---

## 4. Layout Engine Architecture

SwiftUI's layout algorithm is a **3-step negotiation**:
1. Parent proposes a `ProposedViewSize(width: Double?, height: Double?)` to each child (`nil` = ideal size, `0` = minimum, `.infinity` = maximum).
2. Child measures itself and returns a concrete `LayoutSize(width: Double, height: Double)`.
3. Parent places the child at an origin `(x, y)` inside its coordinate space.

Both target toolkits fit this model surprisingly well:
- **WinUI 3:** Custom `Panel` subclasses override `MeasureOverride(availableSize)` and `ArrangeOverride(finalSize)`.
- **GTK4:** Custom `GtkLayoutManager` subclasses implement `measure(orientation, for_size)` and `allocate(width, height, baseline)`.

`TepCore` implements the pure-Swift SwiftUI layout math (`StackLayoutEngine`: `VStack`, `HStack`, `ZStack`, `Spacer` flexibility, `.padding`, `.frame(width:height:minWidth:idealWidth:maxWidth:...)`, alignment guides). Backends can:
- Use native containers (`StackPanel`, `GtkBox`, `AdwNavigationSplitView`) for standard adaptive containers and chrome, **and**
- Delegate custom SwiftUI layout constraints (flexibility ordering, `Spacer`, `.frame(maxWidth: .infinity)`, `GeometryReader`, `ViewThatFits`) directly to `TepCore`'s solver via a thin native custom-layout hook.

---

## 5. Desktop Backends

### 5.1 Windows: `TepWinUI` (WinUI 3 via Curated `swift-winrt` Projections)

- **Pure Swift, No .NET Runtime:** Uses [`thebrowsercompany/swift-winrt`](https://github.com/thebrowsercompany/swift-winrt) to generate **curated, Swift 6-compatible WinRT projections** strictly for the Windows App SDK namespaces TepUI needs (`Microsoft.UI.Xaml.*`, `Microsoft.UI.Dispatching`, `Microsoft.UI.Windowing`, `Windows.Foundation.*`).
- **Why Curated Projections (Not Full `swift-winui`):** The Browser Company's archived `swift-winui` repo recommends generating custom projections via `swift-winrt`. Scoping projections to the ~40–60 WinUI types we actually wrap keeps Swift-on-Windows compilation fast and allows tracking modern Windows App SDK releases (e.g. 1.6+ / 2.x).
- **Styling & XAML Pragmatism:** Controls are instantiated imperatively in Swift, while `XamlReader.Load` is used selectively for WinUI features that require XAML markup (e.g. `DataTemplate`s, `ThemeResource` brushes, `MicaBackdrop` / `DesktopAcrylicBackdrop`).
- **Deployment:** Supports both **unpackaged self-contained** (`WindowsPackageType=None`, `WindowsAppSDKSelfContained=true`—unzip and run with zero signing friction during development) and **MSIX** packaging for distribution.
- **Main Threading:** `scheduleFlush` dispatches onto `Microsoft.UI.Dispatching.DispatcherQueue`.

### 5.2 Linux: `TepGTK` (GTK4 + libadwaita via Direct C Interop)

- **Zero Bridge Overhead:** Swift calls `libgtk-4` and `libadwaita-1` directly via SwiftPM `systemLibrary` pkg-config targets (`CGTK4`, `CAdwaita`).
- **True GNOME HIG Adaptive UI:** Built on `AdwApplication` and `AdwApplicationWindow`:
  - `NavigationSplitView` → `AdwNavigationSplitView` (automatically collapses to a mobile/narrow-window navigation stack at narrow widths—matching Apple's adaptive behavior!)
  - `NavigationStack` → `AdwNavigationView` + `AdwNavigationPage`
  - `.toolbar` → `AdwHeaderBar`
  - `.sheet` / `.alert` → `AdwDialog` / `AdwAlertDialog`
  - `TabView` → `AdwViewStack` + `AdwViewSwitcher` / `AdwViewSwitcherBar`
- **Styling:** Dynamic per-widget CSS classes injected via `GtkCssProvider` for `.foregroundStyle`, `.background`, `.font`, `.cornerRadius`, `.opacity`, while preserving the user's native Adwaita light/dark/high-contrast theme by default.
- **Main Threading:** `scheduleFlush` dispatches onto `g_idle_add_full` / `GLib.MainContext`.

---

## 6. Module & Import Strategy

To make shared application code compile cleanly across all five platforms:

```swift
import TepUI
```

- `#if canImport(SwiftUI) && !TEPUI_FORCE_DESKTOP` → `@_exported import SwiftUI` (iOS, iPadOS, macOS: real Apple SwiftUI).
- `#elseif os(Android) && canImport(SkipFuseUI)` → `@_exported import SkipFuseUI` (Android: Skip Compose).
- `#else` → `@_exported import TepCore` + platform default backend (`TepWinUI` on Windows, `TepGTK` on Linux).

Additionally, `TepCore` can always be imported directly on macOS for fast headless unit testing via `MockBackend`.

*(Future compiler ergonomics: Swift module aliasing (`-module-alias SwiftUI=TepUI`) will let unmodified `import SwiftUI` files compile directly on Windows and Linux without even changing import lines.)*

---

## 7. Phased Roadmap

### Phase 0 — Architecture & Core Engine (This Milestone)
- [x] RFC-0001 & Platform Mapping Matrix
- [x] SwiftPM multi-platform package scaffold (`TepUI`, `TepCore`, `TepWinUI`, `TepGTK`)
- [x] Declarative-to-imperative reconciler with structural identity and minimal patching
- [x] `@State`, `@Binding`, `@Environment`, and `@Observable` tracking
- [x] SwiftUI 3-step layout solver (`VStack`, `HStack`, `ZStack`, `Spacer`, `Padding`, `Frame`)
- [x] Semantic desktop descriptors (`NavigationSplitView`, `NavigationStack`, `TabView`, `Sheet`, `Alert`, `WindowGroup`, `CommandGroup`, `KeyboardShortcut`, semantic SF Symbol mapping)
- [x] Headless `MockBackend` + comprehensive unit tests + macOS/Linux/Windows CI workflow

### Phase 1 — Live GTK4 + libadwaita Backend (`TepGTK`)
- [ ] `CGTK4` / `CAdwaita` `systemLibrary` pkg-config targets on Linux
- [ ] Live widget mounting & patching for Phase 0 controls + `AdwNavigationSplitView` / `AdwHeaderBar` / `AdwDialog`
- [ ] CSS styling provider & `GtkLayoutManager` hook into `StackLayoutEngine`
- [ ] End-to-end sample apps (`CounterDemo`, `AdaptiveSplitDemo`) running natively on Linux

### Phase 2 — Live WinUI 3 Backend (`TepWinUI`)
- [x] Reproducible `swift-winrt` projection generator script targeting Windows App SDK (dry run in CI)
- [x] Live widget mounting & patching for Phase 0 controls + `NavigationView` / `ContentDialog` / `Flyout`, through the `TepWinUI.Host` C-ABI bridge (toolbars render as a command row rather than a `CommandBar`)
- [ ] `MenuBar` for `.commands` / `CommandGroup` (`strata-637.23`)
- [x] Custom WinUI panels with SwiftUI stack semantics in `MeasureOverride`/`ArrangeOverride` (`TepStackLayoutPanel`, `TepLazyGridPanel`)
- [x] Unpackaged self-contained Windows build + sample apps running natively on Windows 11, checked by the live-window harness (status: [Sources/TepWinUI/README.md](../Sources/TepWinUI/README.md#status-december-2026))

### Phase 3 — Production Desktop Surface & Packaging
- [ ] Virtualized `List` (WinUI builds long lists as they scroll; GTK and Android build every row) and multi-column sortable `Table` (`ItemsRepeater` / `GtkListView` / `GtkColumnView`)
- [ ] `Canvas` / bitmap image rendering (high-DPI aware)
- [ ] Native file open/save dialogs (`.fileImporter`, `.fileExporter`), clipboard, drag-and-drop, `@AppStorage`, `@FocusState`
- [ ] `SwiftBundler` / MSIX / Flatpak packaging recipes and `-module-alias SwiftUI=TepUI` guide
