<p align="center">
  <img src="design/submix-logo-1024.png" width="140" alt="Submix logo" />
</p>

<h1 align="center">Submix</h1>

<p align="center"><strong>Every sound. Your control.</strong></p>

<p align="center">
  Control each app’s volume, send audio to one or multiple outputs, and shape your sound with EQ.<br />
  A native macOS mixer, right in your menu bar. Free and open source.
</p>

<p align="center">
  <a href="https://github.com/tirthdhedhi/submix/releases/download/v0.6.0-beta.1/Submix-0.6.0-15.dmg"><img src="https://img.shields.io/badge/Download_for_macOS-8aa6ff?style=for-the-badge&amp;logo=apple&amp;logoColor=white" alt="Download Submix for macOS" height="44" /></a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-15%2B-292d3e?style=flat-square&amp;logo=apple&amp;logoColor=white" alt="macOS 15 or later" />
  <img src="https://img.shields.io/badge/Apple_Silicon-arm64-292d3e?style=flat-square" alt="Apple Silicon" />
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-GPLv3-8aa6ff?style=flat-square" alt="GPL v3 license" /></a>
  <a href="https://github.com/tirthdhedhi/submix/actions/workflows/macos.yml"><img src="https://github.com/tirthdhedhi/submix/actions/workflows/macos.yml/badge.svg" alt="macOS build and tests" /></a>
</p>

<p align="center">
  <a href="https://github.com/tirthdhedhi/submix/releases/tag/v0.6.0-beta.1">Release notes</a> ·
  <a href="docs/USER_GUIDE.md">User guide</a> ·
  <a href="https://github.com/tirthdhedhi/submix/issues">Report an issue</a>
</p>

---

## A little more control over what you hear

Keep music quiet while a call stays clear. Send one app to your headphones and another to your speakers. Play through AirPods and MacBook speakers together. Adjust the mix without hunting through individual apps.

Submix brings your device controls, app volumes, routing, and EQ into one compact panel—with aligned sliders, larger click targets, and an interface that stays out of your way.

## Install

**Submix 0.6.0 Beta · macOS 15+ · Apple Silicon**

### Homebrew

```sh
brew install --cask tirthdhedhi/submix/submix
```

This single command adds the project's package source as needed and installs Submix. No separate `brew tap` step is required. If your Homebrew version requests explicit trust, run `brew trust --cask tirthdhedhi/submix/submix` and repeat the install.

### DMG download

[Download the **Submix DMG**](https://github.com/tirthdhedhi/submix/releases/download/v0.6.0-beta.1/Submix-0.6.0-15.dmg), open it, and drag **Submix** to **Applications**. Eject the installer, then launch Submix from Applications. Look for the **three-fader icon** in your menu bar.

> This beta is **not notarized**, including when installed through Homebrew. macOS may block its first launch. If you trust the download, follow the per-app **Open Anyway** instructions in the [installation guide](docs/INSTALLATION.md). No paid account is needed to use Submix.

## Quick start

1. Open the mixer and allow system-audio access when prompted.
2. Start playback in an app. Adjust its slider or click mute.
3. Click its **device icon** to select **Single** or **Multi** output.
4. Use **1×–4×** for boost, or expand **EQ** beside the route label.
5. Open **Edit** to pin apps, hide items, or drag devices into your preferred order.

**Tip:** Enable **Automatic Device Selection** in Audio settings to use your saved speaker and microphone priorities as devices become available.

## Features

### Volume, without the juggling

- **Independent app volume and mute.** Balance each app without changing the others.
- **Separate boost control.** Choose 1×, 2×, 3×, or 4× while keeping the volume slider at 0–100%.
- **Saved controls.** Keep volume, mute, boost, routing, and EQ choices across restarts.
- **Live device levels.** Speaker and microphone rows refresh when hardware volume changes outside Submix.
- **Pinned apps.** Keep inactive apps visible and ready. Hide other apps without erasing their settings.

### One output—or several

- **Single routing.** Send an app to a specific output or follow the system default.
- **Multi routing.** Select multiple outputs, then Apply. Cancel leaves your current route alone.
- **Device priorities.** Drag speaker and microphone rows in Edit to define automatic selection order.
- **Reconnect recovery.** Retain saved route intent when a selected output temporarily disappears.
- **Paired Bluetooth controls.** Connect or disconnect paired audio devices from Device Discovery at the bottom of Edit.

### Shape your sound

- **Inline ten-band EQ.** Expand the app row and adjust vertical frequency sliders.
- **Four presets.** Start with Flat, Bass, Voice, or Warm, then fine-tune the bands.
- **EQ bypass.** Compare with the original sound without losing your curve.
- **Local headphone-profile import.** Load GraphicEQ text and approximate its correction at ten bands.
- **Peak protection.** A hard ceiling bounds boosted/EQ output. Heavy boosting can still distort; start with low device volume.

Imported correction is saved **per app**. It is not automatic per-headphone correction, and there is no online profile catalog or ParametricEQ importer. Different output devices can have audible latency differences.

### Keep your hands on the keyboard

Record your own combinations for **Volume Up**, **Volume Down**, **Mute App**, and **Toggle Panel**. Duplicate assignments are rejected, Escape cancels recording, and the clear button removes an assignment immediately.

Optional **media-key control** targets the audible app and displays a temporary volume HUD. Volume-up unmutes the target app. Configure the volume step in Settings → Shortcuts.

| Key in the popup | Action |
| --- | --- |
| ↑ / ↓ | Select a row |
| ← / → | Adjust its volume |
| M | Toggle mute |
| Tab | Switch speaker/microphone view |
| Escape | Dismiss the popup |

### Make it feel at home

Choose **System, Light, or Dark** appearance, **Compact, Comfortable, or Spacious** density, and a menu-bar icon style. Settings opens directly in front. Controls use subtle hover feedback and borderless selection; long device/app lists use pages instead of scrolling.

## Local audio. Explicit permissions.

Submix processes audio on your Mac in transient buffers. It does not record audio to disk or upload it.

| Permission | Used for |
| --- | --- |
| System audio | Processing application output |
| Accessibility — optional | Intercepting hardware media keys |
| Bluetooth — optional | Discovering and connecting already-paired audio devices |

The microphone view changes hardware selection and supported input levels. **Submix does not capture microphone audio.** Update checks contact GitHub only when you request them, and installation is manual. Read the [privacy documentation](docs/PRIVACY.md) for details.

## Build from source

Use Xcode with Swift 6 and a compatible macOS SDK. Clone this repository, then run:

```sh
git clone https://github.com/tirthdhedhi/submix.git
cd submix
xcodebuild -project Submix.xcodeproj -scheme Submix \
  -configuration Debug -derivedDataPath /tmp/submix-dev build
open /tmp/submix-dev/Build/Products/Debug/Submix.app
```

Run the automated suite:

```sh
xcodebuild -project Submix.xcodeproj -scheme Submix \
  -configuration Debug -derivedDataPath /tmp/submix-dev test
```

The repository, app branding, and URL scheme use **Submix**. Older historical release tags predate the current Submix identity.

## Documentation

| For users | For contributors |
| --- | --- |
| [Installation and updates](docs/INSTALLATION.md) | [Contributing](CONTRIBUTING.md) |
| [User guide](docs/USER_GUIDE.md) | [Architecture](docs/ARCHITECTURE.md) |
| [Troubleshooting](docs/SUPPORT.md) | [Testing and validation](docs/TESTING.md) |
| [URL automation](docs/AUTOMATION.md) | [Distribution and DMG packaging](docs/DISTRIBUTION.md) |
| [Privacy](docs/PRIVACY.md) | [Release plan](docs/RELEASE_PLAN.md) |
| [Changelog](CHANGELOG.md) | [Brand assets](design/README.md) |

## Contribute or get help

Found a bug? [Open an issue](https://github.com/tirthdhedhi/submix/issues/new/choose) with your macOS version, Submix build, audio setup, and reproduction steps. Please leave out private identifiers and recorded audio.

Contributions are welcome—see [CONTRIBUTING.md](CONTRIBUTING.md). For sensitive reports, follow [SECURITY.md](SECURITY.md).

## License

Submix is free and open source under **[GNU GPL v3.0 only](LICENSE)**. Contributions are distributed under the same license.
