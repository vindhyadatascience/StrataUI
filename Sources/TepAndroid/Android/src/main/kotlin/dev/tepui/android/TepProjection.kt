package dev.tepui.android

import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.graphics.Matrix
import androidx.compose.ui.graphics.drawscope.withTransform

/**
 * Draws the view through a matrix of three by three, in points from its top left corner. A point is a row, and the
 * third column is for perspective. Fingers still find the view where it is without it.
 */
internal fun Modifier.tepProjected(parts: List<Float>): Modifier = if (parts.size != 9) this else drawWithContent {
    val matrix = Matrix()
    for ((from, row) in listOf(0, 1, 3).withIndex()) for ((to, column) in listOf(0, 1, 3).withIndex()) {
        val scale = (if (from == 2) density else 1f) / (if (to == 2) density else 1f)
        matrix[row, column] = parts[from * 3 + to] * scale
    }
    withTransform({ transform(matrix) }) { this@drawWithContent.drawContent() }
}
