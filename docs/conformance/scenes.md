# Scenes, media, animators & escape hatch (`scenes.*`)

Platform-neutral conformance cases using `TepScenesAndMediaDemoView` (`Examples/TepNativeDemo/TepNativeDemo.swift`).

| Case | SwiftUI source | Expectation | WinUI 3 | GTK4 (Linux) | Android |
| --- | --- | --- | --- | --- | --- |
| `scenes.descriptors-and-media` | `Window`, `Settings`, `DocumentGroup`, `MenuBarExtra`, `SidebarCommands`, `ScenePhase`, `#Preview`, `AsyncImage`, `PhaseAnimator` / `KeyframeAnimator`, `.visualEffect` / `.scrollTransition`, `ImageRenderer`, `Material` (`.ultraThinMaterial`), `Asset Catalog (.xcassets)`, `TepNativeViewRepresentable` | Scene descriptors, `@Environment(\.scenePhase)`, `AsyncImage` phase rendering, `PhaseAnimator` / `KeyframeAnimator`, visual/scroll effects, translucent material card, `ImageRenderer`, asset catalog resolution, and native host escape hatch all mount cleanly. | harness `scenes` (native scenes + effects + host) | harness `scenes` (native scenes + effects + host) | harness `scenes` (`TepComposeConformanceTest`) |
| `scenes.first-frame` | any window | A window appears with its content drawn, never blank first. | every harness scenario | not checked | not checked |
| `scenes.icon` | the program's icon (`ApplicationIcon` in the app's project) | The window shows it before its title, on the taskbar and in Alt+Tab. A program without one shows only its title. | harness `windowtoolbar` (title bar) | not checked | no windows |
| `scenes.window-tabs` | `.windowTabs(tabs, selection:, add:, close:, move:)`, which is TepUI's own and not SwiftUI's | The window's documents are tabs in its title bar (WinUI's `TabView`). What a person does there goes to the app, and the strip shows what the app says: a refused choice goes back. | harness `windowtabs`, `TabOrderTests` | harness `window-tabs` (`AdwTabBar`, below the title bar) | `TepComposeConformanceTest` (Material tabs above the content; they can't be moved) |
| `scenes.single-instance` | `TepWinUIApplication.RunSingleInstance` | Starting the app again brings its window forward instead of opening a second copy. | by hand | not checked | no windows |
| `scenes.on-screen` | a window with a size (`ResizeClient`, `Window(…).defaultSize`) | All of the window is inside its display's work area. | `WindowPlacementTests` | not checked | not checked |
| `scenes.minimum-size` | `TepWinUIWindow.SetMinimumSize` | The window can't be made smaller than its minimum. | harness `windowtoolbar` | not checked | no windows |
| `native.page` | `TepNativeViewRepresentable` with `nativeViewData` and `nativeViewSent`, for a whole page (`TepNativePageDemoView`) | The page fills a full-size frame. New data reaches the same page, which keeps what was typed. What it sends reaches the view as it is now. It is told when the view goes or its window closes. | harness `nativepage` | not checked | data and messages: `TepComposeConformanceTest` |
| `scenes.rename-and-multidate` | `RenameButton`, `PasteButton`, `MultiDatePicker` | Clicking `RenameButton` invokes `.renameAction` live and updates counter; `PasteButton` and `MultiDatePicker` render natively. | harness `scenes` (`Button` + `CalendarDatePicker`) | harness `scenes` (`GtkButton` + `GtkCalendar`) | harness `scenes` (`TepComposeConformanceTest`) |

Entry points: `tepui_demo_create_winui_scenes_session`, `tepui_demo_create_android_scenes_session`.
