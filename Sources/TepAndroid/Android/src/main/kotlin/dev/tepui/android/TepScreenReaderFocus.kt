package dev.tepui.android

import android.content.Context
import android.view.View
import android.view.ViewGroup
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityManager
import android.view.accessibility.AccessibilityNodeInfo
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Modifier
import androidx.compose.ui.node.RootForTest
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.semantics.SemanticsNode
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.semantics.SemanticsPropertyKey
import androidx.compose.ui.semantics.getOrNull
import androidx.compose.ui.semantics.semantics
import java.util.WeakHashMap

private val HandleKey = SemanticsPropertyKey<Long>("TepHandle")

/**
 * TalkBack's focus, which is not the keyboard's. Compose has no API for it, so this asks for it as
 * TalkBack does, and learns of changes from the events that Compose sends.
 */
private class TepScreenReaderFocus(private val view: View) {
    val watchers = mutableMapOf<Long, (Boolean) -> Unit>()

    init {
        (view.parent as? ViewGroup)?.accessibilityDelegate = object : View.AccessibilityDelegate() {
            override fun onRequestSendAccessibilityEvent(host: ViewGroup, child: View, event: AccessibilityEvent): Boolean {
                if (event.eventType == AccessibilityEvent.TYPE_VIEW_ACCESSIBILITY_FOCUSED ||
                    event.eventType == AccessibilityEvent.TYPE_VIEW_ACCESSIBILITY_FOCUS_CLEARED
                ) {
                    // Compose sends it before it has changed its own state.
                    view.post { watchers.toMap().forEach { (handle, tell) -> tell(hasFocus(handle)) } }
                }
                return super.onRequestSendAccessibilityEvent(host, child, event)
            }
        }
    }

    val isInUse: Boolean
        get() = (view.context.getSystemService(Context.ACCESSIBILITY_SERVICE) as? AccessibilityManager)?.isTouchExplorationEnabled == true

    fun move(handle: Long, focuses: Boolean): Boolean {
        val id = target(handle) ?: return false
        val action = if (focuses) AccessibilityNodeInfo.ACTION_ACCESSIBILITY_FOCUS else AccessibilityNodeInfo.ACTION_CLEAR_ACCESSIBILITY_FOCUS
        view.accessibilityNodeProvider?.performAction(id, action, null)
        return hasFocus(handle) == focuses
    }

    private fun hasFocus(handle: Long): Boolean =
        target(handle)?.let { view.accessibilityNodeProvider?.createAccessibilityNodeInfo(it) }?.isAccessibilityFocused == true

    /** What is read for the view: itself, or the first in it if it is only a container. */
    private fun target(handle: Long): Int? {
        fun find(node: SemanticsNode, matches: (SemanticsNode) -> Boolean): SemanticsNode? =
            if (matches(node)) node else node.children.firstNotNullOfOrNull { find(it, matches) }
        val root = (view as? RootForTest)?.semanticsOwner?.rootSemanticsNode ?: return null
        val node = find(root) { it.config.getOrNull(HandleKey) == handle } ?: return null
        val read = find(node) {
            SemanticsProperties.Text in it.config || SemanticsProperties.ContentDescription in it.config ||
                SemanticsProperties.EditableText in it.config || SemanticsActions.OnClick in it.config
        }
        return (read ?: node).id
    }

    companion object {
        private val all = WeakHashMap<View, TepScreenReaderFocus>()
        fun of(view: View) = all.getOrPut(view) { TepScreenReaderFocus(view) }
    }
}

/** `.accessibilityFocused`: the entry among the actions says whether the view should have it. */
@Composable
internal fun Modifier.tepAccessibilityFocus(handle: Long, node: TepWidgetNode, bridge: TepEventBridge): Modifier {
    val index = node.accessibilityActions.indexOfFirst { it.startsWith("focus:") }
    if (index < 0) return this
    val wants = node.accessibilityActions[index] == "focus:true"
    val focus = TepScreenReaderFocus.of(LocalView.current)
    val has = remember(handle) { booleanArrayOf(false) }
    val tell by rememberUpdatedState { now: Boolean -> bridge.onAccessibilityAction(handle, index, now) }
    DisposableEffect(handle, focus) {
        focus.watchers[handle] = { now ->
            if (now != has[0]) {
                has[0] = now
                tell(now)
            }
        }
        onDispose { focus.watchers.remove(handle) }
    }
    LaunchedEffect(handle, wants, focus) {
        if (wants == has[0]) return@LaunchedEffect
        // A view that has just come takes a moment to be known.
        for (attempt in 0 until 10) {
            if (!focus.isInUse) break
            withFrameNanos {}
            if (focus.move(handle, wants)) return@LaunchedEffect
        }
        // Without a screen reader nothing has its focus.
        if (wants) tell(false)
    }
    return semantics { this[HandleKey] = handle }
}
