package dev.tepui.android

import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.Dp

internal data class TepSizedBoxScope(val maxWidth: Dp, val maxHeight: Dp, private val box: BoxScope) : BoxScope by box

/**
 * Tells what is in it how much room there is. `BoxWithConstraints` alone doesn't do so again when the density
 * changes and the pixels stay the same, as with another "Display size" in the settings of Android.
 */
@Composable
internal fun TepSizedBox(
    modifier: Modifier = Modifier, contentAlignment: Alignment = Alignment.TopStart, content: @Composable TepSizedBoxScope.() -> Unit,
) = BoxWithConstraints(modifier, contentAlignment) {
    val density = LocalDensity.current
    fun length(pixels: Int) = if (pixels == Constraints.Infinity) Dp.Infinity else with(density) { pixels.toDp() }
    TepSizedBoxScope(length(constraints.maxWidth), length(constraints.maxHeight), this).content()
}
