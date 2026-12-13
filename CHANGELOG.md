# Changelog

All notable changes to FreeFlow are documented in this file. Versions follow the project phase roadmap and semantic versioning between milestones.

## [0.1.0] — Phase 0

### Added

- Native macOS 15 menu bar application foundation built with Swift 6 and SwiftUI.
- AppKit `NSStatusItem` and reusable `NSPanel` hosting the SwiftUI interface.
- Top-center panel placement on the status item's display using its usable screen frame.
- Panel toggling from the status item and dismissal by outside click or Escape.
- Native Settings and Quit functionality without a permanent Dock icon.
- Bundle metadata, local-only system-audio privacy description, asset catalog, and shared Xcode scheme.
- Unit coverage for application metadata, initial engine status, and multi-display panel positioning.
- Architecture, roadmap, progress, and testing documentation.

### Verification

- Debug application build passed.
- Four automated tests passed using direct Apple `xctest` execution.
- `xcodebuild test` was blocked by the managed environment's test-manager sandbox.
- Manual UI, appearance, notch, and multi-display verification remained pending and was documented separately; no unverified result was claimed.

[0.1.0]: https://github.com/tirthdhedhi/freeflow/releases/tag/v0.1.0
