# TepGTK (GTK4 + libadwaita Backend)

`TepGTK` implements `TepCore.DesktopBackend` on Linux using **GTK4** and **libadwaita** via direct Swift C interop ([Sources/CGTK4Adwaita/shim.h](../CGTK4Adwaita/shim.h))—providing GNOME HIG adaptive navigation, unified header bars, native libadwaita containers/controls, Dark-Mode-aware Cairo/PangoCairo vector rendering, and live light/dark/high-contrast theming.

## System Dependencies on Linux

On Ubuntu 24.04 / Debian:
```bash
sudo apt-get update
sudo apt-get install -y pkg-config libgtk-4-dev libadwaita-1-dev
```

On Fedora:
```bash
sudo dnf install -y pkgconfig gtk4-devel libadwaita-devel
```

`CGTK4Adwaita` supports **libadwaita 1.5+** (Ubuntu 24.04) through **libadwaita 1.7+** (Fedora / GNOME 48+): newer widgets such as `AdwToggleGroup` are guarded with `#if ADW_CHECK_VERSION(1, 7, 0)` and fall back cleanly to linked `GtkToggleButton` rows on libadwaita 1.5.

## Headless CI vs. Live Display Behavior

When `GTK4AdwaitaBackend()` initializes on Linux:
- If a Wayland or X11 display (or `xvfb-run`) is available (`gtk_init_check()` succeeds), `isLiveDisplayActive` is `true` and every reconciler operation drives live `GtkWidget` / `AdwToolbarView` / `AdwNavigationSplitView` / `GtkListBox` objects through `CGTK4Adwaita`.
- Without a display server, `GTK4AdwaitaBackend` degrades cleanly to shadow descriptor tracking while still compiling and linking against `libgtk-4` and `libadwaita-1`.

## Native Widget & GNOME HIG Mapping Highlights (Harmony Waves 1 & 2)

- **Unified Chrome:** `WindowGroup` / `Window` → `AdwApplicationWindow` with managed CSD header bars; `NavigationStack` → `AdwToolbarView` + `AdwHeaderBar` (`AdwWindowTitle`) + Back button; descendant `.toolbar` items hoist cleanly into ancestor `NavigationStack` / `NavigationSplitView` header bars.
- **Adaptive Navigation:** `NavigationSplitView` → `AdwNavigationSplitView` (auto-applies `.navigation-sidebar` to unstyled sidebar lists); `TabView` → `.navigation-sidebar` `GtkListBox` with badge pills or top `AdwViewSwitcher` + `AdwViewStack`.
- **Adwaita Typography & Tokens:** Semantic `Font.TextStyle`, `.monospaced`, `.monospacedDigit()`, and `.secondary` map to native libadwaita CSS classes (`.title-1`–`.title-4`, `.heading`, `.body`, `.caption`, `.monospace`, `.numeric`, `.dimmed`) and named theme colors (`@window_fg_color`, `@window_bg_color`, `@accent_color`, `@accent_bg_color`, `@card_bg_color`) via a single batched `sharedCSSProvider`.
- **Native Containers & Controls:**
  - `Form` → `AdwClamp` scrolled box; `Section` → `AdwPreferencesGroup`; `GroupBox` → `.card` `GtkBox`; `List` → `.boxed-list` `GtkListBox`
  - `.inspector` → `AdwOverlaySplitView` (`GTK_PACK_END`); `.swipeActions` → hover-revealed flat `GtkRevealer` actions
  - `Table` → horizontal `GtkSizeGroup`-aligned columns with sorting, keyboard selection, and column-visibility menu
  - `Picker(.segmented)` → `AdwToggleGroup` (or linked `GtkToggleButton` box on libadwaita 1.5); `DatePicker` → `GtkMenuButton` popover with `GtkCalendar` + time spin buttons; `SecureField` → `GtkPasswordEntry` with peek icon; `TextEditor` → framed `GtkScrolledWindow` + `GtkTextView`
  - `.sheet` / `.alert` / `.confirmationDialog` → `AdwDialog` (with managed header bar) / `AdwAlertDialog`
  - `Image(systemName:)` → `GtkImage` via `SemanticSymbol` with an Adwaita icon-theme verification & fallback table
- **Dark-Mode PangoCairo Canvas:** `Canvas` and `TepCharts` render via Cairo + PangoCairo (`tepui_cairo_draw_pango_text`), resolving semantic colors dynamically against `AdwStyleManager` dark mode and supporting dashed strokes and directional arcs.

## Running Tests & Live Conformance Harness

```bash
# Unit & live GTK4 widget tests under Xvfb:
G_DEBUG=fatal-criticals xvfb-run -a swift test

# 25-scenario live conformance harness (screenshots + visual trees):
G_DEBUG=fatal-criticals xvfb-run -a swift run GTK4Harness --scenario all --out /tmp/gtk4-harness

# Interactive GNOME demo:
swift run GTK4Demo
```

See [docs/conformance/README.md](../../docs/conformance/README.md) and [docs/conformance/COMPATIBILITY_MATRIX.md](../../docs/conformance/COMPATIBILITY_MATRIX.md) for the full 25-scenario suite (**100.0% Theoretical & Empirical L4** across all 165 symbols).
