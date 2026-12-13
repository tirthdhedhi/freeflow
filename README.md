# FreeFlow

**Your audio. Your freedom.**

FreeFlow is an independently designed native macOS menu bar application intended to give users per-application control over volume, mute state, and audio output routing. Audio processing will remain entirely on the Mac.

## Status

Phase 1 is implemented, with the refined native interface and reusable design system shipped in version 0.2.1. FreeFlow uses public Core Audio APIs to discover output devices and applications currently producing output audio, keeps those lists current with property listeners, and presents read-only device capabilities in an adaptive, scrollable menu panel. Audio capture, processing, volume control, and routing are **not implemented**.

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

