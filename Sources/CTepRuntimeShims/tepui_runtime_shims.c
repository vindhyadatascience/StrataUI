#if !defined(_WIN32) && !defined(__APPLE__)
#define _GNU_SOURCE
#endif

#include "tepui_runtime_shims.h"

#include <stdbool.h>
#include <stddef.h>

// MARK: - Non-trapping MainActor Executor Query

#if defined(__APPLE__)

// Apple OS runtimes before Swift 6.0 do not export swift_task_isCurrentExecutorWithFlags, and
// TepCore deploys back to macOS 14 / iOS 17. Apple hosts use real SwiftUI, so let the Swift
// side fall back to pthread_main_np (Thread.isMainThread), which is the runtime's own definition
// of "main thread" on Darwin.
int32_t tepui_runtime_is_current_executor(const void *identity, uintptr_t implementation) {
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
} TepSerialExecutorRef;

// swift/include/swift/Runtime/Concurrency.h (Swift 6.x):
//   SWIFT_EXPORT_FROM(swift_Concurrency) SWIFT_CC(swift)
//   bool swift_task_isCurrentExecutorWithFlags(SerialExecutorRef executor,
//                                              swift_task_is_current_executor_flag flags);
__attribute__((swiftcall)) extern bool
swift_task_isCurrentExecutorWithFlags(TepSerialExecutorRef executor, uint64_t flags);

// swift_task_is_current_executor_flag::MustNotAssert: "The routine MUST NOT assert on failure.
// Even at the cost of not calling 'checkIsolated' if it is available."
#define TEPUI_SWIFT_IS_CURRENT_EXECUTOR_MUST_NOT_ASSERT ((uint64_t)0x10)

int32_t tepui_runtime_is_current_executor(const void *identity, uintptr_t implementation) {
    TepSerialExecutorRef executor = {identity, implementation};
    return swift_task_isCurrentExecutorWithFlags(
               executor, TEPUI_SWIFT_IS_CURRENT_EXECUTOR_MUST_NOT_ASSERT)
        ? 1
        : 0;
}

#endif

// MARK: - Event-Driven libdispatch Main-Queue Drain & Foreign-Host Wake-Up Watcher

typedef void (*tepui_dispatch_drain_fn)(void *);

#if defined(_WIN32)

#include <windows.h>

typedef void *(*tepui_dispatch_get_handle_fn)(void);

static SRWLOCK g_wakeup_lock = SRWLOCK_INIT;
static tepui_wakeup_callback_t g_wakeup_cb = NULL;
static void *g_wakeup_userdata = NULL;
static HANDLE g_watcher_thread = NULL;
static HANDLE g_stop_event = NULL;
static HANDLE g_drain_ack_event = NULL;
static DWORD g_tepui_init_thread_id = 0;
static __declspec(thread) bool t_draining_main_queue = false;

__attribute__((constructor)) static void tepui_capture_init_thread_id(void) {
    if (g_tepui_init_thread_id == 0) {
        g_tepui_init_thread_id = GetCurrentThreadId();
    }
}

static bool tepui_is_os_main_thread(void) {
    return g_tepui_init_thread_id != 0 && GetCurrentThreadId() == g_tepui_init_thread_id;
}

static tepui_dispatch_drain_fn resolve_dispatch_drain(void) {
    HMODULE mod = GetModuleHandleA("dispatch.dll");
    if (!mod) {
        mod = LoadLibraryA("dispatch.dll");
    }
    if (!mod) {
        return NULL;
    }
    return (tepui_dispatch_drain_fn)(void *)GetProcAddress(mod, "_dispatch_main_queue_callback_4CF");
}

static tepui_dispatch_get_handle_fn resolve_dispatch_handle(void) {
    HMODULE mod = GetModuleHandleA("dispatch.dll");
    if (!mod) {
        mod = LoadLibraryA("dispatch.dll");
    }
    if (!mod) {
        return NULL;
    }
    return (tepui_dispatch_get_handle_fn)(void *)GetProcAddress(mod, "_dispatch_get_main_queue_handle_4CF");
}

static DWORD WINAPI tepui_main_queue_watcher_win32(LPVOID arg) {
    HANDLE mq_handle = (HANDLE)arg;
    for (;;) {
        HANDLE wait_handles[2] = {g_stop_event, mq_handle};
        DWORD rc = WaitForMultipleObjects(2, wait_handles, FALSE, INFINITE);
        if (rc == WAIT_OBJECT_0 || rc == WAIT_FAILED) {
            break;
        }
        if (rc == WAIT_OBJECT_0 + 1) {
            // Consume the manual-reset main-queue event (no-op if auto-reset) so the next
            // wait blocks at 0% CPU until libdispatch signals new main-queue work.
            ResetEvent(mq_handle);

            AcquireSRWLockShared(&g_wakeup_lock);
            tepui_wakeup_callback_t cb = g_wakeup_cb;
            void *ud = g_wakeup_userdata;
            ReleaseSRWLockShared(&g_wakeup_lock);

            // Reset drain ack before invoking callback so a prompt UI-thread drain cannot be lost.
            ResetEvent(g_drain_ack_event);
            if (cb) {
                cb(ud);
            }

            // Sleep until the UI thread drains the main queue or stop is requested.
            HANDLE ack_handles[2] = {g_stop_event, g_drain_ack_event};
            DWORD ack_rc = WaitForMultipleObjects(2, ack_handles, FALSE, INFINITE);
            if (ack_rc == WAIT_OBJECT_0 || ack_rc == WAIT_FAILED) {
                break;
            }
        }
    }
    return 0;
}

void tepui_runtime_drain_main_queue(void) {
    if (!tepui_is_os_main_thread() || t_draining_main_queue) {
        return;
    }
    tepui_dispatch_drain_fn drain_fn = resolve_dispatch_drain();
    if (drain_fn) {
        t_draining_main_queue = true;
        drain_fn(NULL);
        t_draining_main_queue = false;
    }
    AcquireSRWLockShared(&g_wakeup_lock);
    HANDLE ack = g_drain_ack_event;
    ReleaseSRWLockShared(&g_wakeup_lock);
    if (ack) {
        SetEvent(ack);
    }
}

void tepui_runtime_set_wakeup_callback(tepui_wakeup_callback_t callback, void *userdata) {
    HANDLE old_thread = NULL;
    HANDLE old_stop = NULL;
    HANDLE old_ack = NULL;

    AcquireSRWLockExclusive(&g_wakeup_lock);
    g_wakeup_cb = callback;
    g_wakeup_userdata = userdata;

    if (callback == NULL) {
        old_thread = g_watcher_thread;
        old_stop = g_stop_event;
        old_ack = g_drain_ack_event;
        g_watcher_thread = NULL;
        g_stop_event = NULL;
        g_drain_ack_event = NULL;
        if (old_stop) {
            SetEvent(old_stop);
        }
        ReleaseSRWLockExclusive(&g_wakeup_lock);

        if (old_thread) {
            WaitForSingleObject(old_thread, INFINITE);
            CloseHandle(old_thread);
        }
        if (old_stop) {
            CloseHandle(old_stop);
        }
        if (old_ack) {
            CloseHandle(old_ack);
        }
        return;
    }

    if (g_watcher_thread == NULL) {
        tepui_dispatch_get_handle_fn get_handle = resolve_dispatch_handle();
        HANDLE mq_handle = get_handle ? (HANDLE)get_handle() : NULL;
        if (mq_handle != NULL && mq_handle != INVALID_HANDLE_VALUE) {
            g_stop_event = CreateEventA(NULL, TRUE, FALSE, NULL);
            g_drain_ack_event = CreateEventA(NULL, FALSE, FALSE, NULL);
            if (g_stop_event && g_drain_ack_event) {
                g_watcher_thread = CreateThread(NULL, 0, tepui_main_queue_watcher_win32, mq_handle, 0, NULL);
            }
        }
    }
    ReleaseSRWLockExclusive(&g_wakeup_lock);
}

#else // POSIX (Linux, Android, macOS/Darwin)

#include <dlfcn.h>
#include <pthread.h>
#include <unistd.h>

#if defined(__APPLE__)
#include <mach/mach.h>
#include <sys/event.h>
typedef mach_port_t (*tepui_dispatch_get_port_fn)(void);
#else
#include <poll.h>
#include <sys/syscall.h>
typedef int (*tepui_dispatch_get_fd_fn)(void);
#endif

static pthread_mutex_t g_wakeup_mutex = PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t g_drain_cond = PTHREAD_COND_INITIALIZER;
static tepui_wakeup_callback_t g_wakeup_cb = NULL;
static void *g_wakeup_userdata = NULL;
static bool g_watcher_running = false;
static bool g_stop_requested = false;
static bool g_awaiting_drain = false;
static pthread_t g_watcher_thread;
static int g_stop_pipe[2] = {-1, -1};
static _Thread_local bool t_draining_main_queue = false;

static bool tepui_is_os_main_thread(void) {
#if defined(__APPLE__)
    return pthread_main_np() != 0;
#else
    return (pid_t)syscall(SYS_gettid) == getpid();
#endif
}

static tepui_dispatch_drain_fn resolve_dispatch_drain(void) {
    return (tepui_dispatch_drain_fn)dlsym(RTLD_DEFAULT, "_dispatch_main_queue_callback_4CF");
}

static void *tepui_main_queue_watcher_posix(void *arg) {
#if defined(__APPLE__)
    mach_port_t mq_port = (mach_port_t)(uintptr_t)arg;
    int kq = kqueue();
    if (kq < 0) {
        return NULL;
    }
    struct kevent changes[2];
    EV_SET(&changes[0], (uintptr_t)mq_port, EVFILT_MACHPORT, EV_ADD | EV_ENABLE, 0, 0, NULL);
    EV_SET(&changes[1], (uintptr_t)g_stop_pipe[0], EVFILT_READ, EV_ADD | EV_ENABLE, 0, 0, NULL);
    if (kevent(kq, changes, 2, NULL, 0, NULL) < 0) {
        close(kq);
        return NULL;
    }

    for (;;) {
        struct kevent events[2];
        int n = kevent(kq, NULL, 0, events, 2, NULL);
        if (n < 0) {
            continue;
        }
        bool should_stop = false;
        bool mq_ready = false;
        for (int i = 0; i < n; i++) {
            if (events[i].filter == EVFILT_READ) {
                should_stop = true;
            } else if (events[i].filter == EVFILT_MACHPORT) {
                mq_ready = true;
            }
        }
        if (should_stop) {
            break;
        }
        if (mq_ready) {
            // Drain queued Mach wake-up messages (as CFRunLoop normally does before invoking
            // _dispatch_main_queue_callback_4CF) so kevent sleeps at 0% CPU until new work arrives.
            struct {
                mach_msg_header_t hdr;
                uint8_t trailer[64];
            } msg;
            while (mach_msg(
                       &msg.hdr,
                       MACH_RCV_MSG | MACH_RCV_TIMEOUT | MACH_RCV_LARGE,
                       0,
                       (mach_msg_size_t)sizeof(msg),
                       mq_port,
                       0,
                       MACH_PORT_NULL) == KERN_SUCCESS) {
            }

            pthread_mutex_lock(&g_wakeup_mutex);
            if (g_stop_requested) {
                pthread_mutex_unlock(&g_wakeup_mutex);
                break;
            }
            tepui_wakeup_callback_t cb = g_wakeup_cb;
            void *ud = g_wakeup_userdata;
            g_awaiting_drain = true;
            pthread_mutex_unlock(&g_wakeup_mutex);

            if (cb) {
                cb(ud);
            }

            pthread_mutex_lock(&g_wakeup_mutex);
            while (g_awaiting_drain && !g_stop_requested) {
                pthread_cond_wait(&g_drain_cond, &g_wakeup_mutex);
            }
            bool done = g_stop_requested;
            pthread_mutex_unlock(&g_wakeup_mutex);
            if (done) {
                break;
            }
        }
    }
    close(kq);
    return NULL;
#else
    int mq_fd = (int)(intptr_t)arg;
    for (;;) {
        struct pollfd fds[2];
        fds[0].fd = g_stop_pipe[0];
        fds[0].events = POLLIN;
        fds[0].revents = 0;
        fds[1].fd = mq_fd;
        fds[1].events = POLLIN;
        fds[1].revents = 0;

        int rc = poll(fds, 2, -1);
        if (rc < 0) {
            continue;
        }
        if (fds[0].revents & (POLLIN | POLLHUP | POLLERR)) {
            break;
        }
        if (fds[1].revents & POLLIN) {
            // Drain the eventfd/pipe notification (as CFRunLoop normally does before invoking
            // _dispatch_main_queue_callback_4CF) so poll() blocks at 0% CPU until new main-queue
            // work is enqueued. Guard each read with a zero-timeout poll so this never blocks even
            // if the underlying descriptor is not marked O_NONBLOCK.
            for (;;) {
                struct pollfd drain_pfd = {.fd = mq_fd, .events = POLLIN, .revents = 0};
                if (poll(&drain_pfd, 1, 0) <= 0 || !(drain_pfd.revents & POLLIN)) {
                    break;
                }
                uint64_t counter = 0;
                if (read(mq_fd, &counter, sizeof(counter)) <= 0) {
                    break;
                }
            }

            pthread_mutex_lock(&g_wakeup_mutex);
            if (g_stop_requested) {
                pthread_mutex_unlock(&g_wakeup_mutex);
                break;
            }
            tepui_wakeup_callback_t cb = g_wakeup_cb;
            void *ud = g_wakeup_userdata;
            g_awaiting_drain = true;
            pthread_mutex_unlock(&g_wakeup_mutex);

            if (cb) {
                cb(ud);
            }

            pthread_mutex_lock(&g_wakeup_mutex);
            while (g_awaiting_drain && !g_stop_requested) {
                pthread_cond_wait(&g_drain_cond, &g_wakeup_mutex);
            }
            bool done = g_stop_requested;
            pthread_mutex_unlock(&g_wakeup_mutex);
            if (done) {
                break;
            }
        }
    }
    return NULL;
#endif
}

void tepui_runtime_drain_main_queue(void) {
    if (!tepui_is_os_main_thread() || t_draining_main_queue) {
        return;
    }
    tepui_dispatch_drain_fn drain_fn = resolve_dispatch_drain();
    if (drain_fn) {
        t_draining_main_queue = true;
        drain_fn(NULL);
        t_draining_main_queue = false;
    }
    pthread_mutex_lock(&g_wakeup_mutex);
    g_awaiting_drain = false;
    pthread_cond_broadcast(&g_drain_cond);
    pthread_mutex_unlock(&g_wakeup_mutex);
}

void tepui_runtime_set_wakeup_callback(tepui_wakeup_callback_t callback, void *userdata) {
    pthread_mutex_lock(&g_wakeup_mutex);
    g_wakeup_cb = callback;
    g_wakeup_userdata = userdata;

    if (callback == NULL) {
        bool was_running = g_watcher_running;
        pthread_t thread_to_join = g_watcher_thread;
        g_stop_requested = true;
        g_awaiting_drain = false;
        int write_fd = g_stop_pipe[1];
        pthread_cond_broadcast(&g_drain_cond);
        pthread_mutex_unlock(&g_wakeup_mutex);

        if (write_fd >= 0) {
            char byte = 1;
            ssize_t ignored = write(write_fd, &byte, 1);
            (void)ignored;
        }
        if (was_running) {
            pthread_join(thread_to_join, NULL);
        }

        pthread_mutex_lock(&g_wakeup_mutex);
        g_watcher_running = false;
        g_stop_requested = false;
        if (g_stop_pipe[0] >= 0) {
            close(g_stop_pipe[0]);
            g_stop_pipe[0] = -1;
        }
        if (g_stop_pipe[1] >= 0) {
            close(g_stop_pipe[1]);
            g_stop_pipe[1] = -1;
        }
        pthread_mutex_unlock(&g_wakeup_mutex);
        return;
    }

    if (!g_watcher_running) {
        g_stop_requested = false;
        g_awaiting_drain = false;
        if (pipe(g_stop_pipe) == 0) {
#if defined(__APPLE__)
            tepui_dispatch_get_port_fn get_port =
                (tepui_dispatch_get_port_fn)dlsym(RTLD_DEFAULT, "_dispatch_get_main_queue_port_4CF");
            mach_port_t port = get_port ? get_port() : MACH_PORT_NULL;
            if (port != MACH_PORT_NULL) {
                if (pthread_create(&g_watcher_thread, NULL, tepui_main_queue_watcher_posix, (void *)(uintptr_t)port) == 0) {
                    g_watcher_running = true;
                }
            }
#else
            tepui_dispatch_get_fd_fn get_fd =
                (tepui_dispatch_get_fd_fn)dlsym(RTLD_DEFAULT, "_dispatch_get_main_queue_handle_4CF");
            int fd = get_fd ? get_fd() : -1;
            if (fd >= 0) {
                if (pthread_create(&g_watcher_thread, NULL, tepui_main_queue_watcher_posix, (void *)(intptr_t)fd) == 0) {
                    g_watcher_running = true;
                }
            }
#endif
            if (!g_watcher_running) {
                close(g_stop_pipe[0]);
                close(g_stop_pipe[1]);
                g_stop_pipe[0] = -1;
                g_stop_pipe[1] = -1;
            }
        }
    }
    pthread_mutex_unlock(&g_wakeup_mutex);
}

#endif

// MARK: - Default Native Desktop Launcher Bootstrap (Weak Link Hook)

#if defined(__linux__) && !defined(__ANDROID__)
__attribute__((weak)) extern void tepui_gtk4_bootstrap_launcher(void);

int32_t tepui_runtime_bootstrap_default_launcher(void) {
    if (tepui_gtk4_bootstrap_launcher != NULL) {
        tepui_gtk4_bootstrap_launcher();
        return 1;
    }
    return 0;
}
#else
int32_t tepui_runtime_bootstrap_default_launcher(void) {
    return 0;
}
#endif

// MARK: - Creating an Object from its Class

typedef __attribute__((swiftcall)) const void *(*tepui_class_init_t)(__attribute__((swift_context)) const void *type);

const void *tepui_runtime_call_class_init(const void *initializer, const void *type) {
    return ((tepui_class_init_t)initializer)(type);
}
