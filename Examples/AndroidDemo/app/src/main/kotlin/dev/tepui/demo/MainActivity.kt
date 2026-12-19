package dev.tepui.demo

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.ui.Modifier
import dev.tepui.android.TepComposeHost
import dev.tepui.android.TepJniBridge
import dev.tepui.android.TepStore

/**
 * Live Android Jetpack Compose Material 3 host running Swift's multi-screen `TepShowcaseView`
 * compiled into `libTepApp.so` with zero app-specific C/C++ JNI glue.
 */
class MainActivity : ComponentActivity() {
    private val store = TepStore()
    private var bridge: TepJniBridge? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        // Load Swift's libTepApp.so + libtepui_jni.so on the Android Main Looper thread.
        TepJniBridge.loadNativeLibraries("TepApp")
        val sessionFactory = intent?.getStringExtra("session")
            ?.takeIf { it.isNotBlank() }
            ?: "tepui_demo_create_android_showcase_session"
        val sessionId = TepJniBridge.createSession(sessionFactory)
        val nativeBridge = TepJniBridge(sessionId, store)
        nativeBridge.syncInitialTree()
        bridge = nativeBridge

        setContent {
            val colorScheme = if (isSystemInDarkTheme()) darkColorScheme() else lightColorScheme()
            MaterialTheme(colorScheme = colorScheme) {
                TepComposeHost(
                    store = store,
                    bridge = nativeBridge,
                    modifier = Modifier.safeDrawingPadding(),
                )
            }
        }
    }

    override fun onDestroy() {
        bridge?.destroy()
        bridge = null
        super.onDestroy()
    }
}
