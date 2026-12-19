#ifndef STRATA_WINUI_H
#define STRATA_WINUI_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/// Threading contract:
/// Session creation, `strata_winui_drain_batch`, `strata_winui_dispatch_event` and `strata_winui_destroy_session`
/// must run on the thread the Swift runtime treats as its main thread. Inside a foreign host,
/// that is whichever thread first loaded the Swift runtime libraries, so the host must load this
/// library on the WinUI 3 UI thread before any background thread touches it. Calls from any other thread
/// do nothing and return NULL (or 0 for session creation) instead of crashing, and a one-time
/// diagnostic is written to stderr. `strata_winui_abi_version` and `strata_winui_string_free` may be called
/// from any thread, but they also load the library if it is not loaded yet.

/// Returns the StrataWinUI wire protocol ABI version (currently 1).
uint32_t strata_winui_abi_version(void);

/// Drains pending WinUI 3 widget mutations for `session_id` as a UTF-8 JSON string.
/// Caller must free non-NULL return values with `strata_winui_string_free`.
/// Returns NULL for an unknown session or when called off the owning UI thread.
char *strata_winui_drain_batch(uint64_t session_id);

/// Dispatches an inbound UI event JSON from WinUI 3 to Swift, flushes reconciled state,
/// and returns the minimal resulting diff batch JSON in one single call.
/// Caller must free non-NULL return values with `strata_winui_string_free`.
/// Returns NULL on a decode failure or when called off the owning UI thread.
char *strata_winui_dispatch_event(uint64_t session_id, const char *event_json);

/// Updates the session's live `@Environment(\.colorScheme)` (`is_dark != 0` for `.dark`,
/// `0` for `.light`) and returns the minimal resulting diff batch JSON.
/// Caller must free non-NULL return values with `strata_winui_string_free`.
char *strata_winui_set_color_scheme(uint64_t session_id, int32_t is_dark);

/// Tears down the Swift reconciler session and frees associated native resources.
void strata_winui_destroy_session(uint64_t session_id);

/// Frees a UTF-8 string allocated by `strata_winui_*` functions.
void strata_winui_string_free(char *ptr);

/// Host wake-up callback fired from a background watcher thread whenever async Swift work
/// (`Task { @MainActor }`, `.task`, `AsyncImage`, background `@Observable` mutations) arrives
/// on libdispatch's main queue. The host should marshal a UI-thread call to
/// `strata_winui_drain_batch` (e.g. via `DispatcherQueue.TryEnqueue`).
typedef void (*strata_winui_wakeup_callback_t)(void *userdata);

/// Registers (or clears when `callback == NULL`) the host wake-up callback.
/// May be called from any thread; passing `NULL` stops the watcher before returning.
void strata_winui_set_wakeup_callback(strata_winui_wakeup_callback_t callback, void *userdata);

#ifdef __cplusplus
}
#endif

#endif // STRATA_WINUI_H
