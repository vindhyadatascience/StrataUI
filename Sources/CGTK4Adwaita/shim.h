#ifndef TEPUI_CGTK4_ADWAITA_SHIM_H
#define TEPUI_CGTK4_ADWAITA_SHIM_H

#include <math.h>
#include <glib/gstdio.h>
#include <adwaita.h>
#include <dlfcn.h>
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

static inline void tepui_detach_from_parent(GtkWidget *w) {
    if (!w) return;
    GtkWidget *parent = gtk_widget_get_parent(w);
    if (!parent) return;
    // A window has its content in widgets of its own, and would later take it away from its new parent.
    GtkRoot *root = gtk_widget_get_root(w);
    if (ADW_IS_WINDOW(root) && adw_window_get_content(ADW_WINDOW(root)) == w) {
        adw_window_set_content(ADW_WINDOW(root), NULL);
        return;
    }
    if (ADW_IS_APPLICATION_WINDOW(root) && adw_application_window_get_content(ADW_APPLICATION_WINDOW(root)) == w) {
        adw_application_window_set_content(ADW_APPLICATION_WINDOW(root), NULL);
        return;
    }
    if (GTK_IS_POPOVER(parent)) {
        if (gtk_popover_get_child(GTK_POPOVER(parent)) == w) {
            gtk_popover_set_child(GTK_POPOVER(parent), NULL);
            return;
        }
    } else if (gtk_widget_get_parent(parent) != NULL && GTK_IS_POPOVER(gtk_widget_get_parent(parent))) {
        GtkWidget *popover = gtk_widget_get_parent(parent);
        if (gtk_popover_get_child(GTK_POPOVER(popover)) == w) {
            gtk_popover_set_child(GTK_POPOVER(popover), NULL);
            return;
        }
    } else if (ADW_IS_DIALOG(parent)) {
        if (adw_dialog_get_child(ADW_DIALOG(parent)) == w) {
            adw_dialog_set_child(ADW_DIALOG(parent), NULL);
            return;
        }
    } else if (gtk_widget_get_ancestor(w, ADW_TYPE_DIALOG) != NULL &&
               adw_dialog_get_child(ADW_DIALOG(gtk_widget_get_ancestor(w, ADW_TYPE_DIALOG))) == w) {
        adw_dialog_set_child(ADW_DIALOG(gtk_widget_get_ancestor(w, ADW_TYPE_DIALOG)), NULL);
        return;
    } else if (ADW_IS_STATUS_PAGE(parent)) {
        if (adw_status_page_get_child(ADW_STATUS_PAGE(parent)) == w) {
            adw_status_page_set_child(ADW_STATUS_PAGE(parent), NULL);
            return;
        }
    } else if (ADW_IS_NAVIGATION_PAGE(parent)) {
        if (adw_navigation_page_get_child(ADW_NAVIGATION_PAGE(parent)) == w) {
            adw_navigation_page_set_child(ADW_NAVIGATION_PAGE(parent), NULL);
            return;
        }
    } else if (GTK_IS_BOX(parent)) {
        gtk_box_remove(GTK_BOX(parent), w);
        return;
    } else if (GTK_IS_LIST_BOX_ROW(parent)) {
        if (gtk_list_box_row_get_child(GTK_LIST_BOX_ROW(parent)) == w) {
            gtk_list_box_row_set_child(GTK_LIST_BOX_ROW(parent), NULL);
            return;
        }
    } else if (GTK_IS_LIST_BOX(parent)) {
        gtk_list_box_remove(GTK_LIST_BOX(parent), w);
        return;
    } else if (GTK_IS_GRID(parent)) {
        gtk_grid_remove(GTK_GRID(parent), w);
        return;
    } else if (GTK_IS_OVERLAY(parent)) {
        if (gtk_overlay_get_child(GTK_OVERLAY(parent)) == w) {
            gtk_overlay_set_child(GTK_OVERLAY(parent), NULL);
        } else {
            gtk_overlay_remove_overlay(GTK_OVERLAY(parent), w);
        }
        return;
    } else if (GTK_IS_SCROLLED_WINDOW(parent)) {
        if (gtk_scrolled_window_get_child(GTK_SCROLLED_WINDOW(parent)) == w) {
            gtk_scrolled_window_set_child(GTK_SCROLLED_WINDOW(parent), NULL);
            return;
        }
    } else if (GTK_IS_VIEWPORT(parent)) {
        if (gtk_viewport_get_child(GTK_VIEWPORT(parent)) == w) {
            gtk_viewport_set_child(GTK_VIEWPORT(parent), NULL);
            return;
        }
    } else if (ADW_IS_BIN(parent)) {
        if (adw_bin_get_child(ADW_BIN(parent)) == w) {
            adw_bin_set_child(ADW_BIN(parent), NULL);
            return;
        }
    } else if (ADW_IS_STATUS_PAGE(parent)) {
        if (adw_status_page_get_child(ADW_STATUS_PAGE(parent)) == w) {
            adw_status_page_set_child(ADW_STATUS_PAGE(parent), NULL);
            return;
        }
    } else if (ADW_IS_TOOLBAR_VIEW(parent)) {
        adw_toolbar_view_remove(ADW_TOOLBAR_VIEW(parent), w);
        return;
    } else if (ADW_IS_HEADER_BAR(parent)) {
        adw_header_bar_remove(ADW_HEADER_BAR(parent), w);
        return;
    } else if (GTK_IS_CENTER_BOX(parent)) {
        if (gtk_center_box_get_start_widget(GTK_CENTER_BOX(parent)) == w) {
            gtk_center_box_set_start_widget(GTK_CENTER_BOX(parent), NULL);
            return;
        }
        if (gtk_center_box_get_center_widget(GTK_CENTER_BOX(parent)) == w) {
            gtk_center_box_set_center_widget(GTK_CENTER_BOX(parent), NULL);
            return;
        }
        if (gtk_center_box_get_end_widget(GTK_CENTER_BOX(parent)) == w) {
            gtk_center_box_set_end_widget(GTK_CENTER_BOX(parent), NULL);
            return;
        }
    } else if (GTK_IS_FRAME(parent)) {
        if (gtk_frame_get_child(GTK_FRAME(parent)) == w) {
            gtk_frame_set_child(GTK_FRAME(parent), NULL);
            return;
        }
    } else if (GTK_IS_EXPANDER(parent)) {
        if (gtk_expander_get_child(GTK_EXPANDER(parent)) == w) {
            gtk_expander_set_child(GTK_EXPANDER(parent), NULL);
            return;
        }
        if (gtk_expander_get_label_widget(GTK_EXPANDER(parent)) == w) {
            gtk_expander_set_label_widget(GTK_EXPANDER(parent), NULL);
            return;
        }
    } else if (ADW_IS_CLAMP(parent)) {
        if (adw_clamp_get_child(ADW_CLAMP(parent)) == w) {
            adw_clamp_set_child(ADW_CLAMP(parent), NULL);
            return;
        }
    } else if (ADW_IS_OVERLAY_SPLIT_VIEW(parent)) {
        if (adw_overlay_split_view_get_content(ADW_OVERLAY_SPLIT_VIEW(parent)) == w) {
            adw_overlay_split_view_set_content(ADW_OVERLAY_SPLIT_VIEW(parent), NULL);
            return;
        }
        if (adw_overlay_split_view_get_sidebar(ADW_OVERLAY_SPLIT_VIEW(parent)) == w) {
            adw_overlay_split_view_set_sidebar(ADW_OVERLAY_SPLIT_VIEW(parent), NULL);
            return;
        }
    } else if (GTK_IS_REVEALER(parent)) {
        if (gtk_revealer_get_child(GTK_REVEALER(parent)) == w) {
            gtk_revealer_set_child(GTK_REVEALER(parent), NULL);
            return;
        }
    } else if (GTK_IS_BUTTON(parent)) {
        if (gtk_button_get_child(GTK_BUTTON(parent)) == w) {
            gtk_button_set_child(GTK_BUTTON(parent), NULL);
            return;
        }
    } else if (ADW_IS_WINDOW(parent)) {
        if (adw_window_get_content(ADW_WINDOW(parent)) == w) {
            adw_window_set_content(ADW_WINDOW(parent), NULL);
            return;
        }
    } else if (ADW_IS_APPLICATION_WINDOW(parent)) {
        if (adw_application_window_get_content(ADW_APPLICATION_WINDOW(parent)) == w) {
            adw_application_window_set_content(ADW_APPLICATION_WINDOW(parent), NULL);
            return;
        }
    } else if (GTK_IS_WINDOW(parent)) {
        if (gtk_window_get_child(GTK_WINDOW(parent)) == w) {
            gtk_window_set_child(GTK_WINDOW(parent), NULL);
            return;
        }
    } else if (GTK_IS_PANED(parent)) {
        if (gtk_paned_get_start_child(GTK_PANED(parent)) == w) {
            gtk_paned_set_start_child(GTK_PANED(parent), NULL);
            return;
        }
        if (gtk_paned_get_end_child(GTK_PANED(parent)) == w) {
            gtk_paned_set_end_child(GTK_PANED(parent), NULL);
            return;
        }
    }
    gtk_widget_unparent(w);
}

static inline void tepui_unref_widget(GtkWidget *w) {
    if (w) {
        tepui_detach_from_parent(w);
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

/// Text with Pango markup, for parts that differ in style, and links.
static inline void tepui_label_set_markup(GtkWidget *w, const char *markup) {
    gtk_label_set_markup(GTK_LABEL(w), markup ? markup : "");
}

/// One of the theme's colors, such as `accent_color`, as #rrggbb.
static inline gboolean tepui_widget_lookup_color(GtkWidget *w, const char *name, char out[8]) {
    GdkRGBA color;
    G_GNUC_BEGIN_IGNORE_DEPRECATIONS
    gboolean found = gtk_style_context_lookup_color(gtk_widget_get_style_context(w), name, &color);
    G_GNUC_END_IGNORE_DEPRECATIONS
    if (found) g_snprintf(out, 8, "#%02x%02x%02x", (int)(color.red * 255 + 0.5), (int)(color.green * 255 + 0.5), (int)(color.blue * 255 + 0.5));
    return found;
}

static inline void tepui_label_set_letter_spacing(GtkWidget *w, double tracking_pt) {
    if (!w || !GTK_IS_LABEL(w)) return;
    if (tracking_pt > 0.001 || tracking_pt < -0.001) {
        PangoAttrList *attrs = pango_attr_list_new();
        PangoAttribute *attr = pango_attr_letter_spacing_new((int)(tracking_pt * PANGO_SCALE));
        pango_attr_list_insert(attrs, attr);
        gtk_label_set_attributes(GTK_LABEL(w), attrs);
        pango_attr_list_unref(attrs);
    } else {
        gtk_label_set_attributes(GTK_LABEL(w), NULL);
    }
}

/// An image in a text. Pango leaves room for it, and the label's pango context draws it.
typedef struct {
    GtkWidget *label;
    GdkPaintable *paintable;
    gboolean has_color;
    GdkRGBA color;
} tepui_text_image;

static inline gpointer tepui_text_image_copy(gconstpointer data) {
    tepui_text_image *copy = g_new(tepui_text_image, 1);
    *copy = *(const tepui_text_image *)data;
    g_object_ref(copy->paintable);
    return copy;
}

static inline void tepui_text_image_free(gpointer data) {
    g_object_unref(((tepui_text_image *)data)->paintable);
    g_free(data);
}

static inline void tepui_text_image_draw(cairo_t *cr, PangoAttrShape *shape, gboolean do_path, gpointer unused) {
    (void)unused;
    tepui_text_image *image = shape->data;
    if (do_path || !image) return;
    double width = shape->ink_rect.width / (double)PANGO_SCALE, height = shape->ink_rect.height / (double)PANGO_SCALE;
    GtkSnapshot *snapshot = gtk_snapshot_new();
    if (GTK_IS_SYMBOLIC_PAINTABLE(image->paintable)) {
        GdkRGBA color = image->color;
        if (!image->has_color) gtk_widget_get_color(image->label, &color);
        gtk_symbolic_paintable_snapshot_symbolic(GTK_SYMBOLIC_PAINTABLE(image->paintable), snapshot, width, height, &color, 1);
    } else {
        gdk_paintable_snapshot(image->paintable, snapshot, width, height);
    }
    GskRenderNode *node = gtk_snapshot_free_to_node(snapshot);
    if (!node) return;
    cairo_save(cr);
    double x, y;
    cairo_get_current_point(cr, &x, &y);
    cairo_translate(cr, x + shape->ink_rect.x / (double)PANGO_SCALE, y + shape->ink_rect.y / (double)PANGO_SCALE);
    gsk_render_node_draw(node, cr);
    cairo_restore(cr);
    gsk_render_node_unref(node);
}

/// Shows an icon, or the image in `file`, in place of the bytes from `start` to `end` of the label's
/// text. An icon is `size` points large, or as large as the text around it if that is 0. `rgba` has
/// four numbers, or is NULL for the color of the label. Comes after the label's other attributes.
static inline gboolean tepui_label_add_image(GtkWidget *w, int start, int end, const char *icon, const char *file, double size, double file_width, double file_height, const double *rgba) {
    if (!w || !GTK_IS_LABEL(w)) return FALSE;
    PangoContext *context = gtk_widget_get_pango_context(w);
    if (size <= 0) {
        const PangoFontDescription *font = pango_context_get_font_description(context);
        size = pango_font_description_get_size(font) / (double)PANGO_SCALE;
        if (!pango_font_description_get_size_is_absolute(font)) size *= pango_cairo_context_get_resolution(context) > 0 ? pango_cairo_context_get_resolution(context) / 72 : 96.0 / 72;
    }
    tepui_text_image image = { .label = w, .has_color = rgba != NULL };
    double width = size * 1.15, height = width, below = size * 0.2;
    if (rgba) image.color = (GdkRGBA){ (float)rgba[0], (float)rgba[1], (float)rgba[2], (float)rgba[3] };
    if (file) {
        GdkTexture *texture = gdk_texture_new_from_filename(file, NULL);
        if (!texture) return FALSE;
        image.paintable = GDK_PAINTABLE(texture);
        width = file_width > 0 ? file_width : gdk_texture_get_width(texture);
        height = file_height > 0 ? file_height : gdk_texture_get_height(texture);
        below = 0;
    } else {
        GtkIconTheme *theme = gtk_icon_theme_get_for_display(gtk_widget_get_display(w));
        image.paintable = GDK_PAINTABLE(gtk_icon_theme_lookup_icon(theme, icon, NULL, (int)(width + 0.5), gtk_widget_get_scale_factor(w), gtk_widget_get_direction(w), GTK_ICON_LOOKUP_FORCE_SYMBOLIC));
    }
    PangoRectangle box = { 0, (int)((below - height) * PANGO_SCALE), (int)(width * PANGO_SCALE), (int)(height * PANGO_SCALE) };
    PangoAttribute *attr = pango_attr_shape_new_with_data(&box, &box, tepui_text_image_copy(&image), tepui_text_image_copy, tepui_text_image_free);
    g_object_unref(image.paintable);
    attr->start_index = start;
    attr->end_index = end;
    PangoAttrList *attrs = gtk_label_get_attributes(GTK_LABEL(w));
    attrs = attrs ? pango_attr_list_copy(attrs) : pango_attr_list_new();
    pango_attr_list_insert(attrs, attr);
    pango_cairo_context_set_shape_renderer(context, tepui_text_image_draw, NULL, NULL);
    gtk_label_set_attributes(GTK_LABEL(w), attrs);
    pango_attr_list_unref(attrs);
    return TRUE;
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

static inline void tepui_check_button_set_active(GtkWidget *w, gboolean active) {
    gtk_check_button_set_active(GTK_CHECK_BUTTON(w), active);
}

static inline gboolean tepui_check_button_get_active(GtkWidget *w) {
    return gtk_check_button_get_active(GTK_CHECK_BUTTON(w));
}

static inline void tepui_check_button_set_label(GtkWidget *w, const char *label) {
    gtk_check_button_set_label(GTK_CHECK_BUTTON(w), label ? label : "");
}

static inline void tepui_toggle_button_set_active(GtkWidget *w, gboolean active) {
    gtk_toggle_button_set_active(GTK_TOGGLE_BUTTON(w), active);
}

static inline gboolean tepui_toggle_button_get_active(GtkWidget *w) {
    return gtk_toggle_button_get_active(GTK_TOGGLE_BUTTON(w));
}

/// The cursor stays where it is, or at the end if it was there. GTK would put it at the start, and the person types on there.
static inline void tepui_entry_set_text(GtkWidget *w, const char *text) {
    GtkEditable *field = GTK_EDITABLE(w);
    int at = gtk_editable_get_position(field);
    gboolean isAtEnd = at >= (int)g_utf8_strlen(gtk_editable_get_text(field), -1);
    gtk_editable_set_text(field, text ? text : "");
    gtk_editable_set_position(field, isAtEnd ? -1 : MIN(at, (int)g_utf8_strlen(gtk_editable_get_text(field), -1)));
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

static inline void tepui_image_set_pixel_size(GtkWidget *w, int pixel_size) {
    if (!w || !GTK_IS_IMAGE(w)) return;
    gtk_image_set_pixel_size(GTK_IMAGE(w), pixel_size);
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

/** Where the text is in a label that is higher: 0 at the top, 1 at the bottom. */
static inline void tepui_label_set_yalign(GtkWidget *w, float y) {
    if (w) gtk_label_set_yalign(GTK_LABEL(w), y);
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

static inline void tepui_scrolled_window_sync_hscroll_policy(GtkWidget *w) {
    if (!w) return;
    GtkWidget *child = gtk_scrolled_window_get_child(GTK_SCROLLED_WINDOW(w));
    if (child && GTK_IS_SCROLLABLE(child)) {
        GtkPolicyType h = GTK_POLICY_NEVER;
        GtkPolicyType v = GTK_POLICY_NEVER;
        gtk_scrolled_window_get_policy(GTK_SCROLLED_WINDOW(w), &h, &v);
        gtk_scrollable_set_hscroll_policy(
            GTK_SCROLLABLE(child),
            (h == GTK_POLICY_AUTOMATIC || h == GTK_POLICY_ALWAYS) ? GTK_SCROLL_NATURAL : GTK_SCROLL_MINIMUM
        );
    }
}

static inline void tepui_scrolled_window_set_axes(GtkWidget *w, gboolean allow_h, gboolean allow_v) {
    if (!w) return;
    gtk_scrolled_window_set_policy(
        GTK_SCROLLED_WINDOW(w),
        allow_h ? GTK_POLICY_AUTOMATIC : (allow_v ? GTK_POLICY_EXTERNAL : GTK_POLICY_NEVER),
        allow_v ? GTK_POLICY_AUTOMATIC : GTK_POLICY_NEVER
    );
    gtk_scrolled_window_set_propagate_natural_height(GTK_SCROLLED_WINDOW(w), !allow_v);
    gtk_scrolled_window_set_propagate_natural_width(GTK_SCROLLED_WINDOW(w), FALSE);
    gtk_widget_set_vexpand(w, allow_v ? TRUE : FALSE);
    tepui_scrolled_window_sync_hscroll_policy(w);
}

/// The view still scrolls; its bars don't show and can't be grabbed.
static inline void tepui_scrolled_window_hide_bars(GtkWidget *w, gboolean hidden) {
    if (!w || !GTK_IS_SCROLLED_WINDOW(w)) return;
    if (hidden) gtk_widget_add_css_class(w, "tepui-no-bars"); else gtk_widget_remove_css_class(w, "tepui-no-bars");
    gtk_widget_set_can_target(gtk_scrolled_window_get_vscrollbar(GTK_SCROLLED_WINDOW(w)), !hidden);
    gtk_widget_set_can_target(gtk_scrolled_window_get_hscrollbar(GTK_SCROLLED_WINDOW(w)), !hidden);
}

typedef struct {
    double at;       // 0 to 1; negative: none
    double start;    // negative: it has started
    gboolean is_there;
} tepui_scroll_hold;

static inline double tepui_scroll_hold_value(GtkAdjustment *adj, tepui_scroll_hold *hold) {
    double range = gtk_adjustment_get_upper(adj) - gtk_adjustment_get_page_size(adj) - gtk_adjustment_get_lower(adj);
    return gtk_adjustment_get_lower(adj) + (range > 0 ? range : 0) * hold->at;
}

static inline void tepui_on_scroll_range_changed(GtkAdjustment *adj, gpointer data) {
    tepui_scroll_hold *hold = (tepui_scroll_hold *)data;
    double range = gtk_adjustment_get_upper(adj) - gtk_adjustment_get_page_size(adj) - gtk_adjustment_get_lower(adj);
    if (hold->start >= 0) {
        if (gtk_adjustment_get_page_size(adj) <= 1) return; // not laid out yet
        double place = gtk_adjustment_get_lower(adj) + MAX(range, 0) * hold->start;
        hold->start = -1;
        hold->is_there = ABS(place - tepui_scroll_hold_value(adj, hold)) < 2;
        gtk_adjustment_set_value(adj, place);
        return;
    }
    if (hold->at >= 0 && hold->is_there) gtk_adjustment_set_value(adj, tepui_scroll_hold_value(adj, hold));
}

static inline void tepui_on_scroll_value_changed(GtkAdjustment *adj, gpointer data) {
    tepui_scroll_hold *hold = (tepui_scroll_hold *)data;
    if (hold->start >= 0) return;
    double distance = gtk_adjustment_get_value(adj) - tepui_scroll_hold_value(adj, hold);
    hold->is_there = distance < 2 && distance > -2;
}

/// Where the scrolling stays as the content or the view changes size, until someone scrolls away from
/// there. A negative `at` turns it off. It starts there too, unless `start` is another place.
static inline void tepui_adjustment_hold(GtkAdjustment *adj, double at, double start) {
    if (!adj) return;
    tepui_scroll_hold *hold = (tepui_scroll_hold *)g_object_get_data(G_OBJECT(adj), "tepui-scroll-hold");
    if (!hold) {
        if (at < 0) return;
        hold = g_new0(tepui_scroll_hold, 1);
        hold->is_there = TRUE;
        hold->start = start == at ? -1 : start;
        g_object_set_data_full(G_OBJECT(adj), "tepui-scroll-hold", hold, g_free);
        g_signal_connect(adj, "changed", G_CALLBACK(tepui_on_scroll_range_changed), hold);
        g_signal_connect(adj, "value-changed", G_CALLBACK(tepui_on_scroll_value_changed), hold);
    }
    if (hold->at == at) return;
    hold->at = at;
    tepui_on_scroll_range_changed(adj, hold);
}

static inline void tepui_scrolled_window_hold(GtkWidget *w, double x, double y, double start_x, double start_y) {
    if (!w || !GTK_IS_SCROLLED_WINDOW(w)) return;
    tepui_adjustment_hold(gtk_scrolled_window_get_hadjustment(GTK_SCROLLED_WINDOW(w)), x, start_x);
    tepui_adjustment_hold(gtk_scrolled_window_get_vadjustment(GTK_SCROLLED_WINDOW(w)), y, start_y);
}

typedef struct {
    GtkWidget *scroller;
    GtkAdjustment *adjustment;
    int mode; // 0: free, 1: pages, 2: at the children of the widget with "tepui-snap-layout"
    double settled;
    double anchor; // 0 to 1: the part of a view that stops at the same part of the scroll view
    gboolean by_one;
    guint timeout;
} tepui_scroll_snap;

static inline GtkWidget *tepui_find_snap_layout(GtkWidget *w, int depth) {
    if (!w || depth > 14) return NULL;
    if (g_object_get_data(G_OBJECT(w), "tepui-snap-layout")) return w;
    for (GtkWidget *child = gtk_widget_get_first_child(w); child; child = gtk_widget_get_next_sibling(child)) {
        GtkWidget *found = tepui_find_snap_layout(child, depth + 1);
        if (found) return found;
    }
    return NULL;
}

/// Keeps the better of two places to stop: the nearest one that isn't back where the scrolling came from.
static inline void tepui_snap_consider(double place, double value, double settled, double *best) {
    double moved = value - settled;
    if (moved > 5 && place <= settled + 1) return;
    if (moved < -5 && place >= settled - 1) return;
    if (*best < 0 || ABS(place - value) < ABS(*best - value)) *best = place;
}

static inline gboolean tepui_on_scroll_settled(gpointer data) {
    tepui_scroll_snap *snap = (tepui_scroll_snap *)data;
    snap->timeout = 0;
    if (!snap->mode) return G_SOURCE_REMOVE;
    double value = gtk_adjustment_get_value(snap->adjustment), page = gtk_adjustment_get_page_size(snap->adjustment);
    double most = MAX(gtk_adjustment_get_upper(snap->adjustment) - page, 0), best = -1;
    gboolean is_vertical = snap->adjustment == gtk_scrolled_window_get_vadjustment(GTK_SCROLLED_WINDOW(snap->scroller));
    if (snap->mode == 1 && page > 0) {
        for (double place = 0; place < most + page; place += page) tepui_snap_consider(MIN(place, most), value, snap->settled, &best);
    } else {
        GtkWidget *layout = tepui_find_snap_layout(snap->scroller, 0);
        for (GtkWidget *child = layout ? gtk_widget_get_first_child(layout) : NULL; child; child = gtk_widget_get_next_sibling(child)) {
            graphene_point_t zero = GRAPHENE_POINT_INIT(0, 0), at;
            if (!gtk_widget_compute_point(child, snap->scroller, &zero, &at)) continue;
            double length = is_vertical ? gtk_widget_get_height(child) : gtk_widget_get_width(child);
            double place = CLAMP(value + (is_vertical ? at.y : at.x) + (length - page) * snap->anchor, 0, most);
            // The next one is the nearest to where it was, in the direction it moved.
            gboolean moved = ABS(value - snap->settled) > 5;
            if (snap->by_one && moved) tepui_snap_consider(place, value > snap->settled ? snap->settled + 6 : snap->settled - 6, snap->settled, &best);
            else tepui_snap_consider(place, value, snap->settled, &best);
        }
    }
    if (best < 0) best = snap->mode == 1 ? value : CLAMP(value, 0, most);
    snap->settled = best;
    if (ABS(best - value) >= 1) {
        AdwAnimationTarget *target = adw_property_animation_target_new(G_OBJECT(snap->adjustment), "value");
        AdwAnimation *animation = adw_timed_animation_new(snap->scroller, value, best, 200, target);
        adw_animation_play(animation);
        g_object_unref(animation);
    }
    return G_SOURCE_REMOVE;
}

static inline void tepui_on_snapping_scroll(GtkAdjustment *adj, gpointer data) {
    (void)adj;
    tepui_scroll_snap *snap = (tepui_scroll_snap *)data;
    if (snap->timeout) g_source_remove(snap->timeout);
    snap->timeout = snap->mode ? g_timeout_add(120, tepui_on_scroll_settled, snap) : 0;
}

static inline void tepui_scroll_snap_free(gpointer data) {
    tepui_scroll_snap *snap = (tepui_scroll_snap *)data;
    if (snap->timeout) g_source_remove(snap->timeout);
    g_free(snap);
}

/// Where a scroll view stops: 0 anywhere, 1 at pages, 2 at the views of its target layout.
static inline void tepui_scrolled_window_snap(GtkWidget *w, int mode, double x, double y, gboolean by_one) {
    if (!w || !GTK_IS_SCROLLED_WINDOW(w)) return;
    GtkAdjustment *both[2] = { gtk_scrolled_window_get_hadjustment(GTK_SCROLLED_WINDOW(w)), gtk_scrolled_window_get_vadjustment(GTK_SCROLLED_WINDOW(w)) };
    const char *keys[2] = { "tepui-snap-h", "tepui-snap-v" };
    for (int i = 0; i < 2; i++) {
        tepui_scroll_snap *snap = (tepui_scroll_snap *)g_object_get_data(G_OBJECT(w), keys[i]);
        if (!snap) {
            if (!mode || !both[i]) continue;
            snap = g_new0(tepui_scroll_snap, 1);
            snap->scroller = w;
            snap->adjustment = both[i];
            g_object_set_data_full(G_OBJECT(w), keys[i], snap, tepui_scroll_snap_free);
            g_signal_connect(both[i], "value-changed", G_CALLBACK(tepui_on_snapping_scroll), snap);
        }
        snap->mode = mode;
        snap->anchor = i ? y : x;
        snap->by_one = by_one;
    }
}

/// Shows the bars of a scroll view, or of the one that a list is in, for a moment, as when something scrolls. GTK does it
/// when a value is said to have changed.
static inline void tepui_scrolled_window_flash_bars(GtkWidget *w) {
    if (w && !GTK_IS_SCROLLED_WINDOW(w)) w = gtk_widget_get_ancestor(w, GTK_TYPE_SCROLLED_WINDOW);
    if (!w) return;
    g_signal_emit_by_name(gtk_scrolled_window_get_hadjustment(GTK_SCROLLED_WINDOW(w)), "value-changed");
    g_signal_emit_by_name(gtk_scrolled_window_get_vadjustment(GTK_SCROLLED_WINDOW(w)), "value-changed");
}

/// How much the vertical bar shows, from 0 to 1.
static inline double tepui_scrolled_window_bar_opacity(GtkWidget *w) {
    return w && GTK_IS_SCROLLED_WINDOW(w) ? gtk_widget_get_opacity(gtk_scrolled_window_get_vscrollbar(GTK_SCROLLED_WINDOW(w))) : 0;
}

static inline void tepui_widget_set_snap_layout(GtkWidget *w, gboolean is_layout) {
    if (w) g_object_set_data(G_OBJECT(w), "tepui-snap-layout", is_layout ? GINT_TO_POINTER(1) : NULL);
}

static inline gboolean tepui_scrolled_window_allows_horizontal(GtkWidget *w) {
    if (!w) return FALSE;
    GtkPolicyType h = GTK_POLICY_NEVER;
    GtkPolicyType v = GTK_POLICY_NEVER;
    gtk_scrolled_window_get_policy(GTK_SCROLLED_WINDOW(w), &h, &v);
    return (h == GTK_POLICY_AUTOMATIC || h == GTK_POLICY_ALWAYS) ? TRUE : FALSE;
}

static inline GtkWidget *tepui_menu_button_new(const char *label) {
    GtkWidget *btn = gtk_menu_button_new();
    gtk_menu_button_set_label(GTK_MENU_BUTTON(btn), (label && label[0] != '\0') ? label : "Menu");
    GtkWidget *popover = gtk_popover_new();
    gtk_popover_set_has_arrow(GTK_POPOVER(popover), FALSE);
    gtk_widget_add_css_class(popover, "menu");
    gtk_widget_add_css_class(popover, "tepui-menu-popover");
    GtkWidget *box = gtk_box_new(GTK_ORIENTATION_VERTICAL, 2);
    gtk_popover_set_child(GTK_POPOVER(popover), box);
    gtk_menu_button_set_popover(GTK_MENU_BUTTON(btn), popover);
    g_object_set_data(G_OBJECT(btn), "tepui-menu-box", box);
    return btn;
}

/// Closes the menu that the button is in. A popover with views stays until the app or the person closes it.
static inline void tepui_popdown_enclosing_popover(GtkWidget *w) {
    if (!w) return;
    GtkWidget *pop = gtk_widget_get_ancestor(w, GTK_TYPE_POPOVER);
    if (pop && GTK_IS_POPOVER(pop) && !g_object_get_data(G_OBJECT(pop), "tepui-stays")) {
        g_object_set_data(G_OBJECT(pop), "tepui-popover-open", NULL);
        gtk_popover_popdown(GTK_POPOVER(pop));
    }
}

static inline void tepui_menu_button_set_label(GtkWidget *w, const char *label) {
    if (!w) return;
    gtk_menu_button_set_label(GTK_MENU_BUTTON(w), (label && label[0] != '\0') ? label : "Menu");
}

static inline void tepui_menu_button_set_child(GtkWidget *w, GtkWidget *child) {
    if (!w) return;
    if (gtk_menu_button_get_child(GTK_MENU_BUTTON(w)) == child) return;
    if (child) tepui_detach_from_parent(child);
    gtk_menu_button_set_child(GTK_MENU_BUTTON(w), child);
}

static inline void tepui_link_button_set_uri(GtkWidget *w, const char *uri) {
    if (!w || !GTK_IS_LINK_BUTTON(w) || !uri) return;
    gtk_link_button_set_uri(GTK_LINK_BUTTON(w), uri);
}

static inline void tepui_drawing_area_set_content_size(GtkWidget *area, int width, int height) {
    if (!area || !GTK_IS_DRAWING_AREA(area)) return;
    if (width > 0) gtk_drawing_area_set_content_width(GTK_DRAWING_AREA(area), width);
    if (height > 0) gtk_drawing_area_set_content_height(GTK_DRAWING_AREA(area), height);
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

static inline gboolean tepui_paned_has_start_child(GtkWidget *paned, GtkWidget *start) {
    return gtk_paned_get_start_child(GTK_PANED(paned)) == start;
}

static inline void tepui_paned_set_children(GtkWidget *paned, GtkWidget *start, GtkWidget *end) {
    if (gtk_paned_get_start_child(GTK_PANED(paned)) != start) {
        gtk_paned_set_start_child(GTK_PANED(paned), NULL);
        if (start) tepui_detach_from_parent(start);
        gtk_paned_set_start_child(GTK_PANED(paned), start);
    }
    if (gtk_paned_get_end_child(GTK_PANED(paned)) != end) {
        gtk_paned_set_end_child(GTK_PANED(paned), NULL);
        if (end) tepui_detach_from_parent(end);
        gtk_paned_set_end_child(GTK_PANED(paned), end);
    }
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

/* A layer of a canvas: a picture as large as what can be seen of `cr`, and `margin` more on each side, with the same transform. */
static inline cairo_t *tepui_cairo_layer_begin(cairo_t *cr, double scale, double margin) {
    double x1 = 0, y1 = 0, x2 = 0, y2 = 0;
    cairo_matrix_t matrix;
    cairo_get_matrix(cr, &matrix);
    cairo_save(cr);
    cairo_identity_matrix(cr);
    cairo_clip_extents(cr, &x1, &y1, &x2, &y2);
    cairo_restore(cr);
    x1 = floor(x1 - margin); y1 = floor(y1 - margin); x2 = ceil(x2 + margin); y2 = ceil(y2 + margin);
    int width = (int)CLAMP((x2 - x1) * scale, 1, 8192), height = (int)CLAMP((y2 - y1) * scale, 1, 8192);
    cairo_surface_t *surface = cairo_image_surface_create(CAIRO_FORMAT_ARGB32, width, height);
    cairo_surface_set_device_scale(surface, scale, scale);
    cairo_surface_set_device_offset(surface, -x1 * scale, -y1 * scale);
    cairo_t *layer = cairo_create(surface);
    cairo_surface_destroy(surface);
    cairo_set_matrix(layer, &matrix);
    return layer;
}

/* Puts the layer on `cr`, and frees it. */
static inline void tepui_cairo_layer_end(cairo_t *cr, cairo_t *layer, double opacity, int operation) {
    cairo_save(cr);
    cairo_identity_matrix(cr);
    cairo_set_source_surface(cr, cairo_get_target(layer), 0, 0);
    cairo_set_operator(cr, (cairo_operator_t)operation);
    cairo_paint_with_alpha(cr, opacity);
    cairo_restore(cr);
    cairo_destroy(layer);
}

typedef struct { unsigned char *data; int width, height, stride; double scale; cairo_surface_t *surface; } TepUIPixels;

static inline TepUIPixels tepui_cairo_layer_pixels(cairo_t *layer) {
    TepUIPixels p = {0};
    double y = 1;
    p.surface = cairo_get_target(layer);
    cairo_surface_flush(p.surface);
    cairo_surface_get_device_scale(p.surface, &p.scale, &y);
    p.data = cairo_image_surface_get_data(p.surface);
    p.width = cairo_image_surface_get_width(p.surface);
    p.height = cairo_image_surface_get_height(p.surface);
    p.stride = cairo_image_surface_get_stride(p.surface);
    if (!p.data) p.width = p.height = 0;
    return p;
}

/* `values`: four rows for red, green, blue and opacity, and what is added. */
static inline void tepui_cairo_layer_matrix(cairo_t *layer, const double *values) {
    TepUIPixels p = tepui_cairo_layer_pixels(layer);
    for (int y = 0; y < p.height; y++) {
        guint32 *row = (guint32 *)(p.data + y * p.stride);
        for (int x = 0; x < p.width; x++) {
            double a = (row[x] >> 24) / 255.0;
            if (a == 0) continue;
            double in[4] = {((row[x] >> 16) & 255) / 255.0 / a, ((row[x] >> 8) & 255) / 255.0 / a, (row[x] & 255) / 255.0 / a, a}, out[4];
            for (int i = 0; i < 4; i++) {
                const double *m = values + i * 5;
                out[i] = CLAMP(m[0] * in[0] + m[1] * in[1] + m[2] * in[2] + m[3] * in[3] + m[4], 0, 1);
            }
            row[x] = ((guint32)(out[3] * 255 + 0.5) << 24) | ((guint32)(out[0] * out[3] * 255 + 0.5) << 16)
                | ((guint32)(out[1] * out[3] * 255 + 0.5) << 8) | (guint32)(out[2] * out[3] * 255 + 0.5);
        }
    }
    cairo_surface_mark_dirty(p.surface);
}

/* The mean of `box` values around each, for `count` of them that are `step` bytes apart. */
static inline void tepui_box_blur_line(unsigned char *values, int count, int step, int box, unsigned char *copy) {
    int before = box / 2, sum = 0;
    for (int i = 0; i < count; i++) copy[i] = values[i * step];
    for (int i = 0; i < box - before && i < count; i++) sum += copy[i];
    for (int i = 0; i < count; i++) {
        values[i * step] = (unsigned char)((sum + box / 2) / box);
        if (i + box - before < count) sum += copy[i + box - before];
        if (i - before >= 0) sum -= copy[i - before];
    }
}

/* Three means one after the other are nearly a normal distribution with this deviation, in pixels. */
static inline void tepui_blur_bytes(unsigned char *data, int width, int height, int stride, int channels, double deviation) {
    int box = (int)floor(deviation * 3 * sqrt(2 * G_PI) / 4 + 0.5);
    if (box < 2 || width < 1 || height < 1) return;
    unsigned char *copy = g_malloc((gsize)MAX(width, height));
    for (int pass = 0; pass < 3; pass++) {
        /* An even box is not in the middle: the last pass is one wider. */
        int size = box % 2 == 0 && pass == 2 ? box + 1 : box;
        int shift = box % 2 == 0 && pass == 1 ? 1 : 0;
        for (int c = 0; c < channels; c++) {
            for (int y = 0; y < height; y++) {
                unsigned char *line = data + y * stride + c;
                if (shift) tepui_box_blur_line(line + (width - 1) * channels, width, -channels, size, copy);
                else tepui_box_blur_line(line, width, channels, size, copy);
            }
            for (int x = 0; x < width; x++) {
                unsigned char *line = data + x * channels + c;
                if (shift) tepui_box_blur_line(line + (height - 1) * stride, height, -stride, size, copy);
                else tepui_box_blur_line(line, height, stride, size, copy);
            }
        }
    }
    g_free(copy);
}

static inline void tepui_cairo_layer_blur(cairo_t *layer, double radius) {
    TepUIPixels p = tepui_cairo_layer_pixels(layer);
    tepui_blur_bytes(p.data, p.width, p.height, p.stride, 4, radius * p.scale);
    cairo_surface_mark_dirty(p.surface);
}

static inline void tepui_cairo_layer_shadow(
    cairo_t *layer, double r, double g, double b, double a, double radius, double dx, double dy, int above, int alone, int inverse
) {
    TepUIPixels p = tepui_cairo_layer_pixels(layer);
    if (p.width == 0) return;
    unsigned char *shadow = g_malloc0((gsize)p.width * p.height);
    for (int y = 0; y < p.height; y++) {
        for (int x = 0; x < p.width; x++) shadow[y * p.width + x] = ((guint32 *)(p.data + y * p.stride))[x] >> 24;
    }
    tepui_blur_bytes(shadow, p.width, p.height, p.width, 1, radius * p.scale);
    int ox = (int)floor(dx * p.scale + 0.5), oy = (int)floor(dy * p.scale + 0.5);
    double color[4] = {b, g, r, 1};
    for (int y = 0; y < p.height; y++) {
        for (int x = 0; x < p.width; x++) {
            unsigned char *pixel = p.data + y * p.stride + x * 4;
            int sx = x - ox, sy = y - oy;
            double part = sx >= 0 && sy >= 0 && sx < p.width && sy < p.height ? shadow[sy * p.width + sx] / 255.0 : 0;
            double sa = (inverse ? 1 - part : part) * a, pa = pixel[3] / 255.0;
            for (int c = 0; c < 4; c++) { /* blue, green, red, opacity */
                double own = alone ? 0 : pixel[c] / 255.0, its = color[c] * sa;
                double sum = alone ? its : above ? its + own * (1 - sa) : own + its * (1 - pa);
                pixel[c] = (unsigned char)(CLAMP(sum, 0, 1) * 255 + 0.5);
            }
        }
    }
    g_free(shadow);
    cairo_surface_mark_dirty(p.surface);
}

static inline void tepui_cairo_layer_threshold(cairo_t *layer, double from, double to, double r, double g, double b, double a) {
    TepUIPixels p = tepui_cairo_layer_pixels(layer);
    guint32 color = ((guint32)(a * 255 + 0.5) << 24) | ((guint32)(r * a * 255 + 0.5) << 16) | ((guint32)(g * a * 255 + 0.5) << 8) | (guint32)(b * a * 255 + 0.5);
    for (int y = 0; y < p.height; y++) {
        guint32 *row = (guint32 *)(p.data + y * p.stride);
        for (int x = 0; x < p.width; x++) {
            double opacity = (row[x] >> 24) / 255.0;
            row[x] = opacity >= from && opacity <= to ? color : 0;
        }
    }
    cairo_surface_mark_dirty(p.surface);
}

/* Clips to the path, or to all that is not in it. */
static inline void tepui_cairo_clip_path(cairo_t *cr, int even_odd, int inverse) {
    if (inverse) {
        /* What is in the path is crossed once more by a frame around everything. */
        double x1, y1, x2, y2;
        cairo_path_t *path = cairo_copy_path(cr);
        cairo_new_path(cr);
        cairo_clip_extents(cr, &x1, &y1, &x2, &y2);
        cairo_append_path(cr, path);
        cairo_path_destroy(path);
        cairo_rectangle(cr, x1 - 1, y1 - 1, x2 - x1 + 2, y2 - y1 + 2);
        cairo_set_fill_rule(cr, CAIRO_FILL_RULE_EVEN_ODD);
    } else {
        cairo_set_fill_rule(cr, even_odd ? CAIRO_FILL_RULE_EVEN_ODD : CAIRO_FILL_RULE_WINDING);
    }
    cairo_clip(cr);
    cairo_set_fill_rule(cr, CAIRO_FILL_RULE_WINDING);
}

static inline void tepui_cairo_clip_rect(cairo_t *cr, double x, double y, double w, double h) {
    cairo_rectangle(cr, x, y, w, h);
    cairo_clip(cr);
}

// MARK: - Container Child Reconciliation

// A widget that leaves its parent loses the keyboard focus, its text selection, an unfinished input
// method composition and its scroll position. So these keep every child that stays, and only remove,
// add and move the others.

static inline GHashTable *tepui_widget_set_new(GtkWidget *const *children, int count) {
    GHashTable *set = g_hash_table_new(NULL, NULL);
    for (int i = 0; i < count; i++) {
        if (children[i]) g_hash_table_add(set, children[i]);
    }
    return set;
}

/// Puts `child`, already in `parent`, right after `previous` (first if NULL). Popovers don't count.
static inline void tepui_widget_place_after(GtkWidget *parent, GtkWidget *child, GtkWidget *previous) {
    GtkWidget *before = gtk_widget_get_prev_sibling(child);
    while (before && GTK_IS_POPOVER(before)) before = gtk_widget_get_prev_sibling(before);
    if (before != previous) gtk_widget_insert_after(child, parent, previous);
}

static inline void tepui_box_clear_and_append(GtkWidget *box, GtkWidget *const *children, int count) {
    GHashTable *kept = tepui_widget_set_new(children, count);
    GtkWidget *child = gtk_widget_get_first_child(box);
    while (child) {
        GtkWidget *next = gtk_widget_get_next_sibling(child);
        if (!GTK_IS_POPOVER(child) && !g_hash_table_contains(kept, child)) {
            gtk_box_remove(GTK_BOX(box), child);
        }
        child = next;
    }
    g_hash_table_unref(kept);
    GtkWidget *previous = NULL;
    for (int i = 0; i < count; i++) {
        if (!children[i]) continue;
        if (gtk_widget_get_parent(children[i]) != box) {
            tepui_detach_from_parent(children[i]);
            gtk_box_insert_child_after(GTK_BOX(box), children[i], previous);
        } else {
            tepui_widget_place_after(box, children[i], previous);
        }
        previous = children[i];
    }
}

// A box for a view of a fixed ratio, which gets the largest size of that ratio in what the box is
// offered. Without a ratio it is a box like any other.
static inline double tepui_ratio_of(GtkWidget *w) {
    double *ratio = (double *)g_object_get_data(G_OBJECT(w), "tepui-ratio");
    return ratio ? *ratio : 0;
}

static inline void tepui_ratio_box_measure(
    GtkWidget *w, GtkOrientation orientation, int for_size, int *minimum, int *natural, int *minimum_baseline, int *natural_baseline
) {
    double ratio = tepui_ratio_of(w);
    int width = 10; // of a shape that is offered no size at all
    GtkWidget *child = gtk_widget_get_first_child(w);
    if (for_size < 0 && child) gtk_widget_measure(child, GTK_ORIENTATION_HORIZONTAL, -1, NULL, &width, NULL, NULL);
    if (width <= 0) width = 10;
    double across = orientation == GTK_ORIENTATION_HORIZONTAL ? ratio : 1 / ratio;
    *minimum = 0;
    *natural = for_size >= 0 ? (int)round(for_size * across) : orientation == GTK_ORIENTATION_HORIZONTAL ? width : (int)round(width / ratio);
    // In a frame it wants only that.
    int framed_width = -1, framed_height = -1;
    gtk_widget_get_size_request(w, &framed_width, &framed_height);
    if ((orientation == GTK_ORIENTATION_HORIZONTAL ? framed_width : framed_height) > 0) *natural = 0;
    if (minimum_baseline) *minimum_baseline = -1;
    if (natural_baseline) *natural_baseline = -1;
}

static inline void tepui_ratio_box_allocate(GtkWidget *w, int width, int height, int baseline) {
    (void)baseline;
    double ratio = tepui_ratio_of(w);
    int fitted_width = MIN(width, (int)round(height * ratio)), fitted_height = MIN(height, (int)round(width / ratio));
    for (GtkWidget *child = gtk_widget_get_first_child(w); child; child = gtk_widget_get_next_sibling(child)) {
        if (!gtk_widget_should_layout(child)) continue;
        int least_width = 0, least_height = 0;
        gtk_widget_measure(child, GTK_ORIENTATION_HORIZONTAL, -1, &least_width, NULL, NULL, NULL);
        int own_width = MAX(fitted_width, least_width);
        gtk_widget_measure(child, GTK_ORIENTATION_VERTICAL, own_width, &least_height, NULL, NULL, NULL);
        int own_height = MAX(fitted_height, least_height);
        GtkAllocation frame = { (width - own_width) / 2, (height - own_height) / 2, own_width, own_height };
        gtk_widget_size_allocate(child, &frame, -1);
    }
}

static inline GtkSizeRequestMode tepui_ratio_box_mode(GtkWidget *w) {
    (void)w;
    return GTK_SIZE_REQUEST_HEIGHT_FOR_WIDTH;
}

/// 0 for a view that has a size of its own.
static inline void tepui_ratio_box_set_ratio(GtkWidget *box, double ratio) {
    double old = tepui_ratio_of(box);
    if (old == ratio) return;
    double *stored = NULL;
    if (ratio > 0) {
        stored = g_new(double, 1);
        *stored = ratio;
    }
    g_object_set_data_full(G_OBJECT(box), "tepui-ratio", stored, stored ? g_free : NULL);
    if (ratio > 0 && old <= 0) {
        gtk_widget_set_layout_manager(box, gtk_custom_layout_new(tepui_ratio_box_mode, tepui_ratio_box_measure, tepui_ratio_box_allocate));
    } else if (ratio <= 0) {
        gtk_widget_set_layout_manager(box, gtk_box_layout_new(GTK_ORIENTATION_VERTICAL));
    }
    gtk_widget_queue_resize(box);
}

// GTK takes the size of a frame for the least. A box around one view with a frame has exactly that size: the view
// gets no more room than that, and what is larger shows outside of it.
static inline void tepui_fixed_frame_sizes(GtkWidget *w, int *width, int *height) {
    *width = GPOINTER_TO_INT(g_object_get_data(G_OBJECT(w), "tepui-fixed-width"));
    *height = GPOINTER_TO_INT(g_object_get_data(G_OBJECT(w), "tepui-fixed-height"));
}

static inline void tepui_fixed_frame_measure(
    GtkWidget *w, GtkOrientation orientation, int for_size, int *minimum, int *natural, int *minimum_baseline, int *natural_baseline
) {
    int width = 0, height = 0;
    tepui_fixed_frame_sizes(w, &width, &height);
    gboolean across = orientation == GTK_ORIENTATION_HORIZONTAL;
    int own = across ? width : height, other = across ? height : width;
    // GTK itself makes it as large as the frame, with the padding in it.
    *minimum = 0;
    *natural = 0;
    if (minimum_baseline) *minimum_baseline = -1;
    if (natural_baseline) *natural_baseline = -1;
    if (own > 0) return;
    for (GtkWidget *child = gtk_widget_get_first_child(w); child; child = gtk_widget_get_next_sibling(child)) {
        if (!gtk_widget_should_layout(child)) continue;
        int offered = for_size, least = 0, low = 0, high = 0;
        if (other > 0) {
            GtkBorder padding = { 0, 0, 0, 0 };
            G_GNUC_BEGIN_IGNORE_DEPRECATIONS
            gtk_style_context_get_padding(gtk_widget_get_style_context(w), &padding);
            G_GNUC_END_IGNORE_DEPRECATIONS
            offered = MAX(other - (across ? padding.top + padding.bottom : padding.left + padding.right), 0);
        }
        if (offered >= 0) {
            gtk_widget_measure(child, across ? GTK_ORIENTATION_VERTICAL : GTK_ORIENTATION_HORIZONTAL, -1, &least, NULL, NULL, NULL);
            offered = MAX(offered, least);
        }
        gtk_widget_measure(child, orientation, offered, &low, &high, NULL, NULL);
        *minimum = MAX(*minimum, low);
        *natural = MAX(*natural, high);
    }
}

static inline int tepui_fixed_frame_place(GtkAlign align, int room, int length) {
    switch (align) {
    case GTK_ALIGN_START: return 0;
    case GTK_ALIGN_END: return room - length;
    default: return (room - length) / 2;
    }
}

static inline void tepui_fixed_frame_allocate(GtkWidget *w, int width, int height, int baseline) {
    (void)baseline;
    for (GtkWidget *child = gtk_widget_get_first_child(w); child; child = gtk_widget_get_next_sibling(child)) {
        if (!gtk_widget_should_layout(child)) continue;
        int least_width = 0, least_height = 0, wanted_height = 0;
        gtk_widget_measure(child, GTK_ORIENTATION_HORIZONTAL, -1, &least_width, NULL, NULL, NULL);
        int own_width = MAX(width, least_width);
        gtk_widget_measure(child, GTK_ORIENTATION_VERTICAL, own_width, &least_height, &wanted_height, NULL, NULL);
        // As in GTK's box, a view that doesn't expand has the height it wants.
        gboolean fills = gtk_widget_compute_expand(child, GTK_ORIENTATION_VERTICAL);
        int own_height = MAX(fills ? height : MIN(height, wanted_height), least_height);
        GtkAllocation frame = {
            tepui_fixed_frame_place(gtk_widget_get_halign(child), width, own_width),
            fills || own_height > height ? tepui_fixed_frame_place(gtk_widget_get_valign(child), height, own_height) : 0, own_width, own_height
        };
        gtk_widget_size_allocate(child, &frame, -1);
    }
}

static inline GtkSizeRequestMode tepui_fixed_frame_mode(GtkWidget *w) {
    (void)w;
    return GTK_SIZE_REQUEST_HEIGHT_FOR_WIDTH;
}

/// 0 for a width or height that isn't fixed. Only for plain vertical boxes.
static inline void tepui_fixed_frame_set(GtkWidget *w, int width, int height) {
    int old_width = 0, old_height = 0;
    tepui_fixed_frame_sizes(w, &old_width, &old_height);
    if (old_width == width && old_height == height) return;
    g_object_set_data(G_OBJECT(w), "tepui-fixed-width", GINT_TO_POINTER(width));
    g_object_set_data(G_OBJECT(w), "tepui-fixed-height", GINT_TO_POINTER(height));
    gboolean had = old_width > 0 || old_height > 0, has = width > 0 || height > 0;
    if (has && !had) {
        gtk_widget_set_layout_manager(w, gtk_custom_layout_new(tepui_fixed_frame_mode, tepui_fixed_frame_measure, tepui_fixed_frame_allocate));
    } else if (had && !has) {
        gtk_widget_set_layout_manager(w, gtk_box_layout_new(GTK_ORIENTATION_VERTICAL));
    }
    gtk_widget_queue_resize(w);
}

// GTK has no greatest size. A view with one wants exactly that, so it gets less only where there is less room, and
// its alignment places it in what is left over. What measures a widget is its layout, or else its class.
typedef void (*tepui_layout_measure)(GtkLayoutManager *, GtkWidget *, GtkOrientation, int, int *, int *, int *, int *);
typedef void (*tepui_class_measure)(GtkWidget *, GtkOrientation, int, int *, int *, int *, int *);

static inline GQuark tepui_unlimited_measure_quark(void) { return g_quark_from_static_string("tepui-unlimited-measure"); }

static inline gpointer tepui_unlimited_measure(GType type) {
    gpointer plain = NULL;
    for (; type && !plain; type = g_type_parent(type)) plain = g_type_get_qdata(type, tepui_unlimited_measure_quark());
    return plain;
}

/// The greatest size of what is inside the padding, or 0.
static inline int tepui_widget_limit(GtkWidget *w, GtkOrientation orientation) {
    gboolean across = orientation == GTK_ORIENTATION_HORIZONTAL;
    int limit = GPOINTER_TO_INT(g_object_get_data(G_OBJECT(w), across ? "tepui-max-width" : "tepui-max-height"));
    if (limit <= 0) return 0;
    GtkBorder padding = { 0, 0, 0, 0 };
    G_GNUC_BEGIN_IGNORE_DEPRECATIONS
    gtk_style_context_get_padding(gtk_widget_get_style_context(w), &padding);
    G_GNUC_END_IGNORE_DEPRECATIONS
    return MAX(limit - (across ? padding.left + padding.right : padding.top + padding.bottom), 1);
}

static inline void tepui_limited_layout_measure(
    GtkLayoutManager *layout, GtkWidget *w, GtkOrientation orientation, int for_size, int *minimum, int *natural, int *low, int *high
) {
    int limit = tepui_widget_limit(w, orientation);
    ((tepui_layout_measure)tepui_unlimited_measure(G_OBJECT_TYPE(layout)))(layout, w, orientation, for_size, minimum, natural, low, high);
    if (limit > 0) *natural = MAX(*minimum, limit);
}

static inline void tepui_limited_class_measure(
    GtkWidget *w, GtkOrientation orientation, int for_size, int *minimum, int *natural, int *low, int *high
) {
    int limit = tepui_widget_limit(w, orientation);
    ((tepui_class_measure)tepui_unlimited_measure(G_OBJECT_TYPE(w)))(w, orientation, for_size, minimum, natural, low, high);
    if (limit > 0) *natural = MAX(*minimum, limit);
}

/// After a widget has got another layout, too.
static inline void tepui_widget_keep_limits(GtkWidget *w) {
    if (!g_object_get_data(G_OBJECT(w), "tepui-max-width") && !g_object_get_data(G_OBJECT(w), "tepui-max-height")) return;
    GtkLayoutManager *layout = gtk_widget_get_layout_manager(w);
    if (layout) {
        GtkLayoutManagerClass *klass = GTK_LAYOUT_MANAGER_GET_CLASS(layout);
        if (klass->measure == tepui_limited_layout_measure) return;
        g_type_set_qdata(G_OBJECT_TYPE(layout), tepui_unlimited_measure_quark(), (gpointer)klass->measure);
        klass->measure = tepui_limited_layout_measure;
    } else {
        GtkWidgetClass *klass = GTK_WIDGET_GET_CLASS(w);
        if (klass->measure == tepui_limited_class_measure) return;
        g_type_set_qdata(G_OBJECT_TYPE(w), tepui_unlimited_measure_quark(), (gpointer)klass->measure);
        klass->measure = tepui_limited_class_measure;
    }
}

/// 0 for a side that isn't limited.
static inline void tepui_widget_set_limits(GtkWidget *w, int width, int height) {
    if (GPOINTER_TO_INT(g_object_get_data(G_OBJECT(w), "tepui-max-width")) != width
        || GPOINTER_TO_INT(g_object_get_data(G_OBJECT(w), "tepui-max-height")) != height) {
        g_object_set_data(G_OBJECT(w), "tepui-max-width", GINT_TO_POINTER(width));
        g_object_set_data(G_OBJECT(w), "tepui-max-height", GINT_TO_POINTER(height));
        gtk_widget_queue_resize(w);
    }
    tepui_widget_keep_limits(w);
}

// GTK's boxes can't have negative spacing, nor offer a view of a fixed ratio its share of the room,
// so a stack whose views overlap or have a ratio has a layout of its own.
// (Its orientation is kept apart, as a box asks its box layout for it.)
static inline gboolean tepui_stack_has_own_layout(GtkWidget *w) {
    return g_object_get_data(G_OBJECT(w), "tepui-own-layout") != NULL;
}

static inline GtkOrientation tepui_stack_axis(GtkWidget *w) {
    return (GtkOrientation)GPOINTER_TO_INT(g_object_get_data(G_OBJECT(w), "tepui-stack-axis"));
}

static inline int tepui_stack_spacing(GtkWidget *w) {
    return GPOINTER_TO_INT(g_object_get_data(G_OBJECT(w), "tepui-stack-spacing"));
}

/// How a view takes part in sharing the room of a stack: 0 keeps its size, 1 is of a fixed ratio,
/// 2 fills what it gets, 3 is a Spacer, which gets what the others leave.
static inline int tepui_stack_part(GtkWidget *child, GtkOrientation axis) {
    if (tepui_ratio_of(child) > 0) return 1;
    if (g_object_get_data(G_OBJECT(child), "tepui-spacer")) return 3;
    return gtk_widget_compute_expand(child, axis) ? 2 : 0;
}

/// The lengths of the visible children in `room`, or the ones they want if it is negative. To be freed.
static inline GtkRequestedSize *tepui_stack_lengths(GtkWidget *w, int across, int room, int *count, int *least, int *wanted) {
    GtkOrientation axis = tepui_stack_axis(w);
    int spacing = tepui_stack_spacing(w);
    gboolean shares = g_object_get_data(G_OBJECT(w), "tepui-stack-shares") != NULL;
    int n = 0, expanding = 0;
    for (GtkWidget *c = gtk_widget_get_first_child(w); c; c = gtk_widget_get_next_sibling(c)) if (gtk_widget_should_layout(c)) n++;
    GtkRequestedSize *sizes = g_new0(GtkRequestedSize, n + 1);
    int between = n > 1 ? spacing * (n - 1) : 0, i = 0;
    *least = between;
    *wanted = between;
    for (GtkWidget *c = gtk_widget_get_first_child(w); c; c = gtk_widget_get_next_sibling(c)) {
        if (!gtk_widget_should_layout(c)) continue;
        gtk_widget_measure(c, axis, across, &sizes[i].minimum_size, &sizes[i].natural_size, NULL, NULL);
        sizes[i].data = c;
        *least += sizes[i].minimum_size;
        *wanted += sizes[i].natural_size;
        if (gtk_widget_compute_expand(c, axis)) expanding++;
        i++;
    }
    int spare = room < 0 ? *wanted - *least : MAX(room - *least, 0);
    if (shares && room >= 0) {
        // First what keeps its size, then from the least flexible on: each is offered an equal part of what is left.
        GtkRequestedSize *kept = g_new0(GtkRequestedSize, n + 1);
        int left = 0, parts[4] = { 0, 0, 0, 0 };
        for (i = 0; i < n; i++) {
            int part = tepui_stack_part(GTK_WIDGET(sizes[i].data), axis);
            parts[part]++;
            kept[i] = sizes[i];
            if (part) kept[i].natural_size = kept[i].minimum_size;
        }
        left = gtk_distribute_natural_allocation(spare, (guint)n, kept);
        for (i = 0; i < n; i++) sizes[i].minimum_size = kept[i].minimum_size;
        g_free(kept);
        for (int part = 1; part <= 3; part++) {
            int others = part == 1 ? parts[2] : 0;
            for (i = 0; i < n; i++) {
                if (tepui_stack_part(GTK_WIDGET(sizes[i].data), axis) != part) continue;
                // Its least length is taken from the room already.
                int share = (left + sizes[i].minimum_size) / (parts[part]-- + others);
                if (part == 1 && across >= 0) share = MIN(share, sizes[i].natural_size);
                int more = CLAMP(share - sizes[i].minimum_size, 0, left);
                sizes[i].minimum_size += more;
                left -= more;
            }
        }
    } else {
        spare = gtk_distribute_natural_allocation(spare, (guint)n, sizes);
        for (i = 0; i < n && room >= 0 && expanding > 0; i++) {
            if (!gtk_widget_compute_expand(GTK_WIDGET(sizes[i].data), axis)) continue;
            int share = spare / expanding--;
            sizes[i].minimum_size += share;
            spare -= share;
        }
    }
    *least = MAX(*least, 0);
    *wanted = MAX(*wanted, *least);
    *count = n;
    return sizes;
}

static inline GtkSizeRequestMode tepui_stack_mode(GtkWidget *w) {
    (void)w;
    return GTK_SIZE_REQUEST_HEIGHT_FOR_WIDTH;
}

static inline void tepui_stack_measure(
    GtkWidget *w, GtkOrientation orientation, int for_size, int *minimum, int *natural, int *minimum_baseline, int *natural_baseline
) {
    GtkOrientation axis = tepui_stack_axis(w);
    int n = 0;
    if (minimum_baseline) *minimum_baseline = -1;
    if (natural_baseline) *natural_baseline = -1;
    if (orientation == axis) {
        g_free(tepui_stack_lengths(w, for_size, -1, &n, minimum, natural));
        return;
    }
    int least = 0, wanted = 0;
    GtkRequestedSize *sizes = tepui_stack_lengths(w, -1, for_size, &n, &least, &wanted);
    *minimum = 0;
    *natural = 0;
    for (int i = 0; i < n; i++) {
        int low = 0, high = 0;
        gtk_widget_measure(GTK_WIDGET(sizes[i].data), orientation, for_size < 0 ? -1 : sizes[i].minimum_size, &low, &high, NULL, NULL);
        *minimum = MAX(*minimum, low);
        *natural = MAX(*natural, high);
    }
    g_free(sizes);
    // A frame around it offers no more than its size, which GTK takes for the least.
    GtkWidget *framed[2] = { w, gtk_widget_get_parent(w) };
    for (int i = 0; i < 2 && framed[i] && g_object_get_data(G_OBJECT(w), "tepui-stack-shares"); i++) {
        int width = -1, height = -1;
        gtk_widget_get_size_request(framed[i], &width, &height);
        int offered = orientation == GTK_ORIENTATION_HORIZONTAL ? width : height;
        if (offered > 0) *natural = MAX(MIN(*natural, offered), *minimum);
    }
}

/// A section's header is its first view and its footer the last, but GTK draws and picks the last child on top, so
/// those come after the rows. 0 for rows, 1 for a header, 2 for a footer; 4 more if it stays in view.
static inline int tepui_section_part(GtkWidget *child) {
    return GPOINTER_TO_INT(g_object_get_data(G_OBJECT(child), "tepui-section-part"));
}

static inline void tepui_section_on_scrolled(GtkWidget *section) {
    gtk_widget_queue_allocate(section);
}

/// How far to move the header (or footer) at `place` of its section so that the scroll view shows it. As Apple's, a header
/// goes no further than the end of the rows, and a footer no further back than their start.
static inline int tepui_section_shift(GtkWidget *section, int part, int place, int length, int room, int rows_start, int rows_end, gboolean across, gboolean mirrored) {
    GtkWidget *scroller = gtk_widget_get_ancestor(section, GTK_TYPE_SCROLLED_WINDOW);
    GtkWidget *port = scroller ? gtk_scrolled_window_get_child(GTK_SCROLLED_WINDOW(scroller)) : NULL;
    GtkWidget *content = port && GTK_IS_VIEWPORT(port) ? gtk_viewport_get_child(GTK_VIEWPORT(port)) : NULL;
    if (!content) return 0;
    GtkAdjustment *scroll = across ? gtk_scrolled_window_get_hadjustment(GTK_SCROLLED_WINDOW(scroller)) : gtk_scrolled_window_get_vadjustment(GTK_SCROLLED_WINDOW(scroller));
    GtkAdjustment *followed = (GtkAdjustment *)g_object_get_data(G_OBJECT(section), "tepui-followed");
    if (followed != scroll) {
        if (followed) g_signal_handlers_disconnect_by_func(followed, (gpointer)tepui_section_on_scrolled, section);
        g_signal_connect_object(scroll, "value-changed", G_CALLBACK(tepui_section_on_scrolled), section, G_CONNECT_SWAPPED);
        g_object_set_data_full(G_OBJECT(section), "tepui-followed", g_object_ref(scroll), g_object_unref);
    }
    graphene_point_t origin;
    if (!gtk_widget_compute_point(section, content, &GRAPHENE_POINT_INIT(0, 0), &origin)) return 0;
    int own = (int)(across ? origin.x : origin.y);
    if (mirrored) own = gtk_widget_get_width(content) - own - room;
    int from = (int)gtk_adjustment_get_value(scroll), page = (int)gtk_adjustment_get_page_size(scroll);
    // GTK counts from the left in either direction of writing.
    if (mirrored) from = (int)gtk_adjustment_get_upper(scroll) - from - page;
    int start = own + place;
    return (part & 3) == 1 ? CLAMP(from - start, 0, MAX(rows_end - place - length, 0)) : CLAMP(from + page - start - length, -MAX(place - rows_start, 0), 0);
}

static inline void tepui_section_allocate(GtkWidget *w, GtkRequestedSize *sizes, int n, int width, int height, gboolean across, gboolean mirrored) {
    static const int order[] = { 1, 0, 2 };
    int place = 0, room = across ? width : height, rows_start = 0, rows_end = room;
    for (int i = 0; i < n; i++) {
        int part = tepui_section_part(GTK_WIDGET(sizes[i].data)) & 3, taken = sizes[i].minimum_size + tepui_stack_spacing(w);
        if (part == 1) rows_start += taken;
        if (part == 2) rows_end -= taken;
    }
    for (int turn = 0; turn < 3; turn++) {
        for (int i = 0; i < n; i++) {
            GtkWidget *child = GTK_WIDGET(sizes[i].data);
            int part = tepui_section_part(child), length = sizes[i].minimum_size, at = place;
            if ((part & 3) != order[turn]) continue;
            if (part & 4) at += tepui_section_shift(w, part, place, length, room, rows_start, rows_end, across, mirrored);
            GtkAllocation frame = across ? (GtkAllocation){ mirrored ? width - at - length : at, 0, length, height } : (GtkAllocation){ 0, at, width, length };
            gtk_widget_size_allocate(child, &frame, -1);
            place += length + tepui_stack_spacing(w);
        }
    }
}

static inline void tepui_stack_allocate(GtkWidget *w, int width, int height, int baseline) {
    (void)baseline;
    gboolean across = tepui_stack_axis(w) == GTK_ORIENTATION_HORIZONTAL;
    gboolean mirrored = across && gtk_widget_get_direction(w) == GTK_TEXT_DIR_RTL;
    int spacing = tepui_stack_spacing(w);
    int n = 0, least = 0, wanted = 0, place = 0;
    GtkRequestedSize *sizes = tepui_stack_lengths(w, across ? height : width, across ? width : height, &n, &least, &wanted);
    if (g_object_get_data(G_OBJECT(w), "tepui-section")) {
        tepui_section_allocate(w, sizes, n, width, height, across, mirrored);
        g_free(sizes);
        return;
    }
    for (int i = 0; i < n; i++) {
        int length = sizes[i].minimum_size;
        GtkAllocation frame = across ? (GtkAllocation){ mirrored ? width - place - length : place, 0, length, height } : (GtkAllocation){ 0, place, width, length };
        gtk_widget_size_allocate(GTK_WIDGET(sizes[i].data), &frame, -1);
        place += length + spacing;
    }
    g_free(sizes);
}

/// Gives the box the layout that its spacing and children need.
static inline void tepui_stack_update_layout(GtkWidget *box) {
    int spacing = tepui_stack_spacing(box);
    gboolean own = spacing < 0 || g_object_get_data(G_OBJECT(box), "tepui-stack-shares") || g_object_get_data(G_OBJECT(box), "tepui-section");
    gboolean had = tepui_stack_has_own_layout(box);
    if (own && !had) {
        g_object_set_data(G_OBJECT(box), "tepui-stack-axis", GINT_TO_POINTER(gtk_orientable_get_orientation(GTK_ORIENTABLE(box))));
        g_object_set_data(G_OBJECT(box), "tepui-own-layout", GINT_TO_POINTER(1));
        gtk_widget_set_layout_manager(box, gtk_custom_layout_new(tepui_stack_mode, tepui_stack_measure, tepui_stack_allocate));
    } else if (own) {
        gtk_widget_queue_resize(box);
    } else {
        if (had) gtk_widget_set_layout_manager(box, gtk_box_layout_new(tepui_stack_axis(box)));
        g_object_set_data(G_OBJECT(box), "tepui-own-layout", NULL);
        gtk_box_set_spacing(GTK_BOX(box), spacing);
    }
}

static inline void tepui_box_set_spacing(GtkWidget *box, int spacing) {
    if (!box || !GTK_IS_BOX(box)) return;
    g_object_set_data(G_OBJECT(box), "tepui-stack-spacing", GINT_TO_POINTER(spacing));
    tepui_stack_update_layout(box);
}

/// Makes the box that of a section, with its parts as `tepui_section_part` has them.
static inline void tepui_section_configure(GtkWidget *box) {
    if (!box || g_object_get_data(G_OBJECT(box), "tepui-section")) return;
    g_object_set_data(G_OBJECT(box), "tepui-section", box);
    tepui_stack_update_layout(box);
}

static inline void tepui_section_set_part(GtkWidget *child, int part) {
    if (child) g_object_set_data(G_OBJECT(child), "tepui-section-part", GINT_TO_POINTER(part));
}

/// Whether there is a view of a fixed ratio in this stack.
static inline void tepui_stack_set_shares(GtkWidget *box, gboolean shares) {
    if (!shares && !g_object_get_data(G_OBJECT(box), "tepui-stack-shares")) return;
    g_object_set_data(G_OBJECT(box), "tepui-stack-shares", GINT_TO_POINTER(shares ? 1 : 0));
    tepui_stack_update_layout(box);
}

static inline void tepui_widget_mark_spacer(GtkWidget *w) {
    g_object_set_data(G_OBJECT(w), "tepui-spacer", GINT_TO_POINTER(1));
}

static inline void tepui_box_set_orientation(GtkWidget *box, gboolean horizontal) {
    gtk_orientable_set_orientation(
        GTK_ORIENTABLE(box),
        horizontal ? GTK_ORIENTATION_HORIZONTAL : GTK_ORIENTATION_VERTICAL
    );
}

static inline gboolean tepui_box_is_horizontal(GtkWidget *box) {
    if (tepui_stack_has_own_layout(box)) return tepui_stack_axis(box) == GTK_ORIENTATION_HORIZONTAL;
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
        if (!GTK_IS_POPOVER(child)) {
            count++;
        }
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

static inline void tepui_widget_remove_css_class(GtkWidget *w, const char *css_class) {
    if (!w || !css_class || css_class[0] == '\0') return;
    if (gtk_widget_has_css_class(w, css_class)) {
        gtk_widget_remove_css_class(w, css_class);
    }
}

static inline gboolean tepui_widget_has_css_class_named(GtkWidget *w, const char *css_class) {
    if (!w || !css_class || css_class[0] == '\0') return FALSE;
    return gtk_widget_has_css_class(w, css_class);
}

static inline void tepui_scrolled_window_set_child(GtkWidget *scroller, GtkWidget *child) {
    GtkWidget *current = gtk_scrolled_window_get_child(GTK_SCROLLED_WINDOW(scroller));
    if (current && current != child && GTK_IS_VIEWPORT(current)) current = gtk_viewport_get_child(GTK_VIEWPORT(current));
    if (!child || current != child) {
        if (child) tepui_detach_from_parent(child);
        gtk_scrolled_window_set_child(GTK_SCROLLED_WINDOW(scroller), child);
    }
    tepui_scrolled_window_sync_hscroll_policy(scroller);
}

static inline void tepui_frame_set_child(GtkWidget *frame, GtkWidget *child) {
    if (child && gtk_frame_get_child(GTK_FRAME(frame)) == child) return;
    if (child) tepui_detach_from_parent(child);
    gtk_frame_set_child(GTK_FRAME(frame), child);
}

static inline void tepui_expander_set_child(GtkWidget *expander, GtkWidget *child) {
    if (child && gtk_expander_get_child(GTK_EXPANDER(expander)) == child) return;
    if (child) tepui_detach_from_parent(child);
    gtk_expander_set_child(GTK_EXPANDER(expander), child);
}

static inline void tepui_expander_set_expanded(GtkWidget *expander, gboolean expanded) {
    gtk_expander_set_expanded(GTK_EXPANDER(expander), expanded);
}

static inline void tepui_button_set_child(GtkWidget *button, GtkWidget *child) {
    if (!button) return;
    if (gtk_button_get_child(GTK_BUTTON(button)) == child) return;
    if (child) tepui_detach_from_parent(child);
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

/// End, Home and the page keys in a list whose far rows aren't built: it scrolls there, which has them
/// built, and then the row there gets the focus.
typedef struct {
    double y;
    /// -1 to the start, 1 to the end, 0 to `y`.
    int edge;
    int ticks;
    gboolean selects;
    gboolean extends;
} tepui_row_jump;

static inline gboolean tepui_list_row_is_unbuilt(GtkListBoxRow *row) {
    GtkWidget *child = row ? gtk_list_box_row_get_child(row) : NULL;
    return child && g_object_get_data(G_OBJECT(child), "tepui-lazy-watch") != NULL;
}

static inline GtkListBoxRow *tepui_list_box_edge_row(GtkListBox *box, int edge) {
    GtkWidget *row = edge < 0 ? gtk_widget_get_first_child(GTK_WIDGET(box)) : gtk_widget_get_last_child(GTK_WIDGET(box));
    while (row && !(GTK_IS_LIST_BOX_ROW(row) && gtk_widget_get_child_visible(row))) {
        row = edge < 0 ? gtk_widget_get_next_sibling(row) : gtk_widget_get_prev_sibling(row);
    }
    return row ? GTK_LIST_BOX_ROW(row) : NULL;
}

static inline GtkAdjustment *tepui_list_box_scroll(GtkWidget *box, double *top) {
    GtkWidget *scroller = gtk_widget_get_ancestor(box, GTK_TYPE_SCROLLED_WINDOW);
    GtkWidget *content = scroller ? gtk_scrolled_window_get_child(GTK_SCROLLED_WINDOW(scroller)) : NULL;
    if (content && GTK_IS_VIEWPORT(content)) content = gtk_viewport_get_child(GTK_VIEWPORT(content));
    graphene_rect_t bounds;
    if (!content || !gtk_widget_compute_bounds(box, content, &bounds)) return NULL;
    *top = bounds.origin.y;
    return gtk_scrolled_window_get_vadjustment(GTK_SCROLLED_WINDOW(scroller));
}

static inline gboolean tepui_on_row_jump_tick(GtkWidget *box, GdkFrameClock *clock, gpointer data) {
    (void)clock;
    tepui_row_jump *jump = (tepui_row_jump *)data;
    double top = 0;
    GtkAdjustment *scroll = tepui_list_box_scroll(box, &top);
    if (!scroll || ++jump->ticks > 90) return G_SOURCE_REMOVE;
    GtkListBoxRow *row = jump->edge ? tepui_list_box_edge_row(GTK_LIST_BOX(box), jump->edge)
        : gtk_list_box_get_row_at_y(GTK_LIST_BOX(box), (int)jump->y);
    if (!row) return G_SOURCE_REMOVE;
    if (tepui_list_row_is_unbuilt(row)) {
        double page = gtk_adjustment_get_page_size(scroll);
        double height = gtk_widget_get_height(box);
        double y = jump->edge < 0 ? 0 : jump->edge > 0 ? height - page : jump->y - page / 2;
        gtk_adjustment_set_value(scroll, top + MAX(0, y));
        return G_SOURCE_CONTINUE;
    }
    if (jump->selects && gtk_list_box_row_get_selectable(row)) {
        if (!jump->extends && gtk_list_box_get_selection_mode(GTK_LIST_BOX(box)) == GTK_SELECTION_MULTIPLE) {
            gtk_list_box_unselect_all(GTK_LIST_BOX(box));
        }
        gtk_list_box_select_row(GTK_LIST_BOX(box), row);
    }
    gtk_widget_grab_focus(GTK_WIDGET(row));
    return G_SOURCE_REMOVE;
}

static inline void tepui_on_list_box_move_cursor(
    GtkListBox *box, GtkMovementStep step, int count, gboolean extend, gboolean modify, gpointer data
) {
    (void)data;
    if (count == 0 || (step != GTK_MOVEMENT_BUFFER_ENDS && step != GTK_MOVEMENT_PAGES)) return;
    double top = 0, y = 0;
    GtkAdjustment *scroll = tepui_list_box_scroll(GTK_WIDGET(box), &top);
    if (!scroll) return;
    int edge = count < 0 ? -1 : 1;
    if (step == GTK_MOVEMENT_PAGES) {
        GtkWidget *focus = gtk_widget_get_focus_child(GTK_WIDGET(box));
        graphene_rect_t bounds;
        if (!focus || !gtk_widget_compute_bounds(focus, GTK_WIDGET(box), &bounds)) return;
        y = bounds.origin.y + count * gtk_adjustment_get_page_size(scroll);
        if (y > 0 && y < gtk_widget_get_height(GTK_WIDGET(box))) edge = 0;
    }
    GtkListBoxRow *row = edge ? tepui_list_box_edge_row(box, edge) : gtk_list_box_get_row_at_y(box, (int)y);
    if (!tepui_list_row_is_unbuilt(row)) return; // GTK gets there itself.
    g_signal_stop_emission_by_name(box, "move-cursor");
    tepui_row_jump *jump = g_new0(tepui_row_jump, 1);
    jump->y = y;
    jump->edge = edge;
    jump->selects = !modify;
    jump->extends = extend;
    gtk_widget_add_tick_callback(GTK_WIDGET(box), tepui_on_row_jump_tick, jump, g_free);
}

static inline void tepui_list_box_reach_unbuilt_rows(GtkWidget *box) {
    g_signal_connect(box, "move-cursor", G_CALLBACK(tepui_on_list_box_move_cursor), NULL);
}

typedef struct {
    GtkWidget *window; // NULL once it is gone
    guint tick;
    void (*show)(void *);
    void *context;
} tepui_frames;

static inline gboolean tepui_on_frame_tick(GtkWidget *w, GdkFrameClock *clock, gpointer data) {
    (void)w;
    (void)clock;
    tepui_frames *frames = (tepui_frames *)data;
    frames->show(frames->context);
    return G_SOURCE_CONTINUE;
}

/// Calls `show` before each frame of the widget's window, until `tepui_frames_stop`. NULL if that isn't on the screen.
static inline tepui_frames *tepui_frames_start(GtkWidget *w, void (*show)(void *), void *context) {
    GtkRoot *root = w ? gtk_widget_get_root(w) : NULL;
    if (!root || !gtk_widget_get_mapped(GTK_WIDGET(root))) return NULL;
    tepui_frames *frames = g_new0(tepui_frames, 1);
    frames->window = GTK_WIDGET(root);
    frames->show = show;
    frames->context = context;
    g_object_add_weak_pointer(G_OBJECT(root), (gpointer *)&frames->window);
    frames->tick = gtk_widget_add_tick_callback(frames->window, tepui_on_frame_tick, frames, NULL);
    return frames;
}

/// Also from within a frame.
static inline void tepui_frames_stop(tepui_frames *frames) {
    if (!frames) return;
    if (frames->window) {
        g_object_remove_weak_pointer(G_OBJECT(frames->window), (gpointer *)&frames->window);
        gtk_widget_remove_tick_callback(frames->window, frames->tick);
    }
    g_free(frames);
}

static inline GtkWidget *tepui_list_box_unwrap(GtkWidget *w);

/// Which row of a list has the focus: its place among the rows, and whether it is one that isn't built.
static inline int tepui_test_focused_row(GtkWidget *lb, gboolean *is_unbuilt) {
    lb = tepui_list_box_unwrap(lb);
    GtkWidget *row = lb ? gtk_widget_get_focus_child(lb) : NULL;
    if (!row || !GTK_IS_LIST_BOX_ROW(row)) return -1;
    *is_unbuilt = tepui_list_row_is_unbuilt(GTK_LIST_BOX_ROW(row));
    return gtk_list_box_row_get_index(GTK_LIST_BOX_ROW(row));
}

static inline void tepui_test_move_cursor(GtkWidget *lb, gboolean pages, int count) {
    lb = tepui_list_box_unwrap(lb);
    if (!lb) return;
    if (!gtk_widget_get_focus_child(lb)) gtk_widget_grab_focus(GTK_WIDGET(gtk_list_box_get_row_at_index(GTK_LIST_BOX(lb), 0)));
    g_signal_emit_by_name(lb, "move-cursor", pages ? GTK_MOVEMENT_PAGES : GTK_MOVEMENT_BUFFER_ENDS, count, FALSE, FALSE);
}

static inline GtkWidget *tepui_scrolled_list_new(void) {
    GtkWidget *sw = gtk_scrolled_window_new();
    gtk_scrolled_window_set_policy(GTK_SCROLLED_WINDOW(sw), GTK_POLICY_NEVER, GTK_POLICY_AUTOMATIC);
    gtk_widget_set_hexpand(sw, TRUE);
    gtk_widget_set_vexpand(sw, TRUE);
    GtkWidget *lb = gtk_list_box_new();
    tepui_list_box_reach_unbuilt_rows(lb);
    gtk_widget_add_css_class(lb, "tepui-list");
    gtk_list_box_set_selection_mode(GTK_LIST_BOX(lb), GTK_SELECTION_NONE);
    gtk_scrolled_window_set_child(GTK_SCROLLED_WINDOW(sw), lb);
    g_object_set_data(G_OBJECT(sw), "tepui-list-box", lb);
    return sw;
}

static inline GtkWidget *tepui_list_box_unwrap(GtkWidget *w) {
    if (!w) return NULL;
    if (GTK_IS_LIST_BOX(w)) return w;
    GtkWidget *inner = (GtkWidget *)g_object_get_data(G_OBJECT(w), "tepui-list-box");
    return (inner && GTK_IS_LIST_BOX(inner)) ? inner : NULL;
}

static inline void tepui_paned_configure_middle_column(GtkWidget *paned, int width) {
    if (!paned || !GTK_IS_PANED(paned)) return;
    int pos = width >= 220 ? width : 260;
    GtkWidget *start = gtk_paned_get_start_child(GTK_PANED(paned));
    if (start) {
        gtk_widget_set_size_request(start, pos, -1);
    }
    gtk_paned_set_position(GTK_PANED(paned), pos);
    gtk_paned_set_resize_start_child(GTK_PANED(paned), FALSE);
    gtk_paned_set_shrink_start_child(GTK_PANED(paned), FALSE);
    gtk_paned_set_resize_end_child(GTK_PANED(paned), TRUE);
    gtk_paned_set_shrink_end_child(GTK_PANED(paned), TRUE);
}

static inline GtkWidget *tepui_list_box_row_content(GtkWidget *row) {
    GtkWidget *child = GTK_IS_LIST_BOX_ROW(row) ? gtk_list_box_row_get_child(GTK_LIST_BOX_ROW(row)) : NULL;
    return child ? child : row;
}

static inline void tepui_list_box_take_out(GtkWidget *listBox, GtkWidget *row, GtkWidget *content) {
    if (content != row) gtk_list_box_row_set_child(GTK_LIST_BOX_ROW(row), NULL);
    gtk_list_box_remove(GTK_LIST_BOX(listBox), row);
}

static inline void tepui_list_box_clear_and_append(GtkWidget *listBox, GtkWidget *const *children, int count) {
    listBox = tepui_list_box_unwrap(listBox);
    if (!listBox) return;
    GHashTable *kept = tepui_widget_set_new(children, count);
    GtkWidget *row = gtk_widget_get_first_child(listBox);
    while (row) {
        GtkWidget *next = gtk_widget_get_next_sibling(row);
        GtkWidget *content = tepui_list_box_row_content(row);
        if (!g_hash_table_contains(kept, content)) tepui_list_box_take_out(listBox, row, content);
        row = next;
    }
    g_hash_table_unref(kept);
    int index = 0;
    row = gtk_widget_get_first_child(listBox);
    for (int i = 0; i < count; i++) {
        GtkWidget *child = children[i];
        if (!child) continue;
        if (row && tepui_list_box_row_content(row) != child) {
            // If the wanted row is the next one, this row is the one that moved.
            GtkWidget *next = gtk_widget_get_next_sibling(row);
            if (next && tepui_list_box_row_content(next) == child) {
                tepui_list_box_take_out(listBox, row, tepui_list_box_row_content(row));
                row = next;
            }
        }
        if (row && tepui_list_box_row_content(row) == child) {
            row = gtk_widget_get_next_sibling(row);
            index++;
            continue;
        }
        GtkWidget *old = gtk_widget_get_parent(child);
        if (old && GTK_IS_LIST_BOX_ROW(old) && gtk_widget_get_parent(old) == listBox) {
            tepui_list_box_take_out(listBox, old, child);
        } else if (old) {
            tepui_detach_from_parent(child);
        }
        GtkWidget *added = child;
        if (!GTK_IS_LIST_BOX_ROW(child)) {
            added = gtk_list_box_row_new();
            gtk_widget_add_css_class(added, "tepui-list-row");
            gtk_list_box_row_set_child(GTK_LIST_BOX_ROW(added), child);
            // The title of a link that is a row starts where the text of other rows does.
            GtkWidget *title = GTK_IS_BUTTON(child) && gtk_widget_has_css_class(child, "tepui-link") ? gtk_button_get_child(GTK_BUTTON(child)) : NULL;
            if (title && GTK_IS_LABEL(title)) gtk_widget_set_halign(title, GTK_ALIGN_START);
        }
        gtk_list_box_insert(GTK_LIST_BOX(listBox), added, index++);
    }
}

/// 0 no selection, 1 one row, 2 several.
static inline void tepui_list_box_set_selection_mode(GtkWidget *listBox, int mode) {
    listBox = tepui_list_box_unwrap(listBox);
    if (!listBox) return;
    GtkSelectionMode wanted = mode == 2 ? GTK_SELECTION_MULTIPLE : mode == 1 ? GTK_SELECTION_SINGLE : GTK_SELECTION_NONE;
    if (gtk_list_box_get_selection_mode(GTK_LIST_BOX(listBox)) != wanted) {
        gtk_list_box_set_selection_mode(GTK_LIST_BOX(listBox), wanted);
    }
    // A click that activates a row ignores Control and Shift.
    gtk_list_box_set_activate_on_single_click(GTK_LIST_BOX(listBox), mode != 2);
}

static inline gboolean tepui_list_box_is_row_selected(GtkWidget *lb, int index) {
    lb = tepui_list_box_unwrap(lb);
    GtkListBoxRow *row = lb && index >= 0 ? gtk_list_box_get_row_at_index(GTK_LIST_BOX(lb), index) : NULL;
    return row && gtk_list_box_row_is_selected(row);
}

static inline void tepui_list_box_set_row_selected(GtkWidget *lb, int index, gboolean selected) {
    lb = tepui_list_box_unwrap(lb);
    GtkListBoxRow *row = lb && index >= 0 ? gtk_list_box_get_row_at_index(GTK_LIST_BOX(lb), index) : NULL;
    if (!row || gtk_list_box_row_is_selected(row) == selected) return;
    if (selected) gtk_list_box_select_row(GTK_LIST_BOX(lb), row);
    else gtk_list_box_unselect_row(GTK_LIST_BOX(lb), row);
}

/// Whether Control or Shift is held, with which a click changes a selection instead of starting a new one.
static inline gboolean tepui_extends_selection(void) {
    GdkDisplay *display = gdk_display_get_default();
    GdkSeat *seat = display ? gdk_display_get_default_seat(display) : NULL;
    GdkDevice *keyboard = seat ? gdk_seat_get_keyboard(seat) : NULL;
    return keyboard && (gdk_device_get_modifier_state(keyboard) & (GDK_CONTROL_MASK | GDK_SHIFT_MASK)) != 0;
}

/// The list box inside a section, for rows that can be selected. `tepui_list_box_*` find it by the section.
static inline GtkWidget *tepui_section_make_rows(GtkWidget *section) {
    GtkWidget *rows = gtk_list_box_new();
    tepui_list_box_reach_unbuilt_rows(rows);
    gtk_widget_add_css_class(rows, "tepui-list");
    gtk_widget_add_css_class(rows, "navigation-sidebar");
    gtk_list_box_set_selection_mode(GTK_LIST_BOX(rows), GTK_SELECTION_SINGLE);
    g_object_set_data_full(G_OBJECT(section), "tepui-list-box", g_object_ref_sink(rows), g_object_unref);
    return rows;
}

/// For a whole section that is a row of a list: its own rows are selected, not it.
static inline void tepui_list_row_ignore(GtkWidget *content) {
    GtkWidget *row = content ? gtk_widget_get_parent(content) : NULL;
    if (!row || !GTK_IS_LIST_BOX_ROW(row)) return;
    gtk_list_box_row_set_selectable(GTK_LIST_BOX_ROW(row), FALSE);
    gtk_list_box_row_set_activatable(GTK_LIST_BOX_ROW(row), FALSE);
}

static inline int tepui_list_box_selected_index(GtkWidget *lb) {
    lb = tepui_list_box_unwrap(lb);
    GtkListBoxRow *row = lb ? gtk_list_box_get_selected_row(GTK_LIST_BOX(lb)) : NULL;
    return row ? gtk_list_box_row_get_index(row) : -1;
}

static inline gboolean tepui_widget_contains_toolbar_view(GtkWidget *w, int depth) {
    if (!w || depth > 8) return FALSE;
    if (ADW_IS_TOOLBAR_VIEW(w)) return TRUE;
    if (ADW_IS_NAVIGATION_SPLIT_VIEW(w) || GTK_IS_LIST_BOX(w) || GTK_IS_SCROLLED_WINDOW(w)) {
        return FALSE;
    }
    if (GTK_IS_BOX(w) || GTK_IS_OVERLAY(w)) {
        GtkWidget *first = gtk_widget_get_first_child(w);
        if (first && tepui_widget_contains_toolbar_view(first, depth + 1)) {
            return TRUE;
        }
    }
    return FALSE;
}

/// Whether people can't use one of the window's own actions. The buttons of a header bar that is made
/// later don't see that by themselves.
static inline void tepui_on_header_bar_map(GtkWidget *bar, gpointer data) {
    (void)data;
    GtkRoot *root = gtk_widget_get_root(bar);
    if (root && g_object_get_data(G_OBJECT(root), "tepui-no-minimizing"))
        gtk_widget_action_set_enabled(GTK_WIDGET(root), "window.minimize", FALSE);
}

static inline GtkWidget *tepui_header_bar_new(void) {
    GtkWidget *bar = adw_header_bar_new();
    g_signal_connect(bar, "map", G_CALLBACK(tepui_on_header_bar_map), NULL);
    return bar;
}

static inline GtkWidget *tepui_split_view_wrap_pane(
    GtkWidget *paneWidget,
    gboolean showStartButtons,
    gboolean showEndButtons,
    GtkWidget **outHeaderBar
) {
    if (outHeaderBar) *outHeaderBar = NULL;
    if (!paneWidget) return NULL;
    tepui_detach_from_parent(paneWidget);
    if (ADW_IS_TOOLBAR_VIEW(paneWidget) || tepui_widget_contains_toolbar_view(paneWidget, 0)) {
        return paneWidget;
    }
    GtkWidget *tv = adw_toolbar_view_new();
    adw_toolbar_view_set_top_bar_style(ADW_TOOLBAR_VIEW(tv), ADW_TOOLBAR_FLAT);
    GtkWidget *hb = tepui_header_bar_new();
    adw_header_bar_set_show_start_title_buttons(ADW_HEADER_BAR(hb), showStartButtons);
    adw_header_bar_set_show_end_title_buttons(ADW_HEADER_BAR(hb), showEndButtons);
    adw_toolbar_view_add_top_bar(ADW_TOOLBAR_VIEW(tv), hb);
    adw_toolbar_view_set_content(ADW_TOOLBAR_VIEW(tv), paneWidget);
    if (outHeaderBar) *outHeaderBar = hb;
    return tv;
}

/// The divider between a three-column split view's second and third column: the same one every time.
static inline GtkWidget *tepui_split_view_middle_paned(GtkWidget *splitView) {
    GtkWidget *paned = (GtkWidget *)g_object_get_data(G_OBJECT(splitView), "tepui-split-middle");
    if (!paned) {
        paned = gtk_paned_new(GTK_ORIENTATION_HORIZONTAL);
        g_object_set_data_full(G_OBJECT(splitView), "tepui-split-middle", g_object_ref_sink(paned), g_object_unref);
    }
    return paned;
}

/// Whether `pane` was the last widget set for this side and is still there.
static inline gboolean tepui_split_view_keeps_pane(GtkWidget *splitView, const char *key, GtkWidget *pane) {
    return g_object_get_data(G_OBJECT(splitView), key) == (gpointer)pane && gtk_widget_is_ancestor(pane, splitView);
}

static inline void tepui_split_view_set_panes(
    GtkWidget *splitView,
    GtkWidget *sidebarWidget,
    const char *sidebarTitle,
    GtkWidget *contentWidget,
    const char *contentTitle,
    gboolean showWindowButtons
) {
    gboolean detailOnly = (sidebarWidget == NULL);
    if (sidebarWidget && tepui_split_view_keeps_pane(splitView, "tepui-split-sidebar", sidebarWidget)) {
        GtkWidget *hb = (GtkWidget *)g_object_get_data(G_OBJECT(splitView), "tepui-split-sidebar-hb");
        gboolean hasTitle = (sidebarTitle && sidebarTitle[0] != '\0');
        if (hb) {
            adw_header_bar_set_show_title(ADW_HEADER_BAR(hb), hasTitle);
            adw_header_bar_set_show_start_title_buttons(ADW_HEADER_BAR(hb), showWindowButtons);
            adw_header_bar_set_show_end_title_buttons(ADW_HEADER_BAR(hb), FALSE);
        }
        adw_navigation_page_set_title(
            adw_navigation_split_view_get_sidebar(ADW_NAVIGATION_SPLIT_VIEW(splitView)), hasTitle ? sidebarTitle : "Sidebar"
        );
    } else if (sidebarWidget) {
        GtkWidget *sidebarHB = NULL;
        GtkWidget *wrappedSidebar = tepui_split_view_wrap_pane(sidebarWidget, showWindowButtons, FALSE, &sidebarHB);
        gboolean hasSidebarTitle = (sidebarTitle && sidebarTitle[0] != '\0');
        if (sidebarHB) {
            adw_header_bar_set_show_title(ADW_HEADER_BAR(sidebarHB), hasSidebarTitle);
        }
        AdwNavigationPage *sidebarPage = adw_navigation_page_new(wrappedSidebar, hasSidebarTitle ? sidebarTitle : "Sidebar");
        adw_navigation_split_view_set_sidebar(ADW_NAVIGATION_SPLIT_VIEW(splitView), sidebarPage);
        g_object_set_data(G_OBJECT(splitView), "tepui-split-sidebar-hb", sidebarHB);
        g_object_set_data(G_OBJECT(splitView), "tepui-split-sidebar", sidebarWidget);
    }
    if (contentWidget && tepui_split_view_keeps_pane(splitView, "tepui-split-content", contentWidget)) {
        GtkWidget *hb = (GtkWidget *)g_object_get_data(G_OBJECT(splitView), "tepui-split-content-hb");
        gboolean hasTitle = (contentTitle && contentTitle[0] != '\0');
        if (hb) {
            adw_header_bar_set_show_title(ADW_HEADER_BAR(hb), hasTitle);
            adw_header_bar_set_show_start_title_buttons(ADW_HEADER_BAR(hb), showWindowButtons && detailOnly);
            adw_header_bar_set_show_end_title_buttons(ADW_HEADER_BAR(hb), showWindowButtons);
        }
        adw_navigation_page_set_title(
            adw_navigation_split_view_get_content(ADW_NAVIGATION_SPLIT_VIEW(splitView)), hasTitle ? contentTitle : "Detail"
        );
    } else if (contentWidget) {
        GtkWidget *contentHB = NULL;
        GtkWidget *wrappedContent = tepui_split_view_wrap_pane(contentWidget, showWindowButtons && detailOnly, showWindowButtons, &contentHB);
        gboolean hasContentTitle = (contentTitle && contentTitle[0] != '\0');
        if (contentHB) {
            adw_header_bar_set_show_title(ADW_HEADER_BAR(contentHB), hasContentTitle);
        }
        AdwNavigationPage *contentPage = adw_navigation_page_new(wrappedContent, hasContentTitle ? contentTitle : "Detail");
        adw_navigation_split_view_set_content(ADW_NAVIGATION_SPLIT_VIEW(splitView), contentPage);
        g_object_set_data(G_OBJECT(splitView), "tepui-split-content-hb", contentHB);
        g_object_set_data(G_OBJECT(splitView), "tepui-split-content", contentWidget);
    }
}

static inline GtkWidget *tepui_split_view_get_sidebar_header_bar(GtkWidget *splitView) {
    if (!splitView) return NULL;
    return (GtkWidget *)g_object_get_data(G_OBJECT(splitView), "tepui-split-sidebar-hb");
}

static inline GtkWidget *tepui_split_view_get_content_header_bar(GtkWidget *splitView) {
    if (!splitView) return NULL;
    return (GtkWidget *)g_object_get_data(G_OBJECT(splitView), "tepui-split-content-hb");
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

static inline GtkCssProvider *tepui_shared_css_provider_new(void) {
    GdkDisplay *display = gdk_display_get_default();
    if (!display) return NULL;
    GtkCssProvider *provider = gtk_css_provider_new();
    gtk_style_context_add_provider_for_display(
        display,
        GTK_STYLE_PROVIDER(provider),
        GTK_STYLE_PROVIDER_PRIORITY_APPLICATION
    );
    return provider;
}

static inline void tepui_shared_css_provider_update(GtkCssProvider *provider, const char *css_rules) {
    if (!provider) return;
    gtk_css_provider_load_from_string(provider, css_rules ? css_rules : "");
}

static inline void tepui_shared_css_provider_destroy(GtkCssProvider *provider) {
    if (!provider) return;
    GdkDisplay *display = gdk_display_get_default();
    if (display) {
        gtk_style_context_remove_provider_for_display(display, GTK_STYLE_PROVIDER(provider));
    }
    g_object_unref(provider);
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

static inline gboolean tepui_on_activate_link(GtkWidget *w, gpointer data) {
    (void)w;
    tepui_void_closure *c = (tepui_void_closure *)data;
    if (c && c->fn) c->fn(c->ctx);
    return TRUE; // instead of GTK opening it
}

static inline gulong tepui_connect_activate_link(GtkWidget *button, tepui_void_fn fn, void *ctx) {
    tepui_void_closure *c = (tepui_void_closure *)malloc(sizeof(tepui_void_closure));
    if (!c) return 0;
    c->fn = fn;
    c->ctx = ctx;
    return g_signal_connect_data(
        G_OBJECT(button), "activate-link", G_CALLBACK(tepui_on_activate_link), c, tepui_free_closure, (GConnectFlags)0);
}

typedef struct {
    tepui_text_fn fn;
    void *ctx;
} tepui_link_closure;

static inline void tepui_free_link_closure(gpointer data, GClosure *closure) {
    (void)closure;
    free(data);
}

static inline gboolean tepui_on_label_link(GtkLabel *label, const char *uri, gpointer data) {
    (void)label;
    tepui_link_closure *c = (tepui_link_closure *)data;
    if (c && c->fn) c->fn(c->ctx, uri);
    return TRUE; // instead of GTK opening it
}

static inline gulong tepui_label_connect_link(GtkWidget *label, tepui_text_fn fn, void *ctx) {
    tepui_link_closure *c = (tepui_link_closure *)malloc(sizeof(tepui_link_closure));
    if (!c) return 0;
    c->fn = fn;
    c->ctx = ctx;
    return g_signal_connect_data(
        G_OBJECT(label), "activate-link", G_CALLBACK(tepui_on_label_link), c, tepui_free_link_closure, (GConnectFlags)0);
}

/// For tests: presses a link as the user would.
static inline void tepui_label_activate_link(GtkWidget *label, const char *uri) {
    gboolean handled = FALSE;
    g_signal_emit_by_name(label, "activate-link", uri, &handled);
}

/// For tests: how wide the text from byte `start` to `end` is drawn.
static inline double tepui_label_get_text_width(GtkWidget *label, int start, int end) {
    PangoLayout *layout = gtk_label_get_layout(GTK_LABEL(label));
    PangoRectangle a, b;
    pango_layout_index_to_pos(layout, start, &a);
    pango_layout_index_to_pos(layout, end, &b);
    return (double)(b.x - a.x) / PANGO_SCALE;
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

static inline void tepui_on_state_flags_changed(GtkWidget *widget, GtkStateFlags old, gpointer user_data) {
    tepui_bool_closure *c = (tepui_bool_closure *)user_data;
    gboolean pressed = (gtk_widget_get_state_flags(widget) & GTK_STATE_FLAG_ACTIVE) != 0;
    if (c && c->fn && pressed != ((old & GTK_STATE_FLAG_ACTIVE) != 0)) c->fn(c->ctx, pressed);
}

/// Tells when a button is pressed and released.
static inline gulong tepui_connect_pressed(GtkWidget *button, tepui_bool_fn fn, void *ctx) {
    tepui_bool_closure *c = (tepui_bool_closure *)malloc(sizeof(tepui_bool_closure));
    if (!c) return 0;
    c->fn = fn;
    c->ctx = ctx;
    return g_signal_connect_data(
        G_OBJECT(button), "state-flags-changed", G_CALLBACK(tepui_on_state_flags_changed), c, tepui_free_closure, (GConnectFlags)0);
}

/// For tests: the state a button has while it is pressed.
static inline void tepui_harness_set_pressed(GtkWidget *button, gboolean pressed) {
    if (pressed) gtk_widget_set_state_flags(button, GTK_STATE_FLAG_ACTIVE, FALSE);
    else gtk_widget_unset_state_flags(button, GTK_STATE_FLAG_ACTIVE);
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

static inline void tepui_on_check_button_toggled(GtkCheckButton *cb, gpointer user_data) {
    tepui_bool_closure *c = (tepui_bool_closure *)user_data;
    if (c && c->fn) {
        c->fn(c->ctx, gtk_check_button_get_active(cb));
    }
}

static inline gulong tepui_connect_check_button_toggled(GtkWidget *cb, tepui_bool_fn fn, void *ctx) {
    tepui_bool_closure *c = (tepui_bool_closure *)malloc(sizeof(tepui_bool_closure));
    if (!c) return 0;
    c->fn = fn;
    c->ctx = ctx;
    return g_signal_connect_data(
        G_OBJECT(cb),
        "toggled",
        G_CALLBACK(tepui_on_check_button_toggled),
        c,
        tepui_free_closure,
        (GConnectFlags)0
    );
}

static inline void tepui_on_toggle_button_toggled(GtkToggleButton *tb, gpointer user_data) {
    tepui_bool_closure *c = (tepui_bool_closure *)user_data;
    if (c && c->fn) {
        c->fn(c->ctx, gtk_toggle_button_get_active(tb));
    }
}

static inline gulong tepui_connect_toggle_button_toggled(GtkWidget *tb, tepui_bool_fn fn, void *ctx) {
    tepui_bool_closure *c = (tepui_bool_closure *)malloc(sizeof(tepui_bool_closure));
    if (!c) return 0;
    c->fn = fn;
    c->ctx = ctx;
    return g_signal_connect_data(
        G_OBJECT(tb),
        "toggled",
        G_CALLBACK(tepui_on_toggle_button_toggled),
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

/// What of a slider can be chosen, and where its filled part starts.
typedef struct {
    double step;
    double low, high;
    gboolean has_neutral;
    double neutral;
    GtkCssProvider *fill;
    char color[64];
    char css[512];
} tepui_slider_details;

static inline void tepui_free_slider_details(gpointer data) {
    tepui_slider_details *d = (tepui_slider_details *)data;
    if (d->fill) g_object_unref(d->fill);
    g_free(d);
}

static inline double tepui_slider_allowed(GtkRange *range, tepui_slider_details *d, double value) {
    double start = gtk_adjustment_get_lower(gtk_range_get_adjustment(range));
    double low = d->low, high = d->high;
    if (d->step > 0) {
        double first = ceil((low - start) / d->step - 1e-9), last = floor((high - start) / d->step + 1e-9);
        if (last < first) return low;
        return start + CLAMP(round((value - start) / d->step), first, last) * d->step;
    }
    return CLAMP(value, low, high);
}

/// GTK rounds to digits here and not to steps.
static inline gboolean tepui_on_slider_change(GtkRange *range, GtkScrollType scroll, double value, gpointer data) {
    (void)scroll; (void)data;
    tepui_slider_details *d = (tepui_slider_details *)g_object_get_data(G_OBJECT(range), "tepui-slider");
    if (!d) return FALSE;
    gtk_range_set_value(range, tepui_slider_allowed(range, d, value));
    return TRUE;
}

static inline void tepui_slider_draw_fill(GtkRange *range, gpointer data) {
    (void)data;
    tepui_slider_details *d = (tepui_slider_details *)g_object_get_data(G_OBJECT(range), "tepui-slider");
    if (!d || !d->fill) return;
    char css[512] = "";
    GtkAdjustment *all = gtk_range_get_adjustment(range);
    double low = gtk_adjustment_get_lower(all), length = gtk_adjustment_get_upper(all) - low;
    if (d->has_neutral && length > 0) {
        double a = (d->neutral - low) / length * 100, b = (gtk_range_get_value(range) - low) / length * 100;
        char from[G_ASCII_DTOSTR_BUF_SIZE], to[G_ASCII_DTOSTR_BUF_SIZE];
        g_ascii_formatd(from, sizeof(from), "%.3f", MIN(a, b));
        g_ascii_formatd(to, sizeof(to), "%.3f", MAX(a, b));
        gboolean rtl = gtk_widget_get_direction(GTK_WIDGET(range)) == GTK_TEXT_DIR_RTL;
        g_snprintf(css, sizeof(css),
            "trough { background-image: linear-gradient(to %s, transparent %s%%, %s %s%%, %s %s%%, transparent %s%%); }",
            rtl ? "left" : "right", from, d->color, from, d->color, to, to);
    }
    if (strcmp(css, d->css) == 0) return;
    g_strlcpy(d->css, css, sizeof(d->css));
    gtk_css_provider_load_from_string(d->fill, css);
}

static inline void tepui_slider_configure(
    GtkWidget *scale, double lower, double upper, double step, double low, double high,
    gboolean has_neutral, double neutral, const char *color, gboolean hides_thumb
) {
    tepui_slider_details *d = (tepui_slider_details *)g_object_get_data(G_OBJECT(scale), "tepui-slider");
    if (!d) {
        d = g_new0(tepui_slider_details, 1);
        g_object_set_data_full(G_OBJECT(scale), "tepui-slider", d, tepui_free_slider_details);
        g_signal_connect(scale, "change-value", G_CALLBACK(tepui_on_slider_change), NULL);
        g_signal_connect(scale, "value-changed", G_CALLBACK(tepui_slider_draw_fill), NULL);
    }
    d->step = step;
    d->low = MAX(low, lower);
    d->high = MAX(d->low, MIN(high, upper));
    d->has_neutral = has_neutral;
    d->neutral = neutral;
    g_strlcpy(d->color, color, sizeof(d->color));
    double by = step > 0 ? step : (upper - lower) / 100;
    GtkAdjustment *all = gtk_range_get_adjustment(GTK_RANGE(scale));
    if (gtk_adjustment_get_lower(all) != lower || gtk_adjustment_get_upper(all) != upper) gtk_range_set_range(GTK_RANGE(scale), lower, upper);
    if (gtk_adjustment_get_step_increment(all) != by) gtk_range_set_increments(GTK_RANGE(scale), by, by * 10);
    if (hides_thumb) gtk_widget_add_css_class(scale, "tepui-no-thumb");
    else gtk_widget_remove_css_class(scale, "tepui-no-thumb");
    gtk_scale_set_has_origin(GTK_SCALE(scale), !has_neutral);
    GtkWidget *trough = gtk_widget_get_first_child(scale);
    while (trough && strcmp(gtk_widget_get_css_name(trough), "trough") != 0) trough = gtk_widget_get_next_sibling(trough);
    if (has_neutral && !d->fill && trough) {
        d->fill = gtk_css_provider_new();
        G_GNUC_BEGIN_IGNORE_DEPRECATIONS
        gtk_style_context_add_provider(gtk_widget_get_style_context(trough), GTK_STYLE_PROVIDER(d->fill), GTK_STYLE_PROVIDER_PRIORITY_USER);
        G_GNUC_END_IGNORE_DEPRECATIONS
    }
    tepui_slider_draw_fill(GTK_RANGE(scale), NULL);
}

static inline void tepui_slider_clear_ticks(GtkWidget *scale) { gtk_scale_clear_marks(GTK_SCALE(scale)); }

static inline void tepui_slider_add_tick(GtkWidget *scale, double value, const char *label) {
    char *markup = label ? g_markup_escape_text(label, -1) : NULL;
    gtk_scale_add_mark(GTK_SCALE(scale), value, GTK_POS_BOTTOM, markup);
    g_free(markup);
}

static inline gboolean tepui_on_slider_event(GtkEventControllerLegacy *controller, GdkEvent *event, gpointer user_data) {
    (void)controller;
    tepui_bool_closure *c = (tepui_bool_closure *)user_data;
    if (!c->fn) return FALSE;
    GdkEventType type = gdk_event_get_event_type(event);
    if (type == GDK_BUTTON_PRESS || type == GDK_TOUCH_BEGIN) c->fn(c->ctx, TRUE);
    if (type == GDK_BUTTON_RELEASE || type == GDK_TOUCH_END || type == GDK_TOUCH_CANCEL) c->fn(c->ctx, FALSE);
    return FALSE;
}

/// Tells when the thumb of a slider is taken and let go.
static inline void tepui_slider_connect_held(GtkWidget *scale, tepui_bool_fn fn, void *ctx) {
    tepui_bool_closure *c = (tepui_bool_closure *)malloc(sizeof(tepui_bool_closure));
    if (!c) return;
    c->fn = fn;
    c->ctx = ctx;
    GtkEventController *events = gtk_event_controller_legacy_new();
    gtk_event_controller_set_propagation_phase(events, GTK_PHASE_CAPTURE);
    g_signal_connect_data(events, "event", G_CALLBACK(tepui_on_slider_event), c, tepui_free_closure, (GConnectFlags)0);
    g_object_set_data(G_OBJECT(scale), "tepui-held", c);
    gtk_widget_add_controller(scale, events);
}

/// The widget may be on screen a little longer than what it reports to.
static inline void tepui_slider_disconnect_held(GtkWidget *scale) {
    tepui_bool_closure *c = (tepui_bool_closure *)g_object_get_data(G_OBJECT(scale), "tepui-held");
    if (c) c->fn = NULL;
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

/// Where in the widget the event being handled is.
static inline void tepui_widget_set_event_point(GtkWidget *w, double x, double y) {
    double *point = (double *)g_malloc(2 * sizeof(double));
    point[0] = x;
    point[1] = y;
    g_object_set_data_full(G_OBJECT(w), "tepui-event-point", point, g_free);
}

static inline gboolean tepui_widget_get_event_point(GtkWidget *w, double *x, double *y) {
    double *point = w ? (double *)g_object_get_data(G_OBJECT(w), "tepui-event-point") : NULL;
    if (!point) return FALSE;
    *x = point[0];
    *y = point[1];
    return TRUE;
}

/// `.highPriorityGesture`: the widget's gestures get touches before the widgets in it. For the
/// gestures that it has now.
static inline void tepui_widget_set_gestures_go_first(GtkWidget *w, gboolean first) {
    if (!w) return;
    const char *keys[] = { "tepui-tap-gesture", "tepui-longpress-ctrl", "tepui-drag-ctrl" };
    for (int i = 0; i < 3; i++) {
        GtkEventController *controller = (GtkEventController *)g_object_get_data(G_OBJECT(w), keys[i]);
        if (controller) gtk_event_controller_set_propagation_phase(controller, first ? GTK_PHASE_CAPTURE : GTK_PHASE_BUBBLE);
    }
}

/// Takes the touch away from the widgets inside, if the gesture goes before theirs.
static inline void tepui_first_gesture_recognized(GtkGesture *gesture) {
    if (gtk_event_controller_get_propagation_phase(GTK_EVENT_CONTROLLER(gesture)) == GTK_PHASE_CAPTURE) {
        gtk_gesture_set_state(gesture, GTK_EVENT_SEQUENCE_CLAIMED);
    }
}

static inline void tepui_widget_set_tap_count(GtkWidget *w, int count) {
    if (w) g_object_set_data(G_OBJECT(w), "tepui-tap-count", GINT_TO_POINTER(count));
}

static inline int tepui_widget_tap_count(GtkWidget *w) {
    int count = GPOINTER_TO_INT(g_object_get_data(G_OBJECT(w), "tepui-tap-count"));
    return count > 1 ? count : 1;
}

static inline void tepui_on_gesture_pressed(GtkGestureClick *gesture, int n_press, double x, double y, gpointer user_data) {
    (void)n_press; (void)user_data;
    double *start = (double *)g_object_get_data(G_OBJECT(gesture), "tepui-tap-start");
    if (!start) {
        start = g_new0(double, 2);
        g_object_set_data_full(G_OBJECT(gesture), "tepui-tap-start", start, g_free);
    }
    start[0] = x;
    start[1] = y;
}

static inline void tepui_on_gesture_released(
    GtkGestureClick *gesture,
    int n_press,
    double x,
    double y,
    gpointer user_data
) {
    GtkWidget *w = gtk_event_controller_get_widget(GTK_EVENT_CONTROLLER(gesture));
    if (!w || n_press < 1 || n_press % tepui_widget_tap_count(w) != 0) return;
    // As in TepCore's own recognition, a drag isn't a tap.
    double *start = (double *)g_object_get_data(G_OBJECT(gesture), "tepui-tap-start");
    if (start && hypot(x - start[0], y - start[1]) > 10) return;
    tepui_widget_set_event_point(w, x, y);
    tepui_first_gesture_recognized(GTK_GESTURE(gesture));
    tepui_void_closure *c = (tepui_void_closure *)user_data;
    if (c && c->fn) {
        g_object_ref(gesture);
        c->fn(c->ctx);
        g_object_unref(gesture);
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
    if (!fn) {
        tepui_disconnect_tap_gesture(w);
        return;
    }
    GtkEventController *existing = (GtkEventController *)g_object_get_data(G_OBJECT(w), "tepui-tap-gesture");
    if (existing) {
        tepui_void_closure *ec = (tepui_void_closure *)g_object_get_data(G_OBJECT(existing), "tepui-closure");
        if (ec) {
            ec->fn = fn;
            ec->ctx = ctx;
            return;
        }
        tepui_disconnect_tap_gesture(w);
    }
    GtkGesture *gesture = gtk_gesture_click_new();
    tepui_void_closure *c = (tepui_void_closure *)malloc(sizeof(tepui_void_closure));
    if (!c) {
        g_object_unref(gesture);
        return;
    }
    c->fn = fn;
    c->ctx = ctx;
    g_object_set_data_full(G_OBJECT(gesture), "tepui-closure", c, free);
    g_signal_connect(
        G_OBJECT(gesture),
        "released",
        G_CALLBACK(tepui_on_gesture_released),
        c
    );
    g_signal_connect(G_OBJECT(gesture), "pressed", G_CALLBACK(tepui_on_gesture_pressed), NULL);
    gtk_widget_add_controller(w, GTK_EVENT_CONTROLLER(gesture));
    g_object_set_data(G_OBJECT(w), "tepui-tap-gesture", gesture);
}

static inline void tepui_simulate_tap_gesture_at(GtkWidget *w, int press, double x, double y) {
    GtkGesture *gesture = w ? (GtkGesture *)g_object_get_data(G_OBJECT(w), "tepui-tap-gesture") : NULL;
    if (gesture) g_signal_emit_by_name(G_OBJECT(gesture), "released", press, x, y);
}

static inline void tepui_simulate_tap_gesture(GtkWidget *w) {
    if (!w) return;
    GtkGesture *gesture = (GtkGesture *)g_object_get_data(G_OBJECT(w), "tepui-tap-gesture");
    if (gesture) {
        g_signal_emit_by_name(G_OBJECT(gesture), "released", tepui_widget_tap_count(w), 0.0, 0.0);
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
    if (!gtk_is_initialized()) return;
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

// MARK: - Sounds

/// `token`: which sound; `failed`: it couldn't be played.
typedef void (*tepui_sound_fn)(uint64_t token, gboolean failed);

typedef struct {
    tepui_sound_fn fn;
    uint64_t token;
    double position;
    gboolean failed;
} tepui_sound_end;

static inline gboolean tepui_sound_tell(gpointer data) {
    tepui_sound_end *end = (tepui_sound_end *)data;
    end->fn(end->token, end->failed);
    return G_SOURCE_REMOVE;
}

static inline void tepui_on_sound_notify(GtkMediaStream *stream, GParamSpec *pspec, gpointer data) {
    (void)pspec;
    tepui_sound_end *sound = (tepui_sound_end *)data;
    if (sound->position > 0 && gtk_media_stream_is_prepared(stream)) {
        if (gtk_media_stream_is_seekable(stream)) gtk_media_stream_seek(stream, (gint64)(sound->position * 1e6));
        sound->position = 0;
    }
    gboolean failed = gtk_media_stream_get_error(stream) != NULL;
    if (!failed && !gtk_media_stream_get_ended(stream)) return;
    // Not from here, as the answer may let go of the stream.
    tepui_sound_end *end = g_new0(tepui_sound_end, 1);
    *end = *sound;
    end->failed = failed;
    g_idle_add_full(G_PRIORITY_DEFAULT, tepui_sound_tell, end, g_free);
}

static inline void tepui_sound_free(gpointer data, GClosure *closure) {
    (void)closure;
    g_free(data);
}

/// Plays at once. Give it to `tepui_sound_stop` when it is over, too.
static inline void *tepui_sound_play(const char *path, double volume, gboolean loops, double position, uint64_t token, tepui_sound_fn fn) {
    GtkMediaStream *stream = gtk_media_file_new_for_filename(path);
    tepui_sound_end *sound = g_new0(tepui_sound_end, 1);
    sound->fn = fn;
    sound->token = token;
    sound->position = position;
    g_signal_connect_data(stream, "notify", G_CALLBACK(tepui_on_sound_notify), sound, tepui_sound_free, (GConnectFlags)0);
    gtk_media_stream_set_volume(stream, volume);
    gtk_media_stream_set_loop(stream, loops);
    gtk_media_stream_play(stream);
    return stream;
}

static inline void tepui_sound_set_volume(void *stream, double volume) {
    gtk_media_stream_set_volume(GTK_MEDIA_STREAM(stream), volume);
}

static inline void tepui_sound_stop(void *stream) {
    g_signal_handlers_disconnect_matched(stream, G_SIGNAL_MATCH_FUNC, 0, 0, NULL, (gpointer)tepui_on_sound_notify, NULL);
    gtk_media_stream_pause(GTK_MEDIA_STREAM(stream));
    g_object_unref(stream);
}

// MARK: - What the person has set up to use the computer more easily

typedef void (*tepui_accessibility_fn)(void *ctx, int settings);

typedef struct {
    tepui_accessibility_fn fn;
    void *ctx;
    GCancellable *search;
    GDBusProxy *status; // tells whether a screen reader is on; NULL without a session bus
    gulong contrast, animations;
} tepui_accessibility_watch;

static inline void tepui_accessibility_tell(tepui_accessibility_watch *watch) {
    int settings = 0;
    GVariant *reads = watch->status ? g_dbus_proxy_get_cached_property(watch->status, "ScreenReaderEnabled") : NULL;
    if (reads) {
        if (g_variant_is_of_type(reads, G_VARIANT_TYPE_BOOLEAN) && g_variant_get_boolean(reads)) settings |= 1;
        g_variant_unref(reads);
    }
    gboolean animates = TRUE;
    GtkSettings *all = gtk_settings_get_default();
    if (all) g_object_get(all, "gtk-enable-animations", &animates, NULL);
    if (!animates) settings |= 2;
    if (adw_style_manager_get_high_contrast(adw_style_manager_get_default())) settings |= 4;
    watch->fn(watch->ctx, settings);
}

static inline void tepui_on_accessibility_notify(GObject *object, GParamSpec *pspec, gpointer watch) {
    (void)object; (void)pspec;
    tepui_accessibility_tell((tepui_accessibility_watch *)watch);
}

static inline void tepui_on_accessibility_status(GDBusProxy *proxy, GVariant *changed, GStrv gone, gpointer watch) {
    (void)proxy; (void)changed; (void)gone;
    tepui_accessibility_tell((tepui_accessibility_watch *)watch);
}

static inline void tepui_on_accessibility_status_found(GObject *source, GAsyncResult *result, gpointer data) {
    (void)source;
    GError *error = NULL;
    GDBusProxy *proxy = g_dbus_proxy_new_for_bus_finish(result, &error);
    if (!proxy) { // without a bus, or cancelled: then `data` is gone
        g_clear_error(&error);
        return;
    }
    tepui_accessibility_watch *watch = (tepui_accessibility_watch *)data;
    watch->status = proxy;
    g_signal_connect(proxy, "g-properties-changed", G_CALLBACK(tepui_on_accessibility_status), watch);
    tepui_accessibility_tell(watch);
}

/// For tests.
static inline void tepui_settings_set_animations(gboolean animates) {
    g_object_set(gtk_settings_get_default(), "gtk-enable-animations", animates, NULL);
}

/// Calls `fn` now and at each change, until `tepui_accessibility_unwatch`.
static inline void *tepui_accessibility_watch_new(tepui_accessibility_fn fn, void *ctx) {
    GtkSettings *all = gtk_settings_get_default();
    if (!all) return NULL;
    tepui_accessibility_watch *watch = g_new0(tepui_accessibility_watch, 1);
    watch->fn = fn;
    watch->ctx = ctx;
    watch->contrast = g_signal_connect(adw_style_manager_get_default(), "notify::high-contrast", G_CALLBACK(tepui_on_accessibility_notify), watch);
    watch->animations = g_signal_connect(all, "notify::gtk-enable-animations", G_CALLBACK(tepui_on_accessibility_notify), watch);
    watch->search = g_cancellable_new();
    g_dbus_proxy_new_for_bus(
        G_BUS_TYPE_SESSION, G_DBUS_PROXY_FLAGS_DO_NOT_AUTO_START, NULL, "org.a11y.Bus", "/org/a11y/bus", "org.a11y.Status",
        watch->search, tepui_on_accessibility_status_found, watch
    );
    tepui_accessibility_tell(watch);
    return watch;
}

static inline void tepui_accessibility_unwatch(void *data) {
    tepui_accessibility_watch *watch = (tepui_accessibility_watch *)data;
    if (!watch) return;
    g_cancellable_cancel(watch->search);
    g_object_unref(watch->search);
    if (watch->status) {
        g_signal_handlers_disconnect_by_data(watch->status, watch);
        g_object_unref(watch->status);
    }
    g_signal_handler_disconnect(adw_style_manager_get_default(), watch->contrast);
    GtkSettings *all = gtk_settings_get_default();
    if (all) g_signal_handler_disconnect(all, watch->animations);
    g_free(watch);
}

typedef void (*tepui_open_uri_fn)(void *ctx, const char *uri);

typedef struct {
    tepui_open_uri_fn fn;
    void *ctx;
} tepui_open_uri_closure;

static inline void tepui_on_app_activate(GApplication *app, gpointer user_data) {
    (void)app;
    tepui_void_closure *c = (tepui_void_closure *)user_data;
    if (c && c->fn) {
        c->fn(c->ctx);
    }
}

static inline void tepui_on_app_open(
    GApplication *app,
    GFile **files,
    gint n_files,
    const gchar *hint,
    gpointer user_data
) {
    (void)app;
    (void)hint;
    tepui_open_uri_closure *c = (tepui_open_uri_closure *)user_data;
    if (!c || !c->fn) return;
    for (gint i = 0; i < n_files; i++) {
        if (!files[i]) continue;
        char *uri = g_file_get_uri(files[i]);
        if (uri) {
            c->fn(c->ctx, uri);
            g_free(uri);
        }
    }
}

static inline AdwApplication *tepui_adw_app_new(const char *app_id) {
    return adw_application_new(app_id ? app_id : "dev.tepui.app", G_APPLICATION_HANDLES_OPEN);
}

static inline gulong tepui_adw_app_connect_open(AdwApplication *app, tepui_open_uri_fn fn, void *ctx) {
    tepui_open_uri_closure *c = (tepui_open_uri_closure *)malloc(sizeof(tepui_open_uri_closure));
    if (!c) return 0;
    c->fn = fn;
    c->ctx = ctx;
    return g_signal_connect_data(
        G_OBJECT(app),
        "open",
        G_CALLBACK(tepui_on_app_open),
        c,
        tepui_free_closure,
        (GConnectFlags)0
    );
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
    if (content) tepui_detach_from_parent(content);
    adw_application_window_set_content(ADW_APPLICATION_WINDOW(win), content);
}

static inline void tepui_adw_window_set_managed_content(
    GtkWidget *win,
    const char *title,
    GtkWidget *content,
    gboolean hasOwnHeaderBar
) {
    if (!win) return;
    if (!content) {
        adw_application_window_set_content(ADW_APPLICATION_WINDOW(win), NULL);
        return;
    }
    if (hasOwnHeaderBar && adw_application_window_get_content(ADW_APPLICATION_WINDOW(win)) == content) {
        return;
    }
    tepui_detach_from_parent(content);
    if (hasOwnHeaderBar) {
        adw_application_window_set_content(ADW_APPLICATION_WINDOW(win), content);
        return;
    }
    GtkWidget *tv = adw_toolbar_view_new();
    adw_toolbar_view_set_top_bar_style(ADW_TOOLBAR_VIEW(tv), ADW_TOOLBAR_FLAT);
    GtkWidget *hb = tepui_header_bar_new();
    GtkWidget *wt = adw_window_title_new(title ? title : "TepUI", "");
    adw_header_bar_set_title_widget(ADW_HEADER_BAR(hb), wt);
    adw_toolbar_view_add_top_bar(ADW_TOOLBAR_VIEW(tv), hb);
    adw_toolbar_view_set_content(ADW_TOOLBAR_VIEW(tv), content);
    g_object_set_data(G_OBJECT(tv), "tepui-window-title", wt);
    adw_application_window_set_content(ADW_APPLICATION_WINDOW(win), tv);
}

static inline void tepui_window_present(GtkWidget *win) {
    if (win) {
        gtk_window_present(GTK_WINDOW(win));
    }
}

typedef void (*tepui_window_size_fn)(void *ctx, int width, int height);

/// Whether the window can close.
typedef int (*tepui_window_close_fn)(void *ctx);

typedef struct {
    void *ctx;
    tepui_window_close_fn on_close;
    /// With whether a person resized it: not for its first size, nor when it fills the screen or stops to.
    tepui_window_size_fn on_resize;
    gboolean by_app, was_large;
    tepui_void_fn on_phase;
    tepui_void_fn release;
    int width;
    int height;
    guint idle;
    guint phase_timer;
} tepui_window_events;

static inline void tepui_window_events_free(gpointer data) {
    tepui_window_events *e = (tepui_window_events *)data;
    if (e->idle) g_source_remove(e->idle);
    if (e->phase_timer) g_source_remove(e->phase_timer);
    if (e->release) e->release(e->ctx);
    g_free(e);
}

static inline gboolean tepui_on_window_close_request(GtkWindow *win, gpointer data) {
    (void)win;
    tepui_window_events *e = (tepui_window_events *)data;
    gboolean by_app = g_object_get_data(G_OBJECT(win), "tepui-closed-by-app") != NULL;
    g_object_set_data(G_OBJECT(win), "tepui-closed-by-app", NULL);
    // The desktop may ask for one that people can't close.
    if (!by_app && !gtk_window_get_deletable(win)) return TRUE;
    // GTK destroys the window if this is FALSE.
    return e->on_close && !e->on_close(e->ctx) ? TRUE : FALSE;
}

static inline gboolean tepui_on_window_resize_idle(gpointer data) {
    GtkWidget *win = GTK_WIDGET(data);
    tepui_window_events *e = (tepui_window_events *)g_object_get_data(G_OBJECT(win), "tepui-window-events");
    if (!e) return G_SOURCE_REMOVE;
    e->idle = 0;
    // Without the shadow, which the surface's size includes.
    int width = gtk_widget_get_width(win), height = gtk_widget_get_height(win);
    if (width > 0 && height > 0 && (width != e->width || height != e->height)) {
        gboolean large = gtk_window_is_maximized(GTK_WINDOW(win)) || gtk_window_is_fullscreen(GTK_WINDOW(win));
        e->by_app = e->width == 0 || large || e->was_large || g_object_get_data(G_OBJECT(win), "tepui-sized-by-app") != NULL;
        g_object_set_data(G_OBJECT(win), "tepui-sized-by-app", NULL);
        e->was_large = large;
        e->width = width;
        e->height = height;
        if (e->on_resize) e->on_resize(e->ctx, width, height);
    }
    return G_SOURCE_REMOVE;
}

static inline void tepui_on_window_surface_layout(GdkSurface *surface, int width, int height, gpointer data) {
    (void)surface; (void)width; (void)height;
    tepui_window_events *e = (tepui_window_events *)g_object_get_data(G_OBJECT(data), "tepui-window-events");
    // Later, since changing widgets while they are laid out is not allowed.
    if (e && !e->idle) e->idle = g_idle_add(tepui_on_window_resize_idle, data);
}

static inline void tepui_on_window_realize(GtkWidget *win, gpointer data) {
    (void)data;
    GdkSurface *surface = gtk_native_get_surface(GTK_NATIVE(win));
    if (surface) g_signal_connect_object(surface, "layout", G_CALLBACK(tepui_on_window_surface_layout), win, (GConnectFlags)0);
}

static inline gboolean tepui_on_window_phase_timer(gpointer data) {
    tepui_window_events *e = (tepui_window_events *)data;
    e->phase_timer = 0;
    if (e->on_phase) e->on_phase(e->ctx);
    return G_SOURCE_REMOVE;
}

static inline void tepui_on_window_phase(GObject *win, GParamSpec *pspec, gpointer data) {
    (void)win; (void)pspec;
    tepui_window_events *e = (tepui_window_events *)data;
    // Later: focus leaves one window before it comes to the next.
    if (!e->phase_timer) e->phase_timer = g_timeout_add(100, tepui_on_window_phase_timer, e);
}

static inline int tepui_window_is_active(GtkWidget *win) {
    return win && gtk_window_is_active(GTK_WINDOW(win)) ? 1 : 0;
}

/// Whether nothing of the window is seen, such as when it is minimized. GTK tells since 4.12.
static inline int tepui_window_is_suspended(GtkWidget *win) {
    if (!win || !g_object_class_find_property(G_OBJECT_GET_CLASS(win), "suspended")) return 0;
    gboolean suspended = FALSE;
    g_object_get(win, "suspended", &suspended, NULL);
    return suspended ? 1 : 0;
}

/// Asks when the user or the app closes a window, before it goes, and tells each size it gets, and when
/// it may have come to the front or left it.
/// `release` is called with `ctx` when the window is gone.
static inline void tepui_window_connect_events(
    GtkWidget *win, void *ctx, tepui_window_close_fn on_close, tepui_window_size_fn on_resize, tepui_void_fn on_phase,
    tepui_void_fn release
) {
    if (!win) return;
    tepui_window_events *e = g_new0(tepui_window_events, 1);
    e->ctx = ctx;
    e->on_close = on_close;
    e->on_resize = on_resize;
    e->on_phase = on_phase;
    e->release = release;
    g_object_set_data_full(G_OBJECT(win), "tepui-window-events", e, tepui_window_events_free);
    g_signal_connect(win, "close-request", G_CALLBACK(tepui_on_window_close_request), e);
    g_signal_connect(win, "realize", G_CALLBACK(tepui_on_window_realize), NULL);
    g_signal_connect(win, "notify::is-active", G_CALLBACK(tepui_on_window_phase), e);
    if (g_object_class_find_property(G_OBJECT_GET_CLASS(win), "suspended"))
        g_signal_connect(win, "notify::suspended", G_CALLBACK(tepui_on_window_phase), e);
}

static inline gboolean tepui_app_id_is_valid(const char *app_id) {
    return app_id && g_application_id_is_valid(app_id);
}

static inline void tepui_window_set_title(GtkWidget *win, const char *title) {
    if (win && title) {
        gtk_window_set_title(GTK_WINDOW(win), title);
        GtkWidget *content = ADW_IS_APPLICATION_WINDOW(win) ? adw_application_window_get_content(ADW_APPLICATION_WINDOW(win)) : NULL;
        gpointer shown = content ? g_object_get_data(G_OBJECT(content), "tepui-window-title") : NULL;
        if (shown) adw_window_title_set_title(ADW_WINDOW_TITLE(shown), title);
    }
}

/// For the app. People close windows by their buttons.
static inline void tepui_window_close(GtkWidget *win) {
    if (win) {
        g_object_ref(win);
        g_object_set_data(G_OBJECT(win), "tepui-closed-by-app", win);
        gtk_window_close(GTK_WINDOW(win));
        g_object_set_data(G_OBJECT(win), "tepui-closed-by-app", NULL);
        g_object_unref(win);
    }
}

/// Whether the size that is being told came from a person.
static inline int tepui_window_is_resized_by_person(GtkWidget *win) {
    tepui_window_events *e = win ? (tepui_window_events *)g_object_get_data(G_OBJECT(win), "tepui-window-events") : NULL;
    return e && !e->by_app ? 1 : 0;
}

/// What people can do with the window: there is no close button, or one to minimize it that does nothing.
static inline void tepui_window_set_allows(GtkWidget *win, gboolean closing, gboolean minimizing) {
    if (!GTK_IS_WINDOW(win)) return;
    gtk_window_set_deletable(GTK_WINDOW(win), closing);
    gtk_widget_action_set_enabled(win, "window.minimize", minimizing);
    g_object_set_data(G_OBJECT(win), "tepui-no-minimizing", minimizing ? NULL : win);
}

static inline GtkWidget *tepui_find_window_controls(GtkWidget *w) {
    if (GTK_IS_WINDOW_CONTROLS(w) && gtk_widget_get_first_child(w)) return w;
    for (GtkWidget *c = gtk_widget_get_first_child(w); c; c = gtk_widget_get_next_sibling(c)) {
        GtkWidget *found = tepui_find_window_controls(c);
        if (found) return found;
    }
    return NULL;
}

/// Whether the button for one of the window's own actions can be used, such as "window.minimize", or -1 without one.
static inline int tepui_window_allows_action(GtkWidget *win, const char *name) {
    GtkWidget *header = win ? tepui_find_window_controls(win) : NULL;
    for (GtkWidget *c = header ? gtk_widget_get_first_child(header) : NULL; c; c = gtk_widget_get_next_sibling(c)) {
        if (GTK_IS_ACTIONABLE(c) && g_strcmp0(gtk_actionable_get_action_name(GTK_ACTIONABLE(c)), name) == 0)
            return gtk_widget_get_sensitive(c);
    }
    return -1;
}

static inline void tepui_window_press_close(GtkWidget *win) {
    if (GTK_IS_WINDOW(win)) gtk_window_close(GTK_WINDOW(win));
}

static inline int tepui_window_is_resizable(GtkWidget *win) {
    return GTK_IS_WINDOW(win) && gtk_window_get_resizable(GTK_WINDOW(win)) ? 1 : 0;
}

static inline void tepui_window_set_above(GtkWidget *win, GtkWidget *other) {
    if (GTK_IS_WINDOW(win) && win != other) gtk_window_set_transient_for(GTK_WINDOW(win), other ? GTK_WINDOW(other) : NULL);
}

static inline int tepui_window_is_above(GtkWidget *win, GtkWidget *other) {
    return GTK_IS_WINDOW(win) && other && gtk_window_get_transient_for(GTK_WINDOW(win)) == GTK_WINDOW(other) ? 1 : 0;
}

/// The window system goes on with the drag, and moves the window.
static inline void tepui_drag_moves_window(GtkGestureDrag *drag) {
    GtkWidget *widget = gtk_event_controller_get_widget(GTK_EVENT_CONTROLLER(drag));
    GtkWidget *win = widget ? GTK_WIDGET(gtk_widget_get_root(widget)) : NULL;
    double x = 0, y = 0;
    if (!win || !GTK_IS_WINDOW(win) || !gtk_gesture_drag_get_start_point(drag, &x, &y)) return;
    graphene_point_t start = GRAPHENE_POINT_INIT((float)x, (float)y);
    if (widget != win && !gtk_widget_compute_point(widget, win, &start, &start)) return;
    GdkSurface *surface = gtk_native_get_surface(GTK_NATIVE(win));
    GdkDevice *device = gtk_gesture_get_device(GTK_GESTURE(drag));
    if (!GDK_IS_TOPLEVEL(surface) || !device) return;
    double sx = 0, sy = 0;
    gtk_native_get_surface_transform(GTK_NATIVE(win), &sx, &sy);
    gtk_gesture_set_state(GTK_GESTURE(drag), GTK_EVENT_SEQUENCE_CLAIMED);
    gdk_toplevel_begin_move(GDK_TOPLEVEL(surface), device, GDK_BUTTON_PRIMARY, start.x + sx, start.y + sy,
                            gtk_event_controller_get_current_event_time(GTK_EVENT_CONTROLLER(drag)));
    gtk_event_controller_reset(GTK_EVENT_CONTROLLER(drag));
}

static inline void tepui_on_background_drag(GtkGestureDrag *drag, double dx, double dy, gpointer data) {
    if (gtk_drag_check_threshold(GTK_WIDGET(data), 0, 0, (int)dx, (int)dy)) tepui_drag_moves_window(drag);
}

/// The drag that is being told of is to move its window, once it has been told.
static inline void tepui_request_window_move(void) {
    GdkDisplay *display = gdk_display_get_default();
    if (display) g_object_set_data(G_OBJECT(display), "tepui-window-move", GINT_TO_POINTER(1));
}

static inline gboolean tepui_take_window_move(void) {
    GdkDisplay *display = gdk_display_get_default();
    return display && g_object_steal_data(G_OBJECT(display), "tepui-window-move") != NULL;
}

/// Lets people move the window by what is behind its controls, which take their own drags first.
static inline void tepui_window_set_moves_by_background(GtkWidget *win, gboolean moves) {
    if (!win) return;
    GtkEventController *drag = (GtkEventController *)g_object_get_data(G_OBJECT(win), "tepui-background-drag");
    if (moves && !drag) {
        drag = GTK_EVENT_CONTROLLER(gtk_gesture_drag_new());
        g_signal_connect(drag, "drag-update", G_CALLBACK(tepui_on_background_drag), win);
        gtk_widget_add_controller(win, drag);
        g_object_set_data(G_OBJECT(win), "tepui-background-drag", drag);
    } else if (!moves && drag) {
        g_object_set_data(G_OBJECT(win), "tepui-background-drag", NULL);
        gtk_widget_remove_controller(win, drag);
    }
}

/// Whether windows are drawn by the graphics processor, and not by the software renderer.
static inline int tepui_draws_in_space(void) {
    const char *renderer = g_getenv("GSK_RENDERER");
    if (renderer && strcmp(renderer, "cairo") == 0) return 0;
    GdkDisplay *display = gdk_display_get_default();
    return display && gdk_display_prepare_gl(display, NULL) ? 1 : 0;
}

/// The size of the first display, which may be the only one.
static inline void tepui_display_size(int *width, int *height) {
    GdkDisplay *display = gdk_display_get_default();
    GdkMonitor *monitor = display ? (GdkMonitor *)g_list_model_get_item(gdk_display_get_monitors(display), 0) : NULL;
    if (!monitor) return;
    GdkRectangle bounds;
    gdk_monitor_get_geometry(monitor, &bounds);
    *width = bounds.width;
    *height = bounds.height;
    g_object_unref(monitor);
}

/// The size that a window would have for its content. A width or height below 0 isn't given.
static inline void tepui_window_measure(GtkWidget *win, int *width, int *height) {
    GtkWidget *content = ADW_IS_APPLICATION_WINDOW(win) ? adw_application_window_get_content(ADW_APPLICATION_WINDOW(win)) : NULL;
    if (!content) return;
    int least = 0, natural = 0;
    gtk_widget_measure(content, GTK_ORIENTATION_HORIZONTAL, -1, &least, &natural, NULL, NULL);
    *width = MAX(least, *width >= 0 ? MIN(natural, *width) : natural);
    gtk_widget_measure(content, GTK_ORIENTATION_VERTICAL, *width, &least, &natural, NULL, NULL);
    *height = MAX(least, *height >= 0 ? MIN(natural, *height) : natural);
}

static inline void tepui_window_set_resizable(GtkWidget *win, gboolean is_resizable) {
    if (GTK_IS_WINDOW(win)) gtk_window_set_resizable(GTK_WINDOW(win), is_resizable);
}

static inline void tepui_window_set_default_size(GtkWidget *win, int width, int height) {
    if (win) {
        g_object_set_data(G_OBJECT(win), "tepui-sized-by-app", win);
        gtk_window_set_default_size(GTK_WINDOW(win), width, height);
    }
}

static inline int tepui_window_is_full_screen(GtkWidget *win) {
    return win && gtk_window_is_fullscreen(GTK_WINDOW(win)) ? 1 : 0;
}

static inline void tepui_window_toggle_fullscreen(GtkWidget *win) {
    if (!win) return;
    if (gtk_window_is_fullscreen(GTK_WINDOW(win))) {
        gtk_window_unfullscreen(GTK_WINDOW(win));
    } else {
        gtk_window_fullscreen(GTK_WINDOW(win));
    }
}

static inline int tepui_adw_app_run(AdwApplication *app) {
    return g_application_run(G_APPLICATION(app), 0, NULL);
}

static inline int tepui_adw_app_run_args(AdwApplication *app, int argc, char *const *argv) {
    return g_application_run(G_APPLICATION(app), argc, (char **)argv);
}

// MARK: - Overlay (ZStack), SearchEntry, CenterBox (Toolbar), Inline HeaderBar & StatusPage

static inline gboolean tepui_widget_has_parent(GtkWidget *w) {
    return (w && gtk_widget_get_parent(w) != NULL) ? TRUE : FALSE;
}

static inline void tepui_widget_set_visible(GtkWidget *w, gboolean visible) {
    if (w) {
        gtk_widget_set_visible(w, visible);
    }
}

static inline gboolean tepui_widget_get_visible(GtkWidget *w) {
    return (w && gtk_widget_get_visible(w)) ? TRUE : FALSE;
}

/// Removes the overlays that are not in `children`, and puts the rest in order after the main child.
static inline void tepui_overlay_sync(
    GtkWidget *overlay, GtkWidget *const *children, int from, int count,
    const int *halign_codes, const int *valign_codes, int first_measured, int last_measured
) {
    GtkWidget *main_child = gtk_overlay_get_child(GTK_OVERLAY(overlay));
    GHashTable *kept = tepui_widget_set_new(children + from, count > from ? count - from : 0);
    GtkWidget *child = gtk_widget_get_first_child(overlay);
    while (child) {
        GtkWidget *next = gtk_widget_get_next_sibling(child);
        if (child != main_child && !GTK_IS_POPOVER(child) && !g_hash_table_contains(kept, child)) {
            gtk_overlay_remove_overlay(GTK_OVERLAY(overlay), child);
        }
        child = next;
    }
    g_hash_table_unref(kept);
    GtkWidget *previous = main_child;
    for (int i = from; i < count; i++) {
        if (!children[i]) continue;
        if (halign_codes) gtk_widget_set_halign(children[i], tepui_align_from_code(halign_codes[i]));
        if (valign_codes) gtk_widget_set_valign(children[i], tepui_align_from_code(valign_codes[i]));
        if (gtk_widget_get_parent(children[i]) != overlay) {
            tepui_detach_from_parent(children[i]);
            gtk_overlay_add_overlay(GTK_OVERLAY(overlay), children[i]);
        }
        gtk_overlay_set_measure_overlay(GTK_OVERLAY(overlay), children[i], i >= first_measured && i <= last_measured);
        tepui_widget_place_after(overlay, children[i], previous);
        previous = children[i];
    }
}

/// What has the focus in a widget that is about to change its parent, which takes the focus away.
typedef struct { GtkWidget *widget; int start, end; } tepui_kept_focus;

static inline tepui_kept_focus tepui_focus_keep(GtkWidget *around) {
    tepui_kept_focus kept = { NULL, 0, 0 };
    GtkRoot *root = around ? gtk_widget_get_root(around) : NULL;
    GtkWidget *focus = root ? gtk_root_get_focus(root) : NULL;
    if (!focus || (focus != around && !gtk_widget_is_ancestor(focus, around))) return kept;
    kept.widget = g_object_ref(focus);
    if (GTK_IS_TEXT(focus)) gtk_editable_get_selection_bounds(GTK_EDITABLE(focus), &kept.start, &kept.end);
    return kept;
}

static inline void tepui_focus_restore(tepui_kept_focus kept) {
    if (!kept.widget) return;
    if (!gtk_widget_get_root(kept.widget)) {
        // It was taken out for good.
    } else if (GTK_IS_TEXT(kept.widget)) {
        gtk_text_grab_focus_without_selecting(GTK_TEXT(kept.widget));
        gtk_editable_select_region(GTK_EDITABLE(kept.widget), kept.start, kept.end);
    } else {
        gtk_widget_grab_focus(kept.widget);
    }
    g_object_unref(kept.widget);
}

static inline void tepui_overlay_clear_and_set(
    GtkWidget *overlay,
    GtkWidget *const *children,
    int count,
    const int *halign_codes,
    const int *valign_codes,
    gboolean first_decides
) {
    if (!overlay) return;
    GtkWidget *first = count > 0 && children ? children[0] : NULL;
    tepui_kept_focus kept = { NULL, 0, 0 };
    if (gtk_overlay_get_child(GTK_OVERLAY(overlay)) != first) {
        kept = tepui_focus_keep(overlay);
        gtk_overlay_set_child(GTK_OVERLAY(overlay), NULL);
        if (first) {
            if (gtk_widget_get_parent(first) == overlay) gtk_overlay_remove_overlay(GTK_OVERLAY(overlay), first);
            else tepui_detach_from_parent(first);
            gtk_overlay_set_child(GTK_OVERLAY(overlay), first);
        }
    }
    if (first && halign_codes) gtk_widget_set_halign(first, tepui_align_from_code(halign_codes[0]));
    if (first && valign_codes) gtk_widget_set_valign(first, tepui_align_from_code(valign_codes[0]));
    tepui_overlay_sync(overlay, children, 1, children ? count : 0, halign_codes, valign_codes, 0, first_decides ? 0 : count);
    tepui_focus_restore(kept);
}

/// None of the children decides the size, or only the last one.
static inline void tepui_overlay_set_children_unmeasured(
    GtkWidget *overlay,
    GtkWidget *const *children,
    const int *halign_codes,
    const int *valign_codes,
    int count,
    gboolean last_decides
) {
    if (!overlay) return;
    GtkWidget *main_child = gtk_overlay_get_child(GTK_OVERLAY(overlay));
    if (!main_child || g_object_get_data(G_OBJECT(main_child), "tepui-overlay-anchor") == NULL) {
        gtk_overlay_set_child(GTK_OVERLAY(overlay), NULL);
        GtkWidget *anchor = gtk_box_new(GTK_ORIENTATION_VERTICAL, 0);
        if (!last_decides) gtk_widget_set_hexpand(anchor, TRUE);
        g_object_set_data(G_OBJECT(anchor), "tepui-overlay-anchor", GINT_TO_POINTER(1));
        gtk_overlay_set_child(GTK_OVERLAY(overlay), anchor);
    }
    tepui_overlay_sync(overlay, children, 0, children ? count : 0, halign_codes, valign_codes, last_decides ? count - 1 : count, count);
}

static inline int tepui_overlay_child_count(GtkWidget *overlay) {
    if (!overlay) return 0;
    int count = 0;
    GtkWidget *child = gtk_widget_get_first_child(overlay);
    while (child) {
        if (!GTK_IS_POPOVER(child) && g_object_get_data(G_OBJECT(child), "tepui-overlay-anchor") == NULL) {
            count++;
        }
        child = gtk_widget_get_next_sibling(child);
    }
    return count;
}

static inline void tepui_search_entry_set_placeholder(GtkWidget *w, const char *placeholder) {
    if (!w) return;
    gtk_search_entry_set_placeholder_text(GTK_SEARCH_ENTRY(w), placeholder ? placeholder : "");
}

static inline const char *tepui_search_entry_get_placeholder(GtkWidget *w) {
    if (!w) return "";
    const char *txt = gtk_search_entry_get_placeholder_text(GTK_SEARCH_ENTRY(w));
    return txt ? txt : "";
}

static inline GtkWidget *tepui_center_box_new(void) {
    return gtk_center_box_new();
}

static inline void tepui_center_box_set_slots(
    GtkWidget *cb,
    GtkWidget *start_w,
    GtkWidget *center_w,
    GtkWidget *end_w
) {
    if (!cb) return;
    if (start_w && gtk_widget_get_parent(start_w) != cb) {
        tepui_detach_from_parent(start_w);
    }
    if (center_w && gtk_widget_get_parent(center_w) != cb) {
        tepui_detach_from_parent(center_w);
    }
    if (end_w && gtk_widget_get_parent(end_w) != cb) {
        tepui_detach_from_parent(end_w);
    }
    gtk_center_box_set_start_widget(GTK_CENTER_BOX(cb), start_w);
    gtk_center_box_set_center_widget(GTK_CENTER_BOX(cb), center_w);
    gtk_center_box_set_end_widget(GTK_CENTER_BOX(cb), end_w);
}

static inline GtkWidget *tepui_center_box_get_start(GtkWidget *cb) {
    return cb ? gtk_center_box_get_start_widget(GTK_CENTER_BOX(cb)) : NULL;
}

static inline GtkWidget *tepui_center_box_get_center(GtkWidget *cb) {
    return cb ? gtk_center_box_get_center_widget(GTK_CENTER_BOX(cb)) : NULL;
}

static inline GtkWidget *tepui_center_box_get_end(GtkWidget *cb) {
    return cb ? gtk_center_box_get_end_widget(GTK_CENTER_BOX(cb)) : NULL;
}

static inline GtkWidget *tepui_toolbar_view_new(gboolean raisedTopBar) {
    GtkWidget *tv = adw_toolbar_view_new();
    adw_toolbar_view_set_top_bar_style(
        ADW_TOOLBAR_VIEW(tv),
        raisedTopBar ? ADW_TOOLBAR_RAISED_BORDER : ADW_TOOLBAR_FLAT
    );
    adw_toolbar_view_set_bottom_bar_style(ADW_TOOLBAR_VIEW(tv), ADW_TOOLBAR_RAISED_BORDER);
    gtk_widget_set_hexpand(tv, TRUE);
    gtk_widget_set_vexpand(tv, TRUE);
    return tv;
}

static inline void tepui_toolbar_view_set_content(GtkWidget *tv, GtkWidget *content) {
    if (!tv || !ADW_IS_TOOLBAR_VIEW(tv)) return;
    if (content && adw_toolbar_view_get_content(ADW_TOOLBAR_VIEW(tv)) == content) return;
    if (content) {
        g_object_ref(content);
        tepui_detach_from_parent(content);
        adw_toolbar_view_set_content(ADW_TOOLBAR_VIEW(tv), content);
        g_object_unref(content);
    } else {
        adw_toolbar_view_set_content(ADW_TOOLBAR_VIEW(tv), NULL);
    }
}

static inline void tepui_toolbar_view_add_top_bar(GtkWidget *tv, GtkWidget *bar) {
    if (!tv || !bar || !ADW_IS_TOOLBAR_VIEW(tv)) return;
    if (gtk_widget_get_parent(bar) == tv) return;
    g_object_ref(bar);
    tepui_detach_from_parent(bar);
    adw_toolbar_view_add_top_bar(ADW_TOOLBAR_VIEW(tv), bar);
    g_object_unref(bar);
}

static inline void tepui_toolbar_view_add_bottom_bar(GtkWidget *tv, GtkWidget *bar) {
    if (!tv || !bar || !ADW_IS_TOOLBAR_VIEW(tv)) return;
    if (gtk_widget_get_parent(bar) == tv) return;
    g_object_ref(bar);
    tepui_detach_from_parent(bar);
    adw_toolbar_view_add_bottom_bar(ADW_TOOLBAR_VIEW(tv), bar);
    g_object_unref(bar);
}

static inline GtkWidget *tepui_window_title_new(const char *title) {
    return adw_window_title_new(title ? title : "", "");
}

static inline void tepui_window_title_set_title(GtkWidget *wt, const char *title) {
    if (!wt || !ADW_IS_WINDOW_TITLE(wt)) return;
    adw_window_title_set_title(ADW_WINDOW_TITLE(wt), title ? title : "");
}

static inline void tepui_window_title_set_subtitle(GtkWidget *wt, const char *subtitle) {
    if (!wt || !ADW_IS_WINDOW_TITLE(wt)) return;
    adw_window_title_set_subtitle(ADW_WINDOW_TITLE(wt), subtitle ? subtitle : "");
}

/// Gives the list row that `child` is in a class.
static inline void tepui_row_add_css_class(GtkWidget *child, const char *name) {
    for (int i = 0; child && i < 4 && !GTK_IS_LIST_BOX(child); i++, child = gtk_widget_get_parent(child)) {
        if (GTK_IS_LIST_BOX_ROW(child)) { gtk_widget_add_css_class(child, name); return; }
    }
}

/// The space below the list row that `child` is in.
static inline void tepui_row_set_spacing(GtkWidget *child, int spacing) {
    for (int i = 0; child && i < 4 && !GTK_IS_LIST_BOX(child); i++, child = gtk_widget_get_parent(child)) {
        if (GTK_IS_LIST_BOX_ROW(child)) { gtk_widget_set_margin_bottom(child, spacing); return; }
    }
}

static inline const char *tepui_window_title_get_title(GtkWidget *wt) {
    if (!wt || !ADW_IS_WINDOW_TITLE(wt)) return "";
    const char *t = adw_window_title_get_title(ADW_WINDOW_TITLE(wt));
    return t ? t : "";
}

static inline GtkWidget *tepui_inline_header_bar_new(void) {
    GtkWidget *hb = tepui_header_bar_new();
    adw_header_bar_set_show_start_title_buttons(ADW_HEADER_BAR(hb), FALSE);
    adw_header_bar_set_show_end_title_buttons(ADW_HEADER_BAR(hb), FALSE);
    return hb;
}

static inline void tepui_header_bar_set_show_title(GtkWidget *hb, gboolean show) {
    if (!hb) return;
    adw_header_bar_set_show_title(ADW_HEADER_BAR(hb), show);
}

static inline void tepui_header_bar_set_show_title_buttons(GtkWidget *hb, gboolean showStart, gboolean showEnd) {
    if (!hb || !ADW_IS_HEADER_BAR(hb)) return;
    adw_header_bar_set_show_start_title_buttons(ADW_HEADER_BAR(hb), showStart);
    adw_header_bar_set_show_end_title_buttons(ADW_HEADER_BAR(hb), showEnd);
}

static inline void tepui_header_bar_set_title_widget(GtkWidget *hb, GtkWidget *title_widget) {
    if (!hb || !ADW_IS_HEADER_BAR(hb)) return;
    if (title_widget && adw_header_bar_get_title_widget(ADW_HEADER_BAR(hb)) == title_widget) return;
    if (title_widget) {
        g_object_ref(title_widget);
        tepui_detach_from_parent(title_widget);
        adw_header_bar_set_title_widget(ADW_HEADER_BAR(hb), title_widget);
        g_object_unref(title_widget);
    } else {
        adw_header_bar_set_title_widget(ADW_HEADER_BAR(hb), NULL);
    }
}

static inline void tepui_header_bar_pack_start(GtkWidget *hb, GtkWidget *child) {
    if (!hb || !child || !ADW_IS_HEADER_BAR(hb)) return;
    if (gtk_widget_get_parent(child) == hb) return;
    g_object_ref(child);
    tepui_detach_from_parent(child);
    adw_header_bar_pack_start(ADW_HEADER_BAR(hb), child);
    g_object_unref(child);
}

static inline void tepui_header_bar_pack_end(GtkWidget *hb, GtkWidget *child) {
    if (!hb || !child || !ADW_IS_HEADER_BAR(hb)) return;
    if (gtk_widget_get_parent(child) == hb) return;
    g_object_ref(child);
    tepui_detach_from_parent(child);
    adw_header_bar_pack_end(ADW_HEADER_BAR(hb), child);
    g_object_unref(child);
}

static inline GtkWidget *tepui_icon_button_new(const char *icon_name, const char *tooltip) {
    GtkWidget *btn = gtk_button_new_from_icon_name(icon_name ? icon_name : "go-previous-symbolic");
    gtk_widget_add_css_class(btn, "flat");
    if (tooltip && tooltip[0] != '\0') {
        gtk_widget_set_tooltip_text(btn, tooltip);
    }
    return btn;
}

static inline void tepui_status_page_configure_optional(
    GtkWidget *page,
    const char *title,
    const char *desc,
    const char *icon
) {
    if (!page) return;
    adw_status_page_set_title(ADW_STATUS_PAGE(page), title ? title : "");
    adw_status_page_set_description(ADW_STATUS_PAGE(page), desc ? desc : "");
    adw_status_page_set_icon_name(ADW_STATUS_PAGE(page), (icon && icon[0] != '\0') ? icon : NULL);
}

static inline void tepui_status_page_set_child(GtkWidget *page, GtkWidget *child) {
    if (!page) return;
    if (child && gtk_widget_get_parent(child) != page) {
        tepui_detach_from_parent(child);
    }
    adw_status_page_set_child(ADW_STATUS_PAGE(page), child);
}

static inline GtkWidget *tepui_status_page_get_child(GtkWidget *page) {
    return page ? adw_status_page_get_child(ADW_STATUS_PAGE(page)) : NULL;
}

static inline const char *tepui_status_page_get_title(GtkWidget *page) {
    if (!page) return "";
    const char *t = adw_status_page_get_title(ADW_STATUS_PAGE(page));
    return t ? t : "";
}

static inline const char *tepui_status_page_get_description(GtkWidget *page) {
    if (!page) return "";
    const char *d = adw_status_page_get_description(ADW_STATUS_PAGE(page));
    return d ? d : "";
}

static inline void tepui_split_view_update_titles(
    GtkWidget *splitView,
    const char *sidebarTitle,
    const char *contentTitle
) {
    if (!splitView) return;
    AdwNavigationPage *sidebarPage = adw_navigation_split_view_get_sidebar(ADW_NAVIGATION_SPLIT_VIEW(splitView));
    GtkWidget *sidebarHB = (GtkWidget *)g_object_get_data(G_OBJECT(splitView), "tepui-split-sidebar-hb");
    if (sidebarPage && sidebarTitle) {
        gboolean hasTitle = sidebarTitle[0] != '\0';
        if (sidebarHB) adw_header_bar_set_show_title(ADW_HEADER_BAR(sidebarHB), hasTitle);
        adw_navigation_page_set_title(sidebarPage, hasTitle ? sidebarTitle : "Sidebar");
    }
    AdwNavigationPage *contentPage = adw_navigation_split_view_get_content(ADW_NAVIGATION_SPLIT_VIEW(splitView));
    GtkWidget *contentHB = (GtkWidget *)g_object_get_data(G_OBJECT(splitView), "tepui-split-content-hb");
    if (contentPage && contentTitle) {
        gboolean hasTitle = contentTitle[0] != '\0';
        if (contentHB) adw_header_bar_set_show_title(ADW_HEADER_BAR(contentHB), hasTitle);
        adw_navigation_page_set_title(contentPage, hasTitle ? contentTitle : "Detail");
    }
}

static inline const char *tepui_split_view_get_sidebar_title(GtkWidget *splitView) {
    if (!splitView) return "";
    GtkWidget *sidebarHB = (GtkWidget *)g_object_get_data(G_OBJECT(splitView), "tepui-split-sidebar-hb");
    if (sidebarHB && !adw_header_bar_get_show_title(ADW_HEADER_BAR(sidebarHB))) return "";
    AdwNavigationPage *page = adw_navigation_split_view_get_sidebar(ADW_NAVIGATION_SPLIT_VIEW(splitView));
    const char *t = page ? adw_navigation_page_get_title(page) : NULL;
    return t ? t : "";
}

static inline const char *tepui_split_view_get_content_title(GtkWidget *splitView) {
    if (!splitView) return "";
    AdwNavigationPage *page = adw_navigation_split_view_get_content(ADW_NAVIGATION_SPLIT_VIEW(splitView));
    const char *t = page ? adw_navigation_page_get_title(page) : NULL;
    return t ? t : "";
}

// MARK: - Modal Presentations (AdwDialog, AdwAlertDialog, GtkPopover, Right-Click ContextMenu)

static inline void tepui_on_dialog_closed(AdwDialog *dialog, gpointer user_data) {
    (void)dialog;
    tepui_void_closure *c = (tepui_void_closure *)user_data;
    if (c && c->fn) {
        c->fn(c->ctx);
    }
}

static inline void tepui_on_alert_response(AdwAlertDialog *dialog, const char *response, gpointer user_data) {
    (void)dialog;
    tepui_text_closure *c = (tepui_text_closure *)user_data;
    if (c && c->fn) {
        c->fn(c->ctx, response ? response : "");
    }
}

static inline GtkWidget *tepui_adw_dialog_new(const char *title, int width, int height) {
    AdwDialog *d = adw_dialog_new();
    if (title && title[0] != '\0') {
        adw_dialog_set_title(d, title);
    }
    if (width > 0) {
        adw_dialog_set_content_width(d, width);
    }
    if (height > 0) {
        adw_dialog_set_content_height(d, height);
    }
    adw_dialog_set_can_close(d, TRUE);
    g_object_ref_sink(G_OBJECT(d));
    return GTK_WIDGET(d);
}

static inline void tepui_adw_dialog_set_child(GtkWidget *dialog, GtkWidget *child) {
    if (!dialog) return;
    if (child) tepui_detach_from_parent(child);
    adw_dialog_set_child(ADW_DIALOG(dialog), child);
}

static inline void tepui_adw_dialog_set_chrome_child(
    GtkWidget *dialog,
    const char *title,
    GtkWidget *child,
    gboolean hasOwnHeaderBar
) {
    if (!dialog) return;
    if (!child) {
        adw_dialog_set_child(ADW_DIALOG(dialog), NULL);
        return;
    }
    tepui_detach_from_parent(child);
    if (hasOwnHeaderBar || ADW_IS_TOOLBAR_VIEW(child)) {
        adw_dialog_set_child(ADW_DIALOG(dialog), child);
        return;
    }
    GtkWidget *tv = adw_toolbar_view_new();
    adw_toolbar_view_set_top_bar_style(ADW_TOOLBAR_VIEW(tv), ADW_TOOLBAR_FLAT);
    GtkWidget *hb = tepui_header_bar_new();
    if (title && title[0] != '\0') {
        adw_header_bar_set_title_widget(ADW_HEADER_BAR(hb), adw_window_title_new(title, ""));
    }
    adw_toolbar_view_add_top_bar(ADW_TOOLBAR_VIEW(tv), hb);
    adw_toolbar_view_set_content(ADW_TOOLBAR_VIEW(tv), child);
    adw_dialog_set_child(ADW_DIALOG(dialog), tv);
}

static inline gboolean tepui_widget_has_realized_root(GtkWidget *w) {
    if (!w) return FALSE;
    return (gtk_widget_get_root(w) != NULL && gtk_widget_get_realized(w)) ? TRUE : FALSE;
}

static inline void tepui_adw_dialog_present(GtkWidget *dialog, GtkWidget *parent) {
    if (!dialog) return;
    GtkRoot *root = parent ? gtk_widget_get_root(parent) : NULL;
    adw_dialog_present(ADW_DIALOG(dialog), root ? parent : NULL);
}

static inline void tepui_adw_dialog_clear_focus(GtkWidget *dialog) {
    if (!dialog) return;
    GtkRoot *root = gtk_widget_get_root(dialog);
    if (root && GTK_IS_ROOT(root)) {
        GtkWidget *focus = gtk_root_get_focus(root);
        if (focus && GTK_IS_WIDGET(focus) && (focus == dialog || gtk_widget_is_ancestor(focus, dialog))) {
            gtk_root_set_focus(root, NULL);
        }
    }
}

static inline gboolean tepui_adw_dialog_has_sheet_open_prop(GtkWidget *dialog, gboolean *out_open) {
    if (!dialog) return FALSE;
    GtkWidget *bin = gtk_widget_get_first_child(dialog);
    if (!bin) return FALSE;
    GtkWidget *sheet = gtk_widget_get_first_child(bin);
    if (!sheet) return FALSE;
    if (!g_object_class_find_property(G_OBJECT_GET_CLASS(sheet), "open")) return FALSE;
    if (out_open) {
        gboolean open = FALSE;
        g_object_get(G_OBJECT(sheet), "open", &open, NULL);
        *out_open = open;
    }
    return TRUE;
}

static inline void tepui_adw_dialog_wait_for_open(GtkWidget *dialog) {
    if (!dialog) return;
    GtkWidget *parent = gtk_widget_get_parent(dialog);
    if (!parent || !gtk_widget_get_realized(parent)) return;
    gboolean is_open = FALSE;
    if (!tepui_adw_dialog_has_sheet_open_prop(dialog, &is_open)) return;
    // Libadwaita 1.5.0 defers opening AdwFloatingSheet/AdwBottomSheet for 2 frame-clock ticks in
    // map_tick_cb(); calling close/force_close while open == FALSE is a silent no-op that leaves
    // the dialog stuck in AdwDialogHost. Pump until open == TRUE before closing.
    for (int i = 0; i < 80 && !is_open; i++) {
        while (g_main_context_pending(NULL)) {
            g_main_context_iteration(NULL, FALSE);
        }
        if (!tepui_adw_dialog_has_sheet_open_prop(dialog, &is_open) || is_open) break;
        g_usleep(3000);
    }
    while (g_main_context_pending(NULL)) {
        g_main_context_iteration(NULL, FALSE);
    }
}

static inline void tepui_adw_dialog_force_close(GtkWidget *dialog) {
    if (!dialog) return;
    g_object_ref(G_OBJECT(dialog));
    tepui_adw_dialog_wait_for_open(dialog);
    tepui_adw_dialog_clear_focus(dialog);
    adw_dialog_force_close(ADW_DIALOG(dialog));
    while (g_main_context_pending(NULL)) {
        g_main_context_iteration(NULL, FALSE);
    }
    g_object_unref(G_OBJECT(dialog));
}

static inline void tepui_adw_dialog_simulate_close(GtkWidget *dialog) {
    if (!dialog) return;
    g_object_ref(G_OBJECT(dialog));
    tepui_adw_dialog_wait_for_open(dialog);
    tepui_adw_dialog_clear_focus(dialog);
    adw_dialog_close(ADW_DIALOG(dialog));
    while (g_main_context_pending(NULL)) {
        g_main_context_iteration(NULL, FALSE);
    }
    g_object_unref(G_OBJECT(dialog));
}

static inline void tepui_adw_dialog_unref(GtkWidget *dialog) {
    if (dialog) {
        g_object_unref(G_OBJECT(dialog));
    }
}

static inline gulong tepui_adw_dialog_connect_closed(GtkWidget *dialog, tepui_void_fn fn, void *ctx) {
    if (!dialog || !fn) return 0;
    tepui_void_closure *c = (tepui_void_closure *)malloc(sizeof(tepui_void_closure));
    if (!c) return 0;
    c->fn = fn;
    c->ctx = ctx;
    return g_signal_connect_data(
        G_OBJECT(dialog),
        "closed",
        G_CALLBACK(tepui_on_dialog_closed),
        c,
        tepui_free_closure,
        (GConnectFlags)0
    );
}

static inline GtkWidget *tepui_adw_alert_dialog_new(const char *heading, const char *body) {
    AdwDialog *d = adw_alert_dialog_new(heading ? heading : "", body ? body : "");
    g_object_ref_sink(G_OBJECT(d));
    return GTK_WIDGET(d);
}

static inline void tepui_adw_alert_dialog_add_response(
    GtkWidget *dialog,
    const char *id,
    const char *label,
    int appearance_code
) {
    if (!dialog || !id || !label) return;
    adw_alert_dialog_add_response(ADW_ALERT_DIALOG(dialog), id, label);
    if (appearance_code == 2) {
        adw_alert_dialog_set_response_appearance(ADW_ALERT_DIALOG(dialog), id, ADW_RESPONSE_DESTRUCTIVE);
    } else if (appearance_code == 1) {
        adw_alert_dialog_set_response_appearance(ADW_ALERT_DIALOG(dialog), id, ADW_RESPONSE_SUGGESTED);
    }
}

static inline void tepui_adw_alert_dialog_set_response_enabled(GtkWidget *dialog, const char *id, gboolean enabled) {
    if (dialog && adw_alert_dialog_has_response(ADW_ALERT_DIALOG(dialog), id)) {
        adw_alert_dialog_set_response_enabled(ADW_ALERT_DIALOG(dialog), id, enabled);
    }
}

/// For tests.
static inline gboolean tepui_adw_alert_dialog_response_is_enabled(GtkWidget *dialog, const char *id) {
    return adw_alert_dialog_get_response_enabled(ADW_ALERT_DIALOG(dialog), id);
}

/// For tests.
static inline gboolean tepui_adw_alert_dialog_shows(GtkWidget *dialog, GtkWidget *control) {
    return gtk_widget_is_ancestor(control, dialog) && gtk_widget_get_mapped(control);
}

static inline void tepui_adw_alert_dialog_set_default_response(GtkWidget *dialog, const char *id) {
    if (dialog) adw_alert_dialog_set_default_response(ADW_ALERT_DIALOG(dialog), id);
}

/// Puts controls between the text and the buttons.
static inline void tepui_adw_alert_dialog_set_controls(GtkWidget *dialog, GtkWidget *const *controls, int count) {
    if (!dialog) return;
    GtkWidget *box = gtk_box_new(GTK_ORIENTATION_VERTICAL, 12);
    for (int n = 0; n < count; n++) {
        if (!controls[n]) continue;
        tepui_detach_from_parent(controls[n]);
        gtk_widget_set_hexpand(controls[n], TRUE);
        if (GTK_IS_ENTRY(controls[n])) gtk_entry_set_activates_default(GTK_ENTRY(controls[n]), TRUE);
        if (GTK_IS_PASSWORD_ENTRY(controls[n])) g_object_set(controls[n], "activates-default", TRUE, NULL);
        gtk_box_append(GTK_BOX(box), controls[n]);
    }
    adw_alert_dialog_set_extra_child(ADW_ALERT_DIALOG(dialog), box);
}

static inline void tepui_adw_alert_dialog_set_close_response(GtkWidget *dialog, const char *id) {
    if (!dialog || !id) return;
    adw_alert_dialog_set_close_response(ADW_ALERT_DIALOG(dialog), id);
}

static inline const char *tepui_adw_alert_dialog_get_heading(GtkWidget *dialog) {
    if (!dialog) return "";
    const char *h = adw_alert_dialog_get_heading(ADW_ALERT_DIALOG(dialog));
    return h ? h : "";
}

static inline const char *tepui_adw_alert_dialog_get_body(GtkWidget *dialog) {
    if (!dialog) return "";
    const char *b = adw_alert_dialog_get_body(ADW_ALERT_DIALOG(dialog));
    return b ? b : "";
}

static inline gboolean tepui_adw_alert_dialog_has_response(GtkWidget *dialog, const char *id) {
    if (!dialog || !id) return FALSE;
    return adw_alert_dialog_has_response(ADW_ALERT_DIALOG(dialog), id);
}

static inline const char *tepui_adw_alert_dialog_get_default_response(GtkWidget *dialog) {
    if (!dialog) return "";
    const char *r = adw_alert_dialog_get_default_response(ADW_ALERT_DIALOG(dialog));
    return r ? r : "";
}

static inline gulong tepui_adw_alert_dialog_connect_response(GtkWidget *dialog, tepui_text_fn fn, void *ctx) {
    if (!dialog || !fn) return 0;
    tepui_text_closure *c = (tepui_text_closure *)malloc(sizeof(tepui_text_closure));
    if (!c) return 0;
    c->fn = fn;
    c->ctx = ctx;
    return g_signal_connect_data(
        G_OBJECT(dialog),
        "response",
        G_CALLBACK(tepui_on_alert_response),
        c,
        tepui_free_closure,
        (GConnectFlags)0
    );
}

static inline void tepui_adw_alert_dialog_emit_response(GtkWidget *dialog, const char *id) {
    if (!dialog || !id) return;
    g_object_ref(G_OBJECT(dialog));
    tepui_adw_dialog_wait_for_open(dialog);
    g_signal_emit_by_name(G_OBJECT(dialog), "response", id);
    tepui_adw_dialog_force_close(dialog);
    g_object_unref(G_OBJECT(dialog));
}

static inline void tepui_on_popover_closed(GtkPopover *popover, gpointer user_data) {
    (void)popover;
    tepui_void_closure *c = (tepui_void_closure *)user_data;
    if (c && c->fn) {
        c->fn(c->ctx);
    }
}

static inline GtkWidget *tepui_popover_new_for_parent(GtkWidget *parent) {
    if (!parent) return NULL;
    GtkWidget *pop = gtk_popover_new();
    g_object_ref_sink(G_OBJECT(pop));
    gtk_popover_set_autohide(GTK_POPOVER(pop), TRUE);
    gtk_widget_set_parent(pop, parent);
    return pop;
}

static inline gboolean tepui_widget_has_focus_within(GtkWidget *w);

/// Whether the focus goes between a field and its suggestions, which the app isn't told of: for it, the field keeps the focus.
static inline gboolean tepui_focus_is_quiet(GtkWidget *w) {
    for (; w; w = gtk_widget_get_parent(w)) if (g_object_get_data(G_OBJECT(w), "tepui-focus-quiet")) return TRUE;
    return FALSE;
}

static inline gboolean tepui_popover_has_focus(GtkWidget *pop) {
    GtkRoot *root = pop ? gtk_widget_get_root(pop) : NULL;
    GtkWidget *focus = root ? gtk_root_get_focus(root) : NULL;
    return focus && gtk_widget_is_ancestor(focus, pop);
}

/// If the focus is in the suggestions, or was in one that is gone, the field gets it back, with its cursor where it was.
static inline void tepui_suggestions_return_focus(GtkWidget *pop) {
    if (!pop || !g_object_get_data(G_OBJECT(pop), "tepui-entered")) return;
    GtkRoot *root = gtk_widget_get_root(pop);
    if (!root || (gtk_root_get_focus(root) && !tepui_popover_has_focus(pop))) return;
    GtkWidget *field = (GtkWidget *)g_object_get_data(G_OBJECT(pop), "tepui-field"), *parent = gtk_widget_get_parent(pop);
    if (!field || !parent || !gtk_widget_get_root(field)) return;
    g_object_set_data(G_OBJECT(parent), "tepui-focus-quiet", GINT_TO_POINTER(1));
    if (GTK_IS_TEXT(field)) gtk_text_grab_focus_without_selecting(GTK_TEXT(field));
    else gtk_widget_grab_focus(field);
    g_object_set_data(G_OBJECT(parent), "tepui-focus-quiet", NULL);
    g_object_set_data(G_OBJECT(pop), "tepui-entered", NULL);
}

/// In the field: Down goes into the suggestions, and Escape puts them away.
static inline gboolean tepui_on_suggesting_key(GtkEventControllerKey *ctrl, guint keyval, guint keycode, GdkModifierType state, gpointer user_data) {
    (void)ctrl; (void)keycode;
    GtkWidget *pop = GTK_WIDGET(user_data), *parent = gtk_widget_get_parent(pop);
    if (!parent || !gtk_widget_get_visible(pop) || tepui_popover_has_focus(pop)) return FALSE;
    if (state & (GDK_SHIFT_MASK | GDK_CONTROL_MASK | GDK_ALT_MASK | GDK_SUPER_MASK)) return FALSE;
    if (keyval == GDK_KEY_Escape) {
        gtk_popover_popdown(GTK_POPOVER(pop));
        return TRUE;
    }
    GtkWidget *field = gtk_root_get_focus(gtk_widget_get_root(pop));
    if ((keyval != GDK_KEY_Down && keyval != GDK_KEY_KP_Down) || !field) return FALSE;
    g_object_set_data_full(G_OBJECT(pop), "tepui-field", g_object_ref(field), g_object_unref);
    g_object_set_data(G_OBJECT(parent), "tepui-focus-quiet", GINT_TO_POINTER(1));
    gboolean moved = gtk_widget_child_focus(pop, GTK_DIR_TAB_FORWARD);
    g_object_set_data(G_OBJECT(parent), "tepui-focus-quiet", NULL);
    g_object_set_data(G_OBJECT(pop), "tepui-entered", GINT_TO_POINTER(moved));
    return moved;
}

/// In the suggestions: Up from the first one goes back to the field.
static inline gboolean tepui_on_suggestion_key(GtkEventControllerKey *ctrl, guint keyval, guint keycode, GdkModifierType state, gpointer user_data) {
    (void)ctrl; (void)keycode;
    GtkWidget *pop = GTK_WIDGET(user_data), *body = gtk_popover_get_child(GTK_POPOVER(pop));
    if (!body || (state & (GDK_SHIFT_MASK | GDK_CONTROL_MASK | GDK_ALT_MASK | GDK_SUPER_MASK))) return FALSE;
    switch (keyval) {
    case GDK_KEY_Escape:
        tepui_suggestions_return_focus(pop);
        gtk_popover_popdown(GTK_POPOVER(pop));
        return TRUE;
    case GDK_KEY_Down: case GDK_KEY_KP_Down:
        gtk_widget_child_focus(body, GTK_DIR_DOWN);
        return TRUE;
    case GDK_KEY_Up: case GDK_KEY_KP_Up:
        if (!gtk_widget_child_focus(body, GTK_DIR_UP)) tepui_suggestions_return_focus(pop);
        return TRUE;
    default:
        return FALSE;
    }
}

/// If the focus went from the suggestions to something else than the field, the field has now lost it for the app too.
static inline gboolean tepui_suggestions_left_idle(gpointer user_data) {
    GtkWidget *pop = GTK_WIDGET(user_data);
    // Back in the field, or still in them: another one has it.
    if (!g_object_get_data(G_OBJECT(pop), "tepui-entered") || tepui_popover_has_focus(pop)) return G_SOURCE_REMOVE;
    g_object_set_data(G_OBJECT(pop), "tepui-entered", NULL);
    for (GtkWidget *w = (GtkWidget *)g_object_get_data(G_OBJECT(pop), "tepui-field"); w; w = gtk_widget_get_parent(w)) {
        GObject *own = (GObject *)g_object_get_data(G_OBJECT(w), "tepui-focus-ctrl");
        tepui_bool_closure *c = own ? (tepui_bool_closure *)g_object_get_data(own, "tepui-closure") : NULL;
        if (!c) continue;
        if (!tepui_widget_has_focus_within(w) && c->fn) c->fn(c->ctx, FALSE);
        break;
    }
    return G_SOURCE_REMOVE;
}

/// Not at once: an update that takes the chosen one away gives the focus back when it closes the suggestions.
static inline void tepui_on_suggestions_left(GtkEventControllerFocus *ctrl, gpointer user_data) {
    (void)ctrl;
    if (tepui_focus_is_quiet(gtk_widget_get_parent(GTK_WIDGET(user_data)))) return;
    g_idle_add_full(G_PRIORITY_DEFAULT_IDLE, tepui_suggestions_left_idle, g_object_ref(user_data), g_object_unref);
}

/// Until the field has its width: a page that comes with its suggestions open has none yet.
static inline gboolean tepui_suggestions_take_width(GtkWidget *pop, GdkFrameClock *clock, gpointer user_data) {
    (void)clock; (void)user_data;
    GtkWidget *parent = gtk_widget_get_parent(pop);
    int width = parent ? gtk_widget_get_width(parent) : 0;
    if (parent && width <= 0) return G_SOURCE_CONTINUE;
    if (width > 0) gtk_widget_set_size_request(pop, width, -1);
    return G_SOURCE_REMOVE;
}

/// For suggestions of the text field in the popover's parent: right under it, as wide, and the field keeps the focus.
static inline void tepui_popover_suggest(GtkWidget *pop) {
    if (!pop) return;
    if (!g_object_get_data(G_OBJECT(pop), "tepui-suggestion-keys") && gtk_widget_get_parent(pop)) {
        // After the field and its input method, which may use these keys itself; before what the popover does with them.
        GtkEventController *outer = gtk_event_controller_key_new(), *inner = gtk_event_controller_key_new(), *focus = gtk_event_controller_focus_new();
        gtk_event_controller_set_propagation_phase(inner, GTK_PHASE_CAPTURE);
        g_signal_connect_object(outer, "key-pressed", G_CALLBACK(tepui_on_suggesting_key), pop, (GConnectFlags)0);
        g_signal_connect(inner, "key-pressed", G_CALLBACK(tepui_on_suggestion_key), pop);
        g_signal_connect(focus, "leave", G_CALLBACK(tepui_on_suggestions_left), pop);
        gtk_widget_add_controller(gtk_widget_get_parent(pop), outer);
        gtk_widget_add_controller(pop, inner);
        gtk_widget_add_controller(pop, focus);
        g_object_set_data(G_OBJECT(pop), "tepui-suggestion-keys", inner);
        g_object_set_data(G_OBJECT(pop), "tepui-suggesting-keys", outer);
    }
    gtk_popover_set_autohide(GTK_POPOVER(pop), FALSE);
    gtk_popover_set_has_arrow(GTK_POPOVER(pop), FALSE);
    gtk_popover_set_position(GTK_POPOVER(pop), GTK_POS_BOTTOM);
    if (tepui_suggestions_take_width(pop, NULL, NULL) == G_SOURCE_CONTINUE) gtk_widget_add_tick_callback(pop, tepui_suggestions_take_width, NULL, NULL);
}

static inline void tepui_popover_stays(GtkWidget *pop) { g_object_set_data(G_OBJECT(pop), "tepui-stays", GINT_TO_POINTER(1)); }

static inline void tepui_popover_set_child(GtkWidget *pop, GtkWidget *child) {
    if (!pop) return;
    if (child && gtk_widget_get_parent(child) != NULL && gtk_widget_get_parent(child) != pop) {
        tepui_detach_from_parent(child);
    }
    gtk_popover_set_child(GTK_POPOVER(pop), child);
}

static inline GtkWidget *tepui_popover_get_child(GtkWidget *pop) {
    return pop ? gtk_popover_get_child(GTK_POPOVER(pop)) : NULL;
}

static inline void tepui_popover_popup(GtkWidget *pop) {
    if (!pop) return;
    g_object_set_data(G_OBJECT(pop), "tepui-popover-open", GINT_TO_POINTER(1));
    GtkWidget *parent = gtk_widget_get_parent(pop);
    if (parent && gtk_widget_get_root(parent) != NULL && gtk_widget_get_realized(parent)) {
        gtk_popover_popup(GTK_POPOVER(pop));
    }
}

static inline void tepui_popover_popdown(GtkWidget *pop) {
    if (!pop) return;
    g_object_set_data(G_OBJECT(pop), "tepui-popover-open", NULL);
    GtkWidget *parent = gtk_widget_get_parent(pop);
    if (parent && gtk_widget_get_root(parent) != NULL && gtk_widget_get_realized(parent)) {
        gtk_popover_popdown(GTK_POPOVER(pop));
    }
}

static inline gboolean tepui_popover_is_open(GtkWidget *pop) {
    if (!pop) return FALSE;
    return (gtk_widget_get_visible(pop) || g_object_get_data(G_OBJECT(pop), "tepui-popover-open") != NULL) ? TRUE : FALSE;
}

static inline void tepui_popover_simulate_close(GtkWidget *pop) {
    if (!pop) return;
    g_object_set_data(G_OBJECT(pop), "tepui-popover-open", NULL);
    GtkWidget *parent = gtk_widget_get_parent(pop);
    if (parent && gtk_widget_get_root(parent) != NULL && gtk_widget_get_realized(parent)) {
        gtk_popover_popdown(GTK_POPOVER(pop));
    } else {
        g_signal_emit_by_name(G_OBJECT(pop), "closed");
    }
}

/// For tests: a key goes down in the field or its suggestions, whichever has the focus.
static inline gboolean tepui_test_suggestion_key(GtkWidget *pop, guint keyval) {
    gboolean handled = FALSE;
    GObject *ctrl = pop ? (GObject *)g_object_get_data(G_OBJECT(pop), tepui_popover_has_focus(pop) ? "tepui-suggestion-keys" : "tepui-suggesting-keys") : NULL;
    if (ctrl) g_signal_emit_by_name(ctrl, "key-pressed", keyval, (guint)0, (GdkModifierType)0, &handled);
    return handled;
}

static inline void tepui_popover_unparent(GtkWidget *pop) {
    if (!pop) return;
    GtkEventController *keys = (GtkEventController *)g_object_get_data(G_OBJECT(pop), "tepui-suggesting-keys");
    if (keys && gtk_widget_get_parent(pop)) gtk_widget_remove_controller(gtk_widget_get_parent(pop), keys);
    g_object_set_data(G_OBJECT(pop), "tepui-suggesting-keys", NULL);
    gtk_popover_set_child(GTK_POPOVER(pop), NULL);
    if (gtk_widget_get_parent(pop) != NULL) {
        gtk_widget_unparent(pop);
    }
    g_object_unref(G_OBJECT(pop));
}

static inline gulong tepui_popover_connect_closed(GtkWidget *pop, tepui_void_fn fn, void *ctx) {
    if (!pop || !fn) return 0;
    tepui_void_closure *c = (tepui_void_closure *)malloc(sizeof(tepui_void_closure));
    if (!c) return 0;
    c->fn = fn;
    c->ctx = ctx;
    return g_signal_connect_data(
        G_OBJECT(pop),
        "closed",
        G_CALLBACK(tepui_on_popover_closed),
        c,
        tepui_free_closure,
        (GConnectFlags)0
    );
}

/// `fn` is called before the menu opens, and can still make it. NULL if there is nothing to make.
static inline void tepui_context_menu_set_opens(GtkWidget *parent, tepui_void_fn fn, void *ctx) {
    if (!parent) return;
    g_object_set_data(G_OBJECT(parent), "tepui-ctx-menu-opens", (gpointer)fn);
    g_object_set_data(G_OBJECT(parent), "tepui-ctx-menu-opens-ctx", fn ? ctx : NULL);
}

static inline void tepui_on_context_menu_pressed(
    GtkGestureClick *gesture,
    int n_press,
    double x,
    double y,
    gpointer user_data
) {
    (void)gesture;
    (void)n_press;
    (void)user_data;
    GtkWidget *parent = gtk_event_controller_get_widget(GTK_EVENT_CONTROLLER(gesture));
    if (!parent) return;
    g_object_ref(parent);
    // What is in it can be made now.
    tepui_void_fn opens = (tepui_void_fn)g_object_get_data(G_OBJECT(parent), "tepui-ctx-menu-opens");
    if (opens) opens(g_object_get_data(G_OBJECT(parent), "tepui-ctx-menu-opens-ctx"));
    GtkWidget *pop = (GtkWidget *)g_object_get_data(G_OBJECT(parent), "tepui-ctx-menu-popover");
    g_object_unref(parent);
    if (!pop || !gtk_popover_get_child(GTK_POPOVER(pop))) return;
    GdkRectangle rect = { (int)x, (int)y, 1, 1 };
    gtk_popover_set_pointing_to(GTK_POPOVER(pop), &rect);
    tepui_popover_popup(pop);
}

static inline void tepui_attach_context_menu_gesture(GtkWidget *parent, GtkWidget *popover) {
    if (!parent) return;
    g_object_set_data(G_OBJECT(parent), "tepui-ctx-menu-popover", popover);
    if (g_object_get_data(G_OBJECT(parent), "tepui-ctx-menu-gesture")) return;
    GtkGesture *gesture = gtk_gesture_click_new();
    gtk_gesture_single_set_button(GTK_GESTURE_SINGLE(gesture), GDK_BUTTON_SECONDARY);
    g_signal_connect(
        G_OBJECT(gesture),
        "pressed",
        G_CALLBACK(tepui_on_context_menu_pressed),
        NULL
    );
    gtk_widget_add_controller(parent, GTK_EVENT_CONTROLLER(gesture));
    g_object_set_data(G_OBJECT(parent), "tepui-ctx-menu-gesture", gesture);
}

static inline void tepui_detach_context_menu_gesture(GtkWidget *parent) {
    if (!parent) return;
    tepui_context_menu_set_opens(parent, NULL, NULL);
    g_object_set_data(G_OBJECT(parent), "tepui-ctx-menu-popover", NULL);
    GtkEventController *existing = (GtkEventController *)g_object_get_data(G_OBJECT(parent), "tepui-ctx-menu-gesture");
    if (existing) {
        gtk_widget_remove_controller(parent, existing);
        g_object_set_data(G_OBJECT(parent), "tepui-ctx-menu-gesture", NULL);
    }
}

static inline void tepui_simulate_context_menu_open(GtkWidget *parent) {
    if (!parent) return;
    GtkGesture *gesture = (GtkGesture *)g_object_get_data(G_OBJECT(parent), "tepui-ctx-menu-gesture");
    if (gesture) {
        g_signal_emit_by_name(G_OBJECT(gesture), "pressed", 1, 10.0, 10.0);
    }
}

// MARK: - Layout Inspection, Label Wrapping, GtkGrid & SplitView Visibility

static inline gboolean tepui_widget_get_vexpand(GtkWidget *w) {
    return (w && gtk_widget_get_vexpand(w)) ? TRUE : FALSE;
}

static inline int tepui_widget_get_height_request(GtkWidget *widget) {
    if (!widget) return -1;
    int width = -1;
    int height = -1;
    gtk_widget_get_size_request(widget, &width, &height);
    return height;
}

static inline int tepui_align_to_code(GtkAlign align) {
    switch (align) {
    case GTK_ALIGN_START: return 1;
    case GTK_ALIGN_CENTER: return 2;
    case GTK_ALIGN_END: return 3;
    default: return 0;
    }
}

static inline int tepui_widget_get_halign_code(GtkWidget *w) {
    return w ? tepui_align_to_code(gtk_widget_get_halign(w)) : 0;
}

static inline int tepui_widget_get_valign_code(GtkWidget *w) {
    return w ? tepui_align_to_code(gtk_widget_get_valign(w)) : 0;
}

static inline void tepui_label_set_line_limit(GtkWidget *w, int limit) {
    if (!w || !GTK_IS_LABEL(w)) return;
    gtk_label_set_natural_wrap_mode(GTK_LABEL(w), GTK_NATURAL_WRAP_NONE);
    if (limit == 1) {
        gtk_label_set_wrap(GTK_LABEL(w), FALSE);
        gtk_label_set_lines(GTK_LABEL(w), 1);
        gtk_label_set_ellipsize(GTK_LABEL(w), PANGO_ELLIPSIZE_END);
    } else if (limit > 1) {
        gtk_label_set_wrap(GTK_LABEL(w), TRUE);
        gtk_label_set_wrap_mode(GTK_LABEL(w), PANGO_WRAP_WORD_CHAR);
        gtk_label_set_lines(GTK_LABEL(w), limit);
        gtk_label_set_ellipsize(GTK_LABEL(w), PANGO_ELLIPSIZE_END);
    } else {
        gtk_label_set_wrap(GTK_LABEL(w), TRUE);
        gtk_label_set_wrap_mode(GTK_LABEL(w), PANGO_WRAP_WORD_CHAR);
        gtk_label_set_lines(GTK_LABEL(w), -1);
        gtk_label_set_ellipsize(GTK_LABEL(w), PANGO_ELLIPSIZE_NONE);
    }
}

// A label no wider than its frame, or whose single line shrinks to fit (.minimumScaleFactor).
// GtkLabel can do neither, so the label measures and draws itself as always, and a layout manager
// around that limits the width it asks for and scales the text in the label's PangoLayout to the
// width it got. The label asks for its full-size width, so it can grow back.
typedef struct {
    double minimum;
    int widest;
    double scale;
    PangoAttrList *original;
    PangoAttrList *scaled;
} tepui_label_scaling;

static inline void tepui_label_scaling_clear(tepui_label_scaling *s) {
    g_clear_pointer(&s->original, pango_attr_list_unref);
    g_clear_pointer(&s->scaled, pango_attr_list_unref);
    s->scale = 1;
}

static inline void tepui_label_scaling_free(gpointer data) {
    tepui_label_scaling_clear((tepui_label_scaling *)data);
    g_free(data);
}

static inline tepui_label_scaling *tepui_label_get_scaling(GtkWidget *w) {
    return w ? (tepui_label_scaling *)g_object_get_data(G_OBJECT(w), "tepui-label-scaling") : NULL;
}

static inline void tepui_label_scaling_measure(
    GtkWidget *w, GtkOrientation orientation, int for_size, int *minimum, int *natural, int *minimum_baseline, int *natural_baseline
) {
    tepui_label_scaling *s = tepui_label_get_scaling(w);
    PangoLayout *layout = gtk_label_get_layout(GTK_LABEL(w));
    gboolean is_scaled = s && s->scaled && pango_layout_get_attributes(layout) == s->scaled;
    if (is_scaled) pango_layout_set_attributes(layout, s->original);
    int widest = s ? s->widest : 0;
    // Its height at the width it will have, not on one endless line.
    if (widest > 0 && orientation == GTK_ORIENTATION_VERTICAL && (for_size < 0 || for_size > widest)) {
        int least = 0, wanted = 0, above = -1, below = -1;
        GTK_WIDGET_GET_CLASS(w)->measure(w, GTK_ORIENTATION_HORIZONTAL, -1, &least, &wanted, &above, &below);
        for_size = least > widest ? least : widest;
    }
    GTK_WIDGET_GET_CLASS(w)->measure(w, orientation, for_size, minimum, natural, minimum_baseline, natural_baseline);
    if (widest > 0 && orientation == GTK_ORIENTATION_HORIZONTAL && *natural > widest) {
        *natural = *minimum > widest ? *minimum : widest;
    }
    if (is_scaled) pango_layout_set_attributes(gtk_label_get_layout(GTK_LABEL(w)), s->scaled);
}

static inline GtkSizeRequestMode tepui_label_scaling_mode(GtkWidget *w) {
    return GTK_WIDGET_GET_CLASS(w)->get_request_mode(w);
}

static inline void tepui_label_scaling_allocate(GtkWidget *w, int width, int height, int baseline) {
    GTK_WIDGET_GET_CLASS(w)->size_allocate(w, width, height, baseline);
    tepui_label_scaling *s = tepui_label_get_scaling(w);
    if (!s || s->minimum >= 1) return;
    PangoLayout *layout = gtk_label_get_layout(GTK_LABEL(w));
    PangoAttrList *current = pango_layout_get_attributes(layout);
    if (!s->scaled || current != s->scaled) {
        // The label made a new layout.
        tepui_label_scaling_clear(s);
        s->original = current ? pango_attr_list_ref(current) : pango_attr_list_new();
    }
    PangoLayout *line = pango_layout_copy(layout);
    pango_layout_set_width(line, -1);
    pango_layout_set_ellipsize(line, PANGO_ELLIPSIZE_NONE);
    pango_layout_set_attributes(line, s->original);
    int full = 0;
    pango_layout_get_pixel_size(line, &full, NULL);
    double scale = full > width && full > 0 ? (double)width / full : 1;
    PangoAttrList *scaled = NULL;
    while (scale < 1) {
        if (scale < s->minimum) scale = s->minimum;
        if (scaled) pango_attr_list_unref(scaled);
        scaled = pango_attr_list_copy(s->original);
        pango_attr_list_insert(scaled, pango_attr_scale_new(scale));
        pango_layout_set_attributes(line, scaled);
        int now = 0;
        pango_layout_get_pixel_size(line, &now, NULL);
        // Glyph widths are rounded, so the first guess can be a little too wide.
        if (now <= width || scale <= s->minimum) break;
        scale -= 0.01;
    }
    g_object_unref(line);
    pango_layout_set_attributes(layout, scaled ? scaled : s->original);
    g_clear_pointer(&s->scaled, pango_attr_list_unref);
    s->scaled = scaled;
    s->scale = scaled ? scale : 1;
}

/// `minimum` 1 does not scale, `widest` 0 does not limit the width.
static inline void tepui_label_set_fit(GtkWidget *w, double minimum, int widest) {
    if (!w || !GTK_IS_LABEL(w)) return;
    tepui_label_scaling *s = tepui_label_get_scaling(w);
    if (minimum <= 0 || minimum > 1) minimum = 1;
    if (s && s->minimum < 1 && minimum == 1 && s->scaled) {
        pango_layout_set_attributes(gtk_label_get_layout(GTK_LABEL(w)), s->original);
        tepui_label_scaling_clear(s);
    }
    if (minimum == 1 && widest <= 0) {
        if (!s) return;
        gtk_widget_set_layout_manager(w, NULL);
        g_object_set_data(G_OBJECT(w), "tepui-label-scaling", NULL);
    } else if (!s) {
        s = g_new0(tepui_label_scaling, 1);
        s->minimum = minimum;
        s->widest = widest;
        s->scale = 1;
        g_object_set_data_full(G_OBJECT(w), "tepui-label-scaling", s, tepui_label_scaling_free);
        gtk_widget_set_layout_manager(w, gtk_custom_layout_new(tepui_label_scaling_mode, tepui_label_scaling_measure, tepui_label_scaling_allocate));
    } else if (s->minimum != minimum || s->widest != widest) {
        s->minimum = minimum;
        s->widest = widest;
        gtk_widget_queue_resize(w);
    }
}

/// How large the text is drawn, and whether some of it is still cut.
static inline double tepui_label_get_scale(GtkWidget *w) {
    tepui_label_scaling *s = tepui_label_get_scaling(w);
    return s ? s->scale : 1;
}

static inline gboolean tepui_label_is_cut(GtkWidget *w) {
    return w && GTK_IS_LABEL(w) && pango_layout_is_ellipsized(gtk_label_get_layout(GTK_LABEL(w)));
}

/// 0 cuts the start, 1 the middle, 2 the end. Labels that are never cut stay so.
static inline void tepui_label_set_truncation(GtkWidget *w, int mode) {
    if (!w || !GTK_IS_LABEL(w) || gtk_label_get_ellipsize(GTK_LABEL(w)) == PANGO_ELLIPSIZE_NONE) return;
    gtk_label_set_ellipsize(GTK_LABEL(w), mode == 0 ? PANGO_ELLIPSIZE_START : mode == 1 ? PANGO_ELLIPSIZE_MIDDLE : PANGO_ELLIPSIZE_END);
}

static inline int tepui_label_get_truncation(GtkWidget *w) {
    if (!w || !GTK_IS_LABEL(w)) return -1;
    PangoEllipsizeMode mode = gtk_label_get_ellipsize(GTK_LABEL(w));
    return mode == PANGO_ELLIPSIZE_START ? 0 : mode == PANGO_ELLIPSIZE_MIDDLE ? 1 : mode == PANGO_ELLIPSIZE_END ? 2 : -1;
}

static inline void tepui_adw_dialog_set_can_close(GtkWidget *dialog, gboolean can_close) {
    if (dialog) adw_dialog_set_can_close(ADW_DIALOG(dialog), can_close);
}

static inline int tepui_adw_dialog_can_close(GtkWidget *dialog) {
    return dialog && adw_dialog_get_can_close(ADW_DIALOG(dialog));
}

static inline void tepui_label_set_text_selectable(GtkWidget *w, gboolean selectable) {
    if (w && GTK_IS_LABEL(w) && gtk_label_get_selectable(GTK_LABEL(w)) != selectable) gtk_label_set_selectable(GTK_LABEL(w), selectable);
}

static inline int tepui_label_is_selectable(GtkWidget *w) {
    return w && GTK_IS_LABEL(w) && gtk_label_get_selectable(GTK_LABEL(w));
}

static inline int tepui_adw_dialog_get_height(GtkWidget *dialog) {
    return dialog ? adw_dialog_get_content_height(ADW_DIALOG(dialog)) : 0;
}

static inline void tepui_label_set_single_line_no_ellipsize(GtkWidget *w) {
    if (!w || !GTK_IS_LABEL(w)) return;
    gtk_label_set_natural_wrap_mode(GTK_LABEL(w), GTK_NATURAL_WRAP_NONE);
    gtk_label_set_wrap(GTK_LABEL(w), FALSE);
    gtk_label_set_lines(GTK_LABEL(w), 1);
    gtk_label_set_ellipsize(GTK_LABEL(w), PANGO_ELLIPSIZE_NONE);
}

static inline GtkWidget *tepui_progress_box_new(const char *title) {
    GtkWidget *box = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 8);
    gtk_widget_set_valign(box, GTK_ALIGN_CENTER);
    GtkWidget *spinner = gtk_spinner_new();
    gtk_widget_set_halign(spinner, GTK_ALIGN_CENTER);
    gtk_widget_set_valign(spinner, GTK_ALIGN_CENTER);
    gtk_widget_set_size_request(spinner, 20, 20);
    gtk_spinner_start(GTK_SPINNER(spinner));
    GtkWidget *label = gtk_label_new(title ? title : "");
    gtk_label_set_xalign(GTK_LABEL(label), 0.0f);
    gtk_widget_add_css_class(label, "dim-label");
    gtk_box_append(GTK_BOX(box), spinner);
    gtk_box_append(GTK_BOX(box), label);
    g_object_set_data(G_OBJECT(box), "tepui-progress-label", label);
    return box;
}

static inline void tepui_progress_box_set_title(GtkWidget *w, const char *title) {
    if (!w) return;
    GtkWidget *label = (GtkWidget *)g_object_get_data(G_OBJECT(w), "tepui-progress-label");
    if (label && GTK_IS_LABEL(label)) {
        const char *txt = title ? title : "";
        gtk_label_set_text(GTK_LABEL(label), txt);
        gtk_widget_set_visible(label, txt[0] != '\0');
    }
}

static inline void tepui_label_set_fixed_size(GtkWidget *w, int horizontal, int vertical) {
    if (!w || !GTK_IS_LABEL(w)) return;
    if (horizontal) {
        gtk_label_set_wrap(GTK_LABEL(w), FALSE);
        gtk_label_set_ellipsize(GTK_LABEL(w), PANGO_ELLIPSIZE_NONE);
        gtk_widget_set_hexpand(w, FALSE);
    }
    if (vertical) {
        gtk_widget_set_vexpand(w, FALSE);
    }
}

static inline gboolean tepui_label_get_wrap(GtkWidget *w) {
    return (w && GTK_IS_LABEL(w)) ? gtk_label_get_wrap(GTK_LABEL(w)) : FALSE;
}

static inline int tepui_label_get_lines(GtkWidget *w) {
    return (w && GTK_IS_LABEL(w)) ? gtk_label_get_lines(GTK_LABEL(w)) : -1;
}

/// Removes the children that are not in `children`. `tepui_grid_attach` places the others.
static inline void tepui_grid_keep(GtkWidget *grid, GtkWidget *const *children, int count) {
    if (!grid || !GTK_IS_GRID(grid)) return;
    GHashTable *kept = tepui_widget_set_new(children, count);
    GtkWidget *child = gtk_widget_get_first_child(grid);
    while (child) {
        GtkWidget *next = gtk_widget_get_next_sibling(child);
        if (!GTK_IS_POPOVER(child) && !g_hash_table_contains(kept, child)) {
            gtk_grid_remove(GTK_GRID(grid), child);
        }
        child = next;
    }
    g_hash_table_unref(kept);
}

static inline void tepui_grid_set_spacing(GtkWidget *grid, int row_spacing, int col_spacing, gboolean col_homogeneous) {
    if (!grid || !GTK_IS_GRID(grid)) return;
    gtk_grid_set_row_spacing(GTK_GRID(grid), (guint)(row_spacing > 0 ? row_spacing : 0));
    gtk_grid_set_column_spacing(GTK_GRID(grid), (guint)(col_spacing > 0 ? col_spacing : 0));
    gtk_grid_set_column_homogeneous(GTK_GRID(grid), col_homogeneous);
}

static inline void tepui_grid_attach(GtkWidget *grid, GtkWidget *child, int col, int row, int width, int height) {
    if (!grid || !child || !GTK_IS_GRID(grid)) return;
    if (gtk_widget_get_parent(child) == grid) {
        GtkLayoutChild *place = gtk_layout_manager_get_layout_child(gtk_widget_get_layout_manager(grid), child);
        gtk_grid_layout_child_set_column(GTK_GRID_LAYOUT_CHILD(place), col);
        gtk_grid_layout_child_set_row(GTK_GRID_LAYOUT_CHILD(place), row);
        gtk_grid_layout_child_set_column_span(GTK_GRID_LAYOUT_CHILD(place), width > 0 ? width : 1);
        gtk_grid_layout_child_set_row_span(GTK_GRID_LAYOUT_CHILD(place), height > 0 ? height : 1);
        return;
    }
    tepui_detach_from_parent(child);
    gtk_grid_attach(GTK_GRID(grid), child, col, row, width > 0 ? width : 1, height > 0 ? height : 1);
}

static inline int tepui_grid_child_count(GtkWidget *grid) {
    if (!grid || !GTK_IS_GRID(grid)) return 0;
    int count = 0;
    GtkWidget *child = gtk_widget_get_first_child(grid);
    while (child) {
        if (!GTK_IS_POPOVER(child)) count++;
        child = gtk_widget_get_next_sibling(child);
    }
    return count;
}

static inline gboolean tepui_grid_query_child_pos(
    GtkWidget *grid,
    GtkWidget *child,
    int *col,
    int *row,
    int *width,
    int *height
) {
    if (!grid || !child || !GTK_IS_GRID(grid) || gtk_widget_get_parent(child) != grid) return FALSE;
    gtk_grid_query_child(GTK_GRID(grid), child, col, row, width, height);
    return TRUE;
}

static inline void tepui_split_view_set_collapsed(GtkWidget *splitView, gboolean collapsed, gboolean show_content) {
    if (!splitView) return;
    adw_navigation_split_view_set_collapsed(ADW_NAVIGATION_SPLIT_VIEW(splitView), collapsed);
    adw_navigation_split_view_set_show_content(ADW_NAVIGATION_SPLIT_VIEW(splitView), show_content);
}

static inline gboolean tepui_split_view_get_collapsed(GtkWidget *splitView) {
    if (!splitView) return FALSE;
    return adw_navigation_split_view_get_collapsed(ADW_NAVIGATION_SPLIT_VIEW(splitView));
}

static inline void tepui_split_view_set_sidebar_width(GtkWidget *splitView, double width) {
    if (!splitView || width <= 0.0) return;
    double minW = width * 0.85;
    if (minW < 180.0) minW = 180.0;
    if (minW > width) minW = width;
    double maxW = width < 320.0 ? 320.0 : width;
    adw_navigation_split_view_set_min_sidebar_width(ADW_NAVIGATION_SPLIT_VIEW(splitView), minW);
    adw_navigation_split_view_set_max_sidebar_width(ADW_NAVIGATION_SPLIT_VIEW(splitView), maxW);
}

// MARK: - Accessibility (GtkAccessible + Testable Shadow Properties)

static inline void tepui_accessible_set_label(GtkWidget *w, const char *label) {
    if (!w) return;
    const char *val = label ? label : "";
    gtk_accessible_update_property(GTK_ACCESSIBLE(w), GTK_ACCESSIBLE_PROPERTY_LABEL, val, -1);
    g_object_set_data_full(G_OBJECT(w), "tepui-a11y-label", g_strdup(val), g_free);
}

static inline const char *tepui_accessible_get_label(GtkWidget *w) {
    if (!w) return "";
    const char *s = (const char *)g_object_get_data(G_OBJECT(w), "tepui-a11y-label");
    return s ? s : "";
}

static inline void tepui_accessible_set_description(GtkWidget *w, const char *desc) {
    if (!w) return;
    const char *val = desc ? desc : "";
    gtk_accessible_update_property(GTK_ACCESSIBLE(w), GTK_ACCESSIBLE_PROPERTY_DESCRIPTION, val, -1);
    g_object_set_data_full(G_OBJECT(w), "tepui-a11y-desc", g_strdup(val), g_free);
}

static inline const char *tepui_accessible_get_description(GtkWidget *w) {
    if (!w) return "";
    const char *s = (const char *)g_object_get_data(G_OBJECT(w), "tepui-a11y-desc");
    return s ? s : "";
}

static inline void tepui_accessible_set_value_text(GtkWidget *w, const char *val) {
    if (!w) return;
    const char *s = val ? val : "";
    gtk_accessible_update_property(GTK_ACCESSIBLE(w), GTK_ACCESSIBLE_PROPERTY_VALUE_TEXT, s, -1);
    g_object_set_data_full(G_OBJECT(w), "tepui-a11y-value", g_strdup(s), g_free);
}

static inline const char *tepui_accessible_get_value_text(GtkWidget *w) {
    if (!w) return "";
    const char *s = (const char *)g_object_get_data(G_OBJECT(w), "tepui-a11y-value");
    return s ? s : "";
}

typedef void (*tepui_accessible_action_fn)(void *ctx, int index);

static inline void tepui_on_accessible_action(GSimpleAction *action, GVariant *parameter, gpointer ctx) {
    (void)parameter;
    tepui_accessible_action_fn fn = (tepui_accessible_action_fn)g_object_get_data(G_OBJECT(action), "tepui-fn");
    if (fn) fn(ctx, GPOINTER_TO_INT(g_object_get_data(G_OBJECT(action), "tepui-index")));
}

/// What screen readers list as the widget's actions: GTK tells them of all in its action groups.
static inline void tepui_accessible_set_actions(
    GtkWidget *w, const char *const *names, int count, tepui_accessible_action_fn fn, void *ctx
) {
    if (!w) return;
    GSimpleActionGroup *group = count > 0 ? g_simple_action_group_new() : NULL;
    for (int i = 0; i < count; i++) {
        GSimpleAction *action = g_simple_action_new(names[i], NULL);
        g_object_set_data(G_OBJECT(action), "tepui-fn", (gpointer)fn);
        g_object_set_data(G_OBJECT(action), "tepui-index", GINT_TO_POINTER(i));
        g_signal_connect(action, "activate", G_CALLBACK(tepui_on_accessible_action), ctx);
        g_action_map_add_action(G_ACTION_MAP(group), G_ACTION(action));
        g_object_unref(action);
    }
    gtk_widget_insert_action_group(w, "accessibility", group ? G_ACTION_GROUP(group) : NULL);
    if (group) g_object_unref(group);
}

static inline int tepui_accessible_perform_action(GtkWidget *w, const char *name) {
    char *full = g_strconcat("accessibility.", name, NULL);
    gboolean ran = w && gtk_widget_activate_action(w, full, NULL);
    g_free(full);
    return ran ? 1 : 0;
}

static inline void tepui_accessible_set_selected(GtkWidget *w, gboolean selected) {
    if (w) gtk_accessible_update_state(GTK_ACCESSIBLE(w), GTK_ACCESSIBLE_STATE_SELECTED, selected ? 1 : 0, -1);
}

/// A widget's role is fixed once it is in a window.
static inline void tepui_accessible_set_role(GtkWidget *w, gboolean header, gboolean button, gboolean image) {
    if (!w || gtk_widget_get_root(w)) return;
    GtkAccessibleRole role = header ? GTK_ACCESSIBLE_ROLE_HEADING : button ? GTK_ACCESSIBLE_ROLE_BUTTON : GTK_ACCESSIBLE_ROLE_IMG;
    if (header || button || image) g_object_set(w, "accessible-role", role, NULL);
}

static inline void tepui_accessible_set_level(GtkWidget *w, int level) {
    if (!w) return;
    if (level > 0) gtk_accessible_update_property(GTK_ACCESSIBLE(w), GTK_ACCESSIBLE_PROPERTY_LEVEL, level, -1);
    else gtk_accessible_reset_property(GTK_ACCESSIBLE(w), GTK_ACCESSIBLE_PROPERTY_LEVEL);
}

/// 0 is the app's direction.
static inline void tepui_widget_set_direction(GtkWidget *w, int direction) {
    if (w) gtk_widget_set_direction(w, direction == 0 ? GTK_TEXT_DIR_NONE : direction == 1 ? GTK_TEXT_DIR_LTR : GTK_TEXT_DIR_RTL);
}

static inline int tepui_accessible_is_heading(GtkWidget *w) {
    return w && gtk_accessible_get_accessible_role(GTK_ACCESSIBLE(w)) == GTK_ACCESSIBLE_ROLE_HEADING;
}

/// Hides the line below the list row that `child` is in.
static inline void tepui_list_row_set_separator_hidden(GtkWidget *child, gboolean hidden) {
    GtkWidget *row = child ? gtk_widget_get_parent(child) : NULL;
    if (!row || !GTK_IS_LIST_BOX_ROW(row)) return;
    if (hidden) gtk_widget_add_css_class(row, "tepui-no-separator");
    else gtk_widget_remove_css_class(row, "tepui-no-separator");
}

static inline int tepui_list_row_is_separator_hidden(GtkWidget *child) {
    GtkWidget *row = child ? gtk_widget_get_parent(child) : NULL;
    return row && gtk_widget_has_css_class(row, "tepui-no-separator");
}

static inline void tepui_accessible_set_hidden(GtkWidget *w, gboolean hidden) {
    if (!w) return;
    gtk_accessible_update_state(GTK_ACCESSIBLE(w), GTK_ACCESSIBLE_STATE_HIDDEN, hidden ? 1 : 0, -1);
    g_object_set_data(G_OBJECT(w), "tepui-a11y-hidden", GINT_TO_POINTER(hidden ? 1 : 0));
}

static inline gboolean tepui_accessible_get_hidden(GtkWidget *w) {
    if (!w) return FALSE;
    return g_object_get_data(G_OBJECT(w), "tepui-a11y-hidden") != NULL ? TRUE : FALSE;
}

static inline void tepui_widget_set_name_str(GtkWidget *w, const char *name) {
    if (!w) return;
    gtk_widget_set_name(w, name ? name : "");
}

static inline const char *tepui_widget_get_name_str(GtkWidget *w) {
    if (!w) return "";
    const char *n = gtk_widget_get_name(w);
    return n ? n : "";
}

// MARK: - GtkPicture (Images with ContentFit), TextEditor, Stepper, Disclosure, DatePicker, Picker Styles & ListBox

static inline gboolean tepui_picture_set_from_bytes(GtkWidget *pic, const unsigned char *data, gsize length) {
    if (!pic || !GTK_IS_PICTURE(pic) || !data || length == 0) return FALSE;
    GBytes *bytes = g_bytes_new(data, length);
    GError *err = NULL;
    GdkTexture *tex = gdk_texture_new_from_bytes(bytes, &err);
    g_bytes_unref(bytes);
    if (err) {
        g_error_free(err);
        return FALSE;
    }
    if (!tex) return FALSE;
    gtk_picture_set_paintable(GTK_PICTURE(pic), GDK_PAINTABLE(tex));
    g_object_unref(tex);
    return TRUE;
}

/// The highest scale of any monitor: an image is loaded once, and may be shown on each.
static inline int tepui_display_scale(void) {
    GdkDisplay *display = gdk_display_get_default();
    GListModel *monitors = display ? gdk_display_get_monitors(display) : NULL;
    int scale = 1;
    for (guint i = 0; monitors && i < g_list_model_get_n_items(monitors); i++) {
        GdkMonitor *monitor = (GdkMonitor *)g_list_model_get_item(monitors, i);
        scale = MAX(scale, gdk_monitor_get_scale_factor(monitor));
        g_object_unref(monitor);
    }
    return scale;
}

/// Shows pixels made for a display of this scale, at the size they have on one of scale 1.
static inline gboolean tepui_picture_set_pixbuf(GtkWidget *pic, GdkPixbuf *pixbuf, int scale) {
    G_GNUC_BEGIN_IGNORE_DEPRECATIONS
    GdkTexture *tex = gdk_texture_new_for_pixbuf(pixbuf);
    G_GNUC_END_IGNORE_DEPRECATIONS
    if (!tex) return FALSE;
    GdkPaintable *shown = NULL;
    if (scale > 1) {
        graphene_size_t size = GRAPHENE_SIZE_INIT(
            (float)gdk_texture_get_width(tex) / scale, (float)gdk_texture_get_height(tex) / scale
        );
        GtkSnapshot *snapshot = gtk_snapshot_new();
        gtk_snapshot_append_texture(snapshot, tex, &GRAPHENE_RECT_INIT(0, 0, size.width, size.height));
        shown = gtk_snapshot_free_to_paintable(snapshot, &size);
    }
    gtk_picture_set_paintable(GTK_PICTURE(pic), shown ? shown : GDK_PAINTABLE(tex));
    if (shown) g_object_unref(shown);
    g_object_unref(tex);
    return TRUE;
}

static inline gboolean tepui_picture_set_from_bytes_scaled(
    GtkWidget *pic,
    const unsigned char *data,
    gsize length,
    int max_width,
    int max_height
) {
    if (!pic || !GTK_IS_PICTURE(pic) || !data || length == 0) return FALSE;
    if (max_width <= 0 && max_height <= 0) {
        return tepui_picture_set_from_bytes(pic, data, length);
    }
    GInputStream *stream = g_memory_input_stream_new_from_data(data, (gssize)length, NULL);
    if (!stream) {
        return tepui_picture_set_from_bytes(pic, data, length);
    }
    GError *err = NULL;
    int scale = tepui_display_scale();
    GdkPixbuf *pixbuf = gdk_pixbuf_new_from_stream_at_scale(
        stream,
        max_width > 0 ? max_width * scale : -1,
        max_height > 0 ? max_height * scale : -1,
        TRUE,
        NULL,
        &err
    );
    g_object_unref(stream);
    if (err) {
        g_error_free(err);
        return tepui_picture_set_from_bytes(pic, data, length);
    }
    if (!pixbuf) return FALSE;
    gboolean is_set = tepui_picture_set_pixbuf(pic, pixbuf, scale);
    g_object_unref(pixbuf);
    return is_set;
}

static inline gboolean tepui_picture_set_from_file(GtkWidget *pic, const char *path) {
    if (!pic || !GTK_IS_PICTURE(pic) || !path || path[0] == '\0') return FALSE;
    GError *err = NULL;
    GdkTexture *tex = gdk_texture_new_from_filename(path, &err);
    if (err) {
        g_error_free(err);
        return FALSE;
    }
    if (!tex) return FALSE;
    gtk_picture_set_paintable(GTK_PICTURE(pic), GDK_PAINTABLE(tex));
    g_object_unref(tex);
    return TRUE;
}

static inline gboolean tepui_picture_set_from_file_scaled(
    GtkWidget *pic,
    const char *path,
    int max_width,
    int max_height
) {
    if (!pic || !GTK_IS_PICTURE(pic) || !path || path[0] == '\0') return FALSE;
    if (max_width <= 0 && max_height <= 0) {
        return tepui_picture_set_from_file(pic, path);
    }
    GError *err = NULL;
    int scale = tepui_display_scale();
    GdkPixbuf *pixbuf = gdk_pixbuf_new_from_file_at_scale(
        path,
        max_width > 0 ? max_width * scale : -1,
        max_height > 0 ? max_height * scale : -1,
        TRUE,
        &err
    );
    if (err) {
        g_error_free(err);
        return tepui_picture_set_from_file(pic, path);
    }
    if (!pixbuf) return FALSE;
    gboolean is_set = tepui_picture_set_pixbuf(pic, pixbuf, scale);
    g_object_unref(pixbuf);
    return is_set;
}

/// An image's own size is the least it takes up to this size. Of a larger one the middle is shown where
/// it doesn't fit, so that a photo doesn't keep the window from shrinking.
#define TEPUI_IMAGE_KEEPS_SIZE_UP_TO 256

/// GtkPicture asks for more height the wider the space it is offered, whatever its frame.
static inline void tepui_picture_measure(
    GtkWidget *pic, GtkOrientation orientation, int for_size, int *minimum, int *natural, int *min_baseline, int *nat_baseline
) {
    (void)min_baseline; (void)nat_baseline;
    *minimum = *natural = 0;
    GdkPaintable *image = gtk_picture_get_paintable(GTK_PICTURE(pic));
    double width = image ? gdk_paintable_get_intrinsic_width(image) : 0;
    double height = image ? gdk_paintable_get_intrinsic_height(image) : 0;
    if (width <= 0 || height <= 0) return;
    gboolean horizontal = orientation == GTK_ORIENTATION_HORIZONTAL;
    double own = horizontal ? width : height, other = horizontal ? height : width;
    int frame_width = -1, frame_height = -1;
    gtk_widget_get_size_request(pic, &frame_width, &frame_height);
    if ((horizontal ? frame_width : frame_height) >= 0) return; // The frame decides.
    int across = horizontal ? frame_height : frame_width;
    if (across < 0) across = for_size;
    double size = own;
    switch (gtk_picture_get_content_fit(GTK_PICTURE(pic))) {
        case GTK_CONTENT_FIT_FILL: break;
        case GTK_CONTENT_FIT_SCALE_DOWN:
            if (MAX(width, height) <= TEPUI_IMAGE_KEEPS_SIZE_UP_TO) *minimum = (int)ceil(size);
            break;
        default:
            if (across >= 0) size = own * across / other;
            break;
    }
    *natural = (int)ceil(size);
}

static inline GtkSizeRequestMode tepui_picture_request_mode(GtkWidget *pic) {
    (void)pic;
    return GTK_SIZE_REQUEST_HEIGHT_FOR_WIDTH;
}

static inline void tepui_picture_allocate(GtkWidget *pic, int width, int height, int baseline) {
    (void)pic; (void)width; (void)height; (void)baseline;
}

static inline GtkWidget *tepui_picture_new(void) {
    GtkWidget *pic = gtk_picture_new();
    gtk_widget_set_layout_manager(pic, gtk_custom_layout_new(tepui_picture_request_mode, tepui_picture_measure, tepui_picture_allocate));
    return pic;
}

/// 0 contain, 1 cover, 2 fill, 3 the image's own size, see `tepui_picture_keep_size`.
static inline void tepui_picture_set_content_fit(GtkWidget *pic, int fit_code) {
    if (!pic || !GTK_IS_PICTURE(pic)) return;
    GtkContentFit fit = GTK_CONTENT_FIT_CONTAIN;
    if (fit_code == 1) {
        fit = GTK_CONTENT_FIT_COVER;
    } else if (fit_code == 2) {
        fit = GTK_CONTENT_FIT_FILL;
    } else if (fit_code == 3) {
        fit = GTK_CONTENT_FIT_SCALE_DOWN;
    }
    gtk_picture_set_content_fit(GTK_PICTURE(pic), fit);
    gtk_widget_queue_resize(pic);
}

// MARK: Images with caps and tiles

/// Draws an image whose edges keep their size, and whose middle stretches or repeats. Caps are in points; the
/// part of the image is in parts of its size.
typedef struct {
    GObject parent;
    GdkTexture *texture;
    double pixels_per_point, scale;
    double caps[4]; // top, leading, bottom, trailing
    double part[4]; // x, y, width, height
    gboolean is_tiled, is_smooth;
    GtkWidget *colored_by; // only the shape counts, in this widget's color
} TepuiResizedImage;

/// Pixels `from` until `to` of the image fill `start` until `end`, each copy as long as `tile`.
typedef struct { double from, to, start, end, tile, shift; } TepuiImagePart;

static inline void tepui_resized_image_parts(
    const TepuiResizedImage *image, double pixels, double origin, double part, double before, double after, double length, TepuiImagePart parts[3]
) {
    double zoom = image->scale / image->pixels_per_point, from = origin * pixels, to = (origin + part) * pixels;
    double first = MIN(before * image->pixels_per_point, to - from), last = MIN(after * image->pixels_per_point, to - from - first);
    double room = (first + last) * zoom > length ? length / ((first + last) * zoom) : 1;
    double start = first * zoom * room, end = length - last * zoom * room, middle = (to - last - from - first) * zoom;
    double tile = image->is_tiled ? middle : end - start;
    parts[0] = (TepuiImagePart) { from, from + first, 0, start, start, 0 };
    parts[1] = (TepuiImagePart) { from + first, to - last, start, end, tile, image->is_tiled && first == 0 && tile > 0 ? fmod(from * zoom, tile) : 0 };
    parts[2] = (TepuiImagePart) { to - last, to, end, length, length - end, 0 };
}

static inline void tepui_resized_image_snapshot(GdkPaintable *paintable, GdkSnapshot *gdk_snapshot, double width, double height) {
    TepuiResizedImage *image = (TepuiResizedImage *)paintable;
    GtkSnapshot *snapshot = GTK_SNAPSHOT(gdk_snapshot);
    double across = gdk_texture_get_width(image->texture), down = gdk_texture_get_height(image->texture);
    if (image->colored_by) gtk_snapshot_push_mask(snapshot, GSK_MASK_MODE_ALPHA);
    TepuiImagePart columns[3], rows[3];
    tepui_resized_image_parts(image, across, image->part[0], image->part[2], image->caps[1], image->caps[3], width, columns);
    tepui_resized_image_parts(image, down, image->part[1], image->part[3], image->caps[0], image->caps[2], height, rows);
    for (int y = 0; y < 3; y++) for (int x = 0; x < 3; x++) {
        TepuiImagePart c = columns[x], r = rows[y];
        if (c.to <= c.from || r.to <= r.from || c.end <= c.start || r.end <= r.start || c.tile <= 0 || r.tile <= 0) continue;
        graphene_rect_t place = GRAPHENE_RECT_INIT((float)c.start, (float)r.start, (float)(c.end - c.start), (float)(r.end - r.start));
        graphene_rect_t tile = GRAPHENE_RECT_INIT((float)(c.start + c.shift), (float)(r.start + r.shift), (float)c.tile, (float)r.tile);
        double sx = c.tile / (c.to - c.from), sy = r.tile / (r.to - r.from);
        // All of the image, so that its part is on the tile.
        graphene_rect_t all = GRAPHENE_RECT_INIT(
            (float)(tile.origin.x - c.from * sx), (float)(tile.origin.y - r.from * sy), (float)(across * sx), (float)(down * sy)
        );
        if (image->is_tiled) gtk_snapshot_push_repeat(snapshot, &place, &tile);
        gtk_snapshot_push_clip(snapshot, &tile);
        gtk_snapshot_append_scaled_texture(snapshot, image->texture, image->is_smooth ? GSK_SCALING_FILTER_LINEAR : GSK_SCALING_FILTER_NEAREST, &all);
        gtk_snapshot_pop(snapshot);
        if (image->is_tiled) gtk_snapshot_pop(snapshot);
    }
    if (image->colored_by) {
        gtk_snapshot_pop(snapshot);
        GdkRGBA color;
        gtk_widget_get_color(image->colored_by, &color);
        gtk_snapshot_append_color(snapshot, &color, &GRAPHENE_RECT_INIT(0, 0, (float)width, (float)height));
        gtk_snapshot_pop(snapshot);
    }
}

static inline int tepui_resized_image_width(GdkPaintable *paintable) {
    TepuiResizedImage *image = (TepuiResizedImage *)paintable;
    return MAX(1, (int)round(gdk_texture_get_width(image->texture) / image->pixels_per_point));
}

static inline int tepui_resized_image_height(GdkPaintable *paintable) {
    TepuiResizedImage *image = (TepuiResizedImage *)paintable;
    return MAX(1, (int)round(gdk_texture_get_height(image->texture) / image->pixels_per_point));
}

static inline void tepui_resized_image_interface_init(gpointer interface, gpointer data) {
    (void)data;
    GdkPaintableInterface *paintable = (GdkPaintableInterface *)interface;
    paintable->snapshot = tepui_resized_image_snapshot;
    paintable->get_intrinsic_width = tepui_resized_image_width;
    paintable->get_intrinsic_height = tepui_resized_image_height;
}

static inline void tepui_resized_image_finalize(GObject *object) {
    g_clear_object(&((TepuiResizedImage *)object)->texture);
    g_clear_weak_pointer(&((TepuiResizedImage *)object)->colored_by);
    ((GObjectClass *)g_type_class_peek(G_TYPE_OBJECT))->finalize(object);
}

static inline void tepui_resized_image_class_init(gpointer klass, gpointer data) {
    (void)data;
    G_OBJECT_CLASS(klass)->finalize = tepui_resized_image_finalize;
}

/// The image is a file, or `data` if there is any. Its caps are top, leading, bottom, trailing in points, `part` is
/// x, y, width, height. Without `point_width` a pixel is a point.
static inline gboolean tepui_picture_set_resized(
    GtkWidget *pic, const char *path, const unsigned char *data, gsize length, double point_width,
    const double *caps, const double *part, double scale, gboolean is_tiled, gboolean is_smooth, gboolean is_template
) {
    if (!pic || !GTK_IS_PICTURE(pic)) return FALSE;
    GdkTexture *texture = NULL;
    if (data && length > 0) {
        GBytes *bytes = g_bytes_new(data, length);
        texture = gdk_texture_new_from_bytes(bytes, NULL);
        g_bytes_unref(bytes);
    } else if (path && path[0]) {
        texture = gdk_texture_new_from_filename(path, NULL);
    }
    if (!texture) return FALSE;
    GType type = g_type_from_name("TepuiResizedImage");
    if (!type) {
        type = g_type_register_static_simple(
            G_TYPE_OBJECT, "TepuiResizedImage", sizeof(GObjectClass), tepui_resized_image_class_init, sizeof(TepuiResizedImage), NULL, (GTypeFlags)0
        );
        const GInterfaceInfo info = { tepui_resized_image_interface_init, NULL, NULL };
        g_type_add_interface_static(type, GDK_TYPE_PAINTABLE, &info);
    }
    TepuiResizedImage *image = (TepuiResizedImage *)g_object_new(type, NULL);
    image->texture = texture;
    image->pixels_per_point = point_width > 0 ? gdk_texture_get_width(texture) / point_width : 1;
    image->scale = scale > 0 ? scale : 1;
    memcpy(image->caps, caps, sizeof(image->caps));
    memcpy(image->part, part, sizeof(image->part));
    image->is_tiled = is_tiled;
    image->is_smooth = is_smooth;
    if (is_template) g_set_weak_pointer(&image->colored_by, pic);
    gtk_picture_set_paintable(GTK_PICTURE(pic), GDK_PAINTABLE(image));
    g_object_unref(image);
    return TRUE;
}

/// Draws an image in its own size around the middle of the place it is given, which can be smaller.
typedef struct { GObject parent; GdkPaintable *image; } TepuiWholeImage;

static inline void tepui_whole_image_snapshot(GdkPaintable *paintable, GdkSnapshot *snapshot, double width, double height) {
    GdkPaintable *image = ((TepuiWholeImage *)paintable)->image;
    double own_width = gdk_paintable_get_intrinsic_width(image), own_height = gdk_paintable_get_intrinsic_height(image);
    gtk_snapshot_save(GTK_SNAPSHOT(snapshot));
    gtk_snapshot_translate(GTK_SNAPSHOT(snapshot), &GRAPHENE_POINT_INIT((float)round((width - own_width) / 2), (float)round((height - own_height) / 2)));
    gdk_paintable_snapshot(image, snapshot, own_width, own_height);
    gtk_snapshot_restore(GTK_SNAPSHOT(snapshot));
}

static inline int tepui_whole_image_width(GdkPaintable *paintable) {
    return gdk_paintable_get_intrinsic_width(((TepuiWholeImage *)paintable)->image);
}

static inline int tepui_whole_image_height(GdkPaintable *paintable) {
    return gdk_paintable_get_intrinsic_height(((TepuiWholeImage *)paintable)->image);
}

static inline void tepui_whole_image_interface_init(gpointer interface, gpointer data) {
    (void)data;
    GdkPaintableInterface *paintable = (GdkPaintableInterface *)interface;
    paintable->snapshot = tepui_whole_image_snapshot;
    paintable->get_intrinsic_width = tepui_whole_image_width;
    paintable->get_intrinsic_height = tepui_whole_image_height;
}

static inline void tepui_whole_image_finalize(GObject *object) {
    g_clear_object(&((TepuiWholeImage *)object)->image);
    ((GObjectClass *)g_type_class_peek(G_TYPE_OBJECT))->finalize(object);
}

static inline void tepui_whole_image_class_init(gpointer klass, gpointer data) {
    (void)data;
    G_OBJECT_CLASS(klass)->finalize = tepui_whole_image_finalize;
}

/// GtkPicture makes an image smaller where it doesn't fit. After this it keeps its size, if it is to have its own.
static inline void tepui_picture_keep_size(GtkWidget *pic) {
    if (!pic || !GTK_IS_PICTURE(pic) || gtk_picture_get_content_fit(GTK_PICTURE(pic)) != GTK_CONTENT_FIT_SCALE_DOWN) return;
    GdkPaintable *shown = gtk_picture_get_paintable(GTK_PICTURE(pic));
    GType type = g_type_from_name("TepuiWholeImage");
    if (!shown || (type && G_TYPE_CHECK_INSTANCE_TYPE(shown, type))) return;
    if (!type) {
        type = g_type_register_static_simple(
            G_TYPE_OBJECT, "TepuiWholeImage", sizeof(GObjectClass), tepui_whole_image_class_init, sizeof(TepuiWholeImage), NULL, (GTypeFlags)0
        );
        const GInterfaceInfo info = { tepui_whole_image_interface_init, NULL, NULL };
        g_type_add_interface_static(type, GDK_TYPE_PAINTABLE, &info);
    }
    TepuiWholeImage *whole = (TepuiWholeImage *)g_object_new(type, NULL);
    whole->image = (GdkPaintable *)g_object_ref(shown);
    gtk_picture_set_paintable(GTK_PICTURE(pic), GDK_PAINTABLE(whole));
    g_object_unref(whole);
}

static inline int tepui_picture_get_content_fit(GtkWidget *pic) {
    if (!pic || !GTK_IS_PICTURE(pic)) return -1;
    GtkContentFit fit = gtk_picture_get_content_fit(GTK_PICTURE(pic));
    if (fit == GTK_CONTENT_FIT_COVER) return 1;
    if (fit == GTK_CONTENT_FIT_FILL) return 2;
    if (fit == GTK_CONTENT_FIT_SCALE_DOWN) return 3;
    return 0;
}

static inline gboolean tepui_picture_has_paintable(GtkWidget *pic) {
    if (!pic) return FALSE;
    if (GTK_IS_PICTURE(pic)) {
        return gtk_picture_get_paintable(GTK_PICTURE(pic)) != NULL ? TRUE : FALSE;
    }
    if (GTK_IS_IMAGE(pic)) {
        return gtk_image_get_paintable(GTK_IMAGE(pic)) != NULL ? TRUE : FALSE;
    }
    return FALSE;
}

static inline void tepui_text_view_set_text(GtkWidget *tv, const char *text) {
    if (!tv || !GTK_IS_TEXT_VIEW(tv)) return;
    GtkTextBuffer *buf = gtk_text_view_get_buffer(GTK_TEXT_VIEW(tv));
    if (!buf) return;
    gtk_text_buffer_set_text(buf, text ? text : "", -1);
}

static inline void tepui_collect_tag(GtkTextTag *tag, gpointer list) { *(GSList **)list = g_slist_prepend(*(GSList **)list, tag); }

/// Takes away the styles that `tepui_text_view_add_style` gave.
static inline void tepui_text_view_clear_styles(GtkWidget *tv) {
    if (!tv || !GTK_IS_TEXT_VIEW(tv)) return;
    GtkTextTagTable *table = gtk_text_buffer_get_tag_table(gtk_text_view_get_buffer(GTK_TEXT_VIEW(tv)));
    GSList *tags = NULL;
    gtk_text_tag_table_foreach(table, tepui_collect_tag, &tags);
    for (GSList *each = tags; each; each = each->next)
        if (g_object_get_data(G_OBJECT(each->data), "tepui-style")) gtk_text_tag_table_remove(table, GTK_TEXT_TAG(each->data));
    g_slist_free(tags);
}

/// Styles the characters from `start` to `end`. What is 0, below 0 or NULL stays as it is.
static inline void tepui_text_view_add_style(
    GtkWidget *tv, int start, int end, double scale, double points, int weight, int is_italic, int is_monospaced, int is_underlined,
    int is_struck_through, const char *color, double color_alpha, const char *background, double background_alpha, double spacing, double rise
) {
    if (!tv || !GTK_IS_TEXT_VIEW(tv)) return;
    GtkTextBuffer *buf = gtk_text_view_get_buffer(GTK_TEXT_VIEW(tv));
    GtkTextTag *tag = gtk_text_buffer_create_tag(buf, NULL, NULL);
    g_object_set_data(G_OBJECT(tag), "tepui-style", tag);
    if (points > 0) g_object_set(tag, "size-points", points, NULL);
    else if (scale > 0 && scale != 1) g_object_set(tag, "scale", scale, NULL);
    if (weight > 0) g_object_set(tag, "weight", weight, NULL);
    if (is_italic >= 0) g_object_set(tag, "style", is_italic ? PANGO_STYLE_ITALIC : PANGO_STYLE_NORMAL, NULL);
    if (is_monospaced > 0) g_object_set(tag, "family", "monospace", NULL);
    if (is_underlined > 0) g_object_set(tag, "underline", PANGO_UNDERLINE_SINGLE, NULL);
    if (is_struck_through > 0) g_object_set(tag, "strikethrough", TRUE, NULL);
    if (spacing != 0) g_object_set(tag, "letter-spacing", (int)(spacing * PANGO_SCALE), NULL);
    if (rise != 0) g_object_set(tag, "rise", (int)(rise * PANGO_SCALE), NULL);
    GdkRGBA rgba;
    if (color && gdk_rgba_parse(&rgba, color)) { rgba.alpha = (float)color_alpha; g_object_set(tag, "foreground-rgba", &rgba, NULL); }
    if (background && gdk_rgba_parse(&rgba, background)) { rgba.alpha = (float)background_alpha; g_object_set(tag, "background-rgba", &rgba, NULL); }
    GtkTextIter from, to;
    gtk_text_buffer_get_iter_at_offset(buf, &from, start);
    gtk_text_buffer_get_iter_at_offset(buf, &to, end);
    gtk_text_buffer_apply_tag(buf, tag, &from, &to);
}

static inline void tepui_text_view_type(GtkWidget *tv, const char *text) {
    if (tv && GTK_IS_TEXT_VIEW(tv)) gtk_text_buffer_insert_interactive_at_cursor(gtk_text_view_get_buffer(GTK_TEXT_VIEW(tv)), text, -1, TRUE);
}

static inline char *tepui_text_view_dup_text(GtkWidget *tv) {
    if (!tv || !GTK_IS_TEXT_VIEW(tv)) return g_strdup("");
    GtkTextBuffer *buf = gtk_text_view_get_buffer(GTK_TEXT_VIEW(tv));
    if (!buf) return g_strdup("");
    GtkTextIter start, end;
    gtk_text_buffer_get_bounds(buf, &start, &end);
    return gtk_text_buffer_get_text(buf, &start, &end, FALSE);
}

static inline const char *tepui_editable_get_text(GtkWidget *w) {
    return w && GTK_IS_EDITABLE(w) ? gtk_editable_get_text(GTK_EDITABLE(w)) : "";
}

typedef void (*tepui_ctx_fn)(void *ctx);
typedef struct { tepui_ctx_fn fn; void *ctx; } tepui_ctx_closure;

static inline void tepui_on_selection_notify(GObject *object, GParamSpec *pspec, gpointer user_data) {
    (void)object; (void)pspec;
    tepui_ctx_closure *c = (tepui_ctx_closure *)user_data;
    c->fn(c->ctx);
}

static inline void tepui_on_mark_set(GtkTextBuffer *buf, GtkTextIter *at, GtkTextMark *mark, gpointer user_data) {
    (void)at;
    if (mark != gtk_text_buffer_get_insert(buf) && mark != gtk_text_buffer_get_selection_bound(buf)) return;
    tepui_ctx_closure *c = (tepui_ctx_closure *)user_data;
    c->fn(c->ctx);
}

/// Calls back when the cursor or the selection of an entry or a text view moves. Once for a widget.
static inline void tepui_watch_text_selection(GtkWidget *w, tepui_ctx_fn fn, void *ctx) {
    if (!w) return;
    gboolean isView = GTK_IS_TEXT_VIEW(w);
    if (!isView && !GTK_IS_EDITABLE(w)) return;
    if (g_object_get_data(G_OBJECT(w), "tepui-selection")) return;
    tepui_ctx_closure *c = (tepui_ctx_closure *)malloc(sizeof(tepui_ctx_closure));
    if (!c) return;
    c->fn = fn; c->ctx = ctx;
    g_object_set_data_full(G_OBJECT(w), "tepui-selection", c, free);
    if (isView) {
        GtkTextBuffer *buf = gtk_text_view_get_buffer(GTK_TEXT_VIEW(w));
        g_signal_connect(buf, "notify::cursor-position", G_CALLBACK(tepui_on_selection_notify), c);
        g_signal_connect(buf, "mark-set", G_CALLBACK(tepui_on_mark_set), c);
    } else {
        g_signal_connect(w, "notify::cursor-position", G_CALLBACK(tepui_on_selection_notify), c);
        g_signal_connect(w, "notify::selection-bound", G_CALLBACK(tepui_on_selection_notify), c);
    }
}

/// Start and end of what is selected, in characters, as `start << 32 | end`.
static inline guint64 tepui_get_text_selection(GtkWidget *w) {
    int start = 0, end = 0;
    if (w && GTK_IS_TEXT_VIEW(w)) {
        GtkTextIter a, b;
        gtk_text_buffer_get_selection_bounds(gtk_text_view_get_buffer(GTK_TEXT_VIEW(w)), &a, &b);
        start = gtk_text_iter_get_offset(&a); end = gtk_text_iter_get_offset(&b);
    } else if (w && GTK_IS_EDITABLE(w)) {
        if (!gtk_editable_get_selection_bounds(GTK_EDITABLE(w), &start, &end)) start = end = gtk_editable_get_position(GTK_EDITABLE(w));
    }
    return ((guint64)(guint32)start << 32) | (guint32)end;
}

/// How far a text view is scrolled, how far it can be, and where its cursor's line is in it.
static inline void tepui_harness_text_scroll(GtkWidget *w, double *value, double *most, double *cursor) {
    *value = *most = *cursor = -1;
    if (!w || !GTK_IS_TEXT_VIEW(w)) return;
    GtkAdjustment *a = gtk_scrollable_get_vadjustment(GTK_SCROLLABLE(w));
    if (a) { *value = gtk_adjustment_get_value(a); *most = gtk_adjustment_get_upper(a) - gtk_adjustment_get_page_size(a); }
    GtkTextIter at;
    GtkTextBuffer *buf = gtk_text_view_get_buffer(GTK_TEXT_VIEW(w));
    gtk_text_buffer_get_iter_at_mark(buf, &at, gtk_text_buffer_get_insert(buf));
    int y = 0, height = 0;
    gtk_text_view_get_line_yrange(GTK_TEXT_VIEW(w), &at, &y, &height);
    *cursor = y;
}

typedef struct { gint64 until; int height; guint tick; } tepui_text_scroll;

static inline gboolean tepui_on_text_scroll_tick(GtkWidget *w, GdkFrameClock *clock, gpointer user_data) {
    (void)clock;
    tepui_text_scroll *scroll = (tepui_text_scroll *)user_data;
    // The adjustment can learn of another height much later than the view.
    int height = gtk_widget_get_height(w);
    if (height != scroll->height) {
        scroll->height = height;
        gtk_text_view_scroll_mark_onscreen(GTK_TEXT_VIEW(w), gtk_text_buffer_get_insert(gtk_text_view_get_buffer(GTK_TEXT_VIEW(w))));
    }
    if (g_get_monotonic_time() < scroll->until) return G_SOURCE_CONTINUE;
    scroll->tick = 0;
    return G_SOURCE_REMOVE;
}

/// Scrolls a text view to its cursor, also if it gets smaller right after, as when a find bar opens over it.
static inline void tepui_text_scroll_to_cursor(GtkWidget *w) {
    tepui_text_scroll *scroll = (tepui_text_scroll *)g_object_get_data(G_OBJECT(w), "tepui-text-scroll");
    if (!scroll) {
        scroll = g_new0(tepui_text_scroll, 1);
        g_object_set_data_full(G_OBJECT(w), "tepui-text-scroll", scroll, g_free);
    }
    scroll->until = g_get_monotonic_time() + G_USEC_PER_SEC / 2;
    scroll->height = gtk_widget_get_height(w);
    if (!scroll->tick) scroll->tick = gtk_widget_add_tick_callback(w, tepui_on_text_scroll_tick, scroll, NULL);
    gtk_text_view_scroll_mark_onscreen(GTK_TEXT_VIEW(w), gtk_text_buffer_get_insert(gtk_text_view_get_buffer(GTK_TEXT_VIEW(w))));
}

/// What shows of a text view's text, from its top.
static inline void tepui_harness_text_visible(GtkWidget *w, double *top, double *bottom) {
    GdkRectangle seen;
    gtk_text_view_get_visible_rect(GTK_TEXT_VIEW(w), &seen);
    *top = seen.y;
    *bottom = seen.y + seen.height;
}

static inline void tepui_set_text_selection(GtkWidget *w, int start, int end) {
    if (w && GTK_IS_TEXT_VIEW(w)) {
        GtkTextBuffer *buf = gtk_text_view_get_buffer(GTK_TEXT_VIEW(w));
        GtkTextIter a, b;
        gtk_text_buffer_get_iter_at_offset(buf, &a, start);
        gtk_text_buffer_get_iter_at_offset(buf, &b, end);
        gtk_text_buffer_select_range(buf, &b, &a);
        tepui_text_scroll_to_cursor(w);
    } else if (w && GTK_IS_EDITABLE(w)) {
        gtk_editable_select_region(GTK_EDITABLE(w), start, end);
    }
}

static inline void tepui_on_text_buffer_changed(GtkTextBuffer *buf, gpointer user_data) {
    tepui_text_closure *c = (tepui_text_closure *)user_data;
    if (c && c->fn && buf) {
        GtkTextIter start, end;
        gtk_text_buffer_get_bounds(buf, &start, &end);
        char *text = gtk_text_buffer_get_text(buf, &start, &end, FALSE);
        c->fn(c->ctx, text ? text : "");
        g_free(text);
    }
}

static inline gulong tepui_connect_text_view_changed(GtkWidget *tv, tepui_text_fn fn, void *ctx) {
    if (!tv || !GTK_IS_TEXT_VIEW(tv) || !fn) return 0;
    GtkTextBuffer *buf = gtk_text_view_get_buffer(GTK_TEXT_VIEW(tv));
    if (!buf) return 0;
    tepui_text_closure *c = (tepui_text_closure *)malloc(sizeof(tepui_text_closure));
    if (!c) return 0;
    c->fn = fn;
    c->ctx = ctx;
    return g_signal_connect_data(
        G_OBJECT(buf),
        "changed",
        G_CALLBACK(tepui_on_text_buffer_changed),
        c,
        tepui_free_closure,
        (GConnectFlags)0
    );
}

static inline void tepui_disconnect_text_view_handler(GtkWidget *tv, gulong handler_id) {
    if (!tv || !GTK_IS_TEXT_VIEW(tv) || handler_id == 0) return;
    GtkTextBuffer *buf = gtk_text_view_get_buffer(GTK_TEXT_VIEW(tv));
    if (buf && g_signal_handler_is_connected(G_OBJECT(buf), handler_id)) {
        g_signal_handler_disconnect(G_OBJECT(buf), handler_id);
    }
}

static inline void tepui_on_spin_value_changed(GtkSpinButton *spin, gpointer user_data) {
    tepui_double_closure *c = (tepui_double_closure *)user_data;
    if (c && c->fn && spin) {
        c->fn(c->ctx, gtk_spin_button_get_value(spin));
    }
}

static inline gulong tepui_connect_spin_changed(GtkWidget *spin, tepui_double_fn fn, void *ctx) {
    if (!spin || !GTK_IS_SPIN_BUTTON(spin) || !fn) return 0;
    tepui_double_closure *c = (tepui_double_closure *)malloc(sizeof(tepui_double_closure));
    if (!c) return 0;
    c->fn = fn;
    c->ctx = ctx;
    return g_signal_connect_data(
        G_OBJECT(spin),
        "value-changed",
        G_CALLBACK(tepui_on_spin_value_changed),
        c,
        tepui_free_closure,
        (GConnectFlags)0
    );
}

static inline double tepui_spin_button_get_value(GtkWidget *spin) {
    if (!spin || !GTK_IS_SPIN_BUTTON(spin)) return 0.0;
    return gtk_spin_button_get_value(GTK_SPIN_BUTTON(spin));
}

static inline void tepui_on_expander_notify_expanded(GObject *obj, GParamSpec *pspec, gpointer user_data) {
    (void)pspec;
    tepui_bool_closure *c = (tepui_bool_closure *)user_data;
    if (c && c->fn && obj) {
        c->fn(c->ctx, gtk_expander_get_expanded(GTK_EXPANDER(obj)));
    }
}

static inline gulong tepui_connect_expander_expanded(GtkWidget *exp, tepui_bool_fn fn, void *ctx) {
    if (!exp || !GTK_IS_EXPANDER(exp) || !fn) return 0;
    tepui_bool_closure *c = (tepui_bool_closure *)malloc(sizeof(tepui_bool_closure));
    if (!c) return 0;
    c->fn = fn;
    c->ctx = ctx;
    return g_signal_connect_data(
        G_OBJECT(exp),
        "notify::expanded",
        G_CALLBACK(tepui_on_expander_notify_expanded),
        c,
        tepui_free_closure,
        (GConnectFlags)0
    );
}

static inline gboolean tepui_expander_get_expanded(GtkWidget *exp) {
    if (!exp || !GTK_IS_EXPANDER(exp)) return FALSE;
    return gtk_expander_get_expanded(GTK_EXPANDER(exp));
}

static inline void tepui_calendar_set_unix_time(GtkWidget *cal, double unix_sec) {
    if (!cal || !GTK_IS_CALENDAR(cal)) return;
    GDateTime *dt = g_date_time_new_from_unix_utc((gint64)unix_sec);
    if (!dt) return;
    gtk_calendar_select_day(GTK_CALENDAR(cal), dt);
    g_date_time_unref(dt);
}

static inline double tepui_calendar_get_unix_time(GtkWidget *cal) {
    if (!cal || !GTK_IS_CALENDAR(cal)) return 0.0;
    GDateTime *dt = gtk_calendar_get_date(GTK_CALENDAR(cal));
    if (!dt) return 0.0;
    double ts = (double)g_date_time_to_unix(dt);
    g_date_time_unref(dt);
    return ts;
}

static inline void tepui_on_calendar_day_selected(GtkCalendar *cal, gpointer user_data) {
    tepui_double_closure *c = (tepui_double_closure *)user_data;
    if (c && c->fn && cal) {
        c->fn(c->ctx, tepui_calendar_get_unix_time(GTK_WIDGET(cal)));
    }
}

static inline gulong tepui_connect_calendar_day_selected(GtkWidget *cal, tepui_double_fn fn, void *ctx) {
    if (!cal || !GTK_IS_CALENDAR(cal) || !fn) return 0;
    tepui_double_closure *c = (tepui_double_closure *)malloc(sizeof(tepui_double_closure));
    if (!c) return 0;
    c->fn = fn;
    c->ctx = ctx;
    return g_signal_connect_data(
        G_OBJECT(cal),
        "day-selected",
        G_CALLBACK(tepui_on_calendar_day_selected),
        c,
        tepui_free_closure,
        (GConnectFlags)0
    );
}

static inline void tepui_on_indexed_toggle_toggled(GtkToggleButton *btn, gpointer user_data) {
    tepui_indexed_click_closure *c = (tepui_indexed_click_closure *)user_data;
    if (c && c->fn && gtk_toggle_button_get_active(btn)) {
        c->fn(c->ctx, c->index);
    }
}

static inline GtkWidget *tepui_segmented_button_new(
    const char *label,
    GtkWidget *group_leader,
    gboolean active,
    tepui_int_fn fn,
    void *ctx,
    int index
) {
    GtkWidget *btn = gtk_toggle_button_new_with_label(label ? label : "");
    if (group_leader && GTK_IS_TOGGLE_BUTTON(group_leader)) {
        gtk_toggle_button_set_group(GTK_TOGGLE_BUTTON(btn), GTK_TOGGLE_BUTTON(group_leader));
    }
    gtk_toggle_button_set_active(GTK_TOGGLE_BUTTON(btn), active);
    if (fn) {
        tepui_indexed_click_closure *c = (tepui_indexed_click_closure *)malloc(sizeof(tepui_indexed_click_closure));
        if (c) {
            c->fn = fn;
            c->ctx = ctx;
            c->index = index;
            g_signal_connect_data(
                G_OBJECT(btn),
                "toggled",
                G_CALLBACK(tepui_on_indexed_toggle_toggled),
                c,
                tepui_free_closure,
                (GConnectFlags)0
            );
        }
    }
    return btn;
}

static inline void tepui_on_indexed_check_toggled(GtkCheckButton *btn, gpointer user_data) {
    tepui_indexed_click_closure *c = (tepui_indexed_click_closure *)user_data;
    if (c && c->fn && gtk_check_button_get_active(btn)) {
        c->fn(c->ctx, c->index);
    }
}

static inline GtkWidget *tepui_radio_check_button_new(
    const char *label,
    GtkWidget *group_leader,
    gboolean active,
    tepui_int_fn fn,
    void *ctx,
    int index
) {
    GtkWidget *btn = gtk_check_button_new_with_label(label ? label : "");
    if (group_leader && GTK_IS_CHECK_BUTTON(group_leader)) {
        gtk_check_button_set_group(GTK_CHECK_BUTTON(btn), GTK_CHECK_BUTTON(group_leader));
    }
    gtk_check_button_set_active(GTK_CHECK_BUTTON(btn), active);
    if (fn) {
        tepui_indexed_click_closure *c = (tepui_indexed_click_closure *)malloc(sizeof(tepui_indexed_click_closure));
        if (c) {
            c->fn = fn;
            c->ctx = ctx;
            c->index = index;
            g_signal_connect_data(
                G_OBJECT(btn),
                "toggled",
                G_CALLBACK(tepui_on_indexed_check_toggled),
                c,
                tepui_free_closure,
                (GConnectFlags)0
            );
        }
    }
    return btn;
}

static inline void tepui_simulate_toggle_active(GtkWidget *w) {
    if (!w) return;
    if (GTK_IS_TOGGLE_BUTTON(w)) {
        gtk_toggle_button_set_active(GTK_TOGGLE_BUTTON(w), TRUE);
    } else if (GTK_IS_CHECK_BUTTON(w)) {
        gtk_check_button_set_active(GTK_CHECK_BUTTON(w), TRUE);
    }
}

typedef struct {
    tepui_text_fn fn;
    void *ctx;
    char *id;
} tepui_id_toggle_closure;

static inline void tepui_free_id_toggle_closure(gpointer data, GClosure *closure) {
    (void)closure;
    tepui_id_toggle_closure *c = (tepui_id_toggle_closure *)data;
    if (c) {
        free(c->id);
        free(c);
    }
}

static inline void tepui_on_id_check_toggled(GtkCheckButton *btn, gpointer user_data) {
    (void)btn;
    tepui_id_toggle_closure *c = (tepui_id_toggle_closure *)user_data;
    if (c && c->fn && c->id) {
        c->fn(c->ctx, c->id);
    }
}

static inline GtkWidget *tepui_column_toggle_check_new(
    const char *label,
    gboolean active,
    const char *col_id,
    tepui_text_fn fn,
    void *ctx
) {
    GtkWidget *btn = gtk_check_button_new_with_label(label ? label : "");
    gtk_check_button_set_active(GTK_CHECK_BUTTON(btn), active);
    if (fn && col_id) {
        tepui_id_toggle_closure *c = (tepui_id_toggle_closure *)malloc(sizeof(tepui_id_toggle_closure));
        if (c) {
            c->fn = fn;
            c->ctx = ctx;
            c->id = strdup(col_id);
            g_signal_connect_data(
                G_OBJECT(btn),
                "toggled",
                G_CALLBACK(tepui_on_id_check_toggled),
                c,
                tepui_free_id_toggle_closure,
                (GConnectFlags)0
            );
        }
    }
    return btn;
}

static inline GtkWidget *tepui_header_sort_button_new(
    const char *label,
    tepui_int_fn fn,
    void *ctx,
    int col_index
) {
    GtkWidget *btn = gtk_button_new_with_label(label ? label : "");
    gtk_widget_add_css_class(btn, "flat");
    gtk_widget_add_css_class(btn, "heading");
    GtkWidget *child = gtk_button_get_child(GTK_BUTTON(btn));
    if (child && GTK_IS_LABEL(child)) {
        gtk_label_set_xalign(GTK_LABEL(child), 0.0f);
    }
    if (fn) {
        tepui_indexed_click_closure *c = (tepui_indexed_click_closure *)malloc(sizeof(tepui_indexed_click_closure));
        if (c) {
            c->fn = fn;
            c->ctx = ctx;
            c->index = col_index;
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

// The list that the focus is coming into, if none of its rows is selected.
static GtkWidget *tepui_entered_list = NULL;
static gboolean (*tepui_list_box_focus_original)(GtkWidget *, GtkDirectionType) = NULL;

/// GTK selects the first row when the focus comes to a list, also when a window opens. The app would take that
/// for a choice of the user's.
static inline gboolean tepui_list_box_focus(GtkWidget *box, GtkDirectionType direction) {
    gboolean enters = g_object_get_data(G_OBJECT(box), "tepui-tells-selection") && !gtk_widget_get_focus_child(box);
    if (enters) {
        GList *rows = gtk_list_box_get_selected_rows(GTK_LIST_BOX(box));
        enters = rows == NULL;
        g_list_free(rows);
    }
    if (!enters) return tepui_list_box_focus_original(box, direction);
    GtkWidget *outer = tepui_entered_list;
    tepui_entered_list = box;
    gboolean moved = tepui_list_box_focus_original(box, direction);
    gtk_list_box_unselect_all(GTK_LIST_BOX(box));
    tepui_entered_list = outer;
    return moved;
}

static inline void tepui_list_box_enter_without_selecting(GtkWidget *box) {
    g_object_set_data(G_OBJECT(box), "tepui-tells-selection", GINT_TO_POINTER(1));
    GtkWidgetClass *type = GTK_WIDGET_GET_CLASS(box);
    if (type->focus == tepui_list_box_focus) return;
    tepui_list_box_focus_original = type->focus;
    type->focus = tepui_list_box_focus;
}

/// Gets the index of the selected row, or -1 if several can be selected: then any may have changed.
static inline void tepui_on_list_box_rows_changed(GtkListBox *box, gpointer user_data) {
    if (tepui_entered_list == GTK_WIDGET(box)) return;
    tepui_int_closure *c = (tepui_int_closure *)user_data;
    if (c && c->fn && gtk_list_box_get_selection_mode(box) == GTK_SELECTION_MULTIPLE) {
        c->fn(c->ctx, -1);
        return;
    }
    GtkListBoxRow *row = gtk_list_box_get_selected_row(box);
    if (c && c->fn && row) {
        int idx = gtk_list_box_row_get_index(row);
        if (idx >= 0) {
            c->fn(c->ctx, idx);
        }
    }
}

static inline gulong tepui_connect_list_box_selected(GtkWidget *lb, tepui_int_fn fn, void *ctx) {
    lb = tepui_list_box_unwrap(lb);
    if (!lb || !fn) return 0;
    tepui_int_closure *c = (tepui_int_closure *)malloc(sizeof(tepui_int_closure));
    if (!c) return 0;
    c->fn = fn;
    c->ctx = ctx;
    tepui_list_box_enter_without_selecting(lb);
    return g_signal_connect_data(
        G_OBJECT(lb),
        "selected-rows-changed",
        G_CALLBACK(tepui_on_list_box_rows_changed),
        c,
        tepui_free_closure,
        (GConnectFlags)0
    );
}

static inline void tepui_list_box_select_index(GtkWidget *lb, int index) {
    lb = tepui_list_box_unwrap(lb);
    if (!lb || index < 0) return;
    GtkListBoxRow *row = gtk_list_box_get_row_at_index(GTK_LIST_BOX(lb), index);
    if (row) {
        gtk_list_box_select_row(GTK_LIST_BOX(lb), row);
    }
}

static inline void tepui_list_box_unselect(GtkWidget *lb) {
    lb = tepui_list_box_unwrap(lb);
    if (lb) gtk_list_box_unselect_all(GTK_LIST_BOX(lb));
}

// MARK: - Keyboard Shortcuts, Motion/Focus/Key/LongPress Controllers & Drag-and-Drop

typedef struct {
    tepui_void_fn fn;
    void *ctx;
    GtkWidget *widget;
    char *accel;
    /// The widget, or the button of the menu it is in: the items of a closed menu don't show.
    GtkWidget *shown;
    /// Where the controller is: on what shows, or the dialog around it, which keeps keys to itself.
    GtkWidget *host;
    GtkEventController *controller;
} tepui_shortcut;

/// Whether the shortcut may run: its view shows, and no dialog is in front of it.
static inline gboolean tepui_shortcut_is_available(tepui_shortcut *s) {
    if (!gtk_widget_is_sensitive(s->widget) || !gtk_widget_get_mapped(s->shown)) return FALSE;
    GtkRoot *root = gtk_widget_get_root(s->shown);
    AdwDialog *dialog = NULL;
    if (ADW_IS_APPLICATION_WINDOW(root)) dialog = adw_application_window_get_visible_dialog(ADW_APPLICATION_WINDOW(root));
    else if (ADW_IS_WINDOW(root)) dialog = adw_window_get_visible_dialog(ADW_WINDOW(root));
    return !dialog || gtk_widget_is_ancestor(s->shown, GTK_WIDGET(dialog));
}

static inline gboolean tepui_on_shortcut_activated(GtkWidget *w, GVariant *args, gpointer user_data) {
    (void)w;
    (void)args;
    tepui_shortcut *s = (tepui_shortcut *)user_data;
    if (!tepui_shortcut_is_available(s)) return FALSE;
    s->fn(s->ctx);
    return TRUE;
}

static inline void tepui_shortcut_withdraw(tepui_shortcut *s) {
    if (!s->host) return;
    g_object_remove_weak_pointer(G_OBJECT(s->host), (gpointer *)&s->host);
    gtk_widget_remove_controller(s->host, s->controller);
    s->host = NULL;
    s->controller = NULL;
}

static inline void tepui_shortcut_place(tepui_shortcut *s) {
    tepui_shortcut_withdraw(s);
    if (!gtk_widget_get_root(s->widget)) return;
    s->shown = s->widget;
    GtkWidget *popover;
    while ((popover = gtk_widget_get_ancestor(s->shown, GTK_TYPE_POPOVER)) && gtk_widget_get_parent(popover)) {
        s->shown = gtk_widget_get_parent(popover);
    }
    GtkWidget *dialog = gtk_widget_get_ancestor(s->shown, ADW_TYPE_DIALOG);
    GtkWidget *host = dialog ? dialog : s->shown;
    GtkShortcutTrigger *trigger = gtk_shortcut_trigger_parse_string(s->accel);
    if (!trigger) return;
    GtkShortcut *shortcut = gtk_shortcut_new(trigger, gtk_callback_action_new(tepui_on_shortcut_activated, s, NULL));
    s->controller = gtk_shortcut_controller_new();
    gtk_shortcut_controller_set_scope(GTK_SHORTCUT_CONTROLLER(s->controller), dialog ? GTK_SHORTCUT_SCOPE_LOCAL : GTK_SHORTCUT_SCOPE_GLOBAL);
    gtk_shortcut_controller_add_shortcut(GTK_SHORTCUT_CONTROLLER(s->controller), shortcut);
    gtk_widget_add_controller(host, s->controller);
    s->host = host;
    g_object_add_weak_pointer(G_OBJECT(host), (gpointer *)&s->host);
}

static inline void tepui_on_shortcut_root(GtkWidget *w, GParamSpec *spec, gpointer user_data) {
    (void)w;
    (void)spec;
    tepui_shortcut_place((tepui_shortcut *)user_data);
}

static inline void tepui_shortcut_free(gpointer data) {
    tepui_shortcut *s = (tepui_shortcut *)data;
    tepui_shortcut_withdraw(s);
    g_free(s->accel);
    g_free(s);
}

static inline void tepui_detach_shortcut_controller(GtkWidget *w) {
    tepui_shortcut *s = w ? (tepui_shortcut *)g_object_get_data(G_OBJECT(w), "tepui-shortcut") : NULL;
    if (!s) return;
    g_signal_handlers_disconnect_by_data(w, s);
    g_object_set_data(G_OBJECT(w), "tepui-shortcut", NULL);
}

static inline void tepui_attach_shortcut_controller(GtkWidget *w, const char *accel, tepui_void_fn fn, void *ctx) {
    if (!w) return;
    tepui_shortcut *s = (tepui_shortcut *)g_object_get_data(G_OBJECT(w), "tepui-shortcut");
    if (s && accel && fn == s->fn && ctx == s->ctx && g_strcmp0(accel, s->accel) == 0) return;
    tepui_detach_shortcut_controller(w);
    if (!accel || accel[0] == '\0' || !fn) return;
    s = g_new0(tepui_shortcut, 1);
    s->fn = fn;
    s->ctx = ctx;
    s->widget = w;
    s->accel = g_strdup(accel);
    g_object_set_data_full(G_OBJECT(w), "tepui-shortcut", s, tepui_shortcut_free);
    g_signal_connect(w, "notify::root", G_CALLBACK(tepui_on_shortcut_root), s);
    tepui_shortcut_place(s);
}

static inline const char *tepui_get_shortcut_accel(GtkWidget *w) {
    tepui_shortcut *s = w ? (tepui_shortcut *)g_object_get_data(G_OBJECT(w), "tepui-shortcut") : NULL;
    return s ? s->accel : "";
}

static inline void tepui_on_motion_at(GtkEventControllerMotion *ctrl, double x, double y, gpointer user_data) {
    GtkWidget *w = gtk_event_controller_get_widget(GTK_EVENT_CONTROLLER(ctrl));
    if (w) tepui_widget_set_event_point(w, x, y);
    tepui_bool_closure *c = (tepui_bool_closure *)user_data;
    if (c && c->fn) {
        g_object_ref(ctrl);
        c->fn(c->ctx, TRUE);
        g_object_unref(ctrl);
    }
}

/// Only for a view that wants to know where the pointer is.
static inline void tepui_on_motion_moved(GtkEventControllerMotion *ctrl, double x, double y, gpointer user_data) {
    GtkWidget *w = gtk_event_controller_get_widget(GTK_EVENT_CONTROLLER(ctrl));
    if (w && g_object_get_data(G_OBJECT(w), "tepui-tracks-pointer")) tepui_on_motion_at(ctrl, x, y, user_data);
}

static inline void tepui_widget_set_tracks_pointer(GtkWidget *w, gboolean tracks) {
    if (w) g_object_set_data(G_OBJECT(w), "tepui-tracks-pointer", GINT_TO_POINTER(tracks ? 1 : 0));
}

static inline void tepui_simulate_pointer_motion(GtkWidget *w, double x, double y) {
    GtkEventController *ctrl = w ? (GtkEventController *)g_object_get_data(G_OBJECT(w), "tepui-hover-ctrl") : NULL;
    if (ctrl) g_signal_emit_by_name(G_OBJECT(ctrl), "motion", x, y);
}

static inline void tepui_on_motion_leave(GtkEventControllerMotion *ctrl, gpointer user_data) {
    tepui_bool_closure *c = (tepui_bool_closure *)user_data;
    if (c && c->fn) {
        g_object_ref(ctrl);
        c->fn(c->ctx, FALSE);
        g_object_unref(ctrl);
    }
}

static inline void tepui_detach_hover_controller(GtkWidget *w) {
    if (!w) return;
    GtkEventController *existing = (GtkEventController *)g_object_get_data(G_OBJECT(w), "tepui-hover-ctrl");
    if (existing) {
        gtk_widget_remove_controller(w, existing);
        g_object_set_data(G_OBJECT(w), "tepui-hover-ctrl", NULL);
    }
}

static inline void tepui_attach_hover_controller(GtkWidget *w, tepui_bool_fn fn, void *ctx) {
    if (!w) return;
    if (!fn) {
        tepui_detach_hover_controller(w);
        return;
    }
    GtkEventController *existing = (GtkEventController *)g_object_get_data(G_OBJECT(w), "tepui-hover-ctrl");
    if (existing) {
        tepui_bool_closure *ec = (tepui_bool_closure *)g_object_get_data(G_OBJECT(existing), "tepui-closure");
        if (ec) {
            ec->fn = fn;
            ec->ctx = ctx;
            return;
        }
        tepui_detach_hover_controller(w);
    }
    GtkEventController *ctrl = gtk_event_controller_motion_new();
    tepui_bool_closure *c = (tepui_bool_closure *)malloc(sizeof(tepui_bool_closure));
    if (!c) {
        g_object_unref(ctrl);
        return;
    }
    c->fn = fn; c->ctx = ctx;
    g_object_set_data_full(G_OBJECT(ctrl), "tepui-closure", c, free);
    g_signal_connect(G_OBJECT(ctrl), "enter", G_CALLBACK(tepui_on_motion_at), c);
    g_signal_connect(G_OBJECT(ctrl), "motion", G_CALLBACK(tepui_on_motion_moved), c);
    g_signal_connect(G_OBJECT(ctrl), "leave", G_CALLBACK(tepui_on_motion_leave), c);
    gtk_widget_add_controller(w, ctrl);
    g_object_set_data(G_OBJECT(w), "tepui-hover-ctrl", ctrl);
}

static inline void tepui_on_focus_enter(GtkEventControllerFocus *ctrl, gpointer user_data) {
    if (tepui_focus_is_quiet(gtk_event_controller_get_widget(GTK_EVENT_CONTROLLER(ctrl)))) return;
    tepui_bool_closure *c = (tepui_bool_closure *)user_data;
    if (c && c->fn) {
        g_object_ref(ctrl);
        c->fn(c->ctx, TRUE);
        g_object_unref(ctrl);
    }
}

static inline void tepui_on_focus_leave(GtkEventControllerFocus *ctrl, gpointer user_data) {
    if (tepui_focus_is_quiet(gtk_event_controller_get_widget(GTK_EVENT_CONTROLLER(ctrl)))) return;
    tepui_bool_closure *c = (tepui_bool_closure *)user_data;
    if (c && c->fn) {
        g_object_ref(ctrl);
        c->fn(c->ctx, FALSE);
        g_object_unref(ctrl);
    }
}

static inline gboolean tepui_widget_has_focus_within(GtkWidget *w) {
    GtkRoot *root = w ? gtk_widget_get_root(w) : NULL;
    GtkWidget *focus = root ? gtk_root_get_focus(root) : NULL;
    return focus && (focus == w || gtk_widget_is_ancestor(focus, w));
}

// MARK: Focus for plain views
// Labels and boxes don't take the focus themselves, neither when asked nor with Tab. Where a view
// is focusable they do: their class asks this first, which changes nothing for other widgets.

typedef gboolean (*tepui_focus_vfunc)(GtkWidget *, GtkDirectionType);

static inline GQuark tepui_focus_original(void) { return g_quark_from_static_string("tepui-focus-original"); }

static inline gboolean tepui_is_focusable_view(GtkWidget *w) {
    return g_object_get_data(G_OBJECT(w), "tepui-focusable") != NULL;
}

static inline gboolean tepui_take_focus(GtkWidget *w) {
    if (!tepui_is_focusable_view(w)) return gtk_widget_grab_focus(w);
    GtkRoot *root = gtk_widget_get_root(w);
    if (!root || !gtk_widget_get_mapped(w)) return FALSE;
    gtk_root_set_focus(root, w);
    return TRUE;
}

static gboolean tepui_focus_view(GtkWidget *w, GtkDirectionType direction) {
    tepui_focus_vfunc original = NULL;
    for (GType type = G_OBJECT_TYPE(w); type && !original; type = g_type_parent(type)) {
        original = (tepui_focus_vfunc)g_type_get_qdata(type, tepui_focus_original());
    }
    if (!original) return FALSE;
    if (!tepui_is_focusable_view(w)) return original(w, direction);
    gboolean backward = direction == GTK_DIR_TAB_BACKWARD || direction == GTK_DIR_UP || direction == GTK_DIR_LEFT;
    if (GTK_IS_LABEL(w)) return gtk_widget_is_focus(w) ? FALSE : tepui_take_focus(w);
    if (gtk_widget_is_focus(w)) return backward ? FALSE : original(w, direction);
    if (gtk_widget_get_focus_child(w) || backward) {
        return original(w, direction) || (backward && tepui_take_focus(w));
    }
    return tepui_take_focus(w);
}

static inline void tepui_widget_set_focusable_view(GtkWidget *w, gboolean focusable) {
    if (!w || focusable == tepui_is_focusable_view(w)) return;
    GType type = G_OBJECT_TYPE(w);
    if (focusable && !g_type_get_qdata(type, tepui_focus_original())) {
        GtkWidgetClass *klass = GTK_WIDGET_GET_CLASS(w);
        g_type_set_qdata(type, tepui_focus_original(), (gpointer)klass->focus);
        klass->focus = tepui_focus_view;
    }
    g_object_set_data(G_OBJECT(w), "tepui-focusable", focusable ? GINT_TO_POINTER(1) : NULL);
    gtk_widget_set_focusable(w, focusable);
    if (focusable) gtk_widget_add_css_class(w, "tepui-focusable");
    else gtk_widget_remove_css_class(w, "tepui-focusable");
}

/// Whether it has the focus itself.
/// Also of the text inside an entry, which has the focus for it.
static inline gboolean tepui_test_is_focus(GtkWidget *w) {
    if (w && GTK_IS_EDITABLE(w) && gtk_editable_get_delegate(GTK_EDITABLE(w))) w = GTK_WIDGET(gtk_editable_get_delegate(GTK_EDITABLE(w)));
    return w && gtk_widget_is_focus(w);
}

/// What Tab does.
static inline void tepui_test_tab(GtkWidget *w, gboolean backward) {
    GtkRoot *root = w ? gtk_widget_get_root(w) : NULL;
    if (root) gtk_widget_child_focus(GTK_WIDGET(root), backward ? GTK_DIR_TAB_BACKWARD : GTK_DIR_TAB_FORWARD);
}

static inline void tepui_on_map_focus(GtkWidget *w, gpointer user_data) {
    (void)user_data;
    g_signal_handlers_disconnect_by_func(w, (gpointer)tepui_on_map_focus, NULL);
    if (!tepui_widget_has_focus_within(w)) tepui_take_focus(w);
}

/// Focuses `w` now, or when it shows, or takes the focus away from it. A field that has the focus
/// is left alone: focusing it again would select its text.
static inline void tepui_drop_focus_within(GtkWidget *w) {
    if (tepui_widget_has_focus_within(w)) gtk_root_set_focus(gtk_widget_get_root(w), NULL);
}

static inline void tepui_widget_set_focused(GtkWidget *w, gboolean focused) {
    if (!w) return;
    g_signal_handlers_disconnect_by_func(w, (gpointer)tepui_on_map_focus, NULL);
    if (focused == tepui_widget_has_focus_within(w)) return;
    if (!focused) gtk_root_set_focus(gtk_widget_get_root(w), NULL);
    else if (gtk_widget_get_mapped(w)) tepui_take_focus(w);
    else g_signal_connect(w, "map", G_CALLBACK(tepui_on_map_focus), NULL);
}

static inline void tepui_detach_focus_controller(GtkWidget *w) {
    if (!w) return;
    GtkEventController *existing = (GtkEventController *)g_object_get_data(G_OBJECT(w), "tepui-focus-ctrl");
    if (existing) {
        gtk_widget_remove_controller(w, existing);
        g_object_set_data(G_OBJECT(w), "tepui-focus-ctrl", NULL);
    }
}

static inline void tepui_attach_focus_controller(GtkWidget *w, tepui_bool_fn fn, void *ctx) {
    if (!w) return;
    if (!fn) {
        tepui_detach_focus_controller(w);
        return;
    }
    GtkEventController *existing = (GtkEventController *)g_object_get_data(G_OBJECT(w), "tepui-focus-ctrl");
    if (existing) {
        tepui_bool_closure *ec = (tepui_bool_closure *)g_object_get_data(G_OBJECT(existing), "tepui-closure");
        if (ec) {
            ec->fn = fn;
            ec->ctx = ctx;
            return;
        }
        tepui_detach_focus_controller(w);
    }
    GtkEventController *ctrl = gtk_event_controller_focus_new();
    tepui_bool_closure *c = (tepui_bool_closure *)malloc(sizeof(tepui_bool_closure));
    if (!c) {
        g_object_unref(ctrl);
        return;
    }
    c->fn = fn; c->ctx = ctx;
    g_object_set_data_full(G_OBJECT(ctrl), "tepui-closure", c, free);
    g_signal_connect(G_OBJECT(ctrl), "enter", G_CALLBACK(tepui_on_focus_enter), c);
    g_signal_connect(G_OBJECT(ctrl), "leave", G_CALLBACK(tepui_on_focus_leave), c);
    gtk_widget_add_controller(w, ctrl);
    g_object_set_data(G_OBJECT(w), "tepui-focus-ctrl", ctrl);
}

static inline void tepui_on_long_press_pressed(GtkGestureLongPress *g, double x, double y, gpointer user_data) {
    (void)x; (void)y;
    tepui_void_closure *c = (tepui_void_closure *)user_data;
    tepui_first_gesture_recognized(GTK_GESTURE(g));
    if (c && c->fn) {
        g_object_ref(g);
        c->fn(c->ctx);
        g_object_unref(g);
    }
}

static inline void tepui_detach_long_press(GtkWidget *w) {
    if (!w) return;
    GtkEventController *existing = (GtkEventController *)g_object_get_data(G_OBJECT(w), "tepui-longpress-ctrl");
    if (existing) {
        gtk_widget_remove_controller(w, existing);
        g_object_set_data(G_OBJECT(w), "tepui-longpress-ctrl", NULL);
    }
}

typedef void (*tepui_held_fn)(void *ctx, int held);

static inline void tepui_on_long_press_begin(GtkGesture *g, GdkEventSequence *sequence, gpointer fn) {
    (void)sequence;
    tepui_void_closure *c = (tepui_void_closure *)g_object_get_data(G_OBJECT(g), "tepui-closure");
    if (c) ((tepui_held_fn)fn)(c->ctx, 1);
}

static inline void tepui_on_long_press_end(GtkGesture *g, GdkEventSequence *sequence, gpointer fn) {
    (void)sequence;
    tepui_void_closure *c = (tepui_void_closure *)g_object_get_data(G_OBJECT(g), "tepui-closure");
    if (c) ((tepui_held_fn)fn)(c->ctx, 0);
}

static inline void tepui_attach_long_press(GtkWidget *w, tepui_void_fn fn, tepui_held_fn held, void *ctx) {
    if (!w) return;
    if (!fn) {
        tepui_detach_long_press(w);
        return;
    }
    GtkEventController *existing = (GtkEventController *)g_object_get_data(G_OBJECT(w), "tepui-longpress-ctrl");
    if (existing) {
        tepui_void_closure *ec = (tepui_void_closure *)g_object_get_data(G_OBJECT(existing), "tepui-closure");
        if (ec) {
            ec->fn = fn;
            ec->ctx = ctx;
            return;
        }
        tepui_detach_long_press(w);
    }
    GtkGesture *gesture = gtk_gesture_long_press_new();
    tepui_void_closure *c = (tepui_void_closure *)malloc(sizeof(tepui_void_closure));
    if (!c) {
        g_object_unref(gesture);
        return;
    }
    c->fn = fn; c->ctx = ctx;
    g_object_set_data_full(G_OBJECT(gesture), "tepui-closure", c, free);
    g_signal_connect(G_OBJECT(gesture), "pressed", G_CALLBACK(tepui_on_long_press_pressed), c);
    g_signal_connect(G_OBJECT(gesture), "begin", G_CALLBACK(tepui_on_long_press_begin), (gpointer)held);
    g_signal_connect(G_OBJECT(gesture), "end", G_CALLBACK(tepui_on_long_press_end), (gpointer)held);
    gtk_widget_add_controller(w, GTK_EVENT_CONTROLLER(gesture));
    g_object_set_data(G_OBJECT(w), "tepui-longpress-ctrl", gesture);
}

static inline void tepui_simulate_long_press(GtkWidget *w) {
    if (!w) return;
    GtkGesture *g = (GtkGesture *)g_object_get_data(G_OBJECT(w), "tepui-longpress-ctrl");
    if (g) {
        g_signal_emit_by_name(G_OBJECT(g), "pressed", 0.0, 0.0);
    }
}

typedef void (*tepui_drag_fn)(void *ctx, int phase, double startX, double startY, double offsetX, double offsetY);

typedef struct {
    tepui_drag_fn fn;
    void *ctx;
    double startX;
    double startY;
    graphene_point_t rootStart;
} tepui_drag_closure;

/// How far the pointer moved in the window. The gesture's own offset is relative to the widget,
/// which may move along with the pointer.
static inline void tepui_drag_offset(GtkGestureDrag *g, tepui_drag_closure *c, double *x, double *y) {
    GtkWidget *w = gtk_event_controller_get_widget(GTK_EVENT_CONTROLLER(g));
    GtkRoot *root = w ? gtk_widget_get_root(w) : NULL;
    graphene_point_t at;
    if (!root || !gtk_widget_compute_point(w, GTK_WIDGET(root),
            &GRAPHENE_POINT_INIT((float)(c->startX + *x), (float)(c->startY + *y)), &at)) return;
    *x = at.x - c->rootStart.x;
    *y = at.y - c->rootStart.y;
}

static inline void tepui_on_drag_begin(GtkGestureDrag *g, double start_x, double start_y, gpointer user_data) {
    tepui_drag_closure *c = (tepui_drag_closure *)user_data;
    if (c) {
        c->startX = start_x;
        c->startY = start_y;
        c->rootStart = GRAPHENE_POINT_INIT((float)start_x, (float)start_y);
        GtkWidget *w = gtk_event_controller_get_widget(GTK_EVENT_CONTROLLER(g));
        GtkRoot *root = w ? gtk_widget_get_root(w) : NULL;
        if (root) (void)!gtk_widget_compute_point(w, GTK_WIDGET(root), &c->rootStart, &c->rootStart);
        if (c->fn) {
            g_object_ref(g);
            c->fn(c->ctx, 0, start_x, start_y, 0, 0);
            g_object_unref(g);
        }
    }
}

static inline void tepui_on_drag_update(GtkGestureDrag *g, double offset_x, double offset_y, gpointer user_data) {
    tepui_drag_closure *c = (tepui_drag_closure *)user_data;
    if (c && c->fn) {
        g_object_ref(g);
        tepui_drag_offset(g, c, &offset_x, &offset_y);
        // The secondary button's drag is never in the way of the widgets inside.
        if (gtk_gesture_single_get_button(GTK_GESTURE_SINGLE(g)) != GDK_BUTTON_SECONDARY
            && (offset_x * offset_x + offset_y * offset_y >= 64)) tepui_first_gesture_recognized(GTK_GESTURE(g));
        c->fn(c->ctx, 0, c->startX, c->startY, offset_x, offset_y);
        if (tepui_take_window_move() && gtk_event_controller_get_widget(GTK_EVENT_CONTROLLER(g))) tepui_drag_moves_window(g);
        g_object_unref(g);
    }
}

static inline void tepui_on_drag_end(GtkGestureDrag *g, double offset_x, double offset_y, gpointer user_data) {
    tepui_drag_closure *c = (tepui_drag_closure *)user_data;
    if (c && c->fn) {
        g_object_ref(g);
        tepui_drag_offset(g, c, &offset_x, &offset_y);
        c->fn(c->ctx, 1, c->startX, c->startY, offset_x, offset_y);
        g_object_unref(g);
    }
}

static inline void tepui_detach_drag_gesture(GtkWidget *w) {
    if (!w) return;
    GtkEventController *existing = (GtkEventController *)g_object_get_data(G_OBJECT(w), "tepui-drag-ctrl");
    if (existing) {
        gtk_widget_remove_controller(w, existing);
        g_object_set_data(G_OBJECT(w), "tepui-drag-ctrl", NULL);
    }
}

static inline void tepui_attach_drag_gesture(GtkWidget *w, tepui_drag_fn fn, void *ctx) {
    if (!w) return;
    if (!fn) {
        tepui_detach_drag_gesture(w);
        return;
    }
    GtkEventController *existing = (GtkEventController *)g_object_get_data(G_OBJECT(w), "tepui-drag-ctrl");
    if (existing) {
        tepui_drag_closure *ec = (tepui_drag_closure *)g_object_get_data(G_OBJECT(existing), "tepui-drag-closure");
        if (ec) {
            ec->fn = fn;
            ec->ctx = ctx;
            return;
        }
        tepui_detach_drag_gesture(w);
    }
    GtkGesture *gesture = gtk_gesture_drag_new();
    tepui_drag_closure *c = (tepui_drag_closure *)malloc(sizeof(tepui_drag_closure));
    if (!c) {
        g_object_unref(gesture);
        return;
    }
    c->fn = fn;
    c->ctx = ctx;
    c->startX = 0.0;
    c->startY = 0.0;
    g_object_set_data_full(G_OBJECT(gesture), "tepui-drag-closure", c, free);
    g_signal_connect(G_OBJECT(gesture), "drag-begin", G_CALLBACK(tepui_on_drag_begin), c);
    g_signal_connect(G_OBJECT(gesture), "drag-update", G_CALLBACK(tepui_on_drag_update), c);
    g_signal_connect(G_OBJECT(gesture), "drag-end", G_CALLBACK(tepui_on_drag_end), c);
    gtk_widget_add_controller(w, GTK_EVENT_CONTROLLER(gesture));
    g_object_set_data(G_OBJECT(w), "tepui-drag-ctrl", gesture);
}

static inline void tepui_detach_secondary_drag_gesture(GtkWidget *w) {
    if (!w) return;
    GtkEventController *existing = (GtkEventController *)g_object_get_data(G_OBJECT(w), "tepui-secondary-drag-ctrl");
    if (existing) {
        gtk_widget_remove_controller(w, existing);
        g_object_set_data(G_OBJECT(w), "tepui-secondary-drag-ctrl", NULL);
    }
}

static inline void tepui_attach_secondary_drag_gesture(GtkWidget *w, tepui_drag_fn fn, void *ctx) {
    if (!w) return;
    if (!fn) {
        tepui_detach_secondary_drag_gesture(w);
        return;
    }
    GtkEventController *existing = (GtkEventController *)g_object_get_data(G_OBJECT(w), "tepui-secondary-drag-ctrl");
    if (existing) {
        tepui_drag_closure *ec = (tepui_drag_closure *)g_object_get_data(G_OBJECT(existing), "tepui-drag-closure");
        if (ec) {
            ec->fn = fn;
            ec->ctx = ctx;
            return;
        }
        tepui_detach_secondary_drag_gesture(w);
    }
    GtkGesture *gesture = gtk_gesture_drag_new();
    gtk_gesture_single_set_button(GTK_GESTURE_SINGLE(gesture), GDK_BUTTON_SECONDARY);
    gtk_event_controller_set_propagation_phase(GTK_EVENT_CONTROLLER(gesture), GTK_PHASE_CAPTURE);
    tepui_drag_closure *c = (tepui_drag_closure *)malloc(sizeof(tepui_drag_closure));
    if (!c) {
        g_object_unref(gesture);
        return;
    }
    c->fn = fn;
    c->ctx = ctx;
    c->startX = 0.0;
    c->startY = 0.0;
    g_object_set_data_full(G_OBJECT(gesture), "tepui-drag-closure", c, free);
    g_signal_connect(G_OBJECT(gesture), "drag-begin", G_CALLBACK(tepui_on_drag_begin), c);
    g_signal_connect(G_OBJECT(gesture), "drag-update", G_CALLBACK(tepui_on_drag_update), c);
    g_signal_connect(G_OBJECT(gesture), "drag-end", G_CALLBACK(tepui_on_drag_end), c);
    gtk_widget_add_controller(w, GTK_EVENT_CONTROLLER(gesture));
    g_object_set_data(G_OBJECT(w), "tepui-secondary-drag-ctrl", gesture);
}

/* In notches of a wheel, with the pointer's place in the widget. */
typedef void (*tepui_scroll_wheel_fn)(void *ctx, double dx, double dy, double x, double y);

typedef struct {
    tepui_scroll_wheel_fn fn;
    void *ctx;
} tepui_scroll_wheel_closure;

static inline gboolean tepui_on_scroll_wheel(GtkEventControllerScroll *ctrl, double dx, double dy, gpointer user_data) {
    tepui_scroll_wheel_closure *c = (tepui_scroll_wheel_closure *)user_data;
    if (c && c->fn) {
        /* A trackpad tells of points. */
        if (gtk_event_controller_scroll_get_unit(ctrl) == GDK_SCROLL_UNIT_SURFACE) {
            dx /= 50;
            dy /= 50;
        }
        GtkWidget *w = gtk_event_controller_get_widget(GTK_EVENT_CONTROLLER(ctrl));
        GdkEvent *event = gtk_event_controller_get_current_event(GTK_EVENT_CONTROLLER(ctrl));
        GtkNative *native = gtk_widget_get_native(w);
        graphene_point_t place = GRAPHENE_POINT_INIT(0, 0);
        double x = 0, y = 0, left = 0, top = 0;
        /* The event itself has no position. Its device is the mouse, which X11 can't ask for one; the seat's pointer can. */
        GdkSeat *seat = event ? gdk_event_get_seat(event) : NULL;
        GdkDevice *pointer = seat ? gdk_seat_get_pointer(seat) : NULL;
        if (native && pointer && gdk_surface_get_device_position(gtk_native_get_surface(native), pointer, &x, &y, NULL)) {
            gtk_native_get_surface_transform(native, &left, &top);
            graphene_point_t in_window = GRAPHENE_POINT_INIT((float)(x - left), (float)(y - top));
            if (!gtk_widget_compute_point(GTK_WIDGET(native), w, &in_window, &place)) place = GRAPHENE_POINT_INIT(0, 0);
        }
        c->fn(c->ctx, dx, dy, place.x, place.y);
        return TRUE;
    }
    return FALSE;
}

static inline void tepui_detach_scroll_wheel_controller(GtkWidget *w) {
    if (!w) return;
    GtkEventController *existing = (GtkEventController *)g_object_get_data(G_OBJECT(w), "tepui-scroll-wheel-ctrl");
    if (existing) {
        gtk_widget_remove_controller(w, existing);
        g_object_set_data(G_OBJECT(w), "tepui-scroll-wheel-ctrl", NULL);
    }
}

static inline void tepui_attach_scroll_wheel_controller(GtkWidget *w, tepui_scroll_wheel_fn fn, void *ctx) {
    if (!w) return;
    if (!fn) {
        tepui_detach_scroll_wheel_controller(w);
        return;
    }
    GtkEventController *existing = (GtkEventController *)g_object_get_data(G_OBJECT(w), "tepui-scroll-wheel-ctrl");
    if (existing) {
        tepui_scroll_wheel_closure *ec = (tepui_scroll_wheel_closure *)g_object_get_data(G_OBJECT(existing), "tepui-scroll-wheel-closure");
        if (ec) {
            ec->fn = fn;
            ec->ctx = ctx;
            return;
        }
        tepui_detach_scroll_wheel_controller(w);
    }
    GtkEventController *ctrl = gtk_event_controller_scroll_new(GTK_EVENT_CONTROLLER_SCROLL_BOTH_AXES);
    tepui_scroll_wheel_closure *c = (tepui_scroll_wheel_closure *)malloc(sizeof(tepui_scroll_wheel_closure));
    if (!c) {
        g_object_unref(ctrl);
        return;
    }
    c->fn = fn;
    c->ctx = ctx;
    g_object_set_data_full(G_OBJECT(ctrl), "tepui-scroll-wheel-closure", c, free);
    g_signal_connect(G_OBJECT(ctrl), "scroll", G_CALLBACK(tepui_on_scroll_wheel), c);
    gtk_widget_add_controller(w, ctrl);
    g_object_set_data(G_OBJECT(w), "tepui-scroll-wheel-ctrl", ctrl);
}

/* Two fingers that pinch and turn, together: `rotation` is in degrees, clockwise. */
typedef void (*tepui_zoom_fn)(void *ctx, int phase, double scale, double rotation, double startX, double startY);

typedef struct {
    tepui_zoom_fn fn;
    void *ctx;
    GtkGesture *zoom;
    GtkGesture *rotate;
    double startX;
    double startY;
    gboolean isActive;
    double scale;
    double rotation;
} tepui_zoom_closure;

static inline void tepui_zoom_report(tepui_zoom_closure *c, int phase) {
    if (!c->fn) return;
    GtkGesture *zoom = g_object_ref(c->zoom);
    c->fn(c->ctx, phase, c->scale, c->rotation, c->startX, c->startY);
    g_object_unref(zoom);
}

static inline void tepui_zoom_changed(tepui_zoom_closure *c, GtkGesture *g) {
    if (!c->isActive) {
        c->isActive = TRUE;
        c->scale = 1;
        c->rotation = 0;
        if (!gtk_gesture_is_active(g) || !gtk_gesture_get_bounding_box_center(g, &c->startX, &c->startY)) c->startX = c->startY = 0;
    }
}

static inline void tepui_on_zoom_scale_changed(GtkGestureZoom *g, double scale, gpointer user_data) {
    tepui_zoom_closure *c = (tepui_zoom_closure *)user_data;
    tepui_zoom_changed(c, GTK_GESTURE(g));
    c->scale = scale;
    tepui_zoom_report(c, 0);
}

static inline void tepui_on_angle_changed(GtkGestureRotate *g, double angle, double delta, gpointer user_data) {
    (void)angle;
    tepui_zoom_closure *c = (tepui_zoom_closure *)user_data;
    tepui_zoom_changed(c, GTK_GESTURE(g));
    double degrees = delta * 180 / G_PI;
    /* From 0 to 360, or below 0: a small turn back is one too, and a whole turn goes on. */
    while (degrees - c->rotation > 180) degrees -= 360;
    while (degrees - c->rotation < -180) degrees += 360;
    c->rotation = degrees;
    tepui_zoom_report(c, 0);
}

static inline void tepui_on_zoom_end(GtkGesture *g, GdkEventSequence *seq, gpointer user_data) {
    (void)seq;
    (void)g;
    tepui_zoom_closure *c = (tepui_zoom_closure *)user_data;
    if (!c->isActive) return;
    c->isActive = FALSE;
    tepui_zoom_report(c, 1);
}

/* For tests: two fingers that have turned this far. */
static inline void tepui_simulate_rotation(GtkWidget *w, double radians) {
    tepui_zoom_closure *c = (tepui_zoom_closure *)g_object_get_data(G_OBJECT(w), "tepui-zoom-closure");
    if (c) g_signal_emit_by_name(c->rotate, "angle-changed", radians, radians);
}

static inline void tepui_simulate_rotation_end(GtkWidget *w) {
    tepui_zoom_closure *c = (tepui_zoom_closure *)g_object_get_data(G_OBJECT(w), "tepui-zoom-closure");
    if (c) g_signal_emit_by_name(c->rotate, "end", NULL);
}

static inline void tepui_detach_zoom_gesture(GtkWidget *w) {
    if (!w) return;
    tepui_zoom_closure *c = (tepui_zoom_closure *)g_object_get_data(G_OBJECT(w), "tepui-zoom-closure");
    if (!c) return;
    c->fn = NULL;
    gtk_widget_remove_controller(w, GTK_EVENT_CONTROLLER(c->rotate));
    gtk_widget_remove_controller(w, GTK_EVENT_CONTROLLER(c->zoom));
    g_object_set_data(G_OBJECT(w), "tepui-zoom-closure", NULL);
}

static inline void tepui_attach_zoom_gesture(GtkWidget *w, tepui_zoom_fn fn, void *ctx) {
    if (!w) return;
    if (!fn) {
        tepui_detach_zoom_gesture(w);
        return;
    }
    tepui_zoom_closure *c = (tepui_zoom_closure *)g_object_get_data(G_OBJECT(w), "tepui-zoom-closure");
    if (c) {
        c->fn = fn;
        c->ctx = ctx;
        return;
    }
    c = g_new0(tepui_zoom_closure, 1);
    c->fn = fn;
    c->ctx = ctx;
    c->scale = 1;
    c->zoom = gtk_gesture_zoom_new();
    c->rotate = gtk_gesture_rotate_new();
    g_signal_connect(c->zoom, "scale-changed", G_CALLBACK(tepui_on_zoom_scale_changed), c);
    g_signal_connect(c->rotate, "angle-changed", G_CALLBACK(tepui_on_angle_changed), c);
    g_signal_connect(c->zoom, "end", G_CALLBACK(tepui_on_zoom_end), c);
    g_signal_connect(c->rotate, "end", G_CALLBACK(tepui_on_zoom_end), c);
    gtk_widget_add_controller(w, GTK_EVENT_CONTROLLER(c->zoom));
    gtk_widget_add_controller(w, GTK_EVENT_CONTROLLER(c->rotate));
    gtk_gesture_group(c->zoom, c->rotate);
    g_object_set_data_full(G_OBJECT(w), "tepui-zoom-closure", c, g_free);
}

typedef gboolean (*tepui_key_fn)(void *ctx, guint keyval, guint state);

/// Beside GDK's own bits of a key's state: it is held for so long that it repeats, or it was let go.
#define TEPUI_KEY_REPEATS (1u << 30)
#define TEPUI_KEY_UP (1u << 31)

/// GTK doesn't say that a key repeats. tepui_window_watch_modifiers remembers the last one of the window.
static inline gboolean tepui_key_repeats(GtkEventController *ctrl) {
    GtkWidget *w = gtk_event_controller_get_widget(ctrl);
    GtkRoot *root = w ? gtk_widget_get_root(w) : NULL;
    return root && g_object_get_data(G_OBJECT(root), "tepui-key-repeats") != NULL;
}

typedef struct {
    tepui_key_fn fn;
    void *ctx;
} tepui_key_closure;

static inline gboolean tepui_on_key_pressed(
    GtkEventControllerKey *ctrl,
    guint keyval,
    guint keycode,
    GdkModifierType state,
    gpointer user_data
) {
    (void)keycode;
    tepui_key_closure *c = (tepui_key_closure *)user_data;
    if (c && c->fn) {
        g_object_ref(ctrl);
        gboolean handled = c->fn(c->ctx, keyval, (guint)state | (tepui_key_repeats(GTK_EVENT_CONTROLLER(ctrl)) ? TEPUI_KEY_REPEATS : 0));
        g_object_unref(ctrl);
        return handled;
    }
    return FALSE;
}

/// For tests: presses Return in an entry.
static inline void tepui_entry_emit_activate(GtkWidget *entry) {
    if (entry) g_signal_emit_by_name(G_OBJECT(entry), "activate");
}

/// For tests: the window of a widget.
static inline GtkWidget *tepui_widget_root(GtkWidget *w) {
    GtkRoot *root = w ? gtk_widget_get_root(w) : NULL;
    return root ? GTK_WIDGET(root) : NULL;
}

/// For tests: holds these modifier keys in a window.
static inline void tepui_window_emit_modifiers(GtkWidget *w, guint state) {
    GtkRoot *root = w ? gtk_widget_get_root(w) : NULL;
    GObject *ctrl = root ? (GObject *)g_object_get_data(G_OBJECT(root), "tepui-modifiers") : NULL;
    gboolean handled = FALSE;
    if (ctrl) g_signal_emit_by_name(ctrl, "modifiers", (GdkModifierType)state, &handled);
}

typedef void (*tepui_modifiers_fn)(guint state);

static inline gboolean tepui_on_modifiers(GtkEventControllerKey *ctrl, GdkModifierType state, gpointer user_data) {
    (void)ctrl;
    ((tepui_modifiers_fn)user_data)((guint)state);
    return FALSE;
}

static inline void tepui_on_window_active(GObject *window, GParamSpec *pspec, gpointer user_data) {
    (void)pspec;
    // Keys that are let go while another window has the keyboard aren't told.
    if (gtk_window_is_active(GTK_WINDOW(window))) return;
    ((tepui_modifiers_fn)user_data)(0);
    g_object_set_data(window, "tepui-last-key", NULL);
}

static inline gboolean tepui_on_window_key(GtkEventControllerKey *ctrl, guint keyval, guint keycode, GdkModifierType state, gpointer window) {
    (void)ctrl; (void)keyval; (void)state;
    gpointer key = GUINT_TO_POINTER(keycode + 1);
    g_object_set_data(G_OBJECT(window), "tepui-key-repeats", g_object_get_data(G_OBJECT(window), "tepui-last-key") == key ? window : NULL);
    g_object_set_data(G_OBJECT(window), "tepui-last-key", key);
    return FALSE;
}

static inline void tepui_on_window_key_up(GtkEventControllerKey *ctrl, guint keyval, guint keycode, GdkModifierType state, gpointer window) {
    (void)ctrl; (void)keyval; (void)state;
    if (g_object_get_data(G_OBJECT(window), "tepui-last-key") == GUINT_TO_POINTER(keycode + 1)) g_object_set_data(G_OBJECT(window), "tepui-last-key", NULL);
}

/// Tells which modifier keys are held in a window, whenever that changes, and remembers the last key for tepui_key_repeats.
static inline void tepui_window_watch_modifiers(GtkWidget *window, tepui_modifiers_fn fn) {
    if (!window || g_object_get_data(G_OBJECT(window), "tepui-modifiers")) return;
    GtkEventController *ctrl = gtk_event_controller_key_new();
    gtk_event_controller_set_propagation_phase(ctrl, GTK_PHASE_CAPTURE);
    g_signal_connect(ctrl, "modifiers", G_CALLBACK(tepui_on_modifiers), (gpointer)fn);
    g_signal_connect(ctrl, "key-pressed", G_CALLBACK(tepui_on_window_key), window);
    g_signal_connect(ctrl, "key-released", G_CALLBACK(tepui_on_window_key_up), window);
    g_signal_connect(window, "notify::is-active", G_CALLBACK(tepui_on_window_active), (gpointer)fn);
    gtk_widget_add_controller(window, ctrl);
    g_object_set_data(G_OBJECT(window), "tepui-modifiers", ctrl);
}

static inline void tepui_on_key_released(GtkEventControllerKey *ctrl, guint keyval, guint keycode, GdkModifierType state, gpointer user_data) {
    (void)keycode;
    tepui_key_closure *c = (tepui_key_closure *)user_data;
    if (!c || !c->fn) return;
    g_object_ref(ctrl);
    c->fn(c->ctx, keyval, (guint)state | TEPUI_KEY_UP);
    g_object_unref(ctrl);
}

/// The character of a key, or 0 for one like Shift or F1.
static inline guint tepui_key_character(guint keyval) { return gdk_keyval_to_unicode(keyval); }

static inline void tepui_detach_key_controller(GtkWidget *w) {
    if (!w) return;
    GtkEventController *existing = (GtkEventController *)g_object_get_data(G_OBJECT(w), "tepui-key-ctrl");
    if (existing) {
        gtk_widget_remove_controller(w, existing);
        g_object_set_data(G_OBJECT(w), "tepui-key-ctrl", NULL);
    }
}

static inline void tepui_attach_key_controller(GtkWidget *w, tepui_key_fn fn, void *ctx) {
    if (!w) return;
    if (!fn) {
        tepui_detach_key_controller(w);
        return;
    }
    GtkEventController *existing = (GtkEventController *)g_object_get_data(G_OBJECT(w), "tepui-key-ctrl");
    if (existing) {
        tepui_key_closure *ec = (tepui_key_closure *)g_object_get_data(G_OBJECT(existing), "tepui-closure");
        if (ec) {
            ec->fn = fn;
            ec->ctx = ctx;
            return;
        }
        tepui_detach_key_controller(w);
    }
    GtkEventController *ctrl = gtk_event_controller_key_new();
    tepui_key_closure *c = (tepui_key_closure *)malloc(sizeof(tepui_key_closure));
    if (!c) {
        g_object_unref(ctrl);
        return;
    }
    c->fn = fn; c->ctx = ctx;
    g_object_set_data_full(G_OBJECT(ctrl), "tepui-closure", c, free);
    g_signal_connect(G_OBJECT(ctrl), "key-pressed", G_CALLBACK(tepui_on_key_pressed), c);
    g_signal_connect(G_OBJECT(ctrl), "key-released", G_CALLBACK(tepui_on_key_released), c);
    gtk_widget_add_controller(w, ctrl);
    g_object_set_data(G_OBJECT(w), "tepui-key-ctrl", ctrl);
}

static inline void tepui_detach_capture_key_controller(GtkWidget *w) {
    if (!w) return;
    GtkEventController *ctrl = (GtkEventController *)g_object_get_data(G_OBJECT(w), "tepui-capture-key-ctrl");
    if (ctrl) {
        gtk_widget_remove_controller(w, ctrl);
        g_object_set_data(G_OBJECT(w), "tepui-capture-key-ctrl", NULL);
    }
}

static inline void tepui_attach_capture_key_controller(GtkWidget *w, tepui_key_fn fn, void *ctx) {
    if (!w) return;
    if (!fn) {
        tepui_detach_capture_key_controller(w);
        return;
    }
    GtkEventController *existing = (GtkEventController *)g_object_get_data(G_OBJECT(w), "tepui-capture-key-ctrl");
    if (existing) {
        tepui_key_closure *ec = (tepui_key_closure *)g_object_get_data(G_OBJECT(existing), "tepui-closure");
        if (ec) {
            ec->fn = fn;
            ec->ctx = ctx;
            return;
        }
        tepui_detach_capture_key_controller(w);
    }
    GtkEventController *ctrl = gtk_event_controller_key_new();
    gtk_event_controller_set_propagation_phase(ctrl, GTK_PHASE_CAPTURE);
    tepui_key_closure *c = (tepui_key_closure *)malloc(sizeof(tepui_key_closure));
    if (!c) {
        g_object_unref(ctrl);
        return;
    }
    c->fn = fn; c->ctx = ctx;
    g_object_set_data_full(G_OBJECT(ctrl), "tepui-closure", c, free);
    g_signal_connect(G_OBJECT(ctrl), "key-pressed", G_CALLBACK(tepui_on_key_pressed), c);
    gtk_widget_add_controller(w, ctrl);
    g_object_set_data(G_OBJECT(w), "tepui-capture-key-ctrl", ctrl);
}

static inline gboolean tepui_simulate_key_press(GtkWidget *w, guint keyval, guint state) {
    if (!w) return FALSE;
    GtkEventController *ctrl = (GtkEventController *)g_object_get_data(G_OBJECT(w), "tepui-key-ctrl");
    if (!ctrl) return FALSE;
    gboolean handled = FALSE;
    g_signal_emit_by_name(G_OBJECT(ctrl), "key-pressed", keyval, (guint)0, (GdkModifierType)state, &handled);
    return handled;
}

/// For tests: a key in the window of a widget goes down or up, as the window and then the widget hear it.
static inline void tepui_simulate_window_key(GtkWidget *w, guint keyval, guint keycode, gboolean is_down) {
    GtkRoot *root = w ? gtk_widget_get_root(w) : NULL;
    GObject *window = root ? (GObject *)g_object_get_data(G_OBJECT(root), "tepui-modifiers") : NULL;
    GObject *own = w ? (GObject *)g_object_get_data(G_OBJECT(w), "tepui-key-ctrl") : NULL;
    gboolean handled = FALSE;
    for (int i = 0; i < 2; i++) {
        GObject *ctrl = i ? own : window;
        if (!ctrl) continue;
        if (is_down) g_signal_emit_by_name(ctrl, "key-pressed", keyval, keycode, (GdkModifierType)0, &handled);
        else g_signal_emit_by_name(ctrl, "key-released", keyval, keycode, (GdkModifierType)0);
    }
}

/// The text to drag, to be freed, or NULL not to drag.
typedef char *(*tepui_drag_begin_fn)(const char *payload, double x, double y);
typedef void (*tepui_drag_end_fn)(int accepted);
/// RGBA of the app's own picture, to be freed, or NULL for one of the view.
typedef unsigned char *(*tepui_drag_picture_fn)(double scale, int *width, int *height);

/// Takes the pixels.
static inline GdkPaintable *tepui_paintable_of_pixels(unsigned char *rgba, int width, int height, double scale) {
    GBytes *bytes = g_bytes_new_with_free_func(rgba, (gsize)width * height * 4, free, rgba);
    GdkTexture *texture = gdk_memory_texture_new(width, height, GDK_MEMORY_R8G8B8A8, bytes, (gsize)width * 4);
    g_bytes_unref(bytes);
    GtkSnapshot *snapshot = gtk_snapshot_new();
    graphene_size_t size = GRAPHENE_SIZE_INIT((float)(width / scale), (float)(height / scale));
    gtk_snapshot_append_texture(snapshot, texture, &GRAPHENE_RECT_INIT(0, 0, size.width, size.height));
    g_object_unref(texture);
    return gtk_snapshot_free_to_paintable(snapshot, &size);
}

static inline char *tepui_copy_text(const char *text) { return text ? strdup(text) : NULL; }

static inline GdkContentProvider *tepui_on_drag_prepare(GtkDragSource *src, double x, double y, gpointer user_data) {
    const char *payload = (const char *)user_data;
    if (!payload) return NULL;
    tepui_drag_begin_fn begin = (tepui_drag_begin_fn)g_object_get_data(G_OBJECT(src), "tepui-begin");
    char *text = begin ? begin(payload, x, y) : strdup(payload);
    if (!text) return NULL;
    g_object_set_data(G_OBJECT(src), "tepui-cancelled", NULL);
    GtkWidget *widget = gtk_event_controller_get_widget(GTK_EVENT_CONTROLLER(src));
    tepui_drag_picture_fn draw = (tepui_drag_picture_fn)g_object_get_data(G_OBJECT(src), "tepui-picture");
    int width = 0, height = 0;
    double scale = gtk_widget_get_scale_factor(widget);
    unsigned char *rgba = draw ? draw(scale, &width, &height) : NULL;
    GdkPaintable *picture = rgba ? tepui_paintable_of_pixels(rgba, width, height, scale) : gtk_widget_paintable_new(widget);
    if (picture) {
        // The app's own picture is around the pointer.
        gtk_drag_source_set_icon(src, picture, rgba ? (int)(width / scale / 2) : (int)x, rgba ? (int)(height / scale / 2) : (int)y);
        g_object_unref(picture);
    }
    GdkContentProvider *content = gdk_content_provider_new_typed(G_TYPE_STRING, text);
    free(text);
    return content;
}

static inline gboolean tepui_on_item_drag_cancel(GtkDragSource *src, GdkDrag *drag, GdkDragCancelReason reason, gpointer user_data) {
    (void)drag; (void)reason; (void)user_data;
    g_object_set_data(G_OBJECT(src), "tepui-cancelled", GINT_TO_POINTER(1));
    return FALSE;
}

static inline void tepui_on_item_drag_end(GtkDragSource *src, GdkDrag *drag, gboolean delete_data, gpointer user_data) {
    (void)drag; (void)delete_data; (void)user_data;
    tepui_drag_end_fn end = (tepui_drag_end_fn)g_object_get_data(G_OBJECT(src), "tepui-end");
    if (end) end(g_object_get_data(G_OBJECT(src), "tepui-cancelled") ? 0 : 1);
}

static inline void tepui_free_str_closure(gpointer data, GClosure *closure) {
    (void)closure;
    free(data);
}

static inline void tepui_detach_drag_source(GtkWidget *w) {
    if (!w) return;
    GtkEventController *existing = (GtkEventController *)g_object_get_data(G_OBJECT(w), "tepui-drag-source");
    if (existing) {
        gtk_widget_remove_controller(w, existing);
        g_object_set_data(G_OBJECT(w), "tepui-drag-source", NULL);
        g_object_set_data(G_OBJECT(w), "tepui-drag-payload", NULL);
    }
}

static inline void tepui_attach_drag_source(
    GtkWidget *w, const char *payload, tepui_drag_begin_fn begin, tepui_drag_picture_fn picture, tepui_drag_end_fn end
) {
    if (!w) return;
    const char *old = (const char *)g_object_get_data(G_OBJECT(w), "tepui-drag-payload");
    if (old && payload && strcmp(old, payload) == 0) return;
    tepui_detach_drag_source(w);
    if (!payload || payload[0] == '\0') return;
    GtkDragSource *src = gtk_drag_source_new();
    gtk_drag_source_set_actions(src, GDK_ACTION_COPY);
    char *copy = strdup(payload);
    g_signal_connect_data(G_OBJECT(src), "prepare", G_CALLBACK(tepui_on_drag_prepare), copy, tepui_free_str_closure, (GConnectFlags)0);
    g_object_set_data(G_OBJECT(src), "tepui-begin", (gpointer)begin);
    g_object_set_data(G_OBJECT(src), "tepui-picture", (gpointer)picture);
    g_object_set_data(G_OBJECT(src), "tepui-end", (gpointer)end);
    g_signal_connect(G_OBJECT(src), "drag-cancel", G_CALLBACK(tepui_on_item_drag_cancel), NULL);
    g_signal_connect(G_OBJECT(src), "drag-end", G_CALLBACK(tepui_on_item_drag_end), NULL);
    gtk_widget_add_controller(w, GTK_EVENT_CONTROLLER(src));
    g_object_set_data(G_OBJECT(w), "tepui-drag-source", src);
    g_object_set_data_full(G_OBJECT(w), "tepui-drag-payload", g_strdup(payload), g_free);
}

static inline const char *tepui_get_drag_payload(GtkWidget *w) {
    if (!w) return "";
    const char *s = (const char *)g_object_get_data(G_OBJECT(w), "tepui-drag-payload");
    return s ? s : "";
}

typedef gboolean (*tepui_drop_fn)(void *ctx, const char *payload);

/// Whether the view would take the drop there.
typedef gboolean (*tepui_drop_move_fn)(void *ctx, double x, double y);

typedef struct {
    tepui_drop_fn drop_fn;
    tepui_drop_move_fn move_fn;
    tepui_bool_fn hover_fn;
    void *ctx;
} tepui_drop_closure;

static inline GdkDragAction tepui_on_drop_enter(GtkDropTarget *t, double x, double y, gpointer user_data) {
    GtkWidget *w = gtk_event_controller_get_widget(GTK_EVENT_CONTROLLER(t));
    if (w) tepui_widget_set_event_point(w, x, y);
    tepui_drop_closure *c = (tepui_drop_closure *)user_data;
    if (c && c->hover_fn) c->hover_fn(c->ctx, TRUE);
    return !c || !c->move_fn || c->move_fn(c->ctx, x, y) ? GDK_ACTION_COPY : 0;
}

static inline GdkDragAction tepui_on_drop_motion(GtkDropTarget *t, double x, double y, gpointer user_data) {
    (void)t;
    tepui_drop_closure *c = (tepui_drop_closure *)user_data;
    return !c || !c->move_fn || c->move_fn(c->ctx, x, y) ? GDK_ACTION_COPY : 0;
}

static inline void tepui_on_drop_leave(GtkDropTarget *t, gpointer user_data) {
    (void)t;
    tepui_drop_closure *c = (tepui_drop_closure *)user_data;
    if (c && c->hover_fn) c->hover_fn(c->ctx, FALSE);
}

static inline gboolean tepui_on_drop_received(GtkDropTarget *t, const GValue *value, double x, double y, gpointer user_data) {
    GtkWidget *w = gtk_event_controller_get_widget(GTK_EVENT_CONTROLLER(t));
    if (w) tepui_widget_set_event_point(w, x, y);
    tepui_drop_closure *c = (tepui_drop_closure *)user_data;
    gboolean taken = FALSE;
    if (c && c->drop_fn && value && G_VALUE_HOLDS_STRING(value)) {
        const char *str = g_value_get_string(value);
        // What it does may take the view away.
        g_object_ref(t);
        taken = c->drop_fn(c->ctx, str ? str : "");
        c = gtk_event_controller_get_widget(GTK_EVENT_CONTROLLER(t)) ? c : NULL;
        g_object_unref(t);
    }
    if (c && c->hover_fn) c->hover_fn(c->ctx, FALSE);
    return taken;
}

static inline void tepui_detach_drop_target(GtkWidget *w) {
    if (!w) return;
    GtkEventController *existing = (GtkEventController *)g_object_get_data(G_OBJECT(w), "tepui-drop-target");
    if (existing) {
        gtk_widget_remove_controller(w, existing);
        g_object_set_data(G_OBJECT(w), "tepui-drop-target", NULL);
        g_object_set_data(G_OBJECT(w), "tepui-drop-closure", NULL);
    }
}

static inline void tepui_attach_drop_target(GtkWidget *w, tepui_drop_fn drop_fn, tepui_drop_move_fn move_fn, tepui_bool_fn hover_fn, void *ctx) {
    if (!w) return;
    if (!drop_fn && !hover_fn) {
        tepui_detach_drop_target(w);
        return;
    }
    GtkEventController *existing = (GtkEventController *)g_object_get_data(G_OBJECT(w), "tepui-drop-target");
    if (existing) {
        tepui_drop_closure *ec = (tepui_drop_closure *)g_object_get_data(G_OBJECT(w), "tepui-drop-closure");
        if (ec) {
            ec->drop_fn = drop_fn;
            ec->move_fn = move_fn;
            ec->hover_fn = hover_fn;
            ec->ctx = ctx;
            return;
        }
        tepui_detach_drop_target(w);
    }
    GtkDropTarget *target = gtk_drop_target_new(G_TYPE_STRING, GDK_ACTION_COPY);
    tepui_drop_closure *c = (tepui_drop_closure *)malloc(sizeof(tepui_drop_closure));
    if (!c) {
        g_object_unref(target);
        return;
    }
    c->drop_fn = drop_fn;
    c->move_fn = move_fn;
    c->hover_fn = hover_fn;
    c->ctx = ctx;
    g_signal_connect(G_OBJECT(target), "enter", G_CALLBACK(tepui_on_drop_enter), c);
    g_signal_connect(G_OBJECT(target), "motion", G_CALLBACK(tepui_on_drop_motion), c);
    g_signal_connect(G_OBJECT(target), "leave", G_CALLBACK(tepui_on_drop_leave), c);
    g_signal_connect(G_OBJECT(target), "drop", G_CALLBACK(tepui_on_drop_received), c);
    gtk_widget_add_controller(w, GTK_EVENT_CONTROLLER(target));
    g_object_set_data(G_OBJECT(w), "tepui-drop-target", target);
    g_object_set_data_full(G_OBJECT(w), "tepui-drop-closure", c, free);
}

static inline GtkWidget *tepui_movable_content(gpointer controller) {
    GtkWidget *row = gtk_event_controller_get_widget(GTK_EVENT_CONTROLLER(controller));
    return row ? gtk_list_box_row_get_child(GTK_LIST_BOX_ROW(row)) : NULL;
}

static inline GdkContentProvider *tepui_on_row_drag_prepare(GtkDragSource *src, double x, double y, gpointer user_data) {
    GtkWidget *content = tepui_movable_content(src);
    return content ? tepui_on_drag_prepare(src, x, y, g_object_get_data(G_OBJECT(content), "tepui-drag-payload")) : NULL;
}

static inline gboolean tepui_on_row_drop(GtkDropTarget *t, const GValue *value, double x, double y, gpointer user_data) {
    GtkWidget *content = tepui_movable_content(t);
    tepui_drop_closure *c = content ? (tepui_drop_closure *)g_object_get_data(G_OBJECT(content), "tepui-drop-closure") : NULL;
    if (!c || !c->drop_fn || !G_VALUE_HOLDS_STRING(value)) return FALSE;
    graphene_point_t inside, point = GRAPHENE_POINT_INIT((float)x, (float)y);
    if (gtk_widget_compute_point(gtk_widget_get_parent(content), content, &point, &inside)) {
        tepui_widget_set_event_point(content, inside.x, inside.y);
    }
    const char *text = g_value_get_string(value);
    return c->drop_fn(c->ctx, text ? text : "");
}

/// All of a list's row takes part in moving, or only takes drops, and not only what is in it.
static inline void tepui_row_sync_movable(GtkWidget *content, gboolean is_movable, gboolean takes_drops) {
    GtkWidget *row = content ? gtk_widget_get_parent(content) : NULL;
    if (!row || !GTK_IS_LIST_BOX_ROW(row)) return;
    GtkEventController *source = (GtkEventController *)g_object_get_data(G_OBJECT(row), "tepui-row-source");
    GtkEventController *target = (GtkEventController *)g_object_get_data(G_OBJECT(row), "tepui-row-target");
    if (is_movable && !source) {
        source = GTK_EVENT_CONTROLLER(gtk_drag_source_new());
        g_signal_connect(source, "prepare", G_CALLBACK(tepui_on_row_drag_prepare), NULL);
        gtk_widget_add_controller(row, source);
    } else if (!is_movable && source) {
        gtk_widget_remove_controller(row, source);
        source = NULL;
    }
    takes_drops = takes_drops || is_movable;
    if (takes_drops && !target) {
        target = GTK_EVENT_CONTROLLER(gtk_drop_target_new(G_TYPE_STRING, GDK_ACTION_COPY));
        g_signal_connect(target, "drop", G_CALLBACK(tepui_on_row_drop), NULL);
        gtk_widget_add_controller(row, target);
    } else if (!takes_drops && target) {
        gtk_widget_remove_controller(row, target);
        target = NULL;
    }
    g_object_set_data(G_OBJECT(row), "tepui-row-source", source);
    g_object_set_data(G_OBJECT(row), "tepui-row-target", target);
    const char *names[] = { "tepui-drag-source", "tepui-drop-target" };
    for (int i = 0; i < 2; i++) {
        GtkEventController *own = (GtkEventController *)g_object_get_data(G_OBJECT(content), names[i]);
        if (own) gtk_event_controller_set_propagation_phase(own, (i ? takes_drops : is_movable) ? GTK_PHASE_NONE : GTK_PHASE_BUBBLE);
    }
}

static inline gboolean tepui_has_drop_target(GtkWidget *w) {
    return (w && g_object_get_data(G_OBJECT(w), "tepui-drop-target") != NULL) ? TRUE : FALSE;
}

// MARK: - Richer Cairo Canvas Helpers

static inline void tepui_cairo_rounded_rect(cairo_t *cr, double x, double y, double w, double h, double rx, double ry) {
    double r = rx < ry ? rx : ry;
    if (r > w / 2.0) r = w / 2.0;
    if (r > h / 2.0) r = h / 2.0;
    if (r <= 0.0) {
        cairo_rectangle(cr, x, y, w, h);
        return;
    }
    const double deg = G_PI / 180.0;
    cairo_new_sub_path(cr);
    cairo_arc(cr, x + w - r, y + r, r, -90.0 * deg, 0.0 * deg);
    cairo_arc(cr, x + w - r, y + h - r, r, 0.0 * deg, 90.0 * deg);
    cairo_arc(cr, x + r, y + h - r, r, 90.0 * deg, 180.0 * deg);
    cairo_arc(cr, x + r, y + r, r, 180.0 * deg, 270.0 * deg);
    cairo_close_path(cr);
}

static inline void tepui_cairo_ellipse(cairo_t *cr, double x, double y, double w, double h) {
    if (w <= 0.0 || h <= 0.0) return;
    cairo_save(cr);
    cairo_translate(cr, x + w / 2.0, y + h / 2.0);
    cairo_scale(cr, w / 2.0, h / 2.0);
    cairo_arc(cr, 0.0, 0.0, 1.0, 0.0, 2.0 * G_PI);
    cairo_restore(cr);
}

static inline void tepui_cairo_curve_to(cairo_t *cr, double c1x, double c1y, double c2x, double c2y, double ex, double ey) {
    cairo_curve_to(cr, c1x, c1y, c2x, c2y, ex, ey);
}

static inline void tepui_cairo_draw_text(cairo_t *cr, const char *text, double x, double y, double font_size) {
    if (!cr || !text) return;
    cairo_save(cr);
    cairo_select_font_face(cr, "sans-serif", CAIRO_FONT_SLANT_NORMAL, CAIRO_FONT_WEIGHT_NORMAL);
    cairo_set_font_size(cr, font_size > 0 ? font_size : 14.0);
    cairo_move_to(cr, x, y + (font_size > 0 ? font_size : 14.0));
    cairo_show_text(cr, text);
    cairo_restore(cr);
}

static inline void tepui_cairo_save_state(cairo_t *cr) {
    if (cr) cairo_save(cr);
}

static inline void tepui_cairo_restore_state(cairo_t *cr) {
    if (cr) cairo_restore(cr);
}

static inline void tepui_cairo_translate_xy(cairo_t *cr, double x, double y) {
    if (cr) cairo_translate(cr, x, y);
}

static inline void tepui_cairo_rotate_rad(cairo_t *cr, double radians) {
    if (cr) cairo_rotate(cr, radians);
}

static inline void tepui_cairo_scale_xy(cairo_t *cr, double x, double y) {
    if (cr) cairo_scale(cr, x, y);
}

static inline void tepui_cairo_fill_linear_grad(
    cairo_t *cr,
    double x0, double y0, double x1, double y1,
    const double *offsets, const double *r, const double *g, const double *b, const double *a,
    int count
) {
    if (!cr || count <= 0) return;
    cairo_pattern_t *pat = cairo_pattern_create_linear(x0, y0, x1, y1);
    for (int i = 0; i < count; i++) {
        cairo_pattern_add_color_stop_rgba(pat, offsets[i], r[i], g[i], b[i], a[i]);
    }
    cairo_set_source(cr, pat);
    cairo_fill(cr);
    cairo_pattern_destroy(pat);
}

static inline void tepui_cairo_fill_radial_grad(
    cairo_t *cr,
    double cx, double cy, double r0, double r1,
    const double *offsets, const double *r, const double *g, const double *b, const double *a,
    int count
) {
    if (!cr || count <= 0) return;
    cairo_pattern_t *pat = cairo_pattern_create_radial(cx, cy, r0, cx, cy, r1);
    for (int i = 0; i < count; i++) {
        cairo_pattern_add_color_stop_rgba(pat, offsets[i], r[i], g[i], b[i], a[i]);
    }
    cairo_set_source(cr, pat);
    cairo_fill(cr);
    cairo_pattern_destroy(pat);
}

static inline void tepui_gradient_color(
    cairo_t *cr, double at, const double *offsets, const double *r, const double *g, const double *b, const double *a, int count
) {
    int i = 0;
    while (i < count - 1 && at > offsets[i + 1]) i++;
    if (i >= count - 1 || at <= offsets[0]) {
        int only = at <= offsets[0] ? 0 : count - 1;
        cairo_set_source_rgba(cr, r[only], g[only], b[only], a[only]);
        return;
    }
    double span = offsets[i + 1] - offsets[i], t = span > 0 ? (at - offsets[i]) / span : 1;
    cairo_set_source_rgba(cr, r[i] + (r[i + 1] - r[i]) * t, g[i] + (g[i + 1] - g[i]) * t, b[i] + (b[i + 1] - b[i]) * t, a[i] + (a[i + 1] - a[i]) * t);
}

/// Makes a gradient what the next fill or stroke draws with. Keeps the path. Kinds: 1 linear from
/// (x0, y0) to (x1, y1), 2 radial around (x0, y0), 3 angular around it from `angle`.
static inline void tepui_cairo_set_gradient(
    cairo_t *cr, int kind, double x0, double y0, double x1, double y1, double radius, double y_scale, double angle,
    const double *offsets, const double *r, const double *g, const double *b, const double *a, int count
) {
    if (!cr || count <= 0) return;
    if (kind == 3) {
        // Cairo has no angular gradients: one wedge for each degree, as a picture to draw with.
        cairo_path_t *path = cairo_copy_path(cr);
        double left, top, right, bottom;
        cairo_clip_extents(cr, &left, &top, &right, &bottom);
        double reach = fabs(left) + fabs(top) + fabs(right) + fabs(bottom) + fabs(x0) + fabs(y0) + 1;
        cairo_push_group(cr);
        cairo_set_antialias(cr, CAIRO_ANTIALIAS_NONE);
        for (int i = 0; i < 360; i++) {
            double from = angle + i * G_PI / 180, to = angle + (i + 1) * G_PI / 180;
            tepui_gradient_color(cr, (i + 0.5) / 360, offsets, r, g, b, a, count);
            cairo_new_path(cr);
            cairo_move_to(cr, x0, y0);
            cairo_line_to(cr, x0 + cos(from) * reach, y0 + sin(from) * reach);
            cairo_line_to(cr, x0 + cos(to) * reach, y0 + sin(to) * reach);
            cairo_close_path(cr);
            cairo_fill(cr);
        }
        cairo_pop_group_to_source(cr);
        cairo_new_path(cr);
        cairo_append_path(cr, path);
        cairo_path_destroy(path);
        return;
    }
    cairo_pattern_t *pat = kind == 1 ? cairo_pattern_create_linear(x0, y0, x1, y1) : cairo_pattern_create_radial(x0, y0, 0, x0, y0, radius);
    if (kind == 2 && y_scale > 0 && y_scale != 1) {
        cairo_matrix_t matrix;
        cairo_matrix_init(&matrix, 1, 0, 0, 1 / y_scale, 0, y0 - y0 / y_scale);
        cairo_pattern_set_matrix(pat, &matrix);
    }
    for (int i = 0; i < count; i++) cairo_pattern_add_color_stop_rgba(pat, offsets[i], r[i], g[i], b[i], a[i]);
    cairo_set_source(cr, pat);
    cairo_pattern_destroy(pat);
}

/// Colors over a mesh: `corners` are those of its cells, and a corner at `i` of a row or column is mixed from
/// the color at `from[i]` and the next one, by `part[i]`. `colors` has four numbers for each.
static inline void tepui_cairo_paint_mesh(
    cairo_t *cr, int columns, int rows, int across, int down, const double *corners, const int *from, const double *part, const double *colors
) {
    if (!cr || across < 2 || down < 2) return;
    double *mixed = g_new(double, (gsize)(across * down * 4));
    for (int y = 0; y < down; y++) for (int x = 0; x < across; x++) {
        int c0 = from[x], c1 = MIN(c0 + 1, columns - 1), r0 = from[y], r1 = MIN(r0 + 1, rows - 1);
        for (int i = 0; i < 4; i++) {
            double top = colors[(r0 * columns + c0) * 4 + i] * (1 - part[x]) + colors[(r0 * columns + c1) * 4 + i] * part[x];
            double bottom = colors[(r1 * columns + c0) * 4 + i] * (1 - part[x]) + colors[(r1 * columns + c1) * 4 + i] * part[x];
            mixed[(y * across + x) * 4 + i] = top * (1 - part[y]) + bottom * part[y];
        }
    }
    cairo_pattern_t *mesh = cairo_pattern_create_mesh();
    for (int y = 0; y < down - 1; y++) for (int x = 0; x < across - 1; x++) {
        int at[4] = { y * across + x, y * across + x + 1, (y + 1) * across + x + 1, (y + 1) * across + x };
        cairo_mesh_pattern_begin_patch(mesh);
        cairo_mesh_pattern_move_to(mesh, corners[at[0] * 2], corners[at[0] * 2 + 1]);
        for (int i = 1; i < 4; i++) cairo_mesh_pattern_line_to(mesh, corners[at[i] * 2], corners[at[i] * 2 + 1]);
        for (int i = 0; i < 4; i++) {
            double *color = mixed + at[i] * 4;
            cairo_mesh_pattern_set_corner_color_rgba(mesh, (guint)i, color[0], color[1], color[2], color[3]);
        }
        cairo_mesh_pattern_end_patch(mesh);
    }
    cairo_save(cr);
    cairo_set_source(cr, mesh);
    cairo_paint(cr);
    cairo_restore(cr);
    cairo_pattern_destroy(mesh);
    g_free(mixed);
}

static inline void tepui_cairo_set_even_odd(cairo_t *cr, int even_odd) {
    if (cr) cairo_set_fill_rule(cr, even_odd ? CAIRO_FILL_RULE_EVEN_ODD : CAIRO_FILL_RULE_WINDING);
}

static inline cairo_surface_t *tepui_cairo_surface_from_pixbuf(GdkPixbuf *pixbuf) {
    if (!pixbuf) return NULL;
    int width = gdk_pixbuf_get_width(pixbuf);
    int height = gdk_pixbuf_get_height(pixbuf);
    int n_channels = gdk_pixbuf_get_n_channels(pixbuf);
    int src_stride = gdk_pixbuf_get_rowstride(pixbuf);
    const guchar *src = gdk_pixbuf_read_pixels(pixbuf);
    if (!src || width <= 0 || height <= 0 || (n_channels != 3 && n_channels != 4)) return NULL;

    cairo_surface_t *surface = cairo_image_surface_create(CAIRO_FORMAT_ARGB32, width, height);
    if (cairo_surface_status(surface) != CAIRO_STATUS_SUCCESS) {
        cairo_surface_destroy(surface);
        return NULL;
    }
    unsigned char *dst = cairo_image_surface_get_data(surface);
    int dst_stride = cairo_image_surface_get_stride(surface);
    for (int y = 0; y < height; y++) {
        const guchar *srow = src + y * src_stride;
        uint32_t *drow = (uint32_t *)(dst + y * dst_stride);
        for (int x = 0; x < width; x++) {
            uint32_t r = srow[x * n_channels + 0];
            uint32_t g = srow[x * n_channels + 1];
            uint32_t b = srow[x * n_channels + 2];
            uint32_t a = (n_channels == 4) ? srow[x * n_channels + 3] : 255u;
            uint32_t pr = (r * a + 127u) / 255u;
            uint32_t pg = (g * a + 127u) / 255u;
            uint32_t pb = (b * a + 127u) / 255u;
            drow[x] = (a << 24) | (pr << 16) | (pg << 8) | pb;
        }
    }
    cairo_surface_mark_dirty(surface);
    return surface;
}

/// Fills `width` x `height`, or has the image's own size when they are 0. The anchor is the part of
/// the image, from 0 to 1, that is at the point.
/// The pixels of an image file, kept for the next time that it is drawn at this size. The caller releases them.
static inline cairo_surface_t *tepui_image_file_surface(const char *path, int width, int height) {
    static GHashTable *kept = NULL;
    static gsize kept_bytes = 0;
    GStatBuf file;
    if (g_stat(path, &file) != 0) return NULL;
    char *key = g_strdup_printf("%d %d %" G_GINT64_FORMAT " %" G_GINT64_FORMAT " %s", width, height, (gint64)file.st_mtime, (gint64)file.st_size, path);
    if (!kept) kept = g_hash_table_new_full(g_str_hash, g_str_equal, g_free, (GDestroyNotify)cairo_surface_destroy);
    cairo_surface_t *surface = (cairo_surface_t *)g_hash_table_lookup(kept, key);
    if (surface) {
        g_free(key);
        return cairo_surface_reference(surface);
    }
    GdkPixbuf *pixbuf = width > 0 && height > 0
        ? gdk_pixbuf_new_from_file_at_scale(path, width, height, FALSE, NULL) : gdk_pixbuf_new_from_file(path, NULL);
    if (pixbuf) {
        surface = tepui_cairo_surface_from_pixbuf(pixbuf);
        g_object_unref(pixbuf);
    }
    if (!surface) {
        g_free(key);
        return NULL;
    }
    gsize bytes = (gsize)cairo_image_surface_get_stride(surface) * (gsize)cairo_image_surface_get_height(surface);
    if (kept_bytes + bytes > 64 * 1024 * 1024) {
        g_hash_table_remove_all(kept);
        kept_bytes = 0;
    }
    if (bytes > 32 * 1024 * 1024) {
        g_free(key);
        return surface;
    }
    kept_bytes += bytes;
    g_hash_table_insert(kept, key, cairo_surface_reference(surface));
    return surface;
}

static inline void tepui_cairo_draw_image_file(
    cairo_t *cr, const char *path, double x, double y, double width, double height, double anchor_x, double anchor_y
) {
    if (!cr || !path || path[0] == '\0') return;
    double scale = tepui_display_scale();
    if (scale < 1) scale = 1;
    // As sharp as it is shown, in steps: a canvas that grows doesn't read it again each time.
    cairo_matrix_t matrix;
    cairo_get_matrix(cr, &matrix);
    double shown = MAX(hypot(matrix.xx, matrix.yx), hypot(matrix.xy, matrix.yy));
    for (int step = 0; step < 3 && shown > 1.01; step++, shown /= 2) scale *= 2;
    gboolean is_sized = width >= 0.5 && height >= 0.5;
    while (is_sized && scale > 1 && MAX(width, height) * scale > 8192) scale /= 2;
    cairo_surface_t *surface = tepui_image_file_surface(
        path, is_sized ? (int)(width * scale + 0.5) : 0, is_sized ? (int)(height * scale + 0.5) : 0
    );
    if (!surface) return;
    double pixels_x = cairo_image_surface_get_width(surface), pixels_y = cairo_image_surface_get_height(surface);
    if (width < 0.5 || height < 0.5) { width = pixels_x; height = pixels_y; }
    cairo_save(cr);
    cairo_translate(cr, x - anchor_x * width, y - anchor_y * height);
    cairo_scale(cr, width / pixels_x, height / pixels_y);
    cairo_set_source_surface(cr, surface, 0.0, 0.0);
    cairo_paint(cr);
    cairo_restore(cr);
    cairo_surface_destroy(surface);
}

/// The center of `w` in `ancestor`, and the widget there that a click would go to. For tests.
static inline GtkWidget *tepui_test_pick_center(GtkWidget *w, GtkWidget *ancestor, double *x, double *y) {
    if (!w || !ancestor) return NULL;
    graphene_point_t center = GRAPHENE_POINT_INIT(gtk_widget_get_width(w) / 2.0f, gtk_widget_get_height(w) / 2.0f);
    graphene_point_t point;
    if (!gtk_widget_compute_point(w, ancestor, &center, &point)) return NULL;
    *x = point.x;
    *y = point.y;
    return gtk_widget_pick(ancestor, point.x, point.y, GTK_PICK_DEFAULT);
}

static inline void tepui_widget_set_overflow_hidden(GtkWidget *w, gboolean hidden) {
    if (!w) return;
    gtk_widget_set_overflow(w, hidden ? GTK_OVERFLOW_HIDDEN : GTK_OVERFLOW_VISIBLE);
}

static inline gboolean tepui_widget_get_overflow_hidden(GtkWidget *w) {
    if (!w) return FALSE;
    return gtk_widget_get_overflow(w) == GTK_OVERFLOW_HIDDEN ? TRUE : FALSE;
}

// MARK: - Live Conformance Harness Helpers (AdwWindow, Bounds, Tree Walk, PNG Snapshot)

static inline GtkWidget *tepui_harness_window_new(const char *title, int width, int height) {
    adw_init();
    GtkSettings *settings = gtk_settings_get_default();
    if (settings) {
        g_object_set(settings, "gtk-enable-animations", FALSE, NULL);
    }
    GtkWidget *win = adw_window_new();
    if (!win) return NULL;
    gtk_window_set_title(GTK_WINDOW(win), title ? title : "TepUI GTK4 Harness");
    gtk_window_set_default_size(GTK_WINDOW(win), width > 0 ? width : 900, height > 0 ? height : 700);
    return win;
}

static inline void tepui_harness_window_set_content(GtkWidget *win, GtkWidget *content) {
    if (!win || !ADW_IS_WINDOW(win)) return;
    if (content) {
        tepui_detach_from_parent(content);
    }
    adw_window_set_content(ADW_WINDOW(win), content);
}

static inline void tepui_harness_pump(int ticks) {
    for (int i = 0; i < ticks; i++) {
        while (g_main_context_pending(NULL)) {
            g_main_context_iteration(NULL, FALSE);
        }
        g_usleep(3000);
    }
    while (g_main_context_pending(NULL)) {
        g_main_context_iteration(NULL, FALSE);
    }
}

static inline gboolean tepui_harness_window_present_and_pump(GtkWidget *win, int max_ticks) {
    if (!win || !GTK_IS_WINDOW(win)) return FALSE;
    gtk_window_present(GTK_WINDOW(win));
    gboolean allocated = FALSE;
    for (int i = 0; i < max_ticks; i++) {
        while (g_main_context_pending(NULL)) {
            g_main_context_iteration(NULL, FALSE);
        }
        if (gtk_widget_get_realized(win) &&
            gtk_widget_get_width(win) > 0 &&
            gtk_widget_get_height(win) > 0) {
            allocated = TRUE;
            if (i >= 6) break;
        }
        g_usleep(5000);
    }
    tepui_harness_pump(6);
    return allocated;
}

static inline void tepui_harness_window_destroy(GtkWidget *win) {
    if (!win) return;
    if (ADW_IS_WINDOW(win)) {
        adw_window_set_content(ADW_WINDOW(win), NULL);
    }
    if (GTK_IS_WINDOW(win)) {
        gtk_window_destroy(GTK_WINDOW(win));
    }
    tepui_harness_pump(4);
}

static inline gboolean tepui_widget_compute_bounds_in(
    GtkWidget *widget,
    GtkWidget *relative_to,
    double *out_x,
    double *out_y,
    double *out_w,
    double *out_h
) {
    if (!widget || !relative_to) return FALSE;
    graphene_rect_t rect;
    if (!gtk_widget_compute_bounds(widget, relative_to, &rect)) {
        return FALSE;
    }
    if (out_x) *out_x = (double)rect.origin.x;
    if (out_y) *out_y = (double)rect.origin.y;
    if (out_w) *out_w = (double)rect.size.width;
    if (out_h) *out_h = (double)rect.size.height;
    return TRUE;
}

/// A picture of the widget as it looks now, or NULL.
static inline cairo_surface_t *tepui_harness_picture(GtkWidget *widget) {
    if (!widget) return NULL;
    int w = gtk_widget_get_width(widget);
    int h = gtk_widget_get_height(widget);
    if (w <= 0 || h <= 0) return NULL;

    GdkPaintable *paintable = gtk_widget_paintable_new(widget);
    if (!paintable) return NULL;
    GtkSnapshot *snapshot = gtk_snapshot_new();
    gdk_paintable_snapshot(paintable, snapshot, (double)w, (double)h);
    GskRenderNode *node = gtk_snapshot_free_to_node(snapshot);
    g_object_unref(paintable);

    cairo_surface_t *surface = cairo_image_surface_create(CAIRO_FORMAT_ARGB32, w, h);
    cairo_t *cr = cairo_create(surface);
    if (tepui_adw_style_manager_get_dark()) {
        cairo_set_source_rgb(cr, 0.14, 0.14, 0.15);
    } else {
        cairo_set_source_rgb(cr, 0.98, 0.98, 0.98);
    }
    cairo_paint(cr);
    if (node) {
        gsk_render_node_draw(node, cr);
        gsk_render_node_unref(node);
    }
    cairo_destroy(cr);
    cairo_surface_flush(surface);
    return surface;
}

static inline gboolean tepui_harness_snapshot_png(GtkWidget *widget, const char *path) {
    cairo_surface_t *surface = path ? tepui_harness_picture(widget) : NULL;
    if (!surface) return FALSE;
    cairo_status_t st = cairo_surface_write_to_png(surface, path);
    cairo_surface_destroy(surface);
    return st == CAIRO_STATUS_SUCCESS ? TRUE : FALSE;
}

/// The color, 0xRRGGBB, at a place in the widget given as fractions of its size; -1 if it isn't shown.
static inline int tepui_harness_color_at(GtkWidget *widget, double x, double y) {
    cairo_surface_t *surface = tepui_harness_picture(widget);
    if (!surface) return -1;
    int px = CLAMP((int)(x * cairo_image_surface_get_width(surface)), 0, cairo_image_surface_get_width(surface) - 1);
    int py = CLAMP((int)(y * cairo_image_surface_get_height(surface)), 0, cairo_image_surface_get_height(surface) - 1);
    unsigned char *row = cairo_image_surface_get_data(surface) + py * cairo_image_surface_get_stride(surface);
    int color = (int)(((guint32 *)(void *)row)[px] & 0xFFFFFF);
    cairo_surface_destroy(surface);
    return color;
}

static inline GtkWidget *tepui_widget_first_child(GtkWidget *w) {
    return w ? gtk_widget_get_first_child(w) : NULL;
}

static inline GtkWidget *tepui_widget_next_sibling(GtkWidget *w) {
    return w ? gtk_widget_get_next_sibling(w) : NULL;
}

static inline gboolean tepui_widget_is_visible_live(GtkWidget *w) {
    return (w && gtk_widget_get_visible(w)) ? TRUE : FALSE;
}

static inline gboolean tepui_widget_is_mapped_live(GtkWidget *w) {
    return (w && gtk_widget_get_mapped(w)) ? TRUE : FALSE;
}

static inline void tepui_picker_box_set_active_index(GtkWidget *box, int selected_index) {
    if (!box || !GTK_IS_BOX(box)) return;
    int idx = 0;
    GtkWidget *child = gtk_widget_get_first_child(box);
    while (child) {
        gboolean want = (idx == selected_index) ? TRUE : FALSE;
        if (GTK_IS_TOGGLE_BUTTON(child)) {
            if (gtk_toggle_button_get_active(GTK_TOGGLE_BUTTON(child)) != want) {
                gtk_toggle_button_set_active(GTK_TOGGLE_BUTTON(child), want);
            }
        } else if (GTK_IS_CHECK_BUTTON(child)) {
            if (gtk_check_button_get_active(GTK_CHECK_BUTTON(child)) != want) {
                gtk_check_button_set_active(GTK_CHECK_BUTTON(child), want);
            }
        }
        idx++;
        child = gtk_widget_get_next_sibling(child);
    }
}

static inline const char *tepui_widget_text_preview(GtkWidget *w) {
    if (!w) return "";
    if (GTK_IS_LABEL(w)) {
        const char *t = gtk_label_get_text(GTK_LABEL(w));
        return t ? t : "";
    }
    if (GTK_IS_BUTTON(w)) {
        const char *l = gtk_button_get_label(GTK_BUTTON(w));
        return l ? l : "";
    }
    if (GTK_IS_CHECK_BUTTON(w)) {
        const char *l = gtk_check_button_get_label(GTK_CHECK_BUTTON(w));
        return l ? l : "";
    }
    if (GTK_IS_EDITABLE(w)) {
        const char *t = gtk_editable_get_text(GTK_EDITABLE(w));
        return t ? t : "";
    }
    if (ADW_IS_STATUS_PAGE(w)) {
        const char *t = adw_status_page_get_title(ADW_STATUS_PAGE(w));
        return t ? t : "";
    }
    return "";
}

// MARK: - Desktop Services (GtkUriLauncher, GdkClipboard, GtkFileDialog, Auto-Exit Smoke Helper)

static inline void tepui_gtk_open_uri(GtkWidget *parent_window, const char *uri) {
    if (!uri || uri[0] == '\0') return;
    GtkUriLauncher *launcher = gtk_uri_launcher_new(uri);
    if (!launcher) return;
    GtkWindow *win = (parent_window && GTK_IS_WINDOW(parent_window)) ? GTK_WINDOW(parent_window) : NULL;
    gtk_uri_launcher_launch(launcher, win, NULL, NULL, NULL);
    g_object_unref(launcher);
}

/// Puts a text, the contents of an image file of the type `mime`, or both on the clipboard. `is_ours` is false
/// in a test that stands in for another program. Clipboard managers don't keep a secret.
static inline gboolean tepui_clipboard_set(
    const char *text, const void *image, size_t length, const char *mime, gboolean is_ours, gboolean is_secret) {
    GdkDisplay *display = gdk_display_get_default();
    GdkClipboard *clipboard = display ? gdk_display_get_clipboard(display) : NULL;
    if (!clipboard) return FALSE;
    GdkContentProvider *parts[4];
    int count = 0;
    if (image && length > 0) {
        GBytes *bytes = g_bytes_new(image, length);
        parts[count++] = gdk_content_provider_new_for_bytes(mime, bytes);
        if (strcmp(mime, "image/png") != 0) { // which is the one that every program takes
            GdkTexture *texture = gdk_texture_new_from_bytes(bytes, NULL);
            if (texture) {
                parts[count++] = gdk_content_provider_new_typed(GDK_TYPE_TEXTURE, texture);
                g_object_unref(texture);
            }
        }
        g_bytes_unref(bytes);
    }
    if (text || count == 0) parts[count++] = gdk_content_provider_new_typed(G_TYPE_STRING, text ? text : "");
    if (is_secret) { // KDE's name for it, which others follow
        GBytes *hint = g_bytes_new_static("secret", 6);
        parts[count++] = gdk_content_provider_new_for_bytes("x-kde-passwordManagerHint", hint);
        g_bytes_unref(hint);
    }
    GdkContentProvider *content = gdk_content_provider_new_union(parts, count);
    // Before it is set, as "changed" comes during that.
    if (is_ours) g_object_set_data_full(G_OBJECT(clipboard), "tepui-content", g_object_ref(content), g_object_unref);
    gboolean is_set = gdk_clipboard_set_content(clipboard, content);
    g_object_unref(content);
    return is_set;
}

/// `image` has the contents of an image file; NULL without one.
typedef void (*tepui_clipboard_fn)(const char *text, const void *image, size_t length);

/// A text and then an image are being read, for the change with the number `change`.
typedef struct {
    GdkClipboard *clipboard;
    tepui_clipboard_fn fn;
    guint change;
    gboolean has_image;
    char *text;
} TepuiClipboardRead;

static inline guint tepui_clipboard_change(GdkClipboard *clipboard) {
    return GPOINTER_TO_UINT(g_object_get_data(G_OBJECT(clipboard), "tepui-change"));
}

static inline void tepui_clipboard_read_ends(TepuiClipboardRead *read, const void *image, size_t length) {
    // Something else may have been copied meanwhile.
    if (read->change == tepui_clipboard_change(read->clipboard)) read->fn(read->text, image, length);
    g_free(read->text);
    g_object_unref(read->clipboard);
    g_free(read);
}

static inline void tepui_on_clipboard_image(GObject *source, GAsyncResult *result, gpointer user_data) {
    GMemoryOutputStream *memory = G_MEMORY_OUTPUT_STREAM(source);
    gboolean is_read = g_output_stream_splice_finish(G_OUTPUT_STREAM(source), result, NULL) > 0;
    tepui_clipboard_read_ends((TepuiClipboardRead *)user_data, is_read ? g_memory_output_stream_get_data(memory) : NULL,
                              is_read ? g_memory_output_stream_get_data_size(memory) : 0);
}

static inline void tepui_on_clipboard_stream(GObject *source, GAsyncResult *result, gpointer user_data) {
    const char *mime = NULL;
    GInputStream *stream = gdk_clipboard_read_finish(GDK_CLIPBOARD(source), result, &mime, NULL);
    if (!stream) {
        tepui_clipboard_read_ends((TepuiClipboardRead *)user_data, NULL, 0);
        return;
    }
    GOutputStream *memory = g_memory_output_stream_new_resizable();
    g_output_stream_splice_async(
        memory, stream, (GOutputStreamSpliceFlags)(G_OUTPUT_STREAM_SPLICE_CLOSE_SOURCE | G_OUTPUT_STREAM_SPLICE_CLOSE_TARGET),
        G_PRIORITY_DEFAULT, NULL, tepui_on_clipboard_image, user_data);
    g_object_unref(stream);
    g_object_unref(memory);
}

static inline void tepui_clipboard_read_image(TepuiClipboardRead *read) {
    static const char *mimes[] = {"image/png", "image/jpeg", "image/webp", "image/gif", NULL};
    if (read->has_image) {
        gdk_clipboard_read_async(read->clipboard, mimes, G_PRIORITY_DEFAULT, NULL, tepui_on_clipboard_stream, read);
    } else {
        tepui_clipboard_read_ends(read, NULL, 0);
    }
}

static inline void tepui_on_clipboard_text(GObject *source, GAsyncResult *result, gpointer user_data) {
    TepuiClipboardRead *read = (TepuiClipboardRead *)user_data;
    read->text = gdk_clipboard_read_text_finish(GDK_CLIPBOARD(source), result, NULL);
    tepui_clipboard_read_image(read);
}

static inline void tepui_on_clipboard_changed(GdkClipboard *clipboard, gpointer user_data) {
    guint change = tepui_clipboard_change(clipboard) + 1;
    g_object_set_data(G_OBJECT(clipboard), "tepui-change", GUINT_TO_POINTER(change));
    // What a text field of this app copied is read like that of another app.
    GdkContentProvider *content = gdk_clipboard_get_content(clipboard);
    if (content && content == g_object_get_data(G_OBJECT(clipboard), "tepui-content")) return;
    GdkContentFormats *formats = gdk_clipboard_get_formats(clipboard);
    TepuiClipboardRead *read = g_new0(TepuiClipboardRead, 1);
    read->clipboard = (GdkClipboard *)g_object_ref(clipboard);
    read->fn = (tepui_clipboard_fn)user_data;
    read->change = change;
    read->has_image = gdk_content_formats_contain_mime_type(formats, "image/png") ||
        gdk_content_formats_contain_mime_type(formats, "image/jpeg") ||
        gdk_content_formats_contain_mime_type(formats, "image/webp") ||
        gdk_content_formats_contain_mime_type(formats, "image/gif") ||
        gdk_content_formats_contain_gtype(formats, GDK_TYPE_TEXTURE);
    if (gdk_content_formats_contain_gtype(formats, G_TYPE_STRING) ||
        gdk_content_formats_contain_mime_type(formats, "text/plain") ||
        gdk_content_formats_contain_mime_type(formats, "text/plain;charset=utf-8")) {
        gdk_clipboard_read_text_async(clipboard, NULL, tepui_on_clipboard_text, read);
    } else {
        tepui_clipboard_read_image(read);
    }
}

/// Calls `fn` with the text and the image that others have on the clipboard, now and when that changes.
static inline void tepui_clipboard_watch(tepui_clipboard_fn fn) {
    GdkDisplay *display = gdk_display_get_default();
    GdkClipboard *clipboard = display ? gdk_display_get_clipboard(display) : NULL;
    if (!clipboard || g_object_get_data(G_OBJECT(clipboard), "tepui-watched")) return;
    g_object_set_data(G_OBJECT(clipboard), "tepui-watched", GINT_TO_POINTER(1));
    g_signal_connect(clipboard, "changed", G_CALLBACK(tepui_on_clipboard_changed), (gpointer)fn);
    tepui_on_clipboard_changed(clipboard, (gpointer)fn);
}

/// Called once: with the paths chosen, with none when the dialog was closed, or with an error.
typedef void (*TepuiFilesChosen)(gpointer userdata, const char *const *paths, int count, const char *error);

typedef enum { TEPUI_FILES_OPEN, TEPUI_FILES_OPEN_MULTIPLE, TEPUI_FILES_FOLDER, TEPUI_FILES_SAVE } TepuiFileDialogKind;

typedef struct {
    TepuiFileDialogKind kind;
    TepuiFilesChosen chosen;
    gpointer userdata;
} tepui_file_dialog_ctx;

static inline void tepui_on_file_dialog_done(GObject *source, GAsyncResult *res, gpointer user_data) {
    tepui_file_dialog_ctx *ctx = (tepui_file_dialog_ctx *)user_data;
    GtkFileDialog *dialog = GTK_FILE_DIALOG(source);
    GError *err = NULL;
    GFile *file = NULL;
    GListModel *files = NULL;
    switch (ctx->kind) {
        case TEPUI_FILES_OPEN: file = gtk_file_dialog_open_finish(dialog, res, &err); break;
        case TEPUI_FILES_OPEN_MULTIPLE: files = gtk_file_dialog_open_multiple_finish(dialog, res, &err); break;
        case TEPUI_FILES_FOLDER: file = gtk_file_dialog_select_folder_finish(dialog, res, &err); break;
        case TEPUI_FILES_SAVE: file = gtk_file_dialog_save_finish(dialog, res, &err); break;
    }
    GPtrArray *paths = g_ptr_array_new_with_free_func(g_free);
    if (file) {
        char *path = g_file_get_path(file);
        if (path) g_ptr_array_add(paths, path);
        g_object_unref(file);
    }
    for (guint n = 0; files && n < g_list_model_get_n_items(files); n++) {
        GFile *item = G_FILE(g_list_model_get_item(files, n));
        char *path = g_file_get_path(item);
        if (path) g_ptr_array_add(paths, path);
        g_object_unref(item);
    }
    gboolean closed = err && (g_error_matches(err, GTK_DIALOG_ERROR, GTK_DIALOG_ERROR_DISMISSED)
        || g_error_matches(err, GTK_DIALOG_ERROR, GTK_DIALOG_ERROR_CANCELLED));
    const char *message = err && !closed ? err->message : NULL;
    if (!err && paths->len == 0) message = "The file is not on this computer.";
    ctx->chosen(ctx->userdata, (const char *const *)paths->pdata, (int)paths->len, message);
    g_ptr_array_unref(paths);
    g_clear_object(&files);
    g_clear_error(&err);
    g_free(ctx);
}

/// `suffixes` and `mime_types` are separated by newlines; with neither, all files show.
static inline void tepui_gtk_file_dialog_show(
    GtkWidget *parent_window, TepuiFileDialogKind kind, const char *default_name,
    const char *suffixes, const char *mime_types, const char *accept_label, const char *message, const char *folder,
    TepuiFilesChosen chosen, gpointer userdata
) {
    GtkFileDialog *dialog = gtk_file_dialog_new();
    if (accept_label && accept_label[0]) gtk_file_dialog_set_accept_label(dialog, accept_label);
    if (message && message[0]) gtk_file_dialog_set_title(dialog, message);
    if (folder && g_file_test(folder, G_FILE_TEST_IS_DIR)) {
        GFile *file = g_file_new_for_path(folder);
        gtk_file_dialog_set_initial_folder(dialog, file);
        g_object_unref(file);
    }
    if (default_name && default_name[0] && kind == TEPUI_FILES_SAVE) {
        gtk_file_dialog_set_initial_name(dialog, default_name);
    }
    if (kind != TEPUI_FILES_FOLDER && ((suffixes && suffixes[0]) || (mime_types && mime_types[0]))) {
        GtkFileFilter *filter = gtk_file_filter_new();
        char **parts = g_strsplit(suffixes ? suffixes : "", "\n", -1);
        for (char **part = parts; *part; part++) if (**part) gtk_file_filter_add_suffix(filter, *part);
        g_strfreev(parts);
        parts = g_strsplit(mime_types ? mime_types : "", "\n", -1);
        for (char **part = parts; *part; part++) if (**part) gtk_file_filter_add_mime_type(filter, *part);
        g_strfreev(parts);
        gtk_file_dialog_set_default_filter(dialog, filter);
        g_object_unref(filter);
    }
    GtkWindow *win = (parent_window && GTK_IS_WINDOW(parent_window)) ? GTK_WINDOW(parent_window) : NULL;
    tepui_file_dialog_ctx *ctx = g_new0(tepui_file_dialog_ctx, 1);
    ctx->kind = kind;
    ctx->chosen = chosen;
    ctx->userdata = userdata;
    switch (kind) {
        case TEPUI_FILES_OPEN: gtk_file_dialog_open(dialog, win, NULL, tepui_on_file_dialog_done, ctx); break;
        case TEPUI_FILES_OPEN_MULTIPLE: gtk_file_dialog_open_multiple(dialog, win, NULL, tepui_on_file_dialog_done, ctx); break;
        case TEPUI_FILES_FOLDER: gtk_file_dialog_select_folder(dialog, win, NULL, tepui_on_file_dialog_done, ctx); break;
        case TEPUI_FILES_SAVE: gtk_file_dialog_save(dialog, win, NULL, tepui_on_file_dialog_done, ctx); break;
    }
    g_object_unref(dialog);
}

/// For tests: the file chooser that is open, if it is GTK's own and not the desktop's.
static inline GtkWidget *tepui_gtk_open_file_chooser(void) {
    GListModel *windows = gtk_window_get_toplevels();
    GtkWidget *found = NULL;
    G_GNUC_BEGIN_IGNORE_DEPRECATIONS
    for (guint n = 0; n < g_list_model_get_n_items(windows); n++) {
        GtkWidget *window = GTK_WIDGET(g_list_model_get_item(windows, n));
        if (GTK_IS_FILE_CHOOSER_DIALOG(window) && gtk_widget_get_visible(window)) found = window;
        g_object_unref(window);
    }
    G_GNUC_END_IGNORE_DEPRECATIONS
    return found;
}

/// For tests: the pointer that was set for the widget.
static inline const char *tepui_widget_cursor_name(GtkWidget *widget) {
    GdkCursor *cursor = gtk_widget_get_cursor(widget);
    return cursor ? gdk_cursor_get_name(cursor) : NULL;
}

/// For tests.
static inline const char *tepui_window_title(GtkWidget *window) { return gtk_window_get_title(GTK_WINDOW(window)); }

/// For tests: selects a file, or for a new one its folder and name.
static inline void tepui_gtk_file_chooser_select(GtkWidget *chooser, const char *path) {
    GFile *file = g_file_new_for_path(path);
    G_GNUC_BEGIN_IGNORE_DEPRECATIONS
    if (gtk_file_chooser_get_action(GTK_FILE_CHOOSER(chooser)) == GTK_FILE_CHOOSER_ACTION_SAVE) {
        GFile *folder = g_file_get_parent(file);
        gtk_file_chooser_set_current_folder(GTK_FILE_CHOOSER(chooser), folder, NULL);
        g_object_unref(folder);
    } else {
        gtk_file_chooser_set_file(GTK_FILE_CHOOSER(chooser), file, NULL);
    }
    G_GNUC_END_IGNORE_DEPRECATIONS
    g_object_unref(file);
}

/// For tests: the name that a save dialog suggests. Free it with g_free.
static inline char *tepui_gtk_file_chooser_name(GtkWidget *chooser) {
    G_GNUC_BEGIN_IGNORE_DEPRECATIONS
    return gtk_file_chooser_get_current_name(GTK_FILE_CHOOSER(chooser));
    G_GNUC_END_IGNORE_DEPRECATIONS
}

/// For tests: presses the dialog's main button, or Cancel.
static inline void tepui_gtk_file_chooser_answer(GtkWidget *chooser, gboolean accepts) {
    G_GNUC_BEGIN_IGNORE_DEPRECATIONS
    gtk_dialog_response(GTK_DIALOG(chooser), accepts ? GTK_RESPONSE_ACCEPT : GTK_RESPONSE_CANCEL);
    G_GNUC_END_IGNORE_DEPRECATIONS
}

typedef struct {
    AdwApplication *app;
    GtkWidget *window;
    char *screenshot_path;
} tepui_auto_exit_ctx;

static inline void tepui_gtk_dump_widget_tree(GtkWidget *w, int depth) {
    if (!w || depth > 40) return;
    int width = gtk_widget_get_width(w);
    int height = gtk_widget_get_height(w);
    int vis = gtk_widget_get_visible(w);
    int hexp = gtk_widget_get_hexpand(w);
    int vexp = gtk_widget_get_vexpand(w);
    int halign = (int)gtk_widget_get_halign(w);
    int valign = (int)gtk_widget_get_valign(w);
    const char *label = GTK_IS_LABEL(w) ? gtk_label_get_text(GTK_LABEL(w)) : "";
    for (int i = 0; i < depth; i++) fputs("  ", stderr);
    fprintf(stderr, "%s %dx%d vis=%d exp=%d,%d align=%d,%d m=%d,%d",
        G_OBJECT_TYPE_NAME(w), width, height, vis, hexp, vexp, halign, valign,
        gtk_widget_get_margin_start(w), gtk_widget_get_margin_top(w));
    if (label && label[0]) fprintf(stderr, " text=\"%.36s\"", label);
    fputc('\n', stderr);
    for (GtkWidget *c = gtk_widget_get_first_child(w); c; c = gtk_widget_get_next_sibling(c)) {
        tepui_gtk_dump_widget_tree(c, depth + 1);
    }
}

static inline gboolean tepui_on_auto_exit_timeout(gpointer user_data) {
    tepui_auto_exit_ctx *ctx = (tepui_auto_exit_ctx *)user_data;
    if (ctx) {
        if (ctx->window && getenv("TEPUI_GTK_DUMP_TREE")) {
            tepui_gtk_dump_widget_tree(ctx->window, 0);
            fflush(stderr);
        }
        if (ctx->screenshot_path && ctx->screenshot_path[0] != '\0' && ctx->window) {
            tepui_harness_snapshot_png(ctx->window, ctx->screenshot_path);
        }
        if (ctx->app) {
            g_application_quit(G_APPLICATION(ctx->app));
        }
        if (ctx->screenshot_path) {
            g_free(ctx->screenshot_path);
        }
        g_free(ctx);
    }
    return G_SOURCE_REMOVE;
}

typedef void (*TepuiColorChangedCallback)(gpointer userdata, const char *hex);

typedef struct {
    TepuiColorChangedCallback cb;
    gpointer userdata;
} tepui_color_changed_ctx;

static inline char *tepui_rgba_to_hex(const GdkRGBA *rgba) {
    if (!rgba) return g_strdup("#FF000000");
    int r = (int)(rgba->red * 255.0f + 0.5f);
    int g = (int)(rgba->green * 255.0f + 0.5f);
    int b = (int)(rgba->blue * 255.0f + 0.5f);
    int a = (int)(rgba->alpha * 255.0f + 0.5f);
    if (r < 0) r = 0; else if (r > 255) r = 255;
    if (g < 0) g = 0; else if (g > 255) g = 255;
    if (b < 0) b = 0; else if (b > 255) b = 255;
    if (a < 0) a = 0; else if (a > 255) a = 255;
    return g_strdup_printf("#%02X%02X%02X%02X", a, r, g, b);
}

#if GTK_CHECK_VERSION(4, 10, 0)
static inline void tepui_on_color_dialog_rgba_changed(GObject *obj, GParamSpec *pspec, gpointer user_data) {
    (void)pspec;
    tepui_color_changed_ctx *ctx = (tepui_color_changed_ctx *)user_data;
    if (!ctx || !ctx->cb || !GTK_IS_COLOR_DIALOG_BUTTON(obj)) return;
    const GdkRGBA *rgba = gtk_color_dialog_button_get_rgba(GTK_COLOR_DIALOG_BUTTON(obj));
    char *hex = tepui_rgba_to_hex(rgba);
    ctx->cb(ctx->userdata, hex);
    g_free(hex);
}
#endif

static inline GtkWidget *tepui_color_dialog_button_new(
    gboolean with_alpha,
    TepuiColorChangedCallback cb,
    gpointer userdata
) {
#if GTK_CHECK_VERSION(4, 10, 0)
    GtkColorDialog *dialog = gtk_color_dialog_new();
    gtk_color_dialog_set_with_alpha(dialog, with_alpha ? TRUE : FALSE);
    GtkWidget *btn = gtk_color_dialog_button_new(dialog);
    if (cb && btn) {
        tepui_color_changed_ctx *ctx = (tepui_color_changed_ctx *)g_malloc0(sizeof(tepui_color_changed_ctx));
        ctx->cb = cb;
        ctx->userdata = userdata;
        g_signal_connect_data(
            btn,
            "notify::rgba",
            G_CALLBACK(tepui_on_color_dialog_rgba_changed),
            ctx,
            (GClosureNotify)g_free,
            (GConnectFlags)0
        );
    }
    return btn;
#else
    (void)with_alpha;
    (void)cb;
    (void)userdata;
    return gtk_button_new_with_label("Color");
#endif
}

static inline void tepui_color_dialog_button_set_rgba(
    GtkWidget *btn,
    double r,
    double g,
    double b,
    double a
) {
#if GTK_CHECK_VERSION(4, 10, 0)
    if (!btn || !GTK_IS_COLOR_DIALOG_BUTTON(btn)) return;
    GdkRGBA rgba = { (float)r, (float)g, (float)b, (float)a };
    const GdkRGBA *cur = gtk_color_dialog_button_get_rgba(GTK_COLOR_DIALOG_BUTTON(btn));
    if (cur &&
        fabsf(cur->red - rgba.red) < 0.002f &&
        fabsf(cur->green - rgba.green) < 0.002f &&
        fabsf(cur->blue - rgba.blue) < 0.002f &&
        fabsf(cur->alpha - rgba.alpha) < 0.002f) {
        return;
    }
    gtk_color_dialog_button_set_rgba(GTK_COLOR_DIALOG_BUTTON(btn), &rgba);
#else
    (void)btn; (void)r; (void)g; (void)b; (void)a;
#endif
}

static inline char *tepui_color_dialog_button_dup_hex(GtkWidget *btn) {
#if GTK_CHECK_VERSION(4, 10, 0)
    if (!btn || !GTK_IS_COLOR_DIALOG_BUTTON(btn)) return g_strdup("");
    return tepui_rgba_to_hex(gtk_color_dialog_button_get_rgba(GTK_COLOR_DIALOG_BUTTON(btn)));
#else
    (void)btn;
    return g_strdup("");
#endif
}

static inline void tepui_adw_app_schedule_auto_exit(
    AdwApplication *app,
    GtkWidget *window,
    guint delay_ms,
    const char *screenshot_path
) {
    if (!app || delay_ms == 0) return;
    tepui_auto_exit_ctx *ctx = (tepui_auto_exit_ctx *)g_malloc0(sizeof(tepui_auto_exit_ctx));
    ctx->app = app;
    ctx->window = window;
    ctx->screenshot_path = (screenshot_path && screenshot_path[0] != '\0') ? g_strdup(screenshot_path) : NULL;
    g_timeout_add(delay_ms, tepui_on_auto_exit_timeout, ctx);
}

// MARK: - Optional WebKitGTK 6.0 Dynamic Bridge (dlopen, zero mandatory build-time dependency)

typedef GtkWidget *(*tepui_webkit_new_fn)(void);
typedef void (*tepui_webkit_load_uri_fn)(GtkWidget *, const char *);
typedef void (*tepui_webkit_load_html_fn)(GtkWidget *, const char *, const char *);

static inline void *tepui_webkit_handle(void) {
    static void *handle = NULL;
    static gboolean tried = FALSE;
    if (!tried) {
        tried = TRUE;
        handle = dlopen("libwebkitgtk-6.0.so.4", RTLD_LAZY | RTLD_LOCAL);
        if (!handle) {
            handle = dlopen("libwebkitgtk-6.0.so", RTLD_LAZY | RTLD_LOCAL);
        }
    }
    return handle;
}

static inline GtkWidget *tepui_webkit_web_view_new(void) {
    void *h = tepui_webkit_handle();
    if (h) {
        tepui_webkit_new_fn fn = (tepui_webkit_new_fn)dlsym(h, "webkit_web_view_new");
        if (fn) {
            GtkWidget *wv = fn();
            if (wv) {
                g_object_set_data(G_OBJECT(wv), "tepui-is-webkit", GINT_TO_POINTER(1));
                gtk_widget_set_hexpand(wv, TRUE);
                gtk_widget_set_vexpand(wv, TRUE);
                return wv;
            }
        }
    }
    // Graceful fallback when libwebkitgtk-6.0 is not installed on the host.
    GtkWidget *box = gtk_box_new(GTK_ORIENTATION_VERTICAL, 4);
    GtkWidget *lbl = gtk_label_new("WebView");
    gtk_label_set_wrap(GTK_LABEL(lbl), TRUE);
    gtk_box_append(GTK_BOX(box), lbl);
    g_object_set_data(G_OBJECT(box), "tepui-webkit-fallback-label", lbl);
    gtk_widget_set_hexpand(box, TRUE);
    gtk_widget_set_vexpand(box, TRUE);
    return box;
}

static inline void tepui_webkit_load_uri(GtkWidget *w, const char *uri) {
    if (!w || !uri) return;
    if (GPOINTER_TO_INT(g_object_get_data(G_OBJECT(w), "tepui-is-webkit")) == 1) {
        void *h = tepui_webkit_handle();
        if (h) {
            tepui_webkit_load_uri_fn fn = (tepui_webkit_load_uri_fn)dlsym(h, "webkit_web_view_load_uri");
            if (fn) fn(w, uri);
        }
    } else {
        GtkWidget *lbl = (GtkWidget *)g_object_get_data(G_OBJECT(w), "tepui-webkit-fallback-label");
        if (lbl && GTK_IS_LABEL(lbl)) {
            gtk_label_set_text(GTK_LABEL(lbl), uri);
        }
    }
}

static inline void tepui_webkit_load_html(GtkWidget *w, const char *html, const char *base_uri) {
    if (!w || !html) return;
    if (GPOINTER_TO_INT(g_object_get_data(G_OBJECT(w), "tepui-is-webkit")) == 1) {
        void *h = tepui_webkit_handle();
        if (h) {
            tepui_webkit_load_html_fn fn = (tepui_webkit_load_html_fn)dlsym(h, "webkit_web_view_load_html");
            if (fn) fn(w, html, base_uri);
        }
    } else {
        GtkWidget *lbl = (GtkWidget *)g_object_get_data(G_OBJECT(w), "tepui-webkit-fallback-label");
        if (lbl && GTK_IS_LABEL(lbl)) {
            gtk_label_set_text(GTK_LABEL(lbl), base_uri ? base_uri : "HTML Document");
        }
    }
}

static inline GtkWidget *tepui_video_new(void) {
    GtkWidget *video = gtk_video_new();
    gtk_widget_set_hexpand(video, TRUE);
    gtk_widget_set_vexpand(video, TRUE);
    return video;
}

static inline void tepui_video_set_url(GtkWidget *w, const char *url_str) {
    if (!w || !GTK_IS_VIDEO(w)) return;
    if (!url_str || url_str[0] == '\0') {
        gtk_video_set_file(GTK_VIDEO(w), NULL);
        return;
    }
    GFile *file = (strstr(url_str, "://") != NULL)
        ? g_file_new_for_uri(url_str)
        : g_file_new_for_path(url_str);
    gtk_video_set_file(GTK_VIDEO(w), file);
    if (file) g_object_unref(file);
}

static inline void tepui_video_set_autoplay(GtkWidget *w, int autoplay) {
    if (!w || !GTK_IS_VIDEO(w)) return;
    gtk_video_set_autoplay(GTK_VIDEO(w), autoplay ? TRUE : FALSE);
}

// MARK: - Harmony Wave 2: Native libadwaita 1.7 Containers, Controls & PangoCairo Canvas

// 1. Form -> Scrollable AdwClamp(600)
static inline GtkWidget *tepui_form_new(void) {
    GtkWidget *sw = gtk_scrolled_window_new();
    gtk_scrolled_window_set_policy(GTK_SCROLLED_WINDOW(sw), GTK_POLICY_NEVER, GTK_POLICY_AUTOMATIC);
    gtk_widget_set_hexpand(sw, TRUE);
    gtk_widget_set_vexpand(sw, TRUE);
    GtkWidget *clamp = adw_clamp_new();
    adw_clamp_set_maximum_size(ADW_CLAMP(clamp), 600);
    adw_clamp_set_tightening_threshold(ADW_CLAMP(clamp), 400);
    GtkWidget *box = gtk_box_new(GTK_ORIENTATION_VERTICAL, 18);
    gtk_widget_set_margin_top(box, 18);
    gtk_widget_set_margin_bottom(box, 18);
    gtk_widget_set_margin_start(box, 12);
    gtk_widget_set_margin_end(box, 12);
    gtk_widget_set_hexpand(box, TRUE);
    adw_clamp_set_child(ADW_CLAMP(clamp), box);
    gtk_scrolled_window_set_child(GTK_SCROLLED_WINDOW(sw), clamp);
    g_object_set_data(G_OBJECT(sw), "tepui-form-box", box);
    return sw;
}

static inline GtkWidget *tepui_form_get_box(GtkWidget *form) {
    if (!form) return NULL;
    return (GtkWidget *)g_object_get_data(G_OBJECT(form), "tepui-form-box");
}

// 2. Section -> AdwPreferencesGroup
static inline GtkWidget *tepui_preferences_group_new(void) {
    GtkWidget *grp = adw_preferences_group_new();
    gtk_widget_set_hexpand(grp, TRUE);
    return grp;
}

static inline void tepui_preferences_group_configure(GtkWidget *grp, const char *title, const char *description) {
    if (!grp || !ADW_IS_PREFERENCES_GROUP(grp)) return;
    gchar *escTitle = title ? g_markup_escape_text(title, -1) : NULL;
    gchar *escDesc = description ? g_markup_escape_text(description, -1) : NULL;
    adw_preferences_group_set_title(ADW_PREFERENCES_GROUP(grp), escTitle ? escTitle : "");
    adw_preferences_group_set_description(ADW_PREFERENCES_GROUP(grp), escDesc ? escDesc : "");
    g_free(escTitle);
    g_free(escDesc);
}

static inline void tepui_preferences_group_free_tracked(gpointer data) {
    if (data) g_ptr_array_unref((GPtrArray *)data);
}

static inline void tepui_preferences_group_set_children(GtkWidget *grp, GtkWidget *const *children, int count) {
    if (!grp || !ADW_IS_PREFERENCES_GROUP(grp)) return;
    GHashTable *kept = tepui_widget_set_new(children, count);
    GHashTable *present = g_hash_table_new(NULL, NULL);
    GPtrArray *prev = (GPtrArray *)g_object_get_data(G_OBJECT(grp), "tepui-pref-children");
    for (guint i = 0; prev && i < prev->len; i++) {
        GtkWidget *old = (GtkWidget *)g_ptr_array_index(prev, i);
        if (!old || gtk_widget_get_parent(old) == NULL || !gtk_widget_is_ancestor(old, grp)) continue;
        // The group can only append, and only a box can be put in order afterwards.
        if (g_hash_table_contains(kept, old) && GTK_IS_BOX(gtk_widget_get_parent(old))) {
            g_hash_table_add(present, old);
        } else {
            adw_preferences_group_remove(ADW_PREFERENCES_GROUP(grp), old);
        }
    }
    // Holds on to them: a child may be destroyed before the next change.
    GPtrArray *next = g_ptr_array_new_with_free_func(g_object_unref);
    GtkWidget *last = NULL;
    for (int i = 0; i < count; i++) {
        GtkWidget *child = children[i];
        if (!child) continue;
        if (!g_hash_table_contains(present, child)) {
            tepui_detach_from_parent(child);
            adw_preferences_group_add(ADW_PREFERENCES_GROUP(grp), child);
        }
        GtkWidget *box = gtk_widget_get_parent(child);
        if (GTK_IS_BOX(box)) {
            if (last) {
                tepui_widget_place_after(box, child, last);
            } else {
                // After the group's own widgets, before its other children.
                GtkWidget *own = NULL;
                for (GtkWidget *w = gtk_widget_get_first_child(box); w; w = gtk_widget_get_next_sibling(w)) {
                    if (!g_hash_table_contains(kept, w)) own = w;
                }
                tepui_widget_place_after(box, child, own);
            }
            last = child;
        }
        g_ptr_array_add(next, g_object_ref(child));
    }
    g_hash_table_unref(present);
    g_hash_table_unref(kept);
    g_object_set_data_full(G_OBJECT(grp), "tepui-pref-children", next, tepui_preferences_group_free_tracked);
}

static inline const char *tepui_preferences_group_get_title(GtkWidget *grp) {
    if (!grp || !ADW_IS_PREFERENCES_GROUP(grp)) return "";
    const char *t = adw_preferences_group_get_title(ADW_PREFERENCES_GROUP(grp));
    return t ? t : "";
}

// 3. TabView -> AdwViewStack + AdwViewSwitcher (top) & .navigation-sidebar GtkListBox (sidebar)
typedef struct {
    tepui_int_fn fn;
    void *ctx;
} tepui_tab_select_closure;

static inline void tepui_on_view_stack_visible_changed(GObject *obj, GParamSpec *pspec, gpointer user_data) {
    (void)pspec;
    tepui_tab_select_closure *c = (tepui_tab_select_closure *)user_data;
    if (!c || !c->fn) return;
    if (GPOINTER_TO_INT(g_object_get_data(obj, "tepui-syncing-tabs")) != 0) return;
    const char *name = adw_view_stack_get_visible_child_name(ADW_VIEW_STACK(obj));
    if (!name || strncmp(name, "tab-", 4) != 0) return;
    int idx = atoi(name + 4);
    c->fn(c->ctx, idx);
}

static inline void tepui_on_sidebar_tab_row_selected(GtkListBox *box, GtkListBoxRow *row, gpointer user_data) {
    tepui_tab_select_closure *c = (tepui_tab_select_closure *)user_data;
    if (!c || !c->fn || !row) return;
    if (GPOINTER_TO_INT(g_object_get_data(G_OBJECT(box), "tepui-syncing-tabs")) != 0) return;
    int idx = gtk_list_box_row_get_index(row);
    if (idx >= 0) {
        c->fn(c->ctx, idx);
    }
}

static inline void tepui_tab_bar_configure_top(
    GtkWidget *container,
    const char *const *titles,
    const char *const *icons,
    const char *const *badges,
    int count,
    int selected_index,
    tepui_int_fn fn,
    void *ctx
) {
    if (!container) return;
    GtkWidget *switcher = (GtkWidget *)g_object_get_data(G_OBJECT(container), "tepui-adw-view-switcher");
    AdwViewStack *stack = (AdwViewStack *)g_object_get_data(G_OBJECT(container), "tepui-adw-view-stack");
    if (!switcher || !stack) {
        GtkWidget *child = gtk_widget_get_first_child(container);
        while (child) {
            GtkWidget *next = gtk_widget_get_next_sibling(child);
            gtk_box_remove(GTK_BOX(container), child);
            child = next;
        }
        stack = ADW_VIEW_STACK(adw_view_stack_new());
        g_object_ref_sink(stack);
        switcher = adw_view_switcher_new();
        adw_view_switcher_set_policy(
            ADW_VIEW_SWITCHER(switcher),
            count >= 4 ? ADW_VIEW_SWITCHER_POLICY_NARROW : ADW_VIEW_SWITCHER_POLICY_WIDE
        );
        adw_view_switcher_set_stack(ADW_VIEW_SWITCHER(switcher), stack);
        gtk_widget_set_halign(switcher, count >= 4 ? GTK_ALIGN_FILL : GTK_ALIGN_CENTER);
        gtk_widget_set_hexpand(switcher, TRUE);
        gtk_box_append(GTK_BOX(container), switcher);
        g_object_set_data(G_OBJECT(container), "tepui-adw-view-switcher", switcher);
        g_object_set_data_full(G_OBJECT(container), "tepui-adw-view-stack", stack, g_object_unref);
        g_object_set_data(G_OBJECT(container), "tepui-sidebar-tab-list", NULL);

        if (fn) {
            tepui_tab_select_closure *c = (tepui_tab_select_closure *)malloc(sizeof(tepui_tab_select_closure));
            if (c) {
                c->fn = fn;
                c->ctx = ctx;
                g_signal_connect_data(
                    G_OBJECT(stack),
                    "notify::visible-child-name",
                    G_CALLBACK(tepui_on_view_stack_visible_changed),
                    c,
                    tepui_free_closure,
                    (GConnectFlags)0
                );
            }
        }
    } else {
        adw_view_switcher_set_policy(
            ADW_VIEW_SWITCHER(switcher),
            count >= 4 ? ADW_VIEW_SWITCHER_POLICY_NARROW : ADW_VIEW_SWITCHER_POLICY_WIDE
        );
        gtk_widget_set_halign(switcher, count >= 4 ? GTK_ALIGN_FILL : GTK_ALIGN_CENTER);
    }

    g_object_set_data(G_OBJECT(stack), "tepui-syncing-tabs", GINT_TO_POINTER(1));
    // Clear existing placeholder pages from the backing AdwViewStack.
    GtkWidget *page_child = gtk_widget_get_first_child(GTK_WIDGET(stack));
    while (page_child) {
        GtkWidget *next = gtk_widget_get_next_sibling(page_child);
        adw_view_stack_remove(stack, page_child);
        page_child = next;
    }

    for (int i = 0; i < count; i++) {
        char name_buf[32];
        snprintf(name_buf, sizeof(name_buf), "tab-%d", i);
        GtkWidget *placeholder = gtk_box_new(GTK_ORIENTATION_VERTICAL, 0);
        const char *title = (titles && titles[i]) ? titles[i] : "";
        const char *icon = (icons && icons[i] && icons[i][0] != '\0') ? icons[i] : NULL;
        AdwViewStackPage *page = icon
            ? adw_view_stack_add_titled_with_icon(stack, placeholder, name_buf, title, icon)
            : adw_view_stack_add_titled(stack, placeholder, name_buf, title);
        const char *badge = (badges && badges[i]) ? badges[i] : "";
        if (badge[0] != '\0') {
            char *endp = NULL;
            long num = strtol(badge, &endp, 10);
            if (endp && *endp == '\0' && num > 0) {
                adw_view_stack_page_set_badge_number(page, (guint)num);
            } else {
                adw_view_stack_page_set_needs_attention(page, TRUE);
            }
        }
    }
    if (count > 0 && selected_index >= 0 && selected_index < count) {
        char sel_buf[32];
        snprintf(sel_buf, sizeof(sel_buf), "tab-%d", selected_index);
        adw_view_stack_set_visible_child_name(stack, sel_buf);
    }
    g_object_set_data(G_OBJECT(stack), "tepui-syncing-tabs", GINT_TO_POINTER(0));
}

static inline void tepui_tab_bar_configure_sidebar(
    GtkWidget *container,
    const char *const *titles,
    const char *const *icons,
    const char *const *badges,
    int count,
    int selected_index,
    tepui_int_fn fn,
    void *ctx
) {
    if (!container) return;
    GtkWidget *list = (GtkWidget *)g_object_get_data(G_OBJECT(container), "tepui-sidebar-tab-list");
    if (!list) {
        GtkWidget *child = gtk_widget_get_first_child(container);
        while (child) {
            GtkWidget *next = gtk_widget_get_next_sibling(child);
            gtk_box_remove(GTK_BOX(container), child);
            child = next;
        }
        list = gtk_list_box_new();
        gtk_widget_add_css_class(list, "navigation-sidebar");
        gtk_list_box_set_selection_mode(GTK_LIST_BOX(list), GTK_SELECTION_SINGLE);
        gtk_widget_set_size_request(list, 176, -1);
        gtk_widget_set_vexpand(list, TRUE);
        gtk_box_append(GTK_BOX(container), list);
        g_object_set_data(G_OBJECT(container), "tepui-sidebar-tab-list", list);
        g_object_set_data(G_OBJECT(container), "tepui-adw-view-switcher", NULL);
        g_object_set_data(G_OBJECT(container), "tepui-adw-view-stack", NULL);

        if (fn) {
            tepui_tab_select_closure *c = (tepui_tab_select_closure *)malloc(sizeof(tepui_tab_select_closure));
            if (c) {
                c->fn = fn;
                c->ctx = ctx;
                g_signal_connect_data(
                    G_OBJECT(list),
                    "row-selected",
                    G_CALLBACK(tepui_on_sidebar_tab_row_selected),
                    c,
                    tepui_free_closure,
                    (GConnectFlags)0
                );
            }
        }
    }

    g_object_set_data(G_OBJECT(list), "tepui-syncing-tabs", GINT_TO_POINTER(1));
    // The titles of sections are children of the list too.
    GtkListBoxRow *row;
    while ((row = gtk_list_box_get_row_at_index(GTK_LIST_BOX(list), 0))) gtk_list_box_remove(GTK_LIST_BOX(list), GTK_WIDGET(row));

    for (int i = 0; i < count; i++) {
        GtkWidget *hbox = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 10);
        gtk_widget_set_margin_top(hbox, 6);
        gtk_widget_set_margin_bottom(hbox, 6);
        gtk_widget_set_margin_start(hbox, 6);
        gtk_widget_set_margin_end(hbox, 6);
        const char *icon = (icons && icons[i] && icons[i][0] != '\0') ? icons[i] : NULL;
        if (icon) {
            GtkWidget *img = gtk_image_new_from_icon_name(icon);
            gtk_box_append(GTK_BOX(hbox), img);
        }
        GtkWidget *lbl = gtk_label_new((titles && titles[i]) ? titles[i] : "");
        gtk_label_set_xalign(GTK_LABEL(lbl), 0.0f);
        gtk_widget_set_hexpand(lbl, TRUE);
        gtk_box_append(GTK_BOX(hbox), lbl);
        const char *badge = (badges && badges[i]) ? badges[i] : "";
        if (badge[0] != '\0') {
            GtkWidget *pill = gtk_label_new(badge);
            gtk_widget_add_css_class(pill, "caption");
            gtk_widget_add_css_class(pill, "numeric");
            gtk_widget_add_css_class(pill, "tepui-tab-badge");
            gtk_widget_set_valign(pill, GTK_ALIGN_CENTER);
            gtk_box_append(GTK_BOX(hbox), pill);
        }
        gtk_list_box_append(GTK_LIST_BOX(list), hbox);
    }
    if (count > 0 && selected_index >= 0 && selected_index < count) {
        GtkListBoxRow *selRow = gtk_list_box_get_row_at_index(GTK_LIST_BOX(list), selected_index);
        if (selRow) {
            gtk_list_box_select_row(GTK_LIST_BOX(list), selRow);
        }
    }
    g_object_set_data(G_OBJECT(list), "tepui-syncing-tabs", GINT_TO_POINTER(0));
}

/// The title of the section that starts at a row, and the buttons beside it. A blank one is only a gap.
static void tepui_sidebar_section_header(GtkListBoxRow *row, GtkListBoxRow *before, gpointer data) {
    (void)before; (void)data;
    const char *title = (const char *)g_object_get_data(G_OBJECT(row), "tepui-section");
    if (!title) { gtk_list_box_row_set_header(row, NULL); return; }
    GtkWidget *header = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 6);
    gtk_widget_set_margin_start(header, 12);
    gtk_widget_set_margin_end(header, 6);
    gtk_widget_set_margin_top(header, before ? 12 : 6);
    if (title[0] != '\0' && title[0] != ' ') {
        GtkWidget *label = gtk_label_new(title);
        gtk_label_set_xalign(GTK_LABEL(label), 0.0f);
        gtk_label_set_ellipsize(GTK_LABEL(label), PANGO_ELLIPSIZE_END);
        gtk_widget_add_css_class(label, "heading");
        gtk_widget_add_css_class(label, "dim-label");
        gtk_box_append(GTK_BOX(header), label);
    }
    GtkWidget *actions = (GtkWidget *)g_object_get_data(G_OBJECT(row), "tepui-section-actions");
    if (actions) {
        gtk_widget_set_hexpand(actions, TRUE);
        gtk_widget_set_halign(actions, GTK_ALIGN_END);
        tepui_detach_from_parent(actions);
        gtk_box_append(GTK_BOX(header), actions);
    }
    gtk_list_box_row_set_header(row, header);
}

/// Titles above the rows of a sidebar that aren't empty here, with `actions` beside them.
static inline void tepui_sidebar_tabs_set_sections(GtkWidget *container, const char *const *titles, GtkWidget *const *actions, int count) {
    GtkWidget *list = container ? (GtkWidget *)g_object_get_data(G_OBJECT(container), "tepui-sidebar-tab-list") : NULL;
    if (!list) return;
    gtk_list_box_set_header_func(GTK_LIST_BOX(list), tepui_sidebar_section_header, NULL, NULL);
    for (int i = 0; i < count; i++) {
        GtkListBoxRow *row = gtk_list_box_get_row_at_index(GTK_LIST_BOX(list), i);
        if (!row) break;
        g_object_set_data_full(G_OBJECT(row), "tepui-section", titles[i][0] ? g_strdup(titles[i]) : NULL, g_free);
        // The row can outlive the buttons in the app's views.
        g_object_set_data_full(G_OBJECT(row), "tepui-section-actions", actions[i] ? g_object_ref(actions[i]) : NULL, g_object_unref);
    }
    gtk_list_box_invalidate_headers(GTK_LIST_BOX(list));
}

/// One of the boxes for views around the tabs of a sidebar, with these views in it, or NULL without any.
static inline GtkWidget *tepui_sidebar_part_box(GtkWidget *container, const char *name, GtkWidget *const *views, int count) {
    GtkWidget *box = (GtkWidget *)g_object_get_data(G_OBJECT(container), name);
    if (!box) {
        if (count == 0) return NULL;
        box = gtk_box_new(GTK_ORIENTATION_VERTICAL, 6);
        gtk_widget_set_margin_start(box, 12);
        gtk_widget_set_margin_end(box, 12);
        gtk_widget_set_margin_top(box, 6);
        gtk_widget_set_margin_bottom(box, 6);
        g_object_set_data_full(G_OBJECT(container), name, g_object_ref_sink(box), g_object_unref);
    }
    tepui_box_clear_and_append(box, views, count);
    return count ? box : NULL;
}

/// Views above the tabs of a sidebar, right below them, and at its lower end.
static inline void tepui_sidebar_tabs_set_parts(
    GtkWidget *container, GtkWidget *const *above, int above_count, GtkWidget *below, GtkWidget *bottom
) {
    GtkWidget *list = container ? (GtkWidget *)g_object_get_data(G_OBJECT(container), "tepui-sidebar-tab-list") : NULL;
    if (!list) return;
    GtkWidget *upper = tepui_sidebar_part_box(container, "tepui-sidebar-above", above, above_count);
    GtkWidget *middle = tepui_sidebar_part_box(container, "tepui-sidebar-below", &below, below ? 1 : 0);
    GtkWidget *lower = tepui_sidebar_part_box(container, "tepui-sidebar-bottom", &bottom, bottom ? 1 : 0);
    // The one that has the room left over: the box below the tabs, or their list.
    if (middle) gtk_widget_set_vexpand(middle, TRUE);
    gtk_widget_set_vexpand(list, middle == NULL);
    // A view that takes all the width it can get must not widen the sidebar.
    gtk_widget_set_hexpand(container, FALSE);
    GtkWidget *ordered[4] = { upper, list, middle, lower };
    tepui_box_clear_and_append(container, ordered, 4);
}

/// For tests: where the title above a tab is, or "" if there is none.
static inline const char *tepui_sidebar_section_title(GtkWidget *container, int index) {
    GtkWidget *list = container ? (GtkWidget *)g_object_get_data(G_OBJECT(container), "tepui-sidebar-tab-list") : NULL;
    GtkListBoxRow *row = list ? gtk_list_box_get_row_at_index(GTK_LIST_BOX(list), index) : NULL;
    GtkWidget *header = row ? gtk_list_box_row_get_header(row) : NULL;
    GtkWidget *label = header ? gtk_widget_get_first_child(header) : NULL;
    return label && GTK_IS_LABEL(label) ? gtk_label_get_text(GTK_LABEL(label)) : "";
}

static GtkWidget *tepui_find_menu_button(GtkWidget *w) {
    if (!w || GTK_IS_MENU_BUTTON(w)) return w;
    for (GtkWidget *child = gtk_widget_get_first_child(w); child; child = gtk_widget_get_next_sibling(child)) {
        GtkWidget *found = tepui_find_menu_button(child);
        if (found) return found;
    }
    return NULL;
}

static void tepui_on_title_pressed(GtkGestureClick *gesture, int presses, double x, double y, gpointer data) {
    (void)presses; (void)x; (void)y;
    GtkWidget *button = tepui_find_menu_button(GTK_WIDGET(data));
    if (!button) return; // the window moves with its bar
    gtk_gesture_set_state(GTK_GESTURE(gesture), GTK_EVENT_SEQUENCE_CLAIMED);
    gtk_menu_button_popup(GTK_MENU_BUTTON(button));
}

/// For tests.
static inline gboolean tepui_title_menu_is_open(GtkWidget *box) {
    GtkWidget *button = tepui_find_menu_button(box);
    return button && gtk_menu_button_get_active(GTK_MENU_BUTTON(button));
}

/// A title and what follows it. A click on the title opens the first menu among that.
static inline GtkWidget *tepui_title_box_new(GtkWidget *title) {
    GtkWidget *box = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 0);
    gtk_box_append(GTK_BOX(box), title);
    GtkGesture *click = gtk_gesture_click_new();
    g_signal_connect(click, "pressed", G_CALLBACK(tepui_on_title_pressed), box);
    gtk_widget_add_controller(title, GTK_EVENT_CONTROLLER(click));
    return box;
}

static inline void tepui_title_box_set_leading(GtkWidget *box, gboolean leading) {
    gtk_widget_set_halign(box, leading ? GTK_ALIGN_START : GTK_ALIGN_CENTER);
    gtk_widget_set_hexpand(box, leading);
}

static inline void tepui_box_append_moving(GtkWidget *box, GtkWidget *child) {
    if (!box || !child || gtk_widget_get_parent(child) == box) return;
    tepui_detach_from_parent(child);
    gtk_box_append(GTK_BOX(box), child);
}

/// Shows the button in place of the search field while that is empty and not used.
static inline void tepui_search_update(GtkWidget *entry) {
    GtkWidget *button = (GtkWidget *)g_object_get_data(G_OBJECT(entry), "tepui-search-button");
    if (!button) return;
    const char *text = gtk_editable_get_text(GTK_EDITABLE(entry));
    gboolean small = g_object_get_data(G_OBJECT(entry), "tepui-search-minimizes") && !(text && text[0])
        && !tepui_widget_has_focus_within(entry);
    gtk_widget_set_visible(button, small);
    gtk_widget_set_visible(entry, !small);
}

static gboolean tepui_search_update_idle(gpointer data) {
    if (gtk_widget_get_parent(GTK_WIDGET(data))) tepui_search_update(GTK_WIDGET(data));
    return G_SOURCE_REMOVE;
}

static void tepui_on_search_left(GtkEventControllerFocus *controller, gpointer data) {
    (void)controller;
    g_idle_add_full(G_PRIORITY_DEFAULT_IDLE, tepui_search_update_idle, g_object_ref(data), g_object_unref);
}

static inline void tepui_search_open(GtkWidget *entry) {
    GtkWidget *button = (GtkWidget *)g_object_get_data(G_OBJECT(entry), "tepui-search-button");
    if (!button) return;
    gtk_widget_set_visible(entry, TRUE);
    gtk_widget_grab_focus(entry);
    gtk_widget_set_visible(button, FALSE);
}

static void tepui_on_search_button(GtkButton *button, gpointer entry) {
    (void)button;
    tepui_search_open(GTK_WIDGET(entry));
}

static inline GtkWidget *tepui_search_button_new(GtkWidget *entry) {
    GtkWidget *button = gtk_button_new_from_icon_name("system-search-symbolic");
    gtk_widget_add_css_class(button, "flat");
    gtk_widget_set_halign(button, GTK_ALIGN_END);
    gtk_widget_set_tooltip_text(button, "Search");
    gtk_widget_set_visible(button, FALSE);
    g_object_set_data(G_OBJECT(entry), "tepui-search-button", button);
    g_signal_connect(button, "clicked", G_CALLBACK(tepui_on_search_button), entry);
    GtkEventController *focus = gtk_event_controller_focus_new();
    g_signal_connect(focus, "leave", G_CALLBACK(tepui_on_search_left), entry);
    gtk_widget_add_controller(entry, focus);
    return button;
}

static inline void tepui_search_set_minimizes(GtkWidget *entry, gboolean minimizes) {
    g_object_set_data(G_OBJECT(entry), "tepui-search-minimizes", GINT_TO_POINTER(minimizes));
    tepui_search_update(entry);
}

/// For tests.
static inline GtkWidget *tepui_search_button(GtkWidget *entry) {
    return entry ? (GtkWidget *)g_object_get_data(G_OBJECT(entry), "tepui-search-button") : NULL;
}

static inline void tepui_tab_bar_select_index(GtkWidget *container, int index) {
    if (!container || index < 0) return;
    AdwViewStack *stack = (AdwViewStack *)g_object_get_data(G_OBJECT(container), "tepui-adw-view-stack");
    if (stack) {
        char sel_buf[32];
        snprintf(sel_buf, sizeof(sel_buf), "tab-%d", index);
        adw_view_stack_set_visible_child_name(stack, sel_buf);
        return;
    }
    GtkWidget *list = (GtkWidget *)g_object_get_data(G_OBJECT(container), "tepui-sidebar-tab-list");
    if (list && GTK_IS_LIST_BOX(list)) {
        GtkListBoxRow *row = gtk_list_box_get_row_at_index(GTK_LIST_BOX(list), index);
        if (row) {
            gtk_list_box_select_row(GTK_LIST_BOX(list), row);
        }
    }
}

static inline const char *tepui_tab_bar_inner_type(GtkWidget *container) {
    if (!container) return "";
    GtkWidget *switcher = (GtkWidget *)g_object_get_data(G_OBJECT(container), "tepui-adw-view-switcher");
    if (switcher) return G_OBJECT_TYPE_NAME(switcher);
    GtkWidget *list = (GtkWidget *)g_object_get_data(G_OBJECT(container), "tepui-sidebar-tab-list");
    if (list) return G_OBJECT_TYPE_NAME(list);
    return "";
}

// 4. Table column GtkSizeGroup helpers
static inline void *tepui_size_group_new_horizontal(void) {
    return (void *)gtk_size_group_new(GTK_SIZE_GROUP_HORIZONTAL);
}

static inline void tepui_size_group_add(void *sg, GtkWidget *w) {
    if (sg && w) {
        gtk_size_group_add_widget(GTK_SIZE_GROUP(sg), w);
    }
}

static inline void tepui_size_group_unref(void *sg) {
    if (sg) {
        g_object_unref(G_OBJECT(sg));
    }
}

// 5. Inspector -> AdwOverlaySplitView(END)
static inline GtkWidget *tepui_inspector_new(void) {
    GtkWidget *sv = adw_overlay_split_view_new();
    adw_overlay_split_view_set_sidebar_position(ADW_OVERLAY_SPLIT_VIEW(sv), GTK_PACK_END);
    adw_overlay_split_view_set_min_sidebar_width(ADW_OVERLAY_SPLIT_VIEW(sv), 240);
    adw_overlay_split_view_set_max_sidebar_width(ADW_OVERLAY_SPLIT_VIEW(sv), 320);
    adw_overlay_split_view_set_show_sidebar(ADW_OVERLAY_SPLIT_VIEW(sv), FALSE);
    gtk_widget_set_hexpand(sv, TRUE);
    gtk_widget_set_vexpand(sv, TRUE);
    return sv;
}

static inline void tepui_inspector_configure(
    GtkWidget *sv,
    GtkWidget *content,
    GtkWidget *sidebar,
    gboolean show_sidebar,
    double width
) {
    if (!sv || !ADW_IS_OVERLAY_SPLIT_VIEW(sv)) return;
    // The larger one last: the least width can't be over the most.
    adw_overlay_split_view_set_min_sidebar_width(ADW_OVERLAY_SPLIT_VIEW(sv), 0);
    adw_overlay_split_view_set_max_sidebar_width(ADW_OVERLAY_SPLIT_VIEW(sv), width > 0 ? width : 320);
    adw_overlay_split_view_set_min_sidebar_width(ADW_OVERLAY_SPLIT_VIEW(sv), width > 0 ? width : 240);
    if (content) {
        g_object_ref(content);
        if (adw_overlay_split_view_get_content(ADW_OVERLAY_SPLIT_VIEW(sv)) != content) {
            tepui_detach_from_parent(content);
            adw_overlay_split_view_set_content(ADW_OVERLAY_SPLIT_VIEW(sv), content);
        }
        g_object_unref(content);
    } else {
        adw_overlay_split_view_set_content(ADW_OVERLAY_SPLIT_VIEW(sv), NULL);
    }
    if (sidebar) {
        g_object_ref(sidebar);
        if (adw_overlay_split_view_get_sidebar(ADW_OVERLAY_SPLIT_VIEW(sv)) != sidebar) {
            tepui_detach_from_parent(sidebar);
            adw_overlay_split_view_set_sidebar(ADW_OVERLAY_SPLIT_VIEW(sv), sidebar);
        }
        g_object_unref(sidebar);
    } else {
        adw_overlay_split_view_set_sidebar(ADW_OVERLAY_SPLIT_VIEW(sv), NULL);
    }
    adw_overlay_split_view_set_show_sidebar(ADW_OVERLAY_SPLIT_VIEW(sv), show_sidebar ? TRUE : FALSE);
}

static inline gboolean tepui_inspector_get_show_sidebar(GtkWidget *sv) {
    if (!sv || !ADW_IS_OVERLAY_SPLIT_VIEW(sv)) return FALSE;
    return adw_overlay_split_view_get_show_sidebar(ADW_OVERLAY_SPLIT_VIEW(sv));
}

// 6. SwipeActions -> Horizontal row + hover-revealed flat GtkRevealer
static inline void tepui_apply_flat_to_buttons_recursive(GtkWidget *w) {
    if (!w) return;
    if (GTK_IS_BUTTON(w)) {
        gtk_widget_add_css_class(w, "flat");
    }
    GtkWidget *child = gtk_widget_get_first_child(w);
    while (child) {
        tepui_apply_flat_to_buttons_recursive(child);
        child = gtk_widget_get_next_sibling(child);
    }
}

/// `fn` is called before the actions show, and can still make them.
static inline void tepui_swipe_actions_set_opens(GtkWidget *outer_box, tepui_void_fn fn, void *ctx) {
    if (!outer_box) return;
    g_object_set_data(G_OBJECT(outer_box), "tepui-swipe-opens", (gpointer)fn);
    g_object_set_data(G_OBJECT(outer_box), "tepui-swipe-opens-ctx", fn ? ctx : NULL);
}

static inline void tepui_swipe_actions_open(GtkWidget *outer_box) {
    tepui_void_fn opens = outer_box ? (tepui_void_fn)g_object_get_data(G_OBJECT(outer_box), "tepui-swipe-opens") : NULL;
    if (opens) opens(g_object_get_data(G_OBJECT(outer_box), "tepui-swipe-opens-ctx"));
}

static inline void tepui_swipe_motion_enter(GtkEventControllerMotion *ctrl, double x, double y, gpointer user_data) {
    (void)x; (void)y;
    tepui_swipe_actions_open(gtk_event_controller_get_widget(GTK_EVENT_CONTROLLER(ctrl)));
    GtkWidget *rev = (GtkWidget *)user_data;
    if (rev && GTK_IS_REVEALER(rev)) {
        gtk_revealer_set_reveal_child(GTK_REVEALER(rev), TRUE);
    }
}

static inline void tepui_swipe_motion_leave(GtkEventControllerMotion *ctrl, gpointer user_data) {
    (void)ctrl;
    GtkWidget *rev = (GtkWidget *)user_data;
    if (rev && GTK_IS_REVEALER(rev)) {
        gtk_revealer_set_reveal_child(GTK_REVEALER(rev), FALSE);
    }
}

static inline void tepui_test_swipe_enter(GtkWidget *outer_box) {
    if (!outer_box) return;
    tepui_swipe_actions_open(outer_box);
    GtkWidget *rev = (GtkWidget *)g_object_get_data(G_OBJECT(outer_box), "tepui-swipe-revealer");
    if (rev) gtk_revealer_set_reveal_child(GTK_REVEALER(rev), TRUE);
}

static inline void tepui_swipe_actions_configure(
    GtkWidget *outer_box,
    GtkWidget *content,
    GtkWidget *actions_widget,
    gboolean is_leading
) {
    if (!outer_box || !GTK_IS_BOX(outer_box)) return;
    GtkWidget *rev = (GtkWidget *)g_object_get_data(G_OBJECT(outer_box), "tepui-swipe-revealer");
    if (!rev) {
        rev = gtk_revealer_new();
        gtk_revealer_set_transition_duration(GTK_REVEALER(rev), 160);
        gtk_revealer_set_reveal_child(GTK_REVEALER(rev), FALSE);
        g_object_set_data(G_OBJECT(outer_box), "tepui-swipe-revealer", rev);
        GtkEventController *motion = gtk_event_controller_motion_new();
        g_signal_connect(motion, "enter", G_CALLBACK(tepui_swipe_motion_enter), rev);
        g_signal_connect(motion, "leave", G_CALLBACK(tepui_swipe_motion_leave), rev);
        gtk_widget_add_controller(outer_box, motion);
    }
    gtk_revealer_set_transition_type(
        GTK_REVEALER(rev),
        is_leading ? GTK_REVEALER_TRANSITION_TYPE_SLIDE_RIGHT : GTK_REVEALER_TRANSITION_TYPE_SLIDE_LEFT
    );
    if (actions_widget) {
        g_object_ref(actions_widget);
        if (gtk_revealer_get_child(GTK_REVEALER(rev)) != actions_widget) {
            tepui_detach_from_parent(actions_widget);
            gtk_revealer_set_child(GTK_REVEALER(rev), actions_widget);
        }
        tepui_apply_flat_to_buttons_recursive(actions_widget);
        g_object_unref(actions_widget);
    } else {
        gtk_revealer_set_child(GTK_REVEALER(rev), NULL);
    }
    if (content) {
        gtk_widget_set_hexpand(content, TRUE);
    }
    GtkWidget *ordered[2];
    int n = 0;
    if (is_leading) {
        ordered[n++] = rev;
        if (content) ordered[n++] = content;
    } else {
        if (content) ordered[n++] = content;
        ordered[n++] = rev;
    }
    g_object_ref(rev);
    if (content) g_object_ref(content);
    tepui_box_clear_and_append(outer_box, ordered, n);
    if (content) g_object_unref(content);
    g_object_unref(rev);
}

// 7. TextEditor -> Framed GtkScrolledWindow + word-wrapping padded GtkTextView
static inline void tepui_text_editor_set_frame(GtkWidget *w, int has_frame) {
    if (w && GTK_IS_SCROLLED_WINDOW(w)) gtk_scrolled_window_set_has_frame(GTK_SCROLLED_WINDOW(w), has_frame != 0);
}

static inline GtkWidget *tepui_text_editor_new(void) {
    GtkWidget *sw = gtk_scrolled_window_new();
    gtk_scrolled_window_set_has_frame(GTK_SCROLLED_WINDOW(sw), TRUE);
    gtk_scrolled_window_set_policy(GTK_SCROLLED_WINDOW(sw), GTK_POLICY_NEVER, GTK_POLICY_AUTOMATIC);
    gtk_scrolled_window_set_min_content_height(GTK_SCROLLED_WINDOW(sw), 96);
    gtk_widget_set_hexpand(sw, TRUE);
    gtk_widget_set_vexpand(sw, TRUE);
    gtk_widget_add_css_class(sw, "tepui-text-editor");

    GtkWidget *tv = gtk_text_view_new();
    gtk_text_view_set_wrap_mode(GTK_TEXT_VIEW(tv), GTK_WRAP_WORD_CHAR);
    gtk_text_view_set_top_margin(GTK_TEXT_VIEW(tv), 8);
    gtk_text_view_set_bottom_margin(GTK_TEXT_VIEW(tv), 8);
    gtk_text_view_set_left_margin(GTK_TEXT_VIEW(tv), 10);
    gtk_text_view_set_right_margin(GTK_TEXT_VIEW(tv), 10);
    gtk_widget_set_hexpand(tv, TRUE);
    gtk_widget_set_vexpand(tv, TRUE);

    gtk_scrolled_window_set_child(GTK_SCROLLED_WINDOW(sw), tv);
    g_object_set_data(G_OBJECT(sw), "tepui-text-view", tv);
    return sw;
}

static inline GtkWidget *tepui_text_editor_get_view(GtkWidget *editor) {
    if (!editor) return NULL;
    if (GTK_IS_TEXT_VIEW(editor)) return editor;
    return (GtkWidget *)g_object_get_data(G_OBJECT(editor), "tepui-text-view");
}

// 8. GroupBox -> Native .card vertical GtkBox with .heading title or customLabel
static inline GtkWidget *tepui_group_box_new(void) {
    GtkWidget *box = gtk_box_new(GTK_ORIENTATION_VERTICAL, 8);
    gtk_widget_add_css_class(box, "card");
    gtk_widget_add_css_class(box, "tepui-group-box");
    gtk_widget_set_hexpand(box, TRUE);
    return box;
}

static inline void tepui_group_box_configure(
    GtkWidget *box,
    const char *title,
    GtkWidget *custom_label,
    GtkWidget *content
) {
    if (!box || !GTK_IS_BOX(box)) return;
    GtkWidget *title_lbl = (GtkWidget *)g_object_get_data(G_OBJECT(box), "tepui-group-title");
    GtkWidget *items[3];
    int n = 0;
    if (custom_label) {
        g_object_ref(custom_label);
        items[n++] = custom_label;
    } else if (title && title[0] != '\0') {
        if (!title_lbl) {
            title_lbl = gtk_label_new(title);
            gtk_widget_add_css_class(title_lbl, "heading");
            gtk_label_set_xalign(GTK_LABEL(title_lbl), 0.0f);
            g_object_ref_sink(title_lbl);
            g_object_set_data_full(G_OBJECT(box), "tepui-group-title", title_lbl, g_object_unref);
        } else {
            gtk_label_set_text(GTK_LABEL(title_lbl), title);
        }
        items[n++] = title_lbl;
    }
    if (content) {
        g_object_ref(content);
        items[n++] = content;
    }
    tepui_box_clear_and_append(box, items, n);
    if (custom_label) g_object_unref(custom_label);
    if (content) g_object_unref(content);
}

// 9. DisclosureGroup custom label widget helper
static inline void tepui_expander_set_label_widget(GtkWidget *expander, GtkWidget *label_widget) {
    if (!expander || !GTK_IS_EXPANDER(expander)) return;
    if (label_widget) {
        g_object_ref(label_widget);
        if (gtk_expander_get_label_widget(GTK_EXPANDER(expander)) != label_widget) {
            tepui_detach_from_parent(label_widget);
            gtk_expander_set_label_widget(GTK_EXPANDER(expander), label_widget);
        }
        g_object_unref(label_widget);
    } else {
        gtk_expander_set_label_widget(GTK_EXPANDER(expander), NULL);
    }
}

// 10. Picker -> AdwToggleGroup (segmented, libadwaita >= 1.7) with linked GtkToggleButton box fallback (< 1.7)
#if ADW_CHECK_VERSION(1, 7, 0)
static inline void tepui_on_toggle_group_active_changed(GObject *obj, GParamSpec *pspec, gpointer user_data) {
    (void)pspec;
    tepui_tab_select_closure *c = (tepui_tab_select_closure *)user_data;
    if (!c || !c->fn) return;
    if (GPOINTER_TO_INT(g_object_get_data(obj, "tepui-syncing-toggle-group")) != 0) return;
    guint active = adw_toggle_group_get_active(ADW_TOGGLE_GROUP(obj));
    if (active != GTK_INVALID_LIST_POSITION) {
        c->fn(c->ctx, (int)active);
    }
}

static inline GtkWidget *tepui_toggle_group_new(void) {
    return adw_toggle_group_new();
}

static inline void tepui_toggle_group_configure(
    GtkWidget *group,
    const char *const *options,
    int count,
    int selected,
    tepui_int_fn fn,
    void *ctx
) {
    if (!group || !ADW_IS_TOGGLE_GROUP(group)) return;
    if (fn && g_object_get_data(G_OBJECT(group), "tepui-tg-connected") == NULL) {
        tepui_tab_select_closure *c = (tepui_tab_select_closure *)malloc(sizeof(tepui_tab_select_closure));
        if (c) {
            c->fn = fn;
            c->ctx = ctx;
            g_signal_connect_data(
                G_OBJECT(group),
                "notify::active",
                G_CALLBACK(tepui_on_toggle_group_active_changed),
                c,
                tepui_free_closure,
                (GConnectFlags)0
            );
            g_object_set_data(G_OBJECT(group), "tepui-tg-connected", GINT_TO_POINTER(1));
        }
    }
    g_object_set_data(G_OBJECT(group), "tepui-syncing-toggle-group", GINT_TO_POINTER(1));
    adw_toggle_group_remove_all(ADW_TOGGLE_GROUP(group));
    for (int i = 0; i < count; i++) {
        AdwToggle *t = adw_toggle_new();
        adw_toggle_set_label(t, (options && options[i]) ? options[i] : "");
        adw_toggle_group_add(ADW_TOGGLE_GROUP(group), t);
    }
    if (count > 0 && selected >= 0 && selected < count) {
        adw_toggle_group_set_active(ADW_TOGGLE_GROUP(group), (guint)selected);
    }
    g_object_set_data(G_OBJECT(group), "tepui-syncing-toggle-group", GINT_TO_POINTER(0));
}

static inline void tepui_toggle_group_set_active(GtkWidget *group, int index) {
    if (!group || !ADW_IS_TOGGLE_GROUP(group) || index < 0) return;
    adw_toggle_group_set_active(ADW_TOGGLE_GROUP(group), (guint)index);
}

static inline int tepui_toggle_group_get_count(GtkWidget *group) {
    if (!group || !ADW_IS_TOGGLE_GROUP(group)) return 0;
    return (int)adw_toggle_group_get_n_toggles(ADW_TOGGLE_GROUP(group));
}
#else
typedef struct {
    tepui_int_fn fn;
    void *ctx;
    GtkWidget *group;
    int index;
} tepui_toggle_box_item_closure;

static inline void tepui_on_toggle_box_item_toggled(GtkToggleButton *btn, gpointer user_data) {
    tepui_toggle_box_item_closure *c = (tepui_toggle_box_item_closure *)user_data;
    if (!c || !c->fn || !c->group) return;
    if (GPOINTER_TO_INT(g_object_get_data(G_OBJECT(c->group), "tepui-syncing-toggle-group")) != 0) return;
    if (gtk_toggle_button_get_active(btn)) {
        c->fn(c->ctx, c->index);
    }
}

static inline GtkWidget *tepui_toggle_group_new(void) {
    GtkWidget *box = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 0);
    gtk_widget_add_css_class(box, "linked");
    return box;
}

static inline void tepui_toggle_group_configure(
    GtkWidget *group,
    const char *const *options,
    int count,
    int selected,
    tepui_int_fn fn,
    void *ctx
) {
    if (!group || !GTK_IS_BOX(group)) return;
    g_object_set_data(G_OBJECT(group), "tepui-syncing-toggle-group", GINT_TO_POINTER(1));
    GtkWidget *child = gtk_widget_get_first_child(group);
    while (child) {
        GtkWidget *next = gtk_widget_get_next_sibling(child);
        gtk_box_remove(GTK_BOX(group), child);
        child = next;
    }
    GtkWidget *first_btn = NULL;
    for (int i = 0; i < count; i++) {
        GtkWidget *btn = gtk_toggle_button_new_with_label((options && options[i]) ? options[i] : "");
        if (!first_btn) {
            first_btn = btn;
        } else {
            gtk_toggle_button_set_group(GTK_TOGGLE_BUTTON(btn), GTK_TOGGLE_BUTTON(first_btn));
        }
        if (i == selected) {
            gtk_toggle_button_set_active(GTK_TOGGLE_BUTTON(btn), TRUE);
        }
        if (fn) {
            tepui_toggle_box_item_closure *c = (tepui_toggle_box_item_closure *)malloc(sizeof(tepui_toggle_box_item_closure));
            if (c) {
                c->fn = fn;
                c->ctx = ctx;
                c->group = group;
                c->index = i;
                g_signal_connect_data(
                    G_OBJECT(btn),
                    "toggled",
                    G_CALLBACK(tepui_on_toggle_box_item_toggled),
                    c,
                    tepui_free_closure,
                    (GConnectFlags)0
                );
            }
        }
        gtk_box_append(GTK_BOX(group), btn);
    }
    g_object_set_data(G_OBJECT(group), "tepui-syncing-toggle-group", GINT_TO_POINTER(0));
}

static inline void tepui_toggle_group_set_active(GtkWidget *group, int index) {
    if (!group || !GTK_IS_BOX(group) || index < 0) return;
    int i = 0;
    for (GtkWidget *child = gtk_widget_get_first_child(group); child; child = gtk_widget_get_next_sibling(child), i++) {
        if (i == index && GTK_IS_TOGGLE_BUTTON(child)) {
            gtk_toggle_button_set_active(GTK_TOGGLE_BUTTON(child), TRUE);
            return;
        }
    }
}

static inline int tepui_toggle_group_get_count(GtkWidget *group) {
    if (!group || !GTK_IS_BOX(group)) return 0;
    int count = 0;
    for (GtkWidget *child = gtk_widget_get_first_child(group); child; child = gtk_widget_get_next_sibling(child)) {
        count++;
    }
    return count;
}
#endif

// 11. DatePicker -> Compact labeled GtkMenuButton + GtkPopover(GtkCalendar + Time SpinButtons)
typedef struct {
    tepui_double_fn fn;
    void *ctx;
    GtkWidget *root_box;
} tepui_date_picker_closure;

static inline double tepui_date_picker_compute_unix(GtkWidget *root_box) {
    if (!root_box) return 0.0;
    GtkWidget *cal = (GtkWidget *)g_object_get_data(G_OBJECT(root_box), "tepui-dp-calendar");
    GtkWidget *hour_spin = (GtkWidget *)g_object_get_data(G_OBJECT(root_box), "tepui-dp-hour");
    GtkWidget *min_spin = (GtkWidget *)g_object_get_data(G_OBJECT(root_box), "tepui-dp-minute");
    GDateTime *cal_dt = cal ? gtk_calendar_get_date(GTK_CALENDAR(cal)) : g_date_time_new_now_local();
    int year = g_date_time_get_year(cal_dt);
    int month = g_date_time_get_month(cal_dt);
    int day = g_date_time_get_day_of_month(cal_dt);
    int hour = hour_spin ? gtk_spin_button_get_value_as_int(GTK_SPIN_BUTTON(hour_spin)) : 0;
    int minute = min_spin ? gtk_spin_button_get_value_as_int(GTK_SPIN_BUTTON(min_spin)) : 0;
    g_date_time_unref(cal_dt);
    GDateTime *combined = g_date_time_new_local(year, month, day, hour, minute, 0.0);
    if (!combined) return 0.0;
    double ts = (double)g_date_time_to_unix(combined);
    g_date_time_unref(combined);
    return ts;
}

static inline void tepui_date_picker_refresh_button_label(GtkWidget *root_box) {
    if (!root_box) return;
    GtkWidget *menu_btn = (GtkWidget *)g_object_get_data(G_OBJECT(root_box), "tepui-dp-button");
    GtkWidget *cal = (GtkWidget *)g_object_get_data(G_OBJECT(root_box), "tepui-dp-calendar");
    GtkWidget *hour_spin = (GtkWidget *)g_object_get_data(G_OBJECT(root_box), "tepui-dp-hour");
    GtkWidget *min_spin = (GtkWidget *)g_object_get_data(G_OBJECT(root_box), "tepui-dp-minute");
    gboolean show_date = GPOINTER_TO_INT(g_object_get_data(G_OBJECT(root_box), "tepui-dp-show-date")) != 0;
    gboolean show_time = GPOINTER_TO_INT(g_object_get_data(G_OBJECT(root_box), "tepui-dp-show-time")) != 0;
    if (!menu_btn || !cal) return;
    GDateTime *cal_dt = gtk_calendar_get_date(GTK_CALENDAR(cal));
    int year = g_date_time_get_year(cal_dt);
    int month = g_date_time_get_month(cal_dt);
    int day = g_date_time_get_day_of_month(cal_dt);
    g_date_time_unref(cal_dt);
    int hour = hour_spin ? gtk_spin_button_get_value_as_int(GTK_SPIN_BUTTON(hour_spin)) : 0;
    int minute = min_spin ? gtk_spin_button_get_value_as_int(GTK_SPIN_BUTTON(min_spin)) : 0;
    char buf[64];
    if (show_date && show_time) {
        snprintf(buf, sizeof(buf), "%04d-%02d-%02d %02d:%02d", year, month, day, hour, minute);
    } else if (show_time) {
        snprintf(buf, sizeof(buf), "%02d:%02d", hour, minute);
    } else {
        snprintf(buf, sizeof(buf), "%04d-%02d-%02d", year, month, day);
    }
    gtk_menu_button_set_label(GTK_MENU_BUTTON(menu_btn), buf);
}

static inline void tepui_on_date_picker_changed(GtkWidget *widget, gpointer user_data) {
    (void)widget;
    tepui_date_picker_closure *c = (tepui_date_picker_closure *)user_data;
    if (!c || !c->root_box) return;
    if (GPOINTER_TO_INT(g_object_get_data(G_OBJECT(c->root_box), "tepui-dp-syncing")) != 0) return;
    tepui_date_picker_refresh_button_label(c->root_box);
    if (c->fn) {
        c->fn(c->ctx, tepui_date_picker_compute_unix(c->root_box));
    }
}

static inline GtkWidget *tepui_date_picker_new(void) {
    GtkWidget *root = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 10);
    gtk_widget_set_hexpand(root, TRUE);
    GtkWidget *title_lbl = gtk_label_new("");
    gtk_label_set_xalign(GTK_LABEL(title_lbl), 0.0f);
    gtk_widget_set_hexpand(title_lbl, TRUE);
    GtkWidget *menu_btn = gtk_menu_button_new();
    gtk_menu_button_set_label(GTK_MENU_BUTTON(menu_btn), "Select Date");
    GtkWidget *pop = gtk_popover_new();
    GtkWidget *pop_box = gtk_box_new(GTK_ORIENTATION_VERTICAL, 8);
    gtk_widget_set_margin_top(pop_box, 8);
    gtk_widget_set_margin_bottom(pop_box, 8);
    gtk_widget_set_margin_start(pop_box, 8);
    gtk_widget_set_margin_end(pop_box, 8);
    GtkWidget *cal = gtk_calendar_new();
    GtkWidget *time_box = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 6);
    gtk_widget_set_halign(time_box, GTK_ALIGN_CENTER);
    GtkWidget *hour_spin = gtk_spin_button_new_with_range(0, 23, 1);
    gtk_spin_button_set_wrap(GTK_SPIN_BUTTON(hour_spin), TRUE);
    GtkWidget *colon_lbl = gtk_label_new(":");
    GtkWidget *min_spin = gtk_spin_button_new_with_range(0, 59, 1);
    gtk_spin_button_set_wrap(GTK_SPIN_BUTTON(min_spin), TRUE);
    gtk_box_append(GTK_BOX(time_box), hour_spin);
    gtk_box_append(GTK_BOX(time_box), colon_lbl);
    gtk_box_append(GTK_BOX(time_box), min_spin);
    gtk_box_append(GTK_BOX(pop_box), cal);
    gtk_box_append(GTK_BOX(pop_box), time_box);
    gtk_popover_set_child(GTK_POPOVER(pop), pop_box);
    gtk_menu_button_set_popover(GTK_MENU_BUTTON(menu_btn), pop);

    gtk_box_append(GTK_BOX(root), title_lbl);
    gtk_box_append(GTK_BOX(root), menu_btn);

    g_object_set_data(G_OBJECT(root), "tepui-dp-label", title_lbl);
    g_object_set_data(G_OBJECT(root), "tepui-dp-button", menu_btn);
    g_object_set_data(G_OBJECT(root), "tepui-dp-calendar", cal);
    g_object_set_data(G_OBJECT(root), "tepui-dp-time-box", time_box);
    g_object_set_data(G_OBJECT(root), "tepui-dp-hour", hour_spin);
    g_object_set_data(G_OBJECT(root), "tepui-dp-minute", min_spin);
    g_object_set_data(G_OBJECT(root), "tepui-dp-show-date", GINT_TO_POINTER(1));
    g_object_set_data(G_OBJECT(root), "tepui-dp-show-time", GINT_TO_POINTER(0));
    return root;
}

static inline void tepui_date_picker_configure(
    GtkWidget *root,
    const char *title,
    double unix_time,
    gboolean show_date,
    gboolean show_time
) {
    if (!root) return;
    GtkWidget *lbl = (GtkWidget *)g_object_get_data(G_OBJECT(root), "tepui-dp-label");
    GtkWidget *cal = (GtkWidget *)g_object_get_data(G_OBJECT(root), "tepui-dp-calendar");
    GtkWidget *time_box = (GtkWidget *)g_object_get_data(G_OBJECT(root), "tepui-dp-time-box");
    GtkWidget *hour_spin = (GtkWidget *)g_object_get_data(G_OBJECT(root), "tepui-dp-hour");
    GtkWidget *min_spin = (GtkWidget *)g_object_get_data(G_OBJECT(root), "tepui-dp-minute");
    if (lbl) {
        gtk_label_set_text(GTK_LABEL(lbl), title ? title : "");
        gtk_widget_set_visible(lbl, (title && title[0] != '\0') ? TRUE : FALSE);
    }
    if (cal) gtk_widget_set_visible(cal, show_date ? TRUE : FALSE);
    if (time_box) gtk_widget_set_visible(time_box, show_time ? TRUE : FALSE);
    g_object_set_data(G_OBJECT(root), "tepui-dp-show-date", GINT_TO_POINTER(show_date ? 1 : 0));
    g_object_set_data(G_OBJECT(root), "tepui-dp-show-time", GINT_TO_POINTER(show_time ? 1 : 0));

    g_object_set_data(G_OBJECT(root), "tepui-dp-syncing", GINT_TO_POINTER(1));
    GDateTime *dt = g_date_time_new_from_unix_local((gint64)unix_time);
    if (dt) {
        if (cal) gtk_calendar_select_day(GTK_CALENDAR(cal), dt);
        if (hour_spin) gtk_spin_button_set_value(GTK_SPIN_BUTTON(hour_spin), (double)g_date_time_get_hour(dt));
        if (min_spin) gtk_spin_button_set_value(GTK_SPIN_BUTTON(min_spin), (double)g_date_time_get_minute(dt));
        g_date_time_unref(dt);
    }
    tepui_date_picker_refresh_button_label(root);
    g_object_set_data(G_OBJECT(root), "tepui-dp-syncing", GINT_TO_POINTER(0));
}

static inline void tepui_date_picker_connect_changed(GtkWidget *root, tepui_double_fn fn, void *ctx) {
    if (!root || !fn) return;
    if (g_object_get_data(G_OBJECT(root), "tepui-dp-connected") != NULL) return;
    GtkWidget *cal = (GtkWidget *)g_object_get_data(G_OBJECT(root), "tepui-dp-calendar");
    GtkWidget *hour_spin = (GtkWidget *)g_object_get_data(G_OBJECT(root), "tepui-dp-hour");
    GtkWidget *min_spin = (GtkWidget *)g_object_get_data(G_OBJECT(root), "tepui-dp-minute");
    if (cal) {
        tepui_date_picker_closure *c = (tepui_date_picker_closure *)malloc(sizeof(tepui_date_picker_closure));
        if (c) {
            c->fn = fn; c->ctx = ctx; c->root_box = root;
            g_signal_connect_data(G_OBJECT(cal), "day-selected", G_CALLBACK(tepui_on_date_picker_changed), c, tepui_free_closure, (GConnectFlags)0);
        }
    }
    if (hour_spin) {
        tepui_date_picker_closure *c = (tepui_date_picker_closure *)malloc(sizeof(tepui_date_picker_closure));
        if (c) {
            c->fn = fn; c->ctx = ctx; c->root_box = root;
            g_signal_connect_data(G_OBJECT(hour_spin), "value-changed", G_CALLBACK(tepui_on_date_picker_changed), c, tepui_free_closure, (GConnectFlags)0);
        }
    }
    if (min_spin) {
        tepui_date_picker_closure *c = (tepui_date_picker_closure *)malloc(sizeof(tepui_date_picker_closure));
        if (c) {
            c->fn = fn; c->ctx = ctx; c->root_box = root;
            g_signal_connect_data(G_OBJECT(min_spin), "value-changed", G_CALLBACK(tepui_on_date_picker_changed), c, tepui_free_closure, (GConnectFlags)0);
        }
    }
    g_object_set_data(G_OBJECT(root), "tepui-dp-connected", GINT_TO_POINTER(1));
}

static inline const char *tepui_date_picker_get_button_label(GtkWidget *root) {
    if (!root) return "";
    GtkWidget *menu_btn = (GtkWidget *)g_object_get_data(G_OBJECT(root), "tepui-dp-button");
    if (!menu_btn || !GTK_IS_MENU_BUTTON(menu_btn)) return "";
    const char *lbl = gtk_menu_button_get_label(GTK_MENU_BUTTON(menu_btn));
    return lbl ? lbl : "";
}

// 12. SecureField peek icon + placeholder + activate
static inline void tepui_password_entry_configure(GtkWidget *entry, const char *placeholder) {
    if (!entry || !GTK_IS_PASSWORD_ENTRY(entry)) return;
    gtk_password_entry_set_show_peek_icon(GTK_PASSWORD_ENTRY(entry), TRUE);
    g_object_set(G_OBJECT(entry), "placeholder-text", placeholder ? placeholder : "", NULL);
}

static inline gboolean tepui_password_entry_has_peek_icon(GtkWidget *entry) {
    if (!entry || !GTK_IS_PASSWORD_ENTRY(entry)) return FALSE;
    return gtk_password_entry_get_show_peek_icon(GTK_PASSWORD_ENTRY(entry));
}

// 13. Orientable Divider helper
static inline void tepui_orientable_set_vertical(GtkWidget *w, gboolean is_vertical) {
    if (!w || !GTK_IS_ORIENTABLE(w)) return;
    gtk_orientable_set_orientation(
        GTK_ORIENTABLE(w),
        is_vertical ? GTK_ORIENTATION_VERTICAL : GTK_ORIENTATION_HORIZONTAL
    );
}

// 14. Freedesktop Icon Theme probe & search path registration
static inline gboolean tepui_icon_theme_has_icon(const char *icon_name) {
    if (!icon_name || icon_name[0] == '\0') return FALSE;
    GdkDisplay *display = gdk_display_get_default();
    if (!display) return FALSE;
    GtkIconTheme *theme = gtk_icon_theme_get_for_display(display);
    if (!theme) return FALSE;
    return gtk_icon_theme_has_icon(theme, icon_name);
}

static inline void tepui_icon_theme_add_search_path(const char *path) {
    if (!path || path[0] == '\0') return;
    GdkDisplay *display = gdk_display_get_default();
    if (!display) return;
    GtkIconTheme *theme = gtk_icon_theme_get_for_display(display);
    if (!theme) return;
    gtk_icon_theme_add_search_path(theme, path);
}

// 15. Dark-Mode & PangoCairo Canvas helpers
static inline gboolean tepui_is_dark_mode(void) {
    AdwStyleManager *sm = adw_style_manager_get_default();
    return sm ? adw_style_manager_get_dark(sm) : FALSE;
}

static inline void tepui_widget_get_fg_rgba(GtkWidget *w, double *r, double *g, double *b, double *a) {
    GdkRGBA rgba = { 0.12, 0.12, 0.12, 1.0 };
    if (w) {
        gtk_widget_get_color(w, &rgba);
    } else if (tepui_is_dark_mode()) {
        rgba.red = 1.0; rgba.green = 1.0; rgba.blue = 1.0; rgba.alpha = 1.0;
    }
    if (r) *r = rgba.red;
    if (g) *g = rgba.green;
    if (b) *b = rgba.blue;
    if (a) *a = rgba.alpha;
}

/// Of a label that is never shown: what canvases draw has the font of the texts around them, also before they are on screen.
static inline PangoContext *tepui_canvas_text_context(void) {
    static GtkWidget *label = NULL;
    if (!label) label = g_object_ref_sink(gtk_label_new(""));
    return gtk_widget_get_pango_context(label);
}

static inline double tepui_canvas_text_resolution(void) {
    double resolution = pango_cairo_context_get_resolution(tepui_canvas_text_context());
    return resolution > 0 ? resolution : 96;
}

static inline PangoLayout *tepui_canvas_text_layout(const char *markup, double width, int line_limit, int alignment) {
    PangoLayout *layout = pango_layout_new(tepui_canvas_text_context());
    pango_layout_set_markup(layout, markup ? markup : "", -1);
    pango_layout_set_wrap(layout, PANGO_WRAP_WORD_CHAR);
    if (width >= 0) pango_layout_set_width(layout, (int)(width * PANGO_SCALE + 0.999));
    if (line_limit > 0) {
        pango_layout_set_height(layout, -line_limit);
        pango_layout_set_ellipsize(layout, PANGO_ELLIPSIZE_END);
    }
    pango_layout_set_alignment(layout, alignment == 1 ? PANGO_ALIGN_CENTER : alignment == 2 ? PANGO_ALIGN_RIGHT : PANGO_ALIGN_LEFT);
    return layout;
}

/// Calls `line` for each line, with its place in the UTF-8 text and its size, and `edge` for each byte of it and its end.
static inline void tepui_canvas_text_measure(
    const char *markup, double width, int line_limit, int alignment, double *out_width, double *out_height, int *is_truncated,
    void (*line)(void *context, int start, int length, double x, double baseline, double width, double ascent, double descent),
    void (*edge)(void *context, int index, double x), void *context
) {
    PangoLayout *layout = tepui_canvas_text_layout(markup, width, line_limit, alignment);
    PangoRectangle all;
    pango_layout_get_extents(layout, NULL, &all);
    *out_width = (double)all.width / PANGO_SCALE;
    *out_height = (double)all.height / PANGO_SCALE;
    *is_truncated = pango_layout_is_ellipsized(layout);
    PangoLayoutIter *iter = pango_layout_get_iter(layout);
    do {
        PangoLayoutLine *each = pango_layout_iter_get_line_readonly(iter);
        PangoRectangle size;
        pango_layout_iter_get_line_extents(iter, NULL, &size);
        int baseline = pango_layout_iter_get_baseline(iter);
        int start = pango_layout_line_get_start_index(each), length = pango_layout_line_get_length(each);
        double x = (double)size.x / PANGO_SCALE;
        line(context, start, length, x, (double)baseline / PANGO_SCALE, (double)size.width / PANGO_SCALE,
             (double)(baseline - size.y) / PANGO_SCALE, (double)(size.y + size.height - baseline) / PANGO_SCALE);
        for (int index = start; index <= start + length; index++) {
            int at = 0;
            pango_layout_line_index_to_x(each, index, FALSE, &at);
            edge(context, index, x + (double)at / PANGO_SCALE);
        }
    } while (pango_layout_iter_next_line(iter));
    pango_layout_iter_free(iter);
    g_object_unref(layout);
}

static inline void tepui_cairo_draw_canvas_text(
    cairo_t *cr, const char *markup, double width, int line_limit, int alignment, double x, double y, double anchor_x, double anchor_y
) {
    if (!cr) return;
    PangoLayout *layout = tepui_canvas_text_layout(markup, width, line_limit, alignment);
    PangoRectangle all;
    pango_layout_get_extents(layout, NULL, &all);
    cairo_save(cr);
    // With a width the lines are placed in it, and the text begins where the leftmost one does.
    double left = anchor_x != 0 ? (double)all.x / PANGO_SCALE : 0;
    cairo_move_to(cr, x - left - anchor_x * all.width / PANGO_SCALE, y - anchor_y * all.height / PANGO_SCALE);
    pango_cairo_show_layout(cr, layout);
    // Pango would draw GTK's next text with the opacity of this one's last part.
    pango_layout_set_attributes(layout, NULL);
    pango_layout_set_text(layout, " ", 1);
    pango_cairo_show_layout(cr, layout);
    cairo_restore(cr);
    g_object_unref(layout);
}

/// The numbers of the ends and corners are cairo's own.
static inline void tepui_cairo_set_line_ends(cairo_t *cr, int cap, int join, double miter_limit) {
    if (!cr) return;
    cairo_set_line_cap(cr, (cairo_line_cap_t)cap);
    cairo_set_line_join(cr, (cairo_line_join_t)join);
    cairo_set_miter_limit(cr, miter_limit);
}

static inline void tepui_cairo_set_dash(cairo_t *cr, const double *dashes, int count, double offset) {
    if (!cr) return;
    if (dashes && count > 0) {
        cairo_set_dash(cr, dashes, count, offset);
    } else {
        cairo_set_dash(cr, NULL, 0, 0.0);
    }
}

static inline void tepui_cairo_arc_dir(
    cairo_t *cr,
    double cx,
    double cy,
    double r,
    double a1,
    double a2,
    gboolean clockwise
) {
    if (!cr) return;
    if (clockwise) {
        cairo_arc(cr, cx, cy, r, a1, a2);
    } else {
        cairo_arc_negative(cr, cx, cy, r, a1, a2);
    }
}

// 16. Geometry Observer & Custom Layout Positioning
typedef void (*tepui_size_fn)(void *ctx, double width, double height);

// Observers look after each frame the window draws anyway. (A tick callback would make it draw all
// the time.)
typedef struct {
    tepui_size_fn fn;
    void *ctx;
    GtkWidget *widget;
    GdkFrameClock *clock;
    gboolean is_position;
    gboolean reported;
    graphene_point_t last;
} tepui_frame_observer;

static inline void tepui_on_frame_drawn(GdkFrameClock *clock, gpointer user_data) {
    (void)clock;
    tepui_frame_observer *o = (tepui_frame_observer *)user_data;
    GtkWidget *w = o->widget;
    graphene_point_t now;
    if (o->is_position) {
        GtkRoot *root = gtk_widget_get_root(w);
        if (!root || !gtk_widget_compute_point(w, GTK_WIDGET(root), &GRAPHENE_POINT_INIT(0, 0), &now)) return;
    } else {
        now = GRAPHENE_POINT_INIT(gtk_widget_get_width(w), gtk_widget_get_height(w));
        if (now.x <= 0 && now.y <= 0) return;
    }
    if (o->reported && graphene_point_near(&now, &o->last, 0.25f)) return;
    o->reported = TRUE;
    o->last = now;
    o->fn(o->ctx, now.x, now.y); // may remove the observer
}

static inline void tepui_on_observed_unmap(GtkWidget *w, gpointer user_data) {
    (void)w;
    tepui_frame_observer *o = (tepui_frame_observer *)user_data;
    if (!o->clock) return;
    g_signal_handlers_disconnect_by_data(o->clock, o);
    g_clear_object(&o->clock);
}

static inline void tepui_on_observed_map(GtkWidget *w, gpointer user_data) {
    tepui_frame_observer *o = (tepui_frame_observer *)user_data;
    tepui_on_observed_unmap(w, o);
    GdkFrameClock *clock = gtk_widget_get_frame_clock(w);
    if (!clock) return;
    o->clock = (GdkFrameClock *)g_object_ref(clock);
    g_signal_connect(clock, "after-paint", G_CALLBACK(tepui_on_frame_drawn), o);
    gtk_widget_queue_draw(w);
}

static inline const char *tepui_frame_observer_key(guint id) {
    return id == 1 ? "tepui-size-observer" : id == 2 ? "tepui-position-observer" : "tepui-section-observer";
}

static inline void tepui_widget_remove_geometry_observer(GtkWidget *w, guint id) {
    tepui_frame_observer *o = w && id ? (tepui_frame_observer *)g_object_steal_data(G_OBJECT(w), tepui_frame_observer_key(id)) : NULL;
    if (!o) return;
    tepui_on_observed_unmap(w, o);
    g_signal_handlers_disconnect_by_data(w, o);
    g_free(o);
}

static inline guint tepui_frame_observer_add(GtkWidget *w, guint id, tepui_size_fn fn, void *ctx) {
    if (!w || !fn) return 0;
    tepui_widget_remove_geometry_observer(w, id);
    tepui_frame_observer *o = g_new0(tepui_frame_observer, 1);
    o->fn = fn;
    o->ctx = ctx;
    o->widget = w;
    o->is_position = id != 1;
    g_object_set_data(G_OBJECT(w), tepui_frame_observer_key(id), o);
    g_signal_connect(w, "map", G_CALLBACK(tepui_on_observed_map), o);
    g_signal_connect(w, "unmap", G_CALLBACK(tepui_on_observed_unmap), o);
    if (gtk_widget_get_mapped(w)) tepui_on_observed_map(w, o);
    return id;
}

/// Calls `fn` with the widget's size, now and whenever it changes.
static inline guint tepui_widget_add_geometry_observer(GtkWidget *w, tepui_size_fn fn, void *ctx) {
    return tepui_frame_observer_add(w, 1, fn, ctx);
}

/// Also when what is above a section changes, its header has another place.
static inline void tepui_section_on_moved(void *ctx, double x, double y) {
    (void)x; (void)y;
    gtk_widget_queue_allocate((GtkWidget *)ctx);
}

static inline void tepui_section_on_destroyed(GtkWidget *section, gpointer data) {
    (void)data;
    tepui_widget_remove_geometry_observer(section, 3);
}

static inline void tepui_section_follow_place(GtkWidget *section) {
    if (!section || g_object_get_data(G_OBJECT(section), tepui_frame_observer_key(3))) return;
    tepui_frame_observer_add(section, 3, tepui_section_on_moved, section);
    g_signal_connect(section, "destroy", G_CALLBACK(tepui_section_on_destroyed), NULL);
}

// The strip of `.windowTabs`: an AdwTabBar whose view is never shown, as the app shows the content itself. The app has
// the list. What a person does is told as text, and the strip then gets what the app says.

typedef void (*tepui_tabs_wish_fn)(void *ctx, const char *wish);

typedef struct {
    GtkWidget *bar;
    AdwTabView *view;
    GtkWidget *add;
    void *ctx;
    tepui_tabs_wish_fn wish;
    int applying;
} tepui_tabs;

static inline tepui_tabs *tepui_tabs_of(GtkWidget *bar) {
    return bar ? (tepui_tabs *)g_object_get_data(G_OBJECT(bar), "tepui-tabs") : NULL;
}

static inline const char *tepui_tab_key(AdwTabPage *page) {
    return (const char *)g_object_get_data(G_OBJECT(page), "tepui-key");
}

static inline void tepui_tabs_tell(tepui_tabs *t, const char *what, AdwTabPage *page, int index) {
    if (t->applying || !t->wish) return;
    // The page and the strip can be gone when the app has answered.
    char *wish = !page ? g_strdup(what)
        : index < 0 ? g_strdup_printf("%s %s", what, tepui_tab_key(page))
        : g_strdup_printf("%s %s %d", what, tepui_tab_key(page), index);
    t->wish(t->ctx, wish);
    g_free(wish);
}

static inline void tepui_tabs_on_selected(AdwTabView *view, GParamSpec *spec, gpointer data) {
    (void)spec;
    AdwTabPage *page = adw_tab_view_get_selected_page(view);
    if (page) tepui_tabs_tell((tepui_tabs *)data, "select", page, -1);
}

static inline gboolean tepui_tabs_on_close(AdwTabView *view, AdwTabPage *page, gpointer data) {
    tepui_tabs *t = (tepui_tabs *)data;
    adw_tab_view_close_page_finish(view, page, t->applying > 0);
    tepui_tabs_tell(t, "close", page, -1);
    return GDK_EVENT_STOP;
}

static inline void tepui_tabs_on_reordered(AdwTabView *view, AdwTabPage *page, int position, gpointer data) {
    (void)view;
    tepui_tabs_tell((tepui_tabs *)data, "move", page, position);
}

static inline void tepui_tabs_on_add(GtkButton *button, gpointer data) {
    (void)button;
    tepui_tabs_tell((tepui_tabs *)data, "add", NULL, -1);
}

static inline void tepui_tabs_free(gpointer data) {
    tepui_tabs *t = (tepui_tabs *)data;
    g_signal_handlers_disconnect_by_data(t->view, t);
    g_object_unref(t->view);
    g_free(t);
}

static inline GtkWidget *tepui_tabs_new(void *ctx, tepui_tabs_wish_fn wish) {
    tepui_tabs *t = g_new0(tepui_tabs, 1);
    t->ctx = ctx;
    t->wish = wish;
    t->view = ADW_TAB_VIEW(g_object_ref_sink(adw_tab_view_new()));
    AdwTabBar *bar = adw_tab_bar_new();
    t->bar = GTK_WIDGET(bar);
    adw_tab_bar_set_view(bar, t->view);
    // Also one tab says what the window shows.
    adw_tab_bar_set_autohide(bar, FALSE);
    t->add = gtk_button_new_from_icon_name("tab-new-symbolic");
    gtk_widget_add_css_class(t->add, "flat");
    adw_tab_bar_set_end_action_widget(bar, t->add);
    gtk_widget_set_hexpand(t->bar, TRUE);
    g_signal_connect(t->add, "clicked", G_CALLBACK(tepui_tabs_on_add), t);
    g_signal_connect(t->view, "notify::selected-page", G_CALLBACK(tepui_tabs_on_selected), t);
    g_signal_connect(t->view, "close-page", G_CALLBACK(tepui_tabs_on_close), t);
    g_signal_connect(t->view, "page-reordered", G_CALLBACK(tepui_tabs_on_reordered), t);
    g_object_set_data_full(G_OBJECT(t->bar), "tepui-tabs", t, tepui_tabs_free);
    return t->bar;
}

/// The app is gone; nothing is told from now on.
static inline void tepui_tabs_silence(GtkWidget *bar) {
    tepui_tabs *t = tepui_tabs_of(bar);
    if (t) t->wish = NULL;
}

static inline AdwTabPage *tepui_tabs_find(tepui_tabs *t, const char *key) {
    for (int i = 0; key && i < adw_tab_view_get_n_pages(t->view); i++) {
        AdwTabPage *page = adw_tab_view_get_nth_page(t->view, i);
        if (g_strcmp0(tepui_tab_key(page), key) == 0) return page;
    }
    return NULL;
}

/// libadwaita has no tabs that can't be closed, so the button of such a tab is hidden with a style of ours. If its
/// widgets change some day the button is there, and does nothing.
static inline void tepui_tabs_mark_fixed(GtkWidget *w) {
    if (g_object_class_find_property(G_OBJECT_GET_CLASS(w), "page")) {
        AdwTabPage *page = NULL;
        g_object_get(w, "page", &page, NULL);
        if (page) {
            if (g_object_get_data(G_OBJECT(page), "tepui-fixed")) gtk_widget_add_css_class(w, "tepui-fixed-tab");
            else gtk_widget_remove_css_class(w, "tepui-fixed-tab");
            g_object_unref(page);
        }
        return;
    }
    for (GtkWidget *c = gtk_widget_get_first_child(w); c; c = gtk_widget_get_next_sibling(c)) tepui_tabs_mark_fixed(c);
}

static inline void tepui_tabs_begin(GtkWidget *bar) {
    tepui_tabs *t = tepui_tabs_of(bar);
    if (!t) return;
    t->applying++;
    for (int i = 0; i < adw_tab_view_get_n_pages(t->view); i++) {
        g_object_set_data(G_OBJECT(adw_tab_view_get_nth_page(t->view, i)), "tepui-stays", NULL);
    }
}

static inline void tepui_tabs_put(GtkWidget *bar, int index, const char *key, const char *title, gboolean closable) {
    tepui_tabs *t = tepui_tabs_of(bar);
    if (!t) return;
    AdwTabPage *page = tepui_tabs_find(t, key);
    if (!page) {
        page = adw_tab_view_append(t->view, gtk_box_new(GTK_ORIENTATION_VERTICAL, 0));
        g_object_set_data_full(G_OBJECT(page), "tepui-key", g_strdup(key), g_free);
    }
    g_object_set_data(G_OBJECT(page), "tepui-stays", page);
    g_object_set_data(G_OBJECT(page), "tepui-fixed", closable ? NULL : page);
    if (g_strcmp0(adw_tab_page_get_title(page), title) != 0) adw_tab_page_set_title(page, title);
    if (adw_tab_view_get_page_position(t->view, page) != index) adw_tab_view_reorder_page(t->view, page, index);
}

static inline void tepui_tabs_end(GtkWidget *bar, const char *selected, gboolean can_add) {
    tepui_tabs *t = tepui_tabs_of(bar);
    if (!t) return;
    AdwTabPage *page = tepui_tabs_find(t, selected);
    if (page && page != adw_tab_view_get_selected_page(t->view)) adw_tab_view_set_selected_page(t->view, page);
    for (int i = adw_tab_view_get_n_pages(t->view) - 1; i >= 0; i--) {
        AdwTabPage *old = adw_tab_view_get_nth_page(t->view, i);
        if (!g_object_get_data(G_OBJECT(old), "tepui-stays")) adw_tab_view_close_page(t->view, old);
    }
    gtk_widget_set_visible(t->add, can_add);
    tepui_tabs_mark_fixed(bar);
    t->applying--;
}

/* For tests. */
static inline int tepui_tabs_count(GtkWidget *bar) {
    tepui_tabs *t = tepui_tabs_of(bar);
    return t ? adw_tab_view_get_n_pages(t->view) : 0;
}

static inline const char *tepui_tabs_title(GtkWidget *bar, int index, gboolean *is_selected, gboolean *can_add) {
    tepui_tabs *t = tepui_tabs_of(bar);
    AdwTabPage *page = adw_tab_view_get_nth_page(t->view, index);
    *is_selected = page == adw_tab_view_get_selected_page(t->view);
    *can_add = gtk_widget_get_visible(t->add);
    return adw_tab_page_get_title(page);
}

static inline int tepui_tabs_count_fixed(GtkWidget *w) {
    int count = gtk_widget_has_css_class(w, "tepui-fixed-tab");
    for (GtkWidget *c = gtk_widget_get_first_child(w); c; c = gtk_widget_get_next_sibling(c)) count += tepui_tabs_count_fixed(c);
    return count;
}

/// As a person does it: 0 chooses, 1 closes, 2 moves to `to`, 3 asks for a new one.
static inline void tepui_tabs_simulate(GtkWidget *bar, int what, int index, int to) {
    tepui_tabs *t = tepui_tabs_of(bar);
    if (!t) return;
    AdwTabPage *page = what == 3 ? NULL : adw_tab_view_get_nth_page(t->view, index);
    switch (what) {
    case 0: adw_tab_view_set_selected_page(t->view, page); break;
    case 1: adw_tab_view_close_page(t->view, page); break;
    case 2: adw_tab_view_reorder_page(t->view, page, to); break;
    default: g_signal_emit_by_name(t->add, "clicked");
    }
}

/// Whether the session leaves the screen on for the app.
static inline void tepui_app_keep_screen_on(void *app, GtkWidget *window, int keeps_on) {
    static guint cookie = 0;
    if (!app || !GTK_IS_APPLICATION(app)) return;
    if (cookie) gtk_application_uninhibit(GTK_APPLICATION(app), cookie);
    cookie = keeps_on && window
        ? gtk_application_inhibit(GTK_APPLICATION(app), GTK_WINDOW(window), GTK_APPLICATION_INHIBIT_IDLE, "Keeps the screen on")
        : 0;
}

/// Calls `fn` with the widget's origin in its window, now and whenever it moves.
static inline guint tepui_widget_add_position_observer(GtkWidget *w, tepui_size_fn fn, void *ctx) {
    return tepui_frame_observer_add(w, 2, fn, ctx);
}

// Drawing a view off screen, for ImageRenderer. Only mapped widgets are drawn, so the view becomes a
// child of a window for a moment; the window has no time to show it before it is taken out again.
static inline GtkWidget *tepui_picture_attach(GtkWidget *content, gboolean *is_own) {
    GtkWidget *window = NULL;
    GList *windows = gtk_window_list_toplevels();
    for (GList *l = windows; l && !window; l = l->next) {
        if (gtk_widget_get_mapped(GTK_WIDGET(l->data))) window = GTK_WIDGET(l->data);
    }
    g_list_free(windows);
    *is_own = window == NULL;
    if (!window) {
        window = gtk_window_new();
        gtk_window_set_decorated(GTK_WINDOW(window), FALSE);
        gtk_window_set_default_size(GTK_WINDOW(window), 1, 1);
        gtk_widget_set_opacity(window, 0);
        gtk_window_present(GTK_WINDOW(window));
    }
    gtk_widget_set_parent(content, window);
    if (!gtk_widget_get_mapped(content)) gtk_widget_map(content);
    return window;
}

static inline void tepui_picture_detach(GtkWidget *content, GtkWidget *window, gboolean is_own) {
    gtk_widget_unparent(content);
    if (is_own) gtk_window_destroy(GTK_WINDOW(window));
}

static inline void tepui_picture_report_frames(GtkWidget *w) {
    for (guint id = 1; id <= 2; id++) {
        gpointer o = g_object_get_data(G_OBJECT(w), tepui_frame_observer_key(id));
        if (o) tepui_on_frame_drawn(NULL, o);
    }
    for (GtkWidget *child = gtk_widget_get_first_child(w); child; child = gtk_widget_get_next_sibling(child)) {
        tepui_picture_report_frames(child);
    }
}

static inline int tepui_picture_length(GtkWidget *content, GtkOrientation axis, int other, double proposed, gboolean fills) {
    int least = 0, wanted = 0;
    gtk_widget_measure(content, axis, other, &least, &wanted, NULL, NULL);
    fills = fills || gtk_widget_compute_expand(content, axis);
    // A view that fills any room is 10 points long if it is offered none, as Apple's.
    if (proposed < 0) return fills ? MAX(wanted, 10) : wanted;
    int room = (int)ceil(MIN(proposed, 16384.0));
    return MAX(fills ? room : MIN(wanted, room), least);
}

/// Gives the view its size, negative for what isn't proposed, and tells the views that want to know theirs.
static inline void tepui_picture_lay_out(
    GtkWidget *content, double proposed_width, double proposed_height, gboolean fills_width, gboolean fills_height, int *width, int *height
) {
    *width = tepui_picture_length(content, GTK_ORIENTATION_HORIZONTAL, -1, proposed_width, fills_width);
    *height = tepui_picture_length(content, GTK_ORIENTATION_VERTICAL, *width, proposed_height, fills_height);
    if (*width <= 0 || *height <= 0) return;
    gtk_widget_allocate(content, *width, *height, -1, NULL);
    tepui_picture_report_frames(content);
}

/// Draws the view into `rgba`, which has 4 bytes for each pixel.
static inline gboolean tepui_picture_draw(GtkWidget *content, GtkWidget *window, double scale, int width, int height, unsigned char *rgba) {
    GtkSnapshot *snapshot = gtk_snapshot_new();
    gtk_widget_snapshot_child(window, content, snapshot);
    GskRenderNode *node = gtk_snapshot_free_to_node(snapshot);
    cairo_surface_t *surface = cairo_image_surface_create(CAIRO_FORMAT_ARGB32, width, height);
    cairo_t *cr = cairo_create(surface);
    cairo_scale(cr, scale, scale);
    if (node) {
        gsk_render_node_draw(node, cr);
        gsk_render_node_unref(node);
    }
    gboolean is_drawn = cairo_status(cr) == CAIRO_STATUS_SUCCESS;
    cairo_destroy(cr);
    cairo_surface_flush(surface);
    const unsigned char *data = cairo_image_surface_get_data(surface);
    if (is_drawn && data) {
        int stride = cairo_image_surface_get_stride(surface);
        for (int y = 0; y < height; y++) {
            const guint32 *row = (const guint32 *)(const void *)(data + y * stride);
            for (int x = 0; x < width; x++, rgba += 4) {
                guint32 p = row[x], a = p >> 24;
                rgba[0] = a ? (unsigned char)MIN(255, (((p >> 16) & 0xFF) * 255 + a / 2) / a) : 0;
                rgba[1] = a ? (unsigned char)MIN(255, (((p >> 8) & 0xFF) * 255 + a / 2) / a) : 0;
                rgba[2] = a ? (unsigned char)MIN(255, ((p & 0xFF) * 255 + a / 2) / a) : 0;
                rgba[3] = (unsigned char)a;
            }
        }
    }
    cairo_surface_destroy(surface);
    return is_drawn && data != NULL;
}

static inline void tepui_widget_set_layout_position(GtkWidget *w, int x, int y) {
    if (!w) return;
    gtk_widget_set_margin_start(w, x > 0 ? x : 0);
    gtk_widget_set_margin_top(w, y > 0 ? y : 0);
    gtk_widget_set_overflow(w, GTK_OVERFLOW_VISIBLE);
}

static inline GtkWidget *tepui_find_scrolled_window(GtkWidget *w) {
    if (!w || GTK_IS_SCROLLED_WINDOW(w)) return w;
    for (GtkWidget *child = gtk_widget_get_first_child(w); child; child = gtk_widget_get_next_sibling(child)) {
        GtkWidget *found = tepui_find_scrolled_window(child);
        if (found) return found;
    }
    return NULL;
}

/// Stops or allows the person's scrolling with the wheel, touch and the scrollbars. The app's still works.
static inline void tepui_set_scroll_disabled(GtkWidget *w, gboolean disabled) {
    GtkWidget *scroller = tepui_find_scrolled_window(w);
    if (!scroller || (g_object_get_data(G_OBJECT(scroller), "tepui-scroll-off") != NULL) == disabled) return;
    g_object_set_data(G_OBJECT(scroller), "tepui-scroll-off", GINT_TO_POINTER(disabled));
    GListModel *controllers = gtk_widget_observe_controllers(scroller);
    for (guint i = 0; i < g_list_model_get_n_items(controllers); i++) {
        GtkEventController *controller = GTK_EVENT_CONTROLLER(g_list_model_get_item(controllers, i));
        if (GTK_IS_EVENT_CONTROLLER_SCROLL(controller) || GTK_IS_GESTURE(controller)) {
            // Stored one higher, as the first phase is 0.
            if (disabled) {
                g_object_set_data(G_OBJECT(controller), "tepui-phase", GINT_TO_POINTER(gtk_event_controller_get_propagation_phase(controller) + 1));
                gtk_event_controller_set_propagation_phase(controller, GTK_PHASE_NONE);
            } else {
                int phase = GPOINTER_TO_INT(g_object_get_data(G_OBJECT(controller), "tepui-phase"));
                if (phase > 0) gtk_event_controller_set_propagation_phase(controller, (GtkPropagationPhase)(phase - 1));
            }
        }
        g_object_unref(controller);
    }
    g_object_unref(controllers);
    GtkWidget *bars[] = { gtk_scrolled_window_get_vscrollbar(GTK_SCROLLED_WINDOW(scroller)), gtk_scrolled_window_get_hscrollbar(GTK_SCROLLED_WINDOW(scroller)) };
    for (int i = 0; i < 2; i++) if (bars[i]) gtk_widget_set_can_target(bars[i], !disabled);
}

/// Whether the wheel scrolls. For tests.
static inline gboolean tepui_test_wheel_scrolls(GtkWidget *w) {
    GtkWidget *scroller = tepui_find_scrolled_window(w);
    if (!scroller) return FALSE;
    gboolean scrolls = FALSE;
    GListModel *controllers = gtk_widget_observe_controllers(scroller);
    for (guint i = 0; i < g_list_model_get_n_items(controllers); i++) {
        GtkEventController *controller = GTK_EVENT_CONTROLLER(g_list_model_get_item(controllers, i));
        if (GTK_IS_EVENT_CONTROLLER_SCROLL(controller) && gtk_event_controller_get_propagation_phase(controller) != GTK_PHASE_NONE) scrolls = TRUE;
        g_object_unref(controller);
    }
    g_object_unref(controllers);
    return scrolls;
}

/// Whether a click on the empty room of a stack is for the stack. If nothing is drawn there or
/// listens, it goes to what is behind.
static inline gboolean tepui_stack_contains(GtkWidget *w, double x, double y) {
    if (x < 0 || y < 0 || x >= gtk_widget_get_width(w) || y >= gtk_widget_get_height(w)) return FALSE;
    // GTK looks for children in a widget that clips only where it contains the point.
    if (g_object_get_data(G_OBJECT(w), "tepui-solid") || gtk_widget_get_overflow(w) == GTK_OVERFLOW_HIDDEN
        || gtk_widget_get_cursor(w) || gtk_widget_get_has_tooltip(w)) return TRUE;
    GListModel *controllers = gtk_widget_observe_controllers(w);
    gboolean listens = g_list_model_get_n_items(controllers) > 0;
    g_object_unref(controllers);
    return listens;
}

static inline void tepui_stack_class_init(gpointer klass, gpointer data) {
    (void)data;
    GTK_WIDGET_CLASS(klass)->contains = tepui_stack_contains;
}

static inline GType tepui_stack_type(GType base, const char *name) {
    GType type = g_type_from_name(name);
    if (type) return type;
    GTypeQuery query;
    g_type_query(base, &query);
    return g_type_register_static_simple(base, name, query.class_size, tepui_stack_class_init, query.instance_size, NULL, (GTypeFlags)0);
}

/// A box, and an overlay, whose empty room lets clicks through.
static inline GtkWidget *tepui_stack_box_new(GtkOrientation orientation, int spacing) {
    GtkWidget *box = GTK_WIDGET(g_object_new(tepui_stack_type(GTK_TYPE_BOX, "TepuiStackBox"), "orientation", orientation, NULL));
    tepui_box_set_spacing(box, spacing);
    return box;
}

static inline GtkWidget *tepui_stack_overlay_new(void) {
    return GTK_WIDGET(g_object_new(tepui_stack_type(GTK_TYPE_OVERLAY, "TepuiStackOverlay"), NULL));
}

static inline void tepui_stack_set_solid(GtkWidget *w, gboolean solid) {
    if (w) g_object_set_data(G_OBJECT(w), "tepui-solid", GINT_TO_POINTER(solid));
}

// A box that draws its children inside an outline, if it has one.
static inline void tepui_clip_box_snapshot(GtkWidget *w, GtkSnapshot *snapshot) {
    GtkWidgetClass *base = GTK_WIDGET_CLASS(g_type_class_peek(GTK_TYPE_BOX));
#if GTK_CHECK_VERSION(4, 14, 0)
    GskPath *path = (GskPath *)g_object_get_data(G_OBJECT(w), "tepui-clip-path");
    if (path) {
        gtk_snapshot_push_fill(snapshot, path, GSK_FILL_RULE_WINDING);
        base->snapshot(w, snapshot);
        gtk_snapshot_pop(snapshot);
        return;
    }
#endif
    base->snapshot(w, snapshot);
}

static inline void tepui_clip_box_measure(
    GtkWidget *w,
    GtkOrientation orientation,
    int for_size,
    int *minimum,
    int *natural,
    int *minimum_baseline,
    int *natural_baseline
) {
    if (g_object_get_data(G_OBJECT(w), "tepui-ignore-child-min")) {
        *minimum = 0;
        *natural = 0;
        if (minimum_baseline) *minimum_baseline = -1;
        if (natural_baseline) *natural_baseline = -1;
        return;
    }
    GtkWidgetClass *base = GTK_WIDGET_CLASS(g_type_class_peek(GTK_TYPE_BOX));
    base->measure(w, orientation, for_size, minimum, natural, minimum_baseline, natural_baseline);
}

static inline void tepui_clip_box_size_allocate(GtkWidget *w, int width, int height, int baseline) {
    if (!g_object_get_data(G_OBJECT(w), "tepui-ignore-child-min")) {
        GtkWidgetClass *base = GTK_WIDGET_CLASS(g_type_class_peek(GTK_TYPE_BOX));
        base->size_allocate(w, width, height, baseline);
        return;
    }
    for (GtkWidget *child = gtk_widget_get_first_child(w); child; child = gtk_widget_get_next_sibling(child)) {
        if (!gtk_widget_should_layout(child)) continue;
        int minW = 0, natW = 0, minH = 0, natH = 0;
        gtk_widget_measure(child, GTK_ORIENTATION_HORIZONTAL, -1, &minW, &natW, NULL, NULL);
        int allocW = width > minW ? width : minW;
        gtk_widget_measure(child, GTK_ORIENTATION_VERTICAL, allocW, &minH, &natH, NULL, NULL);
        int allocH = height > minH ? height : minH;
        gtk_widget_allocate(child, allocW, allocH, -1, NULL);
    }
}

static inline void tepui_clip_box_set_ignores_child_min(GtkWidget *w, gboolean ignore) {
    if (!w) return;
    gboolean wasIgnored = g_object_get_data(G_OBJECT(w), "tepui-ignore-child-min") != NULL;
    if (wasIgnored == (ignore ? TRUE : FALSE)) return;
    g_object_set_data(G_OBJECT(w), "tepui-ignore-child-min", GINT_TO_POINTER(ignore ? 1 : 0));
    if (ignore) {
        // GTK4 delegates measure/allocate to GtkBoxLayout when a layout manager is present;
        // clearing it lets TepuiClipBox's measure/size_allocate enforce zero child-minimum propagation.
        // What is larger than its place shows outside of it, as in SwiftUI.
        gtk_widget_set_layout_manager(w, NULL);
    } else {
        gtk_widget_set_layout_manager(w, gtk_box_layout_new(GTK_ORIENTATION_VERTICAL));
        gtk_widget_set_overflow(w, GTK_OVERFLOW_VISIBLE);
    }
    gtk_widget_queue_resize(w);
}

static inline void tepui_clip_box_class_init(gpointer klass, gpointer data) {
    (void)data;
    GtkWidgetClass *wc = GTK_WIDGET_CLASS(klass);
    wc->snapshot = tepui_clip_box_snapshot;
    wc->measure = tepui_clip_box_measure;
    wc->size_allocate = tepui_clip_box_size_allocate;
    wc->contains = tepui_stack_contains;
}

static inline GtkWidget *tepui_clip_box_new(void) {
    // Each module that includes this has its own copy of a static variable, so look the type up.
    GType type = g_type_from_name("TepuiClipBox");
    if (!type) {
        type = g_type_register_static_simple(
            GTK_TYPE_BOX, "TepuiClipBox", sizeof(GtkBoxClass), tepui_clip_box_class_init, sizeof(GtkBox), NULL, (GTypeFlags)0
        );
    }
    return GTK_WIDGET(g_object_new(type, "orientation", GTK_ORIENTATION_VERTICAL, NULL));
}

// An overlay whose last child isn't drawn, but cuts the others.
static inline void tepui_mask_stack_snapshot(GtkWidget *w, GtkSnapshot *snapshot) {
    GtkWidget *mask = gtk_widget_get_last_child(w);
    if (!mask) return;
    gtk_snapshot_push_mask(snapshot, GSK_MASK_MODE_ALPHA);
    gtk_widget_snapshot_child(w, mask, snapshot);
    gtk_snapshot_pop(snapshot);
    for (GtkWidget *child = gtk_widget_get_first_child(w); child && child != mask; child = gtk_widget_get_next_sibling(child)) {
        gtk_widget_snapshot_child(w, child, snapshot);
    }
    gtk_snapshot_pop(snapshot);
}

static inline void tepui_mask_stack_class_init(gpointer klass, gpointer data) {
    (void)data;
    GTK_WIDGET_CLASS(klass)->snapshot = tepui_mask_stack_snapshot;
}

static inline GtkWidget *tepui_mask_stack_new(void) {
    GType type = g_type_from_name("TepuiMaskStack");
    if (!type) {
        GTypeQuery overlay;
        g_type_query(GTK_TYPE_OVERLAY, &overlay);
        type = g_type_register_static_simple(
            GTK_TYPE_OVERLAY, "TepuiMaskStack", overlay.class_size, tepui_mask_stack_class_init, overlay.instance_size, NULL, (GTypeFlags)0
        );
    }
    return GTK_WIDGET(g_object_new(type, NULL));
}

// MARK: Gradients over texts and symbols

/// Kinds as for `tepui_cairo_set_gradient`. Places and radii are in points, from the corner of the text.
typedef struct {
    int kind, count;
    gboolean is_elliptical;
    double x0, y0, x1, y1, radius, angle;
    GskColorStop stops[];
} TepuiForegroundPaint;

/// Where in a label its text is, or in an image its symbol.
static inline graphene_rect_t tepui_foreground_bounds(GtkWidget *w) {
    double width = gtk_widget_get_width(w), height = gtk_widget_get_height(w);
    if (GTK_IS_LABEL(w)) {
        int x = 0, y = 0;
        PangoRectangle text;
        gtk_label_get_layout_offsets(GTK_LABEL(w), &x, &y);
        pango_layout_get_pixel_extents(gtk_label_get_layout(GTK_LABEL(w)), NULL, &text);
        return GRAPHENE_RECT_INIT((float)(x + text.x), (float)(y + text.y), (float)text.width, (float)text.height);
    }
    double side = MIN(width, height);
    int natural = 0;
    gtk_widget_measure(w, GTK_ORIENTATION_HORIZONTAL, -1, NULL, &natural, NULL, NULL);
    if (natural > 0 && natural < side) side = natural;
    return GRAPHENE_RECT_INIT((float)((width - side) / 2), (float)((height - side) / 2), (float)side, (float)side);
}

static inline GQuark tepui_plain_snapshot_quark(void) { return g_quark_from_static_string("tepui-plain-snapshot"); }

static inline void tepui_painted_snapshot(GtkWidget *w, GtkSnapshot *snapshot) {
    typedef void (*Snapshot)(GtkWidget *, GtkSnapshot *);
    Snapshot plain = (Snapshot)g_type_get_qdata(GTK_IS_LABEL(w) ? GTK_TYPE_LABEL : GTK_TYPE_IMAGE, tepui_plain_snapshot_quark());
    TepuiForegroundPaint *paint = (TepuiForegroundPaint *)g_object_get_data(G_OBJECT(w), "tepui-foreground-paint");
    graphene_rect_t place;
    if (paint) place = tepui_foreground_bounds(w);
    if (!paint || place.size.width < 1 || place.size.height < 1) {
        plain(w, snapshot);
        return;
    }
    gtk_snapshot_push_mask(snapshot, GSK_MASK_MODE_ALPHA);
    plain(w, snapshot);
    gtk_snapshot_pop(snapshot);
    double left = place.origin.x, top = place.origin.y, width = place.size.width, height = place.size.height;
    graphene_point_t start = GRAPHENE_POINT_INIT((float)(left + paint->x0 * width), (float)(top + paint->y0 * height));
    graphene_point_t end = GRAPHENE_POINT_INIT((float)(left + paint->x1 * width), (float)(top + paint->y1 * height));
    // Letters may reach out of their lines a little.
    graphene_rect_t area = place;
    graphene_rect_inset(&area, -8, -8);
    if (paint->kind == 1) {
        gtk_snapshot_append_linear_gradient(snapshot, &area, &start, &end, paint->stops, (gsize)paint->count);
    } else if (paint->kind == 2) {
        double across = paint->is_elliptical ? paint->radius * width : paint->radius;
        double down = paint->is_elliptical ? paint->radius * height : paint->radius;
        gtk_snapshot_append_radial_gradient(snapshot, &area, &start, (float)MAX(across, 0.01), (float)MAX(down, 0.01), 0, 1, paint->stops, (gsize)paint->count);
    } else {
        // GTK starts at the top.
        gtk_snapshot_append_conic_gradient(snapshot, &area, &start, (float)(paint->angle * 180 / G_PI + 90), paint->stops, (gsize)paint->count);
    }
    gtk_snapshot_pop(snapshot);
}

/// Has the drawing of a class look for a gradient first. A label can't be a type of ours: newer versions of GTK make it final.
static inline void tepui_class_draws_paints(GType type) {
    if (g_type_get_qdata(type, tepui_plain_snapshot_quark())) return;
    GtkWidgetClass *klass = GTK_WIDGET_CLASS(g_type_class_ref(type));
    g_type_set_qdata(type, tepui_plain_snapshot_quark(), (gpointer)klass->snapshot);
    klass->snapshot = tepui_painted_snapshot;
}

/// Without stops, the widget has its own color again.
static inline void tepui_widget_set_foreground_paint(
    GtkWidget *w, int kind, double x0, double y0, double x1, double y1, double radius, int is_elliptical, double angle,
    const double *offsets, const double *r, const double *g, const double *b, const double *a, int count
) {
    if (!w || !(GTK_IS_LABEL(w) || GTK_IS_IMAGE(w))) return;
    if (count < 2) {
        if (!g_object_get_data(G_OBJECT(w), "tepui-foreground-paint")) return;
        g_object_set_data(G_OBJECT(w), "tepui-foreground-paint", NULL);
        gtk_widget_queue_draw(w);
        return;
    }
    tepui_class_draws_paints(GTK_IS_LABEL(w) ? GTK_TYPE_LABEL : GTK_TYPE_IMAGE);
    TepuiForegroundPaint *paint = (TepuiForegroundPaint *)g_malloc0(sizeof(TepuiForegroundPaint) + sizeof(GskColorStop) * (gsize)count);
    paint->kind = kind; paint->count = count; paint->is_elliptical = is_elliptical != 0;
    paint->x0 = x0; paint->y0 = y0; paint->x1 = x1; paint->y1 = y1; paint->radius = radius; paint->angle = angle;
    float last = 0;
    for (int i = 0; i < count; i++) {
        // They have to go up.
        last = MAX(last, (float)CLAMP(offsets[i], 0, 1));
        paint->stops[i].offset = last;
        paint->stops[i].color = (GdkRGBA){ (float)r[i], (float)g[i], (float)b[i], (float)a[i] };
    }
    g_object_set_data_full(G_OBJECT(w), "tepui-foreground-paint", paint, g_free);
    gtk_widget_queue_draw(w);
}

// MARK: Color matrices

typedef struct {
    graphene_matrix_t matrix;
    graphene_vec4_t added;
} TepuiColorMatrix;

static inline GQuark tepui_colored_plain_quark(void) { return g_quark_from_static_string("tepui-colored-plain"); }

static inline void tepui_colored_snapshot(GtkWidget *w, GtkSnapshot *snapshot) {
    typedef void (*Snapshot)(GtkWidget *, GtkSnapshot *);
    // A class made from ours after it was changed has the drawing of ours.
    Snapshot plain = NULL;
    for (GType type = G_OBJECT_TYPE(w); type && !plain; type = g_type_parent(type)) plain = (Snapshot)g_type_get_qdata(type, tepui_colored_plain_quark());
    if (!plain) return;
    TepuiColorMatrix *colors = (TepuiColorMatrix *)g_object_steal_data(G_OBJECT(w), "tepui-color-matrix");
    if (colors) gtk_snapshot_push_color_matrix(snapshot, &colors->matrix, &colors->added);
    plain(w, snapshot);
    if (!colors) return;
    gtk_snapshot_pop(snapshot);
    g_object_set_data_full(G_OBJECT(w), "tepui-color-matrix", colors, g_free);
}

/// Changes the colors of what is in `w`, not of its background. `values`: four rows for red, green, blue
/// and opacity, with the parts of the old ones and what is added. NULL ends that.
static inline void tepui_widget_set_color_matrix(GtkWidget *w, const double *values) {
    if (!w) return;
    if (!values) {
        if (!g_object_get_data(G_OBJECT(w), "tepui-color-matrix")) return;
        g_object_set_data(G_OBJECT(w), "tepui-color-matrix", NULL);
        gtk_widget_queue_draw(w);
        return;
    }
    GType type = G_OBJECT_TYPE(w);
    if (!g_type_get_qdata(type, tepui_colored_plain_quark())) {
        GtkWidgetClass *klass = GTK_WIDGET_CLASS(g_type_class_ref(type));
        if (klass->snapshot != tepui_colored_snapshot) {
            g_type_set_qdata(type, tepui_colored_plain_quark(), (gpointer)klass->snapshot);
            klass->snapshot = tepui_colored_snapshot;
        }
    }
    TepuiColorMatrix *colors = g_new0(TepuiColorMatrix, 1);
    float parts[16];
    for (int row = 0; row < 4; row++) for (int column = 0; column < 4; column++) parts[column * 4 + row] = (float)values[row * 5 + column];
    graphene_matrix_init_from_float(&colors->matrix, parts);
    graphene_vec4_init(&colors->added, (float)values[4], (float)values[9], (float)values[14], (float)values[19]);
    g_object_set_data_full(G_OBJECT(w), "tepui-color-matrix", colors, g_free);
    gtk_widget_queue_draw(w);
}

/// A context to trace an outline with, for `tepui_clip_box_take_path`.
static inline cairo_t *tepui_path_context_new(void) {
    cairo_surface_t *surface = cairo_image_surface_create(CAIRO_FORMAT_A8, 1, 1);
    cairo_t *cr = cairo_create(surface);
    cairo_surface_destroy(surface);
    return cr;
}

/// Clips to the outline traced in `cr`, which this frees. NULL ends the clipping.
static inline void tepui_clip_box_take_path(GtkWidget *w, cairo_t *cr) {
#if GTK_CHECK_VERSION(4, 14, 0)
    if (w && (cr || g_object_get_data(G_OBJECT(w), "tepui-clip-path"))) {
        GskPath *path = NULL;
        if (cr) {
            cairo_path_t *traced = cairo_copy_path(cr);
            GskPathBuilder *builder = gsk_path_builder_new();
            gsk_path_builder_add_cairo_path(builder, traced);
            path = gsk_path_builder_free_to_path(builder);
            cairo_path_destroy(traced);
        }
        g_object_set_data_full(G_OBJECT(w), "tepui-clip-path", path, path ? (GDestroyNotify)gsk_path_unref : NULL);
        gtk_widget_queue_draw(w);
    }
#endif
    if (cr) cairo_destroy(cr);
}

static inline GtkWidget *tepui_geometry_clamp_new(void) {
    GtkWidget *clamp = GTK_WIDGET(g_object_new(tepui_stack_type(ADW_TYPE_BIN, "TepuiGeometryClamp"), NULL));
    // Else the clamp expands as the box does, and takes room from a Spacer beside it.
    gtk_widget_set_hexpand(clamp, FALSE);
    GtkWidget *box = tepui_clip_box_new();
    gtk_widget_set_hexpand(box, TRUE);
    adw_bin_set_child(ADW_BIN(clamp), box);
    return clamp;
}

static inline gboolean tepui_is_geometry_clamp(GtkWidget *w) {
    return w && strcmp(G_OBJECT_TYPE_NAME(w), "TepuiGeometryClamp") == 0;
}

static inline GtkWidget *tepui_geometry_clamp_get_box(GtkWidget *w) {
    return tepui_is_geometry_clamp(w) ? adw_bin_get_child(ADW_BIN(w)) : NULL;
}

static inline void tepui_geometry_clamp_set_max_width(GtkWidget *w, int max_width) {
    if (!tepui_is_geometry_clamp(w)) return;
    GtkLayoutManager *layout = gtk_widget_get_layout_manager(w);
    // Before libadwaita 1.6, a clamp's natural width is its maximum, however small its child.
    if (max_width <= 0) {
        if (!GTK_IS_BIN_LAYOUT(layout)) gtk_widget_set_layout_manager(w, gtk_bin_layout_new());
        return;
    }
    if (!ADW_IS_CLAMP_LAYOUT(layout)) gtk_widget_set_layout_manager(w, layout = adw_clamp_layout_new());
    adw_clamp_layout_set_maximum_size(ADW_CLAMP_LAYOUT(layout), max_width);
    adw_clamp_layout_set_tightening_threshold(ADW_CLAMP_LAYOUT(layout), max_width);
}

// 17. Scrolling to a widget
typedef struct {
    gboolean anchored;
    double x, y;
    int frames;
    int last_y;
    GtkWidget *scroller;
} tepui_scroll_request;

static inline void tepui_scroll_pending_add(GtkWidget *scroller, int change) {
    int count = GPOINTER_TO_INT(g_object_get_data(G_OBJECT(scroller), "tepui-scroll-pending"));
    g_object_set_data(G_OBJECT(scroller), "tepui-scroll-pending", GINT_TO_POINTER(count + change));
}

static inline void tepui_scroll_request_free(gpointer data) {
    tepui_scroll_request *r = (tepui_scroll_request *)data;
    if (r->scroller) {
        tepui_scroll_pending_add(r->scroller, -1);
        g_object_unref(r->scroller);
    }
    g_free(r);
}

static inline void tepui_adjustment_show(GtkAdjustment *adj, double start, double length, gboolean anchored, double at) {
    if (!adj) return;
    double value = gtk_adjustment_get_value(adj);
    double page = gtk_adjustment_get_page_size(adj);
    // `start` is relative to what shows now.
    if (anchored) {
        value += start + length * at - page * at;
    } else if (start < 0 || length > page) {
        value += start;
    } else if (start + length > page) {
        value += start + length - page;
    }
    // GTK keeps the value within the content.
    gtk_adjustment_set_value(adj, value);
}

static inline gboolean tepui_on_scroll_tick(GtkWidget *w, GdkFrameClock *clock, gpointer user_data) {
    (void)clock;
    tepui_scroll_request *r = (tepui_scroll_request *)user_data;
    // Frame callbacks run before that frame's layout, so a new widget has its place from the second
    // one on. Wait until the place is the same twice, but not for ever.
    GtkWidget *target = w;
    GtkWidget *scroller = gtk_widget_get_ancestor(w, GTK_TYPE_SCROLLED_WINDOW);
    if (scroller == w) scroller = NULL;
    // Two in one frame would add up, and the last one is what the app wants.
    if (!scroller || g_object_get_data(G_OBJECT(scroller), "tepui-scroll-latest") != r) return G_SOURCE_REMOVE;
    graphene_rect_t bounds;
    gboolean placed = gtk_widget_compute_bounds(w, scroller, &bounds) && bounds.size.height > 0;
    int y = placed ? (int)bounds.origin.y : G_MININT;
    gboolean settled = placed && r->frames > 0 && y == r->last_y;
    r->last_y = y;
    if (++r->frames < 30 && !settled) return G_SOURCE_CONTINUE;
    if (!placed) return G_SOURCE_REMOVE;

    gboolean anchored = r->anchored;
    while (scroller) {
        if (gtk_widget_compute_bounds(target, scroller, &bounds)) {
            GtkScrolledWindow *sw = GTK_SCROLLED_WINDOW(scroller);
            tepui_adjustment_show(gtk_scrolled_window_get_hadjustment(sw), bounds.origin.x, bounds.size.width, anchored, r->x);
            tepui_adjustment_show(gtk_scrolled_window_get_vadjustment(sw), bounds.origin.y, bounds.size.height, anchored, r->y);
        }
        // Scrolling views around this one only have to show it.
        anchored = FALSE;
        target = scroller;
        GtkWidget *parent = gtk_widget_get_parent(scroller);
        scroller = parent ? gtk_widget_get_ancestor(parent, GTK_TYPE_SCROLLED_WINDOW) : NULL;
    }
    return G_SOURCE_REMOVE;
}

/// Scrolls the scrolled windows around `w` to show it, once it has been laid out.
static inline void tepui_scroll_into_view(GtkWidget *w, gboolean anchored, double x, double y) {
    if (!w) return;
    tepui_scroll_request *r = g_new0(tepui_scroll_request, 1);
    r->anchored = anchored;
    r->x = x;
    r->y = y;
    GtkWidget *parent = gtk_widget_get_parent(w);
    r->scroller = parent ? gtk_widget_get_ancestor(parent, GTK_TYPE_SCROLLED_WINDOW) : NULL;
    if (r->scroller) {
        g_object_ref(r->scroller);
        tepui_scroll_pending_add(r->scroller, 1);
        g_object_set_data(G_OBJECT(r->scroller), "tepui-scroll-latest", r);
    }
    gtk_widget_add_tick_callback(w, tepui_on_scroll_tick, r, tepui_scroll_request_free);
}

// 18. Lists that build their rows as they scroll into view
//
// A "slot" is what the panel (a list box or box) lays out for a view: its list row, or itself.

static inline GtkWidget *tepui_slot(GtkWidget *w) {
    GtkWidget *parent = w ? gtk_widget_get_parent(w) : NULL;
    return parent && GTK_IS_LIST_BOX_ROW(parent) ? parent : w;
}

/// The slot's place in its panel, margins included; FALSE if it has not been laid out.
static inline gboolean tepui_slot_get_place(GtkWidget *w, double *top, double *height) {
    GtkWidget *slot = tepui_slot(w);
    GtkWidget *panel = slot ? gtk_widget_get_parent(slot) : NULL;
    graphene_rect_t bounds;
    if (!panel || !gtk_widget_compute_bounds(slot, panel, &bounds)) return FALSE;
    // The bounds are the slot's border box where the slot has CSS margins too; those are not used here.
    *top = bounds.origin.y - gtk_widget_get_margin_top(slot);
    *height = gtk_widget_get_height(slot) > 0
        ? bounds.size.height + gtk_widget_get_margin_top(slot) + gtk_widget_get_margin_bottom(slot) : 0;
    return *height > 0;
}

/// The height the slot will get in a panel this wide.
static inline double tepui_slot_measure(GtkWidget *w, double width) {
    GtkWidget *slot = tepui_slot(w);
    if (!slot) return 0;
    int min_width = 0, height = 0;
    gtk_widget_measure(slot, GTK_ORIENTATION_HORIZONTAL, -1, &min_width, NULL, NULL, NULL);
    gtk_widget_measure(slot, GTK_ORIENTATION_VERTICAL, MAX(min_width, (int)width), &height, NULL, NULL, NULL);
    return height;
}

static inline double tepui_slot_get_spacing(GtkWidget *w) {
    GtkWidget *slot = tepui_slot(w);
    GtkWidget *panel = slot ? gtk_widget_get_parent(slot) : NULL;
    return panel && GTK_IS_BOX(panel) && !tepui_stack_has_own_layout(panel) ? gtk_box_get_spacing(GTK_BOX(panel)) : 0;
}

static inline GtkWidget *tepui_slot_get_panel(GtkWidget *w) {
    GtkWidget *slot = tepui_slot(w);
    return slot ? gtk_widget_get_parent(slot) : NULL;
}

/// The part of the panel that shows, in its coordinates, and its width.
static inline gboolean tepui_panel_get_viewport(GtkWidget *panel, double *top, double *bottom, double *width) {
    if (!panel || !gtk_widget_get_mapped(panel)) return FALSE;
    *top = 0;
    *bottom = gtk_widget_get_height(panel);
    *width = gtk_widget_get_width(panel);
    for (GtkWidget *a = gtk_widget_get_parent(panel); a; a = gtk_widget_get_parent(a)) {
        graphene_rect_t bounds;
        if (!GTK_IS_SCROLLED_WINDOW(a) && gtk_widget_get_parent(a) != NULL) continue;
        if (!gtk_widget_compute_bounds(a, panel, &bounds)) return FALSE;
        *top = MAX(*top, bounds.origin.y);
        *bottom = MIN(*bottom, bounds.origin.y + bounds.size.height);
    }
    return *width > 0;
}

/// Whether `w` is in what shows of the scrolled windows around it, or within half a page of it.
static inline gboolean tepui_is_near_view(GtkWidget *w) {
    if (!w || !gtk_widget_get_mapped(w)) return FALSE;
    for (GtkWidget *a = gtk_widget_get_parent(w); a; a = gtk_widget_get_parent(a)) {
        graphene_rect_t bounds;
        if (!GTK_IS_SCROLLED_WINDOW(a)) continue;
        if (!gtk_widget_compute_bounds(w, a, &bounds)) return FALSE;
        double page = gtk_widget_get_height(a);
        if (page <= 0 || bounds.origin.y > page * 1.5 || bounds.origin.y + bounds.size.height < -page * 0.5) return FALSE;
    }
    return TRUE;
}

/// Scrolls the content that `w` is in, as if by hand.
static inline void tepui_scroll_content_by(GtkWidget *w, double distance) {
    GtkWidget *scroller = gtk_widget_get_ancestor(w, GTK_TYPE_SCROLLED_WINDOW);
    if (!scroller) return;
    GtkAdjustment *adj = gtk_scrolled_window_get_vadjustment(GTK_SCROLLED_WINDOW(scroller));
    gtk_adjustment_set_value(adj, gtk_adjustment_get_value(adj) + distance);
}

/// How far the lower edge of `w` is below the upper edge of the scrolled window around it. Below 0 it is above the view.
static inline double tepui_bottom_in_scroller(GtkWidget *w) {
    GtkWidget *scroller = w ? gtk_widget_get_ancestor(w, GTK_TYPE_SCROLLED_WINDOW) : NULL;
    graphene_rect_t bounds;
    if (!scroller || !gtk_widget_compute_bounds(w, scroller, &bounds)) return 0;
    return bounds.origin.y + bounds.size.height;
}

/// The height that `w` wants at the width it has.
static inline double tepui_measure_at_own_width(GtkWidget *w) {
    int least = 0, height = 0;
    if (!w) return 0;
    gtk_widget_measure(w, GTK_ORIENTATION_HORIZONTAL, -1, &least, NULL, NULL, NULL);
    gtk_widget_measure(w, GTK_ORIENTATION_VERTICAL, MAX(least, gtk_widget_get_width(w)), &height, NULL, NULL, NULL);
    return height;
}

/// Before a layout in which something above the view gets taller by `distance`: scrolls so that what is seen stays.
static inline void tepui_scroll_for_growth_above(GtkWidget *w, double distance) {
    GtkWidget *scroller = gtk_widget_get_ancestor(w, GTK_TYPE_SCROLLED_WINDOW);
    if (!scroller) return;
    GtkAdjustment *adj = gtk_scrolled_window_get_vadjustment(GTK_SCROLLED_WINDOW(scroller));
    // The end is further away too, which the layout would tell only after the value was cut off at the old one.
    gtk_adjustment_set_upper(adj, gtk_adjustment_get_upper(adj) + distance);
    gtk_adjustment_set_value(adj, gtk_adjustment_get_value(adj) + distance);
}

static inline void tepui_lazy_placeholder_set_height(GtkWidget *w, double height) {
    if (!w) return;
    gtk_widget_set_size_request(w, -1, (int)(height + 0.5));
    gtk_widget_set_can_target(w, FALSE);
    GtkWidget *slot = tepui_slot(w);
    if (slot != w) {
        gtk_widget_add_css_class(slot, "tepui-lazy-rows");
        gtk_list_box_row_set_selectable(GTK_LIST_BOX_ROW(slot), FALSE);
        gtk_list_box_row_set_activatable(GTK_LIST_BOX_ROW(slot), FALSE);
        gtk_widget_set_focusable(slot, FALSE);
        gtk_widget_set_can_target(slot, FALSE);
    }
}

typedef struct {
    tepui_void_fn fn;
    void *ctx;
    GtkWidget *widget;
    GPtrArray *adjustments;
    guint tick;
    int frames;
} tepui_lazy_watch;

static inline gboolean tepui_on_lazy_tick(GtkWidget *w, GdkFrameClock *clock, gpointer user_data) {
    (void)clock;
    tepui_lazy_watch *watch = (tepui_lazy_watch *)user_data;
    // Frame callbacks run before that frame's layout: from the second one on, all is laid out.
    if (++watch->frames < 2) return G_SOURCE_CONTINUE;
    // A pending scroll first gets to the row it is for.
    for (GtkWidget *a = gtk_widget_get_parent(w); a; a = gtk_widget_get_parent(a)) {
        if (g_object_get_data(G_OBJECT(a), "tepui-scroll-pending")) return G_SOURCE_CONTINUE;
    }
    watch->tick = 0;
    watch->fn(watch->ctx); // may destroy the widget, and with it the watch
    return G_SOURCE_REMOVE;
}

/// Calls the watch's function once the layout is up to date.
static inline void tepui_lazy_queue(GtkWidget *w) {
    tepui_lazy_watch *watch = w ? (tepui_lazy_watch *)g_object_get_data(G_OBJECT(w), "tepui-lazy-watch") : NULL;
    if (!watch || watch->tick != 0) return;
    watch->frames = 0;
    watch->tick = gtk_widget_add_tick_callback(w, tepui_on_lazy_tick, watch, NULL);
}

static inline void tepui_lazy_watch_stop(tepui_lazy_watch *watch) {
    for (guint i = 0; i < watch->adjustments->len; i++) {
        g_signal_handlers_disconnect_by_data(g_ptr_array_index(watch->adjustments, i), watch->widget);
    }
    g_ptr_array_set_size(watch->adjustments, 0);
}

static inline void tepui_on_lazy_map(GtkWidget *w, gpointer user_data) {
    tepui_lazy_watch *watch = (tepui_lazy_watch *)user_data;
    tepui_lazy_watch_stop(watch);
    for (GtkWidget *a = gtk_widget_get_parent(w); a; a = gtk_widget_get_parent(a)) {
        if (!GTK_IS_SCROLLED_WINDOW(a)) continue;
        GtkAdjustment *adj = gtk_scrolled_window_get_vadjustment(GTK_SCROLLED_WINDOW(a));
        g_signal_connect_swapped(adj, "value-changed", G_CALLBACK(tepui_lazy_queue), w);
        g_signal_connect_swapped(adj, "changed", G_CALLBACK(tepui_lazy_queue), w);
        g_ptr_array_add(watch->adjustments, g_object_ref(adj));
    }
    tepui_lazy_queue(w);
}

static inline void tepui_on_lazy_unmap(GtkWidget *w, gpointer user_data) {
    (void)w;
    tepui_lazy_watch_stop((tepui_lazy_watch *)user_data);
}

static inline void tepui_lazy_unwatch(GtkWidget *w) {
    tepui_lazy_watch *watch = w ? (tepui_lazy_watch *)g_object_steal_data(G_OBJECT(w), "tepui-lazy-watch") : NULL;
    if (!watch) return;
    tepui_lazy_watch_stop(watch);
    g_signal_handlers_disconnect_by_data(w, watch);
    if (watch->tick) gtk_widget_remove_tick_callback(w, watch->tick);
    g_ptr_array_unref(watch->adjustments);
    g_free(watch);
}

/// Calls `fn` when `w` shows, and after what is around it scrolls or changes size.
static inline void tepui_lazy_watch_start(GtkWidget *w, tepui_void_fn fn, void *ctx) {
    if (!w || g_object_get_data(G_OBJECT(w), "tepui-lazy-watch")) return;
    tepui_lazy_watch *watch = g_new0(tepui_lazy_watch, 1);
    watch->fn = fn;
    watch->ctx = ctx;
    watch->widget = w;
    watch->adjustments = g_ptr_array_new_with_free_func(g_object_unref);
    g_object_set_data(G_OBJECT(w), "tepui-lazy-watch", watch);
    g_signal_connect(w, "map", G_CALLBACK(tepui_on_lazy_map), watch);
    g_signal_connect(w, "unmap", G_CALLBACK(tepui_on_lazy_unmap), watch);
    if (gtk_widget_get_mapped(w)) tepui_on_lazy_map(w, watch);
}

// 19. The scrolling part of a table

static inline GtkWidget *tepui_table_body_new(int spacing, GtkWidget **out_rows) {
    GtkWidget *scroller = gtk_scrolled_window_new();
    gtk_scrolled_window_set_policy(GTK_SCROLLED_WINDOW(scroller), GTK_POLICY_NEVER, GTK_POLICY_AUTOMATIC);
    gtk_widget_set_vexpand(scroller, TRUE);
    gtk_widget_set_hexpand(scroller, TRUE);
    GtkWidget *rows = gtk_box_new(GTK_ORIENTATION_VERTICAL, spacing);
    gtk_scrolled_window_set_child(GTK_SCROLLED_WINDOW(scroller), rows);
    *out_rows = rows;
    return scroller;
}

/// A table in a scrolling view has no height to fill: it is as tall as its rows or, if it builds
/// them as it scrolls, a page of them. Elsewhere it takes the room there is.
static inline void tepui_table_body_fit(GtkWidget *scroller, gboolean builds_all) {
    GtkWidget *parent = gtk_widget_get_parent(scroller);
    GtkWidget *outer = parent ? gtk_widget_get_ancestor(parent, GTK_TYPE_SCROLLED_WINDOW) : NULL;
    GtkPolicyType outer_policy = GTK_POLICY_NEVER;
    if (outer) gtk_scrolled_window_get_policy(GTK_SCROLLED_WINDOW(outer), NULL, &outer_policy);
    gboolean is_nested = outer_policy != GTK_POLICY_NEVER;
    GtkPolicyType policy = is_nested && builds_all ? GTK_POLICY_NEVER : GTK_POLICY_AUTOMATIC;
    GtkPolicyType current = GTK_POLICY_NEVER;
    gtk_scrolled_window_get_policy(GTK_SCROLLED_WINDOW(scroller), NULL, &current);
    if (current != policy) gtk_scrolled_window_set_policy(GTK_SCROLLED_WINDOW(scroller), GTK_POLICY_NEVER, policy);
    gtk_scrolled_window_set_propagate_natural_height(GTK_SCROLLED_WINDOW(scroller), builds_all);
    gtk_scrolled_window_set_min_content_height(GTK_SCROLLED_WINDOW(scroller), builds_all ? -1 : is_nested ? 400 : 120);
}

/// For tests: how many frames the widget's window has drawn.
static inline gint64 tepui_test_frame_count(GtkWidget *w) {
    GdkFrameClock *clock = w ? gtk_widget_get_frame_clock(w) : NULL;
    return clock ? gdk_frame_clock_get_frame_counter(clock) : -1;
}

/// For tests: how many characters are selected in a text field.
static inline int tepui_test_selection_length(GtkWidget *w) {
    int start = 0, end = 0;
    if (!GTK_IS_EDITABLE(w) || !gtk_editable_get_selection_bounds(GTK_EDITABLE(w), &start, &end)) return 0;
    return end - start;
}

/// For tests: whether `a` comes before `b` in the widget tree.
static inline gboolean tepui_test_precedes(GtkWidget *a, GtkWidget *b) {
    GtkWidget *common = a && b ? gtk_widget_get_ancestor(a, GTK_TYPE_WIDGET) : NULL;
    while (common && common != b && !gtk_widget_is_ancestor(b, common)) {
        a = common;
        common = gtk_widget_get_parent(common);
    }
    while (b && gtk_widget_get_parent(b) != common) b = gtk_widget_get_parent(b);
    for (GtkWidget *w = common && b ? gtk_widget_get_next_sibling(a) : NULL; w; w = gtk_widget_get_next_sibling(w)) {
        if (w == b) return TRUE;
    }
    return FALSE;
}

static inline void tepui_test_count_unmap(GtkWidget *w, gpointer data) {
    (void)data;
    int count = GPOINTER_TO_INT(g_object_get_data(G_OBJECT(w), "tepui-test-unmaps"));
    g_object_set_data(G_OBJECT(w), "tepui-test-unmaps", GINT_TO_POINTER(count + 1));
}

/// For tests: how often `w` left the screen since the first call.
static inline int tepui_test_unmap_count(GtkWidget *w) {
    if (!g_object_get_data(G_OBJECT(w), "tepui-test-counts-unmaps")) {
        g_object_set_data(G_OBJECT(w), "tepui-test-counts-unmaps", GINT_TO_POINTER(1));
        g_signal_connect(w, "unmap", G_CALLBACK(tepui_test_count_unmap), NULL);
    }
    return GPOINTER_TO_INT(g_object_get_data(G_OBJECT(w), "tepui-test-unmaps"));
}

/// For tests: focuses a text field with the cursor at `position`.
static inline void tepui_test_focus_text(GtkWidget *w, int position) {
    gtk_widget_grab_focus(w);
    if (GTK_IS_EDITABLE(w)) gtk_editable_set_position(GTK_EDITABLE(w), position);
}

/// For tests: the cursor's position if the focus is in `w`, else -1.
static inline int tepui_test_focused_position(GtkWidget *w) {
    GtkRoot *root = gtk_widget_get_root(w);
    GtkWidget *focus = root ? gtk_root_get_focus(root) : NULL;
    if (!focus || (focus != w && !gtk_widget_is_ancestor(focus, w))) return -1;
    return GTK_IS_EDITABLE(w) ? gtk_editable_get_position(GTK_EDITABLE(w)) : 0;
}

/// For tests: a plain window around `content`.
/// Drags only find windows with the mark of a window manager, and the X server of the tests has none.
static inline void tepui_test_mark_managed(GtkWidget *win) {
    GdkSurface *surface = gtk_native_get_surface(GTK_NATIVE(win));
    if (!surface || strcmp(G_OBJECT_TYPE_NAME(gdk_surface_get_display(surface)), "GdkX11Display") != 0) return;
    void *all = dlopen(NULL, RTLD_LAZY);
    if (!all) return;
    unsigned long (*xid)(GdkSurface *) = (unsigned long (*)(GdkSurface *))dlsym(all, "gdk_x11_surface_get_xid");
    void *(*display)(GdkDisplay *) = (void *(*)(GdkDisplay *))dlsym(all, "gdk_x11_display_get_xdisplay");
    unsigned long (*atom)(void *, const char *, int) = (unsigned long (*)(void *, const char *, int))dlsym(all, "XInternAtom");
    int (*change)(void *, unsigned long, unsigned long, unsigned long, int, int, const unsigned char *, int) =
        (int (*)(void *, unsigned long, unsigned long, unsigned long, int, int, const unsigned char *, int))dlsym(all, "XChangeProperty");
    if (xid && display && atom && change) {
        void *x = display(gdk_surface_get_display(surface));
        unsigned long state = atom(x, "WM_STATE", 0);
        long normal[2] = { 1, 0 };
        change(x, xid(surface), state, state, 32, 0, (const unsigned char *)normal, 2);
    }
    dlclose(all);
}

static inline GtkWidget *tepui_test_window_present(GtkWidget *content, int width, int height) {
    GtkWidget *win = gtk_window_new();
    gtk_window_set_default_size(GTK_WINDOW(win), width, height);
    gtk_window_set_child(GTK_WINDOW(win), content);
    gtk_window_present(GTK_WINDOW(win));
    tepui_test_mark_managed(win);
    return win;
}

static inline void tepui_test_window_close(GtkWidget *win) {
    gtk_window_set_child(GTK_WINDOW(win), NULL);
    gtk_window_destroy(GTK_WINDOW(win));
}

/// For tests: scrolls as a wheel or scroll bar would.
static inline void tepui_scrolled_window_set_offset(GtkWidget *w, double offset) {
    if (w && GTK_IS_SCROLLED_WINDOW(w)) {
        gtk_adjustment_set_value(gtk_scrolled_window_get_vadjustment(GTK_SCROLLED_WINDOW(w)), offset);
    }
}

static inline double tepui_scrolled_window_get_offset(GtkWidget *w) {
    if (!w || !GTK_IS_SCROLLED_WINDOW(w)) return -1;
    return gtk_adjustment_get_value(gtk_scrolled_window_get_vadjustment(GTK_SCROLLED_WINDOW(w)));
}

#endif // TEPUI_CGTK4_ADWAITA_SHIM_H
