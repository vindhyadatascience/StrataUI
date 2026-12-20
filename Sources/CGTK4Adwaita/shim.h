#ifndef TEPUI_CGTK4_ADWAITA_SHIM_H
#define TEPUI_CGTK4_ADWAITA_SHIM_H

#include <adwaita.h>
#include <stdlib.h>

// Thin inline C helpers to keep Swift C interop clean, memory-safe, and free of
// GObject cast macro issues across GTK 4.14+ and libadwaita 1.5+.

static inline gboolean tepui_gtk_init_headless_safe(void) {
    if (!gtk_is_initialized()) {
        if (!gtk_init_check()) {
            return FALSE;
        }
        adw_init();
    }
    return TRUE;
}

static inline GtkWidget *tepui_ref_sink_widget(GtkWidget *w) {
    if (w) {
        g_object_ref_sink(G_OBJECT(w));
    }
    return w;
}

static inline void tepui_unref_widget(GtkWidget *w) {
    if (w) {
        gtk_widget_unparent(w);
        g_object_unref(G_OBJECT(w));
    }
}

static inline const char *tepui_widget_get_type_name(GtkWidget *w) {
    return w ? G_OBJECT_TYPE_NAME(w) : "";
}

// MARK: - Leaf Control Property Setters & Getters

static inline void tepui_label_set_text(GtkWidget *w, const char *text) {
    gtk_label_set_text(GTK_LABEL(w), text ? text : "");
}

static inline const char *tepui_label_get_text(GtkWidget *w) {
    const char *txt = gtk_label_get_text(GTK_LABEL(w));
    return txt ? txt : "";
}

static inline void tepui_button_set_label(GtkWidget *w, const char *label) {
    gtk_button_set_label(GTK_BUTTON(w), label ? label : "");
}

static inline const char *tepui_button_get_label(GtkWidget *w) {
    const char *lbl = gtk_button_get_label(GTK_BUTTON(w));
    return lbl ? lbl : "";
}

static inline void tepui_switch_set_active(GtkWidget *w, gboolean active) {
    gtk_switch_set_active(GTK_SWITCH(w), active);
}

static inline gboolean tepui_switch_get_active(GtkWidget *w) {
    return gtk_switch_get_active(GTK_SWITCH(w));
}

static inline void tepui_entry_set_text(GtkWidget *w, const char *text) {
    gtk_editable_set_text(GTK_EDITABLE(w), text ? text : "");
}

static inline const char *tepui_entry_get_text(GtkWidget *w) {
    const char *txt = gtk_editable_get_text(GTK_EDITABLE(w));
    return txt ? txt : "";
}

static inline void tepui_entry_set_placeholder(GtkWidget *w, const char *placeholder) {
    gtk_entry_set_placeholder_text(GTK_ENTRY(w), placeholder ? placeholder : "");
}

static inline void tepui_image_set_icon(GtkWidget *w, const char *icon_name) {
    gtk_image_set_from_icon_name(GTK_IMAGE(w), icon_name ? icon_name : "image-missing-symbolic");
}

static inline gboolean tepui_image_set_from_bytes(GtkWidget *w, const unsigned char *data, gsize length) {
    if (!w || !data || length == 0) return FALSE;
    GBytes *bytes = g_bytes_new(data, length);
    GError *err = NULL;
    GdkTexture *tex = gdk_texture_new_from_bytes(bytes, &err);
    g_bytes_unref(bytes);
    if (err) {
        g_error_free(err);
        return FALSE;
    }
    if (!tex) return FALSE;
    gtk_image_set_from_paintable(GTK_IMAGE(w), GDK_PAINTABLE(tex));
    g_object_unref(tex);
    return TRUE;
}

static inline gboolean tepui_image_has_paintable(GtkWidget *w) {
    return (w && gtk_image_get_paintable(GTK_IMAGE(w)) != NULL) ? TRUE : FALSE;
}

static inline void tepui_label_set_alignment(GtkWidget *w, int align_code) {
    if (!w) return;
    if (align_code == 1) {
        gtk_label_set_xalign(GTK_LABEL(w), 0.5f);
        gtk_label_set_justify(GTK_LABEL(w), GTK_JUSTIFY_CENTER);
    } else if (align_code == 2) {
        gtk_label_set_xalign(GTK_LABEL(w), 1.0f);
        gtk_label_set_justify(GTK_LABEL(w), GTK_JUSTIFY_RIGHT);
    } else {
        gtk_label_set_xalign(GTK_LABEL(w), 0.0f);
        gtk_label_set_justify(GTK_LABEL(w), GTK_JUSTIFY_LEFT);
    }
}

static inline float tepui_label_get_xalign(GtkWidget *widget) {
    if (!widget) return 0.0f;
    return gtk_label_get_xalign(GTK_LABEL(widget));
}

static inline int tepui_widget_get_width_request(GtkWidget *widget) {
    if (!widget) return -1;
    int width = -1;
    int height = -1;
    gtk_widget_get_size_request(widget, &width, &height);
    return width;
}

static inline void tepui_button_apply_style(GtkWidget *w, gboolean prominent, gboolean destructive) {
    if (!w) return;
    if (destructive) {
        gtk_widget_add_css_class(w, "destructive-action");
        gtk_widget_remove_css_class(w, "suggested-action");
    } else if (prominent) {
        gtk_widget_add_css_class(w, "suggested-action");
        gtk_widget_remove_css_class(w, "destructive-action");
    } else {
        gtk_widget_remove_css_class(w, "suggested-action");
        gtk_widget_remove_css_class(w, "destructive-action");
    }
}

static inline void tepui_scrolled_window_set_axes(GtkWidget *w, gboolean allow_h, gboolean allow_v) {
    if (!w) return;
    gtk_scrolled_window_set_policy(
        GTK_SCROLLED_WINDOW(w),
        allow_h ? GTK_POLICY_AUTOMATIC : GTK_POLICY_NEVER,
        allow_v ? GTK_POLICY_AUTOMATIC : GTK_POLICY_NEVER
    );
}

static inline gboolean tepui_scrolled_window_allows_horizontal(GtkWidget *w) {
    if (!w) return FALSE;
    GtkPolicyType h = GTK_POLICY_NEVER;
    GtkPolicyType v = GTK_POLICY_NEVER;
    gtk_scrolled_window_get_policy(GTK_SCROLLED_WINDOW(w), &h, &v);
    return h != GTK_POLICY_NEVER ? TRUE : FALSE;
}

static inline GtkWidget *tepui_menu_button_new(const char *label) {
    GtkWidget *btn = gtk_menu_button_new();
    gtk_menu_button_set_label(GTK_MENU_BUTTON(btn), (label && label[0] != '\0') ? label : "Menu");
    GtkWidget *popover = gtk_popover_new();
    GtkWidget *box = gtk_box_new(GTK_ORIENTATION_VERTICAL, 4);
    gtk_popover_set_child(GTK_POPOVER(popover), box);
    gtk_menu_button_set_popover(GTK_MENU_BUTTON(btn), popover);
    g_object_set_data(G_OBJECT(btn), "tepui-menu-box", box);
    return btn;
}

static inline void tepui_menu_button_set_label(GtkWidget *w, const char *label) {
    if (!w) return;
    gtk_menu_button_set_label(GTK_MENU_BUTTON(w), (label && label[0] != '\0') ? label : "Menu");
}

static inline GtkWidget *tepui_menu_button_get_box(GtkWidget *w) {
    if (!w) return NULL;
    return (GtkWidget *)g_object_get_data(G_OBJECT(w), "tepui-menu-box");
}

static inline void tepui_widget_set_expand(GtkWidget *w, gboolean hexpand, gboolean vexpand) {
    if (!w) return;
    gtk_widget_set_hexpand(w, hexpand);
    gtk_widget_set_vexpand(w, vexpand);
}

static inline gboolean tepui_widget_get_hexpand(GtkWidget *w) {
    return (w && gtk_widget_get_hexpand(w)) ? TRUE : FALSE;
}

static inline GtkAlign tepui_align_from_code(int code) {
    switch (code) {
    case 1: return GTK_ALIGN_START;
    case 2: return GTK_ALIGN_CENTER;
    case 3: return GTK_ALIGN_END;
    default: return GTK_ALIGN_FILL;
    }
}

static inline void tepui_widget_set_align(GtkWidget *w, int halign, int valign) {
    if (!w) return;
    if (halign >= 0) gtk_widget_set_halign(w, tepui_align_from_code(halign));
    if (valign >= 0) gtk_widget_set_valign(w, tepui_align_from_code(valign));
}

static inline void tepui_spinner_start(GtkWidget *w) {
    gtk_spinner_start(GTK_SPINNER(w));
}

static inline void tepui_progress_bar_set_fraction(GtkWidget *w, double fraction) {
    if (fraction < 0.0) fraction = 0.0;
    if (fraction > 1.0) fraction = 1.0;
    gtk_progress_bar_set_fraction(GTK_PROGRESS_BAR(w), fraction);
}

static inline double tepui_progress_bar_get_fraction(GtkWidget *w) {
    return gtk_progress_bar_get_fraction(GTK_PROGRESS_BAR(w));
}

static inline void tepui_level_bar_configure(GtkWidget *w, double min_val, double max_val, double value) {
    gtk_level_bar_set_min_value(GTK_LEVEL_BAR(w), min_val);
    gtk_level_bar_set_max_value(GTK_LEVEL_BAR(w), max_val > min_val ? max_val : min_val + 1.0);
    gtk_level_bar_set_value(GTK_LEVEL_BAR(w), value);
}

static inline double tepui_level_bar_get_value(GtkWidget *w) {
    return gtk_level_bar_get_value(GTK_LEVEL_BAR(w));
}

static inline GtkWidget *tepui_dropdown_new(void) {
    return gtk_drop_down_new(G_LIST_MODEL(gtk_string_list_new(NULL)), NULL);
}

static inline void tepui_dropdown_set_options(GtkWidget *w, const char *const *options, int count) {
    GtkStringList *list = gtk_string_list_new(NULL);
    for (int i = 0; i < count; i++) {
        gtk_string_list_append(list, options[i] ? options[i] : "");
    }
    gtk_drop_down_set_model(GTK_DROP_DOWN(w), G_LIST_MODEL(list));
    g_object_unref(list);
}

static inline void tepui_dropdown_set_selected(GtkWidget *w, guint index) {
    gtk_drop_down_set_selected(GTK_DROP_DOWN(w), index);
}

static inline guint tepui_dropdown_get_selected(GtkWidget *w) {
    return gtk_drop_down_get_selected(GTK_DROP_DOWN(w));
}

static inline void tepui_paned_set_children(GtkWidget *paned, GtkWidget *start, GtkWidget *end) {
    if (start && gtk_widget_get_parent(start) != NULL) {
        gtk_widget_unparent(start);
    }
    if (end && gtk_widget_get_parent(end) != NULL) {
        gtk_widget_unparent(end);
    }
    gtk_paned_set_start_child(GTK_PANED(paned), start);
    gtk_paned_set_end_child(GTK_PANED(paned), end);
}

// MARK: - Cairo Canvas Drawing Helpers

typedef void (*tepui_cairo_draw_fn)(void *ctx, cairo_t *cr, int width, int height);

typedef struct {
    tepui_cairo_draw_fn fn;
    void *ctx;
} tepui_cairo_draw_closure;

static inline void tepui_cairo_draw_trampoline(GtkDrawingArea *area, cairo_t *cr, int width, int height, gpointer user_data) {
    (void)area;
    tepui_cairo_draw_closure *c = (tepui_cairo_draw_closure *)user_data;
    if (c && c->fn) {
        c->fn(c->ctx, cr, width, height);
    }
}

static inline void tepui_drawing_area_set_draw_fn(GtkWidget *area, tepui_cairo_draw_fn fn, void *ctx) {
    tepui_cairo_draw_closure *c = (tepui_cairo_draw_closure *)malloc(sizeof(tepui_cairo_draw_closure));
    if (!c) return;
    c->fn = fn;
    c->ctx = ctx;
    gtk_drawing_area_set_draw_func(GTK_DRAWING_AREA(area), tepui_cairo_draw_trampoline, c, free);
}

static inline void tepui_cairo_set_rgba(cairo_t *cr, double r, double g, double b, double a) {
    cairo_set_source_rgba(cr, r, g, b, a);
}

static inline void tepui_cairo_move_to(cairo_t *cr, double x, double y) {
    cairo_move_to(cr, x, y);
}

static inline void tepui_cairo_line_to(cairo_t *cr, double x, double y) {
    cairo_line_to(cr, x, y);
}

static inline void tepui_cairo_rect(cairo_t *cr, double x, double y, double w, double h) {
    cairo_rectangle(cr, x, y, w, h);
}

static inline void tepui_cairo_arc(cairo_t *cr, double cx, double cy, double r, double a1, double a2) {
    cairo_arc(cr, cx, cy, r, a1, a2);
}

static inline void tepui_cairo_close_path(cairo_t *cr) {
    cairo_close_path(cr);
}

static inline void tepui_cairo_set_line_width(cairo_t *cr, double w) {
    cairo_set_line_width(cr, w);
}

static inline void tepui_cairo_fill(cairo_t *cr) {
    cairo_fill(cr);
}

static inline void tepui_cairo_stroke(cairo_t *cr) {
    cairo_stroke(cr);
}

static inline void tepui_cairo_clip_rect(cairo_t *cr, double x, double y, double w, double h) {
    cairo_rectangle(cr, x, y, w, h);
    cairo_clip(cr);
}

// MARK: - Container Child Reconciliation

static inline void tepui_box_clear_and_append(GtkWidget *box, GtkWidget *const *children, int count) {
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

static inline void tepui_box_set_spacing(GtkWidget *box, int spacing) {
    gtk_box_set_spacing(GTK_BOX(box), spacing);
}

static inline void tepui_box_set_orientation(GtkWidget *box, gboolean horizontal) {
    gtk_orientable_set_orientation(
        GTK_ORIENTABLE(box),
        horizontal ? GTK_ORIENTATION_HORIZONTAL : GTK_ORIENTATION_VERTICAL
    );
}

static inline gboolean tepui_box_is_horizontal(GtkWidget *box) {
    return gtk_orientable_get_orientation(GTK_ORIENTABLE(box)) == GTK_ORIENTATION_HORIZONTAL ? TRUE : FALSE;
}

static inline GtkWidget *tepui_box_nth_child(GtkWidget *box, int index) {
    GtkWidget *child = gtk_widget_get_first_child(box);
    int i = 0;
    while (child && i < index) {
        child = gtk_widget_get_next_sibling(child);
        i++;
    }
    return child;
}

static inline int tepui_box_child_count(GtkWidget *box) {
    if (!box) return 0;
    int count = 0;
    GtkWidget *child = gtk_widget_get_first_child(box);
    while (child) {
        count++;
        child = gtk_widget_get_next_sibling(child);
    }
    return count;
}

static inline void tepui_widget_add_css_class(GtkWidget *w, const char *css_class) {
    if (!w || !css_class || css_class[0] == '\0') return;
    if (!gtk_widget_has_css_class(w, css_class)) {
        gtk_widget_add_css_class(w, css_class);
    }
}

static inline void tepui_scrolled_window_set_child(GtkWidget *scroller, GtkWidget *child) {
    if (child && gtk_widget_get_parent(child) != NULL) {
        gtk_widget_unparent(child);
    }
    gtk_scrolled_window_set_child(GTK_SCROLLED_WINDOW(scroller), child);
}

static inline void tepui_frame_set_child(GtkWidget *frame, GtkWidget *child) {
    if (child && gtk_widget_get_parent(child) != NULL) {
        gtk_widget_unparent(child);
    }
    gtk_frame_set_child(GTK_FRAME(frame), child);
}

static inline void tepui_expander_set_child(GtkWidget *expander, GtkWidget *child) {
    if (child && gtk_widget_get_parent(child) != NULL) {
        gtk_widget_unparent(child);
    }
    gtk_expander_set_child(GTK_EXPANDER(expander), child);
}

static inline void tepui_expander_set_expanded(GtkWidget *expander, gboolean expanded) {
    gtk_expander_set_expanded(GTK_EXPANDER(expander), expanded);
}

static inline void tepui_button_set_child(GtkWidget *button, GtkWidget *child) {
    if (child && gtk_widget_get_parent(child) != NULL) {
        gtk_widget_unparent(child);
    }
    gtk_button_set_child(GTK_BUTTON(button), child);
}

static inline void tepui_range_set_value(GtkWidget *scale, double value) {
    gtk_range_set_value(GTK_RANGE(scale), value);
}

static inline void tepui_spin_button_set_value(GtkWidget *spin, double value) {
    gtk_spin_button_set_value(GTK_SPIN_BUTTON(spin), value);
}

static inline void tepui_status_page_configure(GtkWidget *page, const char *title, const char *desc, const char *icon) {
    adw_status_page_set_title(ADW_STATUS_PAGE(page), title ? title : "");
    adw_status_page_set_description(ADW_STATUS_PAGE(page), desc ? desc : "");
    adw_status_page_set_icon_name(ADW_STATUS_PAGE(page), icon ? icon : "dialog-information-symbolic");
}

static inline void tepui_list_box_clear_and_append(GtkWidget *listBox, GtkWidget *const *children, int count) {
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

static inline void tepui_split_view_set_panes(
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

static inline void tepui_apply_margins(GtkWidget *w, int top, int bottom, int start, int end) {
    gtk_widget_set_margin_top(w, top);
    gtk_widget_set_margin_bottom(w, bottom);
    gtk_widget_set_margin_start(w, start);
    gtk_widget_set_margin_end(w, end);
}

static inline void tepui_widget_set_size_request(GtkWidget *w, int width, int height) {
    gtk_widget_set_size_request(w, width, height);
}

static inline void tepui_provider_destroy_notify(gpointer data) {
    GtkCssProvider *provider = GTK_CSS_PROVIDER(data);
    GdkDisplay *display = gdk_display_get_default();
    if (display && provider) {
        gtk_style_context_remove_provider_for_display(display, GTK_STYLE_PROVIDER(provider));
    }
    if (provider) {
        g_object_unref(provider);
    }
}

static inline void tepui_apply_widget_css(GtkWidget *w, const char *css_class, const char *css_rules) {
    if (!w || !css_class) return;
    GdkDisplay *display = gdk_display_get_default();
    if (!display) return;

    if (!css_rules || css_rules[0] == '\0') {
        g_object_set_data(G_OBJECT(w), "tepui-css-provider", NULL);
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
    g_object_set_data_full(G_OBJECT(w), "tepui-css-provider", provider, tepui_provider_destroy_notify);
    if (!gtk_widget_has_css_class(w, css_class)) {
        gtk_widget_add_css_class(w, css_class);
    }
}

// MARK: - Type-Safe GObject Signal Trampolines

typedef void (*tepui_void_fn)(void *ctx);
typedef void (*tepui_bool_fn)(void *ctx, gboolean value);
typedef void (*tepui_text_fn)(void *ctx, const char *text);
typedef void (*tepui_int_fn)(void *ctx, int value);
typedef void (*tepui_double_fn)(void *ctx, double value);

typedef struct {
    tepui_void_fn fn;
    void *ctx;
} tepui_void_closure;

typedef struct {
    tepui_bool_fn fn;
    void *ctx;
} tepui_bool_closure;

typedef struct {
    tepui_text_fn fn;
    void *ctx;
} tepui_text_closure;

typedef struct {
    tepui_int_fn fn;
    void *ctx;
} tepui_int_closure;

typedef struct {
    tepui_double_fn fn;
    void *ctx;
} tepui_double_closure;

static inline void tepui_free_closure(gpointer data, GClosure *closure) {
    (void)closure;
    free(data);
}

typedef struct {
    tepui_int_fn fn;
    void *ctx;
    int index;
} tepui_indexed_click_closure;

static inline void tepui_on_indexed_button_clicked(GtkButton *button, gpointer user_data) {
    (void)button;
    tepui_indexed_click_closure *c = (tepui_indexed_click_closure *)user_data;
    if (c && c->fn) {
        c->fn(c->ctx, c->index);
    }
}

static inline GtkWidget *tepui_tab_button_new(
    const char *label,
    const char *icon_name,
    gboolean selected,
    tepui_int_fn fn,
    void *ctx,
    int index
) {
    GtkWidget *btn = gtk_button_new();
    GtkWidget *row = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 6);
    if (icon_name && icon_name[0] != '\0') {
        GtkWidget *img = gtk_image_new_from_icon_name(icon_name);
        gtk_box_append(GTK_BOX(row), img);
    }
    GtkWidget *lbl = gtk_label_new(label ? label : "");
    gtk_box_append(GTK_BOX(row), lbl);
    gtk_button_set_child(GTK_BUTTON(btn), row);
    gtk_widget_add_css_class(btn, selected ? "suggested-action" : "flat");

    if (fn) {
        tepui_indexed_click_closure *c = (tepui_indexed_click_closure *)malloc(sizeof(tepui_indexed_click_closure));
        if (c) {
            c->fn = fn;
            c->ctx = ctx;
            c->index = index;
            g_signal_connect_data(
                G_OBJECT(btn),
                "clicked",
                G_CALLBACK(tepui_on_indexed_button_clicked),
                c,
                tepui_free_closure,
                (GConnectFlags)0
            );
        }
    }
    return btn;
}

static inline void tepui_on_button_clicked(GtkButton *button, gpointer user_data) {
    (void)button;
    tepui_void_closure *c = (tepui_void_closure *)user_data;
    if (c && c->fn) {
        c->fn(c->ctx);
    }
}

static inline gulong tepui_connect_clicked(GtkWidget *button, tepui_void_fn fn, void *ctx) {
    tepui_void_closure *c = (tepui_void_closure *)malloc(sizeof(tepui_void_closure));
    if (!c) return 0;
    c->fn = fn;
    c->ctx = ctx;
    return g_signal_connect_data(
        G_OBJECT(button),
        "clicked",
        G_CALLBACK(tepui_on_button_clicked),
        c,
        tepui_free_closure,
        (GConnectFlags)0
    );
}

static inline void tepui_on_switch_notify_active(GObject *object, GParamSpec *pspec, gpointer user_data) {
    (void)pspec;
    tepui_bool_closure *c = (tepui_bool_closure *)user_data;
    if (c && c->fn) {
        gboolean active = gtk_switch_get_active(GTK_SWITCH(object));
        c->fn(c->ctx, active);
    }
}

static inline gulong tepui_connect_switch_active(GtkWidget *sw, tepui_bool_fn fn, void *ctx) {
    tepui_bool_closure *c = (tepui_bool_closure *)malloc(sizeof(tepui_bool_closure));
    if (!c) return 0;
    c->fn = fn;
    c->ctx = ctx;
    return g_signal_connect_data(
        G_OBJECT(sw),
        "notify::active",
        G_CALLBACK(tepui_on_switch_notify_active),
        c,
        tepui_free_closure,
        (GConnectFlags)0
    );
}

static inline void tepui_on_editable_changed(GtkEditable *editable, gpointer user_data) {
    tepui_text_closure *c = (tepui_text_closure *)user_data;
    if (c && c->fn) {
        const char *text = gtk_editable_get_text(editable);
        c->fn(c->ctx, text ? text : "");
    }
}

static inline gulong tepui_connect_editable_changed(GtkWidget *entry, tepui_text_fn fn, void *ctx) {
    tepui_text_closure *c = (tepui_text_closure *)malloc(sizeof(tepui_text_closure));
    if (!c) return 0;
    c->fn = fn;
    c->ctx = ctx;
    return g_signal_connect_data(
        G_OBJECT(entry),
        "changed",
        G_CALLBACK(tepui_on_editable_changed),
        c,
        tepui_free_closure,
        (GConnectFlags)0
    );
}

static inline void tepui_on_entry_activate(GtkEntry *entry, gpointer user_data) {
    (void)entry;
    tepui_void_closure *c = (tepui_void_closure *)user_data;
    if (c && c->fn) {
        c->fn(c->ctx);
    }
}

static inline gulong tepui_connect_entry_activate(GtkWidget *entry, tepui_void_fn fn, void *ctx) {
    tepui_void_closure *c = (tepui_void_closure *)malloc(sizeof(tepui_void_closure));
    if (!c) return 0;
    c->fn = fn;
    c->ctx = ctx;
    return g_signal_connect_data(
        G_OBJECT(entry),
        "activate",
        G_CALLBACK(tepui_on_entry_activate),
        c,
        tepui_free_closure,
        (GConnectFlags)0
    );
}

static inline void tepui_on_dropdown_notify_selected(GObject *object, GParamSpec *pspec, gpointer user_data) {
    (void)pspec;
    tepui_int_closure *c = (tepui_int_closure *)user_data;
    if (c && c->fn) {
        guint selected = gtk_drop_down_get_selected(GTK_DROP_DOWN(object));
        if (selected != GTK_INVALID_LIST_POSITION) {
            c->fn(c->ctx, (int)selected);
        }
    }
}

static inline gulong tepui_connect_dropdown_selected(GtkWidget *dd, tepui_int_fn fn, void *ctx) {
    tepui_int_closure *c = (tepui_int_closure *)malloc(sizeof(tepui_int_closure));
    if (!c) return 0;
    c->fn = fn;
    c->ctx = ctx;
    return g_signal_connect_data(
        G_OBJECT(dd),
        "notify::selected",
        G_CALLBACK(tepui_on_dropdown_notify_selected),
        c,
        tepui_free_closure,
        (GConnectFlags)0
    );
}

static inline void tepui_on_range_value_changed(GtkRange *range, gpointer user_data) {
    tepui_double_closure *c = (tepui_double_closure *)user_data;
    if (c && c->fn) {
        c->fn(c->ctx, gtk_range_get_value(range));
    }
}

static inline gulong tepui_connect_range_changed(GtkWidget *scale, tepui_double_fn fn, void *ctx) {
    tepui_double_closure *c = (tepui_double_closure *)malloc(sizeof(tepui_double_closure));
    if (!c) return 0;
    c->fn = fn;
    c->ctx = ctx;
    return g_signal_connect_data(
        G_OBJECT(scale),
        "value-changed",
        G_CALLBACK(tepui_on_range_value_changed),
        c,
        tepui_free_closure,
        (GConnectFlags)0
    );
}

static inline void tepui_disconnect_handler(GtkWidget *w, gulong handler_id) {
    if (w && handler_id != 0 && g_signal_handler_is_connected(G_OBJECT(w), handler_id)) {
        g_signal_handler_disconnect(G_OBJECT(w), handler_id);
    }
}

static inline void tepui_simulate_button_click(GtkWidget *button) {
    if (button) {
        g_signal_emit_by_name(G_OBJECT(button), "clicked");
    }
}

static inline void tepui_on_gesture_released(
    GtkGestureClick *gesture,
    int n_press,
    double x,
    double y,
    gpointer user_data
) {
    (void)gesture;
    (void)n_press;
    (void)x;
    (void)y;
    tepui_void_closure *c = (tepui_void_closure *)user_data;
    if (c && c->fn) {
        c->fn(c->ctx);
    }
}

static inline void tepui_disconnect_tap_gesture(GtkWidget *w) {
    if (!w) return;
    GtkEventController *existing = (GtkEventController *)g_object_get_data(G_OBJECT(w), "tepui-tap-gesture");
    if (existing) {
        gtk_widget_remove_controller(w, existing);
        g_object_set_data(G_OBJECT(w), "tepui-tap-gesture", NULL);
    }
}

static inline void tepui_connect_tap_gesture(GtkWidget *w, tepui_void_fn fn, void *ctx) {
    if (!w) return;
    tepui_disconnect_tap_gesture(w);
    if (!fn) return;
    GtkGesture *gesture = gtk_gesture_click_new();
    tepui_void_closure *c = (tepui_void_closure *)malloc(sizeof(tepui_void_closure));
    if (!c) {
        g_object_unref(gesture);
        return;
    }
    c->fn = fn;
    c->ctx = ctx;
    g_signal_connect_data(
        G_OBJECT(gesture),
        "released",
        G_CALLBACK(tepui_on_gesture_released),
        c,
        tepui_free_closure,
        (GConnectFlags)0
    );
    gtk_widget_add_controller(w, GTK_EVENT_CONTROLLER(gesture));
    g_object_set_data(G_OBJECT(w), "tepui-tap-gesture", gesture);
}

static inline void tepui_simulate_tap_gesture(GtkWidget *w) {
    if (!w) return;
    GtkGesture *gesture = (GtkGesture *)g_object_get_data(G_OBJECT(w), "tepui-tap-gesture");
    if (gesture) {
        g_signal_emit_by_name(G_OBJECT(gesture), "released", 1, 0.0, 0.0);
    }
}

// MARK: - GLib Main Loop Idle Dispatch & AdwApplication Window Hosting

static inline gboolean tepui_idle_trampoline(gpointer user_data) {
    tepui_void_closure *c = (tepui_void_closure *)user_data;
    if (c && c->fn) {
        c->fn(c->ctx);
    }
    free(c);
    return G_SOURCE_REMOVE;
}

static inline guint tepui_schedule_idle(tepui_void_fn fn, void *ctx) {
    tepui_void_closure *c = (tepui_void_closure *)malloc(sizeof(tepui_void_closure));
    if (!c) return 0;
    c->fn = fn;
    c->ctx = ctx;
    return g_idle_add(tepui_idle_trampoline, c);
}

static inline void tepui_glib_iterate_pending(void) {
    while (g_main_context_iteration(NULL, FALSE)) {
        // Drain all queued idle/event sources without blocking.
    }
}

// MARK: - libadwaita AdwStyleManager Dark Mode Sync

static inline gboolean tepui_adw_style_manager_get_dark(void) {
    AdwStyleManager *manager = adw_style_manager_get_default();
    return manager ? adw_style_manager_get_dark(manager) : FALSE;
}

static inline void tepui_adw_style_manager_set_color_scheme(int force_dark) {
    AdwStyleManager *manager = adw_style_manager_get_default();
    if (!manager) return;
    if (force_dark > 0) {
        adw_style_manager_set_color_scheme(manager, ADW_COLOR_SCHEME_FORCE_DARK);
    } else if (force_dark < 0) {
        adw_style_manager_set_color_scheme(manager, ADW_COLOR_SCHEME_FORCE_LIGHT);
    } else {
        adw_style_manager_set_color_scheme(manager, ADW_COLOR_SCHEME_DEFAULT);
    }
}

static inline void tepui_on_style_manager_notify_dark(GObject *object, GParamSpec *pspec, gpointer user_data) {
    (void)pspec;
    tepui_bool_closure *c = (tepui_bool_closure *)user_data;
    if (c && c->fn) {
        gboolean is_dark = adw_style_manager_get_dark(ADW_STYLE_MANAGER(object));
        c->fn(c->ctx, is_dark);
    }
}

static inline gulong tepui_adw_style_manager_connect_dark(tepui_bool_fn fn, void *ctx) {
    AdwStyleManager *manager = adw_style_manager_get_default();
    if (!manager) return 0;
    tepui_bool_closure *c = (tepui_bool_closure *)malloc(sizeof(tepui_bool_closure));
    if (!c) return 0;
    c->fn = fn;
    c->ctx = ctx;
    return g_signal_connect_data(
        G_OBJECT(manager),
        "notify::dark",
        G_CALLBACK(tepui_on_style_manager_notify_dark),
        c,
        tepui_free_closure,
        (GConnectFlags)0
    );
}

static inline void tepui_adw_style_manager_disconnect(gulong handler_id) {
    AdwStyleManager *manager = adw_style_manager_get_default();
    if (manager && handler_id != 0 && g_signal_handler_is_connected(G_OBJECT(manager), handler_id)) {
        g_signal_handler_disconnect(G_OBJECT(manager), handler_id);
    }
}

static inline void tepui_on_app_activate(GApplication *app, gpointer user_data) {
    (void)app;
    tepui_void_closure *c = (tepui_void_closure *)user_data;
    if (c && c->fn) {
        c->fn(c->ctx);
    }
}

static inline AdwApplication *tepui_adw_app_new(const char *app_id) {
    return adw_application_new(app_id ? app_id : "dev.tepui.app", G_APPLICATION_DEFAULT_FLAGS);
}

static inline gulong tepui_adw_app_connect_activate(AdwApplication *app, tepui_void_fn fn, void *ctx) {
    tepui_void_closure *c = (tepui_void_closure *)malloc(sizeof(tepui_void_closure));
    if (!c) return 0;
    c->fn = fn;
    c->ctx = ctx;
    return g_signal_connect_data(
        G_OBJECT(app),
        "activate",
        G_CALLBACK(tepui_on_app_activate),
        c,
        tepui_free_closure,
        (GConnectFlags)0
    );
}

static inline GtkWidget *tepui_adw_window_new(AdwApplication *app, const char *title, int width, int height) {
    GtkWidget *win = adw_application_window_new(GTK_APPLICATION(app));
    gtk_window_set_title(GTK_WINDOW(win), title ? title : "TepUI");
    gtk_window_set_default_size(GTK_WINDOW(win), width, height);
    return win;
}

static inline void tepui_adw_window_set_content(GtkWidget *win, GtkWidget *content) {
    if (content && gtk_widget_get_parent(content) != NULL) {
        gtk_widget_unparent(content);
    }
    adw_application_window_set_content(ADW_APPLICATION_WINDOW(win), content);
}

static inline void tepui_window_present(GtkWidget *win) {
    if (win) {
        gtk_window_present(GTK_WINDOW(win));
    }
}

static inline int tepui_adw_app_run(AdwApplication *app) {
    return g_application_run(G_APPLICATION(app), 0, NULL);
}

#endif // TEPUI_CGTK4_ADWAITA_SHIM_H
