package dev.tepui.android

import android.app.Activity
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.util.Log

/** Something the app asks of the system rather than of a widget. */
sealed interface TepHostCommand {
    data class OpenUrl(val url: String) : TepHostCommand
    data class CopyText(val text: String) : TepHostCommand
    data class ShareText(val text: String) : TepHostCommand
    data class RequestFiles(val request: TepFileRequest) : TepHostCommand
    data class OpenWindow(val sceneId: String, val payload: String? = null) : TepHostCommand
    data class SetFullscreen(val enabled: Boolean) : TepHostCommand
}

internal fun TepHostCommand.run(context: Context) {
    when (this) {
        is TepHostCommand.OpenUrl -> runCatching {
            val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url))
            if (context !is Activity) intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            context.startActivity(intent)
        }.onFailure { Log.w("TepUI", "No app opens this kind of link", it) }
        is TepHostCommand.CopyText -> context.getSystemService(ClipboardManager::class.java)
            ?.setPrimaryClip(ClipData.newPlainText(null, text))
        is TepHostCommand.ShareText -> {
            val chooser = Intent.createChooser(
                Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, text), null,
            )
            if (context !is Activity) chooser.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            context.startActivity(chooser)
        }
        is TepHostCommand.RequestFiles -> Unit // TepFileDialogs does this.
        is TepHostCommand.OpenWindow -> {
            val activity = context.findActivity()
            val targetClass = (activity as? TepActivity)?.secondaryWindowActivityClass ?: activity?.javaClass
            if (targetClass != null) {
                TepMultiWindowLauncher.openAdjacentWindow(context, targetClass, sceneId, payload)
            }
        }
        is TepHostCommand.SetFullscreen -> {
            context.findActivity()?.let { TepFullscreenController.setFullscreen(it, enabled) }
        }
    }
}
