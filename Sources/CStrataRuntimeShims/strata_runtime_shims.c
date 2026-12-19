#include "strata_runtime_shims.h"

#include <stdbool.h>

#if defined(__APPLE__)

// Apple OS runtimes before Swift 6.0 do not export swift_task_isCurrentExecutorWithFlags, and
// StrataCore deploys back to macOS 14 / iOS 17. Apple hosts use real SwiftUI, so let the Swift
// side fall back to pthread_main_np (Thread.isMainThread), which is the runtime's own definition
// of "main thread" on Darwin.
int32_t strata_runtime_is_current_executor(const void *identity, uintptr_t implementation) {
    (void)identity;
    (void)implementation;
    return -1;
}

#else

// Mirrors `SerialExecutorRef` in swift/include/swift/ABI/Executor.h: two pointer-sized words.
// Declared as a C struct and called with the Swift calling convention so clang lowers it exactly
// as the (clang-compiled) Swift runtime expects.
typedef struct {
    const void *identity;
    uintptr_t implementation;
} StrataSerialExecutorRef;

// swift/include/swift/Runtime/Concurrency.h (Swift 6.x):
//   SWIFT_EXPORT_FROM(swift_Concurrency) SWIFT_CC(swift)
//   bool swift_task_isCurrentExecutorWithFlags(SerialExecutorRef executor,
//                                              swift_task_is_current_executor_flag flags);
__attribute__((swiftcall)) extern bool
swift_task_isCurrentExecutorWithFlags(StrataSerialExecutorRef executor, uint64_t flags);

// swift_task_is_current_executor_flag::MustNotAssert: "The routine MUST NOT assert on failure.
// Even at the cost of not calling 'checkIsolated' if it is available."
#define STRATA_SWIFT_IS_CURRENT_EXECUTOR_MUST_NOT_ASSERT ((uint64_t)0x10)

int32_t strata_runtime_is_current_executor(const void *identity, uintptr_t implementation) {
    StrataSerialExecutorRef executor = {identity, implementation};
    return swift_task_isCurrentExecutorWithFlags(
               executor, STRATA_SWIFT_IS_CURRENT_EXECUTOR_MUST_NOT_ASSERT)
        ? 1
        : 0;
}

#endif
