import Cocoa
import SwiftUI

// MARK: - Frosted GroupBox Component

struct FrostedGroupBox<Content: View, Trailing: View>: View {
    let title: String
    var icon: String?
    @ViewBuilder let content: Content
    @ViewBuilder let trailing: Trailing

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                if let icon = icon {
                    Image(systemName: icon)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.accentColor)
                }
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                Spacer()
                trailing
            }
            content
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(.ultraThinMaterial)
        }
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        }
    }
}

extension FrostedGroupBox where Trailing == EmptyView {
    init(title: String, icon: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.icon = icon
        self.content = content()
        self.trailing = EmptyView()
    }
}

// MARK: - Visual Effect Blur

struct VisualEffectBlur: NSViewRepresentable {
    var material: NSVisualEffectView.Material
    var blendingMode: NSVisualEffectView.BlendingMode
    var state: NSVisualEffectView.State = .active

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = state
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
        nsView.state = state
    }
}

// MARK: - Settings View

/// The pages of the settings window, in sidebar order.
enum SettingsPane: String, CaseIterable, Identifiable {
    case overview, display, audio, connection, general, about

    var id: String { rawValue }

    var title: String {
        switch self {
        case .overview: return "Overview"
        case .display: return "Display"
        case .audio: return "Audio"
        case .connection: return "Connection"
        case .general: return "General"
        case .about: return "About"
        }
    }

    var icon: String {
        switch self {
        case .overview: return "house"
        case .display: return "display"
        case .audio: return "speaker.wave.2"
        case .connection: return "network"
        case .general: return "gearshape"
        case .about: return "info.circle"
        }
    }
}

struct SettingsView: View {
    @ObservedObject var settings: DisplaySettings
    @ObservedObject var updater = AppUpdater.shared
    @State private var pane: SettingsPane = .overview
    @State private var showResetConfirmation = false
    @State private var headerHovered = false
    // Plain strings for the custom resolution fields: TextField(value:format:)
    // only commits on Return/focus-loss, so clicking Apply read stale values,
    // and .number formatting injected locale grouping separators ("1,200").
    @State private var customWidthText = ""
    @State private var customHeightText = ""
    @State private var daemonEnabled = false

    private var customWidthValue: Int? { Int(customWidthText.trimmingCharacters(in: .whitespaces)) }
    private var customHeightValue: Int? { Int(customHeightText.trimmingCharacters(in: .whitespaces)) }
    private var customResolutionValid: Bool {
        guard let w = customWidthValue, let h = customHeightValue else { return false }
        return DisplaySettings.isValidCustomResolution(width: w, height: h)
    }

    static let sidebarWidth: CGFloat = 236
    /// The width of the old single-column window, so every box lays out
    /// exactly as it always has.
    static let contentWidth: CGFloat = 480
    static let windowHeight: CGFloat = 768
    /// The size the window opens at; also its narrowest. The content column
    /// may grow to `maxContentWidth` when the window is dragged wider.
    static var windowSize: NSSize { NSSize(width: sidebarWidth + 1 + contentWidth, height: windowHeight) }
    static let maxContentWidth: CGFloat = 700
    static let minWindowHeight: CGFloat = 520
    static var minWindowSize: NSSize { NSSize(width: windowSize.width, height: minWindowHeight) }
    static var maxWindowSize: NSSize { NSSize(width: sidebarWidth + 1 + maxContentWidth, height: 1100) }

    var body: some View {
        ZStack {
            VisualEffectBlur(material: .sidebar, blendingMode: .behindWindow)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                // Top band: who we are on the left, the page's name on the
                // right. (The connection is chosen on the Display page.)
                HStack(spacing: 0) {
                    sidebarHeader
                        .frame(width: Self.sidebarWidth)

                    Rectangle()
                        .fill(Color.primary.opacity(0.06))
                        .frame(width: 1)

                    HStack(spacing: 10) {
                        Image(systemName: pane.icon)
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(.accentColor)
                            .frame(width: 26)
                        Text(pane.title)
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 20)
                    .frame(minWidth: Self.contentWidth, maxWidth: .infinity)
                }
                .fixedSize(horizontal: false, vertical: true)
                .background(.ultraThinMaterial)

                Rectangle()
                    .fill(Color.primary.opacity(0.06))
                    .frame(height: 1)

                HStack(spacing: 0) {
                    sidebar
                        .frame(width: Self.sidebarWidth)

                    Rectangle()
                        .fill(Color.primary.opacity(0.06))
                        .frame(width: 1)

                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            paneContent
                        }
                        .padding(20)
                    }
                    .frame(minWidth: Self.contentWidth, maxWidth: .infinity)
                    // A fresh scroll position for every page.
                    .id(pane)
                }
            }

            // Resize grip: the window can be dragged bigger, say so.
            ResizeGrip()
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                .padding(5)
                .allowsHitTesting(false)
        }
        .frame(minWidth: Self.windowSize.width, maxWidth: Self.maxWindowSize.width,
               minHeight: Self.minWindowHeight, maxHeight: Self.maxWindowSize.height)
    }

    private func select(_ item: SettingsPane) {
        // No animation: a page is several frosted boxes, and animating the
        // swap re-lays them out on every frame.
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { pane = item }
    }

    // MARK: - Top band and sidebar

    private var sidebarHeader: some View {
        // App identity: logo, name, version, slogan. Clicking it opens About.
        Button(action: { select(.about) }) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) {
                    Image(nsImage: NSApp.applicationIconImage)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 48, height: 48)
                        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                        .shadow(color: Color.black.opacity(0.25), radius: 8, y: 4)
                        .scaleEffect(headerHovered ? 1.05 : 1)
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text("Side Screen")
                                .font(.system(size: 17, weight: .bold, design: .rounded))
                                .fixedSize()
                            FreeBadge()
                        }
                        Text("v\(AppInfo.version)")
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundColor(.secondary)
                    }
                    Spacer(minLength: 0)
                }
                Text("Turn your tablet into a second display")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("About Side Screen")
        .animation(.spring(response: 0.3), value: headerHovered)
        .onHover { headerHovered = $0 }
        .padding(.horizontal, 16)
        .padding(.top, 14)
        .padding(.bottom, 16)
    }

    private var sidebar: some View {
        VStack(spacing: 0) {
            VStack(spacing: 3) {
                ForEach(SettingsPane.allCases) { item in
                    if item == .general {
                        Rectangle()
                            .fill(Color.primary.opacity(0.06))
                            .frame(height: 1)
                            .padding(.vertical, 6)
                            .padding(.horizontal, 6)
                    }
                    SidebarItem(pane: item, isSelected: pane == item) { select(item) }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 12)

            Spacer(minLength: 0)

            // Footer: Start/Stop and the running capsule.
            VStack(spacing: 0) {
                Rectangle()
                    .fill(Color.primary.opacity(0.06))
                    .frame(height: 1)

                VStack(spacing: 10) {
                    if settings.isRunning {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(Color.green)
                                .frame(width: 8, height: 8)
                                .overlay {
                                    Circle()
                                        .stroke(Color.green.opacity(0.3), lineWidth: 2)
                                        .scaleEffect(1.5)
                                }
                            Text("Running on port " + String(settings.port))
                                .font(.system(size: 12))
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background {
                            Capsule().fill(.ultraThinMaterial)
                                .overlay {
                                    Capsule().strokeBorder(Color.green.opacity(0.2), lineWidth: 1)
                                }
                        }
                        .transition(.scale.combined(with: .opacity))
                    }

                    Button(action: {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                            settings.toggleServer()
                        }
                    }) {
                        HStack(spacing: 6) {
                            Image(systemName: settings.isRunning ? "stop.fill" : "play.fill")
                                .font(.system(size: 12))
                            Text(settings.isRunning ? "Stop" : "Start")
                                .font(.system(size: 13, weight: .medium))
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(settings.isRunning ? .red : .accentColor)
                    .controlSize(.large)
                    .disabled(!settings.hasScreenRecordingPermission)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
            }
        }
        .background(.ultraThinMaterial)
    }

    // MARK: - Pages

    @ViewBuilder
    private var paneContent: some View {
        switch pane {
        case .overview: overviewPane
        case .display: displayPane
        case .audio: audioPane
        case .connection: connectionPane
        case .general: generalPane
        case .about: AboutContent(updater: updater)
        }
    }

    @ViewBuilder
    private var overviewPane: some View {
        // Status
        FrostedGroupBox(title: "Status", icon: "checkmark.circle") {
            VStack(alignment: .leading, spacing: 12) {
                StatusRow(title: "Virtual Display",
                          status: settings.displayCreated ? "Active" : "Inactive",
                          color: settings.displayCreated ? .green : .secondary,
                          hint: "The macOS virtual display we render into. Created when you click Start; the tablet streams its pixels.")
                StatusRow(title: "Client Connected",
                          status: settings.clientConnected ? "Yes" : "No",
                          color: settings.clientConnected ? .green : .secondary,
                          hint: "Whether the Android client app currently has an active stream session.")
                StatusRow(
                    title: ProcessInfo.processInfo.operatingSystemVersion.majorVersion >= 26 ? "Screen & System Audio" : "Screen Recording",
                    status: settings.hasScreenRecordingPermission ? "Granted" : "Required",
                    color: settings.hasScreenRecordingPermission ? .green : .red,
                    hint: "macOS privacy permission required to capture the virtual display. Grant in System Settings → Privacy & Security → Screen Recording."
                )
                StatusRow(title: "Accessibility",
                          status: settings.hasAccessibilityPermission ? "Granted" : "Optional",
                          color: settings.hasAccessibilityPermission ? .green : .orange,
                          hint: "Optional permission. Required only if you want touch/tap input from the tablet to control the Mac. Streaming works without it.")
                if settings.isRunning {
                    StatusRow(title: "Capture Method",
                              status: settings.captureMethod,
                              color: settings.captureMethod.contains("fallback") ? .orange : .green,
                              hint: "Which macOS API is currently capturing the virtual display. SCStream is the modern path; CGDisplayStream fallback activates if SCStream fails (e.g. on certain virtual display configs).")
                }

                // Mode-aware contextual rows
                Divider().padding(.vertical, 4)
                if settings.connectionMode == .usb {
                    StatusRow(title: "ADB installed",
                              status: settings.adbInstalled ? "Installed" : "Missing",
                              color: settings.adbInstalled ? .green : .red,
                              hint: "USB mode tunnels the TCP stream through the cable using `adb reverse`. Requires the `adb` command on the Mac. Searched paths: Homebrew, /usr/local/bin, ~/Library/Android/sdk/platform-tools, and PATH (`which adb`).")
                    if !settings.adbInstalled {
                        Text("brew install android-platform-tools")
                            .font(.system(size: 10, design: .monospaced))
                            .padding(6)
                            .background(Color.black.opacity(0.08))
                            .cornerRadius(4)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .textSelection(.enabled)
                    }
                    StatusRow(title: "ADB reverse",
                              status: settings.adbReverseConfigured ? "OK" : "Pending",
                              color: settings.adbReverseConfigured ? .green : .orange,
                              hint: "Whether `adb reverse tcp:\(settings.port) tcp:\(settings.port)` is currently configured. The Mac app sets this up automatically when you click Start. Goes green within ~2 seconds after the tablet is plugged in and authorized.")
                    StatusRow(title: "USB device",
                              status: settings.usbDeviceConnected ? "Detected" : "Not detected",
                              color: settings.usbDeviceConnected ? .green : .red,
                              hint: "An Android device authorized for ADB and visible to your Mac. Plug in via USB-C and tap Allow on the device's USB debugging prompt.")
                } else {
                    StatusRow(title: "WiFi",
                              status: settings.wifiConnected ? "Connected" : "Disconnected",
                              color: settings.wifiConnected ? .green : .red,
                              hint: "Whether the Mac currently has a working internet route. Wireless mode requires the Mac to be on a WiFi (or Ethernet) network — the same network the tablet is on.")
                    StatusRow(title: "Listening on",
                              status: settings.listeningAddress.map { "\($0):\(settings.port)" } ?? "—",
                              color: settings.listeningAddress != nil ? .green : .secondary,
                              hint: "The LAN address the tablet must reach. The QR code embeds this exact host:port — if it changes (e.g. you switch WiFi), re-scan the new QR on the tablet.")
                }

                if !settings.hasScreenRecordingPermission {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 6) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundColor(.orange)
                            Text(ProcessInfo.processInfo.operatingSystemVersion.majorVersion >= 26 ? "Screen & System Audio Recording Required" : "Screen Recording Required")
                                .font(.system(size: 12, weight: .medium))
                        }
                        Text(ProcessInfo.processInfo.operatingSystemVersion.majorVersion >= 26
                            ? "Required to capture the virtual display. Go to System Settings > Privacy & Security > Screen & System Audio Recording."
                            : "Required to capture the virtual display.")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                        Button(action: {
                            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!)
                        }) {
                            HStack {
                                Image(systemName: "gear")
                                Text("Open System Settings")
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                    }
                    .padding(10)
                    .background(Color.orange.opacity(0.1))
                    .cornerRadius(8)
                }

                if !settings.displaysHaveSeparateSpaces {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 6) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundColor(.orange)
                            Text("Tablet goes black in fullscreen apps")
                                .font(.system(size: 12, weight: .medium))
                        }
                        Text("\"Displays have separate Spaces\" is turned off, so macOS blanks every other display — including the tablet — whenever an app enters fullscreen. Turn it on in System Settings → Desktop & Dock → Mission Control, then log out and back in.")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Button(action: {
                            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Desktop-Settings.extension")!)
                        }) {
                            HStack {
                                Image(systemName: "gear")
                                Text("Open System Settings")
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                    }
                    .padding(10)
                    .background(Color.orange.opacity(0.1))
                    .cornerRadius(8)
                }

                if !settings.hasAccessibilityPermission {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 6) {
                            Image(systemName: "hand.tap.fill")
                                .foregroundColor(.blue)
                            Text("Enable Touch Control")
                                .font(.system(size: 12, weight: .medium))
                        }
                        Text("Control your Mac from your tablet.")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                        Button(action: {
                            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
                        }) {
                            HStack {
                                Image(systemName: "gear")
                                Text("Open Settings")
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                    }
                    .padding(10)
                    .background(Color.blue.opacity(0.08))
                    .cornerRadius(8)
                }
            }
        }

        // Performance (when connected)
        if settings.clientConnected {
            FrostedGroupBox(title: "Performance", icon: "speedometer") {
                HStack {
                    VStack(alignment: .leading) {
                        Text("FPS")
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                        Text(String(format: "%.1f", settings.currentFPS))
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(.green)
                    }
                    Spacer()
                    VStack(alignment: .leading) {
                        Text("Bitrate")
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                        Text(String(format: "%.1f Mbps", settings.currentBitrate))
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(.accentColor)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var displayPane: some View {
        FrostedGroupBox(title: "Display Configuration", icon: "display") {
            VStack(alignment: .leading, spacing: 16) {
                // Number of displays: more than one is part of Side Screen
                // Pro. Shown, not selectable.
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Number of displays")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                        ProBadge()
                        Spacer()
                        // The system segmented control, stretched; 2 and 3
                        // are there to be seen, not chosen.
                        WideSegmentedControl(labels: ["1", "2", "3"], selectedIndex: .constant(0), enabledCount: 1)
                            .frame(width: 200, height: 24)
                            .help("Two or three tablets at once are part of SideScreen Pro")
                    }
                    Text("One tablet, one display. Two or three tablets at once, each as its own display, are part of SideScreen Pro.")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                // The display and the connection it takes.
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Circle()
                            .fill(settings.clientConnected ? Color.green : Color.secondary.opacity(0.3))
                            .frame(width: 6, height: 6)
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Side Screen")
                                .font(.system(size: 11, weight: .medium))
                            Text(settings.clientConnected
                                 ? "Streaming to a tablet"
                                 : (settings.isRunning ? "Waiting for a tablet" : "Not running"))
                                .font(.system(size: 9))
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                        ConnectionModePicker(selection: settings.connectionMode) { settings.connectionMode = $0 }
                            .help("How the tablet connects: by cable, or over Wi‑Fi")
                        // Keeping a display for one particular tablet is part
                        // of SideScreen Pro. Shown, not selectable.
                        Picker("", selection: .constant("")) {
                            Text("Automatic").tag("")
                        }
                        .pickerStyle(.menu)
                        .labelsHidden()
                        .controlSize(.small)
                        .frame(width: 124)
                        .disabled(true)
                        .help("Any tablet may connect. Keeping a display for one particular tablet is part of SideScreen Pro.")
                    }
                    .frame(minHeight: 22)
                    .padding(.vertical, 4)
                    .padding(.horizontal, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 6)
                            .fill(Color.primary.opacity(0.04))
                    )
                    Text("The display takes one connection, USB or Wi‑Fi; changing it disconnects the tablet.")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary.opacity(0.7))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }

        // Display Configuration
        FrostedGroupBox(title: "Resolution & Orientation", icon: "slider.horizontal.3") {
            VStack(alignment: .leading, spacing: 16) {
                // Resolution
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Resolution")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                        Spacer()
                        Toggle("Show all", isOn: $settings.showAllResolutions)
                            .toggleStyle(.switch)
                            .controlSize(.mini)
                    }

                    ScrollView {
                        VStack(alignment: .leading, spacing: 0) {
                            if settings.showAllResolutions {
                                // Custom (Apply) values aren't in any preset group —
                                // surface them so the selection is visible in the list.
                                if !DisplaySettings.allResolutions.contains(settings.resolution) {
                                    HStack(spacing: 6) {
                                        Text("Custom")
                                            .font(.system(size: 11, weight: .semibold))
                                        Text("User defined")
                                            .font(.system(size: 10))
                                            .foregroundColor(.secondary)
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(Color.primary.opacity(0.03))

                                    ResolutionRow(resolution: settings.resolution, isSelected: true) {}
                                }
                                ForEach(DisplaySettings.resolutionGroups) { group in
                                    HStack(spacing: 6) {
                                        Text(group.name)
                                            .font(.system(size: 11, weight: .semibold))
                                        Text(group.ratio)
                                            .font(.system(size: 10))
                                            .foregroundColor(.secondary)
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(Color.primary.opacity(0.03))

                                    ForEach(group.resolutions, id: \.self) { res in
                                        ResolutionRow(resolution: res, isSelected: settings.resolution == res) {
                                            settings.resolution = res
                                        }
                                    }
                                }
                            } else {
                                ForEach(DisplaySettings.commonResolutions, id: \.self) { res in
                                    ResolutionRow(resolution: res, isSelected: settings.resolution == res) {
                                        settings.resolution = res
                                    }
                                }
                                // Current selection from the full list or a custom
                                // Apply — keep it visible in the compact list too.
                                if !DisplaySettings.commonResolutions.contains(settings.resolution) {
                                    ResolutionRow(resolution: settings.resolution, isSelected: true) {}
                                }
                            }
                        }
                    }
                    .frame(height: settings.showAllResolutions ? 180 : 140)
                    .background(.ultraThinMaterial)
                    .cornerRadius(8)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .strokeBorder(Color.primary.opacity(0.1), lineWidth: 1)
                    )

                    if settings.showAllResolutions {
                        HStack(spacing: 8) {
                            TextField("W", text: $customWidthText)
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 70)
                            Text("x")
                                .foregroundColor(.secondary)
                            TextField("H", text: $customHeightText)
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 70)
                            Button("Apply") {
                                guard customResolutionValid,
                                      let w = customWidthValue,
                                      let h = customHeightValue else { return }
                                settings.customWidth = w
                                settings.customHeight = h
                                settings.applyCustomResolution()
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .disabled(!customResolutionValid)
                        }
                        .onAppear {
                            customWidthText = String(settings.customWidth)
                            customHeightText = String(settings.customHeight)
                        }
                        if !customResolutionValid {
                            Text("Supported range: 640–7680 × 480–4320")
                                .font(.system(size: 10))
                                .foregroundColor(.orange)
                        }
                    }
                }

                // HiDPI (Retina)
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("HiDPI (Retina)")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                        Text("Renders at 2× resolution for sharper text. Increases bandwidth.")
                            .font(.system(size: 10))
                            .foregroundColor(.secondary.opacity(0.7))
                    }
                    Spacer()
                    Toggle("", isOn: $settings.hiDPI)
                        .toggleStyle(.switch)
                        .controlSize(.mini)
                        .disabled(settings.isRunning)
                }

                // Rotation
                VStack(alignment: .leading, spacing: 8) {
                    Text("Rotation")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)

                    HStack(spacing: 12) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 4)
                                .stroke(Color.accentColor.opacity(0.5), lineWidth: 1)
                                .frame(width: 80, height: 50)
                                .scaleEffect(x: settings.flipHorizontal ? -1 : 1, y: settings.flipVertical ? -1 : 1)
                                .rotationEffect(.degrees(Double(settings.rotation)))

                            Text(settings.rotation == 90 || settings.rotation == 270 ? "Portrait" : "Landscape")
                                .font(.system(size: 8))
                                .foregroundColor(.secondary)
                        }
                        .frame(width: 100, height: 80)

                        VStack(spacing: 6) {
                            HStack(spacing: 6) {
                                RotationButton(degrees: 270, label: "270", isSelected: settings.rotation == 270) {
                                    settings.rotation = 270
                                }
                                RotationButton(degrees: 0, label: "0", isSelected: settings.rotation == 0) {
                                    settings.rotation = 0
                                }
                                RotationButton(degrees: 90, label: "90", isSelected: settings.rotation == 90) {
                                    settings.rotation = 90
                                }
                            }
                            HStack(spacing: 6) {
                                Spacer()
                                RotationButton(degrees: 180, label: "180", isSelected: settings.rotation == 180) {
                                    settings.rotation = 180
                                }
                                Spacer()
                            }
                        }
                    }

                    if settings.rotation == 90 || settings.rotation == 270 {
                        Text("Display will be in portrait mode")
                            .font(.system(size: 10))
                            .foregroundColor(.accentColor)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Flip Horizontally")
                                    .font(.system(size: 11))
                                    .foregroundColor(.secondary)
                                Text("Mirror left and right")
                                    .font(.system(size: 10))
                                    .foregroundColor(.secondary.opacity(0.7))
                            }
                            Spacer()
                            Toggle("", isOn: $settings.flipHorizontal)
                                .toggleStyle(.switch)
                                .controlSize(.mini)
                        }

                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Flip Vertically")
                                    .font(.system(size: 11))
                                    .foregroundColor(.secondary)
                                Text("Mirror top and bottom")
                                    .font(.system(size: 10))
                                    .foregroundColor(.secondary.opacity(0.7))
                            }
                            Spacer()
                            Toggle("", isOn: $settings.flipVertical)
                                .toggleStyle(.switch)
                                .controlSize(.mini)
                        }
                    }
                    .padding(.top, 4)

                    HStack {
                        Spacer()
                        Button(action: {
                            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.displays?displayArrangement")!)
                        }) {
                            HStack(spacing: 4) {
                                Image(systemName: "rectangle.connected.to.line.below")
                                Text("Arrange Displays…")
                            }
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                    .padding(.top, 10)
                }

            }
        }

        // Refresh Rate (own block)
        FrostedGroupBox(title: "Refresh Rate", icon: "speedometer") {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Frame Rate")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                    Spacer()
                    Text("\(settings.refreshRate) Hz")
                        .font(.system(size: 11, weight: .medium))
                }

                HStack(spacing: 6) {
                    ForEach([30, 60, 90, 120], id: \.self) { rate in
                        BitrateButton(
                            label: "\(rate)",
                            value: rate,
                            currentValue: settings.refreshRate,
                            disabled: false
                        ) {
                            settings.refreshRate = rate
                        }
                    }
                }

                // Custom rate (issue #41): budget tablets can be
                // artifact-free below a preset but not at it —
                // let users find their panel's sweet spot.
                HStack(spacing: 8) {
                    Text("Custom")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                    Slider(
                        value: Binding(
                            get: { Double(settings.refreshRate) },
                            set: {
                                let rate = Int($0.rounded())
                                // Same-value stores still fire didSet +
                                // UserDefaults writes — skip them.
                                if rate != settings.refreshRate {
                                    settings.refreshRate = rate
                                }
                            }
                        ),
                        in: 15...120,
                        step: 1
                    )
                }

                if settings.refreshRate >= 90 {
                    Text("High refresh rate for smooth experience")
                        .font(.system(size: 10))
                        .foregroundColor(.green)
                } else if ![30, 60].contains(settings.refreshRate) {
                    Text("Custom rate — handy when a tablet shows artifacts above a certain FPS")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                }
            }
        }

        // Streaming Settings
        FrostedGroupBox(title: "Streaming Settings", icon: "antenna.radiowaves.left.and.right") {
            VStack(alignment: .leading, spacing: 16) {
                // Bitrate
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Bitrate")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                        Spacer()
                        Text("\(settings.effectiveBitrate) Mbps")
                            .font(.system(size: 13, weight: .semibold, design: .monospaced))
                            .foregroundColor(.accentColor)
                    }

                    HStack(spacing: 6) {
                        BitrateButton(label: "100", value: 100, currentValue: settings.bitrate, disabled: settings.gamingBoost) {
                            settings.bitrate = 100
                        }
                        BitrateButton(label: "300", value: 300, currentValue: settings.bitrate, disabled: settings.gamingBoost) {
                            settings.bitrate = 300
                        }
                        BitrateButton(label: "500", value: 500, currentValue: settings.bitrate, disabled: settings.gamingBoost) {
                            settings.bitrate = 500
                        }
                        BitrateButton(label: "1000", value: 1000, currentValue: settings.bitrate, disabled: settings.gamingBoost) {
                            settings.bitrate = 1000
                        }
                        BitrateButton(label: "2000", value: 2000, currentValue: settings.bitrate, disabled: settings.gamingBoost) {
                            settings.bitrate = 2000
                        }
                    }

                    HStack(spacing: 8) {
                        Text("20")
                            .font(.system(size: 9))
                            .foregroundColor(.secondary)
                        Slider(value: Binding(
                            get: { Double(settings.bitrate) },
                            set: { settings.bitrate = Int($0) }
                        ), in: 20...5000, step: 10)
                        .disabled(settings.gamingBoost)
                        Text("5000")
                            .font(.system(size: 9))
                            .foregroundColor(.secondary)
                    }

                    if settings.gamingBoost {
                        HStack(spacing: 4) {
                            Image(systemName: "bolt.fill")
                                .font(.system(size: 10))
                            Text("Locked at 1000 Mbps in Gaming Boost")
                                .font(.system(size: 10))
                        }
                        .foregroundColor(.orange)
                    }
                }

                // Quality
                VStack(alignment: .leading, spacing: 8) {
                    Text("Quality Preset")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)

                    Picker("", selection: $settings.quality) {
                        Text("Ultra Low").tag("ultralow")
                        Text("Low").tag("low")
                        Text("Medium").tag("medium")
                        Text("High").tag("high")
                    }
                    .pickerStyle(.segmented)
                    .disabled(settings.gamingBoost)

                    if settings.gamingBoost {
                        Text("Quality locked to Ultra Low in Gaming Boost mode")
                            .font(.system(size: 10))
                            .foregroundColor(.orange)
                    } else if settings.quality == "ultralow" {
                        Text("Fastest encoding, lowest latency")
                            .font(.system(size: 10))
                            .foregroundColor(.green)
                    }
                }
            }
        }

        // Gaming Boost
        FrostedGroupBox(title: "Gaming Boost", icon: settings.gamingBoost ? "bolt.fill" : "bolt") {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Enable Gaming Mode")
                            .font(.system(size: 12, weight: .medium))
                        Text("Optimized for competitive gaming")
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    Toggle("", isOn: $settings.gamingBoost)
                        .labelsHidden()
                }

                if settings.gamingBoost {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 4) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundColor(.green)
                                .font(.system(size: 10))
                            Text("High bitrate (1000 Mbps)")
                                .font(.system(size: 11))
                        }
                        HStack(spacing: 4) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundColor(.green)
                                .font(.system(size: 10))
                            Text("120 Hz refresh rate")
                                .font(.system(size: 11))
                        }
                        HStack(spacing: 4) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundColor(.green)
                                .font(.system(size: 10))
                            Text("Ultra-low latency encoding")
                                .font(.system(size: 11))
                        }
                    }
                    .padding(.leading, 4)
                    .foregroundColor(.secondary)
                }
            }
        }
    }

    @ViewBuilder
    private var audioPane: some View {
        // Sound to the tablet is part of SideScreen Pro: shown, not selectable.
        FrostedGroupBox(title: "Audio", icon: "speaker.wave.2", content: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Sound to the tablet")
                            .font(.system(size: 12, weight: .medium))
                        Text("Play what the Mac plays through the tablet's speakers.")
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    Toggle("", isOn: .constant(false))
                        .labelsHidden()
                        .disabled(true)
                }
                Text("Sound to the tablet is part of SideScreen Pro.")
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }, trailing: { ProBadge() })
    }

    @ViewBuilder
    private var connectionPane: some View {
        // Network Settings (port — applies to both modes; listener binds on it)
        FrostedGroupBox(title: "Network Settings", icon: "network") {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Server Port")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                    Spacer()
                    TextField("Port", value: $settings.port, format: .number)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 80)
                        .disabled(settings.isRunning)
                }

                if settings.isRunning {
                    Text("Stop server to change port")
                        .font(.system(size: 10))
                        .foregroundColor(.orange)
                } else if settings.connectionMode == .wireless {
                    Text("Changing the port invalidates existing pairings — re-scan the QR on each tablet.")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                } else if settings.port != 54321 {
                    Text("Custom port set — Android client must use the same port.")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                }
            }
        }

        // Wireless-mode-only: QR + Paired Devices.
        if settings.connectionMode == .wireless {
            WirelessSection(settings: settings,
                            pairedDeviceStore: (NSApp.delegate as? AppDelegate)?.pairedDeviceStore ?? PairedDeviceStore())
        }
    }

    @ViewBuilder
    private var generalPane: some View {
        // Startup / headless behaviour
        FrostedGroupBox(title: "Startup", icon: "power") {
            VStack(alignment: .leading, spacing: 12) {
                if #available(macOS 13.0, *) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Launch at Login")
                                .font(.system(size: 12, weight: .medium))
                            Text("Run SideScreen in the background automatically after you log in.")
                                .font(.system(size: 10))
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                        Toggle("", isOn: Binding(
                            get: { daemonEnabled },
                            set: { newValue in
                                do {
                                    if newValue {
                                        try DaemonManager.shared.enable()
                                    } else {
                                        try DaemonManager.shared.disable()
                                    }
                                } catch {
                                    print("Daemon toggle failed: \(error)")
                                }
                                daemonEnabled = DaemonManager.shared.isEnabled
                            }
                        ))
                        .labelsHidden()
                    }
                    Divider()
                }

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Auto-start streaming on launch")
                            .font(.system(size: 12, weight: .medium))
                        Text("Start the server automatically when the app opens, so the tablet can connect without touching the Mac.")
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    Toggle("", isOn: $settings.autoStartStreamingOnLaunch)
                        .labelsHidden()
                }

                Divider()

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Startup mode")
                            .font(.system(size: 12, weight: .medium))
                        Text("Which connection mode to start in when auto-starting.")
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    Picker("", selection: $settings.startupMode) {
                        Text("USB").tag(ConnectionMode.usb)
                        Text("Wireless").tag(ConnectionMode.wireless)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 150)
                    .disabled(!settings.autoStartStreamingOnLaunch)
                }
            }
        }
        .onAppear {
            if #available(macOS 13.0, *) {
                daemonEnabled = DaemonManager.shared.isEnabled
            }
        }

        // Touch Control
        FrostedGroupBox(title: "Touch Control", icon: "hand.tap") {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Enable Touch Input")
                            .font(.system(size: 12, weight: .medium))
                        Text("Control Mac from tablet touch")
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    Toggle("", isOn: $settings.touchEnabled)
                        .labelsHidden()
                }

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Restore Pointer Position")
                            .font(.system(size: 12, weight: .medium))
                        Text("Move mouse pointer back where it was after each touch")
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    Toggle("", isOn: $settings.restoreCursorPosition)
                        .labelsHidden()
                }
                .disabled(!settings.touchEnabled)

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Restore Keyboard Focus")
                            .font(.system(size: 12, weight: .medium))
                        Text("Keep typing in the window you were using after each touch")
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    Toggle("", isOn: $settings.restoreKeyboardFocus)
                        .labelsHidden()
                }
                .disabled(!settings.touchEnabled)

                if !settings.touchEnabled {
                    Text("Touch input is disabled — tablet is display-only")
                        .font(.system(size: 10))
                        .foregroundColor(.orange)
                }
            }
        }

        FrostedGroupBox(title: "App", icon: "macwindow") {
            VStack(alignment: .leading, spacing: 12) {
                appActionRow(title: "Restart Side Screen",
                             detail: "Closes the app and opens it again.",
                             button: "Restart") {
                    restartApp()
                }
                Divider()
                appActionRow(title: "Quit Side Screen",
                             detail: "Stops streaming and closes the app (⌘Q).",
                             button: "Quit") {
                    NSApp.terminate(nil)
                }
                Divider()
                appActionRow(title: "Reset settings",
                             detail: "Puts every setting back to its default value.",
                             button: "Reset…",
                             role: .destructive) {
                    showResetConfirmation = true
                }
            }
        }
        .alert("Reset Settings", isPresented: $showResetConfirmation) {
            Button("Cancel", role: .cancel) { }
            Button("Reset", role: .destructive) {
                settings.resetToDefaults()
                if let window = NSApp.windows.first(where: { $0.title == "Side Screen" }) {
                    window.center()
                }
            }
        } message: {
            Text("This will reset all settings to default values.")
        }
    }

    // MARK: - Shared pieces

    private func appActionRow(title: String, detail: String, button: String, role: ButtonRole? = nil, action: @escaping () -> Void) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12, weight: .medium))
                Text(detail)
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)
            }
            Spacer()
            Button(button, role: role, action: action)
                .buttonStyle(.bordered)
                .controlSize(.small)
        }
    }

    /// Restart the app by launching a new instance and terminating current one
    private func restartApp() {
        // Get the app bundle path
        guard let appPath = Bundle.main.bundlePath as String? else {
            print("❌ Could not get app path")
            return
        }

        // Use Process to launch a new instance after a short delay
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/bin/sh")
        task.arguments = ["-c", "sleep 0.5 && open \"\(appPath)\""]

        do {
            try task.run()
            // Terminate current app
            NSApp.terminate(nil)
        } catch {
            print("❌ Failed to restart: \(error)")
        }
    }
}

// MARK: - Supporting Views

/// The small "PRO" mark on a feature that belongs to SideScreen Pro.
struct ProBadge: View {
    var body: some View {
        Text("PRO")
            .font(.system(size: 9, weight: .heavy, design: .rounded))
            .foregroundColor(.white)
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background {
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(LinearGradient(colors: [Color(red: 0.48, green: 0.38, blue: 1.0), .accentColor],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
            }
            .fixedSize()
            .help("Part of SideScreen Pro")
    }
}

/// The small "FREE" mark next to the app name.
struct FreeBadge: View {
    var body: some View {
        Text("FREE")
            .font(.system(size: 9, weight: .heavy, design: .rounded))
            .foregroundColor(.secondary)
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background {
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(Color.primary.opacity(0.1))
            }
            .fixedSize()
    }
}

/// The native segmented control with equal segments filling whatever width it
/// is given. Segments from `enabledCount` on are shown disabled.
struct WideSegmentedControl: NSViewRepresentable {
    let labels: [String]
    @Binding var selectedIndex: Int
    var enabledCount: Int?

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSSegmentedControl {
        let control = NSSegmentedControl(labels: labels, trackingMode: .selectOne,
                                         target: context.coordinator, action: #selector(Coordinator.changed(_:)))
        control.segmentDistribution = .fillEqually
        control.setContentHuggingPriority(.defaultLow, for: .horizontal)
        control.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        control.selectedSegment = selectedIndex
        for segment in labels.indices {
            control.setEnabled(segment < (enabledCount ?? labels.count), forSegment: segment)
        }
        return control
    }

    func updateNSView(_ control: NSSegmentedControl, context: Context) {
        context.coordinator.parent = self
        if control.selectedSegment != selectedIndex {
            control.selectedSegment = selectedIndex
        }
    }

    final class Coordinator: NSObject {
        var parent: WideSegmentedControl

        init(_ parent: WideSegmentedControl) {
            self.parent = parent
        }

        @objc func changed(_ sender: NSSegmentedControl) {
            parent.selectedIndex = sender.selectedSegment
        }
    }
}

/// USB | Wi‑Fi for the display. The highlight slides between the two.
struct ConnectionModePicker: View {
    let selection: ConnectionMode
    let onSelect: (ConnectionMode) -> Void
    @Namespace private var highlight

    var body: some View {
        HStack(spacing: 0) {
            ForEach(ConnectionMode.allCases, id: \.self) { mode in
                Button(action: { if mode != selection { onSelect(mode) } }) {
                    Text(mode == .usb ? "USB" : "Wi‑Fi")
                        .font(.system(size: 10, weight: selection == mode ? .semibold : .regular))
                        .padding(.horizontal, 9)
                        .frame(height: 20)
                        .background {
                            if selection == mode {
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .fill(Color(nsColor: .controlColor))
                                    .shadow(color: Color.black.opacity(0.18), radius: 1, y: 0.5)
                                    .matchedGeometryEffect(id: "highlight", in: highlight)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2)
        .background {
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(Color.primary.opacity(0.08))
        }
        .animation(.spring(response: 0.28, dampingFraction: 0.82), value: selection)
        .fixedSize()
    }
}

/// The classic three diagonal lines in the window's bottom-right corner.
struct ResizeGrip: View {
    var body: some View {
        Canvas { context, size in
            let w = size.width
            for offset in stride(from: 3, through: w - 1, by: 4) {
                var path = Path()
                path.move(to: CGPoint(x: w, y: w - offset))
                path.addLine(to: CGPoint(x: w - offset, y: w))
                context.stroke(path, with: .color(.secondary.opacity(0.35)), lineWidth: 1)
            }
        }
        .frame(width: 12, height: 12)
        .help("Drag to resize")
    }
}

/// One row of the settings sidebar.
struct SidebarItem: View {
    let pane: SettingsPane
    let isSelected: Bool
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: pane.icon)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(isSelected ? .white : .accentColor)
                    .frame(width: 20)
                Text(pane.title)
                    .font(.system(size: 13, weight: isSelected ? .semibold : .medium))
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .foregroundColor(isSelected ? .white : .primary)
            .background(isSelected ? Color.accentColor : Color.primary.opacity(hovering ? 0.06 : 0))
            .cornerRadius(6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}

/// The About page: version and updates, what the app is, links, support, credits.
struct AboutContent: View {
    @ObservedObject var updater: AppUpdater

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    Image(nsImage: NSApp.applicationIconImage)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 52, height: 52)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .shadow(color: Color.black.opacity(0.25), radius: 8, y: 4)
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text("Side Screen")
                                .font(.system(size: 17, weight: .bold, design: .rounded))
                            FreeBadge()
                        }
                        Text("Version \(AppInfo.version)")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    Button("Check for Updates…") {
                        AppUpdater.shared.checkForUpdates(nil)
                    }
                    .controlSize(.small)
                    .disabled(!updater.canCheckForUpdates)
                    .help(updater.canCheckForUpdates
                          ? "Look for a newer version now. Side Screen also checks once a day."
                          : "Update checks are only available in the released build.")
                }

                Divider()

                Text("Turns an Android tablet or phone into a second display for your Mac — over USB or Wi‑Fi, with touch control. Free and open source.")
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frostedCard()

            // SideScreen Pro: what it adds, and the way to its page.
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text("SideScreen Pro")
                            .font(.system(size: 12, weight: .semibold))
                        ProBadge()
                    }
                    Text("Two or three tablets at once, each as its own display, and the Mac's sound on the tablet.")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Link(destination: AppInfo.pro) {
                    Text("Upgrade to Pro")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background { Capsule().fill(Color.accentColor) }
                }
                .buttonStyle(.plain)
                .help("Opens the SideScreen Pro page")
            }
            .frostedCard()

            FrostedGroupBox(title: "Links", icon: "link") {
                VStack(spacing: 10) {
                    linkRow("Website", "sidescreen.dev", AppInfo.website)
                    Divider()
                    linkRow("GitHub", "Source code", AppInfo.github)
                    Divider()
                    linkRow("What's New", "Release notes", AppInfo.changelog)
                    Divider()
                    linkRow("Report a Problem", "Open an issue", AppInfo.reportProblem)
                }
            }

            HStack(spacing: 12) {
                Text("If you find Side Screen useful, support the developer — it keeps me motivated to build more useful things.")
                    .font(.system(size: 12))
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Link(destination: AppInfo.donate) {
                    HStack(spacing: 4) {
                        Text("Support")
                        Image(systemName: "heart.fill")
                            .foregroundColor(.red)
                    }
                    .font(.system(size: 12, weight: .medium))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background { Capsule().fill(.ultraThinMaterial) }
                    .overlay { Capsule().strokeBorder(Color.primary.opacity(0.1), lineWidth: 1) }
                }
                .buttonStyle(.plain)
            }
            .frostedCard()

            HStack(spacing: 4) {
                Spacer()
                Text("Developed by Tran Vuong Quoc Dat with")
                Image(systemName: "heart.fill")
                    .foregroundColor(.red)
                Spacer()
            }
            .font(.system(size: 11))
            .foregroundColor(.secondary)
        }
    }

    private func linkRow(_ title: String, _ label: String, _ url: URL) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 12, weight: .medium))
            Spacer()
            Link(destination: url) {
                HStack(spacing: 3) {
                    Text(label)
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 9, weight: .semibold))
                }
                .font(.system(size: 12))
            }
        }
    }
}

extension View {
    /// The FrostedGroupBox surface without a title row.
    func frostedCard() -> some View {
        padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(.ultraThinMaterial)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
            }
    }
}

struct StatusRow: View {
    let title: String
    let status: String
    let color: Color
    var hint: String?
    @State private var showHint = false
    @State private var hovering = false

    var body: some View {
        HStack {
            Text(title)
                .font(.system(size: 12))
            if let hint = hint {
                Button(action: { showHint.toggle() }) {
                    Image(systemName: "info.circle")
                        .font(.system(size: 11))
                        .foregroundColor(hovering ? .accentColor : .secondary)
                        .frame(width: 18, height: 18)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .onHover { hovering = $0 }
                .help(hint)
                .popover(isPresented: $showHint, arrowEdge: .top) {
                    Text(hint)
                        .font(.system(size: 12))
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(width: 280, alignment: .leading)
                        .padding(12)
                }
            }
            Spacer()
            HStack(spacing: 6) {
                Circle()
                    .fill(color)
                    .frame(width: 6, height: 6)
                Text(status)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(color)
            }
        }
    }
}

struct ResolutionRow: View {
    let resolution: String
    let isSelected: Bool
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack {
                Text(resolution.replacingOccurrences(of: "x", with: " x "))
                    .font(.system(size: 12))
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.white)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(isSelected ? Color.accentColor : (isHovered ? Color.primary.opacity(0.05) : Color.clear))
            .foregroundColor(isSelected ? .white : .primary)
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}

struct BitrateButton: View {
    let label: String
    let value: Int
    let currentValue: Int
    let disabled: Bool
    let action: () -> Void
    @State private var isHovered = false

    var isSelected: Bool { currentValue == value }

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 11, weight: isSelected ? .semibold : .regular))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
                .background {
                    if isSelected {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(Color.accentColor)
                    } else {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(.ultraThinMaterial)
                            .overlay {
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .strokeBorder(Color.primary.opacity(0.1), lineWidth: 1)
                            }
                    }
                }
                .foregroundColor(isSelected ? .white : (disabled ? .secondary : .primary))
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .opacity(disabled ? 0.5 : 1)
        .onHover { isHovered = $0 }
    }
}

struct RotationButton: View {
    let degrees: Int
    let label: String
    let isSelected: Bool
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: 2) {
                RoundedRectangle(cornerRadius: 2)
                    .stroke(isSelected ? Color.accentColor : Color.secondary.opacity(0.5), lineWidth: 1)
                    .frame(width: degrees == 90 || degrees == 270 ? 16 : 24, height: degrees == 90 || degrees == 270 ? 24 : 16)

                Text("\(label)")
                    .font(.system(size: 9))
                    .foregroundColor(isSelected ? .accentColor : .secondary)
            }
            .frame(width: 50, height: 40)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Color.accentColor.opacity(0.15))
                        .overlay {
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .strokeBorder(Color.accentColor, lineWidth: 1)
                        }
                } else {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(.ultraThinMaterial)
                        .overlay {
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .strokeBorder(Color.primary.opacity(0.1), lineWidth: 1)
                        }
                }
            }
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}

// MARK: - Display Settings

class DisplaySettings: ObservableObject {
    private let defaults = UserDefaults.standard
    private let keyPrefix = "SideScreen_"

    @Published var resolution: String {
        didSet { save("resolution", resolution) }
    }
    @Published var refreshRate: Int {
        didSet { save("refreshRate", refreshRate) }
    }
    @Published var hiDPI: Bool {
        didSet { save("hiDPI", hiDPI) }
    }
    @Published var bitrate: Int {
        didSet { save("bitrate", bitrate) }
    }
    @Published var quality: String {
        didSet { save("quality", quality) }
    }
    @Published var gamingBoost: Bool {
        didSet { save("gamingBoost", gamingBoost) }
    }
    @Published var port: UInt16 {
        didSet { save("port", Int(port)) }
    }
    @Published var rotation: Int {
        didSet { save("rotation", rotation) }
    }
    @Published var flipHorizontal: Bool {
        didSet { save("flipHorizontal", flipHorizontal) }
    }
    @Published var flipVertical: Bool {
        didSet { save("flipVertical", flipVertical) }
    }
    @Published var showAllResolutions: Bool {
        didSet { save("showAllResolutions", showAllResolutions) }
    }
    @Published var customWidth: Int {
        didSet { save("customWidth", customWidth) }
    }
    @Published var customHeight: Int {
        didSet { save("customHeight", customHeight) }
    }
    @Published var touchEnabled: Bool {
        didSet { save("touchEnabled", touchEnabled) }
    }
    @Published var restoreCursorPosition: Bool {
        didSet { save("restoreCursorPosition", restoreCursorPosition) }
    }
    @Published var restoreKeyboardFocus: Bool {
        didSet { save("restoreKeyboardFocus", restoreKeyboardFocus) }
    }
    @Published var connectionMode: ConnectionMode {
        didSet { save("connectionMode", connectionMode.rawValue) }
    }
    @Published var autoStartStreamingOnLaunch: Bool {
        didSet { save("autoStartStreamingOnLaunch", autoStartStreamingOnLaunch) }
    }
    @Published var startupMode: ConnectionMode {
        didSet { save("startupMode", startupMode.rawValue) }
    }

    // Runtime state (not persisted)
    @Published var displayCreated = false
    @Published var clientConnected = false
    /// Device name of the wireless client currently streaming (nil when none).
    /// WirelessSection reads this to show a "Connected" badge on the matching row.
    @Published var currentWirelessDevice: String?
    /// One-time wireless pairing code (issue #35). Non-nil only while the
    /// server is running in wireless mode; never persisted.
    @Published var pairingCode: String?
    @Published var hasScreenRecordingPermission = false
    @Published var hasAccessibilityPermission = false
    /// Mirrors `NSScreen.screensHaveSeparateSpaces`. When the user has turned
    /// off "Displays have separate Spaces", macOS blanks every other display
    /// (including our virtual one) whenever any app goes fullscreen — the
    /// tablet shows black while the stream keeps flowing (issue #50). The
    /// setting only takes effect after logout, so this is a per-session fact.
    @Published var displaysHaveSeparateSpaces = true
    @Published var adbInstalled = false
    @Published var adbReverseConfigured = false
    @Published var usbDeviceConnected = false
    @Published var wifiConnected = false
    @Published var listeningAddress: String?
    @Published var isRunning = false
    @Published var currentFPS: Double = 0
    @Published var currentBitrate: Double = 0
    @Published var captureMethod: String = "Initializing..."

    var onToggleServer: (() -> Void)?

    init() {
        self.resolution = defaults.string(forKey: keyPrefix + "resolution") ?? "1920x1200"
        self.refreshRate = defaults.object(forKey: keyPrefix + "refreshRate") as? Int ?? 60  // Default: 60 — balanced for most tablets. 120 may saturate high-res panel pipelines.
        self.hiDPI = defaults.bool(forKey: keyPrefix + "hiDPI")
        self.bitrate = defaults.object(forKey: keyPrefix + "bitrate") as? Int ?? 1000  // Default: 1000 Mbps
        self.quality = defaults.string(forKey: keyPrefix + "quality") ?? "ultralow"  // Default: fastest encoding
        self.gamingBoost = defaults.bool(forKey: keyPrefix + "gamingBoost")
        // Default port 54321 (was 8888 in <=0.7.1; 8888 collides with jupyter/splunk/HP printers).
        // Existing users keep their saved value.
        self.port = UInt16(defaults.object(forKey: keyPrefix + "port") as? Int ?? 54321)
        self.rotation = defaults.object(forKey: keyPrefix + "rotation") as? Int ?? 0
        self.flipHorizontal = defaults.bool(forKey: keyPrefix + "flipHorizontal")
        self.flipVertical = defaults.bool(forKey: keyPrefix + "flipVertical")
        self.showAllResolutions = defaults.bool(forKey: keyPrefix + "showAllResolutions")
        self.customWidth = defaults.object(forKey: keyPrefix + "customWidth") as? Int ?? 1920
        self.customHeight = defaults.object(forKey: keyPrefix + "customHeight") as? Int ?? 1200
        self.touchEnabled = defaults.object(forKey: keyPrefix + "touchEnabled") as? Bool ?? true
        self.restoreCursorPosition = defaults.object(forKey: keyPrefix + "restoreCursorPosition") as? Bool ?? false
        self.restoreKeyboardFocus = defaults.object(forKey: keyPrefix + "restoreKeyboardFocus") as? Bool ?? false
        let modeRaw = defaults.string(forKey: keyPrefix + "connectionMode") ?? ConnectionMode.usb.rawValue
        self.connectionMode = ConnectionMode(rawValue: modeRaw) ?? .usb
        self.autoStartStreamingOnLaunch = defaults.object(forKey: keyPrefix + "autoStartStreamingOnLaunch") as? Bool ?? false
        let startupRaw = defaults.string(forKey: keyPrefix + "startupMode") ?? modeRaw
        self.startupMode = ConnectionMode(rawValue: startupRaw) ?? .usb

        print("Loaded settings: \(resolution) @ \(refreshRate)Hz, bitrate=\(bitrate), quality=\(quality)")
    }

    private func save(_ key: String, _ value: Any) {
        defaults.set(value, forKey: keyPrefix + key)
    }

    /// The tablet-specific slice of the settings, plus the display position
    /// VirtualDisplayManager last saved (same `SideScreen_` keys).
    var profileSettings: ProfileSettings {
        let hasPosition = defaults.bool(forKey: keyPrefix + "hasPosition")
        return ProfileSettings(
            resolution: resolution,
            refreshRate: refreshRate,
            hiDPI: hiDPI,
            rotation: rotation,
            flipHorizontal: flipHorizontal,
            flipVertical: flipVertical,
            bitrate: bitrate,
            quality: quality,
            gamingBoost: gamingBoost,
            touchEnabled: touchEnabled,
            positionX: hasPosition ? defaults.integer(forKey: keyPrefix + "positionX") : nil,
            positionY: hasPosition ? defaults.integer(forKey: keyPrefix + "positionY") : nil
        )
    }

    /// Make `profile` the current settings. Only changed values are assigned,
    /// so observers fire just for what actually differs.
    func apply(_ profile: ProfileSettings) {
        if resolution != profile.resolution { resolution = profile.resolution }
        if refreshRate != profile.refreshRate { refreshRate = profile.refreshRate }
        if hiDPI != profile.hiDPI { hiDPI = profile.hiDPI }
        if rotation != profile.rotation { rotation = profile.rotation }
        if flipHorizontal != profile.flipHorizontal { flipHorizontal = profile.flipHorizontal }
        if flipVertical != profile.flipVertical { flipVertical = profile.flipVertical }
        if bitrate != profile.bitrate { bitrate = profile.bitrate }
        if quality != profile.quality { quality = profile.quality }
        if gamingBoost != profile.gamingBoost { gamingBoost = profile.gamingBoost }
        if touchEnabled != profile.touchEnabled { touchEnabled = profile.touchEnabled }
        if let x = profile.positionX, let y = profile.positionY {
            save("positionX", x)
            save("positionY", y)
            save("hasPosition", true)
        } else {
            defaults.removeObject(forKey: keyPrefix + "hasPosition")
        }
    }

    struct ResolutionGroup: Identifiable {
        let id = UUID()
        let name: String
        let ratio: String
        let resolutions: [String]
    }

    static let resolutionGroups: [ResolutionGroup] = [
        ResolutionGroup(name: "16:10", ratio: "Widescreen", resolutions: [
            "1280x800", "1440x900", "1680x1050", "1920x1200", "2304x1440", "2560x1600"
        ]),
        ResolutionGroup(name: "16:9", ratio: "HD/4K", resolutions: [
            "1280x720", "1366x768", "1600x900", "1920x1080", "2560x1440", "3840x2160"
        ]),
        ResolutionGroup(name: "4:3", ratio: "Classic", resolutions: [
            "1024x768", "1280x960", "1600x1200"
        ]),
        ResolutionGroup(name: "3:2", ratio: "Surface/Pixel", resolutions: [
            "1920x1280", "2160x1440", "2736x1824"
        ]),
        ResolutionGroup(name: "5:3", ratio: "Tablet Wide", resolutions: [
            "2000x1200", "2560x1536", "2800x1680"
        ]),
        ResolutionGroup(name: "4:3", ratio: "iPad", resolutions: [
            "2048x1536", "2224x1668", "2388x1668", "2732x2048"
        ])
    ]

    static let commonResolutions = [
        "1920x1080", "1920x1200", "2560x1440", "2560x1600"
    ]

    static var allResolutions: [String] {
        resolutionGroups.flatMap { $0.resolutions }
    }

    var effectiveBitrate: Int {
        return gamingBoost ? 1000 : bitrate
    }

    var effectiveQuality: String {
        return gamingBoost ? "ultralow" : quality
    }

    var effectiveRefreshRate: Int {
        return gamingBoost ? 120 : refreshRate
    }

    func toggleServer() {
        onToggleServer?()
    }

    func resetToDefaults() {
        let keys = ["resolution", "refreshRate", "hiDPI", "bitrate", "quality",
                    "gamingBoost", "port", "rotation", "flipHorizontal", "flipVertical", "showAllResolutions",
                    "customWidth", "customHeight", "touchEnabled", "restoreCursorPosition", "restoreKeyboardFocus", "autoStartStreamingOnLaunch", "startupMode"]
        for key in keys {
            defaults.removeObject(forKey: keyPrefix + key)
        }

        resolution = "1920x1200"
        refreshRate = 120  // Default: highest FPS
        hiDPI = false
        bitrate = 1000  // Default: 1000 Mbps
        quality = "ultralow"  // Default: fastest encoding
        gamingBoost = false
        port = 54321
        rotation = 0
        flipHorizontal = false
        flipVertical = false
        showAllResolutions = false
        customWidth = 1920
        customHeight = 1200
        touchEnabled = true
        restoreCursorPosition = false
        restoreKeyboardFocus = false
        autoStartStreamingOnLaunch = false
        startupMode = .usb

        print("Settings reset to defaults")
    }

    var resolutionSize: (width: Int, height: Int) {
        let parts = resolution.split(separator: "x")
        let baseWidth = Int(parts[0]) ?? 1920
        let baseHeight = Int(parts[1]) ?? 1200
        if rotation == 90 || rotation == 270 {
            return (baseHeight, baseWidth)
        }
        return (baseWidth, baseHeight)
    }

    static func isValidCustomResolution(width: Int, height: Int) -> Bool {
        width >= 640 && width <= 7680 && height >= 480 && height <= 4320
    }

    func applyCustomResolution() {
        if DisplaySettings.isValidCustomResolution(width: customWidth, height: customHeight) {
            resolution = "\(customWidth)x\(customHeight)"
        }
    }
}

// MARK: - Window Controller

class SettingsWindowController: NSWindowController, NSWindowDelegate {
    convenience init(settings: DisplaySettings) {
        let window = ConstrainedWindow(
            contentRect: NSRect(origin: .zero, size: SettingsView.windowSize),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )

        window.title = "Side Screen"
        window.titlebarAppearsTransparent = true
        window.backgroundColor = .windowBackgroundColor
        window.isMovableByWindowBackground = true
        window.center()
        window.contentView = NSHostingView(rootView: SettingsView(settings: settings))
        // Resizable within limits; the size is remembered between launches.
        window.contentMinSize = SettingsView.minWindowSize
        window.contentMaxSize = SettingsView.maxWindowSize
        window.setFrameAutosaveName("SideScreenSettingsWindow")
        window.isReleasedWhenClosed = false

        self.init(window: window)
        window.delegate = self
    }

    func windowDidMove(_ notification: Notification) {
        guard let window = notification.object as? NSWindow,
              let screen = window.screen ?? NSScreen.main else { return }

        var frame = window.frame
        let visibleFrame = screen.visibleFrame
        let minVisibleWidth: CGFloat = 100
        let minVisibleHeight: CGFloat = 50

        if frame.maxX < visibleFrame.minX + minVisibleWidth {
            frame.origin.x = visibleFrame.minX - frame.width + minVisibleWidth
        } else if frame.minX > visibleFrame.maxX - minVisibleWidth {
            frame.origin.x = visibleFrame.maxX - minVisibleWidth
        }

        if frame.maxY < visibleFrame.minY + minVisibleHeight {
            frame.origin.y = visibleFrame.minY - frame.height + minVisibleHeight
        } else if frame.minY > visibleFrame.maxY - minVisibleHeight {
            frame.origin.y = visibleFrame.maxY - minVisibleHeight
        }

        if window.frame != frame {
            window.setFrame(frame, display: true)
        }
    }
}

class ConstrainedWindow: NSWindow {
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        guard let screen = screen ?? self.screen ?? NSScreen.main else {
            return frameRect
        }

        var constrainedRect = frameRect
        let visibleFrame = screen.visibleFrame
        let minVisibleWidth: CGFloat = 100
        let minVisibleHeight: CGFloat = 50

        if constrainedRect.maxX < visibleFrame.minX + minVisibleWidth {
            constrainedRect.origin.x = visibleFrame.minX - constrainedRect.width + minVisibleWidth
        } else if constrainedRect.minX > visibleFrame.maxX - minVisibleWidth {
            constrainedRect.origin.x = visibleFrame.maxX - minVisibleWidth
        }

        if constrainedRect.maxY < visibleFrame.minY + minVisibleHeight {
            constrainedRect.origin.y = visibleFrame.minY - constrainedRect.height + minVisibleHeight
        } else if constrainedRect.minY > visibleFrame.maxY - minVisibleHeight {
            constrainedRect.origin.y = visibleFrame.maxY - minVisibleHeight
        }

        return constrainedRect
    }
}

// MARK: - Wireless Section

struct WirelessSection: View {
    @ObservedObject var settings: DisplaySettings
    let pairedDeviceStore: PairedDeviceStore
    @State private var qrImage: NSImage?
    /// What the QR on screen encodes, so it is only redrawn when that changes.
    @State private var qrURL = ""
    /// The Mac's VPN addresses the QR carries next to the LAN address.
    @State private var vpnAddresses: [String] = []
    @State private var pairedDevices: [PairedDevice] = []
    @State private var showResetConfirm = false
    /// Used to force the relative-time labels to recompute every tick even when
    /// the underlying lastConnected timestamp hasn't changed (e.g. while a
    /// device is disconnected and we still want "5 minutes ago" to count up).
    @State private var nowTick: Date = Date()

    var body: some View {
        VStack(spacing: 12) {
            if !settings.isRunning {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(.orange)
                    Text("Click Start at the top to begin listening, then scan the QR.")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                    Spacer()
                }
                .padding(8)
                .background(Color.orange.opacity(0.12))
                .cornerRadius(6)
            }
            FrostedGroupBox(title: "Pair Device", icon: "qrcode") {
                VStack(spacing: 8) {
                    if let qr = qrImage {
                        Image(nsImage: qr)
                            .interpolation(.none)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 180, height: 180)
                            .padding(8)
                            .background(Color.white)
                            .cornerRadius(8)
                    } else {
                        Text("Generating QR…").foregroundColor(.secondary)
                    }
                    Text("Scan this QR from Side Screen Android (Wireless tab)")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                    // String(port): interpolated straight into a Text, the number
                    // is formatted for the locale and reads "54,321".
                    Text(LANAddressResolver.primaryIPv4().map { "Listening: \($0):" + String(settings.port) } ?? "WiFi disconnected — no LAN address")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(.secondary)
                    if !vpnAddresses.isEmpty {
                        Text("VPN: " + vpnAddresses.map { "\($0):\(settings.port)" }.joined(separator: ", "))
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundColor(.secondary)
                            .help("The QR carries this address too. A tablet that cannot reach the Mac on Wi-Fi (another network, or a Wi-Fi that keeps devices apart) connects through the VPN instead, as long as it runs the same VPN.")
                    }
                    if let code = settings.pairingCode {
                        HStack(spacing: 10) {
                            VStack { Divider() }
                            Text("No camera on your tablet?")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                                .fixedSize()
                            VStack { Divider() }
                        }
                        .padding(.top, 8)
                        Text(PairingCode.display(code))
                            .font(.system(size: 28, weight: .bold, design: .monospaced))
                            .kerning(3)
                            .textSelection(.enabled)
                        Text("Type this one-time code in the Android app instead.\nA new code is issued after each pairing.")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                }
                .frame(maxWidth: .infinity)
            }

            FrostedGroupBox(
                title: "Paired Devices (\(pairedDevices.count))",
                icon: "ipad.and.iphone",
                content: {
                if pairedDevices.isEmpty {
                    Text("No devices paired yet.")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    VStack(spacing: 6) {
                        ForEach(pairedDevices, id: \.name) { device in
                            let isLive = settings.currentWirelessDevice == device.name
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(device.name).font(.system(size: 12, weight: .medium))
                                    HStack(spacing: 4) {
                                        Circle()
                                            .fill(isLive ? Color.green : Color.secondary)
                                            .frame(width: 6, height: 6)
                                        Text(isLive ? "Connected" : relativeTimeString(from: device.lastConnected, to: nowTick))
                                            .font(.system(size: 10))
                                            .foregroundColor(isLive ? .green : .secondary)
                                    }
                                }
                                Spacer()
                                Button("Forget") {
                                    pairedDeviceStore.forget(name: device.name)
                                    refreshPaired()
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                            }
                            .padding(6)
                            .background(.ultraThinMaterial)
                            .cornerRadius(6)
                        }
                    }
                }
                Button("Reset Token (forget all)") {
                    showResetConfirm = true
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .foregroundColor(.red)
                .padding(.top, 6)
            },
            trailing: {
                Button(action: {
                    nowTick = Date()
                    refreshPaired()
                }) {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.system(size: 12, weight: .semibold))
                }
                .buttonStyle(.borderless)
                .help("Refresh list and timestamps")
            })
        }
        .onAppear {
            refreshQR()
            refreshPaired()
            nowTick = Date()
        }
        // One-parameter onChange(of:perform:) works on macOS 13+. The
        // two-parameter form requires macOS 14 and would block Ventura.
        // Deprecation is a compile-time warning only on Xcode 15+ SDKs.
        .onChange(of: settings.port) { _ in refreshQR() }
        .onReceive(Timer.publish(every: 5, on: .main, in: .common).autoconnect()) { now in
            nowTick = now
            refreshPaired()
            refreshQR() // a VPN switched on or off, or a new Wi-Fi: the QR follows
        }
        .alert("Reset Token?", isPresented: $showResetConfirm) {
            Button("Cancel", role: .cancel) { }
            Button("Reset", role: .destructive) {
                _ = WirelessAuth.reset()
                pairedDeviceStore.clear()
                refreshQR()
                refreshPaired()
            }
        } message: {
            Text("This will disconnect all paired devices. They will need to scan the new QR to connect again.")
        }
    }

    private func refreshQR() {
        let token = WirelessAuth.loadOrCreate()
        let interfaces = LANAddressResolver.ipv4Interfaces()
        let host = LANAddressResolver.primary(in: interfaces) ?? "0.0.0.0"
        let vpn = LANAddressResolver.vpnAddresses(in: interfaces)
        let name = Host.current().localizedName ?? "Mac"
        let url = PairingURL.build(host: host, port: settings.port, token: token, name: name, altHosts: vpn)
        guard url != qrURL || qrImage == nil else { return }
        qrURL = url
        vpnAddresses = vpn
        qrImage = QRRenderer.render(url: url, size: 180)
    }

    private func refreshPaired() {
        pairedDevices = pairedDeviceStore.all()
    }

    private func relativeTimeString(from past: Date, to now: Date) -> String {
        let elapsed = max(0, now.timeIntervalSince(past))
        if elapsed < 30 { return "just now" }
        if elapsed < 60 { return "\(Int(elapsed)) seconds ago" }
        if elapsed < 3600 {
            let m = Int(elapsed / 60)
            return "\(m) minute\(m == 1 ? "" : "s") ago"
        }
        if elapsed < 86400 {
            let h = Int(elapsed / 3600)
            return "\(h) hour\(h == 1 ? "" : "s") ago"
        }
        let d = Int(elapsed / 86400)
        return "\(d) day\(d == 1 ? "" : "s") ago"
    }
}
