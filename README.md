# FreeFlow

**Your audio. Your freedom.**

FreeFlow is an independently designed native macOS menu bar application intended to give users per-application control over volume, mute state, and audio output routing. Audio processing will remain entirely on the Mac.

## Status

Phase 3 is implemented in version 0.4.0. FreeFlow uses public Core Audio process taps and private aggregate devices to discover and concurrently manage applications producing audio, apply independent click-free volume and mute controls, render transient PCM to selected outputs, and cleanly restore ordinary playback on teardown or failure. UID-based output selection is available as an early Phase 4 foundation; device recovery and persistent routes remain in progress.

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


Phase 4 validation: System Default property reads now use explicit Core Audio value types. Hardware switching acceptance is pending; the app remains v0.4.0 (build 5), and v0.5.0 is not finalized.
