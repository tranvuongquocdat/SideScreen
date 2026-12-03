import Foundation

/// Adaptive bitrate controller for wireless sessions.
/// Keeps video throughput below the point where TCP send queues build up,
/// stepping down quickly under congestion and recovering gradually once clear.
struct WirelessBitrateController {
    private(set) var currentMbps: Int
    private(set) var maximumMbps: Int
    private(set) var lastChangeReason: String?
    private var lowRttSamples = 0
    private var highRttSamples = 0
    private var moderateRttSamples = 0
    private var severeCongestionSamples = 0
    private var lastChangeTime: TimeInterval = -.infinity

    init(maximumMbps: Int) {
        self.maximumMbps = max(2, maximumMbps)
        currentMbps = min(self.maximumMbps, 16)
    }

    mutating func setMaximum(_ maximumMbps: Int) -> Int? {
        self.maximumMbps = max(2, maximumMbps)
        guard currentMbps > self.maximumMbps else { return nil }
        currentMbps = self.maximumMbps
        lowRttSamples = 0
        highRttSamples = 0
        moderateRttSamples = 0
        severeCongestionSamples = 0
        lastChangeReason = "user_max"
        return currentMbps
    }

    /// Recommends a capture frame-rate ceiling for the current wireless condition.
    /// Under sustained poor Wi-Fi (<= 4 Mbps), capping capture to 30 FPS doubles bits
    /// per frame and halves TCP queue pressure without disconnecting the stream.
    func recommendedMaxFps(baseFps: Int) -> Int {
        if currentMbps <= 4 {
            return min(baseFps, 30)
        }
        return baseFps
    }

    mutating func observe(rttMs: Int, actualMbps: Double, at time: TimeInterval) -> Int? {
        guard rttMs > 0, rttMs < 5000 else { return nil }
        let extremeFloor = min(2, maximumMbps)
        let minFloor = max(3, min(4, maximumMbps))
        let standardFloor = min(10, maximumMbps)
        let effectiveFloor = severeCongestionSamples >= 2 ? minFloor : standardFloor
        let reason: String

        if rttMs >= 250 {
            lowRttSamples = 0
            highRttSamples = 0
            moderateRttSamples = 0
            guard time - lastChangeTime >= 1 else { return nil }
            severeCongestionSamples = max(severeCongestionSamples + 1, 2)
            let next = max(extremeFloor, currentMbps / 2)
            guard next < currentMbps else { return nil }
            currentMbps = next
            reason = "rtt_extreme_congestion"
        } else if rttMs >= 120 {
            lowRttSamples = 0
            highRttSamples = 0
            moderateRttSamples = 0
            guard time - lastChangeTime >= 1 else { return nil }

            let targetFloor: Int
            if currentMbps <= standardFloor {
                severeCongestionSamples += 1
                targetFloor = severeCongestionSamples >= 2 ? minFloor : standardFloor
            } else {
                severeCongestionSamples = 0
                targetFloor = standardFloor
            }

            let next = max(targetFloor, currentMbps * 2 / 3)
            guard next < currentMbps else { return nil }
            currentMbps = next
            reason = currentMbps < standardFloor ? "rtt_severe_congestion" : "rtt_120"
        } else if rttMs >= 60 {
            lowRttSamples = 0
            moderateRttSamples = 0
            highRttSamples += 1
            guard highRttSamples >= 2, time - lastChangeTime >= 2 else { return nil }
            let next = max(effectiveFloor, currentMbps * 3 / 4)
            guard next < currentMbps else { return nil }
            currentMbps = next
            highRttSamples = 0
            reason = "rtt_60"
        } else if rttMs >= 35 {
            lowRttSamples = 0
            highRttSamples = 0
            moderateRttSamples += 1
            guard moderateRttSamples >= 3, time - lastChangeTime >= 3 else { return nil }
            let next = max(effectiveFloor, currentMbps - 3)
            guard next < currentMbps else { return nil }
            currentMbps = next
            moderateRttSamples = 0
            reason = "rtt_35"
        } else if rttMs < 18 {
            highRttSamples = 0
            moderateRttSamples = 0
            severeCongestionSamples = 0
            guard actualMbps >= Double(currentMbps) * 0.65 else {
                lowRttSamples = 0
                return nil
            }
            lowRttSamples += 1
            guard lowRttSamples >= 8, time - lastChangeTime >= 8,
                  currentMbps < maximumMbps else { return nil }
            currentMbps = min(maximumMbps, currentMbps + 2)
            lowRttSamples = 0
            reason = "recovery"
        } else {
            lowRttSamples = 0
            highRttSamples = 0
            moderateRttSamples = 0
            return nil
        }
        lastChangeTime = time
        lastChangeReason = reason
        return currentMbps
    }
}
