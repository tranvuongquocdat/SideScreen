package com.sidescreen.app

import org.junit.Assert.assertEquals
import org.junit.Assert.assertSame
import org.junit.Assert.fail
import org.junit.Test
import java.io.IOException
import java.net.SocketTimeoutException

class HostFallbackTest {
    private val lan = "192.168.0.95"
    private val vpn = "100.79.145.96"

    @Test
    fun `no other address means the old single attempt`() {
        val plan = HostFallback.plan(lan, emptyList(), vpnActive = true, hostOnOwnSubnet = true)
        assertEquals(listOf(HostFallback.Attempt(lan, HostFallback.FULL_TIMEOUT_MS)), plan)
    }

    @Test
    fun `without a VPN on the tablet the VPN address is not tried`() {
        val plan = HostFallback.plan(lan, listOf(vpn), vpnActive = false, hostOnOwnSubnet = true)
        assertEquals(listOf(HostFallback.Attempt(lan, HostFallback.FULL_TIMEOUT_MS)), plan)
    }

    @Test
    fun `LAN goes first with a short timeout, longer on the tablet's own subnet`() {
        val home = HostFallback.plan(lan, listOf(vpn), vpnActive = true, hostOnOwnSubnet = true)
        val away = HostFallback.plan(lan, listOf(vpn), vpnActive = true, hostOnOwnSubnet = false)
        assertEquals(
            listOf(
                HostFallback.Attempt(lan, HostFallback.SAME_SUBNET_TIMEOUT_MS),
                HostFallback.Attempt(vpn, HostFallback.FULL_TIMEOUT_MS),
            ),
            home,
        )
        assertEquals(HostFallback.Attempt(lan, HostFallback.OTHER_SUBNET_TIMEOUT_MS), away.first())
    }

    @Test
    fun `an answering LAN address is the only connection ever opened`() {
        val opened = mutableListOf<String>()
        val plan = HostFallback.plan(lan, listOf(vpn), vpnActive = true, hostOnOwnSubnet = true)
        val won =
            HostFallback.connect(plan) {
                opened += it.host
                "conn-${it.host}"
            }
        assertEquals(lan, won.host)
        assertEquals("conn-$lan", won.connection)
        assertEquals(listOf(lan), opened)
    }

    @Test
    fun `the VPN address is tried only after LAN has failed`() {
        val opened = mutableListOf<String>()
        val plan = HostFallback.plan(lan, listOf(vpn), vpnActive = true, hostOnOwnSubnet = false)
        val won =
            HostFallback.connect(plan) {
                opened += it.host
                if (it.host == lan) throw IOException("ENETUNREACH")
                "conn"
            }
        assertEquals(vpn, won.host)
        assertEquals(listOf(lan, vpn), opened)
    }

    @Test
    fun `a LAN address that only timed out gets its full wait when the VPN fails too`() {
        val tried = mutableListOf<HostFallback.Attempt>()
        val plan = HostFallback.plan(lan, listOf(vpn), vpnActive = true, hostOnOwnSubnet = true)
        val won =
            HostFallback.connect(plan) {
                tried += it
                when {
                    it.host == vpn -> throw IOException("unreachable")
                    it.timeoutMs < HostFallback.FULL_TIMEOUT_MS -> throw SocketTimeoutException()
                    else -> "slow-lan"
                }
            }
        assertEquals("slow-lan", won.connection)
        assertEquals(
            listOf(
                HostFallback.Attempt(lan, HostFallback.SAME_SUBNET_TIMEOUT_MS),
                HostFallback.Attempt(vpn, HostFallback.FULL_TIMEOUT_MS),
                HostFallback.Attempt(lan, HostFallback.FULL_TIMEOUT_MS),
            ),
            tried,
        )
    }

    @Test
    fun `a refused LAN address is not tried again`() {
        var attempts = 0
        val plan = HostFallback.plan(lan, listOf(vpn), vpnActive = true, hostOnOwnSubnet = true)
        try {
            HostFallback.connect<String>(plan) {
                attempts++
                throw IOException("refused ${it.host}")
            }
            fail("expected a failure")
        } catch (e: IOException) {
            assertEquals("refused $lan", e.message)
        }
        assertEquals(2, attempts)
    }

    @Test
    fun `when everything fails the LAN failure is the one reported`() {
        val lanFailure = SocketTimeoutException("lan")
        val plan = HostFallback.plan(lan, listOf(vpn), vpnActive = true, hostOnOwnSubnet = true)
        try {
            HostFallback.connect<String>(plan) {
                if (it.host == lan) throw lanFailure else throw IOException("vpn")
            }
            fail("expected a failure")
        } catch (e: IOException) {
            assertSame(lanFailure, e)
        }
    }
}
