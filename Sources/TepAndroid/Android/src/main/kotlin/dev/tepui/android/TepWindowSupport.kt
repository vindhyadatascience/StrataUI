package dev.tepui.android

import android.app.Activity
import android.app.ActivityManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Build
import android.util.Log
import android.view.Window
import android.view.WindowInsets
import android.view.WindowInsetsController
import androidx.activity.ComponentActivity
import androidx.annotation.RequiresApi
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat
import androidx.lifecycle.DefaultLifecycleObserver
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleOwner
import androidx.lifecycle.lifecycleScope
import androidx.lifecycle.repeatOnLifecycle
import androidx.window.layout.FoldingFeature
import androidx.window.layout.WindowInfoTracker
import kotlinx.coroutines.Job
import kotlinx.coroutines.launch
import kotlin.math.roundToInt

/** Resolved display hinge posture and crease bounds in dp relative to the window content area. */
data class TepFoldSnapshot(
    val posture: String,
    val hingeStartDp: Double,
    val hingeEndDp: Double,
) {
    companion object {
        const val POSTURE_FLAT = "flat"
        const val POSTURE_BOOK = "book"
        const val POSTURE_TABLETOP = "tabletop"
        val FLAT = TepFoldSnapshot(POSTURE_FLAT, 0.0, 0.0)
    }
}

/** Pure, unit-testable projection of a Jetpack WindowManager `FoldingFeature` into dp coordinates. */
internal fun resolveTepFoldSnapshot(
    isHalfOpened: Boolean,
    isSeparating: Boolean,
    isVertical: Boolean,
    leftPx: Int,
    topPx: Int,
    rightPx: Int,
    bottomPx: Int,
    insetLeftPx: Int,
    insetTopPx: Int,
    density: Double,
): TepFoldSnapshot {
    if ((!isHalfOpened && !isSeparating) || !density.isFinite() || density <= 0.0) {
        return TepFoldSnapshot.FLAT
    }
    return if (isVertical) {
        val start = maxOf(0.0, (leftPx - insetLeftPx) / density)
        val end = maxOf(start, (rightPx - insetLeftPx) / density)
        TepFoldSnapshot(TepFoldSnapshot.POSTURE_BOOK, start, end)
    } else {
        val start = maxOf(0.0, (topPx - insetTopPx) / density)
        val end = maxOf(start, (bottomPx - insetTopPx) / density)
        TepFoldSnapshot(TepFoldSnapshot.POSTURE_TABLETOP, start, end)
    }
}

/** Tells of each whole degree that the hinge of a foldable device moves, while the activity is seen. */
internal fun tepObserveHinge(activity: ComponentActivity, onAngle: (Int) -> Unit) {
    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return
    val sensors = activity.getSystemService(SensorManager::class.java) ?: return
    val hinge = sensors.getDefaultSensor(Sensor.TYPE_HINGE_ANGLE) ?: return
    val listener = object : SensorEventListener {
        private var last = -1

        override fun onSensorChanged(event: SensorEvent) {
            val angle = event.values.firstOrNull()?.takeIf { it.isFinite() }?.roundToInt() ?: return
            if (angle == last) return
            last = angle
            onAngle(angle)
        }

        override fun onAccuracyChanged(sensor: Sensor, accuracy: Int) {}
    }
    activity.lifecycle.addObserver(object : DefaultLifecycleObserver {
        override fun onStart(owner: LifecycleOwner) {
            sensors.registerListener(listener, hinge, SensorManager.SENSOR_DELAY_UI)
        }

        override fun onStop(owner: LifecycleOwner) = sensors.unregisterListener(listener)
    })
}

/** Observes Jetpack WindowManager `FoldingFeature` transitions for a `ComponentActivity`. */
internal class TepFoldObserver(
    private val activity: ComponentActivity,
    private val onChanged: (TepFoldSnapshot) -> Unit,
) {
    private var lastSnapshot: TepFoldSnapshot = TepFoldSnapshot.FLAT
    private var job: Job? = null

    fun start() {
        job?.cancel()
        job = activity.lifecycleScope.launch {
            activity.repeatOnLifecycle(Lifecycle.State.STARTED) {
                WindowInfoTracker.getOrCreate(activity)
                    .windowLayoutInfo(activity)
                    .collect { info ->
                        val feature = info.displayFeatures
                            .filterIsInstance<FoldingFeature>()
                            .firstOrNull()
                        val next = resolveFromActivity(feature)
                        if (next != lastSnapshot) {
                            lastSnapshot = next
                            onChanged(next)
                        }
                    }
            }
        }
    }

    fun stop() {
        job?.cancel()
        job = null
    }

    private fun resolveFromActivity(feature: FoldingFeature?): TepFoldSnapshot {
        if (feature == null) return TepFoldSnapshot.FLAT
        val density = activity.resources.displayMetrics.density.toDouble()
        var insetLeftPx = 0
        var insetTopPx = 0
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val bars = activity.windowManager.currentWindowMetrics.windowInsets
                .getInsetsIgnoringVisibility(
                    WindowInsets.Type.systemBars() or WindowInsets.Type.displayCutout(),
                )
            insetLeftPx = bars.left
            insetTopPx = bars.top
        }
        val b = feature.bounds
        return resolveTepFoldSnapshot(
            isHalfOpened = feature.state == FoldingFeature.State.HALF_OPENED,
            isSeparating = feature.isSeparating,
            isVertical = feature.orientation == FoldingFeature.Orientation.VERTICAL,
            leftPx = b.left,
            topPx = b.top,
            rightPx = b.right,
            bottomPx = b.bottom,
            insetLeftPx = insetLeftPx,
            insetTopPx = insetTopPx,
            density = density,
        )
    }
}

/** Keeps desktop window caption glyphs/chrome in step with the rendered Material 3 light/dark theme. */
object TepCaptionAppearance {
    fun apply(activity: Activity, backgroundColor: Int, isDark: Boolean) {
        when {
            Build.VERSION.SDK_INT >= 35 -> {
                val mask = WindowInsetsController.APPEARANCE_LIGHT_CAPTION_BARS
                activity.window.insetsController?.setSystemBarsAppearance(
                    if (isDark) 0 else mask,
                    mask,
                )
            }
            Build.VERSION.SDK_INT >= 33 -> {
                @Suppress("DEPRECATION")
                activity.window.setDecorCaptionShade(
                    if (isDark) Window.DECOR_CAPTION_SHADE_LIGHT else Window.DECOR_CAPTION_SHADE_DARK,
                )
                val manager = activity.getSystemService(ActivityManager::class.java)
                val previous = manager?.appTasks?.firstOrNull {
                    it.taskInfo.taskId == activity.taskId
                }?.taskInfo?.taskDescription
                activity.setTaskDescription(
                    buildTaskDescription(previous, activity.applicationInfo.icon, backgroundColor),
                )
            }
            else -> {
                @Suppress("DEPRECATION")
                activity.window.setDecorCaptionShade(
                    if (isDark) Window.DECOR_CAPTION_SHADE_LIGHT else Window.DECOR_CAPTION_SHADE_DARK,
                )
            }
        }
    }

    @RequiresApi(33)
    internal fun buildTaskDescription(
        previous: ActivityManager.TaskDescription?,
        iconResource: Int,
        captionColor: Int,
    ): ActivityManager.TaskDescription = ActivityManager.TaskDescription.Builder()
        .setLabel(previous?.label)
        .setIcon(iconResource)
        .setPrimaryColor(previous?.primaryColor ?: 0)
        .setBackgroundColor(previous?.backgroundColor ?: 0)
        .setNavigationBarColor(previous?.navigationBarColor ?: 0)
        .setStatusBarColor(captionColor)
        .build()
}

/** Enters or exits desktop fullscreen mode using API 35+ `Activity.requestFullscreenMode` with compat fallback. */
object TepFullscreenController {
    fun setFullscreen(activity: Activity, enabled: Boolean) {
        if (Build.VERSION.SDK_INT >= 35) {
            val request = if (enabled) {
                Activity.FULLSCREEN_MODE_REQUEST_ENTER
            } else {
                Activity.FULLSCREEN_MODE_REQUEST_EXIT
            }
            runCatching { activity.requestFullscreenMode(request, null) }
                .onFailure { Log.w("TepUI", "requestFullscreenMode failed", it) }
        }
        val controller = WindowCompat.getInsetsController(activity.window, activity.window.decorView)
        val systemBars = WindowInsetsCompat.Type.systemBars()
        if (enabled) {
            controller.systemBarsBehavior = WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
            controller.hide(systemBars)
        } else {
            controller.show(systemBars)
        }
    }
}

/**
 * Opens the app's other windows: on tablets, foldables and desktops. The scene and its value are the address of the
 * window's task, so Android brings the window forward if there is one, and has them when it opens an ended app again.
 */
object TepMultiWindowLauncher {
    private const val SCHEME = "tepui-window"

    fun buildAdjacentIntent(
        context: Context,
        targetActivity: Class<out Activity>,
        sceneId: String,
        payload: String? = null,
        isNew: Boolean = false,
    ): Intent = Intent(context, targetActivity).apply {
        addFlags(Intent.FLAG_ACTIVITY_LAUNCH_ADJACENT or Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_NEW_DOCUMENT)
        if (isNew) addFlags(Intent.FLAG_ACTIVITY_MULTIPLE_TASK)
        data = Uri.Builder().scheme(SCHEME).authority("scene").appendPath(sceneId)
            .apply { if (payload != null) appendQueryParameter("value", payload) }.build()
    }

    /** The scene that a window was opened for, and its value as JSON. */
    fun scene(intent: Intent): Pair<String, String?>? =
        intent.data?.takeIf { it.scheme == SCHEME }?.let { data ->
            data.lastPathSegment?.let { it to data.getQueryParameter("value") }
        }

    /** Whether the screen has room for several: from 600 dp on, as Android itself decides about split screens. */
    fun opensWindows(context: Context): Boolean = context.resources.configuration.smallestScreenWidthDp >= 600

    fun openAdjacentWindow(
        context: Context,
        targetActivity: Class<out Activity>,
        sceneId: String,
        payload: String? = null,
        isNew: Boolean = false,
    ): Boolean = runCatching {
        context.startActivity(buildAdjacentIntent(context, targetActivity, sceneId, payload, isNew))
        true
    }.onFailure {
        Log.w("TepUI", "Could not open adjacent window for scene=$sceneId", it)
    }.getOrDefault(false)
}
