cmake_minimum_required(VERSION 3.22.1)
project(strata_android_jni C)

add_library(strata_jni SHARED strata_jni.c)

target_include_directories(strata_jni PRIVATE
    ${CMAKE_CURRENT_SOURCE_DIR}/../../../../../include
)

# `strata_android_*` symbols are supplied at runtime by the host app's Swift-compiled
# shared library (e.g. libStrataApp.so). Allow deferred symbol resolution so the
# standalone `strata-android` library compiles cleanly with NDK clang in CI.
target_link_options(strata_jni PRIVATE "-Wl,--allow-shlib-undefined" "-Wl,--unresolved-symbols=ignore-all")

find_library(log-lib log)
target_link_libraries(strata_jni ${log-lib})
