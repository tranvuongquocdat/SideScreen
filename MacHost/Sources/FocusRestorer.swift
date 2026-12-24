import AppKit
import ApplicationServices

/// Hands keyboard focus back to the window that had it before a tablet touch.
///
/// A tap is injected as a real mouse click, so macOS activates whatever is under
/// it. This remembers the focused window on touch-down and refocuses it after the
/// touch. Main thread only; needs the Accessibility permission touch already needs.
final class FocusRestorer {
    struct Focus {
        let app: NSRunningApplication
        /// nil when the app exposes no focused window (many games, bare Finder).
        let window: AXUIElement?
        /// Whether `window` is on the tablet's display; nil when unknown.
        let onTablet: Bool?
    }

    /// Long enough for a second tap to arrive (refocusing between two taps would
    /// break the double click) and for the clicked app to finish activating.
    static let restoreDelay = TimeInterval(GestureThresholds.doubleTapMaxTime) / 1_000_000_000
    private static let menuPollInterval: TimeInterval = 0.2
    /// Give up after this long, in case some overlay permanently sits at menu level.
    private static let menuWaitLimit: TimeInterval = 30
    /// Keeps an unresponsive app from stalling touch handling.
    private static let axTimeout: Float = 0.1

    private var home: Focus?
    private var pending: DispatchWorkItem?
    private var menuWaitDeadline = Date.distantPast

    // MARK: - Touch lifecycle

    func touchBegan(tabletBounds: CGRect) {
        pending?.cancel()
        pending = nil

        guard let current = Self.currentFocus(tabletBounds: tabletBounds) else { return }
        if Self.shouldReplaceHome(hasHome: home != nil, currentOnTablet: current.onTablet) {
            // Focus already on the tablet is where the user is typing; a touch
            // there should behave like a normal click.
            home = current.onTablet == true ? nil : current
        }
    }

    func touchEnded(tabletBounds: CGRect) {
        guard home != nil else { return }
        menuWaitDeadline = Date().addingTimeInterval(Self.menuWaitLimit)
        schedule(after: Self.restoreDelay, tabletBounds: tabletBounds)
    }

    func cancel() {
        pending?.cancel()
        pending = nil
        home = nil
    }

    private func schedule(after delay: TimeInterval, tabletBounds: CGRect) {
        pending?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.restore(tabletBounds: tabletBounds) }
        pending = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    private func restore(tabletBounds: CGRect) {
        pending = nil
        // Changing focus closes an open menu, so wait until the user is done with it.
        if Self.isMenuOpen() {
            guard Date() < menuWaitDeadline else {
                home = nil
                return
            }
            schedule(after: Self.menuPollInterval, tabletBounds: tabletBounds)
            return
        }
        guard let target = home else { return }
        home = nil

        let current = Self.currentFocus(tabletBounds: tabletBounds)
        guard !target.app.isTerminated,
              Self.shouldRestore(
                currentOnTablet: current?.onTablet,
                sameApp: current?.app.processIdentifier == target.app.processIdentifier)
        else { return }
        Self.focus(target)
    }

    // MARK: - Decisions

    /// While focus still sits on the tablet from an earlier touch, the remembered
    /// window stays the one to return to.
    static func shouldReplaceHome(hasHome: Bool, currentOnTablet: Bool?) -> Bool {
        !hasHome || currentOnTablet == false
    }

    /// Focus known to be off the tablet means the touch did not take it, or the
    /// user has since picked another window; both are left alone.
    static func shouldRestore(currentOnTablet: Bool?, sameApp: Bool) -> Bool {
        switch currentOnTablet {
        case .some(let onTablet): return onTablet
        case .none: return !sameApp
        }
    }

    /// A window belongs to the display holding its centre.
    static func isOnTablet(windowFrame: CGRect, tabletBounds: CGRect) -> Bool {
        tabletBounds.contains(CGPoint(x: windowFrame.midX, y: windowFrame.midY))
    }

    // MARK: - System access

    private static func currentFocus(tabletBounds: CGRect) -> Focus? {
        guard let app = NSWorkspace.shared.frontmostApplication else { return nil }
        // Never message our own process over Accessibility from the main thread.
        guard app.processIdentifier != ProcessInfo.processInfo.processIdentifier else {
            return Focus(app: app, window: nil, onTablet: nil)
        }
        let element = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(element, axTimeout)
        guard let value = copyAttribute(element, kAXFocusedWindowAttribute),
              CFGetTypeID(value) == AXUIElementGetTypeID() else {
            return Focus(app: app, window: nil, onTablet: nil)
        }
        let window = value as! AXUIElement
        AXUIElementSetMessagingTimeout(window, axTimeout)
        let onTablet = frame(of: window).map { isOnTablet(windowFrame: $0, tabletBounds: tabletBounds) }
        return Focus(app: app, window: window, onTablet: onTablet)
    }

    private static func focus(_ target: Focus) {
        guard target.app.processIdentifier != ProcessInfo.processInfo.processIdentifier else {
            NSApp.activate(ignoringOtherApps: true)
            return
        }
        // Pick the window first so an app with windows on both displays does not
        // come forward with the tablet one.
        if let window = target.window {
            AXUIElementSetAttributeValue(window, kAXMainAttribute as CFString, kCFBooleanTrue)
            AXUIElementPerformAction(window, kAXRaiseAction as CFString)
        }
        // macOS 14+ may ignore activate() from an app that is not active itself;
        // the Accessibility attribute is honoured.
        let element = AXUIElementCreateApplication(target.app.processIdentifier)
        AXUIElementSetMessagingTimeout(element, axTimeout)
        if AXUIElementSetAttributeValue(element, kAXFrontmostAttribute as CFString, kCFBooleanTrue) != .success {
            target.app.activate(options: [])
        }
    }

    private static func isMenuOpen() -> Bool {
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        guard let windows = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else {
            return false
        }
        let menuLevel = Int(CGWindowLevelForKey(.popUpMenuWindow))
        return windows.contains { ($0[kCGWindowLayer as String] as? Int) == menuLevel }
    }

    private static func frame(of window: AXUIElement) -> CGRect? {
        guard let position = copyAttribute(window, kAXPositionAttribute),
              let size = copyAttribute(window, kAXSizeAttribute),
              CFGetTypeID(position) == AXValueGetTypeID(),
              CFGetTypeID(size) == AXValueGetTypeID() else { return nil }
        var origin = CGPoint.zero
        var extent = CGSize.zero
        guard AXValueGetValue(position as! AXValue, .cgPoint, &origin),
              AXValueGetValue(size as! AXValue, .cgSize, &extent) else { return nil }
        return CGRect(origin: origin, size: extent)
    }

    private static func copyAttribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
        return value
    }
}
