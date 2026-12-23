#ifndef TEPUI_RUNTIME_SHIMS_H
#define TEPUI_RUNTIME_SHIMS_H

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
int32_t tepui_runtime_is_current_executor(const void *identity, uintptr_t implementation);

/// Host wake-up callback invoked from a background watcher thread whenever Swift enqueues work
/// onto libdispatch's main queue (`Task { @MainActor }`, `.task`, `AsyncImage`, background
/// `@Observable` updates) inside a foreign host (.NET WinUI 3 or Android ART) that does not run
/// `dispatch_main()`. The host should marshal a UI-thread drain (e.g. `DispatcherQueue.TryEnqueue`
/// or `Handler(Looper.getMainLooper()).post`) which calls `tepui_*_drain_batch`.
typedef void (*tepui_wakeup_callback_t)(void *userdata);

/// Drains any pending jobs on libdispatch's main queue without blocking, then re-arms the
/// background wake-up watcher. MUST ONLY be called on the UI thread (the thread Swift treats as main).
void tepui_runtime_drain_main_queue(void);

/// Registers (or clears when `callback == NULL`) the host wake-up callback and starts/stops the
/// event-driven watcher monitoring libdispatch's main queue handle.
/// Passing `NULL` stops and joins the watcher thread before returning so no further callbacks fire.
void tepui_runtime_set_wakeup_callback(tepui_wakeup_callback_t callback, void *userdata);

/// Attempts to bootstrap the linked native desktop launcher (e.g. `GTK4AppHost` on Linux)
/// before `App.main()` falls back to headless `MockBackend`. Returns 1 if a platform
/// bootstrapper was linked and invoked, 0 otherwise.
int32_t tepui_runtime_bootstrap_default_launcher(void);

/// Calls a class's allocating `init()`, taken from its method table, for the class `type`.
/// Returns the new object, which the caller owns.
const void *tepui_runtime_call_class_init(const void *initializer, const void *type);

#ifdef __cplusplus
}
#endif

#endif // TEPUI_RUNTIME_SHIMS_H
