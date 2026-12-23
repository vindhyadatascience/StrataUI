package dev.tepui.gpu

import android.view.Surface
import android.view.SurfaceHolder
import android.view.SurfaceView
import androidx.annotation.Keep
import androidx.compose.ui.viewinterop.AndroidView
import dev.tepui.android.TepNativeViewRegistry

/** Gives the Swift `GPUView` a window to draw on. */
@Keep
object GpuSurface {
    @Keep @JvmStatic external fun start(stage: Long, surface: Surface): Long
    @Keep @JvmStatic external fun stop(window: Long)

    fun register() = TepNativeViewRegistry.register("GPUView") { node, _, _ ->
        val stage = node.nativeViewData["stage"]?.toLongOrNull() ?: return@register
        AndroidView(factory = { context ->
            SurfaceView(context).apply {
                holder.addCallback(object : SurfaceHolder.Callback {
                    private var window = 0L
                    override fun surfaceCreated(holder: SurfaceHolder) { window = start(stage, holder.surface) }
                    override fun surfaceChanged(holder: SurfaceHolder, format: Int, width: Int, height: Int) = Unit
                    override fun surfaceDestroyed(holder: SurfaceHolder) { stop(window); window = 0 }
                })
            }
        })
    }
}
