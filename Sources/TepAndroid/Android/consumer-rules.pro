# TepUI Android JNI bridge — preserve native method signatures for R8 / ProGuard.
# `libtepui_jni.so` binds these methods by their exact JNI mangled names
# (`Java_dev_tepui_android_TepJniBridge_*`).
-keep class dev.tepui.android.TepJniBridge {
    native <methods>;
}
-keep class dev.tepui.android.TepJniBridge$Companion {
    native <methods>;
}
-keepclassmembers class * implements java.lang.Runnable {
    public void run();
}
