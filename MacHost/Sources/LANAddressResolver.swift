import Foundation
import Darwin

enum LANAddressResolver {
    struct Interface: Equatable {
        let name: String
        let ip: String
    }

    /// Most VPN addresses a pairing QR carries next to the LAN address.
    static let maxVPNAddresses = 3

    /// Returns the first non-loopback, non-link-local IPv4 address from `getifaddrs`,
    /// preferring `en0` (typical Wi-Fi / Ethernet) when present.
    static func primaryIPv4() -> String? {
        primary(in: ipv4Interfaces())
    }

    /// The Mac's addresses on VPN tunnels (Tailscale, WireGuard, a company
    /// VPN…), for a tablet that cannot reach the LAN address: on another
    /// network, or on a Wi-Fi that keeps its clients apart.
    static func vpnIPv4s() -> [String] {
        vpnAddresses(in: ipv4Interfaces())
    }

    static func primary(in interfaces: [Interface]) -> String? {
        if let en0 = interfaces.first(where: { $0.name == "en0" }) { return en0.ip }
        if let enN = interfaces.first(where: { $0.name.hasPrefix("en") }) { return enN.ip }
        return interfaces.first?.ip
    }

    /// Tunnel addresses other than the primary one, in interface order, no repeats.
    static func vpnAddresses(in interfaces: [Interface]) -> [String] {
        let primary = primary(in: interfaces)
        var seen = Set<String>()
        return interfaces
            .filter { isTunnel($0.name) && $0.ip != primary && seen.insert($0.ip).inserted }
            .prefix(maxVPNAddresses)
            .map(\.ip)
    }

    /// Interface names macOS gives VPN tunnels: utun (Tailscale, WireGuard,
    /// most VPN apps), ipsec and ppp (built-in VPN types), tun/tap.
    static func isTunnel(_ name: String) -> Bool {
        ["utun", "ipsec", "ppp", "tun", "tap"].contains { name.hasPrefix($0) }
    }

    /// Every up, non-loopback, non-link-local IPv4 address with its interface.
    static func ipv4Interfaces() -> [Interface] {
        var ifaddrPtr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddrPtr) == 0, let first = ifaddrPtr else { return [] }
        defer { freeifaddrs(ifaddrPtr) }

        var interfaces: [Interface] = []
        var ptr: UnsafeMutablePointer<ifaddrs>? = first
        while let cur = ptr {
            let flags = Int32(cur.pointee.ifa_flags)
            if let addr = cur.pointee.ifa_addr {
                let family = addr.pointee.sa_family
                if (flags & IFF_UP) != 0,
                   (flags & IFF_LOOPBACK) == 0,
                   family == sa_family_t(AF_INET) {
                    var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                    let rc = getnameinfo(
                        addr,
                        socklen_t(addr.pointee.sa_len),
                        &host, socklen_t(host.count),
                        nil, 0,
                        NI_NUMERICHOST
                    )
                    if rc == 0, let ip = String(validatingUTF8: host),
                       !isLoopback(ip), !isLinkLocal(ip) {
                        interfaces.append(Interface(name: String(cString: cur.pointee.ifa_name), ip: ip))
                    }
                }
            }
            ptr = cur.pointee.ifa_next
        }
        return interfaces
    }

    static func isLoopback(_ ip: String) -> Bool {
        ip == "127.0.0.1" || ip == "::1" || ip.hasPrefix("127.")
    }

    static func isLinkLocal(_ ip: String) -> Bool {
        ip.hasPrefix("169.254.")
    }
}
