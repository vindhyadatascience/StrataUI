package dev.tepui.android

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.DocumentsContract
import android.util.Log
import android.webkit.MimeTypeMap
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.compose.LocalActivityResultRegistryOwner
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.runtime.Composable
import androidx.compose.ui.platform.LocalContext
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.io.FileOutputStream
import java.util.UUID
import kotlin.concurrent.thread

/** What Swift asks for: see `WireFileRequest`. */
class TepFileRequest(json: JSONObject) {
    val id = json.getLong("id")
    val kind: String = json.getString("kind")
    val mimeTypes = json.optJSONArray("mimeTypes").strings()
    val suffixes = json.optJSONArray("suffixes").strings()
    val allowsMultiple = json.optBoolean("allowsMultiple")
    val name: String? = json.optStringOrNull("name")
    val path: String? = json.optStringOrNull("path")
    val uri: String? = json.optStringOrNull("uri")

    private fun JSONArray?.strings() = if (this == null) emptyList() else List(length()) { getString(it) }

    internal fun intent(context: Context): Intent {
        if (kind == "folder") return Intent(Intent.ACTION_OPEN_DOCUMENT_TREE)
        if (kind == "photos") {
            val images = mimeTypes.any { it.startsWith("image/") }
            val videos = mimeTypes.any { it.startsWith("video/") }
            val type = when {
                images && videos || mimeTypes.isEmpty() -> ActivityResultContracts.PickVisualMedia.ImageAndVideo
                mimeTypes.size == 1 -> ActivityResultContracts.PickVisualMedia.SingleMimeType(mimeTypes.single())
                videos -> ActivityResultContracts.PickVisualMedia.VideoOnly
                else -> ActivityResultContracts.PickVisualMedia.ImageOnly
            }
            val asked = PickVisualMediaRequest(type)
            // These fall back to the document dialog on devices without a photo picker.
            return if (allowsMultiple) {
                ActivityResultContracts.PickMultipleVisualMedia().createIntent(context, asked)
            } else {
                ActivityResultContracts.PickVisualMedia().createIntent(context, asked)
            }
        }
        val ofSuffixes = suffixes.map { MimeTypeMap.getSingleton().getMimeTypeFromExtension(it.lowercase()) }
        val intent = Intent(if (kind == "save") Intent.ACTION_CREATE_DOCUMENT else Intent.ACTION_OPEN_DOCUMENT)
            .addCategory(Intent.CATEGORY_OPENABLE)
        if (kind == "save") {
            return intent.setType(mimeTypes.firstOrNull() ?: ofSuffixes.firstOrNull() ?: "application/octet-stream")
                .putExtra(Intent.EXTRA_TITLE, name)
        }
        intent.setType("*/*").putExtra(Intent.EXTRA_ALLOW_MULTIPLE, allowsMultiple)
        // A type that Android doesn't know can't be asked for, so all files show.
        val types = mimeTypes + ofSuffixes.filterNotNull()
        if (types.isNotEmpty() && null !in ofSuffixes) intent.putExtra(Intent.EXTRA_MIME_TYPES, types.toTypedArray())
        return intent
    }
}

/** The app's copy of a file, and the document that it is a copy of. */
data class TepChosenFile(val path: String, val uri: String)

/** Shows the system's file dialogs and moves the files; returns what starts it. */
@Composable
internal fun rememberTepFileDialogs(store: TepStore, bridge: TepEventBridge): (TepFileRequest) -> Unit {
    val context = LocalContext.current.applicationContext
    if (LocalActivityResultRegistryOwner.current == null) {
        return { bridge.onFilesChosen(it.id, emptyList(), "This window can't show file dialogs.") }
    }
    val launcher = rememberLauncherForActivityResult(ActivityResultContracts.StartActivityForResult()) { result ->
        // Null if Android ended the app meanwhile: then nobody waits for the files.
        val request = store.openFileDialog ?: return@rememberLauncherForActivityResult
        store.openFileDialog = null
        val data = result.data
        val clip = data?.clipData
        val uris = when {
            result.resultCode != Activity.RESULT_OK -> emptyList()
            clip != null -> List(clip.itemCount) { clip.getItemAt(it).uri }
            else -> listOfNotNull(data?.data)
        }
        if (uris.isEmpty()) {
            bridge.onFilesChosen(request.id, emptyList())
        } else {
            inBackground(bridge, request) {
                when (request.kind) {
                    "save" -> listOf(save(context, request, uris.first()))
                    "folder" -> listOf(openFolder(context, uris.first()))
                    else -> uris.map { open(context, it) }
                }
            }
        }
    }
    return { request ->
        if (request.kind == "write") {
            inBackground(bridge, request) {
                write(context, File(request.path!!), Uri.parse(request.uri))
                listOf(TepChosenFile(request.path, request.uri!!))
            }
        } else if (store.openFileDialog != null) {
            bridge.onFilesChosen(request.id, emptyList(), "Another file dialog is open.")
        } else {
            store.openFileDialog = request
            runCatching { launcher.launch(request.intent(context)) }.onFailure {
                store.openFileDialog = null
                bridge.onFilesChosen(request.id, emptyList(), "This device has no way to choose a file.")
            }
        }
    }
}

private fun inBackground(bridge: TepEventBridge, request: TepFileRequest, work: () -> List<TepChosenFile>) {
    thread(name = "TepUI files") {
        val result = runCatching(work)
        Handler(Looper.getMainLooper()).post {
            result.fold(
                { bridge.onFilesChosen(request.id, it) },
                { bridge.onFilesChosen(request.id, emptyList(), it.localizedMessage ?: it.toString()) },
            )
        }
    }
}

/** Gives the app a copy of a file that another app opens with it, without being asked: the `id` is 0. */
internal fun openFromOtherApp(context: Context, uri: Uri, bridge: TepEventBridge) {
    // Another app must not get this one to open its own private files.
    val provider = uri.authority?.let { context.packageManager.resolveContentProvider(it, 0) }
    if (provider?.packageName == context.packageName) {
        Log.w("TepUI", "Not opened, as it is a file of this app: $uri")
        return
    }
    thread(name = "TepUI files") {
        runCatching { open(context, uri) }.fold(
            { file -> Handler(Looper.getMainLooper()).post { bridge.onFilesChosen(0, listOf(file)) } },
            { Log.w("TepUI", "A file from another app can't be opened: $uri", it) },
        )
    }
}

private fun open(context: Context, uri: Uri): TepChosenFile {
    val folder = File(filesFolder(context), UUID.randomUUID().toString()).apply { mkdirs() }
    val file = File(folder, fileName(context, uri, "file"))
    val input = context.contentResolver.openInputStream(uri) ?: error("The file can't be opened.")
    input.use { from -> file.outputStream().use { from.copyTo(it) } }
    return TepChosenFile(file.absolutePath, uri.toString())
}

/** Copies a folder with all that is in it, unless that would take most of the space that is left. */
private fun openFolder(context: Context, tree: Uri): TepChosenFile {
    val resolver = context.contentResolver
    val target = File(filesFolder(context), UUID.randomUUID().toString()).apply { mkdirs() }
    var room = target.usableSpace / 2
    fun copy(id: String, name: String, into: File): File {
        val folder = File(into, safeName(name)).apply { mkdirs() }
        val columns = arrayOf(
            DocumentsContract.Document.COLUMN_DOCUMENT_ID, DocumentsContract.Document.COLUMN_DISPLAY_NAME,
            DocumentsContract.Document.COLUMN_MIME_TYPE, DocumentsContract.Document.COLUMN_SIZE,
        )
        val children = mutableListOf<Triple<String, String, Boolean>>()
        resolver.query(DocumentsContract.buildChildDocumentsUriUsingTree(tree, id), columns, null, null, null)?.use { cursor ->
            while (cursor.moveToNext()) {
                val isFolder = cursor.getString(2) == DocumentsContract.Document.MIME_TYPE_DIR
                if (!isFolder && !cursor.isNull(3)) room -= cursor.getLong(3)
                children += Triple(cursor.getString(0), cursor.getString(1) ?: "file", isFolder)
            }
        } ?: error("The folder can't be opened.")
        if (room < 0) error("The folder is too large for the space that is left.")
        for ((child, childName, isFolder) in children) {
            if (isFolder) {
                copy(child, childName, folder)
            } else {
                // Some documents have no content of their own, such as links to online ones.
                runCatching { resolver.openInputStream(DocumentsContract.buildDocumentUriUsingTree(tree, child)) }.getOrNull()
                    ?.use { from -> File(folder, safeName(childName)).outputStream().use { from.copyTo(it) } }
            }
        }
        return folder
    }
    val id = DocumentsContract.getTreeDocumentId(tree)
    val name = queryDisplayName(context, DocumentsContract.buildDocumentUriUsingTree(tree, id)) ?: "Folder"
    return try {
        TepChosenFile(copy(id, name, target).absolutePath, tree.toString())
    } catch (error: Exception) {
        target.deleteRecursively()
        throw error
    }
}

private fun save(context: Context, request: TepFileRequest, uri: Uri): TepChosenFile {
    val source = File(request.path!!)
    write(context, source, uri)
    // The app sees the name that the person chose.
    val named = File(source.parentFile, fileName(context, uri, request.name ?: "file"))
    return TepChosenFile((if (source.renameTo(named)) named else source).absolutePath, uri.toString())
}

private fun write(context: Context, source: File, uri: Uri) {
    // "rwt" cuts off what is left of a longer file. Not every app that keeps files knows it.
    val target = runCatching { context.contentResolver.openFileDescriptor(uri, "rwt") }.getOrNull()
        ?: context.contentResolver.openFileDescriptor(uri, "w") ?: error("The file can't be saved.")
    target.use { descriptor ->
        FileOutputStream(descriptor.fileDescriptor).use { output ->
            source.inputStream().use { it.copyTo(output) }
            runCatching { output.channel.truncate(source.length()) }
        }
    }
}

/** Other apps name their files: a name must not lead out of the folder. */
private fun fileName(context: Context, uri: Uri, fallback: String): String =
    safeName(queryDisplayName(context, uri) ?: fallback)

private fun safeName(name: String): String =
    name.replace('/', '_').replace("\u0000", "")
        .takeUnless { it.isBlank() || it == "." || it == ".." }?.takeLast(120) ?: "file"

/** Copies from earlier days go. */
internal fun filesFolder(context: Context): File = File(context.cacheDir, "tmp/tepui-files").apply {
    mkdirs()
    val old = System.currentTimeMillis() - 86_400_000
    listFiles()?.filter { it.lastModified() < old }?.forEach { it.deleteRecursively() }
}
