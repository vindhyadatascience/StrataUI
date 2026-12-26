package dev.tepui.android

import androidx.compose.foundation.ScrollState
import androidx.compose.foundation.gestures.ScrollableDefaults
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.stopScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.PointerType
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.input.pointer.positionChangeIgnoreConsumed
import androidx.compose.ui.input.pointer.util.VelocityTracker
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.unit.LayoutDirection
import kotlin.math.abs
import kotlinx.coroutines.Job
import kotlinx.coroutines.launch

/** Whether a drag that went this far keeps to one direction, in a scroll view that locks: not if it is rather diagonal. */
internal fun tepLocksAxis(moved: Offset): Boolean {
    val (less, more) = listOf(abs(moved.x), abs(moved.y)).sorted()
    return less * 2 < more
}

/**
 * For content that scrolls both ways. Compose scrolls along one of them per drag; this moves the content along the other
 * one too, and lets it glide on. With `locks` it does so only if the drag starts out diagonal.
 */
@Composable
internal fun Modifier.tepFreeDrag(horizontal: ScrollState, vertical: ScrollState, locks: Boolean, isEnabled: Boolean): Modifier {
    if (!isEnabled) return this
    val scope = rememberCoroutineScope()
    val fling = ScrollableDefaults.flingBehavior()
    val isMirrored = LocalLayoutDirection.current == LayoutDirection.Rtl
    return pointerInput(horizontal, vertical, locks, isMirrored) {
        var gliding: Pair<ScrollState, Job>? = null
        awaitEachGesture {
            val down = awaitFirstDown(requireUnconsumed = false, pass = PointerEventPass.Initial)
            gliding?.second?.cancel()
            // The finger stops both; Compose does it only for one of them.
            for (state in listOf(horizontal, vertical)) if (state.isScrollInProgress) scope.launch { state.stopScroll() }
            if (down.type == PointerType.Mouse) return@awaitEachGesture
            val speeds = VelocityTracker()
            speeds.addPosition(down.uptimeMillis, down.position)
            var moved = Offset.Zero
            var other: ScrollState? = null
            var isLocked = false
            fun along(state: ScrollState, offset: Offset) =
                if (state === vertical) -offset.y else if (isMirrored) offset.x else -offset.x
            while (true) {
                val event = awaitPointerEvent(PointerEventPass.Final)
                val change = event.changes.firstOrNull { it.id == down.id } ?: break
                speeds.addPosition(change.uptimeMillis, change.position)
                if (!change.pressed) {
                    val state = other
                    if (state != null && !isLocked) {
                        val speed = speeds.calculateVelocity()
                        val start = along(state, Offset(speed.x, speed.y))
                        gliding = state to scope.launch { state.scroll { with(fling) { performFling(start) } } }
                    }
                    break
                }
                val delta = change.positionChangeIgnoreConsumed()
                moved += delta
                if (other == null && horizontal.isScrollInProgress != vertical.isScrollInProgress) {
                    other = if (horizontal.isScrollInProgress) vertical else horizontal
                    isLocked = locks && tepLocksAxis(moved)
                }
                if (!isLocked) other?.let { it.dispatchRawDelta(along(it, delta)) }
            }
        }
    }
}
