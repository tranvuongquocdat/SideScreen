# Changelog

All notable changes to Side Screen will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

---

## [Unreleased]

### Added
- **Mac: a way back in without a monitor.** With "Allow paired tablets over Wi-Fi when no monitor is connected" (Settings → Connection, off by default), a Mac in USB mode also accepts already paired tablets over Wi-Fi while no monitor is attached. No pairing code is offered this way.

### Fixed
- **Mac: a connection that is not a tablet no longer ends the stream.** The stream now only changes hands once the new tablet has been let in, so port scans, rejected tokens, code pairing and the USB checklist leave it alone (#69, #70).
- **Mac: Reset Token takes effect at once.** It disconnects the Wi-Fi tablet and refuses the old token without a server restart.

### Changed
- **License: GPL-3.0.** From here on Side Screen is released under the GNU General Public License v3.0. Versions up to and including 1.3.0 stay under the MIT License.

### Planned
- mDNS auto-discovery for wireless mode
- Audio streaming
- Multi-touch gestures
- Stylus/pen support

---

<a id="1.3.0"></a>
## [1.3.0] - 2026-12-11 — Wi-Fi through a VPN

### Added
- **Wi-Fi works through a VPN.** With Tailscale or a similar VPN on both the Mac and the tablet, the tablet connects from another network, or on a Wi-Fi that keeps devices apart. The pairing QR now carries the Mac's VPN address next to its Wi-Fi address and the tablet uses the one that answers, so scan the QR once more after updating. On the same Wi-Fi it still takes the direct path. How fast it is depends on the VPN: a relayed connection is slow.
- **Mac: the VPN address is shown under the QR.**

### Fixed
- **Android: Wi-Fi with a VPN or ad blocker running on the tablet.** Apps such as AdGuard could keep the tablet from reaching a Mac on the same Wi-Fi.
- **Android: "Connection check needs the latest Mac app" is gone** from the tablet's Settings.
- **Mac: square app icon on macOS 15 and earlier.**
- **Mac: the port under "Listening" reads 54321 instead of 54,321.**

SideScreen Pro moves to 1.3.0 with the same changes.

### Installation
- **macOS**: SideScreen offers this update by itself. Otherwise download `SideScreen-1.3.0-mac-universal.dmg` below, open it and drag SideScreen to Applications.
- **Homebrew**: `brew upgrade --cask sidescreen`
- **Android**: update to 1.3.0 on [Google Play](https://play.google.com/store/apps/details?id=com.sidescreen.app). Devices without Google Play: `SideScreen-1.3.0-android.apk` below.
- **SideScreen Pro**: offers the update by itself; otherwise `SideScreenPro-1.3.0-mac-universal.dmg` below. It needs a license key from [sidescreen.dev/pro.html](https://sidescreen.dev/pro.html).

---

<a id="1.2.1"></a>
## [1.2.1] - 2026-11-24 — New Settings window on the Mac

### Changed
- **Mac: new Settings window.** Settings are grouped in a sidebar (Overview, Display, Audio, Connection, General, About) instead of one long page. Every setting is still there and works as before.
- **Mac: shows what SideScreen Pro adds.** More than one tablet at once and sound on the tablet appear greyed out with a "SideScreen Pro" label, and About has a link to the Pro page. Nothing was taken out of the free app.

SideScreen Pro moves to 1.2.1 as well, with no change of its own. The Android app stays at 1.2.0.

### Installation
- **macOS**: SideScreen offers this update by itself. Otherwise download `SideScreen-1.2.1-mac-universal.dmg` below, open it and drag SideScreen to Applications.
- **Homebrew**: `brew upgrade --cask sidescreen`
- **Android**: unchanged, [Get it on Google Play](https://play.google.com/store/apps/details?id=com.sidescreen.app). Devices without Google Play: `SideScreen-1.2.0-android.apk` below.
- **SideScreen Pro**: offers the update by itself; otherwise `SideScreenPro-1.2.1-mac-universal.dmg` below. It needs a license key from [sidescreen.dev/pro.html](https://sidescreen.dev/pro.html).

---

<a id="1.2.0"></a>
## [1.2.0] - 2026-11-23 — SideScreen Pro, Android settings fix

### Added
- **SideScreen Pro.** A separate Mac app for people who want more: up to 3 tablets at once, sound on the tablet, settings kept per tablet and a connection check. One-time purchase for 3 Macs, 30% off until December 20 — see [sidescreen.dev/pro.html](https://sidescreen.dev/pro.html). SideScreen itself stays free and open source.

### Fixed
- **Android: Settings scrolls to the end on small screens.** The last rows of the in-stream Settings could be out of reach after rotating the device.
- **Android: offered on more devices.** The app no longer asks for a portrait screen, so Google Play also shows it on landscape-only devices.

The free Mac app is unchanged in this release.

### Installation
- **Android**: [Get it on Google Play](https://play.google.com/store/apps/details?id=com.sidescreen.app). The update installs on its own.
- **Android without Google Play** (Huawei and other devices without Google services): download `SideScreen-1.2.0-android.apk` below and open it to install.
- **macOS**: SideScreen offers this update by itself. Otherwise download `SideScreen-1.2.0-mac-universal.dmg` below, open it and drag SideScreen to Applications.
- **Homebrew**: `brew upgrade --cask sidescreen`
- **SideScreen Pro**: `SideScreenPro-1.2.0-mac-universal.dmg` below; it needs a license key from [sidescreen.dev/pro.html](https://sidescreen.dev/pro.html).

---

<a id="1.1.1"></a>
## [1.1.1] - 2026-11-07 — Sharper picture, smoother bitrate changes

### Fixed
- **Pixel-exact streaming on more screens.** Panels whose width or height isn't a multiple of 16 (2880×1800 tablets, 2340×1080 phones) were streamed a few pixels smaller and scaled back up, so text looked slightly soft. The stream now matches the panel exactly when the decoder can handle it ([#110](https://github.com/tranvuongquocdat/SideScreen/issues/110)). Update both the Mac and Android apps to get this.
- **Mac: no more freeze when changing the bitrate mid-stream.** Dragging the bitrate slider while connected could lock up the Mac app ([#111](https://github.com/tranvuongquocdat/SideScreen/issues/111)). Bitrate changes now apply to the running stream without interrupting it.
- **Mac: bitrates above 2147 Mbps were silently ignored or applied wrong.** The slider is now capped at what the encoder accepts.
- **Android: crash when dragging the status bar on phones.** On narrow screens in portrait, moving the status overlay could crash the app (seen on a Galaxy S22 Ultra in the 1.0.2 crash reports).

Thanks to [@hectorviov](https://github.com/hectorviov) for the first three fixes and the detailed reports.

### Installation
- **Android**: [Get it on Google Play](https://play.google.com/store/apps/details?id=com.sidescreen.app). The update installs on its own.
- **Android without Google Play** (Huawei and other devices without Google services): download `SideScreen-1.1.1-android.apk` below and open it to install. If the Play version is already installed, uninstall it first.
- **macOS**: if you're on 1.1.0, Side Screen offers this update by itself. Otherwise download `SideScreen-1.1.1-mac-universal.dmg` below, open it, drag Side Screen to Applications.
- **Homebrew**: `brew upgrade --cask sidescreen`

---

<a id="1.1.0"></a>
## [1.1.0] - 2026-11-06 — Signed Mac app, automatic updates

### Added
- **The Mac app is now signed and notarized by Apple.** It opens straight after install, no more "damaged" warning and no `xattr` command.
- **Automatic updates on the Mac.** Side Screen checks once a day and asks before downloading. "Check for Updates…" is in the app menu and in the About panel. This is the first version with the updater, so install 1.1.0 by hand once; later versions arrive on their own.
- **About panel.** Click the logo or the ⓘ button in the settings header for the version, links, and a way to support the project.
- **Android:** the app logo on the connect screen.

### Fixed
- **Mac: USB mode with more than one Android device plugged in.** The USB tunnel was never set up when two or more devices were connected, so nothing could connect ([#101](https://github.com/tranvuongquocdat/SideScreen/issues/101)). Each device now gets its own tunnel.
- **Android: crash after a failed connection.** If you rotated the tablet or left the app while it was still trying to connect, the error dialog could crash it. This was the most common crash on 1.0.2.

### Notes
- Because the Mac app's signature changed, macOS will ask for the Screen Recording and Accessibility permissions again the first time you run 1.1.0. Grant them once and you're done.

### Installation
- **Android**: [Get it on Google Play](https://play.google.com/store/apps/details?id=com.sidescreen.app). The update installs on its own.
- **Android without Google Play** (Huawei and other devices without Google services): download `SideScreen-1.1.0-android.apk` below and open it to install. If the Play version is already installed, uninstall it first.
- **macOS**: download `SideScreen-1.1.0-mac-universal.dmg` below, open it, drag Side Screen to Applications. If you still have an old copy, replace it.
- **Homebrew**: `brew install --cask tranvuongquocdat/sidescreen/sidescreen`

---

<a id="1.0.2"></a>
## [1.0.2] - 2026-11-01 — Android stability update

### Fixed
- **Crash when the Mac changed resolution mid-session.** On some tablets (seen on a Redmi Pad, Android 15) the app closed when the display settings changed while connected. It now recovers, or tells you to reconnect if the decoder can't restart.

Nothing changed on the Mac side; 1.0.1 and 1.0.2 of the Mac app behave the same.

### Installation
- **Android**: [Get it on Google Play](https://play.google.com/store/apps/details?id=com.sidescreen.app). The update installs on its own.
- **Android without Google Play** (Huawei and other devices without Google services): download `SideScreen-1.0.2-android.apk` below and open it to install. If the Play version is already installed, uninstall it first.
- **macOS**: download `SideScreen-1.0.2-mac-universal.dmg` below, open it, drag Side Screen to Applications. If macOS says the app is "damaged":
  ```bash
  sudo xattr -cr /Applications/SideScreen.app
  ```
- **Homebrew**: `brew install --cask tranvuongquocdat/sidescreen/sidescreen`

---

<a id="1.0.1"></a>
## [1.0.1] - 2026-10-27 — Side Screen is on Google Play

The Android app is now on [Google Play](https://play.google.com/store/apps/details?id=com.sidescreen.app). Install it like any other app and updates arrive on their own — no more downloading an APK and sideloading it. The Mac app 1.0.1 is on GitHub Releases and Homebrew.

### What's new
- **Google Play.** One tap to install, automatic updates from now on. If you were in the closed test, you are moved to this build automatically.
- **The Mac remembers each tablet.** Resolution, refresh rate, rotation, quality and where the display sits are saved per tablet and come back the moment that tablet connects. Swap between a tablet and a phone without re-tuning anything.
- **Sharper picture on some tablets.** Devices that were getting a shrunken, blurry stream (Huawei MatePad Air, Honor Pad X9 and similar) now get the full picture (#78).
- **Smaller Android app.**

Update both apps to get everything above; each works with the older version of the other, just without the new features.

### Installation
- **Android**: [Get it on Google Play](https://play.google.com/store/apps/details?id=com.sidescreen.app).
- **Android without Google Play** (Huawei and other devices without Google services): download `SideScreen-1.0.1-android.apk` below and open it to install. This copy doesn't update itself, so grab the new APK from here when a release comes out. If the Play version is already installed, uninstall it first.
- **macOS**: download `SideScreen-1.0.1-mac-universal.dmg` below, open it, drag Side Screen to Applications. If macOS says the app is "damaged":
  ```bash
  sudo xattr -cr /Applications/SideScreen.app
  ```
- **Homebrew**: `brew install --cask tranvuongquocdat/sidescreen/sidescreen`

### Known issue — Status stays red after updating the Mac app
macOS forgets the Screen Recording permission when the app is updated (#77). Run this once in Terminal, then open Side Screen and grant it again:
```
tccutil reset ScreenCapture com.sidescreen.app
```

---

<a id="0.11.5"></a>
## [0.11.5] - 2026-10-10 — Google Play closed testing only

### Added
- Android: demo mode — "No Mac? Try the demo" on the main screen plays a recording of a real SideScreen extended display through the normal decoder, with the settings button and stats overlay, so the app can be tried without a Mac, plus "Watch demo video", a bundled recording of a real Mac + phone session. The main screen now also states the Mac requirement and links to the Mac app.

### Installation
Google Play closed-testing build only (versionCode 1105); there is no GitHub release or DMG for 0.11.5. The next GitHub release is 0.11.6.

---

<a id="0.11.3"></a>
## [0.11.3] - 2026-09-07

Picture-quality and black-screen release. Colours no longer wash out on tablets that ignore the stream's full-range flag (#55), the stream is bounded by what the tablet's decoder can actually sustain rather than the size it claims (#66, #41), the decoder is always configured for the frame it really receives under HiDPI, and the Mac host now waits for its TCP listener before calling itself started. Thanks to @meta-boy and @cwy433-png for the contributions.

### Fixed
- **Washed-out / over-bright picture (#55).** The Mac captured full-range (0–255) video and flagged the stream accordingly, but several Android display paths (Xiaomi/HyperOS among them) apply a limited-range matrix regardless, so light greys clipped to white and shadows crushed to black. The capture is now video-range and the bitstream is tagged BT.709 explicitly — the default every decoder and GPU assumes, so it renders identically everywhere.
- **Black screen on tablets whose decoder overstates its limit (#66, #41 follow-up).** The tablet used to advertise the decoder's nominal `size` limit (often 8192×8192), which ignores the `blocks-per-second` budget that actually binds — so a Snapdragon 680 or a HiDPI stream could be configured fine and then never output a frame. The tablet now advertises the largest frame its decoder sustains at 60 fps, no larger than its panel; the Mac scales the stream to fit (aspect preserved, transposed for portrait) and shrinks the budget further when streaming above 60 fps. The "decoder can't keep up" message now names the sustainable size instead of the nominal one. Contributed by @meta-boy.
- **Decoder sized from the wrong resolution under HiDPI (#41).** With HiDPI on, the Mac sent the logical resolution (e.g. 2560×1600) so the overlay matched the dropdown, while feeding the tablet the doubled stream (5120×3200) — so the tablet's capability check ran against a size it never received. The display config now always carries the encoded size; the logical desktop travels in its own message and the overlay shows both when they differ, e.g. `1712x1072 (desktop 2560x1600)`. Fully backward compatible in both directions; an older tablet simply shows the encoded size. Contributed by @meta-boy.
- **Decoder limit that arrives late is now honoured.** On a slow link or device the tablet's capability advertisement could land after the Mac had already finished protocol startup, in which case it was recorded but ignored until the next restart. The Mac now re-negotiates and re-sends the display config immediately.
- **Server startup lifecycle.** The Mac host used to continue setting up capture and the virtual display before its TCP listener was actually ready, so a failed or delayed bind could look "started" while the tablet got nothing. Startup now waits for the listener (with a bounded timeout), fails fast with a clear message when the port is already in use, and tears down partial resources on any failure. Contributed by @cwy433-png.
- **Tablet goes black when an app is fullscreen on the Mac (#50).** Caused by macOS's "Displays have separate Spaces" being turned off — with it off, macOS blanks every other display, including the virtual one, whenever any app enters fullscreen. The Mac app now detects this and shows a warning in the Status panel with a shortcut to the setting; the README's Troubleshooting section documents it too.

### Added
- **2304×1440** in the 16:10 resolution list, the native panel size of several 11" tablets.

### Installation
- **macOS (Homebrew)**: `brew tap tranvuongquocdat/sidescreen && brew install --cask --no-quarantine sidescreen` (or `brew upgrade --cask sidescreen`). Requires macOS 13 (Ventura) or later.
- **macOS (manual)**: Open `SideScreen-0.11.3-mac-universal.dmg`, drag SideScreen to Applications. If Gatekeeper says "damaged"/"cannot be opened": `sudo xattr -cr /Applications/SideScreen.app`. Requires macOS 13 (Ventura) or later.
- **Android**: Install `SideScreen-0.11.3-android.apk` (enable "Unknown sources" if needed).
- **Updating from an earlier version**: if the app reports Screen & System Audio as "Required" even though System Settings shows it on, run `tccutil reset ScreenCapture com.sidescreen.app` in Terminal and grant again (see Known issue above).

---

<a id="0.11.2"></a>
## [0.11.2] - 2026-08-17

Sleep/wake reliability and camera-free pairing. The Mac now survives display sleep/wake without stranding the cursor or the stream (#42, #43), tablets without a camera can pair over WiFi by typing an 8-digit code instead of scanning a QR (#35), and a custom FPS slider lets budget tablets sit exactly at their artifact-free refresh rate (#41). The Mac app can also be installed via Homebrew now (#17).

### Added
- **Pair by code — no camera needed (#35).** The Mac shows an 8-digit one-time code under the wireless QR; on the tablet, "No camera? Enter code instead" opens a dialog for the Mac's address, port and code. Built for e-ink and other camera-less tablets. The code changes after every successful pairing, after 5 wrong attempts, and on every server start — it's a front door to the same pairing token the QR carries, so everything after pairing is unchanged. *Both apps must be updated to use it*: typing a code at an older Mac app shows a clear "Update Side Screen on the Mac" message, and older tablets simply keep pairing by QR.
- **Custom FPS (#41 follow-up).** A 15–120 Hz slider joins the 30/60/90/120 presets, for tablets that are artifact-free at, say, 45 Hz but not 60. Changing the rate while streaming rebuilds the display once the slider settles; changes that wouldn't alter the effective rate (including while Gaming Boost pins it) don't restart anything.
- **Homebrew install (#17).** `brew tap tranvuongquocdat/sidescreen && brew install --cask --no-quarantine sidescreen` — updating is a single `brew upgrade` from now on.

### Fixed
- **Cursor and capture lost after display sleep/wake (#42).** Display sleep kills the capture stream (ScreenCaptureKit error -3815), which silently degraded the session to a cursor-less fallback for the rest of its life. The capture now restarts when the screens wake and returns to the primary path; the fallback composites the cursor too. Contributed by @cwy433-png.
- **Display idle-sleep no longer interrupts streaming (#43).** The Mac holds a display-sleep assertion for the whole streaming session, so the sleep/wake cycle that stranded the cursor can't start while streaming; wake-triggered and stall-triggered restarts are also guarded so a stale restart can never resurrect capture after Stop. Contributed by @lhysilicon.
- **Rare crash while starting capture.** A restart, fallback or stop racing `setupStream()` could crash the Mac app with "Unexpectedly found nil". Contributed by @techkwon.

### Installation
- **macOS (Homebrew)**: `brew tap tranvuongquocdat/sidescreen && brew install --cask --no-quarantine sidescreen`. Requires macOS 13 (Ventura) or later.
- **macOS (manual)**: Open `SideScreen-0.11.2-mac-universal.dmg`, drag SideScreen to Applications. If Gatekeeper says "damaged"/"cannot be opened": `sudo xattr -cr /Applications/SideScreen.app`. Requires macOS 13 (Ventura) or later.
- **Android**: Install `SideScreen-0.11.2-android.apk` (enable "Unknown sources" if needed).

---

<a id="0.11.1"></a>
## [0.11.1] - 2026-07-19

Safety and quality-of-life release. Fixes the headless lockout that could force a recovery boot (#39), the remaining random black screen on reconnect (#44), and black screens on tablets whose video decoder can't keep up with high resolutions (#41) — plus display flip for teleprompter setups contributed by @peterdenham (#28).

### Added
- **Horizontal/Vertical flip (#28).** Two new toggles next to Rotation on the Mac mirror the picture left↔right and/or top↕bottom — built for teleprompter rigs. Touch input is mirrored to match. Contributed by @peterdenham. *Requires updating both the Mac app and the Android app*: with an older Android app, enabling flip shows an unflipped picture and temporarily forces landscape until the tablet is updated.
- **Decoder-aware resolution (#41).** The tablet now tells the Mac the maximum size its hardware video decoder can actually handle, and the Mac scales the stream to fit (aspect preserved). High resolutions + HiDPI no longer black-screen on budget tablets — they just stream at the largest size the device can decode. Fully backward compatible in both directions. If decoding still fails, the tablet now shows a clear message naming its decoder limit instead of staying silently black.
- **Hide settings icon (#36).** New toggle in the tablet's streaming settings hides the floating settings button — handy for drawing and teleprompter use. Swipe back to reveal it for a few seconds.
- **Menu bar quick actions.** The Mac menu bar icon now shows live status (stopped / waiting / connected with device name), Start/Stop Streaming, and a USB↔Wireless mode switch — no need to open the settings window. The icon dims while the server is stopped.

### Fixed
- **Headless lockout (#39, severity 0).** After using the tablet as the Mac's only screen, the app could restore the invisible virtual display as the *main* display on the next auto-start — menu bar, dock, and keyboard focus moved to a screen nobody could see, which looked like a completely dead Mac and forced a recovery boot. Three layers of protection now guarantee a physically attached display always owns the main slot: the saved main-slot position is never re-applied while a physical display is online, the invariant is re-asserted on every display-topology change (including hot-plugging a display into a running headless Mac, which now hands the main slot back immediately), and display arrangements are no longer written into WindowServer's permanent preferences.
- **Random black screen on reconnect (#44, follow-up to #40).** Display config and codec negotiation can arrive in either order on reconnect; a decoder created with the wrong codec now recreates itself instead of silently consuming the stream forever. Contributed by @ltminh88.
- **Start button double-trigger.** Rapid double Start (menu bar or settings window) can no longer create two virtual displays or bind the port twice.

### Installation
- **macOS**: Open `SideScreen-0.11.1-mac-universal.dmg`, drag SideScreen to Applications. If Gatekeeper says "damaged"/"cannot be opened": `sudo xattr -cr /Applications/SideScreen.app`. Requires macOS 13 (Ventura) or later.
- **Android**: Install `SideScreen-0.11.1-android.apk` (enable "Unknown sources" if needed).

---

<a id="0.11.0"></a>
## [0.11.0] - 2026-06-29

Headless auto-start. The Mac host can launch at login and start streaming automatically, so a Mac with no display of its own can boot up and serve the tablet with nothing to press on the Mac — the tablet's own Connect (USB) / Reconnect (Wireless) button is the only thing you touch. Building on the headless groundwork contributed by @shhrohan (#25), reworked to keep wireless mode and the existing settings UI intact, and to start the server *declaratively at launch* rather than reacting to USB plug/unplug events.

### Added
- **Launch at Login.** Registers the host as a login item (`SMAppService`) so it starts silently in the background after you log in. New toggle in the Settings → "Startup" group.
- **Auto-start streaming on launch + Startup mode.** When enabled, the server starts automatically when the app opens, in the connection mode (USB or Wireless) you choose. The server then stays up and listens; the tablet connects/reconnects whenever, with no action required on the Mac.
- **Self-healing USB bridge.** `adb reverse` is now re-established automatically whenever a device is present but the forward is missing (replug, adb-server restart, …), instead of only on the USB connect edge.

### Notes
- The server lifecycle is no longer tied to USB plug/unplug — it does not auto-stop on disconnect, so the virtual display (and your window layout) persists across tablet reconnects. The tablet's existing Connect / Reconnect buttons remain the connection path; nothing on the Mac needs pressing.
- First-time setup still needs a screen once (to grant Screen Recording permission); afterwards the Mac can run fully headless. For wireless headless use, pin the Mac to a static IP / DHCP reservation — automatic discovery (mDNS) is still planned.

### Installation
- **macOS**: Open `SideScreen-0.11.0-mac-universal.dmg`, drag SideScreen to Applications. If Gatekeeper says "damaged"/"cannot be opened": `sudo xattr -cr /Applications/SideScreen.app`. Requires macOS 13 (Ventura) or later.
- **Android**: Install `SideScreen-0.11.0-android.apk` (enable "Unknown sources" if needed).

---

<a id="0.10.1"></a>
## [0.10.1] - 2026-06-12

Wireless connection fix. Several people reported the tablet connecting at the TCP level but the Mac never responding — the loading screen hung forever and only flipped to "Couldn't reach Mac" when the server stopped. This was most common on mobile hotspots and carrier-NAT networks. Contributed by @akashraj9828 (#26, closes #10).

### Fixed
- **Wireless connection hangs in "Connecting…" on many networks.** The Mac host enabled TCP Fast Open on its listener, but the Android client uses standard TCP (no TFO). On networks with middleboxes (mobile hotspot, carrier NAT), the connection's `NWConnection` stayed in `.preparing` and never reached `.ready`, so the auth handshake never ran and the Mac stayed silent at the application layer — even though the TCP handshake itself completed. Removing the Fast Open option lets the connection establish normally. USB was unaffected (loopback has no middleboxes), which is why it always worked. `noDelay` (Nagle's algorithm disabled) — the optimization that actually matters for streaming latency — is kept.

### Installation
- **macOS**: Open `SideScreen-0.10.1-mac-universal.dmg`, drag SideScreen to Applications. If Gatekeeper says "damaged"/"cannot be opened": `sudo xattr -cr /Applications/SideScreen.app`. Requires macOS 13 (Ventura) or later.
- **Android**: Install `SideScreen-0.10.1-android.apk` (enable "Unknown sources" if needed).

---

<a id="0.10.0"></a>
## [0.10.0] - 2026-06-12

Compatibility release: H.264 fallback for tablets that have no HEVC decoder (e-ink devices like the Onyx Boox line), macOS 13 Ventura support for older Intel Macs, and a custom-resolution Apply that actually applies.

### Added
- **H.264 fallback for devices without an HEVC decoder.** Side Screen streamed HEVC only, so tablets whose firmware ships no HEVC decoder (e.g. Onyx Boox Nova Air C) connected fine but showed a black screen — frames arrived, nothing could decode them. The Android client now probes `MediaCodecList` once at connect and, when HEVC is missing, advertises it to the Mac, which switches the encoder to H.264 (Main profile) and clamps the encode resolution to the 1920×1088 floor that every AVC hardware decoder meets — preserving aspect ratio, 16-aligned. Devices with HEVC keep streaming HEVC exactly as before; the fallback only activates where today there was nothing. Thanks to Devin Lange for the report and the adb diagnostics that pinned the root cause.
- **macOS 13 (Ventura) support.** The deployment target dropped from macOS 14 to 13, so 2017+ Intel Macs stuck on Ventura can run the host. The binary was already universal (arm64 + x86_64); only one macOS 14-only API stood in the way. App-bundle metadata (`LSMinimumSystemVersion`) now matches. Heads-up: ScreenCaptureKit and the virtual-display private API are less battle-tested on 13 — reports welcome.

### Fixed
- **Custom resolution "Apply" did nothing.** Three stacked bugs: the W/H fields only committed their text when you pressed Return (clicking Apply read stale values, and locale formatting injected grouping separators like "1.920"); nothing listened for resolution changes while the server ran, so even a committed change sat idle until a manual stop/start; and out-of-range values were rejected silently. Now Apply reads exactly what you typed, the server restarts itself (~2 s, the tablet reconnects) whenever the resolution changes mid-run — picker rows included — the applied custom value shows up highlighted in the resolution list, and out-of-range input disables Apply and shows the supported range (640–7680 × 480–4320).

### Notes
- Two new wire-protocol messages (`9` client-is-AVC-only, `10` codec-selected), both strictly opt-in: an old Mac safely ignores type 9 (payload-free by design), and type 10 is only ever sent to clients that asked. Every mixed old/new pairing on HEVC-capable devices behaves byte-identically to 0.9.1. The one combination that still can't stream — AVC-only tablet against an old Mac — now shows "update the Mac app" on the tablet instead of a silent black screen. Update both sides to get the fallback.
- H.264 is a less efficient codec than HEVC; on AVC-only devices expect the clamped resolution (e.g. a 1872×1404 panel streams at 1440×1088) and slightly softer text than an HEVC device would get. That trade buys a working screen on hardware that previously had none.

### Installation
- **macOS**: Open `SideScreen-0.10.0-mac-universal.dmg`, drag SideScreen to Applications. If Gatekeeper says "damaged"/"cannot be opened": `sudo xattr -cr /Applications/SideScreen.app`. Now requires macOS 13 (Ventura) or later — was 14.
- **Android**: Install `SideScreen-0.10.0-android.apk` (enable "Unknown sources" if needed).

---

<a id="0.9.1"></a>
## [0.9.1] - 2026-05-18

Hotfix for a "cursor trail" / ghost-cursor artifact visible on shaky WiFi (e.g. iPhone hotspot) under 0.9.0. Android-only — Mac host is unchanged.

### Fixed
- **Cursor trail / ghost cursors on WiFi jitter.** When a brief WiFi burst saturated MediaCodec's input pool on Android, the decoder kept receiving P-frames whose reference state had quietly diverged from the encoder's. The mismatch painted ghost cursors at old positions until the next scheduled keyframe arrived (~1 s later). The client now **force-requests a fresh keyframe** the moment the input pool exhausts, bypassing the 1 s / 500 ms / 500 ms throttle chain that was holding recovery back — the reference rebuilds in ~150 ms instead. The pipeline keeps feeding through the recovery so the cursor stays live (a brief trail is visible while the keyframe is in flight, then it clears). A new 200 ms throttle on forced requests prevents the host being keyframe-flooded under sustained congestion.

### Installation
- **macOS**: 0.9.0 DMG works — no Mac changes in this release. Otherwise install `SideScreen-0.9.1-mac-universal.dmg` and run `sudo xattr -cr /Applications/SideScreen.app` if Gatekeeper complains.
- **Android**: Install `SideScreen-0.9.1-android.apk` (enable "Unknown sources" if needed).

---

<a id="0.9.0"></a>
## [0.9.0] - 2026-05-18

Stream resilience pass — faster recovery after backgrounding/reconnect, less lag pile-up on rapidly changing content, and two latent bugs squashed in the wire layer. Contributed by @luisdavim (#16, relates to #13).

### Added
- **Keyframe tracking and recovery**. The Android client now parses per-frame metadata from the Mac host (keyframe flag + capture timestamp), waits for a fresh keyframe before feeding the decoder after startup or codec error, and explicitly requests a keyframe from the host on demand. Returning to Side Screen from home / multi-task now recovers in ~50–100 ms instead of staying garbled until the next scheduled keyframe (~1 s). An opt-in handshake message keeps older clients on the legacy frame format so mixed versions still work.
- **Stale decoder-output drop**. When the decoder's output queue piles up under heavy scenes (fast terminal scroll, large window scroll, etc.), frames whose decoder-pipeline latency exceeds 100 ms are dropped rather than rendered. Cursor and touch feel stay live instead of slowly trailing reality.

### Fixed
- **Touch thread priority was being set on the wrong thread.** `Executors.newSingleThreadExecutor` runs the thread factory on the caller, so the `Process.setThreadPriority(THREAD_PRIORITY_DISPLAY)` call inside the factory was elevating whichever thread happened to call `connect()` instead of `TouchThread` itself. The priority call now runs from inside the worker, so touch handling actually gets the boost under CPU pressure.
- **Coalesced messages on the Mac host could silently lose touch/ping events.** The Mac input loop read up to 22 bytes per receive and processed only the first message; when TCP combined a touch frame plus a ping into one segment, the trailing message was dropped. Replaced with a buffered parser that consumes one message at a time and keeps the rest for the next round.
- **Async diagnostic log writes.** `DiagLog` no longer blocks on file I/O on the calling thread — writes run on a dedicated single-thread executor. Helps on devices where the previous synchronous `appendText` showed up in input latency profiles.

### Notes
- This release adds three new wire-protocol message types (`6` video-frame-with-metadata, `7` keyframe-request, `8` client-supports-metadata) but keeps the legacy type `0` path. Mixed pairs are safe: a new Android client + old Mac host falls back to legacy frames; a new Mac host + old Android client never sees the new types because the client doesn't advertise capability. Update both sides to get the recovery benefits.

### Installation
- **macOS**: Open `SideScreen-0.9.0-mac-universal.dmg`, drag SideScreen to Applications. If Gatekeeper says "damaged"/"cannot be opened": `sudo xattr -cr /Applications/SideScreen.app`
- **Android**: Install `SideScreen-0.9.0-android.apk` (enable "Unknown sources" if needed).

---

<a id="0.8.1"></a>
## [0.8.1] - 2026-05-12

Small fix on top of the 0.8.0 wireless release. Wireless mode (QR pairing, auto-reconnect, paired-devices management) and everything else from 0.8.0 stay the same — this patch only fixes a UI bug in the Mac Status section.

### Fixed
- **Info tooltips next to status rows now show their hint text.** Clicking the `ⓘ` icon next to a status row previously opened an empty horizontal bar instead of the explanation. Now it pops up the hint properly (e.g. what "ADB reverse" or "Listening on" actually mean).

### Installation
- **macOS**: Open `SideScreen-0.8.1-mac-universal.dmg`, drag SideScreen to Applications. If Gatekeeper says "damaged"/"cannot be opened": `sudo xattr -cr /Applications/SideScreen.app`
- **Android**: APK from 0.8.0 still works — no Android changes in this release. Otherwise install `SideScreen-0.8.1-android.apk` (enable "Unknown sources" if needed).

---

<a id="0.8.0"></a>
## [0.8.0] - 2026-05-09

Wireless connection mode — Android client can now connect to the Mac host over WiFi LAN via one-time QR pairing, no USB cable required. USB mode unchanged and remains the default.

### Added
- **Wireless mode** — pair via QR scan, auto-reconnect on every launch, secure by token. Built on the same short-GOP encoder pipeline that landed in 0.7.0, so quality matches USB whenever your WiFi is healthy.
- **Mode-aware status checklist** — Mac status section now adapts to your connection mode. USB mode tells you when ADB is missing (with the `brew install` command right there). Wireless mode shows your WiFi state and listening address.
- **Paired devices on Mac** — see every tablet you've paired with, forget devices individually, or rotate the auth token to revoke access for all of them at once.

### Changed
- Android connection screen now has a top-level **USB / Wireless** segmented switcher. Manual host/port entry stays in the USB tab unchanged.
- **Default port changed from 8888 to 54321** (8888 collides with HP printers, Splunk, Jupyter, and many dev tools — fresh installs now default to 54321; existing users keep their saved value).
- Status section rows now have an `info.circle` icon next to each label — hover to see what the row means and how to fix it.

### Notes
- Wireless adds 10–50 ms of latency depending on WiFi quality. For text/web/video it's not noticeable. For drawing precision or fast-paced gaming, USB still wins.
- The token authorizing wireless connections is generated on first launch and stored locally — anyone with your Mac's QR can pair, so don't share it broadcast-style. "Reset Token" on Mac revokes all paired devices.

### Installation
- **macOS**: Open `SideScreen-0.8.0-mac-universal.dmg`, drag SideScreen to Applications. If Gatekeeper says "damaged"/"cannot be opened": `sudo xattr -cr /Applications/SideScreen.app`
- **Android**: Install `SideScreen-0.8.0-android.apk` (enable "Unknown sources" if needed). Wireless mode requires camera permission to scan the pairing QR.
- **First wireless pairing**: open Side Screen on Mac → toggle to Wireless tab → scan the displayed QR with the Android app's Wireless tab.

---

<a id="0.7.1"></a>
## [0.7.1] - 2026-05-06

Hotfix — Mac app was being quarantined as malware by macOS XProtect on install.

### Fixed
- **Mac app flagged as virus and auto-moved to Trash on 0.7.0**: the new "Reset Permission" helper from #8 spawned `tccutil reset ScreenCapture <bundle-id>` from inside the app. This is the exact pattern XProtect's YARA rules use to detect TCC-bypass malware (Atomic Stealer / Cthulhu Stealer family). Combined with the existing ad-hoc signature and `disable-library-validation` / `allow-unsigned-executable-memory` entitlements, the binary scored high enough to be quarantined automatically. The auto-reset feature has been removed; stale-TCC handling is back to 0.6.8 behavior — users who hit it after a reinstall need to remove the SideScreen entry manually under System Settings → Privacy & Security → Screen Recording. All other 0.7.0 improvements (short-GOP encoding, instant decode handshake, default 60 Hz, touch parsing gate, Arrange Displays shortcut, decoder latency log) are preserved.

### Installation
- **macOS**: Open `SideScreen-0.7.1-mac-universal.dmg`, drag SideScreen to Applications. If Gatekeeper says "damaged" or "cannot be opened": `sudo xattr -cr /Applications/SideScreen.app`
- **Android**: Install `SideScreen-0.7.1-android.apk` (enable "Unknown sources" if needed)
- **If you installed 0.7.0 and the app was moved to Trash by macOS**: empty Trash first, then download 0.7.1 fresh — the 0.7.0 binary was rejected by XProtect, redownloading the same file won't help. After installing 0.7.1, run the `xattr -cr` command above.

---

<a id="0.7.0"></a>
## [0.7.0] - 2026-05-05

User-experience improvements (permission recovery, display arrangement) and pipeline performance work to reduce input lag on high-resolution tablets.

### Fixed
- **Stuck Screen Recording permission after reinstall** (#8): when macOS holds onto a stale TCC entry from a previous SideScreen install, `CGRequestScreenCaptureAccess()` no-ops silently and the user is locked out. The Status section now detects this state (preflight returns false despite a previous successful grant), surfaces a "Permission stuck" banner, and offers a one-click "Reset Permission" button that runs `tccutil reset ScreenCapture com.sidescreen.app`. If the spawn fails, a fallback banner shows the exact command with a Copy button.
- **Input lag on dynamic content / high-res tablets** (#13): the encoder previously used all-intra (every frame a keyframe), producing 3-5x more data per frame than necessary. This saturated tablet decode/compose pipelines at high panel resolutions and starved Mac WindowServer rendering when capturing fast-changing content. Switched to short-GOP IPP encoding (1 keyframe per second, P-frames in between), which keeps frame-loss recovery within 1 second over reliable USB-C TCP while dramatically lowering per-frame work end-to-end.
- **Touch parsing wasted CPU when touch was disabled**: incoming touch frames from the client were parsed and dispatched to the main queue even when host-side touch control was off; only the `guard` in the handler discarded them. Touch frames now drop early without parsing or dispatch when `touchEnabled` is off; ping/pong continues unaffected.
- **Slow first frame after client connects on idle screen**: with short-GOP encoding, a client connecting during a static screen would wait up to a full second for the next scheduled keyframe before its decoder could start. The host now forces an IDR keyframe the moment a client appears, replays the last cached pixel buffer if capture is currently idle, and drops orphan P-frames at the streaming server until that first keyframe is sent — so a fresh decoder always starts on a sync frame. (Cherry-picked from #15 — thanks to @luisdavim for the contribution and @busybox11 for testing.)

### Changed
- **Default refresh rate is now 60 Hz** for new installs (was 120 Hz). 120 fps stream on a 120 Hz tablet leaves zero VSync headroom — any pipeline jitter immediately queues frames. 60 fps gives 2:1 headroom on 120 Hz panels and a 16.7 ms budget on 60 Hz panels. Existing users keep their saved value; users can still opt back to 120 from settings.
- **Display Configuration UI**: refresh-rate selector moved into its own section, full-width custom buttons replace the native segmented picker, and the resolution list height now adapts to whether "Show all" is on.

### Added
- **"Arrange Displays…" shortcut** (#12) in the Display Configuration section. Opens System Settings → Displays directly on the arrangement pane.
- **Decoder pipeline latency log** on the Android client. Every 60 output frames, DiagLog records average/max decoder input-to-output latency plus available input buffer count, so users reporting lag can attach a log that pinpoints whether the bottleneck is decoder queuing, compose/present, or upstream Mac.

---

<a id="0.6.8"></a>
## [0.6.8] - 2026-03-18

Bug fixes — connection reliability and stream stability.

### Fixed
- **ADB race condition on first connect**: `setupADBReverse()` now completes before the streaming server starts. Previously, the server could begin listening before the ADB tunnel was established, causing the tablet to show "Mac Server Running" in red on first install. Includes automatic retry (up to 3×) to handle first-time USB authorization delays.
- **SCStream false-positive restart on idle screen**: When the display was idle (no content changes), macOS stops delivering frames as an optimization. The frame flow monitor incorrectly treated this as a stream crash and triggered unnecessary restarts, eventually falling back to CGDisplayStream. The monitor now sends a keepalive frame from the last captured buffer instead of restarting. Real SCStream errors are still handled via the error delegate.

---

<a id="0.6.5"></a>
## [0.6.5] - 2026-03-17

HiDPI support and Universal Binary.

### Added
- **HiDPI / Retina mode**: Virtual display now supports HiDPI scaling. macOS renders at 2× physical pixels for sharp, Retina-quality output — even at lower logical resolutions (e.g. choose 1280×800 logical on a 2K tablet for comfortable UI size with full sharpness).
- **Universal Binary**: Mac app now ships as a Universal Binary (arm64 + x86_64), supporting both Apple Silicon and Intel Macs natively.

---

<a id="0.6.2"></a>
## [0.6.2] - 2026-03-17

Universal Binary build system.

### Changed
- Build pipeline updated to produce Universal Binary (arm64 + x86_64).

---

<a id="0.5.2"></a>
## [0.5.2] - 2026-02-21

Documentation update — ADB prerequisite instructions.

### Added
- ADB installation guide in README and website for users who don't have `adb` installed (Homebrew + `android-platform-tools`)
- Clarified that the Mac app requires `adb` to show "Running" status

### Website
- Added ADB prerequisite note to download section

---

<a id="0.2.3"></a>
## [0.2.3] - 2026-02-19

Packaging and documentation fixes.

### Fixed
- Ad-hoc code signing for macOS DMG to reduce Gatekeeper issues
- Gatekeeper workaround (`xattr -cr`) added to website, README, and release notes
- Removed outdated `TAASD` folder references from README and CONTRIBUTING
- Simplified installation guide — users download from GitHub Releases instead of building from source
- Removed redundant terminal code block from website "How It Works" section

---

<a id="0.2.2"></a>
## [0.2.2] - 2026-02-19

Bug fixes and UX improvements for website and DMG installer.

### Fixed
- DMG installer now includes Applications folder shortcut for drag-and-drop installation
- Theme toggle button vertically centered in website header
- Hero action buttons no longer overlap with stats section above
- Removed outdated `adb reverse` manual instructions — Mac app handles port forwarding automatically

### Improved
- Faster scroll-in animations (0.6s → 0.3s) for snappier website experience
- Updated website FAQ and README to reflect automatic ADB setup

---

<a id="1.1.0"></a>
## [1.1.0] - 2026-02-19

Performance overhaul targeting sub-30ms end-to-end latency.

### Performance Improvements
- SCStream `queueDepth` optimization (-33ms worst-case capture latency)
- Async MediaCodec API with Choreographer vsync alignment on Android
- Pipeline decoupling: capture, encode, and send stages now run independently
- Timestamp accuracy fixes on both macOS and Android
- TCP_NODELAY and BufferedInputStream optimizations for network layer
- Touch path latency reduction (removed verbose logging from hot path)

### Developer Experience
- SwiftLint integration for macOS codebase
- ktlint integration for Android codebase
- GitHub Actions CI/CD for automated builds and lint checks
- Professional README with badges, hero section, and structured docs

### Website
- Updated performance claims to reflect <30ms latency target
- Added hero stats section with latency, FPS, and codec info
- Placeholder image instructions for all screenshot locations

---

<a id="1.0.0"></a>
## [1.0.0] - 2025-12-27

Initial public release of Side Screen.

### Features

#### macOS Host
- Virtual display creation using CGVirtualDisplay API
- Screen capture with ScreenCaptureKit
- H.265/HEVC hardware encoding via VideoToolbox
- TCP streaming server (port 8888)
- Settings window with Apple design language
  - Resolution selection (1920x1200, 1920x1080, custom)
  - Frame rate options (30, 60, 90, 120 FPS)
  - Bitrate control (10-50 Mbps)
  - Quality presets (Low, Medium, High)
- Gaming Boost mode for optimized low-latency streaming
- Menu bar integration with real-time performance stats

#### Android Client
- H.265/HEVC hardware decoding via MediaCodec
- TCP client with automatic reconnection
- Full-screen video rendering
- Touch input with prediction for latency compensation
- Floating draggable settings button
- Real-time stats overlay (FPS, bitrate, resolution)
- Performance mode for sustained CPU/GPU performance
- Device rotation support
- Material Design 3 UI

### Technical Highlights
- Hardware-accelerated video pipeline on both platforms
- TCP_NODELAY for minimum network latency
- Frame dropping for frames older than 50ms
- Input prediction using linear extrapolation
- High-priority threads for display operations
- Choreographer-based vsync alignment on Android

---

## Version History Format

Each release follows this format:

```
## [Version] - YYYY-MM-DD

### New Features
- Feature descriptions

### Improvements
- Performance and UX improvements

### Bug Fixes
- Bug fix descriptions

### Breaking Changes
- Any breaking changes (if applicable)
```

---

[Unreleased]: https://github.com/tranvuongquocdat/SideScreen/compare/0.6.8...HEAD
[0.6.8]: https://github.com/tranvuongquocdat/SideScreen/compare/0.6.5...0.6.8
[0.6.5]: https://github.com/tranvuongquocdat/SideScreen/compare/0.6.2...0.6.5
[0.6.2]: https://github.com/tranvuongquocdat/SideScreen/compare/0.5.2...0.6.2
[0.5.2]: https://github.com/tranvuongquocdat/SideScreen/compare/0.2.3...0.5.2
[0.2.3]: https://github.com/tranvuongquocdat/SideScreen/compare/0.2.2...0.2.3
[0.2.2]: https://github.com/tranvuongquocdat/SideScreen/compare/0.2.1...0.2.2
[0.2.1]: https://github.com/tranvuongquocdat/SideScreen/compare/0.2.0...0.2.1
[0.2.0]: https://github.com/tranvuongquocdat/SideScreen/compare/0.1.0...0.2.0
[0.1.0]: https://github.com/tranvuongquocdat/SideScreen/releases/tag/0.1.0
