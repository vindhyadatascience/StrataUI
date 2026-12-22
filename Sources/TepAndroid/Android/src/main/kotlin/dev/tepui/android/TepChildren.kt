package dev.tepui.android

import androidx.compose.runtime.Composable
import androidx.compose.runtime.key
import androidx.compose.ui.Modifier
import androidx.compose.ui.layout.layout
import androidx.compose.ui.unit.Constraints
import android.content.res.Resources

/** Shows a view for each handle that keeps its state when others come and go before it. */
@Composable
internal inline fun List<Long>.forEachKeyed(content: @Composable (Long) -> Unit) {
    forEach { handle -> key(handle) { content(handle) } }
}

@Composable
internal inline fun List<Long>.forEachIndexedKeyed(content: @Composable (Int, Long) -> Unit) {
    forEachIndexed { index, handle -> key(handle) { content(index, handle) } }
}

/** About as large as Compose can measure. */
private const val LARGEST = 200_000

/**
 * For a view that scrolls vertically inside another that does, whose height is unlimited; Compose
 * refuses that. It becomes as tall as its content and leaves the scrolling to the outer one.
 */
internal fun Modifier.unboundedHeightToContent() = layout { measurable, constraints ->
    val limited = if (constraints.hasBoundedHeight) constraints else with(constraints) {
        Constraints.fitPrioritizingWidth(minWidth, maxWidth, minHeight.coerceAtMost(LARGEST), LARGEST)
    }
    val placeable = measurable.measure(limited)
    layout(placeable.width, placeable.height) { placeable.place(0, 0) }
}

internal fun Modifier.unboundedWidthToContent() = layout { measurable, constraints ->
    val limited = if (constraints.hasBoundedWidth) constraints else with(constraints) {
        Constraints.fitPrioritizingHeight(minWidth.coerceAtMost(LARGEST), LARGEST, minHeight, maxHeight)
    }
    val placeable = measurable.measure(limited)
    layout(placeable.width, placeable.height) { placeable.place(0, 0) }
}

/** The same for a lazy list, which has to scroll by itself to stay lazy: at most a window tall. */
internal fun Modifier.unboundedHeightToWindow() = layout { measurable, constraints ->
    val window = Resources.getSystem().displayMetrics.heightPixels
    val limited = if (constraints.hasBoundedHeight) constraints
    else constraints.copy(maxHeight = maxOf(window, constraints.minHeight))
    val placeable = measurable.measure(limited)
    layout(placeable.width, placeable.height) { placeable.place(0, 0) }
}
