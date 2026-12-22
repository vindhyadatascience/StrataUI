#include <assert.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#ifdef _WIN32
#include <windows.h>
#else
#include <pthread.h>
#include <time.h>
#endif

#include "jni.h"
#include "tepui_android.h"

/* Exported by Swift dynamic library `TepApp` (Examples/TepNativeDemo). */
extern uint64_t tepui_demo_create_android_session(void);

/* Exported by `Sources/TepAndroid/Android/src/main/cpp/tepui_jni.c`. */
extern JNIEXPORT jint JNICALL Java_dev_tepui_android_TepJniBridge_nativeAbiVersion(
    JNIEnv *env,
    jobject thiz
);
extern JNIEXPORT jstring JNICALL Java_dev_tepui_android_TepJniBridge_nativeDrainBatch(
    JNIEnv *env,
    jobject thiz,
    jlong session_id
);
extern JNIEXPORT jstring JNICALL Java_dev_tepui_android_TepJniBridge_nativeDispatchEvent(
    JNIEnv *env,
    jobject thiz,
    jlong session_id,
    jstring event_json
);
extern JNIEXPORT jstring JNICALL Java_dev_tepui_android_TepJniBridge_nativeSetColorScheme(
    JNIEnv *env,
    jobject thiz,
    jlong session_id,
    jboolean is_dark
);
extern JNIEXPORT jstring JNICALL Java_dev_tepui_android_TepJniBridge_nativeSetScenePhase(
    JNIEnv *env, jobject thiz, jlong session_id, jint phase
);
extern JNIEXPORT void JNICALL Java_dev_tepui_android_TepJniBridge_nativeRestoreScene(
    JNIEnv *env, jclass clazz, jstring values
);
extern JNIEXPORT void JNICALL Java_dev_tepui_android_TepJniBridge_nativeDestroySession(
    JNIEnv *env,
    jobject thiz,
    jlong session_id
);

struct tepui_mock_jstring {
    jsize len;
    jchar *utf16;
    char *utf8;
};

static int g_active_utf_borrows = 0;

static void mock_free_jstring(jstring s) {
    if (!s) {
        return;
    }
    free(s->utf16);
    free(s->utf8);
    free(s);
}

static const char *mock_jstring_utf8(jstring s) {
    return s ? s->utf8 : NULL;
}

static jstring mock_NewString(JNIEnv *env, const jchar *unicodeChars, jsize len) {
    (void)env;
    if (len < 0) {
        return NULL;
    }
    struct tepui_mock_jstring *s = (struct tepui_mock_jstring *)calloc(1, sizeof(*s));
    assert(s != NULL);
    s->len = len;
    s->utf16 = (jchar *)malloc(((size_t)len + 1) * sizeof(jchar));
    assert(s->utf16 != NULL);
    if (len > 0 && unicodeChars) {
        memcpy(s->utf16, unicodeChars, (size_t)len * sizeof(jchar));
    }
    s->utf16[len] = 0;

    /* Decode UTF-16 (with surrogate pairs) back to RFC 3629 UTF-8 for assertions. */
    unsigned char *utf8 = (unsigned char *)malloc((size_t)len * 3 + 1);
    assert(utf8 != NULL);
    size_t out = 0;
    for (jsize i = 0; i < len; ) {
        uint32_t cp = s->utf16[i++];
        if (cp >= 0xD800u && cp <= 0xDBFFu && i < len) {
            uint32_t low = s->utf16[i];
            if (low >= 0xDC00u && low <= 0xDFFFu) {
                i += 1;
                cp = 0x10000u + (((cp - 0xD800u) << 10) | (low - 0xDC00u));
            }
        }
        if (cp < 0x80u) {
            utf8[out++] = (unsigned char)cp;
        } else if (cp < 0x800u) {
            utf8[out++] = (unsigned char)(0xC0u | (cp >> 6));
            utf8[out++] = (unsigned char)(0x80u | (cp & 0x3Fu));
        } else if (cp <= 0xFFFFu) {
            utf8[out++] = (unsigned char)(0xE0u | (cp >> 12));
            utf8[out++] = (unsigned char)(0x80u | ((cp >> 6) & 0x3Fu));
            utf8[out++] = (unsigned char)(0x80u | (cp & 0x3Fu));
        } else {
            utf8[out++] = (unsigned char)(0xF0u | (cp >> 18));
            utf8[out++] = (unsigned char)(0x80u | ((cp >> 12) & 0x3Fu));
            utf8[out++] = (unsigned char)(0x80u | ((cp >> 6) & 0x3Fu));
            utf8[out++] = (unsigned char)(0x80u | (cp & 0x3Fu));
        }
    }
    utf8[out] = '\0';
    s->utf8 = (char *)utf8;
    return s;
}

static jstring mock_NewStringUTF(JNIEnv *env, const char *bytes) {
    if (!bytes) {
        return NULL;
    }
    size_t n = strlen(bytes);
    jchar *utf16 = (jchar *)malloc((n + 1) * sizeof(jchar));
    assert(utf16 != NULL);
    const unsigned char *src = (const unsigned char *)bytes;
    size_t i = 0;
    size_t out = 0;
    while (i < n) {
        uint32_t cp = 0xFFFDu;
        unsigned char b0 = src[i];
        if (b0 < 0x80u) {
            cp = b0;
            i += 1;
        } else if ((b0 & 0xE0u) == 0xC0u && i + 1 < n) {
            cp = ((uint32_t)(b0 & 0x1Fu) << 6) | (uint32_t)(src[i + 1] & 0x3Fu);
            i += 2;
        } else if ((b0 & 0xF0u) == 0xE0u && i + 2 < n) {
            cp = ((uint32_t)(b0 & 0x0Fu) << 12) | ((uint32_t)(src[i + 1] & 0x3Fu) << 6) | (uint32_t)(src[i + 2] & 0x3Fu);
            i += 3;
        } else if ((b0 & 0xF8u) == 0xF0u && i + 3 < n) {
            cp = ((uint32_t)(b0 & 0x07u) << 18) | ((uint32_t)(src[i + 1] & 0x3Fu) << 12)
                | ((uint32_t)(src[i + 2] & 0x3Fu) << 6) | (uint32_t)(src[i + 3] & 0x3Fu);
            i += 4;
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
    jstring result = mock_NewString(env, utf16, (jsize)out);
    free(utf16);
    return result;
}

static jsize mock_GetStringLength(JNIEnv *env, jstring string) {
    (void)env;
    return string ? string->len : 0;
}

static const jchar *mock_GetStringChars(JNIEnv *env, jstring string, jboolean *isCopy) {
    (void)env;
    if (isCopy) {
        *isCopy = 0;
    }
    g_active_utf_borrows += 1;
    return string ? string->utf16 : NULL;
}

static void mock_ReleaseStringChars(JNIEnv *env, jstring string, const jchar *chars) {
    (void)env;
    (void)string;
    (void)chars;
    g_active_utf_borrows -= 1;
}

static const char *mock_GetStringUTFChars(JNIEnv *env, jstring string, jboolean *isCopy) {
    (void)env;
    if (isCopy) {
        *isCopy = 0;
    }
    g_active_utf_borrows += 1;
    return mock_jstring_utf8(string);
}

static void mock_ReleaseStringUTFChars(JNIEnv *env, jstring string, const char *utf) {
    (void)env;
    (void)string;
    (void)utf;
    g_active_utf_borrows -= 1;
}

/*
 * Finds the numeric `handle` field inside the `"op":"create"` JSON object containing `marker`.
 * Walks up enclosing `{ ... }` objects until one contains `"\"handle\":"` within its own braces.
 */
static uint64_t find_handle_near(const char *json, const char *marker) {
    const char *hit = strstr(json, marker);
    if (!hit) {
        fprintf(stderr, "Marker not found in JSON: %s\nJSON: %s\n", marker, json);
        abort();
    }

    const char *cursor = hit;
    for (int level = 0; level < 4; level++) {
        /* Walk backward to the opening `{` of this object level. */
        int depth = 0;
        while (cursor > json) {
            cursor -= 1;
            if (*cursor == '}') {
                depth += 1;
            } else if (*cursor == '{') {
                if (depth == 0) {
                    break;
                }
                depth -= 1;
            }
        }
        if (*cursor != '{') {
            break;
        }
        /* Walk forward to find the matching closing `}` of this object level. */
        const char *end = cursor + 1;
        depth = 1;
        while (*end != '\0' && depth > 0) {
            if (*end == '{') {
                depth += 1;
            } else if (*end == '}') {
                depth -= 1;
            }
            end += 1;
        }
        /* Search for `"handle":` strictly inside [cursor, end). */
        const char *handle_key = strstr(cursor, "\"handle\":");
        if (handle_key != NULL && handle_key < end) {
            unsigned long long parsed = strtoull(handle_key + strlen("\"handle\":"), NULL, 10);
            assert(parsed > 0);
            return (uint64_t)parsed;
        }
    }

    fprintf(stderr, "Could not locate handle for marker '%s'\nJSON: %s\n", marker, json);
    abort();
}

/* Off-UI-thread probe: the Swift side must reject these calls with NULL instead of trapping. */
struct worker_probe {
    JNIEnv *env;
    uint64_t session_id;
    jstring event_json;
    jstring drain_result;
    jstring dispatch_result;
    uint64_t created_session;
};

static void run_worker_probe(struct worker_probe *probe) {
    probe->drain_result = Java_dev_tepui_android_TepJniBridge_nativeDrainBatch(
        probe->env, NULL, (jlong)probe->session_id
    );
    probe->dispatch_result = Java_dev_tepui_android_TepJniBridge_nativeDispatchEvent(
        probe->env, NULL, (jlong)probe->session_id, probe->event_json
    );
    /* Must be a no-op off the UI thread; the session is still used afterwards. */
    Java_dev_tepui_android_TepJniBridge_nativeDestroySession(
        probe->env, NULL, (jlong)probe->session_id
    );
    probe->created_session = tepui_demo_create_android_session();
}

#ifdef _WIN32
static DWORD WINAPI worker_probe_entry(LPVOID arg) {
    run_worker_probe((struct worker_probe *)arg);
    return 0;
}
#else
static void *worker_probe_entry(void *arg) {
    run_worker_probe((struct worker_probe *)arg);
    return NULL;
}
#endif

static void run_on_worker_thread(struct worker_probe *probe) {
#ifdef _WIN32
    HANDLE thread = CreateThread(NULL, 0, worker_probe_entry, probe, 0, NULL);
    assert(thread != NULL);
    WaitForSingleObject(thread, INFINITE);
    CloseHandle(thread);
#else
    pthread_t thread;
    int rc = pthread_create(&thread, NULL, worker_probe_entry, probe);
    assert(rc == 0);
    (void)rc;
    pthread_join(thread, NULL);
#endif
}

/* Async wake-up waiter for strata-0cf (.task updating @State with zero user input). */
struct async_wakeup_waiter {
#ifdef _WIN32
    HANDLE event;
#else
    pthread_mutex_t mutex;
    pthread_cond_t cond;
    int signaled;
#endif
};

static void async_waiter_init(struct async_wakeup_waiter *w) {
#ifdef _WIN32
    w->event = CreateEventA(NULL, FALSE, FALSE, NULL);
    assert(w->event != NULL);
#else
    pthread_mutex_init(&w->mutex, NULL);
    pthread_cond_init(&w->cond, NULL);
    w->signaled = 0;
#endif
}

static void async_waiter_destroy(struct async_wakeup_waiter *w) {
#ifdef _WIN32
    CloseHandle(w->event);
#else
    pthread_cond_destroy(&w->cond);
    pthread_mutex_destroy(&w->mutex);
#endif
}

static void on_async_wakeup(void *userdata) {
    struct async_wakeup_waiter *w = (struct async_wakeup_waiter *)userdata;
#ifdef _WIN32
    SetEvent(w->event);
#else
    pthread_mutex_lock(&w->mutex);
    w->signaled = 1;
    pthread_cond_signal(&w->cond);
    pthread_mutex_unlock(&w->mutex);
#endif
}

static int async_waiter_wait_ms(struct async_wakeup_waiter *w, int timeout_ms) {
#ifdef _WIN32
    return WaitForSingleObject(w->event, (DWORD)timeout_ms) == WAIT_OBJECT_0 ? 1 : 0;
#else
    struct timespec ts;
    clock_gettime(CLOCK_REALTIME, &ts);
    ts.tv_sec += timeout_ms / 1000;
    ts.tv_nsec += (long)(timeout_ms % 1000) * 1000000L;
    if (ts.tv_nsec >= 1000000000L) {
        ts.tv_sec += 1;
        ts.tv_nsec -= 1000000000L;
    }
    pthread_mutex_lock(&w->mutex);
    int ok = 0;
    while (!w->signaled) {
        int rc = pthread_cond_timedwait(&w->cond, &w->mutex, &ts);
        if (rc != 0) {
            break;
        }
    }
    if (w->signaled) {
        w->signaled = 0;
        ok = 1;
    }
    pthread_mutex_unlock(&w->mutex);
    return ok;
#endif
}

int main(void) {
    struct JNINativeInterface_ table = {
        .NewString = mock_NewString,
        .GetStringLength = mock_GetStringLength,
        .GetStringChars = mock_GetStringChars,
        .ReleaseStringChars = mock_ReleaseStringChars,
        .NewStringUTF = mock_NewStringUTF,
        .GetStringUTFChars = mock_GetStringUTFChars,
        .ReleaseStringUTFChars = mock_ReleaseStringUTFChars,
    };
    JNIEnv env = &table;

    /* 1. Verify ABI version via real tepui_jni.c -> Swift tepui_android_abi_version(). */
    jint abi = Java_dev_tepui_android_TepJniBridge_nativeAbiVersion(&env, NULL);
    assert(abi == 1);

    /* 2. Register host wake-up callback and mount live SwiftUI TepIntegrationDemoView. */
    struct async_wakeup_waiter waiter;
    async_waiter_init(&waiter);
    tepui_android_set_wakeup_callback(on_async_wakeup, &waiter);

    uint64_t session_id = tepui_demo_create_android_session();
    assert(session_id > 0);

    /* 3. Drain initial mutation batch via tepui_jni.c. */
    jstring initial_batch = Java_dev_tepui_android_TepJniBridge_nativeDrainBatch(
        &env, NULL, (jlong)session_id
    );
    assert(initial_batch != NULL);
    const char *initial_json = mock_jstring_utf8(initial_batch);
    assert(strstr(initial_json, "Count: 0") != NULL);
    assert(strstr(initial_json, "Async: Loading...") != NULL);
    assert(strstr(initial_json, "Increment") != NULL);
    assert(strstr(initial_json, "Search") != NULL);
    assert(strstr(initial_json, "Theme") != NULL);

    uint64_t button_handle = find_handle_near(initial_json, "\"Increment\"");
    uint64_t textfield_handle = find_handle_near(initial_json, "\"Search\"");
    uint64_t picker_handle = find_handle_near(initial_json, "\"Theme\"");
    mock_free_jstring(initial_batch);

    /* 3b. Async .task regression (strata-0cf): with ZERO user input, wait for the host wake-up
     *     callback triggered when `.task { await Task.sleep(...); asyncStatus = "Ready" }`
     *     resumes on libdispatch's main queue, then drain on the UI thread. */
    int async_ready = 0;
    int wakeup_count = 0;
#ifdef _WIN32
    ULONGLONG deadline_ms = GetTickCount64() + 5000ULL;
    while (!async_ready && GetTickCount64() < deadline_ms) {
#else
    struct timespec now_ts;
    clock_gettime(CLOCK_MONOTONIC, &now_ts);
    int64_t deadline_ms = (int64_t)now_ts.tv_sec * 1000LL + (int64_t)(now_ts.tv_nsec / 1000000L) + 5000LL;
    for (;;) {
        clock_gettime(CLOCK_MONOTONIC, &now_ts);
        int64_t cur_ms = (int64_t)now_ts.tv_sec * 1000LL + (int64_t)(now_ts.tv_nsec / 1000000L);
        if (async_ready || cur_ms >= deadline_ms) {
            break;
        }
#endif
        if (!async_waiter_wait_ms(&waiter, 200)) {
            continue;
        }
        wakeup_count += 1;
        jstring async_diff = Java_dev_tepui_android_TepJniBridge_nativeDrainBatch(
            &env, NULL, (jlong)session_id
        );
        if (async_diff != NULL) {
            if (strstr(mock_jstring_utf8(async_diff), "Async: Ready") != NULL) {
                async_ready = 1;
            }
            mock_free_jstring(async_diff);
        }
    }
    assert(async_ready == 1);
    assert(wakeup_count >= 1 && wakeup_count <= 20);
    tepui_android_set_wakeup_callback(NULL, NULL);
    async_waiter_destroy(&waiter);

    /* 4. Dispatch live button click via tepui_jni.c and assert minimal diff updates Count -> 1. */
    char event_buf[256];
    snprintf(
        event_buf,
        sizeof(event_buf),
        "{\"type\":\"click\",\"handle\":%llu}",
        (unsigned long long)button_handle
    );
    jstring click_event = mock_NewStringUTF(&env, event_buf);
    jstring click_diff = Java_dev_tepui_android_TepJniBridge_nativeDispatchEvent(
        &env, NULL, (jlong)session_id, click_event
    );
    mock_free_jstring(click_event);
    assert(click_diff != NULL);
    assert(strstr(mock_jstring_utf8(click_diff), "Count: 1") != NULL);
    mock_free_jstring(click_diff);

    /* 5. Dispatch live TextField textChanged event (including 4-byte emoji UTF-16 surrogate pair). */
    snprintf(
        event_buf,
        sizeof(event_buf),
        "{\"type\":\"textChanged\",\"handle\":%llu,\"textValue\":\"TepJNI \xF0\x9F\x9A\x80\"}",
        (unsigned long long)textfield_handle
    );
    jstring text_event = mock_NewStringUTF(&env, event_buf);
    jstring text_diff = Java_dev_tepui_android_TepJniBridge_nativeDispatchEvent(
        &env, NULL, (jlong)session_id, text_event
    );
    mock_free_jstring(text_event);
    assert(text_diff != NULL);
    assert(strstr(mock_jstring_utf8(text_diff), "TepJNI \xF0\x9F\x9A\x80") != NULL);
    mock_free_jstring(text_diff);

    /* 6. Dispatch live Picker selectionChanged event via tepui_jni.c. */
    snprintf(
        event_buf,
        sizeof(event_buf),
        "{\"type\":\"selectionChanged\",\"handle\":%llu,\"intValue\":2}",
        (unsigned long long)picker_handle
    );
    jstring picker_event = mock_NewStringUTF(&env, event_buf);
    jstring picker_diff = Java_dev_tepui_android_TepJniBridge_nativeDispatchEvent(
        &env, NULL, (jlong)session_id, picker_event
    );
    mock_free_jstring(picker_event);
    assert(picker_diff != NULL);
    assert(strstr(mock_jstring_utf8(picker_diff), "\"selectedIndex\":2") != NULL);
    mock_free_jstring(picker_diff);

    /* 6a. Sync live system color scheme via tepui_jni.c (dark -> light). */
    jstring dark_diff = Java_dev_tepui_android_TepJniBridge_nativeSetColorScheme(
        &env, NULL, (jlong)session_id, 1
    );
    assert(dark_diff != NULL);
    mock_free_jstring(dark_diff);
    jstring light_diff = Java_dev_tepui_android_TepJniBridge_nativeSetColorScheme(
        &env, NULL, (jlong)session_id, 0
    );
    assert(light_diff != NULL);
    mock_free_jstring(light_diff);

    /* 6b. Calls from a worker thread are rejected cleanly (NULL / 0), and the session survives. */
    snprintf(
        event_buf,
        sizeof(event_buf),
        "{\"type\":\"click\",\"handle\":%llu}",
        (unsigned long long)button_handle
    );
    jstring worker_event = mock_NewStringUTF(&env, event_buf);
    struct tepui_mock_jstring sentinel = {0};
    struct worker_probe probe = {
        .env = &env,
        .session_id = session_id,
        .event_json = worker_event,
        .drain_result = &sentinel,
        .dispatch_result = &sentinel,
        .created_session = UINT64_MAX,
    };
    run_on_worker_thread(&probe);
    assert(probe.drain_result == NULL);
    assert(probe.dispatch_result == NULL);
    assert(probe.created_session == 0);

    jstring after_worker = Java_dev_tepui_android_TepJniBridge_nativeDispatchEvent(
        &env, NULL, (jlong)session_id, worker_event
    );
    mock_free_jstring(worker_event);
    assert(after_worker != NULL);
    assert(strstr(mock_jstring_utf8(after_worker), "Count: 2") != NULL);
    mock_free_jstring(after_worker);

    /* 6c. The activity goes to the background, whose batch has the scene's state, and returns.
     * Restoring takes that state for the next session. */
    jstring background = Java_dev_tepui_android_TepJniBridge_nativeSetScenePhase(
        &env, NULL, (jlong)session_id, 0
    );
    assert(background != NULL);
    assert(strstr(mock_jstring_utf8(background), "\"sceneState\"") != NULL);
    mock_free_jstring(background);
    jstring active = Java_dev_tepui_android_TepJniBridge_nativeSetScenePhase(
        &env, NULL, (jlong)session_id, 2
    );
    assert(active != NULL);
    mock_free_jstring(active);
    jstring scene = mock_NewStringUTF(&env, "{}");
    Java_dev_tepui_android_TepJniBridge_nativeRestoreScene(&env, NULL, scene);
    mock_free_jstring(scene);

    /* 7. Destroy session and confirm subsequent drain returns NULL and zero JNI string borrows leaked. */
    Java_dev_tepui_android_TepJniBridge_nativeDestroySession(&env, NULL, (jlong)session_id);
    jstring after_destroy = Java_dev_tepui_android_TepJniBridge_nativeDrainBatch(
        &env, NULL, (jlong)session_id
    );
    assert(after_destroy == NULL);
    assert(g_active_utf_borrows == 0);

    printf("PASS: Live Swift TepApp <-> tepui_jni.c end-to-end integration verified!\n");
    return 0;
}
