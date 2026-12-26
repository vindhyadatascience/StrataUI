package dev.tepui.android

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.layout.Layout
import androidx.compose.ui.layout.Placeable
import androidx.compose.ui.layout.layout
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.constrainHeight
import androidx.compose.ui.unit.dp
import kotlin.math.max

/**
 * An `HStack` with a `Spacer`: the views get their widths first, and the spacers share what is left. The weights of a
 * `Row` can't do that, since a view that uses less than its share leaves a gap. Of several texts the longest gives way.
 */
@Composable
internal fun TepSpacedRow(node: TepWidgetNode, store: TepStore, bridge: TepEventBridge, modifier: Modifier, alignment: Alignment.Vertical) {
    val views = node.children.map { store.nodes[it] }
    val lengths = node.children.map { textLength(it, store) }
    fun priority(index: Int) = views[index]?.layoutPriority ?: 0f
    val order = views.indices.filter { views[it]?.kind != "spacer" }.sortedWith(compareBy({ -priority(it) }, { lengths[it] }))
    Layout(
        content = {
            node.children.forEachIndexedKeyed { index, child ->
                if (views[index]?.kind == "spacer") {
                    Spacer(Modifier)
                } else {
                    val height = if (tepFills(child, store, horizontal = false)) Modifier.fillMaxHeight() else Modifier
                    Box(height, propagateMinConstraints = true) { TepRenderNode(child, store, bridge) }
                }
            }
        },
        modifier = modifier,
    ) { measurables, constraints ->
        val gap = node.spacingDp.dp.roundToPx()
        val widths = views.map { if (it?.kind == "spacer") (it.widthDp ?: it.minLengthDp ?: 0f).dp.roundToPx() else 0 }.toIntArray()
        var left = constraints.maxWidth - gap * (views.size - 1) - widths.sum()
        val placeables = arrayOfNulls<Placeable>(views.size)
        order.forEachIndexed { place, index ->
            val sharing = if (lengths[index] == 0) 1 else order.drop(place).count { priority(it) == priority(index) }
            val most = if (constraints.hasBoundedWidth) max(left, 0) / sharing else Constraints.Infinity
            val placeable = measurables[index].measure(Constraints(maxWidth = most, maxHeight = constraints.maxHeight))
            placeables[index] = placeable
            widths[index] = placeable.width
            left -= placeable.width
        }
        if (constraints.hasBoundedWidth) {
            var spacers = views.count { it?.kind == "spacer" && it.widthDp == null }
            views.forEachIndexed { index, view ->
                if (view?.kind != "spacer" || view.widthDp != null) return@forEachIndexed
                val more = max(left, 0) / spacers--
                widths[index] += more
                left -= more
            }
        }
        val width = (widths.sum() + gap * (views.size - 1)).coerceIn(constraints.minWidth, constraints.maxWidth)
        val height = (placeables.maxOfOrNull { it?.height ?: 0 } ?: 0).coerceIn(constraints.minHeight, constraints.maxHeight)
        layout(width, height) {
            var x = 0
            widths.forEachIndexed { index, wide ->
                placeables[index]?.run { placeRelative(x, alignment.align(this.height, height)) }
                x += wide + gap
            }
        }
    }
}

/** Gives what is in it the height that it wants. Some views, such as lazy ones, can't tell theirs; they get what there is. */
internal fun Modifier.tepIdealHeight() = layout { measurable, constraints ->
    val ideal = runCatching { measurable.maxIntrinsicHeight(constraints.maxWidth) }.getOrNull()?.let(constraints::constrainHeight)
    val placeable = measurable.measure(if (ideal == null) constraints else constraints.copy(minHeight = ideal, maxHeight = ideal))
    layout(placeable.width, placeable.height) { placeable.place(0, 0) }
}
