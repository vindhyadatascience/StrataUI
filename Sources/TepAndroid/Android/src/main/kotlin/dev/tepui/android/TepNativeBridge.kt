package dev.tepui.android

import android.view.Surface
import android.content.ClipboardManager
import android.content.Context
import android.os.Handler
import android.os.Looper
import android.view.Choreographer
import android.system.Os
import org.json.JSONArray
import org.json.JSONObject
import java.io.File

fun interface TepUrlOpenListener {
    fun onOpenUrl(url: String)
}

interface TepEventBridge {
    fun onClick(handle: Long)
    fun onBoolChanged(handle: Long, value: Boolean)
    fun onTextChanged(handle: Long, value: String)
    fun onDoubleChanged(handle: Long, value: Double)
    fun onSelectionChanged(handle: Long, index: Int)
    fun onFocusChanged(handle: Long, isFocused: Boolean)
    /** A click at a place in the widget, in dp. */
    fun onClickAt(handle: Long, xDp: Double, yDp: Double) = onClick(handle)
    fun onDrop(handle: Long, items: List<String>) {}
    fun onDropAt(handle: Long, items: List<String>, xDp: Double, yDp: Double) = onDrop(handle, items)
    /** Something is dragged over a view that takes drops. */
    fun onDropMoved(handle: Long, xDp: Double, yDp: Double) {}
    /** A view with this payload is about to be dragged. The store has the answer. */
    fun onDragBegan(payload: String, xDp: Double, yDp: Double) {}
    fun onDragEnded(accepted: Boolean) {}
    fun onHoverChanged(handle: Long, isHovering: Boolean) {}
    fun onHoverAt(handle: Long, xDp: Double, yDp: Double) {}
    /** Text was selected, or the cursor moved, in UTF-16 units. */
    fun onTextSelectionChanged(handle: Long, start: Int, end: Int) {}
    fun onAccessibilityAction(handle: Long, index: Int, increments: Boolean = false) {}
    fun onLongPress(handle: Long) {}
    /** `phase` is 1 for a key that goes down, 2 when it repeats and 4 when it is let go; `typed` is what it types. */
    fun onKeyPress(handle: Long, key: String, modifiers: Int = 0, phase: Int = 1, typed: String? = null) {}
    fun onModifierKeysChanged(modifiers: Int) {}
    fun onDrag(handle: Long, phase: String, startX: Double, startY: Double, x: Double, y: Double) {}
    fun onDrag(
        handle: Long,
        phase: String,
        startX: Double,
        startY: Double,
        x: Double,
        y: Double,
        button: String,
        pointerKind: String,
    ) = onDrag(handle, phase, startX, startY, x, y)
    fun onScrollWheel(handle: Long, deltaX: Double, deltaY: Double, xDp: Double = 0.0, yDp: Double = 0.0) {}
    /** `rotation` in degrees, clockwise; the start is where the middle of the fingers was. */
    fun onMagnification(handle: Long, phase: String, scale: Double, rotation: Double, startX: Double, startY: Double) {}
    fun onSizeChanged(handle: Long, widthDp: Double, heightDp: Double) {}
    fun onPositionChanged(handle: Long, xDp: Double, yDp: Double) {}
    /** The answer to a [TepFileRequest]; without files or an error, the person cancelled. */
    fun onFilesChosen(id: Long, files: List<TepChosenFile>, error: String? = null) {}
    fun onSoundFinished(id: Long, isWhole: Boolean) {}
    /** Sends a message from a view of [TepNativeViewRegistry] to `nativeViewSent` of the Swift view. */
    fun sendToSwift(handle: Long, message: String) = onTextChanged(handle, message)
    fun setSizeClasses(horizontalRegular: Boolean, verticalRegular: Boolean) {}
    fun setViewportSize(widthDp: Double, heightDp: Double) {}

    /** What the person has set up to use the device more easily: the numbers of Swift's `AccessibilitySettings`, added up. */
    fun setAccessibility(settings: Int) {}
    /** Whether the window is in front, for `scenePhase`. */
    fun setScenePhase(phase: TepScenePhase) {}
    /** Whether the window is the one of the screen's that people work in. */
    fun onWindowActive(isActive: Boolean) {}
    /** The angle of the device's hinge, from 0 (closed) to 180. */
    fun onHingeAngle(degrees: Double) {}

    /** Updates `@Environment(\.foldingFeature)` when a foldable display changes posture. */
    fun onFoldingFeatureChanged(posture: String, hingeStartDp: Double, hingeEndDp: Double) {}
}

/** In the order of the numbers that Swift takes. */
enum class TepScenePhase { BACKGROUND, INACTIVE, ACTIVE }

/**
 * JNI bridge linking Kotlin Jetpack Compose to Swift's compiled `TepAndroid` runtime.
 *
 * Every user interaction performs a **single JNI round-trip**:
 * Kotlin sends the JSON event -> Swift reconciles `@State`/`@Observable` -> returns minimal
 * diff batch JSON -> applied immediately into [store] on the Main Looper.
 */
class TepJniBridge(
    private val sessionId: Long,
    private val store: TepStore,
) : TepEventBridge {

    companion object {
        const val EXPECTED_ABI_VERSION = 1

        private val loadedLibraries = mutableSetOf<String>()
        private val wakeups = TepWakeups()

        @JvmStatic
        private external fun nativeBindAppLibrary(libraryName: String): Boolean

        @JvmStatic
        private external fun nativeCreateSession(factorySymbol: String): Long

        @JvmStatic
        private external fun nativeRestoreScene(values: String)

        @JvmStatic
        private external fun nativePrepareWindow(scene: String?, value: String?, opensWindows: Boolean)

        /**
         * What the session created next shows: a scene and its value, from [TepMultiWindowLauncher.scene], or the app's
         * first window. [opensWindows]: whether the app can have several. [TepActivity] does this.
         */
        fun prepareWindow(scene: Pair<String, String?>?, opensWindows: Boolean) =
            nativePrepareWindow(scene?.first, scene?.second, opensWindows)

        /**
         * Gives the session created next the `@SceneStorage` values that [TepStore.sceneState] had
         * before Android ended the app. [TepActivity] does this; other activities can keep the
         * value in `onSaveInstanceState`.
         */
        fun restoreScene(sceneState: String) = nativeRestoreScene(sceneState)

        private var appContext: Context? = null

        /**
         * Called by `tepui_jni.c`. [what] is 0 for the text and 2 for the path of a copy of the image. 1 and 3
         * answer "" if there is one, without reading it: Android tells people when an app reads what they copied.
         */
        @JvmStatic
        fun readClipboard(what: Int): String? {
            val context = appContext ?: return null
            val clipboard = context.getSystemService(ClipboardManager::class.java) ?: return null
            val isImage = what >= 2
            if (clipboard.primaryClipDescription?.hasMimeType(if (isImage) "image/*" else "text/*") != true) return null
            if (what % 2 == 1) return ""
            val clip = clipboard.primaryClip ?: return null
            if (isImage) return TepClipboardProvider.copyOfImage(context, clip)
            return clip.takeIf { it.itemCount > 0 }?.getItemAt(0)?.coerceToText(context)?.toString()
        }

        /** Called by `tepui_jni.c`: where the lines and characters are of a text that a canvas draws. */
        @JvmStatic
        fun measureText(text: ByteArray): ByteArray? =
            appContext?.let { TepCanvasText.measure(it, String(text, Charsets.UTF_8)).toByteArray(Charsets.UTF_8) }

        /** Called by `tepui_jni.c`, for `ImageRenderer`: the size and the pixels of what the session shows. */
        @JvmStatic
        fun drawPicture(sessionId: Long, width: Double, height: Double, scale: Double): ByteArray? {
            val activity = TepPictures.activity?.get() ?: return null
            val store = TepStore()
            val bridge = TepJniBridge(sessionId, store)
            bridge.syncInitialTree()
            try {
                return TepPictures.draw(activity, store, bridge, width, height, scale)?.let(TepPictures::bytes)
            } finally {
                bridge.destroy()
            }
        }

        @JvmStatic
        private external fun nativeInvokeVoid(symbolName: String): Boolean

        @JvmStatic
        private external fun nativeStartSurface(content: Long, surface: Surface): Long

        @JvmStatic
        private external fun nativeSurfaceEvent(surface: Long, stops: Boolean)

        // Not the external functions themselves, as Kotlin changes the names of internal ones.

        /** Lets the renderer that the app's library knows as [content] draw on [surface], until [stopSurface]. */
        internal fun startSurface(content: Long, surface: Surface): Long = nativeStartSurface(content, surface)

        internal fun resizeSurface(surface: Long) = nativeSurfaceEvent(surface, stops = false)

        /** Nothing draws on it any more when this returns. */
        internal fun stopSurface(surface: Long) = nativeSurfaceEvent(surface, stops = true)

        /**
         * Configures POSIX environment variables (`HOME`, `XDG_*`, `TMPDIR`, `TEPUI_ASSETS_DIR`,
         * and `PACKAGE_RESOURCE_BUNDLE_PATH`) to point inside the Android app's sandboxed
         * `filesDir` and `cacheDir` so Swift `Foundation`, `UserDefaults`, `FileManager`, and
         * `TepAssetCatalog` have writable app-private storage before native initialization runs.
         */
        fun configureEnvironment(context: Context): File {
            val appCtx = context.applicationContext
            appContext = appCtx
            val filesDir = appCtx.filesDir
            val cacheDir = appCtx.cacheDir
            val dataDir = File(filesDir, "data").apply { mkdirs() }
            val configDir = File(filesDir, "config").apply { mkdirs() }
            val resourcesDir = File(filesDir, "resources").apply { mkdirs() }
            val tmpDir = File(cacheDir, "tmp").apply { mkdirs() }

            runCatching {
                Os.setenv("HOME", filesDir.absolutePath, true)
                Os.setenv("XDG_DATA_HOME", dataDir.absolutePath, true)
                Os.setenv("XDG_CONFIG_HOME", configDir.absolutePath, true)
                Os.setenv("XDG_CACHE_HOME", cacheDir.absolutePath, true)
                Os.setenv("TMPDIR", tmpDir.absolutePath, true)
                Os.setenv("TEPUI_ASSETS_DIR", resourcesDir.absolutePath, true)
                Os.setenv("PACKAGE_RESOURCE_BUNDLE_PATH", resourcesDir.absolutePath, true)
                // Best first; TepUI picks its translations by these.
                val languages = appCtx.resources.configuration.locales.toLanguageTags()
                Os.setenv("LANGUAGE", languages.replace(',', ':'), true)
            }
            return resourcesDir
        }

        /**
         * Extracts a packaged asset bundle directory (for example `"MyPkg_MyTarget.bundle"`) from
         * APK `assets/<assetBundleName>` into `filesDir/resources/<assetBundleName>` once per APK
         * install/update so Swift `Bundle.module` and `TepAssetCatalog` can read files via POSIX I/O.
         */
        fun extractAssetBundleIfNeeded(context: Context, assetBundleName: String): File {
            val appCtx = context.applicationContext
            val resourcesDir = configureEnvironment(appCtx)
            val targetDir = File(resourcesDir, assetBundleName)
            val stampFile = File(targetDir, ".tepui_extract_stamp")
            val apkStamp = runCatching {
                @Suppress("DEPRECATION")
                val info = appCtx.packageManager.getPackageInfo(appCtx.packageName, 0)
                "${info.lastUpdateTime}:${info.longVersionCode}"
            }.getOrDefault("0")

            if (targetDir.isDirectory && stampFile.isFile && runCatching { stampFile.readText() }.getOrNull() == apkStamp) {
                return targetDir
            }

            targetDir.mkdirs()
            copyAssetTree(appCtx.assets, assetBundleName, targetDir)
            runCatching { stampFile.writeText(apkStamp) }
            return targetDir
        }

        /**
         * Extracts a single optional file from APK `assets/<assetPath>` into [destFile] once
         * per APK install/update (returns `false` cleanly if the asset is not packaged).
         */
        fun extractAssetFileIfNeeded(context: Context, assetPath: String, destFile: File): Boolean {
            val appCtx = context.applicationContext
            return runCatching {
                destFile.parentFile?.mkdirs()
                appCtx.assets.open(assetPath).use { input ->
                    destFile.outputStream().use { output ->
                        input.copyTo(output)
                    }
                }
                destFile.setReadable(false, false)
                destFile.setReadable(true, true)
                destFile.setWritable(false, false)
                destFile.setWritable(true, true)
                true
            }.getOrDefault(false)
        }

        private fun copyAssetTree(assets: android.content.res.AssetManager, assetPath: String, destDir: File) {
            val children = assets.list(assetPath) ?: return
            if (children.isEmpty()) {
                return
            }
            destDir.mkdirs()
            for (child in children) {
                val childAssetPath = "$assetPath/$child"
                val subChildren = assets.list(childAssetPath)
                if (!subChildren.isNullOrEmpty()) {
                    copyAssetTree(assets, childAssetPath, File(destDir, child))
                } else {
                    val outFile = File(destDir, child)
                    assets.open(childAssetPath).use { input ->
                        outFile.outputStream().use { output ->
                            input.copyTo(output)
                        }
                    }
                }
            }
        }

        /**
         * Invokes an exported Swift `@_cdecl` void lifecycle callback (for example on Activity
         * pause/resume/stop/low-memory) inside the loaded app library without app-specific JNI glue.
         */
        fun invokeVoidSymbol(symbolName: String): Boolean {
            if (loadedLibraries.isEmpty()) return false
            return nativeInvokeVoid(symbolName)
        }

        /**
         * Loads the Swift-compiled app library and `libtepui_jni.so`, then binds the
         * `tepui_android_*` symbols across Android's Bionic `RTLD_LOCAL` linker namespace.
         * Must be called on the Android Main Looper thread before any background thread touches Swift.
         */
        @Synchronized
        fun loadNativeLibraries(appLibraryName: String = "TepApp") {
            if (loadedLibraries.contains(appLibraryName)) {
                return
            }
            System.loadLibrary(appLibraryName)
            System.loadLibrary("tepui_jni")
            check(nativeBindAppLibrary(appLibraryName)) {
                "Failed to bind tepui_android_* exports from lib$appLibraryName.so"
            }
            loadedLibraries.add(appLibraryName)
            nativeInvokeVoid("tepui_android_load_defaults")
        }

        /**
         * Invokes an exported Swift `@_cdecl` session factory function (for example
         * `"tepui_demo_create_android_session"`) inside the loaded app library without requiring
         * any app-specific C/C++ JNI glue.
         */
        fun createSession(factorySymbol: String): Long {
            val sessionId = nativeCreateSession(factorySymbol)
            check(sessionId > 0L) {
                "Swift session factory '$factorySymbol' returned invalid session ID $sessionId"
            }
            return sessionId
        }
    }

    @Volatile
    private var isDestroyed: Boolean = false
    private var wakeupHandler: Handler? = null
    private var wakeup: Runnable? = null
    private val mainLooperHandler: Handler by lazy { Handler(Looper.getMainLooper()) }
    private val pendingSizeEvents = LinkedHashMap<Long, Pair<Double, Double>>()
    private val pendingPositionEvents = LinkedHashMap<Long, Pair<Double, Double>>()
    private var sizeFlushScheduled = false
    private val pendingDrainRunnable = Runnable {
        if (!isDestroyed) {
            drainPending()
        }
    }
    private var followsFrames = false
    private val frameCallback = object : Choreographer.FrameCallback {
        override fun doFrame(frameTimeNanos: Long) {
            if (isDestroyed || !followsFrames) return
            // The next one first: what this one brings can end them.
            Choreographer.getInstance().postFrameCallback(this)
            sendEvent(JSONObject().put("type", "frame").put("handle", 0))
        }
    }

    init {
        store.onFramesWanted = ::followFrames
    }

    private fun followFrames(wanted: Boolean) {
        if (wanted == followsFrames) return
        followsFrames = wanted
        Choreographer.getInstance().removeFrameCallback(frameCallback)
        if (wanted) Choreographer.getInstance().postFrameCallback(frameCallback)
    }

    private val flushSizeEventsRunnable = Runnable {
        sizeFlushScheduled = false
        flushPendingSizeEvents()
    }

    external fun nativeAbiVersion(): Int
    external fun nativeDrainBatch(sessionId: Long): String?
    external fun nativeDispatchEvent(sessionId: Long, eventJson: String): String?
    external fun nativeSetColorScheme(sessionId: Long, isDark: Boolean): String?
    external fun nativeSetSizeClass(sessionId: Long, horizontalRegular: Boolean, verticalRegular: Boolean): String?
    external fun nativeSetViewportSize(sessionId: Long, width: Double, height: Double): String?
    external fun nativeDeliverOpenUrl(sessionId: Long, url: String): String?
    external fun nativeSetAccessibility(sessionId: Long, settings: Int): String?
    external fun nativeSetScenePhase(sessionId: Long, phase: Int): String?
    external fun nativeDestroySession(sessionId: Long)
    external fun nativeSetWakeupCallback(callback: Runnable?)
    external fun nativeSetOpenUrlCallback(listener: TepUrlOpenListener?)

    fun syncInitialTree() {
        if (isDestroyed) return
        check(nativeAbiVersion() == EXPECTED_ABI_VERSION) {
            "TepAndroid ABI mismatch: expected $EXPECTED_ABI_VERSION"
        }
        drainPending()
    }

    /**
     * Drains pending Swift main-queue tasks (`.task`, `AsyncImage`, background `@Observable`
     * updates) and applies any resulting widget mutations to [store]. Must be called on the
     * Android Main Looper thread.
     */
    fun drainPending() {
        if (isDestroyed) return
        nativeDrainBatch(sessionId)?.let(store::applyMutationBatchJson)
    }

    /**
     * Syncs the host system dark/light theme into Swift's `@Environment(\.colorScheme)`
     * and applies any resulting widget mutations to [store].
     */
    fun setColorScheme(isDark: Boolean) {
        if (isDestroyed) return
        nativeSetColorScheme(sessionId, isDark)?.let(store::applyMutationBatchJson)
    }

    /**
     * Syncs the host window's adaptive size classes into Swift's
     * `@Environment(\.horizontalSizeClass)` and `@Environment(\.verticalSizeClass)`
     * and applies any resulting widget mutations to [store].
     */
    override fun setSizeClasses(horizontalRegular: Boolean, verticalRegular: Boolean) {
        if (isDestroyed) return
        nativeSetSizeClass(sessionId, horizontalRegular, verticalRegular)?.let(store::applyMutationBatchJson)
    }

    override fun setViewportSize(widthDp: Double, heightDp: Double) {
        if (isDestroyed) return
        nativeSetViewportSize(sessionId, widthDp, heightDp)?.let(store::applyMutationBatchJson)
    }

    override fun setAccessibility(settings: Int) {
        if (isDestroyed) return
        nativeSetAccessibility(sessionId, settings)?.let(store::applyMutationBatchJson)
    }

    override fun setScenePhase(phase: TepScenePhase) {
        if (isDestroyed) return
        nativeSetScenePhase(sessionId, phase.ordinal)?.let(store::applyMutationBatchJson)
    }

    /**
     * Delivers an incoming Android Intent URI (deep link or OAuth callback) into SwiftUI
     * `.onOpenURL` handlers and applies any resulting widget mutations to [store].
     * [TepActivity] does this by itself.
     */
    fun deliverOpenUrl(url: String) {
        if (isDestroyed || url.isBlank()) return
        nativeDeliverOpenUrl(sessionId, url)?.let(store::applyMutationBatchJson)
    }

    /**
     * Registers (or clears when null) a host callback invoked on the Android Main Looper
     * whenever SwiftUI `Link`, `@Environment(\.openURL)`, or `TepPlatformURLOpener.open`
     * requests opening an external URL. Without one, the system opens it.
     */
    fun setOpenUrlHandler(handler: ((String) -> Unit)?) {
        if (isDestroyed || handler == null) {
            nativeSetOpenUrlCallback(null)
            return
        }
        nativeSetOpenUrlCallback(TepUrlOpenListener { url ->
            if (!isDestroyed) {
                mainLooperHandler.post {
                    if (!isDestroyed) {
                        handler(url)
                    }
                }
            }
        })
    }

    /**
     * Registers an event-driven wake-up callback so async Swift `@MainActor` tasks automatically
     * marshal a [drainPending] call onto [mainHandler] with zero user input.
     */
    fun startAsyncWakeups(mainHandler: Handler = Handler(Looper.getMainLooper())) {
        if (isDestroyed) return
        stopAsyncWakeups()
        wakeupHandler = mainHandler
        val wakeup = Runnable {
            if (!isDestroyed) {
                mainHandler.removeCallbacks(pendingDrainRunnable)
                mainHandler.post(pendingDrainRunnable)
            }
        }
        this.wakeup = wakeup
        wakeups.add(wakeup, ::nativeSetWakeupCallback)
    }

    fun stopAsyncWakeups() {
        wakeupHandler?.removeCallbacks(pendingDrainRunnable)
        wakeupHandler = null
        wakeup?.let { wakeups.remove(it, ::nativeSetWakeupCallback) }
        wakeup = null
    }

    override fun onClick(handle: Long) {
        sendEvent(JSONObject().put("type", "click").put("handle", handle))
    }

    override fun onBoolChanged(handle: Long, value: Boolean) {
        sendEvent(JSONObject().put("type", "boolChanged").put("handle", handle).put("boolValue", value))
    }

    override fun onTextChanged(handle: Long, value: String) {
        sendEvent(JSONObject().put("type", "textChanged").put("handle", handle).put("textValue", value))
    }

    override fun onTextSelectionChanged(handle: Long, start: Int, end: Int) {
        sendEvent(JSONObject().put("type", "textSelectionChanged").put("handle", handle).put("intValue", start).put("x", end.toDouble()))
    }

    override fun onDoubleChanged(handle: Long, value: Double) {
        sendEvent(JSONObject().put("type", "doubleChanged").put("handle", handle).put("doubleValue", value))
    }

    override fun onSelectionChanged(handle: Long, index: Int) {
        sendEvent(JSONObject().put("type", "selectionChanged").put("handle", handle).put("intValue", index))
    }

    override fun onFocusChanged(handle: Long, isFocused: Boolean) {
        sendEvent(JSONObject().put("type", "focusChanged").put("handle", handle).put("boolValue", isFocused))
    }

    override fun onClickAt(handle: Long, xDp: Double, yDp: Double) {
        sendEvent(JSONObject().put("type", "click").put("handle", handle).put("x", xDp).put("y", yDp))
    }

    override fun onDropAt(handle: Long, items: List<String>, xDp: Double, yDp: Double) {
        val event = JSONObject().put("type", "drop").put("handle", handle).put("textValues", JSONArray(items))
        sendEvent(event.put("x", xDp).put("y", yDp))
    }

    override fun onDropMoved(handle: Long, xDp: Double, yDp: Double) =
        sendEvent(JSONObject().put("type", "dropMoved").put("handle", handle).put("x", xDp).put("y", yDp))

    override fun onDragBegan(payload: String, xDp: Double, yDp: Double) =
        sendEvent(JSONObject().put("type", "dragBegan").put("handle", 0).put("textValue", payload).put("x", xDp).put("y", yDp))

    override fun onDragEnded(accepted: Boolean) =
        sendEvent(JSONObject().put("type", "dragEnded").put("handle", 0).put("boolValue", accepted))

    override fun onDrop(handle: Long, items: List<String>) {
        val arr = JSONArray()
        items.forEach { arr.put(it) }
        sendEvent(JSONObject().put("type", "drop").put("handle", handle).put("textValues", arr))
    }

    override fun onAccessibilityAction(handle: Long, index: Int, increments: Boolean) {
        sendEvent(
            JSONObject().put("type", "accessibilityAction").put("handle", handle)
                .put("intValue", index).put("boolValue", increments),
        )
    }

    override fun onHoverAt(handle: Long, xDp: Double, yDp: Double) {
        sendEvent(
            JSONObject().put("type", "hoverChanged").put("handle", handle).put("boolValue", true).put("x", xDp).put("y", yDp),
        )
    }

    override fun onHoverChanged(handle: Long, isHovering: Boolean) {
        sendEvent(JSONObject().put("type", "hoverChanged").put("handle", handle).put("boolValue", isHovering))
    }

    override fun onLongPress(handle: Long) {
        sendEvent(JSONObject().put("type", "longPress").put("handle", handle))
    }

    override fun onFilesChosen(id: Long, files: List<TepChosenFile>, error: String?) {
        val event = JSONObject().put("type", "filesChosen").put("handle", id)
        if (error != null) event.put("textValue", error)
        if (files.isNotEmpty()) {
            event.put("files", JSONArray(files.map { JSONObject().put("path", it.path).put("uri", it.uri) }))
        }
        sendEvent(event)
    }

    override fun onSoundFinished(id: Long, isWhole: Boolean) {
        sendEvent(JSONObject().put("type", "soundFinished").put("handle", id).put("boolValue", isWhole))
    }

    override fun onWindowActive(isActive: Boolean) {
        sendEvent(JSONObject().put("type", "windowActive").put("handle", 0L).put("boolValue", isActive))
    }

    override fun onHingeAngle(degrees: Double) {
        sendEvent(JSONObject().put("type", "hinge").put("handle", 0L).put("doubleValue", degrees))
    }

    override fun onFoldingFeatureChanged(posture: String, hingeStartDp: Double, hingeEndDp: Double) {
        sendEvent(
            JSONObject()
                .put("type", "foldingFeature")
                .put("handle", 0L)
                .put("textValue", posture)
                .put("startX", hingeStartDp)
                .put("x", hingeEndDp),
        )
    }

    override fun onKeyPress(handle: Long, key: String, modifiers: Int, phase: Int, typed: String?) {
        sendEvent(
            JSONObject()
                .put("type", "keyPress")
                .put("handle", handle)
                .put("textValue", key)
                .put("intValue", modifiers)
                .put("x", phase.toDouble())
                .also { event -> typed?.let { event.put("textValues", JSONArray().put(it)) } },
        )
    }

    override fun onModifierKeysChanged(modifiers: Int) {
        sendEvent(JSONObject().put("type", "modifierKeys").put("handle", 0L).put("intValue", modifiers))
    }

    override fun onDrag(handle: Long, phase: String, startX: Double, startY: Double, x: Double, y: Double) {
        onDrag(handle, phase, startX, startY, x, y, "primary", "touch")
    }

    override fun onDrag(
        handle: Long,
        phase: String,
        startX: Double,
        startY: Double,
        x: Double,
        y: Double,
        button: String,
        pointerKind: String,
    ) {
        sendEvent(
            JSONObject()
                .put("type", "drag")
                .put("handle", handle)
                .put("textValue", phase)
                .put("startX", startX)
                .put("startY", startY)
                .put("x", x)
                .put("y", y)
                .put("button", button)
                .put("pointerKind", pointerKind),
        )
    }

    override fun onScrollWheel(handle: Long, deltaX: Double, deltaY: Double, xDp: Double, yDp: Double) {
        sendEvent(
            JSONObject()
                .put("type", "scrollWheel")
                .put("handle", handle)
                .put("deltaX", deltaX)
                .put("deltaY", deltaY)
                .put("x", xDp)
                .put("y", yDp),
        )
    }

    override fun onMagnification(handle: Long, phase: String, scale: Double, rotation: Double, startX: Double, startY: Double) {
        sendEvent(
            JSONObject()
                .put("type", "magnification")
                .put("handle", handle)
                .put("textValue", phase)
                .put("scale", scale)
                .put("rotation", rotation)
                .put("startX", startX)
                .put("startY", startY),
        )
    }

    override fun onSizeChanged(handle: Long, widthDp: Double, heightDp: Double) {
        if (isDestroyed) return
        pendingSizeEvents[handle] = widthDp to heightDp
        scheduleSizeFlush()
    }

    override fun onPositionChanged(handle: Long, xDp: Double, yDp: Double) {
        if (isDestroyed) return
        pendingPositionEvents[handle] = xDp to yDp
        scheduleSizeFlush()
    }

    private fun scheduleSizeFlush() {
        if (!sizeFlushScheduled) {
            sizeFlushScheduled = true
            (wakeupHandler ?: mainLooperHandler).post(flushSizeEventsRunnable)
        }
    }

    internal fun flushPendingSizeEvents() {
        if (isDestroyed || (pendingSizeEvents.isEmpty() && pendingPositionEvents.isEmpty())) {
            pendingSizeEvents.clear()
            pendingPositionEvents.clear()
            return
        }
        val batch = JSONArray()
        for ((handle, size) in pendingSizeEvents) {
            batch.put(
                JSONObject()
                    .put("type", "sizeChanged")
                    .put("handle", handle)
                    .put("doubleValue", size.first)
                    .put("heightValue", size.second),
            )
        }
        for ((handle, origin) in pendingPositionEvents) {
            batch.put(
                JSONObject()
                    .put("type", "positionChanged")
                    .put("handle", handle)
                    .put("x", origin.first)
                    .put("y", origin.second),
            )
        }
        pendingSizeEvents.clear()
        pendingPositionEvents.clear()
        val diffJson = nativeDispatchEvent(sessionId, batch.toString()) ?: return
        store.applyMutationBatchJson(diffJson)
    }

    fun destroy() {
        if (isDestroyed) return
        followFrames(false)
        isDestroyed = true
        pendingSizeEvents.clear()
        pendingPositionEvents.clear()
        sizeFlushScheduled = false
        wakeupHandler?.removeCallbacks(flushSizeEventsRunnable)
        mainLooperHandler.removeCallbacks(flushSizeEventsRunnable)
        stopAsyncWakeups()
        nativeSetOpenUrlCallback(null)
        nativeDestroySession(sessionId)
    }

    private fun sendEvent(event: JSONObject) {
        if (isDestroyed) return
        val diffJson = nativeDispatchEvent(sessionId, event.toString()) ?: return
        store.applyMutationBatchJson(diffJson)
    }
}
