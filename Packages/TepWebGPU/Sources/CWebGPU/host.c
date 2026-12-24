#include "CWebGPU.h"
#ifdef __ANDROID__
#include <android/log.h>
#include <android/native_window.h>
int gpu_window_width(void *window) { return ANativeWindow_getWidth(window); }
int gpu_window_height(void *window) { return ANativeWindow_getHeight(window); }
void gpu_window_release(void *window) { ANativeWindow_release(window); }
void gpu_log(const char *text) { __android_log_print(ANDROID_LOG_INFO, "GPUView", "%s", text); }
#elif defined(__linux__)
#include <stdlib.h>
// Of GTK 4, whose headers this small part doesn't need. The app links GTK through TepUI.
extern void *gtk_picture_new(void);
extern void gtk_picture_set_paintable(void *picture, void *paintable);
extern void gtk_picture_set_can_shrink(void *picture, int can);
extern unsigned gtk_widget_add_tick_callback(void *widget, int (*tick)(void *, void *, void *), void *data, void (*free)(void *));
extern int gtk_widget_get_width(void *widget);
extern int gtk_widget_get_height(void *widget);
extern int gtk_widget_get_scale_factor(void *widget);
extern void *g_bytes_new(const void *data, size_t size);
extern void g_bytes_unref(void *bytes);
extern void g_object_unref(void *object);
extern void *gdk_memory_texture_new(int width, int height, int format, void *bytes, size_t stride);
#pragma weak gtk_picture_new
#pragma weak gtk_picture_set_paintable
#pragma weak gtk_picture_set_can_shrink
#pragma weak gtk_widget_add_tick_callback
#pragma weak gtk_widget_get_width
#pragma weak gtk_widget_get_height
#pragma weak gtk_widget_get_scale_factor
#pragma weak g_bytes_new
#pragma weak g_bytes_unref
#pragma weak g_object_unref
#pragma weak gdk_memory_texture_new

struct tick { void (*call)(void *, void *); void *data; void (*release)(void *); };
static void free_tick(void *data) {
    struct tick *tick = data;
    tick->release(tick->data);
    free(tick);
}
static int on_tick(void *widget, void *clock, void *data) {
    (void)clock;
    struct tick *tick = data;
    tick->call(widget, tick->data);
    return 1;
}
void *gpu_picture_new(void (*call)(void *, void *), void *data, void (*release)(void *)) {
    void *picture = gtk_picture_new();
    gtk_picture_set_can_shrink(picture, 1);
    struct tick *tick = malloc(sizeof *tick);
    *tick = (struct tick){ call, data, release };
    gtk_widget_add_tick_callback(picture, on_tick, tick, free_tick);
    return picture;
}
void gpu_picture_size(void *picture, int *width, int *height) {
    int scale = gtk_widget_get_scale_factor(picture);
    *width = gtk_widget_get_width(picture) * scale;
    *height = gtk_widget_get_height(picture) * scale;
}
void gpu_picture_show(void *picture, const void *pixels, int width, int height, long stride) {
    void *bytes = g_bytes_new(pixels, (size_t)stride * (size_t)height);
    void *texture = gdk_memory_texture_new(width, height, 2 /* GDK_MEMORY_R8G8B8A8_PREMULTIPLIED */, bytes, (size_t)stride);
    gtk_picture_set_paintable(picture, texture);
    g_object_unref(texture);
    g_bytes_unref(bytes);
}
#endif
