import XCTest
@testable import SideScreen

final class LANAddressResolverTests: XCTestCase {
    func testReturnsValidIPv4WhenOnNetwork() {
        guard let ip = LANAddressResolver.primaryIPv4() else { return }
        let parts = ip.split(separator: ".")
        XCTAssertEqual(parts.count, 4)
        for p in parts {
            let n = Int(p)
            XCTAssertNotNil(n)
            XCTAssertGreaterThanOrEqual(n!, 0)
            XCTAssertLessThanOrEqual(n!, 255)
        }
        XCTAssertNotEqual(ip, "127.0.0.1", "Must skip loopback")
    }

    func testIsLoopbackHelper() {
        XCTAssertTrue(LANAddressResolver.isLoopback("127.0.0.1"))
        XCTAssertTrue(LANAddressResolver.isLoopback("::1"))
        XCTAssertFalse(LANAddressResolver.isLoopback("192.168.1.42"))
        XCTAssertFalse(LANAddressResolver.isLoopback("10.0.0.5"))
    }

    func testIsLinkLocalHelper() {
        XCTAssertTrue(LANAddressResolver.isLinkLocal("169.254.1.1"))
        XCTAssertFalse(LANAddressResolver.isLinkLocal("192.168.1.42"))
    }
}

extension LANAddressResolverTests {
    private typealias Interface = LANAddressResolver.Interface

    func testWiFiIsPrimaryAndTheTunnelIsTheVPNAddress() {
        let interfaces = [Interface(name: "en0", ip: "192.168.0.95"), Interface(name: "utun4", ip: "100.79.145.96")]
        XCTAssertEqual(LANAddressResolver.primary(in: interfaces), "192.168.0.95")
        XCTAssertEqual(LANAddressResolver.vpnAddresses(in: interfaces), ["100.79.145.96"])
    }

    func testNoTunnelNoVPNAddress() {
        let interfaces = [Interface(name: "en0", ip: "192.168.0.95"), Interface(name: "en5", ip: "10.0.0.7"),
                          Interface(name: "bridge100", ip: "192.168.64.1")]
        XCTAssertEqual(LANAddressResolver.vpnAddresses(in: interfaces), [])
    }

    func testATunnelThatIsTheOnlyAddressIsNotListedTwice() {
        let interfaces = [Interface(name: "utun4", ip: "100.79.145.96")]
        XCTAssertEqual(LANAddressResolver.primary(in: interfaces), "100.79.145.96")
        XCTAssertEqual(LANAddressResolver.vpnAddresses(in: interfaces), [])
    }

    func testVPNAddressesAreDistinctAndCapped() {
        let interfaces = [Interface(name: "en0", ip: "192.168.0.95")]
            + ["10.8.0.1", "10.8.0.1", "10.8.0.2", "10.8.0.3", "10.8.0.4"].enumerated()
                .map { Interface(name: "utun\($0.offset)", ip: $0.element) }
        XCTAssertEqual(LANAddressResolver.vpnAddresses(in: interfaces), ["10.8.0.1", "10.8.0.2", "10.8.0.3"])
    }

    func testTunnelNames() {
        for name in ["utun0", "utun12", "ipsec0", "ppp0", "tun0", "tap1"] {
            XCTAssertTrue(LANAddressResolver.isTunnel(name), name)
        }
        for name in ["en0", "en5", "bridge100", "awdl0", "lo0", "llw0"] {
            XCTAssertFalse(LANAddressResolver.isTunnel(name), name)
        }
    }
}
