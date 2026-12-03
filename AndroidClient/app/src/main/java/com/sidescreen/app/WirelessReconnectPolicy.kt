package com.sidescreen.app

/**
 * Exponential backoff and eligibility policy for automatic wireless reconnection
 * when a session drops unexpectedly on unstable Wi-Fi networks.
 */
object WirelessReconnectPolicy {
    private val backoffScheduleMs = longArrayOf(1_500L, 3_000L, 5_000L, 8_000L, 10_000L)

    /** Returns retry delay in milliseconds for a 1-based attempt count. */
    fun delayMsForAttempt(attempt: Int): Long {
        if (attempt <= 1) return backoffScheduleMs[0]
        val index = (attempt - 1).coerceAtMost(backoffScheduleMs.lastIndex)
        return backoffScheduleMs[index]
    }

    fun shouldAutoReconnect(
        isWireless: Boolean,
        userInitiatedDisconnect: Boolean,
        hasPairedHost: Boolean,
        isActivityDestroyed: Boolean,
    ): Boolean = isWireless && !userInitiatedDisconnect && hasPairedHost && !isActivityDestroyed
}
