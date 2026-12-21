#ifndef TEPUI_MOCK_JNI_H
#define TEPUI_MOCK_JNI_H
#define TEPUI_MOCK_JNI 1

#include <stddef.h>
#include <stdint.h>

#define JNIEXPORT
#define JNICALL

typedef int32_t jint;
typedef int64_t jlong;
typedef double jdouble;
typedef uint8_t jboolean;
typedef void *jobject;
typedef char *jstring;

struct JNINativeInterface_;
typedef const struct JNINativeInterface_ *JNIEnv;

struct JNINativeInterface_ {
    jstring (*NewStringUTF)(JNIEnv *env, const char *bytes);
    const char *(*GetStringUTFChars)(JNIEnv *env, jstring string, jboolean *isCopy);
    void (*ReleaseStringUTFChars)(JNIEnv *env, jstring string, const char *utf);
};

#endif // TEPUI_MOCK_JNI_H
