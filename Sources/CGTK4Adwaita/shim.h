#ifndef STRATA_CGTK4_ADWAITA_SHIM_H
#define STRATA_CGTK4_ADWAITA_SHIM_H

#include <adwaita.h>
#include <stdlib.h>

// Thin inline C helpers to keep Swift C interop clean, memory-safe, and free of
// GObject cast macro issues across GTK 4.14+ and libadwaita 1.5+.

static inline gboolean strata_gtk_init_headless_safe(void) {
    if (!gtk_is_initialized()) {
        if (!gtk_init_check()) {
            return FALSE;
        }
        adw_init();
    }
    return TRUE;
}

static inline GtkWidget *strata_ref_sink_widget(GtkWidget *w) {
    if (w) {
        g_object_ref_sink(G_OBJECT(w));
    }
    return w;
}

static inline void strata_unref_widget(GtkWidget *w) {
    if (w) {
        gtk_widget_unparent(w);
        g_object_unref(G_OBJECT(w));
    }
}

static inline const char *strata_widget_get_type_name(GtkWidget *w) {
    return w ? G_OBJECT_TYPE_NAME(w) : "";
}

// MARK: - Leaf Control Property Setters & Getters

static inline void strata_label_set_text(GtkWidget *w, const char *text) {
    gtk_label_set_text(GTK_LABEL(w), text ? text : "");
}

static inline const char *strata_label_get_text(GtkWidget *w) {
    const char *txt = gtk_label_get_text(GTK_LABEL(w));
    return txt ? txt : "";
}

static inline void strata_button_set_label(GtkWidget *w, const char *label) {
    gtk_button_set_label(GTK_BUTTON(w), label ? label : "");
}

static inline const char *strata_button_get_label(GtkWidget *w) {
    const char *lbl = gtk_button_get_label(GTK_BUTTON(w));
    return lbl ? lbl : "";
}

static inline void strata_switch_set_active(GtkWidget *w, gboolean active) {
    gtk_switch_set_active(GTK_SWITCH(w), active);
}

static inline gboolean strata_switch_get_active(GtkWidget *w) {
    return gtk_switch_get_active(GTK_SWITCH(w));
}

static inline void strata_entry_set_text(GtkWidget *w, const char *text) {
    gtk_editable_set_text(GTK_EDITABLE(w), text ? text : "");
}

static inline const char *strata_entry_get_text(GtkWidget *w) {
    const char *txt = gtk_editable_get_text(GTK_EDITABLE(w));
    return txt ? txt : "";
}

static inline void strata_entry_set_placeholder(GtkWidget *w, const char *placeholder) {
    gtk_entry_set_placeholder_text(GTK_ENTRY(w), placeholder ? placeholder : "");
}

static inline void strata_image_set_icon(GtkWidget *w, const char *icon_name) {
    gtk_image_set_from_icon_name(GTK_IMAGE(w), icon_name ? icon_name : "image-missing-symbolic");
}

static inline void strata_spinner_start(GtkWidget *w) {
    gtk_spinner_start(GTK_SPINNER(w));
}

// MARK: - Container Child Reconciliation

static inline void strata_box_clear_and_append(GtkWidget *box, GtkWidget *const *children, int count) {
    GtkWidget *child = gtk_widget_get_first_child(box);
    while (child) {
        GtkWidget *next = gtk_widget_get_next_sibling(child);
        gtk_box_remove(GTK_BOX(box), child);
        child = next;
    }
    for (int i = 0; i < count; i++) {
        if (children[i]) {
            if (gtk_widget_get_parent(children[i]) != NULL) {
                gtk_widget_unparent(children[i]);
            }
            gtk_box_append(GTK_BOX(box), children[i]);
        }
    }
}

static inline void strata_box_set_spacing(GtkWidget *box, int spacing) {
    gtk_box_set_spacing(GTK_BOX(box), spacing);
}

static inline void strata_scrolled_window_set_child(GtkWidget *scroller, GtkWidget *child) {
    if (child && gtk_widget_get_parent(child) != NULL) {
        gtk_widget_unparent(child);
    }
    gtk_scrolled_window_set_child(GTK_SCROLLED_WINDOW(scroller), child);
}

static inline void strata_frame_set_child(GtkWidget *frame, GtkWidget *child) {
    if (child && gtk_widget_get_parent(child) != NULL) {
        gtk_widget_unparent(child);
    }
    gtk_frame_set_child(GTK_FRAME(frame), child);
}

static inline void strata_expander_set_child(GtkWidget *expander, GtkWidget *child) {
    if (child && gtk_widget_get_parent(child) != NULL) {
        gtk_widget_unparent(child);
    }
    gtk_expander_set_child(GTK_EXPANDER(expander), child);
}

static inline void strata_expander_set_expanded(GtkWidget *expander, gboolean expanded) {
    gtk_expander_set_expanded(GTK_EXPANDER(expander), expanded);
}

static inline void strata_button_set_child(GtkWidget *button, GtkWidget *child) {
    if (child && gtk_widget_get_parent(child) != NULL) {
        gtk_widget_unparent(child);
    }
    gtk_button_set_child(GTK_BUTTON(button), child);
}

static inline void strata_range_set_value(GtkWidget *scale, double value) {
    gtk_range_set_value(GTK_RANGE(scale), value);
}

static inline void strata_spin_button_set_value(GtkWidget *spin, double value) {
    gtk_spin_button_set_value(GTK_SPIN_BUTTON(spin), value);
}

static inline void strata_status_page_configure(GtkWidget *page, const char *title, const char *desc, const char *icon) {
    adw_status_page_set_title(ADW_STATUS_PAGE(page), title ? title : "");
    adw_status_page_set_description(ADW_STATUS_PAGE(page), desc ? desc : "");
    adw_status_page_set_icon_name(ADW_STATUS_PAGE(page), icon ? icon : "dialog-information-symbolic");
}

static inline void strata_list_box_clear_and_append(GtkWidget *listBox, GtkWidget *const *children, int count) {
    GtkWidget *child = gtk_widget_get_first_child(listBox);
    while (child) {
        GtkWidget *next = gtk_widget_get_next_sibling(child);
        gtk_list_box_remove(GTK_LIST_BOX(listBox), child);
        child = next;
    }
    for (int i = 0; i < count; i++) {
        if (children[i]) {
            if (gtk_widget_get_parent(children[i]) != NULL) {
                gtk_widget_unparent(children[i]);
            }
            gtk_list_box_append(GTK_LIST_BOX(listBox), children[i]);
        }
    }
}

static inline void strata_split_view_set_panes(
    GtkWidget *splitView,
    GtkWidget *sidebarWidget,
    const char *sidebarTitle,
    GtkWidget *contentWidget,
    const char *contentTitle
) {
    if (sidebarWidget) {
        if (gtk_widget_get_parent(sidebarWidget) != NULL) {
            gtk_widget_unparent(sidebarWidget);
        }
        AdwNavigationPage *sidebarPage = adw_navigation_page_new(sidebarWidget, sidebarTitle ? sidebarTitle : "Sidebar");
        adw_navigation_split_view_set_sidebar(ADW_NAVIGATION_SPLIT_VIEW(splitView), sidebarPage);
    }
    if (contentWidget) {
        if (gtk_widget_get_parent(contentWidget) != NULL) {
            gtk_widget_unparent(contentWidget);
        }
        AdwNavigationPage *contentPage = adw_navigation_page_new(contentWidget, contentTitle ? contentTitle : "Detail");
        adw_navigation_split_view_set_content(ADW_NAVIGATION_SPLIT_VIEW(splitView), contentPage);
    }
}

// MARK: - Margins, Sizing & Scoped GtkCssProvider Styling

static inline void strata_apply_margins(GtkWidget *w, int top, int bottom, int start, int end) {
    gtk_widget_set_margin_top(w, top);
    gtk_widget_set_margin_bottom(w, bottom);
    gtk_widget_set_margin_start(w, start);
    gtk_widget_set_margin_end(w, end);
}

static inline void strata_widget_set_size_request(GtkWidget *w, int width, int height) {
    gtk_widget_set_size_request(w, width, height);
}

static inline void strata_provider_destroy_notify(gpointer data) {
    GtkCssProvider *provider = GTK_CSS_PROVIDER(data);
    GdkDisplay *display = gdk_display_get_default();
    if (display && provider) {
        gtk_style_context_remove_provider_for_display(display, GTK_STYLE_PROVIDER(provider));
    }
    if (provider) {
        g_object_unref(provider);
    }
}

static inline void strata_apply_widget_css(GtkWidget *w, const char *css_class, const char *css_rules) {
    if (!w || !css_class) return;
    GdkDisplay *display = gdk_display_get_default();
    if (!display) return;

    if (!css_rules || css_rules[0] == '\0') {
        g_object_set_data(G_OBJECT(w), "strata-css-provider", NULL);
        gtk_widget_remove_css_class(w, css_class);
        return;
    }

    GtkCssProvider *provider = gtk_css_provider_new();
    gtk_css_provider_load_from_string(provider, css_rules);
    gtk_style_context_add_provider_for_display(
        display,
        GTK_STYLE_PROVIDER(provider),
        GTK_STYLE_PROVIDER_PRIORITY_APPLICATION
    );
    g_object_set_data_full(G_OBJECT(w), "strata-css-provider", provider, strata_provider_destroy_notify);
    if (!gtk_widget_has_css_class(w, css_class)) {
        gtk_widget_add_css_class(w, css_class);
    }
}

// MARK: - Type-Safe GObject Signal Trampolines

typedef void (*strata_void_fn)(void *ctx);
typedef void (*strata_bool_fn)(void *ctx, gboolean value);
typedef void (*strata_text_fn)(void *ctx, const char *text);

typedef struct {
    strata_void_fn fn;
    void *ctx;
} strata_void_closure;

typedef struct {
    strata_bool_fn fn;
    void *ctx;
} strata_bool_closure;

typedef struct {
    strata_text_fn fn;
    void *ctx;
} strata_text_closure;

static inline void strata_free_closure(gpointer data, GClosure *closure) {
    (void)closure;
    free(data);
}

static inline void strata_on_button_clicked(GtkButton *button, gpointer user_data) {
    (void)button;
    strata_void_closure *c = (strata_void_closure *)user_data;
    if (c && c->fn) {
        c->fn(c->ctx);
    }
}

static inline gulong strata_connect_clicked(GtkWidget *button, strata_void_fn fn, void *ctx) {
    strata_void_closure *c = (strata_void_closure *)malloc(sizeof(strata_void_closure));
    if (!c) return 0;
    c->fn = fn;
    c->ctx = ctx;
    return g_signal_connect_data(
        G_OBJECT(button),
        "clicked",
        G_CALLBACK(strata_on_button_clicked),
        c,
        strata_free_closure,
        (GConnectFlags)0
    );
}

static inline void strata_on_switch_notify_active(GObject *object, GParamSpec *pspec, gpointer user_data) {
    (void)pspec;
    strata_bool_closure *c = (strata_bool_closure *)user_data;
    if (c && c->fn) {
        gboolean active = gtk_switch_get_active(GTK_SWITCH(object));
        c->fn(c->ctx, active);
    }
}

static inline gulong strata_connect_switch_active(GtkWidget *sw, strata_bool_fn fn, void *ctx) {
    strata_bool_closure *c = (strata_bool_closure *)malloc(sizeof(strata_bool_closure));
    if (!c) return 0;
    c->fn = fn;
    c->ctx = ctx;
    return g_signal_connect_data(
        G_OBJECT(sw),
        "notify::active",
        G_CALLBACK(strata_on_switch_notify_active),
        c,
        strata_free_closure,
        (GConnectFlags)0
    );
}

static inline void strata_on_editable_changed(GtkEditable *editable, gpointer user_data) {
    strata_text_closure *c = (strata_text_closure *)user_data;
    if (c && c->fn) {
        const char *text = gtk_editable_get_text(editable);
        c->fn(c->ctx, text ? text : "");
    }
}

static inline gulong strata_connect_editable_changed(GtkWidget *entry, strata_text_fn fn, void *ctx) {
    strata_text_closure *c = (strata_text_closure *)malloc(sizeof(strata_text_closure));
    if (!c) return 0;
    c->fn = fn;
    c->ctx = ctx;
    return g_signal_connect_data(
        G_OBJECT(entry),
        "changed",
        G_CALLBACK(strata_on_editable_changed),
        c,
        strata_free_closure,
        (GConnectFlags)0
    );
}

static inline void strata_disconnect_handler(GtkWidget *w, gulong handler_id) {
    if (w && handler_id != 0 && g_signal_handler_is_connected(G_OBJECT(w), handler_id)) {
        g_signal_handler_disconnect(G_OBJECT(w), handler_id);
    }
}

static inline void strata_simulate_button_click(GtkWidget *button) {
    if (button) {
        g_signal_emit_by_name(G_OBJECT(button), "clicked");
    }
}

// MARK: - GLib Main Loop Idle Dispatch & AdwApplication Window Hosting

static inline gboolean strata_idle_trampoline(gpointer user_data) {
    strata_void_closure *c = (strata_void_closure *)user_data;
    if (c && c->fn) {
        c->fn(c->ctx);
    }
    free(c);
    return G_SOURCE_REMOVE;
}

static inline guint strata_schedule_idle(strata_void_fn fn, void *ctx) {
    strata_void_closure *c = (strata_void_closure *)malloc(sizeof(strata_void_closure));
    if (!c) return 0;
    c->fn = fn;
    c->ctx = ctx;
    return g_idle_add(strata_idle_trampoline, c);
}

static inline void strata_on_app_activate(GApplication *app, gpointer user_data) {
    (void)app;
    strata_void_closure *c = (strata_void_closure *)user_data;
    if (c && c->fn) {
        c->fn(c->ctx);
    }
}

static inline AdwApplication *strata_adw_app_new(const char *app_id) {
    return adw_application_new(app_id ? app_id : "dev.strataui.app", G_APPLICATION_DEFAULT_FLAGS);
}

static inline gulong strata_adw_app_connect_activate(AdwApplication *app, strata_void_fn fn, void *ctx) {
    strata_void_closure *c = (strata_void_closure *)malloc(sizeof(strata_void_closure));
    if (!c) return 0;
    c->fn = fn;
    c->ctx = ctx;
    return g_signal_connect_data(
        G_OBJECT(app),
        "activate",
        G_CALLBACK(strata_on_app_activate),
        c,
        strata_free_closure,
        (GConnectFlags)0
    );
}

static inline GtkWidget *strata_adw_window_new(AdwApplication *app, const char *title, int width, int height) {
    GtkWidget *win = adw_application_window_new(GTK_APPLICATION(app));
    gtk_window_set_title(GTK_WINDOW(win), title ? title : "StrataUI");
    gtk_window_set_default_size(GTK_WINDOW(win), width, height);
    return win;
}

static inline void strata_adw_window_set_content(GtkWidget *win, GtkWidget *content) {
    if (content && gtk_widget_get_parent(content) != NULL) {
        gtk_widget_unparent(content);
    }
    adw_application_window_set_content(ADW_APPLICATION_WINDOW(win), content);
}

static inline void strata_window_present(GtkWidget *win) {
    if (win) {
        gtk_window_present(GTK_WINDOW(win));
    }
}

static inline int strata_adw_app_run(AdwApplication *app) {
    return g_application_run(G_APPLICATION(app), 0, NULL);
}

#endif // STRATA_CGTK4_ADWAITA_SHIM_H
