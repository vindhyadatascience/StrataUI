package dev.tepui.android

import android.app.Activity
import android.graphics.Bitmap
import android.graphics.Canvas
import android.view.View.MeasureSpec
import android.view.ViewGroup
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.platform.ComposeView
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.Density
import java.lang.ref.WeakReference
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.ceil

/** Whether this is drawn once, right after it is composed: nothing can come later. */
internal val LocalTepDrawsPicture = staticCompositionLocalOf { false }

/** Pictures of views, for `ImageRenderer`. */
internal object TepPictures {
    /** The one that showed something last. Compose needs a window to compose in. */
    var activity: WeakReference<Activity>? = null

    private const val LONGEST = 32767.0

    /** Sizes are in points, below 0 if none is proposed. Null for a view without a size. */
    fun draw(activity: Activity, store: TepStore, bridge: TepEventBridge, width: Double, height: Double, scale: Double): Bitmap? {
        val root = store.rootHandle ?: return null
        val window = activity.window?.peekDecorView() as? ViewGroup ?: return null
        val view = ComposeView(activity)
        view.setContent {
            CompositionLocalProvider(
                LocalTepDrawsPicture provides true,
                LocalDensity provides Density(scale.toFloat(), fontScale = 1f),
            ) {
                // As Apple's: light, whatever the app shows.
                MaterialTheme(colorScheme = lightColorScheme()) {
                    CompositionLocalProvider(LocalContentColor provides MaterialTheme.colorScheme.onSurface) {
                        TepRenderNode(handle = root, store = store, bridge = bridge)
                    }
                }
            }
        }
        fun room(proposed: Double, fills: Boolean) =
            if (proposed < 0) MeasureSpec.makeMeasureSpec(0, MeasureSpec.UNSPECIFIED)
            else MeasureSpec.makeMeasureSpec(
                ceil((proposed * scale).coerceAtMost(LONGEST)).toInt(), if (fills) MeasureSpec.EXACTLY else MeasureSpec.AT_MOST,
            )

        // Invisible views are measured but never drawn, should a frame come in between.
        view.alpha = 0f
        window.addView(view, ViewGroup.LayoutParams(ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT))
        try {
            // Views that depend on their size are built again with it.
            for (pass in 0 until 4) {
                val changes = store.changes
                val fillsWidth = tepFills(root, store, horizontal = true)
                val fillsHeight = tepFills(root, store, horizontal = false)
                var widthRoom = room(width, fillsWidth)
                var heightRoom = room(height, fillsHeight)
                view.measure(widthRoom, heightRoom)
                // A view that fills any room is 10 points long if it is offered none, as Apple's.
                val ten = ceil(10 * scale).toInt()
                val isNarrow = width < 0 && fillsWidth && view.measuredWidth < ten
                val isLow = height < 0 && fillsHeight && view.measuredHeight < ten
                if (isNarrow) widthRoom = MeasureSpec.makeMeasureSpec(ten, MeasureSpec.EXACTLY)
                if (isLow) heightRoom = MeasureSpec.makeMeasureSpec(ten, MeasureSpec.EXACTLY)
                if (isNarrow || isLow) view.measure(widthRoom, heightRoom)
                view.layout(0, 0, view.measuredWidth, view.measuredHeight)
                (bridge as? TepJniBridge)?.flushPendingSizeEvents()
                if (store.changes == changes) break
                view.disposeComposition()
                view.createComposition()
            }
            val pixels = view.width.toLong() * view.height
            if (pixels == 0L || view.width > LONGEST || view.height > LONGEST || pixels > 268_435_456) return null
            val bitmap = Bitmap.createBitmap(view.width, view.height, Bitmap.Config.ARGB_8888)
            view.draw(Canvas(bitmap))
            return bitmap
        } finally {
            window.removeView(view)
            view.disposeComposition()
        }
    }

    /** The width and the height, 4 bytes each with the lowest first, then red, green, blue and alpha of each pixel. */
    fun bytes(bitmap: Bitmap): ByteArray {
        val count = bitmap.width * bitmap.height
        val colors = IntArray(count)
        bitmap.getPixels(colors, 0, bitmap.width, 0, 0, bitmap.width, bitmap.height)
        val buffer = ByteBuffer.allocate(8 + count * 4).order(ByteOrder.LITTLE_ENDIAN)
        buffer.putInt(bitmap.width).putInt(bitmap.height)
        // Alpha, red, green, blue from the highest bits on; the lowest byte comes first.
        for (color in colors) buffer.putInt((color and 0xFF00FF00.toInt()) or (color shr 16 and 0xFF) or (color and 0xFF shl 16))
        return buffer.array()
    }
}
