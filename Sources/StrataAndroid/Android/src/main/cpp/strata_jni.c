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

#if defined(__ANDROID__) && !defined(STRATA_MOCK_JNI)
#include <pthread.h>

static JavaVM *g_strata_jvm = NULL;
static pthread_mutex_t g_strata_jni_wakeup_mutex = PTHREAD_MUTEX_INITIALIZER;
static jobject g_strata_wakeup_runnable = NULL;
static jmethodID g_strata_runnable_run = NULL;

JNIEXPORT jint JNICALL JNI_OnLoad(JavaVM *vm, void *reserved) {
    (void)reserved;
    g_strata_jvm = vm;
    return JNI_VERSION_1_6;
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
    strata_android_set_wakeup_callback(NULL, NULL);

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
        strata_android_set_wakeup_callback(strata_jni_wakeup_trampoline, NULL);
    }
}
#endif
