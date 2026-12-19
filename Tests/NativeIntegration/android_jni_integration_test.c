#include <assert.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#ifdef _WIN32
#include <windows.h>
#else
#include <pthread.h>
#endif

#include "jni.h"
#include "strata_android.h"

/* Exported by Swift dynamic library `StrataApp` (Examples/StrataNativeDemo). */
extern uint64_t strata_demo_create_android_session(void);

/* Exported by `Sources/StrataAndroid/Android/src/main/cpp/strata_jni.c`. */
extern JNIEXPORT jint JNICALL Java_dev_strataui_android_StrataJniBridge_nativeAbiVersion(
    JNIEnv *env,
    jobject thiz
);
extern JNIEXPORT jstring JNICALL Java_dev_strataui_android_StrataJniBridge_nativeDrainBatch(
    JNIEnv *env,
    jobject thiz,
    jlong session_id
);
extern JNIEXPORT jstring JNICALL Java_dev_strataui_android_StrataJniBridge_nativeDispatchEvent(
    JNIEnv *env,
    jobject thiz,
    jlong session_id,
    jstring event_json
);
extern JNIEXPORT void JNICALL Java_dev_strataui_android_StrataJniBridge_nativeDestroySession(
    JNIEnv *env,
    jobject thiz,
    jlong session_id
);

static int g_active_utf_borrows = 0;

static jstring mock_NewStringUTF(JNIEnv *env, const char *bytes) {
    (void)env;
    if (!bytes) {
        return NULL;
    }
    size_t len = strlen(bytes);
    char *copy = (char *)malloc(len + 1);
    assert(copy != NULL);
    memcpy(copy, bytes, len + 1);
    return copy;
}

static const char *mock_GetStringUTFChars(JNIEnv *env, jstring string, jboolean *isCopy) {
    (void)env;
    if (isCopy) {
        *isCopy = 0;
    }
    g_active_utf_borrows += 1;
    return (const char *)string;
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
    const char *event_json;
    jstring drain_result;
    jstring dispatch_result;
    uint64_t created_session;
};

static void run_worker_probe(struct worker_probe *probe) {
    probe->drain_result = Java_dev_strataui_android_StrataJniBridge_nativeDrainBatch(
        probe->env, NULL, (jlong)probe->session_id
    );
    probe->dispatch_result = Java_dev_strataui_android_StrataJniBridge_nativeDispatchEvent(
        probe->env, NULL, (jlong)probe->session_id, (jstring)probe->event_json
    );
    /* Must be a no-op off the UI thread; the session is still used afterwards. */
    Java_dev_strataui_android_StrataJniBridge_nativeDestroySession(
        probe->env, NULL, (jlong)probe->session_id
    );
    probe->created_session = strata_demo_create_android_session();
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

int main(void) {
    struct JNINativeInterface_ table = {
        .NewStringUTF = mock_NewStringUTF,
        .GetStringUTFChars = mock_GetStringUTFChars,
        .ReleaseStringUTFChars = mock_ReleaseStringUTFChars,
    };
    JNIEnv env = &table;

    /* 1. Verify ABI version via real strata_jni.c -> Swift strata_android_abi_version(). */
    jint abi = Java_dev_strataui_android_StrataJniBridge_nativeAbiVersion(&env, NULL);
    assert(abi == 1);

    /* 2. Mount live SwiftUI StrataIntegrationDemoView inside Swift StrataAndroidSessionRegistry. */
    uint64_t session_id = strata_demo_create_android_session();
    assert(session_id > 0);

    /* 3. Drain initial mutation batch via strata_jni.c. */
    jstring initial_batch = Java_dev_strataui_android_StrataJniBridge_nativeDrainBatch(
        &env, NULL, (jlong)session_id
    );
    assert(initial_batch != NULL);
    assert(strstr(initial_batch, "Count: 0") != NULL);
    assert(strstr(initial_batch, "Increment") != NULL);
    assert(strstr(initial_batch, "Search") != NULL);
    assert(strstr(initial_batch, "Theme") != NULL);

    uint64_t button_handle = find_handle_near(initial_batch, "\"Increment\"");
    uint64_t textfield_handle = find_handle_near(initial_batch, "\"Search\"");
    uint64_t picker_handle = find_handle_near(initial_batch, "\"Theme\"");
    free(initial_batch);

    /* 4. Dispatch live button click via strata_jni.c and assert minimal diff updates Count -> 1. */
    char event_buf[256];
    snprintf(
        event_buf,
        sizeof(event_buf),
        "{\"type\":\"click\",\"handle\":%llu}",
        (unsigned long long)button_handle
    );
    jstring click_diff = Java_dev_strataui_android_StrataJniBridge_nativeDispatchEvent(
        &env, NULL, (jlong)session_id, event_buf
    );
    assert(click_diff != NULL);
    assert(strstr(click_diff, "Count: 1") != NULL);
    free(click_diff);

    /* 5. Dispatch live TextField textChanged event via strata_jni.c. */
    snprintf(
        event_buf,
        sizeof(event_buf),
        "{\"type\":\"textChanged\",\"handle\":%llu,\"textValue\":\"StrataJNI\"}",
        (unsigned long long)textfield_handle
    );
    jstring text_diff = Java_dev_strataui_android_StrataJniBridge_nativeDispatchEvent(
        &env, NULL, (jlong)session_id, event_buf
    );
    assert(text_diff != NULL);
    assert(strstr(text_diff, "StrataJNI") != NULL);
    free(text_diff);

    /* 6. Dispatch live Picker selectionChanged event via strata_jni.c. */
    snprintf(
        event_buf,
        sizeof(event_buf),
        "{\"type\":\"selectionChanged\",\"handle\":%llu,\"intValue\":2}",
        (unsigned long long)picker_handle
    );
    jstring picker_diff = Java_dev_strataui_android_StrataJniBridge_nativeDispatchEvent(
        &env, NULL, (jlong)session_id, event_buf
    );
    assert(picker_diff != NULL);
    assert(strstr(picker_diff, "\"selectedIndex\":2") != NULL);
    free(picker_diff);

    /* 6b. Calls from a worker thread are rejected cleanly (NULL / 0), and the session survives. */
    snprintf(
        event_buf,
        sizeof(event_buf),
        "{\"type\":\"click\",\"handle\":%llu}",
        (unsigned long long)button_handle
    );
    struct worker_probe probe = {
        .env = &env,
        .session_id = session_id,
        .event_json = event_buf,
        .drain_result = (jstring)"sentinel",
        .dispatch_result = (jstring)"sentinel",
        .created_session = UINT64_MAX,
    };
    run_on_worker_thread(&probe);
    assert(probe.drain_result == NULL);
    assert(probe.dispatch_result == NULL);
    assert(probe.created_session == 0);

    jstring after_worker = Java_dev_strataui_android_StrataJniBridge_nativeDispatchEvent(
        &env, NULL, (jlong)session_id, event_buf
    );
    assert(after_worker != NULL);
    assert(strstr(after_worker, "Count: 2") != NULL);
    free(after_worker);

    /* 7. Destroy session and confirm subsequent drain returns NULL and zero JNI string borrows leaked. */
    Java_dev_strataui_android_StrataJniBridge_nativeDestroySession(&env, NULL, (jlong)session_id);
    jstring after_destroy = Java_dev_strataui_android_StrataJniBridge_nativeDrainBatch(
        &env, NULL, (jlong)session_id
    );
    assert(after_destroy == NULL);
    assert(g_active_utf_borrows == 0);

    printf("PASS: Live Swift StrataApp <-> strata_jni.c end-to-end integration verified!\n");
    return 0;
}
