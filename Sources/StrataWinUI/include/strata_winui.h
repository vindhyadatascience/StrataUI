#ifndef STRATA_WINUI_H
#define STRATA_WINUI_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/// Returns the StrataWinUI wire protocol ABI version (currently 1).
uint32_t strata_winui_abi_version(void);

/// Drains pending WinUI 3 widget mutations for `session_id` as a UTF-8 JSON string.
/// Caller must free non-NULL return values with `strata_winui_string_free`.
char *strata_winui_drain_batch(uint64_t session_id);

/// Dispatches an inbound UI event JSON from WinUI 3 to Swift, flushes reconciled state,
/// and returns the minimal resulting diff batch JSON in one single call.
/// Caller must free non-NULL return values with `strata_winui_string_free`.
char *strata_winui_dispatch_event(uint64_t session_id, const char *event_json);

/// Tears down the Swift reconciler session and frees associated native resources.
void strata_winui_destroy_session(uint64_t session_id);

/// Frees a UTF-8 string allocated by `strata_winui_*` functions.
void strata_winui_string_free(char *ptr);

#ifdef __cplusplus
}
#endif

#endif // STRATA_WINUI_H
