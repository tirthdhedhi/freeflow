# FreeFlow

**Your audio. Your freedom.**

FreeFlow is an independently designed native macOS menu bar application intended to give users per-application control over volume, mute state, and audio output routing. Audio processing will remain entirely on the Mac.

## Status

Phase 4 is implemented in version 0.5.0 (build 6). FreeFlow uses public Core Audio process taps and private aggregate devices to discover and concurrently manage applications producing audio, apply independent click-free volume and mute controls, render transient PCM to selected outputs, and cleanly restore ordinary playback on teardown or failure. UID-based routing, default-output tracking, and device recovery are implemented; persistent settings are next.

## Goals and planned features

- Discover applications producing audio and available built-in, Bluetooth, USB, and HDMI devices.
- Control volume and mute independently for each application.
- Route each application to one or several output devices.
- Persist routes by application identity and stable device UID, recover from device changes, and optionally launch at login.
- Restore normal system audio whenever management ends.

See [docs/ROADMAP.md](docs/ROADMAP.md) for phased delivery and acceptance criteria.

## Technology

Swift 6, SwiftUI, AppKit, Core Audio, AudioToolbox, and AVFoundation. An AppKit status item presents the SwiftUI interface in a custom top-center panel. Future capture is planned around public Core Audio process-tap APIs. There are no third-party dependencies, backend services, accounts, or databases.

## Requirements

- macOS 15.0 or newer
- Apple Silicon Mac for the current development configuration
- Xcode 16 or newer with a macOS SDK

## Development setup

Open `FreeFlow.xcodeproj` in Xcode and select the shared **FreeFlow** scheme. A paid developer account is not required: local builds use Xcode's ad-hoc “Sign to Run Locally” identity.

Build and test from the repository root using a project-local derived-data directory:

```sh
xcodebuild -project FreeFlow.xcodeproj -scheme FreeFlow -configuration Debug -derivedDataPath DerivedData build
xcodebuild -project FreeFlow.xcodeproj -scheme FreeFlow -configuration Debug -derivedDataPath DerivedData test
```

After building, launch with:

```sh
open DerivedData/Build/Products/Debug/FreeFlow.app
```

## Privacy

FreeFlow will process audio locally and will never record, retain, or transmit captured audio. The app includes the system-audio capture purpose string needed by future work but does not request capture access in Phase 0. It does not request microphone access.


Phase 4 hardware acceptance passed on the user’s speakers/AirPods setup. Broader hardware, format, and accessibility matrices remain pending.

## Saved app settings (v0.5.1, build 8)

Volume, mute, and output choices are saved locally and restored when each app is discovered again, including after app or FreeFlow relaunch. System Default continues following macOS; a missing pinned output retains its preferred UID for automatic restoration. Settings → Reset Saved App Settings clears saved choices and returns live controls to full volume, unmuted, on System Default. Apps without a stable identity remain session-only. No audio is stored.

The v0.5.0 tag identifies finalized Phase 4 (build 6). Saved settings are finalized in v0.5.1/build 8 following user-confirmed saving/restoration; Phase 5 remains on hold.

## Current development build — 0.6.0/build 10

The non-optional backlog is approved. New controls include pinned/ignored apps, saved-app editing, profiles, launch at login, configurable shortcuts, device inspection/organization/volume, multi-output routing, meters, automation URLs, and manual update checks. This build is not a finalized v0.6.0 release.

See [backlog and limitations](docs/BACKLOG.md), [automation](docs/AUTOMATION.md), [privacy](docs/PRIVACY.md), and [distribution](docs/DISTRIBUTION.md). New hardware/UI acceptance and distribution credentials remain outstanding.

The supplied UI specification is implemented with seven Settings sections, expandable app controls, routing popovers, staged multi-output selection, device inspection, and confirmations. Run `scripts/render-ui.sh` for isolated SwiftUI layout fixtures in `/tmp/freeflow-ui-renders`; it never starts capture. Launch the current test build from `/tmp/freeflow-ui/Build/Products/Debug/FreeFlow.app`. Native foreground interaction, accessibility, and hardware acceptance remain pending.
