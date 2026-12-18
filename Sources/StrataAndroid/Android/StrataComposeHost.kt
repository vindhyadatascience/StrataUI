package dev.strataui.android

import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp

/**
 * Minimal reactive Jetpack Compose (Material 3) host driven by StrataCore's native Swift reconciler.
 *
 * Instead of transpiling Swift to Kotlin or reimplementing SwiftUI in Kotlin, Swift runs natively
 * via the official Swift SDK for Android and pushes compact widget diffs into [StrataStore].
 * Because [StrataStore.nodes] is a Compose [SnapshotStateMap], mutating a single node recomposes
 * only that specific widget.
 */
data class StrataWidgetNode(
    val handle: Long,
    val kind: String,
    val text: String? = null,
    val title: String? = null,
    val placeholder: String? = null,
    val isOn: Boolean = false,
    val isDisabled: Boolean = false,
    val spacingDp: Float = 8f,
    val children: List<Long> = emptyList(),
)

interface StrataNativeBridge {
    fun onClick(handle: Long)
    fun onBoolChanged(handle: Long, value: Boolean)
    fun onTextChanged(handle: Long, value: String)
}

class StrataStore {
    val nodes = mutableStateMapOf<Long, StrataWidgetNode>()
    var rootHandle by mutableStateOf<Long?>(null)
}

@Composable
fun StrataComposeHost(
    store: StrataStore,
    bridge: StrataNativeBridge,
    modifier: Modifier = Modifier,
) {
    val root = store.rootHandle
    Box(modifier = modifier.fillMaxSize()) {
        if (root != null) {
            StrataRenderNode(handle = root, store = store, bridge = bridge)
        }
    }
}

@Composable
private fun StrataRenderNode(
    handle: Long,
    store: StrataStore,
    bridge: StrataNativeBridge,
) {
    val node = store.nodes[handle] ?: return
    when (node.kind) {
        "text" -> Text(text = node.text.orEmpty())
        "button" -> Button(
            onClick = { bridge.onClick(handle) },
            enabled = !node.isDisabled,
        ) {
            Text(text = node.title.orEmpty())
        }
        "toggle" -> Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            Text(text = node.title.orEmpty())
            Switch(
                checked = node.isOn,
                enabled = !node.isDisabled,
                onCheckedChange = { bridge.onBoolChanged(handle, it) },
            )
        }
        "textField" -> OutlinedTextField(
            value = node.text.orEmpty(),
            onValueChange = { bridge.onTextChanged(handle, it) },
            placeholder = node.placeholder?.let { { Text(it) } },
            enabled = !node.isDisabled,
        )
        "divider" -> HorizontalDivider()
        "progress" -> CircularProgressIndicator()
        "spacer" -> Spacer(modifier = Modifier.defaultMinSize(minWidth = 8.dp, minHeight = 8.dp))
        "vStack", "section", "group" -> Column(
            verticalArrangement = Arrangement.spacedBy(node.spacingDp.dp),
        ) {
            node.children.forEach { child -> StrataRenderNode(child, store, bridge) }
        }
        "hStack" -> Row(
            horizontalArrangement = Arrangement.spacedBy(node.spacingDp.dp),
        ) {
            node.children.forEach { child -> StrataRenderNode(child, store, bridge) }
        }
        "zStack" -> Box {
            node.children.forEach { child -> StrataRenderNode(child, store, bridge) }
        }
        "list" -> LazyColumn(verticalArrangement = Arrangement.spacedBy(4.dp)) {
            items(node.children, key = { it }) { child ->
                StrataRenderNode(child, store, bridge)
            }
        }
        else -> Column {
            node.children.forEach { child -> StrataRenderNode(child, store, bridge) }
        }
    }
}
