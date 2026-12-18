#include <jni.h>
#include <stdint.h>
#include "strata_android.h"

JNIEXPORT jint JNICALL
Java_dev_strataui_android_StrataJniBridge_nativeAbiVersion(
    JNIEnv *env,
    jobject thiz
) {
    (void)env;
    (void)thiz;
    return (jint)strata_android_abi_version();
}

JNIEXPORT jstring JNICALL
Java_dev_strataui_android_StrataJniBridge_nativeDrainBatch(
    JNIEnv *env,
    jobject thiz,
    jlong session_id
) {
    (void)thiz;
    char *json = strata_android_drain_batch((uint64_t)session_id);
    if (!json) {
        return NULL;
    }
    jstring result = (*env)->NewStringUTF(env, json);
    strata_android_string_free(json);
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
    char *diff_json = strata_android_dispatch_event((uint64_t)session_id, utf8);
    (*env)->ReleaseStringUTFChars(env, event_json, utf8);

    if (!diff_json) {
        return NULL;
    }
    jstring result = (*env)->NewStringUTF(env, diff_json);
    strata_android_string_free(diff_json);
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
    strata_android_destroy_session((uint64_t)session_id);
}
