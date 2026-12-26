<p align="center"><img src="design/submix-logo-1024.png" width="128" alt="Submix three-fader logo"></p>

# Submix

A native macOS menu-bar mixer for controlling application audio. Requires macOS 15 or later on Apple Silicon.

The current working build is **0.6.0 (15)**. The owner has repeatedly tested the current app and confirmed it works well. Release preparation is next; no public release, signing, notarization, or installer acceptance is claimed yet.

## Using Submix

- Open the menu-bar icon for the mixer. Choose speakers or microphones using the header switcher.
- Adjust per-app volume and mute. Device rows track hardware volume changes, including changes made outside Submix.
- Click an application's output icon for **Single** or **Multi** routing. Multi requires selecting devices and clicking Apply; Cancel preserves the current route.
- Use the **1×–4×** selector for boost independently of the 0–100% app slider.
- Click the EQ icon beside an app's route to expand ten vertical bands. Choose Flat, Bass, Voice, or Warm; use the EQ switch to bypass without losing the curve.
- Import a local GraphicEQ text profile from the EQ panel for approximate ten-band headphone correction. Correction is per app, not automatically per headphone. ParametricEQ files and an online profile catalog are not supported.
- Click **Edit** to hide/show devices or apps, pin apps, and drag speakers or microphones into priority order. Automatic selection is optional in Audio settings. Device Discovery at the bottom of Edit contains paired Bluetooth connection controls; use Refresh to discover paired devices.
- The gear opens Settings in front. General includes login, meters, theme, density, icon style, and reset. Shortcuts supports recorded combinations and optional media keys with Accessibility permission. Volume shortcuts/media keys display a temporary HUD.

Boost and EQ use a hard peak ceiling. Heavy boost can distort loud material; begin with low hardware volume. Bluetooth and wired outputs can have different audible latency.

## Keyboard

With the popup focused, Up/Down selects rows, Left/Right adjusts volume, M mutes, Tab changes input/output, and Escape dismisses. Large device/app lists use pages rather than scrolling. Shortcut volume-up unmutes the target app.

## Permissions and privacy

System-audio permission enables processing of application output. Accessibility is needed only for optional media-key interception. Bluetooth access is requested when using Bluetooth discovery. Microphone controls change hardware settings; Submix does not capture microphone audio. Audio stays in transient local buffers and is never recorded or uploaded. Update checks contact GitHub only when requested.

## Build and test

```sh
xcodebuild -project Submix.xcodeproj -scheme Submix -configuration Debug -derivedDataPath /tmp/submix-preview-ui build
xcodebuild -project Submix.xcodeproj -scheme Submix -configuration Debug -derivedDataPath /tmp/submix-preview-ui test
open /tmp/submix-preview-ui/Build/Products/Debug/Submix.app
```

See [testing](docs/TESTING.md), [architecture](docs/ARCHITECTURE.md), [privacy](docs/PRIVACY.md), and the [release plan](docs/RELEASE_PLAN.md). Earlier FreeFlow release tags are historical and do not represent a finalized Submix release.
