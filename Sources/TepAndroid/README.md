# TepAndroid (Native Swift + Jetpack Compose Material 3 Backend)

`TepAndroid` implements `TepCore.TepBackend` on Android (API 28+) by compiling your Swift 6.4 app natively via the official **Swift SDK for Android** and streaming batched widget diffs across a single-hop C-ABI / JNI bridge to a lightweight reactive Kotlin **Jetpack Compose Material 3** host.

## Architecture & Material 3 Highlights

- **Zero Transpiler:** Full Swift 6.4 (`@Observable`, parameter packs, macros, structured concurrency, `TepAdaptive`, unmodified `import SwiftUI` + non-Apple ecosystem shims) compiles natively to `arm64-v8a` and `x86_64` via the Swift SDK for Android.
- **Single-Hop JNI Cycle:** Every Compose interaction calls `nativeDispatchEvent(sessionId, eventJson)` once; Swift mutates `@State`/`@Observable`, reconciles the minimal diff, and returns the resulting JSON mutation batch in the same call. Async Swift `.task` / `Task { @MainActor }` continuations wake Android's Main `Looper` automatically via `startAsyncWakeups()`.
- **Fine-Grained Compose Recomposition:** `TepStore` stores widget nodes in a Compose `SnapshotStateMap<Long, TepWidgetNode>`, so mutating one widget recomposes only that widget.
- **Material 3 Harmony (Waves 3 & 4):**
  - Full M3 `Typography` scale (`displayLarge` through `labelSmall`), `tnum` monospaced digits, dynamic Light/Dark `ColorScheme` sync, and edge-to-edge system bar insets.
  - Hoisted `TopAppBar` and `BottomAppBar` (no stacked duplicate headers), M3 `AlertDialog` and `ModalBottomSheet` (bounded on wide viewports), and desktop Tier-1 tonal panes.
  - Adaptive navigation across Phone, Tablet, Landscape, and Android Desktop: `TabView` morphs automatically between `NavigationBar` (`< 600dp`), `NavigationRail` (`600–839dp` or landscape), and `PermanentNavigationDrawer` (`>= 840dp`); `NavigationSplitView` renders 2-column and 3-column layouts on wide viewports and collapses cleanly on compact phones.
  - Live `BoxWithConstraints` viewport sync (`tepui_android_set_viewport_size`) driving `GeometryReader`, `.containerRelativeFrame`, and `ViewThatFits` on rotation and split-screen resize.
  - Full `Canvas` / `TepCharts` vector renderer (`roundedRect`, `ellipse`, `quadCurve`, `curve`, `arc`, linear/radial/angular/mesh gradients, `drawText`, `.clipToBounds()`), `SwipeToDismissBox`, `DatePickerDialog` + `TimePicker`, `ColorPicker`, `SingleChoiceSegmentedButtonRow`, and `>= 48dp` TalkBack-accessible controls.
- **Incremental Skip / Compose Embedding:** `TepComposeHost(store, bridge)` is a standard `@Composable` function that can be mounted inside any existing Skip or Kotlin/Compose `Activity` or `NavHost` screen-by-screen.

## Testing & Verification

- **Robolectric + Compose UI Test (`TepComposeConformanceTest`):** Runs `TepComposeHost` headlessly across Phone (`w360dp`), Tablet (`w860dp`), and Android Desktop (`w1280dp`, `w1400dp`) viewports in CI (`gradle -p Sources/TepAndroid/Android testDebugUnitTest`).
- **On-Device Demo APK (`Examples/AndroidDemo`):** 27 live conformance scenarios launchable via `adb shell am start -n dev.tepui.demo/.MainActivity --es session <factory>` (see [Examples/AndroidDemo/stage-swift-libs.sh](../../Examples/AndroidDemo/stage-swift-libs.sh)).
- **Compatibility Score:** **100.0% Theoretical & Empirical L4** across all 165 canonical SwiftUI symbols ([COMPATIBILITY_MATRIX.md](../../docs/conformance/COMPATIBILITY_MATRIX.md)).

## Files

- `ComposeBackend.swift` — `TepBackend` conformance batching minimal widget mutations
- `ComposeWireProtocol.swift` — `Codable` wire DTOs + JSON batch encoder / event decoder
- `TepAndroidRuntime.swift` — multi-session registry + `@_cdecl` C-ABI entry points (`tepui_android_*`, including `tepui_android_set_viewport_size`)
- `include/tepui_android.h` — C header consumed by `tepui_jni.c`
- `Android/src/main/cpp/tepui_jni.c` — leak-free Android NDK JNI bridge
- `Android/src/main/kotlin/dev/tepui/android/` — `TepStore.kt`, `TepNativeBridge.kt`, `TepComposeHost.kt`
- `Android/src/test/kotlin/dev/tepui/android/` — `TepStoreTest.kt`, `TepComposeConformanceTest.kt`
- `Android/build.gradle.kts` — Android Compose Material 3 library module

See [docs/RFC-0002-Android-Compose.md](../../docs/RFC-0002-Android-Compose.md) for full architectural rationale.

## Testing on a device

`Tests/AndroidDevice` builds a new app for release and drives it through adb: state, typing, rotation, Back, dark mode, and what is left after Android ends the app. CI runs it on x86_64 emulators with API 28 and 36.

```bash
Tests/AndroidDevice/build.sh arm64 /tmp/device-test
python3 Tests/AndroidDevice/device_test.py /tmp/device-test/DeviceTest/dist/*.apk --serial <device>
```
