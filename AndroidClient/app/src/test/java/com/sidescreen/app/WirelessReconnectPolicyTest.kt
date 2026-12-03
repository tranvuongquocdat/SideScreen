package com.sidescreen.app

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class WirelessReconnectPolicyTest {
    @Test
    fun backoffIncreasesAndCapsAtTenSeconds() {
        assertEquals(1_500L, WirelessReconnectPolicy.delayMsForAttempt(1))
        assertEquals(3_000L, WirelessReconnectPolicy.delayMsForAttempt(2))
        assertEquals(5_000L, WirelessReconnectPolicy.delayMsForAttempt(3))
        assertEquals(8_000L, WirelessReconnectPolicy.delayMsForAttempt(4))
        assertEquals(10_000L, WirelessReconnectPolicy.delayMsForAttempt(5))
        assertEquals(10_000L, WirelessReconnectPolicy.delayMsForAttempt(20))
    }

    @Test
    fun autoReconnectOnlyForUnexpectedWirelessDropsWithPairedHost() {
        assertTrue(
            WirelessReconnectPolicy.shouldAutoReconnect(
                isWireless = true,
                userInitiatedDisconnect = false,
                hasPairedHost = true,
                isActivityDestroyed = false,
            ),
        )
        assertFalse(
            WirelessReconnectPolicy.shouldAutoReconnect(
                isWireless = false,
                userInitiatedDisconnect = false,
                hasPairedHost = true,
                isActivityDestroyed = false,
            ),
        )
        assertFalse(
            WirelessReconnectPolicy.shouldAutoReconnect(
                isWireless = true,
                userInitiatedDisconnect = true,
                hasPairedHost = true,
                isActivityDestroyed = false,
            ),
        )
        assertFalse(
            WirelessReconnectPolicy.shouldAutoReconnect(
                isWireless = true,
                userInitiatedDisconnect = false,
                hasPairedHost = false,
                isActivityDestroyed = false,
            ),
        )
        assertFalse(
            WirelessReconnectPolicy.shouldAutoReconnect(
                isWireless = true,
                userInitiatedDisconnect = false,
                hasPairedHost = true,
                isActivityDestroyed = true,
            ),
        )
    }
}
