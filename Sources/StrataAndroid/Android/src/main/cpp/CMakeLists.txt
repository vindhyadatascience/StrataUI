cmake_minimum_required(VERSION 3.22.1)
project(strata_android_jni C)

add_library(strata_jni SHARED strata_jni.c)

target_include_directories(strata_jni PRIVATE
    ${CMAKE_CURRENT_SOURCE_DIR}/../../../../../include
)

# Link against the Swift-compiled native shared library produced by the Swift SDK for Android.
# Apps provide libStrataApp.so in jniLibs/<abi>/ exporting strata_android_* symbols.
find_library(log-lib log)
target_link_libraries(strata_jni ${log-lib})
