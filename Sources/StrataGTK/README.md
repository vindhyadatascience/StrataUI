# StrataGTK (GTK4 + libadwaita Backend)

`StrataGTK` implements `StrataCore.DesktopBackend` on Linux using **GTK4** and **libadwaita** via direct Swift C interop (`Sources/CGTK4Adwaita`)—providing first-class GNOME HIG adaptive navigation, header bars, dialogs, and native light/dark/high-contrast theming.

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

## Headless CI vs. Live Display Behavior

When `GTK4AdwaitaBackend()` initializes on Linux:
- If a Wayland or X11 display is available (`gtk_init_check()` succeeds), `isLiveDisplayActive` is `true` and every reconciler operation drives live `GtkWidget` / `AdwNavigationSplitView` / `GtkListBox` / `GtkBox` objects through `CGTK4Adwaita`.
- In headless CI containers without a display server, `GTK4AdwaitaBackend` degrades cleanly to shadow descriptor tracking while still compiling and linking against `libgtk-4` and `libadwaita-1`.

## Native Widget Mapping Highlights

- `WindowGroup` → `AdwApplicationWindow`
- `NavigationSplitView` → `AdwNavigationSplitView` (collapses adaptively on narrow widths)
- `NavigationStack` → `AdwNavigationView` + `AdwNavigationPage`
- `.toolbar` → `AdwHeaderBar`
- `.sheet` / `.alert` → `AdwDialog` / `AdwAlertDialog`
- `TabView` → `AdwViewStack` + `AdwViewSwitcher` / `AdwViewSwitcherBar`
- `List` / `Section` → `GtkListBox(.boxed-list)` / `AdwPreferencesGroup`
- `Image(systemName:)` → `GtkImage` using Freedesktop icon theme names via `SemanticSymbol`
