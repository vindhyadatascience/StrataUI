package dev.strataui.android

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

        fun loadNativeLibraries(appLibraryName: String = "StrataApp") {
            System.loadLibrary(appLibraryName)
            System.loadLibrary("strata_jni")
        }
    }

    external fun nativeAbiVersion(): Int
    external fun nativeDrainBatch(sessionId: Long): String?
    external fun nativeDispatchEvent(sessionId: Long, eventJson: String): String?
    external fun nativeDestroySession(sessionId: Long)

    fun syncInitialTree() {
        check(nativeAbiVersion() == EXPECTED_ABI_VERSION) {
            "StrataAndroid ABI mismatch: expected $EXPECTED_ABI_VERSION"
        }
        nativeDrainBatch(sessionId)?.let(store::applyMutationBatchJson)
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
        nativeDestroySession(sessionId)
    }

    private fun sendEvent(event: JSONObject) {
        val diffJson = nativeDispatchEvent(sessionId, event.toString()) ?: return
        store.applyMutationBatchJson(diffJson)
    }
}
