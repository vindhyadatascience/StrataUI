package dev.tepui.android

import android.content.Context
import androidx.compose.material3.Typography
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.TextLayoutResult
import androidx.compose.ui.text.TextMeasurer
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.drawText
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.font.createFontFamilyResolver
import androidx.compose.ui.text.style.BaselineShift
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.text.style.ResolvedTextDirection
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.sp
import org.json.JSONArray
import org.json.JSONObject
import kotlin.math.ceil

/** The texts of canvases, `CanvasText` in Swift: measured for the app, and drawn the same way. */
internal object TepCanvasText {
    /** Of the theme that a canvas was shown with last. Texts are measured outside of any theme. */
    var themeStyle: TextStyle = Typography().bodyMedium

    private var measurer: Pair<Density, TextMeasurer>? = null

    private fun measurer(context: Context): TextMeasurer {
        val density = Density(context)
        measurer?.let { (known, measurer) -> if (known.density == density.density && known.fontScale == density.fontScale) return measurer }
        return TextMeasurer(createFontFamilyResolver(context), density, LayoutDirection.Ltr).also { measurer = density to it }
    }

    /** One line in one style, as `drawText` has it. */
    fun label(text: String, size: Double, isBold: Boolean): JSONObject = JSONObject().put(
        "runs", JSONArray().put(JSONObject().put("text", text).put("size", size).put("weight", if (isBold) 600 else 400)),
    )

    fun layout(measurer: TextMeasurer, text: JSONObject, density: Float, color: (JSONObject) -> Color = { Color.Black }): TextLayoutResult {
        val runs = text.getJSONArray("runs")
        val shown = buildAnnotatedString {
            for (index in 0 until runs.length()) {
                val run = runs.getJSONObject(index)
                val lines = listOfNotNull(
                    TextDecoration.Underline.takeIf { run.optBoolean("isUnderlined") },
                    TextDecoration.LineThrough.takeIf { run.optBoolean("isStruckThrough") },
                )
                val size = run.getDouble("size").toFloat()
                withStyle(
                    SpanStyle(
                        color = run.optJSONObject("color")?.let(color) ?: Color.Unspecified,
                        fontSize = size.sp,
                        fontWeight = FontWeight(run.optInt("weight", 400).coerceIn(1, 1000)),
                        fontStyle = if (run.optBoolean("isItalic")) FontStyle.Italic else FontStyle.Normal,
                        fontFamily = tepFontFamily(run.optBoolean("isMonospaced"), run.optBoolean("isSerif"), run.optDouble("fontWidth", 0.0).toFloat()),
                        textGeometricTransform = tepFontTransform(
                            run.optBoolean("isMonospaced"), run.optBoolean("isSerif"), run.optDouble("fontWidth", 0.0).toFloat(),
                        ),
                        letterSpacing = run.optDouble("tracking", 0.0).toFloat().sp,
                        baselineShift = run.optDouble("baselineOffset", 0.0).toFloat().takeIf { it != 0f && size > 0 }?.let { BaselineShift(it / size) },
                        background = run.optJSONObject("background")?.let(color) ?: Color.Unspecified,
                        textDecoration = if (lines.isEmpty()) null else TextDecoration.combine(lines),
                    ),
                ) { append(run.getString("text")) }
            }
        }
        val size = (0 until runs.length()).maxOfOrNull { runs.getJSONObject(it).getDouble("size") }?.toFloat() ?: 14f
        val width = if (text.has("width")) ceil(text.getDouble("width") * density).toInt().coerceIn(0, 100_000) else null
        return measurer.measure(
            text = shown,
            style = themeStyle.copy(
                fontSize = size.sp, lineHeight = TextUnit.Unspecified, letterSpacing = 0.sp,
                textAlign = when (text.optInt("alignment")) {
                    1 -> TextAlign.Center
                    2 -> TextAlign.End
                    else -> TextAlign.Start
                },
            ),
            overflow = if (text.has("lineLimit")) TextOverflow.Ellipsis else TextOverflow.Clip,
            maxLines = if (text.has("lineLimit")) text.getInt("lineLimit").coerceAtLeast(1) else Int.MAX_VALUE,
            constraints = if (width == null) Constraints() else Constraints(minWidth = width, maxWidth = width),
        )
    }

    private fun TextLayoutResult.left() = (0 until lineCount).minOfOrNull(::getLineLeft) ?: 0f
    private fun TextLayoutResult.right() = (0 until lineCount).maxOfOrNull(::getLineRight) ?: 0f

    /** [x], [y] and the results are in pixels. The anchor is a part of the lines, not of the width they are in. */
    fun DrawScope.drawCanvasText(layout: TextLayoutResult, x: Float, y: Float, anchorX: Float, anchorY: Float) {
        val left = layout.left()
        drawText(
            layout,
            topLeft = Offset(
                x - (if (anchorX != 0f) left else 0f) - anchorX * (layout.right() - left),
                y - anchorY * layout.size.height,
            ),
        )
    }

    fun measure(context: Context, text: String): String {
        val density = Density(context).density
        val result = layout(measurer(context), JSONObject(text), density)
        fun points(pixels: Float) = (pixels / density).toDouble()
        val lines = JSONArray()
        for (line in 0 until result.lineCount) {
            val start = result.getLineStart(line)
            val end = result.getLineEnd(line, visibleEnd = false)
            val isRtl = result.getParagraphDirection(start) == ResolvedTextDirection.Rtl
            val edges = JSONArray()
            for (offset in start..end) {
                // The end of a line is the start of the next one.
                val x = if (offset < end || line == result.lineCount - 1) {
                    result.getHorizontalPosition(offset, usePrimaryDirection = true)
                } else if (isRtl) result.getLineLeft(line) else result.getLineRight(line)
                edges.put(points(x))
            }
            val baseline = result.getLineBaseline(line)
            lines.put(
                JSONObject().put("start", start).put("end", end)
                    .put("x", points(result.getLineLeft(line))).put("width", points(result.getLineRight(line) - result.getLineLeft(line)))
                    .put("baseline", points(baseline)).put("ascent", points(baseline - result.getLineTop(line)))
                    .put("descent", points(result.getLineBottom(line) - baseline)).put("edges", edges),
            )
        }
        return JSONObject().put("width", points(result.right() - result.left())).put("height", points(result.size.height.toFloat()))
            .put("isTruncated", result.didOverflowHeight || (0 until result.lineCount).any(result::isLineEllipsized))
            .put("lines", lines).toString()
    }
}
