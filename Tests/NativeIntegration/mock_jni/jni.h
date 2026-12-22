#ifndef TEPUI_MOCK_JNI_H
#define TEPUI_MOCK_JNI_H
#define TEPUI_MOCK_JNI 1

#include <stddef.h>
#include <stdint.h>

#define JNIEXPORT
#define JNICALL

typedef uint16_t jchar;
typedef int32_t jint;
typedef int32_t jsize;
typedef int64_t jlong;
typedef double jdouble;
typedef uint8_t jboolean;
typedef void *jobject;
typedef jobject jclass;

struct tepui_mock_jstring;
typedef struct tepui_mock_jstring *jstring;

struct JNINativeInterface_;
typedef const struct JNINativeInterface_ *JNIEnv;

struct JNINativeInterface_ {
    jstring (*NewString)(JNIEnv *env, const jchar *unicodeChars, jsize len);
    jsize (*GetStringLength)(JNIEnv *env, jstring string);
    const jchar *(*GetStringChars)(JNIEnv *env, jstring string, jboolean *isCopy);
    void (*ReleaseStringChars)(JNIEnv *env, jstring string, const jchar *chars);
    jstring (*NewStringUTF)(JNIEnv *env, const char *bytes);
    const char *(*GetStringUTFChars)(JNIEnv *env, jstring string, jboolean *isCopy);
    void (*ReleaseStringUTFChars)(JNIEnv *env, jstring string, const char *utf);
};

#endif // TEPUI_MOCK_JNI_H
