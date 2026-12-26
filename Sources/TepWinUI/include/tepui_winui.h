#ifndef TEPUI_WINUI_H
#define TEPUI_WINUI_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/// Threading contract:
/// Session creation, `tepui_winui_drain_batch`, `tepui_winui_dispatch_event` and `tepui_winui_destroy_session`
/// must run on the thread the Swift runtime treats as its main thread. Inside a foreign host,
/// that is whichever thread first loaded the Swift runtime libraries, so the host must load this
/// library on the WinUI 3 UI thread before any background thread touches it. Calls from any other thread
/// do nothing and return NULL (or 0 for session creation) instead of crashing, and a one-time
/// diagnostic is written to stderr. `tepui_winui_abi_version` and `tepui_winui_string_free` may be called
/// from any thread, but they also load the library if it is not loaded yet.

/// Returns the TepWinUI wire protocol ABI version (currently 1).
uint32_t tepui_winui_abi_version(void);

/// Drains pending WinUI 3 widget mutations for `session_id` as a UTF-8 JSON string.
/// Caller must free non-NULL return values with `tepui_winui_string_free`.
/// Returns NULL for an unknown session or when called off the owning UI thread.
char *tepui_winui_drain_batch(uint64_t session_id);

/// Dispatches an inbound UI event JSON from WinUI 3 to Swift, flushes reconciled state,
/// and returns the minimal resulting diff batch JSON in one single call.
/// Caller must free non-NULL return values with `tepui_winui_string_free`.
/// Returns NULL on a decode failure or when called off the owning UI thread.
char *tepui_winui_dispatch_event(uint64_t session_id, const char *event_json);

/// Sets who measures the texts of canvases. It is called on the UI thread with a text and its styles
/// as JSON, and calls `tepui_winui_answer_text` with the layout as JSON before it returns: `width`, `height`,
/// `isTruncated` and `lines`, each with `start`, `end`, `x`, `baseline`, `width`, `ascent`, `descent` and `edges`, the places
/// where its characters begin and the last one ends, counted in UTF-16. Setting it again forgets earlier answers.
void tepui_winui_set_text_measurer(void (*measurer)(const char *text_json));
void tepui_winui_answer_text(const char *layout_json);

/// Tells every session, also those created later, what the person has set up to use the PC more
/// easily: 1 a screen reader, 2 reduced motion, 4 more contrast, 8 bold text, 16 inverted colors.
/// Wakes the host to drain the sessions.
void tepui_winui_set_accessibility(int32_t settings);

/// Updates the session's live `@Environment(\.colorScheme)` (`is_dark != 0` for `.dark`,
/// `0` for `.light`) and returns the minimal resulting diff batch JSON.
/// Caller must free non-NULL return values with `tepui_winui_string_free`.
char *tepui_winui_set_color_scheme(uint64_t session_id, int32_t is_dark);

/// Updates the session's live `@Environment(\.viewportSize)` and adaptive size classes
/// when the WinUI 3 window resizes, returning any resulting diff batch JSON.
/// Caller must free non-NULL return values with `tepui_winui_string_free`.
char *tepui_winui_set_viewport_size(uint64_t session_id, double width, double height);

/// Updates `@Environment(\.scenePhase)` (0 background, 1 inactive, 2 active) and returns any
/// resulting diff batch JSON. Caller must free non-NULL return values with
/// `tepui_winui_string_free`.
char *tepui_winui_set_scene_phase(uint64_t session_id, int32_t phase);

/// Tells whether the window is the one that people work in (1) or not (0), and returns any resulting
/// diff batch JSON. Tell every window when that changes, also when it is another program's. Caller must
/// free non-NULL return values with `tepui_winui_string_free`.
char *tepui_winui_set_window_active(uint64_t session_id, int32_t is_active);

/// Tears down the Swift reconciler session and frees associated native resources.
void tepui_winui_destroy_session(uint64_t session_id);

/// Frees a UTF-8 string allocated by `tepui_winui_*` functions.
void tepui_winui_string_free(char *ptr);

/// Host wake-up callback fired from a background watcher thread whenever async Swift work
/// (`Task { @MainActor }`, `.task`, `AsyncImage`, background `@Observable` mutations) arrives
/// on libdispatch's main queue. The host should marshal a UI-thread call to
/// `tepui_winui_drain_batch` (e.g. via `DispatcherQueue.TryEnqueue`).
typedef void (*tepui_winui_wakeup_callback_t)(void *userdata);

/// Registers (or clears when `callback == NULL`) the host wake-up callback.
/// May be called from any thread; passing `NULL` stops the watcher before returning.
void tepui_winui_set_wakeup_callback(tepui_winui_wakeup_callback_t callback, void *userdata);

/// Installs `TepPlatformWindowManager` multi-window hooks so `openWindow(id:)`,
/// `openSettings()`, and `dismissWindow(id:)` queue auxiliary WinUI 3 session commands.
void tepui_winui_enable_multi_window(void);

/// Pops the next queued auxiliary window command (`open` / `dismiss`) as UTF-8 JSON, or NULL.
/// Caller must free non-NULL return values with `tepui_winui_string_free`.
char *tepui_winui_pop_window_command(void);

/// Delivers a link another program opened (UTF-8) to every mounted `.onOpenURL`, or keeps it for
/// the first one to mount. Windows are then woken to collect what the handlers changed.
void tepui_winui_deliver_open_url(const char *url);

/// Answers a `chooseFiles` command with UTF-8 JSON: the request's `id`, the chosen `paths` (none if
/// the person closed the dialog), and an `error` if it could not be shown. Windows are then woken
/// to collect what the app did with the files.
void tepui_winui_answer_files(const char *answer_json);

#ifdef __cplusplus
}
#endif

#endif // TEPUI_WINUI_H
