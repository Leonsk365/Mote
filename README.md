# Mote

A small, local-first macOS menu bar utility for external mouse scrolling, safe keyboard cleaning, black-screen cleaning, and memory / temperature monitoring. Native AppKit with **zero third-party dependencies, zero telemetry, and no network requests**. The resident process does not link SwiftUI.

Mote is an independent implementation inspired by the needs served by Mos and Stats. It does not copy their source code.

## Features

- **External mouse natural scrolling**: reverses all three vertical wheel delta representations. Continuous input from trackpads and Magic Mouse is left unchanged. Optional horizontal reversal.
- **Keyboard cleaning**: intercepts normal keyboard input instead of unloading or disconnecting a device. The mouse remains usable; `Esc` exits immediately, and a timer automatically unlocks the keyboard after 1, 2, or 5 minutes.
- **Black-screen cleaning**: a pure-black overlay on every connected display, plus temporary minimum backlight brightness on supported built-in displays. The pre-cleaning brightness is restored on exit and retried on the next launch after a forced quit. It does not sleep the Mac. Click the black area to hide/show the small exit control, or press `Esc`.
- **Memory monitor**: used memory, physical memory, and memory percentage, with Mote's own physical footprint measured once when the panel or settings opens. Used memory follows the Activity Monitor-style calculation: App Memory + Wired Memory + Compressed Memory. System sampling occurs every 3 seconds; Mote's own footprint is excluded from periodic sampling, and no history is retained.
- **Temperature monitor**: reads real thermal HID sensors every 9 seconds on supported Apple Silicon Macs. No `sudo`, `powermetrics`, helper daemon, or estimated values. Unsupported systems show an explanation instead of a fake temperature.
- **Optional launch at login**: uses `SMAppService`, with no custom LaunchAgent installer.
- **Menu-bar only**: Settings and cleaning windows do not create a Dock icon; Mote remains an accessory app throughout its lifecycle.

## Requirements

- Apple Silicon Mac for the temperature reader.
- macOS 14 or later. Developed and tested on the current macOS toolchain with Swift 6.
- Full Xcode command-line tools (`xcodebuild` and `swift`).
- No paid Apple Developer account.

## Build, install, run

```sh
make test       # Core unit tests
make probe      # Read real memory and temperature data once
make icon       # Rebuild the Retina .icns with system tools
make install    # Build, sign, and install /Applications/Mote.app
make run        # Build, install, and launch the installed app
make dmg        # Build a compressed DMG with a drag-to-Applications entry
```

For subsequent updates, always use `make run` or `Scripts/build-app.sh --open`. Do not launch the unsigned executable in `.build` for normal use.

### DMG installation

Download the Apple Silicon DMG from [GitHub Releases](https://github.com/Leonsk365/Mote/releases), open it, and drag **Mote.app** onto **Applications**. The release is self-signed and not notarized, so another Mac may ask for confirmation before opening it; only continue if you trust the source of the build.

### Stable local signing — grant permissions once

`Scripts/build-app.sh` uses the fixed identity **Mote Local Development**, the fixed bundle ID `app.mote.local`, and the fixed installation path `/Applications/Mote.app`. The resulting designated requirement includes the certificate leaf hash, not the changing app executable hash.

The first build on a new Mac may open Keychain Access with setup instructions. Create only one standard **Code Signing** certificate with that exact name, select **Self Signed Root**, store it in **login**, and choose **Always Trust** under its Trust settings. Thereafter, all builds reuse it. Do not delete or recreate the certificate for routine changes.

```sh
codesign -d -r- /Applications/Mote.app
# designated => identifier "app.mote.local" and certificate leaf = H"..."
```

Normal code-only updates that retain the same certificate, bundle ID, and installation path should retain System & App Protection Override (Accessibility on older macOS) and Input Monitoring grants. A new certificate, changed bundle ID, moved app, unsigned debug launch, certificate expiry, manually removed permission, or an OS security-policy change can require renewed authorization. Mote does not reset TCC or modify privacy permissions behind your back.

## First launch

1. Open `/Applications/Mote.app`. The first launch shows the settings window; closing it leaves Mote in the menu bar.
2. On **macOS 27.3 or later**, open **System Settings → Privacy & Security → System & App Protection Override**, click **+**, choose Mote under Recently Requested, and select **Override System Protections** if you need wheel reversal and keyboard cleaning. On older systems, enable Mote under **Accessibility** instead. Mote opens the appropriate page for the running OS.
3. Keyboard cleaning also needs **Input Monitoring** so macOS delivers keyboard events to Mote. Choose **请求键盘监听**, enable Mote, then choose **重新检查**. Wheel reversal does not need keyboard-input monitoring; Input Monitoring alone is not sufficient for a consuming event tap.
4. Authorize the installed `/Applications/Mote.app`, not a debug copy from `.build`.

The scroll reverser and keyboard cleaner use local Quartz event taps. Mote does not log, store, or transmit keystrokes. Memory, temperature, and black-screen cleaning work without event-modification permission. The broad macOS permission warning describes everything an app with this access *could* do, not operations Mote performs.

## Scope and limitations

- Discrete-event detection deliberately leaves trackpads, Magic Mouse, high-resolution wheels, and vendor drivers that emit continuous events unchanged. Per-device rules for these devices are outside the first version's scope. Do not run Mote's reversal together with Mos or another wheel inverter, because two reversals cancel each other.
- Keyboard cleaning is an event-interception mode, not a hardware disconnect. Touch ID, the power button, secure system input, and macOS-reserved behavior remain under system control. If authorization is missing, the cleaner reports the problem rather than pretending to be locked.
- The temperature interface is an undocumented but long-used IOKit entry point resolved at runtime. It can change with macOS or hardware. The app fails visibly and never invents a reading.
- Built-in brightness control uses the private DisplayServices framework, resolved at runtime; this is suitable for local use, not App Store distribution. If it is unavailable, Mote keeps the pure-black overlay and reports that brightness could not be changed. External displays use only the overlay, not DDC hardware writes.
- A self-signed app is for local use; it is not Developer ID signed or notarized. Do not redistribute the private signing key.
- Intel Macs can build the UI, but this first version does not include an SMC temperature fallback.

## Privacy and architecture

```text
AppKit status item (permanent)
AppKit popover / settings / black-screen overlay (created on demand)
                       │
                 AppModel (MainActor)
          ┌────────────┼─────────────┐
     ScrollReverser  KeyboardLock  SystemMonitor
       Quartz tap     Quartz tap       │
                            ┌──────────┴──────────┐
                       MemoryProbe        TemperatureReader
                       Mach APIs          local IOKit HID APIs
```

- The permanent menu bar entry is an AppKit `NSStatusItem`. Its native AppKit popover is created on click and released after closing; settings likewise release their view controller, content view, and window resources.
- Only the latest memory and temperature samples are held in memory.
- Periodic system-memory samples do not query Mote's own footprint. That value is read once when the menu or settings opens.
- Preferences are stored locally with `UserDefaults`. Pre-cleaning built-in brightness is saved locally only to restore it after cleaning or a forced quit.
- No analytics, ads, update service, web view, CloudKit, third-party package, or network client.
- The `mote-probe` executable exists solely to make hardware data independently verifiable.

## Project layout

- `Sources/Mote/`: native app, permissions, event taps, monitoring, and UI.
- `Sources/MoteCore/`: testable memory, temperature, and scroll-rule logic.
- `Resources/AppIconSource.png.base64`: compact text-encoded 1024 px source for the supplied app icon; decoded locally, never downloaded.
- `Sources/MoteProbe/`: one-shot hardware diagnostic.
- `Tests/MoteCoreTests/`: unit tests for calculations and filtering.
- `Scripts/build-app.sh`: reproducible release packaging and stable signing.
- `Scripts/setup-signing.sh`: one-time local certificate guidance.
- `Scripts/build-icon.sh`: local 16–1024 px icon generation with `sips` and `iconutil`.
- `Scripts/build-dmg.sh`: reproducible compressed DMG packaging with the signed app and an `/Applications` symlink.

## Status and handoff notes (2027-01-01)

Memory work is best-effort. There is **no hard target to match Mos's ~20 MB**; the aim is to stay light, private, and simple.

Done in this pass:

- Replaced the remaining SwiftUI popover, settings form, and black-screen content with native AppKit views and view controllers. `AppModel` now publishes lightweight state notifications instead of using `@Published`.
- Mote now remains a menu-bar-only accessory app even while Settings or cleaning windows are visible, so it does not add a Dock icon.
- The release executable no longer links SwiftUI (checked with `otool -L`). This avoids its framework and rendering-cache overhead in the long-running menu-bar process.
- Settings releases both its content view controller and content view when closed. Routine system-memory sampling still never queries Mote's own footprint.
- Replaced the app icon with the supplied speedometer artwork. Its compact 1024 px Base64 source builds the complete 16–1024 px `.icns` locally.
- Local builds pass `--disable-sandbox` to SwiftPM because this Mac's compiler sandbox could not launch `swift-plugin-server`. The app has no third-party packages or macros of its own.

Verified so far:

- `make test`: 9 tests pass.
- Activity Monitor showed approximately **27–32 MB** during native-UI checks; Mote's own `phys_footprint` read approximately **25.5–36.3 MB** across menu and settings states. These metrics are not identical and vary with UI state. The earlier SwiftUI build measured 82.8 MiB menu-only RSS and 100.1 MiB after Settings on the same Mac.
- The native menu was visually checked with live memory and temperature data, and Settings opens at the top section with scrolling working.
- Black-screen cleaning opened and exited correctly. Keyboard cleaning started and stopped through the native controls.
- The installed `AppIcon.icns` matches the generated file byte for byte, and signing still uses the same `Mote Local Development` certificate and bundle ID.
- `make dmg`: DMG integrity verification passed; the mounted image contains the signed app and a working `/Applications` symlink.

## License

MIT. See [LICENSE](LICENSE).
