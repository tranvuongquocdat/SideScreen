package com.sidescreen.app

import java.io.IOException
import java.net.SocketTimeoutException

/**
 * Picks the address of the Mac to connect to when the pairing QR gave several.
 *
 * A QR can carry the Mac's LAN address plus the address it has on a VPN
 * (Tailscale and the like). The addresses are tried one after the other, LAN
 * first, and never at once: the free Mac app serves one tablet and lets every
 * new connection replace the current one, so a second connection, even one
 * that is closed right away, would throw out the connection in use.
 *
 * To keep the VPN path from waiting out a full connect timeout, the LAN address
 * gets a short one whenever another address is worth trying.
 */
object HostFallback {
    const val FULL_TIMEOUT_MS = 5000

    /**
     * The LAN address when it is on the tablet's own WiFi subnet. The first
     * connect on a network the tablet just joined can sit behind ARP and WiFi
     * power-save for several hundred ms, hence more than a moment.
     */
    const val SAME_SUBNET_TIMEOUT_MS = 1500

    /** The LAN address when the tablet is on some other network, where it rarely answers. */
    const val OTHER_SUBNET_TIMEOUT_MS = 300

    data class Attempt(val host: String, val timeoutMs: Int)

    class Winner<T>(val host: String, val connection: T)

    /**
     * @param vpnActive a VPN is up on the tablet. Without one the other
     *   addresses cannot answer, and the LAN address keeps its full timeout.
     */
    fun plan(
        host: String,
        altHosts: List<String>,
        vpnActive: Boolean,
        hostOnOwnSubnet: Boolean,
    ): List<Attempt> {
        if (altHosts.isEmpty() || !vpnActive) return listOf(Attempt(host, FULL_TIMEOUT_MS))
        val first = Attempt(host, if (hostOnOwnSubnet) SAME_SUBNET_TIMEOUT_MS else OTHER_SUBNET_TIMEOUT_MS)
        return listOf(first) + altHosts.map { Attempt(it, FULL_TIMEOUT_MS) }
    }

    /**
     * Runs [plan] in order and returns the first connection.
     *
     * @param connect opens a connection or throws; a timeout must surface as
     *   [SocketTimeoutException].
     * @throws IOException the first address's failure when none answered.
     */
    fun <T> connect(
        plan: List<Attempt>,
        connect: (Attempt) -> T,
    ): Winner<T> {
        require(plan.isNotEmpty()) { "empty plan" }
        var firstFailure: IOException? = null
        var firstTimedOut = false
        for ((i, attempt) in plan.withIndex()) {
            try {
                return Winner(attempt.host, connect(attempt))
            } catch (e: SocketTimeoutException) {
                if (i == 0) firstTimedOut = true
                if (firstFailure == null) firstFailure = e
            } catch (e: IOException) {
                if (firstFailure == null) firstFailure = e
            }
        }
        // The first address was cut short for the others' sake and none of them
        // answered: it gets the full wait it would have had on its own.
        val first = plan.first()
        if (firstTimedOut && first.timeoutMs < FULL_TIMEOUT_MS) {
            try {
                return Winner(first.host, connect(Attempt(first.host, FULL_TIMEOUT_MS)))
            } catch (e: IOException) {
                throw firstFailure ?: e
            }
        }
        throw firstFailure ?: IOException("no address answered")
    }
}
