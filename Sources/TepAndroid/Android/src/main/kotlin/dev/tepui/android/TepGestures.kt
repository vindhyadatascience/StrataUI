package dev.tepui.android

import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.calculateCentroid
import androidx.compose.foundation.gestures.calculateRotation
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
import androidx.compose.ui.input.pointer.PointerType
import androidx.compose.ui.input.pointer.changedToUpIgnoreConsumed
import androidx.compose.ui.input.pointer.isSecondaryPressed
import androidx.compose.ui.input.pointer.isShiftPressed
import androidx.compose.ui.input.pointer.isTertiaryPressed
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.input.pointer.positionChangeIgnoreConsumed
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.onLongClick
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.IntSize
import kotlin.math.abs

/** The single tap around a view, for a double tap inside it that got only one. */
internal val LocalTepOuterTap = compositionLocalOf<((Offset) -> Unit)?> { null }

/** `.onTapGesture`: draws nothing when touched, as in SwiftUI, and says where the tap was. */
@Composable
internal fun Modifier.tepTap(handle: Long, count: Int, bridge: TepEventBridge, goesFirst: Boolean = false): Modifier {
    val density = LocalDensity.current.density
    val size = remember(handle) { mutableStateOf(IntSize.Zero) }
    val touch = remember(handle) { arrayOfNulls<Offset>(1) }
    val outer = rememberUpdatedState(LocalTepOuterTap.current)
    fun report(at: Offset?) {
        // Without a touch (a keyboard, a screen reader) the tap is in the middle.
        val point = at ?: Offset(size.value.width / 2f, size.value.height / 2f)
        bridge.onClickAt(handle, (point.x / density).toDouble(), (point.y / density).toDouble())
    }
    val measured = this.onSizeChanged { size.value = it }.tepPrimaryOnly()
    if (goesFirst) {
        return measured
            .pointerInput(handle, count) {
                awaitEachGesture {
                    var last = Offset.Zero
                    for (tap in 1..count) {
                        if (tap == 1) {
                            awaitFirstDown(requireUnconsumed = false, pass = PointerEventPass.Initial)
                        } else {
                            withTimeoutOrNull(viewConfiguration.doubleTapTimeoutMillis) {
                                awaitFirstDown(requireUnconsumed = false, pass = PointerEventPass.Initial)
                            } ?: return@awaitEachGesture
                        }
                        if (currentEvent.buttons.isSecondaryPressed) return@awaitEachGesture
                        val up = waitForUpOrCancellation(PointerEventPass.Initial) ?: return@awaitEachGesture
                        // The views inside have seen the finger go down, but there is no tap for them.
                        if (tap == count) up.consume()
                        last = up.position
                    }
                    report(last)
                }
            }
            .semantics { onClick { report(null); true } }
    }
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

/** `.highPriorityGesture(LongPressGesture())`: what is inside loses the touch once it was long enough. */
internal fun Modifier.tepFirstLongPress(handle: Long, bridge: TepEventBridge): Modifier =
    pointerInput(handle) {
        awaitEachGesture {
            awaitFirstDown(requireUnconsumed = false, pass = PointerEventPass.Initial)
            var ended = false
            withTimeoutOrNull(viewConfiguration.longPressTimeoutMillis) {
                waitForUpOrCancellation(PointerEventPass.Initial)
                ended = true
            }
            if (ended) return@awaitEachGesture
            bridge.onLongPress(handle)
            do {
                val event = awaitPointerEvent(PointerEventPass.Initial)
                event.changes.forEach { it.consume() }
            } while (event.changes.any { it.pressed })
        }
    }.semantics { onLongClick { bridge.onLongPress(handle); true } }

private fun pointerKindWireName(type: PointerType): String = when (type) {
    PointerType.Mouse -> "mouse"
    PointerType.Stylus -> "stylus"
    PointerType.Eraser -> "eraser"
    else -> "touch"
}

/**
 * `DragGesture`, in dp from where the finger went down. With a minimum distance of 0 it begins at
 * touch down, but lets a scroll view around it have the drag until the finger has moved a little.
 * Below 0 it also begins at touch down, and has the drag only after this many seconds, as after a long press.
 * Reports pointer kind (`touch`/`mouse`/`stylus`/`eraser`) and pointer button (`primary`/`secondary`/`tertiary`).
 */
@Composable
internal fun Modifier.tepDrag(handle: Long, minimumDistance: Float, bridge: TepEventBridge, goesFirst: Boolean = false): Modifier =
    pointerInput(handle, minimumDistance, goesFirst) {
        val pass = if (goesFirst) PointerEventPass.Initial else PointerEventPass.Main
        awaitEachGesture {
            val fromTouchDown = minimumDistance <= 0f
            val downEvent = awaitPointerEvent(pass)
            val down = downEvent.changes.firstOrNull {
                it.pressed && (!fromTouchDown || !it.isConsumed)
            } ?: return@awaitEachGesture
            val start = down.position
            val pointerKind = pointerKindWireName(down.type)
            val button = when {
                downEvent.buttons.isSecondaryPressed -> "secondary"
                downEvent.buttons.isTertiaryPressed -> "tertiary"
                else -> "primary"
            }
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
                    button, pointerKind,
                )
            }
            val claimDistance = when {
                minimumDistance == 0f -> viewConfiguration.touchSlop
                // Not after a scroll view inside has begun to scroll.
                goesFirst -> minOf(viewConfiguration.touchSlop, minimumDistance * density)
                else -> minimumDistance * density
            }
            val claimTime = down.uptimeMillis + (-minimumDistance.toDouble() * 1000).toLong()
            if (fromTouchDown) report("changed")
            while (true) {
                val change = awaitPointerEvent(pass).changes.firstOrNull { it.id == down.id }
                if (change == null || (change.isConsumed && !change.changedToUpIgnoreConsumed())) {
                    if (isReported) report("cancelled")
                    return@awaitEachGesture
                }
                val step = change.positionChangeIgnoreConsumed()
                moved += step
                if (goesFirst && isClaimed) change.consume()
                if (change.changedToUpIgnoreConsumed()) {
                    if (isReported) report("ended")
                    return@awaitEachGesture
                }
                if (if (minimumDistance < 0f) change.uptimeMillis >= claimTime else moved.getDistance() >= claimDistance) isClaimed = true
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

/**
 * Secondary-button drag (right-click drag or stylus barrel-button drag) that coexists with
 * right-click context menus by claiming the pointer once moved past [minimumDistance].
 */
@Composable
internal fun Modifier.tepSecondaryDrag(handle: Long, minimumDistance: Float, bridge: TepEventBridge): Modifier =
    pointerInput(handle, minimumDistance) {
        awaitEachGesture {
            val downEvent = awaitPointerEvent(PointerEventPass.Initial)
            if (downEvent.type != PointerEventType.Press) return@awaitEachGesture
            val isSecondaryOrBarrel = downEvent.buttons.isSecondaryPressed || downEvent.buttons.isTertiaryPressed
            if (!isSecondaryOrBarrel) return@awaitEachGesture
            val down = downEvent.changes.firstOrNull { it.pressed } ?: return@awaitEachGesture
            val start = down.position
            val pointerKind = pointerKindWireName(down.type)
            val button = if (downEvent.buttons.isTertiaryPressed) "tertiary" else "secondary"
            val thresholdPx = minimumDistance.coerceAtLeast(0f) * density
            var moved = Offset.Zero
            var isClaimed = false
            fun report(phase: String) {
                val at = start + moved
                bridge.onDrag(
                    handle, phase,
                    (start.x / density).toDouble(), (start.y / density).toDouble(),
                    (at.x / density).toDouble(), (at.y / density).toDouble(),
                    button, pointerKind,
                )
            }
            while (true) {
                val event = awaitPointerEvent(PointerEventPass.Initial)
                val change = event.changes.firstOrNull { it.id == down.id } ?: break
                val step = change.positionChangeIgnoreConsumed()
                moved += step
                if (!isClaimed && moved.getDistance() >= thresholdPx) {
                    isClaimed = true
                    report("changed")
                }
                if (isClaimed) {
                    change.consume()
                }
                if (change.changedToUpIgnoreConsumed()) {
                    if (isClaimed) report("ended")
                    return@awaitEachGesture
                }
                if (isClaimed && step != Offset.Zero) {
                    report("changed")
                }
            }
            if (isClaimed) report("cancelled")
        }
    }

/** Mouse wheel / trackpad scroll events on non-scrolling interactive surfaces. */
@Composable
internal fun Modifier.tepScrollWheel(handle: Long, bridge: TepEventBridge): Modifier =
    pointerInput(handle) {
        awaitPointerEventScope {
            while (true) {
                val event = awaitPointerEvent(PointerEventPass.Main)
                if (event.type == PointerEventType.Scroll && !event.keyboardModifiers.isShiftPressed) {
                    val change = event.changes.firstOrNull() ?: continue
                    val delta = change.scrollDelta
                    if (delta.x != 0f || delta.y != 0f) {
                        bridge.onScrollWheel(
                            handle,
                            delta.x.toDouble(),
                            delta.y.toDouble(),
                            (change.position.x / density).toDouble(),
                            (change.position.y / density).toDouble(),
                        )
                        change.consume()
                    }
                }
            }
        }
    }

/** `MagnifyGesture` and `RotateGesture`: two fingers, with an end. */
internal fun Modifier.tepMagnification(handle: Long, bridge: TepEventBridge, goesFirst: Boolean = false): Modifier =
    pointerInput(handle, goesFirst) {
        val pass = if (goesFirst) PointerEventPass.Initial else PointerEventPass.Main
        awaitEachGesture {
            awaitFirstDown(requireUnconsumed = false)
            var scale = 1.0
            var rotation = 0.0
            var start = Offset.Unspecified
            var hasBegun = false
            fun report(phase: String) = bridge.onMagnification(
                handle, phase, scale, rotation, (start.x / density).toDouble(), (start.y / density).toDouble(),
            )
            do {
                val event = awaitPointerEvent(pass)
                if (event.changes.count { it.pressed } >= 2) {
                    if (start == Offset.Unspecified) start = event.calculateCentroid()
                    scale *= event.calculateZoom().toDouble()
                    rotation += event.calculateRotation().toDouble()
                    if (abs(scale - 1) >= 0.01 || abs(rotation) >= 1) hasBegun = true
                    if (hasBegun) {
                        event.changes.forEach { it.consume() }
                        report("changed")
                    }
                }
            } while (event.changes.any { it.pressed })
            if (hasBegun) report("ended")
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

/** For `onPressingChanged` of a long press. */
internal fun Modifier.tepPresses(node: TepWidgetNode, handle: Long, bridge: TepEventBridge): Modifier =
    if (node.tracksPresses) tepTracksPresses(handle, bridge) else this

/** Tells when a button is pressed and let go. The button still takes its clicks. */
internal fun Modifier.tepTracksPresses(handle: Long, bridge: TepEventBridge): Modifier = pointerInput(handle) {
    awaitEachGesture {
        // Seen on the way in, as the button takes it.
        val down = awaitFirstDown(requireUnconsumed = false, pass = PointerEventPass.Initial)
        bridge.onBoolChanged(handle, true)
        try {
            while (true) {
                val change = awaitPointerEvent(PointerEventPass.Final).changes.firstOrNull { it.id == down.id } ?: break
                val isOutside = change.position.x < 0 || change.position.y < 0 ||
                    change.position.x > size.width || change.position.y > size.height
                // Something around it scrolls.
                if (!change.pressed || isOutside || change.positionChangeIgnoreConsumed() != Offset.Zero && change.isConsumed) break
            }
        } finally {
            bridge.onBoolChanged(handle, false)
        }
    }
}
