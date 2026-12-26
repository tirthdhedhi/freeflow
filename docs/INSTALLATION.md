# Installation

## Requirements

- macOS 15 or newer on Apple Silicon (arm64).
- A release DMG containing Submix.app, or Xcode to build locally.
- Intel Macs are not supported by the current build configuration.

## Release downloads

Download the DMG from this repository's GitHub Releases **when a release is published**. Open the disk image and drag Submix to the Applications shortcut. Eject the image, then open Submix from Applications. First-launch instructions appear on the installer background; detailed Install.txt and the GPL license are inside Submix.app/Contents/Resources (Finder → Show Package Contents). A local candidate does not mean a public release exists. Submix is a menu-bar app and does not normally show a Dock icon. The default menu-bar mark is three faders.

The current release route is an ad-hoc-signed, non-notarized public beta, without paid Developer ID membership. macOS may block a downloaded app on first launch. Only if you trust the source, use the per-app **Open Anyway** control in System Settings → Privacy & Security after attempting to launch it. Managed Macs may disallow exceptions. Do not disable Gatekeeper globally or use quarantine-removal scripts. See Apple's instructions: https://support.apple.com/en-us/102445.

If a checksum accompanies the archive, run `shasum -a 256` on your DMG download and compare it with the release's published SHA-256 value.

## Permissions

- **System audio:** allow the macOS audio-recording permission when processing application output. Names vary by macOS version; it may appear under Screen & System Audio Recording.
- **Accessibility:** optional, required for media-key interception. Enable it in Privacy & Security → Accessibility, then return to Submix.
- **Bluetooth:** optional, requested for paired-device discovery under Edit. Pair devices in macOS first.
- **Microphone:** not requested. The input view changes hardware selection/levels without recording microphone PCM.

## Updates and uninstall

Check for Updates is manual and depends on a published GitHub Release. Quit the old version before replacing Submix.app in Applications. Keep the bundle identity unchanged to retain saved settings. Permission grants may need review after replacing an ad-hoc build.

To uninstall, disable Launch at Login and optional media-key control, quit Submix, then remove Submix.app. Settings are local to `dev.tirthdhedhi.submix` and are not automatically erased. Reset Saved Audio Settings is available in General; it does not reset all macOS permissions.

## Homebrew

The official project tap is https://github.com/tirthdhedhi/homebrew-submix.

```sh
brew install --cask tirthdhedhi/submix/submix
```

If your Homebrew version requires explicit trust, use `brew trust --cask tirthdhedhi/submix/submix` and retry. The cask requires Apple Silicon and macOS 15+, pins the published DMG's SHA-256, and installs Submix.app. It does not remove quarantine or provide notarization. Resolve any existing manual installation before installing; do not force-overwrite a running app.

Update with `brew update` and `brew upgrade --cask tirthdhedhi/submix/submix`. Quit before uninstalling with `brew uninstall --cask submix`. Saved preferences are not intentionally removed.
