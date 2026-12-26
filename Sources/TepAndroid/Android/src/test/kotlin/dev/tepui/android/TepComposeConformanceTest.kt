package dev.tepui.android

import androidx.compose.runtime.key
import androidx.compose.ui.geometry.Offset
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Text
import androidx.compose.ui.Modifier
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.unit.Density
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.runtime.setValue
import androidx.compose.runtime.getValue
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.input.key.Key
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.semantics.getOrNull
import androidx.compose.ui.unit.DpRect
import org.robolectric.annotation.GraphicsMode
import androidx.compose.ui.text.TextLayoutResult
import androidx.compose.ui.text.input.ImeAction
import org.junit.Assert.assertFalse
import androidx.compose.ui.test.assertIsNotFocused
import androidx.compose.ui.test.performMouseInput
import androidx.compose.ui.test.rightClick
import androidx.compose.ui.test.doubleClick
import androidx.compose.ui.test.longClick
import androidx.compose.ui.test.swipeUp
import androidx.compose.ui.test.swipeDown
import androidx.compose.ui.test.performImeAction
import androidx.compose.ui.test.assertIsNotSelected
import androidx.compose.ui.test.assertIsSelected
import androidx.compose.ui.test.isHeading
import androidx.compose.ui.test.assert
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.swipe
import androidx.compose.ui.test.click
import androidx.compose.ui.test.ExperimentalTestApi
import androidx.compose.ui.test.assertHeightIsAtLeast
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.assertWidthIsAtLeast
import androidx.compose.ui.test.getUnclippedBoundsInRoot
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onAllNodesWithContentDescription
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onFirst
import androidx.compose.ui.test.onLast
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.assertIsFocused
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performTextInput
import androidx.compose.ui.test.performKeyInput
import androidx.compose.ui.test.performSemanticsAction
import androidx.compose.ui.test.pressKey
import androidx.compose.ui.test.withKeyDown
import androidx.compose.ui.unit.dp
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import kotlin.math.abs

/**
 * Automated multi-viewport Robolectric + Jetpack Compose UI conformance harness exercising
 * [TepComposeHost] across:
 * - Phone (`w360dp-h800dp`)
 * - Tablet (`w860dp-h800dp`)
 * - Android Desktop / Chromebook (`w1280dp-h800dp` and `w1400dp-h900dp`)
 *
 * Verifies real measured layout bounds, `>= 48dp` minimum touch targets, adaptive navigation/split/
 * presentation chrome, live `sizeClass` sync, hardware keyboard shortcuts + text-input focus guard,
 * immediate modal `Esc` dismissal, `Table` keyboard navigation (`table.keyboard`), live Light/Dark
 * theme switching, and drag-and-drop wiring headlessly in CI.
 */
@OptIn(ExperimentalTestApi::class)
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34], qualifiers = "w1280dp-h800dp-mdpi")
class TepComposeConformanceTest {

    @get:Rule
    val composeRule = createComposeRule()

    private class RecordingBridge : TepEventBridge {
        val clicks = mutableListOf<Long>()
        val boolChanges = mutableListOf<Pair<Long, Boolean>>()
        val textChanges = mutableListOf<Pair<Long, String>>()
        val doubleChanges = mutableListOf<Pair<Long, Double>>()
        val selectionChanges = mutableListOf<Pair<Long, Int>>()
        val focusChanges = mutableListOf<Pair<Long, Boolean>>()
        val drops = mutableListOf<Pair<Long, List<String>>>()
        val hoverChanges = mutableListOf<Pair<Long, Boolean>>()
        val sizeChanges = mutableListOf<Triple<Long, Double, Double>>()
        val sizeClassUpdates = mutableListOf<Pair<Boolean, Boolean>>()
        val pinches = mutableListOf<Triple<String, Double, Double>>()

        override fun onMagnification(handle: Long, phase: String, scale: Double, rotation: Double, startX: Double, startY: Double) {
            pinches += Triple(phase, scale, rotation)
        }

        override fun onClick(handle: Long) {
            clicks += handle
        }

        override fun onBoolChanged(handle: Long, value: Boolean) {
            boolChanges += handle to value
            onBool?.invoke(handle, value)
        }

        /** What the app does at once. */
        var onBool: ((Long, Boolean) -> Unit)? = null

        override fun onTextChanged(handle: Long, value: String) {
            textChanges += handle to value
        }

        override fun onDoubleChanged(handle: Long, value: Double) {
            doubleChanges += handle to value
        }

        override fun onSelectionChanged(handle: Long, index: Int) {
            selectionChanges += handle to index
        }

        override fun onFocusChanged(handle: Long, isFocused: Boolean) {
            focusChanges += handle to isFocused
        }

        override fun onDrop(handle: Long, items: List<String>) {
            drops += handle to items
        }

        override fun onHoverChanged(handle: Long, isHovering: Boolean) {
            hoverChanges += handle to isHovering
        }

        val positions = mutableMapOf<Long, Pair<Double, Double>>()
        val longPresses = mutableListOf<Long>()
        val clickPlaces = mutableListOf<Triple<Long, Double, Double>>()
        val drags = mutableListOf<Pair<String, List<Double>>>()
        val accessibilityActions = mutableListOf<Pair<Int, Boolean>>()

        override fun onAccessibilityAction(handle: Long, index: Int, increments: Boolean) {
            accessibilityActions += index to increments
        }

        val hoverPlaces = mutableListOf<Pair<Double, Double>>()

        override fun onHoverAt(handle: Long, xDp: Double, yDp: Double) {
            hoverPlaces += xDp to yDp
        }

        override fun onLongPress(handle: Long) { longPresses += handle }
        override fun onClickAt(handle: Long, xDp: Double, yDp: Double) {
            clickPlaces += Triple(handle, xDp, yDp)
            onClick(handle)
        }

        override fun onDrag(handle: Long, phase: String, startX: Double, startY: Double, x: Double, y: Double) {
            drags += phase to listOf(startX, startY, x, y)
        }

        override fun onPositionChanged(handle: Long, xDp: Double, yDp: Double) {
            positions[handle] = xDp to yDp
        }

        override fun onSizeChanged(handle: Long, widthDp: Double, heightDp: Double) {
            sizeChanges += Triple(handle, widthDp, heightDp)
        }

        val chosenFiles = mutableListOf<Triple<Long, List<TepChosenFile>, String?>>()

        override fun onFilesChosen(id: Long, files: List<TepChosenFile>, error: String?) {
            chosenFiles += Triple(id, files, error)
        }

        override fun setSizeClasses(horizontalRegular: Boolean, verticalRegular: Boolean) {
            sizeClassUpdates += horizontalRegular to verticalRegular
        }
    }

    // MARK: - 1. Layout & Spacer Bounds (layout.*) across Phone, Tablet & Desktop

    private fun runLayoutConformanceAssertions(expectedHorizontalRegular: Boolean, minRowWidthDp: Float) {
        val store = TepStore()
        val bridge = RecordingBridge()
        store.applyMutationBatchJson(
            """
            {
              "abiVersion": 1,
              "mutations": [
                { "op": "create", "handle": 1, "widget": { "kind": "scrollView", "scrollAxes": "vertical" } },
                { "op": "create", "handle": 2, "widget": { "kind": "vStack", "horizontalAlignment": "leading", "spacing": 16.0, "padding": { "top": 16, "leading": 16, "bottom": 16, "trailing": 16 } } },

                { "op": "create", "handle": 10, "widget": { "kind": "hStack", "fillMaxWidth": true, "accessibilityIdentifier": "row.pushTrailing" } },
                { "op": "create", "handle": 11, "widget": { "kind": "text", "text": "Leading" } },
                { "op": "create", "handle": 12, "widget": { "kind": "spacer" } },
                { "op": "create", "handle": 13, "widget": { "kind": "text", "text": "Trailing" } },
                { "op": "setChildren", "handle": 10, "children": [11, 12, 13] },

                { "op": "create", "handle": 20, "widget": { "kind": "hStack", "fillMaxWidth": true, "accessibilityIdentifier": "row.centerBetween" } },
                { "op": "create", "handle": 21, "widget": { "kind": "spacer" } },
                { "op": "create", "handle": 22, "widget": { "kind": "text", "text": "Centered by spacers" } },
                { "op": "create", "handle": 23, "widget": { "kind": "spacer" } },
                { "op": "setChildren", "handle": 20, "children": [21, 22, 23] },

                { "op": "create", "handle": 30, "widget": { "kind": "hStack", "spacing": 8.0, "fillMaxWidth": true } },
                { "op": "create", "handle": 31, "widget": { "kind": "text", "text": "Name" } },
                { "op": "create", "handle": 32, "widget": { "kind": "textField", "placeholder": "Flexible field", "accessibilityIdentifier": "field.flex" } },
                { "op": "setChildren", "handle": 30, "children": [31, 32] },

                { "op": "create", "handle": 40, "widget": { "kind": "hStack", "spacing": 8.0, "fillMaxWidth": true } },
                { "op": "create", "handle": 41, "widget": { "kind": "button", "title": "Half A", "fillMaxWidth": true, "accessibilityIdentifier": "btn.halfA" } },
                { "op": "create", "handle": 42, "widget": { "kind": "button", "title": "Half B", "fillMaxWidth": true, "accessibilityIdentifier": "btn.halfB" } },
                { "op": "setChildren", "handle": 40, "children": [41, 42] },

                { "op": "create", "handle": 50, "widget": { "kind": "hStack", "spacing": 0.0, "width": 160.0, "accessibilityIdentifier": "row.minLength" } },
                { "op": "create", "handle": 51, "widget": { "kind": "text", "text": "Cramped label that is wide" } },
                { "op": "create", "handle": 52, "widget": { "kind": "spacer", "minLength": 40.0 } },
                { "op": "create", "handle": 53, "widget": { "kind": "text", "text": "B" } },
                { "op": "setChildren", "handle": 50, "children": [51, 52, 53] },

                { "op": "create", "handle": 60, "widget": { "kind": "vStack", "height": 160.0, "accessibilityIdentifier": "col.pushFooter" } },
                { "op": "create", "handle": 61, "widget": { "kind": "text", "text": "Top" } },
                { "op": "create", "handle": 62, "widget": { "kind": "spacer" } },
                { "op": "create", "handle": 63, "widget": { "kind": "text", "text": "Footer" } },
                { "op": "setChildren", "handle": 60, "children": [61, 62, 63] },

                { "op": "create", "handle": 70, "widget": { "kind": "text", "text": "Framed center", "width": 220.0, "height": 60.0, "padding": { "top": 8, "leading": 8, "bottom": 8, "trailing": 8 }, "paddingInsideFrame": true, "frameHorizontalAlignment": "center", "frameVerticalAlignment": "center", "accessibilityIdentifier": "frame.center" } },
                { "op": "create", "handle": 71, "widget": { "kind": "text", "text": "Framed leading", "width": 220.0, "height": 40.0, "frameHorizontalAlignment": "leading", "frameVerticalAlignment": "center", "accessibilityIdentifier": "frame.leading" } },

                { "op": "setChildren", "handle": 2, "children": [10, 20, 30, 40, 50, 60, 70, 71] },
                { "op": "setChildren", "handle": 1, "children": [2] },
                { "op": "setRoot", "handle": 1 }
              ]
            }
            """.trimIndent(),
        )

        composeRule.setContent {
            MaterialTheme(colorScheme = lightColorScheme()) {
                TepComposeHost(store = store, bridge = bridge)
            }
        }
        composeRule.waitForIdle()

        // Verify live window sizeClass sync
        assertTrue("Expected sizeClass sync on launch", bridge.sizeClassUpdates.isNotEmpty())
        assertEquals(expectedHorizontalRegular to true, bridge.sizeClassUpdates.last())

        // layout.spacer.push-trailing
        val rowPush = composeRule.onNodeWithTag("row.pushTrailing").getUnclippedBoundsInRoot()
        val leading = composeRule.onNodeWithText("Leading").getUnclippedBoundsInRoot()
        val trailing = composeRule.onNodeWithText("Trailing").getUnclippedBoundsInRoot()
        assertTrue("Row width ${rowPush.right - rowPush.left} < $minRowWidthDp", (rowPush.right - rowPush.left).value >= minRowWidthDp)
        assertTrue("Leading should start at row leading edge", abs(leading.left.value - rowPush.left.value) <= 4f)
        assertTrue("Trailing should end at row trailing edge", abs(trailing.right.value - rowPush.right.value) <= 4f)
        assertTrue("Spacer should separate Leading and Trailing", (trailing.left - leading.right).value >= 80f)

        // layout.spacer.center-between
        val rowCenter = composeRule.onNodeWithTag("row.centerBetween").getUnclippedBoundsInRoot()
        val centered = composeRule.onNodeWithText("Centered by spacers").getUnclippedBoundsInRoot()
        val rowCenterX = (rowCenter.left.value + rowCenter.right.value) / 2f
        val textCenterX = (centered.left.value + centered.right.value) / 2f
        assertTrue("Centered text off-center: row=$rowCenterX text=$textCenterX", abs(rowCenterX - textCenterX) <= 6f)

        // layout.flexible.textfield-fills-row
        val nameBounds = composeRule.onNodeWithText("Name").getUnclippedBoundsInRoot()
        val fieldBounds = composeRule.onNodeWithTag("field.flex").getUnclippedBoundsInRoot()
        assertTrue("TextField should start after label", fieldBounds.left.value >= nameBounds.right.value)
        assertTrue("TextField should fill remaining row width", (fieldBounds.right - fieldBounds.left).value >= minRowWidthDp - 120f)

        // layout.flexible.equal-max-width
        val halfA = composeRule.onNodeWithTag("btn.halfA").getUnclippedBoundsInRoot()
        val halfB = composeRule.onNodeWithTag("btn.halfB").getUnclippedBoundsInRoot()
        val widthA = (halfA.right - halfA.left).value
        val widthB = (halfB.right - halfB.left).value
        assertTrue("Half A ($widthA) and Half B ($widthB) should be equal width", abs(widthA - widthB) <= 4f)
        assertTrue("Combined buttons should fill row", widthA + widthB >= minRowWidthDp - 20f)

        // layout.spacer.min-length
        val minRow = composeRule.onNodeWithTag("row.minLength").getUnclippedBoundsInRoot()
        val cramped = composeRule.onNodeWithText("Cramped label that is wide").getUnclippedBoundsInRoot()
        val tailB = composeRule.onNodeWithText("B").getUnclippedBoundsInRoot()
        assertTrue("Row should stay within 160dp", (minRow.right - minRow.left).value <= 162f)
        assertTrue("Gap before B should be >= 40dp, was ${(tailB.left - cramped.right).value}", (tailB.left - cramped.right).value >= 38f)

        // layout.spacer.push-footer
        val topBounds = composeRule.onNodeWithText("Top").getUnclippedBoundsInRoot()
        val footerBounds = composeRule.onNodeWithText("Footer").getUnclippedBoundsInRoot()
        assertTrue("Footer bottom should sit ~160dp below Top top", abs((footerBounds.bottom - topBounds.top).value - 160f) <= 6f)

        // layout.frame.center & layout.frame.alignment
        val frameCenter = composeRule.onNodeWithTag("frame.center").getUnclippedBoundsInRoot()
        assertTrue("Frame center width should be ~220dp", abs((frameCenter.right - frameCenter.left).value - 220f) <= 4f)
        assertTrue("Frame center height should be ~60dp", abs((frameCenter.bottom - frameCenter.top).value - 60f) <= 4f)
        val frameLeading = composeRule.onNodeWithTag("frame.leading").getUnclippedBoundsInRoot()
        assertTrue("Frame leading width should be ~220dp", abs((frameLeading.right - frameLeading.left).value - 220f) <= 4f)
        assertTrue("Frame leading height should be ~40dp", abs((frameLeading.bottom - frameLeading.top).value - 40f) <= 4f)
    }

    @Test
    @Config(sdk = [34], qualifiers = "w360dp-h800dp-mdpi")
    fun layoutConformancePhone360dp() {
        runLayoutConformanceAssertions(expectedHorizontalRegular = false, minRowWidthDp = 300f)
    }

    @Test
    @Config(sdk = [34], qualifiers = "w860dp-h800dp-mdpi")
    fun layoutConformanceTablet860dp() {
        runLayoutConformanceAssertions(expectedHorizontalRegular = true, minRowWidthDp = 800f)
    }

    @Test
    @Config(sdk = [34], qualifiers = "w1280dp-h800dp-mdpi")
    fun layoutConformanceDesktop1280dp() {
        runLayoutConformanceAssertions(expectedHorizontalRegular = true, minRowWidthDp = 1200f)
    }

    // MARK: - 2. Grids & Virtualized Table (grid.*, table.*) across Tablet & Desktop + Compact Phone

    private fun runGridAndTableConformanceAssertions(isCompactPhone: Boolean) {
        val store = TepStore()
        val bridge = RecordingBridge()
        store.applyMutationBatchJson(
            """
            {
              "abiVersion": 1,
              "mutations": [
                { "op": "create", "handle": 1, "widget": { "kind": "vStack", "horizontalAlignment": "leading", "spacing": 12.0, "padding": { "top": 12, "leading": 12, "bottom": 12, "trailing": 12 } } },

                { "op": "create", "handle": 10, "widget": { "kind": "grid", "spacing": 6.0, "gridHorizontalSpacing": 12.0 } },
                { "op": "create", "handle": 11, "widget": { "kind": "gridRow" } },
                { "op": "create", "handle": 12, "widget": { "kind": "text", "text": "Key" } },
                { "op": "create", "handle": 13, "widget": { "kind": "text", "text": "Value" } },
                { "op": "setChildren", "handle": 11, "children": [12, 13] },
                { "op": "create", "handle": 14, "widget": { "kind": "divider" } },
                { "op": "create", "handle": 15, "widget": { "kind": "gridRow" } },
                { "op": "create", "handle": 16, "widget": { "kind": "text", "text": "A much longer key" } },
                { "op": "create", "handle": 17, "widget": { "kind": "text", "text": "1" } },
                { "op": "setChildren", "handle": 15, "children": [16, 17] },
                { "op": "setChildren", "handle": 10, "children": [11, 14, 15] },

                { "op": "create", "handle": 20, "widget": { "kind": "lazyVGrid", "width": 300.0, "spacing": 8.0, "gridHorizontalSpacing": 8.0, "gridColumnSpecs": ["flexible:10:inf", "flexible:10:inf", "flexible:10:inf"] } },
                { "op": "create", "handle": 21, "widget": { "kind": "text", "text": "Cell 1" } },
                { "op": "create", "handle": 22, "widget": { "kind": "text", "text": "Cell 2" } },
                { "op": "create", "handle": 23, "widget": { "kind": "text", "text": "Cell 3" } },
                { "op": "create", "handle": 24, "widget": { "kind": "text", "text": "Cell 4" } },
                { "op": "setChildren", "handle": 20, "children": [21, 22, 23, 24] },

                { "op": "create", "handle": 30, "widget": { "kind": "lazyVGrid", "width": 300.0, "spacing": 8.0, "gridHorizontalSpacing": 8.0, "gridColumnSpecs": ["adaptive:80:inf"] } },
                { "op": "create", "handle": 31, "widget": { "kind": "text", "text": "Tile 1" } },
                { "op": "create", "handle": 32, "widget": { "kind": "text", "text": "Tile 2" } },
                { "op": "create", "handle": 33, "widget": { "kind": "text", "text": "Tile 3" } },
                { "op": "create", "handle": 34, "widget": { "kind": "text", "text": "Tile 4" } },
                { "op": "setChildren", "handle": 30, "children": [31, 32, 33, 34] },

                { "op": "create", "handle": 40, "widget": {
                    "kind": "table",
                    "height": 260.0,
                    "columnTitles": ["Name", "Size", "Kind"],
                    "sortColumnIndex": 0,
                    "sortAscending": true,
                    "tableColumnWidths": [0.0, 90.0, 0.0],
                    "tableColumnIDs": ["name", "size", "kind"],
                    "tableColumnTitles": ["Name", "Size", "Kind"],
                    "tableColumnShown": [true, true, true],
                    "tableSelectionMode": "single",
                    "totalRowCount": 1000,
                    "visibleRowStart": 0,
                    "visibleRowEnd": 5,
                    "accessibilityIdentifier": "table.main"
                } },
                { "op": "create", "handle": 41, "widget": { "kind": "tableRow" } },
                { "op": "create", "handle": 411, "widget": { "kind": "text", "text": "Item 0" } },
                { "op": "create", "handle": 412, "widget": { "kind": "text", "text": "0 KB" } },
                { "op": "create", "handle": 413, "widget": { "kind": "text", "text": "Doc" } },
                { "op": "setChildren", "handle": 41, "children": [411, 412, 413] },

                { "op": "create", "handle": 42, "widget": { "kind": "tableRow" } },
                { "op": "create", "handle": 421, "widget": { "kind": "text", "text": "Item 1" } },
                { "op": "create", "handle": 422, "widget": { "kind": "text", "text": "37 KB" } },
                { "op": "create", "handle": 423, "widget": { "kind": "text", "text": "Image" } },
                { "op": "setChildren", "handle": 42, "children": [421, 422, 423] },

                { "op": "create", "handle": 43, "widget": { "kind": "tableRow" } },
                { "op": "create", "handle": 431, "widget": { "kind": "text", "text": "Item 2" } },
                { "op": "create", "handle": 432, "widget": { "kind": "text", "text": "74 KB" } },
                { "op": "create", "handle": 433, "widget": { "kind": "text", "text": "Archive" } },
                { "op": "setChildren", "handle": 43, "children": [431, 432, 433] },

                { "op": "setChildren", "handle": 40, "children": [41, 42, 43] },
                { "op": "setChildren", "handle": 1, "children": [10, 20, 30, 40] },
                { "op": "setRoot", "handle": 1 }
              ]
            }
            """.trimIndent(),
        )

        composeRule.setContent {
            MaterialTheme(colorScheme = lightColorScheme()) {
                TepComposeHost(store = store, bridge = bridge)
            }
        }
        composeRule.waitForIdle()

        // grid.columns-align
        val valueBounds = composeRule.onNodeWithText("Value").getUnclippedBoundsInRoot()
        val oneBounds = composeRule.onNodeWithText("1").getUnclippedBoundsInRoot()
        assertTrue("Grid column 2 should align across rows", abs(valueBounds.left.value - oneBounds.left.value) <= 4f)

        // grid.lazy.flexible-3: Cells 1-3 on first row, Cell 4 wraps
        val c1 = composeRule.onNodeWithText("Cell 1").getUnclippedBoundsInRoot()
        val c2 = composeRule.onNodeWithText("Cell 2").getUnclippedBoundsInRoot()
        val c3 = composeRule.onNodeWithText("Cell 3").getUnclippedBoundsInRoot()
        val c4 = composeRule.onNodeWithText("Cell 4").getUnclippedBoundsInRoot()
        assertTrue("Cell 1 & 2 should share row", abs(c1.top.value - c2.top.value) <= 4f)
        assertTrue("Cell 2 & 3 should share row", abs(c2.top.value - c3.top.value) <= 4f)
        assertTrue("Cell 4 should wrap below Cell 1", c4.top.value > c1.bottom.value)

        // grid.lazy.adaptive: Tiles 1-3 on first row, Tile 4 wraps
        val t1 = composeRule.onNodeWithText("Tile 1").getUnclippedBoundsInRoot()
        val t3 = composeRule.onNodeWithText("Tile 3").getUnclippedBoundsInRoot()
        val t4 = composeRule.onNodeWithText("Tile 4").getUnclippedBoundsInRoot()
        assertTrue("Tile 1 & 3 should share row", abs(t1.top.value - t3.top.value) <= 4f)
        assertTrue("Tile 4 should wrap below Tile 1", t4.top.value > t1.bottom.value)

        // Columns customization button >= 48dp touch target + toggles column:kind
        composeRule.onNodeWithContentDescription("Columns")
            .assertWidthIsAtLeast(48.dp)
            .assertHeightIsAtLeast(48.dp)
            .performClick()
        composeRule.waitForIdle()
        composeRule.onAllNodesWithText("Kind").onLast().performClick()
        composeRule.waitForIdle()
        assertTrue("Expected column:kind toggle", bridge.textChanges.contains(40L to "column:kind"))

        // Header sort click emits doubleChanged(0.0)
        composeRule.onNodeWithText("Name ▲").performClick()
        composeRule.waitForIdle()
        assertTrue("Expected header sort doubleChanged(0.0)", bridge.doubleChanges.contains(40L to 0.0))

        if (isCompactPhone) {
            // Compact phone collapses 3+ column table rows with labeled secondary cells
            composeRule.onAllNodesWithText("Size:").onFirst().assertIsDisplayed()
            composeRule.onAllNodesWithText("Kind:").onFirst().assertIsDisplayed()
        } else {
            // Tablet/Desktop renders full multi-column header with fixed 90dp Size column
            val sizeHeader = composeRule.onNodeWithText("Size").getUnclippedBoundsInRoot()
            assertTrue("Fixed Size column should be ~90dp, was ${(sizeHeader.right - sizeHeader.left).value}", abs((sizeHeader.right - sizeHeader.left).value - 90f) <= 6f)

            // table.keyboard: click row 0, Down twice -> select:2, End -> window:989 + select:999, Space -> selectionChanged(999)
            composeRule.onNodeWithText("Item 0").performClick()
            composeRule.waitForIdle()
            assertTrue("Click row 0 should emit select:0", bridge.textChanges.contains(40L to "select:0"))

            composeRule.onNodeWithTag("table.main").performKeyInput {
                pressKey(Key.DirectionDown)
                pressKey(Key.DirectionDown)
                pressKey(Key.MoveEnd)
                pressKey(Key.Spacebar)
            }
            composeRule.waitForIdle()
            assertTrue("Down 1 -> select:1", bridge.textChanges.contains(40L to "select:1"))
            assertTrue("Down 2 -> select:2", bridge.textChanges.contains(40L to "select:2"))
            assertTrue("End -> window:989", bridge.textChanges.contains(40L to "window:989"))
            assertTrue("End -> select:999", bridge.textChanges.contains(40L to "select:999"))
            assertTrue("Space -> toggle row 999", bridge.selectionChanges.contains(40L to 999))
        }
    }

    @Test
    @Config(sdk = [34], qualifiers = "w360dp-h800dp-mdpi")
    fun gridAndTableConformancePhone360dp() {
        runGridAndTableConformanceAssertions(isCompactPhone = true)
    }

    @Test
    @Config(sdk = [34], qualifiers = "w860dp-h800dp-mdpi")
    fun gridAndTableConformanceTablet860dp() {
        runGridAndTableConformanceAssertions(isCompactPhone = false)
    }

    @Test
    @Config(sdk = [34], qualifiers = "w1280dp-h800dp-mdpi")
    fun gridAndTableConformanceDesktop1280dp() {
        runGridAndTableConformanceAssertions(isCompactPhone = false)
    }

    // MARK: - 3. Presentations (present.*) + Immediate Esc Dismiss across Phone, Tablet & Desktop

    private fun runPresentationConformanceAssertions(isWideViewport: Boolean) {
        val store = TepStore()
        val bridge = RecordingBridge()
        store.applyMutationBatchJson(
            """
            {
              "abiVersion": 1,
              "mutations": [
                { "op": "create", "handle": 1, "widget": { "kind": "vStack", "spacing": 8.0 } },
                { "op": "create", "handle": 10, "widget": { "kind": "alert", "isPresented": false, "alertTitle": "Delete item?", "alertMessage": "This cannot be undone." } },
                { "op": "create", "handle": 11, "widget": { "kind": "button", "title": "Show Alert" } },
                { "op": "create", "handle": 12, "widget": { "kind": "button", "title": "Delete", "buttonRole": "destructive" } },
                { "op": "create", "handle": 13, "widget": { "kind": "button", "title": "Cancel", "buttonRole": "cancel" } },
                { "op": "setChildren", "handle": 10, "children": [11, 12, 13] },

                { "op": "create", "handle": 20, "widget": { "kind": "confirmationDialog", "isPresented": false, "alertTitle": "Choose a color" } },
                { "op": "create", "handle": 21, "widget": { "kind": "button", "title": "Pick Color" } },
                { "op": "create", "handle": 22, "widget": { "kind": "button", "title": "Green" } },
                { "op": "create", "handle": 23, "widget": { "kind": "button", "title": "Cancel", "buttonRole": "cancel" } },
                { "op": "setChildren", "handle": 20, "children": [21, 22, 23] },

                { "op": "create", "handle": 30, "widget": { "kind": "sheet", "isPresented": false } },
                { "op": "create", "handle": 31, "widget": { "kind": "button", "title": "Show Sheet" } },
                { "op": "create", "handle": 32, "widget": { "kind": "vStack", "accessibilityIdentifier": "sheet.body" } },
                { "op": "create", "handle": 33, "widget": { "kind": "text", "text": "Sheet body" } },
                { "op": "setChildren", "handle": 32, "children": [33] },
                { "op": "setChildren", "handle": 30, "children": [31, 32] },

                { "op": "create", "handle": 40, "widget": { "kind": "popover", "isPresented": false } },
                { "op": "create", "handle": 41, "widget": { "kind": "button", "title": "Show Popover" } },
                { "op": "create", "handle": 42, "widget": { "kind": "text", "text": "Popover body", "accessibilityIdentifier": "popover.body" } },
                { "op": "setChildren", "handle": 40, "children": [41, 42] },

                { "op": "setChildren", "handle": 1, "children": [10, 20, 30, 40] },
                { "op": "setRoot", "handle": 1 }
              ]
            }
            """.trimIndent(),
        )

        composeRule.setContent {
            MaterialTheme(colorScheme = lightColorScheme()) {
                TepComposeHost(store = store, bridge = bridge)
            }
        }
        composeRule.waitForIdle()

        // present.inline-free: none of the modal bodies appear initially
        composeRule.onNodeWithText("Delete item?").assertDoesNotExist()
        composeRule.onNodeWithText("Choose a color").assertDoesNotExist()
        composeRule.onNodeWithText("Sheet body").assertDoesNotExist()
        composeRule.onNodeWithText("Popover body").assertDoesNotExist()

        // present.alert.actions + present.alert.escape
        store.applyMutationBatchJson("""{"abiVersion":1,"mutations":[{"op":"update","handle":10,"widget":{"kind":"alert","isPresented":true,"alertTitle":"Delete item?","alertMessage":"This cannot be undone."}}]}""")
        composeRule.waitForIdle()
        composeRule.onNodeWithText("Delete item?").assertIsDisplayed()
        composeRule.onNodeWithText("Delete").performClick()
        assertTrue("Delete action should fire", bridge.clicks.contains(12L))
        composeRule.onNodeWithText("Delete item?").performKeyInput { pressKey(Key.Escape) }
        composeRule.waitForIdle()
        assertTrue("Escape should dismiss alert", bridge.clicks.contains(10L))
        store.applyMutationBatchJson("""{"abiVersion":1,"mutations":[{"op":"update","handle":10,"widget":{"kind":"alert","isPresented":false,"alertTitle":"Delete item?","alertMessage":"This cannot be undone."}}]}""")
        composeRule.waitForIdle()

        // present.confirmation.many-choices
        store.applyMutationBatchJson("""{"abiVersion":1,"mutations":[{"op":"update","handle":20,"widget":{"kind":"confirmationDialog","isPresented":true,"alertTitle":"Choose a color"}}]}""")
        composeRule.waitForIdle()
        composeRule.onNodeWithText("Choose a color").assertIsDisplayed()
        composeRule.onNodeWithText("Green").assertIsDisplayed()
        if (isWideViewport) {
            composeRule.onNodeWithText("Green").performClick()
        } else {
            composeRule.onNodeWithText("Green").performSemanticsAction(SemanticsActions.OnClick)
        }
        composeRule.waitForIdle()
        assertTrue("Green choice should fire", bridge.clicks.contains(22L))
        store.applyMutationBatchJson("""{"abiVersion":1,"mutations":[{"op":"update","handle":20,"widget":{"kind":"confirmationDialog","isPresented":false,"alertTitle":"Choose a color"}}]}""")
        composeRule.waitForIdle()

        // present.sheet.dismiss + bounded width on wide viewports
        store.applyMutationBatchJson("""{"abiVersion":1,"mutations":[{"op":"update","handle":30,"widget":{"kind":"sheet","isPresented":true}}]}""")
        composeRule.waitForIdle()
        composeRule.onNodeWithText("Sheet body").assertIsDisplayed()
        if (isWideViewport) {
            val sheetBounds = composeRule.onNodeWithTag("sheet.body").getUnclippedBoundsInRoot()
            assertTrue("Wide sheet should be bounded <= 560dp, was ${(sheetBounds.right - sheetBounds.left).value}", (sheetBounds.right - sheetBounds.left).value <= 560f)
        }
        composeRule.onNodeWithTag("sheet.body").performKeyInput { pressKey(Key.Escape) }
        composeRule.waitForIdle()
        assertTrue("Escape should dismiss sheet", bridge.clicks.contains(30L))
        store.applyMutationBatchJson("""{"abiVersion":1,"mutations":[{"op":"update","handle":30,"widget":{"kind":"sheet","isPresented":false}}]}""")
        composeRule.waitForIdle()

        // present.popover.anchor
        store.applyMutationBatchJson("""{"abiVersion":1,"mutations":[{"op":"update","handle":40,"widget":{"kind":"popover","isPresented":true}}]}""")
        composeRule.waitForIdle()
        composeRule.onNodeWithText("Popover body").assertIsDisplayed()
        if (isWideViewport) {
            val popBounds = composeRule.onNodeWithTag("popover.body").getUnclippedBoundsInRoot()
            assertTrue("Wide popover should be bounded <= 420dp, was ${(popBounds.right - popBounds.left).value}", (popBounds.right - popBounds.left).value <= 420f)
        }
        composeRule.onNodeWithTag("popover.body").performKeyInput { pressKey(Key.Escape) }
        composeRule.waitForIdle()
        assertTrue("Escape should dismiss popover", bridge.clicks.contains(40L))
    }

    @Test
    @Config(sdk = [34], qualifiers = "w360dp-h800dp-mdpi")
    fun presentationConformancePhone360dp() {
        runPresentationConformanceAssertions(isWideViewport = false)
    }

    @Test
    @Config(sdk = [34], qualifiers = "w860dp-h800dp-mdpi")
    fun presentationConformanceTablet860dp() {
        runPresentationConformanceAssertions(isWideViewport = true)
    }

    @Test
    @Config(sdk = [34], qualifiers = "w1280dp-h800dp-mdpi")
    fun presentationConformanceDesktop1280dp() {
        runPresentationConformanceAssertions(isWideViewport = true)
    }

    // MARK: - 4. Adaptive Navigation, 3-Column SplitView & Wide PermanentNavigationDrawer

    @Test
    @Config(sdk = [34], qualifiers = "w1400dp-h900dp-mdpi")
    fun tabViewPromotesToPermanentNavigationDrawerAt1400dp() {
        val store = TepStore()
        val bridge = RecordingBridge()
        store.applyMutationBatchJson(
            """
            {
              "abiVersion": 1,
              "mutations": [
                { "op": "create", "handle": 1, "widget": { "kind": "tabView", "tabViewStyle": "automatic", "options": ["Overview", "Controls", "Graphics"], "tabIcons": ["home", "tune", "brush"], "selectedIndex": 0 } },
                { "op": "create", "handle": 2, "widget": { "kind": "text", "text": "Overview Pane", "accessibilityIdentifier": "tab.content" } },
                { "op": "setChildren", "handle": 1, "children": [2] },
                { "op": "setRoot", "handle": 1 }
              ]
            }
            """.trimIndent(),
        )

        composeRule.setContent {
            MaterialTheme(colorScheme = lightColorScheme()) {
                TepComposeHost(store = store, bridge = bridge)
            }
        }
        composeRule.waitForIdle()

        val navItem = composeRule.onNodeWithText("Controls").getUnclippedBoundsInRoot()
        val pane = composeRule.onNodeWithTag("tab.content").getUnclippedBoundsInRoot()
        assertTrue("PermanentNavigationDrawer should sit to the left of content (${navItem.left} < ${pane.left})", navItem.left.value < pane.left.value)
        assertTrue("PermanentDrawerSheet should be ~240dp wide (${pane.left.value})", pane.left.value >= 220f)
        composeRule.onNodeWithText("Controls").performClick()
        assertTrue("Clicking Controls tab selects index 1", bridge.selectionChanges.contains(1L to 1))
    }

    @Test
    @Config(sdk = [34], qualifiers = "w1280dp-h800dp-mdpi")
    fun threeColumnNavigationSplitViewSideBySideAtDesktop1280dp() {
        val store = TepStore()
        val bridge = RecordingBridge()
        store.applyMutationBatchJson(
            """
            {
              "abiVersion": 1,
              "mutations": [
                { "op": "create", "handle": 1, "widget": { "kind": "navigationSplitView" } },
                { "op": "create", "handle": 2, "widget": { "kind": "text", "text": "Sidebar Pane", "navigationTitle": "Folders" } },
                { "op": "create", "handle": 3, "widget": { "kind": "text", "text": "Middle Pane", "navigationTitle": "Messages" } },
                { "op": "create", "handle": 4, "widget": { "kind": "text", "text": "Detail Pane" } },
                { "op": "setChildren", "handle": 1, "children": [2, 3, 4] },
                { "op": "setRoot", "handle": 1 }
              ]
            }
            """.trimIndent(),
        )

        composeRule.setContent {
            MaterialTheme(colorScheme = lightColorScheme()) {
                TepComposeHost(store = store, bridge = bridge)
            }
        }
        composeRule.waitForIdle()

        val sidebar = composeRule.onNodeWithText("Sidebar Pane").getUnclippedBoundsInRoot()
        val middle = composeRule.onNodeWithText("Middle Pane").getUnclippedBoundsInRoot()
        val detail = composeRule.onNodeWithText("Detail Pane").getUnclippedBoundsInRoot()
        assertTrue("3-column split should place Sidebar < Middle < Detail horizontally", sidebar.right.value <= middle.left.value && middle.right.value <= detail.left.value)
    }

    @Test
    @Config(sdk = [34], qualifiers = "w1280dp-h800dp-mdpi")
    fun navigationSplitViewDetailOnlyAndCustomSidebarWidth() {
        val store = TepStore()
        val bridge = RecordingBridge()
        store.applyMutationBatchJson(
            """
            {
              "abiVersion": 1,
              "mutations": [
                { "op": "create", "handle": 1, "widget": { "kind": "navigationSplitView", "columnVisibility": "all", "sidebarWidth": 320.0 } },
                { "op": "create", "handle": 2, "widget": { "kind": "text", "text": "Wide Sidebar" } },
                { "op": "create", "handle": 3, "widget": { "kind": "text", "text": "Main Detail" } },
                { "op": "setChildren", "handle": 1, "children": [2, 3] },
                { "op": "setRoot", "handle": 1 }
              ]
            }
            """.trimIndent(),
        )

        composeRule.setContent {
            MaterialTheme(colorScheme = lightColorScheme()) {
                TepComposeHost(store = store, bridge = bridge)
            }
        }
        composeRule.waitForIdle()

        val detailWithSidebar = composeRule.onNodeWithText("Main Detail").getUnclippedBoundsInRoot()
        assertTrue("Custom 320dp sidebar should shift detail pane >= 310dp (${detailWithSidebar.left.value})", detailWithSidebar.left.value >= 310f)

        // Collapse to detailOnly (as triggered by SidebarCommands or SplitViewController shim)
        store.applyMutationBatchJson(
            """
            {
              "abiVersion": 1,
              "mutations": [
                { "op": "update", "handle": 1, "widget": { "kind": "navigationSplitView", "columnVisibility": "detailOnly", "sidebarWidth": 320.0 } },
                { "op": "setChildren", "handle": 1, "children": [3] }
              ]
            }
            """.trimIndent(),
        )
        composeRule.waitForIdle()
        composeRule.onNodeWithText("Wide Sidebar").assertDoesNotExist()
        composeRule.onNodeWithText("Main Detail").assertIsDisplayed()
    }

    // MARK: - 5. Hardware Shortcuts, FocusState Guard, 48dp Targets, Theme & DnD

    @Test
    @Config(sdk = [34], qualifiers = "w1280dp-h800dp-mdpi")
    fun hardwareShortcutsFocusGuardTouchTargetsThemeAndDnD() {
        val store = TepStore()
        val bridge = RecordingBridge()
        val darkMode = mutableStateOf(false)
        store.applyMutationBatchJson(
            """
            {
              "abiVersion": 1,
              "mutations": [
                { "op": "create", "handle": 1, "widget": { "kind": "vStack", "spacing": 8.0, "padding": { "top": 12, "leading": 12, "bottom": 12, "trailing": 12 } } },
                { "op": "create", "handle": 2, "widget": { "kind": "button", "title": "Save", "helpText": "Save document", "acceleratorKey": "s", "acceleratorModifiers": ["Ctrl"], "accessibilityIdentifier": "btn.save" } },
                { "op": "create", "handle": 3, "widget": { "kind": "button", "title": "Refresh", "acceleratorKey": "r", "acceleratorModifiers": [] } },
                { "op": "create", "handle": 4, "widget": { "kind": "textField", "textFieldStyle": "plain", "placeholder": "Plain input", "accessibilityIdentifier": "field.plain" } },
                { "op": "create", "handle": 5, "widget": { "kind": "disclosureGroup", "title": "Advanced", "isExpanded": false, "accessibilityIdentifier": "disc.header" } },
                { "op": "create", "handle": 6, "widget": { "kind": "picker", "pickerStyle": "inline", "title": "Mode", "options": ["Fast", "Thorough"], "selectedIndex": 0 } },
                { "op": "create", "handle": 7, "widget": { "kind": "colorPicker", "title": "Accent", "accessibilityIdentifier": "color.picker" } },
                { "op": "create", "handle": 8, "widget": { "kind": "text", "text": "Drag Source", "dragPayload": "tepui payload", "foreground": { "r": 0.0, "g": 0.0, "b": 0.0, "a": 1.0, "semantic": "primary" } } },
                { "op": "create", "handle": 9, "widget": { "kind": "text", "text": "Drop Zone", "acceptsDrop": true } },
                { "op": "setChildren", "handle": 1, "children": [2, 3, 4, 5, 6, 7, 8, 9] },
                { "op": "setRoot", "handle": 1 }
              ]
            }
            """.trimIndent(),
        )

        composeRule.setContent {
            val scheme = if (darkMode.value) darkColorScheme() else lightColorScheme()
            MaterialTheme(colorScheme = scheme) {
                TepComposeHost(store = store, bridge = bridge)
            }
        }
        composeRule.waitForIdle()

        // 48dp minimum touch target checks
        composeRule.onNodeWithTag("field.plain").assertHeightIsAtLeast(48.dp)
        composeRule.onNodeWithTag("disc.header").assertHeightIsAtLeast(48.dp)
        composeRule.onNodeWithTag("color.picker").assertHeightIsAtLeast(48.dp)
        val fastRowBounds = composeRule.onNodeWithText("Fast").getUnclippedBoundsInRoot()
        assertTrue("Inline Picker row should be displayed", fastRowBounds.bottom > fastRowBounds.top)

        // Focus plain TextField -> FocusState sync + unmodified 'r' blocked + Ctrl+S still fires
        composeRule.onNodeWithTag("field.plain").performClick()
        composeRule.waitForIdle()
        assertTrue("Clicking TextField should emit focusChanged(4, true)", bridge.focusChanges.contains(4L to true))

        composeRule.onNodeWithTag("field.plain").performKeyInput {
            pressKey(Key.R)
        }
        composeRule.waitForIdle()
        assertTrue("Unmodified 'r' must not trigger shortcut while typing in TextField", !bridge.clicks.contains(3L))

        composeRule.onNodeWithTag("field.plain").performKeyInput {
            withKeyDown(Key.CtrlLeft) {
                pressKey(Key.S)
            }
        }
        composeRule.waitForIdle()
        assertTrue("Ctrl+S must trigger Save shortcut even while TextField is focused", bridge.clicks.contains(2L))

        // Live light -> dark theme switching preserves tree without crash
        darkMode.value = true
        composeRule.waitForIdle()
        composeRule.onNodeWithText("Drag Source").assertIsDisplayed()
        composeRule.onNodeWithText("Drop Zone").assertIsDisplayed()
    }

    // MARK: - 6. L4 Conformance Scenarios: controls, drawing, gestures (strata-910)

    @Test
    @Config(sdk = [34], qualifiers = "w1280dp-h800dp-mdpi")
    fun controlsConformanceLiveRenderingAndDisclosure() {
        val store = TepStore()
        val bridge = RecordingBridge()
        store.applyMutationBatchJson(
            """
            {
              "abiVersion": 1,
              "mutations": [
                { "op": "create", "handle": 1, "widget": { "kind": "vStack", "spacing": 8.0 } },
                { "op": "create", "handle": 2, "widget": { "kind": "slider", "doubleValue": 40.0, "rangeLower": 0.0, "rangeUpper": 100.0 } },
                { "op": "create", "handle": 3, "widget": { "kind": "stepper", "title": "Step: 2", "doubleValue": 2.0, "rangeLower": 0.0, "rangeUpper": 10.0, "stepValue": 1.0 } },
                { "op": "create", "handle": 4, "widget": { "kind": "progress", "doubleValue": 0.65, "hasDoubleValue": true, "progressViewStyle": "linear" } },
                { "op": "create", "handle": 5, "widget": { "kind": "progress", "progressViewStyle": "circular" } },
                { "op": "create", "handle": 6, "widget": { "kind": "gauge", "title": "Load", "doubleValue": 0.72, "rangeLower": 0.0, "rangeUpper": 1.0 } },
                { "op": "create", "handle": 7, "widget": { "kind": "datePicker", "title": "Launch Date", "doubleValue": 1735689600.0 } },
                { "op": "create", "handle": 8, "widget": { "kind": "textEditor", "text": "Editable notes", "height": 60.0 } },
                { "op": "create", "handle": 9, "widget": { "kind": "link", "title": "TepUI Docs", "urlString": "https://example.com/tepui" } },
                { "op": "create", "handle": 10, "widget": { "kind": "groupBox", "title": "Summary" } },
                { "op": "create", "handle": 11, "widget": { "kind": "text", "text": "Grouped metrics" } },
                { "op": "create", "handle": 12, "widget": { "kind": "button", "title": "Disabled Action", "isDisabled": true, "helpText": "Unavailable right now" } },
                { "op": "create", "handle": 13, "widget": { "kind": "disclosureGroup", "title": "Advanced", "isExpanded": false } },
                { "op": "setChildren", "handle": 10, "children": [11] },
                { "op": "setChildren", "handle": 1, "children": [2, 3, 4, 5, 6, 7, 8, 9, 10, 12, 13] },
                { "op": "setRoot", "handle": 1 }
              ]
            }
            """.trimIndent(),
        )

        composeRule.setContent {
            MaterialTheme(colorScheme = lightColorScheme()) {
                TepComposeHost(store = store, bridge = bridge)
            }
        }
        composeRule.waitForIdle()

        composeRule.onNodeWithText("Grouped metrics").assertIsDisplayed()
        composeRule.onNodeWithText("TepUI Docs").assertIsDisplayed()
        composeRule.onNodeWithText("Disabled Action").assertIsNotEnabled()
        composeRule.onNodeWithText("Secret detail").assertDoesNotExist()

        // Expand DisclosureGroup and reveal child
        store.applyMutationBatchJson(
            """
            {
              "abiVersion": 1,
              "mutations": [
                { "op": "create", "handle": 14, "widget": { "kind": "text", "text": "Secret detail" } },
                { "op": "update", "handle": 13, "widget": { "kind": "disclosureGroup", "title": "Advanced", "isExpanded": true } },
                { "op": "setChildren", "handle": 13, "children": [14] }
              ]
            }
            """.trimIndent(),
        )
        composeRule.waitForIdle()
        composeRule.onNodeWithText("Secret detail").assertIsDisplayed()
    }

    @Test
    @Config(sdk = [34], qualifiers = "w1280dp-h800dp-mdpi")
    fun drawingAndEffectsConformanceLiveRendering() {
        val store = TepStore()
        val bridge = RecordingBridge()
        store.applyMutationBatchJson(
            """
            {
              "abiVersion": 1,
              "mutations": [
                { "op": "create", "handle": 1, "widget": { "kind": "vStack", "spacing": 10.0 } },
                { "op": "create", "handle": 2, "widget": { "kind": "canvas", "width": 180.0, "height": 60.0, "canvasCommands": [
                    { "op": "fillRect", "x": 4.0, "y": 4.0, "width": 172.0, "height": 52.0, "color": { "r": 0.1, "g": 0.4, "b": 0.9, "a": 1.0 } }
                  ] } },
                { "op": "create", "handle": 3, "widget": { "kind": "radialGradient", "width": 72.0, "height": 48.0, "gradientStops": [
                    { "location": 0.0, "color": { "r": 0.1, "g": 0.4, "b": 0.9, "a": 1.0 } },
                    { "location": 1.0, "color": { "r": 0.6, "g": 0.2, "b": 0.8, "a": 1.0 } }
                  ] } },
                { "op": "create", "handle": 4, "widget": { "kind": "text", "text": "Glass Card", "glassEffect": true } },
                { "op": "create", "handle": 5, "widget": { "kind": "text", "text": "Soft Blur", "blurRadius": 2.0 } },
                { "op": "create", "handle": 6, "widget": { "kind": "text", "text": "Transformed", "scaleX": 1.05, "scaleY": 1.05, "rotationDegrees": 2.0, "offsetX": 4.0 } },
                { "op": "create", "handle": 7, "widget": { "kind": "text", "text": "Priority High", "layoutPriority": 2.0, "fixedSizeHorizontal": true, "matchedGeometryID": "ns:hero" } },
                { "op": "setChildren", "handle": 1, "children": [2, 3, 4, 5, 6, 7] },
                { "op": "setRoot", "handle": 1 }
              ]
            }
            """.trimIndent(),
        )

        composeRule.setContent {
            MaterialTheme(colorScheme = lightColorScheme()) {
                TepComposeHost(store = store, bridge = bridge)
            }
        }
        composeRule.waitForIdle()

        composeRule.onNodeWithText("Glass Card").assertIsDisplayed()
        composeRule.onNodeWithText("Soft Blur").assertIsDisplayed()
        composeRule.onNodeWithText("Transformed").assertIsDisplayed()
        composeRule.onNodeWithText("Priority High").assertIsDisplayed()
    }

    @Test
    @Config(sdk = [34], qualifiers = "w1280dp-h800dp-mdpi")
    fun gesturesAndLifecycleConformanceLiveInteraction() {
        val store = TepStore()
        val bridge = RecordingBridge()
        store.applyMutationBatchJson(
            """
            {
              "abiVersion": 1,
              "mutations": [
                { "op": "create", "handle": 1, "widget": { "kind": "vStack", "spacing": 8.0 } },
                { "op": "create", "handle": 2, "widget": { "kind": "group", "gestureKind": "tap" } },
                { "op": "create", "handle": 3, "widget": { "kind": "text", "text": "Tap Target" } },
                { "op": "create", "handle": 4, "widget": { "kind": "group", "gestureKind": "drag" } },
                { "op": "create", "handle": 5, "widget": { "kind": "text", "text": "Drag Target" } },
                { "op": "create", "handle": 6, "widget": { "kind": "group", "gestureKind": "magnification" } },
                { "op": "create", "handle": 7, "widget": { "kind": "text", "text": "Zoom Target" } },
                { "op": "create", "handle": 8, "widget": { "kind": "text", "text": "Hero Badge", "matchedGeometryID": "ns:hero" } },
                { "op": "setChildren", "handle": 2, "children": [3] },
                { "op": "setChildren", "handle": 4, "children": [5] },
                { "op": "setChildren", "handle": 6, "children": [7] },
                { "op": "setChildren", "handle": 1, "children": [2, 4, 6, 8] },
                { "op": "setRoot", "handle": 1 }
              ]
            }
            """.trimIndent(),
        )

        composeRule.setContent {
            MaterialTheme(colorScheme = lightColorScheme()) {
                TepComposeHost(store = store, bridge = bridge)
            }
        }
        composeRule.waitForIdle()

        composeRule.onNodeWithText("Tap Target").performClick()
        composeRule.waitForIdle()
        assertTrue("Tap gesture host should emit onClick(2)", bridge.clicks.contains(2L))
        composeRule.onNodeWithText("Drag Target").assertIsDisplayed()
        composeRule.onNodeWithText("Zoom Target").assertIsDisplayed()
        composeRule.onNodeWithText("Hero Badge").assertIsDisplayed()
    }

    @Test
    @Config(sdk = [34], qualifiers = "w1280dp-h800dp-mdpi")
    fun stateFlowAndInputConformanceLiveInteraction() {
        val store = TepStore()
        val bridge = RecordingBridge()
        store.applyMutationBatchJson(
            """
            {
              "abiVersion": 1,
              "mutations": [
                { "op": "create", "handle": 1, "widget": { "kind": "vStack", "spacing": 8.0 } },
                { "op": "create", "handle": 2, "widget": { "kind": "text", "text": "Observed: 0 | EnvObj: 0" } },
                { "op": "create", "handle": 3, "widget": { "kind": "text", "text": "Focused: ActiveDoc | Flag: on" } },
                { "op": "create", "handle": 4, "widget": { "kind": "toggle", "title": "Check Style", "isOn": true, "toggleStyle": "checkbox" } },
                { "op": "create", "handle": 5, "widget": { "kind": "toggle", "title": "Chip Style", "isOn": false, "toggleStyle": "button" } },
                { "op": "create", "handle": 6, "widget": { "kind": "button", "title": "Bump StateObject" } },
                { "op": "setChildren", "handle": 1, "children": [2, 3, 4, 5, 6] },
                { "op": "setRoot", "handle": 1 }
              ]
            }
            """.trimIndent(),
        )

        composeRule.setContent {
            MaterialTheme(colorScheme = lightColorScheme()) {
                TepComposeHost(store = store, bridge = bridge)
            }
        }
        composeRule.waitForIdle()

        composeRule.onNodeWithText("Observed: 0 | EnvObj: 0").assertIsDisplayed()
        composeRule.onNodeWithText("Focused: ActiveDoc | Flag: on").assertIsDisplayed()
        composeRule.onNodeWithText("Check Style").assertIsDisplayed()
        composeRule.onNodeWithText("Chip Style").performClick()
        composeRule.waitForIdle()
        assertTrue("Button toggle style should emit boolChanged(5, true)", bridge.boolChanges.contains(5L to true))
    }

    @Test
    @Config(sdk = [34], qualifiers = "w1280dp-h800dp-mdpi")
    fun containersAndSplitConformanceLiveInteraction() {
        val store = TepStore()
        val bridge = RecordingBridge()
        store.applyMutationBatchJson(
            """
            {
              "abiVersion": 1,
              "mutations": [
                { "op": "create", "handle": 1, "widget": { "kind": "hSplitView", "height": 120.0 } },
                { "op": "create", "handle": 2, "widget": { "kind": "text", "text": "Left Split" } },
                { "op": "create", "handle": 3, "widget": { "kind": "vSplitView" } },
                { "op": "create", "handle": 4, "widget": { "kind": "text", "text": "Top Right" } },
                { "op": "create", "handle": 5, "widget": { "kind": "text", "text": "Bottom Right" } },
                { "op": "setChildren", "handle": 3, "children": [4, 5] },
                { "op": "setChildren", "handle": 1, "children": [2, 3] },
                { "op": "setRoot", "handle": 1 }
              ]
            }
            """.trimIndent(),
        )

        composeRule.setContent {
            MaterialTheme(colorScheme = lightColorScheme()) {
                TepComposeHost(store = store, bridge = bridge)
            }
        }
        composeRule.waitForIdle()

        composeRule.onNodeWithText("Left Split").assertIsDisplayed()
        composeRule.onNodeWithText("Top Right").assertIsDisplayed()
        composeRule.onNodeWithText("Bottom Right").assertIsDisplayed()
    }

    @Test
    @Config(sdk = [34], qualifiers = "w1280dp-h800dp-mdpi")
    fun scenesAndMediaConformanceLiveRendering() {
        val store = TepStore()
        val bridge = RecordingBridge()
        store.applyMutationBatchJson(
            """
            {
              "abiVersion": 1,
              "mutations": [
                { "op": "create", "handle": 1, "widget": { "kind": "vStack", "spacing": 8.0 } },
                { "op": "create", "handle": 2, "widget": { "kind": "text", "text": "Async Placeholder" } },
                { "op": "create", "handle": 3, "widget": { "kind": "text", "text": "Phase Ready" } },
                { "op": "create", "handle": 4, "widget": { "kind": "text", "text": "Material Card", "backgroundColor": { "red": 0.9, "green": 0.9, "blue": 0.95, "opacity": 0.7 } } },
                { "op": "create", "handle": 5, "widget": { "kind": "button", "title": "Rename" } },
                { "op": "create", "handle": 6, "widget": { "kind": "nativeHost", "title": "ConformanceHost", "width": 120.0, "height": 32.0 } },
                { "op": "setChildren", "handle": 1, "children": [2, 3, 4, 5, 6] },
                { "op": "setRoot", "handle": 1 }
              ]
            }
            """.trimIndent(),
        )

        composeRule.setContent {
            MaterialTheme(colorScheme = lightColorScheme()) {
                TepComposeHost(store = store, bridge = bridge)
            }
        }
        composeRule.waitForIdle()

        composeRule.onNodeWithText("Async Placeholder").assertIsDisplayed()
        composeRule.onNodeWithText("Phase Ready").assertIsDisplayed()
        composeRule.onNodeWithText("Material Card").assertIsDisplayed()
        composeRule.onNodeWithText("Rename").performClick()
        composeRule.waitForIdle()
        assertTrue("RenameButton should emit onClick(5)", bridge.clicks.contains(5L))
    }

    @Test
    @Config(sdk = [34], qualifiers = "w1280dp-h800dp-mdpi")
    fun harmonyWave3TypographyHoistedToolbarPillSearchAndDesktopBounds() {
        val store = TepStore()
        val bridge = RecordingBridge()
        store.applyMutationBatchJson(
            """
            {
              "abiVersion": 1,
              "mutations": [
                { "op": "create", "handle": 1, "widget": { "kind": "navigationStack", "navigationTitle": "Inbox", "canGoBack": true } },
                { "op": "create", "handle": 2, "widget": { "kind": "toolbar" } },
                { "op": "create", "handle": 3, "widget": { "kind": "button", "title": "Add", "toolbarPlacement": "primaryAction" } },
                { "op": "create", "handle": 4, "widget": { "kind": "button", "title": "Archive", "toolbarPlacement": "bottomBar" } },
                { "op": "create", "handle": 5, "widget": { "kind": "searchBar", "text": "hello", "placeholder": "Search messages" } },
                { "op": "create", "handle": 6, "widget": { "kind": "form" } },
                { "op": "create", "handle": 7, "widget": { "kind": "section", "title": "General" } },
                { "op": "create", "handle": 8, "widget": { "kind": "text", "text": "Hero Title", "fontTextStyle": "largeTitle", "fontWeight": "semibold", "isMonospacedDigit": true } },
                { "op": "create", "handle": 9, "widget": { "kind": "textField", "placeholder": "Standalone input", "accessibilityIdentifier": "field.standalone" } },
                { "op": "setChildren", "handle": 7, "children": [8, 9] },
                { "op": "setChildren", "handle": 6, "children": [7] },
                { "op": "setChildren", "handle": 5, "children": [6] },
                { "op": "setChildren", "handle": 2, "children": [3, 4, 5] },
                { "op": "setChildren", "handle": 1, "children": [2] },
                { "op": "setRoot", "handle": 1 }
              ]
            }
            """.trimIndent(),
        )

        composeRule.setContent {
            MaterialTheme(colorScheme = lightColorScheme()) {
                TepComposeHost(store = store, bridge = bridge)
            }
        }
        composeRule.waitForIdle()

        // Hoisted toolbar items render inside single TopAppBar / BottomAppBar + AutoMirrored Back button
        composeRule.onNodeWithContentDescription("Back").assertIsDisplayed().performClick()
        composeRule.onNodeWithText("Add").assertIsDisplayed().performClick()
        composeRule.onNodeWithText("Archive").assertIsDisplayed().performClick()
        assertTrue("Back click should fire on navigationStack(1)", bridge.clicks.contains(1L))
        assertTrue("Hoisted trailing action(3) should fire", bridge.clicks.contains(3L))
        assertTrue("Hoisted bottomBar action(4) should fire", bridge.clicks.contains(4L))

        // Pill SearchBar clear button emits empty query
        composeRule.onNodeWithContentDescription("Clear search").assertIsDisplayed().performClick()
        assertTrue("Clear search should emit empty text on searchBar(5)", bridge.textChanges.contains(5L to ""))

        // Form/Section + typography + desktop width bound (<= 560dp on 1280dp viewport)
        composeRule.onNodeWithText("General").assertIsDisplayed()
        composeRule.onNodeWithText("Hero Title").assertIsDisplayed()
        val standaloneBounds = composeRule.onNodeWithTag("field.standalone").getUnclippedBoundsInRoot()
        val standaloneWidth = (standaloneBounds.right - standaloneBounds.left).value
        assertTrue("Standalone desktop textField width ($standaloneWidth dp) should be <= 564dp", standaloneWidth <= 564f)

        // Typography & FontWeight helper mapping sanity
        val m3Type = androidx.compose.material3.Typography()
        assertEquals(m3Type.displaySmall, resolveMaterialTypography("largeTitle", m3Type))
        assertEquals(m3Type.bodyLarge, resolveMaterialTypography(null, m3Type))
        assertEquals(androidx.compose.ui.text.font.FontWeight.SemiBold, resolveComposeFontWeight("semibold", false))
        assertEquals(androidx.compose.ui.text.font.FontWeight.Light, resolveComposeFontWeight("light", false))
    }

    @Test
    @Config(sdk = [34], qualifiers = "w1280dp-h800dp-mdpi")
    fun harmonyWave4CanvasChartsColorDialogDateTimeSecureFieldStepperAndSwipeActions() {
        val store = TepStore()
        val bridge = RecordingBridge()
        store.applyMutationBatchJson(
            """
            {
              "abiVersion": 1,
              "mutations": [
                { "op": "create", "handle": 1, "widget": { "kind": "vStack", "spacing": 8.0 } },
                { "op": "create", "handle": 2, "widget": {
                  "kind": "canvas", "width": 240.0, "height": 140.0,
                  "canvasCommands": [
                    { "save": {} },
                    { "clip": { "rect": { "origin": { "x": 0.0, "y": 0.0 }, "size": { "width": 240.0, "height": 140.0 } } } },
                    { "fill": { "path": [ { "roundedRect": { "_0": { "origin": { "x": 8.0, "y": 20.0 }, "size": { "width": 40.0, "height": 90.0 } }, "cornerRadius": 6.0 } } ], "color": { "red": 0.2, "green": 0.5, "blue": 0.95, "opacity": 1.0 } } },
                    { "stroke": { "path": [ { "move": { "to": { "x": 10.0, "y": 110.0 } } }, { "quadCurve": { "to": { "x": 120.0, "y": 40.0 }, "control": { "x": 60.0, "y": 20.0 } } }, { "arc": { "center": { "x": 180.0, "y": 70.0 }, "radius": 28.0, "startAngleRadians": 0.0, "endAngleRadians": 3.14159, "clockwise": true } } ], "color": { "red": 0.9, "green": 0.3, "blue": 0.2, "opacity": 1.0 }, "lineWidth": 2.0, "dash": [4.0, 3.0] } },
                    { "drawText": { "text": "Q1 Sales", "at": { "x": 12.0, "y": 4.0 }, "color": { "semantic": "primary", "red": 0.0, "green": 0.0, "blue": 0.0, "opacity": 1.0 }, "fontSize": 13.0 } },
                    { "restore": {} }
                  ]
                } },
                { "op": "create", "handle": 3, "widget": { "kind": "colorPicker", "title": "Accent", "isOn": true, "fillColor": { "red": 0.23, "green": 0.51, "blue": 0.96, "opacity": 1.0 } } },
                { "op": "create", "handle": 4, "widget": { "kind": "datePicker", "title": "Launch", "doubleValue": 1735732800.0, "options": ["date", "hourAndMinute"] } },
                { "op": "create", "handle": 5, "widget": { "kind": "secureField", "text": "s3cr3t", "placeholder": "Password" } },
                { "op": "create", "handle": 6, "widget": { "kind": "stepper", "title": "Maxed", "doubleValue": 10.0, "rangeLower": 0.0, "rangeUpper": 10.0, "stepValue": 1.0 } },
                { "op": "create", "handle": 7, "widget": { "kind": "swipeActions", "subtitle": "trailing" } },
                { "op": "create", "handle": 8, "widget": { "kind": "text", "text": "Swipeable Row" } },
                { "op": "create", "handle": 9, "widget": { "kind": "button", "title": "Delete", "buttonRole": "destructive" } },
                { "op": "setChildren", "handle": 7, "children": [8, 9] },
                { "op": "setChildren", "handle": 1, "children": [2, 3, 4, 5, 6, 7] },
                { "op": "setRoot", "handle": 1 }
              ]
            }
            """.trimIndent(),
        )

        composeRule.setContent {
            MaterialTheme(colorScheme = lightColorScheme()) {
                TepComposeHost(store = store, bridge = bridge)
            }
        }
        composeRule.waitForIdle()

        // ColorPicker dialog opens, shows opacity slider, and emits #AARRGGBB on OK
        composeRule.onNodeWithText("Accent").assertIsDisplayed().performClick()
        composeRule.waitForIdle()
        composeRule.onNodeWithText("Opacity 100%").assertIsDisplayed()
        composeRule.onNodeWithText("OK").performClick()
        composeRule.waitForIdle()
        assertTrue("ColorPicker should emit hex color on OK", bridge.textChanges.any { it.first == 3L && it.second.startsWith("#") })

        // SecureField visibility eye toggle flips contentDescription
        composeRule.onNodeWithContentDescription("Show password").assertIsDisplayed().performClick()
        composeRule.waitForIdle()
        composeRule.onNodeWithContentDescription("Hide password").assertIsDisplayed()

        // Stepper at rangeUpper disables Increment button
        composeRule.onNodeWithContentDescription("Increment").assertIsNotEnabled()

        // SwipeActions displays its row content cleanly
        composeRule.onNodeWithText("Swipeable Row").assertIsDisplayed()

        // DatePicker UTC <-> local day round-trip preserves exact local Y/M/D without off-by-one shift
        val sampleLocalMs = 1735732800000L
        val utcMid = localMillisToUtcMidnightMillis(sampleLocalMs)
        val roundTripped = combineUtcDateWithLocalTime(utcMid, sampleLocalMs)
        val calBefore = java.util.Calendar.getInstance().apply { timeInMillis = sampleLocalMs }
        val calAfter = java.util.Calendar.getInstance().apply { timeInMillis = roundTripped }
        assertEquals(calBefore.get(java.util.Calendar.YEAR), calAfter.get(java.util.Calendar.YEAR))
        assertEquals(calBefore.get(java.util.Calendar.MONTH), calAfter.get(java.util.Calendar.MONTH))
        assertEquals(calBefore.get(java.util.Calendar.DAY_OF_MONTH), calAfter.get(java.util.Calendar.DAY_OF_MONTH))
    }

    @Test
    @Config(sdk = [34], qualifiers = "w1080dp-h720dp-mdpi")
    fun multiToolbarHoistingThroughAlertAndCustomLabelLink() {
        val store = TepStore()
        val bridge = RecordingBridge()
        store.applyMutationBatchJson(
            """
            {
              "abiVersion": 1,
              "mutations": [
                { "op": "create", "handle": 1, "widget": { "kind": "navigationStack" } },
                { "op": "create", "handle": 2, "widget": { "kind": "toolbar" } },
                { "op": "create", "handle": 3, "widget": { "kind": "button", "title": "Share", "toolbarPlacement": "navigationBarLeading" } },
                { "op": "create", "handle": 4, "widget": { "kind": "toolbar" } },
                { "op": "create", "handle": 5, "widget": { "kind": "button", "title": "Add", "toolbarPlacement": "primaryAction" } },
                { "op": "create", "handle": 6, "widget": { "kind": "alert", "title": "Error", "isPresented": false } },
                { "op": "create", "handle": 7, "widget": { "kind": "vStack", "navigationTitle": "Dashboard" } },
                { "op": "create", "handle": 8, "widget": { "kind": "link", "urlString": "https://github.com/mikaelacaron/Basic-Car-Maintenance" } },
                { "op": "create", "handle": 9, "widget": { "kind": "text", "text": "GitHub Repo" } },
                { "op": "setChildren", "handle": 8, "children": [9] },
                { "op": "setChildren", "handle": 7, "children": [8] },
                { "op": "setChildren", "handle": 6, "children": [7] },
                { "op": "setChildren", "handle": 4, "children": [6, 5] },
                { "op": "setChildren", "handle": 2, "children": [4, 3] },
                { "op": "setChildren", "handle": 1, "children": [2] },
                { "op": "setRoot", "handle": 1 }
              ]
            }
            """.trimIndent(),
        )

        // Both chained toolbars hoist into the NavigationStack
        val hoisted = findHoistableToolbars(store.nodes[1L]!!.children, store)
        assertEquals(listOf(2L, 4L), hoisted)
        // Navigation title resolves through nested toolbars + alert base view
        assertEquals("Dashboard", resolveNavigationTitle(store.nodes[1L]!!, store))

        composeRule.setContent {
            MaterialTheme(colorScheme = lightColorScheme()) {
                TepComposeHost(store = store, bridge = bridge)
            }
        }
        composeRule.waitForIdle()

        composeRule.onNodeWithText("Dashboard").assertIsDisplayed()
        composeRule.onNodeWithText("Share").assertIsDisplayed().performClick()
        composeRule.onNodeWithText("Add").assertIsDisplayed().performClick()
        composeRule.onNodeWithText("GitHub Repo").assertIsDisplayed().performClick()
        assertTrue(bridge.clicks.containsAll(listOf(3L, 5L, 8L)))
    }

    @Test
    @Config(sdk = [34], qualifiers = "w1080dp-h720dp-mdpi")
    fun overlaySizingIntrinsicRasterSizeAndGeometryCallback() {
        val store = TepStore()
        val bridge = RecordingBridge()
        // 1x1 red PNG
        val oneByOnePngBase64 =
            "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg=="
        store.applyMutationBatchJson(
            """
            {
              "abiVersion": 1,
              "mutations": [
                { "op": "create", "handle": 1, "widget": { "kind": "vStack", "horizontalAlignment": "leading", "spacing": 12.0 } },

                { "op": "create", "handle": 10, "widget": { "kind": "zStack", "stackSizedBy": "first", "alignment": "center", "accessibilityIdentifier": "overlay.sizedByFirst" } },
                { "op": "create", "handle": 11, "widget": { "kind": "color", "width": 180.0, "height": 60.0 } },
                { "op": "create", "handle": 12, "widget": { "kind": "color", "fillMaxWidth": true, "fillMaxHeight": true } },
                { "op": "setChildren", "handle": 10, "children": [11, 12] },

                { "op": "create", "handle": 20, "widget": { "kind": "zStack", "stackSizedBy": "last", "alignment": "center", "accessibilityIdentifier": "background.sizedByLast" } },
                { "op": "create", "handle": 21, "widget": { "kind": "color", "fillMaxWidth": true, "fillMaxHeight": true } },
                { "op": "create", "handle": 22, "widget": { "kind": "color", "width": 160.0, "height": 50.0 } },
                { "op": "setChildren", "handle": 20, "children": [21, 22] },

                { "op": "create", "handle": 30, "widget": { "kind": "group", "gestureKind": "geometry", "width": 240.0, "height": 120.0, "accessibilityIdentifier": "geo.box" } },
                { "op": "create", "handle": 31, "widget": { "kind": "text", "text": "Measured" } },
                { "op": "setChildren", "handle": 30, "children": [31] },

                { "op": "create", "handle": 40, "widget": { "kind": "image", "imageDataBase64": "$oneByOnePngBase64", "imagePointWidth": 64.0, "imagePointHeight": 32.0, "imageInterpolation": "none", "imageResizable": false, "accessibilityIdentifier": "img.pointSized" } },

                { "op": "setChildren", "handle": 1, "children": [10, 20, 30, 40] },
                { "op": "setRoot", "handle": 1 }
              ]
            }
            """.trimIndent(),
        )

        composeRule.setContent {
            MaterialTheme(colorScheme = lightColorScheme()) {
                TepComposeHost(store = store, bridge = bridge)
            }
        }
        composeRule.waitForIdle()

        val overlayBounds = composeRule.onNodeWithTag("overlay.sizedByFirst").getUnclippedBoundsInRoot()
        assertTrue("stackSizedBy=first width should stay 180dp", abs((overlayBounds.right - overlayBounds.left).value - 180f) <= 2f)
        assertTrue("stackSizedBy=first height should stay 60dp", abs((overlayBounds.bottom - overlayBounds.top).value - 60f) <= 2f)

        val bgBounds = composeRule.onNodeWithTag("background.sizedByLast").getUnclippedBoundsInRoot()
        assertTrue("stackSizedBy=last width should stay 160dp", abs((bgBounds.right - bgBounds.left).value - 160f) <= 2f)
        assertTrue("stackSizedBy=last height should stay 50dp", abs((bgBounds.bottom - bgBounds.top).value - 50f) <= 2f)

        val imgBounds = composeRule.onNodeWithTag("img.pointSized").getUnclippedBoundsInRoot()
        assertTrue("point-sized image width should be 64dp", abs((imgBounds.right - imgBounds.left).value - 64f) <= 2f)
        assertTrue("point-sized image height should be 32dp", abs((imgBounds.bottom - imgBounds.top).value - 32f) <= 2f)

        assertTrue(
            "Expected geometry onSizeChanged(30, 240.0, 120.0), got ${bridge.sizeChanges}",
            bridge.sizeChanges.any { it.first == 30L && abs(it.second - 240.0) <= 2.0 && abs(it.third - 120.0) <= 2.0 },
        )
    }

    @Test
    @Config(sdk = [34], qualifiers = "w1080dp-h720dp-mdpi")
    fun overlayShapeFillsPrimaryAndFlexibleVStackKeepsFooterVisible() {
        val store = TepStore()
        val bridge = RecordingBridge()
        store.applyMutationBatchJson(
            """
            {
              "abiVersion": 1,
              "mutations": [
                { "op": "create", "handle": 1, "widget": { "kind": "vStack", "height": 420.0, "spacing": 0.0 } },
                { "op": "create", "handle": 2, "widget": { "kind": "vStack", "fillMaxWidth": true, "fillMaxHeight": true } },
                { "op": "create", "handle": 3, "widget": { "kind": "zStack", "stackSizedBy": "first", "alignment": "center" } },
                { "op": "create", "handle": 4, "widget": { "kind": "color", "width": 200.0, "height": 80.0 } },
                { "op": "create", "handle": 5, "widget": { "kind": "shape", "shapeKind": "roundedRectangle", "cornerRadius": 10.0, "strokeWidth": 1.0, "accessibilityIdentifier": "overlay.strokeShape" } },
                { "op": "setChildren", "handle": 3, "children": [4, 5] },
                { "op": "setChildren", "handle": 2, "children": [3] },
                { "op": "create", "handle": 6, "widget": { "kind": "button", "title": "Continue", "buttonStyle": "borderedProminent" } },
                { "op": "setChildren", "handle": 1, "children": [2, 6] },
                { "op": "setRoot", "handle": 1 }
              ]
            }
            """.trimIndent(),
        )

        composeRule.setContent {
            MaterialTheme(colorScheme = darkColorScheme()) {
                TepComposeHost(store = store, bridge = bridge)
            }
        }
        composeRule.waitForIdle()

        val strokeBounds = composeRule.onNodeWithTag("overlay.strokeShape").getUnclippedBoundsInRoot()
        assertTrue("Overlay shape should match primary width 200dp", abs((strokeBounds.right - strokeBounds.left).value - 200f) <= 2f)
        assertTrue("Overlay shape should match primary height 80dp", abs((strokeBounds.bottom - strokeBounds.top).value - 80f) <= 2f)

        composeRule.onNodeWithText("Continue").assertIsDisplayed().performClick()
        composeRule.waitForIdle()
        assertTrue("Footer button in VStack with fillMaxHeight sibling should remain clickable", bridge.clicks.contains(6L))
    }

    @Test
    @Config(sdk = [34], qualifiers = "w1080dp-h720dp-mdpi")
    fun outerPaddingFixedFrameGradientZStackAndUnboundedLayoutMeasureSlot() {
        val store = TepStore()
        val bridge = RecordingBridge()
        store.applyMutationBatchJson(
            """
            {
              "abiVersion": 1,
              "mutations": [
                { "op": "create", "handle": 1, "widget": { "kind": "vStack", "spacing": 8.0 } },
                { "op": "create", "handle": 2, "widget": { "kind": "shape", "shapeKind": "circle", "width": 8.0, "height": 8.0, "padding": { "top": 6.0, "leading": 6.0, "bottom": 6.0, "trailing": 6.0 }, "paddingInsideFrame": false, "accessibilityIdentifier": "dot.outerPadding" } },
                { "op": "create", "handle": 3, "widget": { "kind": "zStack", "width": 64.0, "height": 64.0 } },
                { "op": "create", "handle": 4, "widget": { "kind": "linearGradient", "gradientStops": [ { "color": { "r": 0.2, "g": 0.3, "b": 0.8, "a": 1.0 }, "location": 0.0 }, { "color": { "r": 0.6, "g": 0.2, "b": 0.7, "a": 1.0 }, "location": 1.0 } ], "accessibilityIdentifier": "zstack.gradient" } },
                { "op": "create", "handle": 5, "widget": { "kind": "text", "text": "M" } },
                { "op": "setChildren", "handle": 3, "children": [4, 5] },
                { "op": "create", "handle": 6, "widget": { "kind": "zStack", "gestureKind": "geometry", "width": 300.0, "height": 40.0 } },
                { "op": "create", "handle": 7, "widget": { "kind": "group", "gestureKind": "geometry", "width": 300.0 } },
                { "op": "create", "handle": 8, "widget": { "kind": "color", "width": 300.0, "height": 220.0 } },
                { "op": "setChildren", "handle": 7, "children": [8] },
                { "op": "setChildren", "handle": 6, "children": [7] },
                { "op": "setChildren", "handle": 1, "children": [2, 3, 6] },
                { "op": "setRoot", "handle": 1 }
              ]
            }
            """.trimIndent(),
        )

        composeRule.setContent {
            MaterialTheme(colorScheme = darkColorScheme()) {
                TepComposeHost(store = store, bridge = bridge)
            }
        }
        composeRule.waitForIdle()

        val dotBounds = composeRule.onNodeWithTag("dot.outerPadding").getUnclippedBoundsInRoot()
        assertTrue("Dot with outer padding should keep 8dp shape size, got ${dotBounds.right - dotBounds.left}", abs((dotBounds.right - dotBounds.left).value - 8f) <= 2f)
        assertTrue("Dot height should stay 8dp", abs((dotBounds.bottom - dotBounds.top).value - 8f) <= 2f)

        val gradBounds = composeRule.onNodeWithTag("zstack.gradient").getUnclippedBoundsInRoot()
        assertTrue("LinearGradient inside framed ZStack should fill 64dp width", abs((gradBounds.right - gradBounds.left).value - 64f) <= 2f)
        assertTrue("LinearGradient inside framed ZStack should fill 64dp height", abs((gradBounds.bottom - gradBounds.top).value - 64f) <= 2f)

        assertTrue(
            "Custom layout slot inside 40dp geometry ZStack should still report its true 220dp natural height, got ${bridge.sizeChanges}",
            bridge.sizeChanges.any { it.first == 7L && abs(it.third - 220.0) <= 2.0 },
        )
    }

    @Test
    fun aFixedFrameLargerThanItsStackSticksOut() {
        val (_, _) = show(
            """{ "op": "create", "handle": 1, "widget": { "kind": "vStack" } }""",
            """{ "op": "create", "handle": 2, "widget": { "kind": "zStack", "alignment": "top_leading", "width": 100.0, "height": 100.0, "accessibilityIdentifier": "room" } }""",
            """{ "op": "create", "handle": 3, "widget": { "kind": "group" } }""",
            """{ "op": "create", "handle": 4, "widget": { "kind": "hStack", "width": 160.0, "height": 140.0 } }""",
            """{ "op": "create", "handle": 5, "widget": { "kind": "spacer" } }""",
            """{ "op": "create", "handle": 6, "widget": { "kind": "color", "width": 10.0, "height": 140.0, "accessibilityIdentifier": "end" } }""",
            """{ "op": "setChildren", "handle": 4, "children": [5, 6] }""",
            """{ "op": "setChildren", "handle": 3, "children": [4] }""",
            """{ "op": "setChildren", "handle": 2, "children": [3] }""",
            """{ "op": "setChildren", "handle": 1, "children": [2] }""",
            """{ "op": "setRoot", "handle": 1 }""",
        )
        val room = composeRule.onNodeWithTag("room").getUnclippedBoundsInRoot()
        val end = composeRule.onNodeWithTag("end", useUnmergedTree = true).getUnclippedBoundsInRoot()
        assertEquals(100f, (room.right - room.left).value, 1f)
        assertEquals("from the top leading corner of the stack", 160f, (end.right - room.left).value, 1f)
        assertEquals(0f, (end.top - room.top).value, 1f)
        assertEquals(140f, (end.bottom - end.top).value, 1f)
    }

    @Test
    fun aLinkIsAsLargeAsItsLabel() {
        val (_, bridge) = show(
            """{ "op": "create", "handle": 1, "widget": { "kind": "vStack" } }""",
            """{ "op": "create", "handle": 2, "widget": { "kind": "link", "urlString": "https://example.com", "accessibilityIdentifier": "link" } }""",
            """{ "op": "create", "handle": 3, "widget": { "kind": "color", "width": 50.0, "height": 12.0 } }""",
            """{ "op": "setChildren", "handle": 2, "children": [3] }""",
            """{ "op": "setChildren", "handle": 1, "children": [2] }""",
            """{ "op": "setRoot", "handle": 1 }""",
        )
        val link = composeRule.onNodeWithTag("link").getUnclippedBoundsInRoot()
        assertEquals(50f, (link.right - link.left).value, 1f)
        assertEquals(12f, (link.bottom - link.top).value, 1f)
        composeRule.onNodeWithTag("link").performClick()
        composeRule.waitForIdle()
        assertEquals(listOf(2L), bridge.clicks)
    }

    @Test
    fun aBarInARowLeavesRoomForWhatFollows() {
        val bars = listOf(
            """"kind": "slider", "doubleValue": 0.4, "rangeLower": 0.0, "rangeUpper": 1.0""",
            """"kind": "gauge", "doubleValue": 0.4, "rangeLower": 0.0, "rangeUpper": 1.0""",
            """"kind": "progress", "doubleValue": 0.4, "rangeLower": 0.0, "rangeUpper": 1.0""",
        )
        show(
            """{ "op": "create", "handle": 1, "widget": { "kind": "vStack", "width": 300.0 } }""",
            *bars.flatMapIndexed { i, bar ->
                val row = 10L + i * 10
                listOf(
                    """{ "op": "create", "handle": $row, "widget": { "kind": "hStack" } }""",
                    """{ "op": "create", "handle": ${row + 1}, "widget": { $bar } }""",
                    """{ "op": "create", "handle": ${row + 2}, "widget": { "kind": "color", "width": 40.0, "height": 20.0, "accessibilityIdentifier": "end $i" } }""",
                    """{ "op": "setChildren", "handle": $row, "children": [${row + 1}, ${row + 2}] }""",
                )
            }.toTypedArray(),
            """{ "op": "setChildren", "handle": 1, "children": [10, 20, 30] }""",
            """{ "op": "setRoot", "handle": 1 }""",
        )
        for (i in bars.indices) {
            val end = composeRule.onNodeWithTag("end $i").getUnclippedBoundsInRoot()
            assertEquals("$i $end", 40f, (end.right - end.left).value, 1f)
        }
    }

    @Test
    fun twoFingersTurn() {
        val (_, bridge) = show(
            """{ "op": "create", "handle": 1, "widget": { "kind": "group", "gestureKind": "magnification", "accessibilityIdentifier": "area" } }""",
            """{ "op": "create", "handle": 2, "widget": { "kind": "color", "width": 200.0, "height": 200.0 } }""",
            """{ "op": "setChildren", "handle": 1, "children": [2] }""",
            """{ "op": "setRoot", "handle": 1 }""",
        )
        composeRule.onNodeWithTag("area").performTouchInput {
            down(0, center + Offset(-50f, 0f))
            down(1, center + Offset(50f, 0f))
            // A quarter turn, clockwise.
            for (step in 1..9) {
                val angle = Math.toRadians(step * 10.0)
                val arm = Offset((50 * Math.cos(angle)).toFloat(), (50 * Math.sin(angle)).toFloat())
                updatePointerTo(0, center - arm)
                updatePointerTo(1, center + arm)
                move()
            }
            up(0)
            up(1)
        }
        composeRule.waitForIdle()
        val (phase, scale, rotation) = bridge.pinches.last()
        assertEquals("ended", phase)
        assertEquals(1.0, scale, 0.02)
        assertEquals(90.0, rotation, 1.0)
    }

    /** What a view in a scroll view is told that is dragged only after a long press, and how far it scrolled. */
    private fun dragAfter(milliseconds: Long): Pair<List<String>, Float> {
        val (_, bridge) = show(
            """{ "op": "create", "handle": 1, "widget": { "kind": "vStack", "height": 300.0 } }""",
            """{ "op": "create", "handle": 2, "widget": { "kind": "scrollView", "height": 200.0 } }""",
            """{ "op": "create", "handle": 5, "widget": { "kind": "color", "width": 200.0, "height": 600.0, "accessibilityIdentifier": "below" } }""",
            """{ "op": "create", "handle": 3, "widget": { "kind": "group", "gestureKind": "drag", "doubleValue": -0.5, "accessibilityIdentifier": "area" } }""",
            """{ "op": "create", "handle": 4, "widget": { "kind": "color", "width": 200.0, "height": 190.0 } }""",
            """{ "op": "setChildren", "handle": 3, "children": [4] }""",
            """{ "op": "setChildren", "handle": 2, "children": [3, 5] }""",
            """{ "op": "setChildren", "handle": 1, "children": [2] }""",
            """{ "op": "setRoot", "handle": 1 }""",
        )
        composeRule.onNodeWithTag("area").performTouchInput {
            down(Offset(50f, 150f))
            advanceEventTime(milliseconds)
            repeat(10) { moveBy(Offset(0f, -8f)) }
            up()
        }
        composeRule.waitForIdle()
        return bridge.drags.map { it.first }.distinct() to composeRule.onNodeWithTag("below").getUnclippedBoundsInRoot().top.value
    }

    @Test
    fun aLongPressHasTheDrag() {
        val (phases, top) = dragAfter(600)
        assertEquals(listOf("changed", "ended"), phases)
        assertTrue("$top", top >= 190f)
    }

    @Test
    fun headersAndFootersStayBesideTheirRows() {
        fun header(scroll: Int) = tepPinShift(true, start = 100f, length = 40, local = 0f, rows = 40..440, scroll = scroll, viewport = 200)
        assertEquals(listOf(0f, 0f, 50f, 400f, 400f), listOf(0, 100, 150, 500, 900).map(::header))
        fun footer(scroll: Int) = tepPinShift(false, start = 540f, length = 20, local = 440f, rows = 40..440, scroll = scroll, viewport = 200)
        assertEquals(listOf(-360f, -10f, 0f, 0f), listOf(0, 350, 360, 900).map(::footer))
        // Its section is still below the view.
        assertEquals(-400f, tepPinShift(false, start = 1000f, length = 20, local = 440f, rows = 40..440, scroll = 0, viewport = 200))
    }

    @Test
    fun sectionsHaveLinesOfTheirOwnInAGrid() {
        val store = TepStore()
        store.applyMutationBatchJson("""{ "protocolVersion": 1, "mutations": [ ${(1..6).joinToString { """{ "op": "create", "handle": $it, "widget": { "kind": "vStack"${if (it == 4) """, "sectionPart": "section"""" else ""} } }""" }} ] }""")
        assertEquals(listOf(listOf(1L, 2L), listOf(3L), listOf(4L), listOf(5L, 6L)), tepGridLines((1L..6L).toList(), 2, store))
        assertEquals(emptyList<List<Long>>(), tepGridLines(emptyList(), 2, store))
    }

    @Test
    fun aQuickDragScrolls() {
        val (phases, top) = dragAfter(20)
        assertEquals(listOf("changed", "cancelled"), phases)
        assertTrue("$top", top < 160f)
    }

    @Test
    fun theScreenStaysOnAsLongAsTheAppAsks() {
        val (store, _) = show("""{ "op": "keepScreenOn", "boolValue": true }""")
        val views = mutableListOf<android.view.View>()
        fun collect(view: android.view.View) {
            views += view
            (view as? android.view.ViewGroup)?.let { group -> (0 until group.childCount).forEach { collect(group.getChildAt(it)) } }
        }
        composeRule.runOnIdle { collect(TepPictures.activity!!.get()!!.window.decorView) }
        assertTrue(views.any { it.keepScreenOn })
        composeRule.runOnIdle { store.applyMutationBatchJson("""{ "abiVersion": 1, "mutations": [{ "op": "keepScreenOn", "boolValue": false }] }""") }
        composeRule.waitForIdle()
        assertTrue(views.none { it.keepScreenOn })
    }

    @Test
    @GraphicsMode(GraphicsMode.Mode.NATIVE)
    fun viewsAreDrawnOffScreen() {
        show()
        val activity = TepPictures.activity!!.get()!!
        val red = """{ "r": 1.0, "g": 0.0, "b": 0.0, "a": 1.0 }"""
        fun draw(width: Double, height: Double, scale: Double, vararg mutations: String): android.graphics.Bitmap? {
            val store = TepStore()
            store.applyMutationBatchJson("""{ "abiVersion": 1, "mutations": [ ${mutations.joinToString()} ] }""")
            return composeRule.runOnIdle { TepPictures.draw(activity, store, RecordingBridge(), width, height, scale) }
        }
        val fixed = draw(
            -1.0, -1.0, 2.0,
            """{ "op": "create", "handle": 1, "widget": { "kind": "hStack", "spacing": 0.0 } }""",
            """{ "op": "create", "handle": 2, "widget": { "kind": "color", "width": 20.0, "height": 10.0, "fillColor": $red } }""",
            """{ "op": "create", "handle": 3, "widget": { "kind": "text", "text": "Hello" } }""",
            """{ "op": "setChildren", "handle": 1, "children": [2, 3] }""", """{ "op": "setRoot", "handle": 1 }""",
        )!!
        assertTrue("${fixed.width} x ${fixed.height}", fixed.width in 60..160 && fixed.height in 20..80)
        assertEquals(android.graphics.Color.RED, fixed.getPixel(20, fixed.height / 2))
        val color = arrayOf(
            """{ "op": "create", "handle": 1, "widget": { "kind": "color", "fillColor": $red } }""",
            """{ "op": "setRoot", "handle": 1 }""",
        )
        assertEquals(10 to 10, draw(-1.0, -1.0, 1.0, *color)!!.let { it.width to it.height })
        val filled = draw(40.0, 30.0, 1.0, *color)!!
        assertEquals(40 to 30, filled.width to filled.height)
        val bytes = TepPictures.bytes(filled)
        assertEquals(listOf(40, 0, 0, 0, 30, 0, 0, 0, 255, 0, 0, 255), bytes.take(12).map { it.toInt() and 0xFF })
        assertEquals(8 + 40 * 30 * 4, bytes.size)
    }

    @Test
    @GraphicsMode(GraphicsMode.Mode.NATIVE)
    fun aGradientColorsATextAndASymbol() {
        show()
        val activity = TepPictures.activity!!.get()!!
        fun colors(widget: String): Pair<Int, Int> {
            val store = TepStore()
            fun color(r: Int, b: Int) = """{ "semantic": "custom", "r": $r, "g": 0, "b": $b, "a": 1 }"""
            val paint = """{ "isElliptical": false, "paint": { "kind": "linear", "radius": 0, "yScale": 1, "angle": 0,
                "start": { "x": 0, "y": 0.5 }, "end": { "x": 1, "y": 0.5 },
                "stops": [ { "location": 0, "color": ${color(1, 0)} }, { "location": 1, "color": ${color(0, 1)} } ] } }"""
            store.applyMutationBatchJson(
                """{ "abiVersion": 1, "mutations": [
                    { "op": "create", "handle": 1, "widget": { $widget, "foregroundPaint": $paint } }, { "op": "setRoot", "handle": 1 } ] }""",
            )
            val picture = composeRule.runOnIdle { TepPictures.draw(activity, store, RecordingBridge(), -1.0, -1.0, 2.0) }!!
            // The first and the last place that is drawn.
            val row = (0 until picture.width).flatMap { x -> (0 until picture.height).map { picture.getPixel(x, it) } }
                .filter { android.graphics.Color.alpha(it) > 250 }
            return row.first() to row.last()
        }
        for (widget in listOf(""""kind": "text", "text": "HHHHHH", "fontSize": 30""", """"kind": "image", "materialIcon": "star", "systemImage": "star"""")) {
            val (first, last) = colors(widget)
            fun red(color: Int) = android.graphics.Color.red(color) - android.graphics.Color.blue(color)
            assertTrue("$widget ${Integer.toHexString(first)} ${Integer.toHexString(last)}", red(first) > 150 && red(last) < -150)
        }
    }

    @Test
    @GraphicsMode(GraphicsMode.Mode.NATIVE)
    fun anImageKeepsItsCapsAndRepeatsItsTiles() {
        show()
        val activity = TepPictures.activity!!.get()!!
        val bitmap = android.graphics.Bitmap.createBitmap(12, 12, android.graphics.Bitmap.Config.ARGB_8888)
        for (y in 0 until 12) for (x in 0 until 12) bitmap.setPixel(x, y, android.graphics.Color.rgb(20 * y, 20 * x, 0))
        val data = java.io.ByteArrayOutputStream().also { bitmap.compress(android.graphics.Bitmap.CompressFormat.PNG, 100, it) }
        val base64 = android.util.Base64.encodeToString(data.toByteArray(), android.util.Base64.NO_WRAP)
        /** The column of the image in each column of the view, and the same of rows. */
        fun parts(resizing: String?): Pair<List<Int>, List<Int>> {
            val store = TepStore()
            val how = if (resizing == null) "" else """, "imageResizing": { $resizing }"""
            store.applyMutationBatchJson(
                """{ "abiVersion": 1, "mutations": [ { "op": "create", "handle": 1, "widget": { "kind": "image", "imageDataBase64": "$base64",
                    "imageResizable": true, "imageInterpolation": "none", "width": 30, "height": 20 $how } }, { "op": "setRoot", "handle": 1 } ] }""",
            )
            val picture = composeRule.runOnIdle { TepPictures.draw(activity, store, RecordingBridge(), -1.0, -1.0, 1.0) }!!
            assertEquals(30 to 20, picture.width to picture.height)
            return (0 until 30).map { (android.graphics.Color.green(picture.getPixel(it, 10)) + 10) / 20 } to
                (0 until 20).map { (android.graphics.Color.red(picture.getPixel(15, it)) + 10) / 20 }
        }
        // All of these are what SwiftUI draws on macOS 27.
        val caps = """"top": 2, "leading": 3, "bottom": 4, "trailing": 5"""
        assertEquals((0 until 30).map { it % 12 } to (0 until 20).map { it % 12 }, parts(""""isTiled": true"""))
        assertEquals(
            listOf(0, 1, 2) + (0 until 22).map { 3 + it % 4 } + listOf(7, 8, 9, 10, 11) to listOf(0, 1) + (0 until 14).map { 2 + it % 6 } + listOf(8, 9, 10, 11),
            parts("""$caps, "isTiled": true"""),
        )
        val (columns, rows) = parts(caps)
        val stretched = listOf(0, 1, 2, 3, 3, 3, 3, 3, 4, 4, 4, 4, 4, 4, 5, 5, 5, 5, 5, 6, 6, 6, 6, 6, 6, 7, 8, 9, 10, 11)
        // Of these, some pixels' middles are just between two of the image.
        assertTrue("$columns", columns.zip(stretched).count { (found, wanted) -> found != wanted } <= 3)
        assertEquals(listOf(0, 1, 2, 2, 3, 3, 3, 4, 4, 5, 5, 6, 6, 6, 7, 7, 8, 9, 10, 11), rows)
        assertEquals(
            (0 until 30).map { 3 + (it + 3) % 6 } to (0 until 20).map { 6 + it % 6 },
            parts(""""isTiled": true, "x": 0.25, "y": 0.5, "width": 0.5, "height": 0.5"""),
        )
        assertEquals((0 until 30).map { it / 2 % 12 } to (0 until 20).map { it / 2 }, parts(""""isTiled": true, "scale": 2"""))
        // Without any it is stretched, and doesn't keep its proportions.
        val (across, down) = parts(null)
        assertEquals(listOf(0, 11, 0, 11), listOf(across.first(), across.last(), down.first(), down.last()))
    }

    @Test
    @GraphicsMode(GraphicsMode.Mode.NATIVE)
    fun aMeshHasItsColorsAtItsCorners() {
        show()
        val activity = TepPictures.activity!!.get()!!
        fun color(r: Int, b: Int) = """{ "semantic": "custom", "r": $r, "g": 0, "b": $b, "a": 1 }"""
        // Two columns of one patch, the middle at a fifth of the width.
        val corners = listOf(0, 0, 10, 0, 20, 0, 60, 0, 100, 0, 0, 25, 10, 25, 20, 25, 60, 25, 100, 25, 0, 50, 10, 50, 20, 50, 60, 50, 100, 50)
        val store = TepStore()
        store.applyMutationBatchJson(
            """{ "abiVersion": 1, "mutations": [ { "op": "create", "handle": 1, "widget": { "kind": "canvas", "width": 100, "height": 50,
                "canvasCommands": [ { "mesh": { "_0": { "columns": 3, "rows": 2, "steps": 2, "isSmooth": false, "corners": $corners,
                "colors": [ ${listOf(color(1, 0), color(0, 1), color(1, 0), color(1, 0), color(0, 1), color(1, 0)).joinToString()} ] } } } ] } },
                { "op": "setRoot", "handle": 1 } ] }""",
        )
        val picture = composeRule.runOnIdle { TepPictures.draw(activity, store, RecordingBridge(), -1.0, -1.0, 1.0) }!!
        val blue = listOf(1, 10, 20, 60, 98).map { android.graphics.Color.blue(picture.getPixel(it, 25)) * 100 / 255 }
        assertTrue("$blue", blue.zip(listOf(7, 52, 99, 50, 2)).all { (found, wanted) -> kotlin.math.abs(found - wanted) < 6 })
    }

    private fun placeAfterSwipe(kind: String, disabled: Boolean): Float {
        val rows = (10..60).toList()
        show(
            """{ "op": "create", "handle": 1, "widget": { "kind": "vStack", "height": 300.0 } }""",
            """{ "op": "create", "handle": 2, "widget": { "kind": "$kind", "height": 200.0, "accessibilityIdentifier": "area", "scrollDisabled": $disabled } }""",
            *rows.map { """{ "op": "create", "handle": $it, "widget": { "kind": "text", "text": "row $it" } }""" }.toTypedArray(),
            """{ "op": "setChildren", "handle": 2, "children": $rows }""",
            """{ "op": "setChildren", "handle": 1, "children": [2] }""",
            """{ "op": "setRoot", "handle": 1 }""",
        )
        composeRule.onNodeWithTag("area").performTouchInput { swipe(Offset(20f, 150f), Offset(20f, 100f), 300) }
        composeRule.waitForIdle()
        return composeRule.onNodeWithText("row 12", useUnmergedTree = true).getUnclippedBoundsInRoot().top.value
    }

    @Test
    fun aSwipeScrolls() = assertTrue(placeAfterSwipe("scrollView", disabled = false) < 30f)

    @Test
    fun scrollDisabledKeepsAScrollViewStill() = assertTrue(placeAfterSwipe("scrollView", disabled = true) > 30f)

    @Test
    fun aSwipeScrollsAForm() = assertTrue(placeAfterSwipe("form", disabled = false) < 100f)

    @Test
    fun scrollDisabledKeepsAFormStill() = assertTrue(placeAfterSwipe("form", disabled = true) > 100f)

    @Test
    fun scrollDisabledKeepsAListStill() = assertTrue(placeAfterSwipe("list", disabled = true) > 30f)

    @Test
    fun emptyRoomOfAStackLetsTouchesThrough() {
        val store = TepStore()
        val bridge = RecordingBridge()
        store.applyMutationBatchJson(
            """
            {
              "abiVersion": 1,
              "mutations": [
                { "op": "create", "handle": 1, "widget": { "kind": "zStack", "width": 200.0, "height": 200.0, "accessibilityIdentifier": "both" } },
                { "op": "create", "handle": 2, "widget": { "kind": "group", "gestureKind": "tap", "doubleValue": 1.0 } },
                { "op": "create", "handle": 3, "widget": { "kind": "color", "width": 200.0, "height": 200.0 } },
                { "op": "create", "handle": 4, "widget": { "kind": "vStack", "width": 200.0, "height": 200.0 } },
                { "op": "create", "handle": 5, "widget": { "kind": "spacer" } },
                { "op": "create", "handle": 6, "widget": { "kind": "text", "text": "in front" } },
                { "op": "setChildren", "handle": 2, "children": [3] },
                { "op": "setChildren", "handle": 4, "children": [5, 6] },
                { "op": "setChildren", "handle": 1, "children": [2, 4] },
                { "op": "setRoot", "handle": 1 }
              ]
            }
            """.trimIndent(),
        )
        composeRule.setContent { MaterialTheme { TepComposeHost(store = store, bridge = bridge) } }
        composeRule.waitForIdle()
        composeRule.onNodeWithTag("both").performTouchInput { click(Offset(width / 2f, height / 2f - 60f)) }
        composeRule.waitForIdle()
        assertEquals("the tap goes to what is behind the spacer", listOf(2L), bridge.clickPlaces.map { it.first })
    }

    @Test
    fun viewThatFitsReportsTheOfferedWidthAlsoInsideIntrinsicSizes() {
        val store = TepStore()
        val bridge = RecordingBridge()
        store.applyMutationBatchJson(
            """
            {
              "abiVersion": 1,
              "mutations": [
                { "op": "create", "handle": 1, "widget": { "kind": "group", "gestureKind": "proposal", "accessibilityIdentifier": "fits" } },
                { "op": "create", "handle": 2, "widget": { "kind": "color", "width": 80.0, "height": 20.0 } },
                { "op": "setChildren", "handle": 1, "children": [2] },
                { "op": "setRoot", "handle": 1 }
              ]
            }
            """.trimIndent(),
        )
        composeRule.setContent {
            MaterialTheme {
                // As in a menu, which is as wide as its widest item.
                Box(Modifier.width(300.dp)) {
                    Box(Modifier.width(androidx.compose.foundation.layout.IntrinsicSize.Max)) {
                        TepRenderNode(1L, store, bridge)
                    }
                    TepRenderNode(1L, store, bridge)
                }
            }
        }
        composeRule.waitForIdle()
        val widths = bridge.sizeChanges.filter { it.first == 1L }.map { it.second }
        assertTrue("80 dp from the intrinsic size and all 300 dp beside it, got $widths", 80.0 in widths && 300.0 in widths)
    }

    @Test
    @Config(sdk = [34], qualifiers = "w1080dp-h720dp-mdpi")
    fun customLayoutHoistsSlotOffsetAndPreservesClickHitTesting() {
        val store = TepStore()
        val bridge = RecordingBridge()
        store.applyMutationBatchJson(
            """
            {
              "abiVersion": 1,
              "mutations": [
                { "op": "create", "handle": 1, "widget": { "kind": "zStack", "gestureKind": "geometry", "alignment": "top_leading", "width": 700.0, "height": 260.0, "accessibilityIdentifier": "layout.root" } },
                { "op": "create", "handle": 2, "widget": { "kind": "group", "gestureKind": "geometry", "width": 300.0, "frameHorizontalAlignment": "leading", "frameVerticalAlignment": "top" } },
                { "op": "create", "handle": 3, "widget": { "kind": "vStack", "horizontalAlignment": "leading", "offsetX": 20.0, "offsetY": 20.0 } },
                { "op": "create", "handle": 4, "widget": { "kind": "button", "buttonStyle": "plain", "title": "Open Column 1", "accessibilityIdentifier": "col1.button" } },
                { "op": "setChildren", "handle": 3, "children": [4] },
                { "op": "setChildren", "handle": 2, "children": [3] },
                { "op": "create", "handle": 5, "widget": { "kind": "group", "gestureKind": "geometry", "width": 300.0, "frameHorizontalAlignment": "leading", "frameVerticalAlignment": "top" } },
                { "op": "create", "handle": 6, "widget": { "kind": "vStack", "horizontalAlignment": "leading", "offsetX": 340.0, "offsetY": 20.0 } },
                { "op": "create", "handle": 7, "widget": { "kind": "button", "buttonStyle": "plain", "title": "Open Column 2", "accessibilityIdentifier": "col2.button" } },
                { "op": "setChildren", "handle": 6, "children": [7] },
                { "op": "setChildren", "handle": 5, "children": [6] },
                { "op": "setChildren", "handle": 1, "children": [2, 5] },
                { "op": "setRoot", "handle": 1 }
              ]
            }
            """.trimIndent(),
        )

        composeRule.setContent {
            MaterialTheme(colorScheme = darkColorScheme()) {
                TepComposeHost(store = store, bridge = bridge)
            }
        }
        composeRule.waitForIdle()

        val rootBounds = composeRule.onNodeWithTag("layout.root").getUnclippedBoundsInRoot()
        val col1Bounds = composeRule.onNodeWithTag("col1.button").getUnclippedBoundsInRoot()
        val col2Bounds = composeRule.onNodeWithTag("col2.button").getUnclippedBoundsInRoot()
        val col1RelX = (col1Bounds.left - rootBounds.left).value
        val col2RelX = (col2Bounds.left - rootBounds.left).value
        assertTrue(
            "Column 1 button should be placed near relative x=20dp (not double-offset), got relX=$col1RelX",
            abs(col1RelX - 20f) <= 4f,
        )
        assertTrue(
            "Column 2 button should be placed near relative x=340dp (not double-offset), got relX=$col2RelX",
            abs(col2RelX - 340f) <= 4f,
        )

        composeRule.onNodeWithTag("col1.button").assertIsDisplayed().performClick()
        composeRule.onNodeWithTag("col2.button").assertIsDisplayed().performClick()
        composeRule.waitForIdle()
        assertTrue("Column 1 button tap must dispatch onClick", bridge.clicks.contains(4L))
        assertTrue("Column 2 button tap must dispatch onClick", bridge.clicks.contains(7L))
    }

    @Test
    @Config(sdk = [34], qualifiers = "w1080dp-h720dp-mdpi")
    fun menuExtractsLabelChildrenAndCustomLabelSubmenu() {
        val store = TepStore()
        val bridge = RecordingBridge()
        store.applyMutationBatchJson(
            """
            {
              "abiVersion": 1,
              "mutations": [
                { "op": "create", "handle": 1, "widget": { "kind": "menu", "title": "More", "accessibilityIdentifier": "menu.root" } },
                { "op": "create", "handle": 2, "widget": { "kind": "button" } },
                { "op": "create", "handle": 3, "widget": { "kind": "label", "title": "Preferences", "systemImage": "gearshape" } },
                { "op": "setChildren", "handle": 2, "children": [3] },
                { "op": "create", "handle": 4, "widget": { "kind": "menu" } },
                { "op": "create", "handle": 5, "widget": { "kind": "button", "title": "Dark Mode" } },
                { "op": "create", "handle": 6, "widget": { "kind": "label", "title": "Appearance", "systemImage": "paintbrush" } },
                { "op": "setChildren", "handle": 4, "children": [5, 6] },
                { "op": "setChildren", "handle": 1, "children": [2, 4] },
                { "op": "setRoot", "handle": 1 }
              ]
            }
            """.trimIndent(),
        )

        composeRule.setContent {
            MaterialTheme(colorScheme = darkColorScheme()) {
                TepComposeHost(store = store, bridge = bridge)
            }
        }
        composeRule.waitForIdle()

        composeRule.onNodeWithText("More").assertIsDisplayed().performClick()
        composeRule.waitForIdle()

        composeRule.onNodeWithText("Preferences").assertIsDisplayed()
        composeRule.onNodeWithText("Appearance").assertIsDisplayed().performClick()
        composeRule.waitForIdle()
        composeRule.onNodeWithText("Dark Mode").assertIsDisplayed()
        composeRule.onNodeWithText("Preferences").performClick()
        composeRule.waitForIdle()
        assertTrue("Clicking Label-backed Menu button should fire onClick", bridge.clicks.contains(2L))
    }

    @Test
    @Config(sdk = [34], qualifiers = "w420dp-h720dp-mdpi")
    fun hStackKeepsTrailingControlsVisibleWithWrappedTextFieldAndLeadingMenu() {
        val store = TepStore()
        val bridge = RecordingBridge()
        store.applyMutationBatchJson(
            """
            {
              "abiVersion": 1,
              "mutations": [
                { "op": "create", "handle": 1, "widget": { "kind": "vStack", "spacing": 12.0, "horizontalAlignment": "leading", "fillMaxWidth": true } },
                { "op": "create", "handle": 2, "widget": { "kind": "hStack", "spacing": 8.0, "fillMaxWidth": true } },
                { "op": "create", "handle": 3, "widget": { "kind": "popover" } },
                { "op": "create", "handle": 4, "widget": { "kind": "textField", "placeholder": "Search query" } },
                { "op": "setChildren", "handle": 3, "children": [4] },
                { "op": "create", "handle": 5, "widget": { "kind": "button", "title": "Analyze", "accessibilityIdentifier": "btn.analyze" } },
                { "op": "setChildren", "handle": 2, "children": [3, 5] },
                { "op": "create", "handle": 6, "widget": { "kind": "hStack", "spacing": 8.0, "fillMaxWidth": true } },
                { "op": "create", "handle": 7, "widget": { "kind": "menu", "title": "Very Long Primary Selection Label That Would Crowd Trailing Button" } },
                { "op": "create", "handle": 8, "widget": { "kind": "spacer" } },
                { "op": "create", "handle": 9, "widget": { "kind": "button", "title": "Options…", "accessibilityIdentifier": "btn.options" } },
                { "op": "setChildren", "handle": 6, "children": [7, 8, 9] },
                { "op": "setChildren", "handle": 1, "children": [2, 6] },
                { "op": "setRoot", "handle": 1 }
              ]
            }
            """.trimIndent(),
        )

        composeRule.setContent {
            MaterialTheme(colorScheme = darkColorScheme()) {
                TepComposeHost(store = store, bridge = bridge)
            }
        }
        composeRule.waitForIdle()

        val analyzeBounds = composeRule.onNodeWithTag("btn.analyze").getUnclippedBoundsInRoot()
        val analyzeWidth = (analyzeBounds.right - analyzeBounds.left).value
        assertTrue("Trailing Analyze button beside popover-wrapped TextField must stay wide, got $analyzeWidth", analyzeWidth >= 56f)

        val optionsBounds = composeRule.onNodeWithTag("btn.options").getUnclippedBoundsInRoot()
        val optionsWidth = (optionsBounds.right - optionsBounds.left).value
        val optionsHeight = (optionsBounds.bottom - optionsBounds.top).value
        assertTrue("Trailing Options button after leading Menu + Spacer must stay full width, got $optionsWidth", optionsWidth >= 54f)
        assertTrue("Trailing Options button must not wrap tall vertically, got $optionsHeight", optionsHeight <= 56f)
    }

    @Test
    @Config(sdk = [34], qualifiers = "w600dp-h400dp-mdpi")
    fun zStackSizedByFirstPlacesPrimaryAtLeadingOrigin() {
        val store = TepStore()
        val bridge = RecordingBridge()
        store.applyMutationBatchJson(
            """
            {
              "abiVersion": 1,
              "mutations": [
                { "op": "create", "handle": 1, "widget": { "kind": "zStack", "alignment": "trailing", "stackSizedBy": "first", "fillMaxWidth": true, "accessibilityIdentifier": "zstack.overlay" } },
                { "op": "create", "handle": 2, "widget": { "kind": "hStack", "spacing": 8.0, "accessibilityIdentifier": "primary.row" } },
                { "op": "create", "handle": 3, "widget": { "kind": "text", "text": "Tab One", "lineLimit": 1 } },
                { "op": "create", "handle": 4, "widget": { "kind": "text", "text": "Tab Two", "lineLimit": 1 } },
                { "op": "setChildren", "handle": 2, "children": [3, 4] },
                { "op": "create", "handle": 5, "widget": { "kind": "text", "text": "Badge", "accessibilityIdentifier": "overlay.badge" } },
                { "op": "setChildren", "handle": 1, "children": [2, 5] },
                { "op": "setRoot", "handle": 1 }
              ]
            }
            """.trimIndent(),
        )

        composeRule.setContent {
            MaterialTheme(colorScheme = darkColorScheme()) {
                TepComposeHost(store = store, bridge = bridge)
            }
        }
        composeRule.waitForIdle()

        val rootBounds = composeRule.onNodeWithTag("zstack.overlay").getUnclippedBoundsInRoot()
        val primaryBounds = composeRule.onNodeWithTag("primary.row").getUnclippedBoundsInRoot()
        val badgeBounds = composeRule.onNodeWithTag("overlay.badge").getUnclippedBoundsInRoot()

        assertTrue(
            "Primary child of stackSizedBy=first overlay must stay at leading origin (0dp), got ${(primaryBounds.left - rootBounds.left).value}",
            abs((primaryBounds.left - rootBounds.left).value) <= 4f,
        )
        assertTrue(
            "Trailing overlay badge must stay near trailing edge, got badgeRight=${badgeBounds.right.value} rootRight=${rootBounds.right.value}",
            badgeBounds.left.value > primaryBounds.left.value,
        )
    }

    // MARK: - scrollTo

    /** 60 rows in a 400dp tall window; in the scroll view they are 40dp each, with 36dp of text. */
    private fun scrollFixture(kind: String, extra: String = ""): TepStore {
        val store = TepStore()
        val rows = (100L until 160L).toList()
        val content = if (kind == "list") rows else listOf(2L)
        store.applyMutationBatchJson(
            """{ "abiVersion": 1, "mutations": [
              { "op": "create", "handle": 1, "widget": { "kind": "$kind", "scrollAxes": "vertical"$extra } },
              { "op": "create", "handle": 2, "widget": { "kind": "vStack", "spacing": 0.0 } },
              ${rows.joinToString(",") { """{ "op": "create", "handle": $it, "widget": { "kind": "text", "text": "row $it", "height": 40.0 } }""" }},
              { "op": "setChildren", "handle": 2, "children": [${if (kind == "list") "" else rows.joinToString()}] },
              { "op": "setChildren", "handle": 1, "children": [${content.joinToString()}] },
              { "op": "setRoot", "handle": 1 } ] }""",
        )
        composeRule.setContent {
            Box(Modifier.size(300.dp, 400.dp)) { TepComposeHost(store = store, bridge = RecordingBridge()) }
        }
        composeRule.waitForIdle()
        return store
    }

    private fun TepStore.scrollTo(handle: Long, anchorY: Double? = null, before: String = "") {
        val anchor = anchorY?.let { """, "anchorX": 0.5, "anchorY": $it""" } ?: ""
        composeRule.runOnIdle {
            applyMutationBatchJson(
                """{ "abiVersion": 1, "mutations": [ $before { "op": "scrollIntoView", "handle": $handle$anchor } ] }""",
            )
        }
        composeRule.waitForIdle()
    }

    private fun rowBounds(handle: Long) = composeRule.onNodeWithText("row $handle").getUnclippedBoundsInRoot()

    @Test
    fun listRowsAreAsHighAsAsked() {
        scrollFixture("list", """, "minListRowHeight": 90.0""")
        // Plain rows are 4 dp apart.
        assertEquals(94f, rowBounds(101).top.value - rowBounds(100).top.value, 1.5f)
    }

    @Test
    fun scrollViewScrollsToAnchorsAndAsLittleAsItTakes() {
        val store = scrollFixture("scrollView")
        store.scrollTo(130, 0.0)
        assertEquals(0f, rowBounds(130).top.value, 2.5f)
        store.scrollTo(131)
        assertEquals("already visible", 0f, rowBounds(130).top.value, 2.5f)
        store.scrollTo(130, 1.0)
        assertEquals(400f, rowBounds(130).bottom.value, 2.5f)
        store.scrollTo(110)
        assertEquals(0f, rowBounds(110).top.value, 2.5f)
        // A row made in the same batch.
        store.scrollTo(
            500, 1.0,
            """{ "op": "create", "handle": 500, "widget": { "kind": "text", "text": "row 500", "height": 40.0 } },
               { "op": "setChildren", "handle": 2, "children": [${(100L until 160L).joinToString()}, 500] },""",
        )
        assertEquals(400f, rowBounds(500).bottom.value, 2.5f)
    }

    @Test
    fun scrollViewStaysAtItsAnchorUntilScrolledAway() = staysAtItsAnchor("scrollView", rows = 2, padding = 2.5f)

    @Test
    fun listStaysAtItsAnchorUntilScrolledAway() = staysAtItsAnchor("list", rows = 1, padding = 24f)

    private fun staysAtItsAnchor(kind: String, rows: Int, padding: Float) {
        val store = scrollFixture(kind, """, "scrollAnchorX": 0.5, "scrollAnchorY": 1.0""")
        assertEquals("starts at the bottom", 400f, rowBounds(159).bottom.value, padding)
        fun add(row: Long) {
            composeRule.runOnIdle {
                store.applyMutationBatchJson(
                    """{ "abiVersion": 1, "mutations": [
                      { "op": "create", "handle": $row, "widget": { "kind": "text", "text": "row $row", "height": 40.0 } },
                      { "op": "setChildren", "handle": $rows, "children": [${(100L..row).joinToString()}] } ] }""",
                )
            }
            composeRule.waitForIdle()
        }
        add(160)
        assertEquals("follows what is added", 400f, rowBounds(160).bottom.value, padding)
        store.scrollTo(110, 0.0)
        add(161)
        assertEquals("stays where it was scrolled to", 0f, rowBounds(110).top.value, padding)
        store.scrollTo(161, 1.0)
        add(162)
        assertEquals("follows again at the bottom", 400f, rowBounds(162).bottom.value, padding)
    }

    @Test
    fun listComposesAndShowsFarRows() {
        val store = scrollFixture("list")
        composeRule.onNodeWithText("row 150").assertDoesNotExist()
        store.scrollTo(150)
        assertTrue(rowBounds(150).top.value >= 0f && rowBounds(150).bottom.value <= 401f)
        assertTrue("came in from below", rowBounds(150).top.value > 200f)
        store.scrollTo(120, 0.5)
        val middle = (rowBounds(120).top.value + rowBounds(120).bottom.value) / 2
        assertEquals(200f, middle, 2f)
        store.scrollTo(100, 0.0)
        assertTrue(rowBounds(100).top.value >= 0f)
        store.scrollTo(159, 1.0)
        assertTrue(rowBounds(159).bottom.value <= 401f)
    }

    private fun clicksOnOverlap(frontAllowsHits: Boolean): List<Long> {
        val store = TepStore()
        val hits = if (frontAllowsHits) "" else """, "allowsHitTesting": false"""
        store.applyMutationBatchJson(
            """{ "abiVersion": 1, "mutations": [
              { "op": "create", "handle": 1, "widget": { "kind": "zStack" } },
              { "op": "create", "handle": 2, "widget": { "kind": "group", "gestureKind": "tap" } },
              { "op": "create", "handle": 3, "widget": { "kind": "color", "width": 200.0, "height": 80.0 } },
              { "op": "create", "handle": 4, "widget": { "kind": "group", "gestureKind": "tap"$hits } },
              { "op": "create", "handle": 5, "widget": { "kind": "text", "text": "front", "width": 100.0, "height": 40.0$hits } },
              { "op": "setChildren", "handle": 2, "children": [3] },
              { "op": "setChildren", "handle": 4, "children": [5] },
              { "op": "setChildren", "handle": 1, "children": [2, 4] },
              { "op": "setRoot", "handle": 1 } ] }""",
        )
        val bridge = RecordingBridge()
        composeRule.setContent { TepComposeHost(store = store, bridge = bridge) }
        composeRule.onNodeWithText("front", useUnmergedTree = true).performTouchInput { click() }
        composeRule.waitForIdle()
        return bridge.clicks
    }

    @Test
    fun touchesGoToTheViewInFront() = assertEquals(listOf(4L), clicksOnOverlap(frontAllowsHits = true))

    @Test
    fun touchesPassThroughWithoutHitTesting() = assertEquals(listOf(2L), clicksOnOverlap(frontAllowsHits = false))

    @Test
    fun accessibilityTraitsAndCombinedElements() {
        val store = TepStore()
        store.applyMutationBatchJson(
            """{ "abiVersion": 1, "mutations": [
              { "op": "create", "handle": 1, "widget": { "kind": "vStack" } },
              { "op": "create", "handle": 2, "widget": { "kind": "text", "text": "Title", "accessibilityTraits": ["header", "selected"] } },
              { "op": "create", "handle": 3, "widget": { "kind": "vStack", "accessibilityChildren": "combine" } },
              { "op": "create", "handle": 4, "widget": { "kind": "text", "text": "One" } },
              { "op": "create", "handle": 5, "widget": { "kind": "text", "text": "Two" } },
              { "op": "create", "handle": 6, "widget": { "kind": "vStack", "accessibilityChildren": "ignore", "accessibilityLabel": "Summary" } },
              { "op": "create", "handle": 7, "widget": { "kind": "text", "text": "Detail" } },
              { "op": "setChildren", "handle": 3, "children": [4, 5] },
              { "op": "setChildren", "handle": 6, "children": [7] },
              { "op": "setChildren", "handle": 1, "children": [2, 3, 6] },
              { "op": "setRoot", "handle": 1 } ] }""",
        )
        composeRule.setContent { TepComposeHost(store = store, bridge = RecordingBridge()) }
        composeRule.onNodeWithText("Title").assert(isHeading()).assertIsSelected()
        val combined = composeRule.onNodeWithText("One").fetchSemanticsNode().config[SemanticsProperties.Text].map { it.text }
        assertEquals(listOf("One", "Two"), combined)
        composeRule.onNodeWithContentDescription("Summary").assertExists()
        composeRule.onNodeWithText("Detail").assertDoesNotExist()
    }

    @Test
    fun partOfAnAppCanHaveTheOtherDirection() {
        val store = TepStore()
        val rtl = """"layoutDirection": "rightToLeft""""
        store.applyMutationBatchJson(
            """{ "abiVersion": 1, "mutations": [
              { "op": "create", "handle": 1, "widget": { "kind": "vStack" } },
              { "op": "create", "handle": 2, "widget": { "kind": "hStack" } },
              { "op": "create", "handle": 3, "widget": { "kind": "text", "text": "A" } },
              { "op": "create", "handle": 4, "widget": { "kind": "text", "text": "B" } },
              { "op": "create", "handle": 5, "widget": { "kind": "hStack", $rtl } },
              { "op": "create", "handle": 6, "widget": { "kind": "text", "text": "C", $rtl } },
              { "op": "create", "handle": 7, "widget": { "kind": "text", "text": "D", $rtl, "accessibilitySortPriority": 3 } },
              { "op": "setChildren", "handle": 2, "children": [3, 4] },
              { "op": "setChildren", "handle": 5, "children": [6, 7] },
              { "op": "setChildren", "handle": 1, "children": [2, 5] },
              { "op": "setRoot", "handle": 1 } ] }""",
        )
        composeRule.setContent { TepComposeHost(store = store, bridge = RecordingBridge()) }
        fun left(text: String) = composeRule.onNodeWithText(text).getUnclippedBoundsInRoot().left
        assertTrue(left("A") < left("B"))
        assertTrue(left("D") < left("C"))
        assertEquals(-3f, composeRule.onNodeWithText("D").fetchSemanticsNode().config[SemanticsProperties.TraversalIndex])
    }

    @Test
    @Config(sdk = [34], qualifiers = "w360dp-h800dp-mdpi")
    fun sheetIsAsTallAsItsDetent() {
        val bounds = sheetBounds(""""detentHeights": [180]""")
        assertEquals(180f, (bounds.bottom - bounds.top).value, 1f)
    }

    @Test
    fun sheetInALargeWindowIsAsTallAsItsDetent() {
        val bounds = sheetBounds(""""detentHeights": [180]""")
        assertEquals(180f, (bounds.bottom - bounds.top).value, 1f)
    }

    @Test
    @Config(sdk = [34], qualifiers = "w360dp-h800dp-mdpi")
    fun sheetWithSeveralDetentsStartsHalfOpen() {
        // The drag handle is above the content.
        assertEquals(420f, sheetBounds(""""detentFractions": [0.5, 1.0]""").top.value, 40f)
    }

    private fun sheetBounds(detents: String): DpRect {
        val store = TepStore()
        store.applyMutationBatchJson(
            """{ "abiVersion": 1, "mutations": [
              { "op": "create", "handle": 1, "widget": { "kind": "sheet", "isPresented": true } },
              { "op": "create", "handle": 2, "widget": { "kind": "text", "text": "Base" } },
              { "op": "create", "handle": 3, "widget": { "kind": "vStack" } },
              { "op": "create", "handle": 4, "widget": { "kind": "text", "text": "Inside", $detents } },
              { "op": "setChildren", "handle": 3, "children": [4] },
              { "op": "setChildren", "handle": 1, "children": [2, 3] },
              { "op": "setRoot", "handle": 1 } ] }""",
        )
        composeRule.setContent { TepComposeHost(store = store, bridge = RecordingBridge()) }
        composeRule.waitForIdle()
        return composeRule.onNodeWithTag("tepui.sheet").getUnclippedBoundsInRoot()
    }

    @Test
    fun controlSizeChangesButtonHeights() {
        val sizes = listOf("mini", "small", "regular", "large", "extraLarge")
        val creates = sizes.mapIndexed { i, size ->
            """{ "op": "create", "handle": ${i + 2}, "widget": { "kind": "button", "title": "$size", "buttonStyle": "bordered", "controlSize": "$size", "accessibilityIdentifier": "$size" } }"""
        }.joinToString()
        val store = TepStore()
        store.applyMutationBatchJson(
            """{ "abiVersion": 1, "mutations": [ { "op": "create", "handle": 1, "widget": { "kind": "vStack" } }, $creates,
              { "op": "setChildren", "handle": 1, "children": [2, 3, 4, 5, 6] }, { "op": "setRoot", "handle": 1 } ] }""",
        )
        composeRule.setContent { TepComposeHost(store = store, bridge = RecordingBridge()) }
        val heights = sizes.map { size ->
            composeRule.onNodeWithTag(size).getUnclippedBoundsInRoot().let { (it.bottom - it.top).value }
        }
        assertEquals("$heights", listOf(28f, 32f), heights.take(2))
        // Robolectric's font is taller than a real one, so only the order of the rest is certain.
        assertTrue("$heights", heights[2] >= 40f && heights[3] >= heights[2] + 8f && heights[4] >= heights[3] + 8f)
    }

    @Test
    @GraphicsMode(GraphicsMode.Mode.NATIVE) // with real fonts
    fun textShrinksToFitDownToItsMinimum() {
        val store = TepStore()
        fun text(handle: Int, text: String, width: Int, minimum: Double) =
            """{ "op": "create", "handle": $handle, "widget": { "kind": "text", "text": "$text", "fontSize": 20, "lineLimit": 1, "width": $width, "minimumScaleFactor": $minimum } }"""
        store.applyMutationBatchJson(
            """{ "abiVersion": 1, "mutations": [ { "op": "create", "handle": 1, "widget": { "kind": "vStack" } },
              ${text(2, "Fits", 300, 0.5)}, ${text(3, "A little too long", 120, 0.5)}, ${text(4, "Much too long for the room it has", 60, 0.5)},
              { "op": "setChildren", "handle": 1, "children": [2, 3, 4] }, { "op": "setRoot", "handle": 1 } ] }""",
        )
        composeRule.setContent { TepComposeHost(store = store, bridge = RecordingBridge()) }
        composeRule.waitForIdle()
        val sizes = listOf("Fits", "A little too long", "Much too long for the room it has").map { text ->
            val results = mutableListOf<TextLayoutResult>()
            composeRule.onNodeWithText(text).fetchSemanticsNode().config[SemanticsActions.GetTextLayoutResult].action!!(results)
            results[0].layoutInput.style.fontSize.value to results[0].hasVisualOverflow
        }
        assertEquals("$sizes", 20f to false, sizes[0])
        assertTrue("$sizes", sizes[1].first > 10f && sizes[1].first < 20f && !sizes[1].second)
        assertEquals("$sizes", 10f to true, sizes[2])
    }

    private fun show(vararg mutations: String): Pair<TepStore, RecordingBridge> {
        val store = TepStore()
        val bridge = RecordingBridge()
        store.applyMutationBatchJson("""{ "abiVersion": 1, "mutations": [ ${mutations.joinToString()} ] }""")
        composeRule.setContent { TepComposeHost(store = store, bridge = bridge) }
        composeRule.waitForIdle()
        return store to bridge
    }

    private fun lockedSheet(locked: Boolean): RecordingBridge = show(
        """{ "op": "create", "handle": 1, "widget": { "kind": "sheet", "isPresented": true } }""",
        """{ "op": "create", "handle": 2, "widget": { "kind": "text", "text": "Base" } }""",
        """{ "op": "create", "handle": 3, "widget": { "kind": "text", "text": "Form", "interactiveDismissDisabled": $locked } }""",
        """{ "op": "setChildren", "handle": 1, "children": [2, 3] }""",
        """{ "op": "setRoot", "handle": 1 }""",
    ).second.also {
        composeRule.onNodeWithText("Form").assertExists()
        composeRule.onNodeWithTag("tepui.sheet").performTouchInput { swipeDown(startY = 0f, endY = 3000f, durationMillis = 100) }
        composeRule.waitForIdle()
    }

    @Test
    @Config(sdk = [34], qualifiers = "w360dp-h800dp-mdpi")
    fun aSwipeClosesASheet() {
        assertTrue(lockedSheet(false).clicks.contains(1L))
    }

    @Test
    @Config(sdk = [34], qualifiers = "w360dp-h800dp-mdpi")
    fun aSwipeDoesNotCloseALockedSheet() {
        assertFalse(lockedSheet(true).clicks.contains(1L))
        composeRule.onNodeWithText("Form").assertIsDisplayed()
    }

    @Test
    fun submitLabelSetsTheKeyboardActionAndStillSubmits() {
        val (_, bridge) = show(
            """{ "op": "create", "handle": 1, "widget": { "kind": "textField", "text": "abc", "submitLabel": "search", "textContentType": "emailAddress" } }""",
            """{ "op": "setRoot", "handle": 1 }""",
        )
        val field = composeRule.onNodeWithText("abc")
        assertEquals(ImeAction.Search, field.fetchSemanticsNode().config[SemanticsProperties.ImeAction])
        field.performImeAction()
        assertTrue(bridge.clicks.contains(1L))
    }

    @Test
    fun navigationBarCanBeHidden() {
        val (store, _) = show(
            """{ "op": "create", "handle": 1, "widget": { "kind": "navigationStack" } }""",
            """{ "op": "create", "handle": 2, "widget": { "kind": "text", "text": "Page", "navigationTitle": "Title", "navigationBarHidden": true } }""",
            """{ "op": "setChildren", "handle": 1, "children": [2] }""",
            """{ "op": "setRoot", "handle": 1 }""",
        )
        composeRule.onNodeWithText("Page").assertExists()
        composeRule.onNodeWithText("Title").assertDoesNotExist()
        store.applyMutationBatchJson(
            """{ "abiVersion": 1, "mutations": [ { "op": "update", "handle": 2, "widget": { "kind": "text", "text": "Page", "navigationTitle": "Title" } } ] }""",
        )
        composeRule.onNodeWithText("Title").assertExists()
    }

    @Test
    @Config(sdk = [34], qualifiers = "w360dp-h800dp-mdpi")
    fun aPageCanHaveALargeTitle() {
        fun page(large: Boolean) =
            """{ "kind": "text", "text": "Page", "navigationTitle": "Title", "hasLargeTitle": $large }"""
        val (store, _) = show(
            """{ "op": "create", "handle": 1, "widget": { "kind": "navigationStack" } }""",
            """{ "op": "create", "handle": 2, "widget": ${page(false)} }""",
            """{ "op": "setChildren", "handle": 1, "children": [2] }""",
            """{ "op": "setRoot", "handle": 1 }""",
        )
        fun top() = composeRule.onNodeWithText("Page").getUnclippedBoundsInRoot().top
        val inline = top()
        store.applyMutationBatchJson("""{ "abiVersion": 1, "mutations": [ { "op": "update", "handle": 2, "widget": ${page(true)} } ] }""")
        composeRule.onNodeWithText("Title").assertExists()
        assertTrue(top() > inline + 40.dp)
    }

    @Test
    fun rowsInASectionAreAsTallAsOtherRows() {
        fun text(handle: Int, text: String) =
            """{ "op": "create", "handle": $handle, "widget": { "kind": "text", "text": "$text" } }"""
        val (_, bridge) = show(
            """{ "op": "create", "handle": 1, "widget": { "kind": "list", "listStyle": "insetGrouped" } }""",
            """{ "op": "create", "handle": 2, "widget": { "kind": "section", "title": "Head", "sectionHasFooterView": true } }""",
            text(3, "One"), text(4, "Two"),
            """{ "op": "create", "handle": 5, "widget": { "kind": "button", "title": "Three" } }""",
            text(6, "Foot"), text(7, "Loose"),
            """{ "op": "setChildren", "handle": 2, "children": [3, 4, 5, 6] }""",
            """{ "op": "setChildren", "handle": 1, "children": [2, 7] }""",
            """{ "op": "setRoot", "handle": 1 }""",
        )
        fun top(text: String) = composeRule.onNodeWithText(text).getUnclippedBoundsInRoot().top.value
        val one = top("One")
        val two = top("Two")
        assertTrue("$one $two", two - one >= 48f)
        assertTrue(top("Head") < one && top("Three") - two >= 48f && top("Foot") > top("Three") && top("Loose") > top("Foot"))
        composeRule.onNodeWithText("Three").performClick()
        assertTrue(bridge.clicks.contains(5L))
    }

    @Test
    fun positionsAreReportedWhenAskedForAndWhileScrolling() {
        fun box(handle: Int, reports: Boolean) =
            """{ "op": "create", "handle": $handle, "widget": { "kind": "group", "gestureKind": "geometry", "height": 300, "width": 100, "reportsPosition": $reports } }"""
        val (_, bridge) = show(
            """{ "op": "create", "handle": 1, "widget": { "kind": "scrollView", "height": 400, "width": 200, "accessibilityIdentifier": "scroll" } }""",
            """{ "op": "create", "handle": 2, "widget": { "kind": "vStack", "spacing": 0 } }""",
            box(3, false), box(4, true), box(5, false),
            """{ "op": "setChildren", "handle": 2, "children": [3, 4, 5] }""",
            """{ "op": "setChildren", "handle": 1, "children": [2] }""",
            """{ "op": "setRoot", "handle": 1 }""",
        )
        assertEquals(setOf(4L), bridge.positions.keys)
        val before = bridge.positions.getValue(4).second
        composeRule.onNodeWithTag("scroll").performTouchInput { swipeUp(startY = 350f, endY = 150f, durationMillis = 400) }
        composeRule.waitForIdle()
        assertTrue("$before ${bridge.positions}", before - bridge.positions.getValue(4).second > 50)
    }

    private fun gestureBox(kind: String, value: Int, child: String = "") = arrayOf(
        """{ "op": "create", "handle": 1, "widget": { "kind": "vStack" } }""",
        """{ "op": "create", "handle": 2, "widget": { "kind": "group", "gestureKind": "$kind", "doubleValue": $value } }""",
        """{ "op": "create", "handle": 3, "widget": { "kind": "text", "text": "Target", "width": 100, "height": 100 } }""",
        """{ "op": "setChildren", "handle": 2, "children": [3] }""",
        """{ "op": "setChildren", "handle": 1, "children": [2] }""",
        """{ "op": "setRoot", "handle": 1 }""",
    )

    @Test
    @Config(sdk = [34], qualifiers = "w360dp-h800dp-xhdpi")
    fun tapsSayWhereTheyWereInDp() {
        val (_, bridge) = show(*gestureBox("tap", 1))
        composeRule.onNodeWithText("Target").performTouchInput { click(Offset(40f, 60f)) }
        composeRule.waitForIdle()
        assertEquals(listOf(Triple(2L, 20.0, 30.0)), bridge.clickPlaces)
    }

    @Test
    fun aRowWithAMenuIsStillSelectedByATapAndOpensItWhenHeld() {
        val (_, bridge) = show(
            """{ "op": "create", "handle": 1, "widget": { "kind": "list" } }""",
            """{ "op": "create", "handle": 2, "widget": { "kind": "contextMenu", "listRowIndex": 7 } }""",
            """{ "op": "create", "handle": 3, "widget": { "kind": "text", "text": "Row" } }""",
            """{ "op": "create", "handle": 4, "widget": { "kind": "button", "title": "Delete" } }""",
            """{ "op": "setChildren", "handle": 2, "children": [3, 4] }""",
            """{ "op": "create", "handle": 5, "widget": { "kind": "contextMenu", "gestureKind": "tap", "doubleValue": 1, "listRowIndex": 8 } }""",
            """{ "op": "create", "handle": 6, "widget": { "kind": "text", "text": "Opens" } }""",
            """{ "op": "setChildren", "handle": 5, "children": [6] }""",
            """{ "op": "setChildren", "handle": 1, "children": [2, 5] }""",
            """{ "op": "setRoot", "handle": 1 }""",
        )
        composeRule.onNodeWithText("Row").performTouchInput { click() }
        composeRule.waitForIdle()
        assertEquals(listOf(1L to 7), bridge.selectionChanges)
        composeRule.onNodeWithText("Delete").assertDoesNotExist()
        composeRule.onNodeWithText("Row").performTouchInput { longClick() }
        composeRule.waitForIdle()
        assertEquals("holding selects nothing", listOf(1L to 7), bridge.selectionChanges)
        composeRule.onNodeWithText("Delete").performClick()
        composeRule.onNodeWithText("Opens").performTouchInput { click() }
        composeRule.waitForIdle()
        assertEquals(listOf(4L, 5L), bridge.clicks)
    }

    @Test
    fun aDisabledFieldLosesTheFocusForGood() {
        // Without touch, as here, Android gives the focus to the first view when none has it. The device test sees to that.
        fun changes(bridge: RecordingBridge) = bridge.focusChanges.filter { it.first == 3L }
        fun held(more: String) = """{ "kind": "textField", "placeholder": "held", "text": "", "accessibilityIdentifier": "held", $more }"""
        val (store, bridge) = show(
            """{ "op": "create", "handle": 1, "widget": { "kind": "vStack" } }""",
            """{ "op": "create", "handle": 2, "widget": { "kind": "textField", "placeholder": "other", "text": "", "accessibilityIdentifier": "other" } }""",
            """{ "op": "create", "handle": 3, "widget": ${held(""""isFocused": false""")} }""",
            """{ "op": "setChildren", "handle": 1, "children": [2, 3] }""",
            """{ "op": "setRoot", "handle": 1 }""",
        )
        fun update(more: String) {
            store.applyMutationBatchJson("""{ "abiVersion": 1, "mutations": [ { "op": "update", "handle": 3, "widget": ${held(more)} } ] }""")
            composeRule.waitForIdle()
        }
        composeRule.onNodeWithTag("held", useUnmergedTree = true).performClick()
        update(""""isFocused": true""")
        assertEquals(listOf(3L to true), changes(bridge))
        update(""""isFocused": true, "isDisabled": true""")
        assertEquals(listOf(3L to true, 3L to false), changes(bridge))
        update(""""isFocused": false, "isDisabled": true""")
        update(""""isFocused": false""")
        assertEquals("it doesn't come back", listOf(3L to true, 3L to false), changes(bridge))
    }

    /** Two rows in a list; the content of each comes when it is asked for, as from the app. */
    private fun showFilledWhenOpened(): RecordingBridge {
        val (store, bridge) = show(
            """{ "op": "create", "handle": 1, "widget": { "kind": "list" } }""",
            """{ "op": "create", "handle": 2, "widget": { "kind": "contextMenu", "fillsWhenOpened": true } }""",
            """{ "op": "create", "handle": 3, "widget": { "kind": "text", "text": "Held" } }""",
            """{ "op": "setChildren", "handle": 2, "children": [3] }""",
            """{ "op": "create", "handle": 4, "widget": { "kind": "swipeActions", "subtitle": "trailing", "fillsWhenOpened": true } }""",
            """{ "op": "create", "handle": 5, "widget": { "kind": "text", "text": "Swiped" } }""",
            """{ "op": "setChildren", "handle": 4, "children": [5] }""",
            """{ "op": "setChildren", "handle": 1, "children": [2, 4] }""",
            """{ "op": "setRoot", "handle": 1 }""",
        )
        bridge.onBool = { handle, _ ->
            val (kind, title, base, button) = if (handle == 2L) listOf("contextMenu", "Copy", 3, 6) else listOf("swipeActions", "Toss", 5, 7)
            store.applyMutationBatchJson(
                """{ "abiVersion": 1, "mutations": [
                    { "op": "create", "handle": $button, "widget": { "kind": "button", "title": "$title" } },
                    { "op": "update", "handle": $handle, "widget": { "kind": "$kind", "subtitle": "trailing" } },
                    { "op": "setChildren", "handle": $handle, "children": [$base, $button] }
                ] }""",
            )
        }
        return bridge
    }

    @Test
    fun aMenuIsFilledWhenItOpens() {
        val bridge = showFilledWhenOpened()
        assertEquals(emptyList<Pair<Long, Boolean>>(), bridge.boolChanges)
        composeRule.onNodeWithText("Held").performTouchInput { longClick() }
        composeRule.waitForIdle()
        composeRule.onNodeWithText("Copy").performClick()
        composeRule.waitForIdle()
        composeRule.onNodeWithText("Held").performTouchInput { longClick() }
        composeRule.waitForIdle()
        composeRule.onNodeWithText("Copy").performClick()
        composeRule.waitForIdle()
        assertEquals(listOf(6L, 6L), bridge.clicks)
        assertEquals("asked for only once", listOf(2L to true), bridge.boolChanges)
    }

    @Test
    fun swipeActionsAreFilledWhenTheRowIsTouched() {
        val bridge = showFilledWhenOpened()
        val row = composeRule.onNodeWithText("Swiped")
        row.performTouchInput { down(center) }
        composeRule.waitForIdle() // the app answers between two movements
        row.performTouchInput {
            repeat(10) { moveBy(Offset(-width.toFloat(), 0f)) }
            up()
        }
        composeRule.waitForIdle()
        assertEquals(listOf(4L to true), bridge.boolChanges)
        assertEquals(listOf(7L), bridge.clicks)
        row.performTouchInput { swipe(center, center - Offset(2000f, 0f), durationMillis = 300) }
        composeRule.waitForIdle()
        assertEquals("a quick swipe acts once too", listOf(7L, 7L), bridge.clicks)
    }

    @Test
    fun negativeSpacingMakesViewsOverlap() {
        show(
            """{ "op": "create", "handle": 1, "widget": { "kind": "hStack", "spacing": -10 } }""",
            """{ "op": "create", "handle": 2, "widget": { "kind": "shape", "shapeKind": "rectangle", "width": 30, "height": 30, "accessibilityIdentifier": "one" } }""",
            """{ "op": "create", "handle": 3, "widget": { "kind": "shape", "shapeKind": "rectangle", "width": 30, "height": 30, "accessibilityIdentifier": "two" } }""",
            """{ "op": "setChildren", "handle": 1, "children": [2, 3] }""",
            """{ "op": "setRoot", "handle": 1 }""",
        )
        val one = composeRule.onNodeWithTag("one", useUnmergedTree = true).getUnclippedBoundsInRoot()
        val two = composeRule.onNodeWithTag("two", useUnmergedTree = true).getUnclippedBoundsInRoot()
        assertEquals(20f, (two.left - one.left).value, 0.6f)
    }

    @Test
    fun aDoubleTapNeedsTwoTaps() {
        val (_, bridge) = show(*gestureBox("tap", 2))
        composeRule.onNodeWithText("Target").performTouchInput { click() }
        composeRule.mainClock.advanceTimeBy(1000)
        composeRule.waitForIdle()
        assertTrue("${bridge.clicks}", bridge.clicks.isEmpty())
        composeRule.onNodeWithText("Target").performTouchInput { doubleClick() }
        composeRule.waitForIdle()
        assertEquals(listOf(2L), bridge.clicks)
    }

    @Test
    fun aSingleTapReachesTheTapAroundADoubleTap() {
        val (_, bridge) = show(
            """{ "op": "create", "handle": 1, "widget": { "kind": "group", "gestureKind": "tap", "doubleValue": 1 } }""",
            """{ "op": "create", "handle": 2, "widget": { "kind": "group", "gestureKind": "tap", "doubleValue": 2 } }""",
            """{ "op": "create", "handle": 3, "widget": { "kind": "text", "text": "Target" } }""",
            """{ "op": "setChildren", "handle": 2, "children": [3] }""",
            """{ "op": "setChildren", "handle": 1, "children": [2] }""",
            """{ "op": "setRoot", "handle": 1 }""",
        )
        composeRule.onNodeWithText("Target").performTouchInput { click() }
        composeRule.mainClock.advanceTimeBy(1000)
        composeRule.waitForIdle()
        assertEquals(listOf(1L), bridge.clicks)
        composeRule.onNodeWithText("Target").performTouchInput { doubleClick() }
        composeRule.mainClock.advanceTimeBy(1000)
        composeRule.waitForIdle()
        assertEquals(listOf(1L, 2L), bridge.clicks)
    }

    @Test
    @Config(sdk = [34], qualifiers = "w360dp-h800dp-xhdpi")
    fun dragsAreInDpAndZeroDistanceBeginsAtTouchDown() {
        val (_, bridge) = show(*gestureBox("drag", 0))
        composeRule.onNodeWithText("Target").performTouchInput { down(Offset(20f, 20f)) }
        composeRule.waitForIdle()
        val (phase, at) = bridge.drags.single()
        assertEquals("changed", phase)
        assertEquals(at.take(2), at.drop(2))
        composeRule.onNodeWithText("Target").performTouchInput { moveTo(Offset(80f, 20f)); up() }
        composeRule.waitForIdle()
        assertEquals("ended" to listOf(at[0], at[1], at[0] + 30, at[1]), bridge.drags.last())
    }

    @Test
    fun aScrollViewTakesADragThatBeganInsideIt() {
        val (_, bridge) = show(
            """{ "op": "create", "handle": 1, "widget": { "kind": "scrollView", "height": 200, "width": 200 } }""",
            """{ "op": "create", "handle": 2, "widget": { "kind": "vStack", "spacing": 0 } }""",
            """{ "op": "create", "handle": 3, "widget": { "kind": "group", "gestureKind": "drag", "doubleValue": 0 } }""",
            """{ "op": "create", "handle": 4, "widget": { "kind": "text", "text": "Target", "width": 200, "height": 900 } }""",
            """{ "op": "setChildren", "handle": 3, "children": [4] }""",
            """{ "op": "setChildren", "handle": 2, "children": [3] }""",
            """{ "op": "setChildren", "handle": 1, "children": [2] }""",
            """{ "op": "setRoot", "handle": 1 }""",
        )
        composeRule.onNodeWithText("Target").performTouchInput {
            down(Offset(50f, 150f))
            repeat(10) { moveBy(Offset(0f, -10f)) }
            up()
        }
        composeRule.waitForIdle()
        println("drags ${bridge.drags.map { it.first }}")
        assertEquals(1, bridge.drags.count { it.first != "changed" })
    }

    @OptIn(androidx.compose.ui.test.ExperimentalTestApi::class)
    @Test
    @Config(sdk = [34], qualifiers = "w360dp-h800dp-xhdpi")
    fun continuousHoverSaysWhereThePointerIs() {
        val (_, bridge) = show(*gestureBox("hover", 1))
        composeRule.onNodeWithText("Target").performMouseInput { moveTo(Offset(20f, 20f)); moveBy(Offset(10f, 0f)) }
        composeRule.waitForIdle()
        assertTrue("${bridge.hoverChanges}", bridge.hoverChanges.none { it == 2L to true })
        val (first, last) = bridge.hoverPlaces.first() to bridge.hoverPlaces.last()
        assertEquals(first.first + 5, last.first, 0.01)
        assertEquals(first.second, last.second, 0.01)
    }

    @Test
    fun pagesShowTheirDotsUnlessTheAppHidesThem() {
        fun tabs(dots: String) =
            """{ "kind": "tabView", "tabViewStyle": "page", "options": ["", ""], "selectedIndex": 0, "pageDots": "$dots" }"""
        val (store, _) = show(
            """{ "op": "create", "handle": 1, "widget": { "kind": "text", "text": "One" } }""",
            """{ "op": "create", "handle": 2, "widget": ${tabs("never")} }""",
            """{ "op": "setChildren", "handle": 2, "children": [1] }""",
            """{ "op": "setRoot", "handle": 2 }""",
        )
        composeRule.onNodeWithText("One").assertExists()
        composeRule.onNodeWithContentDescription("Page 2").assertDoesNotExist()
        for (dots in listOf("always", "background")) {
            composeRule.runOnIdle {
                store.applyMutationBatchJson("""{ "abiVersion": 1, "mutations": [ { "op": "update", "handle": 2, "widget": ${tabs(dots)} } ] }""")
            }
            composeRule.onNodeWithContentDescription("Page 2").assertExists()
        }
    }

    @Test
    fun aSidebarOfTabsHasTitlesActionsAndViewsAroundTheTabs() {
        show(
            """{ "op": "create", "handle": 1, "widget": { "kind": "text", "text": "Page" } }""",
            """{ "op": "create", "handle": 2, "widget": { "kind": "text", "text": "Above" } }""",
            """{ "op": "create", "handle": 3, "widget": { "kind": "text", "text": "Below" } }""",
            """{ "op": "create", "handle": 4, "widget": { "kind": "button", "title": "Add" } }""",
            """{ "op": "create", "handle": 5, "widget": { "kind": "tabView", "options": ["One", "Two"], "selectedIndex": 0,
                "prefersTabSidebar": true, "tabSections": ["", "Library"], "tabParts": ["header", "bottomBar", "actions:1"] } }""",
            """{ "op": "setChildren", "handle": 5, "children": [1, 2, 3, 4] }""",
            """{ "op": "setRoot", "handle": 5 }""",
        )
        val places = listOf("Above", "One", "Library", "Two", "Below").map { composeRule.onNodeWithText(it).fetchSemanticsNode().boundsInRoot }
        assertEquals(places.sortedBy { it.top }, places)
        val title = places[2]
        val add = composeRule.onNodeWithText("Add").fetchSemanticsNode().boundsInRoot
        assertTrue("$add $title", add.left > title.left && add.center.y in title.top - 12..title.bottom + 12)
        assertTrue(composeRule.onNodeWithText("Page").fetchSemanticsNode().boundsInRoot.left > add.right)
    }

    @Test
    @Config(sdk = [34], qualifiers = "w360dp-h800dp-mdpi")
    fun aSmallSearchFieldIsAButtonUntilItIsUsed() {
        val (_, bridge) = show(
            """{ "op": "create", "handle": 1, "widget": { "kind": "text", "text": "Results" } }""",
            """{ "op": "create", "handle": 2, "widget": { "kind": "searchBar", "text": "", "placeholder": "Find", "isSearchMinimized": true } }""",
            """{ "op": "setChildren", "handle": 2, "children": [1] }""",
            """{ "op": "setRoot", "handle": 2 }""",
        )
        composeRule.onNode(hasSetTextAction()).assertDoesNotExist()
        composeRule.onNodeWithContentDescription("Find").performClick()
        composeRule.onNode(hasSetTextAction()).assertIsFocused()
        composeRule.onNode(hasSetTextAction()).performTextInput("a")
        composeRule.waitForIdle()
        assertEquals("a", bridge.textChanges.last().second)
    }

    /// A button in a wrapper with a gesture that goes first.
    private fun buttonIn(gesture: String): RecordingBridge = show(
        """{ "op": "create", "handle": 1, "widget": { "kind": "button", "title": "Inside" } }""",
        """{ "op": "create", "handle": 2, "widget": { "kind": "group", $gesture, "gestureGoesFirst": true } }""",
        """{ "op": "setChildren", "handle": 2, "children": [1] }""",
        """{ "op": "setRoot", "handle": 2 }""",
    ).second

    @Test
    fun aTapOfHighPriorityTakesTheButtonsClick() {
        val bridge = buttonIn(""""gestureKind": "tap", "doubleValue": 1""")
        composeRule.onNodeWithText("Inside").performTouchInput { click() }
        composeRule.waitForIdle()
        assertEquals(1, bridge.clickPlaces.count { it.first == 2L })
        assertEquals(0, bridge.clicks.count { it == 1L })
    }

    @Test
    fun aDragOfHighPriorityLeavesTheClickToTheButton() {
        val bridge = buttonIn(""""gestureKind": "drag", "doubleValue": 10""")
        composeRule.onNodeWithText("Inside").performTouchInput { click() }
        composeRule.waitForIdle()
        assertEquals(1, bridge.clicks.count { it == 1L })
        composeRule.onNodeWithText("Inside").performTouchInput { down(center); moveBy(Offset(40f, 0f)); moveBy(Offset(-40f, 0f)); up() }
        composeRule.waitForIdle()
        assertEquals(1, bridge.clicks.count { it == 1L })
    }

    @Test
    fun aLongPressOfHighPriorityTakesTheTouchOnlyOnceItIsLong() {
        val bridge = buttonIn(""""gestureKind": "longPress"""")
        composeRule.onNodeWithText("Inside").performTouchInput { click() }
        composeRule.waitForIdle()
        assertEquals(1, bridge.clicks.count { it == 1L })
        composeRule.onNodeWithText("Inside").performTouchInput { longClick() }
        composeRule.waitForIdle()
        assertEquals(1, bridge.clicks.count { it == 1L })
        assertEquals(listOf(2L), bridge.longPresses)
    }

    @Test
    fun screenReadersGetTheActions() {
        val (_, bridge) = show(
            """{ "op": "create", "handle": 1, "widget": { "kind": "text", "text": "Row", "accessibilityActions": ["named:Delete", "default", "adjustable", "escape", "scroll"] } }""",
            """{ "op": "setRoot", "handle": 1 }""",
        )
        val row = composeRule.onNodeWithText("Row")
        val actions = row.fetchSemanticsNode().config[androidx.compose.ui.semantics.SemanticsActions.CustomActions]
        assertEquals(listOf("Delete"), actions.map { it.label })
        composeRule.runOnIdle { actions.single().action() }
        row.performSemanticsAction(androidx.compose.ui.semantics.SemanticsActions.OnClick)
        row.performSemanticsAction(androidx.compose.ui.semantics.SemanticsActions.SetProgress) { it(1f) }
        row.performSemanticsAction(androidx.compose.ui.semantics.SemanticsActions.SetProgress) { it(0f) }
        row.performSemanticsAction(androidx.compose.ui.semantics.SemanticsActions.Dismiss)
        row.performSemanticsAction(androidx.compose.ui.semantics.SemanticsActions.ScrollBy) { it(0f, 100f) }
        row.performSemanticsAction(androidx.compose.ui.semantics.SemanticsActions.ScrollBy) { it(0f, -100f) }
        assertEquals(
            listOf(0 to false, 1 to false, 2 to true, 2 to false, 3 to false, 4 to true, 4 to false), bridge.accessibilityActions,
        )
    }

    @Test
    fun aSoundPlaysAsOftenAsAskedAndTellsOfItsEnd() {
        val file = java.io.File.createTempFile("tone", ".wav")
        org.robolectric.shadows.ShadowMediaPlayer.addMediaInfo(
            org.robolectric.shadows.util.DataSource.toDataSource(file.path), org.robolectric.shadows.ShadowMediaPlayer.MediaInfo(100, 0),
        )
        val ends = mutableListOf<Pair<Long, Boolean>>()
        val bridge = object : TepEventBridge by RecordingBridge() {
            override fun onSoundFinished(id: Long, isWhole: Boolean) { ends += id to isWhole }
        }
        val store = TepStore()
        composeRule.setContent { TepComposeHost(store, bridge) }
        fun ask(id: Int, action: String, path: String, loops: Int = 0) = composeRule.runOnIdle {
            store.applyMutationBatchJson(
                """{ "abiVersion": 1, "mutations": [ { "op": "sound", "sound":
                    { "id": $id, "action": "$action", "path": "$path", "volume": 0.5, "loops": $loops, "position": 0 } } ] }""",
            )
        }
        val looper = org.robolectric.Shadows.shadowOf(android.os.Looper.getMainLooper())
        ask(1, "play", file.path, loops = 2)
        looper.idleFor(java.time.Duration.ofMillis(250))
        assertEquals(emptyList<Pair<Long, Boolean>>(), ends)
        looper.idleFor(java.time.Duration.ofMillis(500))
        assertEquals(listOf(1L to true), ends)

        ask(2, "play", file.path)
        ask(2, "stop", file.path)
        ask(3, "play", "/no/such/file")
        looper.idleFor(java.time.Duration.ofMillis(500))
        assertEquals(listOf(1L to true, 3L to false), ends)
    }

    @Test
    fun aFileThatAnotherAppOpensIsCopiedForTheApp() {
        val activity = (composeRule as androidx.compose.ui.test.junit4.AndroidComposeTestRule<*, *>).activity
        fun provide(authority: String, owner: String) = org.robolectric.Shadows.shadowOf(activity.packageManager).addOrUpdateProvider(
            android.content.pm.ProviderInfo().apply { this.authority = authority; packageName = owner; name = "$owner.Files" },
        )
        provide("org.mail.files", "org.mail")
        provide("own.files", activity.packageName)
        val mail = android.net.Uri.parse("content://org.mail.files/1")
        val own = android.net.Uri.parse("content://own.files/secret")
        for (uri in listOf(mail, own)) {
            org.robolectric.Shadows.shadowOf(activity.contentResolver).registerInputStream(uri, "Dear Ada".byteInputStream())
        }
        val received = java.util.concurrent.CopyOnWriteArrayList<Pair<Long, TepChosenFile>>()
        val bridge = object : TepEventBridge by RecordingBridge() {
            override fun onFilesChosen(id: Long, files: List<TepChosenFile>, error: String?) { files.forEach { received += id to it } }
        }
        composeRule.runOnIdle {
            openFromOtherApp(activity, own, bridge)
            openFromOtherApp(activity, mail, bridge)
        }
        composeRule.waitUntil(10_000) {
            org.robolectric.Shadows.shadowOf(android.os.Looper.getMainLooper()).idle()
            received.isNotEmpty()
        }
        val (id, file) = received.single()
        assertEquals(0L, id)
        assertEquals(mail.toString(), file.uri)
        assertEquals("Dear Ada", java.io.File(file.path).readText())
    }

    @Test
    fun theAppHearsWhatIsSetUpForAccessibility() {
        val activity = (composeRule as androidx.compose.ui.test.junit4.AndroidComposeTestRule<*, *>).activity
        val manager = activity.getSystemService(android.content.Context.ACCESSIBILITY_SERVICE) as android.view.accessibility.AccessibilityManager
        val told = mutableListOf<Int>()
        val bridge = object : TepEventBridge by RecordingBridge() {
            override fun setAccessibility(settings: Int) { told += settings }
        }
        composeRule.setContent { TepAccessibilitySettings(bridge) }
        composeRule.runOnIdle { org.robolectric.Shadows.shadowOf(manager).setTouchExplorationEnabled(true) }
        composeRule.runOnIdle {
            android.provider.Settings.Global.putFloat(activity.contentResolver, android.provider.Settings.Global.ANIMATOR_DURATION_SCALE, 0f)
        }
        composeRule.runOnIdle {
            android.provider.Settings.Secure.putInt(activity.contentResolver, "high_text_contrast_enabled", 1)
        }
        composeRule.runOnIdle { assertEquals(listOf(0, 1, 3, 7), told) }
    }

    @Test
    fun theScreenReadersFocusMovesAndIsReported() {
        val activity = (composeRule as androidx.compose.ui.test.junit4.AndroidComposeTestRule<*, *>).activity
        val manager = activity.getSystemService(android.content.Context.ACCESSIBILITY_SERVICE) as android.view.accessibility.AccessibilityManager
        fun turnOn(isOn: Boolean) = org.robolectric.Shadows.shadowOf(manager).run {
            // Compose wants a service that speaks, too.
            setEnabledAccessibilityServiceList(if (isOn) listOf(android.accessibilityservice.AccessibilityServiceInfo()) else emptyList())
            setTouchExplorationEnabled(isOn)
            setEnabled(isOn)
        }
        fun text(handle: Int, focus: Boolean) =
            """{ "op": "%s", "handle": $handle, "widget": { "kind": "text", "text": "text $handle", "accessibilityActions": ["focus:$focus"] } }"""
        val (store, bridge) = show(
            """{ "op": "create", "handle": 1, "widget": { "kind": "vStack" } }""",
            text(2, false).format("create"), text(3, false).format("create"),
            """{ "op": "setChildren", "handle": 1, "children": [2, 3] }""",
            """{ "op": "setRoot", "handle": 1 }""",
        )
        fun update(handle: Int, focus: Boolean) = composeRule.runOnIdle {
            store.applyMutationBatchJson("""{ "abiVersion": 1, "mutations": [ ${text(handle, focus).format("update")} ] }""")
        }
        // Nobody has the focus without a screen reader.
        update(2, true)
        composeRule.waitUntil(5000) { composeRule.waitForIdle(); bridge.accessibilityActions.isNotEmpty() }
        assertEquals(listOf(0 to false), bridge.accessibilityActions)
        update(2, false)
        turnOn(true)
        try {
            update(2, true)
            composeRule.waitUntil(5000) { composeRule.waitForIdle(); bridge.accessibilityActions.size == 2 }
            update(3, true)
            composeRule.waitUntil(5000) { composeRule.waitForIdle(); bridge.accessibilityActions.size == 4 }
            // The other lost it.
            assertEquals(0 to true, bridge.accessibilityActions[1])
            assertEquals(setOf(0 to false, 0 to true), bridge.accessibilityActions.drop(2).toSet())
        } finally {
            turnOn(false)
        }
    }

    private fun rows(first: Long, count: Int) = (first until first + count).map {
        """{ "op": "create", "handle": $it, "widget": { "kind": "text", "text": "row $it", "height": 40.0 } }"""
    }

    private fun children(handle: Long, children: Iterable<Long>) =
        """{ "op": "setChildren", "handle": $handle, "children": [${children.joinToString()}] }"""

    @Test
    fun scrollingViewsInsideAScrollViewDoNotCrash() {
        val (store, _) = show(
            """{ "op": "create", "handle": 1, "widget": { "kind": "scrollView", "scrollAxes": "vertical" } }""",
            """{ "op": "create", "handle": 2, "widget": { "kind": "vStack", "spacing": 0.0 } }""",
            """{ "op": "create", "handle": 3, "widget": { "kind": "list" } }""",
            """{ "op": "create", "handle": 4, "widget": { "kind": "scrollView", "scrollAxes": "vertical" } }""",
            """{ "op": "create", "handle": 5, "widget": { "kind": "text", "text": "Last" } }""",
            *rows(100, 5).toTypedArray(), *rows(200, 60).toTypedArray(),
            children(3, 100L until 105L), children(4, 200L until 260L),
            children(2, listOf(3L, 4L, 5L)), children(1, listOf(2L)),
            """{ "op": "setRoot", "handle": 1 }""",
        )
        composeRule.onNodeWithText("row 104").assertExists()
        // The inner scroll view is as tall as its content, as in SwiftUI.
        assertEquals(60 * 40f, rowBounds(259).bottom.value - rowBounds(200).top.value, 130f * 8)
        composeRule.runOnIdle {
            store.applyMutationBatchJson(
                """{ "abiVersion": 1, "mutations": [ ${rows(300, 900).joinToString()}, ${children(3, 300L until 1200L)} ] }""",
            )
        }
        composeRule.waitForIdle()
        composeRule.onNodeWithText("row 300").assertExists()
        composeRule.onNodeWithText("row 1100").assertDoesNotExist()
    }

    @Test
    fun aHorizontalScrollViewInsideAnotherDoesNotCrash() {
        show(
            """{ "op": "create", "handle": 1, "widget": { "kind": "scrollView", "scrollAxes": "horizontal" } }""",
            """{ "op": "create", "handle": 2, "widget": { "kind": "scrollView", "scrollAxes": "horizontal" } }""",
            *rows(100, 1).toTypedArray(), children(2, listOf(100L)), children(1, listOf(2L)),
            """{ "op": "setRoot", "handle": 1 }""",
        )
        composeRule.onNodeWithText("row 100").assertExists()
    }

    @Test
    fun aViewKeepsItsStateWhenAnotherIsPutBeforeIt() {
        val (store, _) = show(
            """{ "op": "create", "handle": 1, "widget": { "kind": "vStack", "spacing": 0.0 } }""",
            """{ "op": "create", "handle": 2, "widget": { "kind": "scrollView", "scrollAxes": "vertical", "height": 100.0 } }""",
            *rows(100, 30).toTypedArray(), children(2, 100L until 130L), children(1, listOf(2L)),
            """{ "op": "setRoot", "handle": 1 }""",
        )
        store.scrollTo(120, 0.0)
        val top = rowBounds(120).top.value
        composeRule.runOnIdle {
            store.applyMutationBatchJson(
                """{ "abiVersion": 1, "mutations": [ ${rows(50, 1).single()}, ${children(1, listOf(50L, 2L))} ] }""",
            )
        }
        composeRule.waitForIdle()
        assertEquals("still scrolled, 40 lower", 40f, rowBounds(120).top.value - top, 3f)
    }

    @Test
    fun aPageIsStillScrolledWhenComingBackToIt() {
        for (kind in listOf("scrollView", "list")) {
            val store = pages
            fun apply(vararg mutations: String) = composeRule.runOnIdle {
                store.applyMutationBatchJson("""{ "abiVersion": 1, "mutations": [ ${mutations.joinToString()} ] }""")
            }
            apply(
                """{ "op": "create", "handle": 1, "widget": { "kind": "navigationStack" } }""",
                """{ "op": "create", "handle": 2, "widget": { "kind": "$kind", "scrollAxes": "vertical" } }""",
                """{ "op": "create", "handle": 3, "widget": { "kind": "text", "text": "Pushed" } }""",
                *rows(100, 60).toTypedArray(), children(2, 100L until 160L), children(1, listOf(2L)),
                """{ "op": "setRoot", "handle": 1 }""",
            )
            if (kind == "scrollView") composeRule.setContent { MaterialTheme { TepComposeHost(store = store, bridge = RecordingBridge()) } }
            composeRule.waitForIdle()
            store.scrollTo(140, 0.0)
            val top = rowBounds(140).top.value
            apply(children(1, listOf(3L)))
            composeRule.onNodeWithText("Pushed").assertIsDisplayed()
            apply(children(1, listOf(2L)))
            composeRule.waitForIdle()
            assertEquals("$kind keeps its place", top, rowBounds(140).top.value, 1f)
            apply(*(listOf(1L, 2L, 3L) + (100L until 160L)).map { """{ "op": "destroy", "handle": $it }""" }.toTypedArray())
        }
    }

    private val pages = TepStore()

    @Test
    @GraphicsMode(GraphicsMode.Mode.NATIVE)
    fun textsOfCanvasesAreMeasured() {
        val app = androidx.test.core.app.ApplicationProvider.getApplicationContext<android.app.Application>()
        TepJniBridge.configureEnvironment(app)
        fun measured(text: String) = org.json.JSONObject(String(TepJniBridge.measureText(text.toByteArray())!!))
        val runs = """"runs": [{ "text": "one two ", "size": 20, "weight": 400 }, { "text": "thré 👋", "size": 30, "weight": 700, "isItalic": true }]"""
        val wide = measured("{ $runs }")
        val line = wide.getJSONArray("lines").getJSONObject(0)
        assertEquals(1, wide.getJSONArray("lines").length())
        assertEquals(15, line.getInt("end"))
        val edges = line.getJSONArray("edges")
        assertEquals(16, edges.length())
        assertEquals(wide.getDouble("width"), edges.getDouble(15), 1.0)
        assertTrue(edges.getDouble(3) < edges.getDouble(8))
        assertEquals(wide.getDouble("height"), line.getDouble("ascent") + line.getDouble("descent"), 1.0)
        val narrow = measured("""{ $runs, "width": ${wide.getDouble("width") * 0.6}, "alignment": 2 }""")
        assertTrue(narrow.getJSONArray("lines").length() >= 2)
        assertFalse(narrow.getBoolean("isTruncated"))
        val cut = measured("""{ $runs, "width": ${wide.getDouble("width") * 0.6}, "lineLimit": 1 }""")
        assertEquals(1, cut.getJSONArray("lines").length())
        assertTrue(cut.getBoolean("isTruncated"))
    }

    @Test
    fun textFromOtherAppsCanBeRead() {
        val app = androidx.test.core.app.ApplicationProvider.getApplicationContext<android.app.Application>()
        TepJniBridge.configureEnvironment(app)
        val clipboard = app.getSystemService(android.content.ClipboardManager::class.java)
        clipboard.setPrimaryClip(android.content.ClipData.newPlainText(null, "héllo 👋"))
        assertEquals("", TepJniBridge.readClipboard(1))
        assertEquals("héllo 👋", TepJniBridge.readClipboard(0))
        clipboard.setPrimaryClip(android.content.ClipData("", arrayOf("image/png"), android.content.ClipData.Item(android.net.Uri.EMPTY)))
        assertNull(TepJniBridge.readClipboard(1))
        clipboard.clearPrimaryClip()
        assertNull(TepJniBridge.readClipboard(0))
    }

    @Test
    fun aSecretIsMarkedAndExpires() {
        val app = androidx.test.core.app.ApplicationProvider.getApplicationContext<android.app.Application>()
        val clipboard = app.getSystemService(android.content.ClipboardManager::class.java)
        fun later() = org.robolectric.shadows.ShadowLooper.idleMainLooper(2, java.util.concurrent.TimeUnit.SECONDS)
        TepHostCommand.CopyText("pin", isLocal = true).run(app)
        assertTrue(clipboard.primaryClipDescription!!.extras.getBoolean("android.content.extra.IS_SENSITIVE"))
        TepHostCommand.ExpireClipboard(1000).run(app)
        assertTrue(clipboard.hasPrimaryClip())
        later()
        assertFalse(clipboard.hasPrimaryClip())
        TepHostCommand.CopyText("pin", isLocal = true).run(app)
        TepHostCommand.ExpireClipboard(1000).run(app)
        TepHostCommand.CopyText("something else").run(app)
        later()
        assertEquals("something else", clipboard.primaryClip!!.getItemAt(0).text)
        assertNull(clipboard.primaryClipDescription!!.extras)
    }

    @Test
    fun imagesAreSharedThroughTheProvider() {
        val app = androidx.test.core.app.ApplicationProvider.getApplicationContext<android.app.Application>()
        TepJniBridge.configureEnvironment(app)
        val clipboard = app.getSystemService(android.content.ClipboardManager::class.java)
        val image = java.io.File(app.cacheDir, "tmp/tepui-clipboard/a.png").apply { parentFile!!.mkdirs(); writeBytes(byteArrayOf(1, 2, 3)) }
        for (text in listOf("words", "")) {
            TepHostCommand.CopyText(text, image.path).run(app)
            val description = clipboard.primaryClipDescription!!
            assertTrue(description.hasMimeType("image/png"))
            assertEquals(text.isNotEmpty(), description.hasMimeType("text/plain"))
            assertEquals(if (text.isEmpty()) null else text, TepJniBridge.readClipboard(0))
            assertEquals("", TepJniBridge.readClipboard(3))
            val copy = java.io.File(TepJniBridge.readClipboard(2)!!)
            assertFalse(copy.path == image.path)
            assertTrue(copy.readBytes().contentEquals(image.readBytes()))
        }
        // Other files of the app are not for the clipboard.
        val secret = java.io.File(app.filesDir, "secret.png").apply { writeBytes(byteArrayOf(4)) }
        assertNull(TepClipboardProvider.clip(app, secret.path, ""))
        fun offered(uri: String) = clipboard.setPrimaryClip(
            android.content.ClipData("", arrayOf("image/png"), android.content.ClipData.Item(android.net.Uri.parse(uri))),
        )
        offered("file://${secret.path}")
        assertNull(TepJniBridge.readClipboard(2))
        offered("content://nobody/1")
        assertNull(TepJniBridge.readClipboard(2))
        clipboard.clearPrimaryClip()
        assertNull(TepJniBridge.readClipboard(3))
    }

    @Test
    fun filesAreOpenedSavedAndWrittenBack() {
        val (store, bridge) = show(
            """{ "op": "create", "handle": 1, "widget": { "kind": "text", "text": "Files" } }""",
            """{ "op": "setRoot", "handle": 1 }""",
        )
        val activity = (composeRule as androidx.compose.ui.test.junit4.AndroidComposeTestRule<*, *>).activity
        val shadow = org.robolectric.Shadows.shadowOf(activity)
        val folder = java.io.File(activity.cacheDir, "theirs").apply { mkdirs() }
        fun ask(request: String) = composeRule.runOnIdle {
            store.applyMutationBatchJson("""{ "abiVersion": 1, "mutations": [ { "op": "requestFiles", "files": $request } ] }""")
        }
        fun answer(asked: android.content.Intent, result: Int, data: android.content.Intent?) {
            composeRule.runOnIdle { shadow.receiveResult(asked, result, data) }
        }
        fun chosen(count: Int): Triple<Long, List<TepChosenFile>, String?> {
            composeRule.waitUntil(5000) { composeRule.waitForIdle(); bridge.chosenFiles.size == count }
            return bridge.chosenFiles.last()
        }

        // Two files, of which the app gets copies.
        val theirs = listOf("a.txt", "b.txt").map { name -> java.io.File(folder, name).apply { writeText("in $name") } }
        ask("""{ "id": 1, "kind": "open", "mimeTypes": ["text/plain"], "suffixes": [], "allowsMultiple": true }""")
        val open = shadow.nextStartedActivityForResult.intent
        assertEquals(android.content.Intent.ACTION_OPEN_DOCUMENT, open.action)
        assertEquals(listOf("text/plain"), open.getStringArrayExtra(android.content.Intent.EXTRA_MIME_TYPES)!!.toList())
        assertTrue(open.getBooleanExtra(android.content.Intent.EXTRA_ALLOW_MULTIPLE, false))
        // One dialog at a time.
        ask("""{ "id": 2, "kind": "open", "mimeTypes": [], "suffixes": [], "allowsMultiple": false }""")
        assertEquals(2L, chosen(1).first)
        assertNotNull(bridge.chosenFiles.last().third)
        val clip = android.content.ClipData.newRawUri(null, android.net.Uri.fromFile(theirs[0]))
        clip.addItem(android.content.ClipData.Item(android.net.Uri.fromFile(theirs[1])))
        answer(open, android.app.Activity.RESULT_OK, android.content.Intent().apply { clipData = clip })
        val opened = chosen(2)
        assertEquals(1L to null, opened.first to opened.third)
        assertEquals(listOf("in a.txt", "in b.txt"), opened.second.map { java.io.File(it.path).readText() })
        assertFalse(opened.second.any { java.io.File(it.path) in theirs })

        // A shorter text leaves nothing of the longer one.
        java.io.File(opened.second[0].path).writeText("new")
        ask("""{ "id": 3, "kind": "write", "mimeTypes": [], "suffixes": [], "allowsMultiple": false,
            "path": "${opened.second[0].path}", "uri": "${opened.second[0].uri}" }""")
        assertEquals(3L to null, chosen(3).let { it.first to it.third })
        assertEquals("new", theirs[0].readText())

        // Cancelled, with a type that Android doesn't know: all files show.
        ask("""{ "id": 4, "kind": "open", "mimeTypes": ["text/plain"], "suffixes": ["tepuitest"], "allowsMultiple": false }""")
        val any = shadow.nextStartedActivityForResult.intent
        assertNull(any.getStringArrayExtra(android.content.Intent.EXTRA_MIME_TYPES))
        answer(any, android.app.Activity.RESULT_CANCELED, null)
        assertEquals(Triple(4L, emptyList<TepChosenFile>(), null), chosen(4))

        val ours = java.io.File(activity.cacheDir, "ours/file").apply { parentFile!!.mkdirs(); writeText("saved") }
        ask("""{ "id": 5, "kind": "save", "mimeTypes": ["text/plain"], "suffixes": ["txt"], "allowsMultiple": false,
            "name": "Notes.txt", "path": "${ours.path}" }""")
        val save = shadow.nextStartedActivityForResult.intent
        assertEquals(android.content.Intent.ACTION_CREATE_DOCUMENT, save.action)
        assertEquals("text/plain" to "Notes.txt", save.type to save.getStringExtra(android.content.Intent.EXTRA_TITLE))
        val place = java.io.File(folder, "place.txt").apply { writeText("") }
        answer(save, android.app.Activity.RESULT_OK, android.content.Intent().setData(android.net.Uri.fromFile(place)))
        val saved = chosen(5)
        assertEquals(5L to null, saved.first to saved.third)
        assertEquals("saved", place.readText())
        assertEquals("Notes.txt", java.io.File(saved.second.single().path).name)

        // The kinds with dialogs of their own.
        for ((request, action) in listOf(
            """"folder", "mimeTypes": []""" to android.content.Intent.ACTION_OPEN_DOCUMENT_TREE,
            """"photos", "mimeTypes": ["image/*"]""" to null,
        )) {
            val before = bridge.chosenFiles.size
            ask("""{ "id": 9, "kind": $request, "suffixes": [], "allowsMultiple": true }""")
            val asked = shadow.nextStartedActivityForResult.intent
            if (action != null) assertEquals(action, asked.action) else assertEquals("image/*", asked.type)
            answer(asked, android.app.Activity.RESULT_CANCELED, null)
            chosen(before + 1)
            composeRule.runOnIdle { bridge.chosenFiles.removeAt(before) }
        }

        ask("""{ "id": 6, "kind": "write", "mimeTypes": [], "suffixes": [], "allowsMultiple": false,
            "path": "${ours.path}", "uri": "content://nobody/1" }""")
        assertNotNull("a failure is told", chosen(6).third)
    }

    @Test
    fun linksAndCopiesReachTheSystem() {
        val app = androidx.test.core.app.ApplicationProvider.getApplicationContext<android.app.Application>()
        val (store, bridge) = show(
            """{ "op": "copyText", "text": "before anything is shown" }""",
            """{ "op": "create", "handle": 1, "widget": { "kind": "link", "title": "Site", "urlString": "https://example.com/a" } }""",
            """{ "op": "setRoot", "handle": 1 }""",
        )
        val clipboard = app.getSystemService(android.content.ClipboardManager::class.java)
        assertEquals("before anything is shown", clipboard.primaryClip!!.getItemAt(0).text)
        composeRule.onNodeWithText("Site").performClick()
        assertEquals(listOf(1L), bridge.clicks)
        composeRule.runOnIdle {
            store.applyMutationBatchJson(
                """{ "abiVersion": 1, "mutations": [ { "op": "openURL", "text": "https://example.com/a" }, { "op": "copyText", "text": "x" } ] }""",
            )
        }
        val started = org.robolectric.Shadows.shadowOf(app).nextStartedActivity
        assertEquals(android.content.Intent.ACTION_VIEW, started.action)
        assertEquals("https://example.com/a", started.dataString)
        assertEquals("x", clipboard.primaryClip!!.getItemAt(0).text)
        composeRule.runOnIdle {
            store.applyMutationBatchJson("""{ "abiVersion": 1, "mutations": [ { "op": "shareText", "text": "words" } ] }""")
        }
        val chooser = org.robolectric.Shadows.shadowOf(app).nextStartedActivity
        assertEquals(android.content.Intent.ACTION_CHOOSER, chooser.action)
        @Suppress("DEPRECATION")
        val sent = chooser.getParcelableExtra<android.content.Intent>(android.content.Intent.EXTRA_INTENT)!!
        assertEquals("words", sent.getStringExtra(android.content.Intent.EXTRA_TEXT))
    }

    @Test
    fun partsOfATextHaveTheirOwnStyleAndLinksInItOpen() {
        val (_, bridge) = show(
            """{ "op": "create", "handle": 1, "widget": { "kind": "text", "text": "a bold link", "textRuns": [
                { "text": "a " }, { "text": "bold ", "fontWeight": "bold", "foreground": { "r": 1, "g": 0, "b": 0, "a": 1 } },
                { "text": "link", "link": "https://example.com" } ] } }""",
            """{ "op": "setRoot", "handle": 1 }""",
        )
        val node = composeRule.onNodeWithText("a bold link").fetchSemanticsNode()
        val shown = node.config[androidx.compose.ui.semantics.SemanticsProperties.Text].single()
        val bold = shown.spanStyles.single { it.item.fontWeight == androidx.compose.ui.text.font.FontWeight.Bold }
        assertEquals("bold ", shown.text.substring(bold.start, bold.end))
        assertEquals(androidx.compose.ui.graphics.Color.Red, bold.item.color)
        val link = shown.getLinkAnnotations(0, shown.length).single()
        assertEquals("link", shown.text.substring(link.start, link.end))
        composeRule.runOnIdle { link.item.linkInteractionListener!!.onClick(link.item) }
        assertEquals(listOf(1L to "https://example.com"), bridge.textChanges)
    }

    @Test
    fun aBarShowsTheSubtitleOfItsPage() {
        show(
            """{ "op": "create", "handle": 1, "widget": { "kind": "navigationStack" } }""",
            """{ "op": "create", "handle": 2, "widget": { "kind": "text", "text": "page", "navigationTitle": "Title", "navigationSubtitle": "Below" } }""",
            """{ "op": "setChildren", "handle": 1, "children": [2] }""",
            """{ "op": "setRoot", "handle": 1 }""",
        )
        val title = composeRule.onNodeWithText("Title").getUnclippedBoundsInRoot()
        val subtitle = composeRule.onNodeWithText("Below").getUnclippedBoundsInRoot()
        assertTrue("$title $subtitle", subtitle.top >= title.bottom - 1.dp && abs((subtitle.left - title.left).value) < 1f)
        assertTrue(composeRule.onNodeWithText("page").getUnclippedBoundsInRoot().top >= subtitle.bottom)
    }

    @Test
    fun aFlingGoesOnePageOn() {
        assertEquals(0f, tepSnapPage(40f, 0f, 100, false))
        assertEquals(100f, tepSnapPage(60f, 0f, 100, false))
        assertEquals(100f, tepSnapPage(10f, 900f, 100, true))
        assertEquals(100f, tepSnapPage(190f, -900f, 100, true))
        assertEquals(7f, tepSnapPage(7f, 900f, 0, true))
    }

    @Test
    fun columnsShareTheRoomThatNarrowOnesLeave() {
        assertEquals(listOf(50, 100), tepShareWidth(listOf(50, 100), 300))
        assertEquals(listOf(50, 125, 125), tepShareWidth(listOf(50, null, null), 300))
        assertEquals(listOf(50, 150), tepShareWidth(listOf(50, 400), 200))
        assertEquals(listOf(0, 0), tepShareWidth(listOf(50, null), -10))
    }

    @Test
    fun aGridHasColumnsAsWideAsTheirWidestCell() {
        show(
            """{ "op": "create", "handle": 1, "widget": { "kind": "grid", "spacing": 0, "gridHorizontalSpacing": 10, "alignment": "center_leading" } }""",
            """{ "op": "create", "handle": 2, "widget": { "kind": "gridRow" } }""",
            """{ "op": "create", "handle": 3, "widget": { "kind": "color", "accessibilityIdentifier": "a", "width": 100, "height": 20 } }""",
            """{ "op": "create", "handle": 4, "widget": { "kind": "color", "accessibilityIdentifier": "b", "width": 40, "height": 20 } }""",
            """{ "op": "create", "handle": 5, "widget": { "kind": "gridRow" } }""",
            """{ "op": "create", "handle": 6, "widget": { "kind": "color", "accessibilityIdentifier": "c", "width": 20, "height": 20 } }""",
            """{ "op": "create", "handle": 7, "widget": { "kind": "color", "accessibilityIdentifier": "d", "width": 20, "height": 20, "gridColumnAlignment": "trailing" } }""",
            """{ "op": "create", "handle": 8, "widget": { "kind": "gridRow" } }""",
            """{ "op": "create", "handle": 9, "widget": { "kind": "color", "accessibilityIdentifier": "wide", "width": 30, "height": 20, "gridCellColumns": 2,
                "gridCellAnchorX": 1, "gridCellAnchorY": 0 } }""",
            """{ "op": "setChildren", "handle": 2, "children": [3, 4] }""",
            """{ "op": "setChildren", "handle": 5, "children": [6, 7] }""",
            """{ "op": "setChildren", "handle": 8, "children": [9] }""",
            """{ "op": "setChildren", "handle": 1, "children": [2, 5, 8] }""",
            """{ "op": "setRoot", "handle": 1 }""",
        )
        fun left(text: String) = composeRule.onNodeWithTag(text).getUnclippedBoundsInRoot().left.value
        val start = left("a")
        assertEquals(110f, left("b") - start, 1f)
        assertEquals(0f, left("c") - start, 1f)
        assertEquals("the end of the column", 130f, left("d") - start, 1f)
        assertEquals("the end of the grid", 120f, left("wide") - start, 1f)
    }

    @Test
    fun aLeavingViewTakesNoRoomInItsStack() {
        val (store, _) = show(
            """{ "op": "create", "handle": 1, "widget": { "kind": "vStack", "spacing": 0 } }""",
            """{ "op": "create", "handle": 2, "widget": { "kind": "text", "text": "leaving" } }""",
            """{ "op": "create", "handle": 3, "widget": { "kind": "text", "text": "stays" } }""",
            """{ "op": "setChildren", "handle": 1, "children": [2, 3] }""",
            """{ "op": "setRoot", "handle": 1 }""",
        )
        fun top(text: String) = composeRule.onNodeWithText(text).fetchSemanticsNode().positionInRoot.y
        val before = top("leaving")
        assertTrue(top("stays") > before)
        composeRule.runOnIdle {
            store.applyMutationBatchJson(
                """{ "abiVersion": 1, "mutations": [ { "op": "update", "handle": 2,
                    "widget": { "kind": "text", "text": "leaving", "collapses": "vertical" } } ] }""",
            )
        }
        composeRule.waitForIdle()
        assertEquals(before, top("stays"), 0.5f)
        composeRule.onNodeWithText("leaving").assertExists()
    }

    @Test
    @org.robolectric.annotation.GraphicsMode(org.robolectric.annotation.GraphicsMode.Mode.NATIVE)
    fun aLargeImageIsDecodedOffTheMainThreadAndKeepsItsPlace() {
        val noise = java.util.Random(1)
        val pixels = IntArray(300 * 300) { noise.nextInt() or (0xFF shl 24) }
        val bytes = java.io.ByteArrayOutputStream()
        android.graphics.Bitmap.createBitmap(pixels, 300, 300, android.graphics.Bitmap.Config.ARGB_8888)
            .compress(android.graphics.Bitmap.CompressFormat.PNG, 100, bytes)
        val data = android.util.Base64.encodeToString(bytes.toByteArray(), android.util.Base64.NO_WRAP)
        assertTrue(data.length > 100_000)
        show(
            """{ "op": "create", "handle": 1, "widget": { "kind": "vStack", "spacing": 0.0 } }""",
            """{ "op": "create", "handle": 2, "widget": { "kind": "image", "imageDataBase64": "$data",
                 "imagePointWidth": 150.0, "imagePointHeight": 150.0, "accessibilityLabel": "Noise" } }""",
            *rows(100, 1).toTypedArray(), children(1, listOf(2L, 100L)),
            """{ "op": "setRoot", "handle": 1 }""",
        )
        val top = rowBounds(100).top.value
        composeRule.waitUntil(5000) { composeRule.onAllNodesWithContentDescription("Noise").fetchSemanticsNodes().isNotEmpty() }
        assertEquals("nothing moves when it arrives", top, rowBounds(100).top.value, 0.5f)
        assertTrue(top >= 150f)
    }

    @Test
    @Config(sdk = [34], qualifiers = "w360dp-h800dp-mdpi")
    fun aPhoneShowsOneColumnOfASplitViewAtATime() {
        val store = TepStore()
        val bridge = RecordingBridge()
        store.applyMutationBatchJson(
            """{ "abiVersion": 1, "mutations": [
                { "op": "create", "handle": 1, "widget": { "kind": "navigationSplitView" } },
                { "op": "create", "handle": 2, "widget": { "kind": "text", "text": "Sidebar", "navigationTitle": "Folders" } },
                { "op": "create", "handle": 3, "widget": { "kind": "navigationStack", "canGoBack": true } },
                { "op": "create", "handle": 4, "widget": { "kind": "text", "text": "Content" } },
                { "op": "setChildren", "handle": 3, "children": [4] },
                { "op": "setChildren", "handle": 1, "children": [2, 3] },
                { "op": "setRoot", "handle": 1 } ] }""",
        )
        var dispatcher: androidx.activity.OnBackPressedDispatcher? = null
        composeRule.setContent {
            dispatcher = androidx.activity.compose.LocalOnBackPressedDispatcherOwner.current?.onBackPressedDispatcher
            MaterialTheme(colorScheme = lightColorScheme()) { TepComposeHost(store = store, bridge = bridge) }
        }
        fun back() {
            composeRule.runOnUiThread { dispatcher!!.onBackPressed() }
            composeRule.waitForIdle()
        }
        fun update(vararg mutations: String) {
            composeRule.runOnUiThread {
                store.applyMutationBatchJson("""{ "abiVersion": 1, "mutations": [ ${mutations.joinToString()} ] }""")
            }
            composeRule.waitForIdle()
        }
        composeRule.onNodeWithText("Folders").assertIsDisplayed()
        composeRule.onNodeWithText("Sidebar").assertIsDisplayed()
        composeRule.onNodeWithText("Content").assertDoesNotExist()
        composeRule.onNodeWithContentDescription("Back").assertDoesNotExist()

        update("""{ "op": "update", "handle": 1, "widget": { "kind": "navigationSplitView", "compactColumn": 1 } }""")
        composeRule.onNodeWithText("Content").assertIsDisplayed()
        composeRule.onNodeWithText("Sidebar").assertDoesNotExist()
        back()
        assertEquals("a page goes back first", listOf(3L), bridge.clicks)
        update("""{ "op": "update", "handle": 3, "widget": { "kind": "navigationStack" } }""")
        composeRule.onNodeWithContentDescription("Back").performClick()
        assertEquals("then the column, from the bar of its stack", listOf(3L, 1L), bridge.clicks)
        back()
        assertEquals(listOf(3L, 1L, 1L), bridge.clicks)
    }

    @Test
    fun aTapSelectsARowOfAList() {
        val store = TepStore()
        val bridge = RecordingBridge()
        store.applyMutationBatchJson(
            """{ "abiVersion": 1, "mutations": [
                { "op": "create", "handle": 1, "widget": { "kind": "list" } },
                { "op": "create", "handle": 2, "widget": { "kind": "text", "text": "Rose", "listRowIndex": 0 } },
                { "op": "create", "handle": 3, "widget": { "kind": "hStack", "listRowIndex": 1, "listRowIsSelected": true } },
                { "op": "create", "handle": 4, "widget": { "kind": "text", "text": "Fern" } },
                { "op": "create", "handle": 5, "widget": { "kind": "text", "text": "Fixed" } },
                { "op": "setChildren", "handle": 3, "children": [4] },
                { "op": "setChildren", "handle": 1, "children": [2, 3, 5] },
                { "op": "setRoot", "handle": 1 } ] }""",
        )
        composeRule.setContent {
            MaterialTheme(colorScheme = lightColorScheme()) { TepComposeHost(store = store, bridge = bridge) }
        }
        composeRule.onNodeWithText("Rose").performClick()
        composeRule.onNodeWithText("Fern").performClick()
        composeRule.onNodeWithText("Fixed").performClick()
        assertEquals(listOf(1L to 0, 1L to 1), bridge.selectionChanges)
        composeRule.onNodeWithText("Fern").assertIsSelected()
        composeRule.onNodeWithText("Rose").assertIsNotSelected()
    }

    @Test
    fun theScenePhaseFollowsTheActivity() {
        val phases = mutableListOf<TepScenePhase>()
        val bridge = object : TepEventBridge by RecordingBridge() {
            override fun setScenePhase(phase: TepScenePhase) { phases += phase }
        }
        val owner = object : androidx.lifecycle.LifecycleOwner {
            override val lifecycle = androidx.lifecycle.LifecycleRegistry(this)
        }
        fun move(state: androidx.lifecycle.Lifecycle.State) = composeRule.runOnUiThread { owner.lifecycle.currentState = state }
        move(androidx.lifecycle.Lifecycle.State.RESUMED)
        composeRule.setContent {
            androidx.compose.runtime.CompositionLocalProvider(
                androidx.lifecycle.compose.LocalLifecycleOwner provides owner,
            ) { TepComposeHost(store = TepStore(), bridge = bridge) }
        }
        composeRule.waitForIdle()
        assertEquals(TepScenePhase.ACTIVE, phases.last())
        phases.clear()
        move(androidx.lifecycle.Lifecycle.State.CREATED)
        move(androidx.lifecycle.Lifecycle.State.RESUMED)
        assertEquals(
            listOf(TepScenePhase.INACTIVE, TepScenePhase.BACKGROUND, TepScenePhase.INACTIVE, TepScenePhase.ACTIVE), phases,
        )
    }

    @Test
    fun sceneStateIsKeptForTheActivity() {
        val store = TepStore()
        fun apply(text: String) = store.applyMutationBatchJson(
            """{ "abiVersion": 1, "mutations": [ { "op": "sceneState", "text": "$text" } ] }""",
        )
        apply("kept")
        assertEquals("kept", store.sceneState)
        apply("")
        assertEquals(null, store.sceneState)
    }

    /** Lays out `widgets` in 300 x 200 dp and gives the size of a tagged one. */
    private fun sizeIn(widgets: String): (String) -> Pair<Float, Float> {
        val store = TepStore()
        store.applyMutationBatchJson("""{ "abiVersion": 1, "mutations": [ $widgets, { "op": "setRoot", "handle": 1 } ] }""")
        composeRule.setContent {
            MaterialTheme(colorScheme = lightColorScheme()) {
                Box(Modifier.size(300.dp, 200.dp)) { TepComposeHost(store = store, bridge = RecordingBridge()) }
            }
        }
        composeRule.waitForIdle()
        return { tag ->
            val bounds = composeRule.onNodeWithTag(tag).getUnclippedBoundsInRoot()
            (bounds.right - bounds.left).value to (bounds.bottom - bounds.top).value
        }
    }

    private fun widget(handle: Int, kind: String, children: List<Int> = emptyList(), more: String = ""): String =
        """{ "op": "create", "handle": $handle, "widget": { "kind": "$kind", "spacing": 0.0, "accessibilityIdentifier": "w$handle"$more } }""" +
            if (children.isEmpty()) "" else """, { "op": "setChildren", "handle": $handle, "children": $children }"""

    @Test
    fun colorsShareTheRoomOfTheirRowOrColumn() {
        val size = sizeIn(
            listOf(
                widget(3, "color"), widget(4, "color"), widget(2, "hStack", listOf(3, 4)),
                widget(5, "color", more = """, "height": 40.0"""), widget(1, "vStack", listOf(2, 5)),
            ).joinToString(),
        )
        for ((tag, width, height) in listOf(Triple("w3", 150f, 160f), Triple("w4", 150f, 160f), Triple("w5", 300f, 40f))) {
            val (w, h) = size(tag)
            assertTrue("$tag is $w x $h", abs(w - width) <= 1f && abs(h - height) <= 1f)
        }
    }

    @Test
    fun aRowOfColorsBehindAViewDoesNotSizeIt() {
        val size = sizeIn(
            listOf(
                widget(5, "color"), widget(6, "color"), widget(4, "hStack", listOf(5, 6)),
                widget(7, "text", more = """, "text": "front", "width": 100.0, "height": 50.0"""),
                widget(3, "zStack", listOf(4, 7), """, "stackSizedBy": "last""""), widget(1, "vStack", listOf(3)),
            ).joinToString(),
        )
        for ((tag, width) in listOf("w3" to 100f, "w5" to 50f, "w6" to 50f)) {
            val (w, h) = size(tag)
            assertTrue("$tag is $w x $h", abs(w - width) <= 1f && abs(h - 50f) <= 1f)
        }
    }

    @Test
    fun colorsInAScrollViewKeepASize() {
        val size = sizeIn(
            listOf(
                widget(4, "color"), widget(3, "color"), widget(2, "hStack", listOf(3, 4)),
                widget(1, "scrollView", listOf(2), """, "scrollAxes": "both""""),
            ).joinToString(),
        )
        val (w, h) = size("w3")
        assertTrue("$w x $h", w >= 10f && h >= 10f && w < 100f)
    }

    @Test
    fun aNativeViewGetsItsDataAndAnswers() {
        TepNativeViewRegistry.register("Place") { node, _, bridge ->
            Text("at ${node.nativeViewData["name"]}", Modifier.clickable { bridge.sendToSwift(node.handle, "tapped") })
        }
        val store = TepStore()
        val bridge = RecordingBridge()
        fun send(op: String, name: String, more: String = "") = store.applyMutationBatchJson(
            """{ "abiVersion": 1, "mutations": [ { "op": "$op", "handle": 1, "widget":
                { "kind": "nativeHost", "nativeViewType": "Place", "nativeViewData": { "name": "$name" } } } $more ] }""",
        )
        send("create", "Oslo", """, { "op": "setRoot", "handle": 1 }""")
        composeRule.setContent { MaterialTheme { TepComposeHost(store = store, bridge = bridge) } }
        composeRule.onNodeWithText("at Oslo").performClick()
        assertEquals(listOf(1L to "tapped"), bridge.textChanges.toList())
        composeRule.runOnIdle { send("update", "Lima") }
        composeRule.onNodeWithText("at Lima").assertIsDisplayed()
    }

    @Test
    fun cachedNamedBitmapUsesPluggableDecoderForFilePaths() {
        val context = androidx.test.core.app.ApplicationProvider.getApplicationContext<android.content.Context>()
        val tempFile = java.io.File.createTempFile("tepui-custom-vector", ".svg", context.cacheDir)
        tempFile.writeText("<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 8 8\"/>")
        TepImageDecoderRegistry.clear()
        try {
            var decodedBytesCount = 0
            TepImageDecoderRegistry.registerByteDecoder { bytes ->
                decodedBytesCount = bytes.size
                android.graphics.Bitmap.createBitmap(12, 12, android.graphics.Bitmap.Config.ARGB_8888)
            }
            val bitmap = cachedNamedBitmap(context, tempFile.absolutePath)
            assertNotNull("Expected cachedNamedBitmap to invoke pluggable decoder for non-raster file path", bitmap)
            assertEquals(12, bitmap!!.width)
            assertTrue("Expected byte decoder to receive file bytes", decodedBytesCount > 0)
        } finally {
            TepImageDecoderRegistry.clear()
            tempFile.delete()
        }
    }

    @Test
    fun hStackInsideHorizontalScrollKeepsLineLimitTextVisibleBesideTrailingButton() {
        show(
            """{ "op": "create", "handle": 1, "widget": { "kind": "vStack", "spacing": 8.0 } }""",
            """{ "op": "create", "handle": 2, "widget": { "kind": "text", "text": "Reference Tab Label", "lineLimit": 1 } }""",
            """{ "op": "create", "handle": 3, "widget": { "kind": "scrollView", "scrollAxes": "horizontal" } }""",
            """{ "op": "create", "handle": 4, "widget": { "kind": "hStack", "spacing": 6.0 } }""",
            """{ "op": "create", "handle": 5, "widget": { "kind": "hStack", "spacing": 6.0 } }""",
            """{ "op": "create", "handle": 6, "widget": { "kind": "text", "text": "Reference Tab Label", "lineLimit": 1 } }""",
            """{ "op": "create", "handle": 7, "widget": { "kind": "button", "text": "x" } }""",
            """{ "op": "setChildren", "handle": 5, "children": [6, 7] }""",
            """{ "op": "setChildren", "handle": 4, "children": [5] }""",
            """{ "op": "setChildren", "handle": 3, "children": [4] }""",
            """{ "op": "setChildren", "handle": 1, "children": [2, 3] }""",
            """{ "op": "setRoot", "handle": 1 }""",
        )
        val nodes = composeRule.onAllNodesWithText("Reference Tab Label").fetchSemanticsNodes()
        assertEquals(2, nodes.size)
        val referenceWidth = nodes[0].boundsInRoot.width
        val tabLabelWidth = nodes[1].boundsInRoot.width
        assertTrue(
            "Expected single-line tab label inside horizontal ScrollView to retain full natural width (ref=$referenceWidth, tab=$tabLabelWidth)",
            referenceWidth > 0f && tabLabelWidth >= referenceWidth - 1f,
        )
    }

    @Test
    @Config(qualifiers = "w840dp-h600dp")
    fun commandMenuFlattensSectionChildrenIntoMenuItems() {
        val (_, bridge) = show(
            """{ "op": "create", "handle": 1, "widget": { "kind": "vStack", "commandMenuRole": "bar" } }""",
            """{ "op": "create", "handle": 2, "widget": { "kind": "menu", "title": "File", "commandMenuRole": "menu" } }""",
            """{ "op": "create", "handle": 3, "widget": { "kind": "section" } }""",
            """{ "op": "create", "handle": 4, "widget": { "kind": "button", "title": "New Item" } }""",
            """{ "op": "create", "handle": 5, "widget": { "kind": "button", "title": "Close Item" } }""",
            """{ "op": "create", "handle": 6, "widget": { "kind": "section" } }""",
            """{ "op": "create", "handle": 7, "widget": { "kind": "button", "title": "Save" } }""",
            """{ "op": "create", "handle": 8, "widget": { "kind": "text", "text": "Workspace" } }""",
            """{ "op": "setChildren", "handle": 3, "children": [4, 5] }""",
            """{ "op": "setChildren", "handle": 6, "children": [7] }""",
            """{ "op": "setChildren", "handle": 2, "children": [3, 6] }""",
            """{ "op": "setChildren", "handle": 1, "children": [2, 8] }""",
            """{ "op": "setRoot", "handle": 1 }""",
        )
        composeRule.onNodeWithText("File").performClick()
        composeRule.waitForIdle()
        composeRule.onNodeWithText("New Item").assertIsDisplayed()
        composeRule.onNodeWithText("Close Item").assertIsDisplayed()
        composeRule.onNodeWithText("Save").assertIsDisplayed()
        composeRule.onNodeWithText("Save").performClick()
        composeRule.waitForIdle()
        assertTrue("Expected menu item click inside Section to forward handle 7", bridge.clicks.contains(7L))
    }

    @Test
    @Config(qualifiers = "w393dp-h852dp")
    fun commandMenuBarHidesOnCompactPhoneViewport() {
        show(
            """{ "op": "create", "handle": 1, "widget": { "kind": "vStack", "commandMenuRole": "bar" } }""",
            """{ "op": "create", "handle": 2, "widget": { "kind": "menu", "title": "File", "commandMenuRole": "menu" } }""",
            """{ "op": "create", "handle": 3, "widget": { "kind": "button", "title": "New Item" } }""",
            """{ "op": "create", "handle": 4, "widget": { "kind": "text", "text": "Phone Workspace" } }""",
            """{ "op": "setChildren", "handle": 2, "children": [3] }""",
            """{ "op": "setChildren", "handle": 1, "children": [2, 4] }""",
            """{ "op": "setRoot", "handle": 1 }""",
        )
        composeRule.onNodeWithText("Phone Workspace").assertIsDisplayed()
        composeRule.onNodeWithText("File").assertDoesNotExist()
    }

    @Test
    fun windowTabsRendersMaterialTabsAndForwardsSelectCloseAdd() {
        val (_, bridge) = show(
            """{ "op": "create", "handle": 1, "widget": { "kind": "group", "gestureKind": "windowTabs", "windowTabs": { "tabs": [ { "key": "k1", "title": "Alpha", "isClosable": false }, { "key": "k2", "title": "Beta", "isClosable": true } ], "selected": "k1", "canAdd": true, "canMove": true } } }""",
            """{ "op": "create", "handle": 2, "widget": { "kind": "text", "text": "Document body" } }""",
            """{ "op": "setChildren", "handle": 1, "children": [2] }""",
            """{ "op": "setRoot", "handle": 1 }""",
        )
        composeRule.onNodeWithText("Alpha").assertIsDisplayed()
        composeRule.onNodeWithText("Beta").assertIsDisplayed()
        composeRule.onNodeWithText("Document body").assertIsDisplayed()

        composeRule.onNodeWithText("Beta").performClick()
        composeRule.waitForIdle()
        assertTrue(
            "Expected selecting Beta tab to emit 'select k2', got ${bridge.textChanges}",
            bridge.textChanges.contains(1L to "select k2"),
        )

        composeRule.onNodeWithContentDescription("Close Beta").performClick()
        composeRule.waitForIdle()
        assertTrue(
            "Expected closing Beta tab to emit 'close k2', got ${bridge.textChanges}",
            bridge.textChanges.contains(1L to "close k2"),
        )

        composeRule.onNodeWithContentDescription("New Tab").performClick()
        composeRule.waitForIdle()
        assertTrue(
            "Expected add tab button to forward handle 1 click, got ${bridge.clicks}",
            bridge.clicks.contains(1L),
        )
    }

    @Test
    fun aWindowTabIsMovedByHoldingItOrWithTheMouse() {
        val (_, bridge) = show(
            """{ "op": "create", "handle": 1, "widget": { "kind": "group", "gestureKind": "windowTabs", "windowTabs": { "tabs": [ { "key": "k1", "title": "Alpha", "isClosable": false }, { "key": "k2", "title": "Beta", "isClosable": false }, { "key": "k3", "title": "Gamma", "isClosable": false } ], "selected": "k1", "canAdd": false, "canMove": true } } }""",
            """{ "op": "setRoot", "handle": 1 }""",
        )
        val alpha = composeRule.onNodeWithText("Alpha")
        val far = with(composeRule.density) { 110.dp.toPx() }
        alpha.performTouchInput { down(center); advanceEventTime(1000); moveBy(Offset(far / 2, 0f)); moveBy(Offset(far / 2, 0f)); up() }
        composeRule.waitForIdle()
        assertEquals(listOf(1L to "move k1 1"), bridge.textChanges)

        // Too short a way changes nothing.
        alpha.performTouchInput { down(center); advanceEventTime(1000); moveBy(Offset(far / 5, 0f)); up() }
        composeRule.waitForIdle()
        assertEquals(1, bridge.textChanges.size)

        composeRule.onNodeWithText("Gamma").performMouseInput { moveTo(center); press(); moveBy(Offset(-far, 0f)); moveBy(Offset(-far * 1.5f, 0f)); release() }
        composeRule.waitForIdle()
        assertEquals(1L to "move k3 0", bridge.textChanges.last())
        assertEquals(2, bridge.textChanges.size)
    }

    @Test
    fun arrowKeysMarkSuggestionsWhileTheFieldKeepsTheFocus() {
        val store = TepStore()
        val bridge = RecordingBridge()
        val page = """{ "abiVersion": 1, "mutations": [
            { "op": "create", "handle": 1, "widget": { "kind": "popover", "isPresented": true, "textFieldStyle": "suggestions" } },
            { "op": "create", "handle": 2, "widget": { "kind": "textField", "placeholder": "Fruit", "accessibilityIdentifier": "field" } },
            { "op": "create", "handle": 3, "widget": { "kind": "vStack" } },
            { "op": "create", "handle": 4, "widget": { "kind": "button", "title": "Apple", "buttonStyle": "plain", "accessibilityIdentifier": "apple" } },
            { "op": "create", "handle": 5, "widget": { "kind": "button", "title": "Pear", "buttonStyle": "plain", "accessibilityIdentifier": "pear" } },
            { "op": "setChildren", "handle": 3, "children": [4, 5] },
            { "op": "setChildren", "handle": 1, "children": [2, 3] },
            { "op": "setRoot", "handle": 1 } ] }"""
        store.applyMutationBatchJson(page)
        composeRule.setContent { TepComposeHost(store, bridge) }
        val field = composeRule.onNodeWithTag("field")
        fun press(key: Key) {
            field.performKeyInput { pressKey(key) }
            composeRule.waitForIdle()
        }
        fun marked() = listOf("apple", "pear").filter { name ->
            composeRule.onNodeWithTag(name).fetchSemanticsNode().config.getOrNull(SemanticsProperties.Selected) == true
        }
        field.performClick()
        assertEquals(emptyList<String>(), marked())
        press(Key.DirectionDown)
        assertEquals(listOf("apple"), marked())
        press(Key.DirectionDown)
        press(Key.DirectionDown)
        assertEquals(listOf("pear"), marked())
        press(Key.DirectionUp)
        assertEquals(listOf("apple"), marked())
        press(Key.DirectionUp)
        assertEquals(emptyList<String>(), marked())
        press(Key.Enter)
        assertEquals("Return without a mark is the field's own", emptyList<Long>(), bridge.clicks.filter { it != 2L })
        press(Key.DirectionDown)
        press(Key.DirectionDown)
        press(Key.Enter)
        assertEquals(listOf(5L), bridge.clicks.filter { it != 2L })
        press(Key.Escape)
        assertEquals(listOf(5L, 1L), bridge.clicks.filter { it != 2L })
        assertEquals("The field has the focus all the time", listOf(2L to true), bridge.focusChanges)
        // What the app fills in goes on where the person types.
        for ((text, typed) in listOf("app" to "apps", "apple" to "apples")) {
            store.applyMutationBatchJson("""{ "abiVersion": 1, "mutations": [
                { "op": "update", "handle": 2, "widget": { "kind": "textField", "placeholder": "Fruit", "text": "$text", "accessibilityIdentifier": "field" } } ] }""")
            composeRule.waitForIdle()
            field.performTextInput("s")
            composeRule.waitForIdle()
            assertEquals(2L to typed, bridge.textChanges.last())
        }
        // In a field of several lines Down moves the cursor.
        store.applyMutationBatchJson("""{ "abiVersion": 1, "mutations": [
            { "op": "update", "handle": 2, "widget": { "kind": "textField", "placeholder": "Fruit", "isMultiline": true, "accessibilityIdentifier": "field" } } ] }""")
        composeRule.waitForIdle()
        press(Key.DirectionDown)
        assertEquals(emptyList<String>(), marked())
    }

    @Test
    fun aViewThatIsDraggedStaysWhenTheTextSizeOfTheSystemChanges() {
        val store = TepStore()
        store.applyMutationBatchJson("""{ "abiVersion": 1, "mutations": [
            { "op": "create", "handle": 1, "widget": { "kind": "text", "text": "Drag me", "dragPayload": "me" } },
            { "op": "setRoot", "handle": 1 } ] }""")
        var fontScale by mutableStateOf(1f)
        composeRule.setContent {
            CompositionLocalProvider(LocalDensity provides Density(LocalDensity.current.density, fontScale)) {
                TepComposeHost(store = store, bridge = RecordingBridge())
            }
        }
        fontScale = 1.6f
        composeRule.onNodeWithText("Drag me").assertIsDisplayed()
    }

    /** What "Display size" in the settings does: the window has the pixels that it had. */
    @Test
    fun theAppIsToldOfTheWindowsSizeWhenOnlyTheDensityChanges() {
        val store = TepStore()
        store.applyMutationBatchJson("""{ "abiVersion": 1, "mutations": [
            { "op": "create", "handle": 1, "widget": { "kind": "text", "text": "Here" } },
            { "op": "setRoot", "handle": 1 } ] }""")
        val widths = mutableListOf<Double>()
        val bridge = object : TepEventBridge by RecordingBridge() {
            override fun setViewportSize(widthDp: Double, heightDp: Double) { widths += widthDp }
        }
        var density by mutableStateOf(1f)
        composeRule.setContent {
            CompositionLocalProvider(LocalDensity provides Density(density)) { TepComposeHost(store = store, bridge = bridge) }
        }
        composeRule.waitForIdle()
        density = 2f
        composeRule.waitForIdle()
        assertEquals(listOf(widths[0], widths[0] / 2), widths)
    }

    @Test
    fun aSpacerGetsAllTheWidthThatItsRowHasLeft() {
        show(
            """{ "op": "create", "handle": 1, "widget": { "kind": "vStack", "width": 300, "accessibilityIdentifier": "room" } }""",
            """{ "op": "create", "handle": 2, "widget": { "kind": "hStack", "spacing": 8 } }""",
            """{ "op": "create", "handle": 3, "widget": { "kind": "hStack", "spacing": 4 } }""",
            """{ "op": "create", "handle": 4, "widget": { "kind": "text", "text": "Train", "lineLimit": 1 } }""",
            """{ "op": "create", "handle": 5, "widget": { "kind": "spacer", "minLength": 8 } }""",
            """{ "op": "create", "handle": 6, "widget": { "kind": "text", "text": "End" } }""",
            """{ "op": "create", "handle": 7, "widget": { "kind": "hStack", "spacing": 8 } }""",
            """{ "op": "create", "handle": 8, "widget": { "kind": "text", "text": "${"A name ".repeat(400)}", "lineLimit": 1 } }""",
            """{ "op": "create", "handle": 9, "widget": { "kind": "spacer", "minLength": 20 } }""",
            """{ "op": "create", "handle": 10, "widget": { "kind": "text", "text": "Short" } }""",
            """{ "op": "setChildren", "handle": 3, "children": [4] }""",
            """{ "op": "setChildren", "handle": 2, "children": [3, 5, 6] }""",
            """{ "op": "setChildren", "handle": 7, "children": [8, 9, 10] }""",
            """{ "op": "setChildren", "handle": 1, "children": [2, 7] }""",
            """{ "op": "setRoot", "handle": 1 }""",
        )
        fun place(text: String) = composeRule.onNodeWithText(text, substring = true).getUnclippedBoundsInRoot()
        val room = composeRule.onNodeWithTag("room").getUnclippedBoundsInRoot()
        assertEquals("the first view is at the start", room.left.value, place("Train").left.value, 1f)
        assertEquals("the last one at the end", room.right.value, place("End").right.value, 1f)
        assertEquals("also after a text that is cut off", room.right.value, place("Short").right.value, 1f)
        assertEquals("which leaves the spacer its least length", 36f, (place("Short").left - place("A name").right).value, 1f)
    }

    @Test
    fun aRowOfFixedSizeShowsAllItsTexts() {
        show(
            """{ "op": "create", "handle": 1, "widget": { "kind": "vStack", "width": 300 } }""",
            """{ "op": "create", "handle": 2, "widget": { "kind": "vStack", "fixedSizeHorizontal": true } }""",
            """{ "op": "create", "handle": 3, "widget": { "kind": "hStack", "spacing": 6 } }""",
            """{ "op": "create", "handle": 4, "widget": { "kind": "text", "text": "White", "lineLimit": 1 } }""",
            """{ "op": "create", "handle": 5, "widget": { "kind": "text", "text": "0 moves", "lineLimit": 1 } }""",
            """{ "op": "setChildren", "handle": 3, "children": [4, 5] }""",
            """{ "op": "setChildren", "handle": 2, "children": [3] }""",
            """{ "op": "setChildren", "handle": 1, "children": [2] }""",
            """{ "op": "setRoot", "handle": 1 }""",
        )
        val white = composeRule.onNodeWithText("White").getUnclippedBoundsInRoot()
        assertTrue("the first text has a width: $white", (white.right - white.left).value >= 4f)
    }

    @Test
    fun cardsInARowOfFixedHeightAreAsTallAsTheTallest() {
        show(
            """{ "op": "create", "handle": 1, "widget": { "kind": "vStack", "width": 300, "height": 500 } }""",
            """{ "op": "create", "handle": 2, "widget": { "kind": "hStack", "spacing": 6, "fixedSizeVertical": true } }""",
            """{ "op": "create", "handle": 3, "widget": { "kind": "vStack", "fillMaxWidth": true, "fillMaxHeight": true, "accessibilityIdentifier": "low" } }""",
            """{ "op": "create", "handle": 4, "widget": { "kind": "vStack", "fillMaxWidth": true, "fillMaxHeight": true, "accessibilityIdentifier": "tall" } }""",
            """{ "op": "create", "handle": 5, "widget": { "kind": "color", "height": 40 } }""",
            """{ "op": "create", "handle": 6, "widget": { "kind": "color", "height": 90 } }""",
            """{ "op": "setChildren", "handle": 3, "children": [5] }""",
            """{ "op": "setChildren", "handle": 4, "children": [6] }""",
            """{ "op": "setChildren", "handle": 2, "children": [3, 4] }""",
            """{ "op": "setChildren", "handle": 1, "children": [2] }""",
            """{ "op": "setRoot", "handle": 1 }""",
        )
        fun height(tag: String) = composeRule.onNodeWithTag(tag).getUnclippedBoundsInRoot().run { (bottom - top).value }
        assertEquals("the tall one has its own height", 90f, height("tall"), 1f)
        assertEquals("the low one has the same", 90f, height("low"), 1f)
    }

    @OptIn(androidx.compose.ui.test.ExperimentalTestApi::class)
    @Test
    fun aRightClickOpensTheMenuAndPressesNothing() {
        val store = TepStore()
        store.applyMutationBatchJson(
            """{ "mutations": [
              { "op": "create", "handle": 1, "widget": { "kind": "vStack" } },
              { "op": "create", "handle": 2, "widget": { "kind": "contextMenu" } },
              { "op": "create", "handle": 3, "widget": { "kind": "group", "gestureKind": "tap", "doubleValue": 1 } },
              { "op": "create", "handle": 4, "widget": { "kind": "text", "text": "Row" } },
              { "op": "create", "handle": 5, "widget": { "kind": "button", "title": "Delete" } },
              { "op": "create", "handle": 6, "widget": { "kind": "button", "title": "Alone" } },
              { "op": "setChildren", "handle": 3, "children": [4] },
              { "op": "setChildren", "handle": 2, "children": [3, 5] },
              { "op": "setChildren", "handle": 1, "children": [2, 6] },
              { "op": "setRoot", "handle": 1 }
            ] }""",
        )
        val bridge = RecordingBridge()
        composeRule.setContent { TepComposeHost(store, bridge) }
        composeRule.onNodeWithText("Alone").performMouseInput { rightClick() }
        composeRule.onNodeWithText("Row").performMouseInput { click() }
        composeRule.waitForIdle()
        assertEquals(listOf(3L), bridge.clicks)
        composeRule.onNodeWithText("Delete").assertDoesNotExist()
        composeRule.onNodeWithText("Row").performMouseInput { rightClick() }
        composeRule.onNodeWithText("Delete").assertExists()
        assertEquals(listOf(3L), bridge.clicks)
    }


    @Test
    fun aFieldKeepsItsFocusWhenAListComesBesideIt() {
        val shown = mutableStateOf(TepStore())
        composeRule.setContent { key(shown.value) { TepComposeHost(shown.value, RecordingBridge()) } }
        for (outer in listOf("vStack", "hStack")) {
            val store = TepStore()
            store.applyMutationBatchJson(
                """{ "mutations": [
                  { "op": "create", "handle": 1, "widget": { "kind": "$outer" } },
                  { "op": "create", "handle": 2, "widget": { "kind": "vStack" } },
                  { "op": "create", "handle": 3, "widget": { "kind": "textField", "text": "abc" } },
                  { "op": "create", "handle": 4, "widget": { "kind": "list" } },
                  { "op": "create", "handle": 6, "widget": { "kind": "textField", "text": "first" } },
                  { "op": "create", "handle": 5, "widget": { "kind": "text", "text": "hit" } },
                  { "op": "setChildren", "handle": 4, "children": [5] },
                  { "op": "setChildren", "handle": 2, "children": [3] },
                  { "op": "setChildren", "handle": 1, "children": [6, 2] },
                  { "op": "setRoot", "handle": 1 }
                ] }""",
            )
            shown.value = store
            composeRule.onNodeWithText("abc").performClick()
            composeRule.onNodeWithText("abc").assertIsFocused()
            composeRule.runOnUiThread {
                store.applyMutationBatchJson("""{ "mutations": [{ "op": "setChildren", "handle": 2, "children": [3, 4] }] }""")
            }
            composeRule.onNodeWithText("hit").assertExists()
            composeRule.onNodeWithText("abc").assertIsFocused()
        }
    }


    @Test
    fun returnEndsTheFocusOfAField() {
        val (_, bridge) = show(
            """{ "op": "create", "handle": 1, "widget": { "kind": "textField", "text": "abc" } }""",
            """{ "op": "setRoot", "handle": 1 }""",
        )
        composeRule.onNodeWithText("abc").performClick()
        composeRule.waitForIdle()
        composeRule.onNodeWithText("abc").assertIsFocused() // also without the app's @FocusState
        composeRule.onNodeWithText("abc").performImeAction()
        composeRule.onNodeWithText("abc").assertIsNotFocused()
        assertEquals(1, bridge.clicks.size)
    }

}
