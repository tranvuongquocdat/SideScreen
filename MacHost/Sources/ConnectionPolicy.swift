import CoreGraphics

/// What the running server accepts. Normally that is the chosen connection
/// mode; with the fallback switched on and no monitor attached, a tablet may
/// be the only way to see this Mac, so both ways in are open. The fallback
/// never offers a pairing code: only tablets that already hold the token.
struct ConnectionPolicy: Equatable {
    let mode: ConnectionMode
    let fallbackEnabled: Bool
    let hasMonitor: Bool

    var fallbackActive: Bool { fallbackEnabled && !hasMonitor }
    var usesUSB: Bool { mode == .usb || fallbackActive }
    var acceptsWiFi: Bool { mode == .wireless || fallbackActive }
    var offersPairing: Bool { mode == .wireless }
}

enum MonitorDetector {
    /// True when a display other than our own virtual one is online. A monitor
    /// that is switched off but still plugged in may count as online.
    static func hasMonitor() -> Bool {
        var ids = [CGDirectDisplayID](repeating: 0, count: 32)
        var count: UInt32 = 0
        // If the list cannot be read, assume a monitor: stay closed.
        guard CGGetOnlineDisplayList(UInt32(ids.count), &ids, &count) == .success else { return true }
        return hasMonitor(vendorIDs: ids.prefix(Int(count)).map { CGDisplayVendorNumber($0) })
    }

    static func hasMonitor(vendorIDs: [UInt32]) -> Bool {
        vendorIDs.contains { $0 != VirtualDisplayManager.vendorID }
    }
}
