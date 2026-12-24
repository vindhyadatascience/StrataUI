# Scenes, media, animators & escape hatch (`scenes.*`)

Platform-neutral conformance cases using `TepScenesAndMediaDemoView` (`Examples/TepNativeDemo/TepNativeDemo.swift`).

| Case | SwiftUI source | Expectation | WinUI 3 | GTK4 (Linux) | Android |
| --- | --- | --- | --- | --- | --- |
| `scenes.descriptors-and-media` | `Window`, `Settings`, `DocumentGroup`, `MenuBarExtra`, `SidebarCommands`, `ScenePhase`, `#Preview`, `AsyncImage`, `PhaseAnimator` / `KeyframeAnimator`, `.visualEffect` / `.scrollTransition`, `ImageRenderer`, `Material` (`.ultraThinMaterial`), `Asset Catalog (.xcassets)`, `TepNativeViewRepresentable` | Scene descriptors, `@Environment(\.scenePhase)`, `AsyncImage` phase rendering, `PhaseAnimator` / `KeyframeAnimator`, visual/scroll effects, translucent material card, `ImageRenderer`, asset catalog resolution, and native host escape hatch all mount cleanly. | harness `scenes` (native scenes + effects + host) | harness `scenes` (native scenes + effects + host) | harness `scenes` (`TepComposeConformanceTest`) |
| `scenes.first-frame` | any window | A window appears with its content drawn, never blank first. | every harness scenario | not checked | not checked |
| `scenes.icon` | the program's icon (`ApplicationIcon` in the app's project) | The window shows it before its title, on the taskbar and in Alt+Tab. A program without one shows only its title. | harness `windowtoolbar` (title bar) | not checked | no windows |
| `scenes.window-tabs` | `.windowTabs(tabs, selection:, add:, close:, move:)`, which is TepUI's own and not SwiftUI's | The window's documents are tabs in its title bar (WinUI's `TabView`). What a person does there goes to the app, and the strip shows what the app says: a refused choice goes back. | harness `windowtabs`, `TabOrderTests` | harness `window-tabs` (`AdwTabBar`, below the title bar) | `TepComposeConformanceTest` (Material tabs above the content; they can't be moved) |
| `scenes.windows` | `WindowGroup(for:)`, `UtilityWindow`, `openWindow(value:)`, `pushWindow`, `dismissWindow`, `.defaultLaunchBehavior`, `.defaultWindowPlacement` | The app starts with the scene that is `.presented`, or else the first that isn't `.suppressed`. A value has one window. A pushed window hides the one it came from until it closes. The app goes on while it has a window other than tools and settings; one whose first scene is a `Window` ends with it. | harness `windows`, `WinUIWindowsTests` | harness `windows` | phone screen `menus`: other windows cover the main one, and `pushWindow` is `openWindow` |
| `scenes.window-position` | `.defaultPosition(.bottomTrailing)`, and a `WindowPlacement` with a point or `UnitPoint` | A new window's own corner is in that corner of its display without the bars, or its top left corner is at the point. All of it stays on the display. | harness `windows`, `WindowManagementTests` | the desktop decides | no windows |
| `scenes.window-limits` | `.windowDismissBehavior`, `.windowMinimizeBehavior`, `.windowResizeBehavior`, `.windowFullScreenBehavior`, `.windowLevel`, `.windowManagerRole`, `.windowBackgroundDragBehavior` | People can't do what is `.disabled`; the app still can. `.floating` and `.associated` windows, and utility windows, stay in front of the main window. | harness `windows`; not `.windowFullScreenBehavior`, as no window fills the screen, and `.windowBackgroundDragBehavior` is not checked | harness `windows` | no windows |
| `scenes.single-instance` | `TepWinUIApplication.RunSingleInstance` | Starting the app again brings its window forward instead of opening a second copy. | by hand | not checked | no windows |
| `scenes.on-screen` | a window with a size (`ResizeClient`, `Window(…).defaultSize`) | All of the window is inside its display's work area. | `WindowPlacementTests` | not checked | not checked |
| `scenes.minimum-size` | `TepWinUIWindow.SetMinimumSize` | The window can't be made smaller than its minimum. | harness `windowtoolbar` | not checked | no windows |
| `native.page` | `TepNativeViewRepresentable` with `nativeViewData` and `nativeViewSent`, for a whole page (`TepNativePageDemoView`) | The page fills a full-size frame. New data reaches the same page, which keeps what was typed. What it sends reaches the view as it is now. It is told when the view goes or its window closes. | harness `nativepage` | not checked | data and messages: `TepComposeConformanceTest` |
| `scenes.rename-and-multidate` | `RenameButton`, `PasteButton`, `MultiDatePicker` | Clicking `RenameButton` invokes `.renameAction` live and updates counter; `PasteButton` and `MultiDatePicker` render natively. | harness `scenes` (`Button` + `CalendarDatePicker`) | harness `scenes` (`GtkButton` + `GtkCalendar`) | harness `scenes` (`TepComposeConformanceTest`) |

What other platforms have no way to do, or do in their own way:

- **Where a window goes.** Linux gives an app no say in it, so only the size of a `WindowPlacement` counts. A place beside another window (`.leading(_:)` and the like) has no effect on any.
- **In front of other apps' windows, or behind all** (`WindowLevel`): `.floating` is in front of the app's own main window. `.desktop` has no effect.
- **The size a window zooms to** (`.windowIdealSize`, `.windowIdealPlacement`): a zoomed window fills the screen.
- **Which edge stays when content resizes the window** (`.windowResizeAnchor`): the desktop decides.
- **A click that brings a window forward** also acts on what is under it, as with `.allowsWindowActivationEvents(true)`.
- **The bar of a window that fills the screen** stays visible (`.windowToolbarFullScreenVisibility`).
- **No first window at all**: if every scene is `.suppressed`, the app still starts with one, since it runs in that window.
- `DocumentGroupLaunchScene` is for the document browser of iOS, which other systems don't have. A `DocumentGroup` starts with a new document.

Entry points: `tepui_demo_create_winui_scenes_session`, `tepui_demo_create_android_scenes_session`.
