package dev.tepui.android

import androidx.compose.foundation.layout.Box
import androidx.compose.runtime.Composable
import androidx.compose.runtime.key
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.layout.IntrinsicMeasurable
import androidx.compose.ui.layout.Layout
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.constrainHeight
import androidx.compose.ui.unit.constrainWidth
import androidx.compose.ui.unit.dp
import kotlin.math.max
import kotlin.math.roundToInt

/** A view in a grid: where it is, how many columns it covers and where in that room it goes (0 to 1). */
internal data class TepGridCell(
    val handle: Long,
    val row: Int,
    val column: Int,
    val span: Int,
    val alignX: Float,
    val alignY: Float,
    /** Whether it takes all the width, or height, it can get. */
    val growsX: Boolean,
    val growsY: Boolean,
    /** Whether the grid is to leave its width, or height, out of account. */
    val unsizedX: Boolean,
    val unsizedY: Boolean,
)

private fun part(name: String?): Float? = when (name) {
    "leading", "top", "firstTextBaseline", "listRowSeparatorLeading" -> 0f
    "trailing", "bottom", "lastTextBaseline", "listRowSeparatorTrailing" -> 1f
    "center" -> 0.5f
    else -> null
}

internal fun tepGridCells(
    grid: TepWidgetNode,
    nodes: Map<Long, TepWidgetNode>,
    growsX: (Long) -> Boolean,
    growsY: (Long) -> Boolean,
): List<TepGridCell> {
    val rows = grid.children.mapNotNull { handle -> nodes[handle]?.let { handle to it } }
    val columnAlignments = mutableMapOf<Int, Float>()
    var columns = 1
    for ((_, row) in rows) {
        if (row.kind != "gridRow") continue
        var column = 0
        for (cell in row.children) {
            val node = nodes[cell] ?: continue
            part(node.gridColumnAlignment)?.let { columnAlignments[column] = it }
            column += node.gridCellColumns
        }
        columns = max(columns, column)
    }
    val gridY = part(grid.alignment?.substringBefore('_')) ?: 0.5f
    val gridX = part(grid.alignment?.substringAfter('_')) ?: 0.5f
    return rows.flatMapIndexed { index, (handle, row) ->
        fun cell(view: Long, node: TepWidgetNode, column: Int, span: Int, alignY: Float) = TepGridCell(
            handle = view, row = index, column = column, span = span,
            alignX = node.gridCellAnchorX ?: columnAlignments[column].takeIf { row.kind == "gridRow" } ?: gridX,
            alignY = node.gridCellAnchorY ?: alignY,
            growsX = growsX(view), growsY = growsY(view),
            unsizedX = node.gridCellUnsizedHorizontally, unsizedY = node.gridCellUnsizedVertically,
        )
        if (row.kind != "gridRow") {
            listOf(cell(handle, row, 0, columns, gridY))
        } else {
            var column = 0
            row.children.mapNotNull { view ->
                nodes[view]?.let { node ->
                    cell(view, node, column, node.gridCellColumns, part(row.verticalAlignment) ?: gridY).also { column += it.span }
                }
            }
        }
    }
}

/**
 * Divides `room` among columns that want these widths, or all they can get (null): narrow ones get
 * theirs, and the others share the rest.
 */
internal fun tepShareWidth(wanted: List<Int?>, room: Int): List<Int> {
    val widths = MutableList(wanted.size) { 0 }
    var left = room
    val byWidth = wanted.indices.sortedBy { wanted[it] ?: Int.MAX_VALUE }
    byWidth.forEachIndexed { index, column ->
        val share = max(left, 0) / (byWidth.size - index)
        widths[column] = wanted[column]?.coerceAtMost(share) ?: share
        left -= widths[column]
    }
    return widths
}

/** A `Grid`: a column is as wide as its widest cell, a row as high as its highest. */
@Composable
internal fun TepGridLayout(
    cells: List<TepGridCell>,
    rowSpacing: Float,
    columnSpacing: Float,
    modifier: Modifier,
    content: @Composable (Long) -> Unit,
) {
    Layout(
        modifier = modifier,
        content = {
            cells.forEach { cell ->
                key(cell.handle) { Box(contentAlignment = Alignment.Center, propagateMinConstraints = true) { content(cell.handle) } }
            }
        },
    ) { measurables, constraints ->
        val columnGap = columnSpacing.dp.roundToPx()
        val rowGap = rowSpacing.dp.roundToPx()
        val columns = cells.maxOfOrNull { it.column + it.span } ?: 0
        val rows = (cells.maxOfOrNull { it.row } ?: -1) + 1
        if (columns == 0) return@Layout layout(constraints.minWidth, constraints.minHeight) {}

        // Views made while they are measured, such as lists, can't tell a width.
        fun widthOf(view: IntrinsicMeasurable): Int = try {
            view.maxIntrinsicWidth(Constraints.Infinity)
        } catch (_: IllegalStateException) {
            0
        }
        val natural = IntArray(columns)
        val grows = BooleanArray(columns)
        cells.forEachIndexed { index, cell ->
            if (cell.span != 1 || cell.unsizedX) return@forEachIndexed
            natural[cell.column] = max(natural[cell.column], widthOf(measurables[index]))
            if (cell.growsX) grows[cell.column] = true
        }
        cells.forEachIndexed { index, cell ->
            if (cell.span == 1 || cell.unsizedX) return@forEachIndexed
            val covered = cell.column until cell.column + cell.span
            val missing = widthOf(measurables[index]) - covered.sumOf { natural[it] } - columnGap * (cell.span - 1)
            if (missing > 0 && covered.none { grows[it] }) natural[covered.last] += missing
            if (cell.growsX && covered.none { grows[it] }) covered.forEach { grows[it] = true }
        }
        val gaps = columnGap * (columns - 1)
        val widths = if (constraints.hasBoundedWidth) {
            tepShareWidth(List(columns) { if (grows[it]) null else natural[it] }, constraints.maxWidth - gaps)
        } else {
            natural.toList()
        }
        fun roomOf(cell: TepGridCell) = (cell.column until cell.column + cell.span).sumOf { widths[it] } + columnGap * (cell.span - 1)

        // Those that take what they get are measured when the others have made the rows.
        val placeables = arrayOfNulls<androidx.compose.ui.layout.Placeable>(cells.size)
        val heights = IntArray(rows)
        fun measure(index: Int, minHeight: Int, maxHeight: Int) {
            val room = roomOf(cells[index])
            placeables[index] = measurables[index].measure(
                Constraints(if (cells[index].growsX) room else 0, room, minHeight, maxHeight),
            )
        }
        cells.forEachIndexed { index, cell ->
            if (cell.growsY || cell.unsizedY) return@forEachIndexed
            measure(index, 0, constraints.maxHeight)
            heights[cell.row] = max(heights[cell.row], placeables[index]!!.height)
        }
        val open = (0 until rows).filter { row -> heights[row] == 0 && cells.any { it.row == row && it.growsY && !it.unsizedY } }
        if (constraints.hasBoundedHeight && open.isNotEmpty()) {
            val share = (constraints.maxHeight - heights.sum() - rowGap * (rows - 1)).coerceAtLeast(0) / open.size
            open.forEach { heights[it] = share }
        }
        cells.forEachIndexed { index, cell ->
            if (placeables[index] != null) return@forEachIndexed
            if (heights[cell.row] > 0) {
                measure(index, if (cell.growsY) heights[cell.row] else 0, heights[cell.row])
            } else {
                measure(index, 0, constraints.maxHeight)
                heights[cell.row] = max(heights[cell.row], placeables[index]!!.height)
            }
        }

        val width = widths.sum() + gaps
        val height = heights.sum() + rowGap * (rows - 1)
        layout(constraints.constrainWidth(width), constraints.constrainHeight(height)) {
            cells.forEachIndexed { index, cell ->
                val view = placeables[index] ?: return@forEachIndexed
                val x = (0 until cell.column).sumOf { widths[it] } + columnGap * cell.column
                val y = (0 until cell.row).sumOf { heights[it] } + rowGap * cell.row
                view.placeRelative(
                    x + ((roomOf(cell) - view.width) * cell.alignX).roundToInt(),
                    y + ((heights[cell.row] - view.height) * cell.alignY).roundToInt(),
                )
            }
        }
    }
}
