#ifndef STRATA_CGTK4_ADWAITA_SHIM_H
#define STRATA_CGTK4_ADWAITA_SHIM_H

#include <adwaita.h>

// Thin inline C helpers to keep Swift C interop clean and avoid GObject cast macro issues.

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

static inline void strata_label_set_text(GtkWidget *w, const char *text) {
    gtk_label_set_text(GTK_LABEL(w), text ? text : "");
}

static inline void strata_button_set_label(GtkWidget *w, const char *label) {
    gtk_button_set_label(GTK_BUTTON(w), label ? label : "");
}

static inline void strata_switch_set_active(GtkWidget *w, gboolean active) {
    gtk_switch_set_active(GTK_SWITCH(w), active);
}

static inline void strata_entry_set_text(GtkWidget *w, const char *text) {
    gtk_editable_set_text(GTK_EDITABLE(w), text ? text : "");
}

static inline void strata_entry_set_placeholder(GtkWidget *w, const char *placeholder) {
    gtk_entry_set_placeholder_text(GTK_ENTRY(w), placeholder ? placeholder : "");
}

static inline void strata_image_set_icon(GtkWidget *w, const char *icon_name) {
    gtk_image_set_from_icon_name(GTK_IMAGE(w), icon_name ? icon_name : "image-missing-symbolic");
}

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

static inline void strata_apply_margins(GtkWidget *w, int top, int bottom, int start, int end) {
    gtk_widget_set_margin_top(w, top);
    gtk_widget_set_margin_bottom(w, bottom);
    gtk_widget_set_margin_start(w, start);
    gtk_widget_set_margin_end(w, end);
}

typedef void (*strata_void_callback)(void *user_data);

static inline void strata_on_clicked_trampoline(GtkButton *button, gpointer user_data) {
    (void)button;
    strata_void_callback cb = (strata_void_callback)user_data;
    if (cb) {
        cb(user_data);
    }
}

static inline gulong strata_connect_signal(
    GtkWidget *w,
    const char *signal_name,
    GCallback callback,
    gpointer user_data
) {
    return g_signal_connect_data(G_OBJECT(w), signal_name, callback, user_data, NULL, (GConnectFlags)0);
}

#endif // STRATA_CGTK4_ADWAITA_SHIM_H
