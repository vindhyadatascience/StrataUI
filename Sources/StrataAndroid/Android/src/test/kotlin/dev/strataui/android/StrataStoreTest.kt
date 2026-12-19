package dev.strataui.android

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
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
}
