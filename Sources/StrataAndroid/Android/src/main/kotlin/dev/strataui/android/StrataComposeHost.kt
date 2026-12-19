package dev.strataui.android

import android.graphics.BitmapFactory
import android.util.Base64
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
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
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.RectangleShape
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.semantics.testTag
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.launch
import org.json.JSONArray
import org.json.JSONObject
import java.text.DateFormat
import java.util.Date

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
    val isDark = isSystemInDarkTheme()
    LaunchedEffect(bridge, isDark) {
        (bridge as? StrataJniBridge)?.setColorScheme(isDark)
    }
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

@OptIn(ExperimentalMaterial3Api::class, ExperimentalFoundationApi::class)
@Composable
private fun StrataRenderNode(
    handle: Long,
    store: StrataStore,
    bridge: StrataEventBridge,
) {
    val node = store.nodes[handle] ?: return
    val colorScheme = MaterialTheme.colorScheme
    val baseModifier = node.toComposeModifier(colorScheme)

    when (node.kind) {
        "text" -> Text(
            text = node.text.orEmpty(),
            modifier = baseModifier,
            color = node.foregroundColor?.resolve(colorScheme) ?: Color.Unspecified,
            fontSize = node.fontSizeSp?.sp ?: MaterialTheme.typography.bodyMedium.fontSize,
            fontWeight = if (node.isBold) FontWeight.Bold else null,
            fontStyle = if (node.isItalic) FontStyle.Italic else null,
            fontFamily = if (node.isMonospaced) FontFamily.Monospace else null,
            textAlign = when (node.textAlignment) {
                "center" -> TextAlign.Center
                "trailing" -> TextAlign.End
                "leading" -> TextAlign.Start
                else -> null
            },
            maxLines = node.lineLimit ?: Int.MAX_VALUE,
        )

        "button", "navigationLink" -> {
            val isDestructive = node.buttonRole == "destructive"
            val filledColors = if (isDestructive) {
                ButtonDefaults.buttonColors(containerColor = MaterialTheme.colorScheme.error)
            } else {
                ButtonDefaults.buttonColors()
            }
            val outlinedColors = if (isDestructive) {
                ButtonDefaults.outlinedButtonColors(contentColor = MaterialTheme.colorScheme.error)
            } else {
                ButtonDefaults.outlinedButtonColors()
            }
            val textColors = if (isDestructive) {
                ButtonDefaults.textButtonColors(contentColor = MaterialTheme.colorScheme.error)
            } else {
                ButtonDefaults.textButtonColors()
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
                    colors = outlinedColors,
                    border = if (isDestructive) BorderStroke(1.dp, MaterialTheme.colorScheme.error) else ButtonDefaults.outlinedButtonBorder(enabled = !node.isDisabled),
                    modifier = baseModifier,
                    content = content,
                )
                "plain", "borderless" -> TextButton(
                    onClick = { bridge.onClick(handle) },
                    enabled = !node.isDisabled,
                    colors = textColors,
                    modifier = baseModifier,
                    content = content,
                )
                else -> Button(
                    onClick = { bridge.onClick(handle) },
                    enabled = !node.isDisabled,
                    colors = filledColors,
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

        "image" -> {
            val bitmap = remember(node.imageDataBase64) {
                node.imageDataBase64?.let { b64 ->
                    runCatching {
                        val bytes = Base64.decode(b64, Base64.DEFAULT)
                        BitmapFactory.decodeByteArray(bytes, 0, bytes.size)?.asImageBitmap()
                    }.getOrNull()
                }
            }
            if (bitmap != null) {
                Image(
                    bitmap = bitmap,
                    contentDescription = node.accessibilityLabel ?: node.title,
                    contentScale = if (node.imageContentMode == "fill") ContentScale.Crop else ContentScale.Fit,
                    modifier = baseModifier,
                )
            } else {
                Icon(
                    imageVector = resolveMaterialIcon(node.materialIcon ?: "help_outline"),
                    contentDescription = node.accessibilityLabel ?: node.title,
                    modifier = baseModifier,
                    tint = node.foregroundColor?.resolve(colorScheme)
                        ?: node.tintColor?.resolve(colorScheme)
                        ?: LocalContentColor.current,
                )
            }
        }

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
            val colors = node.gradientStops.map { it.color.resolve(colorScheme) }.ifEmpty { listOf(Color.Transparent, Color.Transparent) }
            val sx = node.gradientStartX ?: 0f
            val sy = node.gradientStartY ?: 0.5f
            val ex = node.gradientEndX ?: 1f
            val ey = node.gradientEndY ?: 0.5f
            Box(
                modifier = baseModifier
                    .defaultMinSize(minWidth = 24.dp, minHeight = 16.dp)
                    .drawBehind {
                        drawRect(
                            brush = Brush.linearGradient(
                                colors = colors,
                                start = Offset(sx * size.width, sy * size.height),
                                end = Offset(ex * size.width, ey * size.height),
                            ),
                        )
                    },
            )
        }

        "radialGradient" -> {
            val colors = node.gradientStops.map { it.color.resolve(colorScheme) }.ifEmpty { listOf(Color.Transparent, Color.Transparent) }
            Box(
                modifier = baseModifier
                    .defaultMinSize(minWidth = 24.dp, minHeight = 16.dp)
                    .background(Brush.radialGradient(colors)),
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
                val color = parseCanvasColor(payload.optJSONObject("color"), colorScheme)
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

        "lazyVGrid" -> BoxWithConstraints(modifier = baseModifier.fillMaxWidth()) {
            val cols = computeLazyGridColumnCount(
                specs = node.gridColumnSpecs,
                fallbackCount = node.gridColumnCount,
                availableWidthDp = maxWidth.value,
                spacingDp = node.spacingDp,
            )
            val rows = node.children.chunked(cols)
            Column(
                modifier = Modifier.fillMaxWidth(),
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
                        repeat(cols - rowChildren.size) {
                            Spacer(modifier = Modifier.weight(1f))
                        }
                    }
                }
            }
        }
        "grid" -> {
            val hSpacing = node.gridHorizontalSpacingDp ?: node.spacingDp
            val maxCols = node.children
                .mapNotNull { store.nodes[it] }
                .filter { it.kind == "gridRow" }
                .maxOfOrNull { it.children.size }
                ?.coerceAtLeast(1) ?: 1
            Column(
                modifier = baseModifier.fillMaxWidth(),
                verticalArrangement = Arrangement.spacedBy(node.spacingDp.dp),
            ) {
                node.children.forEach { childHandle ->
                    val childNode = store.nodes[childHandle]
                    if (childNode?.kind == "gridRow") {
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.spacedBy(hSpacing.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            childNode.children.forEach { cell ->
                                Box(modifier = Modifier.weight(1f)) {
                                    StrataRenderNode(cell, store, bridge)
                                }
                            }
                            repeat((maxCols - childNode.children.size).coerceAtLeast(0)) {
                                Spacer(modifier = Modifier.weight(1f))
                            }
                        }
                    } else {
                        StrataRenderNode(childHandle, store, bridge)
                    }
                }
            }
        }
        "divider" -> HorizontalDivider(
            modifier = baseModifier,
            color = (node.foregroundColor ?: node.fillColor)?.resolve(colorScheme) ?: DividerDefaults.color,
        )
        "spacer" -> Spacer(modifier = baseModifier.defaultMinSize(minWidth = 8.dp, minHeight = 8.dp))
        "color" -> {
            val colorBg = (node.fillColor ?: node.backgroundColor)?.resolve(colorScheme) ?: Color.Transparent
            Box(
                modifier = baseModifier
                    .defaultMinSize(minWidth = 16.dp, minHeight = 16.dp)
                    .background(colorBg),
            )
        }

        "shape" -> {
            val shape = when (node.shapeKind) {
                "circle", "capsule" -> CircleShape
                "roundedRectangle" -> RoundedCornerShape((node.cornerRadiusDp ?: 8f).dp)
                else -> RectangleShape
            }
            var shapeMod = baseModifier
                .defaultMinSize(minWidth = 16.dp, minHeight = 16.dp)
                .clip(shape)
            val fill = (node.fillColor ?: node.backgroundColor)?.resolve(colorScheme)
            if (fill != null) {
                shapeMod = shapeMod.background(fill, shape)
            }
            val stroke = node.strokeColor?.resolve(colorScheme)
            if (stroke != null && node.strokeWidthDp != null && node.strokeWidthDp > 0f) {
                shapeMod = shapeMod.border(node.strokeWidthDp.dp, stroke, shape)
            }
            Box(modifier = shapeMod)
        }

        "menu" -> {
            var expanded by remember { mutableStateOf(false) }
            val hasCustomLabel = node.title.isNullOrEmpty() && node.children.size >= 2
            val customLabel = if (hasCustomLabel) node.children.last() else null
            val rawItems = if (hasCustomLabel) node.children.dropLast(1) else node.children
            val items = rawItems.flatMap { itemHandle ->
                val child = store.nodes[itemHandle]
                if (child != null && child.kind in setOf("group", "vStack") && child.children.isNotEmpty()) {
                    child.children
                } else {
                    listOf(itemHandle)
                }
            }
            Box(modifier = baseModifier) {
                OutlinedButton(
                    onClick = { expanded = true },
                    enabled = !node.isDisabled,
                ) {
                    if (customLabel != null) {
                        StrataRenderNode(customLabel, store, bridge)
                    } else {
                        node.materialIcon?.let { iconName ->
                            Icon(resolveMaterialIcon(iconName), contentDescription = node.title)
                            Spacer(Modifier.width(6.dp))
                        }
                        Text(node.title.orEmpty().ifEmpty { "Menu" })
                    }
                }
                DropdownMenu(
                    expanded = expanded,
                    onDismissRequest = { expanded = false },
                ) {
                    items.forEach { itemHandle ->
                        val itemNode = store.nodes[itemHandle]
                        DropdownMenuItem(
                            text = { Text(itemNode?.title ?: itemNode?.text.orEmpty()) },
                            onClick = {
                                expanded = false
                                bridge.onClick(itemHandle)
                            },
                        )
                    }
                }
            }
        }

        "datePicker" -> {
            var showDialog by remember { mutableStateOf(false) }
            val millis = if (node.doubleValue > 0.0) (node.doubleValue * 1000.0).toLong() else System.currentTimeMillis()
            val formatted = remember(millis) { DateFormat.getDateInstance(DateFormat.MEDIUM).format(Date(millis)) }
            Row(
                modifier = baseModifier.fillMaxWidth(),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween,
            ) {
                Text(node.title.orEmpty().ifEmpty { "Date" })
                OutlinedButton(onClick = { showDialog = true }, enabled = !node.isDisabled) {
                    Text(formatted)
                }
            }
            if (showDialog) {
                val datePickerState = rememberDatePickerState(initialSelectedDateMillis = millis)
                DatePickerDialog(
                    onDismissRequest = { showDialog = false },
                    confirmButton = {
                        TextButton(onClick = {
                            showDialog = false
                            datePickerState.selectedDateMillis?.let { selectedMs ->
                                bridge.onDoubleChanged(handle, selectedMs / 1000.0)
                            }
                        }) { Text("OK") }
                    },
                    dismissButton = {
                        TextButton(onClick = { showDialog = false }) { Text("Cancel") }
                    },
                ) {
                    DatePicker(state = datePickerState)
                }
            }
        }

        "colorPicker" -> {
            val palette = listOf(
                "#FFEF4444" to Color(0xFFEF4444),
                "#FFF97316" to Color(0xFFF97316),
                "#FFEAB308" to Color(0xFFEAB308),
                "#FF22C55E" to Color(0xFF22C55E),
                "#FF3B82F6" to Color(0xFF3B82F6),
                "#FFA855F7" to Color(0xFFA855F7),
            )
            Row(
                modifier = baseModifier.fillMaxWidth(),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween,
            ) {
                Text(node.title.orEmpty().ifEmpty { "Color" })
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    palette.forEach { (hex, swatchColor) ->
                        Box(
                            modifier = Modifier
                                .size(28.dp)
                                .clip(CircleShape)
                                .background(swatchColor)
                                .clickable(enabled = !node.isDisabled) { bridge.onTextChanged(handle, hex) },
                        )
                    }
                }
            }
        }

        "link" -> TextButton(
            onClick = { bridge.onClick(handle) },
            modifier = baseModifier,
        ) {
            Text(node.title ?: node.urlString.orEmpty())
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
                node.children.forEach { child ->
                    StrataRenderNode(child, store, bridge)
                }
            }
        }

        "toolbar" -> {
            val parts = partitionToolbarChildren(node.children, store)
            val hasTopBar = parts.leading.isNotEmpty() || parts.principal.isNotEmpty() || parts.trailing.isNotEmpty()
            Column(modifier = baseModifier.fillMaxSize()) {
                if (hasTopBar) {
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 8.dp, vertical = 4.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(8.dp),
                    ) {
                        Row(
                            horizontalArrangement = Arrangement.spacedBy(6.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            parts.leading.forEach { StrataRenderNode(it, store, bridge) }
                        }
                        Box(
                            modifier = Modifier.weight(1f),
                            contentAlignment = Alignment.Center,
                        ) {
                            Row(
                                horizontalArrangement = Arrangement.spacedBy(6.dp),
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                parts.principal.forEach { StrataRenderNode(it, store, bridge) }
                            }
                        }
                        Row(
                            horizontalArrangement = Arrangement.spacedBy(6.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            parts.trailing.forEach { StrataRenderNode(it, store, bridge) }
                        }
                    }
                    HorizontalDivider()
                }
                Box(modifier = Modifier.weight(1f).fillMaxWidth()) {
                    if (parts.content.size == 1) {
                        StrataRenderNode(parts.content[0], store, bridge)
                    } else if (parts.content.isNotEmpty()) {
                        Column(modifier = Modifier.fillMaxSize()) {
                            parts.content.forEach { StrataRenderNode(it, store, bridge) }
                        }
                    }
                }
                if (parts.bottom.isNotEmpty()) {
                    HorizontalDivider()
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 12.dp, vertical = 6.dp),
                        horizontalArrangement = Arrangement.spacedBy(8.dp, Alignment.CenterHorizontally),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        parts.bottom.forEach { StrataRenderNode(it, store, bridge) }
                    }
                }
            }
        }

        "vStack", "form", "vSplitView", "swipeActions" -> {
            val hasWeightedUnavailable = node.children.count { store.nodes[it]?.kind == "contentUnavailable" } > 1
            Column(
                modifier = if (hasWeightedUnavailable) baseModifier.fillMaxSize() else baseModifier,
                horizontalAlignment = when (node.horizontalAlignment) {
                    "center" -> Alignment.CenterHorizontally
                    "trailing" -> Alignment.End
                    else -> Alignment.Start
                },
                verticalArrangement = Arrangement.spacedBy(node.spacingDp.dp),
            ) {
                node.children.forEach { child ->
                    val childNode = store.nodes[child]
                    when {
                        childNode?.kind == "spacer" -> {
                            val minLen = childNode.minLengthDp
                            val spacerMod = if (minLen != null && minLen > 0f) {
                                Modifier.weight(1f).heightIn(min = minLen.dp)
                            } else {
                                Modifier.weight(1f)
                            }
                            Spacer(modifier = spacerMod)
                        }
                        hasWeightedUnavailable && childNode?.kind == "contentUnavailable" -> {
                            Box(modifier = Modifier.weight(1f).fillMaxWidth(), contentAlignment = Alignment.Center) {
                                StrataRenderNode(child, store, bridge)
                            }
                        }
                        else -> StrataRenderNode(child, store, bridge)
                    }
                }
            }
        }

        "hStack", "gridRow", "hSplitView", "inspector", "lazyHGrid" -> Row(
            modifier = baseModifier,
            verticalAlignment = when (node.verticalAlignment) {
                "top" -> Alignment.Top
                "bottom" -> Alignment.Bottom
                else -> Alignment.CenterVertically
            },
            horizontalArrangement = Arrangement.spacedBy(node.spacingDp.dp),
        ) {
            node.children.forEach { child ->
                val childNode = store.nodes[child]
                if (childNode?.kind == "spacer") {
                    val minLen = childNode.minLengthDp
                    val spacerMod = if (minLen != null && minLen > 0f) {
                        Modifier.weight(1f).widthIn(min = minLen.dp)
                    } else {
                        Modifier.weight(1f)
                    }
                    Spacer(modifier = spacerMod)
                } else {
                    StrataRenderNode(child, store, bridge)
                }
            }
        }

        "zStack" -> Box(
            modifier = baseModifier,
            contentAlignment = when (node.alignment) {
                "top_leading" -> Alignment.TopStart
                "top_center" -> Alignment.TopCenter
                "top_trailing" -> Alignment.TopEnd
                "center_leading" -> Alignment.CenterStart
                "center_trailing" -> Alignment.CenterEnd
                "bottom_leading" -> Alignment.BottomStart
                "bottom_center" -> Alignment.BottomCenter
                "bottom_trailing" -> Alignment.BottomEnd
                else -> Alignment.Center
            },
        ) {
            node.children.forEach { child -> StrataRenderNode(child, store, bridge) }
        }

        "scrollView" -> if (node.scrollAxes == "horizontal") {
            Row(modifier = baseModifier.horizontalScroll(rememberScrollState())) {
                node.children.forEach { child -> StrataRenderNode(child, store, bridge) }
            }
        } else {
            Column(modifier = baseModifier.verticalScroll(rememberScrollState())) {
                node.children.forEach { child -> StrataRenderNode(child, store, bridge) }
            }
        }

        "list" -> LazyColumn(
            modifier = baseModifier.fillMaxWidth(),
            verticalArrangement = Arrangement.spacedBy(4.dp),
        ) {
            itemsIndexed(node.children, key = { _, id -> id }) { _, child ->
                val childNode = store.nodes[child]
                if (childNode?.kind == "navigationLink") {
                    val rowBg = if (childNode.isSelected) {
                        MaterialTheme.colorScheme.secondaryContainer
                    } else {
                        Color.Transparent
                    }
                    val rowContentColor = if (childNode.isSelected) {
                        MaterialTheme.colorScheme.onSecondaryContainer
                    } else {
                        MaterialTheme.colorScheme.onSurface
                    }
                    CompositionLocalProvider(LocalContentColor provides rowContentColor) {
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(horizontal = 8.dp)
                                .clip(RoundedCornerShape(8.dp))
                                .background(rowBg)
                                .clickable(enabled = !childNode.isDisabled) { bridge.onClick(child) }
                                .padding(horizontal = 12.dp, vertical = 10.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(10.dp),
                        ) {
                            if (childNode.children.isNotEmpty()) {
                                childNode.children.forEach { grandChild -> StrataRenderNode(grandChild, store, bridge) }
                            } else {
                                childNode.materialIcon?.takeIf { it.isNotEmpty() }?.let { iconName ->
                                    Icon(resolveMaterialIcon(iconName), contentDescription = childNode.title)
                                }
                                Text(childNode.title.orEmpty(), modifier = Modifier.weight(1f))
                            }
                        }
                    }
                } else {
                    StrataRenderNode(child, store, bridge)
                }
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
                    node.columnTitles.forEachIndexed { colIdx, col ->
                        val indicator = if (node.sortColumnIndex == colIdx) {
                            if (node.sortAscending) " ▲" else " ▼"
                        } else {
                            ""
                        }
                        Text(
                            text = col + indicator,
                            fontWeight = FontWeight.SemiBold,
                            modifier = Modifier
                                .weight(1f)
                                .clickable { bridge.onDoubleChanged(handle, colIdx.toDouble()) },
                        )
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
                            .clickable {
                                if (rowNode?.kind == "tableRow") {
                                    bridge.onClick(rowHandle)
                                } else {
                                    bridge.onSelectionChanged(handle, idx)
                                }
                            }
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
            val sidebarTitle = sidebar?.let { store.nodes[it]?.let { n -> resolveNavigationTitle(n, store) } }
            if (isExpandedWidth) {
                Row(modifier = Modifier.fillMaxSize()) {
                    if (sidebar != null) {
                        Surface(
                            tonalElevation = 2.dp,
                            modifier = Modifier.width(260.dp).fillMaxHeight(),
                        ) {
                            Column(modifier = Modifier.fillMaxSize()) {
                                sidebarTitle?.let { title ->
                                    Text(
                                        text = title,
                                        style = MaterialTheme.typography.titleMedium,
                                        modifier = Modifier.padding(horizontal = 16.dp, vertical = 12.dp),
                                    )
                                }
                                Box(modifier = Modifier.weight(1f).fillMaxWidth()) {
                                    StrataRenderNode(sidebar, store, bridge)
                                }
                            }
                        }
                    }
                    Box(modifier = Modifier.weight(1f).fillMaxHeight(), contentAlignment = Alignment.Center) {
                        if (detail != null) {
                            StrataRenderNode(detail, store, bridge)
                        }
                    }
                }
            } else {
                val drawerState = rememberDrawerState(initialValue = DrawerValue.Open)
                val scope = rememberCoroutineScope()
                ModalNavigationDrawer(
                    drawerState = drawerState,
                    drawerContent = {
                        ModalDrawerSheet(modifier = Modifier.width(280.dp)) {
                            sidebarTitle?.let { title ->
                                Text(
                                    text = title,
                                    style = MaterialTheme.typography.titleMedium,
                                    modifier = Modifier.padding(horizontal = 16.dp, vertical = 12.dp),
                                )
                            }
                            if (sidebar != null) {
                                Box(modifier = Modifier.weight(1f).fillMaxWidth()) {
                                    StrataRenderNode(sidebar, store, bridge)
                                }
                            }
                        }
                    },
                ) {
                    Scaffold(
                        topBar = {
                            TopAppBar(
                                title = { Text(sidebarTitle.orEmpty()) },
                                navigationIcon = {
                                    IconButton(onClick = { scope.launch { drawerState.open() } }) {
                                        Icon(Icons.Rounded.Menu, contentDescription = "Open sidebar")
                                    }
                                },
                            )
                        },
                    ) { innerPadding ->
                        Box(
                            modifier = Modifier.padding(innerPadding).fillMaxSize(),
                            contentAlignment = Alignment.Center,
                        ) {
                            if (detail != null) {
                                StrataRenderNode(detail, store, bridge)
                            }
                        }
                    }
                }
            }
        }

        "navigationStack" -> Scaffold(
            modifier = baseModifier,
            topBar = {
                val title = resolveNavigationTitle(node, store)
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
                val selectedIdx = node.selectedIndex.coerceIn(0, node.options.lastIndex)
                val style = node.tabViewStyle ?: "automatic"
                if (style == "page") {
                    Column(modifier = baseModifier.fillMaxSize()) {
                        PrimaryTabRow(selectedTabIndex = selectedIdx) {
                            node.options.forEachIndexed { idx, tabTitle ->
                                Tab(
                                    selected = idx == selectedIdx,
                                    onClick = { bridge.onSelectionChanged(handle, idx) },
                                    text = { Text(tabTitle) },
                                )
                            }
                        }
                        Box(modifier = Modifier.weight(1f).fillMaxWidth()) {
                            node.children.forEach { child -> StrataRenderNode(child, store, bridge) }
                        }
                    }
                } else {
                    BoxWithConstraints(modifier = baseModifier.fillMaxSize()) {
                        val useRail = style != "tabBarOnly" && maxWidth >= 600.dp
                        if (useRail) {
                            Row(modifier = Modifier.fillMaxSize()) {
                                NavigationRail {
                                    node.options.forEachIndexed { idx, tabTitle ->
                                        val iconName = node.tabIcons.getOrNull(idx).orEmpty().ifEmpty { "info" }
                                        NavigationRailItem(
                                            selected = idx == selectedIdx,
                                            onClick = { bridge.onSelectionChanged(handle, idx) },
                                            icon = { Icon(resolveMaterialIcon(iconName), contentDescription = tabTitle) },
                                            label = { Text(tabTitle) },
                                        )
                                    }
                                }
                                Box(modifier = Modifier.weight(1f).fillMaxHeight()) {
                                    node.children.forEach { child -> StrataRenderNode(child, store, bridge) }
                                }
                            }
                        } else {
                            Scaffold(
                                modifier = Modifier.fillMaxSize(),
                                bottomBar = {
                                    NavigationBar {
                                        node.options.forEachIndexed { idx, tabTitle ->
                                            val iconName = node.tabIcons.getOrNull(idx).orEmpty().ifEmpty { "info" }
                                            NavigationBarItem(
                                                selected = idx == selectedIdx,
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
                        }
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

        "alert" -> {
            val baseChild = node.children.getOrNull(0)
            val actionChildren = filterAlertActionChildren(node, store)
            val cancelActions = actionChildren.filter { store.nodes[it]?.buttonRole == "cancel" }
            val primaryActions = actionChildren.filter { store.nodes[it]?.buttonRole != "cancel" }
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
                            if (primaryActions.isNotEmpty()) {
                                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                    primaryActions.forEach { child -> StrataRenderNode(child, store, bridge) }
                                }
                            } else if (cancelActions.isEmpty()) {
                                TextButton(onClick = { bridge.onClick(handle) }) { Text("OK") }
                            }
                        },
                        dismissButton = if (cancelActions.isNotEmpty()) {
                            {
                                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                    cancelActions.forEach { child -> StrataRenderNode(child, store, bridge) }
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
            Box(modifier = baseModifier) {
                if (baseChild != null) {
                    StrataRenderNode(baseChild, store, bridge)
                }
                if (node.isPresented) {
                    ModalBottomSheet(onDismissRequest = { bridge.onClick(handle) }) {
                        Column(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(horizontal = 16.dp, vertical = 8.dp),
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
                                Box(modifier = Modifier.fillMaxWidth()) {
                                    StrataRenderNode(child, store, bridge)
                                }
                            }
                            if (cancelActions.isNotEmpty()) {
                                HorizontalDivider(modifier = Modifier.padding(vertical = 4.dp))
                                cancelActions.forEach { child ->
                                    Box(modifier = Modifier.fillMaxWidth()) {
                                        StrataRenderNode(child, store, bridge)
                                    }
                                }
                            }
                            Spacer(modifier = Modifier.height(12.dp))
                        }
                    }
                }
            }
        }

        "contextMenu" -> {
            var expanded by remember { mutableStateOf(false) }
            val contentChild = node.children.getOrNull(0)
            val menuItems = node.children.drop(1)
            Box(
                modifier = baseModifier.combinedClickable(
                    onClick = {},
                    onLongClick = { if (!node.isDisabled) expanded = true },
                ),
            ) {
                if (contentChild != null) {
                    StrataRenderNode(contentChild, store, bridge)
                }
                DropdownMenu(
                    expanded = expanded,
                    onDismissRequest = { expanded = false },
                ) {
                    menuItems.forEach { itemHandle ->
                        val itemNode = store.nodes[itemHandle]
                        DropdownMenuItem(
                            text = { Text(itemNode?.title ?: itemNode?.text.orEmpty()) },
                            onClick = {
                                expanded = false
                                bridge.onClick(itemHandle)
                            },
                        )
                    }
                }
            }
        }

        "group" -> {
            val gestureMod = when {
                node.isDisabled -> baseModifier
                node.gestureKind == "tap" -> baseModifier.clickable { bridge.onClick(handle) }
                node.gestureKind == "longPress" -> baseModifier.combinedClickable(
                    onClick = {},
                    onLongClick = { bridge.onClick(handle) },
                )
                else -> baseModifier
            }
            if (node.children.size <= 1) {
                Box(modifier = gestureMod) {
                    node.children.forEach { child -> StrataRenderNode(child, store, bridge) }
                }
            } else {
                Column(modifier = gestureMod, verticalArrangement = Arrangement.spacedBy(node.spacingDp.dp)) {
                    node.children.forEach { child -> StrataRenderNode(child, store, bridge) }
                }
            }
        }

        else -> Column(modifier = baseModifier) {
            node.children.forEach { child -> StrataRenderNode(child, store, bridge) }
        }
    }
}

private fun StrataWidgetNode.toComposeModifier(colorScheme: ColorScheme): Modifier {
    var mod: Modifier = Modifier
    if (fillMaxWidth) {
        mod = mod.fillMaxWidth()
    }
    if (fillMaxHeight) {
        mod = mod.fillMaxHeight()
    }
    if (widthDp != null && heightDp != null) {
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
    fun applyDecorations(m: Modifier): Modifier {
        var decorated = m
        if (shadowRadiusDp != null && shadowRadiusDp > 0f) {
            val shape = RoundedCornerShape((cornerRadiusDp ?: 0f).dp)
            val resolvedShadow = shadowColor?.resolve(colorScheme) ?: Color.Black
            decorated = decorated.shadow(
                elevation = shadowRadiusDp.dp,
                shape = shape,
                ambientColor = resolvedShadow,
                spotColor = resolvedShadow,
            )
        }
        cornerRadiusDp?.let { r ->
            decorated = decorated.clip(RoundedCornerShape(r.dp))
        }
        backgroundColor?.let { bg ->
            decorated = decorated.background(bg.resolve(colorScheme))
        }
        if (borderColor != null && borderWidthDp != null && borderWidthDp > 0f) {
            val shape = RoundedCornerShape((cornerRadiusDp ?: 0f).dp)
            decorated = decorated.border(borderWidthDp.dp, borderColor.resolve(colorScheme), shape)
        }
        return decorated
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
    mod = if (paddingInsideBackground) {
        applyPadding(applyDecorations(mod))
    } else {
        applyDecorations(applyPadding(mod))
    }
    if (opacity < 1f) {
        mod = mod.alpha(opacity)
    }
    if (accessibilityHidden) {
        mod = mod.clearAndSetSemantics {}
    } else if (accessibilityLabel != null || accessibilityValue != null || accessibilityIdentifier != null) {
        mod = mod.semantics {
            accessibilityLabel?.let { contentDescription = it }
            accessibilityValue?.let { stateDescription = it }
            accessibilityIdentifier?.let { testTag = it }
        }
    }
    return mod
}

private fun parseCanvasColor(obj: JSONObject?, colorScheme: ColorScheme): Color {
    if (obj == null) return Color.Black
    val fallback = Color(
        red = obj.optDouble("red", 0.0).toFloat().coerceIn(0f, 1f),
        green = obj.optDouble("green", 0.0).toFloat().coerceIn(0f, 1f),
        blue = obj.optDouble("blue", 0.0).toFloat().coerceIn(0f, 1f),
        alpha = obj.optDouble("opacity", 1.0).toFloat().coerceIn(0f, 1f),
    )
    val semantic = if (obj.has("semantic") && !obj.isNull("semantic")) obj.optString("semantic") else null
    return StrataColor(fallback = fallback, semantic = semantic).resolve(colorScheme)
}

internal fun filterAlertActionChildren(node: StrataWidgetNode, store: StrataStore): List<Long> {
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
)

internal fun partitionToolbarChildren(children: List<Long>, store: StrataStore): ToolbarPartitions {
    val leading = mutableListOf<Long>()
    val principal = mutableListOf<Long>()
    val trailing = mutableListOf<Long>()
    val bottom = mutableListOf<Long>()
    val content = mutableListOf<Long>()
    for (handle in children) {
        val placement = store.nodes[handle]?.toolbarPlacement
        if (placement == null) {
            content.add(handle)
        } else {
            when (placement) {
                "navigation", "navigationBarLeading", "cancellationAction" -> leading.add(handle)
                "principal" -> principal.add(handle)
                "bottomBar", "status" -> bottom.add(handle)
                "keyboard" -> Unit // Hidden unless an on-screen keyboard toolbar is active
                else -> trailing.add(handle)
            }
        }
    }
    return ToolbarPartitions(leading, principal, trailing, bottom, content)
}

internal fun computeLazyGridColumnCount(
    specs: List<String>,
    fallbackCount: Int?,
    availableWidthDp: Float,
    spacingDp: Float,
): Int {
    if (specs.isEmpty()) return (fallbackCount ?: 2).coerceAtLeast(1)
    if (specs.size == 1 && specs[0].startsWith("adaptive:")) {
        val minWidth = specs[0].split(":").getOrNull(1)?.toFloatOrNull() ?: 80f
        if (availableWidthDp.isFinite() && availableWidthDp > 0f && minWidth > 0f) {
            return ((availableWidthDp + spacingDp) / (minWidth + spacingDp)).toInt().coerceAtLeast(1)
        }
    }
    return specs.size.coerceAtLeast(1)
}

internal fun resolveNavigationTitle(node: StrataWidgetNode, store: StrataStore, maxDepth: Int = 4): String? {
    if (!node.navigationTitle.isNullOrEmpty()) return node.navigationTitle
    if (maxDepth <= 0) return null
    for (childHandle in node.children) {
        val child = store.nodes[childHandle] ?: continue
        if (!child.navigationTitle.isNullOrEmpty()) return child.navigationTitle
        if (child.kind in setOf("toolbar", "searchBar", "group", "vStack")) {
            val nested = resolveNavigationTitle(child, store, maxDepth - 1)
            if (!nested.isNullOrEmpty()) return nested
        }
    }
    return null
}
