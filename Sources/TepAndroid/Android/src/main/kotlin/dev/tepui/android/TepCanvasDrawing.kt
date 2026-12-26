package dev.tepui.android

import android.content.Context
import android.graphics.Bitmap
import android.graphics.ColorMatrix
import android.graphics.ColorMatrixColorFilter
import android.graphics.Matrix
import android.graphics.Rect
import android.os.Build
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.material3.ColorScheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.BlendMode
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Canvas
import androidx.compose.ui.graphics.ClipOp
import androidx.compose.ui.graphics.Paint
import androidx.compose.ui.graphics.PathFillType
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.drawscope.CanvasDrawScope
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Fill
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.TextLayoutResult
import androidx.compose.ui.text.TextMeasurer
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.IntSize
import androidx.compose.ui.unit.dp
import kotlin.math.abs
import kotlin.math.floor
import kotlin.math.max
import kotlin.math.roundToInt
import kotlin.math.sqrt
import org.json.JSONArray
import org.json.JSONObject

// A `Canvas`: its commands one after the other, and its layers.

@Composable
internal fun TepCanvasNode(
    node: TepWidgetNode,
    colorScheme: ColorScheme,
    modifier: Modifier = Modifier,
) {
    val parsedCommands = remember(node.canvasCommandsJson) {
        node.canvasCommandsJson?.let { raw -> runCatching { JSONArray(raw) }.getOrNull() }
    }
    val textMeasurer = rememberTextMeasurer()
    TepCanvasText.themeStyle = MaterialTheme.typography.bodyMedium
    val context = LocalContext.current
    // Compose draws again for another block, so there is a new one only when something else is to be drawn.
    val draw: DrawScope.() -> Unit = remember(parsedCommands, colorScheme, textMeasurer, context) {
        {
            if (size.minDimension > 0f && parsedCommands != null) {
                with(TepCanvasPainter(parsedCommands, colorScheme, textMeasurer, context)) { drawFrom(0, Matrix(), 0) }
            }
        }
    }
    Canvas(modifier.clipToBounds().defaultMinSize(minWidth = 100.dp, minHeight = 100.dp), draw)
}

/** How many times smaller the picture is in which a layer is looked for. */
private const val SHRUNK = 8

private class TepCanvasPainter(
    private val commands: JSONArray,
    private val colors: ColorScheme,
    private val textMeasurer: TextMeasurer,
    private val context: Context,
) {
    /** Draws until the end of the layer, and returns where that is. `matrix` is from here to the whole canvas, which has `margin` pixels around it. */
    fun DrawScope.drawFrom(first: Int, matrix: Matrix, margin: Int): Int {
        val scale = density
        fun drawAt(text: TextLayoutResult, at: JSONObject, anchor: JSONObject?) = with(TepCanvasText) {
            drawCanvasText(
                text, at.optDouble("x").toFloat() * scale, at.optDouble("y").toFloat() * scale,
                anchor?.optDouble("x")?.toFloat() ?: 0f, anchor?.optDouble("y")?.toFloat() ?: 0f,
            )
        }
        val saved = ArrayDeque<Matrix>()
        var i = first - 1
        while (++i < commands.length()) {
            val cmd = commands.optJSONObject(i) ?: continue
            if (cmd.has("endLayer")) break
            val layer = cmd.optJSONObject("layer")?.optJSONObject("_0")
            if (layer != null) {
                i = drawLayer(layer, i + 1, matrix, margin)
                continue
            }
            val clipPath = cmd.optJSONObject("clipPath")
            if (clipPath != null) {
                val path = buildComposeCanvasPath(clipPath.optJSONArray("path") ?: continue, scale)
                if (clipPath.optBoolean("eoFill")) path.fillType = PathFillType.EvenOdd
                drawContext.canvas.clipPath(path, if (clipPath.optBoolean("isInverse")) ClipOp.Difference else ClipOp.Intersect)
                continue
            }
            if (cmd.optString("op") == "fillRect") {
                val c = parseCanvasColor(cmd.optJSONObject("color"), colors)
                drawRect(
                    color = c,
                    topLeft = Offset(cmd.optDouble("x").toFloat() * scale, cmd.optDouble("y").toFloat() * scale),
                    size = Size(cmd.optDouble("width").toFloat() * scale, cmd.optDouble("height").toFloat() * scale),
                )
                continue
            }
            if (cmd.has("save")) {
                drawContext.canvas.save()
                saved.addLast(Matrix(matrix))
                continue
            }
            if (cmd.has("restore")) {
                saved.removeLastOrNull()?.let {
                    drawContext.canvas.restore()
                    matrix.set(it)
                }
                continue
            }
            val translateObj = cmd.optJSONObject("translate")
            if (translateObj != null) {
                val x = translateObj.optDouble("x", 0.0).toFloat() * scale
                val y = translateObj.optDouble("y", 0.0).toFloat() * scale
                drawContext.canvas.translate(x, y)
                matrix.preTranslate(x, y)
                continue
            }
            val rotateObj = cmd.optJSONObject("rotate")
            if (rotateObj != null) {
                val deg = Math.toDegrees(rotateObj.optDouble("radians", 0.0)).toFloat()
                drawContext.canvas.rotate(deg)
                matrix.preRotate(deg)
                continue
            }
            val scaleObj = cmd.optJSONObject("scale")
            if (scaleObj != null) {
                val x = scaleObj.optDouble("x", 1.0).toFloat()
                val y = scaleObj.optDouble("y", 1.0).toFloat()
                drawContext.canvas.scale(x, y)
                matrix.preScale(x, y)
                continue
            }
            val clipRect = cmd.optJSONObject("clip")?.optJSONObject("rect")
            if (clipRect != null) {
                val o = clipRect.optJSONObject("origin")
                val s = clipRect.optJSONObject("size")
                if (o != null && s != null) {
                    val left = o.optDouble("x").toFloat() * scale
                    val top = o.optDouble("y").toFloat() * scale
                    val right = left + s.optDouble("width").toFloat() * scale
                    val bottom = top + s.optDouble("height").toFloat() * scale
                    drawContext.canvas.clipRect(left, top, right, bottom)
                }
                continue
            }
            val drawTextObj = cmd.optJSONObject("drawText")
            if (drawTextObj != null) {
                val text = drawTextObj.optString("text", "")
                val at = drawTextObj.optJSONObject("at")
                if (text.isNotEmpty() && at != null) {
                    val color = parseCanvasColor(drawTextObj.optJSONObject("color"), colors)
                    val label = TepCanvasText.label(text, drawTextObj.optDouble("fontSize", 13.0).coerceAtLeast(1.0), drawTextObj.optBoolean("isBold"))
                    label.getJSONArray("runs").getJSONObject(0).put("color", JSONObject())
                    drawAt(TepCanvasText.layout(textMeasurer, label, scale) { color }, at, drawTextObj.optJSONObject("anchor"))
                }
                continue
            }
            val styledTextObj = cmd.optJSONObject("styledText")
            if (styledTextObj != null) {
                val text = styledTextObj.optJSONObject("_0")
                val at = styledTextObj.optJSONObject("at")
                if (text != null && at != null) {
                    val layout = TepCanvasText.layout(textMeasurer, text, scale) { parseCanvasColor(it, colors) }
                    drawAt(layout, at, styledTextObj.optJSONObject("anchor"))
                }
                continue
            }
            val drawImageObj = cmd.optJSONObject("drawImage")
            if (drawImageObj != null) {
                val name = drawImageObj.optString("name", "")
                val at = drawImageObj.optJSONObject("at")
                if (name.isNotEmpty() && at != null) {
                    val bmp = cachedNamedBitmap(context, name)
                    if (bmp != null) {
                        val size = drawImageObj.optJSONObject("size")
                        val anchor = drawImageObj.optJSONObject("anchor")
                        val width = (size?.optDouble("width")?.toFloat() ?: (bmp.width * bmp.pointsPerPixel)) * scale
                        val height = (size?.optDouble("height")?.toFloat() ?: (bmp.height * bmp.pointsPerPixel)) * scale
                        val x = at.optDouble("x").toFloat() * scale - (anchor?.optDouble("x")?.toFloat() ?: 0f) * width
                        val y = at.optDouble("y").toFloat() * scale - (anchor?.optDouble("y")?.toFloat() ?: 0f) * height
                        drawImage(
                            image = bmp.asImageBitmap(),
                            dstOffset = IntOffset(x.roundToInt(), y.roundToInt()),
                            dstSize = IntSize(width.roundToInt().coerceAtLeast(1), height.roundToInt().coerceAtLeast(1)),
                        )
                    }
                }
                continue
            }
            val linearGradObj = cmd.optJSONObject("fillLinearGradient")
            if (linearGradObj != null) {
                val pathArr = linearGradObj.optJSONArray("path")
                val stopsArr = linearGradObj.optJSONArray("stops")
                val start = linearGradObj.optJSONObject("start")
                val end = linearGradObj.optJSONObject("end")
                if (pathArr != null && stopsArr != null && start != null && end != null) {
                    val path = buildComposeCanvasPath(pathArr, scale)
                    val colorStops = parseCanvasGradientStops(stopsArr, colors)
                    drawPath(
                        path = path,
                        brush = Brush.linearGradient(
                            colorStops = colorStops,
                            start = Offset(start.optDouble("x").toFloat() * scale, start.optDouble("y").toFloat() * scale),
                            end = Offset(end.optDouble("x").toFloat() * scale, end.optDouble("y").toFloat() * scale),
                        ),
                    )
                }
                continue
            }
            val radialGradObj = cmd.optJSONObject("fillRadialGradient")
            if (radialGradObj != null) {
                val pathArr = radialGradObj.optJSONArray("path")
                val stopsArr = radialGradObj.optJSONArray("stops")
                val center = radialGradObj.optJSONObject("center")
                if (pathArr != null && stopsArr != null && center != null) {
                    val path = buildComposeCanvasPath(pathArr, scale)
                    val colorStops = parseCanvasGradientStops(stopsArr, colors)
                    val endR = (radialGradObj.optDouble("endRadius", 10.0).toFloat() * scale).coerceAtLeast(1f)
                    drawPath(
                        path = path,
                        brush = Brush.radialGradient(
                            colorStops = colorStops,
                            center = Offset(center.optDouble("x").toFloat() * scale, center.optDouble("y").toFloat() * scale),
                            radius = endR,
                        ),
                    )
                }
                continue
            }
            val mesh = cmd.optJSONObject("mesh")
            if (mesh != null) {
                drawMesh(mesh.optJSONObject("_0") ?: continue, scale, colors)
                continue
            }
            val painting = cmd.optJSONObject("paint")
            if (painting != null) {
                val brush = canvasBrush(painting.optJSONObject("paint") ?: continue, scale, colors)
                val path = buildComposeCanvasPath(painting.optJSONArray("path") ?: continue, scale)
                if (painting.optBoolean("eoFill")) {
                    path.fillType = PathFillType.EvenOdd
                    if (Build.VERSION.SDK_INT < 31) path.addNothing()
                }
                val stroke = painting.optJSONObject("stroke")
                drawPath(path = path, brush = brush, style = if (stroke != null) canvasStroke(stroke, scale) else Fill)
                continue
            }
            val fillObj = cmd.optJSONObject("fill")
            val strokeObj = cmd.optJSONObject("stroke")
            val payload = fillObj ?: strokeObj ?: continue
            val isStroke = strokeObj != null
            val color = parseCanvasColor(payload.optJSONObject("color"), colors)
            val lineWidth = payload.optDouble("lineWidth", 1.0).toFloat() * scale
            val pathArr = payload.optJSONArray("path") ?: continue
            val path = buildComposeCanvasPath(pathArr, scale)
            if (isStroke) {
                drawPath(path = path, color = color, style = canvasStroke(payload, scale))
            } else {
                drawPath(path = path, color = color)
            }
        }
        repeat(saved.size) { drawContext.canvas.restore() }
        return i
    }

    private fun DrawScope.drawLayer(layer: JSONObject, first: Int, matrix: Matrix, margin: Int): Int {
        val effects = layer.optJSONArray("effects")?.let { all -> (0 until all.length()).mapNotNull { all.optJSONObject(it) } }.orEmpty()
        val paint = Paint().apply {
            alpha = layer.optDouble("opacity", 1.0).toFloat().coerceIn(0f, 1f)
            blendMode = blendModeNamed(layer.optString("blendMode"))
        }
        val canvas = drawContext.canvas
        if (effects.all { it.has("matrix") }) {
            if (effects.isNotEmpty()) {
                val all = ColorMatrix()
                effects.forEach { all.postConcat(ColorMatrix(rows(it))) }
                paint.asFrameworkPaint().colorFilter = ColorMatrixColorFilter(all)
            }
            var end = first
            mixed(paint) {
                canvas.nativeCanvas.saveLayer(null, it.asFrameworkPaint())
                end = drawFrom(first, Matrix(matrix), margin)
                canvas.nativeCanvas.restore()
            }
            return end
        }

        // What the paint of a layer can't do is done to its pixels.
        val reach = effects.sumOf { effect ->
            val shadow = effect.optJSONObject("shadow")?.optJSONObject("_0")
            val radius = shadow?.optDouble("radius") ?: effect.optJSONObject("blur")?.optDouble("radius") ?: 0.0
            3 * radius + max(abs(shadow?.optDouble("x") ?: 0.0), abs(shadow?.optDouble("y") ?: 0.0))
        }.times(density).roundToInt().coerceIn(0, 1000)
        val room = margin + reach
        var end = first
        fun picture(area: Rect, shrunk: Int): Bitmap {
            val bitmap = Bitmap.createBitmap((area.width() - 1) / shrunk + 1, (area.height() - 1) / shrunk + 1, Bitmap.Config.ARGB_8888)
            val inner = Canvas(bitmap.asImageBitmap())
            inner.scale(1f / shrunk)
            inner.translate(-area.left.toFloat(), -area.top.toFloat())
            inner.nativeCanvas.concat(matrix)
            CanvasDrawScope().draw(this, layoutDirection, inner, size) { end = drawFrom(first, Matrix(matrix), room) }
            return bitmap
        }
        // A small picture tells where something is drawn, so that the large one has only that and what the effects reach.
        val area = Rect(-room, -room, size.width.roundToInt() + room, size.height.roundToInt() + room)
        if (effects.none(::fillsClear)) {
            val drawn = drawnArea(picture(area, SHRUNK)) ?: return end
            drawn.set(drawn.left * SHRUNK, drawn.top * SHRUNK, drawn.right * SHRUNK, drawn.bottom * SHRUNK)
            drawn.offset(area.left, area.top)
            drawn.inset(-reach - SHRUNK, -reach - SHRUNK)
            if (!area.intersect(drawn)) return end
        }
        val bitmap = picture(area, 1)
        val pixels = IntArray(area.width() * area.height())
        bitmap.getPixels(pixels, 0, area.width(), 0, 0, area.width(), area.height())
        effects.forEach { apply(it, pixels, area.width(), area.height(), density) }
        bitmap.setPixels(pixels, 0, area.width(), 0, 0, area.width(), area.height())

        val back = Matrix()
        if (!matrix.invert(back)) return end
        canvas.save()
        canvas.nativeCanvas.concat(back)
        mixed(paint) { canvas.drawImage(bitmap.asImageBitmap(), Offset(area.left.toFloat(), area.top.toFloat()), it) }
        canvas.restore()
        return end
    }

    /** Whether an effect gives a color to what is far from everything drawn. */
    private fun fillsClear(effect: JSONObject): Boolean =
        effect.optJSONObject("shadow")?.optJSONObject("_0")?.optBoolean("isInverse") == true ||
            effect.optJSONObject("threshold")?.let { it.optDouble("min") <= 0 } == true

    /** The part of the picture that isn't clear. Null if all of it is. */
    private fun drawnArea(bitmap: Bitmap): Rect? {
        val row = IntArray(bitmap.width)
        var area: Rect? = null
        for (y in 0 until bitmap.height) {
            bitmap.getPixels(row, 0, row.size, 0, y, row.size, 1)
            val left = row.indexOfFirst { it != 0 }
            if (left < 0) continue
            val right = row.indexOfLast { it != 0 } + 1
            area = area?.apply { union(left, y, right, y + 1) } ?: Rect(left, y, right, y + 1)
        }
        return area
    }

    /**
     * Draws with the paint. Android 9 can't multiply: its own mode for that multiplies the opacities too. So what is
     * drawn is put on white there, which gives what is under it its colors, and then shows where nothing is under it.
     */
    private fun DrawScope.mixed(paint: Paint, draw: (Paint) -> Unit) {
        if (paint.blendMode != BlendMode.Multiply || Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) return draw(paint)
        val canvas = drawContext.canvas.nativeCanvas
        canvas.saveLayer(null, Paint().apply { blendMode = BlendMode.Modulate }.asFrameworkPaint())
        canvas.drawColor(android.graphics.Color.WHITE)
        draw(paint.apply { blendMode = BlendMode.SrcOver })
        canvas.restore()
        draw(paint.apply { blendMode = BlendMode.DstOver })
    }

    /** What Android adds is out of 255. */
    private fun rows(effect: JSONObject): FloatArray {
        val values = effect.optJSONObject("matrix")?.optJSONArray("_0")
        return FloatArray(20) { ((values?.optDouble(it, 0.0) ?: 0.0) * if (it % 5 == 4) 255 else 1).toFloat() }
    }

    private fun apply(effect: JSONObject, pixels: IntArray, width: Int, height: Int, density: Float) {
        effect.optJSONObject("blur")?.let { blur ->
            val radius = blur.optDouble("radius") * density
            // Clear pixels have no color to give to those around them.
            val parts = Array(4) { part ->
                IntArray(pixels.size) { at ->
                    val alpha = pixels[at] ushr 24
                    if (part == 0) alpha * 256 else ((pixels[at] ushr (24 - 8 * part)) and 255) * alpha * 256 / 255
                }
            }
            parts.forEach { blur(it, width, height, radius) }
            for (at in pixels.indices) {
                val alpha = parts[0][at]
                fun part(index: Int) = if (alpha == 0) 0 else (parts[index][at].toLong() * 255 / alpha).toInt().coerceIn(0, 255)
                pixels[at] = (((alpha + 128) / 256).coerceIn(0, 255) shl 24) or (part(1) shl 16) or (part(2) shl 8) or part(3)
            }
        }
        if (effect.has("matrix")) {
            val rows = rows(effect)
            for (at in pixels.indices) {
                val old = pixels[at]
                if (old ushr 24 == 0) continue
                fun value(row: Int): Int {
                    val sum = rows[row] * ((old shr 16) and 255) + rows[row + 1] * ((old shr 8) and 255) + rows[row + 2] * (old and 255) +
                        rows[row + 3] * (old ushr 24) + rows[row + 4]
                    return sum.roundToInt().coerceIn(0, 255)
                }
                pixels[at] = (value(15) shl 24) or (value(0) shl 16) or (value(5) shl 8) or value(10)
            }
        }
        effect.optJSONObject("threshold")?.let { threshold ->
            val color = parseCanvasColor(threshold.optJSONObject("color"), colors).toArgb()
            val opacities = threshold.optDouble("min") * 255..threshold.optDouble("max") * 255
            for (at in pixels.indices) pixels[at] = if ((pixels[at] ushr 24).toDouble() in opacities) color else 0
        }
        effect.optJSONObject("shadow")?.optJSONObject("_0")?.let { shadow ->
            val color = parseCanvasColor(shadow.optJSONObject("color"), colors)
            val of = IntArray(pixels.size) { (pixels[it] ushr 24) * 256 }
            blur(of, width, height, shadow.optDouble("radius") * density)
            val dx = (shadow.optDouble("x") * density).roundToInt()
            val dy = (shadow.optDouble("y") * density).roundToInt()
            val isAbove = shadow.optBoolean("isAbove")
            val isAlone = shadow.optBoolean("isAlone")
            val isInverse = shadow.optBoolean("isInverse")
            for (y in 0 until height) for (x in 0 until width) {
                val fromX = x - dx
                val fromY = y - dy
                val part = if (fromX in 0 until width && fromY in 0 until height) of[fromY * width + fromX] / 65280f else 0f
                val opacity = (if (isInverse) 1 - part else part) * color.alpha
                val old = if (isAlone) 0 else pixels[y * width + x]
                val oldOpacity = (old ushr 24) / 255f
                val its = if (isAbove) opacity else opacity * (1 - oldOpacity)
                val own = if (isAbove) oldOpacity * (1 - opacity) else oldOpacity
                val sum = its + own
                fun mixed(new: Float, shift: Int): Int =
                    if (sum <= 0f) 0 else ((new * 255 * its + ((old shr shift) and 255) * own) / sum).roundToInt().coerceIn(0, 255)
                pixels[y * width + x] = ((sum * 255).roundToInt().coerceIn(0, 255) shl 24) or
                    (mixed(color.red, 16) shl 16) or (mixed(color.green, 8) shl 8) or mixed(color.blue, 0)
            }
        }
    }

    /** Three means one after the other are nearly a normal distribution with this deviation. */
    private fun blur(values: IntArray, width: Int, height: Int, deviation: Double) {
        val box = floor(deviation * 3 * sqrt(2 * Math.PI) / 4 + 0.5).toInt()
        if (box < 2) return
        val copy = IntArray(max(width, height))
        fun line(start: Int, count: Int, step: Int, size: Int) {
            val before = size / 2
            var sum = 0L
            for (at in 0 until count) copy[at] = values[start + at * step]
            for (at in 0 until minOf(size - before, count)) sum += copy[at]
            for (at in 0 until count) {
                values[start + at * step] = (sum / size).toInt()
                if (at + size - before < count) sum += copy[at + size - before]
                if (at - before >= 0) sum -= copy[at - before]
            }
        }
        for (pass in 0 until 3) {
            // An even box is not in the middle: the second one goes the other way, and the last is one wider.
            val size = if (box % 2 == 0 && pass == 2) box + 1 else box
            val turnsBack = box % 2 == 0 && pass == 1
            for (y in 0 until height) if (turnsBack) line(y * width + width - 1, width, -1, size) else line(y * width, width, 1, size)
            for (x in 0 until width) if (turnsBack) line((height - 1) * width + x, height, -width, size) else line(x, height, width, size)
        }
    }

    /** Android before 10 has only some of them, and mixes nothing for the others. */
    private fun blendModeNamed(name: String): BlendMode = when (name) {
        "clear" -> BlendMode.Clear
        "copy" -> BlendMode.Src
        "sourceIn" -> BlendMode.SrcIn
        "sourceOut" -> BlendMode.SrcOut
        "sourceAtop" -> BlendMode.SrcAtop
        "destinationOver" -> BlendMode.DstOver
        "destinationIn" -> BlendMode.DstIn
        "destinationOut" -> BlendMode.DstOut
        "destinationAtop" -> BlendMode.DstAtop
        "xor" -> BlendMode.Xor
        "plusLighter" -> BlendMode.Plus
        "multiply" -> BlendMode.Multiply
        "screen" -> BlendMode.Screen
        "overlay" -> BlendMode.Overlay
        "darken", "plusDarker" -> BlendMode.Darken
        "lighten" -> BlendMode.Lighten
        "colorDodge" -> BlendMode.ColorDodge
        "colorBurn" -> BlendMode.ColorBurn
        "hardLight" -> BlendMode.Hardlight
        "softLight" -> BlendMode.Softlight
        "difference" -> BlendMode.Difference
        "exclusion" -> BlendMode.Exclusion
        "hue" -> BlendMode.Hue
        "saturation" -> BlendMode.Saturation
        "color" -> BlendMode.Color
        "luminosity" -> BlendMode.Luminosity
        else -> BlendMode.SrcOver
    }
}
