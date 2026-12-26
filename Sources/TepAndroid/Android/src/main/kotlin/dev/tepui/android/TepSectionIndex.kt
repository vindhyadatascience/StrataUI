package dev.tepui.android

import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.verticalDrag
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.launch

/** `sectionIndexLabel` of a section, and whether a list has `listSectionIndexVisibility(.hidden)`. */
data class TepListIndex(val label: String? = null, val isHidden: Boolean = false)

internal val tepSectionIndexWidth = 24.dp

/** The labels at the side of a list, with the places of their sections in it. A tap or drag on them scrolls there. */
@Composable
internal fun TepSectionIndex(entries: List<Pair<String, Int>>, listState: LazyListState, modifier: Modifier = Modifier) {
    val scope = rememberCoroutineScope()
    val current by rememberUpdatedState(entries)
    BoxWithConstraints(modifier.width(tepSectionIndexWidth).fillMaxHeight(), contentAlignment = Alignment.Center) {
        val line = 16.dp
        // Where not all have room, every second or third one stands for those after it.
        val step = generateSequence(1) { it + 1 }.first { line * ((entries.size + it - 1) / it) <= maxHeight || it >= entries.size }
        Column(
            modifier = Modifier.fillMaxWidth().pointerInput(listState) {
                awaitEachGesture {
                    var last = -1
                    fun go(y: Float) {
                        val index = (y / size.height * current.size).toInt().coerceIn(0, current.lastIndex)
                        if (index == last) return
                        last = index
                        scope.launch { listState.scrollToItem(current[index].second) }
                    }
                    val down = awaitFirstDown()
                    down.consume()
                    go(down.position.y)
                    verticalDrag(down.id) { it.consume(); go(it.position.y) }
                }
            },
            verticalArrangement = Arrangement.Center,
        ) {
            entries.filterIndexed { index, _ -> index % step == 0 }.forEach { (label, place) ->
                Text(
                    text = label, maxLines = 1, textAlign = TextAlign.Center, fontSize = 11.sp, lineHeight = 16.sp,
                    fontWeight = FontWeight.SemiBold, color = MaterialTheme.colorScheme.primary,
                    modifier = Modifier.fillMaxWidth().height(line)
                        .semantics { onClick { scope.launch { listState.scrollToItem(place) }; true } },
                )
            }
        }
    }
}
