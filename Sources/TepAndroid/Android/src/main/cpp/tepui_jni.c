#include <jni.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include "tepui_android.h"

#if defined(__ANDROID__) && !defined(TEPUI_MOCK_JNI)
#include <android/log.h>
#include <dlfcn.h>
#include <pthread.h>

#define TEPUI_LOG_TAG "TepJNI"
#define TEPUI_LOGE(...) __android_log_print(ANDROID_LOG_ERROR, TEPUI_LOG_TAG, __VA_ARGS__)

typedef uint32_t (*tepui_abi_version_fn)(void);
typedef char *(*tepui_drain_batch_fn)(uint64_t);
typedef char *(*tepui_dispatch_event_fn)(uint64_t, const char *);
typedef char *(*tepui_set_color_scheme_fn)(uint64_t, int32_t);
typedef char *(*tepui_set_size_class_fn)(uint64_t, int32_t, int32_t);
typedef char *(*tepui_set_viewport_size_fn)(uint64_t, double, double);
typedef void (*tepui_destroy_session_fn)(uint64_t);
typedef void (*tepui_set_wakeup_callback_fn)(tepui_android_wakeup_callback_t, void *);
typedef void (*tepui_string_free_fn)(char *);
typedef uint64_t (*tepui_session_factory_fn)(void);

static void *g_app_lib_handle = NULL;
static tepui_abi_version_fn g_fn_abi_version = NULL;
static tepui_drain_batch_fn g_fn_drain_batch = NULL;
static tepui_dispatch_event_fn g_fn_dispatch_event = NULL;
static tepui_set_color_scheme_fn g_fn_set_color_scheme = NULL;
static tepui_set_size_class_fn g_fn_set_size_class = NULL;
static tepui_set_viewport_size_fn g_fn_set_viewport_size = NULL;
static tepui_destroy_session_fn g_fn_destroy_session = NULL;
static tepui_set_wakeup_callback_fn g_fn_set_wakeup_callback = NULL;
static tepui_string_free_fn g_fn_string_free = NULL;

static JavaVM *g_tepui_jvm = NULL;
static pthread_mutex_t g_tepui_jni_wakeup_mutex = PTHREAD_MUTEX_INITIALIZER;
static jobject g_tepui_wakeup_runnable = NULL;
static jmethodID g_tepui_runnable_run = NULL;

JNIEXPORT jint JNICALL JNI_OnLoad(JavaVM *vm, void *reserved) {
    (void)reserved;
    g_tepui_jvm = vm;
    return JNI_VERSION_1_6;
}

static int tepui_bind_library_name(const char *lib_name) {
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
     * so `libtepui_jni.so` resolves `tepui_android_*` explicitly via `dlopen` + `dlsym`
     * against the host app's Swift shared library rather than relying on global ELF lookup.
     */
    void *handle = dlopen(so_name, RTLD_NOLOAD | RTLD_NOW);
    if (!handle) {
        handle = dlopen(so_name, RTLD_NOW);
    }
    if (!handle) {
        TEPUI_LOGE("dlopen(%s) failed: %s", so_name, dlerror());
        return 0;
    }

    tepui_abi_version_fn abi_fn =
        (tepui_abi_version_fn)dlsym(handle, "tepui_android_abi_version");
    tepui_drain_batch_fn drain_fn =
        (tepui_drain_batch_fn)dlsym(handle, "tepui_android_drain_batch");
    tepui_dispatch_event_fn dispatch_fn =
        (tepui_dispatch_event_fn)dlsym(handle, "tepui_android_dispatch_event");
    tepui_set_color_scheme_fn color_scheme_fn =
        (tepui_set_color_scheme_fn)dlsym(handle, "tepui_android_set_color_scheme");
    tepui_set_size_class_fn size_class_fn =
        (tepui_set_size_class_fn)dlsym(handle, "tepui_android_set_size_class");
    tepui_set_viewport_size_fn viewport_size_fn =
        (tepui_set_viewport_size_fn)dlsym(handle, "tepui_android_set_viewport_size");
    tepui_destroy_session_fn destroy_fn =
        (tepui_destroy_session_fn)dlsym(handle, "tepui_android_destroy_session");
    tepui_set_wakeup_callback_fn wakeup_fn =
        (tepui_set_wakeup_callback_fn)dlsym(handle, "tepui_android_set_wakeup_callback");
    tepui_string_free_fn free_fn =
        (tepui_string_free_fn)dlsym(handle, "tepui_android_string_free");

    if (!abi_fn || !drain_fn || !dispatch_fn || !destroy_fn || !wakeup_fn || !free_fn) {
        TEPUI_LOGE("Missing required tepui_android_* exports in %s", so_name);
        return 0;
    }

    g_app_lib_handle = handle;
    g_fn_abi_version = abi_fn;
    g_fn_drain_batch = drain_fn;
    g_fn_dispatch_event = dispatch_fn;
    g_fn_set_color_scheme = color_scheme_fn;
    g_fn_set_size_class = size_class_fn;
    g_fn_set_viewport_size = viewport_size_fn;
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

static char *call_set_size_class(uint64_t session_id, int32_t horizontal_regular, int32_t vertical_regular) {
    return g_fn_set_size_class ? g_fn_set_size_class(session_id, horizontal_regular, vertical_regular) : NULL;
}

static char *call_set_viewport_size(uint64_t session_id, double width, double height) {
    return g_fn_set_viewport_size ? g_fn_set_viewport_size(session_id, width, height) : NULL;
}

static void call_destroy_session(uint64_t session_id) {
    if (g_fn_destroy_session) {
        g_fn_destroy_session(session_id);
    }
}

static void call_set_wakeup_callback(tepui_android_wakeup_callback_t cb, void *userdata) {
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
Java_dev_tepui_android_TepJniBridge_nativeBindAppLibrary(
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
    int ok = tepui_bind_library_name(utf8);
    (*env)->ReleaseStringUTFChars(env, library_name, utf8);
    return ok ? JNI_TRUE : JNI_FALSE;
}

JNIEXPORT jlong JNICALL
Java_dev_tepui_android_TepJniBridge_nativeCreateSession(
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
    tepui_session_factory_fn factory = (tepui_session_factory_fn)dlsym(g_app_lib_handle, sym);
    if (!factory) {
        TEPUI_LOGE("Session factory symbol '%s' not found: %s", sym, dlerror());
        (*env)->ReleaseStringUTFChars(env, factory_symbol, sym);
        return 0;
    }
    (*env)->ReleaseStringUTFChars(env, factory_symbol, sym);
    return (jlong)factory();
}

static void tepui_jni_wakeup_trampoline(void *userdata) {
    (void)userdata;
    JavaVM *vm = g_tepui_jvm;
    if (!vm) {
        return;
    }

    pthread_mutex_lock(&g_tepui_jni_wakeup_mutex);
    jobject runnable = g_tepui_wakeup_runnable;
    jmethodID run_method = g_tepui_runnable_run;
    pthread_mutex_unlock(&g_tepui_jni_wakeup_mutex);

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
Java_dev_tepui_android_TepJniBridge_nativeSetWakeupCallback(
    JNIEnv *env,
    jobject thiz,
    jobject callback_runnable
) {
    (void)thiz;
    if (!g_tepui_jvm) {
        (*env)->GetJavaVM(env, &g_tepui_jvm);
    }

    // Stop any running watcher first so the trampoline cannot race with global ref cleanup.
    call_set_wakeup_callback(NULL, NULL);

    pthread_mutex_lock(&g_tepui_jni_wakeup_mutex);
    if (g_tepui_wakeup_runnable) {
        (*env)->DeleteGlobalRef(env, g_tepui_wakeup_runnable);
        g_tepui_wakeup_runnable = NULL;
        g_tepui_runnable_run = NULL;
    }

    if (callback_runnable) {
        jclass cls = (*env)->GetObjectClass(env, callback_runnable);
        jmethodID run_id = cls ? (*env)->GetMethodID(env, cls, "run", "()V") : NULL;
        if (run_id) {
            g_tepui_wakeup_runnable = (*env)->NewGlobalRef(env, callback_runnable);
            g_tepui_runnable_run = run_id;
        }
        if (cls) {
            (*env)->DeleteLocalRef(env, cls);
        }
    }
    int active = (g_tepui_wakeup_runnable != NULL);
    pthread_mutex_unlock(&g_tepui_jni_wakeup_mutex);

    if (active) {
        call_set_wakeup_callback(tepui_jni_wakeup_trampoline, NULL);
    }
}

#else

static uint32_t call_abi_version(void) {
    return tepui_android_abi_version();
}

static char *call_drain_batch(uint64_t session_id) {
    return tepui_android_drain_batch(session_id);
}

static char *call_dispatch_event(uint64_t session_id, const char *event_json) {
    return tepui_android_dispatch_event(session_id, event_json);
}

static char *call_set_color_scheme(uint64_t session_id, int32_t is_dark) {
    return tepui_android_set_color_scheme(session_id, is_dark);
}

static char *call_set_size_class(uint64_t session_id, int32_t horizontal_regular, int32_t vertical_regular) {
    return tepui_android_set_size_class(session_id, horizontal_regular, vertical_regular);
}

static char *call_set_viewport_size(uint64_t session_id, double width, double height) {
    return tepui_android_set_viewport_size(session_id, width, height);
}

static void call_destroy_session(uint64_t session_id) {
    tepui_android_destroy_session(session_id);
}

static void call_string_free(char *ptr) {
    tepui_android_string_free(ptr);
}

#endif

JNIEXPORT jint JNICALL
Java_dev_tepui_android_TepJniBridge_nativeAbiVersion(
    JNIEnv *env,
    jobject thiz
) {
    (void)env;
    (void)thiz;
    return (jint)call_abi_version();
}

JNIEXPORT jstring JNICALL
Java_dev_tepui_android_TepJniBridge_nativeDrainBatch(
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
Java_dev_tepui_android_TepJniBridge_nativeDispatchEvent(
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
Java_dev_tepui_android_TepJniBridge_nativeSetColorScheme(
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

JNIEXPORT jstring JNICALL
Java_dev_tepui_android_TepJniBridge_nativeSetSizeClass(
    JNIEnv *env,
    jobject thiz,
    jlong session_id,
    jboolean horizontal_regular,
    jboolean vertical_regular
) {
    (void)thiz;
    char *diff_json = call_set_size_class(
        (uint64_t)session_id,
        horizontal_regular ? 1 : 0,
        vertical_regular ? 1 : 0
    );
    if (!diff_json) {
        return NULL;
    }
    jstring result = (*env)->NewStringUTF(env, diff_json);
    call_string_free(diff_json);
    return result;
}

JNIEXPORT jstring JNICALL
Java_dev_tepui_android_TepJniBridge_nativeSetViewportSize(
    JNIEnv *env,
    jobject thiz,
    jlong session_id,
    jdouble width,
    jdouble height
) {
    (void)thiz;
    char *diff_json = call_set_viewport_size((uint64_t)session_id, (double)width, (double)height);
    if (!diff_json) {
        return NULL;
    }
    jstring result = (*env)->NewStringUTF(env, diff_json);
    call_string_free(diff_json);
    return result;
}

JNIEXPORT void JNICALL
Java_dev_tepui_android_TepJniBridge_nativeDestroySession(
    JNIEnv *env,
    jobject thiz,
    jlong session_id
) {
    (void)env;
    (void)thiz;
    call_destroy_session((uint64_t)session_id);
}
