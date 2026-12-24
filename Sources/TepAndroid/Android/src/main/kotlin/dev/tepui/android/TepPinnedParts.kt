package dev.tepui.android

import androidx.compose.foundation.ScrollState
import androidx.compose.runtime.compositionLocalOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.layout.layout
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.zIndex
import kotlin.math.roundToInt

/** The closest scroll view, for headers and footers that stay in view. */
internal class TepPins(val scroll: ScrollState, val isVertical: Boolean, private val places: TepSnapTargets) {
    val content get() = places.content?.takeIf { it.isAttached }
}

internal val LocalTepPins = compositionLocalOf<TepPins?> { null }

/** How long the header and footer of a section are, with the spacing to the rows. */
internal class TepSectionEnds {
    var header = 0
    var footer = 0
}

/**
 * How far to move a header or footer that is `length` long at `start` of a scroll view's content, and at `local` of its
 * section, whose rows are at `rows`. As on Apple's, a header stops at their end and a footer at their start.
 */
internal fun tepPinShift(isHeader: Boolean, start: Float, length: Int, local: Float, rows: IntRange, scroll: Int, viewport: Int): Float =
    if (isHeader) (scroll - start).coerceIn(0f, maxOf(0f, rows.last - local - length))
    else (scroll + viewport - start - length).coerceIn(-maxOf(0f, local - rows.first), 0f)

/** For a header or footer that is a direct child of the section's column or row. */
internal fun Modifier.tepSectionPart(part: String, ends: TepSectionEnds, spacing: Dp, isVertical: Boolean, scroll: TepPins?): Modifier {
    val pins = scroll?.takeIf { it.isVertical == isVertical && part.startsWith("pinned") }
    return zIndex(if (pins == null) 0f else 1f).layout { measurable, constraints ->
        val placeable = measurable.measure(constraints)
        val taken = (if (isVertical) placeable.height else placeable.width) + spacing.roundToPx()
        if (part.endsWith("eader")) ends.header = taken else ends.footer = taken
        if (pins == null) return@layout layout(placeable.width, placeable.height) { placeable.place(0, 0) }
        layout(placeable.width, placeable.height) {
            val mirrored = !pins.isVertical && layoutDirection == LayoutDirection.Rtl
            val own = coordinates
            val section = own?.parentLayoutCoordinates
            val content = pins.content
            var shift = 0f
            if (own != null && section != null && content != null) {
                val inContent = content.localPositionOf(own, Offset.Zero)
                val inSection = section.localPositionOf(own, Offset.Zero)
                val length = if (pins.isVertical) placeable.height else placeable.width
                val room = if (pins.isVertical) section.size.height else section.size.width
                shift = tepPinShift(
                    isHeader = part == "pinnedHeader",
                    start = if (pins.isVertical) inContent.y else if (mirrored) content.size.width - inContent.x - length else inContent.x,
                    length = length,
                    local = if (pins.isVertical) inSection.y else if (mirrored) room - inSection.x - length else inSection.x,
                    rows = ends.header..(room - ends.footer),
                    scroll = pins.scroll.value,
                    viewport = pins.scroll.viewportSize,
                )
            }
            val by = shift.roundToInt()
            if (pins.isVertical) placeable.place(0, by) else placeable.place(if (mirrored) -by else by, 0)
        }
    }
}
