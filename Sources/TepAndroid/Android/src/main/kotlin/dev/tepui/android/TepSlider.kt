package dev.tepui.android

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.size
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Slider
import androidx.compose.material3.SliderColors
import androidx.compose.material3.SliderDefaults
import androidx.compose.material3.SliderState
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.layout.Layout
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import org.json.JSONObject
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

data class TepSliderTick(val value: Double, val label: String?)

/** What a slider has besides its value, range and step. */
data class TepSliderDetails(
    val ticks: List<TepSliderTick>, val neutralValue: Double?, val enabledLower: Double?, val enabledUpper: Double?,
    val hidesThumb: Boolean,
) {
    constructor(json: JSONObject) : this(
        json.optJSONArray("ticks")?.let { all ->
            (0 until all.length()).map { index ->
                val tick = all.getJSONObject(index)
                TepSliderTick(tick.getDouble("value"), if (tick.isNull("label")) null else tick.getString("label"))
            }
        } ?: emptyList(),
        json.number("neutralValue"), json.number("enabledLower"), json.number("enabledUpper"), json.optBoolean("hidesThumb"),
    )
}

private fun JSONObject.number(name: String): Double? = if (isNull(name)) null else getDouble(name)

@OptIn(ExperimentalMaterial3Api::class)
@Composable
internal fun TepSlider(
    node: TepWidgetNode, steps: Int, colors: SliderColors, modifier: Modifier, onHeld: (Boolean) -> Unit, onChange: (Double) -> Unit,
) {
    val details = node.sliderDetails
    val low = node.rangeLower
    val length = max(node.rangeUpper - low, 1e-9)
    val interactions = remember { MutableInteractionSource() }
    var isHeld by remember { mutableStateOf(false) }
    val held by rememberUpdatedState(onHeld)
    val slider: @Composable (Modifier) -> Unit = { own ->
        Slider(
            value = node.doubleValue.toFloat(),
            onValueChange = {
                if (!isHeld) {
                    isHeld = true
                    held(true)
                }
                onChange(it.toDouble().coerceIn(details?.enabledLower ?: low, max(details?.enabledUpper ?: node.rangeUpper, details?.enabledLower ?: low)))
            },
            onValueChangeFinished = {
                if (isHeld) {
                    isHeld = false
                    held(false)
                }
            },
            valueRange = low.toFloat()..(low + length).toFloat(),
            steps = steps,
            enabled = !node.isDisabled,
            interactionSource = interactions,
            thumb = {
                if (details?.hidesThumb == true) Spacer(Modifier.size(4.dp, 44.dp))
                else SliderDefaults.Thumb(interactionSource = interactions, colors = colors, enabled = !node.isDisabled)
            },
            track = { state ->
                if (details == null || details.neutralValue == null && !details.hidesThumb && details.ticks.isEmpty()) {
                    SliderDefaults.Track(sliderState = state, colors = colors, enabled = !node.isDisabled)
                } else {
                    TepSliderTrack(state, details, low, length, steps, !node.isDisabled, colors)
                }
            },
            modifier = own,
        )
    }
    if (details == null || details.ticks.none { it.label != null }) {
        slider(modifier)
        return
    }
    Column(modifier) {
        slider(Modifier.fillMaxWidth())
        val labels = details.ticks.filter { it.label != null }
        Layout(content = {
            for (tick in labels) Text(tick.label ?: "", style = MaterialTheme.typography.labelSmall, maxLines = 1)
        }, modifier = Modifier.fillMaxWidth()) { measurables, constraints ->
            val texts = measurables.map { it.measure(Constraints(maxWidth = constraints.maxWidth)) }
            layout(constraints.maxWidth, texts.maxOf { it.height }) {
                texts.forEachIndexed { index, text ->
                    val part = (labels[index].value - low) / length
                    // The track ends where the middle of the thumb can go.
                    val middle = 2.dp.toPx() + part * (constraints.maxWidth - 4.dp.toPx())
                    text.placeRelative((middle - text.width / 2).roundToInt().coerceIn(0, max(0, constraints.maxWidth - text.width)), 0)
                }
            }
        }
    }
}

/** A track that is filled from a value in it, and has marks at some values. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun TepSliderTrack(
    state: SliderState, details: TepSliderDetails, low: Double, length: Double, steps: Int, enabled: Boolean, colors: SliderColors,
) {
    val filled = if (enabled) colors.activeTrackColor else colors.disabledActiveTrackColor
    val empty = if (enabled) colors.inactiveTrackColor else colors.disabledInactiveTrackColor
    val onFilled = if (enabled) colors.activeTickColor else colors.disabledActiveTickColor
    val onEmpty = if (enabled) colors.inactiveTickColor else colors.disabledInactiveTickColor
    Canvas(Modifier.fillMaxWidth().height(16.dp)) {
        fun x(value: Double): Float {
            val part = ((value - low) / length).coerceIn(0.0, 1.0).toFloat()
            return size.width * if (layoutDirection == LayoutDirection.Rtl) 1 - part else part
        }
        val from = x(details.neutralValue ?: low)
        val to = x(state.value.toDouble())
        // Material leaves this much free next to the thumb.
        val gap = if (details.hidesThumb) 0f else 8.dp.toPx()
        val round = CornerRadius(size.height / 2)
        fun part(start: Float, end: Float, isFilled: Boolean) {
            if (end > start) drawRoundRect(if (isFilled) filled else empty, Offset(start, 0f), Size(end - start, size.height), round)
        }
        val start = min(from, to)
        val end = max(from, to)
        val before = if (to <= from) gap else 0f
        val after = if (to >= from) gap else 0f
        part(0f, start - before, false)
        part(end + after, size.width, false)
        part(start + before, end - after, true)
        val marks = details.ticks.map { it.value }.ifEmpty { if (steps > 0) (0..steps + 1).map { low + length * it / (steps + 1) } else emptyList() }
        for (mark in marks) {
            val middle = x(mark).coerceIn(size.height / 2, size.width - size.height / 2)
            if (kotlin.math.abs(middle - to) > gap || details.hidesThumb) {
                drawCircle(if (middle in start..end) onFilled else onEmpty, 2.dp.toPx(), Offset(middle, size.height / 2))
            }
        }
    }
}
