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

#ifdef __cplusplus
}
#endif

#endif // STRATA_RUNTIME_SHIMS_H
