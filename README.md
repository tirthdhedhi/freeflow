# Submix

Independent native macOS application audio control, developed from the original FreeFlow codebase. No third-party application implementation or assets are included in this tree. The existing repository URL is unchanged.

## Development build

- macOS 15+, Apple Silicon, Swift 6.
- Version 0.6.0, build 11; this is not a finalized release.
- Per-app gain/mute, saved routes, system-default tracking, reconnect recovery, pinned/ignored apps, profiles, device inspection, and native Settings.
- Multi-output, accessibility, login, and hardware matrices retain their documented acceptance requirements.
- Submix has a new bundle identity (`dev.tirthdhedhi.submix`) and URL scheme (`submix://`). macOS may require separate system-audio and menu-bar authorization. Microphone access is not requested.

```sh
xcodebuild -project Submix.xcodeproj -scheme Submix -configuration Debug -derivedDataPath /tmp/submix-independent build-for-testing
xcrun xctest /tmp/submix-independent/Build/Products/Debug/SubmixTests.xctest
open /tmp/submix-independent/Build/Products/Debug/Submix.app
```

The menu-bar control is labeled SM. Reopening the app opens its panel even if macOS hides the item. General Settings includes a link to macOS Menu Bar settings.

See [architecture](docs/ARCHITECTURE.md), [testing](docs/TESTING.md), [privacy](docs/PRIVACY.md), and [UI specification](docs/UI_SPECIFICATION.md). Earlier FreeFlow release tags are historical; there is no Submix completion tag yet.
