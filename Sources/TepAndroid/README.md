# TepAndroid (Native Swift + Jetpack Compose Material 3 Backend)

`TepAndroid` implements `TepCore.TepBackend` on Android by compiling your Swift 6 app natively via the official **Swift SDK for Android** and streaming batched widget diffs across a single-hop C-ABI / JNI bridge to a lightweight reactive Kotlin Jetpack Compose host.

## Architecture Highlights

- **Zero Transpiler:** Full Swift 6.4 (`@Observable`, parameter packs, macros, structured concurrency, `TepAdaptive`, unmodified `import SwiftUI` via the `SwiftUI` shim) compiles natively to `arm64-v8a` / `x86_64` via the Swift SDK for Android.
- **Single-Hop JNI Cycle:** Every Compose user gesture calls `nativeDispatchEvent(sessionId, eventJson)` once; Swift mutates `@State`/`@Observable`, reconciles the minimal diff, and returns the resulting JSON mutation batch in the return value.
- **Fine-Grained Compose Recomposition:** `TepStore` stores widget nodes in a Compose `SnapshotStateMap<Long, TepWidgetNode>`, so mutating one widget recomposes only that single widget.
- **Adaptive Material 3:** `NavigationSplitView` automatically renders a two-pane tablet sidebar on widths `>= 600dp` and collapses cleanly on phones; `Table`, `DisclosureGroup`, `ModalBottomSheet`, and `AlertDialog` map to authentic Material 3 components.
- **Incremental Skip Embedding:** `TepComposeHost(store, bridge)` is a standard `@Composable` function that can be mounted inside any existing Skip or Kotlin/Compose `Activity` or `NavHost` screen-by-screen.

## Files

- `ComposeBackend.swift` — `TepBackend` conformance batching minimal widget mutations
- `ComposeWireProtocol.swift` — `Codable` wire DTOs + JSON batch encoder / event decoder
- `TepAndroidRuntime.swift` — multi-session registry + `@_cdecl` C-ABI entry points (`tepui_android_*`)
- `include/tepui_android.h` — C header consumed by `tepui_jni.c`
- `Android/src/main/cpp/tepui_jni.c` — leak-free Android NDK JNI bridge
- `Android/src/main/kotlin/dev/tepui/android/` — `TepStore.kt`, `TepNativeBridge.kt`, `TepComposeHost.kt`
- `Android/build.gradle.kts` — Android Compose library module template

See [docs/RFC-0002-Android-Compose.md](../../docs/RFC-0002-Android-Compose.md) for full architectural rationale.
