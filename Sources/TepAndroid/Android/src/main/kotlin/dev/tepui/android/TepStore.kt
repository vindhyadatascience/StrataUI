package dev.tepui.android

import androidx.compose.ui.geometry.Rect
import androidx.compose.material3.ColorScheme
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.graphics.Color
import org.json.JSONObject

/**
 * Theme-aware wire color carrying both the light-theme RGBA fallback and an optional
 * `ColorValue.Semantic` token so Jetpack Compose resolves theme-dependent styles
 * against the active [MaterialTheme.colorScheme] in Light and Dark Mode.
 */
/** A part of a text with a style of its own; what is null is as in the rest of the text. */
data class TepTextRun(
    val text: String,
    val fontTextStyle: String? = null,
    val fontSizeSp: Float? = null,
    val fontWeight: String? = null,
    val isItalic: Boolean? = null,
    val isMonospaced: Boolean = false,
    val isSerif: Boolean = false,
    /** Below 0 for narrow letters: -0.5, -0.25, 0 and 0.25 have names in Swift. */
    val fontWidth: Float = 0f,
    val foreground: TepColor? = null,
    val background: TepColor? = null,
    val isUnderlined: Boolean = false,
    val isStruckThrough: Boolean = false,
    val trackingSp: Float? = null,
    val baselineOffsetSp: Float? = null,
    val link: String? = null,
    /** What is shown in place of the text. */
    val materialIcon: String? = null,
    val imageName: String? = null,
    /** In points, if a pixel of the image isn't one. */
    val imageWidth: Float? = null,
    val imageHeight: Float? = null,
)

data class TepWindowTab(
    val key: String,
    val title: String,
    val isClosable: Boolean = true,
)

data class TepWindowTabs(
    val tabs: List<TepWindowTab>,
    val selected: String? = null,
    val canAdd: Boolean = false,
    val canMove: Boolean = false,
)

data class TepColor(
    val fallback: Color,
    val semantic: String? = null,
) {
    fun resolve(colorScheme: ColorScheme): Color = when (semantic) {
        "primary" -> colorScheme.onSurface.copy(alpha = fallback.alpha)
        "secondary" -> {
            val alpha = if (fallback.alpha >= 0.695f) 1f else (fallback.alpha / 0.7f).coerceIn(0f, 1f)
            colorScheme.onSurfaceVariant.copy(alpha = alpha)
        }
        "tertiary" -> {
            val alpha = (0.65f * (fallback.alpha / 0.45f)).coerceIn(0f, 1f)
            colorScheme.onSurfaceVariant.copy(alpha = alpha)
        }
        "accent" -> colorScheme.primary.copy(alpha = fallback.alpha)
        "background" -> colorScheme.surface.copy(alpha = fallback.alpha)
        "secondaryBackground" -> colorScheme.surfaceContainerLow.copy(alpha = fallback.alpha)
        "tertiaryBackground" -> colorScheme.surfaceContainerHigh.copy(alpha = fallback.alpha)
        "material" -> colorScheme.surfaceContainer.copy(alpha = fallback.alpha.coerceIn(0f, 1f))
        "separator" -> {
            val alpha = if (fallback.alpha >= 0.345f) 1f else (fallback.alpha / 0.35f).coerceIn(0f, 1f)
            colorScheme.outlineVariant.copy(alpha = alpha)
        }
        else -> fallback
    }
}

data class TepInsets(
    val top: Float = 0f,
    val leading: Float = 0f,
    val bottom: Float = 0f,
    val trailing: Float = 0f,
)

data class TepGradientStop(
    val color: TepColor,
    val location: Float,
)

/** The lines above and below a row of a list. */
data class TepRowSeparators(
    val hidesAbove: Boolean = false,
    val hidesBelow: Boolean = false,
    val tintAbove: TepColor? = null,
    val tintBelow: TepColor? = null,
)

// A constructor has at most 255 slots on the JVM, with two for each Long and Double and one for each 32 defaults, and this
// one is close to that: what belongs together goes into a class of its own.
data class TepWidgetNode(
    val handle: Long,
    val kind: String,
    val text: String? = null,
    val title: String? = null,
    val placeholder: String? = null,
    val subtitle: String? = null,
    val materialIcon: String? = null,
    val isOn: Boolean = false,
    val hasDoubleValue: Boolean = false,
    val doubleValue: Double = 0.0,
    val rangeLower: Double = 0.0,
    val rangeUpper: Double = 1.0,
    val hasRangeUpper: Boolean = false,
    val stepValue: Double = 1.0,
    val hasStepValue: Boolean = false,
    val sliderDetails: TepSliderDetails? = null,
    val urlString: String? = null,
    val isExpanded: Boolean = true,
    val buttonRole: String? = null,
    val buttonStyle: String? = null,
    val controlSize: String? = null,
    val reportsPosition: Boolean = false,
    val sectionHasHeaderView: Boolean = false,
    val sectionHasFooterView: Boolean = false,
    /** "section", "header", "footer", "pinnedHeader" or "pinnedFooter", in a stack or grid. */
    val sectionPart: String? = null,
    val submitLabel: String? = null,
    val isTextSelectable: Boolean = false,
    val interactiveDismissDisabled: Boolean = false,
    val scrollDismissesKeyboard: String? = null,
    val scrollAnchors: TepScrollAnchors = TepScrollAnchors(),
    val scrollDisabled: Boolean = false,
    val textContentType: String? = null,
    val listRowBackground: TepColor? = null,
    val listRowInsets: TepInsets? = null,
    val listRowIndex: Int? = null,
    val listRowIsSelected: Boolean = false,
    val navigationBarHidden: Boolean? = null,
    val hidesBackButton: Boolean? = null,
    val hidesColumnHeaders: Boolean = false,
    val listSectionSpacing: Double? = null,
    val minListRowHeight: Double? = null,
    val alternatesRows: Boolean = false,
    val isBordered: Boolean = false,
    val hasLargeTitle: Boolean? = null,
    /** What to vibrate as, and a number that changes for each time: "success#3". */
    val sensoryFeedback: String? = null,
    val minimumScaleFactor: Float = 1f,
    val toggleStyle: String? = null,
    val pickerStyle: String? = null,
    val textFieldStyle: String? = null,
    val listStyle: String? = null,
    val tabViewStyle: String? = null,
    /// "never", "always" or "background", for pages.
    val bars: TepBars = TepBars(),
    val gestureKind: String? = null,
    /** A menu or swipe actions whose content comes once `onBoolChanged` has told that it opens. */
    val fillsWhenOpened: Boolean = false,
    /// Before the gestures of the views inside.
    val gestureGoesFirst: Boolean = false,
    /** A gradient for a text or a symbol, as JSON (`ForegroundPaint` of Swift). */
    val foregroundPaint: String? = null,
    val nativeViewType: String? = null,
    /** What a registered native view is to show: `nativeViewData` of the Swift view. */
    val nativeViewData: Map<String, String> = emptyMap(),
    val spacingDp: Float = 8f,
    val minLengthDp: Float? = null,
    val padding: TepInsets? = null,
    val paddingInsideBackground: Boolean = false,
    val paddingInsideFrame: Boolean = false,
    val frameHorizontalAlignment: String? = null,
    val frameVerticalAlignment: String? = null,
    val toolbarPlacement: String? = null,
    val widthDp: Float? = null,
    val heightDp: Float? = null,
    val minWidthDp: Float? = null,
    val maxWidthDp: Float? = null,
    val minHeightDp: Float? = null,
    val maxHeightDp: Float? = null,
    val fillMaxWidth: Boolean = false,
    val fillMaxHeight: Boolean = false,
    val horizontalAlignment: String? = null,
    val verticalAlignment: String? = null,
    val alignment: String? = null,
    val textAlignment: String? = null,
    val scrollAxes: String? = null,
    /** Where the scroll view starts and stays, 0 to 1, until someone scrolls away. */
    val fontSizeSp: Float? = null,
    val fontTextStyle: String? = null,
    val fontWeightName: String? = null,
    val isBold: Boolean = false,
    val isItalic: Boolean = false,
    val isMonospaced: Boolean = false,
    val isSerif: Boolean = false,
    /** Below 0 for narrow letters: -0.5, -0.25, 0 and 0.25 have names in Swift. */
    val fontWidth: Float = 0f,
    val isMonospacedDigit: Boolean = false,
    val textRuns: List<TepTextRun> = emptyList(),
    val lineLimit: Int? = null,
    val lineSpacingSp: Float? = null,
    val trackingSp: Float? = null,
    val foregroundColor: TepColor? = null,
    val backgroundColor: TepColor? = null,
    val fillColor: TepColor? = null,
    val tintColor: TepColor? = null,
    val borderColor: TepColor? = null,
    val borderWidthDp: Float? = null,
    val shapeKind: String? = null,
    val strokeColor: TepColor? = null,
    val strokeWidthDp: Float? = null,
    val cornerRadiusDp: Float? = null,
    val shadowColor: TepColor? = null,
    val shadowRadiusDp: Float? = null,
    val shadowXDp: Float? = null,
    val shadowYDp: Float? = null,
    val opacity: Float = 1f,
    val isDisabled: Boolean = false,
    val isFocused: Boolean = false,
    val tracksFocus: Boolean = false,
    /** A button that tells when it is pressed and released. */
    val tracksPresses: Boolean = false,
    val isSelected: Boolean = false,
    val accessibilityLabel: String? = null,
    val accessibilityHint: String? = null,
    val accessibilityValue: String? = null,
    val accessibilityHidden: Boolean = false,
    val accessibilityIdentifier: String? = null,
    val helpText: String? = null,
    val pointerStyle: String? = null,
    val navigationTitle: String? = null,
    val canGoBack: Boolean = false,
    val compactColumn: Int = 0,
    val navigationDepth: Int = 0,
    val gridColumnCount: Int? = null,
    val gridColumnSpecs: List<String> = emptyList(),
    val gridHorizontalSpacingDp: Float? = null,
    val columnTitles: List<String> = emptyList(),
    val sortColumnIndex: Int? = null,
    val sortAscending: Boolean = true,
    val tableColumnWidths: List<Float?> = emptyList(),
    val tableColumnMinWidths: List<Float?> = emptyList(),
    val tableColumnIDs: List<String> = emptyList(),
    val tableColumnTitles: List<String> = emptyList(),
    val tableColumnShown: List<Boolean> = emptyList(),
    val tableSelectionMode: String? = null,
    val totalRowCount: Int? = null,
    val visibleRowStart: Int = 0,
    val visibleRowEnd: Int = 0,
    val options: List<String> = emptyList(),
    val tabIcons: List<String> = emptyList(),
    val tabBadges: List<String> = emptyList(),
    val selectedIndex: Int = 0,
    val isPresented: Boolean = false,
    val alertTitle: String? = null,
    val alertMessage: String? = null,
    val badgeText: String? = null,
    val badgeProminence: String? = null,
    val gradientStops: List<TepGradientStop> = emptyList(),
    val gradientStartX: Float? = null,
    val gradientStartY: Float? = null,
    val gradientEndX: Float? = null,
    val gradientEndY: Float? = null,
    val canvasCommandsJson: String? = null,
    val imageDataBase64: String? = null,
    val imageName: String? = null,
    val imageResizable: Boolean = false,
    val imageContentMode: String? = null,
    val imagePointWidthDp: Float? = null,
    val imagePointHeightDp: Float? = null,
    val imageInterpolation: String? = null,
    val imageResizing: TepImageResizing? = null,
    val isTemplateImage: Boolean = false,
    val animationName: String? = null,
    val transitionName: String? = null,
    val dragPayload: String? = null,
    val acceptsDrop: Boolean = false,
    /** Others can be dropped on it to take its place. */
    val isMovable: Boolean = false,
    val commandMenuRole: String? = null,
    val windowTabs: TepWindowTabs? = null,
    val acceleratorKey: String? = null,
    val acceleratorModifiers: List<String> = emptyList(),
    val keyboardType: String? = null,
    val autocapitalization: String? = null,
    val autocorrectionDisabled: Boolean = false,
    val detentFractions: List<Double> = emptyList(),
    val detentHeights: List<Double> = emptyList(),
    val separators: TepRowSeparators = TepRowSeparators(),
    val listIndex: TepListIndex = TepListIndex(),
    val listRowSpacing: Double? = null,
    val accessibilityTraits: Set<String> = emptySet(),
    val accessibilitySortPriority: Float? = null,
    val layoutDirection: String? = null,
    val accessibilityChildren: String? = null,
    val accessibilityActions: List<String> = emptyList(),
    /** Start and end; empty if Swift only wants to know what is selected, null if it doesn't. */
    val textSelection: List<Int>? = null,
    val allowsHitTesting: Boolean = true,
    val isClipped: Boolean = false,
    val clipPathJson: String? = null,
    /** Four rows of five: what the colors of the view and all in it become. */
    val colorMatrix: List<Float>? = null,
    val imageScale: Float = 1f,
    val blendMode: String? = null,
    val scrollSnap: String? = null,
    val isScrollTargetLayout: Boolean = false,
    val navigationSubtitle: String? = null,
    val barBackground: TepColor? = null,
    val sheetBackground: TepColor? = null,
    val sheetCornerRadius: Float? = null,
    val sheetOpenThrough: Float? = null,
    val hidesScrollBackground: Boolean = false,
    val turn: TepTurn = TepTurn(),
    val buttonBorderShape: String? = null,
    val gridCellColumns: Int = 1,
    val gridColumnAlignment: String? = null,
    val gridCellAnchorX: Float? = null,
    val gridCellAnchorY: Float? = null,
    val gridCellUnsizedHorizontally: Boolean = false,
    val gridCellUnsizedVertically: Boolean = false,
    /** How far from its place it is drawn, in parts of its own size. */
    val shiftX: Float = 0f,
    val shiftY: Float = 0f,
    /** "vertical" or "horizontal" for a removed view that is leaving: it takes no room in that direction. */
    val collapses: String? = null,
    val isMultiline: Boolean = false,
    val rotationDegrees: Float? = null,
    val scaleX: Float? = null,
    val anchorX: Float? = null,
    val anchorY: Float? = null,
    val scaleY: Float? = null,
    val offsetXDp: Float? = null,
    val offsetYDp: Float? = null,
    val aspectRatio: Float? = null,
    val aspectRatioContentMode: String? = null,
    val measuresIdealHeight: Boolean = false,
    val fixedSizeHorizontal: Boolean = false,
    val fixedSizeVertical: Boolean = false,
    val webHTML: String? = null,
    val webBaseURL: String? = null,
    val webJavaScriptEnabled: Boolean = true,
    val layoutPriority: Float? = null,
    /** The numbers of `Edge.Set`: top 1, leading 2, bottom 4, trailing 8. */
    val ignoredSafeEdges: Int = 0,
    val progressViewStyle: String? = null,
    val blurRadiusDp: Float? = null,
    val glassEffect: Boolean = false,
    val columnVisibility: String? = null,
    val sidebarWidthDp: Float? = null,
    val stackSizedBy: String? = null,
    /** Whether the last child of a stack cuts the others and isn't shown itself. */
    val isMask: Boolean = false,
    val windowSceneID: String? = null,
    val matchedGeometryID: String? = null,
    val children: List<Long> = emptyList(),
    val scrollRequest: TepScrollRequest? = null,
)

/** Asks for a widget to be scrolled into view; without an anchor, as little as it takes. */
data class TepScrollRequest(val id: Long, val anchorX: Float?, val anchorY: Float?)

/**
 * Reactive Jetpack Compose widget store backed by [mutableStateMapOf].
 *
 * When [applyMutationBatchJson] processes a batched JSON diff from Swift `TepCore`,
 * only modified entries in [nodes] change—causing Compose to recompose solely those widgets.
 */
class TepStore {
    val nodes = mutableStateMapOf<Long, TepWidgetNode>()
    var rootHandle by mutableStateOf<Long?>(null)
    /** Whether Swift took the key press that was last sent. */
    internal var keyWasHandled = false
    /** What Swift said to the last drag that was about to begin; null before it answered. */
    internal var dragAnswer: TepDragAnswer? = null
    /** Whether something of this app is being dragged. */
    internal var isDragging = false

    /** Where each `matchedGeometryEffect` was last shown, in the window, and by which widget. */
    internal val matchedPlaces = mutableMapOf<String, Pair<Long, Rect>>()

    var lastBatchAnimationName by mutableStateOf<String?>(null)

    /** The same, until it is over: the batches after it hold the frames of what TepCore animates. */
    var layoutAnimationName by mutableStateOf<String?>(null)
    private var layoutAnimationEnd = 0L

    /** The widget last scrolled to, for lists, which may first have to compose its row. */
    var scrollTarget by mutableStateOf<Pair<Long, TepScrollRequest>?>(null)
    private var scrollCount = 0L
    private val openScrolls = mutableSetOf<Long>()

    var keepsScreenOn by mutableStateOf(false)
        private set

    /** Grows with each change to what is shown. */
    internal var changes = 0
        private set

    /** The window's `@SceneStorage` values as of when it last went to the background. */
    var sceneState: String? = null
        private set

    /** Whether the caller is the one to carry out this request: false once it has been. */
    fun takeScroll(request: TepScrollRequest): Boolean = openScrolls.remove(request.id)

    /** Whether `handle` is `ancestor` or somewhere below it. */
    fun contains(ancestor: Long, handle: Long): Boolean =
        ancestor == handle || nodes[ancestor]?.children?.any { contains(it, handle) } == true

    /** Carries out what the app asks of the system. Until there is someone to, it waits. */
    var onHostCommand: ((TepHostCommand) -> Unit)? = null
        set(value) {
            field = value
            if (value != null) {
                val waiting = waitingCommands.toList()
                waitingCommands.clear()
                waiting.forEach(value)
            }
        }

    /** The file dialog that is open. Here, as the activity may be made anew behind it. */
    internal var openFileDialog: TepFileRequest? = null

    private val keptStates = mutableMapOf<Long, MutableMap<String, Any>>()

    /**
     * Where a view is scrolled to, for as long as it exists. Compose forgets what isn't shown, such
     * as a page that another was pushed over.
     */
    @Suppress("UNCHECKED_CAST")
    internal fun <State : Any> kept(handle: Long, name: String, make: () -> State): State =
        keptStates.getOrPut(handle) { mutableMapOf() }.getOrPut(name, make) as State

    private val waitingCommands = mutableListOf<TepHostCommand>()

    private fun send(command: TepHostCommand) {
        onHostCommand?.invoke(command) ?: waitingCommands.add(command)
    }

    /** The animation each view came with. By the time it is first drawn, a frame can have brought another batch. */
    internal val createdWith = mutableMapOf<Long, String>()

    /** Told by each batch whether the app wants to hear of the display's frames, because something moves. */
    internal var onFramesWanted: ((Boolean) -> Unit)? = null

    fun applyMutationBatchJson(json: String) {
        if (json.isBlank()) return
        val batch = JSONObject(json)
        onFramesWanted?.invoke(batch.optBoolean("wantsFrames"))
        lastBatchAnimationName = batch.optStringOrNull("animationName")
        val now = System.nanoTime() / 1_000_000
        lastBatchAnimationName?.let {
            layoutAnimationName = it
            layoutAnimationEnd = now + parseAnimationDurationMs(it).coerceAtLeast(250)
        } ?: run { if (now >= layoutAnimationEnd) layoutAnimationName = null }
        val mutations = batch.optJSONArray("mutations") ?: return
        changes += mutations.length()
        for (i in 0 until mutations.length()) {
            val item = mutations.getJSONObject(i)
            when (item.optString("op")) {
                "create" -> {
                    val handle = item.getLong("handle")
                    val payload = item.getJSONObject("widget")
                    nodes[handle] = parseWidget(handle, payload, existingChildren = emptyList())
                    lastBatchAnimationName?.let { createdWith[handle] = it }
                }
                "update" -> {
                    val handle = item.getLong("handle")
                    val payload = item.getJSONObject("widget")
                    val previous = nodes[handle]
                    nodes[handle] = parseWidget(handle, payload, existingChildren = previous?.children ?: emptyList())
                        .copy(scrollRequest = previous?.scrollRequest)
                }
                "destroy" -> {
                    val handle = item.getLong("handle")
                    nodes.remove(handle)
                    keptStates.remove(handle)
                    createdWith.remove(handle)
                }
                "setChildren" -> {
                    val parent = item.getLong("handle")
                    val arr = item.optJSONArray("children")
                    val childList = buildList {
                        if (arr != null) {
                            for (j in 0 until arr.length()) {
                                add(arr.getLong(j))
                            }
                        }
                    }
                    nodes[parent]?.let { existing ->
                        nodes[parent] = existing.copy(children = childList)
                    }
                }
                "scrollIntoView" -> {
                    val handle = item.getLong("handle")
                    nodes[handle]?.let { existing ->
                        fun anchor(name: String) = if (item.has(name)) item.getDouble(name).toFloat() else null
                        val request = TepScrollRequest(++scrollCount, anchor("anchorX"), anchor("anchorY"))
                        // One that has not been carried out by now has no visible target.
                        openScrolls.removeAll { it < scrollCount - 8 }
                        openScrolls.add(request.id)
                        nodes[handle] = existing.copy(scrollRequest = request)
                        scrollTarget = handle to request
                    }
                }
                "openURL" -> send(TepHostCommand.OpenUrl(item.getString("text")))
                "sceneState" -> sceneState = item.getString("text").ifEmpty { null }
                "requestFiles" -> send(TepHostCommand.RequestFiles(TepFileRequest(item.getJSONObject("files"))))

                "keyHandled" -> keyWasHandled = true
                "dragBegins" -> dragAnswer = TepDragAnswer(
                    item.optStringOrNull("text"),
                    item.optJSONObject("dragPicture")?.let {
                        TepDragPicture(it.getString("image"), it.getDouble("width").toFloat(), it.getDouble("height").toFloat())
                    },
                )
                "copyText" -> send(TepHostCommand.CopyText(item.getString("text"), item.optStringOrNull("payload")))
                "copyLocalText" -> send(TepHostCommand.CopyText(item.getString("text"), isLocal = true))
                "expireClipboard" -> send(TepHostCommand.ExpireClipboard(item.getString("text").toLong()))
                "shareText" -> send(TepHostCommand.ShareText(item.getString("text")))
                "openWindow" -> send(
                    TepHostCommand.OpenWindow(
                        sceneId = item.optString("text", ""),
                        payload = item.optStringOrNull("payload"),
                        isNew = item.optBoolean("boolValue", false),
                    ),
                )
                "keepScreenOn" -> keepsScreenOn = item.optBoolean("boolValue", false)
                "haptic" -> send(TepHostCommand.Vibrate(item.getString("text")))
                "sound" -> send(TepHostCommand.Sound(TepSoundRequest(item.getJSONObject("sound"))))
                "finish" -> send(TepHostCommand.Finish)
                "present" -> send(TepHostCommand.Present)
                "setFullscreen" -> send(TepHostCommand.SetFullscreen(item.optBoolean("boolValue", false)))
                "setRoot" -> {
                    rootHandle = if (item.isNull("handle")) null else item.getLong("handle")
                }
            }
        }
    }

    private fun parseWidget(handle: Long, obj: JSONObject, existingChildren: List<Long>): TepWidgetNode {
        val paddingObj = obj.optJSONObject("padding")
        val padding = paddingObj?.let {
            TepInsets(
                top = it.optDouble("top", 0.0).toFloat(),
                leading = it.optDouble("leading", 0.0).toFloat(),
                bottom = it.optDouble("bottom", 0.0).toFloat(),
                trailing = it.optDouble("trailing", 0.0).toFloat(),
            )
        }

        val cols = buildList {
            obj.optJSONArray("columnTitles")?.let { arr ->
                for (i in 0 until arr.length()) add(arr.getString(i))
            }
        }
        val tableColWidths = buildList {
            obj.optJSONArray("tableColumnWidths")?.let { arr ->
                for (i in 0 until arr.length()) {
                    add(if (arr.isNull(i)) null else arr.optDouble(i).toFloat())
                }
            }
        }
        val tableColMinWidths = buildList {
            obj.optJSONArray("tableColumnMinWidths")?.let { arr ->
                for (i in 0 until arr.length()) {
                    add(if (arr.isNull(i)) null else arr.optDouble(i).toFloat())
                }
            }
        }
        val tableColIDs = buildList {
            obj.optJSONArray("tableColumnIDs")?.let { arr ->
                for (i in 0 until arr.length()) add(arr.getString(i))
            }
        }
        val tableColTitles = buildList {
            obj.optJSONArray("tableColumnTitles")?.let { arr ->
                for (i in 0 until arr.length()) add(arr.getString(i))
            }
        }
        val tableColShown = buildList {
            obj.optJSONArray("tableColumnShown")?.let { arr ->
                for (i in 0 until arr.length()) add(arr.optBoolean(i, true))
            }
        }
        val gridSpecs = buildList {
            obj.optJSONArray("gridColumnSpecs")?.let { arr ->
                for (i in 0 until arr.length()) add(arr.getString(i))
            }
        }
        val opts = buildList {
            obj.optJSONArray("options")?.let { arr ->
                for (i in 0 until arr.length()) add(arr.getString(i))
            }
        }
        val tabIcons = buildList {
            obj.optJSONArray("tabIcons")?.let { arr ->
                for (i in 0 until arr.length()) add(arr.getString(i))
            }
        }
        val tabBadges = buildList {
            obj.optJSONArray("tabBadges")?.let { arr ->
                for (i in 0 until arr.length()) add(arr.getString(i))
            }
        }
        val stops = buildList {
            obj.optJSONArray("gradientStops")?.let { arr ->
                for (i in 0 until arr.length()) {
                    val item = arr.getJSONObject(i)
                    val color = parseColor(item.optJSONObject("color"))
                    if (color != null) {
                        add(TepGradientStop(color = color, location = item.optDouble("location", 0.0).toFloat()))
                    }
                }
            }
        }
        val canvasCommandsJson = obj.optJSONArray("canvasCommands")?.toString()
        val acceleratorModifiers = buildList {
            obj.optJSONArray("acceleratorModifiers")?.let { arr ->
                for (i in 0 until arr.length()) add(arr.getString(i))
            }
        }

        return TepWidgetNode(
            handle = handle,
            kind = obj.optString("kind"),
            text = obj.optStringOrNull("text"),
            title = obj.optStringOrNull("title"),
            placeholder = obj.optStringOrNull("placeholder"),
            subtitle = obj.optStringOrNull("subtitle"),
            materialIcon = obj.optStringOrNull("materialIcon"),
            isOn = obj.optBoolean("isOn", false),
            hasDoubleValue = obj.optBoolean("hasDoubleValue", obj.has("doubleValue")),
            doubleValue = obj.optDouble("doubleValue", 0.0),
            rangeLower = obj.optDouble("rangeLower", 0.0),
            rangeUpper = obj.optDouble("rangeUpper", 1.0),
            hasRangeUpper = obj.has("rangeUpper") && !obj.isNull("rangeUpper"),
            stepValue = obj.optDouble("stepValue", 1.0),
            hasStepValue = obj.has("stepValue") && !obj.isNull("stepValue"),
            sliderDetails = obj.optJSONObject("sliderDetails")?.let(::TepSliderDetails),
            urlString = obj.optStringOrNull("urlString"),
            isExpanded = obj.optBoolean("isExpanded", true),
            buttonRole = obj.optStringOrNull("buttonRole"),
            minimumScaleFactor = obj.optDouble("minimumScaleFactor", 1.0).toFloat(),
            submitLabel = obj.optStringOrNull("submitLabel"),
            isTextSelectable = obj.optBoolean("isTextSelectable", false),
            interactiveDismissDisabled = obj.optBoolean("interactiveDismissDisabled", false),
            scrollDismissesKeyboard = obj.optStringOrNull("scrollDismissesKeyboard"),
            scrollAnchors = TepScrollAnchors(obj),
            scrollDisabled = obj.optBoolean("scrollDisabled", false),
            textContentType = obj.optStringOrNull("textContentType"),
            listRowInsets = obj.optJSONObject("listRowInsets")?.let {
                TepInsets(
                    top = it.optDouble("top", 0.0).toFloat(),
                    leading = it.optDouble("leading", 0.0).toFloat(),
                    bottom = it.optDouble("bottom", 0.0).toFloat(),
                    trailing = it.optDouble("trailing", 0.0).toFloat(),
                )
            },
            listRowBackground = parseColor(obj.optJSONObject("listRowBackground")),
            listRowIndex = if (obj.has("listRowIndex")) obj.optInt("listRowIndex") else null,
            listRowIsSelected = obj.optBoolean("listRowIsSelected", false),
            hasLargeTitle = if (obj.has("hasLargeTitle")) obj.optBoolean("hasLargeTitle") else null,
            hidesBackButton = if (obj.has("hidesBackButton")) obj.optBoolean("hidesBackButton") else null,
            alternatesRows = obj.optBoolean("alternatesRows", false),
            isBordered = obj.optBoolean("isBordered", false),
            listSectionSpacing = if (obj.has("listSectionSpacing")) obj.optDouble("listSectionSpacing") else null,
            minListRowHeight = if (obj.has("minListRowHeight")) obj.optDouble("minListRowHeight") else null,
            hidesColumnHeaders = obj.optBoolean("hidesColumnHeaders", false),
            navigationBarHidden = if (obj.has("navigationBarHidden")) obj.optBoolean("navigationBarHidden") else null,
            sensoryFeedback = obj.optStringOrNull("sensoryFeedback"),
            sectionHasHeaderView = obj.optBoolean("sectionHasHeaderView", false),
            sectionHasFooterView = obj.optBoolean("sectionHasFooterView", false),
            sectionPart = obj.optString("sectionPart").takeIf { it.isNotEmpty() },
            reportsPosition = obj.optBoolean("reportsPosition", false),
            controlSize = obj.optStringOrNull("controlSize"),
            buttonStyle = obj.optStringOrNull("buttonStyle"),
            toggleStyle = obj.optStringOrNull("toggleStyle"),
            pickerStyle = obj.optStringOrNull("pickerStyle"),
            textFieldStyle = obj.optStringOrNull("textFieldStyle"),
            listStyle = obj.optStringOrNull("listStyle"),
            tabViewStyle = obj.optStringOrNull("tabViewStyle"),
            bars = TepBars(obj),
            gestureKind = obj.optStringOrNull("gestureKind"),
            fillsWhenOpened = obj.optBoolean("fillsWhenOpened", false),
            gestureGoesFirst = obj.optBoolean("gestureGoesFirst", false),
            foregroundPaint = obj.optJSONObject("foregroundPaint")?.toString(),
            nativeViewType = obj.optStringOrNull("nativeViewType"),
            nativeViewData = obj.optJSONObject("nativeViewData")?.let { data -> data.keys().asSequence().associateWith { data.getString(it) } }.orEmpty(),
            spacingDp = obj.optDouble("spacing", 8.0).toFloat(),
            minLengthDp = if (obj.has("minLength")) obj.optDouble("minLength").toFloat() else null,
            padding = padding,
            paddingInsideBackground = obj.optBoolean("paddingInsideBackground", false),
            paddingInsideFrame = obj.optBoolean("paddingInsideFrame", false),
            frameHorizontalAlignment = obj.optStringOrNull("frameHorizontalAlignment"),
            frameVerticalAlignment = obj.optStringOrNull("frameVerticalAlignment"),
            toolbarPlacement = obj.optStringOrNull("toolbarPlacement"),
            widthDp = if (obj.has("width")) obj.optDouble("width").toFloat() else null,
            heightDp = if (obj.has("height")) obj.optDouble("height").toFloat() else null,
            minWidthDp = if (obj.has("minWidth")) obj.optDouble("minWidth").toFloat() else null,
            maxWidthDp = if (obj.has("maxWidth")) obj.optDouble("maxWidth").toFloat() else null,
            minHeightDp = if (obj.has("minHeight")) obj.optDouble("minHeight").toFloat() else null,
            maxHeightDp = if (obj.has("maxHeight")) obj.optDouble("maxHeight").toFloat() else null,
            fillMaxWidth = obj.optBoolean("fillMaxWidth", false),
            fillMaxHeight = obj.optBoolean("fillMaxHeight", false),
            horizontalAlignment = obj.optStringOrNull("horizontalAlignment"),
            verticalAlignment = obj.optStringOrNull("verticalAlignment"),
            alignment = obj.optStringOrNull("alignment"),
            textAlignment = obj.optStringOrNull("textAlignment"),
            scrollAxes = obj.optStringOrNull("scrollAxes"),
            fontSizeSp = if (obj.has("fontSize")) obj.optDouble("fontSize").toFloat() else null,
            fontTextStyle = obj.optStringOrNull("fontTextStyle"),
            fontWeightName = obj.optStringOrNull("fontWeight"),
            isBold = obj.optBoolean("isBold", false) || obj.optString("fontWeight") in listOf("bold", "semibold", "heavy", "black"),
            isItalic = obj.optBoolean("isItalic", false),
            isMonospaced = obj.optBoolean("isMonospaced", false),
            isSerif = obj.optBoolean("isSerif", false),
            fontWidth = obj.optDouble("fontWidth", 0.0).toFloat(),
            isMonospacedDigit = obj.optBoolean("isMonospacedDigit", false),
            textRuns = parseTextRuns(obj.optJSONArray("textRuns")),
            lineLimit = if (obj.has("lineLimit")) obj.optInt("lineLimit") else null,
            lineSpacingSp = if (obj.has("lineSpacing")) obj.optDouble("lineSpacing").toFloat() else null,
            trackingSp = if (obj.has("tracking")) obj.optDouble("tracking").toFloat() else null,
            foregroundColor = parseColor(obj.optJSONObject("foreground")),
            backgroundColor = parseColor(obj.optJSONObject("background")),
            fillColor = parseColor(obj.optJSONObject("fillColor")),
            tintColor = parseColor(obj.optJSONObject("tint")),
            borderColor = parseColor(obj.optJSONObject("borderColor")),
            borderWidthDp = if (obj.has("borderWidth")) obj.optDouble("borderWidth").toFloat() else null,
            shapeKind = obj.optStringOrNull("shapeKind"),
            strokeColor = parseColor(obj.optJSONObject("strokeColor")),
            strokeWidthDp = if (obj.has("strokeWidth")) obj.optDouble("strokeWidth").toFloat() else null,
            cornerRadiusDp = if (obj.has("cornerRadius")) obj.optDouble("cornerRadius").toFloat() else null,
            shadowColor = parseColor(obj.optJSONObject("shadowColor")),
            shadowRadiusDp = if (obj.has("shadowRadius")) obj.optDouble("shadowRadius").toFloat() else null,
            shadowXDp = if (obj.has("shadowX")) obj.optDouble("shadowX").toFloat() else null,
            shadowYDp = if (obj.has("shadowY")) obj.optDouble("shadowY").toFloat() else null,
            opacity = obj.optDouble("opacity", 1.0).toFloat(),
            isDisabled = obj.optBoolean("isDisabled", false),
            isFocused = obj.optBoolean("isFocused", false),
            tracksFocus = obj.has("isFocused"),
            tracksPresses = obj.optBoolean("tracksPresses", false),
            isSelected = obj.optBoolean("isSelected", false),
            accessibilityLabel = obj.optStringOrNull("accessibilityLabel"),
            accessibilityHint = obj.optStringOrNull("accessibilityHint"),
            accessibilityValue = obj.optStringOrNull("accessibilityValue"),
            accessibilityHidden = obj.optBoolean("accessibilityHidden", false),
            accessibilityIdentifier = obj.optStringOrNull("accessibilityIdentifier"),
            helpText = obj.optStringOrNull("helpText"),
            pointerStyle = obj.optStringOrNull("pointerStyle"),
            navigationTitle = obj.optStringOrNull("navigationTitle"),
            canGoBack = obj.optBoolean("canGoBack", false),
            compactColumn = obj.optInt("compactColumn", 0),
            navigationDepth = obj.optInt("navigationDepth", 0),
            gridColumnCount = if (obj.has("gridColumnCount")) obj.optInt("gridColumnCount") else null,
            gridColumnSpecs = gridSpecs,
            gridHorizontalSpacingDp = if (obj.has("gridHorizontalSpacing")) obj.optDouble("gridHorizontalSpacing").toFloat() else null,
            columnTitles = cols,
            sortColumnIndex = if (obj.has("sortColumnIndex")) obj.optInt("sortColumnIndex") else null,
            sortAscending = obj.optBoolean("sortAscending", true),
            tableColumnWidths = tableColWidths,
            tableColumnMinWidths = tableColMinWidths,
            tableColumnIDs = tableColIDs,
            tableColumnTitles = tableColTitles,
            tableColumnShown = tableColShown,
            tableSelectionMode = obj.optStringOrNull("tableSelectionMode"),
            totalRowCount = if (obj.has("totalRowCount")) obj.optInt("totalRowCount") else null,
            visibleRowStart = obj.optInt("visibleRowStart", 0),
            visibleRowEnd = obj.optInt("visibleRowEnd", 0),
            options = opts,
            tabIcons = tabIcons,
            tabBadges = tabBadges,
            selectedIndex = obj.optInt("selectedIndex", 0),
            isPresented = obj.optBoolean("isPresented", false),
            alertTitle = obj.optStringOrNull("alertTitle"),
            alertMessage = obj.optStringOrNull("alertMessage"),
            badgeText = obj.optStringOrNull("badgeText"),
            badgeProminence = obj.optStringOrNull("badgeProminence"),
            gradientStops = stops,
            gradientStartX = if (obj.has("gradientStartX")) obj.optDouble("gradientStartX").toFloat() else null,
            gradientStartY = if (obj.has("gradientStartY")) obj.optDouble("gradientStartY").toFloat() else null,
            gradientEndX = if (obj.has("gradientEndX")) obj.optDouble("gradientEndX").toFloat() else null,
            gradientEndY = if (obj.has("gradientEndY")) obj.optDouble("gradientEndY").toFloat() else null,
            canvasCommandsJson = canvasCommandsJson,
            imageDataBase64 = obj.optStringOrNull("imageDataBase64"),
            imageName = obj.optStringOrNull("imageName"),
            imageResizable = obj.optBoolean("imageResizable", false),
            imageContentMode = obj.optStringOrNull("imageContentMode"),
            imagePointWidthDp = if (obj.has("imagePointWidth")) obj.optDouble("imagePointWidth").toFloat() else null,
            imagePointHeightDp = if (obj.has("imagePointHeight")) obj.optDouble("imagePointHeight").toFloat() else null,
            imageInterpolation = obj.optStringOrNull("imageInterpolation"),
            isTemplateImage = obj.optBoolean("isTemplateImage", false),
            imageResizing = obj.optJSONObject("imageResizing")?.let(::TepImageResizing),
            animationName = obj.optStringOrNull("animationName"),
            transitionName = obj.optStringOrNull("transitionName"),
            dragPayload = obj.optStringOrNull("dragPayload"),
            acceptsDrop = obj.optBoolean("acceptsDrop", false),
            isMovable = obj.optBoolean("isMovable", false),
            commandMenuRole = obj.optStringOrNull("commandMenuRole"),
            windowTabs = parseWindowTabs(obj.optJSONObject("windowTabs")),
            acceleratorKey = obj.optStringOrNull("acceleratorKey"),
            acceleratorModifiers = acceleratorModifiers,
            keyboardType = obj.optStringOrNull("keyboardType"),
            autocapitalization = obj.optStringOrNull("autocapitalization"),
            autocorrectionDisabled = obj.optBoolean("autocorrectionDisabled", false),
            detentFractions = obj.optJSONArray("detentFractions")
                ?.let { a -> (0 until a.length()).map(a::getDouble) } ?: emptyList(),
            detentHeights = obj.optJSONArray("detentHeights")
                ?.let { a -> (0 until a.length()).map(a::getDouble) } ?: emptyList(),
            separators = TepRowSeparators(
                hidesAbove = obj.optBoolean("hidesSeparatorAbove", false),
                hidesBelow = obj.optBoolean("hidesSeparatorBelow", false),
                tintAbove = parseColor(obj.optJSONObject("separatorTintAbove")),
                tintBelow = parseColor(obj.optJSONObject("separatorTintBelow")),
            ),
            listIndex = TepListIndex(obj.optStringOrNull("sectionIndexLabel"), obj.optBoolean("hidesSectionIndex", false)),
            listRowSpacing = if (obj.has("listRowSpacing")) obj.getDouble("listRowSpacing") else null,
            accessibilitySortPriority = if (obj.has("accessibilitySortPriority")) obj.optDouble("accessibilitySortPriority").toFloat() else null,
            layoutDirection = obj.optStringOrNull("layoutDirection"),
            accessibilityTraits = obj.optJSONArray("accessibilityTraits")
                ?.let { a -> (0 until a.length()).map(a::getString).toSet() } ?: emptySet(),
            textSelection = obj.optJSONArray("textSelection")?.let { range -> List(range.length()) { range.getInt(it) } },
            accessibilityActions = obj.optJSONArray("accessibilityActions")
                ?.let { names -> List(names.length()) { names.getString(it) } } ?: emptyList(),
            accessibilityChildren = obj.optStringOrNull("accessibilityChildren"),
            allowsHitTesting = obj.optBoolean("allowsHitTesting", true),
            isClipped = obj.optBoolean("isClipped", false),
            clipPathJson = obj.optJSONArray("clipPath")?.toString(),
            colorMatrix = obj.optJSONArray("colorMatrix")?.let { list -> List(list.length()) { list.optDouble(it).toFloat() } },
            imageScale = obj.optDouble("imageScale", 1.0).toFloat(),
            blendMode = obj.optStringOrNull("blendMode"),
            scrollSnap = obj.optStringOrNull("scrollSnap"),
            isScrollTargetLayout = obj.optBoolean("isScrollTargetLayout", false),
            navigationSubtitle = obj.optStringOrNull("navigationSubtitle"),
            barBackground = parseColor(obj.optJSONObject("barBackground")),
            sheetBackground = parseColor(obj.optJSONObject("sheetBackground")),
            sheetCornerRadius = if (obj.has("sheetCornerRadius")) obj.optDouble("sheetCornerRadius").toFloat() else null,
            sheetOpenThrough = if (obj.has("sheetOpenThrough")) obj.optDouble("sheetOpenThrough").toFloat() else null,
            hidesScrollBackground = obj.optBoolean("hidesScrollBackground", false),
            turn = TepTurn(obj),
            buttonBorderShape = obj.optStringOrNull("buttonBorderShape"),
            gridCellColumns = obj.optInt("gridCellColumns", 1).coerceAtLeast(1),
            gridColumnAlignment = obj.optStringOrNull("gridColumnAlignment"),
            gridCellAnchorX = if (obj.has("gridCellAnchorX")) obj.optDouble("gridCellAnchorX").toFloat() else null,
            gridCellAnchorY = if (obj.has("gridCellAnchorY")) obj.optDouble("gridCellAnchorY").toFloat() else null,
            gridCellUnsizedHorizontally = obj.optBoolean("gridCellUnsizedHorizontally", false),
            gridCellUnsizedVertically = obj.optBoolean("gridCellUnsizedVertically", false),
            shiftX = obj.optDouble("shiftX", 0.0).toFloat(),
            shiftY = obj.optDouble("shiftY", 0.0).toFloat(),
            collapses = obj.optStringOrNull("collapses"),
            isMultiline = obj.optBoolean("isMultiline", false),
            rotationDegrees = if (obj.has("rotationDegrees")) obj.optDouble("rotationDegrees").toFloat() else null,
            anchorX = if (obj.has("anchorX")) obj.optDouble("anchorX").toFloat() else null,
            anchorY = if (obj.has("anchorY")) obj.optDouble("anchorY").toFloat() else null,
            scaleX = if (obj.has("scaleX")) obj.optDouble("scaleX").toFloat() else null,
            scaleY = if (obj.has("scaleY")) obj.optDouble("scaleY").toFloat() else null,
            offsetXDp = if (obj.has("offsetX")) obj.optDouble("offsetX").toFloat() else null,
            offsetYDp = if (obj.has("offsetY")) obj.optDouble("offsetY").toFloat() else null,
            aspectRatio = if (obj.has("aspectRatio")) obj.optDouble("aspectRatio").toFloat() else null,
            aspectRatioContentMode = obj.optStringOrNull("aspectRatioContentMode"),
            measuresIdealHeight = obj.optBoolean("measuresIdealHeight", false),
            fixedSizeHorizontal = obj.optBoolean("fixedSizeHorizontal", false),
            fixedSizeVertical = obj.optBoolean("fixedSizeVertical", false),
            webHTML = obj.optStringOrNull("webHTML"),
            webBaseURL = obj.optStringOrNull("webBaseURL"),
            webJavaScriptEnabled = obj.optBoolean("webJavaScriptEnabled", true),
            layoutPriority = if (obj.has("layoutPriority")) obj.optDouble("layoutPriority").toFloat() else null,
            ignoredSafeEdges = if (obj.optBoolean("ignoresSafeArea")) obj.optInt("safeAreaEdges", ALL_EDGES) else 0,
            progressViewStyle = obj.optStringOrNull("progressViewStyle"),
            blurRadiusDp = if (obj.has("blurRadius")) obj.optDouble("blurRadius").toFloat() else null,
            glassEffect = obj.optBoolean("glassEffect", false),
            columnVisibility = obj.optStringOrNull("columnVisibility"),
            sidebarWidthDp = if (obj.has("sidebarWidth")) obj.optDouble("sidebarWidth").toFloat() else null,
            isMask = obj.optBoolean("isMask", false),
            stackSizedBy = obj.optStringOrNull("stackSizedBy"),
            windowSceneID = obj.optStringOrNull("windowSceneID"),
            matchedGeometryID = obj.optStringOrNull("matchedGeometryID"),
            children = existingChildren,
        )
    }

    private fun parseTextRuns(runs: org.json.JSONArray?): List<TepTextRun> {
        if (runs == null) return emptyList()
        return List(runs.length()) { index ->
            val run = runs.getJSONObject(index)
            fun number(name: String) = if (run.has(name)) run.getDouble(name).toFloat() else null
            TepTextRun(
                text = run.getString("text"),
                fontTextStyle = run.optStringOrNull("fontTextStyle"),
                fontSizeSp = number("fontSize"),
                fontWeight = run.optStringOrNull("fontWeight"),
                isItalic = if (run.has("isItalic")) run.getBoolean("isItalic") else null,
                isMonospaced = run.optBoolean("isMonospaced", false),
                isSerif = run.optBoolean("isSerif", false),
                fontWidth = run.optDouble("fontWidth", 0.0).toFloat(),
                foreground = parseColor(run.optJSONObject("foreground")),
                background = parseColor(run.optJSONObject("background")),
                isUnderlined = run.optBoolean("isUnderlined", false),
                isStruckThrough = run.optBoolean("isStruckThrough", false),
                trackingSp = number("tracking"),
                baselineOffsetSp = number("baselineOffset"),
                link = run.optStringOrNull("link"),
                materialIcon = run.optStringOrNull("materialIcon"),
                imageName = run.optStringOrNull("imageName"),
                imageWidth = number("imageWidth"),
                imageHeight = number("imageHeight"),
            )
        }
    }

    private fun parseWindowTabs(obj: JSONObject?): TepWindowTabs? {
        if (obj == null) return null
        val tabsArray = obj.optJSONArray("tabs")
        val tabs = if (tabsArray != null) {
            List(tabsArray.length()) { index ->
                val item = tabsArray.getJSONObject(index)
                TepWindowTab(
                    key = item.getString("key"),
                    title = item.getString("title"),
                    isClosable = item.optBoolean("isClosable", true),
                )
            }
        } else {
            emptyList()
        }
        return TepWindowTabs(
            tabs = tabs,
            selected = obj.optStringOrNull("selected"),
            canAdd = obj.optBoolean("canAdd", false),
            canMove = obj.optBoolean("canMove", false),
        )
    }

    private fun parseColor(obj: JSONObject?): TepColor? {
        if (obj == null) return null
        val fallback = Color(
            red = obj.optDouble("r", 0.0).toFloat().coerceIn(0f, 1f),
            green = obj.optDouble("g", 0.0).toFloat().coerceIn(0f, 1f),
            blue = obj.optDouble("b", 0.0).toFloat().coerceIn(0f, 1f),
            alpha = obj.optDouble("a", 1.0).toFloat().coerceIn(0f, 1f),
        )
        return TepColor(
            fallback = fallback,
            semantic = obj.optStringOrNull("semantic"),
        )
    }

}

internal fun JSONObject.optStringOrNull(key: String): String? =
    if (has(key) && !isNull(key)) optString(key) else null

/** What a tab view, the bar of a page and a search field are told about how they look. */
data class TepBars(
    val pageDots: String? = null,
    /** The titles above the tabs of a sidebar: empty where there is none, blank for a gap. */
    val tabSections: List<String> = emptyList(),
    /** What the children after the page are, such as "header" or "actions:2". */
    val tabParts: List<String> = emptyList(),
    val prefersTabSidebar: Boolean = false,
    val tabBarMinimizes: String? = null,
    val barMinimizes: String? = null,
    val titleAlignment: String? = null,
    val isSearchMinimized: Boolean = false,
) {
    constructor(obj: JSONObject) : this(
        obj.optStringOrNull("pageDots"), obj.strings("tabSections"), obj.strings("tabParts"), obj.optBoolean("prefersTabSidebar"),
        obj.optStringOrNull("tabBarMinimizes"), obj.optStringOrNull("barMinimizes"), obj.optStringOrNull("titleAlignment"),
        obj.optBoolean("isSearchMinimized"),
    )

    private companion object {
        fun JSONObject.strings(name: String): List<String> =
            optJSONArray(name)?.let { array -> List(array.length()) { array.getString(it) } }.orEmpty()
    }
}

/** How a view is turned in space, in degrees, and a matrix of three by three that it is drawn through, row by row. */
data class TepTurn(val rotationX: Float = 0f, val rotationY: Float = 0f, val projection: List<Float>? = null) {
    constructor(obj: JSONObject) : this(
        obj.optDouble("rotationX", 0.0).toFloat(), obj.optDouble("rotationY", 0.0).toFloat(),
        obj.optJSONArray("projection")?.let { parts -> List(parts.length()) { parts.getDouble(it).toFloat() } },
    )
}

/** Where a scroll view starts, where it stays as sizes change, and where content is that is smaller; from 0 to 1. Also what
 * of a view stops at the same part of the scroll view, and how often its bars were asked to show. */
data class TepScrollAnchors(
    val startX: Double? = null, val startY: Double? = null,
    val heldX: Double? = null, val heldY: Double? = null,
    val alignX: Double? = null, val alignY: Double? = null,
    val snapX: Double? = null, val snapY: Double? = null, val snapsByOne: Boolean = false,
    val barFlashes: Int = 0, val locksAxis: Boolean = false,
) {
    constructor(obj: JSONObject) : this(
        obj.place("scrollAnchorX"), obj.place("scrollAnchorY"), obj.place("scrollSizeAnchorX"), obj.place("scrollSizeAnchorY"),
        obj.place("scrollAlignmentX"), obj.place("scrollAlignmentY"),
        obj.place("scrollSnapX"), obj.place("scrollSnapY"), obj.optBoolean("scrollSnapsByOne", false), obj.optInt("scrollBarFlashes", 0),
        obj.optBoolean("scrollLocksAxis", false),
    )

    private companion object {
        fun JSONObject.place(name: String): Double? = if (has(name)) getDouble(name) else null
    }
}

/** The text to drag, or null if the view can't be dragged now. */
internal class TepDragAnswer(val text: String?, val picture: TepDragPicture? = null)

/** A PNG in base 64 to show under the finger, and its size in points. */
internal class TepDragPicture(val image: String, val width: Float, val height: Float)

internal const val ALL_EDGES = 15
