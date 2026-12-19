#ifndef STRATA_ANDROID_H
#define STRATA_ANDROID_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/// Threading contract:
/// Session creation, `strata_android_drain_batch`, `strata_android_dispatch_event` and `strata_android_destroy_session`
/// must run on the thread the Swift runtime treats as its main thread. Inside a foreign host,
/// that is whichever thread first loaded the Swift runtime libraries, so the host must load this
/// library on the Android main (Looper) thread before any background thread touches it. Calls from any other thread
/// do nothing and return NULL (or 0 for session creation) instead of crashing, and a one-time
/// diagnostic is written to stderr. `strata_android_abi_version` and `strata_android_string_free` may be called
/// from any thread, but they also load the library if it is not loaded yet.

/// Returns the wire protocol ABI version (currently 1).
uint32_t strata_android_abi_version(void);

/// Drains pending widget mutations for `session_id` as a UTF-8 JSON string.
/// Caller must free non-NULL return values with `strata_android_string_free`.
/// Must be called on the Android Main Looper thread.
/// Returns NULL for an unknown session or when called off the owning UI thread.
char *strata_android_drain_batch(uint64_t session_id);

/// Dispatches an inbound UI event JSON from Jetpack Compose to Swift, flushes
/// reconciled state, and returns the minimal resulting diff batch JSON in one call.
/// Caller must free non-NULL return values with `strata_android_string_free`.
/// Must be called on the Android Main Looper thread.
/// Returns NULL on a decode failure or when called off the owning UI thread.
char *strata_android_dispatch_event(uint64_t session_id, const char *event_json);

/// Tears down the Swift reconciler session and frees associated native resources.
void strata_android_destroy_session(uint64_t session_id);

/// Frees a UTF-8 string allocated by `strata_android_*` functions.
void strata_android_string_free(char *ptr);

#ifdef __cplusplus
}
#endif

#endif // STRATA_ANDROID_H
