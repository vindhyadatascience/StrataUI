package dev.tepui.android

import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Point
import android.graphics.Rect
import android.app.Activity
import android.content.ClipData
import android.content.Context
import android.content.ContextWrapper
import android.net.Uri
import android.provider.OpenableColumns
import android.view.KeyEvent as AndroidKeyEvent
import android.view.KeyboardShortcutGroup
import android.view.KeyboardShortcutInfo
import android.view.View
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.ScrollState
import androidx.compose.foundation.background
import androidx.compose.foundation.draganddrop.dragAndDropSource
import androidx.compose.foundation.draganddrop.dragAndDropTarget
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.scrollBy
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import kotlinx.coroutines.delay
import androidx.compose.ui.draganddrop.DragAndDropEvent
import androidx.compose.ui.draganddrop.DragAndDropTarget
import androidx.compose.ui.draganddrop.DragAndDropTransferData
import androidx.compose.ui.draganddrop.toAndroidDragEvent
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.input.key.Key
import androidx.compose.ui.input.key.nativeKeyCode
import androidx.compose.ui.input.pointer.PointerEvent
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.PointerEventType
import androidx.compose.ui.input.pointer.PointerType
import androidx.compose.ui.input.pointer.isSecondaryPressed
import androidx.compose.ui.input.pointer.isShiftPressed
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp
import androidx.compose.ui.semantics.onLongClick
import androidx.compose.ui.semantics.semantics
import kotlinx.coroutines.launch
import java.io.File
import java.util.Locale
import kotlin.math.roundToInt

/**
 * Adaptive navigation chrome selection for `TabView` following Material 3 + Android Desktop Tier 1.
 */
enum class TepTabChromeMode {
    BottomBar,
    NavigationRail,
    PermanentDrawer,
}

internal fun resolveTabChromeMode(widthDp: Float, tabViewStyle: String?, prefersSidebar: Boolean = false): TepTabChromeMode {
    if (tabViewStyle == "tabBarOnly") return TepTabChromeMode.BottomBar
    return when {
        widthDp >= 1360f || (prefersSidebar && widthDp >= 840f) -> TepTabChromeMode.PermanentDrawer
        widthDp >= 600f -> TepTabChromeMode.NavigationRail
        else -> TepTabChromeMode.BottomBar
    }
}

internal fun resolveWindowSizeClasses(widthDp: Float, heightDp: Float): Pair<Boolean, Boolean> {
    return (widthDp >= 600f) to (heightDp >= 480f)
}

/**
 * Computes the next keyboard-focused row index for a `Table` given a navigation key action.
 */
internal fun computeTableNextFocusIndex(
    currentIndex: Int,
    totalRows: Int,
    action: String,
): Int {
    if (totalRows <= 0) return -1
    val clamped = if (currentIndex in 0 until totalRows) currentIndex else 0
    return when (action) {
        "up" -> (clamped - 1).coerceAtLeast(0)
        "down" -> if (currentIndex < 0) 0 else (clamped + 1).coerceAtMost(totalRows - 1)
        "home" -> 0
        "end" -> totalRows - 1
        else -> clamped
    }
}

/** The name of a shortcut's key, which Swift sends as a character. Others are their own name, in lower case. */
internal fun tepShortcutKeyName(key: String): String = when (key) {
    "\r", "\n" -> "return"
    "\u001B" -> "escape"
    "\u007F", "\b" -> "delete"
    "\t" -> "tab"
    " " -> "space"
    "\uF700" -> "uparrow"
    "\uF701" -> "downarrow"
    "\uF702" -> "leftarrow"
    "\uF703" -> "rightarrow"
    "\uF728" -> "deleteforward"
    "\uF729" -> "home"
    "\uF72B" -> "end"
    "\uF72C" -> "pageup"
    "\uF72D" -> "pagedown"
    "\uF739" -> "clear"
    else -> if (key.length == 1 && key[0] in '\uF704'..'\uF70F') "f${key[0] - '\uF703'}" else key.lowercase(Locale.ROOT)
}

/**
 * Maps a Jetpack Compose hardware [Key] into the normalized TepUI wire key name used by
 * `KeyboardShortcutDescriptor` (`"a"`..`"z"`, `"0"`..`"9"`, `"return"`, `"escape"`, `"delete"`,
 * `"tab"`, `"space"`, `"upArrow"`, `"downArrow"`, `"leftArrow"`, `"rightArrow"`, punctuation).
 */
internal fun normalizeComposeKeyToWire(key: Key): String? = when (key) {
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
    Key.Zero, Key.NumPad0 -> "0"
    Key.One, Key.NumPad1 -> "1"
    Key.Two, Key.NumPad2 -> "2"
    Key.Three, Key.NumPad3 -> "3"
    Key.Four, Key.NumPad4 -> "4"
    Key.Five, Key.NumPad5 -> "5"
    Key.Six, Key.NumPad6 -> "6"
    Key.Seven, Key.NumPad7 -> "7"
    Key.Eight, Key.NumPad8 -> "8"
    Key.Nine, Key.NumPad9 -> "9"
    Key.Enter, Key.NumPadEnter -> "return"
    Key.Escape -> "escape"
    Key.Backspace -> "delete"
    Key.Delete -> "deleteForward"
    Key.Tab -> "tab"
    Key.Spacebar -> "space"
    Key.DirectionUp -> "upArrow"
    Key.DirectionDown -> "downArrow"
    Key.DirectionLeft -> "leftArrow"
    Key.DirectionRight -> "rightArrow"
    Key.Plus, Key.NumPadAdd -> "+"
    Key.Minus, Key.NumPadSubtract -> "-"
    Key.Equals -> "="
    Key.Comma -> ","
    Key.Period -> "."
    Key.Slash, Key.NumPadDivide -> "/"
    Key.LeftBracket -> "["
    Key.RightBracket -> "]"
    Key.Backslash -> "\\"
    Key.Semicolon -> ";"
    Key.Apostrophe -> "'"
    Key.Grave -> "`"
    Key.MoveHome -> "home"
    Key.MoveEnd -> "end"
    Key.PageUp -> "pageUp"
    Key.PageDown -> "pageDown"
    Key.Clear -> "clear"
    else -> {
        val code = key.nativeKeyCode
        if (code in AndroidKeyEvent.KEYCODE_F1..AndroidKeyEvent.KEYCODE_F12) "f${code - AndroidKeyEvent.KEYCODE_F1 + 1}" else null
    }
}

/**
 * Walks the active tree in deterministic pre-order and returns the first enabled node handle
 * matching the pressed hardware key + modifier chord, respecting [isTextInputFocused] so plain
 * typing inside text fields is never hijacked by unmodified single-key shortcuts.
 */
internal fun matchShortcutNode(
    store: TepStore,
    keyName: String,
    ctrlOrMeta: Boolean,
    shift: Boolean,
    alt: Boolean,
    isTextInputFocused: Boolean,
    typed: String? = null,
): Long? {
    val root = store.rootHandle ?: return null
    val normalizedTarget = keyName.lowercase(Locale.ROOT)
    val visited = HashSet<Long>()
    val queue = ArrayDeque<Long>()
    queue.add(root)

    while (queue.isNotEmpty()) {
        val handle = queue.removeFirst()
        if (!visited.add(handle)) continue
        val node = store.nodes[handle] ?: continue

        val nodeKey = node.acceleratorKey?.takeIf { it.isNotEmpty() }
        if (!node.isDisabled && nodeKey != null) {
            val normalizedNodeKey = tepShortcutKeyName(nodeKey)
            // As the key types it with Shift, such as a question mark. Letters and digits are by their key.
            val isTyped = typed == nodeKey && nodeKey.length == 1 && !nodeKey[0].isLetterOrDigit() && nodeKey[0] > ' ' && nodeKey[0] < '\uE000'
            // As on macOS, a plus works without Shift too, and .delete also with the key that deletes forward.
            val isKey = normalizedNodeKey == normalizedTarget || (nodeKey == "+" && normalizedTarget == "=") ||
                (normalizedNodeKey == "delete" && normalizedTarget == "deleteforward")
            if (isTyped || isKey) {
                val wantsCtrl = node.acceleratorModifiers.any {
                    it.equals("Ctrl", ignoreCase = true) || it.equals("Command", ignoreCase = true)
                }
                val wantsShift = node.acceleratorModifiers.any { it.equals("Shift", ignoreCase = true) }
                val wantsAlt = node.acceleratorModifiers.any {
                    it.equals("Alt", ignoreCase = true) || it.equals("Option", ignoreCase = true)
                }
                val modifiersMatch = (ctrlOrMeta == wantsCtrl) && (shift == wantsShift || (isTyped && shift)) && (alt == wantsAlt)
                if (modifiersMatch) {
                    val isUnmodifiedOrShiftOnly = !wantsCtrl && !wantsAlt
                    val isEscape = normalizedNodeKey == "escape"
                    if (!isTextInputFocused || !isUnmodifiedOrShiftOnly || isEscape) {
                        return handle
                    }
                }
            }
        }

        for (child in node.children) {
            queue.add(child)
        }
    }
    return null
}

/**
 * Finds the deepest currently presented modal (`alert`, `confirmationDialog`, `popover`, `sheet`)
 * so a hardware `Escape` keypress can dismiss it.
 */
internal fun findDismissableModalHandle(store: TepStore): Long? {
    val root = store.rootHandle ?: return null
    val visited = HashSet<Long>()
    var found: Long? = null
    fun dfs(handle: Long) {
        if (!visited.add(handle)) return
        val node = store.nodes[handle] ?: return
        if (node.isPresented && node.kind in setOf("alert", "confirmationDialog", "popover", "sheet")) {
            found = handle
        }
        node.children.forEach(::dfs)
    }
    dfs(root)
    return found
}

/**
 * Finds the deepest `navigationStack` with `canGoBack == true` for hardware `Escape` / Back handling.
 */
internal fun findPoppableNavigationStackHandle(store: TepStore): Long? {
    val root = store.rootHandle ?: return null
    val visited = HashSet<Long>()
    var found: Long? = null
    fun dfs(handle: Long) {
        if (!visited.add(handle)) return
        val node = store.nodes[handle] ?: return
        if (node.kind == "navigationStack" && node.canGoBack) {
            found = handle
        }
        node.children.forEach(::dfs)
    }
    dfs(root)
    return found
}

internal fun wireKeyToAndroidKeyCode(key: String): Int? = when (tepShortcutKeyName(key)) {
    "a" -> AndroidKeyEvent.KEYCODE_A
    "b" -> AndroidKeyEvent.KEYCODE_B
    "c" -> AndroidKeyEvent.KEYCODE_C
    "d" -> AndroidKeyEvent.KEYCODE_D
    "e" -> AndroidKeyEvent.KEYCODE_E
    "f" -> AndroidKeyEvent.KEYCODE_F
    "g" -> AndroidKeyEvent.KEYCODE_G
    "h" -> AndroidKeyEvent.KEYCODE_H
    "i" -> AndroidKeyEvent.KEYCODE_I
    "j" -> AndroidKeyEvent.KEYCODE_J
    "k" -> AndroidKeyEvent.KEYCODE_K
    "l" -> AndroidKeyEvent.KEYCODE_L
    "m" -> AndroidKeyEvent.KEYCODE_M
    "n" -> AndroidKeyEvent.KEYCODE_N
    "o" -> AndroidKeyEvent.KEYCODE_O
    "p" -> AndroidKeyEvent.KEYCODE_P
    "q" -> AndroidKeyEvent.KEYCODE_Q
    "r" -> AndroidKeyEvent.KEYCODE_R
    "s" -> AndroidKeyEvent.KEYCODE_S
    "t" -> AndroidKeyEvent.KEYCODE_T
    "u" -> AndroidKeyEvent.KEYCODE_U
    "v" -> AndroidKeyEvent.KEYCODE_V
    "w" -> AndroidKeyEvent.KEYCODE_W
    "x" -> AndroidKeyEvent.KEYCODE_X
    "y" -> AndroidKeyEvent.KEYCODE_Y
    "z" -> AndroidKeyEvent.KEYCODE_Z
    "0" -> AndroidKeyEvent.KEYCODE_0
    "1" -> AndroidKeyEvent.KEYCODE_1
    "2" -> AndroidKeyEvent.KEYCODE_2
    "3" -> AndroidKeyEvent.KEYCODE_3
    "4" -> AndroidKeyEvent.KEYCODE_4
    "5" -> AndroidKeyEvent.KEYCODE_5
    "6" -> AndroidKeyEvent.KEYCODE_6
    "7" -> AndroidKeyEvent.KEYCODE_7
    "8" -> AndroidKeyEvent.KEYCODE_8
    "9" -> AndroidKeyEvent.KEYCODE_9
    "return", "\r", "\n" -> AndroidKeyEvent.KEYCODE_ENTER
    "escape", "\u001b" -> AndroidKeyEvent.KEYCODE_ESCAPE
    "delete", "\u007f", "\b" -> AndroidKeyEvent.KEYCODE_DEL
    "tab", "\t" -> AndroidKeyEvent.KEYCODE_TAB
    "space", " " -> AndroidKeyEvent.KEYCODE_SPACE
    "uparrow" -> AndroidKeyEvent.KEYCODE_DPAD_UP
    "downarrow" -> AndroidKeyEvent.KEYCODE_DPAD_DOWN
    "leftarrow" -> AndroidKeyEvent.KEYCODE_DPAD_LEFT
    "rightarrow" -> AndroidKeyEvent.KEYCODE_DPAD_RIGHT
    "+" -> AndroidKeyEvent.KEYCODE_PLUS
    "-" -> AndroidKeyEvent.KEYCODE_MINUS
    "=" -> AndroidKeyEvent.KEYCODE_EQUALS
    "," -> AndroidKeyEvent.KEYCODE_COMMA
    "." -> AndroidKeyEvent.KEYCODE_PERIOD
    "/", "?" -> AndroidKeyEvent.KEYCODE_SLASH
    "[" -> AndroidKeyEvent.KEYCODE_LEFT_BRACKET
    "]" -> AndroidKeyEvent.KEYCODE_RIGHT_BRACKET
    "\\" -> AndroidKeyEvent.KEYCODE_BACKSLASH
    ";" -> AndroidKeyEvent.KEYCODE_SEMICOLON
    "'" -> AndroidKeyEvent.KEYCODE_APOSTROPHE
    "`" -> AndroidKeyEvent.KEYCODE_GRAVE
    "deleteforward" -> AndroidKeyEvent.KEYCODE_FORWARD_DEL
    "home" -> AndroidKeyEvent.KEYCODE_MOVE_HOME
    "end" -> AndroidKeyEvent.KEYCODE_MOVE_END
    "pageup" -> AndroidKeyEvent.KEYCODE_PAGE_UP
    "pagedown" -> AndroidKeyEvent.KEYCODE_PAGE_DOWN
    "clear" -> AndroidKeyEvent.KEYCODE_CLEAR
    else -> tepShortcutKeyName(key).removePrefix("f").toIntOrNull()?.takeIf { key.length == 1 && it in 1..12 }
        ?.let { AndroidKeyEvent.KEYCODE_F1 + it - 1 }
}

internal fun wireModifiersToAndroidMetaState(modifiers: List<String>): Int {
    var mask = 0
    for (mod in modifiers) {
        when (mod.lowercase(Locale.ROOT)) {
            "ctrl", "command" -> mask = mask or AndroidKeyEvent.META_CTRL_ON
            "shift" -> mask = mask or AndroidKeyEvent.META_SHIFT_ON
            "alt", "option" -> mask = mask or AndroidKeyEvent.META_ALT_ON
        }
    }
    return mask
}

/**
 * Builds Android `KeyboardShortcutGroup` entries from the active [TepStore] tree so
 * `Activity.onProvideKeyboardShortcuts` surfaces all SwiftUI `.keyboardShortcut(...)` items
 * in Android's system Keyboard Shortcuts Helper (`Meta + /`).
 */
fun buildAndroidKeyboardShortcutGroups(store: TepStore): List<KeyboardShortcutGroup> {
    val root = store.rootHandle ?: return emptyList()
    val grouped = LinkedHashMap<String, MutableList<KeyboardShortcutInfo>>()
    val visited = HashSet<Long>()

    fun walk(handle: Long, currentGroup: String) {
        if (!visited.add(handle)) return
        val node = store.nodes[handle] ?: return
        val nextGroup = if (node.commandMenuRole == "menu" && !node.title.isNullOrEmpty()) {
            node.title
        } else {
            currentGroup
        }
        val key = node.acceleratorKey?.takeIf { it.isNotEmpty() }
        if (key != null && !node.isDisabled) {
            val keyCode = wireKeyToAndroidKeyCode(key)
            if (keyCode != null) {
                val label = node.title?.takeIf { it.isNotEmpty() }
                    ?: node.text?.takeIf { it.isNotEmpty() }
                    ?: node.accessibilityLabel?.takeIf { it.isNotEmpty() }
                    ?: formatShortcutHint(key, node.acceleratorModifiers)
                    ?: key
                val meta = wireModifiersToAndroidMetaState(node.acceleratorModifiers)
                grouped.getOrPut(nextGroup) { mutableListOf() }
                    .add(KeyboardShortcutInfo(label, keyCode, meta))
            }
        }
        node.children.forEach { child -> walk(child, nextGroup) }
    }

    walk(root, "TepUI Shortcuts")
    return grouped.map { (title, items) -> KeyboardShortcutGroup(title, items) }
}

/**
 * Detects secondary-button (right-click) pointer clicks without stealing secondary-button drags
 * or stylus/eraser barrel-button drags. Opens only when released within touch slop and unconsumed.
 */
/**
 * Holding a finger down opens a menu, whatever is under it. Taps still reach what is inside; only
 * lifting the finger after holding it doesn't count as one.
 */
internal fun Modifier.opensMenu(enabled: Boolean, onHold: (Offset) -> Unit): Modifier = if (!enabled) {
    this
} else {
    pointerInput(Unit) {
        awaitEachGesture {
            val down = awaitFirstDown(requireUnconsumed = false, pass = PointerEventPass.Initial)
            if (down.type == PointerType.Mouse) return@awaitEachGesture
            val ended = withTimeoutOrNull(viewConfiguration.longPressTimeoutMillis) {
                while (true) {
                    val change = awaitPointerEvent(PointerEventPass.Initial).changes.firstOrNull { it.id == down.id }
                    if (change == null || !change.pressed) return@withTimeoutOrNull true
                    if ((change.position - down.position).getDistance() > viewConfiguration.touchSlop) return@withTimeoutOrNull true
                }
                @Suppress("UNREACHABLE_CODE")
                true
            }
            if (ended != null) return@awaitEachGesture
            onHold(down.position)
            do {
                val event = awaitPointerEvent(PointerEventPass.Initial)
                event.changes.forEach { it.consume() }
            } while (event.changes.any { it.pressed })
        }
    }.semantics { onLongClick { onHold(Offset.Zero); true } }
}

/** Keeps the mouse's right button from pressing this and what is inside, for which any button does. */
internal fun Modifier.tepPrimaryOnly(): Modifier = pointerInput(Unit) {
    awaitPointerEventScope {
        while (true) {
            val event = awaitPointerEvent(PointerEventPass.Initial)
            if (event.type == PointerEventType.Press && event.isRightClick) event.changes.forEach { it.consume() }
        }
    }
}

private val PointerEvent.isRightClick
    get() = buttons.isSecondaryPressed && changes.none { it.type == PointerType.Stylus || it.type == PointerType.Eraser }

/** The menu of the innermost view goes first. */
internal fun Modifier.pointerSecondaryClick(
    enabled: Boolean = true,
    onSecondaryClick: (Offset) -> Unit,
): Modifier = if (!enabled) {
    this
} else {
    pointerInput(enabled) {
        val slop = viewConfiguration.touchSlop
        awaitEachGesture {
            val downEvent = awaitPointerEvent(PointerEventPass.Initial)
            if (downEvent.type != PointerEventType.Press || !downEvent.isRightClick) return@awaitEachGesture
            val downChange = downEvent.changes.firstOrNull() ?: return@awaitEachGesture
            downChange.consume() // so that nothing inside is pressed
            awaitPointerEvent(PointerEventPass.Main)
            val startPos = downChange.position
            var dragged = false
            while (true) {
                val next = awaitPointerEvent(PointerEventPass.Main)
                val change = next.changes.firstOrNull { it.id == downChange.id } ?: break
                if (change.isConsumed) {
                    dragged = true
                }
                if ((change.position - startPos).getDistance() > slop) {
                    dragged = true
                }
                if (!change.pressed) {
                    if (!dragged && !change.isConsumed) {
                        change.consume()
                        onSecondaryClick(startPos)
                    }
                    break
                }
            }
        }
    }
}

/**
 * Supports desktop `Shift + Mouse Wheel` horizontal scrolling on a horizontally scrollable container.
 */
internal fun Modifier.shiftWheelHorizontalScroll(scrollState: ScrollState): Modifier =
    pointerInput(scrollState) {
        awaitPointerEventScope {
            while (true) {
                val event = awaitPointerEvent(PointerEventPass.Main)
                if (event.type == PointerEventType.Scroll && event.keyboardModifiers.isShiftPressed) {
                    val deltaY = event.changes.firstOrNull()?.scrollDelta?.y ?: 0f
                    if (deltaY != 0f) {
                        val pixels = deltaY * 64.dp.toPx()
                        scrollState.dispatchRawDelta(pixels)
                        event.changes.forEach { it.consume() }
                    }
                }
            }
        }
    }

/** How often the app has asked the scroll view or list here to show its bars. */
internal val LocalTepScrollBarFlashes = androidx.compose.runtime.compositionLocalOf { 0 }

/**
 * Auto-hiding, draggable Material 3 vertical scrollbar for `ScrollState`.
 */
@Composable
internal fun TepVerticalScrollbar(
    scrollState: ScrollState,
    modifier: Modifier = Modifier,
) {
    if (scrollState.maxValue <= 0 || scrollState.maxValue == Int.MAX_VALUE) return
    val scope = rememberCoroutineScope()
    val density = LocalDensity.current
    var isHovered by remember { mutableStateOf(false) }
    var recentlyActive by remember { mutableStateOf(false) }
    val flashes = LocalTepScrollBarFlashes.current
    LaunchedEffect(flashes) {
        if (flashes > 0) {
            recentlyActive = true
            delay(1500)
            recentlyActive = false
        }
    }
    LaunchedEffect(scrollState.isScrollInProgress, scrollState.value) {
        if (scrollState.isScrollInProgress) {
            recentlyActive = true
        } else if (recentlyActive) {
            delay(900)
            recentlyActive = false
        }
    }
    val thumbAlpha by animateFloatAsState(
        targetValue = if (isHovered || recentlyActive) 0.55f else 0f,
        animationSpec = tween(durationMillis = if (isHovered || recentlyActive) 120 else 320),
        label = "tepui-vscroll-alpha",
    )
    var trackHeightPx by remember { mutableFloatStateOf(1f) }
    val thumbHeightDp = 44.dp
    val thumbHeightPx = with(density) { thumbHeightDp.toPx() }
    val usableTrackPx = (trackHeightPx - thumbHeightPx).coerceAtLeast(1f)
    val fraction = (scrollState.value.toFloat() / scrollState.maxValue.toFloat()).coerceIn(0f, 1f)
    val thumbOffsetPx = (fraction * usableTrackPx).roundToInt()

    Box(
        modifier = modifier
            .width(10.dp)
            .fillMaxHeight()
            .padding(vertical = 4.dp, horizontal = 2.dp)
            .onSizeChanged { trackHeightPx = it.height.toFloat().coerceAtLeast(1f) }
            .tepBarInput(onHover = { isHovered = it }) { moved ->
                val dragAmount = moved.y
                recentlyActive = true
                val deltaScroll = (dragAmount / usableTrackPx) * scrollState.maxValue
                scope.launch { scrollState.scrollBy(deltaScroll) }
            },
    ) {
        Box(
            modifier = Modifier
                .offset { IntOffset(0, thumbOffsetPx) }
                .fillMaxWidth()
                .height(thumbHeightDp)
                .alpha(thumbAlpha)
                .clip(RoundedCornerShape(3.dp))
                .background(MaterialTheme.colorScheme.onSurfaceVariant),
        )
    }
}

/**
 * Auto-hiding, draggable Material 3 horizontal scrollbar for `ScrollState`.
 */
@Composable
internal fun TepHorizontalScrollbar(
    scrollState: ScrollState,
    modifier: Modifier = Modifier,
) {
    if (scrollState.maxValue <= 0 || scrollState.maxValue == Int.MAX_VALUE) return
    val scope = rememberCoroutineScope()
    val density = LocalDensity.current
    var isHovered by remember { mutableStateOf(false) }
    var recentlyActive by remember { mutableStateOf(false) }
    val flashes = LocalTepScrollBarFlashes.current
    LaunchedEffect(flashes) {
        if (flashes > 0) {
            recentlyActive = true
            delay(1500)
            recentlyActive = false
        }
    }
    LaunchedEffect(scrollState.isScrollInProgress, scrollState.value) {
        if (scrollState.isScrollInProgress) {
            recentlyActive = true
        } else if (recentlyActive) {
            delay(900)
            recentlyActive = false
        }
    }
    val thumbAlpha by animateFloatAsState(
        targetValue = if (isHovered || recentlyActive) 0.55f else 0f,
        animationSpec = tween(durationMillis = if (isHovered || recentlyActive) 120 else 320),
        label = "tepui-hscroll-alpha",
    )
    var trackWidthPx by remember { mutableFloatStateOf(1f) }
    val thumbWidthDp = 48.dp
    val thumbWidthPx = with(density) { thumbWidthDp.toPx() }
    val usableTrackPx = (trackWidthPx - thumbWidthPx).coerceAtLeast(1f)
    val fraction = (scrollState.value.toFloat() / scrollState.maxValue.toFloat()).coerceIn(0f, 1f)
    val thumbOffsetPx = (fraction * usableTrackPx).roundToInt()

    Box(
        modifier = modifier
            .height(10.dp)
            .fillMaxWidth()
            .padding(horizontal = 4.dp, vertical = 2.dp)
            .onSizeChanged { trackWidthPx = it.width.toFloat().coerceAtLeast(1f) }
            .tepBarInput(onHover = { isHovered = it }) { moved ->
                val dragAmount = moved.x
                recentlyActive = true
                val deltaScroll = (dragAmount / usableTrackPx) * scrollState.maxValue
                scope.launch { scrollState.scrollBy(deltaScroll) }
            },
    ) {
        Box(
            modifier = Modifier
                .offset { IntOffset(thumbOffsetPx, 0) }
                .fillMaxHeight()
                .width(thumbWidthDp)
                .alpha(thumbAlpha)
                .clip(RoundedCornerShape(3.dp))
                .background(MaterialTheme.colorScheme.onSurfaceVariant),
        )
    }
}

/**
 * Auto-hiding, draggable Material 3 vertical scrollbar for `LazyListState` (`List` and `Table`).
 * Only renders when content genuinely overflows the viewport so short lists never show an overlapping thumb.
 */
@Composable
internal fun TepLazyVerticalScrollbar(
    listState: LazyListState,
    totalItemCount: Int,
    modifier: Modifier = Modifier,
) {
    val visibleCount by remember(listState) {
        derivedStateOf { listState.layoutInfo.visibleItemsInfo.size }
    }
    val canScroll by remember(listState) {
        derivedStateOf { listState.canScrollForward || listState.canScrollBackward }
    }
    if (totalItemCount <= 0 || visibleCount <= 0 || totalItemCount <= visibleCount || !canScroll) return
    val scope = rememberCoroutineScope()
    val density = LocalDensity.current
    var isHovered by remember { mutableStateOf(false) }
    var recentlyActive by remember { mutableStateOf(false) }
    val flashes = LocalTepScrollBarFlashes.current
    LaunchedEffect(flashes) {
        if (flashes > 0) {
            recentlyActive = true
            delay(1500)
            recentlyActive = false
        }
    }
    LaunchedEffect(listState) {
        snapshotFlow { listState.isScrollInProgress to listState.firstVisibleItemIndex }
            .collect { (scrolling, _) ->
                if (scrolling) {
                    recentlyActive = true
                } else if (recentlyActive) {
                    delay(900)
                    recentlyActive = false
                }
            }
    }
    val thumbAlpha by animateFloatAsState(
        targetValue = if (isHovered || recentlyActive) 0.55f else 0f,
        animationSpec = tween(durationMillis = if (isHovered || recentlyActive) 120 else 320),
        label = "tepui-lazyscroll-alpha",
    )
    var trackHeightPx by remember { mutableFloatStateOf(1f) }
    val thumbHeightDp = 44.dp
    val thumbHeightPx = with(density) { thumbHeightDp.toPx() }
    val usableTrackPx = (trackHeightPx - thumbHeightPx).coerceAtLeast(1f)
    val maxScrollIndex = (totalItemCount - visibleCount.coerceAtLeast(1)).coerceAtLeast(1)

    Box(
        modifier = modifier
            .width(10.dp)
            .fillMaxHeight()
            .padding(vertical = 4.dp, horizontal = 2.dp)
            .onSizeChanged { trackHeightPx = it.height.toFloat().coerceAtLeast(1f) }
            .tepBarInput(onHover = { isHovered = it }) { moved ->
                val dragAmount = moved.y
                recentlyActive = true
                val indexDelta = (dragAmount / usableTrackPx) * maxScrollIndex
                val target = (listState.firstVisibleItemIndex + indexDelta.roundToInt())
                    .coerceIn(0, (totalItemCount - 1).coerceAtLeast(0))
                scope.launch { listState.scrollToItem(target) }
            },
    ) {
        Box(
            modifier = Modifier
                .offset {
                    val fraction = (listState.firstVisibleItemIndex.toFloat() / maxScrollIndex.toFloat())
                        .coerceIn(0f, 1f)
                    IntOffset(0, (fraction * usableTrackPx).roundToInt())
                }
                .fillMaxWidth()
                .height(thumbHeightDp)
                .alpha(thumbAlpha)
                .clip(RoundedCornerShape(3.dp))
                .background(MaterialTheme.colorScheme.onSurfaceVariant),
        )
    }
}

internal tailrec fun Context.findActivity(): Activity? = when (this) {
    is Activity -> this
    is ContextWrapper -> baseContext.findActivity()
    else -> null
}

/**
 * Drag-and-drop source supporting both touch long-press and desktop mouse drag (past touch slop),
 * exporting cross-window `DRAG_FLAG_GLOBAL | DRAG_FLAG_GLOBAL_URI_READ` transfer flags.
 */
@OptIn(ExperimentalFoundationApi::class)
internal fun Modifier.tepDraggableSource(payload: String, store: TepStore, bridge: TepEventBridge, view: View): Modifier =
    dragAndDropSource(block = {
        awaitEachGesture {
            val down = awaitFirstDown(requireUnconsumed = false)
            val isMouse = down.type == PointerType.Mouse
            val touchSlop = viewConfiguration.touchSlop
            val longPressTimeoutMs = viewConfiguration.longPressTimeoutMillis
            var shouldStart = false

            if (isMouse) {
                while (true) {
                    val event = awaitPointerEvent()
                    val change = event.changes.firstOrNull { it.id == down.id } ?: break
                    if (!change.pressed) break
                    if ((change.position - down.position).getDistance() > touchSlop) {
                        change.consume()
                        shouldStart = true
                        break
                    }
                }
            } else {
                val liftedEarly = withTimeoutOrNull(longPressTimeoutMs) {
                    while (true) {
                        val event = awaitPointerEvent()
                        val change = event.changes.firstOrNull { it.id == down.id } ?: return@withTimeoutOrNull true
                        if (!change.pressed) return@withTimeoutOrNull true
                        if ((change.position - down.position).getDistance() > touchSlop * 2f) {
                            return@withTimeoutOrNull true
                        }
                    }
                }
                if (liftedEarly == null) {
                    shouldStart = true
                }
            }

            if (shouldStart) {
                store.dragAnswer = null
                bridge.onDragBegan(payload, (down.position.x / density).toDouble(), (down.position.y / density).toDouble())
                val answer = store.dragAnswer ?: TepDragAnswer(payload)
                if (answer.text == null) return@awaitEachGesture
                store.isDragging = true
                val clip = ClipData.newPlainText("tepui", answer.text)
                val flags = View.DRAG_FLAG_GLOBAL or View.DRAG_FLAG_GLOBAL_URI_READ
                val shadow = answer.picture?.let { tepDragShadow(it, density) }
                if (shadow == null || !view.startDragAndDrop(clip, shadow, null, flags)) {
                    startTransfer(DragAndDropTransferData(clipData = clip, flags = flags))
                }
            }
        }
    })

/** The app's own picture, around the finger. */
private fun tepDragShadow(picture: TepDragPicture, density: Float): View.DragShadowBuilder? {
    val bitmap = decode(picture.image) ?: return null
    val width = (picture.width * density).roundToInt().coerceAtLeast(1)
    val height = (picture.height * density).roundToInt().coerceAtLeast(1)
    return object : View.DragShadowBuilder() {
        override fun onProvideShadowMetrics(size: Point, touch: Point) {
            size.set(width, height)
            touch.set(width / 2, height / 2)
        }

        override fun onDrawShadow(canvas: Canvas) {
            canvas.drawBitmap(bitmap, null, Rect(0, 0, width, height), Paint(Paint.FILTER_BITMAP_FLAG))
        }
    }
}

/** Around everything: tells Swift when a drag of this app is over, wherever it ended. */
@OptIn(ExperimentalFoundationApi::class)
@Composable
internal fun Modifier.tepDragEnds(store: TepStore, bridge: TepEventBridge): Modifier {
    val target = remember(store, bridge) {
        object : DragAndDropTarget {
            override fun onDrop(event: DragAndDropEvent) = false

            override fun onEnded(event: DragAndDropEvent) {
                if (!store.isDragging) return
                store.isDragging = false
                bridge.onDragEnded(event.toAndroidDragEvent().result)
            }
        }
    }
    return dragAndDropTarget(shouldStartDragAndDrop = { store.isDragging }, target = target)
}

/**
 * Extracts dropped plain text and cross-window `content://` URI payloads, requesting temporary
 * `DragAndDropPermissions` from the host [Activity] and streaming any `content://` URI into a
 * private cache copy so Swift receives a readable local file path.
 */
internal fun extractDroppedItems(
    context: Context,
    event: DragAndDropEvent,
): List<String> {
    val androidEvent = event.toAndroidDragEvent()
    val clipData = androidEvent.clipData ?: return emptyList()
    val permissions = context.findActivity()?.requestDragAndDropPermissions(androidEvent)
    return try {
        buildList {
            for (i in 0 until clipData.itemCount) {
                val item = clipData.getItemAt(i)
                val uri = item.uri
                if (uri != null && uri.scheme == "content") {
                    val copied = copyContentUriToCache(context, uri)
                    add(copied ?: uri.toString())
                } else {
                    val value = item.text?.toString() ?: uri?.toString()
                    if (!value.isNullOrEmpty()) add(value)
                }
            }
        }
    } finally {
        permissions?.release()
    }
}

private fun copyContentUriToCache(context: Context, uri: Uri): String? {
    return runCatching {
        val dropDir = File(context.cacheDir, "tepui-drops").apply { mkdirs() }
        val displayName = queryDisplayName(context, uri)
            ?.replace(Regex("[^A-Za-z0-9._-]"), "_")
            ?.takeIf { it.isNotBlank() }
            ?: "drop_${System.currentTimeMillis()}"
        val outFile = File(dropDir, "${System.currentTimeMillis()}_$displayName")
        context.contentResolver.openInputStream(uri)?.use { input ->
            outFile.outputStream().use { output ->
                input.copyTo(output)
            }
        } ?: return null
        outFile.absolutePath
    }.getOrNull()
}

internal fun queryDisplayName(context: Context, uri: Uri): String? {
    return runCatching {
        context.contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
            ?.use { cursor ->
                if (cursor.moveToFirst()) {
                    val idx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    if (idx >= 0) cursor.getString(idx) else null
                } else {
                    null
                }
            }
    }.getOrNull()
}
