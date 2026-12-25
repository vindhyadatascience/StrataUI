package dev.tepui.android

import android.app.Activity
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.util.Log
import android.view.HapticFeedbackConstants
import android.view.View

/** Something the app asks of the system rather than of a widget. */
sealed interface TepHostCommand {
    data class OpenUrl(val url: String) : TepHostCommand
    data class CopyText(val text: String, val imageFile: String? = null) : TepHostCommand
    data class ShareText(val text: String) : TepHostCommand
    data class RequestFiles(val request: TepFileRequest) : TepHostCommand
    data class OpenWindow(val sceneId: String, val payload: String? = null) : TepHostCommand
    data class SetFullscreen(val enabled: Boolean) : TepHostCommand
    data class Vibrate(val kind: String) : TepHostCommand
    data class Sound(val request: TepSoundRequest) : TepHostCommand
    data object Finish : TepHostCommand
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
        is TepHostCommand.CopyText -> context.getSystemService(ClipboardManager::class.java)
            ?.setPrimaryClip(imageFile?.let { TepClipboardProvider.clip(context, it, text) } ?: ClipData.newPlainText(null, text))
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
                TepMultiWindowLauncher.openAdjacentWindow(context, targetClass, sceneId, payload)
            }
        }
        is TepHostCommand.Vibrate -> context.findActivity()?.window?.decorView?.tepVibrate(kind)
        is TepHostCommand.Finish -> context.findActivity()?.finishAndRemoveTask()
        is TepHostCommand.SetFullscreen -> {
            context.findActivity()?.let { TepFullscreenController.setFullscreen(it, enabled) }
        }
    }
}
