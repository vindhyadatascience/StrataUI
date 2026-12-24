cmake_minimum_required(VERSION 3.22.1)
project(tepui_android_jni C)

add_library(tepui_jni SHARED tepui_jni.c)

target_include_directories(tepui_jni PRIVATE
    ${CMAKE_CURRENT_SOURCE_DIR}/../../../../include
)

# Align ELF LOAD segments to 16 KB page boundaries (required on Android 15+ / API 35+ devices).
target_link_options(tepui_jni PRIVATE "-Wl,-z,max-page-size=16384")

find_library(log-lib log)
target_link_libraries(tepui_jni ${log-lib} android dl)
