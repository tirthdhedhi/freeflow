# Contributing to Submix

Submix is a Swift 6, macOS 15+ menu-bar audio utility targeting Apple Silicon. Contributions are licensed under GPL-3.0-only, as described in LICENSE. Submit only work you have the right to contribute, and preserve applicable notices.

## Development

Use Xcode with a macOS SDK supporting the project's APIs. Open `Submix.xcodeproj` and select the Submix scheme. Build and test from the repository root:

```sh
xcodebuild -project Submix.xcodeproj -scheme Submix -configuration Debug -derivedDataPath /tmp/submix-dev build
xcodebuild -project Submix.xcodeproj -scheme Submix -configuration Debug -derivedDataPath /tmp/submix-dev test
```

On CI without a signing identity, use `build-for-testing CODE_SIGNING_ALLOWED=NO` and the Apple `xctest` runner as shown in `.github/workflows/macos.yml`. The development signature is ad-hoc. Do not commit Xcode user settings, certificates, credentials, or generated builds.

## Pull requests

Open an issue for a major behavior change before implementation. Use a focused branch, explain the problem and resulting behavior, and describe validation. Update documentation when controls, permissions, persistence, or behavior change. Run relevant tests and a Release build before requesting review. Report hardware results separately from simulated or unit tests.

## Audio constraints

Audio callbacks must not allocate, block, perform I/O, log, call UI or hop actors. Preallocate processing state and use bounded real-time operations. Preserve stable device UIDs and per-app identity. On failure or quit, tear down taps/aggregates and restore ordinary playback. Never record or transmit captured audio.

## UI constraints

Keep controls borderless when clicked or selected; use hover/focus fills rather than outlines. Align faders and shortcut columns. Use bounded pages rather than scrolling. Preserve microphone symbols for input mute and keep device management under Edit.

See `docs/ARCHITECTURE.md`, `docs/TESTING.md`, and `docs/RELEASE_PLAN.md` for context. Never publish a tag or package as verified based only on a development build.
