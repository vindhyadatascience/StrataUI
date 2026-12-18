package dev.strataui.android

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

/**
 * Top-level Material 3 Jetpack Compose host for StrataUI.
 *
 * Can serve as the root of an Android `ComponentActivity` OR be embedded incrementally
 * inside any existing Skip / Kotlin Compose screen (`NavHost`, tab, or dialog).
 */
@Composable
fun StrataComposeHost(
    store: StrataStore,
    bridge: StrataEventBridge,
    modifier: Modifier = Modifier,
) {
    val root = store.rootHandle
    Surface(modifier = modifier.fillMaxSize()) {
        if (root != null) {
            StrataRenderNode(handle = root, store = store, bridge = bridge)
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun StrataRenderNode(
    handle: Long,
    store: StrataStore,
    bridge: StrataEventBridge,
) {
    val node = store.nodes[handle] ?: return
    val baseModifier = node.toComposeModifier()

    when (node.kind) {
        "text" -> Text(
            text = node.text.orEmpty(),
            modifier = baseModifier,
            color = node.foregroundColor ?: Color.Unspecified,
            fontSize = node.fontSizeSp?.sp ?: MaterialTheme.typography.bodyMedium.fontSize,
            fontWeight = if (node.isBold) FontWeight.Bold else null,
            fontStyle = if (node.isItalic) FontStyle.Italic else null,
            fontFamily = if (node.isMonospaced) FontFamily.Monospace else null,
            maxLines = node.lineLimit ?: Int.MAX_VALUE,
        )

        "button", "navigationLink" -> {
            val isDestructive = node.buttonRole == "destructive"
            val colors = if (isDestructive) {
                ButtonDefaults.buttonColors(containerColor = MaterialTheme.colorScheme.error)
            } else {
                ButtonDefaults.buttonColors()
            }
            val content: @Composable RowScope.() -> Unit = {
                if (node.children.isNotEmpty()) {
                    node.children.forEach { child -> StrataRenderNode(child, store, bridge) }
                } else {
                    node.materialIcon?.let { iconName ->
                        Icon(resolveMaterialIcon(iconName), contentDescription = node.title)
                        Spacer(Modifier.width(6.dp))
                    }
                    Text(node.title.orEmpty())
                }
            }
            when (node.buttonStyle) {
                "bordered" -> OutlinedButton(
                    onClick = { bridge.onClick(handle) },
                    enabled = !node.isDisabled,
                    modifier = baseModifier,
                    content = content,
                )
                "plain", "borderless" -> TextButton(
                    onClick = { bridge.onClick(handle) },
                    enabled = !node.isDisabled,
                    modifier = baseModifier,
                    content = content,
                )
                else -> Button(
                    onClick = { bridge.onClick(handle) },
                    enabled = !node.isDisabled,
                    colors = colors,
                    modifier = baseModifier,
                    content = content,
                )
            }
        }

        "toggle" -> Row(
            modifier = baseModifier.fillMaxWidth(),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.SpaceBetween,
        ) {
            Text(node.title.orEmpty())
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
            singleLine = true,
            modifier = baseModifier.fillMaxWidth(),
        )

        "secureField" -> OutlinedTextField(
            value = node.text.orEmpty(),
            onValueChange = { bridge.onTextChanged(handle, it) },
            placeholder = node.placeholder?.let { { Text(it) } },
            visualTransformation = PasswordVisualTransformation(),
            enabled = !node.isDisabled,
            singleLine = true,
            modifier = baseModifier.fillMaxWidth(),
        )

        "textEditor" -> OutlinedTextField(
            value = node.text.orEmpty(),
            onValueChange = { bridge.onTextChanged(handle, it) },
            enabled = !node.isDisabled,
            minLines = 3,
            modifier = baseModifier.fillMaxWidth(),
        )

        "slider" -> Slider(
            value = node.doubleValue.toFloat(),
            onValueChange = { bridge.onDoubleChanged(handle, it.toDouble()) },
            valueRange = node.rangeLower.toFloat()..node.rangeUpper.toFloat(),
            enabled = !node.isDisabled,
            modifier = baseModifier.fillMaxWidth(),
        )

        "stepper" -> Row(
            modifier = baseModifier,
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            Text(node.title.orEmpty(), modifier = Modifier.weight(1f))
            FilledTonalIconButton(
                onClick = { bridge.onDoubleChanged(handle, node.doubleValue - node.stepValue) },
                enabled = !node.isDisabled,
            ) {
                Icon(Icons.Rounded.Remove, contentDescription = "Decrement")
            }
            FilledTonalIconButton(
                onClick = { bridge.onDoubleChanged(handle, node.doubleValue + node.stepValue) },
                enabled = !node.isDisabled,
            ) {
                Icon(Icons.Rounded.Add, contentDescription = "Increment")
            }
        }

        "image" -> Icon(
            imageVector = resolveMaterialIcon(node.materialIcon ?: "info"),
            contentDescription = node.title,
            modifier = baseModifier,
            tint = node.foregroundColor ?: LocalContentColor.current,
        )

        "progress" -> CircularProgressIndicator(modifier = baseModifier)
        "divider" -> HorizontalDivider(modifier = baseModifier)
        "spacer" -> Spacer(modifier = baseModifier.defaultMinSize(minWidth = 8.dp, minHeight = 8.dp))
        "color", "shape" -> Box(modifier = baseModifier.defaultMinSize(minWidth = 16.dp, minHeight = 16.dp))

        "link" -> TextButton(
            onClick = { bridge.onClick(handle) },
            modifier = baseModifier,
        ) {
            Text(node.title ?: node.urlString.orEmpty())
        }

        "contentUnavailable" -> Column(
            modifier = baseModifier.fillMaxWidth().padding(24.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            Icon(resolveMaterialIcon(node.materialIcon ?: "info"), contentDescription = null)
            Text(node.title.orEmpty(), style = MaterialTheme.typography.titleMedium)
            node.subtitle?.let {
                Text(it, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            }
        }

        "vStack", "grid", "form", "group" -> Column(
            modifier = baseModifier,
            verticalArrangement = Arrangement.spacedBy(node.spacingDp.dp),
        ) {
            node.children.forEach { child -> StrataRenderNode(child, store, bridge) }
        }

        "hStack", "gridRow" -> Row(
            modifier = baseModifier,
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(node.spacingDp.dp),
        ) {
            node.children.forEach { child -> StrataRenderNode(child, store, bridge) }
        }

        "zStack" -> Box(modifier = baseModifier) {
            node.children.forEach { child -> StrataRenderNode(child, store, bridge) }
        }

        "scrollView" -> Column(modifier = baseModifier.verticalScroll(rememberScrollState())) {
            node.children.forEach { child -> StrataRenderNode(child, store, bridge) }
        }

        "list" -> LazyColumn(
            modifier = baseModifier.fillMaxWidth(),
            verticalArrangement = Arrangement.spacedBy(4.dp),
        ) {
            itemsIndexed(node.children, key = { _, id -> id }) { _, child ->
                StrataRenderNode(child, store, bridge)
            }
        }

        "section", "groupBox" -> ElevatedCard(modifier = baseModifier.fillMaxWidth()) {
            Column(
                modifier = Modifier.padding(12.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                node.title?.let {
                    Text(it, style = MaterialTheme.typography.titleSmall)
                }
                node.children.forEach { child -> StrataRenderNode(child, store, bridge) }
            }
        }

        "disclosureGroup" -> OutlinedCard(modifier = baseModifier.fillMaxWidth()) {
            Column(modifier = Modifier.padding(12.dp)) {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clickable { bridge.onBoolChanged(handle, !node.isExpanded) },
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Text(node.title.orEmpty(), style = MaterialTheme.typography.titleSmall)
                    Icon(
                        if (node.isExpanded) Icons.Rounded.KeyboardArrowDown else Icons.Rounded.ChevronRight,
                        contentDescription = null,
                    )
                }
                if (node.isExpanded) {
                    Spacer(Modifier.height(8.dp))
                    node.children.forEach { child -> StrataRenderNode(child, store, bridge) }
                }
            }
        }

        "table" -> Column(modifier = baseModifier.fillMaxWidth()) {
            if (node.columnTitles.isNotEmpty()) {
                Row(
                    modifier = Modifier.fillMaxWidth().padding(horizontal = 8.dp, vertical = 6.dp),
                    horizontalArrangement = Arrangement.spacedBy(12.dp),
                ) {
                    node.columnTitles.forEach { col ->
                        Text(col, fontWeight = FontWeight.SemiBold, modifier = Modifier.weight(1f))
                    }
                }
                HorizontalDivider()
            }
            LazyColumn(modifier = Modifier.fillMaxWidth()) {
                itemsIndexed(node.children, key = { _, id -> id }) { idx, rowHandle ->
                    val rowNode = store.nodes[rowHandle]
                    val bg = if (rowNode?.isSelected == true) {
                        MaterialTheme.colorScheme.secondaryContainer
                    } else {
                        Color.Transparent
                    }
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .background(bg)
                            .clickable { bridge.onSelectionChanged(handle, idx) }
                            .padding(horizontal = 8.dp, vertical = 8.dp),
                        horizontalArrangement = Arrangement.spacedBy(12.dp),
                    ) {
                        rowNode?.children?.forEach { cellHandle ->
                            Box(modifier = Modifier.weight(1f)) {
                                StrataRenderNode(cellHandle, store, bridge)
                            }
                        }
                    }
                }
            }
        }

        "navigationSplitView" -> BoxWithConstraints(modifier = baseModifier.fillMaxSize()) {
            val isExpandedWidth = maxWidth >= 600.dp
            val sidebar = node.children.getOrNull(0)
            val detail = node.children.getOrNull(1)
            if (isExpandedWidth) {
                Row(modifier = Modifier.fillMaxSize()) {
                    if (sidebar != null) {
                        Surface(
                            tonalElevation = 2.dp,
                            modifier = Modifier.width(260.dp).fillMaxHeight(),
                        ) {
                            StrataRenderNode(sidebar, store, bridge)
                        }
                    }
                    Box(modifier = Modifier.weight(1f).fillMaxHeight()) {
                        if (detail != null) {
                            StrataRenderNode(detail, store, bridge)
                        }
                    }
                }
            } else {
                Box(modifier = Modifier.fillMaxSize()) {
                    if (detail != null) {
                        StrataRenderNode(detail, store, bridge)
                    } else if (sidebar != null) {
                        StrataRenderNode(sidebar, store, bridge)
                    }
                }
            }
        }

        "navigationStack" -> Scaffold(
            modifier = baseModifier,
            topBar = {
                val title = node.navigationTitle
                    ?: node.children.firstOrNull()?.let { store.nodes[it]?.navigationTitle }
                if (title != null) {
                    TopAppBar(title = { Text(title) })
                }
            },
        ) { innerPadding ->
            Box(modifier = Modifier.padding(innerPadding).fillMaxSize()) {
                node.children.forEach { child -> StrataRenderNode(child, store, bridge) }
            }
        }

        "sheet" -> {
            val baseChild = node.children.getOrNull(0)
            val sheetChild = node.children.getOrNull(1)
            Box(modifier = baseModifier) {
                if (baseChild != null) {
                    StrataRenderNode(baseChild, store, bridge)
                }
                if (node.isPresented && sheetChild != null) {
                    ModalBottomSheet(onDismissRequest = { bridge.onClick(handle) }) {
                        StrataRenderNode(sheetChild, store, bridge)
                    }
                }
            }
        }

        "alert" -> {
            val baseChild = node.children.getOrNull(0)
            Box(modifier = baseModifier) {
                if (baseChild != null) {
                    StrataRenderNode(baseChild, store, bridge)
                }
                if (node.isPresented) {
                    AlertDialog(
                        onDismissRequest = { bridge.onClick(handle) },
                        title = { Text(node.alertTitle.orEmpty()) },
                        text = node.alertMessage?.let { { Text(it) } },
                        confirmButton = {
                            TextButton(onClick = { bridge.onClick(handle) }) { Text("OK") }
                        },
                    )
                }
            }
        }

        else -> Column(modifier = baseModifier) {
            node.children.forEach { child -> StrataRenderNode(child, store, bridge) }
        }
    }
}

private fun StrataWidgetNode.toComposeModifier(): Modifier {
    var mod: Modifier = Modifier
    padding?.let { p ->
        mod = mod.padding(
            start = p.leading.dp,
            top = p.top.dp,
            end = p.trailing.dp,
            bottom = p.bottom.dp,
        )
    }
    cornerRadiusDp?.let { r ->
        mod = mod.clip(RoundedCornerShape(r.dp))
    }
    backgroundColor?.let { bg ->
        mod = mod.background(bg)
    }
    if (opacity < 1f) {
        mod = mod.alpha(opacity)
    }
    return mod
}

private fun resolveMaterialIcon(name: String): ImageVector = when (name) {
    "add" -> Icons.Rounded.Add
    "remove" -> Icons.Rounded.Remove
    "search" -> Icons.Rounded.Search
    "settings" -> Icons.Rounded.Settings
    "menu" -> Icons.Rounded.Menu
    "chevron_left" -> Icons.Rounded.ChevronLeft
    "chevron_right" -> Icons.Rounded.ChevronRight
    "close" -> Icons.Rounded.Close
    "check" -> Icons.Rounded.Check
    "delete" -> Icons.Rounded.Delete
    "share" -> Icons.Rounded.Share
    "description" -> Icons.Rounded.Description
    "folder" -> Icons.Rounded.Folder
    "refresh" -> Icons.Rounded.Refresh
    "info" -> Icons.Rounded.Info
    "warning" -> Icons.Rounded.Warning
    "account_circle" -> Icons.Rounded.AccountCircle
    "star" -> Icons.Rounded.Star
    "star_border" -> Icons.Rounded.StarBorder
    "format_list_bulleted" -> Icons.Rounded.List
    "grid_view" -> Icons.Rounded.GridView
    "bar_chart" -> Icons.Rounded.BarChart
    "tune" -> Icons.Rounded.Tune
    "home" -> Icons.Rounded.Home
    else -> Icons.Rounded.Info
}
