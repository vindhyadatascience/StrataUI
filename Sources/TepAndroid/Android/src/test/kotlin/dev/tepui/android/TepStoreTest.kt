package dev.tepui.android

import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.HelpOutline
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.ui.graphics.luminance
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class TepStoreTest {

    @Test
    fun appliesCreateSetChildrenSetRootUpdateAndDestroyBatches() {
        val store = TepStore()

        val initialBatch = """
        {
          "abiVersion": 1,
          "mutations": [
            {
              "op": "create",
              "handle": 1,
              "widget": {
                "kind": "vStack",
                "spacing": 12.0,
                "padding": { "top": 16.0, "leading": 16.0, "bottom": 16.0, "trailing": 16.0 }
              }
            },
            {
              "op": "create",
              "handle": 2,
              "widget": {
                "kind": "text",
                "text": "Count: 0",
                "fontSize": 28.0,
                "isBold": true,
                "isMonospaced": true
              }
            },
            {
              "op": "create",
              "handle": 3,
              "widget": {
                "kind": "button",
                "title": "Increment",
                "materialIcon": "add",
                "buttonStyle": "borderedProminent"
              }
            },
            {
              "op": "create",
              "handle": 4,
              "widget": {
                "kind": "table",
                "columnTitles": ["Name", "Score"]
              }
            },
            {
              "op": "setChildren",
              "handle": 1,
              "children": [2, 3, 4]
            },
            {
              "op": "setRoot",
              "handle": 1
            }
          ]
        }
        """.trimIndent()

        store.applyMutationBatchJson(initialBatch)

        assertEquals(1L, store.rootHandle)
        assertEquals(4, store.nodes.size)

        val stack = store.nodes[1L]
        assertNotNull(stack)
        assertEquals(listOf(2L, 3L, 4L), stack?.children)
        assertEquals(12f, stack?.spacingDp)
        assertEquals(16f, stack?.padding?.top)

        val text = store.nodes[2L]
        assertEquals("Count: 0", text?.text)
        assertEquals(28f, text?.fontSizeSp)
        assertTrue(text?.isBold == true)
        assertTrue(text?.isMonospaced == true)

        val button = store.nodes[3L]
        assertEquals("Increment", button?.title)
        assertEquals("add", button?.materialIcon)
        assertEquals("borderedProminent", button?.buttonStyle)

        val table = store.nodes[4L]
        assertEquals(listOf("Name", "Score"), table?.columnTitles)

        // Apply minimal single-node update diff -> preserves container children and untouched nodes
        val updateBatch = """
        {
          "abiVersion": 1,
          "mutations": [
            {
              "op": "update",
              "handle": 2,
              "widget": {
                "kind": "text",
                "text": "Count: 1",
                "isDisabled": false
              }
            }
          ]
        }
        """.trimIndent()

        store.applyMutationBatchJson(updateBatch)
        assertEquals("Count: 1", store.nodes[2L]?.text)
        assertEquals(listOf(2L, 3L, 4L), store.nodes[1L]?.children)
        assertFalse(store.nodes[2L]?.isDisabled == true)

        // Apply destroy and clear root
        val teardownBatch = """
        {
          "abiVersion": 1,
          "mutations": [
            { "op": "destroy", "handle": 4 },
            { "op": "setRoot", "handle": null }
          ]
        }
        """.trimIndent()

        store.applyMutationBatchJson(teardownBatch)
        assertNull(store.nodes[4L])
        assertNull(store.rootHandle)
    }

    @Test
    fun parsesDeepNavigationTabsPickerGradientBorderAndCanvasFields() {
        val store = TepStore()
        val batch = """
        {
          "abiVersion": 1,
          "mutations": [
            {
              "op": "create",
              "handle": 10,
              "widget": {
                "kind": "navigationStack",
                "canGoBack": true,
                "navigationDepth": 3
              }
            },
            {
              "op": "create",
              "handle": 11,
              "widget": {
                "kind": "tabView",
                "options": ["Home", "Settings"],
                "tabIcons": ["home", "settings"],
                "selectedIndex": 1
              }
            },
            {
              "op": "create",
              "handle": 12,
              "widget": {
                "kind": "picker",
                "title": "Env",
                "pickerStyle": "segmented",
                "options": ["Dev", "Prod"],
                "selectedIndex": 0
              }
            },
            {
              "op": "create",
              "handle": 13,
              "widget": {
                "kind": "linearGradient",
                "borderColor": { "r": 1.0, "g": 0.5, "b": 0.0, "a": 1.0 },
                "borderWidth": 2.0,
                "gradientStops": [
                  { "color": { "r": 0.1, "g": 0.4, "b": 0.9, "a": 1.0 }, "location": 0.0 },
                  { "color": { "r": 0.6, "g": 0.2, "b": 0.8, "a": 1.0 }, "location": 1.0 }
                ]
              }
            },
            {
              "op": "create",
              "handle": 14,
              "widget": {
                "kind": "canvas",
                "canvasCommands": [
                  { "fill": { "path": [], "color": { "red": 0.0, "green": 0.5, "blue": 1.0, "opacity": 1.0 } } }
                ]
              }
            }
          ]
        }
        """.trimIndent()

        store.applyMutationBatchJson(batch)

        assertTrue(store.nodes[10L]?.canGoBack == true)
        assertEquals(3, store.nodes[10L]?.navigationDepth)

        assertEquals(listOf("Home", "Settings"), store.nodes[11L]?.options)
        assertEquals(listOf("home", "settings"), store.nodes[11L]?.tabIcons)
        assertEquals(1, store.nodes[11L]?.selectedIndex)

        assertEquals("segmented", store.nodes[12L]?.pickerStyle)
        assertEquals(listOf("Dev", "Prod"), store.nodes[12L]?.options)

        assertNotNull(store.nodes[13L]?.borderColor)
        assertEquals(2f, store.nodes[13L]?.borderWidthDp)
        assertEquals(2, store.nodes[13L]?.gradientStops?.size)

        assertNotNull(store.nodes[14L]?.canvasCommandsJson)
        assertTrue(store.nodes[14L]?.canvasCommandsJson?.contains("fill") == true)
    }

    @Test
    fun parsesFramesAlignmentsShapesBitmapsScrollAxesAndAccessibility() {
        val store = TepStore()
        val batch = """
        {
          "abiVersion": 1,
          "mutations": [
            {
              "op": "create",
              "handle": 20,
              "widget": {
                "kind": "scrollView",
                "scrollAxes": "horizontal"
              }
            },
            {
              "op": "create",
              "handle": 21,
              "widget": {
                "kind": "text",
                "text": "Banner",
                "minWidth": 40.0,
                "fillMaxWidth": true,
                "minHeight": 24.0,
                "maxHeight": 120.0,
                "horizontalAlignment": "leading",
                "verticalAlignment": "bottom",
                "textAlignment": "center",
                "accessibilityLabel": "Hero Banner"
              }
            },
            {
              "op": "create",
              "handle": 22,
              "widget": {
                "kind": "shape",
                "shapeKind": "roundedRectangle",
                "cornerRadius": 12.0,
                "fillColor": { "r": 0.1, "g": 0.6, "b": 0.9, "a": 1.0 },
                "strokeColor": { "r": 1.0, "g": 0.5, "b": 0.0, "a": 1.0 },
                "strokeWidth": 2.0
              }
            },
            {
              "op": "create",
              "handle": 23,
              "widget": {
                "kind": "image",
                "imageDataBase64": "iVBORw0KGgo=",
                "imageContentMode": "fill"
              }
            }
          ]
        }
        """.trimIndent()

        store.applyMutationBatchJson(batch)

        assertEquals("horizontal", store.nodes[20L]?.scrollAxes)

        val text = store.nodes[21L]
        assertEquals(40f, text?.minWidthDp)
        assertTrue(text?.fillMaxWidth == true)
        assertEquals(24f, text?.minHeightDp)
        assertEquals(120f, text?.maxHeightDp)
        assertEquals("leading", text?.horizontalAlignment)
        assertEquals("bottom", text?.verticalAlignment)
        assertEquals("center", text?.textAlignment)
        assertEquals("Hero Banner", text?.accessibilityLabel)

        val shape = store.nodes[22L]
        assertEquals("roundedRectangle", shape?.shapeKind)
        assertEquals(12f, shape?.cornerRadiusDp)
        assertNotNull(shape?.fillColor)
        assertNotNull(shape?.strokeColor)
        assertEquals(2f, shape?.strokeWidthDp)

        val image = store.nodes[23L]
        assertEquals("iVBORw0KGgo=", image?.imageDataBase64)
        assertEquals("fill", image?.imageContentMode)

        val tabAndGestureBatch = """
        {
          "abiVersion": 1,
          "mutations": [
            {
              "op": "create",
              "handle": 24,
              "widget": {
                "kind": "tabView",
                "tabViewStyle": "tabBarOnly",
                "options": ["One", "Two"],
                "selectedIndex": 0
              }
            },
            {
              "op": "create",
              "handle": 25,
              "widget": {
                "kind": "group",
                "gestureKind": "tap"
              }
            }
          ]
        }
        """.trimIndent()
        store.applyMutationBatchJson(tabAndGestureBatch)
        assertEquals("tabBarOnly", store.nodes[24L]?.tabViewStyle)
        assertEquals("tap", store.nodes[25L]?.gestureKind)

        val auditBatch = """
        {
          "abiVersion": 1,
          "mutations": [
            {
              "op": "create",
              "handle": 26,
              "widget": {
                "kind": "linearGradient",
                "gradientStartX": 0.5,
                "gradientStartY": 0.0,
                "gradientEndX": 0.5,
                "gradientEndY": 1.0,
                "shadowRadius": 8.0,
                "shadowColor": { "r": 0.0, "g": 0.0, "b": 0.0, "a": 0.5 },
                "accessibilityValue": "42%",
                "accessibilityHint": "Utilization",
                "accessibilityIdentifier": "cpu.card",
                "accessibilityHidden": true
              }
            }
          ]
        }
        """.trimIndent()
        store.applyMutationBatchJson(auditBatch)
        val g = store.nodes[26L]
        assertEquals(0.5f, g?.gradientStartX)
        assertEquals(0.0f, g?.gradientStartY)
        assertEquals(0.5f, g?.gradientEndX)
        assertEquals(1.0f, g?.gradientEndY)
        assertEquals(8f, g?.shadowRadiusDp)
        assertNotNull(g?.shadowColor)
        assertEquals("42%", g?.accessibilityValue)
        assertEquals("Utilization", g?.accessibilityHint)
        assertEquals("cpu.card", g?.accessibilityIdentifier)
        assertTrue(g?.accessibilityHidden == true)

        // strata-cw7: alert action filtering excludes the message Text child matching alertMessage
        val alertBatch = """
        {
          "abiVersion": 1,
          "mutations": [
            { "op": "create", "handle": 30, "widget": { "kind": "alert", "isPresented": true, "alertTitle": "Delete?", "alertMessage": "Cannot be undone." } },
            { "op": "create", "handle": 31, "widget": { "kind": "vstack" } },
            { "op": "create", "handle": 32, "widget": { "kind": "button", "title": "Cancel" } },
            { "op": "create", "handle": 33, "widget": { "kind": "button", "title": "Delete" } },
            { "op": "create", "handle": 34, "widget": { "kind": "text", "text": "Cannot be undone." } },
            { "op": "setChildren", "handle": 30, "children": [31, 32, 33, 34] }
          ]
        }
        """.trimIndent()
        store.applyMutationBatchJson(alertBatch)
        val alertNode = store.nodes[30L]
        assertNotNull(alertNode)
        assertEquals(listOf(32L, 33L), filterAlertActionChildren(alertNode!!, store))
    }

    @Test
    fun resolvesEverySemanticSymbolMaterialIconAndFallsBackToHelpOutline() {
        val allSymbolMaterialNames = listOf(
            "abc", "ac_unit", "accessibility", "accessibility_new", "account_balance", "account_box", "account_circle", "add",
            "add_box", "add_circle", "add_ic_call", "add_link", "add_photo_alternate", "add_shopping_cart", "add_to_queue", "admin_panel_settings",
            "air", "alarm", "alarm_on", "album", "all_inbox", "all_inclusive", "alternate_email", "apartment",
            "apps", "archive", "arrow_back", "arrow_circle_left", "arrow_circle_right", "arrow_circle_up", "arrow_downward", "arrow_forward",
            "arrow_upward", "article", "aspect_ratio", "assignment", "attach_file", "attach_money", "auto_awesome", "auto_fix_high",
            "auto_fix_normal", "auto_stories", "backpack", "backspace", "badge", "balance", "bar_chart", "bathtub",
            "battery_0_bar", "battery_2_bar", "battery_4_bar", "battery_6_bar", "battery_charging_full", "battery_full", "beach_access", "bed",
            "bedtime", "block", "bolt", "book", "bookmark", "bookmark_border", "bookmark_remove", "border_color",
            "brush", "bug_report", "build", "cake", "calculate", "calendar_month", "calendar_today", "call",
            "call_end", "call_made", "call_merge", "call_received", "call_split", "camera", "cameraswitch", "campaign",
            "cancel", "card_giftcard", "casino", "cast", "cast_connected", "center_focus_strong", "center_focus_weak", "change_history",
            "chat", "chat_bubble_outline", "check", "check_box", "check_box_outline_blank", "check_circle", "checklist", "chevron_left",
            "chevron_right", "circle", "close", "closed_caption", "cloud", "cloud_done", "cloud_download", "cloud_off",
            "cloud_sync", "cloud_upload", "code", "colorize", "comment", "compare_arrows", "confirmation_number", "content_copy",
            "content_cut", "content_paste", "contrast", "create", "create_new_folder", "credit_card", "crop", "crop_landscape",
            "crop_portrait", "crop_rotate", "currency_pound", "currency_yen", "dark_mode", "data_array", "data_object", "delete",
            "delete_forever", "description", "desktop_access_disabled", "desktop_mac", "desktop_windows", "devices", "dialpad", "diamond",
            "directions_bike", "directions_boat", "directions_bus", "directions_car", "directions_run", "directions_transit", "directions_walk", "disabled_by_default",
            "dns", "do_not_touch", "dock", "document_scanner", "door_front", "download", "drafts", "drag_handle",
            "draw", "eco", "edit", "edit_note", "edit_off", "eject", "electric_car", "electric_scooter",
            "emoji_events", "error", "error_outline", "euro", "ev_station", "event_available", "event_busy", "exit_to_app",
            "expand_less", "expand_more", "explore", "exposure", "extension", "face", "fact_check", "favorite",
            "favorite_border", "feedback", "festival", "fiber_manual_record", "file_download", "file_upload", "filter_7", "filter_8",
            "filter_9", "filter_drama", "filter_frames", "filter_list", "filter_none", "filter_vintage", "find_in_page", "fingerprint",
            "first_page", "fitness_center", "flag", "flash_off", "flashlight_off", "flashlight_on", "flight", "flight_land",
            "flight_takeoff", "flip_camera_android", "flutter_dash", "folder", "folder_off", "folder_shared", "folder_special", "folder_zip",
            "format_align_center", "format_align_justify", "format_align_left", "format_align_right", "format_bold", "format_indent_decrease", "format_indent_increase", "format_italic",
            "format_list_bulleted", "format_list_numbered", "format_quote", "format_size", "format_underlined", "forum", "forward", "forward_10",
            "forward_30", "forward_to_inbox", "front_hand", "fullscreen", "fullscreen_exit", "functions", "gesture", "gpp_bad",
            "gpp_maybe", "gps_fixed", "grain", "graphic_eq", "grid_view", "group", "group_off", "groups",
            "headphones", "healing", "heart_broken", "height", "help", "help_center", "help_outline", "hexagon",
            "history", "home", "horizontal_split", "hourglass_bottom", "hourglass_empty", "hourglass_top", "hub", "image",
            "inbox", "indeterminate_check_box", "info", "inventory_2", "key", "keyboard", "keyboard_capslock", "keyboard_command_key",
            "keyboard_control_key", "keyboard_double_arrow_down", "keyboard_double_arrow_left", "keyboard_double_arrow_right", "keyboard_double_arrow_up", "keyboard_hide", "keyboard_option_key", "keyboard_return",
            "label", "label_off", "lan", "landscape", "language", "laptop", "last_page", "layers",
            "lens", "library_add", "library_books", "light", "light_mode", "lightbulb", "link",
            "list_alt", "live_help", "local_cafe", "local_fire_department", "local_gas_station", "local_parking", "local_shipping", "location_off",
            "location_searching", "lock", "lock_open", "login", "logout", "looks_3", "looks_4", "looks_5",
            "looks_6", "looks_one", "looks_two", "luggage", "macro_off", "mail", "manage_accounts", "manage_search",
            "map", "mark_chat_read", "mark_chat_unread", "mark_email_unread", "medical_services", "medication", "meeting_room", "memory",
            "menu", "menu_book", "mic", "mic_off", "military_tech", "mode_fan_off", "monitor_heart", "more_horiz",
            "more_vert", "motion_photos_on", "mouse", "move_to_inbox", "movie", "music_note", "navigation", "near_me",
            "newspaper", "nights_stay", "north", "north_east", "north_west", "note_add", "notifications", "notifications_active",
            "notifications_off", "open_in_new", "outbox", "paid", "palette", "park", "pause", "pause_circle",
            "pause_presentation", "payments", "pentagon", "people", "percent", "person", "person_add", "person_off",
            "person_remove", "person_search", "pets", "phone_in_talk", "phonelink_erase", "photo_camera", "photo_library", "piano",
            "picture_in_picture", "picture_in_picture_alt", "pie_chart", "pin", "place", "play_arrow", "play_circle", "playlist_add_check",
            "podcasts", "post_add", "power", "power_settings_new", "present_to_all", "print", "psychology", "public",
            "push_pin", "qr_code", "qr_code_scanner", "queue_music", "radio", "radio_button_unchecked", "receipt", "recent_actors",
            "record_voice_over", "redo", "refresh", "remove", "remove_circle", "remove_shopping_cart", "repeat", "repeat_one",
            "replay", "replay_10", "replay_30", "reply", "report", "restaurant", "rotate_left", "rotate_right",
            "router", "save", "scanner", "scatter_plot", "schedule", "schedule_send", "school", "science",
            "screen_lock_rotation", "search", "security", "select_all", "self_improvement", "sell", "send", "sentiment_satisfied",
            "set_meal", "settings", "settings_applications", "settings_backup_restore", "share", "shield", "shopping_bag", "shopping_basket",
            "shopping_cart", "show_chart", "shuffle", "signal_cellular_alt", "signal_wifi_off", "signpost", "sim_card", "skip_next",
            "skip_previous", "smart_display", "smartphone", "sms", "south_east", "south_west", "space_bar", "speaker",
            "speed", "splitscreen", "sports", "sports_baseball", "sports_basketball", "sports_esports", "sports_football", "sports_soccer",
            "sports_tennis", "star", "star_border", "star_half", "sticky_note_2", "stop", "stop_circle", "storage",
            "storefront", "straighten", "strikethrough_s", "subject", "subtitles", "swap_horiz", "swap_vert", "sync",
            "sync_alt", "table_chart", "table_view", "tablet", "tag", "terminal", "text_fields", "theater_comedy",
            "thermostat", "thumb_down", "thumb_up", "thunderstorm", "timeline", "timer", "tornado", "touch_app",
            "tour", "transform", "trending_down", "trending_flat", "tty", "tune", "tv", "u_turn_left",
            "u_turn_right", "umbrella", "undo", "unfold_more", "update", "upload", "upload_file", "usb",
            "vaccines", "verified", "verified_user", "vertical_split", "video_call", "video_chat", "videocam", "videocam_off",
            "view_agenda", "view_column", "view_in_ar", "view_sidebar", "view_stream", "visibility", "visibility_off", "voicemail",
            "volume_down", "volume_off", "volume_up", "vpn_key", "vpn_lock", "wallet", "warning", "watch",
            "water_drop", "waving_hand", "wb_cloudy", "wb_sunny", "wb_twilight", "web", "web_asset", "weekend",
            "wifi", "wifi_off", "wifi_tethering_error", "wine_bar", "work", "workspace_premium", "workspaces", "zoom_in",
            "zoom_out",
        )

        val fallbackIcon = Icons.AutoMirrored.Rounded.HelpOutline
        for (name in allSymbolMaterialNames) {
            val resolved = resolveMaterialIcon(name)
            if (name == "help_outline") {
                assertEquals(fallbackIcon, resolved)
            } else {
                assertNotEquals("Expected mapped icon for $name, got HelpOutline fallback", fallbackIcon, resolved)
            }
        }
        assertEquals(fallbackIcon, resolveMaterialIcon("nonexistent_material_icon"))
    }

    @Test
    fun parsesAndResolvesThemeDependentSemanticColorsInLightAndDarkSchemes() {
        val store = TepStore()
        val batch = """
        {
          "abiVersion": 1,
          "mutations": [
            {
              "op": "create",
              "handle": 40,
              "widget": {
                "kind": "text",
                "text": "Secondary",
                "foreground": { "r": 0.0, "g": 0.0, "b": 0.0, "a": 0.7, "semantic": "secondary" }
              }
            },
            {
              "op": "create",
              "handle": 41,
              "widget": {
                "kind": "text",
                "text": "Tertiary",
                "foreground": { "r": 0.0, "g": 0.0, "b": 0.0, "a": 0.45, "semantic": "tertiary" }
              }
            },
            {
              "op": "create",
              "handle": 42,
              "widget": {
                "kind": "shape",
                "shapeKind": "roundedRectangle",
                "fillColor": { "r": 0.98, "g": 0.98, "b": 0.99, "a": 1.0, "semantic": "background" }
              }
            },
            {
              "op": "create",
              "handle": 43,
              "widget": {
                "kind": "shape",
                "shapeKind": "roundedRectangle",
                "fillColor": { "r": 0.94, "g": 0.94, "b": 0.96, "a": 1.0, "semantic": "secondaryBackground" }
              }
            },
            {
              "op": "create",
              "handle": 44,
              "widget": {
                "kind": "shape",
                "shapeKind": "roundedRectangle",
                "fillColor": { "r": 0.94, "g": 0.94, "b": 0.96, "a": 0.85, "semantic": "material" }
              }
            },
            {
              "op": "create",
              "handle": 45,
              "widget": {
                "kind": "shape",
                "shapeKind": "rectangle",
                "fillColor": { "r": 0.5, "g": 0.5, "b": 0.52, "a": 0.35, "semantic": "separator" }
              }
            },
            {
              "op": "create",
              "handle": 46,
              "widget": {
                "kind": "shape",
                "shapeKind": "rectangle",
                "fillColor": { "r": 0.1, "g": 0.45, "b": 0.95, "a": 1.0 }
              }
            }
          ]
        }
        """.trimIndent()

        store.applyMutationBatchJson(batch)
        val light = lightColorScheme()
        val dark = darkColorScheme()

        val secondary = store.nodes[40L]!!.foregroundColor!!
        assertEquals("secondary", secondary.semantic)
        assertEquals(light.onSurfaceVariant, secondary.resolve(light))
        assertEquals(dark.onSurfaceVariant, secondary.resolve(dark))
        assertTrue("Dark secondary text must be light", secondary.resolve(dark).luminance() > 0.5f)
        assertTrue("Light secondary text must be dark", secondary.resolve(light).luminance() < 0.4f)

        val tertiary = store.nodes[41L]!!.foregroundColor!!
        assertEquals("tertiary", tertiary.semantic)
        assertTrue(tertiary.resolve(dark).alpha < 0.8f)
        assertEquals(dark.onSurfaceVariant.red, tertiary.resolve(dark).red, 0.001f)

        val bg = store.nodes[42L]!!.fillColor!!
        assertEquals(light.surface, bg.resolve(light))
        assertEquals(dark.surface, bg.resolve(dark))
        assertTrue("Dark background must be dark", bg.resolve(dark).luminance() < 0.2f)

        val secondaryBg = store.nodes[43L]!!.fillColor!!
        assertEquals(light.surfaceContainerLow, secondaryBg.resolve(light))
        assertEquals(dark.surfaceContainerLow, secondaryBg.resolve(dark))
        assertTrue("Dark secondary background must be dark", secondaryBg.resolve(dark).luminance() < 0.25f)

        val material = store.nodes[44L]!!.fillColor!!
        assertEquals(0.85f, material.resolve(dark).alpha, 0.001f)
        assertTrue("Dark material must be dark", material.resolve(dark).copy(alpha = 1f).luminance() < 0.25f)

        val separator = store.nodes[45L]!!.fillColor!!
        assertEquals(light.outlineVariant, separator.resolve(light))
        assertEquals(dark.outlineVariant, separator.resolve(dark))

        val fixed = store.nodes[46L]!!.fillColor!!
        assertNull(fixed.semantic)
        assertEquals(fixed.resolve(light), fixed.resolve(dark))
    }

    @Test
    fun parsesAndComputesToolbarPartitionsAdaptiveGridAndNestedNavTitle() {
        val store = TepStore()
        val batch = """
        {
          "abiVersion": 1,
          "mutations": [
            { "op": "create", "handle": 50, "widget": { "kind": "navigationStack" } },
            { "op": "create", "handle": 51, "widget": { "kind": "toolbar" } },
            { "op": "create", "handle": 52, "widget": { "kind": "list", "navigationTitle": "Inbox" } },
            { "op": "create", "handle": 53, "widget": { "kind": "button", "title": "Lead", "toolbarPlacement": "navigation" } },
            { "op": "create", "handle": 54, "widget": { "kind": "text", "text": "Principal", "toolbarPlacement": "principal" } },
            { "op": "create", "handle": 55, "widget": { "kind": "button", "title": "Add", "toolbarPlacement": "primaryAction" } },
            { "op": "create", "handle": 56, "widget": { "kind": "button", "title": "Archive", "toolbarPlacement": "bottomBar" } },
            { "op": "create", "handle": 57, "widget": { "kind": "button", "title": "Keyboard", "toolbarPlacement": "keyboard" } },
            { "op": "create", "handle": 58, "widget": { "kind": "text", "text": "Chip", "paddingInsideBackground": true } },
            { "op": "create", "handle": 59, "widget": { "kind": "spacer", "minLength": 40.0 } },
            { "op": "create", "handle": 60, "widget": { "kind": "table", "columnTitles": ["Name", "Kind"], "sortColumnIndex": 0, "sortAscending": false } },
            { "op": "create", "handle": 61, "widget": { "kind": "lazyVGrid", "gridColumnSpecs": ["adaptive:80:inf"], "spacing": 8.0 } },
            { "op": "setChildren", "handle": 51, "children": [52, 53, 54, 55, 56, 57] },
            { "op": "setChildren", "handle": 50, "children": [51] }
          ]
        }
        """.trimIndent()

        store.applyMutationBatchJson(batch)

        val parts = partitionToolbarChildren(store.nodes[51L]!!.children, store)
        assertEquals(listOf(53L), parts.leading)
        assertEquals(listOf(54L), parts.principal)
        assertEquals(listOf(55L), parts.trailing)
        assertEquals(listOf(56L), parts.bottom)
        assertEquals(listOf(52L), parts.content)

        assertEquals("Inbox", resolveNavigationTitle(store.nodes[50L]!!, store))
        assertTrue(store.nodes[58L]!!.paddingInsideBackground)
        assertEquals(40f, store.nodes[59L]!!.minLengthDp)
        assertEquals(0, store.nodes[60L]!!.sortColumnIndex)
        assertFalse(store.nodes[60L]!!.sortAscending)

        assertEquals(3, computeLazyGridColumnCount(listOf("adaptive:80:inf"), null, 300f, 8f))
        assertEquals(3, computeLazyGridColumnCount(listOf("flexible:10:inf", "flexible:10:inf", "flexible:10:inf"), null, 300f, 8f))
        assertEquals(2, computeLazyGridColumnCount(emptyList(), 2, 300f, 8f))
    }

    @Test
    fun parsesCommandMenuHostPartitionsAndShortcutHints() {
        val store = TepStore()
        val batch = """
        {
          "abiVersion": 1,
          "mutations": [
            { "op": "create", "handle": 70, "widget": { "kind": "vStack", "commandMenuRole": "bar" } },
            { "op": "create", "handle": 71, "widget": { "kind": "menu", "title": "File", "commandMenuRole": "menu" } },
            { "op": "create", "handle": 72, "widget": { "kind": "menu", "title": "Tools", "commandMenuRole": "menu" } },
            { "op": "create", "handle": 73, "widget": { "kind": "vStack" } },
            { "op": "create", "handle": 74, "widget": { "kind": "button", "title": "Run Tool", "acceleratorKey": "r", "acceleratorModifiers": ["Ctrl", "Shift"] } },
            { "op": "create", "handle": 75, "widget": { "kind": "toggle", "title": "Show Sidebar", "isOn": true } },
            { "op": "setChildren", "handle": 72, "children": [74, 75] },
            { "op": "setChildren", "handle": 70, "children": [71, 72, 73] }
          ]
        }
        """.trimIndent()

        store.applyMutationBatchJson(batch)

        val host = store.nodes[70L]!!
        assertEquals("bar", host.commandMenuRole)
        val parts = partitionCommandMenuHostChildren(host.children, store)
        assertEquals(listOf(71L, 72L), parts.menus)
        assertEquals(listOf(73L), parts.content)

        val runTool = store.nodes[74L]!!
        assertEquals("r", runTool.acceleratorKey)
        assertEquals(listOf("Ctrl", "Shift"), runTool.acceleratorModifiers)
        assertEquals("Ctrl+Shift+R", formatShortcutHint(runTool.acceleratorKey, runTool.acceleratorModifiers))
        assertEquals("Ctrl+Enter", formatShortcutHint("return", listOf("Ctrl")))
        assertNull(formatShortcutHint(null, listOf("Ctrl")))

        val stylesBatch = """
        {
          "abiVersion": 1,
          "mutations": [
            { "op": "create", "handle": 80, "widget": { "kind": "tabView", "options": ["Controls", "Other"], "tabBadges": ["2", ""], "selectedIndex": 0 } },
            { "op": "create", "handle": 81, "widget": { "kind": "textField", "placeholder": "Plain", "textFieldStyle": "plain" } },
            { "op": "create", "handle": 82, "widget": { "kind": "list", "listStyle": "inset" } },
            { "op": "create", "handle": 83, "widget": { "kind": "image", "imageName": "tepui-sample", "imageResizable": true, "imageContentMode": "fill" } }
          ]
        }
        """.trimIndent()
        store.applyMutationBatchJson(stylesBatch)
        assertEquals(listOf("2", ""), store.nodes[80L]?.tabBadges)
        assertEquals("plain", store.nodes[81L]?.textFieldStyle)
        assertEquals("inset", store.nodes[82L]?.listStyle)
        assertEquals("tepui-sample", store.nodes[83L]?.imageName)
        assertTrue(store.nodes[83L]?.imageResizable == true)
        assertEquals("fill", store.nodes[83L]?.imageContentMode)
    }

    @Test
    fun parsesAnimationsFrameAlignmentDragDropAndTableColumns() {
        val store = TepStore()
        val batch = """
        {
          "abiVersion": 1,
          "animationName": "easeInOut(0.4)",
          "mutations": [
            {
              "op": "create",
              "handle": 90,
              "widget": {
                "kind": "text",
                "text": "Card",
                "width": 200.0,
                "height": 60.0,
                "paddingInsideFrame": true,
                "frameHorizontalAlignment": "trailing",
                "frameVerticalAlignment": "bottom",
                "animationName": "easeInOut(0.4)",
                "transitionName": "scale",
                "dragPayload": "payload-1",
                "acceptsDrop": true
              }
            },
            {
              "op": "create",
              "handle": 91,
              "widget": {
                "kind": "table",
                "columnTitles": ["Name", "Size"],
                "tableColumnWidths": [0.0, 90.0],
                "tableColumnMinWidths": [0.0, 60.0],
                "tableColumnIDs": ["name", "size"],
                "tableColumnTitles": ["Name", "Size"],
                "tableColumnShown": [true, false],
                "tableSelectionMode": "single",
                "totalRowCount": 1000,
                "visibleRowStart": 0,
                "visibleRowEnd": 50
              }
            }
          ]
        }
        """.trimIndent()

        store.applyMutationBatchJson(batch)
        assertEquals("easeInOut(0.4)", store.lastBatchAnimationName)

        val card = store.nodes[90L]!!
        assertTrue(card.paddingInsideFrame)
        assertEquals("trailing", card.frameHorizontalAlignment)
        assertEquals("bottom", card.frameVerticalAlignment)
        assertEquals("easeInOut(0.4)", card.animationName)
        assertEquals("scale", card.transitionName)
        assertEquals("payload-1", card.dragPayload)
        assertTrue(card.acceptsDrop)

        val table = store.nodes[91L]!!
        assertEquals(listOf(0f, 90f), table.tableColumnWidths)
        assertEquals(listOf(0f, 60f), table.tableColumnMinWidths)
        assertEquals(listOf("name", "size"), table.tableColumnIDs)
        assertEquals(listOf("Name", "Size"), table.tableColumnTitles)
        assertEquals(listOf(true, false), table.tableColumnShown)
        assertEquals("single", table.tableSelectionMode)
        assertEquals(1000, table.totalRowCount)
        assertEquals(0, table.visibleRowStart)
        assertEquals(50, table.visibleRowEnd)

        assertEquals(0, parseAnimationDurationMs(null))
        assertEquals(400, parseAnimationDurationMs("easeInOut(0.4)"))
        assertEquals(1000, parseAnimationDurationMs("linear(1.0)"))
        assertEquals(40_000, parseAnimationDurationMs("linear(40.0)"))
        assertEquals(600, parseAnimationDurationMs("spring(0.6,0.2)"))
        assertEquals(500, parseAnimationDurationMs("spring"))
        assertEquals(350, parseAnimationDurationMs("default"))

        assertEquals(androidx.compose.ui.Alignment.Center, resolveFrameAlignment(null, null))
        assertEquals(androidx.compose.ui.Alignment.TopStart, resolveFrameAlignment("leading", "top"))
        assertEquals(androidx.compose.ui.Alignment.BottomEnd, resolveFrameAlignment("trailing", "bottom"))
        assertEquals(androidx.compose.ui.Alignment.CenterStart, resolveFrameAlignment("leading", "center"))
    }

    @Test
    fun aDragLocksUnlessItIsDiagonal() {
        assertTrue(tepLocksAxis(androidx.compose.ui.geometry.Offset(3f, -30f)))
        assertTrue(!tepLocksAxis(androidx.compose.ui.geometry.Offset(-20f, 30f)))
    }

    @Test
    fun aFlingStopsAtTheNearestPlaceOrTheNextOne() {
        val places = listOf(0f, 100f, 200f, 300f, 400f)
        assertEquals(300f, tepSnapPlace(places, 20f, 310f, 2000f, false))
        assertEquals(100f, tepSnapPlace(places, 20f, 310f, 2000f, true))
        assertEquals(300f, tepSnapPlace(places, 380f, 10f, -2000f, true))
        assertEquals(0f, tepSnapPlace(places, 20f, 60f, 100f, true))
        assertEquals(null, tepSnapPlace(emptyList(), 20f, 60f, 100f, true))
    }

    @Test
    fun parsesShadowOffsetsStepFlagsAndComputesSliderStepsAndGradientStops() {
        val store = TepStore()
        val batch = """
        {
          "abiVersion": 1,
          "mutations": [
            {
              "op": "create",
              "handle": 100,
              "widget": {
                "kind": "shape",
                "shapeKind": "circle",
                "shadowRadius": 6.0,
                "shadowX": 2.5,
                "shadowY": 4.0,
                "shadowColor": { "r": 0.0, "g": 0.0, "b": 0.0, "a": 0.4 }
              }
            },
            {
              "op": "create",
              "handle": 101,
              "widget": {
                "kind": "slider",
                "doubleValue": 20.0,
                "rangeLower": 0.0,
                "rangeUpper": 100.0,
                "stepValue": 10.0
              }
            },
            {
              "op": "create",
              "handle": 102,
              "widget": {
                "kind": "slider",
                "doubleValue": 0.5,
                "rangeLower": 0.0,
                "rangeUpper": 1.0
              }
            },
            {
              "op": "create",
              "handle": 103,
              "widget": {
                "kind": "radialGradient",
                "gradientStartX": 0.5,
                "gradientStartY": 0.5,
                "rangeLower": 10.0,
                "rangeUpper": 80.0,
                "gradientStops": [
                  { "color": { "r": 1.0, "g": 0.0, "b": 0.0, "a": 1.0 }, "location": 0.0 },
                  { "color": { "r": 0.0, "g": 1.0, "b": 0.0, "a": 1.0 }, "location": 0.25 },
                  { "color": { "r": 0.0, "g": 0.0, "b": 1.0, "a": 1.0 }, "location": 1.0 }
                ]
              }
            }
          ]
        }
        """.trimIndent()

        store.applyMutationBatchJson(batch)

        val circle = store.nodes[100L]!!
        assertEquals("circle", circle.shapeKind)
        assertEquals(6f, circle.shadowRadiusDp)
        assertEquals(2.5f, circle.shadowXDp)
        assertEquals(4f, circle.shadowYDp)
        assertNotEquals("a pill unless square", androidx.compose.foundation.shape.CircleShape, resolveTepShape("circle", null))
        assertEquals(androidx.compose.foundation.shape.CircleShape, resolveTepShape("capsule", null))
        assertEquals(androidx.compose.ui.graphics.RectangleShape, resolveTepShape("rectangle", null))
        assertNotEquals(androidx.compose.foundation.shape.CircleShape, resolveTepShape("ellipse", null))

        val stepped = store.nodes[101L]!!
        assertTrue(stepped.hasStepValue)
        assertTrue(stepped.hasRangeUpper)
        assertEquals(9, computeSliderSteps(stepped.rangeLower, stepped.rangeUpper, stepped.stepValue))

        val continuous = store.nodes[102L]!!
        assertFalse(continuous.hasStepValue)
        assertEquals(0, computeSliderSteps(continuous.rangeLower, continuous.rangeUpper, null))
        assertEquals(0, computeSliderSteps(0.0, 10.0, 0.0))
        assertEquals(0, computeSliderSteps(0.0, 10.0, 20.0))

        val radial = store.nodes[103L]!!
        assertTrue(radial.hasRangeUpper)
        assertEquals(10.0, radial.rangeLower, 0.001)
        assertEquals(80.0, radial.rangeUpper, 0.001)
        val stops = buildGradientColorStops(radial.gradientStops, lightColorScheme())
        assertEquals(3, stops.size)
        assertEquals(0.0f, stops[0].first, 0.001f)
        assertEquals(0.25f, stops[1].first, 0.001f)
        assertEquals(1.0f, stops[2].first, 0.001f)
    }

    @Test
    fun desktopTier1ShortcutsTableKeyboardAdaptiveBreakpointsAndHelpText() {
        val store = TepStore()
        val batch = """
        {
          "abiVersion": 1,
          "mutations": [
            { "op": "create", "handle": 200, "widget": { "kind": "vstack", "commandMenuRole": "bar" } },
            { "op": "create", "handle": 201, "widget": { "kind": "menu", "title": "File", "commandMenuRole": "menu" } },
            { "op": "create", "handle": 202, "widget": { "kind": "button", "title": "Save", "helpText": "Save document", "acceleratorKey": "s", "acceleratorModifiers": ["Ctrl"] } },
            { "op": "create", "handle": 203, "widget": { "kind": "button", "title": "Refresh", "acceleratorKey": "r", "acceleratorModifiers": [] } },
            { "op": "create", "handle": 204, "widget": { "kind": "button", "title": "Disabled", "isDisabled": true, "acceleratorKey": "d", "acceleratorModifiers": ["Ctrl"] } },
            { "op": "create", "handle": 205, "widget": { "kind": "navigationStack", "canGoBack": true } },
            { "op": "create", "handle": 206, "widget": { "kind": "sheet", "isPresented": true } },
            { "op": "setChildren", "handle": 201, "children": [202, 203, 204] },
            { "op": "setChildren", "handle": 200, "children": [201, 205, 206] },
            { "op": "setRoot", "handle": 200 }
          ]
        }
        """.trimIndent()

        store.applyMutationBatchJson(batch)

        assertEquals("Save document", store.nodes[202L]?.helpText)

        // Ctrl+S matches both when unfocused and when a text input is focused
        assertEquals(202L, matchShortcutNode(store, "s", ctrlOrMeta = true, shift = false, alt = false, isTextInputFocused = false))
        assertEquals(202L, matchShortcutNode(store, "s", ctrlOrMeta = true, shift = false, alt = false, isTextInputFocused = true))
        // Unmodified 'r' matches when unfocused, but is blocked when typing inside a TextField
        assertEquals(203L, matchShortcutNode(store, "r", ctrlOrMeta = false, shift = false, alt = false, isTextInputFocused = false))
        assertNull(matchShortcutNode(store, "r", ctrlOrMeta = false, shift = false, alt = false, isTextInputFocused = true))
        // Disabled shortcut is never triggered
        assertNull(matchShortcutNode(store, "d", ctrlOrMeta = true, shift = false, alt = false, isTextInputFocused = false))

        fun match(shortcut: String, pressed: String, shift: Boolean = false, typed: String? = null): Boolean {
            val keys = TepStore()
            keys.applyMutationBatchJson(
                """{"abiVersion":1,"mutations":[{"op":"create","handle":1,"widget":{"kind":"button","title":"A","acceleratorKey":${org.json.JSONObject.quote(shortcut)},"acceleratorModifiers":["Ctrl"]}},{"op":"setRoot","handle":1}]}""",
            )
            return matchShortcutNode(keys, pressed, ctrlOrMeta = true, shift = shift, alt = false, isTextInputFocused = false, typed = typed) == 1L
        }
        assertTrue(match("\uF700", "upArrow") && match("[", "[") && match("\uF704", "f1") && match("\u007F", "deleteForward"))
        assertTrue(match("+", "=") && match("+", "=", shift = true, typed = "+") && match("?", "/", shift = true, typed = "?"))
        assertFalse(match("s", "s", shift = true, typed = "S") || match("=", "=", shift = true, typed = "+") || match("\uF728", "delete"))
        assertEquals("Ctrl+↑", formatShortcutHint("\uF700", listOf("Ctrl")))
        assertEquals("Ctrl+Enter", formatShortcutHint("\r", listOf("Ctrl")))
        assertEquals("F5", formatShortcutHint("\uF708", emptyList()))
        assertEquals(android.view.KeyEvent.KEYCODE_F5, wireKeyToAndroidKeyCode("\uF708"))
        assertEquals(android.view.KeyEvent.KEYCODE_DPAD_UP, wireKeyToAndroidKeyCode("\uF700"))

        assertEquals(206L, findDismissableModalHandle(store))
        assertEquals(205L, findPoppableNavigationStackHandle(store))

        // Android KeyCode & meta mask helpers for Activity.onProvideKeyboardShortcuts
        assertEquals(android.view.KeyEvent.KEYCODE_S, wireKeyToAndroidKeyCode("s"))
        assertEquals(android.view.KeyEvent.KEYCODE_ENTER, wireKeyToAndroidKeyCode("return"))
        assertEquals(
            android.view.KeyEvent.META_CTRL_ON or android.view.KeyEvent.META_SHIFT_ON,
            wireModifiersToAndroidMetaState(listOf("Ctrl", "Shift")),
        )

        // Table keyboard navigation (table.keyboard: row 0 -> Down -> Down -> End -> Home)
        assertEquals(0, computeTableNextFocusIndex(-1, 1000, "down"))
        assertEquals(1, computeTableNextFocusIndex(0, 1000, "down"))
        assertEquals(2, computeTableNextFocusIndex(1, 1000, "down"))
        assertEquals(999, computeTableNextFocusIndex(2, 1000, "end"))
        assertEquals(998, computeTableNextFocusIndex(999, 1000, "up"))
        assertEquals(0, computeTableNextFocusIndex(998, 1000, "home"))
        assertEquals(-1, computeTableNextFocusIndex(0, 0, "down"))

        // Adaptive TabView chrome breakpoints (phone <600, tablet 600..<1360, desktop >=1360)
        assertEquals(TepTabChromeMode.BottomBar, resolveTabChromeMode(360f, "automatic"))
        assertEquals(TepTabChromeMode.NavigationRail, resolveTabChromeMode(860f, "automatic"))
        assertEquals(TepTabChromeMode.PermanentDrawer, resolveTabChromeMode(1360f, "automatic"))
        assertEquals(TepTabChromeMode.BottomBar, resolveTabChromeMode(1440f, "tabBarOnly"))

        // Window size class sync breakpoints
        assertEquals(false to true, resolveWindowSizeClasses(360f, 800f))
        assertEquals(true to true, resolveWindowSizeClasses(860f, 800f))
        assertEquals(true to false, resolveWindowSizeClasses(832f, 384f))
    }

    @Test
    fun parsesKeyboardOptionsMultilineAndGraphicsLayerTransforms() {
        val store = TepStore()
        val batch = """
        {
          "abiVersion": 1,
          "mutations": [
            {
              "op": "create",
              "handle": 300,
              "widget": {
                "kind": "textField",
                "placeholder": "Amount",
                "keyboardType": "decimalPad",
                "autocapitalization": "never",
                "isMultiline": true,
                "lineLimit": 4
              }
            },
            {
              "op": "create",
              "handle": 301,
              "widget": {
                "kind": "text",
                "text": "Transformed",
                "rotationDegrees": 15.0,
                "scaleX": 1.25,
                "scaleY": 0.9,
                "offsetX": 8.0,
                "offsetY": -4.0
              }
            }
          ]
        }
        """.trimIndent()

        store.applyMutationBatchJson(batch)

        val field = store.nodes[300L]!!
        assertEquals("decimalPad", field.keyboardType)
        assertEquals("never", field.autocapitalization)
        assertTrue(field.isMultiline)
        val kb = resolveTepKeyboardOptions(field.keyboardType, field.autocapitalization, field.isMultiline)
        assertEquals(androidx.compose.ui.text.input.KeyboardType.Decimal, kb.keyboardType)
        assertEquals(androidx.compose.ui.text.input.KeyboardCapitalization.None, kb.capitalization)
        assertEquals(androidx.compose.ui.text.input.ImeAction.Default, kb.imeAction)

        val emailKb = resolveTepKeyboardOptions("emailAddress", "words", isMultiline = false)
        assertEquals(androidx.compose.ui.text.input.KeyboardType.Email, emailKb.keyboardType)
        assertEquals(androidx.compose.ui.text.input.KeyboardCapitalization.Words, emailKb.capitalization)
        assertEquals(androidx.compose.ui.text.input.ImeAction.Done, emailKb.imeAction)

        val tx = store.nodes[301L]!!
        assertEquals(15f, tx.rotationDegrees)
        assertEquals(1.25f, tx.scaleX)
        assertEquals(0.9f, tx.scaleY)
        assertEquals(8f, tx.offsetXDp)
        assertEquals(-4f, tx.offsetYDp)
    }

    @Test
    fun parsesLineSpacingAndCombinedShapeFillAndStroke() {
        val store = TepStore()
        val batch = """
        {
          "abiVersion": 1,
          "mutations": [
            {
              "op": "create",
              "handle": 400,
              "widget": {
                "kind": "text",
                "text": "Spaced Copy",
                "lineSpacing": 8.0
              }
            },
            {
              "op": "create",
              "handle": 401,
              "widget": {
                "kind": "shape",
                "shapeKind": "roundedRectangle",
                "cornerRadius": 12.0,
                "fillColor": { "red": 0.1, "green": 0.4, "blue": 0.9, "opacity": 1.0 },
                "strokeColor": { "red": 1.0, "green": 1.0, "blue": 1.0, "opacity": 1.0 },
                "strokeWidth": 2.0
              }
            }
          ]
        }
        """.trimIndent()

        store.applyMutationBatchJson(batch)

        val textNode = store.nodes[400L]!!
        assertEquals(8f, textNode.lineSpacingSp)

        val shapeNode = store.nodes[401L]!!
        assertEquals("roundedRectangle", shapeNode.shapeKind)
        assertEquals(12f, shapeNode.cornerRadiusDp)
        assertNotNull(shapeNode.fillColor)
        assertNotNull(shapeNode.strokeColor)
        assertEquals(2f, shapeNode.strokeWidthDp)
    }

    @Test
    fun parsesToggleStyleAndModernButtonRoles() {
        val store = TepStore()
        val batch = """
        {
          "abiVersion": 1,
          "mutations": [
            {
              "op": "create",
              "handle": 410,
              "widget": {
                "kind": "toggle",
                "title": "Accept Terms",
                "isOn": true,
                "toggleStyle": "checkbox"
              }
            },
            {
              "op": "create",
              "handle": 411,
              "widget": {
                "kind": "toggle",
                "title": "Pinned",
                "isOn": false,
                "toggleStyle": "button"
              }
            },
            {
              "op": "create",
              "handle": 412,
              "widget": {
                "kind": "button",
                "title": "Close",
                "buttonRole": "close"
              }
            }
          ]
        }
        """.trimIndent()

        store.applyMutationBatchJson(batch)

        assertEquals("checkbox", store.nodes[410L]?.toggleStyle)
        assertEquals("button", store.nodes[411L]?.toggleStyle)
        assertEquals("close", store.nodes[412L]?.buttonRole)
    }

    @Test
    fun parsesImagePointSizeInterpolationAndStackSizedBy() {
        val store = TepStore()
        val batch = """
        {
          "abiVersion": 1,
          "mutations": [
            {
              "op": "create",
              "handle": 420,
              "widget": {
                "kind": "image",
                "imagePointWidth": 200.0,
                "imagePointHeight": 100.0,
                "imageInterpolation": "none",
                "imageResizable": false
              }
            },
            {
              "op": "create",
              "handle": 421,
              "widget": {
                "kind": "zStack",
                "stackSizedBy": "first",
                "gestureKind": "geometry"
              }
            }
          ]
        }
        """.trimIndent()

        store.applyMutationBatchJson(batch)

        assertEquals(200f, store.nodes[420L]?.imagePointWidthDp)
        assertEquals(100f, store.nodes[420L]?.imagePointHeightDp)
        assertEquals("none", store.nodes[420L]?.imageInterpolation)
        assertEquals("first", store.nodes[421L]?.stackSizedBy)
        assertEquals("geometry", store.nodes[421L]?.gestureKind)
    }

    @Test
    fun semanticColorsPreserveAlphaInDarkMode() {
        val scheme = androidx.compose.material3.darkColorScheme()
        // Color.secondary (baseline alpha 0.7) with .opacity(0.12) => fallback alpha 0.084.
        val secondaryTint = TepColor(
            fallback = androidx.compose.ui.graphics.Color(0.5f, 0.5f, 0.5f, 0.7f * 0.12f),
            semantic = "secondary",
        ).resolve(scheme)
        // Color.tertiary (baseline alpha 0.45) with .opacity(0.10) => fallback alpha 0.045.
        val tertiaryTint = TepColor(
            fallback = androidx.compose.ui.graphics.Color(0.5f, 0.5f, 0.5f, 0.45f * 0.10f),
            semantic = "tertiary",
        ).resolve(scheme)
        // Separator (baseline alpha 0.35) with .opacity(0.25) => fallback alpha 0.0875.
        val separatorTint = TepColor(
            fallback = androidx.compose.ui.graphics.Color(0.5f, 0.5f, 0.5f, 0.35f * 0.25f),
            semantic = "separator",
        ).resolve(scheme)

        assertEquals(0.12f, secondaryTint.alpha, 0.01f)
        assertEquals(0.065f, tertiaryTint.alpha, 0.01f)
        assertEquals(0.25f, separatorTint.alpha, 0.01f)
    }

    @Test
    fun tepAccentColorSchemeDerivesHarmoniousBrandSlotsInLightAndDark() {
        val lightAccent = androidx.compose.ui.graphics.Color(0xFFB53694)
        val darkAccent = androidx.compose.ui.graphics.Color(0xFFD57BBA)

        val light = tepAccentColorScheme(lightColorScheme(), lightAccent, darkAccent, isDark = false)
        val dark = tepAccentColorScheme(darkColorScheme(), lightAccent, darkAccent, isDark = true)

        assertEquals(lightAccent, light.primary)
        assertEquals(darkAccent, dark.primary)
        assertTrue("Light accent onPrimary should be light", light.onPrimary.luminance() > 0.8f)
        assertTrue("Dark accent onPrimary should be dark", dark.onPrimary.luminance() < 0.2f)
        assertTrue("Dark secondaryContainer should stay dark", dark.secondaryContainer.luminance() < 0.25f)
        assertTrue("Light secondaryContainer should stay light", light.secondaryContainer.luminance() > 0.6f)
        // White, or black on a pale accent, can be read in both themes.
        for (accent in listOf(0xFFD95933, 0xFFC442A2, 0xFF004080, 0xFFDC2626, 0xFFF5E661)) {
            val color = androidx.compose.ui.graphics.Color(accent)
            for (isDark in listOf(false, true)) {
                val scheme = tepAccentColorScheme(if (isDark) darkColorScheme() else lightColorScheme(), color, color, isDark)
                val (low, high) = listOf(scheme.primary.luminance(), scheme.onPrimary.luminance()).sorted()
                assertTrue("$accent in ${if (isDark) "dark" else "light"}", (high + 0.05f) / (low + 0.05f) >= 3f)
                assertEquals(accent != 0xFFF5E661, scheme.onPrimary == androidx.compose.ui.graphics.Color.White)
            }
        }
        assertTrue("Dark secondaryContainer should carry accent hue", dark.secondaryContainer.red > dark.secondaryContainer.green)
    }

    @Test
    fun parsesXcodeAccentColorSetWithHexAndDarkAppearance() {
        val manifest = """
        {
          "colors" : [
            {
              "color" : {
                "color-space" : "srgb",
                "components" : {
                  "alpha" : "1.000",
                  "blue" : "0x94",
                  "green" : "0x36",
                  "red" : "0xB5"
                }
              },
              "idiom" : "universal"
            },
            {
              "appearances" : [
                {
                  "appearance" : "luminosity",
                  "value" : "dark"
                }
              ],
              "color" : {
                "color-space" : "srgb",
                "components" : {
                  "alpha" : "1.000",
                  "blue" : "0xA2",
                  "green" : "0x42",
                  "red" : "0xC4"
                }
              },
              "idiom" : "universal"
            }
          ]
        }
        """.trimIndent()

        val pair = tepParseXcodeColorSet(manifest)
        assertNotNull(pair)
        assertEquals(0xB5 / 255f, pair!!.first.red, 0.01f)
        assertEquals(0x36 / 255f, pair.first.green, 0.01f)
        assertEquals(0x94 / 255f, pair.first.blue, 0.01f)
        assertEquals(0xC4 / 255f, pair.second.red, 0.01f)
        assertEquals(0x42 / 255f, pair.second.green, 0.01f)
        assertEquals(0xA2 / 255f, pair.second.blue, 0.01f)
    }

    @Test
    fun aViewKeepsTheAnimationItCameWithWhenAFrameFollows() {
        val store = TepStore()
        store.applyMutationBatchJson(
            """{"abiVersion": 1, "animationName": "linear(10.0)", "wantsFrames": true,
                "mutations": [{"op": "create", "handle": 7, "widget": {"kind": "group"}}]}""",
        )
        store.applyMutationBatchJson("""{"abiVersion": 1, "wantsFrames": true, "mutations": []}""")
        assertEquals("linear(10.0)", store.createdWith[7L])
        store.applyMutationBatchJson("""{"abiVersion": 1, "mutations": [{"op": "destroy", "handle": 7}]}""")
        assertEquals(null, store.createdWith[7L])
    }
}
