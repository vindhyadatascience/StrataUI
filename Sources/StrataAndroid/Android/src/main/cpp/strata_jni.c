#include <jni.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include "strata_android.h"

#if defined(__ANDROID__) && !defined(STRATA_MOCK_JNI)
#include <android/log.h>
#include <dlfcn.h>
#include <pthread.h>

#define STRATA_LOG_TAG "StrataJNI"
#define STRATA_LOGE(...) __android_log_print(ANDROID_LOG_ERROR, STRATA_LOG_TAG, __VA_ARGS__)

typedef uint32_t (*strata_abi_version_fn)(void);
typedef char *(*strata_drain_batch_fn)(uint64_t);
typedef char *(*strata_dispatch_event_fn)(uint64_t, const char *);
typedef char *(*strata_set_color_scheme_fn)(uint64_t, int32_t);
typedef void (*strata_destroy_session_fn)(uint64_t);
typedef void (*strata_set_wakeup_callback_fn)(strata_android_wakeup_callback_t, void *);
typedef void (*strata_string_free_fn)(char *);
typedef uint64_t (*strata_session_factory_fn)(void);

static void *g_app_lib_handle = NULL;
static strata_abi_version_fn g_fn_abi_version = NULL;
static strata_drain_batch_fn g_fn_drain_batch = NULL;
static strata_dispatch_event_fn g_fn_dispatch_event = NULL;
static strata_set_color_scheme_fn g_fn_set_color_scheme = NULL;
static strata_destroy_session_fn g_fn_destroy_session = NULL;
static strata_set_wakeup_callback_fn g_fn_set_wakeup_callback = NULL;
static strata_string_free_fn g_fn_string_free = NULL;

static JavaVM *g_strata_jvm = NULL;
static pthread_mutex_t g_strata_jni_wakeup_mutex = PTHREAD_MUTEX_INITIALIZER;
static jobject g_strata_wakeup_runnable = NULL;
static jmethodID g_strata_runnable_run = NULL;

JNIEXPORT jint JNICALL JNI_OnLoad(JavaVM *vm, void *reserved) {
    (void)reserved;
    g_strata_jvm = vm;
    return JNI_VERSION_1_6;
}

static int strata_bind_library_name(const char *lib_name) {
    if (!lib_name || lib_name[0] == '\0') {
        return 0;
    }

    char so_name[256];
    if (strncmp(lib_name, "lib", 3) == 0 && strstr(lib_name, ".so") != NULL) {
        snprintf(so_name, sizeof(so_name), "%s", lib_name);
    } else {
        snprintf(so_name, sizeof(so_name), "lib%s.so", lib_name);
    }

    /*
     * Android's Bionic linker loads `System.loadLibrary(...)` libraries with RTLD_LOCAL,
     * so `libstrata_jni.so` resolves `strata_android_*` explicitly via `dlopen` + `dlsym`
     * against the host app's Swift shared library rather than relying on global ELF lookup.
     */
    void *handle = dlopen(so_name, RTLD_NOLOAD | RTLD_NOW);
    if (!handle) {
        handle = dlopen(so_name, RTLD_NOW);
    }
    if (!handle) {
        STRATA_LOGE("dlopen(%s) failed: %s", so_name, dlerror());
        return 0;
    }

    strata_abi_version_fn abi_fn =
        (strata_abi_version_fn)dlsym(handle, "strata_android_abi_version");
    strata_drain_batch_fn drain_fn =
        (strata_drain_batch_fn)dlsym(handle, "strata_android_drain_batch");
    strata_dispatch_event_fn dispatch_fn =
        (strata_dispatch_event_fn)dlsym(handle, "strata_android_dispatch_event");
    strata_set_color_scheme_fn color_scheme_fn =
        (strata_set_color_scheme_fn)dlsym(handle, "strata_android_set_color_scheme");
    strata_destroy_session_fn destroy_fn =
        (strata_destroy_session_fn)dlsym(handle, "strata_android_destroy_session");
    strata_set_wakeup_callback_fn wakeup_fn =
        (strata_set_wakeup_callback_fn)dlsym(handle, "strata_android_set_wakeup_callback");
    strata_string_free_fn free_fn =
        (strata_string_free_fn)dlsym(handle, "strata_android_string_free");

    if (!abi_fn || !drain_fn || !dispatch_fn || !destroy_fn || !wakeup_fn || !free_fn) {
        STRATA_LOGE("Missing required strata_android_* exports in %s", so_name);
        return 0;
    }

    g_app_lib_handle = handle;
    g_fn_abi_version = abi_fn;
    g_fn_drain_batch = drain_fn;
    g_fn_dispatch_event = dispatch_fn;
    g_fn_set_color_scheme = color_scheme_fn;
    g_fn_destroy_session = destroy_fn;
    g_fn_set_wakeup_callback = wakeup_fn;
    g_fn_string_free = free_fn;
    return 1;
}

static uint32_t call_abi_version(void) {
    return g_fn_abi_version ? g_fn_abi_version() : 0;
}

static char *call_drain_batch(uint64_t session_id) {
    return g_fn_drain_batch ? g_fn_drain_batch(session_id) : NULL;
}

static char *call_dispatch_event(uint64_t session_id, const char *event_json) {
    return g_fn_dispatch_event ? g_fn_dispatch_event(session_id, event_json) : NULL;
}

static char *call_set_color_scheme(uint64_t session_id, int32_t is_dark) {
    return g_fn_set_color_scheme ? g_fn_set_color_scheme(session_id, is_dark) : NULL;
}

static void call_destroy_session(uint64_t session_id) {
    if (g_fn_destroy_session) {
        g_fn_destroy_session(session_id);
    }
}

static void call_set_wakeup_callback(strata_android_wakeup_callback_t cb, void *userdata) {
    if (g_fn_set_wakeup_callback) {
        g_fn_set_wakeup_callback(cb, userdata);
    }
}

static void call_string_free(char *ptr) {
    if (g_fn_string_free) {
        g_fn_string_free(ptr);
    }
}

JNIEXPORT jboolean JNICALL
Java_dev_strataui_android_StrataJniBridge_nativeBindAppLibrary(
    JNIEnv *env,
    jclass clazz,
    jstring library_name
) {
    (void)clazz;
    if (!library_name) {
        return JNI_FALSE;
    }
    const char *utf8 = (*env)->GetStringUTFChars(env, library_name, NULL);
    if (!utf8) {
        return JNI_FALSE;
    }
    int ok = strata_bind_library_name(utf8);
    (*env)->ReleaseStringUTFChars(env, library_name, utf8);
    return ok ? JNI_TRUE : JNI_FALSE;
}

JNIEXPORT jlong JNICALL
Java_dev_strataui_android_StrataJniBridge_nativeCreateSession(
    JNIEnv *env,
    jclass clazz,
    jstring factory_symbol
) {
    (void)clazz;
    if (!g_app_lib_handle || !factory_symbol) {
        return 0;
    }
    const char *sym = (*env)->GetStringUTFChars(env, factory_symbol, NULL);
    if (!sym) {
        return 0;
    }
    strata_session_factory_fn factory = (strata_session_factory_fn)dlsym(g_app_lib_handle, sym);
    if (!factory) {
        STRATA_LOGE("Session factory symbol '%s' not found: %s", sym, dlerror());
        (*env)->ReleaseStringUTFChars(env, factory_symbol, sym);
        return 0;
    }
    (*env)->ReleaseStringUTFChars(env, factory_symbol, sym);
    return (jlong)factory();
}

static void strata_jni_wakeup_trampoline(void *userdata) {
    (void)userdata;
    JavaVM *vm = g_strata_jvm;
    if (!vm) {
        return;
    }

    pthread_mutex_lock(&g_strata_jni_wakeup_mutex);
    jobject runnable = g_strata_wakeup_runnable;
    jmethodID run_method = g_strata_runnable_run;
    pthread_mutex_unlock(&g_strata_jni_wakeup_mutex);

    if (!runnable || !run_method) {
        return;
    }

    JNIEnv *env = NULL;
    int did_attach = 0;
    jint status = (*vm)->GetEnv(vm, (void **)&env, JNI_VERSION_1_6);
    if (status == JNI_EDETACHED) {
        if ((*vm)->AttachCurrentThread(vm, &env, NULL) != JNI_OK || !env) {
            return;
        }
        did_attach = 1;
    } else if (status != JNI_OK || !env) {
        return;
    }

    (*env)->CallVoidMethod(env, runnable, run_method);
    if ((*env)->ExceptionCheck(env)) {
        (*env)->ExceptionClear(env);
    }

    if (did_attach) {
        (*vm)->DetachCurrentThread(vm);
    }
}

JNIEXPORT void JNICALL
Java_dev_strataui_android_StrataJniBridge_nativeSetWakeupCallback(
    JNIEnv *env,
    jobject thiz,
    jobject callback_runnable
) {
    (void)thiz;
    if (!g_strata_jvm) {
        (*env)->GetJavaVM(env, &g_strata_jvm);
    }

    // Stop any running watcher first so the trampoline cannot race with global ref cleanup.
    call_set_wakeup_callback(NULL, NULL);

    pthread_mutex_lock(&g_strata_jni_wakeup_mutex);
    if (g_strata_wakeup_runnable) {
        (*env)->DeleteGlobalRef(env, g_strata_wakeup_runnable);
        g_strata_wakeup_runnable = NULL;
        g_strata_runnable_run = NULL;
    }

    if (callback_runnable) {
        jclass cls = (*env)->GetObjectClass(env, callback_runnable);
        jmethodID run_id = cls ? (*env)->GetMethodID(env, cls, "run", "()V") : NULL;
        if (run_id) {
            g_strata_wakeup_runnable = (*env)->NewGlobalRef(env, callback_runnable);
            g_strata_runnable_run = run_id;
        }
        if (cls) {
            (*env)->DeleteLocalRef(env, cls);
        }
    }
    int active = (g_strata_wakeup_runnable != NULL);
    pthread_mutex_unlock(&g_strata_jni_wakeup_mutex);

    if (active) {
        call_set_wakeup_callback(strata_jni_wakeup_trampoline, NULL);
    }
}

#else

static uint32_t call_abi_version(void) {
    return strata_android_abi_version();
}

static char *call_drain_batch(uint64_t session_id) {
    return strata_android_drain_batch(session_id);
}

static char *call_dispatch_event(uint64_t session_id, const char *event_json) {
    return strata_android_dispatch_event(session_id, event_json);
}

static char *call_set_color_scheme(uint64_t session_id, int32_t is_dark) {
    return strata_android_set_color_scheme(session_id, is_dark);
}

static void call_destroy_session(uint64_t session_id) {
    strata_android_destroy_session(session_id);
}

static void call_string_free(char *ptr) {
    strata_android_string_free(ptr);
}

#endif

JNIEXPORT jint JNICALL
Java_dev_strataui_android_StrataJniBridge_nativeAbiVersion(
    JNIEnv *env,
    jobject thiz
) {
    (void)env;
    (void)thiz;
    return (jint)call_abi_version();
}

JNIEXPORT jstring JNICALL
Java_dev_strataui_android_StrataJniBridge_nativeDrainBatch(
    JNIEnv *env,
    jobject thiz,
    jlong session_id
) {
    (void)thiz;
    char *json = call_drain_batch((uint64_t)session_id);
    if (!json) {
        return NULL;
    }
    jstring result = (*env)->NewStringUTF(env, json);
    call_string_free(json);
    return result;
}

JNIEXPORT jstring JNICALL
Java_dev_strataui_android_StrataJniBridge_nativeDispatchEvent(
    JNIEnv *env,
    jobject thiz,
    jlong session_id,
    jstring event_json
) {
    (void)thiz;
    if (!event_json) {
        return NULL;
    }
    const char *utf8 = (*env)->GetStringUTFChars(env, event_json, NULL);
    if (!utf8) {
        return NULL;
    }
    char *diff_json = call_dispatch_event((uint64_t)session_id, utf8);
    (*env)->ReleaseStringUTFChars(env, event_json, utf8);

    if (!diff_json) {
        return NULL;
    }
    jstring result = (*env)->NewStringUTF(env, diff_json);
    call_string_free(diff_json);
    return result;
}

JNIEXPORT jstring JNICALL
Java_dev_strataui_android_StrataJniBridge_nativeSetColorScheme(
    JNIEnv *env,
    jobject thiz,
    jlong session_id,
    jboolean is_dark
) {
    (void)thiz;
    char *diff_json = call_set_color_scheme((uint64_t)session_id, is_dark ? 1 : 0);
    if (!diff_json) {
        return NULL;
    }
    jstring result = (*env)->NewStringUTF(env, diff_json);
    call_string_free(diff_json);
    return result;
}

JNIEXPORT void JNICALL
Java_dev_strataui_android_StrataJniBridge_nativeDestroySession(
    JNIEnv *env,
    jobject thiz,
    jlong session_id
) {
    (void)env;
    (void)thiz;
    call_destroy_session((uint64_t)session_id);
}
