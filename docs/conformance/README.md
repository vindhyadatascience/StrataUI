# Conformance cases

Platform-neutral evaluation cases for TepUI backends. Each case names a SwiftUI behavior and
states what SwiftUI renders; every backend is scored against that same expectation. Each area
has a demo view in [Examples/TepNativeDemo/TepNativeDemo.swift](../../Examples/TepNativeDemo/TepNativeDemo.swift)
with a `tepui_demo_create_winui_<name>_session` and `tepui_demo_create_android_<name>_session`
entry point, so the same view runs on every target.

## Areas

| Area | Cases | Demo view | WinUI 3 & GTK4 harness scenario |
| --- | --- | --- | --- |
| [Stack layout](layout.md) | `layout.*` (Spacer, flexible views, compression) | `TepSpacerDemoView` (`TepLayoutDemoView` for `layout`) | `spacer`, `layout` |
| [Grids & tables](grids.md) | `grid.*`, `table.*` (Grid, lazy grids, Table) | `TepGridDemoView`, `TepTableDemoView` | `grid`, `table` |
| [Presentations](presentations.md) | `present.*` (`.sheet`, `.alert`, `.confirmationDialog`, `.popover`) | `TepPresentationDemoView` | `presentation` |
| [Search](search.md) | `search.*` (`.searchable`) | `TepSearchDemoView` | `search` |
| [Split view](split-view.md) | `split.*` (`NavigationSplitView`, list selection) | `TepSplitViewDemoView` | `split` |
| [Navigation](navigation.md) | `nav.*`, `tabs.adaptive` | `TepNavigationDemoView`, `TepShowcaseView` | `navigation`, `showcase` |
| [Toolbars](toolbar.md) | `toolbar.*` (`ToolbarItemPlacement`) | `TepToolbarDemoView` | `toolbar` |
| [Theme](theme.md) | `theme.*` (semantic colors in light/dark) | `TepThemeDemoView` | `theme` |
| [Content unavailable](content-unavailable.md) | `unavailable.*` | `TepContentUnavailableDemoView` | `unavailable` |
| [Backgrounds & corners](decorations.md) | `decor.*` | `TepDecorationDemoView` | `decor` |
| [SF Symbols](symbols.md) | `symbols.*` | `TepSymbolGalleryDemoView` | `symbols` |
| [Accessibility](accessibility.md) | `a11y.*` (`.accessibilityValue`, `.accessibilityHidden`) | `TepAccessibilityDemoView` | `a11y` |
| [Menu commands](commands.md) | `commands.*` (`.commands`, `CommandMenu`, `CommandGroup`) | `TepCommandsDemoApp` | `commands` |
| [Styles, tint, badges, images](styles.md) | `styles.*` (`.pickerStyle`, `.textFieldStyle`, `.listStyle`, `.tint`, `.badge`, `Image` modes) | `TepStylesDemoView` | `styles` |
| [Animation, transitions, drag and drop](animation.md) | `motion.*` (`withAnimation`, `.animation(_:value:)`, `.transition`, `.draggable`, `.dropDestination`) | `TepMotionDemoView` | `motion` |
| [Controls & structural containers](controls.md) | `controls.*` (`Slider`, `Stepper`, `ProgressView` styles, `Gauge`, `DatePicker`, `ColorPicker`, `TextEditor`, `Link`, `GroupBox`, `DisclosureGroup`, `.disabled`, `.help`, `LazyVStack`) | `TepControlsDemoView` | `controls` |
| [Vector drawing, effects & layout](drawing.md) | `drawing.*` (`Canvas`, `RadialGradient`, `AngularGradient`, `MeshGradient`, `.glassEffect`, `.blur`, transforms, `.layoutPriority`, `.aspectRatio`, `.fixedSize`, `GeometryReader`, `ViewThatFits`, `.containerRelativeFrame`) | `TepDrawingDemoView` | `drawing` |
| [Gestures, observation & lifecycle](gestures.md) | `gestures.*` (`@Observable`, `@AppStorage`, `@FocusState`, `@Namespace`, `.matchedGeometryEffect`, `.onAppear`, `.onChange`, `.task`, `.onTapGesture`, `DragGesture`, `MagnificationGesture`, `.onHover`, `TimelineView`) | `TepGesturesDemoView` | `gestures` |
| [State, data flow & input](stateflow.md) | `stateflow.*` (`@StateObject`, `@ObservedObject`, `@EnvironmentObject`, `@SceneStorage`, `@FocusedValue`, `@FocusedBinding`, `PreferenceKey`, `.onDisappear`, `.onReceive`, `.onSubmit`, `.onLongPressGesture`, `.onKeyPress`, `openURL`, `layoutDirection`, `ViewModifier`, `.toggleStyle`) | `TepStateFlowDemoView` | `stateflow` |
| [Containers, splits & presentations](containers.md) | `containers.*` (`NavigationView`, `Tab` / `TabSection`, `.inspector`, `.refreshable`, `.swipeActions`, `ScrollViewReader`, `OutlineGroup`, `HSplitView` / `VSplitView`, `EditButton` / `.onDelete` / `.onMove`, `LazyHStack`, `Layout`, `AnyLayout`, `CGAffineTransform`, `.ignoresSafeArea`, `.fullScreenCover`, `.fileImporter` / `.fileExporter`, `ShareLink`) | `TepContainersDemoView` | `containers` |
| [Scenes, media & animators](scenes.md) | `scenes.*` (`Window`, `Settings`, `DocumentGroup`, `MenuBarExtra`, `SidebarCommands`, `ScenePhase`, `#Preview`, `MultiDatePicker`, `PasteButton`, `RenameButton`, `AsyncImage`, `PhaseAnimator` / `KeyframeAnimator`, `.visualEffect` / `.scrollTransition`, `ImageRenderer`, `Material`, `Asset Catalog`, `TepNativeViewRepresentable`) | `TepScenesAndMediaDemoView` | `scenes` |

The Showcase (`showcase`) and the counter demo (`demo`) are broader smoke scenarios.

## Cross-Platform Compatibility Matrix (Theoretical × Empirical)

See [COMPATIBILITY_MATRIX.md](COMPATIBILITY_MATRIX.md) for the automatically generated **Theoretical × Empirical** compatibility scorecard across Apple SwiftUI, Linux GTK4, Windows WinUI 3, and Android Jetpack Compose M3. It pairs objective **L0–L4** introspection of all canonical SwiftUI APIs (`Tools/compatibility/swiftui-surface.json`) against empirical call-site frequencies, ecosystem import boundaries, and live `swiftc -typecheck` results across 15 real-world Apple `samplecode.md` and community apps (`Tools/compatibility/corpus-manifest.json`).

Re-generate locally with:

```bash
# Theoretical surface introspection (offline, <1s):
python3 Tools/compatibility/audit-compatibility.py

# Full Theoretical + Empirical corpus audit (with live swiftc typecheck):
swift build --product SwiftUI --product Combine
python3 Tools/compatibility/audit-compatibility.py --empirical --fetch \
  --scratch-path .build --swiftc $(which swiftc)
```

## Running the Linux GTK4 harness

`GTK4Harness` opens every shared demo view inside a real `AdwWindow` under Xvfb, pumps `GMainLoop`
until layout allocation completes, checks real pixel bounds (`gtk_widget_compute_bounds`), drives
native GObject interactions, and writes Cairo PNG screenshots (`<scenario>.png`) and native widget
tree dumps (`<scenario>.tree.txt`). CI runs all 25 scenarios with `G_DEBUG=fatal-criticals`.

```bash
G_DEBUG=fatal-criticals xvfb-run -a swift run GTK4Harness --scenario all --out /tmp/gtk4-harness
```

## Running the WinUI 3 harness

`TepWinUI.Harness` opens one scenario in a real WinUI 3 window, checks the native element
tree (positions, sizes, brushes, glyphs) and drives it through UI Automation, then writes a
screenshot and a visual-tree dump. CI runs every scenario on each push.

```powershell
swift build
dotnet build Sources/TepWinUI/WinUIHost/TepWinUI.Harness/TepWinUI.Harness.csproj -p:Platform=x64
$env:PATH = "$(swift build --show-bin-path);$env:PATH"   # TepApp.dll
$exe = Get-ChildItem Sources/TepWinUI/WinUIHost/TepWinUI.Harness/bin -Recurse -Filter TepWinUI.Harness.exe | Select-Object -First 1
& $exe.FullName --scenario toolbar --out harness-out    # add --interactive to keep the window open
```

The exit code is non-zero when a check fails; `harness-out/<scenario>.log` lists each failure by
case name.

## Android

`TepComposeConformanceTest` (`Sources/TepAndroid/Android/src/test/kotlin/dev/tepui/android/TepComposeConformanceTest.kt`)
runs `TepComposeHost` headlessly under Robolectric + Jetpack Compose UI Test across phone
(`w360dp-h800dp`), tablet (`w860dp-h800dp`), and Android Desktop (`w1280dp-h800dp`, `w1400dp-h900dp`)
viewports in CI on every push:

```bash
gradle -p Sources/TepAndroid/Android testDebugUnitTest --stacktrace
```

It measures real rendered layout bounds, verifies `>= 48dp` minimum touch targets, adaptive
navigation (`NavigationBar` / `NavigationRail` / `PermanentNavigationDrawer` / 3-column
`NavigationSplitView`), wide-screen bounded presentations, live `sizeClass` sync, hardware keyboard
shortcuts with text-input focus guard, immediate `Esc` popup dismissal, `Table` keyboard navigation
(`table.keyboard`), and live theme switching. On-device verification supplements this on physical
Android hardware via `Examples/AndroidDemo` (`adb shell am start ... --es session <factory>`).
