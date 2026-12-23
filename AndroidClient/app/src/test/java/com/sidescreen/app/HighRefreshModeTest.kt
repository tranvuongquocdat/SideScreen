package com.sidescreen.app

import org.junit.Assert.assertEquals
import org.junit.Test

class HighRefreshModeTest {
    private fun mode(
        id: Int,
        rate: Float,
        width: Int = 2400,
        height: Int = 3392,
    ) = HighRefreshMode.Mode(id, width, height, rate)

    // OnePlus Pad 3
    private val panel = listOf(mode(1, 120f), mode(2, 30f), mode(4, 50f), mode(5, 60f), mode(6, 90f), mode(7, 144f))

    @Test
    fun `a panel idling at a low rate picks the fastest mode`() {
        assertEquals(7, HighRefreshMode.pick(panel, mode(4, 50f)).id)
    }

    @Test
    fun `a panel already at its fastest mode still yields that mode to pin`() {
        assertEquals(7, HighRefreshMode.pick(panel, mode(7, 144f)).id)
    }

    @Test
    fun `modes at another resolution are ignored`() {
        val modes = listOf(mode(1, 60f), mode(2, 144f, width = 1200, height = 1696))
        assertEquals(1, HighRefreshMode.pick(modes, mode(1, 60f)).id)
    }

    @Test
    fun `no matching mode keeps the current one`() {
        assertEquals(3, HighRefreshMode.pick(emptyList(), mode(3, 60f)).id)
    }
}
