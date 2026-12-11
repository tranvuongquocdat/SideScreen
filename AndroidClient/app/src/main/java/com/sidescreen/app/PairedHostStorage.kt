package com.sidescreen.app

import android.content.Context
import android.content.SharedPreferences
import android.util.Base64

class PairedHostStorage(context: Context) {
    private val prefs: SharedPreferences =
        context.getSharedPreferences("paired_host", Context.MODE_PRIVATE)

    data class Entry(
        val host: String,
        val port: Int,
        val token: ByteArray,
        val macName: String,
        /** Other addresses of the same Mac from the QR (its VPN address, for one). */
        val altHosts: List<String> = emptyList(),
    ) {
        override fun equals(other: Any?): Boolean {
            if (other !is Entry) return false
            return host == other.host && port == other.port && macName == other.macName &&
                altHosts == other.altHosts && token.contentEquals(other.token)
        }

        override fun hashCode(): Int =
            (((host.hashCode() * 31 + port) * 31 + macName.hashCode()) * 31 + altHosts.hashCode()) * 31 +
                token.contentHashCode()

        /** "192.168.0.95:54321", plus the other addresses when there are any. */
        val addressLabel: String
            get() = "$host:$port" + if (altHosts.isEmpty()) "" else " or ${altHosts.joinToString(", ")}"
    }

    fun save(entry: Entry) {
        prefs.edit()
            .putString("host", entry.host)
            .putInt("port", entry.port)
            .putString("token_b64", Base64.encodeToString(entry.token, Base64.NO_WRAP or Base64.NO_PADDING))
            .putString("mac_name", entry.macName)
            .putString("alt_hosts", entry.altHosts.joinToString(","))
            .apply()
    }

    fun load(): Entry? {
        val host = prefs.getString("host", null) ?: return null
        val port = prefs.getInt("port", -1).takeIf { it > 0 } ?: return null
        val tokenB64 = prefs.getString("token_b64", null) ?: return null
        val token =
            try {
                Base64.decode(tokenB64, Base64.NO_WRAP or Base64.NO_PADDING)
            } catch (e: IllegalArgumentException) {
                return null
            }
        if (token.size != 32) return null
        val macName = prefs.getString("mac_name", null) ?: "Mac"
        val altHosts = PairingURL.parseAltHosts(prefs.getString("alt_hosts", null), host)
        return Entry(host, port, token, macName, altHosts)
    }

    fun clear() {
        prefs.edit().clear().apply()
    }
}
