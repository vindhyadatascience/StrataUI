#ifndef STRATA_RUNTIME_SHIMS_H
#define STRATA_RUNTIME_SHIMS_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/// Asks the Swift concurrency runtime, without ever trapping, whether the calling context is
/// isolated to the serial executor `(identity, implementation)` (the two words of an
/// `UnownedSerialExecutor`).
///
/// Returns 1 (isolated), 0 (not isolated), or -1 (this runtime cannot answer without risking a
/// trap, for example Apple runtimes that predate the query; callers decide a fallback).
int32_t strata_runtime_is_current_executor(const void *identity, uintptr_t implementation);

/// Host wake-up callback invoked from a background watcher thread whenever Swift enqueues work
/// onto libdispatch's main queue (`Task { @MainActor }`, `.task`, `AsyncImage`, background
/// `@Observable` updates) inside a foreign host (.NET WinUI 3 or Android ART) that does not run
/// `dispatch_main()`. The host should marshal a UI-thread drain (e.g. `DispatcherQueue.TryEnqueue`
/// or `Handler(Looper.getMainLooper()).post`) which calls `strata_*_drain_batch`.
typedef void (*strata_wakeup_callback_t)(void *userdata);

/// Drains any pending jobs on libdispatch's main queue without blocking, then re-arms the
/// background wake-up watcher. MUST ONLY be called on the UI thread (the thread Swift treats as main).
void strata_runtime_drain_main_queue(void);

/// Registers (or clears when `callback == NULL`) the host wake-up callback and starts/stops the
/// event-driven watcher monitoring libdispatch's main queue handle.
/// Passing `NULL` stops and joins the watcher thread before returning so no further callbacks fire.
void strata_runtime_set_wakeup_callback(strata_wakeup_callback_t callback, void *userdata);

#ifdef __cplusplus
}
#endif

#endif // STRATA_RUNTIME_SHIMS_H
