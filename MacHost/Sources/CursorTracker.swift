import AppKit
import CoreGraphics

/// Streams the Mac cursor to a client that draws it itself (wire types 20/21),
/// so the pointer on the tablet skips capture → encode → decode entirely and
/// only pays for the USB hop and one display refresh.
///
/// Position is polled at 500 Hz off the main thread (CGEvent location is
/// thread-safe and costs microseconds); only changes are sent. The cursor
/// image is polled at 30 Hz on the main thread (NSCursor is AppKit) and sent
/// as PNG only when it changes.
final class CursorTracker {
    private weak var server: StreamingServer?
    private let queue = DispatchQueue(label: "cursorTracker", qos: .userInteractive)
    private var positionTimer: DispatchSourceTimer?
    private var imageTimer: Timer?
    private var keyMonitor: Any?

    // Queue-confined
    private var displayID: CGDirectDisplayID = 0
    private var lastX: UInt16 = .max
    private var lastY: UInt16 = .max
    private var lastVisible: Bool?
    /// macOS hides the pointer while you type until the mouse moves; mirror that.
    private var hiddenByTyping = false

    // Main-thread confined
    private var mainDisplayID: CGDirectDisplayID = 0
    private var lastPNG: Data?

    private static let positionIntervalNs = 2_000_000 // 500 Hz
    private static let imageInterval: TimeInterval = 1.0 / 30.0
    private static let imageScale: CGFloat = 2 // Retina-sharp on the tablet

    /// Start (or restart) streaming the cursor for `displayID` to `server`.
    /// Main thread only.
    func start(server: StreamingServer, displayID: CGDirectDisplayID) {
        stop()
        self.server = server
        mainDisplayID = displayID
        lastPNG = nil

        queue.async { [weak self] in
            guard let self else { return }
            self.displayID = displayID
            self.lastX = .max
            self.lastY = .max
            self.lastVisible = nil
            self.hiddenByTyping = false
        }

        // Global key monitors need Accessibility, which touch input already requires.
        // Shortcuts (⌘/⌃) do not hide the pointer on macOS either.
        keyMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard event.modifierFlags.isDisjoint(with: [.command, .control]) else { return }
            self?.queue.async { self?.hiddenByTyping = true }
        }

        let timer = DispatchSource.makeTimerSource(flags: .strict, queue: queue)
        timer.schedule(
            deadline: .now(),
            repeating: .nanoseconds(Self.positionIntervalNs),
            leeway: .microseconds(250)
        )
        timer.setEventHandler { [weak self] in self?.pollPosition() }
        timer.resume()
        positionTimer = timer

        let imageTimer = Timer(timeInterval: Self.imageInterval, repeats: true) { [weak self] _ in
            self?.pollImage()
        }
        RunLoop.main.add(imageTimer, forMode: .common)
        self.imageTimer = imageTimer
        pollImage()
        debugLog("Cursor tracker started for display \(displayID)")
    }

    /// The virtual display was rebuilt under a connected client. Main thread only.
    func updateDisplay(_ displayID: CGDirectDisplayID) {
        guard positionTimer != nil else { return }
        mainDisplayID = displayID
        lastPNG = nil // sizes are relative to the display: resend
        queue.async { [weak self] in
            self?.displayID = displayID
            self?.lastVisible = nil
        }
    }

    /// Main thread only.
    func stop() {
        guard positionTimer != nil || imageTimer != nil else { return }
        positionTimer?.cancel()
        positionTimer = nil
        imageTimer?.invalidate()
        imageTimer = nil
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        keyMonitor = nil
        debugLog("Cursor tracker stopped")
    }

    // MARK: - Position (tracker queue)

    private func pollPosition() {
        guard displayID != 0, let server, let location = CGEvent(source: nil)?.location else { return }
        let bounds = CGDisplayBounds(displayID)
        guard bounds.width > 0, bounds.height > 0 else { return }

        let inside = location.x >= bounds.minX && location.x < bounds.maxX
            && location.y >= bounds.minY && location.y < bounds.maxY
        let x = Self.fraction(location.x - bounds.minX, of: bounds.width)
        let y = Self.fraction(location.y - bounds.minY, of: bounds.height)

        if hiddenByTyping, lastVisible != nil, x != lastX || y != lastY {
            hiddenByTyping = false
        }
        let visible = inside && !hiddenByTyping

        if visible {
            guard lastVisible != true || x != lastX || y != lastY else { return }
        } else {
            guard lastVisible != false else { return }
        }
        lastVisible = visible
        lastX = x
        lastY = y
        server.sendCursorPosition(x: x, y: y, visible: visible)
    }

    private static func fraction(_ value: CGFloat, of total: CGFloat) -> UInt16 {
        let f = (value / total * 65535).rounded()
        return UInt16(clamping: Int(max(0, min(65535, f))))
    }

    // MARK: - Image (main thread)

    private func pollImage() {
        guard mainDisplayID != 0, let server, let cursor = NSCursor.currentSystem else { return }
        let image = cursor.image
        let size = image.size
        guard size.width > 0, size.height > 0 else { return }

        let pixelsWide = Int((size.width * Self.imageScale).rounded(.up))
        let pixelsHigh = Int((size.height * Self.imageScale).rounded(.up))
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: pixelsWide,
            pixelsHigh: pixelsHigh,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else { return }
        rep.size = size

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        image.draw(in: NSRect(origin: .zero, size: size))
        NSGraphicsContext.restoreGraphicsState()

        guard let png = rep.representation(using: .png, properties: [:]) else { return }
        guard png != lastPNG else { return }
        lastPNG = png

        let bounds = CGDisplayBounds(mainDisplayID)
        guard bounds.width > 0, bounds.height > 0 else { return }
        let hotSpot = cursor.hotSpot // points, top-left origin
        server.sendCursorImage(
            png: png,
            width: Self.fraction(size.width, of: bounds.width),
            height: Self.fraction(size.height, of: bounds.height),
            hotX: Self.fraction(hotSpot.x, of: size.width),
            hotY: Self.fraction(hotSpot.y, of: size.height)
        )
    }
}
