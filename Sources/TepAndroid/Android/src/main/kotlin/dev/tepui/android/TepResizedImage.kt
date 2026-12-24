package dev.tepui.android

import android.graphics.Bitmap
import android.graphics.BitmapShader
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.Rect
import android.graphics.RectF
import android.graphics.Shader
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.graphics.painter.Painter
import org.json.JSONObject

/** An `ImageResizing` of Swift. */
data class TepImageResizing(
    val top: Double, val leading: Double, val bottom: Double, val trailing: Double, val isTiled: Boolean,
    val x: Double, val y: Double, val width: Double, val height: Double, val scale: Double,
) {
    constructor(json: JSONObject) : this(
        json.optDouble("top", 0.0), json.optDouble("leading", 0.0), json.optDouble("bottom", 0.0), json.optDouble("trailing", 0.0),
        json.optBoolean("isTiled"), json.optDouble("x", 0.0), json.optDouble("y", 0.0), json.optDouble("width", 1.0),
        json.optDouble("height", 1.0), json.optDouble("scale", 1.0),
    )
}

/** Draws a bitmap whose edges keep their size, and whose middle stretches or repeats. [pixel] is how large a pixel of it is. */
internal class TepResizedImagePainter(
    private val bitmap: Bitmap, private val resizing: TepImageResizing, private val pixel: Float, private val isSmooth: Boolean,
) : Painter() {
    override val intrinsicSize = Size(bitmap.width * pixel, bitmap.height * pixel)

    /** Pixels `from` until `to` of the bitmap, which fill `start` until `end`, each copy as long as `tile`. */
    private class Part(val from: Int, val to: Int, val start: Float, val end: Float, val tile: Float, val shift: Float)

    private fun parts(pixels: Int, origin: Double, part: Double, before: Double, after: Double, length: Float): List<Part> {
        val zoom = pixel * resizing.scale.toFloat()
        val from = Math.round(origin * pixels).toInt().coerceIn(0, pixels - 1)
        val to = Math.round((origin + part) * pixels).toInt().coerceIn(from + 1, pixels)
        // In pixels of the bitmap; `density` is in `pixel` already.
        val first = Math.round(before).toInt().coerceIn(0, to - from)
        val last = Math.round(after).toInt().coerceIn(0, to - from - first)
        val room = if ((first + last) * zoom > length) length / ((first + last) * zoom) else 1f
        val start = first * zoom * room
        val end = length - last * zoom * room
        val middle = (to - last) - (from + first)
        val tile = if (resizing.isTiled) middle * zoom else end - start
        val shift = if (resizing.isTiled && first == 0 && tile > 0) (from * zoom) % tile else 0f
        return listOf(
            Part(from, from + first, 0f, start, start, 0f),
            Part(from + first, to - last, start, end, tile, shift),
            Part(to - last, to, end, length, length - end, 0f),
        ).filter { it.to > it.from && it.end > it.start && it.tile > 0 }
    }

    /** Caps are in points. */
    var pixelsPerPoint = 1.0

    override fun DrawScope.onDraw() {
        val canvas = drawContext.canvas.nativeCanvas
        val paint = Paint().apply { isFilterBitmap = isSmooth }
        val columns = parts(bitmap.width, resizing.x, resizing.width, resizing.leading * pixelsPerPoint, resizing.trailing * pixelsPerPoint, size.width)
        val rows = parts(bitmap.height, resizing.y, resizing.height, resizing.top * pixelsPerPoint, resizing.bottom * pixelsPerPoint, size.height)
        for (row in rows) for (column in columns) {
            val source = Rect(column.from, row.from, column.to, row.to)
            val place = RectF(column.start, row.start, column.end, row.end)
            if (column.tile >= place.width() && row.tile >= place.height() && !resizing.isTiled) {
                paint.shader = null
                canvas.drawBitmap(bitmap, source, place, paint)
                continue
            }
            val tile = if (source.width() == bitmap.width && source.height() == bitmap.height) bitmap
            else Bitmap.createBitmap(bitmap, source.left, source.top, source.width(), source.height())
            val matrix = Matrix()
            matrix.setScale(column.tile / source.width(), row.tile / source.height())
            matrix.postTranslate(column.start + column.shift, row.start + row.shift)
            paint.shader = BitmapShader(tile, Shader.TileMode.REPEAT, Shader.TileMode.REPEAT).apply { setLocalMatrix(matrix) }
            canvas.drawRect(place, paint)
        }
    }
}
