package dev.tepui.android

import android.app.Activity
import android.app.ActivityManager
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PersistableBundle
import android.os.SystemClock
import android.util.Log
import android.view.HapticFeedbackConstants
import android.view.View

/** Something the app asks of the system rather than of a widget. */
sealed interface TepHostCommand {
    data class OpenUrl(val url: String) : TepHostCommand
    data class CopyText(val text: String, val imageFile: String? = null, val isLocal: Boolean = false) : TepHostCommand
    data class ExpireClipboard(val milliseconds: Long) : TepHostCommand
    data class ShareText(val text: String) : TepHostCommand
    data class RequestFiles(val request: TepFileRequest) : TepHostCommand
    data class OpenWindow(val sceneId: String, val payload: String? = null, val isNew: Boolean = false) : TepHostCommand
    data class SetFullscreen(val enabled: Boolean) : TepHostCommand
    data class Vibrate(val kind: String) : TepHostCommand
    data class Sound(val request: TepSoundRequest) : TepHostCommand
    data object Finish : TepHostCommand
    data object Present : TepHostCommand
}

/** Takes what was copied off the clipboard at its time. Only an app in front may do so: else once it is there again. */
internal object TepClipboardExpiry {
    /** When what is to go was copied, by which it is told from what was copied since without being read. */
    private var copiedAt = 0L
    private var due: Long? = null

    fun start(context: Context, milliseconds: Long) {
        val app = context.applicationContext
        copiedAt = clipboard(app)?.primaryClipDescription?.timestamp ?: return
        due = SystemClock.elapsedRealtime() + milliseconds
        Handler(Looper.getMainLooper()).postDelayed({ check(app) }, milliseconds)
    }

    fun cancel() {
        due = null
    }

    fun check(context: Context) {
        val due = due ?: return
        if (SystemClock.elapsedRealtime() < due) return
        val clipboard = clipboard(context) ?: return
        val description = clipboard.primaryClipDescription ?: return
        if (description.timestamp == copiedAt) clipboard.clearPrimaryClip()
        this.due = null
    }

    private fun clipboard(context: Context) = context.getSystemService(ClipboardManager::class.java)
}

/** [kind] as in `sensoryFeedback` on the wire. Follows the person's setting for touch feedback. */
internal fun View.tepVibrate(kind: String) {
    val isRecent = Build.VERSION.SDK_INT >= Build.VERSION_CODES.R
    performHapticFeedback(
        when (kind) {
            "confirm" -> if (isRecent) HapticFeedbackConstants.CONFIRM else HapticFeedbackConstants.CONTEXT_CLICK
            "reject" -> if (isRecent) HapticFeedbackConstants.REJECT else HapticFeedbackConstants.LONG_PRESS
            "tick" -> HapticFeedbackConstants.CLOCK_TICK
            "heavy" -> HapticFeedbackConstants.LONG_PRESS
            else -> HapticFeedbackConstants.CONTEXT_CLICK
        },
    )
}

internal fun TepHostCommand.run(context: Context) {
    when (this) {
        is TepHostCommand.OpenUrl -> runCatching {
            val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url))
            if (context !is Activity) intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            context.startActivity(intent)
        }.onFailure { Log.w("TepUI", "No app opens this kind of link", it) }
        is TepHostCommand.CopyText -> {
            TepClipboardExpiry.cancel()
            val clip = imageFile?.let { TepClipboardProvider.clip(context, it, text) } ?: ClipData.newPlainText(null, text)
            // ClipDescription.EXTRA_IS_SENSITIVE, which has a name from API 33 on.
            if (isLocal) clip.description.extras = PersistableBundle().apply { putBoolean("android.content.extra.IS_SENSITIVE", true) }
            context.getSystemService(ClipboardManager::class.java)?.setPrimaryClip(clip)
        }
        is TepHostCommand.ExpireClipboard -> TepClipboardExpiry.start(context, milliseconds)
        is TepHostCommand.ShareText -> {
            val chooser = Intent.createChooser(
                Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, text), null,
            )
            if (context !is Activity) chooser.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            context.startActivity(chooser)
        }
        is TepHostCommand.RequestFiles, is TepHostCommand.Sound -> Unit // The host does these, as they have an answer.
        is TepHostCommand.OpenWindow -> {
            val activity = context.findActivity()
            val targetClass = (activity as? TepActivity)?.secondaryWindowActivityClass ?: activity?.javaClass
            if (targetClass != null) {
                TepMultiWindowLauncher.openAdjacentWindow(context, targetClass, sceneId, payload, isNew)
            }
        }
        is TepHostCommand.Vibrate -> context.findActivity()?.window?.decorView?.tepVibrate(kind)
        is TepHostCommand.Finish -> context.findActivity()?.finishAndRemoveTask()
        is TepHostCommand.Present -> context.findActivity()?.let { activity ->
            activity.getSystemService(ActivityManager::class.java)?.appTasks
                ?.firstOrNull { it.taskInfo.id == activity.taskId }?.moveToFront()
        }
        is TepHostCommand.SetFullscreen -> {
            context.findActivity()?.let { TepFullscreenController.setFullscreen(it, enabled) }
        }
    }
}
