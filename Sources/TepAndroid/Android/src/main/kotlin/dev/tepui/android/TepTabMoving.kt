package dev.tepui.android

import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.awaitHorizontalTouchSlopOrCancellation
import androidx.compose.foundation.gestures.awaitLongPressOrCancellation
import androidx.compose.foundation.gestures.horizontalDrag
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.input.pointer.PointerType
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.input.pointer.positionChange
import androidx.compose.ui.layout.onPlaced
import androidx.compose.ui.layout.positionInParent
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.semantics.CustomAccessibilityAction
import androidx.compose.ui.semantics.customActions
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.zIndex

/** The tab of a strip that a person moves, and where the others are. */
internal class TepTabMoving {
    var moved by mutableStateOf<String?>(null)
    var offset by mutableFloatStateOf(0f)

    /** Left side and width by key, without what moving adds. */
    val places = mutableMapOf<String, Pair<Float, Float>>()

    private fun middle(key: String) = places[key]?.let { it.first + it.second / 2 } ?: 0f

    /** The index that the moved tab gets if it is let go now. */
    fun target(tabs: List<TepWindowTab>, isRightToLeft: Boolean): Int {
        val key = moved ?: return -1
        val from = tabs.indexOfFirst { it.key == key }
        val forward = if (isRightToLeft) -1 else 1
        val at = (middle(key) + offset) * forward
        val half = (places[key]?.second ?: 0f) / 2
        // A tab gives way once the edge that comes towards it is past its middle.
        return tabs.withIndex().count { (index, tab) ->
            index != from && middle(tab.key) * forward < if (index > from) at + half else at - half
        }
    }

    /** How far a tab is drawn from its place: the others make room. */
    fun shift(key: String, tabs: List<TepWindowTab>, isRightToLeft: Boolean): Float {
        val movedKey = moved ?: return 0f
        if (key == movedKey) return offset
        val from = tabs.indexOfFirst { it.key == movedKey }
        val index = tabs.indexOfFirst { it.key == key }
        val to = target(tabs, isRightToLeft)
        val width = (places[movedKey]?.second ?: 0f) * if (isRightToLeft) -1 else 1
        return if (index in (from + 1)..to) -width else if (index in to until from) width else 0f
    }
}

/** A finger moves the tab after holding it, a mouse at once. */
@Composable
internal fun Modifier.tepMovableTab(key: String, tabs: List<TepWindowTab>, moving: TepTabMoving, move: (Int) -> Unit): Modifier {
    val isRightToLeft = LocalLayoutDirection.current == LayoutDirection.Rtl
    val now by rememberUpdatedState(tabs)
    val send by rememberUpdatedState(move)
    val haptics = LocalHapticFeedback.current
    return this
        .zIndex(if (moving.moved == key) 1f else 0f)
        .onPlaced { moving.places[key] = it.positionInParent().x to it.size.width.toFloat() }
        .graphicsLayer { translationX = moving.shift(key, now, isRightToLeft) }
        .pointerInput(key, isRightToLeft) {
            awaitEachGesture {
                val down = awaitFirstDown(requireUnconsumed = false)
                var already = 0f
                if (down.type == PointerType.Mouse) {
                    awaitHorizontalTouchSlopOrCancellation(down.id) { change, over -> change.consume(); already = over } ?: return@awaitEachGesture
                } else {
                    awaitLongPressOrCancellation(down.id) ?: return@awaitEachGesture
                    haptics.performHapticFeedback(HapticFeedbackType.LongPress)
                }
                moving.offset = already
                moving.moved = key
                try {
                    val isDone = horizontalDrag(down.id) {
                        moving.offset += it.positionChange().x
                        it.consume()
                    }
                    val target = moving.target(now, isRightToLeft)
                    if (isDone && target != now.indexOfFirst { it.key == key }) send(target)
                } finally {
                    moving.moved = null
                    moving.offset = 0f
                }
            }
        }
}

/** What a screen reader offers in place of the drag. */
internal fun Modifier.tepTabMoveActions(index: Int, count: Int, move: (Int) -> Unit): Modifier = semantics {
    customActions = buildList {
        if (index > 0) add(CustomAccessibilityAction("Move Back") { move(index - 1); true })
        if (index < count - 1) add(CustomAccessibilityAction("Move Forward") { move(index + 1); true })
    }
}

@Composable
internal fun rememberTabMoving(): TepTabMoving = remember { TepTabMoving() }
