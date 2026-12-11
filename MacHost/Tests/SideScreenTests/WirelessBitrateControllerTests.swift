import XCTest
@testable import SideScreen

final class WirelessBitrateControllerTests: XCTestCase {
    func testCongestionCutsBitrateAndRecoveryIsGradual() {
        var controller = WirelessBitrateController(maximumMbps: 60)
        XCTAssertEqual(controller.currentMbps, 16)
        XCTAssertEqual(controller.observe(rttMs: 150, actualMbps: 16, at: 1), 10)
        XCTAssertNil(controller.observe(rttMs: 150, actualMbps: 10, at: 1.5))
        XCTAssertNil(controller.observe(rttMs: 150, actualMbps: 10, at: 2))
        for second in 3...9 {
            XCTAssertNil(controller.observe(rttMs: 10, actualMbps: 9, at: Double(second)))
        }
        XCTAssertEqual(controller.observe(rttMs: 10, actualMbps: 9, at: 10), 12)
        XCTAssertEqual(controller.lastChangeReason, "recovery")
    }

    func testUserMaximumRemainsCeiling() {
        var controller = WirelessBitrateController(maximumMbps: 12)
        XCTAssertEqual(controller.currentMbps, 12)
        for second in 1...10 {
            XCTAssertNil(controller.observe(rttMs: 8, actualMbps: 12, at: Double(second)))
        }
        XCTAssertEqual(controller.currentMbps, 12)
    }

    func testSevereCongestionDropsTo4Mbps() {
        var controller = WirelessBitrateController(maximumMbps: 60)
        XCTAssertEqual(controller.observe(rttMs: 150, actualMbps: 16, at: 1.0), 10)
        XCTAssertNil(controller.observe(rttMs: 150, actualMbps: 10, at: 2.1))
        XCTAssertEqual(controller.observe(rttMs: 150, actualMbps: 10, at: 3.2), 6)
        XCTAssertEqual(controller.observe(rttMs: 150, actualMbps: 6, at: 4.3), 4)
        XCTAssertNil(controller.observe(rttMs: 150, actualMbps: 4, at: 5.4))
        XCTAssertEqual(controller.currentMbps, 4)
    }

    func testExtremeCongestionDropsTo2MbpsAndThrottlesFpsTo30() {
        var controller = WirelessBitrateController(maximumMbps: 60)
        XCTAssertEqual(controller.recommendedMaxFps(baseFps: 60), 60)

        XCTAssertEqual(controller.observe(rttMs: 320, actualMbps: 16, at: 1.0), 8)
        XCTAssertEqual(controller.lastChangeReason, "rtt_extreme_congestion")
        XCTAssertEqual(controller.recommendedMaxFps(baseFps: 60), 60)

        XCTAssertEqual(controller.observe(rttMs: 400, actualMbps: 8, at: 2.1), 4)
        XCTAssertEqual(controller.recommendedMaxFps(baseFps: 60), 30)

        XCTAssertEqual(controller.observe(rttMs: 500, actualMbps: 4, at: 3.2), 2)
        XCTAssertEqual(controller.recommendedMaxFps(baseFps: 60), 30)

        XCTAssertNil(controller.observe(rttMs: 600, actualMbps: 2, at: 4.3))
        XCTAssertEqual(controller.currentMbps, 2)
    }
}
