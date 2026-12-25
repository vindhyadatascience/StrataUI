package dev.tepui.android

import android.content.Context
import android.database.ContentObserver
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.view.accessibility.AccessibilityManager
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalContext

/** Has no constant in the SDK; the setting is there since Android 5. */
private const val HIGH_CONTRAST_TEXT = "high_text_contrast_enabled"

/** The numbers of Swift's `AccessibilitySettings`, added up. */
internal fun tepAccessibilitySettings(context: Context): Int {
    val resolver = context.contentResolver
    val manager = context.getSystemService(Context.ACCESSIBILITY_SERVICE) as? AccessibilityManager
    var settings = 0
    if (manager?.isTouchExplorationEnabled == true) settings += 1
    // "Remove animations" sets this to 0.
    if (Settings.Global.getFloat(resolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f) == 0f) settings += 2
    if (Settings.Secure.getInt(resolver, HIGH_CONTRAST_TEXT, 0) == 1) settings += 4
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && context.resources.configuration.fontWeightAdjustment in 300..1000) settings += 8
    if (Settings.Secure.getInt(resolver, Settings.Secure.ACCESSIBILITY_DISPLAY_INVERSION_ENABLED, 0) == 1) settings += 16
    return settings
}

/** Tells the app at the start and at each change. */
@Composable
internal fun TepAccessibilitySettings(bridge: TepEventBridge) {
    val context = LocalContext.current
    // Bold text comes with a new configuration.
    DisposableEffect(bridge, context, LocalConfiguration.current) {
        var told: Int? = null
        fun tell() {
            val settings = tepAccessibilitySettings(context)
            if (settings == told) return
            told = settings
            bridge.setAccessibility(settings)
        }
        val observer = object : ContentObserver(Handler(Looper.getMainLooper())) {
            override fun onChange(selfChange: Boolean) = tell()
        }
        for (setting in listOf<Uri>(
            Settings.Global.getUriFor(Settings.Global.ANIMATOR_DURATION_SCALE),
            Settings.Secure.getUriFor(HIGH_CONTRAST_TEXT),
            Settings.Secure.getUriFor(Settings.Secure.ACCESSIBILITY_DISPLAY_INVERSION_ENABLED),
        )) context.contentResolver.registerContentObserver(setting, false, observer)
        val manager = context.getSystemService(Context.ACCESSIBILITY_SERVICE) as? AccessibilityManager
        val listener = AccessibilityManager.TouchExplorationStateChangeListener { tell() }
        manager?.addTouchExplorationStateChangeListener(listener)
        tell()
        onDispose {
            context.contentResolver.unregisterContentObserver(observer)
            manager?.removeTouchExplorationStateChangeListener(listener)
        }
    }
}
