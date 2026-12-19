cmake_minimum_required(VERSION 3.22.1)
project(strata_android_jni C)

add_library(strata_jni SHARED strata_jni.c)

target_include_directories(strata_jni PRIVATE
    ${CMAKE_CURRENT_SOURCE_DIR}/../../../../include
)

# Align ELF LOAD segments to 16 KB page boundaries (required on Android 15+ / API 35+ devices).
target_link_options(strata_jni PRIVATE "-Wl,-z,max-page-size=16384")

find_library(log-lib log)
target_link_libraries(strata_jni ${log-lib} dl)
