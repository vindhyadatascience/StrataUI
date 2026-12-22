package dev.tepui.android

import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.calculateZoom
import androidx.compose.foundation.gestures.waitForUpOrCancellation
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.runtime.Composable
import androidx.compose.runtime.compositionLocalOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.PointerEventType
import androidx.compose.ui.input.pointer.changedToUpIgnoreConsumed
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.input.pointer.positionChangeIgnoreConsumed
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.IntSize
import kotlin.math.abs

/** The single tap around a view, for a double tap inside it that got only one. */
internal val LocalTepOuterTap = compositionLocalOf<((Offset) -> Unit)?> { null }

/** `.onTapGesture`: draws nothing when touched, as in SwiftUI, and says where the tap was. */
@Composable
internal fun Modifier.tepTap(handle: Long, count: Int, bridge: TepEventBridge): Modifier {
    val density = LocalDensity.current.density
    val size = remember(handle) { mutableStateOf(IntSize.Zero) }
    val touch = remember(handle) { arrayOfNulls<Offset>(1) }
    val outer = rememberUpdatedState(LocalTepOuterTap.current)
    fun report(at: Offset?) {
        // Without a touch (a keyboard, a screen reader) the tap is in the middle.
        val point = at ?: Offset(size.value.width / 2f, size.value.height / 2f)
        bridge.onClickAt(handle, (point.x / density).toDouble(), (point.y / density).toDouble())
    }
    val measured = this.onSizeChanged { size.value = it }
    if (count == 1) {
        return measured
            .pointerInput(handle) {
                awaitPointerEventScope {
                    while (true) {
                        val change = awaitPointerEvent(PointerEventPass.Initial).changes.firstOrNull() ?: continue
                        touch[0] = change.position
                    }
                }
            }
            .clickable(interactionSource = remember { MutableInteractionSource() }, indication = null) {
                report(touch[0])
                touch[0] = null
            }
    }
    return measured
        .pointerInput(handle, count) {
            awaitEachGesture {
                var taps = 0
                var last = Offset.Zero
                while (taps < count) {
                    val down = if (taps == 0) {
                        awaitFirstDown()
                    } else {
                        withTimeoutOrNull(viewConfiguration.doubleTapTimeoutMillis) { awaitFirstDown() }
                    }
                    if (down == null) {
                        repeat(taps) { outer.value?.invoke(last) }
                        return@awaitEachGesture
                    }
                    down.consume()
                    val up = waitForUpOrCancellation() ?: return@awaitEachGesture
                    up.consume()
                    last = up.position
                    taps += 1
                }
                report(last)
            }
        }
        .semantics { onClick { report(null); true } }
}

/**
 * `DragGesture`, in dp from where the finger went down. With a minimum distance of 0 it begins at
 * touch down, but lets a scroll view around it have the drag until the finger has moved a little.
 */
@Composable
internal fun Modifier.tepDrag(handle: Long, minimumDistance: Float, bridge: TepEventBridge): Modifier =
    pointerInput(handle, minimumDistance) {
        awaitEachGesture {
            val fromTouchDown = minimumDistance <= 0f
            val down = awaitFirstDown(requireUnconsumed = fromTouchDown)
            val start = down.position
            var moved = Offset.Zero
            var isReported = false
            var isClaimed = false
            fun report(phase: String) {
                val at = start + moved
                isReported = true
                bridge.onDrag(
                    handle, phase,
                    (start.x / density).toDouble(), (start.y / density).toDouble(),
                    (at.x / density).toDouble(), (at.y / density).toDouble(),
                )
            }
            val claimDistance = if (fromTouchDown) viewConfiguration.touchSlop else minimumDistance * density
            if (fromTouchDown) report("changed")
            while (true) {
                val change = awaitPointerEvent().changes.firstOrNull { it.id == down.id }
                if (change == null || (change.isConsumed && !change.changedToUpIgnoreConsumed())) {
                    if (isReported) report("cancelled")
                    return@awaitEachGesture
                }
                val step = change.positionChangeIgnoreConsumed()
                moved += step
                if (change.changedToUpIgnoreConsumed()) {
                    if (isReported) report("ended")
                    return@awaitEachGesture
                }
                if (moved.getDistance() >= claimDistance) isClaimed = true
                if (isClaimed) change.consume()
                if (step != Offset.Zero && (isClaimed || fromTouchDown)) report("changed")
                if (!isClaimed) {
                    val final = awaitPointerEvent(PointerEventPass.Final).changes.firstOrNull { it.id == down.id }
                    if (final == null || final.isConsumed) {
                        if (isReported) report("cancelled")
                        return@awaitEachGesture
                    }
                }
            }
        }
    }

/** `MagnifyGesture`: two fingers, with an end. */
internal fun Modifier.tepMagnification(handle: Long, bridge: TepEventBridge): Modifier =
    pointerInput(handle) {
        awaitEachGesture {
            awaitFirstDown(requireUnconsumed = false)
            var scale = 1.0
            var hasBegun = false
            do {
                val event = awaitPointerEvent()
                if (event.changes.count { it.pressed } >= 2) {
                    scale *= event.calculateZoom().toDouble()
                    if (abs(scale - 1) >= 0.01) hasBegun = true
                    if (hasBegun) {
                        event.changes.forEach { it.consume() }
                        bridge.onMagnification(handle, "changed", scale)
                    }
                }
            } while (event.changes.any { it.pressed })
            if (hasBegun) bridge.onMagnification(handle, "ended", scale)
        }
    }

/** `.onContinuousHover`: where a mouse or stylus over the view is. */
internal fun Modifier.tepPointerTracking(handle: Long, bridge: TepEventBridge): Modifier =
    pointerInput(handle) {
        awaitPointerEventScope {
            while (true) {
                val event = awaitPointerEvent()
                val change = event.changes.firstOrNull() ?: continue
                val isHover = event.type == PointerEventType.Enter || event.type == PointerEventType.Move
                if (isHover && !change.pressed) {
                    bridge.onHoverAt(handle, (change.position.x / density).toDouble(), (change.position.y / density).toDouble())
                }
            }
        }
    }
