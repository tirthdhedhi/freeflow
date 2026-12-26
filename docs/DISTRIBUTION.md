# Distribution

Run `scripts/package-release.sh /tmp/submix-distribution` to build Release, verify its code signature, create a ZIP, and produce a SHA-256 checksum. The default project signature is ad-hoc: this is suitable for local validation, not a notarized public release.

For distribution, supply a Developer ID identity through `SUBMIX_SIGNING_IDENTITY` and an existing Keychain notary profile through `SUBMIX_NOTARY_PROFILE`. No credentials belong in the repository. The script signs with hardened runtime, submits to Apple, staples and validates the ticket, recreates the ZIP, and regenerates the checksum. It does not create credentials or change account settings.

Earlier development checks found zero valid code-signing identities; availability must be checked again during release preparation. Developer ID and notarization remain blocked. Validate installation, permission attribution, launch at login, quarantine/Gatekeeper, and updates from the final installed location before publishing a release.

Settings checks GitHub for the latest published release only when requested, validates the returned release URL, and offers a manual download link for a newer version. Tags without GitHub Releases are not advertised by that endpoint. No self-updater or unchecked executable download is included.

The application icon is original vector artwork rendered by `scripts/generate-icons.swift`; the menu-bar template is independently drawn with AppKit. Regenerate icons by passing the AppIcon.appiconset directory as the script's argument.


See [release plan](RELEASE_PLAN.md) for the accepted feature baseline, artifact checks, and pending publication decisions. Owner acceptance of development behavior does not by itself verify the final signed installer.


Submix logo refresh: `design/submix-logo.svg` is the scalable three-fader mark. `scripts/generate-icons.swift` independently renders the matching charcoal/periwinkle macOS icon family. The default menu-bar style is a monochrome three-fader template; alternative user-selected styles remain available.


## Current distribution decision — 2026-12-26

The maintainer does not currently have paid Apple Developer Program membership. Prepare the first public beta as an ad-hoc-signed, non-notarized ZIP with a checksum and explicit first-launch instructions. Developer ID signing/notarization is a future upgrade, not a prerequisite for this beta route. Downloaded-artifact launch still needs checking. A custom Homebrew tap is planned only after a release asset is published; it is not currently available. License: GPL-3.0-only.
