# Submix 0.6.0-beta.3 — build 17

Submix is a native macOS menu-bar mixer with independent app volume, mute, output routing and sound controls.

## What’s new in beta.3

- In-app **Check for Updates** now checks GitHub's published releases list (including pre-releases) instead of `/releases/latest`.
- Version checking now compares SemVer pre-release identifiers and packaged build numbers so future betas and stable releases show up accurately without nagging about the installed build.
- Draft releases and untrusted release URLs are ignored.

## Previously in beta.2

- Device icons follow the product name: AirPods Max uses the over-ear Max symbol instead of the in-ear Pro glyph.
- Other Bluetooth devices fall back to headphones rather than AirPods Pro.

## Highlights

- Single or multiple outputs per app, including AirPods and MacBook speakers together.
- Independent 1x–4x boost and 0–100% volume, inline ten-band EQ, presets and bypass.
- Approximate local GraphicEQ headphone-profile import.
- Drag speaker/microphone priority, hide/show controls and app pinning in Edit.
- Recorded shortcuts, keyboard navigation, optional media keys and volume HUD.
- Live device-volume refresh, five-tab Settings, appearance options and approved Submix branding.

## Requirements and permissions

macOS 15 or later, Apple Silicon. System-audio permission enables app processing. Optional media keys require Accessibility; paired-device discovery requires Bluetooth access. Microphone controls do not capture microphone audio.

## Known limits

Boost uses a hard peak ceiling and can distort loud audio. Different outputs may have audible latency differences. Imported correction is approximate and per app, without an online catalog or automatic headphone matching. Updates and installation are manual.

## Candidate status

The owner has accepted development behavior after repeated testing. The initial beta will be ad-hoc signed and not notarized. Final downloaded-artifact launch must be checked before publishing. Paid Developer ID signing/notarization can be added later; do not describe this package as notarized.


## Current distribution decision — 2026-12-26

The maintainer does not currently have paid Apple Developer Program membership. Prepare the first public beta as an ad-hoc-signed, non-notarized DMG with a checksum and explicit first-launch instructions. Developer ID signing/notarization is a future upgrade, not a prerequisite for this beta route. Downloaded-artifact launch still needs checking. A custom Homebrew tap is planned only after a release asset is published; it is not currently available. License: GPL-3.0-only.


The selected public installer format is a branded DMG, with drag-to-Applications layout, Install.txt, included GPL license, and SHA-256 checksum. The package remains not notarized. Homebrew can reference this same versioned DMG after publication.
