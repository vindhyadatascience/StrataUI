package dev.strataui.android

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

class StrataStoreTest {

    @Test
    fun appliesCreateSetChildrenSetRootUpdateAndDestroyBatches() {
        val store = StrataStore()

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
        val store = StrataStore()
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
        val store = StrataStore()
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
            "account_balance", "account_circle", "add", "alarm", "archive",
            "arrow_back", "arrow_downward", "arrow_forward", "arrow_upward", "assignment",
            "attach_file", "auto_awesome", "backspace", "bar_chart", "battery_full",
            "bolt", "bookmark", "bookmark_border", "brush", "build",
            "calendar_today", "call", "cancel", "chat_bubble_outline", "check",
            "check_box", "check_box_outline_blank", "check_circle", "checklist", "chevron_left",
            "chevron_right", "circle", "close", "cloud", "content_copy",
            "content_cut", "content_paste", "create_new_folder", "credit_card", "crop",
            "dark_mode", "delete", "description", "desktop_windows", "directions_car",
            "download", "drafts", "edit", "error_outline", "expand_less",
            "expand_more", "favorite", "favorite_border", "filter_list", "flag",
            "flight", "folder", "format_align_left", "format_bold", "format_italic",
            "format_list_bulleted", "format_size", "format_underlined", "forum", "fullscreen",
            "fullscreen_exit", "grid_view", "group", "headphones", "help_outline",
            "history", "home", "image", "inbox", "info",
            "inventory_2", "key", "keyboard", "lan", "language",
            "laptop", "layers", "library_books", "light_mode", "lightbulb",
            "link", "local_fire_department", "lock", "lock_open", "mail",
            "map", "menu", "menu_book", "mic", "mic_off",
            "more_horiz", "movie", "music_note", "near_me", "notifications",
            "notifications_off", "open_in_new", "palette", "pause", "person",
            "person_add", "photo_camera", "photo_library", "pie_chart", "place",
            "play_arrow", "podcasts", "power_settings_new", "print", "push_pin",
            "qr_code", "radio_button_unchecked", "redo", "refresh", "remove",
            "repeat", "rotate_right", "save", "schedule", "search",
            "sell", "send", "settings", "share", "shield",
            "shopping_bag", "shopping_cart", "show_chart", "shuffle", "skip_next",
            "skip_previous", "smartphone", "speaker", "sports_esports", "star",
            "star_border", "sticky_note_2", "stop", "storage", "swap_vert",
            "sync", "text_fields", "thumb_down", "thumb_up", "timer",
            "tune", "tv", "undo", "upload", "videocam",
            "view_in_ar", "visibility", "visibility_off", "volume_off", "volume_up",
            "warning", "wifi", "zoom_in", "zoom_out",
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
        val store = StrataStore()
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
        assertEquals(light.surfaceVariant, secondaryBg.resolve(light))
        assertEquals(dark.surfaceVariant, secondaryBg.resolve(dark))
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
}
