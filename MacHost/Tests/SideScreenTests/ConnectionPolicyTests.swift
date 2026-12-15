import XCTest
@testable import SideScreen

final class ConnectionPolicyTests: XCTestCase {
    private func policy(_ mode: ConnectionMode, on: Bool, monitor: Bool) -> ConnectionPolicy {
        ConnectionPolicy(mode: mode, fallbackEnabled: on, hasMonitor: monitor)
    }

    func testChosenModeRulesWithAMonitorOrWithTheSettingOff() {
        for (on, monitor) in [(true, true), (false, true), (false, false)] {
            let usb = policy(.usb, on: on, monitor: monitor)
            XCTAssertTrue(usb.usesUSB)
            XCTAssertFalse(usb.acceptsWiFi)
            let wifi = policy(.wireless, on: on, monitor: monitor)
            XCTAssertFalse(wifi.usesUSB)
            XCTAssertTrue(wifi.acceptsWiFi)
        }
    }

    func testBothAreOpenWithoutAMonitor() {
        for mode in ConnectionMode.allCases {
            let open = policy(mode, on: true, monitor: false)
            XCTAssertTrue(open.usesUSB)
            XCTAssertTrue(open.acceptsWiFi)
        }
        XCTAssertFalse(policy(.usb, on: true, monitor: false).offersPairing, "the fallback never offers a pairing code")
    }

    func testOwnVirtualDisplayIsNotAMonitor() {
        XCTAssertFalse(MonitorDetector.hasMonitor(vendorIDs: []))
        XCTAssertFalse(MonitorDetector.hasMonitor(vendorIDs: [VirtualDisplayManager.vendorID]))
        XCTAssertTrue(MonitorDetector.hasMonitor(vendorIDs: [VirtualDisplayManager.vendorID, 0x10AC]))
    }
}
