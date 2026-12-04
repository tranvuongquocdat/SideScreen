import AppKit

/// Tracks whether anyone can be looking at the Mac: idle while the session is
/// locked, the screen saver runs, or the displays sleep. The tablet uses this
/// to go dark, so a static lock screen never sits on its AMOLED panel for hours.
final class HostActivityMonitor {
    private(set) var isIdle = false
    /// Main thread; called only when `isIdle` changes.
    var onChange: ((Bool) -> Void)?

    private var locked = false
    private var screenSaver = false
    private var displaysAsleep = false
    private var tokens: [(NotificationCenter, NSObjectProtocol)] = []

    func start() {
        guard tokens.isEmpty else { return }
        let distributed = DistributedNotificationCenter.default()
        let workspace = NSWorkspace.shared.notificationCenter
        observe(distributed, "com.apple.screenIsLocked") { $0.locked = true }
        observe(distributed, "com.apple.screenIsUnlocked") { $0.locked = false }
        observe(distributed, "com.apple.screensaver.didstart") { $0.screenSaver = true }
        observe(distributed, "com.apple.screensaver.didstop") { $0.screenSaver = false }
        observe(workspace, NSWorkspace.screensDidSleepNotification.rawValue) { $0.displaysAsleep = true }
        observe(workspace, NSWorkspace.screensDidWakeNotification.rawValue) { $0.displaysAsleep = false }
    }

    private func observe(_ center: NotificationCenter, _ name: String, _ update: @escaping (HostActivityMonitor) -> Void) {
        let token = center.addObserver(forName: Notification.Name(name), object: nil, queue: .main) { [weak self] _ in
            guard let self else { return }
            update(self)
            self.reevaluate(after: name)
        }
        tokens.append((center, token))
    }

    private func reevaluate(after event: String) {
        let idle = locked || screenSaver || displaysAsleep
        guard idle != isIdle else { return }
        isIdle = idle
        debugLog("Host \(idle ? "idle" : "active") (\(event))")
        onChange?(idle)
    }

    deinit {
        for (center, token) in tokens { center.removeObserver(token) }
    }
}
