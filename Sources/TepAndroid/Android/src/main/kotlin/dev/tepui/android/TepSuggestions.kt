package dev.tepui.android

import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.relocation.BringIntoViewRequester
import androidx.compose.foundation.relocation.bringIntoViewRequester
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.MutableState
import androidx.compose.runtime.compositionLocalOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.input.key.Key
import androidx.compose.ui.input.key.KeyEventType
import androidx.compose.ui.input.key.isAltPressed
import androidx.compose.ui.input.key.isCtrlPressed
import androidx.compose.ui.input.key.isMetaPressed
import androidx.compose.ui.input.key.isShiftPressed
import androidx.compose.ui.input.key.key
import androidx.compose.ui.input.key.onPreviewKeyEvent
import androidx.compose.ui.input.key.type
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.IntRect
import androidx.compose.ui.unit.IntSize
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Popup
import androidx.compose.ui.window.PopupPositionProvider
import androidx.compose.ui.window.PopupProperties

/** The suggestion that the arrow keys are at. Its window can't have the focus: that would close the keyboard. */
internal val LocalTepMarkedSuggestion = compositionLocalOf<Long?> { null }

/** Down and Up mark one of the suggestions, Return chooses it, and Escape puts them away. */
internal fun Modifier.tepSuggestionKeys(popover: Long, store: TepStore, bridge: TepEventBridge, marked: MutableState<Long?>): Modifier =
    onPreviewKeyEvent { event ->
        val parts = store.nodes[popover]?.children.orEmpty()
        val choices = parts.drop(1).flatMap { store.buttonsIn(it) }
        val at = choices.indexOf(marked.value)
        if (event.type != KeyEventType.KeyDown || event.isShiftPressed || event.isCtrlPressed || event.isAltPressed || event.isMetaPressed) {
            return@onPreviewKeyEvent false
        }
        when (event.key) {
            Key.DirectionDown -> {
                // In a field of several lines the cursor goes down.
                if (choices.isEmpty() || (at < 0 && store.hasTallField(parts.first()))) return@onPreviewKeyEvent false
                marked.value = choices[minOf(at + 1, choices.lastIndex)]
                true
            }
            Key.DirectionUp -> {
                if (at < 0) return@onPreviewKeyEvent false
                marked.value = choices.getOrNull(at - 1)
                true
            }
            Key.Enter, Key.NumPadEnter -> {
                if (at < 0) return@onPreviewKeyEvent false
                marked.value = null
                bridge.onClick(choices[at])
                true
            }
            Key.Escape -> {
                marked.value = null
                bridge.onClick(popover)
                true
            }
            else -> false
        }
    }

private fun TepStore.buttonsIn(handle: Long): List<Long> {
    val node = nodes[handle] ?: return emptyList()
    return if (node.kind == "button") listOf(handle).filter { !node.isDisabled } else node.children.flatMap { buttonsIn(it) }
}

private fun TepStore.hasTallField(handle: Long): Boolean =
    nodes[handle]?.let { it.isMultiline || it.kind == "textEditor" || it.children.any { child -> hasTallField(child) } } == true

/** How a button in the suggestions shows that the arrow keys are at it, to screen readers too. */
@OptIn(ExperimentalFoundationApi::class)
@Composable
internal fun Modifier.tepMarkedSuggestion(handle: Long): Modifier {
    if (LocalTepMarkedSuggestion.current != handle) return this
    val place = remember { BringIntoViewRequester() }
    LaunchedEffect(handle) { place.bringIntoView() }
    return bringIntoViewRequester(place)
        .background(MaterialTheme.colorScheme.onSurface.copy(alpha = 0.12f), MaterialTheme.shapes.extraSmall)
        .semantics { selected = true }
}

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
