package dev.tepui.android

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.util.Base64
import android.util.DisplayMetrics
import android.util.LruCache
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.platform.LocalContext
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.io.File

/** Decoded images, so that a row scrolled back into view does not decode its again. */
private val bitmaps = object : LruCache<String, Bitmap>((Runtime.getRuntime().maxMemory() / 8 / 1024).toInt()) {
    override fun sizeOf(key: String, value: Bitmap) = value.allocationByteCount / 1024 + 1
}

/** Base64 this long (some 48 KB of image) takes a few milliseconds: too little to show nothing first. */
private const val QUICK_LENGTH = 64 * 1024

/** The image for the data, or else of that name; null while it is decoded, or if there is none. */
@Composable
internal fun rememberTepBitmap(base64: String?, name: String?): ImageBitmap? {
    val context = LocalContext.current
    if (base64 == null) {
        return remember(name, context) {
            name?.takeIf { it.isNotEmpty() }?.let { cached("name:$it") { decodeNamed(context, it) } }
        }?.let { remember(it) { it.asImageBitmap() } }
    }
    val isQuick = base64.length <= QUICK_LENGTH || LocalTepDrawsPicture.current
    var bitmap by remember(base64) {
        mutableStateOf(if (isQuick) cached(base64) { decode(base64) } else bitmaps.get(base64))
    }
    if (bitmap == null && !isQuick) {
        LaunchedEffect(base64) {
            bitmap = withContext(Dispatchers.Default) { cached(base64) { decode(base64) } }
        }
    }
    return bitmap?.let { remember(it) { it.asImageBitmap() } }
}

private fun cached(key: String, decode: () -> Bitmap?): Bitmap? =
    bitmaps.get(key) ?: decode()?.also { bitmaps.put(key, it) }

internal fun cachedNamedBitmap(context: Context, name: String): Bitmap? =
    when {
        name.isEmpty() -> null
        // A file can be written again; route through decodeNamed so pluggable byte decoders (e.g., SVG) apply too.
        name.startsWith("/") || name.startsWith("file://") -> {
            val filePath = if (name.startsWith("file://")) name.removePrefix("file://") else name
            cached("file:$filePath:${File(filePath).lastModified()}") { decodeNamed(context, name) }
        }
        else -> cached("name:$name") { decodeNamed(context, name) }
    }

/** Pluggable bitmap decoder hooks for formats outside `BitmapFactory` (e.g., SVG via Coil/AndroidSVG). */
object TepImageDecoderRegistry {
    private val byteDecoders = mutableListOf<(ByteArray) -> Bitmap?>()
    private val namedDecoders = mutableListOf<(Context, String) -> Bitmap?>()

    fun registerByteDecoder(decoder: (ByteArray) -> Bitmap?) {
        byteDecoders.add(decoder)
    }

    fun registerNamedDecoder(decoder: (Context, String) -> Bitmap?) {
        namedDecoders.add(decoder)
    }

    fun clear() {
        byteDecoders.clear()
        namedDecoders.clear()
    }

    internal fun decodeBytes(bytes: ByteArray): Bitmap? =
        byteDecoders.firstNotNullOfOrNull { runCatching { it(bytes) }.getOrNull() }

    internal fun decodeNamed(context: Context, name: String): Bitmap? =
        namedDecoders.firstNotNullOfOrNull { runCatching { it(context, name) }.getOrNull() }
}

/** How many points a pixel of it is. Android has scaled its own resources to the screen; of other images a pixel is a point. */
internal val Bitmap.pointsPerPixel: Float
    get() = if (density == Bitmap.DENSITY_NONE) 1f else DisplayMetrics.DENSITY_DEFAULT.toFloat() / density

internal fun decode(base64: String): Bitmap? = runCatching {
    val bytes = Base64.decode(base64, Base64.DEFAULT)
    BitmapFactory.decodeByteArray(bytes, 0, bytes.size) ?: TepImageDecoderRegistry.decodeBytes(bytes)
}.getOrNull()?.also { it.density = Bitmap.DENSITY_NONE }

internal fun decodeNamed(context: Context, name: String): Bitmap? =
    decodeFile(context, name)?.also { it.density = Bitmap.DENSITY_NONE } ?: decodeResource(context, name)

private fun decodeResource(context: Context, name: String): Bitmap? {
    val resource = resolveDynamicDrawableId(context, name.lowercase().replace('-', '_').replace('.', '_'))
    if (resource == 0) return null
    return runCatching { BitmapFactory.decodeResource(context.resources, resource) }.getOrNull()
}

private fun decodeFile(context: Context, name: String): Bitmap? {
    TepImageDecoderRegistry.decodeNamed(context, name)?.let { return it }
    val normalizedPath = if (name.startsWith("file://")) name.removePrefix("file://") else name
    if (normalizedPath.startsWith("/")) {
        val file = java.io.File(normalizedPath)
        if (file.isFile) {
            runCatching {
                val bytes = file.readBytes()
                if (file.extension.equals("svg", ignoreCase = true)) {
                    TepImageDecoderRegistry.decodeBytes(bytes) ?: BitmapFactory.decodeByteArray(bytes, 0, bytes.size)
                } else {
                    BitmapFactory.decodeByteArray(bytes, 0, bytes.size) ?: TepImageDecoderRegistry.decodeBytes(bytes)
                }
            }.getOrNull()?.let { return it }
        }
    }
    for (path in listOf("$name.png", "$name.jpg", "$name.webp", "Assets/$name.png", name)) {
        runCatching { context.assets.open(path).use(BitmapFactory::decodeStream) }.getOrNull()?.let { return it }
    }
    return null
}
