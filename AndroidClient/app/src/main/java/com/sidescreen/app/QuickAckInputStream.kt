package com.sidescreen.app

import android.os.ParcelFileDescriptor
import android.system.ErrnoException
import android.system.Os
import android.system.OsConstants
import java.io.FilterInputStream
import java.io.InputStream
import java.net.Socket

/**
 * Re-arms TCP_QUICKACK after every read, so the tablet acknowledges data immediately.
 *
 * Over USB the stream arrives through adbd, whose socket to this app keeps Nagle on: a small
 * write (a cursor position, the tail of a video frame) is held until the previous one is
 * acknowledged, and Linux delays that ACK by up to ~40 ms. Measured on a Tab S10+: cursor
 * messages took 25 ms median / 45 ms p90 for a 1.2 ms round trip. Linux drops quick-ACK
 * mode on its own, hence once per read rather than once per socket.
 */
class QuickAckInputStream(
    inner: InputStream,
    socket: Socket,
) : FilterInputStream(inner) {
    private val descriptor: ParcelFileDescriptor? =
        try {
            ParcelFileDescriptor.fromSocket(socket)
        } catch (_: Exception) {
            null
        }

    override fun read(): Int {
        val value = super.read()
        quickAck()
        return value
    }

    override fun read(
        buffer: ByteArray,
        offset: Int,
        length: Int,
    ): Int {
        val count = super.read(buffer, offset, length)
        quickAck()
        return count
    }

    override fun close() {
        try {
            descriptor?.close()
        } catch (_: Exception) {
        }
        super.close()
    }

    private fun quickAck() {
        val fd = descriptor?.fileDescriptor ?: return
        try {
            Os.setsockoptInt(fd, OsConstants.IPPROTO_TCP, TCP_QUICKACK, 1)
        } catch (_: ErrnoException) {
        }
    }

    private companion object {
        /** Linux TCP_QUICKACK; not exposed in OsConstants. */
        const val TCP_QUICKACK = 12
    }
}
