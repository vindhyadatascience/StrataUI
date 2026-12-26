#include <jni.h>
#ifdef __ANDROID__
#include <android/native_window_jni.h>
#endif
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "tepui_android.h"

/*
 * Standard UTF-8 <-> UTF-16 JNI string helpers.
 *
 * JNI's `NewStringUTF` / `GetStringUTFChars` speak Java Modified UTF-8 (CESU-8 surrogate pairs),
 * NOT RFC 3629 UTF-8. Passing 4-byte UTF-8 characters (emojis, supplementary Unicode planes) from
 * Swift directly into `NewStringUTF` aborts under Android CheckJNI or corrupts text in release.
 * Converting explicitly to/from UTF-16 (`NewString` / `GetStringChars`) guarantees lossless
 * Unicode round-tripping across Swift and Kotlin/Compose.
 */
static jstring tepui_utf8_to_jstring(JNIEnv *env, const char *utf8) {
    if (!utf8) {
        return NULL;
    }
    size_t byte_len = strlen(utf8);
    if (byte_len == 0) {
        const jchar empty = 0;
        return (*env)->NewString(env, &empty, 0);
    }

    jchar *utf16 = (jchar *)malloc(byte_len * sizeof(jchar));
    if (!utf16) {
        return NULL;
    }

    const unsigned char *src = (const unsigned char *)utf8;
    size_t i = 0;
    size_t out = 0;
    while (i < byte_len) {
        uint32_t cp = 0xFFFDu;
        unsigned char b0 = src[i];
        if (b0 < 0x80u) {
            cp = b0;
            i += 1;
        } else if ((b0 & 0xE0u) == 0xC0u && i + 1 < byte_len) {
            unsigned char b1 = src[i + 1];
            if ((b1 & 0xC0u) == 0x80u) {
                uint32_t v = ((uint32_t)(b0 & 0x1Fu) << 6) | (uint32_t)(b1 & 0x3Fu);
                if (v >= 0x80u) {
                    cp = v;
                    i += 2;
                } else {
                    i += 1;
                }
            } else {
                i += 1;
            }
        } else if ((b0 & 0xF0u) == 0xE0u && i + 2 < byte_len) {
            unsigned char b1 = src[i + 1];
            unsigned char b2 = src[i + 2];
            if ((b1 & 0xC0u) == 0x80u && (b2 & 0xC0u) == 0x80u) {
                uint32_t v = ((uint32_t)(b0 & 0x0Fu) << 12)
                    | ((uint32_t)(b1 & 0x3Fu) << 6)
                    | (uint32_t)(b2 & 0x3Fu);
                if (v >= 0x800u && !(v >= 0xD800u && v <= 0xDFFFu)) {
                    cp = v;
                    i += 3;
                } else {
                    i += 1;
                }
            } else {
                i += 1;
            }
        } else if ((b0 & 0xF8u) == 0xF0u && i + 3 < byte_len) {
            unsigned char b1 = src[i + 1];
            unsigned char b2 = src[i + 2];
            unsigned char b3 = src[i + 3];
            if ((b1 & 0xC0u) == 0x80u && (b2 & 0xC0u) == 0x80u && (b3 & 0xC0u) == 0x80u) {
                uint32_t v = ((uint32_t)(b0 & 0x07u) << 18)
                    | ((uint32_t)(b1 & 0x3Fu) << 12)
                    | ((uint32_t)(b2 & 0x3Fu) << 6)
                    | (uint32_t)(b3 & 0x3Fu);
                if (v >= 0x10000u && v <= 0x10FFFFu) {
                    cp = v;
                    i += 4;
                } else {
                    i += 1;
                }
            } else {
                i += 1;
            }
        } else {
            i += 1;
        }

        if (cp <= 0xFFFFu) {
            utf16[out++] = (jchar)cp;
        } else {
            uint32_t adj = cp - 0x10000u;
            utf16[out++] = (jchar)(0xD800u + (adj >> 10));
            utf16[out++] = (jchar)(0xDC00u + (adj & 0x3FFu));
        }
    }

    jstring result = (*env)->NewString(env, utf16, (jsize)out);
    free(utf16);
    return result;
}

static char *tepui_jstring_to_utf8(JNIEnv *env, jstring str) {
    if (!str) {
        return NULL;
    }
    jsize utf16_len = (*env)->GetStringLength(env, str);
    const jchar *chars = (*env)->GetStringChars(env, str, NULL);
    if (!chars) {
        return NULL;
    }

    size_t max_bytes = (size_t)utf16_len * 3u + 1u;
    unsigned char *buf = (unsigned char *)malloc(max_bytes);
    if (!buf) {
        (*env)->ReleaseStringChars(env, str, chars);
        return NULL;
    }

    size_t out = 0;
    for (jsize i = 0; i < utf16_len; ++i) {
        uint32_t cp = chars[i];
        if (cp >= 0xD800u && cp <= 0xDBFFu && (i + 1) < utf16_len) {
            uint32_t low = chars[i + 1];
            if (low >= 0xDC00u && low <= 0xDFFFu) {
                cp = 0x10000u + (((cp - 0xD800u) << 10) | (low - 0xDC00u));
                ++i;
            } else {
                cp = 0xFFFDu;
            }
        } else if (cp >= 0xD800u && cp <= 0xDFFFu) {
            cp = 0xFFFDu;
        }

        if (cp < 0x80u) {
            buf[out++] = (unsigned char)cp;
        } else if (cp < 0x800u) {
            buf[out++] = (unsigned char)(0xC0u | (cp >> 6));
            buf[out++] = (unsigned char)(0x80u | (cp & 0x3Fu));
        } else if (cp <= 0xFFFFu) {
            buf[out++] = (unsigned char)(0xE0u | (cp >> 12));
            buf[out++] = (unsigned char)(0x80u | ((cp >> 6) & 0x3Fu));
            buf[out++] = (unsigned char)(0x80u | (cp & 0x3Fu));
        } else {
            buf[out++] = (unsigned char)(0xF0u | (cp >> 18));
            buf[out++] = (unsigned char)(0x80u | ((cp >> 12) & 0x3Fu));
            buf[out++] = (unsigned char)(0x80u | ((cp >> 6) & 0x3Fu));
            buf[out++] = (unsigned char)(0x80u | (cp & 0x3Fu));
        }
    }
    buf[out] = '\0';
    (*env)->ReleaseStringChars(env, str, chars);
    return (char *)buf;
}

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
typedef char *(*tepui_set_scene_phase_fn)(uint64_t, int32_t);
typedef void (*tepui_restore_scene_fn)(const char *);
typedef void (*tepui_prepare_window_fn)(const char *, const char *, int32_t);
typedef void (*tepui_set_clipboard_reader_fn)(tepui_android_clipboard_reader_t);
typedef void (*tepui_set_text_measurer_fn)(tepui_android_text_measurer_t);
typedef void (*tepui_set_picture_drawer_fn)(tepui_android_picture_drawer_t);
typedef void (*tepui_destroy_session_fn)(uint64_t);
typedef void (*tepui_set_wakeup_callback_fn)(tepui_android_wakeup_callback_t, void *);
typedef char *(*tepui_deliver_open_url_fn)(uint64_t, const char *);
typedef void (*tepui_set_open_url_callback_fn)(tepui_android_open_url_callback_t, void *);
typedef void (*tepui_string_free_fn)(char *);
typedef uint64_t (*tepui_session_factory_fn)(void);
typedef void (*tepui_void_fn)(void);

static void *g_app_lib_handle = NULL;
static char g_bound_so_name[256] = {0};
static tepui_abi_version_fn g_fn_abi_version = NULL;
static tepui_drain_batch_fn g_fn_drain_batch = NULL;
static tepui_dispatch_event_fn g_fn_dispatch_event = NULL;
static tepui_set_color_scheme_fn g_fn_set_color_scheme = NULL;
static tepui_set_size_class_fn g_fn_set_size_class = NULL;
static tepui_set_viewport_size_fn g_fn_set_viewport_size = NULL;
static tepui_set_scene_phase_fn g_fn_set_scene_phase = NULL;
static tepui_set_scene_phase_fn g_fn_set_accessibility = NULL;
static tepui_restore_scene_fn g_fn_restore_scene = NULL;
static tepui_prepare_window_fn g_fn_prepare_window = NULL;
static tepui_destroy_session_fn g_fn_destroy_session = NULL;
static tepui_set_wakeup_callback_fn g_fn_set_wakeup_callback = NULL;
static tepui_deliver_open_url_fn g_fn_deliver_open_url = NULL;
static tepui_set_open_url_callback_fn g_fn_set_open_url_callback = NULL;
static tepui_string_free_fn g_fn_string_free = NULL;

static JavaVM *g_tepui_jvm = NULL;
static pthread_mutex_t g_tepui_jni_wakeup_mutex = PTHREAD_MUTEX_INITIALIZER;
static jobject g_tepui_wakeup_runnable = NULL;
static jmethodID g_tepui_runnable_run = NULL;
static jclass g_tepui_bridge_class = NULL;
static jmethodID g_tepui_read_clipboard = NULL;
static jmethodID g_tepui_draw_picture = NULL;
static jmethodID g_tepui_measure_text = NULL;
static pthread_mutex_t g_tepui_jni_open_url_mutex = PTHREAD_MUTEX_INITIALIZER;
static jobject g_tepui_open_url_listener = NULL;
static jmethodID g_tepui_open_url_method = NULL;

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

    if (g_app_lib_handle != NULL && strcmp(g_bound_so_name, so_name) == 0) {
        return 1;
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
    tepui_deliver_open_url_fn deliver_url_fn =
        (tepui_deliver_open_url_fn)dlsym(handle, "tepui_android_deliver_open_url");
    tepui_set_open_url_callback_fn open_url_cb_fn =
        (tepui_set_open_url_callback_fn)dlsym(handle, "tepui_android_set_open_url_callback");
    tepui_string_free_fn free_fn =
        (tepui_string_free_fn)dlsym(handle, "tepui_android_string_free");

    if (!abi_fn || !drain_fn || !dispatch_fn || !destroy_fn || !wakeup_fn || !free_fn) {
        TEPUI_LOGE("Missing required tepui_android_* exports in %s", so_name);
        return 0;
    }

    g_app_lib_handle = handle;
    snprintf(g_bound_so_name, sizeof(g_bound_so_name), "%s", so_name);
    g_fn_abi_version = abi_fn;
    g_fn_drain_batch = drain_fn;
    g_fn_dispatch_event = dispatch_fn;
    g_fn_set_color_scheme = color_scheme_fn;
    g_fn_set_size_class = size_class_fn;
    g_fn_set_viewport_size = viewport_size_fn;
    g_fn_set_scene_phase = (tepui_set_scene_phase_fn)dlsym(handle, "tepui_android_set_scene_phase");
    g_fn_set_accessibility = (tepui_set_scene_phase_fn)dlsym(handle, "tepui_android_set_accessibility");
    g_fn_restore_scene = (tepui_restore_scene_fn)dlsym(handle, "tepui_android_restore_scene");
    g_fn_prepare_window = (tepui_prepare_window_fn)dlsym(handle, "tepui_android_prepare_window");
    g_fn_destroy_session = destroy_fn;
    g_fn_set_wakeup_callback = wakeup_fn;
    g_fn_deliver_open_url = deliver_url_fn;
    g_fn_set_open_url_callback = open_url_cb_fn;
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

static char *call_set_scene_phase(uint64_t session_id, int32_t phase) {
    return g_fn_set_scene_phase ? g_fn_set_scene_phase(session_id, phase) : NULL;
}

static char *call_set_accessibility(uint64_t session_id, int32_t settings) {
    return g_fn_set_accessibility ? g_fn_set_accessibility(session_id, settings) : NULL;
}

static void call_restore_scene(const char *values) {
    if (g_fn_restore_scene) g_fn_restore_scene(values);
}

static void call_prepare_window(const char *scene, const char *value, int32_t opens_windows) {
    if (g_fn_prepare_window) g_fn_prepare_window(scene, value, opens_windows);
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

static char *call_deliver_open_url(uint64_t session_id, const char *url_utf8) {
    return g_fn_deliver_open_url ? g_fn_deliver_open_url(session_id, url_utf8) : NULL;
}

static void call_set_open_url_callback(tepui_android_open_url_callback_t cb, void *userdata) {
    if (g_fn_set_open_url_callback) {
        g_fn_set_open_url_callback(cb, userdata);
    }
}

static void call_string_free(char *ptr) {
    if (g_fn_string_free) {
        g_fn_string_free(ptr);
    }
}

static char *tepui_read_clipboard(int32_t what) {
    JNIEnv *env = NULL;
    if (!g_tepui_jvm || (*g_tepui_jvm)->GetEnv(g_tepui_jvm, (void **)&env, JNI_VERSION_1_6) != JNI_OK) {
        return NULL;
    }
    jstring text = (jstring)(*env)->CallStaticObjectMethod(
        env, g_tepui_bridge_class, g_tepui_read_clipboard, (jint)what);
    if ((*env)->ExceptionCheck(env)) {
        (*env)->ExceptionClear(env);
        return NULL;
    }
    char *utf8 = tepui_jstring_to_utf8(env, text);
    if (text) {
        (*env)->DeleteLocalRef(env, text);
    }
    return utf8;
}

static void tepui_connect_clipboard(JNIEnv *env, jclass bridge) {
    tepui_set_clipboard_reader_fn set_reader =
        (tepui_set_clipboard_reader_fn)dlsym(g_app_lib_handle, "tepui_android_set_clipboard_reader");
    if (!set_reader) {
        return;
    }
    if (!g_tepui_bridge_class) {
        g_tepui_read_clipboard = (*env)->GetStaticMethodID(env, bridge, "readClipboard", "(I)Ljava/lang/String;");
        if (!g_tepui_read_clipboard) {
            (*env)->ExceptionClear(env);
            return;
        }
        g_tepui_bridge_class = (jclass)(*env)->NewGlobalRef(env, bridge);
    }
    set_reader(tepui_read_clipboard);
}

/* As bytes, since JNI's own strings aren't UTF-8. */
static char *tepui_measure_text(const char *text) {
    JNIEnv *env = NULL;
    if (!g_tepui_jvm || (*g_tepui_jvm)->GetEnv(g_tepui_jvm, (void **)&env, JNI_VERSION_1_6) != JNI_OK) {
        return NULL;
    }
    jsize length = (jsize)strlen(text);
    jbyteArray bytes = (*env)->NewByteArray(env, length);
    if (!bytes) {
        (*env)->ExceptionClear(env);
        return NULL;
    }
    (*env)->SetByteArrayRegion(env, bytes, 0, length, (const jbyte *)text);
    jbyteArray answer = (jbyteArray)(*env)->CallStaticObjectMethod(env, g_tepui_bridge_class, g_tepui_measure_text, bytes);
    (*env)->DeleteLocalRef(env, bytes);
    if ((*env)->ExceptionCheck(env)) {
        (*env)->ExceptionDescribe(env);
        (*env)->ExceptionClear(env);
        return NULL;
    }
    if (!answer) {
        return NULL;
    }
    length = (*env)->GetArrayLength(env, answer);
    char *layout = malloc((size_t)length + 1);
    if (layout) {
        (*env)->GetByteArrayRegion(env, answer, 0, length, (jbyte *)layout);
        layout[length] = 0;
    }
    (*env)->DeleteLocalRef(env, answer);
    return layout;
}

static void tepui_connect_text_measurer(JNIEnv *env, jclass bridge) {
    tepui_set_text_measurer_fn set_measurer =
        (tepui_set_text_measurer_fn)dlsym(g_app_lib_handle, "tepui_android_set_text_measurer");
    if (!set_measurer || !g_tepui_bridge_class) {
        return;
    }
    g_tepui_measure_text = (*env)->GetStaticMethodID(env, bridge, "measureText", "([B)[B");
    if (!g_tepui_measure_text) {
        (*env)->ExceptionClear(env);
        return;
    }
    set_measurer(tepui_measure_text);
}

/* The bytes are the width and the height, 4 bytes each with the lowest first, and then the pixels. */
static uint8_t *tepui_draw_picture(
    uint64_t session_id, double width, double height, double scale, int32_t *pixel_width, int32_t *pixel_height
) {
    JNIEnv *env = NULL;
    if (!g_tepui_jvm || (*g_tepui_jvm)->GetEnv(g_tepui_jvm, (void **)&env, JNI_VERSION_1_6) != JNI_OK) {
        return NULL;
    }
    jbyteArray bytes = (jbyteArray)(*env)->CallStaticObjectMethod(
        env, g_tepui_bridge_class, g_tepui_draw_picture, (jlong)session_id, width, height, scale);
    if ((*env)->ExceptionCheck(env)) {
        (*env)->ExceptionDescribe(env);
        (*env)->ExceptionClear(env);
        return NULL;
    }
    if (!bytes) {
        return NULL;
    }
    uint8_t *pixels = NULL;
    jsize length = (*env)->GetArrayLength(env, bytes);
    uint8_t size[8];
    if (length > 8) {
        (*env)->GetByteArrayRegion(env, bytes, 0, 8, (jbyte *)size);
        int32_t w = size[0] | size[1] << 8 | size[2] << 16 | size[3] << 24;
        int32_t h = size[4] | size[5] << 8 | size[6] << 16 | size[7] << 24;
        if (w > 0 && h > 0 && (int64_t)w * h * 4 == length - 8 && (pixels = malloc((size_t)length - 8))) {
            (*env)->GetByteArrayRegion(env, bytes, 8, length - 8, (jbyte *)pixels);
            *pixel_width = w;
            *pixel_height = h;
        }
    }
    (*env)->DeleteLocalRef(env, bytes);
    return pixels;
}

static void tepui_connect_pictures(JNIEnv *env, jclass bridge) {
    tepui_set_picture_drawer_fn set_drawer =
        (tepui_set_picture_drawer_fn)dlsym(g_app_lib_handle, "tepui_android_set_picture_drawer");
    if (!set_drawer || !g_tepui_bridge_class) {
        return;
    }
    g_tepui_draw_picture = (*env)->GetStaticMethodID(env, bridge, "drawPicture", "(JDDD)[B");
    if (!g_tepui_draw_picture) {
        (*env)->ExceptionClear(env);
        return;
    }
    set_drawer(tepui_draw_picture);
}

JNIEXPORT jboolean JNICALL
Java_dev_tepui_android_TepJniBridge_nativeBindAppLibrary(
    JNIEnv *env,
    jclass clazz,
    jstring library_name
) {
    if (!library_name) {
        return JNI_FALSE;
    }
    const char *utf8 = (*env)->GetStringUTFChars(env, library_name, NULL);
    if (!utf8) {
        return JNI_FALSE;
    }
    int ok = tepui_bind_library_name(utf8);
    (*env)->ReleaseStringUTFChars(env, library_name, utf8);
    if (ok) {
        tepui_connect_clipboard(env, clazz);
        tepui_connect_pictures(env, clazz);
        tepui_connect_text_measurer(env, clazz);
    }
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

/*
 * A renderer in the app's Swift library that draws on a surface has these. `tepui_surface_start`
 * gets an ANativeWindow, which it must release, and returns what the other two take.
 */
typedef int64_t (*tepui_surface_start_fn)(int64_t content, void *window);
typedef void (*tepui_surface_fn)(int64_t surface);

JNIEXPORT jlong JNICALL
Java_dev_tepui_android_TepJniBridge_nativeStartSurface(
    JNIEnv *env,
    jclass clazz,
    jlong content,
    jobject surface
) {
    (void)clazz;
#ifdef __ANDROID__
    tepui_surface_start_fn start =
        g_app_lib_handle ? (tepui_surface_start_fn)dlsym(g_app_lib_handle, "tepui_surface_start") : NULL;
    if (!start) {
        TEPUI_LOGE("The app's library has no tepui_surface_start");
        return 0;
    }
    ANativeWindow *window = ANativeWindow_fromSurface(env, surface);
    return window ? (jlong)start((int64_t)content, window) : 0;
#else
    (void)env;
    (void)content;
    (void)surface;
    return 0;
#endif
}

/* `stops`: Android takes the window away afterwards. Otherwise its size has changed. */
JNIEXPORT void JNICALL
Java_dev_tepui_android_TepJniBridge_nativeSurfaceEvent(
    JNIEnv *env,
    jclass clazz,
    jlong surface,
    jboolean stops
) {
    (void)env;
    (void)clazz;
    if (!g_app_lib_handle || !surface) {
        return;
    }
    tepui_surface_fn fn =
        (tepui_surface_fn)dlsym(g_app_lib_handle, stops ? "tepui_surface_stop" : "tepui_surface_resize");
    if (fn) {
        fn((int64_t)surface);
    }
}

JNIEXPORT jboolean JNICALL
Java_dev_tepui_android_TepJniBridge_nativeInvokeVoid(
    JNIEnv *env,
    jclass clazz,
    jstring symbol_name
) {
    (void)clazz;
    if (!g_app_lib_handle || !symbol_name) {
        return JNI_FALSE;
    }
    const char *sym = (*env)->GetStringUTFChars(env, symbol_name, NULL);
    if (!sym) {
        return JNI_FALSE;
    }
    tepui_void_fn fn = (tepui_void_fn)dlsym(g_app_lib_handle, sym);
    (*env)->ReleaseStringUTFChars(env, symbol_name, sym);
    if (!fn) {
        return JNI_FALSE;
    }
    fn();
    return JNI_TRUE;
}

static void tepui_jni_wakeup_trampoline(void *userdata) {
    (void)userdata;
    JavaVM *vm = g_tepui_jvm;
    if (!vm) {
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

    pthread_mutex_lock(&g_tepui_jni_wakeup_mutex);
    jobject local_runnable = g_tepui_wakeup_runnable
        ? (*env)->NewLocalRef(env, g_tepui_wakeup_runnable)
        : NULL;
    jmethodID run_method = g_tepui_runnable_run;
    pthread_mutex_unlock(&g_tepui_jni_wakeup_mutex);

    if (local_runnable && run_method) {
        (*env)->CallVoidMethod(env, local_runnable, run_method);
        if ((*env)->ExceptionCheck(env)) {
            (*env)->ExceptionClear(env);
        }
    }
    if (local_runnable) {
        (*env)->DeleteLocalRef(env, local_runnable);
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

static void tepui_jni_open_url_trampoline(const char *url_utf8, void *userdata) {
    (void)userdata;
    JavaVM *vm = g_tepui_jvm;
    if (!vm || !url_utf8) {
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

    pthread_mutex_lock(&g_tepui_jni_open_url_mutex);
    jobject local_listener = g_tepui_open_url_listener
        ? (*env)->NewLocalRef(env, g_tepui_open_url_listener)
        : NULL;
    jmethodID open_method = g_tepui_open_url_method;
    pthread_mutex_unlock(&g_tepui_jni_open_url_mutex);

    if (local_listener && open_method) {
        jstring jurl = tepui_utf8_to_jstring(env, url_utf8);
        if (jurl) {
            (*env)->CallVoidMethod(env, local_listener, open_method, jurl);
            if ((*env)->ExceptionCheck(env)) {
                (*env)->ExceptionClear(env);
            }
            (*env)->DeleteLocalRef(env, jurl);
        }
    }
    if (local_listener) {
        (*env)->DeleteLocalRef(env, local_listener);
    }

    if (did_attach) {
        (*vm)->DetachCurrentThread(vm);
    }
}

JNIEXPORT void JNICALL
Java_dev_tepui_android_TepJniBridge_nativeSetOpenUrlCallback(
    JNIEnv *env,
    jobject thiz,
    jobject listener
) {
    (void)thiz;
    if (!g_tepui_jvm) {
        (*env)->GetJavaVM(env, &g_tepui_jvm);
    }

    call_set_open_url_callback(NULL, NULL);

    pthread_mutex_lock(&g_tepui_jni_open_url_mutex);
    if (g_tepui_open_url_listener) {
        (*env)->DeleteGlobalRef(env, g_tepui_open_url_listener);
        g_tepui_open_url_listener = NULL;
        g_tepui_open_url_method = NULL;
    }

    if (listener) {
        jclass cls = (*env)->GetObjectClass(env, listener);
        jmethodID mid = cls ? (*env)->GetMethodID(env, cls, "onOpenUrl", "(Ljava/lang/String;)V") : NULL;
        if (mid) {
            g_tepui_open_url_listener = (*env)->NewGlobalRef(env, listener);
            g_tepui_open_url_method = mid;
        }
        if (cls) {
            (*env)->DeleteLocalRef(env, cls);
        }
    }
    int active = (g_tepui_open_url_listener != NULL);
    pthread_mutex_unlock(&g_tepui_jni_open_url_mutex);

    if (active) {
        call_set_open_url_callback(tepui_jni_open_url_trampoline, NULL);
    }
}

#else

static char *call_deliver_open_url(uint64_t session_id, const char *url_utf8) {
    return tepui_android_deliver_open_url(session_id, url_utf8);
}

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

static char *call_set_scene_phase(uint64_t session_id, int32_t phase) {
    return tepui_android_set_scene_phase(session_id, phase);
}

static char *call_set_accessibility(uint64_t session_id, int32_t settings) {
    return tepui_android_set_accessibility(session_id, settings);
}

static void call_restore_scene(const char *values) {
    tepui_android_restore_scene(values);
}

static void call_prepare_window(const char *scene, const char *value, int32_t opens_windows) {
    tepui_android_prepare_window(scene, value, opens_windows);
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
    jstring result = tepui_utf8_to_jstring(env, json);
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
    char *utf8 = tepui_jstring_to_utf8(env, event_json);
    if (!utf8) {
        return NULL;
    }
    char *diff_json = call_dispatch_event((uint64_t)session_id, utf8);
    free(utf8);

    if (!diff_json) {
        return NULL;
    }
    jstring result = tepui_utf8_to_jstring(env, diff_json);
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
    jstring result = tepui_utf8_to_jstring(env, diff_json);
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
    jstring result = tepui_utf8_to_jstring(env, diff_json);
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
    jstring result = tepui_utf8_to_jstring(env, diff_json);
    call_string_free(diff_json);
    return result;
}

JNIEXPORT jstring JNICALL
Java_dev_tepui_android_TepJniBridge_nativeDeliverOpenUrl(
    JNIEnv *env,
    jobject thiz,
    jlong session_id,
    jstring url
) {
    (void)thiz;
    if (!url) {
        return NULL;
    }
    char *utf8 = tepui_jstring_to_utf8(env, url);
    if (!utf8) {
        return NULL;
    }
    char *diff_json = call_deliver_open_url((uint64_t)session_id, utf8);
    free(utf8);
    if (!diff_json) {
        return NULL;
    }
    jstring result = tepui_utf8_to_jstring(env, diff_json);
    call_string_free(diff_json);
    return result;
}

JNIEXPORT jstring JNICALL
Java_dev_tepui_android_TepJniBridge_nativeSetAccessibility(
    JNIEnv *env,
    jobject thiz,
    jlong session_id,
    jint settings
) {
    (void)thiz;
    char *diff_json = call_set_accessibility((uint64_t)session_id, (int32_t)settings);
    if (!diff_json) {
        return NULL;
    }
    jstring result = tepui_utf8_to_jstring(env, diff_json);
    call_string_free(diff_json);
    return result;
}

JNIEXPORT jstring JNICALL
Java_dev_tepui_android_TepJniBridge_nativeSetScenePhase(
    JNIEnv *env,
    jobject thiz,
    jlong session_id,
    jint phase
) {
    (void)thiz;
    char *diff_json = call_set_scene_phase((uint64_t)session_id, (int32_t)phase);
    if (!diff_json) {
        return NULL;
    }
    jstring result = tepui_utf8_to_jstring(env, diff_json);
    call_string_free(diff_json);
    return result;
}

JNIEXPORT void JNICALL
Java_dev_tepui_android_TepJniBridge_nativeRestoreScene(
    JNIEnv *env,
    jclass clazz,
    jstring values
) {
    (void)clazz;
    char *utf8 = values ? tepui_jstring_to_utf8(env, values) : NULL;
    if (utf8) {
        call_restore_scene(utf8);
        free(utf8);
    }
}

JNIEXPORT void JNICALL
Java_dev_tepui_android_TepJniBridge_nativePrepareWindow(
    JNIEnv *env,
    jclass clazz,
    jstring scene,
    jstring value,
    jboolean opens_windows
) {
    (void)clazz;
    char *scene_utf8 = scene ? tepui_jstring_to_utf8(env, scene) : NULL;
    char *value_utf8 = value ? tepui_jstring_to_utf8(env, value) : NULL;
    call_prepare_window(scene_utf8, value_utf8, opens_windows ? 1 : 0);
    free(scene_utf8);
    free(value_utf8);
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
