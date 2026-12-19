package dev.strataui.android

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import org.json.JSONArray
import org.json.JSONObject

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
    DisposableEffect(bridge) {
        val jniBridge = bridge as? StrataJniBridge
        jniBridge?.startAsyncWakeups()
        onDispose {
            jniBridge?.stopAsyncWakeups()
        }
    }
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
            keyboardOptions = KeyboardOptions(imeAction = ImeAction.Done),
            keyboardActions = KeyboardActions(onDone = { bridge.onClick(handle) }),
            modifier = baseModifier.fillMaxWidth(),
        )

        "searchBar" -> Column(modifier = baseModifier.fillMaxWidth()) {
            OutlinedTextField(
                value = node.text.orEmpty(),
                onValueChange = { bridge.onTextChanged(handle, it) },
                placeholder = { Text(node.placeholder ?: "Search") },
                leadingIcon = { Icon(Icons.Rounded.Search, contentDescription = "Search") },
                singleLine = true,
                modifier = Modifier.fillMaxWidth(),
            )
            node.children.forEach { child -> StrataRenderNode(child, store, bridge) }
        }

        "picker" -> {
            if (node.pickerStyle == "segmented") {
                Row(
                    modifier = baseModifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(6.dp),
                ) {
                    node.options.forEachIndexed { idx, opt ->
                        FilterChip(
                            selected = idx == node.selectedIndex,
                            onClick = { bridge.onSelectionChanged(handle, idx) },
                            label = { Text(opt) },
                        )
                    }
                }
            } else {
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
                        label = node.title?.let { { Text(it) } },
                        trailingIcon = { ExposedDropdownMenuDefaults.TrailingIcon(expanded = expanded) },
                        modifier = Modifier.menuAnchor().fillMaxWidth(),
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

        "progress" -> {
            if (node.hasDoubleValue) {
                val denom = (node.rangeUpper - node.rangeLower).coerceAtLeast(0.0001)
                val fraction = ((node.doubleValue - node.rangeLower) / denom).toFloat().coerceIn(0f, 1f)
                LinearProgressIndicator(progress = { fraction }, modifier = baseModifier.fillMaxWidth())
            } else {
                CircularProgressIndicator(modifier = baseModifier)
            }
        }

        "gauge" -> Column(modifier = baseModifier.fillMaxWidth()) {
            node.title?.let { Text(it, style = MaterialTheme.typography.labelMedium) }
            val denom = (node.rangeUpper - node.rangeLower).coerceAtLeast(0.0001)
            val fraction = ((node.doubleValue - node.rangeLower) / denom).toFloat().coerceIn(0f, 1f)
            LinearProgressIndicator(progress = { fraction }, modifier = Modifier.fillMaxWidth())
        }

        "linearGradient" -> {
            val colors = node.gradientStops.map { it.color }.ifEmpty { listOf(Color.Transparent, Color.Transparent) }
            Box(
                modifier = baseModifier
                    .defaultMinSize(minWidth = 24.dp, minHeight = 16.dp)
                    .background(Brush.linearGradient(colors)),
            )
        }

        "canvas" -> Canvas(
            modifier = baseModifier.defaultMinSize(minWidth = 100.dp, minHeight = 100.dp),
        ) {
            val raw = node.canvasCommandsJson ?: return@Canvas
            val arr = runCatching { JSONArray(raw) }.getOrNull() ?: return@Canvas
            for (i in 0 until arr.length()) {
                val cmd = arr.optJSONObject(i) ?: continue
                val fillObj = cmd.optJSONObject("fill")
                val strokeObj = cmd.optJSONObject("stroke")
                val payload = fillObj ?: strokeObj ?: continue
                val isStroke = strokeObj != null
                val color = parseCanvasColor(payload.optJSONObject("color"))
                val lineWidth = payload.optDouble("lineWidth", 1.0).toFloat()
                val pathArr = payload.optJSONArray("path") ?: continue
                val path = Path()
                var hasPathOps = false
                for (j in 0 until pathArr.length()) {
                    val el = pathArr.optJSONObject(j) ?: continue
                    el.optJSONObject("move")?.optJSONObject("to")?.let { pt ->
                        path.moveTo(pt.optDouble("x").toFloat(), pt.optDouble("y").toFloat())
                        hasPathOps = true
                    }
                    el.optJSONObject("line")?.optJSONObject("to")?.let { pt ->
                        path.lineTo(pt.optDouble("x").toFloat(), pt.optDouble("y").toFloat())
                        hasPathOps = true
                    }
                    el.optJSONObject("rect")?.optJSONObject("_0")?.let { r ->
                        val o = r.optJSONObject("origin")
                        val s = r.optJSONObject("size")
                        if (o != null && s != null) {
                            val topLeft = Offset(o.optDouble("x").toFloat(), o.optDouble("y").toFloat())
                            val rectSize = Size(s.optDouble("width").toFloat(), s.optDouble("height").toFloat())
                            if (isStroke) {
                                drawRect(color = color, topLeft = topLeft, size = rectSize, style = Stroke(width = lineWidth))
                            } else {
                                drawRect(color = color, topLeft = topLeft, size = rectSize)
                            }
                        }
                    }
                    el.optJSONObject("ellipse")?.optJSONObject("_0")?.let { r ->
                        val o = r.optJSONObject("origin")
                        val s = r.optJSONObject("size")
                        if (o != null && s != null) {
                            val topLeft = Offset(o.optDouble("x").toFloat(), o.optDouble("y").toFloat())
                            val ovalSize = Size(s.optDouble("width").toFloat(), s.optDouble("height").toFloat())
                            if (isStroke) {
                                drawOval(color = color, topLeft = topLeft, size = ovalSize, style = Stroke(width = lineWidth))
                            } else {
                                drawOval(color = color, topLeft = topLeft, size = ovalSize)
                            }
                        }
                    }
                    if (el.has("closeSubpath")) {
                        path.close()
                    }
                }
                if (hasPathOps) {
                    if (isStroke) {
                        drawPath(path = path, color = color, style = Stroke(width = lineWidth))
                    } else {
                        drawPath(path = path, color = color)
                    }
                }
            }
        }

        "lazyVGrid" -> {
            val cols = (node.gridColumnCount ?: 2).coerceAtLeast(1)
            val rows = node.children.chunked(cols)
            Column(
                modifier = baseModifier.fillMaxWidth(),
                verticalArrangement = Arrangement.spacedBy(node.spacingDp.dp),
            ) {
                rows.forEach { rowChildren ->
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.spacedBy(node.spacingDp.dp),
                    ) {
                        rowChildren.forEach { child ->
                            Box(modifier = Modifier.weight(1f)) {
                                StrataRenderNode(child, store, bridge)
                            }
                        }
                    }
                }
            }
        }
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
                if (title != null || node.canGoBack) {
                    TopAppBar(
                        title = { Text(title.orEmpty()) },
                        navigationIcon = {
                            if (node.canGoBack) {
                                IconButton(onClick = { bridge.onClick(handle) }) {
                                    Icon(Icons.Rounded.ChevronLeft, contentDescription = "Back")
                                }
                            }
                        },
                    )
                }
            },
        ) { innerPadding ->
            Box(modifier = Modifier.padding(innerPadding).fillMaxSize()) {
                node.children.forEach { child -> StrataRenderNode(child, store, bridge) }
            }
        }

        "tabView" -> {
            if (node.options.isNotEmpty()) {
                Scaffold(
                    modifier = baseModifier,
                    bottomBar = {
                        NavigationBar {
                            node.options.forEachIndexed { idx, tabTitle ->
                                val iconName = node.tabIcons.getOrNull(idx).orEmpty().ifEmpty { "info" }
                                NavigationBarItem(
                                    selected = idx == node.selectedIndex,
                                    onClick = { bridge.onSelectionChanged(handle, idx) },
                                    icon = { Icon(resolveMaterialIcon(iconName), contentDescription = tabTitle) },
                                    label = { Text(tabTitle) },
                                )
                            }
                        }
                    },
                ) { innerPadding ->
                    Box(modifier = Modifier.padding(innerPadding).fillMaxSize()) {
                        node.children.forEach { child -> StrataRenderNode(child, store, bridge) }
                    }
                }
            } else {
                Column(modifier = baseModifier) {
                    node.children.forEach { child -> StrataRenderNode(child, store, bridge) }
                }
            }
        }

        "sheet", "popover" -> {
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

        "alert", "confirmationDialog" -> {
            val baseChild = node.children.getOrNull(0)
            val actionChildren = node.children.drop(1)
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
                            if (actionChildren.isNotEmpty()) {
                                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                    actionChildren.forEach { child -> StrataRenderNode(child, store, bridge) }
                                }
                            } else {
                                TextButton(onClick = { bridge.onClick(handle) }) { Text("OK") }
                            }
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
    if (borderColor != null && borderWidthDp != null && borderWidthDp > 0f) {
        val shape = RoundedCornerShape((cornerRadiusDp ?: 0f).dp)
        mod = mod.border(borderWidthDp.dp, borderColor, shape)
    }
    if (opacity < 1f) {
        mod = mod.alpha(opacity)
    }
    return mod
}

private fun parseCanvasColor(obj: JSONObject?): Color {
    if (obj == null) return Color.Black
    return Color(
        red = obj.optDouble("red", 0.0).toFloat().coerceIn(0f, 1f),
        green = obj.optDouble("green", 0.0).toFloat().coerceIn(0f, 1f),
        blue = obj.optDouble("blue", 0.0).toFloat().coerceIn(0f, 1f),
        alpha = obj.optDouble("opacity", 1.0).toFloat().coerceIn(0f, 1f),
    )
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
