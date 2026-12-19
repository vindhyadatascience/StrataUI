package dev.strataui.demo

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.ui.Modifier
import dev.strataui.android.StrataComposeHost
import dev.strataui.android.StrataJniBridge
import dev.strataui.android.StrataStore

/**
 * Live Android Jetpack Compose Material 3 host running Swift's multi-screen `StrataShowcaseView`
 * compiled into `libStrataApp.so` with zero app-specific C/C++ JNI glue.
 */
class MainActivity : ComponentActivity() {
    private val store = StrataStore()
    private var bridge: StrataJniBridge? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        // Load Swift's libStrataApp.so + libstrata_jni.so on the Android Main Looper thread.
        StrataJniBridge.loadNativeLibraries("StrataApp")
        val sessionFactory = intent?.getStringExtra("session")
            ?.takeIf { it.isNotBlank() }
            ?: "strata_demo_create_android_showcase_session"
        val sessionId = StrataJniBridge.createSession(sessionFactory)
        val nativeBridge = StrataJniBridge(sessionId, store)
        nativeBridge.syncInitialTree()
        bridge = nativeBridge

        setContent {
            val colorScheme = if (isSystemInDarkTheme()) darkColorScheme() else lightColorScheme()
            MaterialTheme(colorScheme = colorScheme) {
                StrataComposeHost(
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
