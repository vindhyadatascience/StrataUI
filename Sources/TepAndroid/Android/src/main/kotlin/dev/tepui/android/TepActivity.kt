package dev.tepui.android

import android.app.Activity
import android.app.assist.AssistContent
import android.content.Context
import android.content.Intent
import android.graphics.Color as AndroidColor
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.util.Log
import android.view.KeyEvent
import android.view.KeyboardShortcutGroup
import android.view.Menu
import android.view.WindowManager
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.viewModels
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.dynamicDarkColorScheme
import androidx.compose.material3.dynamicLightColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.DisposableEffect
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.toArgb
import androidx.lifecycle.ViewModel

/**
 * Shows an app's Swift interface. Subclass it, name the library, and declare the subclass in the
 * manifest; `tepui init` does all three.
 */
abstract class TepActivity : ComponentActivity() {
    /** The dynamic library product of the Swift package, without `lib` and `.so`. */
    protected abstract val libraryName: String

    /** The `@_cdecl` function in it that starts the interface. */
    protected open val sessionFactory: String = "tepui_app_create_android_session"

    internal fun openWindow(sceneId: String, value: String?, isNew: Boolean) {
        startActivity(TepMultiWindowLauncher.intent(this, libraryName, sessionFactory, sceneId, value, isNew))
    }

    /** Override to expose the active screen's web/deep-link URI to Android Recents / Assist / Handoff. */
    protected open fun provideAssistContentUri(): Uri? = null

    private var foldObserver: TepFoldObserver? = null

    /** Keeps the Swift session when Android recreates the activity. */
    internal class Session : ViewModel() {
        val store = TepStore()
        var bridge: TepJniBridge? = null
            private set

        fun start(context: Context, libraryName: String, factory: String, sceneState: String?, activity: Activity): TepJniBridge =
            bridge ?: run {
                // Before Swift starts, as it reads its environment once.
                TepJniBridge.configureEnvironment(context)
                context.assets.list("").orEmpty()
                    .filter { it.endsWith(".resources") || it.endsWith(".bundle") }
                    .forEach { TepJniBridge.extractAssetBundleIfNeeded(context, it) }
                TepJniBridge.loadNativeLibraries(libraryName)
                sceneState?.let(TepJniBridge::restoreScene)
                TepJniBridge.prepareWindow(TepMultiWindowLauncher.scene(activity.intent), TepMultiWindowLauncher.opensWindows(activity))
                TepJniBridge(TepJniBridge.createSession(factory), store).also {
                    it.syncInitialTree()
                    bridge = it
                }
            }

        override fun onCleared() {
            bridge?.destroy()
            bridge = null
        }
    }

    private val session: Session by viewModels()

    override fun onCreate(savedInstanceState: Bundle?) {
        enableEdgeToEdge()
        // The page makes room for the keyboard itself. Unless the app's manifest chooses something, Android
        // would push the window up as well, and its top would be off the screen.
        if (window.attributes.softInputMode and WindowManager.LayoutParams.SOFT_INPUT_MASK_ADJUST == 0) {
            @Suppress("DEPRECATION")
            window.setSoftInputMode(window.attributes.softInputMode or WindowManager.LayoutParams.SOFT_INPUT_ADJUST_RESIZE)
        }
        super.onCreate(savedInstanceState)
        val bridge = session.start(
            applicationContext, libraryName, sessionFactory, savedInstanceState?.getString(SCENE_STATE), this,
        )
        // Not when Android recreates the activity, or opens it again from the recent apps: the link is an old one then.
        if (savedInstanceState == null && intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY == 0) openLink(intent)
        setContent {
            val isDark = isSystemInDarkTheme()
            val colors = when {
                Build.VERSION.SDK_INT >= Build.VERSION_CODES.S ->
                    if (isDark) dynamicDarkColorScheme(this) else dynamicLightColorScheme(this)
                isDark -> darkColorScheme()
                else -> lightColorScheme()
            }
            MaterialTheme(colorScheme = colors) {
                val bgArgb = MaterialTheme.colorScheme.background.toArgb()
                DisposableEffect(isDark, bgArgb) {
                    val style = if (isDark) {
                        SystemBarStyle.dark(AndroidColor.TRANSPARENT)
                    } else {
                        SystemBarStyle.light(AndroidColor.TRANSPARENT, AndroidColor.TRANSPARENT)
                    }
                    enableEdgeToEdge(statusBarStyle = style, navigationBarStyle = style)
                    TepCaptionAppearance.apply(this@TepActivity, bgArgb, isDark)
                    onDispose {}
                }
                Surface(modifier = Modifier.fillMaxSize(), color = MaterialTheme.colorScheme.background) {
                    TepComposeHost(store = session.store, bridge = bridge, modifier = Modifier.fillMaxSize())
                }
            }
        }
        foldObserver = TepFoldObserver(this) { snapshot ->
            bridge.onFoldingFeatureChanged(snapshot.posture, snapshot.hingeStartDp, snapshot.hingeEndDp)
        }.also { it.start() }
        tepObserveHinge(this) { bridge.onHingeAngle(it.toDouble()) }
    }

    private var heldModifiers = 0

    private fun holds(modifiers: Int) {
        if (modifiers == heldModifiers) return
        heldModifiers = modifiers
        session.bridge?.onModifierKeysChanged(modifiers)
    }

    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        holds(tepModifierKeys(event))
        return super.dispatchKeyEvent(event)
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) TepClipboardExpiry.check(this)
        // Keys that are let go in another window aren't told.
        if (!hasFocus) holds(0)
    }

    override fun onTopResumedActivityChanged(isTopResumedActivity: Boolean) {
        super.onTopResumedActivityChanged(isTopResumedActivity)
        session.bridge?.onWindowActive(isTopResumedActivity)
    }

    override fun onDestroy() {
        foldObserver?.stop()
        foldObserver = null
        super.onDestroy()
    }

    override fun onProvideAssistContent(outContent: AssistContent) {
        super.onProvideAssistContent(outContent)
        provideAssistContentUri()?.let { outContent.webUri = it }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        openLink(intent)
    }

    private fun openLink(intent: Intent) {
        val link = intent.data?.takeIf { intent.action == Intent.ACTION_VIEW } ?: return
        val bridge = session.bridge ?: return
        when (link.scheme) {
            "content" -> openFromOtherApp(applicationContext, link, bridge)
            // Android stopped other apps from sending these in version 7: one could name the app's own files.
            "file" -> Log.w("TepUI", "Not opened, as it is no content link: $link")
            else -> bridge.deliverOpenUrl(link.toString())
        }
    }

    override fun onSaveInstanceState(outState: Bundle) {
        super.onSaveInstanceState(outState)
        val state = session.store.sceneState ?: return
        // Android ends an app whose saved state is too large, about 1 MB with everything else in it.
        if (state.length <= MAX_SCENE_STATE) {
            outState.putString(SCENE_STATE, state)
        } else {
            Log.w("TepUI", "@SceneStorage has ${state.length} characters, too many to keep. Use a file for large data.")
        }
    }

    private companion object {
        const val SCENE_STATE = "dev.tepui.sceneState"
        const val MAX_SCENE_STATE = 200_000
    }

    override fun onProvideKeyboardShortcuts(data: MutableList<KeyboardShortcutGroup>?, menu: Menu?, deviceId: Int) {
        super.onProvideKeyboardShortcuts(data, menu, deviceId)
        data?.addAll(buildAndroidKeyboardShortcutGroups(session.store))
    }
}

/** A window that `openWindow` opened. Its intent names the library, as Android can start an ended app with it. */
internal class TepWindowActivity : TepActivity() {
    override val libraryName get() = intent.getStringExtra(TepMultiWindowLauncher.LIBRARY).orEmpty()
    override val sessionFactory get() = intent.getStringExtra(TepMultiWindowLauncher.FACTORY) ?: super.sessionFactory
}
