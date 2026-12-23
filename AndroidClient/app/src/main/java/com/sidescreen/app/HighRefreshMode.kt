package com.sidescreen.app

import android.view.Display

/** Picks the panel mode to request while streaming. */
object HighRefreshMode {
    data class Mode(
        val id: Int,
        val width: Int,
        val height: Int,
        val refreshRate: Float,
    )

    /**
     * Fastest mode at the current resolution, including when that is already the
     * active one. The caller must request it regardless: without a request from
     * the window the system is free to lower the rate mid-stream.
     */
    fun pick(
        modes: List<Mode>,
        current: Mode,
    ): Mode =
        modes
            .filter { it.width == current.width && it.height == current.height }
            .maxByOrNull { it.refreshRate }
            ?.takeIf { it.refreshRate > current.refreshRate }
            ?: current

    fun pick(display: Display): Mode = pick(display.supportedModes.map { it.toMode() }, display.mode.toMode())

    private fun Display.Mode.toMode() = Mode(modeId, physicalWidth, physicalHeight, refreshRate)
}
