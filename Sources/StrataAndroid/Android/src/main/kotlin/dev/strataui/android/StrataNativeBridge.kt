package dev.strataui.android

import android.os.Handler
import android.os.Looper
import org.json.JSONObject

interface StrataEventBridge {
    fun onClick(handle: Long)
    fun onBoolChanged(handle: Long, value: Boolean)
    fun onTextChanged(handle: Long, value: String)
    fun onDoubleChanged(handle: Long, value: Double)
    fun onSelectionChanged(handle: Long, index: Int)
    fun onFocusChanged(handle: Long, isFocused: Boolean)
}

/**
 * JNI bridge linking Kotlin Jetpack Compose to Swift's compiled `StrataAndroid` runtime.
 *
 * Every user interaction performs a **single JNI round-trip**:
 * Kotlin sends the JSON event -> Swift reconciles `@State`/`@Observable` -> returns minimal
 * diff batch JSON -> applied immediately into [store] on the Main Looper.
 */
class StrataJniBridge(
    private val sessionId: Long,
    private val store: StrataStore,
) : StrataEventBridge {

    companion object {
        const val EXPECTED_ABI_VERSION = 1

        @JvmStatic
        private external fun nativeBindAppLibrary(libraryName: String): Boolean

        @JvmStatic
        private external fun nativeCreateSession(factorySymbol: String): Long

        /**
         * Loads the Swift-compiled app library and `libstrata_jni.so`, then binds the
         * `strata_android_*` symbols across Android's Bionic `RTLD_LOCAL` linker namespace.
         * Must be called on the Android Main Looper thread before any background thread touches Swift.
         */
        fun loadNativeLibraries(appLibraryName: String = "StrataApp") {
            System.loadLibrary(appLibraryName)
            System.loadLibrary("strata_jni")
            check(nativeBindAppLibrary(appLibraryName)) {
                "Failed to bind strata_android_* exports from lib$appLibraryName.so"
            }
        }

        /**
         * Invokes an exported Swift `@_cdecl` session factory function (for example
         * `"strata_demo_create_android_session"`) inside the loaded app library without requiring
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

    external fun nativeAbiVersion(): Int
    external fun nativeDrainBatch(sessionId: Long): String?
    external fun nativeDispatchEvent(sessionId: Long, eventJson: String): String?
    external fun nativeSetColorScheme(sessionId: Long, isDark: Boolean): String?
    external fun nativeDestroySession(sessionId: Long)
    external fun nativeSetWakeupCallback(callback: Runnable?)

    fun syncInitialTree() {
        check(nativeAbiVersion() == EXPECTED_ABI_VERSION) {
            "StrataAndroid ABI mismatch: expected $EXPECTED_ABI_VERSION"
        }
        drainPending()
    }

    /**
     * Drains pending Swift main-queue tasks (`.task`, `AsyncImage`, background `@Observable`
     * updates) and applies any resulting widget mutations to [store]. Must be called on the
     * Android Main Looper thread.
     */
    fun drainPending() {
        nativeDrainBatch(sessionId)?.let(store::applyMutationBatchJson)
    }

    /**
     * Syncs the host system dark/light theme into Swift's `@Environment(\.colorScheme)`
     * and applies any resulting widget mutations to [store].
     */
    fun setColorScheme(isDark: Boolean) {
        nativeSetColorScheme(sessionId, isDark)?.let(store::applyMutationBatchJson)
    }

    /**
     * Registers an event-driven wake-up callback so async Swift `@MainActor` tasks automatically
     * marshal a [drainPending] call onto [mainHandler] with zero user input.
     */
    fun startAsyncWakeups(mainHandler: Handler = Handler(Looper.getMainLooper())) {
        nativeSetWakeupCallback(Runnable {
            mainHandler.post { drainPending() }
        })
    }

    fun stopAsyncWakeups() {
        nativeSetWakeupCallback(null)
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

    override fun onDoubleChanged(handle: Long, value: Double) {
        sendEvent(JSONObject().put("type", "doubleChanged").put("handle", handle).put("doubleValue", value))
    }

    override fun onSelectionChanged(handle: Long, index: Int) {
        sendEvent(JSONObject().put("type", "selectionChanged").put("handle", handle).put("intValue", index))
    }

    override fun onFocusChanged(handle: Long, isFocused: Boolean) {
        sendEvent(JSONObject().put("type", "focusChanged").put("handle", handle).put("boolValue", isFocused))
    }

    fun destroy() {
        stopAsyncWakeups()
        nativeDestroySession(sessionId)
    }

    private fun sendEvent(event: JSONObject) {
        val diffJson = nativeDispatchEvent(sessionId, event.toString()) ?: return
        store.applyMutationBatchJson(diffJson)
    }
}
