# Submix release preparation

## Accepted baseline

On 2026-12-26 the owner confirmed repeated testing and satisfactory behavior of the current app. Features are frozen for release preparation. Current bundle metadata is 0.6.0/build 15; the public release version is still to be selected. Do not announce 1.0 or tag a release until the final artifact is validated.

## Release sequence

The non-notarized beta route is selected. Steps referring to Developer ID/notarization apply only to a future signed release; for this beta, retain ad-hoc signing, verify the checksum, and provide the per-app first-launch instructions.

1. Review the accumulated source changes, preserve unrelated work, and commit a coherent baseline. Confirm the target branch and remote. Resolve CI failures before publication.
2. Choose a public-beta or stable release and its version; increment the build and keep Xcode settings, Info.plist, changelog, package name, and release notes consistent.
3. Run the automated suite and an optimized Release build from that exact commit. Repeat a short audio smoke test because the owner acceptance was on development builds.
4. Check Developer ID availability and an existing notary Keychain profile. Use `docs/DISTRIBUTION.md` and `scripts/package-release.sh`; do not put credentials in Git. Ad-hoc development signing is not equivalent to notarized distribution.
5. Package, notarize, staple, and verify the final app. Produce a ZIP and checksum. Use the selected branded DMG; ZIP output is optional.
6. Install the downloaded/quarantined artifact into Applications on a clean account or another Mac. Check first-launch audio permission, Bluetooth permission, Accessibility opt-in, menu-bar presence, settings focus, login behavior, quit/relaunch, and saved settings.
7. Prepare a GitHub Release with requirements, installation steps, permissions, screenshots, limitations, checksum, and support links. Review the concrete artifact and release text before publication.
8. Publish the chosen commit/tag and release, verify downloads and the in-app Check for Updates response, and retain the previous working artifact for rollback.

## Release notes to include

Per-app volume/mute and independent 1x–4x boost; single/multi-device routing; device priority, hiding and pinning; inline ten-band EQ and bypass; local GraphicEQ import; recorded shortcuts, media keys and HUD; live hardware-volume refresh; theme/density/icon preferences; paired Bluetooth controls under Edit.

## Limitations to disclose

- macOS 15+, Apple Silicon; other architectures are not supported by the current build configuration.
- Hard peak limiting can distort heavily boosted audio.
- GraphicEQ correction is approximate, per app, limited to ten bands and ±12 dB; no automatic per-headphone profile switching or online catalog.
- Different output devices may have audible latency differences.
- Media-key interception requires Accessibility permission; Bluetooth discovery requires Bluetooth authorization.
- Updates are manually requested and installation is manual; no silent updater.
- Device hardware-volume capabilities vary; software output gains apply to audio Submix manages.

## Planning decisions

Choose beta versus stable version, Developer ID/notary availability, DMG distribution, and whether to publish from the existing GitHub repository. These are planning inputs, not completed release actions.


## Build 15 candidate validation

Debug automated tests and optimized Release build passed on 2026-12-26. `scripts/package-release.sh` produced `Submix-0.6.0-15.zip`; its SHA-256 checksum verified. Code-signature verification passed with ad-hoc signing (`TeamIdentifier` unset), which is not Developer ID distribution signing. No valid signing identities were found in the current keychain check. Publication, tags, notarization and clean-installed final-artifact validation remain pending.


## Current distribution decision — 2026-12-26

The maintainer does not currently have paid Apple Developer Program membership. Prepare the first public beta as an ad-hoc-signed, non-notarized DMG with a checksum and explicit first-launch instructions. Developer ID signing/notarization is a future upgrade, not a prerequisite for this beta route. Downloaded-artifact launch still needs checking. A custom Homebrew tap is planned only after a release asset is published; it is not currently available. License: GPL-3.0-only.


The selected public installer format is a branded DMG, with drag-to-Applications layout, Install.txt, included GPL license, and SHA-256 checksum. The package remains not notarized. Homebrew can reference this same versioned DMG after publication.
