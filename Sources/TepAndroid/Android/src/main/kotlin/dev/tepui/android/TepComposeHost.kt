package dev.tepui.android

import androidx.compose.runtime.key
import android.view.SurfaceHolder
import android.view.SurfaceView
import android.view.View
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.foundation.layout.displayCutout
import androidx.compose.foundation.layout.systemBars
import androidx.compose.foundation.layout.union
import androidx.compose.ui.platform.LocalInputModeManager
import androidx.compose.ui.input.InputMode
import androidx.compose.ui.layout.findRootCoordinates
import androidx.compose.ui.graphics.ColorMatrix
import androidx.compose.ui.graphics.ColorFilter
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.graphics.BlendMode
import androidx.compose.ui.graphics.CompositingStrategy
import androidx.compose.ui.layout.layout
import androidx.compose.ui.layout.onPlaced
import androidx.compose.foundation.layout.size
import kotlin.math.roundToInt
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.CancellationException
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.semantics.traversalIndex
import androidx.compose.ui.semantics.isTraversalGroup
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.graphics.drawscope.drawIntoCanvas
import androidx.compose.ui.graphics.drawscope.translate
import androidx.compose.ui.graphics.drawscope.clipPath
import androidx.compose.ui.graphics.addOutline
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.Paint
import androidx.compose.ui.graphics.ClipOp
import android.graphics.BlurMaskFilter
import android.os.Build
import androidx.compose.foundation.text.selection.SelectionContainer
import androidx.compose.material3.ModalBottomSheetProperties
import androidx.compose.material3.SheetValue
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.ExperimentalComposeUiApi
import androidx.compose.ui.autofill.AutofillNode
import androidx.compose.ui.autofill.AutofillType
import androidx.compose.ui.input.nestedscroll.NestedScrollConnection
import androidx.compose.ui.input.nestedscroll.NestedScrollSource
import androidx.compose.ui.input.nestedscroll.nestedScroll
import androidx.compose.ui.layout.boundsInWindow
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.draganddrop.toAndroidDragEvent
import androidx.compose.ui.layout.positionInRoot
import androidx.compose.ui.platform.LocalAutofill
import androidx.compose.ui.platform.LocalAutofillTree
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.platform.LocalView
import android.annotation.SuppressLint
import android.content.ClipDescription
import android.graphics.BitmapFactory
import android.util.Base64
import androidx.activity.compose.BackHandler
import androidx.activity.compose.LocalOnBackPressedDispatcherOwner
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import androidx.lifecycle.compose.LocalLifecycleOwner
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.animateContentSize
import androidx.compose.animation.expandVertically
import androidx.compose.animation.shrinkVertically
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.tween
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.draganddrop.dragAndDropTarget
import androidx.compose.foundation.focusable
import androidx.compose.foundation.gestures.animateScrollBy
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.scrollBy
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.hoverable
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.foundation.gestures.detectVerticalDragGestures
import androidx.compose.foundation.LocalIndication
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.PressInteraction
import androidx.compose.foundation.interaction.collectIsHoveredAsState
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.relocation.BringIntoViewRequester
import androidx.compose.foundation.relocation.bringIntoViewRequester
import androidx.compose.foundation.ScrollState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.GenericShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.material3.pulltorefresh.PullToRefreshBox
import androidx.compose.runtime.*
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Alignment
import androidx.compose.ui.BiasAlignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draganddrop.DragAndDropEvent
import androidx.compose.ui.draganddrop.DragAndDropTarget
import androidx.compose.ui.draganddrop.mimeTypes
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.blur
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.drawWithCache
import androidx.compose.ui.focus.FocusDirection
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.RoundRect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.unit.constrain
import androidx.compose.ui.graphics.asAndroidBitmap
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.FilterQuality
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.PathFillType
import androidx.compose.ui.graphics.RadialGradientShader
import androidx.compose.ui.graphics.Shader
import androidx.compose.ui.graphics.ShaderBrush
import androidx.compose.ui.graphics.SweepGradientShader
import androidx.compose.ui.graphics.drawscope.Fill
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.RectangleShape
import androidx.compose.ui.graphics.Shadow
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.clipRect
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.input.key.Key
import androidx.compose.ui.input.key.KeyEventType
import androidx.compose.ui.input.key.isAltPressed
import androidx.compose.ui.input.key.isCtrlPressed
import androidx.compose.ui.input.key.isMetaPressed
import androidx.compose.ui.input.key.isShiftPressed
import androidx.compose.ui.input.key.key
import androidx.compose.ui.input.key.KeyEvent
import androidx.compose.ui.input.key.onKeyEvent
import androidx.compose.ui.input.key.onPreviewKeyEvent
import androidx.compose.ui.input.key.type
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.PointerIcon
import androidx.compose.ui.input.pointer.pointerHoverIcon
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.layout.Layout
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.layout.positionInWindow
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.semantics.setProgress
import androidx.compose.ui.semantics.ScrollAxisRange
import androidx.compose.ui.semantics.scrollBy
import androidx.compose.ui.semantics.verticalScrollAxisRange
import androidx.compose.ui.semantics.progressBarRangeInfo
import androidx.compose.ui.semantics.dismiss
import androidx.compose.ui.semantics.customActions
import androidx.compose.ui.semantics.ProgressBarRangeInfo
import androidx.compose.ui.semantics.CustomAccessibilityAction
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.SemanticsPropertyReceiver
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.semantics.testTag
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.LinkAnnotation
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.TextLinkStyles
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.style.BaselineShift
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.foundation.text.InlineTextContent
import androidx.compose.foundation.text.appendInlineContent
import androidx.compose.ui.text.Placeholder
import androidx.compose.ui.text.PlaceholderVerticalAlign
import androidx.compose.ui.text.withLink
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.em
import androidx.compose.ui.text.TextMeasurer
import androidx.compose.ui.text.TextLayoutResult
import androidx.compose.ui.text.TextRange
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.input.TextFieldValue
import androidx.compose.ui.text.input.TransformedText
import androidx.compose.ui.text.input.OffsetMapping
import androidx.compose.ui.text.input.VisualTransformation
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Constraints
import androidx.compose.material3.LocalContentColor
import androidx.compose.ui.unit.constrainHeight
import androidx.compose.ui.unit.constrainWidth
import androidx.compose.ui.unit.DpOffset
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.IntSize
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import java.lang.ref.WeakReference
import java.text.DateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale
import java.util.TimeZone
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject

private val LocalTepWindowWidthDp = compositionLocalOf { 360.dp }
private val LocalTepTextInputFocused = compositionLocalOf<MutableState<Boolean>> {
    mutableStateOf(false)
}
/** Whether the menu of a page's title is open, for the title to open it too. */
private val LocalTepTitleMenu = compositionLocalOf<MutableState<Boolean>?> { null }

private val LocalTepInToolbar = compositionLocalOf { false }

/** The room that `children` are in: a child with a larger fixed frame sticks out of it by the alignment. */
private data class TepRoom(val children: List<Long>, val alignment: Alignment)

private val LocalTepRoom = compositionLocalOf<TepRoom?> { null }
private val LocalTepHoistedToolbarHandles = compositionLocalOf<Set<Long>> { emptySet() }
private val LocalTepInHorizontalRow = compositionLocalOf { false }
private val LocalTepInList = compositionLocalOf { false }
/** The list that a row is in, which is told when the row is selected. */
private val LocalTepList = compositionLocalOf { 0L }
/** The color of the cards of a list. */
private val LocalTepListColor = compositionLocalOf<Color?> { null }
/** The least height of a list's rows, if the app set one. */
private val LocalTepMinRowHeight = compositionLocalOf<Double?> { null }
private val LocalTepAlternatesRows = compositionLocalOf { false }

/** Behind every other row of a list or table that asks for it. */
@Composable
private fun alternateRowColor(index: Int): Color =
    if (index % 2 == 1) MaterialTheme.colorScheme.onSurface.copy(alpha = 0.05f) else Color.Transparent
private val LocalTepInInsetList = compositionLocalOf { false }
private val LocalTepInVerticalScroll = compositionLocalOf { false }
private val LocalTepHasNoWidth = compositionLocalOf { false }
private val LocalTepInModal = compositionLocalOf { false }

/** The size of what shows of the closest scrolling container. */
private val LocalTepScrollViewport = compositionLocalOf<MutableState<IntSize>?> { null }
private val LocalTepSuppressedOffsetHandles = compositionLocalOf<Set<Long>> { emptySet() }

/**
 * Top-level Material 3 Jetpack Compose host for TepUI.
 *
 * Can serve as the root of an Android `ComponentActivity` OR be embedded incrementally
 * inside any existing Skip / Kotlin Compose screen (`NavHost`, tab, or dialog).
 */
@Composable
fun TepComposeHost(
    store: TepStore,
    bridge: TepEventBridge,
    modifier: Modifier = Modifier,
) {
    val isDark = isSystemInDarkTheme()
    val hostContext = LocalContext.current
    val catalogAccent = remember(hostContext) { tepResolveAssetCatalogAccentColors(hostContext) }
    val activeColorScheme = if (catalogAccent != null) {
        tepAccentColorScheme(
            base = MaterialTheme.colorScheme,
            lightAccent = catalogAccent.first,
            darkAccent = catalogAccent.second,
            isDark = isDark,
        )
    } else {
        MaterialTheme.colorScheme
    }
    MaterialTheme(colorScheme = activeColorScheme) {
    val textInputFocused = remember { mutableStateOf(false) }
    LaunchedEffect(bridge, isDark) {
        (bridge as? TepJniBridge)?.setColorScheme(isDark)
    }
    TepAccessibilitySettings(bridge)
    DisposableEffect(bridge) {
        val jniBridge = bridge as? TepJniBridge
        jniBridge?.startAsyncWakeups()
        onDispose {
            jniBridge?.stopAsyncWakeups()
        }
    }
    val lifecycle = LocalLifecycleOwner.current.lifecycle
    DisposableEffect(bridge, lifecycle) {
        val observer = LifecycleEventObserver { _, event ->
            when (event) {
                Lifecycle.Event.ON_RESUME -> bridge.setScenePhase(TepScenePhase.ACTIVE)
                Lifecycle.Event.ON_START, Lifecycle.Event.ON_PAUSE -> bridge.setScenePhase(TepScenePhase.INACTIVE)
                Lifecycle.Event.ON_STOP -> bridge.setScenePhase(TepScenePhase.BACKGROUND)
                else -> {}
            }
        }
        lifecycle.addObserver(observer)
        onDispose { lifecycle.removeObserver(observer) }
    }
    val hostView = LocalView.current
    val keepsScreenOn = store.keepsScreenOn
    DisposableEffect(hostView, keepsScreenOn) {
        hostView.keepScreenOn = keepsScreenOn
        onDispose { hostView.keepScreenOn = false }
    }
    DisposableEffect(hostContext) {
        hostContext.findActivity()?.let { TepPictures.activity = WeakReference(it) }
        onDispose { }
    }
    val showFiles = rememberTepFileDialogs(store, bridge)
    DisposableEffect(store, hostContext) {
        store.onHostCommand = {
            when (it) {
                is TepHostCommand.RequestFiles -> showFiles(it.request)
                is TepHostCommand.Sound -> TepSounds.perform(hostContext, it.request, bridge::onSoundFinished)
                else -> it.run(hostContext)
            }
        }
        onDispose { store.onHostCommand = null }
    }
    val onKey: (KeyEvent) -> Boolean = key@{ keyEvent ->
        if (keyEvent.type != KeyEventType.KeyDown) return@key false
        val wireKey = normalizeComposeKeyToWire(keyEvent.key)
        if (wireKey != null) {
            val matched = matchShortcutNode(
                store = store,
                keyName = wireKey,
                ctrlOrMeta = keyEvent.isCtrlPressed || keyEvent.isMetaPressed,
                shift = keyEvent.isShiftPressed,
                alt = keyEvent.isAltPressed,
                isTextInputFocused = textInputFocused.value,
                // Without Ctrl, with which a key types nothing.
                typed = keyEvent.nativeKeyEvent.run { getUnicodeChar(metaState and android.view.KeyEvent.META_SHIFT_MASK) }
                    .takeIf { it > 0 }?.let { String(Character.toChars(it)) },
            )
            if (matched != null) {
                val targetNode = store.nodes[matched]
                if (targetNode?.kind == "toggle") {
                    bridge.onBoolChanged(matched, !targetNode.isOn)
                } else {
                    bridge.onClick(matched)
                }
                return@key true
            }
        }
        if (keyEvent.key == Key.Escape) {
            val modal = findDismissableModalHandle(store)
            if (modal != null) {
                bridge.onClick(modal)
                return@key true
            }
            val nav = findPoppableNavigationStackHandle(store)
            if (nav != null) {
                bridge.onClick(nav)
                return@key true
            }
        }
        false
    }
    // While nothing in here has the focus, Compose gets no keys: these are the ones nobody took.
    DisposableEffect(hostView, store, bridge) {
        val listener = View.OnUnhandledKeyEventListener { _, event -> onKey(KeyEvent(event)) }
        hostView.addOnUnhandledKeyEventListener(listener)
        onDispose { hostView.removeOnUnhandledKeyEventListener(listener) }
    }
    val root = store.rootHandle
    TepSizedBox(modifier = modifier.fillMaxSize()) {
        val openSheets = remember { mutableStateMapOf<Long, @Composable () -> Unit>() }
        val (horizontalRegular, verticalRegular) = resolveWindowSizeClasses(maxWidth.value, maxHeight.value)
        LaunchedEffect(bridge, horizontalRegular, verticalRegular) {
            bridge.setSizeClasses(horizontalRegular, verticalRegular)
        }
        val viewportWidthInt = maxWidth.value.toInt()
        val viewportHeightInt = maxHeight.value.toInt()
        LaunchedEffect(bridge, viewportWidthInt, viewportHeightInt) {
            if (viewportWidthInt > 0 && viewportHeightInt > 0) {
                bridge.setViewportSize(maxWidth.value.toDouble(), maxHeight.value.toDouble())
            }
        }
        CompositionLocalProvider(
            LocalTepWindowWidthDp provides maxWidth,
            LocalTepTextInputFocused provides textInputFocused,
            LocalTepOpenSheets provides openSheets,
        ) {
            val rootNode = root?.let { store.nodes[it] }
            val rootHandlesSystemChrome = rootNode?.kind in setOf(
                "navigationStack", "tabView", "navigationSplitView", "toolbar",
            )
            val applyRootSafeInsets = rootNode != null && !rootHandlesSystemChrome && rootNode.ignoredSafeEdges != ALL_EDGES
            Surface(
                modifier = Modifier
                    .fillMaxSize()
                    .imePadding()
                    .onPreviewKeyEvent(onKey)
                    .tepDragEnds(store, bridge),
            ) {
                if (root != null) {
                    // The surface clips, so what ignores the safe area has to be able to leave it in there.
                    Box(
                        modifier = if (applyRootSafeInsets) Modifier.windowInsetsPadding(WindowInsets.safeDrawing) else Modifier,
                        propagateMinConstraints = true,
                    ) {
                        TepRenderNode(handle = root, store = store, bridge = bridge)
                    }
                }
                openSheets.keys.sorted().forEach { sheet -> key(sheet) { openSheets[sheet]?.invoke() } }
            }
        }
    }
    }
}

/** Scrolls the containers around this widget to it when Swift asks for that. */
@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun Modifier.tepScrollTarget(node: TepWidgetNode, store: TepStore): Modifier {
    val request = node.scrollRequest ?: return this
    val requester = remember { BringIntoViewRequester() }
    var size by remember { mutableStateOf(IntSize.Zero) }
    val viewport = LocalTepScrollViewport.current
    LaunchedEffect(request.id) {
        // The widget may be new: wait for its layout.
        withFrameNanos { }
        withFrameNanos { }
        if (!store.takeScroll(request)) return@LaunchedEffect
        val page = viewport?.value
        if (request.anchorX == null || request.anchorY == null || page == null) {
            requester.bringIntoView()
        } else {
            // Showing a whole page around the widget puts it where the anchor says.
            requester.bringIntoView(
                Rect(
                    Offset((size.width - page.width) * request.anchorX, (size.height - page.height) * request.anchorY),
                    Size(page.width.toFloat(), page.height.toFloat()),
                ),
            )
        }
    }
    return this.bringIntoViewRequester(requester).onSizeChanged { size = it }
}

/** Whether a scroll view is still at its anchor, and how far it could scroll when that was found. */
internal class TepScrollHold {
    var isAtAnchor = true
    var max = -1
}

/**
 * Starts a scroll view at [start], and keeps it at [held], or else where it started, as its content or its own size
 * changes, until someone scrolls away.
 */
@Composable
private fun TepHoldScroll(state: ScrollState, start: Double?, held: Double?, hold: TepScrollHold) {
    val anchor = held ?: start ?: return
    LaunchedEffect(state, anchor) {
        snapshotFlow { state.value to state.maxValue }.collect { (value, max) ->
            if (max == Int.MAX_VALUE) return@collect // not laid out yet
            val target = kotlin.math.round(max * anchor).toInt()
            if (max != hold.max) {
                if (hold.max == -1 && held != null) {
                    val first = kotlin.math.round(max * (start ?: 0.0)).toInt()
                    hold.max = max
                    hold.isAtAnchor = kotlin.math.abs(first - target) <= 2
                    state.scrollTo(first)
                    return@collect
                }
                hold.max = max
                if (hold.isAtAnchor) state.scrollTo(target)
            } else {
                hold.isAtAnchor = kotlin.math.abs(value - target) <= 2
            }
        }
    }
}

/** What [TepHoldList] knows of a list: whether it is at its anchor, and where that was last. */
internal class TepListHold {
    var isAtAnchor = true
    var place: Pair<Int, Int>? = null
    var size: Pair<Int, Int>? = null
}

/** [size] is how many rows the list has, and its height. */
private suspend fun tepScrollToAnchor(state: LazyListState, anchor: Double, size: Pair<Int, Int>) {
    val row = kotlin.math.round((size.first - 1) * anchor).toInt()
    try {
        state.scrollToItem(row)
        val shown = state.layoutInfo.visibleItemsInfo.firstOrNull { it.index == row }
        if (anchor >= 1) {
            state.scrollBy(shown?.size?.toFloat() ?: 0f)
        } else if (anchor > 0 && shown != null) {
            state.scrollBy(shown.offset - ((size.second - shown.size) * anchor).toFloat())
        }
    } catch (_: CancellationException) {
        // Someone's finger is on it.
        currentCoroutineContext().ensureActive()
    }
}

/** As [TepHoldScroll], for a list. */
@Composable
private fun TepHoldList(state: LazyListState, start: Double?, held: Double?, hold: TepListHold) {
    val anchor = held ?: start ?: return
    LaunchedEffect(state, anchor) {
        snapshotFlow {
            val info = state.layoutInfo
            val place = state.firstVisibleItemIndex to state.firstVisibleItemScrollOffset
            Triple(place, info.totalItemsCount to info.viewportSize.height, state.canScrollForward to state.canScrollBackward)
        }.collect { (place, size, more) ->
            if (size.first == 0 || size.second == 0) return@collect
            if (hold.size == null && held != null) {
                if (start != null && start > 0) tepScrollToAnchor(state, start, size)
                hold.size = size
                hold.place = state.firstVisibleItemIndex to state.firstVisibleItemScrollOffset
                hold.isAtAnchor = if (anchor >= 1) !state.canScrollForward else if (anchor <= 0) !state.canScrollBackward else false
                return@collect
            }
            val isUnmoved = place == hold.place
            val isThere = if (anchor >= 1) !more.first else if (anchor <= 0) !more.second else isUnmoved
            val isResized = size != hold.size
            hold.size = size
            // A row that grows moves the end away without moving the list.
            if (hold.isAtAnchor && !isThere && (isResized || isUnmoved)) {
                tepScrollToAnchor(state, anchor, size)
                hold.place = state.firstVisibleItemIndex to state.firstVisibleItemScrollOffset
            } else if (!isResized || isThere) {
                hold.isAtAnchor = isThere
                hold.place = place
            }
        }
    }
}

/** Scrolls a list to one of its rows, or to the row around the widget, which then does the rest. */
@Composable
private fun TepRevealRow(listState: LazyListState, node: TepWidgetNode, store: TepStore) {
    val (target, request) = store.scrollTarget ?: return
    LaunchedEffect(request.id) {
        val index = node.children.indexOfFirst { store.contains(it, target) }
        if (index < 0) return@LaunchedEffect
        fun row() = listState.layoutInfo.visibleItemsInfo.firstOrNull { it.index == index }
        val isRow = node.children[index] == target && store.takeScroll(request)
        val wasComposed = row() != null
        if (wasComposed && !isRow) return@LaunchedEffect
        val isBelow = index > (listState.layoutInfo.visibleItemsInfo.lastOrNull()?.index ?: -1)
        if (!wasComposed) {
            // The list may not have been laid out with a row from this same batch yet.
            withFrameNanos { }
            listState.scrollToItem(index)
        }
        val row = row() ?: return@LaunchedEffect
        val info = listState.layoutInfo
        val start = row.offset - info.viewportStartOffset
        val spare = info.viewportEndOffset - info.viewportStartOffset - row.size
        val anchor = request.anchorY.takeIf { isRow } ?: if (!wasComposed && isBelow) 1f else null
        val distance = when {
            anchor != null -> start - spare * anchor
            start < 0 || spare < 0 -> start.toFloat()
            start > spare -> (start - spare).toFloat()
            else -> 0f
        }
        if (wasComposed) listState.animateScrollBy(distance) else listState.scrollBy(distance)
    }
}



/** Android doesn't compile a method of more than about 10,000 instructions, and each block here is one. */
@Composable
private fun TepOwnMethod(content: @Composable () -> Unit) = content()

@OptIn(ExperimentalMaterial3Api::class, ExperimentalFoundationApi::class, ExperimentalLayoutApi::class)
@Composable
internal fun TepRenderNode(
    handle: Long,
    store: TepStore,
    bridge: TepEventBridge,
) {
    val node = store.nodes[handle] ?: return
    val direction = when (node.layoutDirection) {
        "rightToLeft" -> LayoutDirection.Rtl
        "leftToRight" -> LayoutDirection.Ltr
        else -> LocalLayoutDirection.current
    }
    if (direction != LocalLayoutDirection.current) {
        CompositionLocalProvider(LocalLayoutDirection provides direction) { TepRenderNode(handle, store, bridge) }
        return
    }
    val hasNoWidth = if (node.widthDp != null) false else node.fixedSizeHorizontal || LocalTepHasNoWidth.current
    if (hasNoWidth != LocalTepHasNoWidth.current && node.children.isNotEmpty()) {
        CompositionLocalProvider(LocalTepHasNoWidth provides hasNoWidth) { TepRenderNode(handle, store, bridge) }
        return
    }
    val colorScheme = MaterialTheme.colorScheme
    // TepCore animates what changes about a view, and views that come and go, frame by frame. What
    // moves because of a change is animated here.
    val batchAnimation = remember(handle) { node.animationName ?: store.createdWith[handle] }
    val hasFixedFrame = node.widthDp != null || node.heightDp != null
    val usesTextGlyphShadow = node.kind == "text" && node.backgroundColor == null && (node.shadowRadiusDp ?: 0f) > 0f
    val skipOffset = handle in LocalTepSuppressedOffsetHandles.current
    val roomAlignment = LocalTepRoom.current?.takeIf { handle in it.children }?.alignment
    var baseModifier = Modifier.applyTepWidgetModifiers(
        roomAlignment = roomAlignment,
        node = if (roomAlignment != null) tepWithFrameInside(node, store) else node,
        colorScheme = colorScheme,
        skipBoxShadow = usesTextGlyphShadow,
        skipOffset = skipOffset,
        onAccessibilityAction = { action, increments -> bridge.onAccessibilityAction(handle, action, increments) },
    )
    if (node.ignoredSafeEdges != 0 && !node.fixedSizeHorizontal && node.kind !in setOf("text", "label", "button", "image")) {
        baseModifier = Modifier.tepIgnoreSafeArea(node.ignoredSafeEdges).then(baseModifier)
    }
    baseModifier = Modifier.tepCollapses(node.collapses).tepDrawnWith(tepBlendMode(node.blendMode)).tepColorMatrix(node.colorMatrix).then(baseModifier)
    node.matchedGeometryID?.takeIf { it.isNotEmpty() }?.let { id ->
        baseModifier = Modifier.tepMatchedGeometry(id, handle, batchAnimation, store).then(baseModifier)
    }
    if (node.tracksFocus && !node.isDisabled && node.kind in setOf("text", "label", "image", "vStack", "hStack", "zStack", "shape", "color", "group")) {
        baseModifier = baseModifier.tepFocus(handle, node.isFocused, bridge)
    }
    baseModifier = baseModifier.tepAccessibilityFocus(handle, node, bridge).tepScrollTarget(node, store)
    // Priorities are among siblings.
    if (node.children.any { store.nodes[it]?.accessibilitySortPriority != null }) {
        baseModifier = baseModifier.semantics { isTraversalGroup = true }
    }
    LocalTepSnapTargets.current?.let { targets -> baseModifier = baseModifier.onPlaced { targets.placed[handle] = it } }
    if (node.reportsPosition) {
        val density = LocalDensity.current.density
        baseModifier = baseModifier.onGloballyPositioned { coordinates ->
            val origin = coordinates.positionInWindow()
            bridge.onPositionChanged(handle, (origin.x / density).toDouble(), (origin.y / density).toDouble())
        }
    }
    TepSensoryFeedback(handle, node.sensoryFeedback)
    if (node.scrollDismissesKeyboard == "immediately" || node.scrollDismissesKeyboard == "interactively") {
        baseModifier = baseModifier.tepDismissesKeyboardOnScroll()
    }
    val context = LocalContext.current
    val hoverSource = remember(handle) { MutableInteractionSource() }
    val isHovered by hoverSource.collectIsHoveredAsState()
    var hasDispatchedHover by remember(handle) { mutableStateOf(false) }
    LaunchedEffect(handle, isHovered) {
        if (isHovered) {
            hasDispatchedHover = true
            // Continuous hover reports entering itself, with the place.
            val isTracked = node.gestureKind == "hover" && node.doubleValue == 1.0
            if (!isTracked) bridge.onHoverChanged(handle, true)
        } else if (hasDispatchedHover) {
            bridge.onHoverChanged(handle, false)
        }
    }
    // Either of these alone would keep touches from what is behind.
    // Nor does the empty room of a stack, unless it has a background.
    val isEmptyRoom = node.kind in setOf("vStack", "hStack", "zStack", "group", "spacer", "grid", "gridRow") &&
        node.gestureKind != "hover" && node.backgroundColor == null
    if (node.allowsHitTesting && !isEmptyRoom) baseModifier = baseModifier.hoverable(hoverSource)
    if (!node.isDisabled && node.allowsHitTesting) {
        val hoverCursor = tepPointerIcon(node.pointerStyle) ?: when (node.kind) {
            "button", "link", "toggle", "picker", "menu", "navigationLink", "disclosureGroup", "datePicker" -> PointerIcon.Hand
            "textField", "secureField", "textEditor", "searchBar" -> PointerIcon.Text
            "group" -> when (node.gestureKind) {
                "tap", "longPress", "drag", "magnification" -> PointerIcon.Hand
                else -> null
            }
            else -> null
        }
        if (hoverCursor != null) {
            baseModifier = baseModifier.pointerHoverIcon(hoverCursor, overrideDescendants = node.pointerStyle != null)
        }
    }
    // A row that can be moved is dragged as a whole.
    if (!node.isMovable || LocalTepMovingRow.current != handle) baseModifier = baseModifier.then(tepDragAndDrop(node, handle, store, bridge))

    val renderNodeContent: @Composable () -> Unit = {
    when (node.kind) {
        "text" -> {
            val density = LocalDensity.current
            val glyphShadow = if (usesTextGlyphShadow) {
                val radiusPx = with(density) { (node.shadowRadiusDp ?: 0f).dp.toPx() * 2f }
                val offsetX = with(density) { (node.shadowXDp ?: 0f).dp.toPx() }
                val offsetY = with(density) { (node.shadowYDp ?: 0f).dp.toPx() }
                Shadow(
                    color = node.shadowColor?.resolve(colorScheme) ?: Color.Black,
                    offset = Offset(offsetX, offsetY),
                    blurRadius = radiusPx,
                )
            } else {
                null
            }
            val baseTextStyle = resolveMaterialTypography(node.fontTextStyle, MaterialTheme.typography)
            val useExplicitSp = node.fontTextStyle == null && node.fontSizeSp != null
            val resolvedFontSize = if (useExplicitSp) node.fontSizeSp!!.sp else baseTextStyle.fontSize
            val resolvedLineHeight = node.lineSpacingSp?.let { spacingSp ->
                val baseSp = if (resolvedFontSize.isSp) resolvedFontSize.value else 16f
                (baseSp + spacingSp + 4f).sp
            } ?: if (useExplicitSp) TextUnit.Unspecified else baseTextStyle.lineHeight
            val resolvedWeight = resolveComposeFontWeight(node.fontWeightName, node.isBold)
                ?: if (node.fontTextStyle != null) baseTextStyle.fontWeight else null
            val composedStyle = baseTextStyle.merge(
                TextStyle(
                    shadow = glyphShadow,
                    fontFeatureSettings = if (node.isMonospacedDigit) "tnum" else null,
                    textGeometricTransform = tepFontTransform(node.isMonospaced, node.isSerif, node.fontWidth),
                ),
            )
            // How much smaller the text is so that it fits (.minimumScaleFactor).
            var textScale by remember(handle) { mutableStateOf(1f) }
            val measurer = if (node.minimumScaleFactor < 1f) rememberTextMeasurer() else null
            val baseSize = if (resolvedFontSize.isSp) resolvedFontSize.value else 16f
            val typography = MaterialTheme.typography
            val paint = tepForegroundBrush(node, colorScheme)
            val shownText = remember(node.text, node.textRuns, baseSize, colorScheme, typography, paint) {
                val text = tepAnnotatedText(node, baseSize, colorScheme, typography) { link -> bridge.onTextChanged(handle, link) }
                // Around the parts, so that their own colors stay. As a style, the text's color would hide it.
                if (paint == null) text else buildAnnotatedString { withStyle(SpanStyle(brush = paint)) { append(text) } }
            }
            val textBody: @Composable (Modifier) -> Unit = { mod ->
                val label: @Composable () -> Unit = { Text(
                    text = shownText,
                    inlineContent = tepTextImages(node, baseSize, typography),
                    modifier = mod,
                    color = node.foregroundColor?.resolve(colorScheme) ?: Color.Unspecified,
                    fontSize = resolvedFontSize.scaledBy(textScale),
                    lineHeight = resolvedLineHeight.scaledBy(textScale),
                    letterSpacing = node.trackingSp?.sp ?: TextUnit.Unspecified,
                    softWrap = !node.fixedSizeHorizontal,
                    fontWeight = resolvedWeight,
                    fontStyle = if (node.isItalic) FontStyle.Italic else null,
                    fontFamily = tepFontFamily(node.isMonospaced, node.isSerif, node.fontWidth),
                    style = composedStyle,
                    textAlign = when (node.textAlignment) {
                        "center" -> TextAlign.Center
                        "trailing" -> TextAlign.End
                        "leading" -> TextAlign.Start
                        else -> null
                    },
                    maxLines = node.lineLimit ?: Int.MAX_VALUE,
                    overflow = if (node.lineLimit != null) TextOverflow.Ellipsis else TextOverflow.Clip,
                    onTextLayout = { result ->
                        textScale = measurer?.let { tepTextScale(result, textScale, node.minimumScaleFactor, it) } ?: 1f
                    },
                ) }
                if (node.isTextSelectable) SelectionContainer { label() } else label()
            }
            // Text smaller than its frame is where the frame aligns it: in the middle, unless told otherwise.
            val hasRoom = node.fillMaxWidth || node.fillMaxHeight || node.minWidthDp != null || node.minHeightDp != null ||
                (!node.fixedSizeHorizontal && node.maxWidthDp != null) || (!node.fixedSizeVertical && node.maxHeightDp != null)
            if (hasFixedFrame || hasRoom) {
                Box(
                    modifier = baseModifier,
                    contentAlignment = resolveFrameAlignment(node.frameHorizontalAlignment, node.frameVerticalAlignment),
                ) {
                    textBody(Modifier)
                }
            } else {
                textBody(baseModifier)
            }
        }

        "button", "navigationLink" -> TepButtonOrNavLinkNode(
            handle = handle,
            node = node,
            store = store,
            bridge = bridge,
            colorScheme = colorScheme,
            modifier = baseModifier.tepPrimaryOnly(),
        )

        "toggle" -> {
            val tint = node.tintColor?.resolve(colorScheme)
            when (node.toggleStyle) {
                "checkbox" -> {
                    val checkboxColors = if (tint != null) {
                        CheckboxDefaults.colors(checkedColor = tint, checkmarkColor = contrastingContentColor(tint))
                    } else {
                        CheckboxDefaults.colors()
                    }
                    Row(
                        modifier = baseModifier
                            .heightIn(min = 48.dp)
                            .clip(RoundedCornerShape(8.dp))
                            .pointerHoverIcon(PointerIcon.Hand)
                            .toggleable(
                                value = node.isOn,
                                enabled = !node.isDisabled,
                                role = Role.Checkbox,
                                onValueChange = { bridge.onBoolChanged(handle, it) },
                            )
                            .padding(horizontal = 4.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Checkbox(
                            checked = node.isOn,
                            enabled = !node.isDisabled,
                            colors = checkboxColors,
                            onCheckedChange = null,
                        )
                        if (node.hasLabel) {
                            Spacer(Modifier.width(8.dp))
                            TepControlLabel(node, store, bridge)
                        }
                    }
                }
                "button" -> {
                    FilterChip(
                        selected = node.isOn,
                        enabled = !node.isDisabled,
                        onClick = { bridge.onBoolChanged(handle, !node.isOn) },
                        label = { TepControlLabel(node, store, bridge) },
                        leadingIcon = if (node.isOn) {
                            {
                                Icon(
                                    Icons.Rounded.Check,
                                    contentDescription = null,
                                    modifier = Modifier.size(FilterChipDefaults.IconSize),
                                )
                            }
                        } else {
                            null
                        },
                        modifier = baseModifier,
                    )
                }
                else -> {
                    val switchColors = if (tint != null) {
                        SwitchDefaults.colors(
                            checkedTrackColor = tint,
                            checkedThumbColor = contrastingContentColor(tint),
                            checkedBorderColor = tint,
                        )
                    } else {
                        SwitchDefaults.colors()
                    }
                    val rowMod = (if (node.widthDp != null || !node.hasLabel) baseModifier else baseModifier.fillMaxWidth())
                        .heightIn(min = 48.dp)
                        .clip(RoundedCornerShape(8.dp))
                        .pointerHoverIcon(PointerIcon.Hand)
                        .toggleable(
                            value = node.isOn,
                            enabled = !node.isDisabled,
                            role = Role.Switch,
                            onValueChange = { bridge.onBoolChanged(handle, it) },
                        )
                        .padding(horizontal = 4.dp)
                    Row(
                        modifier = rowMod,
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.SpaceBetween,
                    ) {
                        if (node.hasLabel) {
                            TepControlLabel(node, store, bridge, Modifier.weight(1f, fill = false))
                            Spacer(Modifier.width(12.dp))
                        }
                        Switch(
                            checked = node.isOn,
                            enabled = !node.isDisabled,
                            colors = switchColors,
                            onCheckedChange = null,
                        )
                    }
                }
            }
        }

        "textField" -> {
            val focusMod = Modifier.tepTextInputFocus(handle, node.isFocused, bridge)
            val isDesktopStandalone = LocalTepWindowWidthDp.current >= 840.dp &&
                !LocalTepInHorizontalRow.current &&
                node.widthDp == null &&
                node.maxWidthDp == null &&
                !node.fillMaxWidth
            val autofillMod = Modifier.tepAutofill(node.textContentType) { bridge.onTextChanged(handle, it) }
            val fieldMod = when {
                node.widthDp != null -> baseModifier
                isDesktopStandalone -> baseModifier.widthIn(max = 560.dp).fillMaxWidth()
                else -> baseModifier.fillMaxWidth()
            }.then(focusMod).then(autofillMod)
            val kbOptions = resolveTepKeyboardOptions(
                keyboardType = node.keyboardType,
                autocapitalization = node.autocapitalization,
                autocorrectionDisabled = node.autocorrectionDisabled,
                isMultiline = node.isMultiline,
            ).let { options -> tepImeAction(node.submitLabel)?.let { options.copy(imeAction = it) } ?: options }
            val submit = tepSubmit(handle, bridge)
            val singleLine = !node.isMultiline
            val maxLines = if (node.isMultiline) (node.lineLimit ?: Int.MAX_VALUE) else 1
            val tabMod = Modifier.tepMultilineTabTraversal(enabled = node.isMultiline)
            val externalText = node.text.orEmpty()
            var tfv by rememberSyncedTextFieldValue(handle, externalText, node.textSelection)
            val onTfvChange: (TextFieldValue) -> Unit = { next ->
                val last = tfv
                tfv = next
                bridge.tellTextChanges(handle, node, last, next)
            }
            if (node.textFieldStyle == "plain") {
                BasicTextField(
                    value = tfv,
                    onValueChange = onTfvChange,
                    enabled = !node.isDisabled,
                    singleLine = singleLine,
                    maxLines = maxLines,
                    textStyle = MaterialTheme.typography.bodyLarge.copy(
                        color = node.foregroundColor?.resolve(colorScheme) ?: colorScheme.onSurface,
                    ),
                    cursorBrush = SolidColor(node.tintColor?.resolve(colorScheme) ?: colorScheme.primary),
                    keyboardOptions = kbOptions,
                    keyboardActions = submit,
                    modifier = fieldMod.then(tabMod).heightIn(min = 48.dp),
                    decorationBox = { inner ->
                        Box(
                            modifier = Modifier
                                .heightIn(min = 48.dp)
                                .padding(vertical = 8.dp),
                            contentAlignment = Alignment.CenterStart,
                        ) {
                            if (tfv.text.isEmpty() && !node.placeholder.isNullOrEmpty()) {
                                Text(
                                    text = node.placeholder,
                                    style = MaterialTheme.typography.bodyLarge,
                                    color = colorScheme.onSurfaceVariant,
                                    maxLines = if (singleLine) 1 else Int.MAX_VALUE,
                                    overflow = TextOverflow.Ellipsis,
                                )
                            }
                            inner()
                        }
                    },
                )
            } else {
                OutlinedTextField(
                    value = tfv,
                    onValueChange = onTfvChange,
                    placeholder = node.placeholder?.let { { Text(it, maxLines = if (singleLine) 1 else Int.MAX_VALUE, overflow = TextOverflow.Ellipsis) } },
                    enabled = !node.isDisabled,
                    singleLine = singleLine,
                    maxLines = maxLines,
                    keyboardOptions = kbOptions,
                    keyboardActions = submit,
                    shape = tepFieldShape(node),
                    modifier = fieldMod.then(tabMod),
                )
            }
        }

        "searchBar" -> {
            val focusMod = Modifier.tepTextInputFocus(handle, node.isFocused, bridge)
            val query = node.text.orEmpty()
            val isDesktop = LocalTepWindowWidthDp.current >= 840.dp
            var field by rememberSyncedTextFieldValue(handle, query, node.textSelection)
            // A small field is a button until it is used.
            var isOpen by rememberSaveable(handle) { mutableStateOf(false) }
            val opened = remember(handle) { FocusRequester() }
            val showsField = !node.bars.isSearchMinimized || isOpen || node.isFocused || query.isNotEmpty()
            Column(
                modifier = baseModifier.fillMaxWidth(),
                verticalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                if (showsField) Surface(
                    shape = CircleShape,
                    color = colorScheme.surfaceContainerHigh,
                    modifier = Modifier
                        .padding(horizontal = 16.dp, vertical = 6.dp)
                        .then(if (isDesktop) Modifier.widthIn(max = 560.dp) else Modifier)
                        .fillMaxWidth()
                        .heightIn(min = 52.dp),
                ) {
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 16.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(12.dp),
                    ) {
                        Icon(
                            imageVector = Icons.Rounded.Search,
                            contentDescription = "Search",
                            tint = colorScheme.onSurfaceVariant,
                        )
                        BasicTextField(
                            value = field,
                            onValueChange = { next ->
                                val last = field
                                field = next
                                bridge.tellTextChanges(handle, node, last, next)
                            },
                            singleLine = true,
                            textStyle = MaterialTheme.typography.bodyLarge.copy(color = colorScheme.onSurface),
                            cursorBrush = SolidColor(colorScheme.primary),
                            keyboardOptions = KeyboardOptions(imeAction = ImeAction.Search),
                            keyboardActions = tepSubmit(handle, bridge),
                            modifier = Modifier
                                .weight(1f)
                                .focusRequester(opened)
                                .then(tepClosesWhenLeft { isOpen = false })
                                .then(focusMod),
                            decorationBox = { inner ->
                                Box(contentAlignment = Alignment.CenterStart) {
                                    if (query.isEmpty()) {
                                        Text(
                                            text = node.placeholder ?: "Search",
                                            style = MaterialTheme.typography.bodyLarge,
                                            color = colorScheme.onSurfaceVariant,
                                            maxLines = 1,
                                            overflow = TextOverflow.Ellipsis,
                                        )
                                    }
                                    inner()
                                }
                            },
                        )
                        if (query.isNotEmpty()) {
                            IconButton(
                                onClick = { bridge.onTextChanged(handle, "") },
                                modifier = Modifier.size(40.dp),
                            ) {
                                Icon(
                                    imageVector = Icons.Rounded.Close,
                                    contentDescription = "Clear search",
                                    tint = colorScheme.onSurfaceVariant,
                                )
                            }
                        }
                    }
                }
                else Row(Modifier.fillMaxWidth().padding(horizontal = 8.dp), horizontalArrangement = Arrangement.End) {
                    IconButton(onClick = { isOpen = true }) {
                        Icon(Icons.Rounded.Search, contentDescription = node.placeholder ?: "Search")
                    }
                }
                if (showsField && isOpen) LaunchedEffect(handle) { runCatching { opened.requestFocus() } }
                node.children.forEachKeyed { child -> TepRenderNode(child, store, bridge) }
            }
        }

        "picker" -> {
            val isDesktopStandalone = LocalTepWindowWidthDp.current >= 840.dp &&
                !LocalTepInHorizontalRow.current &&
                node.widthDp == null &&
                node.maxWidthDp == null
            when (node.pickerStyle) {
                "segmented" -> {
                    val segmentedModifier = when {
                        isDesktopStandalone -> baseModifier.fillMaxWidth().widthIn(max = 480.dp)
                        !LocalTepInHorizontalRow.current && node.widthDp == null -> baseModifier.fillMaxWidth()
                        else -> baseModifier
                    }
                    SingleChoiceSegmentedButtonRow(
                        modifier = segmentedModifier,
                    ) {
                        node.options.forEachIndexed { idx, opt ->
                            SegmentedButton(
                                selected = idx == node.selectedIndex,
                                enabled = !node.isDisabled,
                                onClick = { bridge.onSelectionChanged(handle, idx) },
                                shape = SegmentedButtonDefaults.itemShape(index = idx, count = node.options.size),
                                label = {
                                    Text(
                                        text = opt,
                                        maxLines = 1,
                                        softWrap = false,
                                        overflow = TextOverflow.Ellipsis,
                                    )
                                },
                            )
                        }
                    }
                }
                "inline" -> {
                    Column(
                        modifier = baseModifier,
                        verticalArrangement = Arrangement.spacedBy(2.dp),
                    ) {
                        node.title?.takeIf { it.isNotEmpty() }?.let { label ->
                            Text(
                                text = label,
                                style = MaterialTheme.typography.labelMedium,
                                color = colorScheme.onSurfaceVariant,
                            )
                        }
                        node.options.forEachIndexed { idx, opt ->
                            val isSelected = idx == node.selectedIndex
                            Row(
                                modifier = Modifier
                                    .heightIn(min = 48.dp)
                                    .clip(RoundedCornerShape(6.dp))
                                    .pointerHoverIcon(PointerIcon.Hand)
                                    .selectable(
                                        selected = isSelected,
                                        enabled = !node.isDisabled,
                                        role = Role.RadioButton,
                                        onClick = { bridge.onSelectionChanged(handle, idx) },
                                    )
                                    .padding(horizontal = 4.dp, vertical = 4.dp),
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                RadioButton(
                                    selected = isSelected,
                                    enabled = !node.isDisabled,
                                    onClick = null,
                                )
                                Spacer(Modifier.width(8.dp))
                                Text(opt)
                            }
                        }
                    }
                }
                else -> {
                    var expanded by remember { mutableStateOf(false) }
                    val currentLabel = node.options.getOrNull(node.selectedIndex).orEmpty()
                    ExposedDropdownMenuBox(
                        expanded = expanded,
                        onExpandedChange = { if (!node.isDisabled) expanded = !expanded },
                        modifier = baseModifier.fillMaxWidth(),
                    ) {
                        OutlinedTextField(
                            value = currentLabel,
                            onValueChange = {},
                            readOnly = true,
                            label = node.title?.takeIf { it.isNotEmpty() }?.let { { Text(it) } },
                            trailingIcon = { ExposedDropdownMenuDefaults.TrailingIcon(expanded = expanded) },
                            modifier = Modifier.menuAnchor(MenuAnchorType.PrimaryNotEditable, enabled = !node.isDisabled).fillMaxWidth(),
                        )
                        ExposedDropdownMenu(
                            expanded = expanded,
                            onDismissRequest = { expanded = false },
                        ) {
                            node.options.forEachIndexed { idx, opt ->
                                DropdownMenuItem(
                                    text = { Text(opt) },
                                    onClick = {
                                        expanded = false
                                        bridge.onSelectionChanged(handle, idx)
                                    },
                                )
                            }
                        }
                    }
                }
            }
        }

        "secureField" -> {
            val focusMod = Modifier.tepTextInputFocus(handle, node.isFocused, bridge)
            var passwordVisible by remember(handle) { mutableStateOf(false) }
            val isDesktopStandalone = LocalTepWindowWidthDp.current >= 840.dp &&
                !LocalTepInHorizontalRow.current &&
                node.widthDp == null &&
                node.maxWidthDp == null &&
                !node.fillMaxWidth
            val autofillMod = Modifier.tepAutofill(node.textContentType ?: "password") { bridge.onTextChanged(handle, it) }
            val secureMod = when {
                node.widthDp != null -> baseModifier
                isDesktopStandalone -> baseModifier.widthIn(max = 560.dp).fillMaxWidth()
                else -> baseModifier.fillMaxWidth()
            }.then(focusMod).then(autofillMod)
            OutlinedTextField(
                value = node.text.orEmpty(),
                onValueChange = { bridge.onTextChanged(handle, it) },
                placeholder = node.placeholder?.let { { Text(it, maxLines = 1, overflow = TextOverflow.Ellipsis) } },
                visualTransformation = if (passwordVisible) VisualTransformation.None else PasswordVisualTransformation(),
                trailingIcon = {
                    IconButton(onClick = { passwordVisible = !passwordVisible }) {
                        Icon(
                            imageVector = if (passwordVisible) Icons.Rounded.VisibilityOff else Icons.Rounded.Visibility,
                            contentDescription = if (passwordVisible) "Hide password" else "Show password",
                        )
                    }
                },
                keyboardOptions = KeyboardOptions(
                    keyboardType = KeyboardType.Password,
                    imeAction = tepImeAction(node.submitLabel) ?: ImeAction.Done,
                ),
                keyboardActions = tepSubmit(handle, bridge),
                enabled = !node.isDisabled,
                singleLine = true,
                shape = tepFieldShape(node),
                colors = if (node.textFieldStyle == "plain") OutlinedTextFieldDefaults.colors(
                    focusedBorderColor = Color.Transparent,
                    unfocusedBorderColor = Color.Transparent,
                    disabledBorderColor = Color.Transparent,
                ) else OutlinedTextFieldDefaults.colors(),
                modifier = secureMod,
            )
        }

        "textEditor" -> {
            val focusMod = Modifier.tepTextInputFocus(handle, node.isFocused, bridge)
            val tabMod = Modifier.tepMultilineTabTraversal(enabled = true)
            var tfv by rememberSyncedTextFieldValue(handle, node.text.orEmpty(), node.textSelection)
            val onChange: (TextFieldValue) -> Unit = { next ->
                val last = tfv
                tfv = next
                bridge.tellTextChanges(handle, node, last, next)
            }
            val styles = rememberTextRunStyles(node, colorScheme)
            if (node.textFieldStyle == "plain") BasicTextField(
                value = tfv,
                visualTransformation = styles,
                onValueChange = onChange,
                enabled = !node.isDisabled,
                minLines = 3,
                textStyle = MaterialTheme.typography.bodyLarge.copy(
                    color = node.foregroundColor?.resolve(colorScheme) ?: colorScheme.onSurface,
                ),
                cursorBrush = SolidColor(node.tintColor?.resolve(colorScheme) ?: colorScheme.primary),
                modifier = baseModifier.fillMaxWidth().then(focusMod).then(tabMod),
            ) else OutlinedTextField(
                value = tfv,
                visualTransformation = styles,
                onValueChange = onChange,
                enabled = !node.isDisabled,
                minLines = 3,
                modifier = baseModifier.fillMaxWidth().then(focusMod).then(tabMod),
            )
        }

        "slider" -> {
            val tint = node.tintColor?.resolve(colorScheme)
            val sliderColors = if (tint != null) {
                SliderDefaults.colors(thumbColor = tint, activeTrackColor = tint)
            } else {
                SliderDefaults.colors()
            }
            val sliderSteps = computeSliderSteps(
                rangeLower = node.rangeLower,
                rangeUpper = node.rangeUpper,
                stepValue = if (node.hasStepValue) node.stepValue else null,
            )
            TepSlider(
                node = node,
                steps = sliderSteps,
                colors = sliderColors,
                modifier = baseModifier.fillMaxWidth(),
                onHeld = { bridge.onBoolChanged(handle, it) },
                onChange = { bridge.onDoubleChanged(handle, it) },
            )
        }

        "stepper" -> {
            val step = if (node.stepValue > 0.0) node.stepValue else 1.0
            val canDecrement = !node.isDisabled && (!node.hasRangeUpper || node.doubleValue > node.rangeLower)
            val canIncrement = !node.isDisabled && (!node.hasRangeUpper || node.doubleValue < node.rangeUpper)
            Row(
                modifier = baseModifier.heightIn(min = 48.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                if (node.hasLabel) TepControlLabel(node, store, bridge, Modifier.weight(1f))
                FilledTonalIconButton(
                    onClick = {
                        val next = node.doubleValue - step
                        val clamped = if (node.hasRangeUpper) next.coerceIn(node.rangeLower, node.rangeUpper) else next
                        bridge.onDoubleChanged(handle, clamped)
                    },
                    enabled = canDecrement,
                ) {
                    Icon(Icons.Rounded.Remove, contentDescription = "Decrement")
                }
                FilledTonalIconButton(
                    onClick = {
                        val next = node.doubleValue + step
                        val clamped = if (node.hasRangeUpper) next.coerceIn(node.rangeLower, node.rangeUpper) else next
                        bridge.onDoubleChanged(handle, clamped)
                    },
                    enabled = canIncrement,
                ) {
                    Icon(Icons.Rounded.Add, contentDescription = "Increment")
                }
            }
        }

        "image" -> TepImageNode(
            node = node,
            hasFixedFrame = hasFixedFrame,
            colorScheme = colorScheme,
            modifier = baseModifier,
        )

        "progress" -> {
            val tint = node.tintColor?.resolve(colorScheme) ?: ProgressIndicatorDefaults.linearColor
            val isLinear = node.progressViewStyle == "linear" || (node.progressViewStyle != "circular" && node.hasDoubleValue)
            val denom = (node.rangeUpper - node.rangeLower).coerceAtLeast(0.0001)
            val fraction = ((node.doubleValue - node.rangeLower) / denom).toFloat().coerceIn(0f, 1f)
            val labelText = node.title?.takeIf { it.isNotEmpty() }
            if (isLinear) {
                Column(modifier = baseModifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    if (labelText != null) {
                        Text(labelText, style = MaterialTheme.typography.labelMedium, color = colorScheme.onSurfaceVariant)
                    }
                    if (node.hasDoubleValue) {
                        LinearProgressIndicator(progress = { fraction }, color = tint, trackColor = tint.copy(alpha = 0.2f), modifier = Modifier.fillMaxWidth())
                    } else {
                        LinearProgressIndicator(color = tint, trackColor = tint.copy(alpha = 0.2f), modifier = Modifier.fillMaxWidth())
                    }
                }
            } else {
                val explicitSize = node.widthDp ?: node.heightDp
                val spinnerSizeDp = when {
                    explicitSize != null && explicitSize > 0f -> explicitSize.coerceAtLeast(16f)
                    !node.title.isNullOrEmpty() -> 20f
                    node.fontSizeSp != null && node.fontSizeSp <= 13f -> 18f
                    else -> null
                }
                val spinnerMod = if (spinnerSizeDp != null) Modifier.size(spinnerSizeDp.dp) else Modifier
                val strokeWidth = if (spinnerSizeDp != null && spinnerSizeDp <= 22f) 2.5.dp else ProgressIndicatorDefaults.CircularStrokeWidth
                Row(
                    modifier = baseModifier,
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(10.dp),
                ) {
                    if (node.hasDoubleValue) {
                        CircularProgressIndicator(
                            progress = { fraction },
                            color = tint,
                            trackColor = tint.copy(alpha = 0.2f),
                            strokeWidth = strokeWidth,
                            modifier = spinnerMod,
                        )
                    } else {
                        CircularProgressIndicator(
                            color = tint,
                            strokeWidth = strokeWidth,
                            modifier = spinnerMod,
                        )
                    }
                    if (labelText != null) {
                        Text(labelText, style = MaterialTheme.typography.bodyMedium, color = colorScheme.onSurfaceVariant)
                    }
                }
            }
        }

        "gauge" -> Column(modifier = baseModifier.fillMaxWidth()) {
            node.title?.takeIf { it.isNotEmpty() }?.let { Text(it, style = MaterialTheme.typography.labelMedium) }
            val denom = (node.rangeUpper - node.rangeLower).coerceAtLeast(0.0001)
            val fraction = ((node.doubleValue - node.rangeLower) / denom).toFloat().coerceIn(0f, 1f)
            val tint = node.tintColor?.resolve(colorScheme) ?: ProgressIndicatorDefaults.linearColor
            LinearProgressIndicator(progress = { fraction }, color = tint, trackColor = tint.copy(alpha = 0.2f), modifier = Modifier.fillMaxWidth())
        }

        else -> TepOwnMethod { when (node.kind) {
        "linearGradient" -> {
            val colorStops = buildGradientColorStops(node.gradientStops, colorScheme)
            val sx = node.gradientStartX ?: 0f
            val sy = node.gradientStartY ?: 0.5f
            val ex = node.gradientEndX ?: 1f
            val ey = node.gradientEndY ?: 0.5f
            Box(
                modifier = baseModifier
                    .defaultMinSize(minWidth = 24.dp, minHeight = 16.dp)
                    .drawBehind {
                        if (size.minDimension <= 0f) return@drawBehind
                        drawRect(
                            brush = Brush.linearGradient(
                                colorStops = colorStops,
                                start = Offset(sx * size.width, sy * size.height),
                                end = Offset(ex * size.width, ey * size.height),
                            ),
                        )
                    },
            )
        }

        "radialGradient" -> {
            val cx = node.gradientStartX ?: 0.5f
            val cy = node.gradientStartY ?: 0.5f
            val startR = node.rangeLower.toFloat().coerceAtLeast(0f)
            val endR = if (node.hasRangeUpper && node.rangeUpper > 0.0) node.rangeUpper.toFloat() else null
            Box(
                modifier = baseModifier
                    .defaultMinSize(minWidth = 24.dp, minHeight = 16.dp)
                    .drawBehind {
                        if (size.minDimension <= 0f) return@drawBehind
                        val radiusPx = (endR?.dp?.toPx() ?: (size.minDimension / 2f)).coerceAtLeast(1f)
                        val startFrac = if (endR != null && endR > 0f) (startR / endR).coerceIn(0f, 0.99f) else 0f
                        val stops = buildGradientColorStops(node.gradientStops, colorScheme, startFraction = startFrac)
                        drawRect(
                            brush = Brush.radialGradient(
                                colorStops = stops,
                                center = Offset(cx * size.width, cy * size.height),
                                radius = radiusPx,
                            ),
                        )
                    },
            )
        }

        "canvas" -> TepCanvasNode(
            node = node,
            colorScheme = colorScheme,
            modifier = baseModifier,
        )

        "lazyVGrid" -> TepSizedBox(modifier = baseModifier.fillMaxWidth()) {
            val cols = computeLazyGridColumnCount(
                specs = node.gridColumnSpecs,
                fallbackCount = node.gridColumnCount,
                availableWidthDp = maxWidth.value,
                spacingDp = node.spacingDp,
            )
            val rows = tepGridLines(node.children, cols, store)
            Column(
                modifier = Modifier.fillMaxWidth(),
                verticalArrangement = Arrangement.spacedBy(node.spacingDp.dp),
            ) {
                rows.forEach { rowChildren ->
                    if (store.nodes[rowChildren.first()]?.sectionPart == "section") {
                        key(rowChildren.first()) { TepRenderNode(rowChildren.first(), store, bridge) }
                        return@forEach
                    }
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.spacedBy(
                            node.spacingDp.dp,
                            // What columns of a fixed width leave is around them.
                            when (node.horizontalAlignment) {
                                "leading" -> Alignment.Start
                                "trailing" -> Alignment.End
                                else -> Alignment.CenterHorizontally
                            },
                        ),
                    ) {
                        rowChildren.forEachIndexedKeyed { column, child ->
                            Box(
                                modifier = tepTrackWidth(node.gridColumnSpecs, column, cols).align(tepCellPlace(node.gridColumnSpecs, column, cols)),
                                contentAlignment = tepCellAlignment(node.gridColumnSpecs, column, cols),
                                propagateMinConstraints = tepFills(child, store, horizontal = true),
                            ) {
                                TepRenderNode(child, store, bridge)
                            }
                        }
                        for (column in rowChildren.size until cols) Spacer(modifier = tepTrackWidth(node.gridColumnSpecs, column, cols))
                    }
                }
            }
        }
        "grid" -> TepGridLayout(
            cells = tepGridCells(
                node, store.nodes,
                growsX = { cell ->
                    val view = store.nodes[cell]
                    (view != null && view.widthDp == null && view.kind in setOf("color", "shape", "divider", "slider", "spacer")) ||
                        containsHorizontalExpandingChild(cell, store)
                },
                growsY = { cell ->
                    val view = store.nodes[cell]
                    (view != null && view.heightDp == null && view.kind in setOf("color", "shape")) || containsVerticalExpandingChild(cell, store)
                },
            ),
            rowSpacing = node.spacingDp,
            columnSpacing = node.gridHorizontalSpacingDp ?: node.spacingDp,
            modifier = baseModifier,
        ) { cell -> TepRenderNode(cell, store, bridge) }
        "divider" -> {
            // The style of the texts around it doesn't change it, as in SwiftUI.
            val divColor = node.fillColor?.resolve(colorScheme) ?: DividerDefaults.color
            if (LocalTepInHorizontalRow.current) {
                VerticalDivider(modifier = baseModifier, color = divColor)
            } else {
                HorizontalDivider(modifier = baseModifier, color = divColor)
            }
        }
        "spacer" -> Spacer(modifier = baseModifier.defaultMinSize(minWidth = 8.dp, minHeight = 8.dp))
        "color" -> {
            val colorBg = (node.fillColor ?: node.backgroundColor)?.resolve(colorScheme) ?: Color.Transparent
            val least = if (LocalTepDrawsPicture.current) 0.dp else 16.dp
            Box(
                modifier = baseModifier
                    .defaultMinSize(minWidth = least, minHeight = least)
                    .background(colorBg),
            )
        }

        "shape" -> {
            val shape = resolveTepShape(
                shapeKind = node.shapeKind,
                cornerRadiusDp = node.cornerRadiusDp,
                defaultRoundedCornerDp = 8f,
            )
            val least = if (LocalTepDrawsPicture.current) 0.dp else 16.dp
            var shapeMod = baseModifier
                .defaultMinSize(minWidth = least, minHeight = least)
                .clip(shape)
            if (node.gradientStops.size >= 2) {
                val colorStops = buildGradientColorStops(node.gradientStops, colorScheme)
                val sx = node.gradientStartX ?: 0.5f
                val sy = node.gradientStartY ?: 0f
                val ex = node.gradientEndX ?: 0.5f
                val ey = node.gradientEndY ?: 1f
                shapeMod = shapeMod.drawBehind {
                    if (size.minDimension <= 0f) return@drawBehind
                    drawRect(
                        brush = Brush.linearGradient(
                            colorStops = colorStops,
                            start = Offset(sx * size.width, sy * size.height),
                            end = Offset(ex * size.width, ey * size.height),
                        ),
                    )
                }
            } else {
                val fill = (node.fillColor ?: node.backgroundColor)?.resolve(colorScheme)
                if (fill != null) {
                    shapeMod = shapeMod.background(fill, shape)
                }
            }
            val stroke = node.strokeColor?.resolve(colorScheme)
            if (stroke != null && node.strokeWidthDp != null && node.strokeWidthDp > 0f) {
                shapeMod = shapeMod.border(node.strokeWidthDp.dp, stroke, shape)
            }
            Box(modifier = shapeMod)
        }

        "menu" -> {
            val isOpen: MutableState<Boolean> = LocalTepTitleMenu.current ?: remember { mutableStateOf(false) }
            var expanded by isOpen
            val inToolbar = LocalTepInToolbar.current
            val hasCustomLabel = node.title.isNullOrEmpty() && node.children.size >= 2
            val customLabel = if (hasCustomLabel) node.children.last() else null
            val rawItems = if (hasCustomLabel) node.children.dropLast(1) else node.children
            val menuLabelContent: @Composable RowScope.() -> Unit = {
                if (customLabel != null) {
                    TepRenderNode(customLabel, store, bridge)
                } else {
                    node.materialIcon?.let { iconName ->
                        Icon(resolveMaterialIcon(iconName), contentDescription = node.title)
                        if (!node.title.isNullOrEmpty()) {
                            Spacer(Modifier.width(6.dp))
                        }
                    }
                    Text(
                        text = node.title.orEmpty().ifEmpty { "Menu" },
                        maxLines = 1,
                        softWrap = false,
                        overflow = TextOverflow.Ellipsis,
                    )
                }
            }
            Box(modifier = baseModifier) {
                if (node.buttonStyle == "borderedProminent" || node.buttonStyle == "glassProminent") {
                    Button(
                        onClick = { expanded = true },
                        enabled = !node.isDisabled,
                        contentPadding = PaddingValues(horizontal = 12.dp, vertical = 6.dp),
                        content = menuLabelContent,
                    )
                } else if (inToolbar || node.buttonStyle == "borderless" || node.buttonStyle == "plain") {
                    TextButton(
                        onClick = { expanded = true },
                        enabled = !node.isDisabled,
                        contentPadding = PaddingValues(horizontal = 8.dp, vertical = 4.dp),
                        colors = if (node.buttonStyle == "plain") {
                            ButtonDefaults.textButtonColors(contentColor = LocalContentColor.current)
                        } else {
                            ButtonDefaults.textButtonColors()
                        },
                        content = menuLabelContent,
                    )
                } else {
                    OutlinedButton(
                        onClick = { expanded = true },
                        enabled = !node.isDisabled,
                        contentPadding = PaddingValues(horizontal = 12.dp, vertical = 6.dp),
                        content = menuLabelContent,
                    )
                }
                DropdownMenu(
                    expanded = expanded,
                    onDismissRequest = { expanded = false },
                    tonalElevation = 2.dp,
                    shadowElevation = 2.dp,
                    border = BorderStroke(1.dp, MaterialTheme.colorScheme.outlineVariant),
                ) {
                    CompositionLocalProvider(LocalTepTitleMenu provides null) {
                        TepMenuItems(
                            itemHandles = rawItems,
                            store = store,
                            bridge = bridge,
                            onDismiss = { expanded = false },
                        )
                    }
                }
            }
        }

        "datePicker" -> TepDatePickerNode(
            handle = handle,
            node = node,
            bridge = bridge,
            modifier = baseModifier,
        )

        "colorPicker" -> TepColorPickerNode(
            handle = handle,
            node = node,
            colorScheme = colorScheme,
            bridge = bridge,
            modifier = baseModifier,
        )

        "link" -> if (node.children.isNotEmpty()) {
            // The label is the app's own, with nothing around it.
            Row(
                modifier = baseModifier.clickable(enabled = !node.isDisabled, role = Role.Button) { bridge.onClick(handle) },
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(6.dp),
            ) {
                CompositionLocalProvider(LocalContentColor provides (node.tintColor?.resolve(colorScheme) ?: colorScheme.primary)) {
                    node.children.forEachKeyed { child -> TepRenderNode(child, store, bridge) }
                }
            }
        } else {
            TextButton(onClick = { bridge.onClick(handle) }, modifier = baseModifier) {
                Text(node.title ?: node.urlString.orEmpty())
            }
        }

        "contentUnavailable" -> Box(
            modifier = baseModifier.fillMaxWidth().padding(24.dp),
            contentAlignment = Alignment.Center,
        ) {
            Column(
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                if (!node.title.isNullOrEmpty()) {
                    node.materialIcon?.takeIf { it.isNotEmpty() }?.let { iconName ->
                        Icon(
                            imageVector = resolveMaterialIcon(iconName),
                            contentDescription = null,
                            modifier = Modifier.size(48.dp),
                            tint = MaterialTheme.colorScheme.onSurfaceVariant,
                        )
                    }
                    Text(
                        text = node.title,
                        style = MaterialTheme.typography.titleMedium,
                        textAlign = TextAlign.Center,
                    )
                    node.subtitle?.takeIf { it.isNotEmpty() }?.let {
                        Text(
                            text = it,
                            style = MaterialTheme.typography.bodyMedium,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                            textAlign = TextAlign.Center,
                        )
                    }
                }
                node.children.forEachKeyed { child ->
                    TepRenderNode(child, store, bridge)
                }
            }
        }

        "toolbar" -> {
            val parts = partitionToolbarChildren(node.children, store)
            if (handle in LocalTepHoistedToolbarHandles.current) {
                Box(modifier = baseModifier.fillMaxSize()) {
                    if (parts.content.size == 1) {
                        TepRenderNode(parts.content[0], store, bridge)
                    } else if (parts.content.isNotEmpty()) {
                        Column(modifier = Modifier.fillMaxSize()) {
                            parts.content.forEachKeyed { TepRenderNode(it, store, bridge) }
                        }
                    }
                }
            } else {
                val hasTopBar = parts.leading.isNotEmpty() || parts.principal.isNotEmpty() || parts.trailing.isNotEmpty()
                Scaffold(
                    modifier = baseModifier.fillMaxSize(),
                    topBar = {
                        if (hasTopBar) {
                            TopAppBar(
                                navigationIcon = {
                                    if (parts.leading.isNotEmpty()) {
                                        CompositionLocalProvider(LocalTepInToolbar provides true) {
                                            Row(
                                                horizontalArrangement = Arrangement.spacedBy(4.dp),
                                                verticalAlignment = Alignment.CenterVertically,
                                            ) {
                                                parts.leading.forEachKeyed { TepRenderNode(it, store, bridge) }
                                            }
                                        }
                                    }
                                },
                                title = {
                                    if (parts.principal.isNotEmpty()) {
                                        CompositionLocalProvider(LocalTepInToolbar provides true) {
                                            Row(
                                                horizontalArrangement = Arrangement.spacedBy(6.dp),
                                                verticalAlignment = Alignment.CenterVertically,
                                            ) {
                                                parts.principal.forEachKeyed { TepRenderNode(it, store, bridge) }
                                            }
                                        }
                                    }
                                },
                                actions = {
                                    if (parts.trailing.isNotEmpty()) {
                                        CompositionLocalProvider(LocalTepInToolbar provides true) {
                                            Row(
                                                horizontalArrangement = Arrangement.spacedBy(4.dp),
                                                verticalAlignment = Alignment.CenterVertically,
                                            ) {
                                                parts.trailing.forEachKeyed { TepRenderNode(it, store, bridge) }
                                            }
                                        }
                                    }
                                },
                            )
                        }
                    },
                    bottomBar = {
                        if (parts.bottom.isNotEmpty()) {
                            BottomAppBar {
                                CompositionLocalProvider(LocalTepInToolbar provides true) {
                                    Row(
                                        modifier = Modifier
                                            .fillMaxWidth()
                                            .padding(horizontal = 8.dp),
                                        horizontalArrangement = Arrangement.spacedBy(8.dp, Alignment.CenterHorizontally),
                                        verticalAlignment = Alignment.CenterVertically,
                                    ) {
                                        parts.bottom.forEachKeyed { TepRenderNode(it, store, bridge) }
                                    }
                                }
                            }
                        }
                    },
                ) { innerPadding ->
                    Box(modifier = Modifier.padding(innerPadding).fillMaxSize()) {
                        if (parts.content.size == 1) {
                            TepRenderNode(parts.content[0], store, bridge)
                        } else if (parts.content.isNotEmpty()) {
                            Column(modifier = Modifier.fillMaxSize()) {
                                parts.content.forEachKeyed { TepRenderNode(it, store, bridge) }
                            }
                        }
                    }
                }
            }
        }

        "form" -> {
            val isDesktop = LocalTepWindowWidthDp.current >= 840.dp
            Box(
                modifier = baseModifier
                    .fillMaxSize()
                    .unboundedHeightToContent().verticalScroll(rememberScrollState(), enabled = !node.scrollDisabled),
                contentAlignment = if (isDesktop) Alignment.TopCenter else Alignment.TopStart,
            ) {
                CompositionLocalProvider(LocalTepInVerticalScroll provides true) {
                    Column(
                        modifier = Modifier
                            .then(if (isDesktop) Modifier.widthIn(max = 680.dp) else Modifier)
                            .fillMaxWidth()
                            .padding(16.dp),
                        verticalArrangement = Arrangement.spacedBy(node.listSectionSpacing?.dp ?: 16.dp),
                    ) {
                        node.children.forEachKeyed { child -> TepRenderNode(child, store, bridge) }
                    }
                }
            }
        }

        "swipeActions" -> TepSwipeActionsNode(
            node = node,
            store = store,
            bridge = bridge,
            colorScheme = colorScheme,
            modifier = baseModifier,
        )

        "vStack" -> {
            if (node.kind == "vStack" && node.commandMenuRole == "bar") {
                val parts = partitionCommandMenuHostChildren(node.children, store)
                TepSizedBox(modifier = baseModifier.fillMaxSize()) {
                    val showMenuBar = parts.menus.isNotEmpty() && maxWidth >= 600.dp && maxHeight >= 500.dp
                    Column(modifier = Modifier.fillMaxSize()) {
                        if (showMenuBar) {
                            Surface(
                                color = MaterialTheme.colorScheme.surfaceContainerLow,
                                tonalElevation = 1.dp,
                                modifier = Modifier.fillMaxWidth(),
                            ) {
                                Row(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .unboundedWidthToContent().horizontalScroll(rememberScrollState())
                                        .padding(horizontal = 4.dp, vertical = 2.dp),
                                    horizontalArrangement = Arrangement.spacedBy(2.dp),
                                    verticalAlignment = Alignment.CenterVertically,
                                ) {
                                    parts.menus.forEach { menuHandle ->
                                        TepCommandMenuBarItem(
                                            handle = menuHandle,
                                            store = store,
                                            bridge = bridge,
                                        )
                                    }
                                }
                            }
                            HorizontalDivider()
                        }
                        Box(modifier = Modifier.weight(1f).fillMaxWidth()) {
                            if (parts.content.size == 1) {
                                TepRenderNode(parts.content[0], store, bridge)
                            } else if (parts.content.isNotEmpty()) {
                                Column(modifier = Modifier.fillMaxSize()) {
                                    parts.content.forEachKeyed { TepRenderNode(it, store, bridge) }
                                }
                            }
                        }
                    }
                }
            } else {
                val hasWeightedUnavailable = node.children.count { store.nodes[it]?.kind == "contentUnavailable" } > 1
                val stackAnimMod = if (store.layoutAnimationName != null) {
                    val dur = parseAnimationDurationMs(store.layoutAnimationName).coerceAtLeast(250)
                    Modifier.animateContentSize(animationSpec = tween(durationMillis = dur))
                } else {
                    Modifier
                }
                Column(
                    modifier = (if (hasWeightedUnavailable) baseModifier.fillMaxSize() else baseModifier).then(stackAnimMod),
                    horizontalAlignment = when (node.horizontalAlignment) {
                        "center" -> Alignment.CenterHorizontally
                        "trailing" -> Alignment.End
                        else -> Alignment.Start
                    },
                    verticalArrangement = Arrangement.spacedBy(node.spacingDp.dp),
                ) {
                    val inVerticalScroll = LocalTepInVerticalScroll.current
                    val hasWeightedContentSibling = !inVerticalScroll && node.children.any { id ->
                        val c = store.nodes[id] ?: return@any false
                        c.kind != "spacer" && (
                            tepFills(id, store, horizontal = false) ||
                                (c.heightDp == null && (c.fillMaxHeight || containsVerticalExpandingChild(id, store) || containsAspectRatioFitChild(id, store)))
                            )
                    }
                    val sectionEnds = tepSectionEnds(node, store)
                    CompositionLocalProvider(LocalTepInHorizontalRow provides false) {
                        node.children.forEachKeyed { child ->
                            val childNode = store.nodes[child]
                            when {
                                sectionEnds != null && childNode?.sectionPart != null -> {
                                    val width = if (tepFills(child, store, horizontal = true)) Modifier.fillMaxWidth() else Modifier
                                    Box(Modifier.tepSectionPart(childNode.sectionPart, sectionEnds, node.spacingDp.dp, isVertical = true, LocalTepPins.current).then(width), propagateMinConstraints = true) {
                                        TepRenderNode(child, store, bridge)
                                    }
                                }
                                childNode?.kind == "spacer" -> {
                                    // Only its least length beside what fills the column.
                                    val minLen = (childNode.minLengthDp ?: 0f).dp
                                    Spacer(modifier = if (hasWeightedContentSibling) Modifier.height(minLen) else Modifier.weight(1f).heightIn(min = minLen))
                                }
                                else -> {
                                    val fillsWidth = tepFills(child, store, horizontal = true)
                                    val fills = fillsWidth || tepFills(child, store, horizontal = false)
                                    val fillsHeight = (!inVerticalScroll || node.heightDp != null) && tepFills(child, store, horizontal = false)
                                    val mayGrow = !inVerticalScroll && childNode != null && childNode.heightDp == null
                                    val isUnavailable = hasWeightedUnavailable && childNode?.kind == "contentUnavailable"
                                    val height = when {
                                        fillsHeight -> Modifier.weight(1f)
                                        !fills && mayGrow && (childNode?.fillMaxHeight == true || containsVerticalExpandingChild(child, store)) -> Modifier.weight(1f)
                                        mayGrow && containsAspectRatioFitChild(child, store) -> Modifier.weight(1f, fill = false)
                                        !fills && isUnavailable -> Modifier.weight(1f).fillMaxWidth()
                                        else -> null
                                    }
                                    TepStackChild(
                                        child, store, bridge,
                                        modifier = if (fillsWidth) (height ?: Modifier).fillMaxWidth() else height ?: Modifier.takeIf { fills },
                                        propagates = fills && (fillsHeight || height == null),
                                        alignment = if (!fills && isUnavailable) Alignment.Center else Alignment.TopStart,
                                    )
                                }
                            }
                        }
                    }
                }
            }
        }

        "lazyHGrid" -> {
            val rows = (node.gridColumnSpecs.size.takeIf { it > 0 } ?: node.gridColumnCount ?: 2).coerceAtLeast(1)
            val cols = tepGridLines(node.children, rows, store)
            val hScroll = store.kept(handle, "horizontal") { ScrollState(0) }
            Row(
                modifier = baseModifier
                    .unboundedWidthToContent().horizontalScroll(hScroll),
                horizontalArrangement = Arrangement.spacedBy((node.gridHorizontalSpacingDp ?: node.spacingDp).dp),
                verticalAlignment = Alignment.Top,
            ) {
                cols.forEach { colChildren ->
                    CompositionLocalProvider(LocalTepHasNoWidth provides true) {
                        Column(verticalArrangement = Arrangement.spacedBy(node.spacingDp.dp)) {
                            colChildren.forEachKeyed { child ->
                                TepRenderNode(child, store, bridge)
                            }
                        }
                    }
                }
            }
        }

        "hStack", "gridRow" -> {
            val alignment = when (node.verticalAlignment) {
                "top" -> Alignment.Top
                "bottom" -> Alignment.Bottom
                else -> Alignment.CenterVertically
            }
            val sharesWidth = !LocalTepHasNoWidth.current
            val takesWidth = { id: Long ->
                val view = store.nodes[id]
                view != null && view.widthDp == null && !view.fixedSizeHorizontal &&
                    (view.fillMaxWidth || view.kind in setOf("textField", "secureField") || containsHorizontalExpandingChild(id, store))
            }
            val isLimited = { id: Long -> !takesWidth(id) && tepIsLimited(id, store) }
            val hasFillingSibling = sharesWidth && node.children.any { id ->
                store.nodes[id]?.kind != "spacer" && (tepFills(id, store, horizontal = true) || takesWidth(id))
            }
            val sectionEnds = tepSectionEnds(node, store)
            if (sharesWidth && !hasFillingSibling && sectionEnds == null && node.children.none(isLimited) &&
                node.children.any { store.nodes[it]?.kind == "spacer" }
            ) {
                CompositionLocalProvider(LocalTepInHorizontalRow provides true) { TepSpacedRow(node, store, bridge, baseModifier, alignment) }
            } else Row(
                // Views that take all the height there is are as tall as the tallest one.
                modifier = if (node.fixedSizeVertical && node.children.any { store.nodes[it]?.fillMaxHeight == true }) baseModifier.tepIdealHeight() else baseModifier,
                verticalAlignment = alignment,
                horizontalArrangement = Arrangement.spacedBy(node.spacingDp.dp),
            ) {
                // Beside a view that keeps its width, the longest text gets what is left and wraps.
                val givesWay = if (sharesWidth && node.children.any { store.nodes[it]?.fixedSizeHorizontal == true }) {
                    node.children.filter { id -> store.nodes[id]?.let { it.widthDp == null && !it.fixedSizeHorizontal } == true }
                        .maxByOrNull { textLength(it, store) }?.takeIf { textLength(it, store) > 0 }
                } else {
                    null
                }
                CompositionLocalProvider(LocalTepInHorizontalRow provides true) {
                    node.children.forEachIndexedKeyed { idx, child ->
                        val childNode = store.nodes[child]
                        val hasFollowingSibling = idx < node.children.lastIndex
                        when {
                            sectionEnds != null && childNode?.sectionPart != null -> {
                                val height = if (tepFills(child, store, horizontal = false)) Modifier.fillMaxHeight() else Modifier
                                Box(Modifier.tepSectionPart(childNode.sectionPart, sectionEnds, node.spacingDp.dp, isVertical = false, LocalTepPins.current).then(height), propagateMinConstraints = true) {
                                    TepRenderNode(child, store, bridge)
                                }
                            }
                            childNode?.kind == "spacer" && hasFillingSibling ->
                                Spacer(modifier = Modifier.width((childNode.minLengthDp ?: 0f).dp))
                            childNode?.kind == "spacer" -> {
                                val minLen = childNode.minLengthDp
                                if (minLen != null && minLen > 0f) {
                                    Spacer(modifier = Modifier.width(minLen.dp))
                                }
                                Spacer(modifier = Modifier.weight(1f))
                            }
                            else -> {
                                val fillsWidth = tepFills(child, store, horizontal = true)
                                val fillsHeight = tepFills(child, store, horizontal = false)
                                val mayGiveWay = sharesWidth && childNode != null && childNode.widthDp == null && !childNode.fixedSizeHorizontal
                                val fills = !(sharesWidth && isLimited(child)) && (fillsWidth || fillsHeight)
                                val modifier = when {
                                    sharesWidth && isLimited(child) -> Modifier.tepShare(
                                        node.children.withIndex().count { (at, id) ->
                                            at >= idx && isLimited(id) || !isLimited(id) && store.nodes[id]?.kind != "spacer" && (tepFills(id, store, horizontal = true) || takesWidth(id))
                                        },
                                    )
                                    fills -> (if (sharesWidth && fillsWidth) Modifier.weight(1f) else Modifier)
                                        .then(if (fillsHeight) Modifier.fillMaxHeight() else Modifier)
                                    sharesWidth && takesWidth(child) -> Modifier.weight(1f)
                                    child == givesWay || mayGiveWay && (
                                        (childNode?.layoutPriority ?: 0f) > 0f ||
                                            childNode?.kind == "text" && childNode.lineLimit == 1 && hasFollowingSibling
                                        ) -> Modifier.weight(1f, fill = false)
                                    else -> null
                                }
                                TepStackChild(child, store, bridge, modifier, propagates = fills)
                            }
                        }
                    }
                }
            }
        }

        "zStack" -> CompositionLocalProvider(
            LocalTepRoom provides if (node.gestureKind == "geometry") null else TepRoom(node.children, tepStackAlignment(node)),
        ) {
            TepZStackNode(
                handle = handle,
                node = node,
                store = store,
                bridge = bridge,
                modifier = baseModifier,
            )
        }

        else -> TepOwnMethod { when (node.kind) {
        "hSplitView" -> {
            val first = node.children.getOrNull(0)
            val second = node.children.getOrNull(1)
            if (LocalTepWindowWidthDp.current < 600.dp) {
                Column(modifier = baseModifier.fillMaxSize()) {
                    if (first != null) {
                        Box(modifier = Modifier.weight(0.45f).fillMaxWidth()) {
                            TepRenderNode(first, store, bridge)
                        }
                    }
                    if (first != null && second != null) {
                        HorizontalDivider()
                    }
                    if (second != null) {
                        Box(modifier = Modifier.weight(0.55f).fillMaxWidth()) {
                            TepRenderNode(second, store, bridge)
                        }
                    }
                }
            } else {
                var fraction by rememberSaveable(handle) { mutableFloatStateOf(0.35f) }
                var totalWidthPx by remember { mutableFloatStateOf(0f) }
                val latestWidthPx by rememberUpdatedState(totalWidthPx)
                val density = LocalDensity.current
                val minPanePx = with(density) { 260.dp.toPx() }
                val resizeContext = LocalContext.current
                val resizeIcon = remember(resizeContext) {
                    PointerIcon(
                        android.view.PointerIcon.getSystemIcon(
                            resizeContext,
                            android.view.PointerIcon.TYPE_HORIZONTAL_DOUBLE_ARROW,
                        ),
                    )
                }
                Row(
                    modifier = baseModifier
                        .fillMaxSize()
                        .onSizeChanged { totalWidthPx = it.width.toFloat() },
                ) {
                    val safeFraction = fraction.coerceIn(0.15f, 0.85f)
                    if (first != null) {
                        Box(modifier = Modifier.weight(safeFraction).fillMaxHeight()) {
                            TepRenderNode(first, store, bridge)
                        }
                    }
                    if (first != null && second != null) {
                        Box(
                            modifier = Modifier
                                .width(12.dp)
                                .fillMaxHeight()
                                .pointerHoverIcon(resizeIcon, overrideDescendants = true)
                                .pointerInput(handle) {
                                    detectHorizontalDragGestures { change, dragAmount ->
                                        change.consume()
                                        val w = latestWidthPx
                                        if (w <= 1f) return@detectHorizontalDragGestures
                                        val minFrac = if (w >= minPanePx * 2f) (minPanePx / w) else 0.2f
                                        val maxFrac = (1f - minFrac).coerceAtLeast(minFrac)
                                        fraction = (fraction + dragAmount / w).coerceIn(minFrac, maxFrac)
                                    }
                                },
                            contentAlignment = Alignment.Center,
                        ) {
                            VerticalDivider(color = colorScheme.outlineVariant)
                        }
                    }
                    if (second != null) {
                        Box(modifier = Modifier.weight((1f - safeFraction).coerceAtLeast(0.15f)).fillMaxHeight()) {
                            TepRenderNode(second, store, bridge)
                        }
                    }
                }
            }
        }

        "vSplitView" -> {
            val top = node.children.getOrNull(0)
            val bottom = node.children.getOrNull(1)
            var fraction by rememberSaveable(handle) { mutableFloatStateOf(0.5f) }
            var totalHeightPx by remember { mutableFloatStateOf(0f) }
            val latestHeightPx by rememberUpdatedState(totalHeightPx)
            val density = LocalDensity.current
            val minPanePx = with(density) { 160.dp.toPx() }
            val resizeContext = LocalContext.current
            val resizeIcon = remember(resizeContext) {
                PointerIcon(
                    android.view.PointerIcon.getSystemIcon(
                        resizeContext,
                        android.view.PointerIcon.TYPE_VERTICAL_DOUBLE_ARROW,
                    ),
                )
            }
            Column(
                modifier = baseModifier
                    .fillMaxSize()
                    .onSizeChanged { totalHeightPx = it.height.toFloat() },
            ) {
                val safeFraction = fraction.coerceIn(0.15f, 0.85f)
                if (top != null) {
                    Box(modifier = Modifier.weight(safeFraction).fillMaxWidth()) {
                        TepRenderNode(top, store, bridge)
                    }
                }
                if (top != null && bottom != null) {
                    Box(
                        modifier = Modifier
                            .height(12.dp)
                            .fillMaxWidth()
                            .pointerHoverIcon(resizeIcon, overrideDescendants = true)
                            .pointerInput(handle) {
                                detectVerticalDragGestures { change, dragAmount ->
                                    change.consume()
                                    val h = latestHeightPx
                                    if (h <= 1f) return@detectVerticalDragGestures
                                    val minFrac = if (h >= minPanePx * 2f) (minPanePx / h) else 0.2f
                                    val maxFrac = (1f - minFrac).coerceAtLeast(minFrac)
                                    fraction = (fraction + dragAmount / h).coerceIn(minFrac, maxFrac)
                                }
                            },
                        contentAlignment = Alignment.Center,
                    ) {
                        HorizontalDivider(color = colorScheme.outlineVariant)
                    }
                }
                if (bottom != null) {
                    Box(modifier = Modifier.weight((1f - safeFraction).coerceAtLeast(0.15f)).fillMaxWidth()) {
                        TepRenderNode(bottom, store, bridge)
                    }
                }
            }
        }

        "inspector" -> {
            val content = node.children.getOrNull(0)
            val panel = node.children.getOrNull(1)
            if (LocalTepWindowWidthDp.current < 600.dp) {
                Box(modifier = baseModifier.fillMaxSize()) {
                    if (content != null) {
                        TepRenderNode(content, store, bridge)
                    }
                    if (node.isPresented && panel != null) {
                        ModalBottomSheet(
                            onDismissRequest = { bridge.onClick(handle) },
                        ) {
                            Box(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .padding(horizontal = 16.dp, vertical = 12.dp),
                            ) {
                                TepRenderNode(panel, store, bridge)
                            }
                        }
                    }
                }
            } else {
                Row(modifier = baseModifier.fillMaxSize()) {
                    if (content != null) {
                        Box(modifier = Modifier.weight(1f).fillMaxHeight()) {
                            TepRenderNode(content, store, bridge)
                        }
                    }
                    if (node.isPresented && panel != null) {
                        VerticalDivider()
                        Surface(
                            color = colorScheme.surfaceContainerLow,
                            modifier = Modifier.width(store.nodes[panel]?.sidebarWidthDp?.takeIf { it > 0f }?.dp ?: 280.dp).fillMaxHeight(),
                        ) {
                            Box(modifier = Modifier.fillMaxSize().padding(14.dp)) {
                                TepRenderNode(panel, store, bridge)
                            }
                        }
                    }
                }
            }
        }

        "webView" -> {
            val contentSignature = "${node.urlString.orEmpty()}|${node.webHTML.orEmpty()}|${node.webBaseURL.orEmpty()}|${node.webJavaScriptEnabled}"
            AndroidView(
                modifier = baseModifier,
                factory = { ctx ->
                    android.webkit.WebView(ctx).apply {
                        settings.allowFileAccess = false
                        settings.allowContentAccess = false
                        settings.mixedContentMode = android.webkit.WebSettings.MIXED_CONTENT_NEVER_ALLOW
                        configureWebViewJavaScript(settings, node.webJavaScriptEnabled)
                        webViewClient = android.webkit.WebViewClient()
                    }
                },
                update = { wv ->
                    if (wv.settings.javaScriptEnabled != node.webJavaScriptEnabled) {
                        configureWebViewJavaScript(wv.settings, node.webJavaScriptEnabled)
                    }
                    if (wv.tag != contentSignature) {
                        wv.tag = contentSignature
                        val html = node.webHTML
                        val url = node.urlString
                        if (!html.isNullOrEmpty()) {
                            wv.loadDataWithBaseURL(node.webBaseURL, html, "text/html", "utf-8", null)
                        } else if (!url.isNullOrEmpty()) {
                            wv.loadUrl(url)
                        }
                    }
                },
                onRelease = { wv ->
                    wv.stopLoading()
                    wv.destroy()
                },
            )
        }

        "videoPlayer" -> {
            val urlSignature = node.urlString.orEmpty()
            Box(modifier = baseModifier) {
                AndroidView(
                    modifier = Modifier.fillMaxSize(),
                    factory = { ctx ->
                        android.widget.VideoView(ctx).apply {
                            val controller = android.widget.MediaController(ctx)
                            controller.setAnchorView(this)
                            setMediaController(controller)
                        }
                    },
                    update = { vv ->
                        if (vv.tag != urlSignature) {
                            vv.tag = urlSignature
                            if (urlSignature.isNotEmpty()) {
                                vv.setVideoURI(android.net.Uri.parse(urlSignature))
                            }
                        }
                        if (urlSignature.isNotEmpty()) {
                            if (node.isOn && !vv.isPlaying) {
                                vv.start()
                            } else if (!node.isOn && vv.isPlaying) {
                                vv.pause()
                            }
                        }
                    },
                    onRelease = { vv ->
                        vv.stopPlayback()
                    },
                )
                node.children.forEachKeyed { child -> TepRenderNode(child, store, bridge) }
            }
        }

        "nativeHost" -> Box(modifier = baseModifier) {
            val registeredFactory = node.nativeViewType?.let { TepNativeViewRegistry.resolve(it) }
            if (registeredFactory != null) {
                registeredFactory(node, store, bridge)
            } else if (node.nativeViewType == "TepSurface") {
                TepSurface(node.nativeViewData["content"]?.toLongOrNull() ?: 0)
            } else if (node.children.isNotEmpty()) {
                node.children.forEachKeyed { child -> TepRenderNode(child, store, bridge) }
            } else {
                node.nativeViewType?.takeIf { it.isNotEmpty() }?.let { typeName ->
                    Text(
                        text = typeName,
                        style = MaterialTheme.typography.labelSmall,
                        color = colorScheme.onSurfaceVariant,
                    )
                }
            }
        }

        "scrollView" -> {
            val viewport = remember { mutableStateOf(IntSize.Zero) }
            baseModifier = baseModifier.onSizeChanged { viewport.value = it }
            if (node.reportsPosition) {
                val density = LocalDensity.current.density
                LaunchedEffect(viewport.value) {
                    bridge.onSizeChanged(handle, (viewport.value.width / density).toDouble(), (viewport.value.height / density).toDouble())
                }
            }
            // Else it is only as high as what is in it, where nothing asks for more.
            val scrollModifier = if ((node.scrollAnchors.alignY ?: 0.0) > 0) baseModifier.fillMaxHeight() else baseModifier
            val snapTargets = remember { TepSnapTargets() }
            CompositionLocalProvider(LocalTepScrollViewport provides viewport, LocalTepSnapTargets provides snapTargets.takeIf { node.scrollSnap == "aligned" }, LocalTepScrollBarFlashes provides node.scrollAnchors.barFlashes) {
            when (node.scrollAxes) {
            "horizontal" -> {
                val hScroll = store.kept(handle, "horizontal") { ScrollState(0) }
                TepHoldScroll(hScroll, node.scrollAnchors.startX, node.scrollAnchors.heldX, store.kept(handle, "horizontalAnchor") { TepScrollHold() })
                val scrollBoxMod = if (node.widthDp == null && !node.fixedSizeHorizontal) {
                    baseModifier.fillMaxWidth()
                } else {
                    baseModifier
                }
                Box(modifier = scrollBoxMod) {
                    Row(
                        modifier = Modifier
                            .align(BiasAlignment((node.scrollAnchors.alignX ?: 0.0).toFloat() * 2 - 1, -1f))
                            .unboundedWidthToContent()
                            .horizontalScroll(hScroll, enabled = !node.scrollDisabled, flingBehavior = tepSnapFling(node, hScroll, false, snapTargets, store))
                            .onPlaced { snapTargets.content = it }
                            .shiftWheelHorizontalScroll(hScroll),
                    ) {
                        CompositionLocalProvider(LocalTepHasNoWidth provides true, LocalTepPins provides remember(hScroll) { TepPins(hScroll, false, snapTargets) }) {
                            node.children.forEachKeyed { child -> TepRenderNode(child, store, bridge) }
                        }
                    }
                    TepHorizontalScrollbar(
                        scrollState = hScroll,
                        modifier = Modifier.align(Alignment.BottomCenter),
                    )
                }
            }
            "both" -> {
                val vScroll = store.kept(handle, "vertical") { ScrollState(0) }
                TepHoldScroll(vScroll, node.scrollAnchors.startY, node.scrollAnchors.heldY, store.kept(handle, "verticalAnchor") { TepScrollHold() })
                val hScroll = store.kept(handle, "horizontal") { ScrollState(0) }
                TepHoldScroll(hScroll, node.scrollAnchors.startX, node.scrollAnchors.heldX, store.kept(handle, "horizontalAnchor") { TepScrollHold() })
                Box(modifier = scrollModifier) {
                    Box(
                        modifier = Modifier
                            .align(BiasAlignment((node.scrollAnchors.alignX ?: 0.0).toFloat() * 2 - 1, (node.scrollAnchors.alignY ?: 0.0).toFloat() * 2 - 1))
                            .tepFreeDrag(hScroll, vScroll, node.scrollAnchors.locksAxis, isEnabled = !node.scrollDisabled)
                            .unboundedHeightToContent().verticalScroll(vScroll, enabled = !node.scrollDisabled)
                            .unboundedWidthToContent().horizontalScroll(hScroll, enabled = !node.scrollDisabled)
                            .onPlaced { snapTargets.content = it }
                            .shiftWheelHorizontalScroll(hScroll),
                    ) {
                        CompositionLocalProvider(
                            LocalTepInVerticalScroll provides true,
                            LocalTepHasNoWidth provides true,
                            LocalTepPins provides remember(vScroll) { TepPins(vScroll, true, snapTargets) },
                        ) {
                            Column {
                                node.children.forEachKeyed { child -> TepRenderNode(child, store, bridge) }
                            }
                        }
                    }
                    TepVerticalScrollbar(
                        scrollState = vScroll,
                        modifier = Modifier.align(Alignment.CenterEnd),
                    )
                    TepHorizontalScrollbar(
                        scrollState = hScroll,
                        modifier = Modifier.align(Alignment.BottomCenter),
                    )
                }
            }
            else -> {
                val vScroll = store.kept(handle, "vertical") { ScrollState(0) }
                TepHoldScroll(vScroll, node.scrollAnchors.startY, node.scrollAnchors.heldY, store.kept(handle, "verticalAnchor") { TepScrollHold() })
                Box(modifier = scrollModifier) {
                    CompositionLocalProvider(LocalTepInVerticalScroll provides true, LocalTepPins provides remember(vScroll) { TepPins(vScroll, true, snapTargets) }) {
                        Column(
                            modifier = Modifier.align(BiasAlignment(-1f, (node.scrollAnchors.alignY ?: 0.0).toFloat() * 2 - 1))
                                .fillMaxWidth().unboundedHeightToContent()
                                .verticalScroll(vScroll, enabled = !node.scrollDisabled, flingBehavior = tepSnapFling(node, vScroll, true, snapTargets, store))
                                .onPlaced { snapTargets.content = it },
                            horizontalAlignment = Alignment.CenterHorizontally,
                        ) {
                            node.children.forEachKeyed { child -> TepRenderNode(child, store, bridge) }
                        }
                    }
                    TepVerticalScrollbar(
                        scrollState = vScroll,
                        modifier = Modifier.align(Alignment.CenterEnd),
                    )
                }
            }
        }
            }
        }

        "list" -> {
            val isInsetCard = node.listStyle in setOf("inset", "insetGrouped", "grouped")
            val listState = store.kept(handle, "list") { LazyListState() }
            val viewport = remember { mutableStateOf(IntSize.Zero) }
            TepRevealRow(listState, node, store)
            TepHoldList(listState, node.scrollAnchors.startY, node.scrollAnchors.heldY, store.kept(handle, "listAnchor") { TepListHold() })
            val hasSections = node.children.any { store.nodes[it]?.kind == "section" }
            val sectionIndex = if (node.listIndex.isHidden) emptyList() else node.children.mapIndexedNotNull { place, child ->
                store.nodes[child]?.takeIf { it.kind == "section" }?.listIndex?.label?.takeIf { it.isNotEmpty() }?.let { it to place }
            }
            val listColor = if (node.hidesScrollBackground) Color.Transparent else colorScheme.surfaceContainerLow
            val listContent: @Composable (Modifier) -> Unit = { listMod ->
                CompositionLocalProvider(
                    LocalTepScrollViewport provides viewport,
                    LocalTepInList provides true,
                    LocalTepInHorizontalRow provides false,
                    LocalTepList provides handle,
                    LocalTepScrollBarFlashes provides node.scrollAnchors.barFlashes,
                    LocalTepInInsetList provides isInsetCard,
                    LocalTepListColor provides listColor,
                    LocalTepAlternatesRows provides node.alternatesRows,
                    LocalTepMinRowHeight provides node.minListRowHeight,
                    LocalTepInVerticalScroll provides true,
                ) {
                val border = if (node.listStyle == "bordered") Modifier.border(1.dp, colorScheme.outlineVariant) else Modifier
                Box(modifier = listMod.fillMaxWidth().then(border)) {
                    LazyColumn(
                        state = listState,
                        userScrollEnabled = !node.scrollDisabled,
                        modifier = Modifier.fillMaxWidth().padding(end = if (sectionIndex.isEmpty()) 0.dp else tepSectionIndexWidth)
                            .unboundedHeightToWindow().onSizeChanged { viewport.value = it },
                        verticalArrangement = Arrangement.spacedBy(
                            node.listSectionSpacing?.dp?.takeIf { hasSections } ?: node.listRowSpacing?.dp?.takeIf { !hasSections }
                                ?: if (!isInsetCard) 4.dp else if (hasSections) 16.dp else 0.dp,
                        ),
                    ) {
                        itemsIndexed(node.children, key = { _, id -> id }) { rowIdx, child ->
                            if (store.nodes[child]?.kind == "section") {
                                TepRenderNode(child, store, bridge)
                            } else {
                                val next = node.children.getOrNull(rowIdx + 1)?.takeIf { store.nodes[it]?.kind != "section" }
                                // Sections have cards of their own, so rows beside them do too.
                                val cardColor = if (isInsetCard && hasSections) listColor else Color.Transparent
                                Column(modifier = Modifier.clip(if (isInsetCard && hasSections) MaterialTheme.shapes.medium else RectangleShape).background(cardColor)) {
                                    TepListRow(child, next, rowIdx, isInsetCard, store, bridge)
                                }
                            }
                        }
                    }
                    if (sectionIndex.isEmpty()) {
                        TepLazyVerticalScrollbar(
                            listState = listState,
                            totalItemCount = node.children.size,
                            modifier = Modifier.align(Alignment.CenterEnd),
                        )
                    } else {
                        TepSectionIndex(sectionIndex, listState, Modifier.matchParentSize().wrapContentWidth(Alignment.End))
                    }
                }
                }
            }
            if (isInsetCard && hasSections) {
                listContent(baseModifier.padding(horizontal = 4.dp))
            } else if (isInsetCard) {
                Surface(
                    shape = MaterialTheme.shapes.medium,
                    color = listColor,
                    modifier = baseModifier.fillMaxWidth().padding(horizontal = 4.dp),
                ) {
                    listContent(Modifier)
                }
            } else {
                listContent(baseModifier)
            }
        }

        "section" -> {
            val inList = LocalTepInList.current
            val isInsetCard = LocalTepInInsetList.current
            val header = node.children.firstOrNull()?.takeIf { node.sectionHasHeaderView }
            val footer = node.children.lastOrNull()?.takeIf { node.sectionHasFooterView && it != header }
            val rows = node.children.filter { it != header && it != footer }
            val inset = if (inList) 16.dp else 4.dp
            Column(
                modifier = baseModifier.fillMaxWidth(),
                verticalArrangement = Arrangement.spacedBy(if (inList) 4.dp else 8.dp),
            ) {
                node.title?.takeIf { it.isNotEmpty() }?.let { title ->
                    Text(
                        text = title,
                        style = MaterialTheme.typography.titleSmall,
                        color = if (inList) colorScheme.onSurfaceVariant else colorScheme.primary,
                        modifier = Modifier.padding(horizontal = inset, vertical = if (inList) 4.dp else 0.dp),
                    )
                }
                val secondary: @Composable (Long) -> Unit = { child ->
                    CompositionLocalProvider(LocalContentColor provides colorScheme.onSurfaceVariant) {
                        Box(modifier = Modifier.padding(horizontal = inset, vertical = 4.dp)) {
                            TepRenderNode(child, store, bridge)
                        }
                    }
                }
                header?.let { secondary(it) }
                if (inList && rows.isNotEmpty()) {
                    Surface(
                        shape = if (isInsetCard) MaterialTheme.shapes.medium else RectangleShape,
                        color = if (isInsetCard) LocalTepListColor.current ?: colorScheme.surfaceContainerLow else Color.Transparent,
                        contentColor = LocalContentColor.current,
                        modifier = Modifier.fillMaxWidth(),
                    ) {
                        Column(verticalArrangement = Arrangement.spacedBy(node.listRowSpacing?.dp ?: 0.dp)) {
                            rows.forEachIndexedKeyed { index, child ->
                                TepListRow(child, rows.getOrNull(index + 1), index, isInsetCard, store, bridge)
                            }
                        }
                    }
                } else if (rows.isNotEmpty()) {
                    Surface(
                        shape = MaterialTheme.shapes.medium,
                        color = colorScheme.surfaceContainerLow,
                        modifier = Modifier.fillMaxWidth(),
                    ) {
                        Column(
                            modifier = Modifier.padding(14.dp),
                            verticalArrangement = Arrangement.spacedBy(8.dp),
                        ) {
                            rows.forEachKeyed { child -> TepSectionRow(child, store, bridge) }
                        }
                    }
                }
                footer?.let { secondary(it) }
            }
        }

        "groupBox" -> OutlinedCard(
            shape = MaterialTheme.shapes.medium,
            colors = CardDefaults.outlinedCardColors(containerColor = colorScheme.surfaceContainerLow),
            border = BorderStroke(1.dp, colorScheme.outlineVariant),
            modifier = baseModifier.fillMaxWidth(),
        ) {
            Column(
                modifier = Modifier.padding(14.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                node.title?.takeIf { it.isNotEmpty() }?.let {
                    Text(it, style = MaterialTheme.typography.titleSmall, color = colorScheme.onSurface)
                }
                node.children.forEachKeyed { child -> TepRenderNode(child, store, bridge) }
            }
        }

        "disclosureGroup" -> OutlinedCard(modifier = baseModifier.fillMaxWidth()) {
            val hasCustomHeader = node.title.isNullOrEmpty() && node.children.isNotEmpty()
            val headerChild = if (hasCustomHeader) node.children.first() else null
            val bodyChildren = if (hasCustomHeader) node.children.drop(1) else node.children
            Column(modifier = Modifier.padding(12.dp)) {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .heightIn(min = 48.dp)
                        .pointerHoverIcon(PointerIcon.Hand)
                        .clickable { bridge.onBoolChanged(handle, !node.isExpanded) },
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    if (headerChild != null) {
                        Box(modifier = Modifier.weight(1f)) {
                            TepRenderNode(headerChild, store, bridge)
                        }
                    } else {
                        Text(node.title.orEmpty(), style = MaterialTheme.typography.titleSmall)
                    }
                    Icon(
                        if (node.isExpanded) Icons.Rounded.KeyboardArrowDown else Icons.Rounded.ChevronRight,
                        contentDescription = null,
                    )
                }
                if (node.isExpanded && bodyChildren.isNotEmpty()) {
                    Spacer(Modifier.height(8.dp))
                    bodyChildren.forEachKeyed { child -> TepRenderNode(child, store, bridge) }
                }
            }
        }

        "table" -> TepTableNode(
            handle = handle,
            node = node,
            store = store,
            bridge = bridge,
            colorScheme = colorScheme,
            modifier = baseModifier,
        )

        "navigationSplitView" -> TepSizedBox(modifier = baseModifier.fillMaxSize()) {
            val isExpandedWidth = maxWidth >= 600.dp
            val isDetailOnly = node.columnVisibility == "detailOnly"
            val isThreeColumn = !isDetailOnly && node.children.size >= 3 && maxWidth >= 840.dp
            val sidebar = if (isDetailOnly) null else node.children.getOrNull(0)
            val middleContent = if (isThreeColumn) node.children.getOrNull(1) else null
            val detail = when {
                isDetailOnly -> node.children.getOrNull(0)
                isThreeColumn -> node.children.getOrNull(2)
                else -> node.children.getOrNull(1)
            }
            val sidebarTitle = sidebar?.let { store.nodes[it]?.let { n -> resolveNavigationTitle(n, store) } }
            val middleTitle = middleContent?.let { store.nodes[it]?.let { n -> resolveNavigationTitle(n, store) } }
            val hoistedSplitToolbars = if (sidebar != null) findHoistableToolbars(listOf(sidebar), store) else emptyList()
            val splitLeadingActions = mutableListOf<Long>()
            val splitTrailingActions = mutableListOf<Long>()
            hoistedSplitToolbars.forEach { tbHandle ->
                store.nodes[tbHandle]?.let { tbNode ->
                    val parts = partitionToolbarChildren(tbNode.children, store)
                    splitLeadingActions.addAll(parts.leading)
                    splitTrailingActions.addAll(parts.trailing)
                }
            }
            if (isExpandedWidth) {
                val defaultSidebarWidth = if (isThreeColumn && maxWidth < 900.dp) 210.dp else 250.dp
                val sidebarWidth = node.sidebarWidthDp?.takeIf { it > 0f }?.dp ?: defaultSidebarWidth
                val middleWidth = if (maxWidth >= 1000.dp) 280.dp else 230.dp
                val useDesktopPaneShell = maxWidth >= 840.dp
                val mergedHoisted = LocalTepHoistedToolbarHandles.current + hoistedSplitToolbars
                CompositionLocalProvider(LocalTepHoistedToolbarHandles provides mergedHoisted) {
                Surface(
                    color = if (useDesktopPaneShell) colorScheme.surfaceContainerLow else colorScheme.surface,
                    modifier = Modifier.fillMaxSize(),
                ) {
                    Column(
                        modifier = Modifier
                            .fillMaxSize()
                            .windowInsetsPadding(WindowInsets.safeDrawing.only(WindowInsetsSides.Top + WindowInsetsSides.Bottom)),
                    ) {
                        if (splitLeadingActions.isNotEmpty() || splitTrailingActions.isNotEmpty()) {
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .padding(horizontal = 16.dp, vertical = 4.dp),
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(8.dp),
                            ) {
                                CompositionLocalProvider(LocalTepInToolbar provides true) {
                                    splitLeadingActions.forEachKeyed { TepRenderNode(it, store, bridge) }
                                }
                                if (sidebarTitle != null) {
                                    Text(
                                        text = sidebarTitle,
                                        style = MaterialTheme.typography.titleMedium,
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis,
                                    )
                                }
                                Spacer(modifier = Modifier.weight(1f))
                                CompositionLocalProvider(LocalTepInToolbar provides true) {
                                    Row(
                                        horizontalArrangement = Arrangement.spacedBy(4.dp),
                                        verticalAlignment = Alignment.CenterVertically,
                                    ) {
                                        splitTrailingActions.forEachKeyed { TepRenderNode(it, store, bridge) }
                                    }
                                }
                            }
                        }
                        Row(
                            modifier = Modifier
                                .weight(1f)
                                .fillMaxWidth()
                                .then(if (useDesktopPaneShell) Modifier.padding(horizontal = 8.dp, vertical = 4.dp) else Modifier),
                            horizontalArrangement = Arrangement.spacedBy(if (useDesktopPaneShell) 8.dp else 0.dp),
                        ) {
                            if (sidebar != null) {
                                Surface(
                                    color = colorScheme.surfaceContainerLow,
                                    shape = if (useDesktopPaneShell) RoundedCornerShape(16.dp) else RectangleShape,
                                    modifier = Modifier.width(sidebarWidth).fillMaxHeight(),
                                ) {
                                    Column(modifier = Modifier.fillMaxSize()) {
                                        if (splitLeadingActions.isEmpty() && splitTrailingActions.isEmpty()) {
                                            sidebarTitle?.let { title ->
                                                Text(
                                                    text = title,
                                                    style = MaterialTheme.typography.titleMedium,
                                                    modifier = Modifier.padding(horizontal = 16.dp, vertical = 12.dp),
                                                )
                                            }
                                        }
                                        Box(modifier = Modifier.weight(1f).fillMaxWidth()) {
                                            TepRenderNode(sidebar, store, bridge)
                                        }
                                    }
                                }
                                if (!useDesktopPaneShell) VerticalDivider()
                            }
                            if (middleContent != null) {
                                Surface(
                                    color = colorScheme.surfaceContainerLowest,
                                    shape = if (useDesktopPaneShell) RoundedCornerShape(16.dp) else RectangleShape,
                                    modifier = Modifier.width(middleWidth).fillMaxHeight(),
                                ) {
                                    Column(modifier = Modifier.fillMaxSize()) {
                                        middleTitle?.let { title ->
                                            Text(
                                                text = title,
                                                style = MaterialTheme.typography.titleMedium,
                                                modifier = Modifier.padding(horizontal = 16.dp, vertical = 12.dp),
                                            )
                                        }
                                        Box(modifier = Modifier.weight(1f).fillMaxWidth()) {
                                            TepRenderNode(middleContent, store, bridge)
                                        }
                                    }
                                }
                                if (!useDesktopPaneShell) VerticalDivider()
                            }
                            Surface(
                                color = colorScheme.surfaceContainerLowest,
                                shape = if (useDesktopPaneShell) RoundedCornerShape(16.dp) else RectangleShape,
                                modifier = Modifier.weight(1f).fillMaxHeight(),
                            ) {
                                Box(modifier = Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                                    if (detail != null) {
                                        TepRenderNode(detail, store, bridge)
                                    }
                                }
                            }
                        }
                    }
                }
                }
            } else {
                // One column at a time, as a page: the sidebar first, then what was picked in it.
                val index = node.compactColumn.coerceIn(0, maxOf(0, node.children.lastIndex))
                val column = node.children.getOrNull(index)
                val goBack: (() -> Unit)? = if (index > 0) ({ bridge.onClick(handle) }) else null
                if (column != null && store.nodes[column]?.kind == "navigationStack") {
                    // It has a bar of its own.
                    CompositionLocalProvider(LocalTepColumnBack provides goBack) {
                        TepRenderNode(column, store, bridge)
                    }
                } else if (column != null) {
                    key(column) {
                        TepNavigationPage(
                            node.copy(children = listOf(column), navigationTitle = null), goBack, Modifier, store, bridge,
                            alignment = if (index == node.children.lastIndex) Alignment.Center else Alignment.TopStart,
                        )
                    }
                }
            }
        }

        "navigationStack" -> {
            val leaveColumn = LocalTepColumnBack.current
            CompositionLocalProvider(LocalTepColumnBack provides null) {
                TepNavigationPage(
                    node, if (node.canGoBack) ({ bridge.onClick(handle) }) else leaveColumn, baseModifier, store, bridge,
                )
            }
        }

        else -> TepOwnMethod { when (node.kind) {
        "tabView" -> {
            if (node.options.isNotEmpty()) {
                val selectedIdx = node.selectedIndex.coerceIn(0, node.options.lastIndex)
                val style = node.tabViewStyle ?: "automatic"
                if (style == "page") {
                    // A swipe goes to the next page. Only the page that shows is there to be drawn.
                    val select by rememberUpdatedState { by: Int ->
                        val page = selectedIdx + by
                        if (page in node.options.indices) bridge.onSelectionChanged(handle, page)
                    }
                    val direction = LocalLayoutDirection.current
                    Column(
                        modifier = baseModifier.fillMaxSize().pointerInput(handle, direction) {
                            var moved = 0f
                            detectHorizontalDragGestures(
                                onDragStart = { moved = 0f },
                                onDragEnd = {
                                    if (kotlin.math.abs(moved) > 48.dp.toPx()) {
                                        select(if ((moved < 0) == (direction == LayoutDirection.Ltr)) 1 else -1)
                                    }
                                },
                            ) { change, amount ->
                                change.consume()
                                moved += amount
                            }
                        },
                        horizontalAlignment = Alignment.CenterHorizontally,
                    ) {
                        Box(modifier = Modifier.weight(1f).fillMaxWidth(), contentAlignment = Alignment.Center) {
                            node.children.forEachKeyed { child -> TepRenderNode(child, store, bridge) }
                        }
                        val behindDots = if (node.bars.pageDots == "background") {
                            Modifier.padding(4.dp).background(colorScheme.surfaceContainerHighest, CircleShape)
                        } else {
                            Modifier
                        }
                        if (node.bars.pageDots != "never") Row(behindDots) {
                            node.options.forEachIndexed { idx, tabTitle ->
                                Box(
                                    modifier = Modifier
                                        .selectable(selected = idx == selectedIdx, role = Role.Tab) { bridge.onSelectionChanged(handle, idx) }
                                        .semantics { contentDescription = tabTitle.ifEmpty { "Page ${idx + 1}" } }
                                        .padding(8.dp)
                                        .size(8.dp)
                                        .background(
                                            if (idx == selectedIdx) colorScheme.primary else colorScheme.outlineVariant, CircleShape,
                                        ),
                                )
                            }
                        }
                    }
                } else {
                    TepSizedBox(modifier = baseModifier.fillMaxSize()) {
                        val parts = node.bars.tabParts.zip(node.children.drop(1)).toMap()
                        val pages = if (parts.isEmpty()) node.children else node.children.take(1)
                        when (resolveTabChromeMode(maxWidth.value, style, node.bars.prefersTabSidebar)) {
                            TepTabChromeMode.PermanentDrawer -> {
                                Surface(
                                    color = colorScheme.surfaceContainerLow,
                                    modifier = Modifier.fillMaxSize(),
                                ) {
                                    PermanentNavigationDrawer(
                                        drawerContent = {
                                            PermanentDrawerSheet(
                                                modifier = Modifier.width(240.dp),
                                                drawerContainerColor = colorScheme.surfaceContainerLow,
                                            ) {
                                                Spacer(Modifier.height(12.dp))
                                                listOf("toolbar", "header").mapNotNull(parts::get).forEachKeyed { part ->
                                                    Box(Modifier.padding(horizontal = 16.dp, vertical = 4.dp)) { TepRenderNode(part, store, bridge) }
                                                }
                                                node.options.forEachIndexed { idx, tabTitle ->
                                                    node.bars.tabSections.getOrNull(idx)?.takeIf { it.isNotEmpty() }?.let { title ->
                                                        TepTabSectionTitle(title, parts["actions:$idx"], store, bridge)
                                                    }
                                                    val iconName = node.tabIcons.getOrNull(idx).orEmpty().ifEmpty { "info" }
                                                    val tabBadge = node.tabBadges.getOrNull(idx)?.takeIf { it.isNotEmpty() }
                                                    NavigationDrawerItem(
                                                        selected = idx == selectedIdx,
                                                        onClick = { bridge.onSelectionChanged(handle, idx) },
                                                        icon = {
                                                            Icon(resolveMaterialIcon(iconName), contentDescription = tabTitle)
                                                        },
                                                        label = { Text(tabTitle) },
                                                        badge = tabBadge?.let { b -> { Badge { Text(b) } } },
                                                        modifier = Modifier
                                                            .padding(horizontal = 12.dp, vertical = 2.dp)
                                                            .pointerHoverIcon(PointerIcon.Hand),
                                                    )
                                                }
                                                parts["footer"]?.let { part ->
                                                    Box(Modifier.padding(horizontal = 16.dp, vertical = 8.dp)) { TepRenderNode(part, store, bridge) }
                                                }
                                                parts["bottomBar"]?.let { part ->
                                                    Spacer(Modifier.weight(1f))
                                                    Box(Modifier.padding(horizontal = 16.dp, vertical = 12.dp)) { TepRenderNode(part, store, bridge) }
                                                }
                                            }
                                        },
                                    ) {
                                        Surface(
                                            shape = RoundedCornerShape(20.dp),
                                            color = colorScheme.surfaceContainerLowest,
                                            modifier = Modifier
                                                .fillMaxSize()
                                                .windowInsetsPadding(WindowInsets.safeDrawing.only(WindowInsetsSides.Top + WindowInsetsSides.Bottom))
                                                .padding(top = 8.dp, end = 8.dp, bottom = 8.dp),
                                        ) {
                                            Box(modifier = Modifier.fillMaxSize()) {
                                                pages.forEachKeyed { child -> TepRenderNode(child, store, bridge) }
                                            }
                                        }
                                    }
                                }
                            }
                            TepTabChromeMode.NavigationRail -> {
                                Row(modifier = Modifier.fillMaxSize()) {
                                    NavigationRail {
                                        node.options.forEachIndexed { idx, tabTitle ->
                                            val iconName = node.tabIcons.getOrNull(idx).orEmpty().ifEmpty { "info" }
                                            val tabBadge = node.tabBadges.getOrNull(idx)?.takeIf { it.isNotEmpty() }
                                            NavigationRailItem(
                                                selected = idx == selectedIdx,
                                                onClick = { bridge.onSelectionChanged(handle, idx) },
                                                icon = {
                                                    if (tabBadge != null) {
                                                        BadgedBox(badge = { Badge { Text(tabBadge) } }) {
                                                            Icon(resolveMaterialIcon(iconName), contentDescription = tabTitle)
                                                        }
                                                    } else {
                                                        Icon(resolveMaterialIcon(iconName), contentDescription = tabTitle)
                                                    }
                                                },
                                                label = { Text(tabTitle) },
                                            )
                                        }
                                    }
                                    Box(modifier = Modifier.weight(1f).fillMaxHeight()) {
                                        pages.forEachKeyed { child -> TepRenderNode(child, store, bridge) }
                                    }
                                }
                            }
                            TepTabChromeMode.BottomBar -> {
                                val hiding = tepBarHiding(node.bars.tabBarMinimizes, selectedIdx)
                                Scaffold(
                                    modifier = Modifier.fillMaxSize().then(hiding.modifier),
                                    bottomBar = {
                                        TepHidingBar(hiding, NavigationBarDefaults.windowInsets.only(WindowInsetsSides.Bottom)) { NavigationBar {
                                            node.options.forEachIndexed { idx, tabTitle ->
                                                val iconName = node.tabIcons.getOrNull(idx).orEmpty().ifEmpty { "info" }
                                                val tabBadge = node.tabBadges.getOrNull(idx)?.takeIf { it.isNotEmpty() }
                                                NavigationBarItem(
                                                    selected = idx == selectedIdx,
                                                    onClick = { bridge.onSelectionChanged(handle, idx) },
                                                    icon = {
                                                        if (tabBadge != null) {
                                                            BadgedBox(badge = { Badge { Text(tabBadge) } }) {
                                                                Icon(resolveMaterialIcon(iconName), contentDescription = tabTitle)
                                                            }
                                                        } else {
                                                            Icon(resolveMaterialIcon(iconName), contentDescription = tabTitle)
                                                        }
                                                    },
                                                    label = { Text(tabTitle) },
                                                )
                                            }
                                        } }
                                    },
                                ) { innerPadding ->
                                    Box(modifier = Modifier.padding(innerPadding).fillMaxSize()) {
                                        pages.forEachKeyed { child -> TepRenderNode(child, store, bridge) }
                                    }
                                }
                            }
                        }
                    }
                }
            } else {
                Column(modifier = baseModifier) {
                    node.children.forEachKeyed { child -> TepRenderNode(child, store, bridge) }
                }
            }
        }

        "sheet" -> {
            val baseChild = node.children.getOrNull(0)
            val sheetChild = node.children.getOrNull(1)
            val isWideWindow = LocalTepWindowWidthDp.current >= 600.dp
            Box(modifier = baseModifier, propagateMinConstraints = true) {
                if (baseChild != null) {
                    TepRenderNode(baseChild, store, bridge)
                }
                if (node.isPresented && sheetChild != null) {
                    val detents = tepFind(sheetChild, store) { it.detentFractions.isNotEmpty() || it.detentHeights.isNotEmpty() }
                    val isLocked = tepFind(sheetChild, store) { it.interactiveDismissDisabled } != null
                    val sheetColor = tepFind(sheetChild, store) { it.sheetBackground != null }?.sheetBackground?.resolve(colorScheme)
                    val sheetRadius = tepFind(sheetChild, store) { it.sheetCornerRadius != null }?.sheetCornerRadius
                    val screenHeight = LocalConfiguration.current.screenHeightDp
                    // A full sheet, with the 48 dp its drag handle takes, stays below the status bar.
                    val bars = WindowInsets.systemBars.asPaddingValues()
                    val tallest = screenHeight - bars.calculateTopPadding().value - bars.calculateBottomPadding().value - 56.0
                    val heights = detents?.let { d -> d.detentHeights + d.detentFractions.map { it * screenHeight } }.orEmpty()
                        .map { it.coerceIn(1.0, maxOf(1.0, tallest)) }
                    val openThrough = tepFind(sheetChild, store) { it.sheetOpenThrough != null }?.sheetOpenThrough
                    val openSheets = LocalTepOpenSheets.current
                    if (openThrough != null && openSheets != null && heights.isNotEmpty()) {
                        val limit = if (openThrough <= 1f) openThrough * screenHeight else openThrough
                        DisposableEffect(handle, sheetChild, heights, limit, isLocked, sheetColor, sheetRadius) {
                            openSheets[handle] = {
                                TepOpenSheet(
                                    heights = heights.sorted().map { it.toFloat() },
                                    openThrough = limit,
                                    isLocked = isLocked,
                                    shape = sheetRadius?.let { RoundedCornerShape(topStart = it.dp, topEnd = it.dp) } ?: BottomSheetDefaults.ExpandedShape,
                                    color = sheetColor ?: BottomSheetDefaults.ContainerColor,
                                    onDismiss = { bridge.onClick(handle) },
                                ) {
                                    CompositionLocalProvider(LocalTepInModal provides true) { TepRenderNode(sheetChild, store, bridge) }
                                }
                            }
                            onDispose { openSheets.remove(handle) }
                        }
                    } else if (isWideWindow) {
                        Dialog(
                            onDismissRequest = { bridge.onClick(handle) },
                            properties = DialogProperties(
                                dismissOnBackPress = !isLocked,
                                dismissOnClickOutside = !isLocked,
                                usePlatformDefaultWidth = false,
                            ),
                        ) {
                            val escMod = if (isLocked) Modifier else Modifier.tepImmediateEsc(handle, bridge)
                            Surface(
                                shape = RoundedCornerShape((sheetRadius ?: 24f).dp),
                                color = sheetColor ?: colorScheme.surface,
                                tonalElevation = 6.dp,
                                modifier = escMod
                                    .padding(24.dp)
                                    .widthIn(min = 360.dp, max = 560.dp)
                                    .heightIn(max = 680.dp)
                                    .then(detents?.detentHeights?.maxOrNull()?.let { Modifier.height(it.dp) } ?: Modifier),
                            ) {
                                Box(modifier = Modifier.testTag("tepui.sheet").padding(16.dp)) {
                                    CompositionLocalProvider(LocalTepInModal provides true, LocalTepOpenSheets provides null) {
                                        TepRenderNode(sheetChild, store, bridge)
                                    }
                                }
                            }
                        }
                    } else {
                        val locked by rememberUpdatedState(isLocked)
                        val mayChange = remember { { value: SheetValue -> value != SheetValue.Hidden || !locked } }
                        ModalBottomSheet(
                            onDismissRequest = { if (!isLocked) bridge.onClick(handle) },
                            // Below the status bar, so that a bar in the sheet doesn't make room for it.
                            modifier = Modifier.statusBarsPadding(),
                            sheetState = rememberModalBottomSheetState(
                                skipPartiallyExpanded = heights.size < 2,
                                confirmValueChange = mayChange,
                            ),
                            shape = sheetRadius?.let { RoundedCornerShape(topStart = it.dp, topEnd = it.dp) } ?: BottomSheetDefaults.ExpandedShape,
                            containerColor = sheetColor ?: BottomSheetDefaults.ContainerColor,
                            properties = ModalBottomSheetProperties(shouldDismissOnBackPress = !isLocked),
                        ) {
                            val escMod = if (isLocked) Modifier else Modifier.tepImmediateEsc(handle, bridge)
                            val heightMod = heights.maxOrNull()?.let { Modifier.fillMaxWidth().height(it.dp) } ?: Modifier
                            // The lower part of a half open sheet is off the screen.
                            val alignment = when (heights.size) {
                                0 -> Alignment.TopStart
                                1 -> Alignment.Center
                                else -> Alignment.TopCenter
                            }
                            Box(modifier = escMod.testTag("tepui.sheet").then(heightMod), contentAlignment = alignment) {
                                CompositionLocalProvider(LocalTepInModal provides true, LocalTepOpenSheets provides null) {
                                    TepRenderNode(sheetChild, store, bridge)
                                }
                            }
                        }
                    }
                }
            }
        }

        "popover" -> {
            val baseChild = node.children.getOrNull(0)
            val popoverChild = node.children.getOrNull(1)
            val isWideWindow = LocalTepWindowWidthDp.current >= 600.dp
            val suggests = node.isPresented && node.textFieldStyle == "suggestions"
            val marked = remember(handle, suggests) { mutableStateOf<Long?>(null) }
            Box(
                modifier = if (suggests) baseModifier.tepSuggestionKeys(handle, store, bridge, marked) else baseModifier,
                propagateMinConstraints = true,
            ) {
                if (baseChild != null) {
                    TepRenderNode(baseChild, store, bridge)
                }
                if (node.isPresented && popoverChild != null) {
                    if (suggests) {
                        TepSuggestions {
                            CompositionLocalProvider(LocalTepMarkedSuggestion provides marked.value) { TepRenderNode(popoverChild, store, bridge) }
                        }
                    } else if (isWideWindow) {
                        DropdownMenu(
                            expanded = true,
                            onDismissRequest = { bridge.onClick(handle) },
                        ) {
                            val escMod = Modifier.tepImmediateEsc(handle, bridge)
                            Box(
                                modifier = escMod
                                    .widthIn(min = 240.dp, max = 420.dp)
                                    .padding(12.dp),
                            ) {
                                TepRenderNode(popoverChild, store, bridge)
                            }
                        }
                    } else {
                        ModalBottomSheet(
                            onDismissRequest = { bridge.onClick(handle) },
                            sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
                        ) {
                            val escMod = Modifier.tepImmediateEsc(handle, bridge)
                            Box(modifier = escMod) {
                                TepRenderNode(popoverChild, store, bridge)
                            }
                        }
                    }
                }
            }
        }

        "alert" -> {
            val baseChild = node.children.getOrNull(0)
            val actionChildren = filterAlertActionChildren(node, store)
            val cancelActions = actionChildren.filter { store.nodes[it]?.buttonRole == "cancel" }
            val primaryActions = actionChildren.filter { store.nodes[it]?.let { child -> child.kind == "button" && child.buttonRole != "cancel" } == true }
            // Fields and toggles go below the message, not between the buttons.
            val controls = actionChildren.filter { store.nodes[it]?.kind != "button" }
            Box(modifier = baseModifier, propagateMinConstraints = true) {
                if (baseChild != null) {
                    TepRenderNode(baseChild, store, bridge)
                }
                if (node.isPresented) {
                    AlertDialog(
                        onDismissRequest = { bridge.onClick(handle) },
                        modifier = Modifier.tepImmediateEsc(handle, bridge),
                        title = { Text(node.alertTitle.orEmpty()) },
                        icon = node.materialIcon?.let { symbol -> { Icon(resolveMaterialIcon(symbol), contentDescription = null) } },
                        text = if (node.alertMessage != null || controls.isNotEmpty()) {
                            {
                                Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                                    node.alertMessage?.let { Text(it) }
                                    controls.forEachKeyed { child -> TepRenderNode(child, store, bridge) }
                                }
                            }
                        } else {
                            null
                        },
                        confirmButton = {
                            if (primaryActions.isNotEmpty()) {
                                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                    primaryActions.forEachKeyed { child -> TepDialogActionButton(child, store, bridge) }
                                }
                            } else if (cancelActions.isEmpty()) {
                                TextButton(onClick = { bridge.onClick(handle) }) { Text("OK") }
                            }
                        },
                        dismissButton = if (cancelActions.isNotEmpty()) {
                            {
                                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                    cancelActions.forEachKeyed { child -> TepDialogActionButton(child, store, bridge) }
                                }
                            }
                        } else {
                            null
                        },
                    )
                }
            }
        }

        "confirmationDialog" -> {
            val baseChild = node.children.getOrNull(0)
            val actionChildren = filterAlertActionChildren(node, store)
            val cancelActions = actionChildren.filter { store.nodes[it]?.buttonRole == "cancel" }
            val choiceActions = actionChildren.filter { store.nodes[it]?.buttonRole != "cancel" }
            val isWideWindow = LocalTepWindowWidthDp.current >= 600.dp
            Box(modifier = baseModifier, propagateMinConstraints = true) {
                if (baseChild != null) {
                    TepRenderNode(baseChild, store, bridge)
                }
                if (node.isPresented) {
                    @Composable
                    fun ConfirmationDialogBody(modifier: Modifier) {
                        Column(
                            modifier = modifier
                                .fillMaxWidth()
                                .padding(horizontal = 16.dp, vertical = 12.dp),
                            verticalArrangement = Arrangement.spacedBy(8.dp),
                        ) {
                            node.alertTitle?.takeIf { it.isNotEmpty() }?.let { title ->
                                Text(
                                    text = title,
                                    style = MaterialTheme.typography.titleMedium,
                                    modifier = Modifier.padding(bottom = 4.dp),
                                )
                            }
                            node.alertMessage?.takeIf { it.isNotEmpty() }?.let { msg ->
                                Text(
                                    text = msg,
                                    style = MaterialTheme.typography.bodyMedium,
                                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                                    modifier = Modifier.padding(bottom = 4.dp),
                                )
                            }
                            choiceActions.forEach { child ->
                                TepConfirmationChoiceRow(child, store, bridge)
                            }
                            if (cancelActions.isNotEmpty()) {
                                HorizontalDivider(modifier = Modifier.padding(vertical = 4.dp))
                                cancelActions.forEach { child ->
                                    TepConfirmationChoiceRow(child, store, bridge)
                                }
                            }
                            Spacer(modifier = Modifier.height(8.dp))
                        }
                    }

                    if (isWideWindow) {
                        Dialog(
                            onDismissRequest = { bridge.onClick(handle) },
                            properties = DialogProperties(usePlatformDefaultWidth = false),
                        ) {
                            val escMod = Modifier.tepImmediateEsc(handle, bridge)
                            Surface(
                                shape = RoundedCornerShape(24.dp),
                                tonalElevation = 6.dp,
                                modifier = escMod
                                    .padding(24.dp)
                                    .widthIn(min = 320.dp, max = 420.dp),
                            ) {
                                ConfirmationDialogBody(Modifier)
                            }
                        }
                    } else {
                        ModalBottomSheet(
                            onDismissRequest = { bridge.onClick(handle) },
                            sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
                        ) {
                            val escMod = Modifier.tepImmediateEsc(handle, bridge)
                            ConfirmationDialogBody(escMod)
                        }
                    }
                }
            }
        }

        "contextMenu" -> TepContextMenu(node, store, bridge, baseModifier) {
            node.children.firstOrNull()?.let { TepRenderNode(it, store, bridge) }
        }

        "group" -> TepGroupNode(
            handle = handle,
            node = node,
            store = store,
            bridge = bridge,
            modifier = baseModifier,
        )

        else -> Column(modifier = baseModifier) {
            node.children.forEachKeyed { child -> TepRenderNode(child, store, bridge) }
        }
        } } } } } }
    }
    }

    val tooltipText = node.helpText?.takeIf { it.isNotEmpty() }
    if (tooltipText != null) {
        TooltipBox(
            positionProvider = TooltipDefaults.rememberPlainTooltipPositionProvider(),
            tooltip = { PlainTooltip { Text(tooltipText) } },
            state = rememberTooltipState(),
            // Or it would take the focus from the field that someone types in, when it opens under a resting mouse.
            focusable = false,
        ) {
            renderNodeContent()
        }
    } else {
        renderNodeContent()
    }
}

/** This size in points, or a smaller one in the same proportions where that doesn't fit. */
private fun Modifier.sizeUpTo(width: Float, height: Float): Modifier = layout { measurable, constraints ->
    val across = width.dp.toPx().coerceAtLeast(1f)
    val down = height.dp.toPx().coerceAtLeast(1f)
    val fits = minOf(1f, constraints.maxWidth / across, constraints.maxHeight / down)
    val size = constraints.constrain(IntSize((across * fits).roundToInt(), (down * fits).roundToInt()))
    val placeable = measurable.measure(Constraints.fixed(size.width, size.height))
    layout(size.width, size.height) { placeable.place(0, 0) }
}

/** A resizable image is stretched, unless it is to fit or to fill. */
private fun resizableScale(node: TepWidgetNode): ContentScale = when (node.imageContentMode ?: node.aspectRatioContentMode) {
    "fill" -> ContentScale.Crop
    "fit" -> ContentScale.Fit
    else -> if (node.imageResizable) ContentScale.FillBounds else ContentScale.Fit
}

@Composable
private fun TepImageNode(
    node: TepWidgetNode,
    hasFixedFrame: Boolean,
    colorScheme: ColorScheme,
    modifier: Modifier,
) {
    val context = LocalContext.current
    val bitmap = rememberTepBitmap(node.imageDataBase64, node.imageName)
    if (bitmap != null) {
        val filterQuality = when (node.imageInterpolation) {
            "none" -> FilterQuality.None
            "medium" -> FilterQuality.Medium
            "high" -> FilterQuality.High
            else -> FilterQuality.Low
        }
        val points = bitmap.asAndroidBitmap().pointsPerPixel
        // Only the shape of a template counts.
        val colorFilter = if (node.isTemplateImage) ColorFilter.tint(
            node.foregroundColor?.resolve(colorScheme) ?: node.tintColor?.resolve(colorScheme) ?: LocalContentColor.current,
        ) else null
        val hasSize = node.imagePointWidthDp != null && node.imagePointHeightDp != null && node.imagePointWidthDp > 0f && node.imagePointHeightDp > 0f
        val ownSize = Modifier.sizeUpTo(
            if (hasSize) node.imagePointWidthDp!! else bitmap.width * points, if (hasSize) node.imagePointHeightDp!! else bitmap.height * points,
        )
        if (hasFixedFrame && !node.imageResizable) {
            Box(
                modifier = modifier,
                contentAlignment = resolveFrameAlignment(node.frameHorizontalAlignment, node.frameVerticalAlignment),
            ) {
                Image(
                    bitmap = bitmap,
                    contentDescription = node.accessibilityLabel ?: node.imageName ?: node.title,
                    colorFilter = colorFilter,
                    contentScale = if (node.imageContentMode == "fill") ContentScale.Crop else ContentScale.Fit,
                    filterQuality = filterQuality,
                    modifier = ownSize,
                )
            }
        } else if (node.imageResizable && node.imageResizing != null) {
            val pixel = LocalDensity.current.density * (if (hasSize) node.imagePointWidthDp!! / bitmap.width else points)
            val density = LocalDensity.current.density
            val painter = remember(bitmap, node.imageResizing, pixel, filterQuality) {
                TepResizedImagePainter(bitmap.asAndroidBitmap(), node.imageResizing, pixel, filterQuality != FilterQuality.None)
                    .also { it.pixelsPerPoint = (density / pixel).toDouble() }
            }
            Image(
                painter = painter,
                contentDescription = node.accessibilityLabel ?: node.imageName ?: node.title,
                colorFilter = colorFilter,
                contentScale = resizableScale(node),
                modifier = modifier,
            )
        } else {
            Image(
                bitmap = bitmap,
                contentDescription = node.accessibilityLabel ?: node.imageName ?: node.title,
                colorFilter = colorFilter,
                contentScale = resizableScale(node),
                filterQuality = filterQuality,
                modifier = if (node.imageResizable) modifier else modifier.then(ownSize),
            )
        }
    } else if (node.imageDataBase64 != null) {
        // Still decoding, or not an image: the room it takes, not a symbol.
        val width = node.imagePointWidthDp ?: 0f
        val height = node.imagePointHeightDp ?: 0f
        Box(if (node.imageResizable || hasFixedFrame || width <= 0f || height <= 0f) modifier else modifier.size(width.dp, height.dp))
    } else {
        val textIconSizeDp = when {
            node.fontSizeSp != null && node.fontSizeSp > 0f -> node.fontSizeSp
            else -> when (node.fontTextStyle) {
                "largeTitle" -> 32f
                "title" -> 26f
                "title2" -> 22f
                "title3" -> 20f
                "headline" -> 18f
                "subheadline", "callout" -> 16f
                "footnote", "caption" -> 14f
                "caption2" -> 12f
                else -> null
            }
        }
        val iconSizeDp = if (node.imageScale == 1f) textIconSizeDp else (textIconSizeDp ?: 24f) * node.imageScale
        val iconTint = node.foregroundColor?.resolve(colorScheme)
            ?: node.tintColor?.resolve(colorScheme)
            ?: LocalContentColor.current
        val iconVector = resolveMaterialIcon(node.materialIcon ?: "help_outline")
        val paint = tepForegroundBrush(node, colorScheme)
        val iconDesc = node.accessibilityLabel ?: node.title
        if (hasFixedFrame) {
            Box(
                modifier = modifier,
                contentAlignment = resolveFrameAlignment(node.frameHorizontalAlignment, node.frameVerticalAlignment),
            ) {
                Icon(
                    imageVector = iconVector,
                    contentDescription = iconDesc,
                    modifier = (if (iconSizeDp != null) Modifier.size(iconSizeDp.dp) else Modifier).paintedOver(paint),
                    tint = iconTint,
                )
            }
        } else {
            val sizedMod = if (iconSizeDp != null && node.widthDp == null && node.heightDp == null) {
                modifier.size(iconSizeDp.dp)
            } else {
                modifier
            }
            Icon(
                imageVector = iconVector,
                contentDescription = iconDesc,
                modifier = sizedMod.paintedOver(paint),
                tint = iconTint,
            )
        }
    }
}

@Composable
private fun TepButtonOrNavLinkNode(
    handle: Long,
    node: TepWidgetNode,
    store: TepStore,
    bridge: TepEventBridge,
    colorScheme: ColorScheme,
    modifier: Modifier,
) {
    TepButtonContent(
        handle, node, store, bridge, colorScheme,
        (if (node.tracksPresses && node.buttonStyle != "plain" && !node.isDisabled) modifier.tepTracksPresses(handle, bridge) else modifier)
            .tepMarkedSuggestion(handle),
    )
}

@Composable
private fun TepButtonContent(
    handle: Long, node: TepWidgetNode, store: TepStore, bridge: TepEventBridge, colorScheme: ColorScheme, modifier: Modifier,
) {
    val isDestructive = node.buttonRole == "destructive"
    val inToolbar = LocalTepInToolbar.current
    val inList = LocalTepInList.current
    val tint = node.tintColor?.resolve(colorScheme)

    // Selectable List/NavigationLink row (inside a List, including inside Section/DisclosureGroup)
    if (node.kind == "navigationLink" || (inList && !LocalTepInHorizontalRow.current && node.buttonStyle == null && node.buttonRole == null)) {
        val rowBg = if (node.isSelected) {
            colorScheme.secondaryContainer
        } else {
            Color.Transparent
        }
        val rowContentColor = if (node.isSelected) {
            colorScheme.onSecondaryContainer
        } else {
            colorScheme.onSurface
        }
        val badge = node.badgeText?.takeIf { it.isNotEmpty() }
        CompositionLocalProvider(LocalContentColor provides rowContentColor) {
            Row(
                modifier = modifier
                    .fillMaxWidth()
                    .heightIn(min = 44.dp)
                    .clip(RoundedCornerShape(8.dp))
                    .background(rowBg)
                    .pointerHoverIcon(PointerIcon.Hand)
                    .clickable(enabled = !node.isDisabled) { bridge.onClick(handle) }
                    .padding(horizontal = if (node.kind == "button") 0.dp else 10.dp, vertical = 6.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                if (node.children.isNotEmpty()) {
                    node.children.forEachKeyed { child -> TepRenderNode(child, store, bridge) }
                } else {
                    node.materialIcon?.takeIf { it.isNotEmpty() }?.let { iconName ->
                        Icon(resolveMaterialIcon(iconName), contentDescription = node.title)
                    }
                    Text(node.title.orEmpty(), modifier = Modifier.weight(1f))
                }
                if (badge != null) {
                    TepRowBadge(badge, node.badgeProminence)
                }
            }
        }
        return
    }

    // SwiftUI `.buttonStyle(.plain)` means unstyled clickable container with zero M3 button chrome or forced primary tint.
    if (node.buttonStyle == "plain") {
        val presses = remember(handle) { MutableInteractionSource() }
        if (node.tracksPresses) {
            LaunchedEffect(handle) {
                presses.interactions.collect { interaction ->
                    when (interaction) {
                        is PressInteraction.Press -> bridge.onBoolChanged(handle, true)
                        is PressInteraction.Release, is PressInteraction.Cancel -> bridge.onBoolChanged(handle, false)
                    }
                }
            }
        }
        // The app's style shows that it is pressed.
        val indication = if (node.tracksPresses) null else LocalIndication.current
        val plainMod = modifier
            .pointerHoverIcon(PointerIcon.Hand)
            .clickable(presses, indication, enabled = !node.isDisabled) { bridge.onClick(handle) }
        val plainTint = if (isDestructive) colorScheme.error else (node.foregroundColor?.resolve(colorScheme) ?: LocalContentColor.current)
        CompositionLocalProvider(LocalContentColor provides plainTint) {
            if (node.children.isNotEmpty()) {
                Box(modifier = plainMod) {
                    if (node.children.size == 1) {
                        TepRenderNode(node.children[0], store, bridge)
                    } else {
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(6.dp),
                        ) {
                            node.children.forEachKeyed { child -> TepRenderNode(child, store, bridge) }
                        }
                    }
                }
            } else {
                Row(
                    modifier = plainMod,
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(6.dp),
                ) {
                    node.materialIcon?.let { iconName ->
                        Icon(resolveMaterialIcon(iconName), contentDescription = node.title)
                    }
                    if (!node.title.isNullOrEmpty()) {
                        Text(text = node.title, maxLines = 1, overflow = TextOverflow.Ellipsis)
                    }
                }
            }
        }
        return
    }

    val borderShape = node.buttonBorderShape?.let { name ->
        when {
            name == "capsule" -> CircleShape
            name == "circle" -> CircleShape
            else -> RoundedCornerShape((name.substringAfter("(", "").trimEnd(')').toFloatOrNull() ?: 8f).dp)
        }
    } ?: ButtonDefaults.shape
    val filledColors = when {
        isDestructive -> ButtonDefaults.buttonColors(
            containerColor = colorScheme.error,
            contentColor = colorScheme.onError,
        )
        tint != null -> ButtonDefaults.buttonColors(
            containerColor = tint,
            contentColor = contrastingContentColor(tint),
        )
        else -> ButtonDefaults.buttonColors()
    }
    val outlinedColors = when {
        isDestructive -> ButtonDefaults.outlinedButtonColors(contentColor = colorScheme.error)
        tint != null -> ButtonDefaults.outlinedButtonColors(contentColor = tint)
        else -> ButtonDefaults.outlinedButtonColors()
    }
    val explicitTextColor = node.foregroundColor?.resolve(colorScheme)
    val textColors = when {
        isDestructive -> ButtonDefaults.textButtonColors(contentColor = colorScheme.error)
        explicitTextColor != null -> ButtonDefaults.textButtonColors(contentColor = explicitTextColor)
        tint != null -> ButtonDefaults.textButtonColors(contentColor = tint)
        else -> ButtonDefaults.textButtonColors()
    }
    val content: @Composable RowScope.() -> Unit = {
        if (node.children.isNotEmpty()) {
            node.children.forEachKeyed { child -> TepRenderNode(child, store, bridge) }
        } else {
            node.materialIcon?.let { iconName ->
                Icon(resolveMaterialIcon(iconName), contentDescription = node.title)
                if (!node.title.isNullOrEmpty()) {
                    Spacer(Modifier.width(6.dp))
                }
            }
            if (!node.title.isNullOrEmpty()) {
                Text(
                    text = node.title,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                )
            }
        }
    }
    val isIconOnlyToolbarAction = inToolbar &&
        node.children.isEmpty() &&
        !node.materialIcon.isNullOrEmpty() &&
        node.title.isNullOrEmpty() &&
        node.buttonStyle == null
    val isCompactButton = (node.fontSizeSp != null && node.fontSizeSp <= 13f) ||
        node.fontTextStyle in setOf("caption", "caption2", "footnote")
    val compactButtonPadding = when {
        node.controlSize == "mini" -> PaddingValues(horizontal = 10.dp, vertical = 2.dp)
        isCompactButton || node.controlSize == "small" -> PaddingValues(horizontal = 12.dp, vertical = 6.dp)
        node.controlSize == "large" -> PaddingValues(horizontal = 28.dp, vertical = 12.dp)
        node.controlSize == "extraLarge" -> PaddingValues(horizontal = 32.dp, vertical = 16.dp)
        else -> ButtonDefaults.ContentPadding
    }
    // Material's own minimum is 40 dp. A title keeps its room when the user enlarges text.
    val titleHeight = 20f * LocalDensity.current.fontScale
    val sizedModifier = when {
        node.controlSize == "mini" && node.children.isEmpty() -> modifier.heightIn(max = (titleHeight + 8f).dp)
        node.controlSize == "small" && node.children.isEmpty() -> modifier.heightIn(max = (titleHeight + 12f).dp)
        node.controlSize == "large" -> modifier.heightIn(min = 48.dp)
        node.controlSize == "extraLarge" -> modifier.heightIn(min = 56.dp)
        else -> modifier
    }
    when {
        isIconOnlyToolbarAction -> IconButton(
            onClick = { bridge.onClick(handle) },
            enabled = !node.isDisabled,
            modifier = modifier,
        ) {
            Icon(
                resolveMaterialIcon(node.materialIcon!!),
                contentDescription = node.accessibilityLabel ?: node.materialIcon,
                tint = if (isDestructive) colorScheme.error else LocalContentColor.current,
            )
        }
        node.buttonStyle == "borderedProminent" || node.buttonStyle == "glassProminent" -> Button(
            shape = borderShape,
            onClick = { bridge.onClick(handle) },
            enabled = !node.isDisabled,
            colors = filledColors,
            contentPadding = compactButtonPadding,
            modifier = sizedModifier,
            content = content,
        )
        node.buttonStyle == "bordered" || node.buttonStyle == "glass" -> OutlinedButton(
            shape = borderShape,
            onClick = { bridge.onClick(handle) },
            enabled = !node.isDisabled,
            colors = outlinedColors,
            border = if (isDestructive) BorderStroke(1.dp, colorScheme.error) else ButtonDefaults.outlinedButtonBorder(enabled = !node.isDisabled),
            contentPadding = compactButtonPadding,
            modifier = sizedModifier,
            content = content,
        )
        node.buttonRole == "close" -> FilledTonalButton(
            shape = borderShape,
            onClick = { bridge.onClick(handle) },
            enabled = !node.isDisabled,
            contentPadding = compactButtonPadding,
            modifier = sizedModifier,
            content = content,
        )
        node.buttonRole == "cancel" -> OutlinedButton(
            shape = borderShape,
            onClick = { bridge.onClick(handle) },
            enabled = !node.isDisabled,
            colors = outlinedColors,
            contentPadding = compactButtonPadding,
            modifier = sizedModifier,
            content = content,
        )
        else -> TextButton(
            shape = borderShape,
            onClick = { bridge.onClick(handle) },
            enabled = !node.isDisabled,
            colors = textColors,
            contentPadding = if (node.controlSize == null) ButtonDefaults.TextButtonContentPadding else compactButtonPadding,
            modifier = sizedModifier,
            content = content,
        )
    }
}

private fun tepStackAlignment(node: TepWidgetNode): Alignment {
    return when (node.alignment) {
        "top_leading" -> Alignment.TopStart
        "top_center" -> Alignment.TopCenter
        "top_trailing" -> Alignment.TopEnd
        "center_leading" -> Alignment.CenterStart
        "center_trailing" -> Alignment.CenterEnd
        "bottom_leading" -> Alignment.BottomStart
        "bottom_center" -> Alignment.BottomCenter
        "bottom_trailing" -> Alignment.BottomEnd
        else -> Alignment.Center
    }
}

/** A frame with a greatest size has that size where there is room for it. In a ScrollView it is as long as its content. */
private fun Modifier.tepTakesUpTo(width: Boolean, height: Boolean): Modifier = layout { measurable, constraints ->
    val placeable = measurable.measure(
        constraints.copy(
            minWidth = if (width && constraints.hasBoundedWidth) constraints.maxWidth else constraints.minWidth,
            minHeight = if (height && constraints.hasBoundedHeight) constraints.maxHeight else constraints.minHeight,
        ),
    )
    layout(placeable.width, placeable.height) { placeable.place(0, 0) }
}

/** The first of several views that can all grow gets no more than its share. */
private fun Modifier.tepShare(count: Int): Modifier = layout { measurable, constraints ->
    val most = if (constraints.hasBoundedWidth) constraints.maxWidth / count else constraints.maxWidth
    val placeable = measurable.measure(constraints.copy(minWidth = minOf(constraints.minWidth, most), maxWidth = most))
    layout(placeable.width, placeable.height) { placeable.place(0, 0) }
}

/** `.frame(width:height:)`, which is as large as it says even where there is less room. */
private fun Modifier.tepFixedFrame(width: Dp?, height: Dp?, alignment: Alignment): Modifier = layout { measurable, constraints ->
    val w = width?.roundToPx()?.coerceAtLeast(constraints.minWidth)
    val h = height?.roundToPx()?.coerceAtLeast(constraints.minHeight)
    val placeable = measurable.measure(
        Constraints(
            minWidth = w ?: constraints.minWidth, maxWidth = w ?: constraints.maxWidth,
            minHeight = h ?: constraints.minHeight, maxHeight = h ?: constraints.maxHeight,
        ),
    )
    val room = IntSize(constraints.constrainWidth(placeable.width), constraints.constrainHeight(placeable.height))
    layout(room.width, room.height) {
        placeable.place(alignment.align(IntSize(placeable.width, placeable.height), room, layoutDirection))
    }
}

@Composable
private fun TepZStackNode(
    handle: Long,
    node: TepWidgetNode,
    store: TepStore,
    bridge: TepEventBridge,
    modifier: Modifier,
) {
    val zAlignment = tepStackAlignment(node)
    val zDensity = LocalDensity.current.density
    var lastZSize by remember(handle) { mutableStateOf<Pair<Double, Double>?>(null) }
    val zModifier = if (node.gestureKind == "geometry") {
        modifier.onSizeChanged { intSize ->
            val w = kotlin.math.round(intSize.width / zDensity).toDouble()
            val h = kotlin.math.round(intSize.height / zDensity).toDouble()
            val next = w to h
            if (next != lastZSize) {
                lastZSize = next
                bridge.onSizeChanged(handle, w, h)
            }
        }
    } else {
        modifier
    }
    if ((node.stackSizedBy == "first" || node.stackSizedBy == "last") && node.children.size >= 2) {
        Layout(
            content = {
                val shown = if (node.isMask) node.children.dropLast(1) else node.children
                shown.forEachKeyed { child -> TepRenderNode(child, store, bridge) }
                if (node.isMask) {
                    Box(Modifier.tepCutsWhatIsBelow(), propagateMinConstraints = true) { TepRenderNode(node.children.last(), store, bridge) }
                }
            },
            modifier = if (node.isMask) zModifier.graphicsLayer(compositingStrategy = CompositingStrategy.Offscreen) else zModifier,
        ) { measurables, constraints ->
            if (measurables.isEmpty()) {
                return@Layout layout(constraints.minWidth, constraints.minHeight) {}
            }
            val primaryIdx = if (node.stackSizedBy == "first") 0 else measurables.lastIndex
            val primary = measurables[primaryIdx].measure(constraints)
            val w = primary.width
            val h = primary.height
            val placeables = Array(measurables.size) { idx ->
                if (idx == primaryIdx) {
                    primary
                } else {
                    val childNode = node.children.getOrNull(idx)?.let { store.nodes[it] }
                    val isGreedyOverlayOrBg = childNode?.kind in setOf("shape", "color", "linearGradient", "radialGradient", "canvas")
                    val childConstraints = if (node.isMask && idx == measurables.lastIndex) {
                        Constraints.fixed(w, h)
                    } else if (isGreedyOverlayOrBg) {
                        Constraints(
                            minWidth = if (childNode?.widthDp == null) w else 0,
                            maxWidth = w,
                            minHeight = if (childNode?.heightDp == null) h else 0,
                            maxHeight = h,
                        )
                    } else {
                        val id = node.children.getOrNull(idx)
                        Constraints(
                            minWidth = if (id != null && tepFills(id, store, horizontal = true)) w else 0,
                            maxWidth = w,
                            minHeight = if (id != null && tepFills(id, store, horizontal = false)) h else 0,
                            maxHeight = h,
                        )
                    }
                    measurables[idx].measure(childConstraints)
                }
            }
            layout(w, h) {
                val containerSize = IntSize(w, h)
                placeables.forEachIndexed { idx, placeable ->
                    if (idx == primaryIdx) {
                        placeable.placeRelative(0, 0)
                    } else {
                        val offset = zAlignment.align(
                            size = IntSize(placeable.width, placeable.height),
                            space = containerSize,
                            layoutDirection = layoutDirection,
                        )
                        placeable.placeRelative(offset)
                    }
                }
            }
        }
    } else if (node.gestureKind == "geometry") {
        // Custom Layout container: honor the container's fitted height while measuring each slot
        // with unbounded height so growing children always report their true natural height.
        // Hoist each slot's placed (offsetX, offsetY) onto the slot itself so Compose pointer
        // hit-testing bounds match visual coordinates instead of leaving every slot at (0, 0).
        fun findPlacedDescendant(slotHandle: Long, depth: Int = 0): Triple<Long, Float, Float>? {
            if (depth >= 4) return null
            val current = store.nodes[slotHandle] ?: return null
            for (childId in current.children) {
                val childNode = store.nodes[childId] ?: continue
                if (childNode.offsetXDp != null || childNode.offsetYDp != null) {
                    return Triple(childId, childNode.offsetXDp ?: 0f, childNode.offsetYDp ?: 0f)
                }
                val nested = findPlacedDescendant(childId, depth + 1)
                if (nested != null) return nested
            }
            return null
        }
        val slotPlacements = node.children.map { childId ->
            val slotNode = store.nodes[childId]
            if (slotNode?.kind == "group" && slotNode.gestureKind == "geometry") {
                findPlacedDescendant(childId)
            } else {
                null
            }
        }
        val suppressedHandles = buildSet {
            addAll(LocalTepSuppressedOffsetHandles.current)
            slotPlacements.forEach { placement ->
                if (placement != null) add(placement.first)
            }
        }
        CompositionLocalProvider(LocalTepSuppressedOffsetHandles provides suppressedHandles) {
            Layout(
                content = {
                    node.children.forEachKeyed { child -> TepRenderNode(child, store, bridge) }
                },
                modifier = zModifier,
            ) { measurables, constraints ->
                val childConstraints = Constraints(
                    minWidth = 0,
                    maxWidth = constraints.maxWidth,
                    minHeight = 0,
                    maxHeight = Constraints.Infinity,
                )
                val placeables = measurables.map { it.measure(childConstraints) }
                val placedOffsetsPx = placeables.indices.map { idx ->
                    val placement = slotPlacements.getOrNull(idx)
                    if (placement != null) {
                        IntOffset(
                            x = placement.second.dp.roundToPx(),
                            y = placement.third.dp.roundToPx(),
                        )
                    } else {
                        null
                    }
                }
                val maxW = placeables.indices.maxOfOrNull { idx ->
                    val ox = placedOffsetsPx[idx]?.x ?: 0
                    ox + placeables[idx].width
                } ?: 0
                val maxH = placeables.indices.maxOfOrNull { idx ->
                    val oy = placedOffsetsPx[idx]?.y ?: 0
                    oy + placeables[idx].height
                } ?: 0
                val w = maxW.coerceIn(constraints.minWidth, constraints.maxWidth)
                val h = maxH.coerceIn(constraints.minHeight, constraints.maxHeight)
                layout(w, h) {
                    val containerSize = IntSize(w, h)
                    placeables.forEachIndexed { idx, placeable ->
                        val offset = placedOffsetsPx[idx] ?: zAlignment.align(
                            size = IntSize(placeable.width, placeable.height),
                            space = containerSize,
                            layoutDirection = layoutDirection,
                        )
                        placeable.placeRelative(offset)
                    }
                }
            }
        }
    } else {
        val greedyKinds = setOf("color", "linearGradient", "radialGradient", "shape", "canvas")
        val hasGreedyContainerSize = node.widthDp != null || node.heightDp != null || node.fillMaxWidth || node.fillMaxHeight
        val hasNonGreedyChild = node.children.any { id ->
            val child = store.nodes[id]
            child?.kind !in greedyKinds || child?.widthDp != null || child?.heightDp != null
        }
        Box(
            modifier = zModifier,
            contentAlignment = zAlignment,
            propagateMinConstraints = node.children.all { tepFillsBoth(it, store) },
        ) {
            node.children.forEachKeyed { child ->
                val childNode = store.nodes[child]
                val shouldMatchParent = (hasGreedyContainerSize || hasNonGreedyChild) &&
                    childNode?.kind in greedyKinds &&
                    childNode?.widthDp == null &&
                    childNode?.heightDp == null
                if (shouldMatchParent) {
                    Box(
                        modifier = Modifier.matchParentSize(),
                        propagateMinConstraints = true,
                    ) {
                        TepRenderNode(child, store, bridge)
                    }
                } else {
                    TepRenderNode(child, store, bridge)
                }
            }
        }
    }
}

@Composable
private fun TepTableNode(
    handle: Long,
    node: TepWidgetNode,
    store: TepStore,
    bridge: TepEventBridge,
    colorScheme: ColorScheme,
    modifier: Modifier,
) {
    val windowWidthDp = LocalTepWindowWidthDp.current
    val isCompactTable = windowWidthDp < 600.dp && node.columnTitles.size > 2
    val totalRows = node.totalRowCount ?: node.children.size
    val isVirtualized = node.totalRowCount != null && node.totalRowCount > node.children.size
    val listState = store.kept(handle, "list") { LazyListState() }
    val tableScope = rememberCoroutineScope()
    val tableFocusRequester = remember(handle) { FocusRequester() }
    var focusedRowIndex by remember(handle) { mutableIntStateOf(-1) }
    var showColumnsMenu by remember(handle) { mutableStateOf(false) }
    var headerMenuOffset by remember(handle) { mutableStateOf(DpOffset.Zero) }
    val density = LocalDensity.current
    val hasCustomizableCols = node.tableColumnIDs.isNotEmpty() && node.tableColumnTitles.size == node.tableColumnIDs.size

    fun moveTableFocus(action: String): Boolean {
        if (totalRows <= 0) return false
        val next = computeTableNextFocusIndex(focusedRowIndex, totalRows, action)
        if (next < 0) return false
        focusedRowIndex = next
        if (node.totalRowCount != null) {
            if (isVirtualized && (next < node.visibleRowStart || next >= node.visibleRowEnd)) {
                val targetStart = (next - 10).coerceAtLeast(0)
                bridge.onTextChanged(handle, "window:$targetStart")
            }
            bridge.onTextChanged(handle, "select:$next")
        } else {
            val rowHandle = node.children.getOrNull(next)
            val rowNode = rowHandle?.let { store.nodes[it] }
            if (rowHandle != null && rowNode?.kind == "tableRow") {
                bridge.onClick(rowHandle)
            } else {
                bridge.onSelectionChanged(handle, next)
            }
        }
        tableScope.launch {
            if (kotlin.math.abs(next - listState.firstVisibleItemIndex) > 15) {
                listState.scrollToItem(next)
            } else {
                listState.animateScrollToItem(next)
            }
        }
        return true
    }

    Column(
        modifier = modifier
            .fillMaxWidth()
            .then(if (node.isBordered) Modifier.border(1.dp, colorScheme.outlineVariant) else Modifier)
            .focusRequester(tableFocusRequester)
            .focusable()
            .onPreviewKeyEvent { keyEvent ->
                if (keyEvent.type != KeyEventType.KeyDown) return@onPreviewKeyEvent false
                when (keyEvent.key) {
                    Key.DirectionDown -> moveTableFocus("down")
                    Key.DirectionUp -> moveTableFocus("up")
                    Key.MoveHome -> moveTableFocus("home")
                    Key.MoveEnd -> moveTableFocus("end")
                    Key.Spacebar, Key.Enter, Key.NumPadEnter -> {
                        val targetIdx = if (focusedRowIndex in 0 until totalRows) focusedRowIndex else 0
                        if (totalRows > 0) {
                            focusedRowIndex = targetIdx
                            bridge.onSelectionChanged(handle, targetIdx)
                            true
                        } else {
                            false
                        }
                    }
                    else -> false
                }
            },
    ) {
        if (node.columnTitles.isNotEmpty() && !node.hidesColumnHeaders) {
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .pointerSecondaryClick(enabled = hasCustomizableCols) { pos ->
                        headerMenuOffset = with(density) { DpOffset(pos.x.toDp(), pos.y.toDp()) }
                        showColumnsMenu = true
                    },
            ) {
                Row(
                    modifier = Modifier.fillMaxWidth().padding(horizontal = 8.dp, vertical = 4.dp),
                    horizontalArrangement = Arrangement.spacedBy(12.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    val headerTitles = if (isCompactTable) node.columnTitles.take(1) else node.columnTitles
                    headerTitles.forEachIndexed { colIdx, col ->
                        val fixedW = if (isCompactTable) null else node.tableColumnWidths.getOrNull(colIdx)
                        val indicator = if (node.sortColumnIndex == colIdx) {
                            if (node.sortAscending) " ▲" else " ▼"
                        } else {
                            ""
                        }
                        val colMod = if (fixedW != null && fixedW > 0f) {
                            Modifier.width(fixedW.dp)
                        } else {
                            Modifier.weight(1f)
                        }
                        Text(
                            text = col + indicator,
                            fontWeight = FontWeight.SemiBold,
                            modifier = colMod
                                .heightIn(min = 40.dp)
                                .pointerHoverIcon(PointerIcon.Hand)
                                .clickable { bridge.onDoubleChanged(handle, colIdx.toDouble()) }
                                .padding(vertical = 8.dp),
                        )
                    }
                    if (hasCustomizableCols) {
                        IconButton(
                            onClick = {
                                headerMenuOffset = DpOffset.Zero
                                showColumnsMenu = true
                            },
                            modifier = Modifier
                                .size(48.dp)
                                .pointerHoverIcon(PointerIcon.Hand),
                        ) {
                            Icon(Icons.Rounded.ViewColumn, contentDescription = "Columns")
                        }
                    }
                }
                if (hasCustomizableCols) {
                    DropdownMenu(
                        expanded = showColumnsMenu,
                        onDismissRequest = { showColumnsMenu = false },
                        offset = headerMenuOffset,
                    ) {
                        node.tableColumnIDs.forEachIndexed { idx, colId ->
                            val colTitle = node.tableColumnTitles.getOrNull(idx) ?: colId
                            val isShown = node.tableColumnShown.getOrNull(idx) ?: true
                            DropdownMenuItem(
                                text = { Text(colTitle) },
                                leadingIcon = {
                                    if (isShown) {
                                        Icon(Icons.Rounded.Check, contentDescription = "Visible")
                                    }
                                },
                                onClick = {
                                    showColumnsMenu = false
                                    bridge.onTextChanged(handle, "column:$colId")
                                },
                            )
                        }
                    }
                }
            }
            HorizontalDivider()
        }
        if (isVirtualized) {
            LaunchedEffect(handle, totalRows) {
                snapshotFlow { listState.firstVisibleItemIndex }
                    .collect { firstIdx ->
                        val curNode = store.nodes[handle] ?: return@collect
                        val winStart = curNode.visibleRowStart
                        val winEnd = curNode.visibleRowEnd
                        if (firstIdx < winStart + 5 || firstIdx + 12 > winEnd) {
                            val targetStart = (firstIdx - 10).coerceAtLeast(0)
                            if (targetStart != winStart) {
                                bridge.onTextChanged(handle, "window:$targetStart")
                            }
                        }
                    }
            }
        }

        @Composable
        fun RenderTableRow(globalRowIdx: Int, rowHandle: Long?, rowNode: TepWidgetNode?) {
            if (rowHandle != null && rowNode != null) {
                val isFocusedRow = focusedRowIndex == globalRowIdx
                val bg = if (rowNode.isSelected) {
                    MaterialTheme.colorScheme.secondaryContainer
                } else if (node.alternatesRows) {
                    alternateRowColor(globalRowIdx)
                } else {
                    Color.Transparent
                }
                var rowMod = Modifier
                    .fillMaxWidth()
                    .background(bg)
                if (isFocusedRow) {
                    rowMod = rowMod.border(1.5.dp, MaterialTheme.colorScheme.primary)
                }
                rowMod = rowMod
                    .pointerHoverIcon(PointerIcon.Hand)
                    .clickable {
                        focusedRowIndex = globalRowIdx
                        runCatching { tableFocusRequester.requestFocus() }
                        if (node.totalRowCount != null) {
                            bridge.onTextChanged(handle, "select:$globalRowIdx")
                        } else if (rowNode.kind == "tableRow") {
                            bridge.onClick(rowHandle)
                        } else {
                            bridge.onSelectionChanged(handle, globalRowIdx)
                        }
                    }
                    .then(tepDragAndDrop(rowNode, rowHandle, store, bridge))
                    .padding(horizontal = 8.dp, vertical = 10.dp)

                if (isCompactTable && rowNode.children.size > 1) {
                    Column(
                        modifier = rowMod,
                        verticalArrangement = Arrangement.spacedBy(4.dp),
                    ) {
                        TepRenderNode(rowNode.children[0], store, bridge)
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.spacedBy(12.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            rowNode.children.drop(1).forEachIndexed { offsetIdx, cellHandle ->
                                val colTitle = node.columnTitles.getOrNull(offsetIdx + 1)
                                Row(
                                    horizontalArrangement = Arrangement.spacedBy(4.dp),
                                    verticalAlignment = Alignment.CenterVertically,
                                ) {
                                    if (!colTitle.isNullOrEmpty()) {
                                        Text(
                                            text = "$colTitle:",
                                            style = MaterialTheme.typography.labelSmall,
                                            color = colorScheme.onSurfaceVariant,
                                        )
                                    }
                                    TepRenderNode(cellHandle, store, bridge)
                                }
                            }
                        }
                    }
                } else {
                    Row(
                        modifier = rowMod,
                        horizontalArrangement = Arrangement.spacedBy(12.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        rowNode.children.forEachIndexed { cellIdx, cellHandle ->
                            val fixedW = node.tableColumnWidths.getOrNull(cellIdx)
                            val cellMod = if (fixedW != null && fixedW > 0f) {
                                Modifier.width(fixedW.dp)
                            } else {
                                Modifier.weight(1f)
                            }
                            Box(modifier = cellMod) {
                                TepRenderNode(cellHandle, store, bridge)
                            }
                        }
                        if (hasCustomizableCols) {
                            Spacer(Modifier.width(48.dp))
                        }
                    }
                }
            } else {
                Box(modifier = Modifier.fillMaxWidth().height(40.dp))
            }
            HorizontalDivider(color = colorScheme.outlineVariant.copy(alpha = 0.5f))
        }

        Box(modifier = Modifier.fillMaxWidth().weight(1f, fill = false)) {
            LazyColumn(
                state = listState,
                userScrollEnabled = !node.scrollDisabled,
                modifier = Modifier.fillMaxWidth().unboundedHeightToWindow(),
            ) {
                if (isVirtualized) {
                    items(count = totalRows, key = { it }) { globalRowIdx ->
                        val localIdx = globalRowIdx - node.visibleRowStart
                        val rowHandle = node.children.getOrNull(localIdx)
                        val rowNode = rowHandle?.let { store.nodes[it] }
                        RenderTableRow(globalRowIdx, rowHandle, rowNode)
                    }
                } else {
                    itemsIndexed(node.children, key = { _, id -> id }) { idx, rowHandle ->
                        val rowNode = store.nodes[rowHandle]
                        val globalRowIdx = node.visibleRowStart + idx
                        RenderTableRow(globalRowIdx, rowHandle, rowNode)
                    }
                }
            }
            TepLazyVerticalScrollbar(
                listState = listState,
                totalItemCount = totalRows,
                modifier = Modifier.align(Alignment.CenterEnd),
            )
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun TepWindowTabsHost(
    handle: Long,
    node: TepWidgetNode,
    windowTabs: TepWindowTabs,
    store: TepStore,
    bridge: TepEventBridge,
    modifier: Modifier,
) {
    val colorScheme = MaterialTheme.colorScheme
    val tabs = windowTabs.tabs
    val selectedIndex = tabs.indexOfFirst { it.key == windowTabs.selected }
    val hasSelection = selectedIndex >= 0
    val moving = rememberTabMoving()
    val canMove = windowTabs.canMove && !node.isDisabled
    val keyShortcutModifier = Modifier.onPreviewKeyEvent { keyEvent ->
        if (keyEvent.type != KeyEventType.KeyDown || node.isDisabled || !keyEvent.isCtrlPressed || keyEvent.isAltPressed || keyEvent.isMetaPressed) {
            return@onPreviewKeyEvent false
        }
        when (keyEvent.key) {
            Key.Tab -> {
                if (tabs.size > 1) {
                    val step = if (keyEvent.isShiftPressed) -1 else 1
                    val current = if (hasSelection) selectedIndex else 0
                    val next = (current + step + tabs.size) % tabs.size
                    bridge.onTextChanged(handle, "select ${tabs[next].key}")
                    true
                } else {
                    false
                }
            }
            Key.PageUp, Key.PageDown -> {
                val to = selectedIndex + if (keyEvent.key == Key.PageUp) -1 else 1
                if (canMove && hasSelection && keyEvent.isShiftPressed && to in tabs.indices) {
                    bridge.onTextChanged(handle, "move ${tabs[selectedIndex].key} $to")
                    true
                } else {
                    false
                }
            }
            Key.F4 -> {
                val active = tabs.getOrNull(selectedIndex)
                if (active != null && active.isClosable) {
                    bridge.onTextChanged(handle, "close ${active.key}")
                    true
                } else {
                    false
                }
            }
            else -> false
        }
    }

    Column(modifier = modifier.fillMaxSize().then(keyShortcutModifier)) {
        if (tabs.isNotEmpty() || windowTabs.canAdd) {
            Surface(
                color = colorScheme.surfaceContainerLow,
                modifier = Modifier.fillMaxWidth(),
            ) {
                Column(modifier = Modifier.fillMaxWidth()) {
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .horizontalScroll(rememberScrollState())
                            .padding(horizontal = 8.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        tabs.forEachIndexed { index, tab -> key(tab.key) {
                            val isSelected = tab.key == windowTabs.selected
                            val move = { to: Int -> bridge.onTextChanged(handle, "move ${tab.key} $to") }
                            val tabContentColor = if (isSelected) colorScheme.primary else colorScheme.onSurfaceVariant
                            CompositionLocalProvider(LocalContentColor provides tabContentColor) {
                                Box(
                                    modifier = Modifier
                                        .then(if (canMove) Modifier.tepMovableTab(tab.key, tabs, moving, move) else Modifier)
                                        .height(44.dp)
                                        .widthIn(min = 84.dp)
                                        .drawBehind {
                                            if (isSelected) {
                                                val inset = 12.dp.toPx()
                                                val barHeight = 3.dp.toPx()
                                                val radius = 3.dp.toPx()
                                                val barWidth = (size.width - inset * 2f).coerceAtLeast(0f)
                                                if (barWidth > 0f) {
                                                    drawRoundRect(
                                                        color = colorScheme.primary,
                                                        topLeft = Offset(inset, size.height - barHeight),
                                                        size = Size(barWidth, barHeight),
                                                        cornerRadius = CornerRadius(radius, radius),
                                                    )
                                                }
                                            }
                                        },
                                    contentAlignment = Alignment.Center,
                                ) {
                                    Row(
                                        modifier = Modifier.fillMaxHeight(),
                                        verticalAlignment = Alignment.CenterVertically,
                                    ) {
                                        Box(
                                            modifier = Modifier
                                                .fillMaxHeight()
                                                .selectable(
                                                    selected = isSelected,
                                                    enabled = !node.isDisabled,
                                                    role = Role.Tab,
                                                    onClick = {
                                                        bridge.onTextChanged(handle, "select ${tab.key}")
                                                    },
                                                )
                                                .then(if (canMove) Modifier.tepTabMoveActions(index, tabs.size, move) else Modifier)
                                                .padding(
                                                    start = 16.dp,
                                                    end = if (tab.isClosable) 4.dp else 16.dp,
                                                ),
                                            contentAlignment = Alignment.Center,
                                        ) {
                                            Text(
                                                text = tab.title,
                                                style = MaterialTheme.typography.titleSmall,
                                                fontWeight = if (isSelected) FontWeight.SemiBold else FontWeight.Medium,
                                                maxLines = 1,
                                                overflow = TextOverflow.Ellipsis,
                                            )
                                        }
                                        if (tab.isClosable) {
                                            Box(
                                                modifier = Modifier
                                                    .padding(end = 6.dp)
                                                    .size(28.dp)
                                                    .clip(CircleShape)
                                                    .semantics {
                                                        role = Role.Button
                                                        contentDescription = "Close ${tab.title}"
                                                    }
                                                    .clickable(enabled = !node.isDisabled) {
                                                        bridge.onTextChanged(handle, "close ${tab.key}")
                                                    },
                                                contentAlignment = Alignment.Center,
                                            ) {
                                                Icon(
                                                    imageVector = Icons.Rounded.Close,
                                                    contentDescription = null,
                                                    modifier = Modifier.size(14.dp),
                                                )
                                            }
                                        }
                                    }
                                }
                            }
                        } }
                        if (windowTabs.canAdd) {
                            IconButton(
                                onClick = { if (!node.isDisabled) bridge.onClick(handle) },
                                enabled = !node.isDisabled,
                                modifier = Modifier
                                    .padding(start = 2.dp)
                                    .size(36.dp)
                                    .semantics { contentDescription = "New Tab" },
                            ) {
                                Icon(
                                    imageVector = Icons.Rounded.Add,
                                    contentDescription = null,
                                    tint = colorScheme.onSurfaceVariant,
                                    modifier = Modifier.size(18.dp),
                                )
                            }
                        }
                    }
                    HorizontalDivider(color = colorScheme.outlineVariant)
                }
            }
        }
        Box(modifier = Modifier.weight(1f).fillMaxWidth()) {
            if (node.children.size <= 1) {
                node.children.forEachKeyed { child -> TepRenderNode(child, store, bridge) }
            } else {
                Column(
                    modifier = Modifier.fillMaxSize(),
                    verticalArrangement = Arrangement.spacedBy(node.spacingDp.dp),
                ) {
                    node.children.forEachKeyed { child -> TepRenderNode(child, store, bridge) }
                }
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class, ExperimentalFoundationApi::class)
@Composable
private fun TepGroupNode(
    handle: Long,
    node: TepWidgetNode,
    store: TepStore,
    bridge: TepEventBridge,
    modifier: Modifier,
) {
    val windowTabs = node.windowTabs
    if (node.gestureKind == "windowTabs" && windowTabs != null) {
        TepWindowTabsHost(
            handle = handle,
            node = node,
            windowTabs = windowTabs,
            store = store,
            bridge = bridge,
            modifier = modifier,
        )
        return
    }
    if (!node.isDisabled && node.gestureKind == "refresh") {
        var isRefreshing by remember(handle) { mutableStateOf(false) }
        val refreshScope = rememberCoroutineScope()
        PullToRefreshBox(
            isRefreshing = isRefreshing,
            onRefresh = {
                isRefreshing = true
                bridge.onClick(handle)
                refreshScope.launch {
                    delay(350)
                    isRefreshing = false
                }
            },
            modifier = modifier,
        ) {
            if (node.children.size <= 1) {
                Box(modifier = Modifier.fillMaxSize()) {
                    node.children.forEachKeyed { child -> TepRenderNode(child, store, bridge) }
                }
            } else {
                Column(verticalArrangement = Arrangement.spacedBy(node.spacingDp.dp)) {
                    node.children.forEachKeyed { child -> TepRenderNode(child, store, bridge) }
                }
            }
        }
    } else {
        val groupDensity = LocalDensity.current.density
        var lastGroupSize by remember(handle) { mutableStateOf<Pair<Double, Double>?>(null) }
        val tapCount = node.doubleValue.toInt().coerceAtLeast(1)
        val offered = remember(handle) { mutableStateOf<Pair<Double, Double>?>(null) }
        if (node.gestureKind == "proposal") {
            LaunchedEffect(handle, offered.value) { offered.value?.let { (width, height) -> bridge.onSizeChanged(handle, width, height) } }
        }
        val gestureMod = when {
            // ViewThatFits: what the parent offers, not what the view takes. Not a BoxWithConstraints,
            // as menus and grids ask for intrinsic sizes, which that has none of.
            node.gestureKind == "proposal" -> modifier.layout { measurable, constraints ->
                if (constraints.hasBoundedWidth && constraints.maxWidth > 0) {
                    fun dp(pixels: Int) = kotlin.math.round(pixels / groupDensity).toDouble()
                    offered.value = dp(constraints.maxWidth) to if (constraints.hasBoundedHeight) dp(constraints.maxHeight) else 0.0
                }
                val placeable = measurable.measure(constraints)
                layout(placeable.width, placeable.height) { placeable.place(0, 0) }
            }
            node.gestureKind == "geometry" -> modifier.onSizeChanged { intSize ->
                val w = kotlin.math.round(intSize.width / groupDensity).toDouble()
                val h = kotlin.math.round(intSize.height / groupDensity).toDouble()
                val next = w to h
                if (next != lastGroupSize) {
                    lastGroupSize = next
                    bridge.onSizeChanged(handle, w, h)
                }
            }
            node.isDisabled -> modifier
            // Without a gesture, touches go to what is behind.
            !node.allowsHitTesting && node.gestureKind != "keyPress" -> modifier
            node.gestureKind == "tap" -> modifier.tepTap(handle, tapCount, bridge, node.gestureGoesFirst)
            node.gestureKind == "hover" && node.doubleValue == 1.0 -> modifier.tepPointerTracking(handle, bridge)
            node.gestureKind == "drag" -> modifier.tepDrag(handle, node.doubleValue.toFloat(), bridge, node.gestureGoesFirst)
            node.gestureKind == "secondaryDrag" -> modifier.tepSecondaryDrag(handle, node.doubleValue.toFloat(), bridge)
            node.gestureKind == "scrollWheel" -> modifier.tepScrollWheel(handle, bridge)
            node.gestureKind == "magnification" -> modifier.tepMagnification(handle, bridge, node.gestureGoesFirst)
            node.gestureKind == "longPress" && node.gestureGoesFirst -> modifier.tepPresses(node, handle, bridge).tepFirstLongPress(handle, bridge)
            node.gestureKind == "longPress" -> modifier.tepPresses(node, handle, bridge).combinedClickable(
                onClick = {},
                onLongClick = { bridge.onLongPress(handle) },
            )
            node.gestureKind == "keyPress" -> {
                // The last one goes first: that of a view inside, if this one is there from the start, also while it is off.
                if (node.subtitle == "exitCommand" && LocalOnBackPressedDispatcherOwner.current != null) {
                    BackHandler(enabled = node.isOn) { bridge.onKeyPress(handle, "escape", 0, 1, null) }
                }
                val onKey = { keyEvent: KeyEvent ->
                    var handled = false
                    val native = keyEvent.nativeKeyEvent
                    val phase = when {
                        keyEvent.type == KeyEventType.KeyUp -> 4
                        keyEvent.type != KeyEventType.KeyDown -> 0
                        native.repeatCount > 0 -> 2
                        else -> 1
                    }
                    // What it types without Ctrl and the like.
                    val typed = native.getUnicodeChar(native.metaState and (android.view.KeyEvent.META_SHIFT_MASK or android.view.KeyEvent.META_CAPS_LOCK_ON))
                        .takeIf { it > 0x20 }?.let { String(Character.toChars(it)) }
                    val wireKey = mapComposeKeyToWireName(keyEvent.key) ?: typed
                    if (phase != 0 && wireKey != null) {
                        store.keyWasHandled = false
                        bridge.onKeyPress(handle, wireKey, tepModifierKeys(native), phase, typed)
                        handled = store.keyWasHandled
                    }
                    handled
                }
                modifier
                    .then(if (node.tracksFocus) Modifier else Modifier.focusable())
                    // A text field inside copies and pastes its own text first.
                    .then(if (node.subtitle == "editCommand") Modifier.onKeyEvent(onKey) else Modifier.onPreviewKeyEvent(onKey))
            }
            else -> modifier
        }
        // A double tap inside waits for the second tap, and hands a single one to the tap around it.
        val outerTap: ((Offset) -> Unit)? = if (node.gestureKind == "tap" && tapCount == 1 && !node.isDisabled) {
            { at -> bridge.onClickAt(handle, (at.x / groupDensity).toDouble(), (at.y / groupDensity).toDouble()) }
        } else {
            LocalTepOuterTap.current
        }
        // A group without a frame is only as large as its child, which is in the room around both.
        val outerRoom = LocalTepRoom.current?.takeIf { handle in it.children }
        val room = when {
            node.children.size != 1 -> null
            // What is larger than a GeometryReader sticks out at its bottom right.
            node.gestureKind == "geometry" -> TepRoom(node.children, Alignment.TopStart)
            node.widthDp != null || node.heightDp != null ->
                TepRoom(node.children, resolveFrameAlignment(node.frameHorizontalAlignment, node.frameVerticalAlignment))
            else -> outerRoom?.let { TepRoom(node.children, it.alignment) }
        }
        CompositionLocalProvider(LocalTepOuterTap provides outerTap, LocalTepRoom provides room) {
            if (node.children.size <= 1) {
                Box(
                    modifier = gestureMod,
                    contentAlignment = resolveFrameAlignment(
                        node.frameHorizontalAlignment,
                        node.frameVerticalAlignment,
                    ),
                    propagateMinConstraints = node.children.firstOrNull()?.let { tepFillsRoomOf(node, it, store) } == true,
                ) {
                    node.children.forEachKeyed { child ->
                        val room = tepRoomOf(node, child, store)
                        if (room == null) TepRenderNode(child, store, bridge)
                        else Box(room, propagateMinConstraints = true) { TepRenderNode(child, store, bridge) }
                    }
                }
            } else {
                Column(modifier = gestureMod, verticalArrangement = Arrangement.spacedBy(node.spacingDp.dp)) {
                    node.children.forEachKeyed { child -> TepRenderNode(child, store, bridge) }
                }
            }
        }
    }
}

@SuppressLint("DiscouragedApi")
internal fun resolveDynamicDrawableId(context: android.content.Context, resName: String): Int =
    context.resources.getIdentifier(resName, "drawable", context.packageName)

@SuppressLint("SetJavaScriptEnabled")
private fun configureWebViewJavaScript(settings: android.webkit.WebSettings, enabled: Boolean) {
    settings.javaScriptEnabled = enabled
}

@Composable
private fun Modifier.tepTextInputFocus(
    handle: Long,
    isFocused: Boolean,
    bridge: TepEventBridge,
): Modifier {
    val focusRequester = remember(handle) { FocusRequester() }
    val textInputFocused = LocalTepTextInputFocused.current
    var lastReportedFocus by remember(handle) { mutableStateOf(false) }
    val focusManager = LocalFocusManager.current
    LaunchedEffect(handle, isFocused) {
        if (isFocused && !lastReportedFocus) {
            runCatching { focusRequester.requestFocus() }
        } else if (!isFocused && lastReportedFocus) {
            // The app takes the focus away, and with it the keyboard.
            focusManager.clearFocus()
        }
    }
    // When the app gives the focus back at once, as a chat does in onSubmit.
    LaunchedEffect(lastReportedFocus) {
        if (isFocused && !lastReportedFocus) runCatching { focusRequester.requestFocus() }
    }
    return this
        .focusRequester(focusRequester)
        .onFocusChanged { focusState ->
            val nowFocused = focusState.isFocused
            textInputFocused.value = nowFocused
            if (nowFocused != lastReportedFocus) {
                lastReportedFocus = nowFocused
                bridge.onFocusChanged(handle, nowFocused)
            }
        }
}

/**
 * Return on the screen's keyboard ends the focus of a field with one line, as on iOS. What the app does in `onSubmit`
 * comes after that. With a real keyboard the focus stays, as on a Mac: Android would give it to the first view otherwise.
 */
@Composable
private fun tepSubmit(handle: Long, bridge: TepEventBridge): KeyboardActions {
    val focusManager = LocalFocusManager.current
    val inputMode = LocalInputModeManager.current
    return KeyboardActions {
        if (inputMode.inputMode == InputMode.Touch) focusManager.clearFocus()
        bridge.onClick(handle)
    }
}

@Composable
private fun rememberSyncedTextFieldValue(
    handle: Long,
    externalText: String,
    selection: List<Int>?,
): MutableState<TextFieldValue> {
    val state = rememberSaveable(handle, stateSaver = TextFieldValue.Saver) {
        mutableStateOf(TextFieldValue(text = externalText, selection = TextRange(externalText.length)))
    }
    if (state.value.text != externalText) {
        // At the end it stays there, so that the person types on after what the app has filled in.
        fun moved(place: Int) = if (place >= state.value.text.length) externalText.length else place.coerceIn(0, externalText.length)
        val last = state.value.selection
        state.value = state.value.copy(text = externalText, selection = if (last.collapsed) TextRange(moved(last.end)) else
            TextRange(last.start.coerceIn(0, externalText.length), last.end.coerceIn(0, externalText.length)))
    }
    // Only a selection that the app changed: what the person selects is here before the app knows it.
    val applied = remember(handle) { mutableStateOf<List<Int>?>(null) }
    if (selection != applied.value) {
        applied.value = selection
        if (selection?.size == 2) {
            val range = TextRange(selection[0].coerceIn(0, externalText.length), selection[1].coerceIn(0, externalText.length))
            val now = state.value.selection
            if (range.min != now.min || range.max != now.max) state.value = state.value.copy(selection = range)
        }
    }
    return state
}

@Composable
private fun tepFieldShape(node: TepWidgetNode): Shape =
    if (node.textFieldStyle == "capsule") CircleShape else OutlinedTextFieldDefaults.shape

private fun TepEventBridge.tellTextChanges(handle: Long, node: TepWidgetNode, last: TextFieldValue, next: TextFieldValue) {
    val textChanged = next.text != last.text
    if (textChanged) onTextChanged(handle, next.text)
    if (node.textSelection != null && (textChanged || next.selection != last.selection)) {
        onTextSelectionChanged(handle, next.selection.min, next.selection.max)
    }
}

@Composable
private fun Modifier.tepMultilineTabTraversal(enabled: Boolean): Modifier {
    if (!enabled) return this
    val focusManager = LocalFocusManager.current
    return onPreviewKeyEvent { keyEvent ->
        if (keyEvent.type == KeyEventType.KeyDown && keyEvent.key == Key.Tab) {
            focusManager.moveFocus(if (keyEvent.isShiftPressed) FocusDirection.Previous else FocusDirection.Next)
            true
        } else {
            false
        }
    }
}

@Composable
private fun Modifier.tepImmediateEsc(
    handle: Long,
    bridge: TepEventBridge,
): Modifier {
    val focusRequester = remember(handle) { FocusRequester() }
    LaunchedEffect(handle) {
        runCatching { focusRequester.requestFocus() }
    }
    return this
        .focusRequester(focusRequester)
        .focusable()
        .onPreviewKeyEvent { keyEvent ->
            if (keyEvent.type == KeyEventType.KeyDown && keyEvent.key == Key.Escape) {
                bridge.onClick(handle)
                true
            } else {
                false
            }
        }
}

/** Leaves a column of a split view for the one before it, for a stack in that column. */
private val LocalTepColumnBack = compositionLocalOf<(() -> Unit)?> { null }

/** The title above some tabs of a sidebar, with the buttons of their section. A blank one is only a gap. */
@Composable
private fun TepTabSectionTitle(title: String, actions: Long?, store: TepStore, bridge: TepEventBridge) {
    Row(
        modifier = Modifier.fillMaxWidth().heightIn(min = if (title.isBlank() && actions == null) 16.dp else 48.dp).padding(start = 28.dp, end = 12.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(
            text = title.trim(),
            style = MaterialTheme.typography.titleSmall,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
            modifier = Modifier.weight(1f).semantics { if (title.isNotBlank()) heading() },
        )
        if (actions != null) TepRenderNode(actions, store, bridge)
    }
}

/** A title, and the menu that it and the arrow after it open. */
@Composable
private fun TepTitleWithMenu(menus: List<Long>, store: TepStore, bridge: TepEventBridge, title: @Composable ColumnScope.() -> Unit) {
    if (menus.isEmpty()) return Column(content = title)
    val isOpen = remember { mutableStateOf(false) }
    Row(verticalAlignment = Alignment.CenterVertically) {
        Column(Modifier.weight(1f, fill = false).clickable(role = Role.DropdownList) { isOpen.value = true }, content = title)
        CompositionLocalProvider(LocalTepInToolbar provides true, LocalTepTitleMenu provides isOpen) {
            menus.forEachKeyed { TepRenderNode(it, store, bridge) }
        }
    }
}

/** A bar that goes away while content is scrolled one way, and comes back when it is scrolled the other way. */
private class TepBarHiding(private val minimizes: String?) : NestedScrollConnection {
    var isHidden by mutableStateOf(false)
        private set
    val hides get() = minimizes != null
    val modifier: Modifier = if (minimizes == null) Modifier else Modifier.nestedScroll(this)
    private var moved = 0f

    override fun onPreScroll(available: Offset, source: NestedScrollSource): Offset {
        if (available.y == 0f) return Offset.Zero
        moved = if ((moved < 0) == (available.y < 0)) moved + available.y else available.y
        // A finger that only trembles does nothing.
        if (kotlin.math.abs(moved) > 24f) isHidden = (moved < 0) == (minimizes == "onScrollDown")
        return Offset.Zero
    }
}

/** For the page that `page` names: on another, the bar is there again. */
@Composable
private fun tepBarHiding(minimizes: String?, page: Any?): TepBarHiding = remember(minimizes, page) { TepBarHiding(minimizes) }

/** Content stays clear of the system's bar where this bar was. */
@Composable
private fun TepHidingBar(hiding: TepBarHiding, insets: WindowInsets, bar: @Composable () -> Unit) {
    if (!hiding.hides) return bar()
    Box {
        Spacer(Modifier.windowInsetsPadding(insets))
        AnimatedVisibility(visible = !hiding.isHidden, enter = expandVertically(), exit = shrinkVertically()) { bar() }
    }
}

/** Calls `closed` when the field had the focus and loses it. */
@Composable
private fun tepClosesWhenLeft(closed: () -> Unit): Modifier {
    var wasFocused by remember { mutableStateOf(false) }
    return Modifier.onFocusChanged { focus ->
        if (wasFocused && !focus.isFocused) closed()
        wasFocused = focus.isFocused
    }
}

/** The page a navigation shows, under a bar with its title, its toolbar and a way back. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun TepNavigationPage(
    node: TepWidgetNode,
    goBack: (() -> Unit)?,
    baseModifier: Modifier,
    store: TepStore,
    bridge: TepEventBridge,
    alignment: Alignment = Alignment.TopStart,
) {
    val colorScheme = MaterialTheme.colorScheme
    BackHandler(enabled = goBack != null) { goBack?.invoke() }
    val hoistedToolbarHandles = findHoistableToolbars(node.children, store)
    val hoistedParts = if (hoistedToolbarHandles.isNotEmpty()) {
        val leading = mutableListOf<Long>()
        val principal = mutableListOf<Long>()
        val trailing = mutableListOf<Long>()
        val bottom = mutableListOf<Long>()
        val content = mutableListOf<Long>()
        val titleMenu = mutableListOf<Long>()
        hoistedToolbarHandles.forEach { h ->
            store.nodes[h]?.let { tbNode ->
                val p = partitionToolbarChildren(tbNode.children, store)
                leading.addAll(p.leading)
                principal.addAll(p.principal)
                trailing.addAll(p.trailing)
                bottom.addAll(p.bottom)
                content.addAll(p.content)
                titleMenu.addAll(p.titleMenu)
            }
        }
        ToolbarPartitions(leading, principal, trailing, bottom, content, titleMenu)
    } else {
        null
    }
    val title = resolveNavigationTitle(node, store)
    val isBarHidden = node.children.firstNotNullOfOrNull { child ->
        tepFind(child, store, stopAt = "navigationStack") { it.navigationBarHidden != null }
    }?.navigationBarHidden == true
    // The system's Back still works: without it, it would leave the app.
    val hidesBack = node.children.firstNotNullOfOrNull { child ->
        tepFind(child, store, stopAt = "navigationStack") { it.hidesBackButton != null }
    }?.hidesBackButton == true
    val backButton = goBack.takeIf { !hidesBack }
    val titleScrolling = if (node.children.firstNotNullOfOrNull { child ->
            tepFind(child, store, stopAt = "navigationStack") { it.hasLargeTitle != null }
        }?.hasLargeTitle == true
    ) {
        key(title) { TopAppBarDefaults.exitUntilCollapsedScrollBehavior(rememberTopAppBarState()) }
    } else {
        null
    }
    val subtitle = node.children.firstNotNullOfOrNull { child -> tepFind(child, store, stopAt = "navigationStack") { !it.navigationSubtitle.isNullOrEmpty() } }
        ?.navigationSubtitle
    val barColor = node.children.firstNotNullOfOrNull { child -> tepFind(child, store, stopAt = "navigationStack") { it.barBackground != null } }
        ?.barBackground?.resolve(colorScheme) ?: Color.Transparent
    val titleAlignment = node.children.firstNotNullOfOrNull { child -> tepFind(child, store, stopAt = "navigationStack") { it.bars.titleAlignment != null } }
        ?.bars?.titleAlignment
    val minimizes = node.children.firstNotNullOfOrNull { child -> tepFind(child, store, stopAt = "navigationStack") { it.bars.barMinimizes != null } }
        ?.bars?.barMinimizes
    val titleMenu = hoistedParts?.titleMenu.orEmpty()
    val hasTopBar = !isBarHidden && (title != null || titleMenu.isNotEmpty() || backButton != null ||
        (hoistedParts != null && (hoistedParts.leading.isNotEmpty() || hoistedParts.principal.isNotEmpty() || hoistedParts.trailing.isNotEmpty())))
    val useDesktopPaneShell = LocalTepWindowWidthDp.current >= 840.dp && !LocalTepInModal.current
    val mergedHoisted = LocalTepHoistedToolbarHandles.current + hoistedToolbarHandles.toSet()
    if (useDesktopPaneShell) {
        CompositionLocalProvider(LocalTepHoistedToolbarHandles provides mergedHoisted) {
            Surface(
                color = colorScheme.surfaceContainerLow,
                modifier = baseModifier.fillMaxSize(),
            ) {
                Column(
                    modifier = Modifier
                        .fillMaxSize()
                        .windowInsetsPadding(WindowInsets.safeDrawing.only(WindowInsetsSides.Top + WindowInsetsSides.Bottom)),
                ) {
                    if (hasTopBar) {
                        Row(
                            modifier = Modifier
                                .background(barColor)
                                .fillMaxWidth()
                                .padding(horizontal = 16.dp, vertical = 4.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(12.dp),
                        ) {
                            if (backButton != null) {
                                IconButton(onClick = backButton) {
                                    Icon(Icons.AutoMirrored.Rounded.ArrowBack, contentDescription = "Back")
                                }
                            }
                            if (hoistedParts != null && hoistedParts.principal.isNotEmpty()) {
                                CompositionLocalProvider(LocalTepInToolbar provides true) {
                                    Row(
                                        horizontalArrangement = Arrangement.spacedBy(6.dp),
                                        verticalAlignment = Alignment.CenterVertically,
                                    ) {
                                        hoistedParts.principal.forEachKeyed { TepRenderNode(it, store, bridge) }
                                    }
                                }
                            } else if (!title.isNullOrEmpty() || titleMenu.isNotEmpty()) {
                                if (titleAlignment == "center") Spacer(modifier = Modifier.weight(1f))
                                TepTitleWithMenu(titleMenu, store, bridge) {
                                    Text(
                                        text = title.orEmpty(),
                                        style = MaterialTheme.typography.titleMedium,
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis,
                                    )
                                    if (subtitle != null) {
                                        Text(
                                            text = subtitle,
                                            style = MaterialTheme.typography.bodySmall,
                                            color = colorScheme.onSurfaceVariant,
                                            maxLines = 1,
                                            overflow = TextOverflow.Ellipsis,
                                        )
                                    }
                                }
                            }
                            if (hoistedParts != null && hoistedParts.leading.isNotEmpty()) {
                                CompositionLocalProvider(LocalTepInToolbar provides true) {
                                    Row(
                                        horizontalArrangement = Arrangement.spacedBy(6.dp),
                                        verticalAlignment = Alignment.CenterVertically,
                                    ) {
                                        hoistedParts.leading.forEachKeyed { TepRenderNode(it, store, bridge) }
                                    }
                                }
                            }
                            Spacer(modifier = Modifier.weight(1f))
                            if (hoistedParts != null && hoistedParts.trailing.isNotEmpty()) {
                                CompositionLocalProvider(LocalTepInToolbar provides true) {
                                    Row(
                                        horizontalArrangement = Arrangement.spacedBy(4.dp),
                                        verticalAlignment = Alignment.CenterVertically,
                                    ) {
                                        hoistedParts.trailing.forEachKeyed { TepRenderNode(it, store, bridge) }
                                    }
                                }
                            }
                        }
                    }
                    Surface(
                        color = colorScheme.surfaceContainerLowest,
                        shape = RoundedCornerShape(16.dp),
                        modifier = Modifier
                            .weight(1f)
                            .fillMaxWidth()
                            .padding(horizontal = 8.dp, vertical = 4.dp),
                    ) {
                        Box(modifier = Modifier.fillMaxSize(), contentAlignment = alignment) {
                            node.children.forEachKeyed { child -> TepRenderNode(child, store, bridge) }
                        }
                    }
                    if (hoistedParts != null && hoistedParts.bottom.isNotEmpty()) {
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(horizontal = 16.dp, vertical = 6.dp),
                            horizontalArrangement = Arrangement.spacedBy(8.dp, Alignment.CenterHorizontally),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            CompositionLocalProvider(LocalTepInToolbar provides true) {
                                hoistedParts.bottom.forEachKeyed { TepRenderNode(it, store, bridge) }
                            }
                        }
                    }
                }
            }
        }
    } else {
    val hiding = tepBarHiding(minimizes, title)
    Scaffold(
        modifier = (titleScrolling?.let { baseModifier.nestedScroll(it.nestedScrollConnection) } ?: baseModifier).then(hiding.modifier),
        containerColor = Color.Transparent,
        topBar = {
            if (hasTopBar) {
                val barTitle: @Composable () -> Unit = {
                    if (hoistedParts != null && hoistedParts.principal.isNotEmpty()) {
                        CompositionLocalProvider(LocalTepInToolbar provides true) {
                            Row(
                                horizontalArrangement = Arrangement.spacedBy(6.dp),
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                hoistedParts.principal.forEachKeyed { TepRenderNode(it, store, bridge) }
                            }
                        }
                    } else {
                        TepTitleWithMenu(titleMenu, store, bridge) {
                            Text(
                                text = title.orEmpty(),
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis,
                            )
                            if (subtitle != null) {
                                Text(
                                    text = subtitle,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis,
                                    style = MaterialTheme.typography.bodyMedium,
                                    color = colorScheme.onSurfaceVariant,
                                )
                            }
                        }
                    }
                }
                val navigationIcon: @Composable () -> Unit = {
                    val hasLeading = backButton != null || (hoistedParts != null && hoistedParts.leading.isNotEmpty())
                    if (hasLeading) {
                        Row(
                            modifier = Modifier.padding(end = 8.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(6.dp),
                        ) {
                            if (backButton != null) {
                                IconButton(onClick = backButton) {
                                    Icon(Icons.AutoMirrored.Rounded.ArrowBack, contentDescription = "Back")
                                }
                            }
                            if (hoistedParts != null && hoistedParts.leading.isNotEmpty()) {
                                CompositionLocalProvider(LocalTepInToolbar provides true) {
                                    hoistedParts.leading.forEachKeyed { TepRenderNode(it, store, bridge) }
                                }
                            }
                        }
                    }
                }
                val actions: @Composable RowScope.() -> Unit = {
                    if (hoistedParts != null && hoistedParts.trailing.isNotEmpty()) {
                        CompositionLocalProvider(LocalTepInToolbar provides true) {
                            Row(
                                horizontalArrangement = Arrangement.spacedBy(4.dp),
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                hoistedParts.trailing.forEachKeyed { TepRenderNode(it, store, bridge) }
                            }
                        }
                    }
                }
                TepHidingBar(hiding, TopAppBarDefaults.windowInsets.only(WindowInsetsSides.Top)) { if (titleScrolling != null) {
                    LargeTopAppBar(
                        title = barTitle,
                        navigationIcon = navigationIcon,
                        actions = actions,
                        colors = TopAppBarDefaults.topAppBarColors(
                            containerColor = barColor,
                            scrolledContainerColor = barColor,
                        ),
                        scrollBehavior = titleScrolling,
                    )
                } else if (titleAlignment == "center") {
                    CenterAlignedTopAppBar(
                        title = barTitle,
                        navigationIcon = navigationIcon,
                        actions = actions,
                        colors = TopAppBarDefaults.topAppBarColors(containerColor = barColor),
                    )
                } else {
                    TopAppBar(
                        title = barTitle,
                        navigationIcon = navigationIcon,
                        actions = actions,
                        colors = TopAppBarDefaults.topAppBarColors(containerColor = barColor),
                    )
                } }
            }
        },
        bottomBar = {
            if (hoistedParts != null && hoistedParts.bottom.isNotEmpty()) {
                BottomAppBar {
                    CompositionLocalProvider(LocalTepInToolbar provides true) {
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(horizontal = 8.dp),
                            horizontalArrangement = Arrangement.spacedBy(8.dp, Alignment.CenterHorizontally),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            hoistedParts.bottom.forEachKeyed { TepRenderNode(it, store, bridge) }
                        }
                    }
                }
            }
        },
    ) { innerPadding ->
        CompositionLocalProvider(LocalTepHoistedToolbarHandles provides mergedHoisted) {
            Box(modifier = Modifier.padding(innerPadding).fillMaxSize(), contentAlignment = alignment) {
                node.children.forEachKeyed { child -> TepRenderNode(child, store, bridge) }
            }
        }
    }
    }
}

/** The shadow that was asked for. An elevation has a place and a strength of its own. */
private fun Modifier.tepShadow(shape: Shape, color: Color, radius: Dp, offset: DpOffset): Modifier = drawWithCache {
    val outline = Path().apply { addOutline(shape.createOutline(size, layoutDirection, this@drawWithCache)) }
    val paint = Paint().apply {
        this.color = color
        if (radius > 0.dp) {
            // Half of the radius is the deviation of the blur; a mask filter's radius is 1.73 times that.
            asFrameworkPaint().maskFilter = BlurMaskFilter(radius.toPx() * 0.87f, BlurMaskFilter.Blur.NORMAL)
        }
    }
    onDrawBehind {
        // Not under the view, which may be translucent.
        clipPath(outline, ClipOp.Difference) {
            translate(offset.x.toPx(), offset.y.toPx()) {
                drawIntoCanvas { it.drawPath(outline, paint) }
            }
        }
    }
}

/** Leaves of what was drawn before only what is under the opaque parts of this. */
private fun Modifier.tepCutsWhatIsBelow(): Modifier = tepDrawnWith(BlendMode.DstIn)

private fun tepBlendMode(name: String?): BlendMode? = when (name) {
    "multiply" -> BlendMode.Multiply
    "screen" -> BlendMode.Screen
    "overlay" -> BlendMode.Overlay
    "darken" -> BlendMode.Darken
    "lighten" -> BlendMode.Lighten
    "colorDodge" -> BlendMode.ColorDodge
    "colorBurn" -> BlendMode.ColorBurn
    "softLight" -> BlendMode.Softlight
    "hardLight" -> BlendMode.Hardlight
    "difference" -> BlendMode.Difference
    "exclusion" -> BlendMode.Exclusion
    "hue" -> BlendMode.Hue
    "saturation" -> BlendMode.Saturation
    "color" -> BlendMode.Color
    "luminosity" -> BlendMode.Luminosity
    "sourceAtop" -> BlendMode.SrcAtop
    "destinationOver" -> BlendMode.DstOver
    "destinationOut" -> BlendMode.DstOut
    "plusLighter" -> BlendMode.Plus
    "plusDarker" -> BlendMode.Darken // Skia has none of its own.
    else -> null
}

private val TepWidgetNode.hasLabel: Boolean get() = !title.isNullOrEmpty() || children.isNotEmpty()

/** The title of a control, or the views it was given for a label. */
@Composable
private fun TepControlLabel(node: TepWidgetNode, store: TepStore, bridge: TepEventBridge, modifier: Modifier = Modifier) {
    if (!node.title.isNullOrEmpty()) {
        Text(node.title, modifier = modifier)
    } else {
        Row(modifier, verticalAlignment = Alignment.CenterVertically) {
            node.children.forEachKeyed { child -> TepRenderNode(child, store, bridge) }
        }
    }
}

/**
 * Mixes the view, as a whole, with what was drawn before it. Android 9 can only multiply, screen,
 * overlay, darken, lighten and add; Compose draws the view as usual for the other color modes.
 */
private fun Modifier.tepDrawnWith(mode: BlendMode?): Modifier {
    if (mode == null) return this
    // Android 9 multiplies the opacities too, so there the view is put on white, which changes nothing.
    val multipliesAll = mode == BlendMode.Multiply && Build.VERSION.SDK_INT < Build.VERSION_CODES.Q
    val paint = Paint().apply { blendMode = if (multipliesAll) BlendMode.Modulate else mode }
    return drawWithContent {
        drawIntoCanvas { canvas ->
            canvas.saveLayer(Rect(Offset.Zero, size), paint)
            if (multipliesAll) drawRect(Color.White)
            drawContent()
            canvas.restore()
        }
    }
}

/** Changes the colors of a view and all that is in it. */
private fun Modifier.tepColorMatrix(rows: List<Float>?): Modifier {
    if (rows?.size != 20) return this
    // Compose adds from 0 to 255.
    val matrix = ColorMatrix(FloatArray(20) { if (it % 5 == 4) rows[it] * 255 else rows[it] })
    val paint = Paint().apply { colorFilter = ColorFilter.colorMatrix(matrix) }
    return drawWithContent {
        drawIntoCanvas { canvas ->
            canvas.saveLayer(Rect(Offset.Zero, size), paint)
            drawContent()
            canvas.restore()
        }
    }
}

/** A removed view on its way out has its size, but in this direction the views after it are laid out as if it were gone. */
private fun Modifier.tepCollapses(direction: String?): Modifier = if (direction == null) this else layout { measurable, constraints ->
    val view = measurable.measure(constraints)
    layout(if (direction == "horizontal") 0 else view.width, if (direction == "vertical") 0 else view.height) { view.place(0, 0) }
}

/** Reaches out from the edges of the safe area to those of the window, and keeps its place for its siblings. */
@Composable
private fun Modifier.tepIgnoreSafeArea(edges: Int): Modifier {
    val density = LocalDensity.current
    val direction = LocalLayoutDirection.current
    val insets = WindowInsets.systemBars.union(WindowInsets.displayCutout)
    var reach by remember { mutableStateOf(androidx.compose.ui.unit.IntRect.Zero) }
    return this
        .onGloballyPositioned { place ->
            val root = place.findRootCoordinates().size
            val at = place.positionInRoot()
            val left = at.x.roundToInt()
            val top = at.y.roundToInt()
            val right = root.width - left - place.size.width
            val bottom = root.height - top - place.size.height
            fun toEdge(edge: Int, distance: Int, inset: Int) = if (edges and edge != 0 && distance in 1..(inset + 1)) distance else 0
            reach = androidx.compose.ui.unit.IntRect(
                toEdge(if (direction == LayoutDirection.Ltr) 2 else 8, left, insets.getLeft(density, direction)), toEdge(1, top, insets.getTop(density)),
                toEdge(if (direction == LayoutDirection.Ltr) 8 else 2, right, insets.getRight(density, direction)), toEdge(4, bottom, insets.getBottom(density)),
            )
        }
        .layout { measurable, constraints ->
            val across = reach.left + reach.right
            val down = reach.top + reach.bottom
            fun grow(size: Int, by: Int) = if (size == Constraints.Infinity) size else size + by
            val placeable = measurable.measure(
                Constraints(
                    if (constraints.hasFixedWidth) constraints.minWidth + across else constraints.minWidth,
                    grow(constraints.maxWidth, across),
                    if (constraints.hasFixedHeight) constraints.minHeight + down else constraints.minHeight,
                    grow(constraints.maxHeight, down),
                ),
            )
            layout(maxOf(0, placeable.width - across), maxOf(0, placeable.height - down)) {
                placeable.place(-reach.left, -reach.top)
            }
        }
}

/** Moves and grows a new view from where the one with the same `matchedGeometryEffect` was. */
@Composable
private fun Modifier.tepMatchedGeometry(id: String, handle: Long, animation: String?, store: TepStore): Modifier {
    // Read before the old view goes, which is after the new one is composed.
    val from = remember(handle, id) { if (animation == null) null else store.matchedPlaces[id]?.takeIf { it.first != handle }?.second }
    val progress = remember(handle, id) { Animatable(if (from == null) 1f else 0f) }
    val context = LocalContext.current
    LaunchedEffect(handle, id) {
        if (progress.value < 1f) withContext(TepMotionScale(context)) {
            progress.animateTo(1f, tween(durationMillis = parseAnimationDurationMs(animation)))
        }
    }
    DisposableEffect(handle, id) {
        onDispose { if (store.matchedPlaces[id]?.first == handle) store.matchedPlaces.remove(id) }
    }
    return this
        .onGloballyPositioned { place ->
            store.matchedPlaces[id] = handle to Rect(place.positionInWindow(), Size(place.size.width.toFloat(), place.size.height.toFloat()))
        }
        .layout { measurable, constraints ->
            val placeable = measurable.measure(constraints)
            layout(placeable.width, placeable.height) {
                val own = coordinates?.positionInWindow()
                placeable.placeWithLayer(0, 0) {
                    val rest = 1f - progress.value
                    if (from != null && own != null && rest > 0f && placeable.width > 0 && placeable.height > 0) {
                        transformOrigin = TransformOrigin(0f, 0f)
                        translationX = (from.left - own.x) * rest
                        translationY = (from.top - own.y) * rest
                        scaleX = 1f + (from.width / placeable.width - 1f) * rest
                        scaleY = 1f + (from.height / placeable.height - 1f) * rest
                    }
                }
            }
        }
}

private fun tepPointerIcon(style: String?): PointerIcon? = when (style) {
    "none" -> android.view.PointerIcon.TYPE_NULL
    "default" -> android.view.PointerIcon.TYPE_ARROW
    "link" -> android.view.PointerIcon.TYPE_HAND
    "horizontalText" -> android.view.PointerIcon.TYPE_TEXT
    "verticalText" -> android.view.PointerIcon.TYPE_VERTICAL_TEXT
    "grabIdle" -> android.view.PointerIcon.TYPE_GRAB
    "grabActive" -> android.view.PointerIcon.TYPE_GRABBING
    "rowResize" -> android.view.PointerIcon.TYPE_VERTICAL_DOUBLE_ARROW
    "columnResize" -> android.view.PointerIcon.TYPE_HORIZONTAL_DOUBLE_ARROW
    "frameResize" -> android.view.PointerIcon.TYPE_TOP_LEFT_DIAGONAL_DOUBLE_ARROW
    "zoomIn" -> android.view.PointerIcon.TYPE_ZOOM_IN
    "zoomOut" -> android.view.PointerIcon.TYPE_ZOOM_OUT
    "rectSelection" -> android.view.PointerIcon.TYPE_CROSSHAIR
    else -> null
}?.let { PointerIcon(it) }

/** `.focused` on something that isn't a control: it takes the focus when asked, and tells of it. */
@Composable
private fun Modifier.tepFocus(handle: Long, isFocused: Boolean, bridge: TepEventBridge): Modifier {
    val requester = remember(handle) { FocusRequester() }
    var hasFocus by remember(handle) { mutableStateOf(false) }
    val focusManager = LocalFocusManager.current
    LaunchedEffect(handle, isFocused) {
        if (isFocused && !hasFocus) runCatching { requester.requestFocus() }
        if (!isFocused && hasFocus) focusManager.clearFocus()
    }
    return this
        .focusRequester(requester)
        .onFocusChanged {
            if (it.isFocused != hasFocus) {
                hasFocus = it.isFocused
                bridge.onFocusChanged(handle, hasFocus)
            }
        }
        .focusable()
}

private fun Modifier.applyTepWidgetModifiers(
    roomAlignment: Alignment?,
    node: TepWidgetNode,
    colorScheme: ColorScheme,
    effectiveOpacity: Float = node.opacity,
    skipBoxShadow: Boolean = false,
    skipOffset: Boolean = false,
    onAccessibilityAction: (Int, Boolean) -> Unit = { _, _ -> },
): Modifier = with(node) {
    var mod: Modifier = this@applyTepWidgetModifiers
    // Apply layout/view offset BEFORE size, clip, background, border, and clickable so the
    // entire decorated view and its pointer hit-target move together (matching SwiftUI).
    if (!skipOffset && (offsetXDp != null || offsetYDp != null)) {
        mod = mod.offset(x = (offsetXDp ?: 0f).dp, y = (offsetYDp ?: 0f).dp)
    }
    fun applyPadding(m: Modifier): Modifier {
        val p = padding ?: return m
        return m.padding(
            start = p.leading.dp,
            top = p.top.dp,
            end = p.trailing.dp,
            bottom = p.bottom.dp,
        )
    }
    val paddingOutsideFixedFrame = padding != null &&
        !paddingInsideFrame &&
        !paddingInsideBackground &&
        (widthDp != null || heightDp != null || (minWidthDp ?: 0f) > 0f || (minHeightDp ?: 0f) > 0f)
    if (paddingOutsideFixedFrame) {
        mod = applyPadding(mod)
    }
    val hasFitAspectRatio = aspectRatio != null && aspectRatio > 0f && aspectRatioContentMode != "fill"
    if (fillMaxWidth && !hasFitAspectRatio) {
        mod = mod.fillMaxWidth()
    }
    if (fillMaxHeight && !hasFitAspectRatio) {
        mod = mod.fillMaxHeight()
    }
    if (roomAlignment != null && (widthDp != null || heightDp != null)) {
        mod = mod.tepFixedFrame(widthDp?.dp, heightDp?.dp, roomAlignment)
    } else if (widthDp != null && heightDp != null) {
        mod = mod.size(widthDp.dp, heightDp.dp)
    } else {
        widthDp?.let { mod = mod.width(it.dp) }
        heightDp?.let { mod = mod.height(it.dp) }
    }
    if (minWidthDp != null || maxWidthDp != null) {
        mod = mod.widthIn(
            min = minWidthDp?.dp ?: androidx.compose.ui.unit.Dp.Unspecified,
            max = maxWidthDp?.dp ?: androidx.compose.ui.unit.Dp.Unspecified,
        )
    }
    if (minHeightDp != null || maxHeightDp != null) {
        mod = mod.heightIn(
            min = minHeightDp?.dp ?: androidx.compose.ui.unit.Dp.Unspecified,
            max = maxHeightDp?.dp ?: androidx.compose.ui.unit.Dp.Unspecified,
        )
    }
    if (kind != "image" && aspectRatio == null && gestureKind != "geometry" && gestureKind != "ratio") {
        val limitX = maxWidthDp.takeIf { widthDp == null && !fixedSizeHorizontal && !fillMaxWidth }
        val limitY = maxHeightDp.takeIf { heightDp == null && !fixedSizeVertical && !fillMaxHeight }
        if (limitX != null || limitY != null) mod = mod.tepTakesUpTo(limitX != null, limitY != null)
    }
    if (hasFitAspectRatio && widthDp != null && heightDp != null) {
        // The largest size of that ratio in the frame, not the frame's own.
        mod = mod.wrapContentSize(resolveFrameAlignment(frameHorizontalAlignment, frameVerticalAlignment))
    }
    if (aspectRatio != null && aspectRatio > 0f) {
        mod = mod.aspectRatio(
            ratio = aspectRatio,
            matchHeightConstraintsFirst = heightDp != null && widthDp == null,
        )
    }
    if (fixedSizeHorizontal) {
        // Too wide for its frame, it sticks out on both sides unless the frame aligns it.
        val align = when (frameHorizontalAlignment) {
            "leading" -> Alignment.Start
            "trailing" -> Alignment.End
            else -> Alignment.CenterHorizontally
        }
        mod = mod.wrapContentWidth(align = align, unbounded = true)
    }
    if (fixedSizeVertical) {
        mod = mod.wrapContentHeight(align = Alignment.Top, unbounded = true)
    }
    fun applyDecorations(m: Modifier): Modifier {
        var decorated = m
        val decorationShape = resolveTepShape(
            shapeKind = shapeKind,
            cornerRadiusDp = cornerRadiusDp,
            defaultRoundedCornerDp = if (shapeKind == "roundedRectangle") 8f else 0f,
        )
        if (!skipBoxShadow && shadowRadiusDp != null) {
            decorated = decorated.tepShadow(
                shape = decorationShape,
                color = shadowColor?.resolve(colorScheme) ?: Color.Black.copy(alpha = 0.33f),
                radius = shadowRadiusDp.dp,
                offset = DpOffset((shadowXDp ?: 0f).dp, (shadowYDp ?: 0f).dp),
            )
        }
        if (clipPathJson != null) {
            decorated = decorated.clip(TepPathShape(clipPathJson))
        } else if (shapeKind == "circle" || shapeKind == "capsule" || shapeKind == "ellipse" || cornerRadiusDp != null || isClipped) {
            decorated = decorated.clip(decorationShape)
        }
        backgroundColor?.let { bg ->
            decorated = decorated.background(bg.resolve(colorScheme))
        }
        if (glassEffect) {
            val glassShape = cornerRadiusDp?.let { RoundedCornerShape(it.dp) } ?: RoundedCornerShape(16.dp)
            if (backgroundColor == null) {
                decorated = decorated.background(colorScheme.surfaceContainerHighest.copy(alpha = 0.78f), glassShape)
            }
            if (borderColor == null) {
                decorated = decorated.border(1.dp, colorScheme.outlineVariant.copy(alpha = 0.45f), glassShape)
            }
        }
        if (borderColor != null && borderWidthDp != null && borderWidthDp > 0f) {
            decorated = decorated.border(borderWidthDp.dp, borderColor.resolve(colorScheme), decorationShape)
        }
        return decorated
    }
    fun applySemantics(m: Modifier): Modifier = when {
        accessibilityHidden -> m.clearAndSetSemantics {}
        accessibilityLabel != null || accessibilityHint != null || accessibilityValue != null || accessibilityIdentifier != null ||
            accessibilitySortPriority != null || accessibilityTraits.isNotEmpty() || accessibilityChildren == "combine" || accessibilityActions.isNotEmpty() -> {
            val describe: SemanticsPropertyReceiver.() -> Unit = {
                accessibilityLabel?.let { contentDescription = it }
                val defaultAction = accessibilityActions.indexOf("default")
                if (defaultAction >= 0) {
                    onClick(label = accessibilityHint) { onAccessibilityAction(defaultAction, false); true }
                } else {
                    accessibilityHint?.let { hint -> onClick(label = hint, action = null) }
                }
                val escape = accessibilityActions.indexOf("escape")
                if (escape >= 0) dismiss { onAccessibilityAction(escape, false); true }
                val named = accessibilityActions.withIndex().filter { it.value.startsWith("named:") }
                if (named.isNotEmpty()) {
                    customActions = named.map { (index, name) ->
                        CustomAccessibilityAction(name.removePrefix("named:")) { onAccessibilityAction(index, false); true }
                    }
                }
                val adjustable = accessibilityActions.indexOf("adjustable")
                if (adjustable >= 0) {
                    // TalkBack offers a range as adjustable, and asks for a value above or below it.
                    progressBarRangeInfo = ProgressBarRangeInfo(0.5f, 0f..1f, steps = 1)
                    // Without a value it would read the made-up range as "50 percent".
                    if (accessibilityValue == null) stateDescription = ""
                    setProgress { target -> onAccessibilityAction(adjustable, target > 0.5f); true }
                }
                val scroll = accessibilityActions.indexOf("scroll")
                if (scroll >= 0) {
                    // In the middle, so that both ways are offered.
                    verticalScrollAxisRange = ScrollAxisRange({ 0.5f }, { 1f })
                    scrollBy { _, y -> onAccessibilityAction(scroll, y > 0f); true }
                }
                accessibilityValue?.let { stateDescription = it }
                accessibilityIdentifier?.let { testTag = it }
                accessibilitySortPriority?.let { traversalIndex = -it }
                if ("header" in accessibilityTraits) heading()
                if ("selected" in accessibilityTraits) selected = true
                if ("button" in accessibilityTraits) role = Role.Button
                if ("image" in accessibilityTraits) role = Role.Image
            }
            if (accessibilityChildren == "ignore" && accessibilityLabel != null) m.clearAndSetSemantics(describe)
            else m.semantics(mergeDescendants = accessibilityChildren == "combine", properties = describe)
        }
        else -> m
    }
    mod = when {
        paddingOutsideFixedFrame -> applySemantics(applyDecorations(mod))
        paddingInsideBackground || paddingInsideFrame -> applyPadding(applySemantics(applyDecorations(mod)))
        else -> applySemantics(applyDecorations(applyPadding(mod)))
    }
    val hasExplicitTransform = rotationDegrees != null || scaleX != null || scaleY != null || turn.rotationX != 0f || turn.rotationY != 0f
    turn.projection?.let { mod = mod.tepProjected(it) }
    if (hasExplicitTransform || shiftX != 0f || shiftY != 0f) {
        // Inside the block these names are those of the layer.
        val wide = scaleX ?: 1f
        val high = scaleY ?: 1f
        mod = mod.graphicsLayer {
            rotationZ = rotationDegrees ?: 0f
            this.rotationX = turn.rotationX
            this.rotationY = turn.rotationY
            if (anchorX != null && anchorY != null) transformOrigin = TransformOrigin(anchorX, anchorY)
            this.scaleX = wide
            this.scaleY = high
            translationX = shiftX * size.width
            translationY = shiftY * size.height
            alpha = effectiveOpacity
        }
    } else if (effectiveOpacity < 1f) {
        mod = mod.alpha(effectiveOpacity)
    }
    if (ignoredSafeEdges != 0 && !fixedSizeHorizontal && kind !in setOf("text", "label", "button", "image")) {
        mod = mod.fillMaxWidth()
    }
    if (blurRadiusDp != null && blurRadiusDp > 0.1f) {
        mod = mod.blur(blurRadiusDp.dp)
    }
    mod
}

internal fun resolveMaterialTypography(textStyle: String?, typography: Typography): TextStyle = when (textStyle) {
    "largeTitle" -> typography.displaySmall
    "title" -> typography.headlineMedium
    "title2" -> typography.headlineSmall
    "title3" -> typography.titleLarge
    "headline" -> typography.titleMedium
    "subheadline" -> typography.titleSmall
    "body" -> typography.bodyLarge
    "callout" -> typography.bodyMedium
    "footnote" -> typography.bodySmall
    "caption" -> typography.labelMedium
    "caption2" -> typography.labelSmall
    else -> typography.bodyLarge
}

internal fun resolveComposeFontWeight(weightName: String?, isBold: Boolean): FontWeight? {
    if (isBold && weightName == null) return FontWeight.Bold
    return when (weightName) {
        "ultraLight" -> FontWeight.Thin
        "thin" -> FontWeight.ExtraLight
        "light" -> FontWeight.Light
        "regular" -> FontWeight.Normal
        "medium" -> FontWeight.Medium
        "semibold" -> FontWeight.SemiBold
        "bold" -> FontWeight.Bold
        "heavy" -> FontWeight.ExtraBold
        "black" -> FontWeight.Black
        else -> if (isBold) FontWeight.Bold else null
    }
}

private fun contrastingContentColor(container: Color): Color {
    val luminance = 0.2126f * container.red + 0.7152f * container.green + 0.0722f * container.blue
    return if (luminance > 0.55f) Color.Black else Color.White
}

internal fun findHoistableToolbar(children: List<Long>, store: TepStore): Long? =
    findHoistableToolbars(children, store).firstOrNull()

internal fun findHoistableToolbars(children: List<Long>, store: TepStore, maxDepth: Int = 16): List<Long> {
    if (maxDepth <= 0) return emptyList()
    val result = mutableListOf<Long>()
    for (handle in children) {
        val node = store.nodes[handle] ?: continue
        when (node.kind) {
            "toolbar" -> {
                result.add(handle)
                val contentKids = node.children.filter { store.nodes[it]?.toolbarPlacement == null }
                result.addAll(findHoistableToolbars(contentKids, store, maxDepth - 1))
            }
            "navigationStack", "navigationSplitView", "tabView" -> continue
            "sheet", "popover", "alert", "confirmationDialog", "contextMenu" -> {
                node.children.firstOrNull()?.let { base ->
                    result.addAll(findHoistableToolbars(listOf(base), store, maxDepth - 1))
                }
            }
            "group", "searchBar", "inspector", "zStack", "vStack", "hStack" -> {
                result.addAll(findHoistableToolbars(node.children, store, maxDepth - 1))
            }
        }
    }
    return result
}

@Composable
private fun TepDialogActionButton(
    handle: Long,
    store: TepStore,
    bridge: TepEventBridge,
) {
    val childNode = store.nodes[handle]
    if (childNode == null || childNode.kind != "button") {
        TepRenderNode(handle, store, bridge)
        return
    }
    val colorScheme = MaterialTheme.colorScheme
    val contentColor = when (childNode.buttonRole) {
        "destructive" -> colorScheme.error
        "cancel" -> colorScheme.onSurfaceVariant
        else -> childNode.tintColor?.resolve(colorScheme) ?: colorScheme.primary
    }
    var mod: Modifier = Modifier
    childNode.accessibilityIdentifier?.takeIf { it.isNotEmpty() }?.let { tag ->
        mod = mod.semantics { testTag = tag }
    }
    TextButton(
        onClick = { bridge.onClick(handle) },
        enabled = !childNode.isDisabled,
        colors = ButtonDefaults.textButtonColors(contentColor = contentColor),
        modifier = mod,
    ) {
        if (childNode.children.isNotEmpty()) {
            childNode.children.forEachKeyed { grand -> TepRenderNode(grand, store, bridge) }
        } else {
            Text(childNode.title.orEmpty())
        }
    }
}

@Composable
private fun TepConfirmationChoiceRow(
    handle: Long,
    store: TepStore,
    bridge: TepEventBridge,
) {
    val childNode = store.nodes[handle]
    if (childNode == null || childNode.kind != "button") {
        Box(modifier = Modifier.fillMaxWidth()) {
            TepRenderNode(handle, store, bridge)
        }
        return
    }
    val colorScheme = MaterialTheme.colorScheme
    val textColor = when (childNode.buttonRole) {
        "destructive" -> colorScheme.error
        "cancel" -> colorScheme.onSurfaceVariant
        else -> colorScheme.onSurface
    }
    var mod: Modifier = Modifier
        .fillMaxWidth()
        .heightIn(min = 48.dp)
        .clip(MaterialTheme.shapes.small)
        .pointerHoverIcon(PointerIcon.Hand)
        .clickable(enabled = !childNode.isDisabled) { bridge.onClick(handle) }
    childNode.accessibilityIdentifier?.takeIf { it.isNotEmpty() }?.let { tag ->
        mod = mod.semantics { testTag = tag }
    }
    ListItem(
        headlineContent = {
            if (childNode.children.isNotEmpty()) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    childNode.children.forEachKeyed { grand -> TepRenderNode(grand, store, bridge) }
                }
            } else {
                Text(
                    text = childNode.title.orEmpty(),
                    color = textColor,
                    style = MaterialTheme.typography.bodyLarge,
                )
            }
        },
        leadingContent = childNode.materialIcon?.takeIf { it.isNotEmpty() }?.let { iconName ->
            {
                Icon(
                    imageVector = resolveMaterialIcon(iconName),
                    contentDescription = childNode.title,
                    tint = textColor,
                )
            }
        },
        colors = ListItemDefaults.colors(containerColor = Color.Transparent),
        modifier = mod,
    )
}

internal fun parseCanvasColor(obj: JSONObject?, colorScheme: ColorScheme): Color {
    if (obj == null) return Color.Black
    val fallback = Color(
        red = obj.optDouble("red", obj.optDouble("r", 0.0)).toFloat().coerceIn(0f, 1f),
        green = obj.optDouble("green", obj.optDouble("g", 0.0)).toFloat().coerceIn(0f, 1f),
        blue = obj.optDouble("blue", obj.optDouble("b", 0.0)).toFloat().coerceIn(0f, 1f),
        alpha = obj.optDouble("opacity", obj.optDouble("a", 1.0)).toFloat().coerceIn(0f, 1f),
    )
    val semantic = if (obj.has("semantic") && !obj.isNull("semantic")) obj.optString("semantic") else null
    return TepColor(fallback = fallback, semantic = semantic).resolve(colorScheme)
}

internal fun buildComposeCanvasPath(pathArr: JSONArray, scale: Float): Path {
    val path = Path()
    for (j in 0 until pathArr.length()) {
        val el = pathArr.optJSONObject(j) ?: continue
        el.optJSONObject("move")?.optJSONObject("to")?.let { pt ->
            path.moveTo(pt.optDouble("x").toFloat() * scale, pt.optDouble("y").toFloat() * scale)
        }
        el.optJSONObject("line")?.optJSONObject("to")?.let { pt ->
            path.lineTo(pt.optDouble("x").toFloat() * scale, pt.optDouble("y").toFloat() * scale)
        }
        el.optJSONObject("quadCurve")?.let { qc ->
            val to = qc.optJSONObject("to")
            val ctrl = qc.optJSONObject("control")
            if (to != null && ctrl != null) {
                path.quadraticTo(
                    ctrl.optDouble("x").toFloat() * scale,
                    ctrl.optDouble("y").toFloat() * scale,
                    to.optDouble("x").toFloat() * scale,
                    to.optDouble("y").toFloat() * scale,
                )
            }
        }
        el.optJSONObject("curve")?.let { c ->
            val to = c.optJSONObject("to")
            val c1 = c.optJSONObject("control1")
            val c2 = c.optJSONObject("control2")
            if (to != null && c1 != null && c2 != null) {
                path.cubicTo(
                    c1.optDouble("x").toFloat() * scale,
                    c1.optDouble("y").toFloat() * scale,
                    c2.optDouble("x").toFloat() * scale,
                    c2.optDouble("y").toFloat() * scale,
                    to.optDouble("x").toFloat() * scale,
                    to.optDouble("y").toFloat() * scale,
                )
            }
        }
        el.optJSONObject("rect")?.optJSONObject("_0")?.let { r ->
            val o = r.optJSONObject("origin")
            val s = r.optJSONObject("size")
            if (o != null && s != null) {
                val left = o.optDouble("x").toFloat() * scale
                val top = o.optDouble("y").toFloat() * scale
                val w = s.optDouble("width").toFloat() * scale
                val h = s.optDouble("height").toFloat() * scale
                path.addRect(Rect(left, top, left + w, top + h))
            }
        }
        el.optJSONObject("roundedRect")?.let { rr ->
            val r = rr.optJSONObject("_0")
            val o = r?.optJSONObject("origin")
            val s = r?.optJSONObject("size")
            if (o != null && s != null) {
                val left = o.optDouble("x").toFloat() * scale
                val top = o.optDouble("y").toFloat() * scale
                val w = s.optDouble("width").toFloat() * scale
                val h = s.optDouble("height").toFloat() * scale
                val radius = rr.optDouble("cornerRadius", 0.0).toFloat() * scale
                path.addRoundRect(RoundRect(Rect(left, top, left + w, top + h), CornerRadius(radius, radius)))
            }
        }
        el.optJSONObject("ellipse")?.optJSONObject("_0")?.let { r ->
            val o = r.optJSONObject("origin")
            val s = r.optJSONObject("size")
            if (o != null && s != null) {
                val left = o.optDouble("x").toFloat() * scale
                val top = o.optDouble("y").toFloat() * scale
                val w = s.optDouble("width").toFloat() * scale
                val h = s.optDouble("height").toFloat() * scale
                path.addOval(Rect(left, top, left + w, top + h))
            }
        }
        el.optJSONObject("arc")?.let { arc ->
            val center = arc.optJSONObject("center")
            if (center != null) {
                val cx = center.optDouble("x").toFloat() * scale
                val cy = center.optDouble("y").toFloat() * scale
                val radius = arc.optDouble("radius", 0.0).toFloat() * scale
                if (radius > 0f) {
                    val startDeg = Math.toDegrees(arc.optDouble("startAngleRadians", 0.0)).toFloat()
                    val endDeg = Math.toDegrees(arc.optDouble("endAngleRadians", 0.0)).toFloat()
                    val clockwise = arc.optBoolean("clockwise", true)
                    var sweep = endDeg - startDeg
                    if (clockwise && sweep <= 0f) sweep += 360f
                    if (!clockwise && sweep >= 0f) sweep -= 360f
                    if (kotlin.math.abs(sweep) >= 359.99f) {
                        path.addOval(Rect(cx - radius, cy - radius, cx + radius, cy + radius))
                    } else {
                        path.arcTo(
                            rect = Rect(cx - radius, cy - radius, cx + radius, cy + radius),
                            startAngleDegrees = startDeg,
                            sweepAngleDegrees = sweep,
                            forceMoveTo = false,
                        )
                    }
                }
            }
        }
        if (el.has("closeSubpath")) {
            path.close()
        }
    }
    return path
}

internal fun parseCanvasGradientStops(stopsArr: JSONArray, colorScheme: ColorScheme): Array<Pair<Float, Color>> {
    val list = mutableListOf<Pair<Float, Color>>()
    for (i in 0 until stopsArr.length()) {
        val s = stopsArr.optJSONObject(i) ?: continue
        val loc = s.optDouble("location", 0.0).toFloat().coerceIn(0f, 1f)
        val col = parseCanvasColor(s.optJSONObject("color"), colorScheme)
        list.add(loc to col)
    }
    if (list.isEmpty()) return arrayOf(0f to colorScheme.primary, 1f to colorScheme.secondary)
    if (list.size == 1) return arrayOf(0f to list[0].second, 1f to list[0].second)
    return list.toTypedArray()
}

private fun collectActionButtonHandles(rootHandle: Long, store: TepStore): List<Long> {
    val node = store.nodes[rootHandle] ?: return emptyList()
    if (node.kind == "button") return listOf(rootHandle)
    return node.children.flatMap { collectActionButtonHandles(it, store) }
}

internal fun localMillisToUtcMidnightMillis(localMillis: Long): Long {
    val local = Calendar.getInstance().apply { timeInMillis = localMillis }
    val utc = Calendar.getInstance(TimeZone.getTimeZone("UTC")).apply {
        clear()
        set(local.get(Calendar.YEAR), local.get(Calendar.MONTH), local.get(Calendar.DAY_OF_MONTH), 0, 0, 0)
    }
    return utc.timeInMillis
}

internal fun combineUtcDateWithLocalTime(utcDateMillis: Long, existingLocalMillis: Long): Long {
    val utc = Calendar.getInstance(TimeZone.getTimeZone("UTC")).apply { timeInMillis = utcDateMillis }
    val local = Calendar.getInstance().apply {
        timeInMillis = existingLocalMillis
        set(Calendar.YEAR, utc.get(Calendar.YEAR))
        set(Calendar.MONTH, utc.get(Calendar.MONTH))
        set(Calendar.DAY_OF_MONTH, utc.get(Calendar.DAY_OF_MONTH))
    }
    return local.timeInMillis
}

/** Android 9 fills a rectangle that is in another whatever the fill type, unless there is more in the path: a line without an area. */
internal fun Path.addNothing() {
    val corner = getBounds().topLeft
    moveTo(corner.x, corner.y)
    lineTo(corner.x + 1f, corner.y)
    close()
}

internal fun canvasStroke(stroke: JSONObject, scale: Float): Stroke {
    val dashArr = stroke.optJSONArray("dash")
    val ends = stroke.optJSONObject("ends")
    val dashEffect = if (dashArr != null && dashArr.length() >= 1) {
        // An odd number of lengths is used twice, as Android wants pairs of dash and gap.
        val count = dashArr.length()
        val intervals = FloatArray(if (count % 2 == 0) count else count * 2) { idx ->
            (dashArr.optDouble(idx % count, 4.0).toFloat() * scale).coerceAtLeast(0.01f)
        }
        PathEffect.dashPathEffect(intervals, (ends?.optDouble("dashPhase", 0.0) ?: 0.0).toFloat() * scale)
    } else {
        null
    }
    return Stroke(
        width = stroke.optDouble("lineWidth", 1.0).toFloat() * scale,
        miter = ends?.optDouble("miterLimit", 10.0)?.toFloat() ?: 10f,
        cap = when (ends?.optString("cap")) {
            "round" -> StrokeCap.Round
            "square" -> StrokeCap.Square
            else -> StrokeCap.Butt
        },
        join = when (ends?.optString("join")) {
            "round" -> StrokeJoin.Round
            "bevel" -> StrokeJoin.Bevel
            else -> StrokeJoin.Miter
        },
        pathEffect = dashEffect,
    )
}

/** The gradient of a text or a symbol, laid over its size. */
@Composable
private fun tepForegroundBrush(node: TepWidgetNode, colorScheme: ColorScheme): ShaderBrush? {
    val json = node.foregroundPaint ?: return null
    val density = LocalDensity.current.density
    return remember(json, colorScheme, density) {
        object : ShaderBrush() {
            override fun createShader(size: Size): Shader {
                val painted = JSONObject(json)
                val paint = painted.getJSONObject("paint")
                for (name in listOf("start", "end")) {
                    val point = paint.optJSONObject(name) ?: continue
                    point.put("x", point.optDouble("x") * size.width / density)
                    point.put("y", point.optDouble("y") * size.height / density)
                }
                if (painted.optBoolean("isElliptical")) {
                    paint.put("radius", paint.optDouble("radius") * size.width / density)
                    paint.put("yScale", (size.height / size.width.coerceAtLeast(0.001f)).toDouble())
                }
                return (canvasBrush(paint, density, colorScheme) as ShaderBrush).createShader(size)
            }
        }
    }
}

/** Paints over what is drawn inside, and only there. */
private fun Modifier.paintedOver(brush: Brush?): Modifier = if (brush == null) this else
    graphicsLayer(compositingStrategy = CompositingStrategy.Offscreen).drawWithContent {
        drawContent()
        drawRect(brush, blendMode = BlendMode.SrcIn)
    }

/** A `CanvasMesh` of Swift. */
internal fun DrawScope.drawMesh(mesh: JSONObject, scale: Float, colorScheme: ColorScheme) {
    val columns = mesh.optInt("columns")
    val rows = mesh.optInt("rows")
    val steps = mesh.optInt("steps").coerceAtLeast(1)
    val isSmooth = mesh.optBoolean("isSmooth")
    val given = mesh.optJSONArray("colors") ?: return
    val corners = mesh.optJSONArray("corners") ?: return
    val across = (columns - 1) * steps + 1
    val down = (rows - 1) * steps + 1
    if (columns < 2 || rows < 2 || given.length() < columns * rows || corners.length() < across * down * 2) return
    val colors = List(given.length()) { parseCanvasColor(given.optJSONObject(it), colorScheme) }
    val places = FloatArray(across * down * 2) { corners.optDouble(it).toFloat() * scale }
    fun part(index: Int): Float = ((index % steps).toFloat() / steps).let { if (isSmooth) it * it * (3 - 2 * it) else it }
    fun mix(a: Color, b: Color, part: Float) = Color(
        a.red + (b.red - a.red) * part, a.green + (b.green - a.green) * part, a.blue + (b.blue - a.blue) * part, a.alpha + (b.alpha - a.alpha) * part,
    )
    // As many as there are numbers in `places`: older systems ask for that.
    val mixed = IntArray(places.size)
    for (y in 0 until down) for (x in 0 until across) {
        val c0 = x / steps
        val c1 = (c0 + 1).coerceAtMost(columns - 1)
        val r0 = y / steps * columns
        val r1 = (y / steps + 1).coerceAtMost(rows - 1) * columns
        mixed[y * across + x] = mix(mix(colors[r0 + c0], colors[r0 + c1], part(x)), mix(colors[r1 + c0], colors[r1 + c1], part(x)), part(y)).toArgb()
    }
    val canvas = drawContext.canvas.nativeCanvas
    val paint = android.graphics.Paint()
    if (Build.VERSION.SDK_INT >= 29) {
        val triangles = ShortArray((across - 1) * (down - 1) * 6)
        var next = 0
        for (y in 0 until down - 1) for (x in 0 until across - 1) {
            val at = y * across + x
            for (corner in intArrayOf(at, at + 1, at + across, at + 1, at + across + 1, at + across)) triangles[next++] = corner.toShort()
        }
        canvas.drawVertices(
            android.graphics.Canvas.VertexMode.TRIANGLES, places.size, places, 0, null, 0, mixed, 0, triangles, 0, triangles.size, paint,
        )
        return
    }
    // The graphics processor draws no vertices there: cells of one color.
    val path = android.graphics.Path()
    for (y in 0 until down - 1) for (x in 0 until across - 1) {
        val at = y * across + x
        path.rewind()
        for ((index, corner) in intArrayOf(at, at + 1, at + across + 1, at + across).withIndex()) {
            if (index == 0) path.moveTo(places[corner * 2], places[corner * 2 + 1]) else path.lineTo(places[corner * 2], places[corner * 2 + 1])
        }
        paint.color = mixed[at]
        canvas.drawPath(path, paint)
    }
}

/** A `CanvasPaint` of Swift. */
internal fun canvasBrush(paint: JSONObject, scale: Float, colorScheme: ColorScheme): Brush {
    val stops = parseCanvasGradientStops(paint.optJSONArray("stops") ?: JSONArray(), colorScheme)
    val first = stops.firstOrNull()?.second ?: Color.Transparent
    if (stops.size < 2) return SolidColor(first)
    fun point(name: String): Offset {
        val at = paint.optJSONObject(name)
        return Offset((at?.optDouble("x") ?: 0.0).toFloat() * scale, (at?.optDouble("y") ?: 0.0).toFloat() * scale)
    }
    val start = point("start")
    val colors = stops.map { it.second }
    val places = stops.map { it.first }
    return when (paint.optString("kind")) {
        "linear" -> Brush.linearGradient(colorStops = stops, start = start, end = point("end"))
        "radial" -> object : ShaderBrush() {
            override fun createShader(size: Size): Shader =
                RadialGradientShader(start, (paint.optDouble("radius").toFloat() * scale).coerceAtLeast(0.01f), colors, places).apply {
                    setLocalMatrix(android.graphics.Matrix().apply { setScale(1f, paint.optDouble("yScale", 1.0).toFloat(), start.x, start.y) })
                }
        }
        "angular" -> object : ShaderBrush() {
            override fun createShader(size: Size): Shader = SweepGradientShader(start, colors, places).apply {
                setLocalMatrix(android.graphics.Matrix().apply { setRotate(Math.toDegrees(paint.optDouble("angle")).toFloat(), start.x, start.y) })
            }
        }
        else -> SolidColor(first)
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun TepDatePickerNode(
    handle: Long,
    node: TepWidgetNode,
    bridge: TepEventBridge,
    modifier: Modifier = Modifier,
) {
    var showDateDialog by remember { mutableStateOf(false) }
    var showTimeDialog by remember { mutableStateOf(false) }
    val millis = if (node.doubleValue > 0.0) (node.doubleValue * 1000.0).toLong() else System.currentTimeMillis()
    val showDate = node.options.isEmpty() || node.options.contains("date")
    val showTime = node.options.contains("hourAndMinute")
    val formattedDate = remember(millis) { DateFormat.getDateInstance(DateFormat.MEDIUM).format(Date(millis)) }
    val formattedTime = remember(millis) { DateFormat.getTimeInstance(DateFormat.SHORT).format(Date(millis)) }
    Row(
        modifier = (if (node.title.isNullOrEmpty()) modifier else modifier.fillMaxWidth()).heightIn(min = 48.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.SpaceBetween,
    ) {
        if (!node.title.isNullOrEmpty()) Text(node.title, modifier = Modifier.weight(1f, fill = false))
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            if (showDate) {
                OutlinedButton(onClick = { showDateDialog = true }, enabled = !node.isDisabled) {
                    Text(formattedDate)
                }
            }
            if (showTime) {
                OutlinedButton(onClick = { showTimeDialog = true }, enabled = !node.isDisabled) {
                    Text(formattedTime)
                }
            }
        }
    }
    if (showDateDialog) {
        val initialUtcMillis = remember(millis) { localMillisToUtcMidnightMillis(millis) }
        val minUtcMillis = if (node.hasRangeUpper) localMillisToUtcMidnightMillis((node.rangeLower * 1000.0).toLong()) else null
        val maxUtcMillis = if (node.hasRangeUpper) localMillisToUtcMidnightMillis((node.rangeUpper * 1000.0).toLong()) else null
        val datePickerState = rememberDatePickerState(
            initialSelectedDateMillis = initialUtcMillis,
            selectableDates = object : SelectableDates {
                override fun isSelectableDate(utcTimeMillis: Long): Boolean {
                    if (minUtcMillis != null && utcTimeMillis < minUtcMillis) return false
                    if (maxUtcMillis != null && utcTimeMillis > maxUtcMillis) return false
                    return true
                }
            },
        )
        DatePickerDialog(
            onDismissRequest = { showDateDialog = false },
            confirmButton = {
                TextButton(onClick = {
                    showDateDialog = false
                    datePickerState.selectedDateMillis?.let { selectedUtcMs ->
                        val combinedLocalMs = combineUtcDateWithLocalTime(selectedUtcMs, millis)
                        bridge.onDoubleChanged(handle, combinedLocalMs / 1000.0)
                    }
                }) { Text("OK") }
            },
            dismissButton = {
                TextButton(onClick = { showDateDialog = false }) { Text("Cancel") }
            },
        ) {
            DatePicker(state = datePickerState)
        }
    }
    if (showTimeDialog) {
        val localCal = remember(millis) { Calendar.getInstance().apply { timeInMillis = millis } }
        val timePickerState = rememberTimePickerState(
            initialHour = localCal.get(Calendar.HOUR_OF_DAY),
            initialMinute = localCal.get(Calendar.MINUTE),
        )
        AlertDialog(
            onDismissRequest = { showTimeDialog = false },
            title = { Text(node.title.orEmpty().ifEmpty { "Select Time" }) },
            text = { TimePicker(state = timePickerState) },
            confirmButton = {
                TextButton(onClick = {
                    showTimeDialog = false
                    val updated = Calendar.getInstance().apply {
                        timeInMillis = millis
                        set(Calendar.HOUR_OF_DAY, timePickerState.hour)
                        set(Calendar.MINUTE, timePickerState.minute)
                        set(Calendar.SECOND, 0)
                    }
                    bridge.onDoubleChanged(handle, updated.timeInMillis / 1000.0)
                }) { Text("OK") }
            },
            dismissButton = {
                TextButton(onClick = { showTimeDialog = false }) { Text("Cancel") }
            },
        )
    }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun TepColorPickerNode(
    handle: Long,
    node: TepWidgetNode,
    colorScheme: ColorScheme,
    bridge: TepEventBridge,
    modifier: Modifier = Modifier,
) {
    var showDialog by remember { mutableStateOf(false) }
    val currentColor = node.fillColor?.resolve(colorScheme) ?: Color(0xFF3B82F6)
    val supportsOpacity = node.isOn
    val palette = listOf(
        Color(0xFFEF4444), Color(0xFFF97316), Color(0xFFEAB308), Color(0xFF84CC16),
        Color(0xFF22C55E), Color(0xFF14B8A6), Color(0xFF06B6D4), Color(0xFF3B82F6),
        Color(0xFF6366F1), Color(0xFFA855F7), Color(0xFFEC4899), Color(0xFF64748B),
    )
    ListItem(
        headlineContent = { Text(node.title.orEmpty()) },
        trailingContent = {
            Box(
                modifier = Modifier
                    .size(32.dp)
                    .clip(CircleShape)
                    .background(currentColor)
                    .border(1.5.dp, colorScheme.outline, CircleShape),
            )
        },
        colors = ListItemDefaults.colors(containerColor = Color.Transparent),
        modifier = modifier
            .fillMaxWidth()
            .heightIn(min = 48.dp)
            .clip(MaterialTheme.shapes.small)
            .pointerHoverIcon(PointerIcon.Hand)
            .clickable(enabled = !node.isDisabled) { showDialog = true },
    )
    if (showDialog) {
        var draftRgb by remember(currentColor) { mutableStateOf(currentColor.copy(alpha = 1f)) }
        var draftAlpha by remember(currentColor) { mutableFloatStateOf(if (supportsOpacity) currentColor.alpha else 1f) }
        AlertDialog(
            onDismissRequest = { showDialog = false },
            title = { Text(node.title.orEmpty().ifEmpty { "Select Color" }) },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    FlowRow(
                        horizontalArrangement = Arrangement.spacedBy(8.dp),
                        verticalArrangement = Arrangement.spacedBy(8.dp),
                    ) {
                        palette.forEach { swatch ->
                            val isChosen = kotlin.math.abs(draftRgb.red - swatch.red) < 0.04f &&
                                kotlin.math.abs(draftRgb.green - swatch.green) < 0.04f &&
                                kotlin.math.abs(draftRgb.blue - swatch.blue) < 0.04f
                            Box(
                                modifier = Modifier
                                    .size(48.dp)
                                    .clip(CircleShape)
                                    .pointerHoverIcon(PointerIcon.Hand)
                                    .clickable { draftRgb = swatch },
                                contentAlignment = Alignment.Center,
                            ) {
                                Box(
                                    modifier = Modifier
                                        .size(36.dp)
                                        .clip(CircleShape)
                                        .background(swatch)
                                        .border(
                                            width = if (isChosen) 2.dp else 1.dp,
                                            color = if (isChosen) colorScheme.primary else colorScheme.outlineVariant,
                                            shape = CircleShape,
                                        ),
                                    contentAlignment = Alignment.Center,
                                ) {
                                    if (isChosen) {
                                        Icon(
                                            imageVector = Icons.Rounded.Check,
                                            contentDescription = "Selected",
                                            tint = contrastingContentColor(swatch),
                                            modifier = Modifier.size(18.dp),
                                        )
                                    }
                                }
                            }
                        }
                    }
                    if (supportsOpacity) {
                        Column {
                            Text(
                                text = "Opacity ${(draftAlpha * 100).toInt()}%",
                                style = MaterialTheme.typography.labelMedium,
                                color = colorScheme.onSurfaceVariant,
                            )
                            Slider(
                                value = draftAlpha,
                                onValueChange = { draftAlpha = it },
                                valueRange = 0f..1f,
                            )
                        }
                    }
                }
            },
            confirmButton = {
                TextButton(onClick = {
                    showDialog = false
                    val a = ((if (supportsOpacity) draftAlpha else 1f) * 255f).toInt().coerceIn(0, 255)
                    val r = (draftRgb.red * 255f).toInt().coerceIn(0, 255)
                    val g = (draftRgb.green * 255f).toInt().coerceIn(0, 255)
                    val b = (draftRgb.blue * 255f).toInt().coerceIn(0, 255)
                    val hex = String.format(Locale.US, "#%02X%02X%02X%02X", a, r, g, b)
                    bridge.onTextChanged(handle, hex)
                }) { Text("OK") }
            },
            dismissButton = {
                TextButton(onClick = { showDialog = false }) { Text("Cancel") }
            },
        )
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun TepSwipeActionsNode(
    node: TepWidgetNode,
    store: TepStore,
    bridge: TepEventBridge,
    colorScheme: ColorScheme,
    modifier: Modifier = Modifier,
) {
    val baseChild = node.children.getOrNull(0)
    val actionsChild = node.children.getOrNull(1)
    val isLeading = node.subtitle == "leading"
    val hoverSource = remember { MutableInteractionSource() }
    val isHovered by hoverSource.collectIsHoveredAsState()
    val hasActions = actionsChild != null || node.fillsWhenOpened
    val waiting by rememberUpdatedState(node.takeIf { it.fillsWhenOpened }?.handle)
    LaunchedEffect(isHovered) { if (isHovered) waiting?.let { bridge.onBoolChanged(it, true) } }
    val actionButtons = remember(actionsChild, store.nodes.size) {
        actionsChild?.let { collectActionButtonHandles(it, store) }.orEmpty()
    }
    // The state keeps the first closure that it gets, from before the buttons were there.
    val buttons by rememberUpdatedState(actionButtons)
    // It can ask more than once about the same swipe.
    val hasActed = remember { booleanArrayOf(false) }
    val dismissState = rememberSwipeToDismissBoxState(
        confirmValueChange = { value ->
            val triggered = (isLeading && value == SwipeToDismissBoxValue.StartToEnd) ||
                (!isLeading && value == SwipeToDismissBoxValue.EndToStart)
            if (triggered) {
                if (!hasActed[0]) buttons.firstOrNull()?.let { hasActed[0] = true; bridge.onClick(it) }
            }
            false
        },
    )
    SwipeToDismissBox(
        state = dismissState,
        enableDismissFromStartToEnd = isLeading && hasActions,
        enableDismissFromEndToStart = !isLeading && hasActions,
        modifier = modifier
            .fillMaxWidth()
            .pointerInput(Unit) {
                // Before the row moves.
                awaitEachGesture {
                    awaitFirstDown(requireUnconsumed = false, pass = PointerEventPass.Initial)
                    hasActed[0] = false
                    waiting?.let { bridge.onBoolChanged(it, true) }
                }
            }
            .hoverable(hoverSource),
        backgroundContent = {
            val primaryBtn = actionButtons.firstOrNull()?.let { store.nodes[it] }
            val bgColor = if (primaryBtn?.buttonRole == "destructive") {
                colorScheme.errorContainer
            } else {
                colorScheme.secondaryContainer
            }
            Row(
                modifier = Modifier
                    .fillMaxSize()
                    .clip(MaterialTheme.shapes.small)
                    .background(bgColor)
                    .padding(horizontal = 16.dp),
                horizontalArrangement = if (isLeading) Arrangement.Start else Arrangement.End,
                verticalAlignment = Alignment.CenterVertically,
            ) {
                if (actionsChild != null) {
                    CompositionLocalProvider(LocalTepInToolbar provides true) {
                        TepRenderNode(actionsChild, store, bridge)
                    }
                }
            }
        },
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .background(colorScheme.surface),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            if (baseChild != null) {
                Box(modifier = Modifier.weight(1f)) {
                    TepRenderNode(baseChild, store, bridge)
                }
            }
            if (isHovered && actionsChild != null) {
                CompositionLocalProvider(LocalTepInToolbar provides true) {
                    TepRenderNode(actionsChild, store, bridge)
                }
            }
        }
    }
}

internal fun filterAlertActionChildren(node: TepWidgetNode, store: TepStore): List<Long> {
    val msg = node.alertMessage
    return node.children.drop(1).filter { childHandle ->
        val childNode = store.nodes[childHandle]
        !(msg != null && childNode?.kind == "text" && childNode.text == msg)
    }
}

internal data class ToolbarPartitions(
    val leading: List<Long>,
    val principal: List<Long>,
    val trailing: List<Long>,
    val bottom: List<Long>,
    val content: List<Long>,
    val titleMenu: List<Long> = emptyList(),
)

internal fun partitionToolbarChildren(children: List<Long>, store: TepStore): ToolbarPartitions {
    val leading = mutableListOf<Long>()
    val principal = mutableListOf<Long>()
    val trailing = mutableListOf<Long>()
    val bottom = mutableListOf<Long>()
    val content = mutableListOf<Long>()
    val titleMenu = mutableListOf<Long>()
    for (handle in children) {
        val placement = store.nodes[handle]?.toolbarPlacement
        if (placement == null) {
            content.add(handle)
        } else {
            when (placement) {
                "navigation", "navigationBarLeading", "cancellationAction" -> leading.add(handle)
                "principal" -> principal.add(handle)
                "titleMenu" -> titleMenu.add(handle)
                "bottomBar", "status" -> bottom.add(handle)
                "keyboard" -> Unit // Hidden unless an on-screen keyboard toolbar is active
                else -> trailing.add(handle)
            }
        }
    }
    return ToolbarPartitions(leading, principal, trailing, bottom, content, titleMenu)
}

/** The `GridItem` of a column; one that adapts makes them all. */
private fun tepTrack(specs: List<String>, column: Int, columns: Int): String? =
    if (specs.size == columns) specs[column] else specs.singleOrNull()

/** For the stack around a section; null for others. */
@Composable
private fun tepSectionEnds(node: TepWidgetNode, store: TepStore): TepSectionEnds? {
    if (node.sectionPart != "section") return null
    val ends = remember { TepSectionEnds() }
    if (node.children.none { store.nodes[it]?.sectionPart?.endsWith("eader") == true }) ends.header = 0
    if (node.children.none { store.nodes[it]?.sectionPart?.endsWith("ooter") == true }) ends.footer = 0
    return ends
}

private fun RowScope.tepTrackWidth(specs: List<String>, column: Int, columns: Int): Modifier {
    val fixed = tepTrack(specs, column, columns)?.takeIf { it.startsWith("fixed:") }
    val width = fixed?.removePrefix("fixed:")?.substringBefore('@')?.toFloatOrNull() ?: return Modifier.weight(1f)
    return Modifier.width(width.dp)
}

private fun tepCellPlace(specs: List<String>, column: Int, columns: Int): Alignment.Vertical =
    when (tepTrack(specs, column, columns)?.substringAfter(',', "")) {
        "top" -> Alignment.Top
        "bottom" -> Alignment.Bottom
        else -> Alignment.CenterVertically
    }

/** Where a cell is in its room: in the middle, unless its `GridItem` says otherwise. */
internal fun tepCellAlignment(specs: List<String>, column: Int, columns: Int): Alignment {
    val names = tepTrack(specs, column, columns)?.substringAfter('@', "")?.split(',')?.takeIf { it.size == 2 } ?: return Alignment.Center
    return resolveFrameAlignment(names[0], names[1])
}

/** The rows of a vertical grid, or the columns of a horizontal one. A section has one of its own. */
internal fun tepGridLines(children: List<Long>, tracks: Int, store: TepStore): List<List<Long>> {
    val lines = mutableListOf<MutableList<Long>>()
    var isOpen = false
    for (child in children) {
        val isSection = store.nodes[child]?.sectionPart == "section"
        if (isSection || !isOpen || lines.last().size >= tracks) lines.add(mutableListOf())
        lines.last().add(child)
        isOpen = !isSection
    }
    return lines
}

internal fun computeLazyGridColumnCount(
    specs: List<String>,
    fallbackCount: Int?,
    availableWidthDp: Float,
    spacingDp: Float,
): Int {
    if (specs.isEmpty()) return (fallbackCount ?: 2).coerceAtLeast(1)
    if (specs.size == 1 && specs[0].startsWith("adaptive:")) {
        val minWidth = specs[0].substringBefore("@").split(":").getOrNull(1)?.toFloatOrNull() ?: 80f
        if (availableWidthDp.isFinite() && availableWidthDp > 0f && minWidth > 0f) {
            return ((availableWidthDp + spacingDp) / (minWidth + spacingDp)).toInt().coerceAtLeast(1)
        }
    }
    return specs.size.coerceAtLeast(1)
}

internal fun resolveNavigationTitle(node: TepWidgetNode, store: TepStore, maxDepth: Int = 12): String? {
    if (node.opacity <= 0.001f) return null
    if (!node.navigationTitle.isNullOrEmpty()) return node.navigationTitle
    if (maxDepth <= 0) return null
    val presentationKinds = setOf("sheet", "popover", "alert", "confirmationDialog", "contextMenu")
    val childrenToCheck = if (node.kind in presentationKinds) {
        listOfNotNull(node.children.firstOrNull())
    } else {
        node.children
    }
    for (childHandle in childrenToCheck) {
        val child = store.nodes[childHandle] ?: continue
        if (child.opacity <= 0.001f) continue
        if (!child.navigationTitle.isNullOrEmpty()) return child.navigationTitle
        if (child.kind in setOf("toolbar", "searchBar", "group", "vStack", "zStack") || child.kind in presentationKinds) {
            val nested = resolveNavigationTitle(child, store, maxDepth - 1)
            if (!nested.isNullOrEmpty()) return nested
        }
    }
    return null
}

internal data class CommandMenuHostPartitions(
    val menus: List<Long>,
    val content: List<Long>,
)

internal fun partitionCommandMenuHostChildren(
    children: List<Long>,
    store: TepStore,
): CommandMenuHostPartitions {
    val menus = mutableListOf<Long>()
    val content = mutableListOf<Long>()
    for (handle in children) {
        if (store.nodes[handle]?.commandMenuRole == "menu") {
            menus.add(handle)
        } else {
            content.add(handle)
        }
    }
    return CommandMenuHostPartitions(menus = menus, content = content)
}

internal fun formatShortcutHint(key: String?, modifiers: List<String>): String? {
    if (key.isNullOrEmpty()) return null
    val formattedKey = when (val name = tepShortcutKeyName(key)) {
        "return" -> "Enter"
        "escape" -> "Esc"
        "delete" -> "Backspace"
        "deleteforward" -> "Del"
        "space" -> "Space"
        "tab" -> "Tab"
        "uparrow" -> "↑"
        "downarrow" -> "↓"
        "leftarrow" -> "←"
        "rightarrow" -> "→"
        "pageup" -> "Page Up"
        "pagedown" -> "Page Down"
        else -> name.replaceFirstChar { it.uppercase() }
    }
    return (modifiers + formattedKey).joinToString("+")
}

internal fun computeSliderSteps(
    rangeLower: Double,
    rangeUpper: Double,
    stepValue: Double?,
): Int {
    if (stepValue == null || stepValue <= 0.0) return 0
    val span = rangeUpper - rangeLower
    if (span <= stepValue) return 0
    return kotlin.math.round(span / stepValue).toInt().minus(1).coerceIn(0, 1000)
}

internal fun buildGradientColorStops(
    stops: List<TepGradientStop>,
    colorScheme: ColorScheme,
    startFraction: Float = 0f,
): Array<Pair<Float, Color>> {
    if (stops.isEmpty()) {
        return arrayOf(0f to Color.Transparent, 1f to Color.Transparent)
    }
    if (stops.size == 1) {
        val c = stops[0].color.resolve(colorScheme)
        return arrayOf(0f to c, 1f to c)
    }
    val mapped = stops.map { stop ->
        val loc = (startFraction + stop.location.coerceIn(0f, 1f) * (1f - startFraction)).coerceIn(0f, 1f)
        loc to stop.color.resolve(colorScheme)
    }
    return mapped.toTypedArray()
}

internal fun parseAnimationDurationMs(animationName: String?): Int {
    if (animationName.isNullOrBlank()) return 0
    val regex = Regex("""(?:duration:\s*|\()([0-9]+(?:\.[0-9]+)?)""")
    val match = regex.find(animationName)
    if (match != null) {
        val sec = match.groupValues[1].toDoubleOrNull()
        if (sec != null && sec > 0.0) {
            return (sec * 1000.0).toInt().coerceAtLeast(50)
        }
    }
    return if (animationName.contains("spring", ignoreCase = true)) 500 else 350
}

internal fun resolveFrameAlignment(horizontal: String?, vertical: String?): Alignment = when (vertical) {
    "top" -> when (horizontal) {
        "leading" -> Alignment.TopStart
        "trailing" -> Alignment.TopEnd
        else -> Alignment.TopCenter
    }
    "bottom" -> when (horizontal) {
        "leading" -> Alignment.BottomStart
        "trailing" -> Alignment.BottomEnd
        else -> Alignment.BottomCenter
    }
    else -> when (horizontal) {
        "leading" -> Alignment.CenterStart
        "trailing" -> Alignment.CenterEnd
        else -> Alignment.Center
    }
}

@Composable
private fun TepCommandMenuBarItem(
    handle: Long,
    store: TepStore,
    bridge: TepEventBridge,
) {
    val node = store.nodes[handle] ?: return
    var expanded by remember(handle) { mutableStateOf(false) }
    val title = node.title?.takeIf { it.isNotEmpty() } ?: "Menu"
    Box {
        TextButton(
            onClick = { expanded = true },
            enabled = !node.isDisabled,
            contentPadding = PaddingValues(horizontal = 12.dp, vertical = 6.dp),
        ) {
            Text(
                text = title,
                style = MaterialTheme.typography.labelLarge,
                color = MaterialTheme.colorScheme.onSurface,
            )
        }
        DropdownMenu(
            expanded = expanded,
            onDismissRequest = { expanded = false },
            tonalElevation = 2.dp,
            shadowElevation = 2.dp,
            border = BorderStroke(1.dp, MaterialTheme.colorScheme.outlineVariant),
        ) {
            TepMenuItems(
                itemHandles = node.children,
                store = store,
                bridge = bridge,
                onDismiss = { expanded = false },
            )
        }
    }
}

@Composable
private fun ColumnScope.TepMenuItems(
    itemHandles: List<Long>,
    store: TepStore,
    bridge: TepEventBridge,
    onDismiss: () -> Unit,
    indentDp: Int = 0,
) {
    itemHandles.forEachIndexed { index, itemHandle ->
        val itemNode = store.nodes[itemHandle] ?: return@forEachIndexed
        when (itemNode.kind) {
            "divider" -> HorizontalDivider(modifier = Modifier.padding(vertical = 4.dp))

            "section" -> {
                if (index > 0 && store.nodes[itemHandles[index - 1]]?.kind != "divider") {
                    HorizontalDivider(modifier = Modifier.padding(vertical = 4.dp))
                }
                itemNode.title?.takeIf { it.isNotEmpty() }?.let { header ->
                    DropdownMenuItem(
                        text = {
                            Text(
                                text = header,
                                style = MaterialTheme.typography.labelSmall,
                                color = MaterialTheme.colorScheme.onSurfaceVariant,
                                modifier = Modifier.padding(start = indentDp.dp),
                            )
                        },
                        enabled = false,
                        onClick = {},
                    )
                }
                TepMenuItems(
                    itemHandles = itemNode.children,
                    store = store,
                    bridge = bridge,
                    onDismiss = onDismiss,
                    indentDp = indentDp,
                )
                val nextKind = itemHandles.getOrNull(index + 1)?.let { store.nodes[it]?.kind }
                if (nextKind != null && nextKind != "section" && nextKind != "divider") {
                    HorizontalDivider(modifier = Modifier.padding(vertical = 4.dp))
                }
            }

            "group", "vStack", "hStack" -> {
                TepMenuItems(
                    itemHandles = itemNode.children,
                    store = store,
                    bridge = bridge,
                    onDismiss = onDismiss,
                    indentDp = indentDp,
                )
            }

            "toggle" -> {
                val shortcut = formatShortcutHint(itemNode.acceleratorKey, itemNode.acceleratorModifiers)
                DropdownMenuItem(
                    text = {
                        Text(
                            text = itemNode.title ?: itemNode.text.orEmpty(),
                            modifier = Modifier.padding(start = indentDp.dp),
                        )
                    },
                    leadingIcon = {
                        if (itemNode.isOn) {
                            Icon(Icons.Rounded.Check, contentDescription = "Checked")
                        }
                    },
                    trailingIcon = shortcut?.let { hint ->
                        {
                            Text(
                                text = hint,
                                style = MaterialTheme.typography.labelSmall,
                                color = MaterialTheme.colorScheme.onSurfaceVariant,
                            )
                        }
                    },
                    enabled = !itemNode.isDisabled,
                    onClick = {
                        onDismiss()
                        bridge.onBoolChanged(itemHandle, !itemNode.isOn)
                    },
                )
            }

            "menu" -> {
                var subExpanded by remember(itemHandle) { mutableStateOf(false) }
                val hasCustomSubLabel = itemNode.title.isNullOrEmpty() && itemNode.children.size >= 2
                val subTitle = itemNode.title?.takeIf { it.isNotEmpty() }
                    ?: (if (hasCustomSubLabel) extractMenuLabelText(itemNode.children.last(), store) else null)?.takeIf { it.isNotEmpty() }
                    ?: "More"
                val subIconName = itemNode.materialIcon?.takeIf { it.isNotEmpty() }
                    ?: (if (hasCustomSubLabel) extractMenuLabelIcon(itemNode.children.last(), store) else null)
                val subChildren = if (hasCustomSubLabel) itemNode.children.dropLast(1) else itemNode.children
                DropdownMenuItem(
                    text = {
                        Text(
                            text = subTitle,
                            modifier = Modifier.padding(start = indentDp.dp),
                        )
                    },
                    leadingIcon = subIconName?.let { iconName ->
                        {
                            Icon(
                                imageVector = resolveMaterialIcon(iconName),
                                contentDescription = subTitle,
                            )
                        }
                    },
                    trailingIcon = {
                        Icon(
                            imageVector = if (subExpanded) Icons.Rounded.ExpandMore else Icons.Rounded.ChevronRight,
                            contentDescription = if (subExpanded) "Collapse submenu" else "Expand submenu",
                        )
                    },
                    enabled = !itemNode.isDisabled,
                    onClick = { subExpanded = !subExpanded },
                )
                if (subExpanded) {
                    TepMenuItems(
                        itemHandles = subChildren,
                        store = store,
                        bridge = bridge,
                        onDismiss = onDismiss,
                        indentDp = indentDp + 16,
                    )
                }
            }

            "text" -> {
                DropdownMenuItem(
                    text = {
                        Text(
                            text = itemNode.text.orEmpty(),
                            style = MaterialTheme.typography.labelMedium,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                            modifier = Modifier.padding(start = indentDp.dp),
                        )
                    },
                    enabled = false,
                    onClick = {},
                )
            }

            else -> {
                val isDestructive = itemNode.buttonRole == "destructive"
                val shortcut = formatShortcutHint(itemNode.acceleratorKey, itemNode.acceleratorModifiers)
                val label = extractMenuLabelText(itemHandle, store).orEmpty()
                val leadingIconName = itemNode.materialIcon?.takeIf { it.isNotEmpty() }
                    ?: extractMenuLabelIcon(itemHandle, store)
                DropdownMenuItem(
                    text = {
                        Text(
                            text = label,
                            color = if (isDestructive) MaterialTheme.colorScheme.error else Color.Unspecified,
                            modifier = Modifier.padding(start = indentDp.dp),
                        )
                    },
                    leadingIcon = leadingIconName?.let { iconName ->
                        {
                            Icon(
                                imageVector = resolveMaterialIcon(iconName),
                                contentDescription = label,
                                tint = if (isDestructive) MaterialTheme.colorScheme.error else LocalContentColor.current,
                            )
                        }
                    },
                    trailingIcon = shortcut?.let { hint ->
                        {
                            Text(
                                text = hint,
                                style = MaterialTheme.typography.labelSmall,
                                color = MaterialTheme.colorScheme.onSurfaceVariant,
                            )
                        }
                    },
                    enabled = !itemNode.isDisabled,
                    onClick = {
                        onDismiss()
                        bridge.onClick(itemHandle)
                    },
                )
            }
        }
    }
}

/** As large as fits, in the middle. Compose's CircleShape is a pill unless the view is square. */
private val TepCircleShape = GenericShape { size, _ ->
    addOval(androidx.compose.ui.geometry.Rect(Offset(size.width / 2, size.height / 2), size.minDimension / 2))
}

private val TepEllipseShape = GenericShape { size, _ ->
    addOval(androidx.compose.ui.geometry.Rect(0f, 0f, size.width, size.height))
}

internal fun resolveTepKeyboardOptions(
    keyboardType: String?,
    autocapitalization: String?,
    isMultiline: Boolean = false,
    autocorrectionDisabled: Boolean = false,
): KeyboardOptions {
    val kbType = when (keyboardType) {
        "numberPad", "asciiCapableNumberPad" -> KeyboardType.Number
        "decimalPad" -> KeyboardType.Decimal
        "emailAddress" -> KeyboardType.Email
        "URL", "webSearch" -> KeyboardType.Uri
        "phonePad", "namePhonePad" -> KeyboardType.Phone
        "asciiCapable" -> KeyboardType.Ascii
        else -> KeyboardType.Text
    }
    val cap = when (autocapitalization) {
        "never" -> KeyboardCapitalization.None
        "words" -> KeyboardCapitalization.Words
        "sentences" -> KeyboardCapitalization.Sentences
        "characters" -> KeyboardCapitalization.Characters
        else -> KeyboardCapitalization.Unspecified
    }
    return KeyboardOptions(
        capitalization = cap,
        autoCorrectEnabled = if (autocorrectionDisabled) false else null,
        keyboardType = kbType,
        imeAction = if (isMultiline) ImeAction.Default else ImeAction.Done,
    )
}

/** An outline in points from the top left corner. */
internal data class TepPathShape(private val json: String) : androidx.compose.ui.graphics.Shape {
    private val elements by lazy(LazyThreadSafetyMode.NONE) { runCatching { JSONArray(json) }.getOrDefault(JSONArray()) }

    override fun createOutline(size: Size, layoutDirection: LayoutDirection, density: androidx.compose.ui.unit.Density): androidx.compose.ui.graphics.Outline =
        androidx.compose.ui.graphics.Outline.Generic(buildComposeCanvasPath(elements, density.density))
}

internal fun resolveTepShape(
    shapeKind: String?,
    cornerRadiusDp: Float?,
    defaultRoundedCornerDp: Float = 0f,
): androidx.compose.ui.graphics.Shape = when (shapeKind) {
    "circle" -> TepCircleShape
    "capsule" -> CircleShape
    "ellipse" -> TepEllipseShape
    "roundedRectangle" -> RoundedCornerShape((cornerRadiusDp ?: defaultRoundedCornerDp).dp)
    "rectangle" -> RectangleShape
    else -> if (cornerRadiusDp != null && cornerRadiusDp > 0f) {
        RoundedCornerShape(cornerRadiusDp.dp)
    } else {
        RoundedCornerShape(defaultRoundedCornerDp.dp)
    }
}

/** A window of its own for a renderer in Swift, such as TepWebGPU's `GPUView`. */
@Composable
private fun TepSurface(content: Long) = key(content) {
    AndroidView(factory = { context ->
        SurfaceView(context).apply {
            holder.addCallback(object : SurfaceHolder.Callback {
                private var surface = 0L

                override fun surfaceCreated(holder: SurfaceHolder) {
                    surface = TepJniBridge.startSurface(content, holder.surface)
                }

                override fun surfaceChanged(holder: SurfaceHolder, format: Int, width: Int, height: Int) {
                    TepJniBridge.resizeSurface(surface)
                }

                override fun surfaceDestroyed(holder: SurfaceHolder) {
                    TepJniBridge.stopSurface(surface)
                    surface = 0
                }
            })
        }
    })
}

/**
 * Extensible Android factory registry for SwiftUI `TepNativeViewRepresentable` (`nativeHost`) widgets.
 * A factory reads what to show from `node.nativeViewData`, and sends messages to `nativeViewSent` of
 * the Swift view with `bridge.sendToSwift(node.handle, message)`.
 * Apps register custom `@Composable` / `AndroidView` factories keyed by `nativeViewTypeName` so
 * platform-specific views embed seamlessly inside any TepUI SwiftUI hierarchy.
 */
object TepNativeViewRegistry {
    private val factories = LinkedHashMap<String, @Composable (TepWidgetNode, TepStore, TepEventBridge) -> Unit>()

    fun register(
        typeName: String,
        factory: @Composable (TepWidgetNode, TepStore, TepEventBridge) -> Unit,
    ) {
        factories[typeName] = factory
    }

    fun unregister(typeName: String) {
        factories.remove(typeName)
    }

    fun clear() {
        factories.clear()
    }

    internal fun resolve(typeName: String): (@Composable (TepWidgetNode, TepStore, TepEventBridge) -> Unit)? =
        factories[typeName]
}

/** The held modifier keys as Swift's `EventModifiers`. */
internal fun tepModifierKeys(event: android.view.KeyEvent): Int =
    (if (event.isShiftPressed) 1 else 0) or (if (event.isCtrlPressed) 2 else 0) or (if (event.isAltPressed) 4 else 0) or (if (event.isMetaPressed) 8 else 0)

internal fun mapComposeKeyToWireName(key: Key): String? = when (key) {
    Key.Enter, Key.NumPadEnter -> "return"
    Key.Escape -> "escape"
    Key.Tab -> "tab"
    Key.Spacebar -> "space"
    Key.Backspace -> "delete"
    Key.Delete -> "\uF728"
    Key.DirectionUp -> "upArrow"
    Key.DirectionDown -> "downArrow"
    Key.DirectionLeft -> "leftArrow"
    Key.DirectionRight -> "rightArrow"
    Key.MoveHome -> "home"
    Key.MoveEnd -> "end"
    Key.PageUp -> "pageUp"
    Key.PageDown -> "pageDown"
    Key.A -> "a"
    Key.B -> "b"
    Key.C -> "c"
    Key.D -> "d"
    Key.E -> "e"
    Key.F -> "f"
    Key.G -> "g"
    Key.H -> "h"
    Key.I -> "i"
    Key.J -> "j"
    Key.K -> "k"
    Key.L -> "l"
    Key.M -> "m"
    Key.N -> "n"
    Key.O -> "o"
    Key.P -> "p"
    Key.Q -> "q"
    Key.R -> "r"
    Key.S -> "s"
    Key.T -> "t"
    Key.U -> "u"
    Key.V -> "v"
    Key.W -> "w"
    Key.X -> "x"
    Key.Y -> "y"
    Key.Z -> "z"
    Key.Zero -> "0"
    Key.One -> "1"
    Key.Two -> "2"
    Key.Three -> "3"
    Key.Four -> "4"
    Key.Five -> "5"
    Key.Six -> "6"
    Key.Seven -> "7"
    Key.Eight -> "8"
    Key.Nine -> "9"
    else -> null
}

private fun extractMenuLabelText(handle: Long, store: TepStore, depth: Int = 0): String? {
    if (depth > 8) return null
    val node = store.nodes[handle] ?: return null
    node.title?.takeIf { it.isNotEmpty() }?.let { return it }
    node.text?.takeIf { it.isNotEmpty() }?.let { return it }
    for (child in node.children) {
        val found = extractMenuLabelText(child, store, depth + 1)
        if (!found.isNullOrEmpty()) return found
    }
    return null
}

private fun extractMenuLabelIcon(handle: Long, store: TepStore, depth: Int = 0): String? {
    if (depth > 8) return null
    val node = store.nodes[handle] ?: return null
    node.materialIcon?.takeIf { it.isNotEmpty() }?.let { return it }
    for (child in node.children) {
        val found = extractMenuLabelIcon(child, store, depth + 1)
        if (!found.isNullOrEmpty()) return found
    }
    return null
}

/** The badge of a row. Material's own is red. */
@Composable
private fun TepRowBadge(text: String, prominence: String?) {
    val colorScheme = MaterialTheme.colorScheme
    when (prominence) {
        "standard" -> Badge(containerColor = colorScheme.surfaceVariant, contentColor = colorScheme.onSurfaceVariant) { Text(text) }
        "decreased" -> Text(text, style = MaterialTheme.typography.bodyMedium, color = colorScheme.onSurfaceVariant)
        else -> Badge { Text(text) }
    }
}

/**
 * Whether a view takes all the room that it is offered along an axis because of a color or a shape,
 * which have no size of their own. What is behind or in front of another view doesn't count.
 */
internal fun tepFills(handle: Long, store: TepStore, horizontal: Boolean, depth: Int = 0): Boolean {
    if (depth > 8) return false
    val node = store.nodes[handle] ?: return false
    if (node.aspectRatio != null) return false
    if (horizontal && (node.widthDp != null || node.maxWidthDp != null || node.fixedSizeHorizontal)) return false
    if (!horizontal && (node.heightDp != null || node.maxHeightDp != null || node.fixedSizeVertical)) return false
    val sizing = when (node.kind) {
        "color", "shape", "linearGradient", "radialGradient" -> return true
        "zStack" -> when (node.stackSizedBy) {
            "first" -> node.children.take(1)
            "last" -> node.children.takeLast(1)
            else -> node.children
        }
        "group", "hStack", "vStack", "button", "navigationLink" -> node.children
        else -> return false
    }
    // The slot of a custom layout tells the size that its view wants. Other views that report theirs change nothing about it.
    if (node.gestureKind == "geometry" && (node.kind != "group" || node.measuresIdealHeight)) return false
    return sizing.any { tepFills(it, store, horizontal, depth + 1) }
}

/** Whether the only view of a group is as large as the group in each direction in which that has a size from outside. */
private fun tepFillsRoomOf(group: TepWidgetNode, child: Long, store: TepStore): Boolean {
    val across = tepFills(child, store, horizontal = true)
    val down = tepFills(child, store, horizontal = false)
    return (across || down) && (across || (group.widthDp == null && group.minWidthDp == null && !group.fillMaxWidth)) &&
        (down || (group.heightDp == null && group.minHeightDp == null && !group.fillMaxHeight))
}

/** For a view that fills its group in one direction and has a size of its own in the other. */
private fun tepRoomOf(group: TepWidgetNode, child: Long, store: TepStore): Modifier? = when {
    tepFillsRoomOf(group, child, store) -> null
    (group.widthDp != null || group.fillMaxWidth) && tepFills(child, store, horizontal = true) -> Modifier.fillMaxWidth()
    (group.heightDp != null || group.fillMaxHeight) && tepFills(child, store, horizontal = false) -> Modifier.fillMaxHeight()
    else -> null
}

private fun tepFillsBoth(handle: Long, store: TepStore): Boolean =
    tepFills(handle, store, horizontal = true) && tepFills(handle, store, horizontal = false)

/** Whether a view takes the width there is up to a greatest one, that of its frame or of what is in it. */
private fun tepIsLimited(handle: Long, store: TepStore, depth: Int = 0): Boolean {
    val node = store.nodes[handle] ?: return false
    if (depth > 96 || node.widthDp != null || node.fixedSizeHorizontal || node.fillMaxWidth) return false
    if (node.maxWidthDp != null) return node.kind != "image" && node.aspectRatio == null && node.gestureKind != "geometry"
    return node.kind in setOf("group", "zStack", "vStack", "button", "sheet", "popover", "alert", "contextMenu") && !(node.kind == "zStack" && node.gestureKind == "geometry") &&
        node.children.any { tepIsLimited(it, store, depth + 1) }
}

private fun containsHorizontalExpandingChild(handle: Long, store: TepStore, depth: Int = 0): Boolean {
    if (depth > 96) return false
    val node = store.nodes[handle] ?: return false
    if (node.widthDp != null || node.fixedSizeHorizontal) return false
    if (node.fillMaxWidth) return true
    if (node.maxWidthDp != null) return false
    return when (node.kind) {
        "textField", "secureField", "slider", "gauge", "navigationSplitView", "navigationStack", "tabView", "toolbar" -> true
        "scrollView" -> node.scrollAxes != "vertical"
        "progress" -> node.progressViewStyle == "linear" || (node.progressViewStyle != "circular" && node.hasDoubleValue)
        "sheet", "popover", "alert", "confirmationDialog", "contextMenu" ->
            node.children.firstOrNull()?.let { containsHorizontalExpandingChild(it, store, depth + 1) } ?: false
        "group", "zStack", "vStack", "hStack", "button", "navigationLink" -> {
            if (node.kind == "zStack" && node.gestureKind == "geometry") return false
            node.children.any { containsHorizontalExpandingChild(it, store, depth + 1) }
        }
        else -> false
    }
}

/**
 * A child of a stack, in a box if it needs a [modifier]. One with a text field always has the box: if it came and went as
 * the page changes, the field would be made anew while someone types, without the focus.
 */
@Composable
private fun TepStackChild(
    child: Long, store: TepStore, bridge: TepEventBridge, modifier: Modifier?, propagates: Boolean, alignment: Alignment = Alignment.TopStart,
) {
    if (modifier == null && !containsTextInput(child, store)) {
        TepRenderNode(child, store, bridge)
    } else {
        Box(modifier ?: Modifier, contentAlignment = alignment, propagateMinConstraints = propagates) { TepRenderNode(child, store, bridge) }
    }
}

private fun containsTextInput(handle: Long, store: TepStore): Boolean {
    val node = store.nodes[handle] ?: return false
    return node.kind in setOf("textField", "secureField", "textEditor", "searchBar") || node.children.any { containsTextInput(it, store) }
}

private fun containsVerticalExpandingChild(handle: Long, store: TepStore, depth: Int = 0): Boolean {
    if (depth > 96) return false
    val node = store.nodes[handle] ?: return false
    if (node.heightDp != null || node.fixedSizeVertical) return false
    if (node.fillMaxHeight) return true
    if (node.maxHeightDp != null) return false
    return when (node.kind) {
        "list", "table", "textEditor", "navigationSplitView", "navigationStack", "tabView", "contentUnavailable", "toolbar" -> true
        "scrollView" -> node.scrollAxes != "horizontal"
        "sheet", "popover", "alert", "confirmationDialog", "contextMenu" ->
            node.children.firstOrNull()?.let { containsVerticalExpandingChild(it, store, depth + 1) } ?: false
        "group", "zStack", "vStack" -> {
            if (node.kind == "zStack" && node.gestureKind == "geometry") return false
            node.children.any { containsVerticalExpandingChild(it, store, depth + 1) }
        }
        else -> false
    }
}

private fun containsAspectRatioFitChild(handle: Long, store: TepStore, depth: Int = 0): Boolean {
    if (depth > 96) return false
    val node = store.nodes[handle] ?: return false
    if (node.heightDp != null || node.fixedSizeVertical) return false
    if (node.aspectRatio != null && node.aspectRatio > 0f && node.aspectRatioContentMode != "fill") {
        return true
    }
    return when (node.kind) {
        "sheet", "popover", "alert", "confirmationDialog", "contextMenu" ->
            node.children.firstOrNull()?.let { containsAspectRatioFitChild(it, store, depth + 1) } ?: false
        "group", "zStack", "vStack", "hStack" -> {
            if (node.kind == "zStack" && node.gestureKind == "geometry") return false
            node.children.any { containsAspectRatioFitChild(it, store, depth + 1) }
        }
        else -> false
    }
}

/** The first node at or inside `handle` that matches. What a sheet shows is not inside what it is on. */
private fun tepFind(
    handle: Long,
    store: TepStore,
    stopAt: String? = null,
    depth: Int = 0,
    matches: (TepWidgetNode) -> Boolean,
): TepWidgetNode? {
    val node = store.nodes[handle] ?: return null
    if (node.kind == stopAt || node.opacity <= 0.001f) return null
    if (matches(node)) return node
    if (depth > 8) return null
    val inside = if (node.kind == "sheet" || node.kind == "popover") node.children.take(1) else node.children
    return inside.firstNotNullOfOrNull { tepFind(it, store, stopAt, depth + 1, matches) }
}

private fun tepImeAction(submitLabel: String?): ImeAction? = when (submitLabel) {
    "done" -> ImeAction.Done
    "go", "join", "route" -> ImeAction.Go
    "send" -> ImeAction.Send
    "search" -> ImeAction.Search
    "next", "continue" -> ImeAction.Next
    "return" -> ImeAction.Default
    else -> null
}

/** Vibrates when `request` ("confirm#2") changes, but not when a row that scrolled away comes back. */
@Composable
private fun TepSensoryFeedback(handle: Long, request: String?) {
    if (request == null) return
    val view = LocalView.current
    var performed by rememberSaveable(handle) { mutableStateOf<String?>(null) }
    LaunchedEffect(request) {
        if (performed == request) return@LaunchedEffect
        performed = request
        view.tepVibrate(request.substringBefore('#'))
    }
}

@Composable
private fun Modifier.tepDismissesKeyboardOnScroll(): Modifier {
    val focusManager = LocalFocusManager.current
    val connection = remember(focusManager) {
        object : NestedScrollConnection {
            override fun onPreScroll(available: Offset, source: NestedScrollSource): Offset {
                if (source == NestedScrollSource.UserInput && available.y != 0f) focusManager.clearFocus()
                return Offset.Zero
            }
        }
    }
    return nestedScroll(connection)
}

/** Lets password managers and Android's autofill fill a field in (.textContentType). */
@OptIn(ExperimentalComposeUiApi::class)
@Composable
private fun Modifier.tepAutofill(contentType: String?, onFill: (String) -> Unit): Modifier {
    val type = when (contentType) {
        "emailAddress" -> AutofillType.EmailAddress
        "username" -> AutofillType.Username
        "password" -> AutofillType.Password
        "newPassword" -> AutofillType.NewPassword
        "oneTimeCode" -> AutofillType.SmsOtpCode
        "name" -> AutofillType.PersonFullName
        "givenName" -> AutofillType.PersonFirstName
        "familyName" -> AutofillType.PersonLastName
        "telephoneNumber" -> AutofillType.PhoneNumber
        "streetAddressLine1" -> AutofillType.AddressStreet
        "postalCode" -> AutofillType.PostalCode
        else -> return this
    }
    val fill by rememberUpdatedState(onFill)
    val autofill = LocalAutofill.current
    val tree = LocalAutofillTree.current
    val field = remember(type) { AutofillNode(autofillTypes = listOf(type), onFill = { fill(it) }) }
    DisposableEffect(field) {
        tree += field
        onDispose { tree.children.remove(field.id) }
    }
    return onGloballyPositioned { field.boundingBox = it.boundsInWindow() }
        .onFocusChanged { state ->
            if (field.boundingBox == null) return@onFocusChanged
            if (state.isFocused) autofill?.requestAutofillForNode(field) else autofill?.cancelAutofillForNode(field)
        }
}

private fun TextUnit.scaledBy(scale: Float): TextUnit = if (this == TextUnit.Unspecified || scale == 1f) this else this * scale

/** The largest scale, down to `minimum`, at which text laid out at `current` fits its room. */
private fun tepAnnotatedText(
    node: TepWidgetNode, baseSizeSp: Float, colorScheme: ColorScheme, typography: Typography, onLink: (String) -> Unit,
): AnnotatedString {
    if (node.textRuns.isEmpty()) return AnnotatedString(node.text.orEmpty())
    return buildAnnotatedString {
        node.textRuns.forEachIndexed { index, run ->
            if (run.materialIcon != null || run.imageName != null) {
                appendInlineContent("image$index", "\uFFFD")
                return@forEachIndexed
            }
            val style = tepSpanStyle(run, baseSizeSp, colorScheme, typography)
            if (run.link != null) {
                withLink(LinkAnnotation.Clickable(run.link, TextLinkStyles(style)) { onLink(run.link) }) { append(run.text) }
            } else {
                withStyle(style) { append(run.text) }
            }
        }
    }
}

private fun tepSpanStyle(run: TepTextRun, baseSizeSp: Float, colorScheme: ColorScheme, typography: Typography): SpanStyle {
    val textStyle = run.fontTextStyle?.let { resolveMaterialTypography(it, typography) }
    val sizeSp = textStyle?.fontSize?.takeIf { it.isSp }?.value ?: run.fontSizeSp
    val lines = listOfNotNull(
        TextDecoration.Underline.takeIf { run.isUnderlined || run.link != null },
        TextDecoration.LineThrough.takeIf { run.isStruckThrough },
    )
    return SpanStyle(
        color = run.foreground?.resolve(colorScheme) ?: if (run.link != null) colorScheme.primary else Color.Unspecified,
        // As a part of the text's size, so that it shrinks with it.
        fontSize = sizeSp?.let { (it / baseSizeSp).em } ?: TextUnit.Unspecified,
        fontWeight = resolveComposeFontWeight(run.fontWeight, false) ?: textStyle?.fontWeight,
        fontStyle = run.isItalic?.let { if (it) FontStyle.Italic else FontStyle.Normal },
        fontFamily = tepFontFamily(run.isMonospaced, run.isSerif, run.fontWidth),
        textGeometricTransform = tepFontTransform(run.isMonospaced, run.isSerif, run.fontWidth),
        letterSpacing = run.trackingSp?.sp ?: TextUnit.Unspecified,
        baselineShift = run.baselineOffsetSp?.let { BaselineShift(it / (sizeSp ?: baseSizeSp)) },
        background = run.background?.resolve(colorScheme) ?: Color.Unspecified,
        textDecoration = if (lines.isEmpty()) null else TextDecoration.combine(lines),
    )
}

/** The styles of a text that is edited. What was typed just now can be ahead of them. */
@Composable
private fun rememberTextRunStyles(node: TepWidgetNode, colorScheme: ColorScheme): VisualTransformation {
    val typography = MaterialTheme.typography
    return remember(node.textRuns, colorScheme, typography) {
        if (node.textRuns.isEmpty()) return@remember VisualTransformation.None
        val baseSizeSp = typography.bodyLarge.fontSize.takeIf { it.isSp }?.value ?: 16f
        VisualTransformation { text ->
            val styled = buildAnnotatedString {
                append(text.text)
                var start = 0
                for (run in node.textRuns) {
                    val end = minOf(start + run.text.length, text.text.length)
                    if (start < end) addStyle(tepSpanStyle(run, baseSizeSp, colorScheme, typography), start, end)
                    start = end
                }
            }
            TransformedText(styled, OffsetMapping.Identity)
        }
    }
}

/** The images in a text, by the names that tepAnnotatedText gives them. */
@Composable
private fun tepTextImages(node: TepWidgetNode, baseSizeSp: Float, typography: Typography): Map<String, InlineTextContent> {
    if (node.textRuns.none { it.materialIcon != null || it.imageName != null }) return emptyMap()
    val context = LocalContext.current
    val images = HashMap<String, InlineTextContent>()
    node.textRuns.forEachIndexed { index, run ->
        val sizeSp = run.fontTextStyle?.let { resolveMaterialTypography(it, typography)?.fontSize }?.takeIf { it.isSp }?.value
            ?: run.fontSizeSp ?: baseSizeSp
        val size = (sizeSp / baseSizeSp * 1.2f).em
        if (run.materialIcon != null) {
            images["image$index"] = InlineTextContent(Placeholder(size, size, PlaceholderVerticalAlign.TextCenter)) {
                Icon(
                    resolveMaterialIcon(run.materialIcon),
                    contentDescription = null,
                    modifier = Modifier.fillMaxSize(),
                    tint = run.foreground?.resolve(MaterialTheme.colorScheme) ?: node.foregroundColor?.resolve(MaterialTheme.colorScheme) ?: LocalContentColor.current,
                )
            }
        } else if (run.imageName != null) {
            val bitmap = remember(run.imageName) { cachedNamedBitmap(context, run.imageName) } ?: return@forEachIndexed
            // In its own size, as SwiftUI has it.
            val width = ((run.imageWidth ?: (bitmap.width * bitmap.pointsPerPixel)) / baseSizeSp).em
            val height = ((run.imageHeight ?: (bitmap.height * bitmap.pointsPerPixel)) / baseSizeSp).em
            images["image$index"] = InlineTextContent(Placeholder(width, height, PlaceholderVerticalAlign.AboveBaseline)) {
                Image(bitmap.asImageBitmap(), contentDescription = null, modifier = Modifier.fillMaxSize())
            }
        }
    }
    return images
}

private fun tepTextScale(result: TextLayoutResult, current: Float, minimum: Float, measurer: TextMeasurer): Float {
    if (current == 1f && !result.hasVisualOverflow) return 1f
    val input = result.layoutInput
    fun fits(scale: Float): Boolean = !measurer.measure(
        text = input.text,
        style = input.style.copy(
            fontSize = input.style.fontSize.scaledBy(scale / current),
            lineHeight = input.style.lineHeight.scaledBy(scale / current),
        ),
        overflow = input.overflow,
        softWrap = input.softWrap,
        maxLines = input.maxLines,
        constraints = input.constraints,
    ).hasVisualOverflow
    // Steps of a twentieth, so rounding cannot make the size alternate.
    var step = 20
    while (step / 20f > minimum) {
        if (fits(step / 20f)) return step / 20f
        step -= 1
    }
    return minimum
}

@Composable
private fun TepSectionRow(handle: Long, store: TepStore, bridge: TepEventBridge) {
    val color = store.nodes[handle]?.listRowBackground?.resolve(MaterialTheme.colorScheme)
    if (color == null) {
        TepRenderNode(handle, store, bridge)
    } else {
        Box(modifier = Modifier.fillMaxWidth().background(color)) { TepRenderNode(handle, store, bridge) }
    }
}

/** `content` with the menu that `node`, a contextMenu, has after its first child. */
@Composable
private fun TepContextMenu(node: TepWidgetNode, store: TepStore, bridge: TepEventBridge, modifier: Modifier, content: @Composable () -> Unit) {
    var expanded by remember { mutableStateOf(false) }
    var menuOffset by remember { mutableStateOf(DpOffset.Zero) }
    val density = LocalDensity.current
    val menuItems = node.children.drop(1)
    val hasMenu = (menuItems.isNotEmpty() || node.fillsWhenOpened) && !node.isDisabled
    val open = { offset: DpOffset ->
        if (node.fillsWhenOpened) bridge.onBoolChanged(node.handle, true)
        menuOffset = offset
        expanded = true
    }
    // Their pointers are followed from before the content is there.
    val opens by rememberUpdatedState(open)
    Box(
        modifier = modifier
            .pointerSecondaryClick(enabled = hasMenu) { pos ->
                opens(with(density) { DpOffset(pos.x.toDp(), pos.y.toDp()) })
            }
            .opensMenu(enabled = hasMenu) { opens(DpOffset.Zero) },
    ) {
        content()
        DropdownMenu(expanded = expanded && hasMenu && menuItems.isNotEmpty(), onDismissRequest = { expanded = false }, offset = menuOffset) {
            TepMenuItems(itemHandles = menuItems, store = store, bridge = bridge, onDismiss = { expanded = false })
        }
    }
}

/** A row of a List or of a Section in one, with the line between it and `next`. */
@Composable
private fun TepListRow(child: Long, next: Long?, place: Int, isInsetCard: Boolean, store: TepStore, bridge: TepEventBridge) {
    val row = store.nodes[child]
    val content = row?.children?.firstOrNull()
    // The menu goes around the whole row, which looks and acts as it would without one.
    val isPlainMenu = row?.kind == "contextMenu" && row.backgroundColor == null && row.padding == null &&
        row.widthDp == null && row.heightDp == null
    if (row != null && content != null && isPlainMenu) {
        TepContextMenu(row, store, bridge, Modifier.fillMaxWidth()) {
            Column { TepListRowContent(content, child, next, place, isInsetCard, store, bridge) }
        }
    } else {
        TepListRowContent(child, child, next, place, isInsetCard, store, bridge)
    }
}

/** The row of a list that takes care of dragging what is in it. */
private val LocalTepMovingRow = compositionLocalOf<Long?> { null }

/** Lets a view be dragged, and others be dropped on it. */
@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun tepDragAndDrop(node: TepWidgetNode, handle: Long, store: TepStore, bridge: TepEventBridge): Modifier {
    if (node.dragPayload.isNullOrEmpty() && !node.acceptsDrop) return Modifier
    val context = LocalContext.current
    var baseModifier: Modifier = Modifier
    node.dragPayload?.takeIf { it.isNotEmpty() }?.let { payload ->
        baseModifier = baseModifier.tepDraggableSource(payload, store, bridge, LocalView.current)
    }
    if (node.acceptsDrop) {
        val dropOrigin = remember(handle) { mutableStateOf(Offset.Zero) }
        val dropSize = remember(handle) { mutableStateOf(IntSize.Zero) }
        val dropDensity = LocalDensity.current.density
        val isTarget = remember(handle) { mutableStateOf(false) }
        if (node.isMovable && isTarget.value) baseModifier = baseModifier.border(2.dp, MaterialTheme.colorScheme.primary, RoundedCornerShape(8.dp))
        baseModifier = baseModifier.onGloballyPositioned {
            dropOrigin.value = it.positionInRoot()
            dropSize.value = it.size
        }
        val dropTarget = remember(handle, context) {
            object : DragAndDropTarget {
                private var last = Offset.Unspecified

                override fun onEntered(event: DragAndDropEvent) {
                    isTarget.value = true
                    bridge.onSizeChanged(handle, (dropSize.value.width / dropDensity).toDouble(), (dropSize.value.height / dropDensity).toDouble())
                    bridge.onHoverChanged(handle, true)
                }

                override fun onMoved(event: DragAndDropEvent) {
                    val drag = event.toAndroidDragEvent()
                    val place = (Offset(drag.x, drag.y) - dropOrigin.value) / dropDensity
                    if (last != Offset.Unspecified && (place - last).getDistance() < 1f) return
                    last = place
                    bridge.onDropMoved(handle, place.x.toDouble(), place.y.toDouble())
                }

                override fun onExited(event: DragAndDropEvent) {
                    isTarget.value = false
                    bridge.onHoverChanged(handle, false)
                }

                override fun onEnded(event: DragAndDropEvent) {
                    isTarget.value = false
                    bridge.onHoverChanged(handle, false)
                }

                override fun onDrop(event: DragAndDropEvent): Boolean {
                    val items = extractDroppedItems(context, event)
                    if (items.isEmpty()) return false
                    val drop = event.toAndroidDragEvent()
                    val origin = dropOrigin.value
                    bridge.onDropAt(
                        handle, items,
                        ((drop.x - origin.x) / dropDensity).toDouble(), ((drop.y - origin.y) / dropDensity).toDouble(),
                    )
                    bridge.onHoverChanged(handle, false)
                    return true
                }
            }
        }
        baseModifier = baseModifier.dragAndDropTarget(
            shouldStartDragAndDrop = { event ->
                val types = event.mimeTypes()
                types.isEmpty() || types.any {
                    it.startsWith("text/") ||
                        it.startsWith("image/") ||
                        it.startsWith("application/") ||
                        it == ClipDescription.MIMETYPE_TEXT_PLAIN ||
                        it == ClipDescription.MIMETYPE_TEXT_URILIST ||
                        it == "*/*"
                }
            },
            target = dropTarget,
        )
    }
    return baseModifier
}

/** `child` is what the row `handle` shows: itself, or what is in it if it has a menu. */
@Composable
private fun TepListRowContent(
    child: Long, handle: Long, next: Long?, place: Int, isInsetCard: Boolean, store: TepStore, bridge: TepEventBridge,
) {
    val movable = store.nodes[handle]?.takeIf { it.isMovable }
    val moves = if (movable != null) tepDragAndDrop(movable, handle, store, bridge) else Modifier
    CompositionLocalProvider(LocalTepMovingRow provides if (movable != null) handle else LocalTepMovingRow.current) {
        TepListRowBody(child, handle, next, place, isInsetCard, moves, store, bridge)
    }
}

@Composable
private fun TepListRowBody(
    child: Long, handle: Long, next: Long?, place: Int, isInsetCard: Boolean, moves: Modifier, store: TepStore, bridge: TepEventBridge,
) {
    val childNode = store.nodes[child]
    val rowNode = store.nodes[handle]
    val opensOnTap = rowNode?.kind == "contextMenu" && rowNode.gestureKind == "tap"
    val ownMinHeight = LocalTepMinRowHeight.current
    val minHeight = (ownMinHeight ?: 48.0).dp
    val badge = rowNode?.badgeText?.takeIf { it.isNotEmpty() }
    val rowIndex = rowNode?.listRowIndex
    val list = LocalTepList.current
    val isSelectedRow = rowIndex != null && rowNode.listRowIsSelected
    val rowColor = if (isSelectedRow) {
        MaterialTheme.colorScheme.secondaryContainer
    } else {
        rowNode?.listRowBackground?.resolve(MaterialTheme.colorScheme)
            ?: if (LocalTepAlternatesRows.current) alternateRowColor(place) else Color.Transparent
    }
    val insets = rowNode?.listRowInsets?.let {
        PaddingValues(it.leading.coerceAtLeast(0f).dp, it.top.coerceAtLeast(0f).dp, it.trailing.coerceAtLeast(0f).dp, it.bottom.coerceAtLeast(0f).dp)
    }
    val selects = if (opensOnTap) {
        Modifier.selectable(selected = isSelectedRow, enabled = !rowNode.isDisabled) { bridge.onClick(handle) }
    } else if (rowIndex == null) {
        Modifier
    } else {
        Modifier.selectable(selected = isSelectedRow, enabled = !rowNode.isDisabled) { bridge.onSelectionChanged(list, rowIndex) }
    }
    if (childNode?.kind == "navigationLink") {
        val rowBg = if (childNode.isSelected) {
            MaterialTheme.colorScheme.secondaryContainer
        } else {
            rowColor
        }
        val rowContentColor = if (childNode.isSelected) {
            MaterialTheme.colorScheme.onSecondaryContainer
        } else {
            MaterialTheme.colorScheme.onSurface
        }
        CompositionLocalProvider(LocalContentColor provides rowContentColor) {
            Row(
                modifier = moves
                    .fillMaxWidth()
                    .heightIn(min = minHeight)
                    .padding(horizontal = 8.dp)
                    .clip(RoundedCornerShape(8.dp))
                    .background(rowBg)
                    .pointerHoverIcon(PointerIcon.Hand)
                    .clickable(enabled = !childNode.isDisabled) { bridge.onClick(if (opensOnTap) handle else child) }
                    .padding(insets ?: PaddingValues(horizontal = 12.dp, vertical = 10.dp)),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                if (childNode.children.isNotEmpty()) {
                    childNode.children.forEachKeyed { grandChild -> TepRenderNode(grandChild, store, bridge) }
                } else {
                    childNode.materialIcon?.takeIf { it.isNotEmpty() }?.let { iconName ->
                        Icon(resolveMaterialIcon(iconName), contentDescription = childNode.title)
                    }
                    Text(childNode.title.orEmpty(), modifier = Modifier.weight(1f))
                }
                if (badge != null) {
                    TepRowBadge(badge, rowNode?.badgeProminence)
                }
            }
        }
    } else if (childNode?.kind == "text" && childNode.backgroundColor == null && insets == null && ownMinHeight == null) {
        ListItem(
            modifier = moves.then(selects),
            headlineContent = { TepRenderNode(child, store, bridge) },
            trailingContent = badge?.let { b -> { TepRowBadge(b, rowNode?.badgeProminence) } },
            colors = ListItemDefaults.colors(containerColor = rowColor),
        )
    } else if (badge != null || isInsetCard) {
        Row(
            modifier = moves
                .fillMaxWidth()
                .background(rowColor)
                .then(selects)
                .heightIn(min = minHeight)
                .padding(insets ?: PaddingValues(horizontal = 16.dp, vertical = 10.dp)),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            Box(modifier = Modifier.weight(1f), propagateMinConstraints = tepFills(child, store, horizontal = true)) {
                TepRenderNode(child, store, bridge)
            }
            if (badge != null) {
                TepRowBadge(badge, rowNode?.badgeProminence)
            }
        }
    } else {
        Box(
            modifier = moves
                .fillMaxWidth()
                .background(rowColor)
                .then(selects)
                .heightIn(min = minHeight)
                .padding(insets ?: PaddingValues(horizontal = 16.dp, vertical = 6.dp)),
            contentAlignment = Alignment.CenterStart,
        ) {
            if (tepFills(child, store, horizontal = true)) {
                Box(modifier = Modifier.fillMaxWidth(), propagateMinConstraints = true) { TepRenderNode(child, store, bridge) }
            } else {
                TepRenderNode(child, store, bridge)
            }
        }
    }
    val nextNode = next?.let { store.nodes[it] }
    val hidesSeparator = rowNode?.separators?.hidesBelow == true || nextNode?.separators?.hidesAbove == true
    val separatorTint = (rowNode?.separators?.tintBelow ?: nextNode?.separators?.tintAbove)?.resolve(MaterialTheme.colorScheme)
    if (isInsetCard && next != null && !hidesSeparator) {
        HorizontalDivider(
            modifier = Modifier.padding(horizontal = 16.dp),
            color = separatorTint ?: MaterialTheme.colorScheme.outlineVariant,
        )
    }
}

/** How much text there is in a view that can wrap it. */
internal fun textLength(id: Long, store: TepStore): Int {
    val node = store.nodes[id] ?: return 0
    return when (node.kind) {
        "text", "label" -> if (node.fixedSizeHorizontal) 0 else (node.text ?: node.title)?.length ?: 0
        "group", "vStack", "hStack", "zStack" -> node.children.maxOfOrNull { textLength(it, store) } ?: 0
        else -> 0
    }
}

/**
 * A group that measures a view with a fixed frame is as large as that also where there is less room, or it would
 * report the room.
 */
private fun tepWithFrameInside(node: TepWidgetNode, store: TepStore): TepWidgetNode {
    if (node.kind != "group" || node.gestureKind != "geometry" || node.fillMaxWidth || node.fillMaxHeight ||
        node.widthDp != null || node.heightDp != null || node.padding != null
    ) return node
    var inside = node
    while (inside.kind == "group" && inside.widthDp == null && inside.heightDp == null) {
        inside = inside.children.singleOrNull()?.let { store.nodes[it] } ?: return node
        if (inside.padding != null && !inside.paddingInsideFrame) return node
    }
    return if (inside.widthDp == null && inside.heightDp == null) node else node.copy(widthDp = inside.widthDp, heightDp = inside.heightDp)
}
