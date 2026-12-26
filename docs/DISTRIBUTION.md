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


## Branded DMG (selected distribution format)

The maintainer selected a DMG for public distribution. A disk image does not require paid Apple membership and does not confer notarization.

```sh
scripts/package-release.sh /tmp/submix-distribution
scripts/create-dmg.sh /tmp/submix-distribution/build/Build/Products/Release/Submix.app /tmp/submix-distribution
```

`create-dmg.sh` uses built-in AppKit, Finder and hdiutil. Finder automation may require local authorization. It creates a charcoal/periwinkle background, positions Submix and the Applications shortcut, includes Install.txt and the GPL license, converts to a compressed read-only image, verifies the image, and emits a SHA-256 file with a relative filename. Work volumes are detached on exit. The standalone script verifies the app signature before copying it; signing/notarizing the app remains separate. To distribute a future notarized image, add the appropriate Developer ID/notary steps and verify the resulting artifact rather than relabeling this ad-hoc DMG.

Final acceptance should mount the finished DMG, verify its app signature and Applications link, copy to Applications, eject, and launch the copied app. The local DMG layout/integrity check does not substitute for checking first launch of a browser-downloaded artifact.


Installer layout refinement: the volume root contains only Submix.app and the Applications shortcut (plus Finder metadata), preventing exposed support folders when Show Hidden Files is enabled. Background, installation text and GPL license are embedded in the staged app resources, then that staged app is re-signed and verified. The DMG builder currently supports the ad-hoc beta workflow; it explicitly refuses an existing notarization-profile flow because modifying app resources would invalidate an earlier notarization. Do not use it to wrap an already-notarized app without changing the signing/notarization sequence.


Retina installer revision: the background is now a multi-resolution TIFF with 720×440 at 1x and 1440×880 at 2x, both representing the same 720×440-point layout. Icon backing boxes were removed at the maintainer’s request; the volume remains a simple app-to-Applications layout.
