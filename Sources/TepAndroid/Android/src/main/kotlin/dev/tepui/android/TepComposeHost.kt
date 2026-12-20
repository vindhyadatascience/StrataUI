package dev.tepui.android

import android.content.ClipData
import android.content.ClipDescription
import android.graphics.BitmapFactory
import android.util.Base64
import androidx.compose.animation.animateContentSize
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.draganddrop.dragAndDropSource
import androidx.compose.foundation.draganddrop.dragAndDropTarget
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.GenericShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draganddrop.DragAndDropEvent
import androidx.compose.ui.draganddrop.DragAndDropTarget
import androidx.compose.ui.draganddrop.DragAndDropTransferData
import androidx.compose.ui.draganddrop.mimeTypes
import androidx.compose.ui.draganddrop.toAndroidDragEvent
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
import androidx.compose.ui.graphics.Shadow
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.semantics.testTag
import androidx.compose.ui.text.TextStyle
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
    LaunchedEffect(bridge, isDark) {
        (bridge as? TepJniBridge)?.setColorScheme(isDark)
    }
    DisposableEffect(bridge) {
        val jniBridge = bridge as? TepJniBridge
        jniBridge?.startAsyncWakeups()
        onDispose {
            jniBridge?.stopAsyncWakeups()
        }
    }
    val root = store.rootHandle
    Surface(modifier = modifier.fillMaxSize()) {
        if (root != null) {
            TepRenderNode(handle = root, store = store, bridge = bridge)
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class, ExperimentalFoundationApi::class)
@Composable
private fun TepRenderNode(
    handle: Long,
    store: TepStore,
    bridge: TepEventBridge,
) {
    val node = store.nodes[handle] ?: return
    val colorScheme = MaterialTheme.colorScheme
    val animSpecName = node.animationName ?: store.lastBatchAnimationName
    val animDurationMs = parseAnimationDurationMs(animSpecName)
    val animatedAlpha by animateFloatAsState(
        targetValue = node.opacity,
        animationSpec = tween(durationMillis = animDurationMs),
        label = "tepui-opacity-$handle",
    )
    val transitionProgress = remember(handle) {
        Animatable(if (node.transitionName != null && store.lastBatchAnimationName != null) 0f else 1f)
    }
    LaunchedEffect(handle) {
        if (transitionProgress.value < 1f) {
            val dur = parseAnimationDurationMs(store.lastBatchAnimationName).coerceAtLeast(250)
            transitionProgress.animateTo(1f, animationSpec = tween(durationMillis = dur))
        }
    }
    val hasFixedFrame = node.widthDp != null || node.heightDp != null
    val usesTextGlyphShadow = node.kind == "text" && node.backgroundColor == null && (node.shadowRadiusDp ?: 0f) > 0f
    var baseModifier = node.toComposeModifier(
        colorScheme = colorScheme,
        effectiveOpacity = animatedAlpha,
        transitionName = node.transitionName,
        transitionProgress = transitionProgress.value,
        skipBoxShadow = usesTextGlyphShadow,
    )
    node.dragPayload?.takeIf { it.isNotEmpty() }?.let { payload ->
        baseModifier = baseModifier.dragAndDropSource {
            detectTapGestures(
                onLongPress = {
                    startTransfer(
                        DragAndDropTransferData(
                            clipData = ClipData.newPlainText("tepui", payload),
                        )
                    )
                }
            )
        }
    }
    if (node.acceptsDrop) {
        val dropTarget = remember(handle) {
            object : DragAndDropTarget {
                override fun onEntered(event: DragAndDropEvent) {
                    bridge.onHoverChanged(handle, true)
                }

                override fun onExited(event: DragAndDropEvent) {
                    bridge.onHoverChanged(handle, false)
                }

                override fun onEnded(event: DragAndDropEvent) {
                    bridge.onHoverChanged(handle, false)
                }

                override fun onDrop(event: DragAndDropEvent): Boolean {
                    val clipData = event.toAndroidDragEvent().clipData ?: return false
                    val items = buildList {
                        for (i in 0 until clipData.itemCount) {
                            val item = clipData.getItemAt(i)
                            val value = item.text?.toString() ?: item.uri?.toString()
                            if (!value.isNullOrEmpty()) add(value)
                        }
                    }
                    bridge.onHoverChanged(handle, false)
                    if (items.isEmpty()) return false
                    bridge.onDrop(handle, items)
                    return true
                }
            }
        }
        baseModifier = baseModifier.dragAndDropTarget(
            shouldStartDragAndDrop = { event ->
                val types = event.mimeTypes()
                types.isEmpty() || types.any { it.startsWith("text/") || it == ClipDescription.MIMETYPE_TEXT_PLAIN }
            },
            target = dropTarget,
        )
    }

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
            val textBody: @Composable (Modifier) -> Unit = { mod ->
                Text(
                    text = node.text.orEmpty(),
                    modifier = mod,
                    color = node.foregroundColor?.resolve(colorScheme) ?: Color.Unspecified,
                    fontSize = node.fontSizeSp?.sp ?: MaterialTheme.typography.bodyMedium.fontSize,
                    fontWeight = if (node.isBold) FontWeight.Bold else null,
                    fontStyle = if (node.isItalic) FontStyle.Italic else null,
                    fontFamily = if (node.isMonospaced) FontFamily.Monospace else null,
                    style = if (glyphShadow != null) {
                        LocalTextStyle.current.merge(TextStyle(shadow = glyphShadow))
                    } else {
                        LocalTextStyle.current
                    },
                    textAlign = when (node.textAlignment) {
                        "center" -> TextAlign.Center
                        "trailing" -> TextAlign.End
                        "leading" -> TextAlign.Start
                        else -> null
                    },
                    maxLines = node.lineLimit ?: Int.MAX_VALUE,
                )
            }
            if (hasFixedFrame) {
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

        "button", "navigationLink" -> {
            val isDestructive = node.buttonRole == "destructive"
            val tint = node.tintColor?.resolve(colorScheme)
            val filledColors = when {
                isDestructive -> ButtonDefaults.buttonColors(containerColor = MaterialTheme.colorScheme.error)
                tint != null -> ButtonDefaults.buttonColors(containerColor = tint)
                else -> ButtonDefaults.buttonColors()
            }
            val outlinedColors = when {
                isDestructive -> ButtonDefaults.outlinedButtonColors(contentColor = MaterialTheme.colorScheme.error)
                tint != null -> ButtonDefaults.outlinedButtonColors(contentColor = tint)
                else -> ButtonDefaults.outlinedButtonColors()
            }
            val textColors = when {
                isDestructive -> ButtonDefaults.textButtonColors(contentColor = MaterialTheme.colorScheme.error)
                tint != null -> ButtonDefaults.textButtonColors(contentColor = tint)
                else -> ButtonDefaults.textButtonColors()
            }
            val content: @Composable RowScope.() -> Unit = {
                if (node.children.isNotEmpty()) {
                    node.children.forEach { child -> TepRenderNode(child, store, bridge) }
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

        "toggle" -> {
            val tint = node.tintColor?.resolve(colorScheme)
            val switchColors = if (tint != null) {
                SwitchDefaults.colors(
                    checkedTrackColor = tint,
                    checkedThumbColor = Color.White,
                    checkedBorderColor = tint,
                )
            } else {
                SwitchDefaults.colors()
            }
            val rowMod = if (node.widthDp != null) baseModifier else baseModifier.fillMaxWidth()
            Row(
                modifier = rowMod,
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween,
            ) {
                Text(node.title.orEmpty())
                Switch(
                    checked = node.isOn,
                    enabled = !node.isDisabled,
                    colors = switchColors,
                    onCheckedChange = { bridge.onBoolChanged(handle, it) },
                )
            }
        }

        "textField" -> {
            val fieldMod = if (node.widthDp != null) baseModifier else baseModifier.fillMaxWidth()
            if (node.textFieldStyle == "plain") {
                val textValue = node.text.orEmpty()
                BasicTextField(
                    value = textValue,
                    onValueChange = { bridge.onTextChanged(handle, it) },
                    enabled = !node.isDisabled,
                    singleLine = true,
                    textStyle = MaterialTheme.typography.bodyLarge.copy(
                        color = node.foregroundColor?.resolve(colorScheme) ?: colorScheme.onSurface,
                    ),
                    cursorBrush = SolidColor(node.tintColor?.resolve(colorScheme) ?: colorScheme.primary),
                    keyboardOptions = KeyboardOptions(imeAction = ImeAction.Done),
                    keyboardActions = KeyboardActions(onDone = { bridge.onClick(handle) }),
                    modifier = fieldMod.padding(vertical = 8.dp),
                    decorationBox = { inner ->
                        Box(contentAlignment = Alignment.CenterStart) {
                            if (textValue.isEmpty() && !node.placeholder.isNullOrEmpty()) {
                                Text(
                                    text = node.placeholder,
                                    style = MaterialTheme.typography.bodyLarge,
                                    color = colorScheme.onSurfaceVariant,
                                )
                            }
                            inner()
                        }
                    },
                )
            } else {
                OutlinedTextField(
                    value = node.text.orEmpty(),
                    onValueChange = { bridge.onTextChanged(handle, it) },
                    placeholder = node.placeholder?.let { { Text(it) } },
                    enabled = !node.isDisabled,
                    singleLine = true,
                    keyboardOptions = KeyboardOptions(imeAction = ImeAction.Done),
                    keyboardActions = KeyboardActions(onDone = { bridge.onClick(handle) }),
                    modifier = fieldMod,
                )
            }
        }

        "searchBar" -> Column(modifier = baseModifier.fillMaxWidth()) {
            OutlinedTextField(
                value = node.text.orEmpty(),
                onValueChange = { bridge.onTextChanged(handle, it) },
                placeholder = { Text(node.placeholder ?: "Search") },
                leadingIcon = { Icon(Icons.Rounded.Search, contentDescription = "Search") },
                singleLine = true,
                modifier = Modifier.fillMaxWidth(),
            )
            node.children.forEach { child -> TepRenderNode(child, store, bridge) }
        }

        "picker" -> {
            when (node.pickerStyle) {
                "segmented" -> {
                    Row(
                        modifier = baseModifier,
                        horizontalArrangement = Arrangement.spacedBy(6.dp),
                    ) {
                        node.options.forEachIndexed { idx, opt ->
                            FilterChip(
                                selected = idx == node.selectedIndex,
                                enabled = !node.isDisabled,
                                onClick = { bridge.onSelectionChanged(handle, idx) },
                                label = { Text(opt) },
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
                                    .clip(RoundedCornerShape(6.dp))
                                    .clickable(enabled = !node.isDisabled) { bridge.onSelectionChanged(handle, idx) }
                                    .padding(end = 8.dp),
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                RadioButton(
                                    selected = isSelected,
                                    enabled = !node.isDisabled,
                                    onClick = { bridge.onSelectionChanged(handle, idx) },
                                )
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
            Slider(
                value = node.doubleValue.toFloat(),
                onValueChange = { bridge.onDoubleChanged(handle, it.toDouble()) },
                valueRange = node.rangeLower.toFloat()..node.rangeUpper.toFloat(),
                steps = sliderSteps,
                enabled = !node.isDisabled,
                colors = sliderColors,
                modifier = baseModifier.fillMaxWidth(),
            )
        }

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
            val context = LocalContext.current
            val bitmap = remember(node.imageDataBase64, node.imageName) {
                node.imageDataBase64?.let { b64 ->
                    runCatching {
                        val bytes = Base64.decode(b64, Base64.DEFAULT)
                        BitmapFactory.decodeByteArray(bytes, 0, bytes.size)?.asImageBitmap()
                    }.getOrNull()
                } ?: node.imageName?.takeIf { it.isNotEmpty() }?.let { assetName ->
                    val candidates = listOf(
                        "$assetName.png",
                        "$assetName.jpg",
                        "$assetName.webp",
                        "Assets/$assetName.png",
                        assetName,
                    )
                    var decoded: androidx.compose.ui.graphics.ImageBitmap? = null
                    for (path in candidates) {
                        decoded = runCatching {
                            context.assets.open(path).use { stream ->
                                BitmapFactory.decodeStream(stream)?.asImageBitmap()
                            }
                        }.getOrNull()
                        if (decoded != null) break
                    }
                    if (decoded == null) {
                        val resName = assetName.lowercase().replace('-', '_').replace('.', '_')
                        val resId = context.resources.getIdentifier(resName, "drawable", context.packageName)
                        if (resId != 0) {
                            decoded = runCatching {
                                BitmapFactory.decodeResource(context.resources, resId)?.asImageBitmap()
                            }.getOrNull()
                        }
                    }
                    decoded
                }
            }
            if (bitmap != null) {
                if (hasFixedFrame && !node.imageResizable) {
                    Box(
                        modifier = baseModifier,
                        contentAlignment = resolveFrameAlignment(node.frameHorizontalAlignment, node.frameVerticalAlignment),
                    ) {
                        Image(
                            bitmap = bitmap,
                            contentDescription = node.accessibilityLabel ?: node.imageName ?: node.title,
                            contentScale = if (node.imageContentMode == "fill") ContentScale.Crop else ContentScale.Fit,
                        )
                    }
                } else {
                    Image(
                        bitmap = bitmap,
                        contentDescription = node.accessibilityLabel ?: node.imageName ?: node.title,
                        contentScale = if (node.imageContentMode == "fill") ContentScale.Crop else ContentScale.Fit,
                        modifier = baseModifier,
                    )
                }
            } else if (hasFixedFrame) {
                Box(
                    modifier = baseModifier,
                    contentAlignment = resolveFrameAlignment(node.frameHorizontalAlignment, node.frameVerticalAlignment),
                ) {
                    Icon(
                        imageVector = resolveMaterialIcon(node.materialIcon ?: "help_outline"),
                        contentDescription = node.accessibilityLabel ?: node.title,
                        tint = node.foregroundColor?.resolve(colorScheme)
                            ?: node.tintColor?.resolve(colorScheme)
                            ?: LocalContentColor.current,
                    )
                }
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
            val tint = node.tintColor?.resolve(colorScheme) ?: ProgressIndicatorDefaults.linearColor
            if (node.hasDoubleValue) {
                val denom = (node.rangeUpper - node.rangeLower).coerceAtLeast(0.0001)
                val fraction = ((node.doubleValue - node.rangeLower) / denom).toFloat().coerceIn(0f, 1f)
                LinearProgressIndicator(progress = { fraction }, color = tint, modifier = baseModifier.fillMaxWidth())
            } else {
                CircularProgressIndicator(color = tint, modifier = baseModifier)
            }
        }

        "gauge" -> Column(modifier = baseModifier.fillMaxWidth()) {
            node.title?.let { Text(it, style = MaterialTheme.typography.labelMedium) }
            val denom = (node.rangeUpper - node.rangeLower).coerceAtLeast(0.0001)
            val fraction = ((node.doubleValue - node.rangeLower) / denom).toFloat().coerceIn(0f, 1f)
            LinearProgressIndicator(progress = { fraction }, modifier = Modifier.fillMaxWidth())
        }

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

        "canvas" -> Canvas(
            modifier = baseModifier.defaultMinSize(minWidth = 100.dp, minHeight = 100.dp),
        ) {
            if (size.minDimension <= 0f) return@Canvas
            val raw = node.canvasCommandsJson ?: return@Canvas
            val arr = runCatching { JSONArray(raw) }.getOrNull() ?: return@Canvas
            val scale = density
            for (i in 0 until arr.length()) {
                val cmd = arr.optJSONObject(i) ?: continue
                val fillObj = cmd.optJSONObject("fill")
                val strokeObj = cmd.optJSONObject("stroke")
                val payload = fillObj ?: strokeObj ?: continue
                val isStroke = strokeObj != null
                val color = parseCanvasColor(payload.optJSONObject("color"), colorScheme)
                val lineWidth = payload.optDouble("lineWidth", 1.0).toFloat() * scale
                val pathArr = payload.optJSONArray("path") ?: continue
                val path = Path()
                var hasPathOps = false
                for (j in 0 until pathArr.length()) {
                    val el = pathArr.optJSONObject(j) ?: continue
                    el.optJSONObject("move")?.optJSONObject("to")?.let { pt ->
                        path.moveTo(pt.optDouble("x").toFloat() * scale, pt.optDouble("y").toFloat() * scale)
                        hasPathOps = true
                    }
                    el.optJSONObject("line")?.optJSONObject("to")?.let { pt ->
                        path.lineTo(pt.optDouble("x").toFloat() * scale, pt.optDouble("y").toFloat() * scale)
                        hasPathOps = true
                    }
                    el.optJSONObject("rect")?.optJSONObject("_0")?.let { r ->
                        val o = r.optJSONObject("origin")
                        val s = r.optJSONObject("size")
                        if (o != null && s != null) {
                            val topLeft = Offset(o.optDouble("x").toFloat() * scale, o.optDouble("y").toFloat() * scale)
                            val rectSize = Size(s.optDouble("width").toFloat() * scale, s.optDouble("height").toFloat() * scale)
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
                            val topLeft = Offset(o.optDouble("x").toFloat() * scale, o.optDouble("y").toFloat() * scale)
                            val ovalSize = Size(s.optDouble("width").toFloat() * scale, s.optDouble("height").toFloat() * scale)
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
                                TepRenderNode(child, store, bridge)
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
                                    TepRenderNode(cell, store, bridge)
                                }
                            }
                            repeat((maxCols - childNode.children.size).coerceAtLeast(0)) {
                                Spacer(modifier = Modifier.weight(1f))
                            }
                        }
                    } else {
                        TepRenderNode(childHandle, store, bridge)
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
            val shape = resolveTepShape(
                shapeKind = node.shapeKind,
                cornerRadiusDp = node.cornerRadiusDp,
                defaultRoundedCornerDp = 8f,
            )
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
            Box(modifier = baseModifier) {
                OutlinedButton(
                    onClick = { expanded = true },
                    enabled = !node.isDisabled,
                ) {
                    if (customLabel != null) {
                        TepRenderNode(customLabel, store, bridge)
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
                    TepMenuItems(
                        itemHandles = rawItems,
                        store = store,
                        bridge = bridge,
                        onDismiss = { expanded = false },
                    )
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
                    TepRenderNode(child, store, bridge)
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
                            parts.leading.forEach { TepRenderNode(it, store, bridge) }
                        }
                        Box(
                            modifier = Modifier.weight(1f),
                            contentAlignment = Alignment.Center,
                        ) {
                            Row(
                                horizontalArrangement = Arrangement.spacedBy(6.dp),
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                parts.principal.forEach { TepRenderNode(it, store, bridge) }
                            }
                        }
                        Row(
                            horizontalArrangement = Arrangement.spacedBy(6.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            parts.trailing.forEach { TepRenderNode(it, store, bridge) }
                        }
                    }
                    HorizontalDivider()
                }
                Box(modifier = Modifier.weight(1f).fillMaxWidth()) {
                    if (parts.content.size == 1) {
                        TepRenderNode(parts.content[0], store, bridge)
                    } else if (parts.content.isNotEmpty()) {
                        Column(modifier = Modifier.fillMaxSize()) {
                            parts.content.forEach { TepRenderNode(it, store, bridge) }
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
                        parts.bottom.forEach { TepRenderNode(it, store, bridge) }
                    }
                }
            }
        }

        "vStack", "form", "swipeActions" -> {
            if (node.kind == "vStack" && node.commandMenuRole == "bar") {
                val parts = partitionCommandMenuHostChildren(node.children, store)
                Column(modifier = baseModifier.fillMaxSize()) {
                    if (parts.menus.isNotEmpty()) {
                        Surface(
                            color = MaterialTheme.colorScheme.surfaceContainerLow,
                            tonalElevation = 1.dp,
                            modifier = Modifier.fillMaxWidth(),
                        ) {
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .horizontalScroll(rememberScrollState())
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
                                parts.content.forEach { TepRenderNode(it, store, bridge) }
                            }
                        }
                    }
                }
            } else {
                val hasWeightedUnavailable = node.children.count { store.nodes[it]?.kind == "contentUnavailable" } > 1
                val stackAnimMod = if (store.lastBatchAnimationName != null) {
                    val dur = parseAnimationDurationMs(store.lastBatchAnimationName).coerceAtLeast(250)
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
                                    TepRenderNode(child, store, bridge)
                                }
                            }
                            else -> TepRenderNode(child, store, bridge)
                        }
                    }
                }
            }
        }

        "hStack", "gridRow", "lazyHGrid" -> {
            val hasMinSpacer = node.children.any { id ->
                val c = store.nodes[id]
                c?.kind == "spacer" && (c.minLengthDp ?: 0f) > 0f
            }
            Row(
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
                    when {
                        childNode?.kind == "spacer" -> {
                            val minLen = childNode.minLengthDp
                            if (minLen != null && minLen > 0f) {
                                Spacer(modifier = Modifier.width(minLen.dp))
                            }
                            Spacer(modifier = Modifier.weight(1f))
                        }
                        childNode != null && childNode.widthDp == null &&
                            (childNode.fillMaxWidth || childNode.kind in setOf("textField", "secureField")) -> {
                            Box(modifier = Modifier.weight(1f)) {
                                TepRenderNode(child, store, bridge)
                            }
                        }
                        hasMinSpacer && childNode?.kind == "text" && childNode.widthDp == null && (childNode.text?.length ?: 0) > 4 -> {
                            Box(modifier = Modifier.weight(1f, fill = false)) {
                                TepRenderNode(child, store, bridge)
                            }
                        }
                        else -> TepRenderNode(child, store, bridge)
                    }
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
            node.children.forEach { child -> TepRenderNode(child, store, bridge) }
        }

        "hSplitView" -> Row(modifier = baseModifier.fillMaxSize()) {
            val first = node.children.getOrNull(0)
            val second = node.children.getOrNull(1)
            if (first != null) {
                Box(modifier = Modifier.weight(0.35f).fillMaxHeight()) {
                    TepRenderNode(first, store, bridge)
                }
            }
            if (first != null && second != null) {
                VerticalDivider()
            }
            if (second != null) {
                Box(modifier = Modifier.weight(0.65f).fillMaxHeight()) {
                    TepRenderNode(second, store, bridge)
                }
            }
        }

        "vSplitView" -> Column(modifier = baseModifier.fillMaxSize()) {
            val top = node.children.getOrNull(0)
            val bottom = node.children.getOrNull(1)
            if (top != null) {
                Box(modifier = Modifier.weight(0.5f).fillMaxWidth()) {
                    TepRenderNode(top, store, bridge)
                }
            }
            if (top != null && bottom != null) {
                HorizontalDivider()
            }
            if (bottom != null) {
                Box(modifier = Modifier.weight(0.5f).fillMaxWidth()) {
                    TepRenderNode(bottom, store, bridge)
                }
            }
        }

        "inspector" -> Row(modifier = baseModifier.fillMaxSize()) {
            val content = node.children.getOrNull(0)
            val panel = node.children.getOrNull(1)
            if (content != null) {
                Box(modifier = Modifier.weight(1f).fillMaxHeight()) {
                    TepRenderNode(content, store, bridge)
                }
            }
            if (node.isPresented && panel != null) {
                VerticalDivider()
                Surface(
                    tonalElevation = 1.dp,
                    modifier = Modifier.width(260.dp).fillMaxHeight(),
                ) {
                    Box(modifier = Modifier.fillMaxSize().padding(12.dp)) {
                        TepRenderNode(panel, store, bridge)
                    }
                }
            }
        }

        "nativeHost" -> Box(modifier = baseModifier) {
            if (node.children.isNotEmpty()) {
                node.children.forEach { child -> TepRenderNode(child, store, bridge) }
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

        "scrollView" -> when (node.scrollAxes) {
            "horizontal" -> Row(modifier = baseModifier.horizontalScroll(rememberScrollState())) {
                node.children.forEach { child -> TepRenderNode(child, store, bridge) }
            }
            "both" -> Box(
                modifier = baseModifier
                    .verticalScroll(rememberScrollState())
                    .horizontalScroll(rememberScrollState()),
            ) {
                Column {
                    node.children.forEach { child -> TepRenderNode(child, store, bridge) }
                }
            }
            else -> Column(modifier = baseModifier.verticalScroll(rememberScrollState())) {
                node.children.forEach { child -> TepRenderNode(child, store, bridge) }
            }
        }

        "list" -> {
            val isInsetCard = node.listStyle in setOf("inset", "insetGrouped", "grouped")
            val listContent: @Composable (Modifier) -> Unit = { listMod ->
                LazyColumn(
                    modifier = listMod.fillMaxWidth(),
                    verticalArrangement = Arrangement.spacedBy(if (isInsetCard) 0.dp else 4.dp),
                ) {
                    itemsIndexed(node.children, key = { _, id -> id }) { rowIdx, child ->
                        val childNode = store.nodes[child]
                        val badge = childNode?.badgeText?.takeIf { it.isNotEmpty() }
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
                                        childNode.children.forEach { grandChild -> TepRenderNode(grandChild, store, bridge) }
                                    } else {
                                        childNode.materialIcon?.takeIf { it.isNotEmpty() }?.let { iconName ->
                                            Icon(resolveMaterialIcon(iconName), contentDescription = childNode.title)
                                        }
                                        Text(childNode.title.orEmpty(), modifier = Modifier.weight(1f))
                                    }
                                    if (badge != null) {
                                        Badge { Text(badge) }
                                    }
                                }
                            }
                        } else if (badge != null || isInsetCard) {
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .padding(horizontal = 14.dp, vertical = 10.dp),
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(8.dp),
                            ) {
                                Box(modifier = Modifier.weight(1f)) {
                                    TepRenderNode(child, store, bridge)
                                }
                                if (badge != null) {
                                    Badge { Text(badge) }
                                }
                            }
                        } else {
                            TepRenderNode(child, store, bridge)
                        }
                        if (isInsetCard && rowIdx < node.children.lastIndex) {
                            HorizontalDivider(modifier = Modifier.padding(horizontal = 14.dp))
                        }
                    }
                }
            }
            if (isInsetCard) {
                Surface(
                    shape = RoundedCornerShape(12.dp),
                    tonalElevation = 2.dp,
                    modifier = baseModifier.fillMaxWidth().padding(horizontal = 4.dp),
                ) {
                    listContent(Modifier)
                }
            } else {
                listContent(baseModifier)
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
                node.children.forEach { child -> TepRenderNode(child, store, bridge) }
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
                    node.children.forEach { child -> TepRenderNode(child, store, bridge) }
                }
            }
        }

        "table" -> Column(modifier = baseModifier.fillMaxWidth()) {
            var showColumnsMenu by remember(handle) { mutableStateOf(false) }
            val hasCustomizableCols = node.tableColumnIDs.isNotEmpty() && node.tableColumnTitles.size == node.tableColumnIDs.size
            if (node.columnTitles.isNotEmpty()) {
                Row(
                    modifier = Modifier.fillMaxWidth().padding(horizontal = 8.dp, vertical = 6.dp),
                    horizontalArrangement = Arrangement.spacedBy(12.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    node.columnTitles.forEachIndexed { colIdx, col ->
                        val fixedW = node.tableColumnWidths.getOrNull(colIdx)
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
                            modifier = colMod.clickable { bridge.onDoubleChanged(handle, colIdx.toDouble()) },
                        )
                    }
                    if (hasCustomizableCols) {
                        Box {
                            IconButton(
                                onClick = { showColumnsMenu = true },
                                modifier = Modifier.size(28.dp),
                            ) {
                                Icon(Icons.Rounded.ViewColumn, contentDescription = "Columns")
                            }
                            DropdownMenu(
                                expanded = showColumnsMenu,
                                onDismissRequest = { showColumnsMenu = false },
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
                }
                HorizontalDivider()
            }
            val totalRows = node.totalRowCount ?: node.children.size
            val isVirtualized = node.totalRowCount != null && node.totalRowCount > node.children.size
            val listState = rememberLazyListState()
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
            LazyColumn(
                state = listState,
                modifier = Modifier.fillMaxWidth().weight(1f, fill = false),
            ) {
                if (isVirtualized) {
                    items(count = totalRows, key = { it }) { globalRowIdx ->
                        val localIdx = globalRowIdx - node.visibleRowStart
                        val rowHandle = node.children.getOrNull(localIdx)
                        val rowNode = rowHandle?.let { store.nodes[it] }
                        if (rowHandle != null && rowNode != null) {
                            val bg = if (rowNode.isSelected) {
                                MaterialTheme.colorScheme.secondaryContainer
                            } else {
                                Color.Transparent
                            }
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .background(bg)
                                    .clickable { bridge.onTextChanged(handle, "select:$globalRowIdx") }
                                    .padding(horizontal = 8.dp, vertical = 8.dp),
                                horizontalArrangement = Arrangement.spacedBy(12.dp),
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
                                    Spacer(Modifier.width(28.dp))
                                }
                            }
                        } else {
                            Box(modifier = Modifier.fillMaxWidth().height(36.dp))
                        }
                        HorizontalDivider(color = colorScheme.outlineVariant.copy(alpha = 0.5f))
                    }
                } else {
                    itemsIndexed(node.children, key = { _, id -> id }) { idx, rowHandle ->
                        val rowNode = store.nodes[rowHandle]
                        val globalRowIdx = node.visibleRowStart + idx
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
                                    if (node.totalRowCount != null) {
                                        bridge.onTextChanged(handle, "select:$globalRowIdx")
                                    } else if (rowNode?.kind == "tableRow") {
                                        bridge.onClick(rowHandle)
                                    } else {
                                        bridge.onSelectionChanged(handle, idx)
                                    }
                                }
                                .padding(horizontal = 8.dp, vertical = 8.dp),
                            horizontalArrangement = Arrangement.spacedBy(12.dp),
                        ) {
                            rowNode?.children?.forEachIndexed { cellIdx, cellHandle ->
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
                                Spacer(Modifier.width(28.dp))
                            }
                        }
                        HorizontalDivider(color = colorScheme.outlineVariant.copy(alpha = 0.5f))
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
                                    TepRenderNode(sidebar, store, bridge)
                                }
                            }
                        }
                    }
                    Box(modifier = Modifier.weight(1f).fillMaxHeight(), contentAlignment = Alignment.Center) {
                        if (detail != null) {
                            TepRenderNode(detail, store, bridge)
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
                                    TepRenderNode(sidebar, store, bridge)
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
                                TepRenderNode(detail, store, bridge)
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
                node.children.forEach { child -> TepRenderNode(child, store, bridge) }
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
                            node.children.forEach { child -> TepRenderNode(child, store, bridge) }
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
                                    node.children.forEach { child -> TepRenderNode(child, store, bridge) }
                                }
                            }
                        } else {
                            Scaffold(
                                modifier = Modifier.fillMaxSize(),
                                bottomBar = {
                                    NavigationBar {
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
                                    }
                                },
                            ) { innerPadding ->
                                Box(modifier = Modifier.padding(innerPadding).fillMaxSize()) {
                                    node.children.forEach { child -> TepRenderNode(child, store, bridge) }
                                }
                            }
                        }
                    }
                }
            } else {
                Column(modifier = baseModifier) {
                    node.children.forEach { child -> TepRenderNode(child, store, bridge) }
                }
            }
        }

        "sheet", "popover" -> {
            val baseChild = node.children.getOrNull(0)
            val sheetChild = node.children.getOrNull(1)
            Box(modifier = baseModifier) {
                if (baseChild != null) {
                    TepRenderNode(baseChild, store, bridge)
                }
                if (node.isPresented && sheetChild != null) {
                    ModalBottomSheet(onDismissRequest = { bridge.onClick(handle) }) {
                        TepRenderNode(sheetChild, store, bridge)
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
                    TepRenderNode(baseChild, store, bridge)
                }
                if (node.isPresented) {
                    AlertDialog(
                        onDismissRequest = { bridge.onClick(handle) },
                        title = { Text(node.alertTitle.orEmpty()) },
                        text = node.alertMessage?.let { { Text(it) } },
                        confirmButton = {
                            if (primaryActions.isNotEmpty()) {
                                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                    primaryActions.forEach { child -> TepRenderNode(child, store, bridge) }
                                }
                            } else if (cancelActions.isEmpty()) {
                                TextButton(onClick = { bridge.onClick(handle) }) { Text("OK") }
                            }
                        },
                        dismissButton = if (cancelActions.isNotEmpty()) {
                            {
                                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                    cancelActions.forEach { child -> TepRenderNode(child, store, bridge) }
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
                    TepRenderNode(baseChild, store, bridge)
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
                                    TepRenderNode(child, store, bridge)
                                }
                            }
                            if (cancelActions.isNotEmpty()) {
                                HorizontalDivider(modifier = Modifier.padding(vertical = 4.dp))
                                cancelActions.forEach { child ->
                                    Box(modifier = Modifier.fillMaxWidth()) {
                                        TepRenderNode(child, store, bridge)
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
                    TepRenderNode(contentChild, store, bridge)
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
                    node.children.forEach { child -> TepRenderNode(child, store, bridge) }
                }
            } else {
                Column(modifier = gestureMod, verticalArrangement = Arrangement.spacedBy(node.spacingDp.dp)) {
                    node.children.forEach { child -> TepRenderNode(child, store, bridge) }
                }
            }
        }

        else -> Column(modifier = baseModifier) {
            node.children.forEach { child -> TepRenderNode(child, store, bridge) }
        }
    }
}

private fun TepWidgetNode.toComposeModifier(
    colorScheme: ColorScheme,
    effectiveOpacity: Float = opacity,
    transitionName: String? = null,
    transitionProgress: Float = 1f,
    skipBoxShadow: Boolean = false,
): Modifier {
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
        val decorationShape = resolveTepShape(
            shapeKind = shapeKind,
            cornerRadiusDp = cornerRadiusDp,
            defaultRoundedCornerDp = if (shapeKind == "roundedRectangle") 8f else 0f,
        )
        if (!skipBoxShadow && shadowRadiusDp != null && shadowRadiusDp > 0f) {
            val resolvedShadow = shadowColor?.resolve(colorScheme) ?: Color.Black
            decorated = decorated.shadow(
                elevation = shadowRadiusDp.dp,
                shape = decorationShape,
                ambientColor = resolvedShadow,
                spotColor = resolvedShadow,
            )
        }
        if (shapeKind == "circle" || shapeKind == "capsule" || shapeKind == "ellipse" || cornerRadiusDp != null) {
            decorated = decorated.clip(decorationShape)
        }
        backgroundColor?.let { bg ->
            decorated = decorated.background(bg.resolve(colorScheme))
        }
        if (borderColor != null && borderWidthDp != null && borderWidthDp > 0f) {
            decorated = decorated.border(borderWidthDp.dp, borderColor.resolve(colorScheme), decorationShape)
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
    mod = if (paddingInsideBackground || paddingInsideFrame) {
        applyPadding(applyDecorations(mod))
    } else {
        applyDecorations(applyPadding(mod))
    }
    if (transitionName != null && transitionProgress < 0.999f) {
        mod = mod.graphicsLayer {
            when (transitionName) {
                "scale" -> {
                    scaleX = transitionProgress
                    scaleY = transitionProgress
                    alpha = effectiveOpacity * transitionProgress
                }
                "slide" -> {
                    translationX = -48f * (1f - transitionProgress)
                    alpha = effectiveOpacity * transitionProgress
                }
                else -> {
                    alpha = effectiveOpacity * transitionProgress
                }
            }
        }
    } else if (effectiveOpacity < 1f) {
        mod = mod.alpha(effectiveOpacity)
    }
    if (accessibilityHidden) {
        mod = mod.clearAndSetSemantics {}
    } else if (accessibilityLabel != null || accessibilityHint != null || accessibilityValue != null || accessibilityIdentifier != null) {
        mod = mod.semantics {
            accessibilityLabel?.let { contentDescription = it }
            accessibilityHint?.let { hint -> onClick(label = hint, action = null) }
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
    return TepColor(fallback = fallback, semantic = semantic).resolve(colorScheme)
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
)

internal fun partitionToolbarChildren(children: List<Long>, store: TepStore): ToolbarPartitions {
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

internal fun resolveNavigationTitle(node: TepWidgetNode, store: TepStore, maxDepth: Int = 4): String? {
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
    val raw = key?.trim().orEmpty()
    if (raw.isEmpty()) return null
    val formattedKey = when (raw) {
        "return" -> "Enter"
        "escape" -> "Esc"
        "delete" -> "Del"
        "space", " " -> "Space"
        "tab" -> "Tab"
        "upArrow" -> "↑"
        "downArrow" -> "↓"
        "leftArrow" -> "←"
        "rightArrow" -> "→"
        else -> if (raw.length == 1) raw.uppercase() else raw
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
            return (sec * 1000.0).toInt().coerceIn(50, 10_000)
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
    itemHandles.forEach { itemHandle ->
        val itemNode = store.nodes[itemHandle] ?: return@forEach
        when (itemNode.kind) {
            "divider" -> HorizontalDivider(modifier = Modifier.padding(vertical = 4.dp))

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
                val subTitle = itemNode.title?.takeIf { it.isNotEmpty() } ?: "More"
                DropdownMenuItem(
                    text = {
                        Text(
                            text = subTitle,
                            modifier = Modifier.padding(start = indentDp.dp),
                        )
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
                        itemHandles = itemNode.children,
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
                val label = itemNode.title?.takeIf { it.isNotEmpty() }
                    ?: itemNode.text?.takeIf { it.isNotEmpty() }
                    ?: itemNode.children.firstNotNullOfOrNull { childId ->
                        val c = store.nodes[childId]
                        c?.text?.takeIf { it.isNotEmpty() } ?: c?.title?.takeIf { it.isNotEmpty() }
                    }.orEmpty()
                DropdownMenuItem(
                    text = {
                        Text(
                            text = label,
                            color = if (isDestructive) MaterialTheme.colorScheme.error else Color.Unspecified,
                            modifier = Modifier.padding(start = indentDp.dp),
                        )
                    },
                    leadingIcon = itemNode.materialIcon?.takeIf { it.isNotEmpty() }?.let { iconName ->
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

private val TepEllipseShape = GenericShape { size, _ ->
    addOval(androidx.compose.ui.geometry.Rect(0f, 0f, size.width, size.height))
}

internal fun resolveTepShape(
    shapeKind: String?,
    cornerRadiusDp: Float?,
    defaultRoundedCornerDp: Float = 0f,
): androidx.compose.ui.graphics.Shape = when (shapeKind) {
    "circle", "capsule" -> CircleShape
    "ellipse" -> TepEllipseShape
    "roundedRectangle" -> RoundedCornerShape((cornerRadiusDp ?: defaultRoundedCornerDp).dp)
    "rectangle" -> RectangleShape
    else -> if (cornerRadiusDp != null && cornerRadiusDp > 0f) {
        RoundedCornerShape(cornerRadiusDp.dp)
    } else {
        RoundedCornerShape(defaultRoundedCornerDp.dp)
    }
}
