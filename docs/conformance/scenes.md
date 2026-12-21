# Scenes, media, animators & escape hatch (`scenes.*`)

Platform-neutral conformance cases using `TepScenesAndMediaDemoView` (`Examples/TepNativeDemo/TepNativeDemo.swift`).

| Case | SwiftUI source | Expectation | WinUI 3 | GTK4 (Linux) | Android |
| --- | --- | --- | --- | --- | --- |
| `scenes.descriptors-and-media` | `Window`, `Settings`, `DocumentGroup`, `MenuBarExtra`, `SidebarCommands`, `ScenePhase`, `#Preview`, `AsyncImage`, `PhaseAnimator` / `KeyframeAnimator`, `.visualEffect` / `.scrollTransition`, `ImageRenderer`, `Material` (`.ultraThinMaterial`), `Asset Catalog (.xcassets)`, `TepNativeViewRepresentable` | Scene descriptors, `@Environment(\.scenePhase)`, `AsyncImage` phase rendering, `PhaseAnimator` / `KeyframeAnimator`, visual/scroll effects, translucent material card, `ImageRenderer`, asset catalog resolution, and native host escape hatch all mount cleanly. | harness `scenes` (native scenes + effects + host) | harness `scenes` (native scenes + effects + host) | harness `scenes` (`TepComposeConformanceTest`) |
| `scenes.rename-and-multidate` | `RenameButton`, `PasteButton`, `MultiDatePicker` | Clicking `RenameButton` invokes `.renameAction` live and updates counter; `PasteButton` and `MultiDatePicker` render natively. | harness `scenes` (`Button` + `CalendarDatePicker`) | harness `scenes` (`GtkButton` + `GtkCalendar`) | harness `scenes` (`TepComposeConformanceTest`) |

Entry points: `tepui_demo_create_winui_scenes_session`, `tepui_demo_create_android_scenes_session`.
