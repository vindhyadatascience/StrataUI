#ifndef TEPUI_ANDROID_H
#define TEPUI_ANDROID_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/// Threading contract:
/// Session creation, `tepui_android_drain_batch`, `tepui_android_dispatch_event` and `tepui_android_destroy_session`
/// must run on the thread the Swift runtime treats as its main thread. Inside a foreign host,
/// that is whichever thread first loaded the Swift runtime libraries, so the host must load this
/// library on the Android main (Looper) thread before any background thread touches it. Calls from any other thread
/// do nothing and return NULL (or 0 for session creation) instead of crashing, and a one-time
/// diagnostic is written to stderr. `tepui_android_abi_version` and `tepui_android_string_free` may be called
/// from any thread, but they also load the library if it is not loaded yet.

/// Returns the wire protocol ABI version (currently 1).
uint32_t tepui_android_abi_version(void);

/// Drains pending widget mutations for `session_id` as a UTF-8 JSON string.
/// Caller must free non-NULL return values with `tepui_android_string_free`.
/// Must be called on the Android Main Looper thread.
/// Returns NULL for an unknown session or when called off the owning UI thread.
char *tepui_android_drain_batch(uint64_t session_id);

/// Dispatches an inbound UI event JSON from Jetpack Compose to Swift, flushes
/// reconciled state, and returns the minimal resulting diff batch JSON in one call.
/// Caller must free non-NULL return values with `tepui_android_string_free`.
/// Must be called on the Android Main Looper thread.
/// Returns NULL on a decode failure or when called off the owning UI thread.
char *tepui_android_dispatch_event(uint64_t session_id, const char *event_json);

/// Updates the session's live `@Environment(\.colorScheme)` (`is_dark != 0` for `.dark`,
/// `0` for `.light`) and returns the minimal resulting diff batch JSON.
/// Caller must free non-NULL return values with `tepui_android_string_free`.
/// Must be called on the Android Main Looper thread.
char *tepui_android_set_color_scheme(uint64_t session_id, int32_t is_dark);

/// Updates the session's live `@Environment(\.horizontalSizeClass)` and
/// `@Environment(\.verticalSizeClass)` (`!= 0` for `.regular`, `0` for `.compact`)
/// and returns the minimal resulting diff batch JSON.
/// Caller must free non-NULL return values with `tepui_android_string_free`.
/// Must be called on the Android Main Looper thread.
char *tepui_android_set_size_class(uint64_t session_id, int32_t horizontal_regular, int32_t vertical_regular);

/// Updates the session's live root viewport dimensions (in dp) for `GeometryReader` and
/// full-width `Canvas` / `MeshGradient` views, returning any resulting diff batch JSON.
/// Caller must free non-NULL return values with `tepui_android_string_free`.
/// Must be called on the Android Main Looper thread.
char *tepui_android_set_viewport_size(uint64_t session_id, double width, double height);

/// Updates `@Environment(\.scenePhase)` (0 background, 1 inactive, 2 active) and returns the
/// resulting diff batch JSON, which for the background has the `sceneState` to keep.
/// Caller must free non-NULL return values with `tepui_android_string_free`.
char *tepui_android_set_scene_phase(uint64_t session_id, int32_t phase);
/// `settings`: the numbers of `AccessibilitySettings`, added up.
char *tepui_android_set_accessibility(uint64_t session_id, int32_t settings);

/// Reads the saved `UserDefaults`. Call once, before any other Swift code.
void tepui_android_load_defaults(void);

/// Gives the next session the `@SceneStorage` values of a `sceneState`.
void tepui_android_restore_scene(const char *values);

/// What the next session shows: a scene and its value as JSON, or NULL for the app's first window. And whether the
/// app can have several windows.
void tepui_android_prepare_window(const char *scene, const char *value, int32_t opens_windows);

/// Answers what is on the system's clipboard, in memory that the caller frees with `free`, or NULL.
/// `what`: 0 for the text; 1 for "" if there is a text, without reading it, as Android tells people when
/// an app reads; 2 for the path of a copy of the image; 3 for "" if there is an image. Called on the
/// Android Main Looper thread.
typedef char *(*tepui_android_clipboard_reader_t)(int32_t what);
void tepui_android_set_clipboard_reader(tepui_android_clipboard_reader_t reader);

/// Answers where the lines and characters are of a text that a canvas draws, both as JSON in UTF-8, in memory that
/// the caller frees with `free`, or NULL. Called on the Android Main Looper thread.
typedef char *(*tepui_android_text_measurer_t)(const char *text);
void tepui_android_set_text_measurer(tepui_android_text_measurer_t measurer);

/// Lays out and draws what a session shows, for `ImageRenderer`. The proposed width and height are below 0 if there is
/// none. Answers red, green, blue and alpha of each pixel, in memory that the caller frees with `free`, or NULL.
/// Called on the Android Main Looper thread.
typedef uint8_t *(*tepui_android_picture_drawer_t)(
    uint64_t session_id, double width, double height, double scale, int32_t *pixel_width, int32_t *pixel_height);
void tepui_android_set_picture_drawer(tepui_android_picture_drawer_t drawer);

/// Tears down the Swift reconciler session and frees associated native resources.
void tepui_android_destroy_session(uint64_t session_id);

/// Frees a UTF-8 string allocated by `tepui_android_*` functions.
void tepui_android_string_free(char *ptr);

/// Host wake-up callback fired from a background watcher thread whenever async Swift work
/// (`Task { @MainActor }`, `.task`, `AsyncImage`, background `@Observable` mutations) arrives
/// on libdispatch's main queue. The host should marshal a UI-thread call to
/// `tepui_android_drain_batch` (e.g. via `Handler(Looper.getMainLooper()).post`).
typedef void (*tepui_android_wakeup_callback_t)(void *userdata);

/// Registers (or clears when `callback == NULL`) the host wake-up callback.
/// May be called from any thread; passing `NULL` stops the watcher before returning.
void tepui_android_set_wakeup_callback(tepui_android_wakeup_callback_t callback, void *userdata);

/// Delivers an incoming external URI (for example from an Android Intent) into SwiftUI
/// `.onOpenURL` handlers for `session_id` and returns any resulting diff batch JSON.
/// Caller must free non-NULL return values with `tepui_android_string_free`.
/// Must be called on the Android Main Looper thread.
char *tepui_android_deliver_open_url(uint64_t session_id, const char *url_utf8);

/// Host callback fired whenever SwiftUI `Link`, `@Environment(\.openURL)`, or
/// `TepPlatformURLOpener.open(_:)` requests opening an external URL on the host platform.
typedef void (*tepui_android_open_url_callback_t)(const char *url_utf8, void *userdata);

/// Registers (or clears when `callback == NULL`) the host outgoing URL opener callback.
void tepui_android_set_open_url_callback(tepui_android_open_url_callback_t callback, void *userdata);

#ifdef __cplusplus
}
#endif

#endif // TEPUI_ANDROID_H
