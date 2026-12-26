# Progress

## Current status — 2026-12-26

The owner reports repeated testing of the current app and confirms it is working well. This supersedes earlier session notes that deferred general manual acceptance. AirPods plus MacBook speaker Multi playback was explicitly confirmed. Debug builds and the final automated test run passed, including boost/volume independence, EQ bypass/restore, legacy gain migration, and saved-state serialization. This is owner-reported acceptance on the development setup, not a separately recorded device matrix, VoiceOver audit, or clean-machine installer test.

Version metadata remains 0.6.0/build 14. Release version selection, final Release build, signing, notarization, packaging, clean installation, release notes, and publication are release-preparation work. No new version tag or public release is claimed. See [release plan](RELEASE_PLAN.md).

Earlier entries below are historical and retain their original validation limits.


- **Current scope:** Phase 4 finalized at v0.5.0/build 6; saved app settings finalized at 0.5.1/build 8. Phase 5 remains on hold.
- **Completed:** Phase 0 foundation; Phase 1 discovery; Phase 1.1 design system; Phase 2 capture; Phase 3 independent gain/mute; concurrent process sessions; automatic discovery reconciliation; paused-application retention; stable system-default or UID route intent; automatic default-change migration; missing-device fallback and preferred-device restoration; outermost application identity resolution for nested audio helpers.
- **Pending:** Manual light/dark, keyboard/focus, Reduce Motion, multiple-resolution and multi-display review; device arrival/removal and route-recovery matrix across built-in, Bluetooth, USB, and HDMI hardware.
- **Build status:** Passed (`xcodebuild ... build`). ARM64 bundle and ad-hoc signing completed.
- **Test status:** 28/28 passed with direct Apple `xctest` (four XCTest and twenty-four Swift Testing tests), including resilient system-default resolution, route fallback/restoration, duplex-aggregate tap selection, interleaved-to-planar channel transport, deterministic PCM pass-through, Float32/Float64 gain/mute ramps, counters, and real Core Audio discovery startup/enumeration/teardown.
- **Known issues:** Concurrent capture, independent volume/mute, application identity, same-device operation, multiple output discovery, and AirPods routing are confirmed on real hardware with Dia and Spotify. Speakers/AirPods fallback/restoration passed user hardware testing. The broader USB/HDMI and format matrix remains pending.
- **Technical decisions:** One public macOS Core Audio process tap and private aggregate per managed process; `.muted` plus explicit output pass-through; reverse-order idempotent teardown; allocation-free callback copying; Swift atomic diagnostics sampled by the main actor; live process controls keyed by PID with saved intent keyed by owning app identity; no recording or persistence of PCM.
- **Blockers:** The Xcode test-manager sandbox prevents standard test launch; direct Apple `xctest` is the verified runner. Hardware matrix access is pending.
- **Next recommended task:** Validate saved settings across Submix and source-app relaunch, missing-device startup, and Settings reset. Do not start Phase 5.

## Autonomous implementation checklist

### Phase 2 — v0.3.0

- [x] Verify installed SDK tap, muting, aggregate-device, and I/O semantics.
- [x] Implement permission reporting and process-specific capture lifecycle.
- [x] Implement private aggregate-device ownership and idempotent teardown.
- [x] Implement real-time-safe transient PCM transport and capture counters.
- [x] Render captured audio to the selected default output using a single muted-tap pass-through path.
- [x] Cover deterministic buffer transport, counters, failures, process-exit cleanup, and build-time API compatibility.
- [x] Complete manual permission/audio-path validation or document the external blocker.

### Phase 3 — v0.4.0

- [x] Implement click-free gain and mute processing with synthetic PCM tests.
- [x] Integrate in-memory per-application control state and functional UI.
- [x] Validate isolation and unmanaged-application behavior.

### Phase 4 — v0.5.0

- [x] Implement UID-based per-application routes and device renderers.
- [x] Implement default-following routes, missing-device fallback, and preferred-device restoration.
- [ ] Validate format negotiation and decide whether explicit same-device mixers are required beyond Core Audio aggregate mixing.
- [ ] Validate distinct application-to-device routes.

### Phase 5 — v0.6.0

- [ ] Implement bounded fan-out and independent device clock handling.
- [ ] Implement drift/latency monitoring and device removal/reconnection.
- [ ] Validate long-running multi-device behavior and document latency limits.

### Phase 6 — v0.7.0

- [ ] Complete functional native controls and settings using the design system.
- [ ] Complete keyboard, VoiceOver, appearance, and error-state coverage.
- [ ] Add original application/menu-bar artwork.

### Phase 7 — v0.8.0

- [ ] Implement versioned preferences and migration.
- [ ] Restore application state/routes safely after relaunch and reconnection.
- [ ] Implement launch at login, permission status, reset, sleep/wake, and service recovery.

### Phase 8 — v1.0.0

- [ ] Complete architecture, concurrency, real-time, privacy, security, and accessibility reviews.
- [ ] Complete automated regression, stress, performance, and available hardware matrices.
- [ ] Add release/privacy documentation and reproducible distribution packaging.
- [ ] Prepare and verify release candidate(s), signing/notarization status, checksums, and final release.


## System Default diagnosis

A standalone live probe reproduced the failure: the generic `value` read inside `try? … ??` returned object ID 0, whereas a directly typed read returned 109 (AirPods). Requiring an explicit value type makes both return 109. Both default selectors identified the AirPods output UID; no proxy mapping was needed in this observation. The fix also types transport, sample-rate, process-running, PID, and tap-format reads explicitly. System Default no longer guesses built-in speakers when its marker is unavailable. Audible migration acceptance remains pending; application metadata stays 0.4.0/build 5.

Validation for this fix: unsigned Debug build-for-testing passed in `/tmp/submix-routing-fix`; direct Apple xctest passed 20 tests. Only App Intents metadata-extraction warnings were emitted (no AppIntents dependency). No audible hardware result is claimed.

## Phase 4 release — v0.5.0, build 6

User reported all final nine hardware acceptance checks passing on speakers/AirPods with Dia and Spotify. Phase 4 is finalized for that verified matrix. Broader USB/HDMI, format-rate, accessibility, and soak checks remain pending. Phase 5 is on hold; saved settings are the next explicitly approved scope.

Release validation: unsigned Debug build-for-testing succeeded; direct Apple xctest passed 20/20 (4 XCTest, 16 Swift Testing). Only the unused App Intents metadata-extraction warning remains.

## Saved settings development increment

Implemented local version-1 preferences, stable app identity, volume/mute/route restoration, shared helper intent, pre-render initial gain, and reset. Development metadata is 0.5.0/build 7; no new tag or Phase 7 completion is claimed. Manual audible relaunch and Settings confirmation checks remain pending.

Saved-settings validation: signed Debug build and build-for-testing succeeded; direct xctest passed 28/28 tests (4 XCTest, 24 Swift Testing, including parameterized initial-gain coverage). Bundle metadata verified as 0.5.0/build 7; ad-hoc signature verification passed. Only unused App Intents metadata-extraction warnings were emitted. Manual Settings UI and audible relaunch checks remain pending.

Saved-settings release update: v0.5.1/build 8 finalizes this increment after user-confirmed saving/restoration. Phase 7 as a whole is incomplete and Phase 5 remains on hold. Reset-dialog, broader hardware/format, accessibility, and soak checks remain separate pending validation.

Final release validation: Debug build and build-for-testing passed; direct Apple xctest passed 28/28 tests (4 XCTest, 24 Swift Testing).

## Current override — non-optional backlog development

The user approved the full non-optional backlog, superseding the Phase 5 hold. Current metadata is 0.6.0/build 9; the latest finalized tag remains v0.5.1. Implementation and remaining work are itemized in BACKLOG.md. The user elected to defer manual testing of this build. UI review could not attach because Submix had no open window. No valid signing identities were available. No milestone tag will be created for unverified multi-output acceptance.

Validation for the approved backlog increment: Debug build-for-testing and signed Release build passed; direct Apple xctest passed 38/38 tests (4 XCTest, 34 Swift Testing). Ad-hoc code-signature verification and ZIP/checksum packaging passed. Ten original app-icon asset dimensions were verified. Scripts passed zsh syntax checks. The CI workflow is configured but remote completion is not yet claimed. Only the unused App Intents metadata-extraction warning was emitted.

Synthetic optimized DSP baseline: 10,000 stereo buffers of 256 frames; p50 5.625 μs, p95 8.125 μs, p99 8.458 μs, maximum 573.083 μs on this machine. This excludes capture, conversion, scheduling, HAL, and acoustic latency, and is not a real-time guarantee. User deferred manual UI/hardware checks. Full backlog completion and v0.6.0 tagging remain blocked on acceptance and distribution credentials.

## UI specification increment — 0.6.0/build 10

Implemented the supplied panel states, routing/device surfaces, and seven Settings sections. Preserved the earlier local UI/spec commits. Debug build-for-testing and Release build passed; direct Apple xctest passed 41/41 (4 XCTest and 37 Swift Testing). Only the unused App Intents metadata warning remained. Native preview navigation and selected screenshots were checked without capture; foreground text entry/dialogs, accessibility, live panel behavior, and hardware acceptance remain pending. The historical CI type-check failure was refactored; remote revalidation is pending until push. No milestone tag is created.

CI compatibility follow-up: the discovery type-check failure was cleared; Xcode 16.4 / Swift 6.1.2 then crashed generating the isolated Bool setter thunk for a direct login-item method reference. The binding now uses an explicit closure, preserving Swift 6 checks and macOS 15 support. Remote verification is in progress.

The CI runner subsequently surfaced Swift 6.1 isolation diagnostics in discovery listeners. These control-plane callbacks now schedule main-actor tasks after consuming callback pointers, with started-state guards to prevent queued events from restarting a stopped service. No audio render callback performs an actor hop.

## Submix identity increment

Submix 0.6.0/build 11 restores the independent project lineage with original code and artwork. The existing repository URL is retained. New app identity and menu-bar/audio permission behavior require manual validation; previous UI/audio acceptance limitations still apply. No release tag is claimed.

Submix validation: Debug build-for-testing and Release build passed; direct Apple xctest passed 41/41 tests (4 XCTest, 37 Swift Testing). Only unused App Intents metadata extraction warnings remained. The source tree was audited for excluded upstream application dependencies and references. Product launch/menu-bar/system-audio acceptance under the new bundle identity remains manual.

## Compact mixer build 12

Implemented the provided compact design in native views. Added explicit Core Audio default-device selection and input hardware-volume access on the UI/control plane; no input PCM capture or microphone-recording permission. Existing capture/routing/DSP remains independent. Tests cover stable input identities and rejection of missing default devices without changing the system selection. Manual checks remain: fader drag/keyboard/VoiceOver, output/input switching, edit/restore, paused/muted controls, routing Apply/Cancel, unsupported input levels, multi-display placement, and audio continuity.

Build 12 validation: Debug build-for-testing and Release build passed, direct Apple xctest passed 43/43 (4 XCTest, 39 Swift Testing), and the actual SwiftUI compact-panel fixture render was inspected. The render matches the supplied hierarchy, spacing, colors, faders, and routing placement; fixtures are not runtime app/device data. Only unused App Intents metadata warnings remain. No new release tag is created before manual acceptance.

Build 13: the mixer has no ScrollView. SwiftUI natural-height measurements drive panel sizing; bounded row pages handle display overflow, including edit-mode rows, instead of scrolling. Debug build and all 43 tests passed. Manual resize, many-row, input/edit-toggle, and multi-display checks remain pending.

Build 14: Edit mode lists hidden and visible outputs together and saved apps with eye/pin controls. App hiding persists separately from ignoring and does not stop management or alter saved gain/mute/routes. Hidden outputs remain available in Edit for restoration. Custom slider outlines and mixer focus effects are removed; keyboard/accessibility actions remain. Debug/Release builds and 44 tests pass, including hide/unhide persistence, unchanged audio intent, and reset. Manual eye-toggle, dimming, inspector, click/drag border, and keyboard checks remain pending. No new release tag is created.


## Build 15 candidate validation

Debug automated tests and optimized Release build passed on 2026-12-26. `scripts/package-release.sh` produced `Submix-0.6.0-15.zip`; its SHA-256 checksum verified. Code-signature verification passed with ad-hoc signing (`TeamIdentifier` unset), which is not Developer ID distribution signing. No valid signing identities were found in the current keychain check. Publication, tags, notarization and clean-installed final-artifact validation remain pending.


## Public-repository documentation preparation

GPL-3.0-only selected by the owner. Added the full license, installation/user/contributor/security guides, issue/PR templates, and documentation index. Corrected the automation scheme and documented the chosen ad-hoc/non-notarized beta route. Homebrew remains planned, not published. Repository visibility stays private until the owner changes it.


## Branded DMG candidate

Created Submix-0.6.0-15.dmg using the Release app, built-in hdiutil, and a Finder-authored drag-to-install layout. Disk-image verification and SHA-256 passed. Read-only remount verified the embedded app signature, Applications symlink, .DS_Store, branded background, Install.txt and included GPL license. Candidate copied to the maintainer Desktop for review. It remains ad-hoc signed/not notarized; downloaded-artifact first launch and public release remain pending.


## Repository rename

The repository is now https://github.com/tirthdhedhi/submix. Source links, update endpoint validation, documentation, release notes and Git origin use the new name. v0.6.0-beta.1 is published with its DMG and checksum; released bytes remain unchanged. The historical beta contains older links handled by GitHub redirects. Future builds use the renamed URL directly. Homebrew setup is next.


## Homebrew distribution

Published tirthdhedhi/homebrew-submix with a GPL-licensed cask for v0.6.0-beta.1/build 15, using the published DMG URL and pinned SHA-256. Homebrew metadata and fetch/checksum validation passed. Current Homebrew may require explicit per-cask trust; this does not disable macOS quarantine or Gatekeeper.

Homebrew installation into an isolated `/tmp` app directory succeeded, embedded app signature verified, and test uninstall succeeded. The running development copy was not replaced and the test app was not launched.
