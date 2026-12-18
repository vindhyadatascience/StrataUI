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
}
