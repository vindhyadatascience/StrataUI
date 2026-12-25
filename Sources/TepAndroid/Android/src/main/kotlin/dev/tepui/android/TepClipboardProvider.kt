package dev.tepui.android

import android.content.ClipData
import android.content.ClipDescription
import android.content.ContentResolver
import android.content.Context
import android.util.Log
import androidx.core.content.FileProvider
import java.io.File
import java.util.UUID

/**
 * Lets the app that pastes read an image that this app copied. Android gives it the right to, for that file
 * only; `tepui_clipboard_paths.xml` names the one folder there is to read from.
 */
class TepClipboardProvider : FileProvider() {
    companion object {
        private fun authority(context: Context) = "${context.packageName}.tepui.clipboard"

        /** Null if the app took the provider out of its manifest. */
        internal fun clip(context: Context, path: String, text: String): ClipData? = runCatching {
            val uri = getUriForFile(context, authority(context), File(path))
            val type = context.contentResolver.getType(uri) ?: "image/*"
            if (text.isEmpty()) {
                ClipData(ClipDescription(null, arrayOf(type)), ClipData.Item(uri))
            } else {
                ClipData(ClipDescription(null, arrayOf(type, ClipDescription.MIMETYPE_TEXT_PLAIN)), ClipData.Item(text, null, uri))
            }
        }.onFailure { Log.w("TepUI", "The image can't be copied", it) }.getOrNull()

        /** The path of a copy of the first image in [clip]. */
        internal fun copyOfImage(context: Context, clip: ClipData): String? {
            val uri = (0 until clip.itemCount).firstNotNullOfOrNull { clip.getItemAt(it).uri } ?: return null
            // Another app must not get this one to read its own private files.
            if (uri.scheme != ContentResolver.SCHEME_CONTENT) return null
            val owner = uri.authority?.let { context.packageManager.resolveContentProvider(it, 0) }?.packageName
            if (owner == context.packageName && uri.authority != authority(context)) return null
            return runCatching {
                val file = File(filesFolder(context), UUID.randomUUID().toString())
                context.contentResolver.openInputStream(uri)!!.use { from -> file.outputStream().use { from.copyTo(it) } }
                file.absolutePath
            }.onFailure { Log.w("TepUI", "The copied image can't be read", it) }.getOrNull()
        }
    }
}
