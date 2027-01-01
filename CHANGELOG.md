# Changelog

## [0.6.0-beta.3] — build 17 (2027-01-01)

- Fix in-app **Check for Updates** to read GitHub's published releases list (including pre-releases) instead of `/releases/latest`, which previously returned HTTP 404 for beta releases.
- Compare SemVer versions (with numeric pre-release ordering) and packaged build numbers (`CFBundleVersion`) so beta-to-beta and beta-to-stable updates are detected accurately without falsely re-prompting for the installed build.
- Skip draft releases and enforce trusted `https://github.com/tirthdhedhi/submix/releases/` links.
- Add unit tests covering pre-release ordering, build-number comparison, downgrades, drafts, untrusted URLs, and core version bumps.

## [0.6.0-beta.2] — build 16 (2026-12-28)

- Choose device icons from the product name instead of treating every Bluetooth device as AirPods Pro.
- AirPods Max uses the over-ear `airpodsmax` symbol; other Bluetooth devices fall back to headphones.

## Unreleased — DMG packaging

- Added a reproducible branded drag-to-Applications DMG with installation instructions, included GPL license, and SHA-256 checksum.
- Selected DMG as the public installer format; no notarization or publication is implied.


## Unreleased — accepted feature batch (2026-12-26)

- Applied approved Submix three-fader branding to app icons, default menu-bar icon, popup header, About, README, and reusable SVG/PNG release assets.

Owner-reported repeated manual testing is complete on the development setup. Final automated tests passed. Release-candidate metadata is 0.6.0/build 15; no release tag has been created for this batch.

- View-aware Edit, drag priority for speakers/microphones, app/device hiding, and paired-device discovery under Edit.
- Wider aligned mixer, hover feedback, borderless controls, compact Single/Multi routing and scroll-free pagination.
- Five-tab Settings, immediate settings activation, recorded shortcuts, keyboard navigation, optional media keys and volume HUD.
- Independent 1x–4x boost and 0–100% volume, inline ten-band EQ, presets, bypass retaining curves, and approximate local GraphicEQ import.
- Theme, density, and menu-bar icon preferences.
- Corrected multi-output aggregate channel mapping, Bluetooth launch privacy metadata, shortcut-clear refresh, and live hardware-volume/mute reads with channel fallback.
- Saved-state migration preserves existing boosted levels. Signing, notarization, installer validation, and publication remain release tasks.

Earlier entries below describe historical development increments.

All notable changes to Submix are documented in this file. Versions follow the project phase roadmap and semantic versioning between milestones.

## [Unreleased] — Submix 0.6.0 development, build 14

### Hidden items and borderless controls

- Keep hidden outputs visible as dimmed edit rows with reversible eye/crossed-eye buttons and inspector access.
- Add persistent app visibility independent of ignore policy; hidden apps retain their audio control/routing intent.
- Show saved apps with pin and eye controls in edit mode, including inactive hidden apps.
- Remove the custom slider focus outline and disable mixer focus effects while preserving keyboard/accessibility adjustments.
- Debug/Release builds and 44 tests passed; manual appearance/interaction acceptance remains pending.

## Previous responsive panel increment — build 13

### Responsive panel

- Measure the mixer’s natural height and resize the native panel as visible content changes.
- Remove mixer scrolling; use Previous/Next pages only when content exceeds the current display height.
- Recalculate the available height on each display/open.

## Previous compact mixer increment — build 12

### Compact mixer UI

- Implement the user-provided Submix preview as a native 468-point dark mixer with output/input tabs, current device summaries, compact device/app rows, periwinkle faders, live meters, routing popovers, and edit controls.
- Connect output selection to the macOS default and device faders to hardware/software volume. Add input device selection and available hardware level controls without capturing microphone audio.
- Add keyboard/accessibility-adjustable custom faders and a saved application-meter visibility preference.
- Preserve advanced Settings, routing recovery, pinned apps, and explicit multi-output Apply/Cancel.
- Build 12 remains a development increment; manual UI/input/output acceptance remains pending.

## Previous identity increment — build 11

### Submix identity

- Restore the independent original application lineage and adopt Submix branding, bundle identity, URL scheme, project/scheme/test names, and original artwork.
- Preserve the independently implemented native interface and audio engine.
- Keep reopen-to-panel access and provide a macOS Menu Bar settings link.
- Earlier release entries describe the original FreeFlow development history.

## Previous development increment — build 10

### Interface specification implementation

- Implement seven-section Settings navigation: General, Applications, Profiles, Shortcuts, Devices, Permissions & Updates, and About.
- Add expandable application cards, live signal meters, ignored/error/fallback states, pinned-app configuration, and profile selection.
- Add single-output routing popovers and staged multi-output selection with Apply/Cancel and latency/interruption notices.
- Add detailed device volume cards, hidden-device restoration, and an inspector with read-only formats and secondary diagnostics.
- Add reset, delete, and profile replacement confirmations plus automation help.
- Use explicit permission/update states, invalidate the selected profile after edits, and reject duplicate shortcut bindings.
- Preserve panel interaction with child popovers/sheets and include inactive pinned apps in panel sizing.
- Split process discovery into smaller expressions to address the GitHub compiler type-check failure.
- Add an isolated UI render harness; Debug/Release builds and 41 tests pass. Native background navigation is checked; text entry, confirmations, keyboard/VoiceOver, and audio-route acceptance remain manual.


### Added

- Pinned/ignored saved applications, individual reset, named profiles, and v1/v2-compatible unified version-3 preferences.
- Login-item controls, configurable global shortcuts, permission status, retry, and lifecycle recovery.
- Multi-output route selection, stacked aggregate fan-out, secondary-device drift compensation, independent software device gains, and PCM format guards.
- Device inspector, favorites/hiding, supported hardware volume, signal meters, and clipping counts.
- Automation URL commands, manual update checking, original icons, packaging/checksum scripts, CI, and synthetic DSP/process performance tools.

### Changed

- Refined the menu panel with a single clear volume control, compact multi-output action, quieter section surfaces, and inactive-only pinned summaries.
- Reorganized Settings into native General, Shortcuts, and Apps tabs with compact saved-app controls and friendly route names instead of raw device UIDs.

### Acceptance

- Debug/Release builds and 38 automated tests passed; ad-hoc ZIP/checksum packaging verified.
- Implementation increment only; no v0.6.0 tag. Multi-output hardware, native UI/accessibility, login, automation delivery, stress/soak, and Developer ID/notarization acceptance remain pending. See docs/BACKLOG.md.


## [0.5.1] — Saved settings

### Added

- Local versioned settings for per-app volume, mute, and route intent, restored using owning application identity across process and Submix relaunches.
- Shared controls for helper processes belonging to the same app, without changing other apps.
- Reset Saved App Settings in Settings, including reset of current controls and routes.
- Initial gain/mute applied before render startup to avoid a full-volume first buffer during restoration.
- Safe handling of unreadable settings and preservation of unsupported newer formats until explicitly reset.

### Validation status

- Release metadata: 0.5.1, build 8.
- Debug build, build-for-testing, ad-hoc signature verification, and all 28 automated tests passed.
- User confirmed saving and restoring work correctly. Separate manual reset-dialog and broader hardware checks remain pending. Phase 5 has not started.


## [0.5.0] — Phase 4

### Added

- Automatic 1.5-second discovery reconciliation alongside Core Audio change notifications, leaving manual refresh as a recovery action.
- Remembered application rows that remain available while playback is paused and resume capture automatically when audio returns.
- Stable route intent that distinguishes following the system default from pinning an application to a persistent device UID.
- Automatic per-application restart when the default output changes, with safe fallback when a selected device disappears and automatic restoration when it reconnects.
- A System Default route option and an explicit fallback status message when a pinned device is unavailable.
- Deterministic tests for default tracking, missing-device fallback, and preferred-device restoration.

### Fixed

- Require explicit Core Audio property value types to prevent optional generic inference from returning invalid defaults, transport, sample-rate, and running-state values.
- Leave unresolved System Default routes unavailable rather than guessing the built-in speakers.

- System Default no longer falls through to the first alphabetically discovered virtual or USB device when Core Audio briefly omits its default marker.

### Verification

- User confirmed all nine final hardware checks passed: default switching, pinned isolation, reconnect recovery, independent controls, paused controls, automatic discovery, rapid switching, quit cleanup, and relaunch.
- Broader USB/HDMI, format-rate, accessibility, and long-duration matrices remain separate pending checks.

## [0.4.0] — Phase 3

### Added

- Independent click-free volume and mute processing for every active audio application.
- Concurrent per-process capture sessions, controls, status, statistics, and failure isolation.
- Application ownership resolution that presents Dia and other nested browser/Electron helpers with the correct outer application name and icon.
- Functional per-application output selection as an early foundation for the Phase 4 routing milestone.

### Verification

- Debug application and test builds passed; all 15 automated tests passed.
- The user confirmed independent controls with concurrent Dia and Spotify audio, correct Dia identity, multiple output discovery, and successful AirPods routing.
- Device removal/reconnection and persisted routes remain Phase 4/7 work and are not claimed by this release.

## [0.3.0] — Phase 2

### Added

- User-initiated, process-specific Core Audio capture through a private process tap and private aggregate device.
- Allocation-free PCM pass-through to the default output with lock-free callback and frame diagnostics.
- Per-application start/stop controls, live capture status, permission guidance, and automatic teardown when the source process exits.
- Deterministic tests for audio-buffer copying, callback accounting, and capture failure guidance.
- Click-free Float32/Float64 gain and mute processing with normalized sliders, mute controls, and synthetic PCM tests.
- A per-application output-device picker that restarts the currently managed stream against the selected persistent Core Audio device UID.
- Concurrent capture sessions and independent volume, mute, status, watchdog, and destination state for every discovered audio application.

### Fixed

- Selected the process-tap input streams after physical-device input streams in duplex aggregate devices, preventing silent pass-through.
- Added sample-aware interleaved/noninterleaved channel conversion between tap and hardware buffer layouts.
- Built the tap into the aggregate's initial composition, enabled maximum-quality drift compensation, waited for the aggregate to become alive before starting I/O, and zero-filled output buffers before rendering.
- Hid Submix's private aggregate device and its own render process from discovery results.
- Removed the misleading play-shaped engine toggle and automatically starts audio management for an active application, keeping volume and mute available without a separate pass-through action.
- Added a bounded startup watchdog so a tap that receives no callbacks stops cleanly, restores normal playback, and reports an actionable error instead of remaining stuck at “Starting audio controls.”
- Refined application cards with a full-width volume control, percentage, mute state, and functional output selection; applications now appear before the device inventory.
- Forced aggregate I/O startup and separated process-wide capture from the selected destination device, preventing a valid process tap from remaining idle or listening only to audio already bound for the destination.
- Resolved nested browser and Electron audio helpers to the outermost owning application name and icon, including Dia instead of its generic helper process.
- Added executable-path identity fallback for audio helper PIDs that AppKit does not register as running applications.

### Verification

- Debug application and test builds passed; 15 automated tests passed using direct Apple `xctest` execution.
- The user confirmed system-audio permission, audible pass-through, callback delivery, application discovery, multiple output discovery, concurrent Dia and Spotify operation, and routing to AirPods.
- No recording, persistence, or transmission of captured PCM was introduced.

## [0.2.1] — Phase 1.1

### Fixed

- Separated the panel into fixed header and footer regions with an independently scrolling content region, preventing application rows from overlapping controls.
- Constrained adaptive panel sizing and positioning to each display's usable frame.

### Added

- Centralized native design tokens for spacing, typography, semantic colors, radii, icons, and panel dimensions.
- Reusable section, output-device-row, and active-application-row components.
- Compact discovery loading, success, and error states with a functional refresh command.
- Actual running-application icons, transport-specific device symbols, polished empty states, accessibility labels, and keyboard shortcuts.
- Automated panel growth, screen-constraining, and oversized-panel positioning coverage.

### Verification

- Debug application and test builds passed.
- Nine automated tests passed using direct Apple `xctest` execution.
- `xcodebuild test` remained blocked by the managed environment's test-manager sandbox.
- Manual menu-bar visual validation, light/dark appearance, keyboard focus, and multi-display checks remain pending because the managed GUI surface could not attach to the agent-only application.

## [0.2.0] — Phase 1

### Added

- Read-only discovery of Core Audio output devices using stable device UIDs.
- Device name, transport, output channel count, nominal sample rate, and default-device presentation.
- Discovery of applications with active output audio using public Core Audio process objects.
- Listener-backed refresh for device/process arrival, removal, and running-output state changes.
- Main-actor observable discovery state, failure presentation, and deterministic listener teardown.
- Unit coverage for state lifecycle and errors plus a live Core Audio enumeration smoke test.

### Verification

- Debug build and test build passed.
- Seven automated tests passed using direct Apple `xctest` execution.
- `xcodebuild test` remained blocked by the managed environment's test-manager sandbox after successfully compiling the test bundle.
- Manual built-in/Bluetooth/USB/HDMI hot-plug verification remains pending in `docs/TESTING.md`.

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

[0.1.0]: https://github.com/tirthdhedhi/submix/releases/tag/v0.1.0
[0.2.0]: https://github.com/tirthdhedhi/submix/releases/tag/v0.2.0
[0.2.1]: https://github.com/tirthdhedhi/submix/releases/tag/v0.2.1
[0.3.0]: https://github.com/tirthdhedhi/submix/releases/tag/v0.3.0
[0.4.0]: https://github.com/tirthdhedhi/submix/releases/tag/v0.4.0


### Unreleased — combined sound/UI controls

- Added per-app 1x–4x boost with a hard peak ceiling, ten-band EQ, four presets, and approximate local GraphicEQ profile import.
- Added paired Bluetooth audio connection controls, transient volume HUD, theme/density/icon preferences, and scroll-free Settings content.
- Hardware, connection authorization, and visual acceptance remain pending; no release tag created.
