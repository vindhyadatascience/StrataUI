package dev.tepui.android

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.AnchoredDraggableState
import androidx.compose.foundation.gestures.DraggableAnchors
import androidx.compose.foundation.gestures.Orientation
import androidx.compose.foundation.gestures.anchoredDraggable
import androidx.compose.foundation.gestures.animateTo
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.widthIn
import androidx.compose.material3.BottomSheetDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Surface
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.runtime.snapshots.SnapshotStateMap
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.input.nestedscroll.NestedScrollConnection
import androidx.compose.ui.input.nestedscroll.NestedScrollSource
import androidx.compose.ui.input.nestedscroll.nestedScroll
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.Velocity
import androidx.compose.ui.unit.dp
import kotlin.math.roundToInt
import kotlinx.coroutines.launch

/** The sheets that a window shows over its page, by their handles. Null in a dialog, which has none. */
internal val LocalTepOpenSheets = staticCompositionLocalOf<SnapshotStateMap<Long, @Composable () -> Unit>?> { null }

/**
 * A sheet for `presentationBackgroundInteraction`: the page behind it can be used while the sheet is no higher than
 * [openThrough]. Material's own sheets always cover the page, or have to be around it. [heights] are the detents in dp,
 * the lowest first.
 */
@OptIn(ExperimentalFoundationApi::class, ExperimentalMaterial3Api::class)
@Composable
internal fun TepOpenSheet(
    heights: List<Float>,
    openThrough: Float,
    isLocked: Boolean,
    shape: Shape,
    color: Color,
    onDismiss: () -> Unit,
    content: @Composable () -> Unit,
) {
    val density = LocalDensity.current
    val scope = rememberCoroutineScope()
    // 0 is off the screen, and the others are the detents from 1 on.
    val state = remember { AnchoredDraggableState(0) }
    var room by remember { mutableIntStateOf(0) }
    var isUp by remember { mutableStateOf(false) }
    val dismiss by rememberUpdatedState(onDismiss)
    // As for other sheets, a detent is the height of the content.
    val more = 48.dp + WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding()
    fun pixels(detent: Int) = with(density) { (heights[(detent - 1).coerceIn(heights.indices)].dp + more).toPx() }

    LaunchedEffect(room, heights, isLocked, isUp, more) {
        if (room == 0) return@LaunchedEffect
        state.updateAnchors(
            DraggableAnchors {
                if (!isLocked || !isUp) 0 at room.toFloat()
                heights.indices.forEach { (it + 1) at (room - pixels(it + 1)).coerceAtLeast(0f) }
            },
        )
        if (!isUp) {
            state.animateTo(1)
            isUp = true
        }
    }
    LaunchedEffect(state) {
        snapshotFlow { isUp && state.settledValue == 0 }.collect { if (it) dismiss() }
    }
    BackHandler { if (!isLocked) scope.launch { state.animateTo(0) } }

    val scrolling = remember(state) {
        object : NestedScrollConnection {
            private fun drag(by: Float) = Offset(0f, state.dispatchRawDelta(by))

            override fun onPreScroll(available: Offset, source: NestedScrollSource) =
                if (available.y < 0 && source == NestedScrollSource.UserInput) drag(available.y) else Offset.Zero

            override fun onPostScroll(consumed: Offset, available: Offset, source: NestedScrollSource) =
                if (source == NestedScrollSource.UserInput) drag(available.y) else Offset.Zero

            override suspend fun onPreFling(available: Velocity): Velocity {
                val offset = state.requireOffset()
                if (state.anchors.positionOf(state.currentValue) == offset) return Velocity.Zero
                state.anchors.closestAnchor(offset + available.y / 10)?.let { state.animateTo(it) }
                return available
            }
        }
    }

    Box(Modifier.fillMaxSize().onSizeChanged { room = it.height }, contentAlignment = Alignment.TopCenter) {
        val target = state.targetValue
        if (target > 0 && heights[(target - 1).coerceIn(heights.indices)] > openThrough + 1) {
            Box(
                Modifier.fillMaxSize().background(BottomSheetDefaults.ScrimColor).pointerInput(isLocked, heights, openThrough) {
                    detectTapGestures {
                        val open = heights.indexOfLast { it <= openThrough + 1 } + 1
                        if (open > 0 || !isLocked) scope.launch { state.animateTo(open) }
                    }
                },
            )
        }
        Surface(
            modifier = Modifier
                .offset { IntOffset(0, if (state.offset.isNaN()) room else state.offset.roundToInt()) }
                .widthIn(max = BottomSheetDefaults.SheetMaxWidth)
                .fillMaxWidth()
                .height(with(density) { pixels(maxOf(state.currentValue, target, 1)).toDp() })
                .nestedScroll(scrolling)
                .anchoredDraggable(state, Orientation.Vertical)
                .testTag("tepui.sheet"),
            shape = shape,
            color = color,
            shadowElevation = 6.dp,
        ) {
            Column(Modifier.navigationBarsPadding(), horizontalAlignment = Alignment.CenterHorizontally) {
                BottomSheetDefaults.DragHandle()
                Box(Modifier.fillMaxSize(), contentAlignment = Alignment.TopCenter) { content() }
            }
        }
    }
}
