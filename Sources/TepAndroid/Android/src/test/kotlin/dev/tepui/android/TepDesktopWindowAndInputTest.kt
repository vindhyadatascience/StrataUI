package dev.tepui.android

import android.app.Activity
import android.content.Intent
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithText
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34])
class TepDesktopWindowAndInputTest {

    @get:Rule
    val composeRule = createComposeRule()

    @Test
    fun foldSnapshotResolvesBookTabletopAndFlat() {
        val book = resolveTepFoldSnapshot(
            isHalfOpened = true,
            isSeparating = true,
            isVertical = true,
            leftPx = 1038,
            topPx = 0,
            rightPx = 1050,
            bottomPx = 2152,
            insetLeftPx = 0,
            insetTopPx = 80,
            density = 2.0,
        )
        assertEquals(TepFoldSnapshot.POSTURE_BOOK, book.posture)
        assertEquals(519.0, book.hingeStartDp, 0.01)
        assertEquals(525.0, book.hingeEndDp, 0.01)

        val tabletop = resolveTepFoldSnapshot(
            isHalfOpened = true,
            isSeparating = true,
            isVertical = false,
            leftPx = 0,
            topPx = 920,
            rightPx = 2208,
            bottomPx = 920,
            insetLeftPx = 0,
            insetTopPx = 80,
            density = 2.0,
        )
        assertEquals(TepFoldSnapshot.POSTURE_TABLETOP, tabletop.posture)
        assertEquals(420.0, tabletop.hingeStartDp, 0.01)

        val flat = resolveTepFoldSnapshot(
            isHalfOpened = false,
            isSeparating = false,
            isVertical = true,
            leftPx = 1038,
            topPx = 0,
            rightPx = 1038,
            bottomPx = 2152,
            insetLeftPx = 0,
            insetTopPx = 0,
            density = 2.0,
        )
        assertEquals(TepFoldSnapshot.FLAT, flat)
    }

    @Test
    fun multiWindowLauncherSetsAdjacentTaskFlagsAndExtras() {
        val activity = Robolectric.buildActivity(Activity::class.java).setup().get()
        val intent = TepMultiWindowLauncher.buildAdjacentIntent(
            context = activity,
            targetActivity = Activity::class.java,
            sceneId = "workspace-2",
            payload = "state-token",
        )
        val expectedFlags = Intent.FLAG_ACTIVITY_LAUNCH_ADJACENT or
            Intent.FLAG_ACTIVITY_NEW_TASK or
            Intent.FLAG_ACTIVITY_MULTIPLE_TASK
        assertEquals(expectedFlags, intent.flags and expectedFlags)
        assertEquals("workspace-2", intent.getStringExtra(TepMultiWindowLauncher.EXTRA_SCENE_ID))
        assertEquals("state-token", intent.getStringExtra(TepMultiWindowLauncher.EXTRA_PAYLOAD))
    }

    @Test
    fun storeParsesNativeViewPropsOpenWindowAndSetFullscreen() {
        val store = TepStore()
        val commands = mutableListOf<TepHostCommand>()
        store.onHostCommand = { commands.add(it) }

        store.applyMutationBatchJson(
            """
            {
              "abiVersion": 1,
              "mutations": [
                {
                  "op": "create",
                  "handle": 1,
                  "widget": {
                    "kind": "nativeHost",
                    "nativeViewType": "CustomSurface",
                    "nativeViewProps": "{\"theme\":\"slate\"}"
                  }
                },
                { "op": "setRoot", "handle": 1 },
                { "op": "openWindow", "text": "detail", "payload": "doc-9" },
                { "op": "setFullscreen", "boolValue": true }
              ]
            }
            """.trimIndent(),
        )

        assertEquals("CustomSurface", store.nodes[1L]?.nativeViewType)
        assertEquals("{\"theme\":\"slate\"}", store.nodes[1L]?.nativeViewProps)
        assertEquals(2, commands.size)
        assertEquals(TepHostCommand.OpenWindow("detail", "doc-9"), commands[0])
        assertEquals(TepHostCommand.SetFullscreen(true), commands[1])
    }

    @Test
    @Config(qualifiers = "w1280dp-h800dp")
    fun splitViewAndTextFieldRenderOnDesktopViewport() {
        val store = TepStore()
        val recorded = mutableListOf<String>()
        val bridge = object : TepEventBridge {
            override fun onClick(handle: Long) {}
            override fun onBoolChanged(handle: Long, value: Boolean) {}
            override fun onTextChanged(handle: Long, value: String) { recorded.add(value) }
            override fun onDoubleChanged(handle: Long, value: Double) {}
            override fun onSelectionChanged(handle: Long, index: Int) {}
            override fun onFocusChanged(handle: Long, isFocused: Boolean) {}
        }

        store.applyMutationBatchJson(
            """
            {
              "abiVersion": 1,
              "mutations": [
                { "op": "create", "handle": 1, "widget": { "kind": "hSplitView" } },
                { "op": "create", "handle": 2, "widget": { "kind": "text", "text": "Leading Pane" } },
                { "op": "create", "handle": 3, "widget": { "kind": "textField", "text": "Initial", "isMultiline": true } },
                { "op": "setChildren", "handle": 1, "children": [2, 3] },
                { "op": "setRoot", "handle": 1 }
              ]
            }
            """.trimIndent(),
        )

        composeRule.setContent {
            TepComposeHost(store = store, bridge = bridge)
        }

        composeRule.onNodeWithText("Leading Pane").assertIsDisplayed()
        composeRule.onNodeWithText("Initial").assertIsDisplayed()
        assertNotEquals(null, store.rootHandle)
        assertTrue(recorded.isEmpty())
    }
}
