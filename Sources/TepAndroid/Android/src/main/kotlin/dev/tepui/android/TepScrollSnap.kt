package dev.tepui.android

import androidx.compose.animation.core.AnimationState
import androidx.compose.animation.core.DecayAnimationSpec
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.animateTo
import androidx.compose.animation.core.calculateTargetValue
import androidx.compose.animation.core.spring
import androidx.compose.animation.rememberSplineBasedDecay
import androidx.compose.foundation.ScrollState
import androidx.compose.foundation.gestures.FlingBehavior
import androidx.compose.foundation.gestures.ScrollScope
import androidx.compose.runtime.Composable
import androidx.compose.runtime.compositionLocalOf
import androidx.compose.runtime.remember
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.layout.LayoutCoordinates
import kotlin.math.abs
import kotlin.math.ceil
import kotlin.math.floor
import kotlin.math.roundToInt

/** Where the views in a scroll view are that stops at them. */
internal class TepSnapTargets {
    val placed = HashMap<Long, LayoutCoordinates>()
    var content: LayoutCoordinates? = null
}

internal val LocalTepSnapTargets = compositionLocalOf<TepSnapTargets?> { null }

/** The page to stop at: a fling goes one page on, a slow drag to the nearest one. */
internal fun tepSnapPage(from: Float, velocity: Float, page: Int, isFling: Boolean): Float {
    if (page <= 0) return from
    val at = from / page
    val index = if (!isFling) at.roundToInt() else if (velocity > 0) ceil(at).toInt() else floor(at).toInt()
    return (index * page).toFloat()
}

/** The place to stop at of those of the views: the nearest to where it would end, or with `byOne` the next one. */
internal fun tepSnapPlace(places: List<Float>, from: Float, end: Float, velocity: Float, byOne: Boolean): Float? {
    if (byOne && abs(velocity) > 400) {
        val next = if (velocity > 0) places.filter { it > from + 1 }.minOrNull() else places.filter { it < from - 1 }.maxOrNull()
        if (next != null) return next
    }
    val aim = if (byOne) from else end
    return places.minByOrNull { abs(it - aim) }
}

/** A fling behavior that stops at pages or at the children of the target layout; null to scroll freely. */
@Composable
internal fun tepSnapFling(node: TepWidgetNode, state: ScrollState, isVertical: Boolean, targets: TepSnapTargets, store: TepStore): FlingBehavior? {
    val snap = node.scrollSnap ?: return null
    val decay = rememberSplineBasedDecay<Float>()
    return remember(snap, state, isVertical, targets) { TepSnapFling(snap, node.handle, state, isVertical, targets, store, decay) }
}

private class TepSnapFling(
    private val snap: String,
    private val handle: Long,
    private val state: ScrollState,
    private val isVertical: Boolean,
    private val targets: TepSnapTargets,
    private val store: TepStore,
    private val decay: DecayAnimationSpec<Float>,
) : FlingBehavior {
    private fun layout(handle: Long, depth: Int = 0): TepWidgetNode? {
        val node = store.nodes[handle] ?: return null
        if (node.isScrollTargetLayout) return node
        return if (depth > 8) null else node.children.firstNotNullOfOrNull { layout(it, depth + 1) }
    }

    private fun places(): List<Float> {
        val content = targets.content?.takeIf { it.isAttached } ?: return emptyList()
        val anchors = store.nodes[handle]?.scrollAnchors
        val anchor = ((if (isVertical) anchors?.snapY else anchors?.snapX) ?: 0.0).toFloat()
        return layout(handle)?.children.orEmpty().mapNotNull { child ->
            targets.placed[child]?.takeIf { it.isAttached }?.let { view ->
                val origin = content.localPositionOf(view, Offset.Zero)
                val start = if (isVertical) origin.y else origin.x
                val length = if (isVertical) view.size.height else view.size.width
                (start + (length - state.viewportSize) * anchor).coerceIn(0f, state.maxValue.toFloat())
            }
        }
    }

    override suspend fun ScrollScope.performFling(initialVelocity: Float): Float {
        val from = state.value.toFloat()
        val wanted = if (snap == "paging") {
            tepSnapPage(from, initialVelocity, state.viewportSize, abs(initialVelocity) > 400)
        } else {
            val end = from + decay.calculateTargetValue(0f, initialVelocity)
            tepSnapPlace(places(), from, end, initialVelocity, store.nodes[handle]?.scrollAnchors?.snapsByOne == true) ?: end
        }
        val distance = wanted.coerceIn(0f, state.maxValue.toFloat()) - from
        var last = 0f
        AnimationState(0f, initialVelocity).animateTo(distance, spring(stiffness = Spring.StiffnessMediumLow)) {
            scrollBy(value - last)
            last = value
        }
        return 0f
    }
}
