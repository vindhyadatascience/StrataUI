#pragma once
#include "webgpu.h"
#include "wgpu.h"
#ifdef __ANDROID__
/// The window of an android.view.Surface, or null. Release it with `gpu_window_release`.
void *_Nullable gpu_window_from_surface(void *_Nonnull env, void *_Nonnull surface);
int gpu_window_width(void *_Nonnull window);
int gpu_window_height(void *_Nonnull window);
void gpu_window_release(void *_Nonnull window);
void gpu_log(const char *_Nonnull text);
#elif defined(__linux__)
/// A GtkPicture that calls `tick` before every frame that the window draws, while it is shown.
void *_Nonnull gpu_picture_new(void (*_Nonnull tick)(void *_Nonnull picture, void *_Nullable data), void *_Nullable data);
/// In pixels of the screen.
void gpu_picture_size(void *_Nonnull picture, int *_Nonnull width, int *_Nonnull height);
void gpu_picture_show(void *_Nonnull picture, const void *_Nonnull pixels, int width, int height, long stride);
#endif
