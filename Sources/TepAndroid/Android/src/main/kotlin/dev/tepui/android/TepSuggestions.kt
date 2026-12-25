package dev.tepui.android

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.IntRect
import androidx.compose.ui.unit.IntSize
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Popup
import androidx.compose.ui.window.PopupPositionProvider
import androidx.compose.ui.window.PopupProperties

/** Over the page, under the text field that it is called beside and as wide. The field keeps the focus and the keyboard. */
@Composable
internal fun TepSuggestions(content: @Composable () -> Unit) {
    var width by remember { mutableIntStateOf(0) }
    val place = remember {
        object : PopupPositionProvider {
            override fun calculatePosition(anchorBounds: IntRect, windowSize: IntSize, layoutDirection: LayoutDirection, popupContentSize: IntSize): IntOffset {
                width = anchorBounds.width
                val fitsBelow = anchorBounds.bottom + popupContentSize.height <= windowSize.height
                val above = anchorBounds.top - popupContentSize.height
                return IntOffset(anchorBounds.left, if (fitsBelow || above < 0) anchorBounds.bottom else above)
            }
        }
    }
    Popup(popupPositionProvider = place, properties = PopupProperties(focusable = false, dismissOnClickOutside = false)) {
        val wide = if (width > 0) Modifier.width(with(LocalDensity.current) { width.toDp() }) else Modifier
        Surface(shape = MaterialTheme.shapes.small, color = MaterialTheme.colorScheme.surfaceContainer, shadowElevation = 4.dp, modifier = wide) {
            Box(Modifier.heightIn(max = 280.dp).verticalScroll(rememberScrollState()).padding(12.dp)) { content() }
        }
    }
}
