package com.sidescreen.app

import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.Paint
import android.graphics.PixelFormat
import android.graphics.PorterDuff
import android.graphics.Rect
import android.util.Log
import android.view.Surface
import android.view.SurfaceControl
import android.view.SurfaceView
import androidx.annotation.RequiresApi

/**
 * The Mac cursor as its own SurfaceFlinger layer, a child of the video SurfaceView.
 *
 * Moving it is a single SurfaceControl transaction applied straight from the socket thread:
 * no hop to the UI thread and no HWUI frame, so a position change reaches the next
 * composition directly. Every method is safe to call from any thread.
 */
@RequiresApi(29)
class CursorLayer {
    private val lock = Any()
    private var control: SurfaceControl? = null
    private var surface: Surface? = null
    private var bufferWidth = 0
    private var bufferHeight = 0
    private var hasImage = false
    private val paint = Paint(Paint.FILTER_BITMAP_FLAG or Paint.ANTI_ALIAS_FLAG)

    val isReady: Boolean
        get() = synchronized(lock) { control != null }

    /** Call when the SurfaceView's surface exists (surfaceCreated). */
    fun attach(parent: SurfaceView) {
        synchronized(lock) {
            releaseLocked()
            val parentControl = parent.surfaceControl
            if (!parentControl.isValid) return
            val sc =
                SurfaceControl
                    .Builder()
                    .setName("SideScreenCursor")
                    .setParent(parentControl)
                    .setBufferSize(1, 1)
                    .setFormat(PixelFormat.RGBA_8888)
                    .setOpaque(false)
                    .setHidden(true)
                    .build()
            SurfaceControl.Transaction().setLayer(sc, 1).apply()
            control = sc
            surface = Surface(sc)
            bufferWidth = 1
            bufferHeight = 1
            hasImage = false
        }
    }

    /** Call when the SurfaceView's surface goes away (surfaceDestroyed). */
    fun detach() {
        synchronized(lock) { releaseLocked() }
    }

    /** Draw [bitmap] scaled to [width]×[height] pixels. */
    fun setImage(
        bitmap: Bitmap,
        width: Int,
        height: Int,
    ) {
        synchronized(lock) {
            val sc = control ?: return
            val s = surface ?: return
            val w = width.coerceAtLeast(1)
            val h = height.coerceAtLeast(1)
            try {
                if (w != bufferWidth || h != bufferHeight) {
                    SurfaceControl.Transaction().setBufferSize(sc, w, h).apply()
                    bufferWidth = w
                    bufferHeight = h
                }
                val canvas = s.lockHardwareCanvas()
                try {
                    canvas.drawColor(Color.TRANSPARENT, PorterDuff.Mode.CLEAR)
                    canvas.drawBitmap(bitmap, null, Rect(0, 0, w, h), paint)
                } finally {
                    s.unlockCanvasAndPost(canvas)
                }
                hasImage = true
            } catch (e: Exception) {
                Log.w(TAG, "Cursor image update failed", e)
            }
        }
    }

    /** Put the image's top-left corner at ([x], [y]) in SurfaceView pixels, or hide it. */
    fun move(
        x: Float,
        y: Float,
        visible: Boolean,
    ) {
        synchronized(lock) {
            val sc = control ?: return
            val show = visible && hasImage
            try {
                SurfaceControl
                    .Transaction()
                    .setPosition(sc, x, y)
                    .setVisibility(sc, show)
                    .apply()
            } catch (e: Exception) {
                Log.w(TAG, "Cursor move failed", e)
            }
        }
    }

    private fun releaseLocked() {
        surface?.release()
        surface = null
        control?.let { sc ->
            try {
                SurfaceControl.Transaction().reparent(sc, null).apply()
            } catch (_: Exception) {
            }
            sc.release()
        }
        control = null
        hasImage = false
    }

    private companion object {
        const val TAG = "CursorLayer"
    }
}
