# Roadmap

## Current status — 2026-12-26

The owner reports repeated testing of the current app and confirms it is working well. This supersedes earlier session notes that deferred general manual acceptance. AirPods plus MacBook speaker Multi playback was explicitly confirmed. Debug builds and the final automated test run passed, including boost/volume independence, EQ bypass/restore, legacy gain migration, and saved-state serialization. This is owner-reported acceptance on the development setup, not a separately recorded device matrix, VoiceOver audit, or clean-machine installer test.

Version metadata remains 0.6.0/build 14. Release version selection, final Release build, signing, notarization, packaging, clean installation, release notes, and publication are release-preparation work. No new version tag or public release is claimed. See [release plan](RELEASE_PLAN.md).

Earlier entries below are historical and retain their original validation limits.


Phase transitions follow the standing approval in AGENTS.md and require completion of acceptance criteria. Phase 4 v0.5.0 is finalized with user-reported hardware acceptance. Saved settings from Phase 7 are explicitly brought forward as a separate development increment; The full non-optional backlog is now approved; work is tracked in BACKLOG.md.

## Phase 0 — Project initialization

- **Objectives:** Establish a native, testable macOS menu bar foundation and honest documentation.
- **Tasks:** Configure app/test targets, Swift 6, macOS 15, metadata/privacy text, menu popover, Settings, Quit, assets, Git hygiene, and documentation.
- **Dependencies:** Xcode, macOS SDK, Swift, Git.
- **Acceptance:** Debug build and tests pass; app launches as an agent with no audio implementation.
- **Testing:** Project/scheme inspection, unit tests, bundle metadata checks, launch/process check, manual UI review.
- **Risks:** Hand-maintained project-file errors; GUI behavior requires a logged-in user session.

## Phase 1 — Audio device and process discovery

- **Objectives:** Reliably enumerate output devices and active audio processes without capture.
- **Tasks:** Verify SDK APIs; model stable UIDs/capabilities; create listener-backed device/process services; expose read-only state and lifecycle tests.
- **Dependencies:** Phase 0; public Core Audio process and hardware APIs.
- **Acceptance:** Live lists update for process/device arrival and removal; no capture prompt or routing.
- **Testing:** Unit tests around mapping/diffing; integration tests for listeners; manual built-in/Bluetooth/USB/HDMI matrix.
- **Risks:** Races with terminated processes, virtual-device quirks, incomplete bundle metadata.

## Phase 2 — Core Audio capture proof of concept

- **Objectives:** Capture one selected application's audio using a public process tap and discard it safely.
- **Tasks:** Permission flow, tap/aggregate lifecycle, format inspection, preallocated callback, meters/counters outside real time, teardown.
- **Dependencies:** Phase 1 and capture authorization.
- **Acceptance:** Selected process produces buffers; nothing is recorded; normal audio is preserved/restored.
- **Testing:** Permission states, process exit, repeated start/stop, silence/audio, leak and callback timing tests.
- **Risks:** OS-version behavior, tap lifecycle failures, permission denial, feedback or unintended muting.

## Phase 3 — Per-application volume and mute

- **Objectives:** Apply independent, artifact-free gain and mute.
- **Tasks:** Real-time gain stage, smoothing, command transport, state model, minimal verified controls.
- **Dependencies:** Stable Phase 2 buffers.
- **Acceptance:** One managed app changes gain/mute without affecting others and without clicks.
- **Testing:** DSP unit tests, ramp tests, listening tests, overload and rapid-control stress.
- **Risks:** Clipping, discontinuities, unsafe callback communication.

## Phase 4 — Per-application output routing

- **Objectives:** Send each managed app to one chosen output device.
- **Tasks:** Output-unit lifecycle, format negotiation, per-device mixer, route state machine, fallback and restoration.
- **Dependencies:** Phases 1–3.
- **Acceptance:** Two apps can target different devices; disconnect/failure restores safe behavior.
- **Testing:** Device matrix, format mismatch, route switching, process/device termination, sleep/wake.
- **Risks:** Latency, exclusive/unsupported formats, device churn, losing normal output.

## Phase 5 — Multi-device output

- **Objectives:** Route one application to multiple independent devices.
- **Tasks:** Fan-out buffers, per-device conversion, clock/drift estimator, bounded buffering, synchronization controls.
- **Dependencies:** Stable Phase 4 routing.
- **Acceptance:** Sustained multi-device playback without progressive underruns or unacceptable drift.
- **Testing:** Long-duration mixed-device runs, drift/latency measurements, disconnect-one-output recovery.
- **Risks:** Independent hardware clocks, Bluetooth latency, CPU growth, aggregate-device cleanup.

## Phase 6 — Complete native interface

- **Objectives:** Deliver accessible, polished controls matching verified engine capability.
- **Tasks:** Application rows, device picker, meters if safe, state/error presentation, keyboard/accessibility, localization readiness.
- **Dependencies:** Phases 1–5 define honest UI states.
- **Acceptance:** Complete workflows are usable with VoiceOver, keyboard, light/dark mode, and common window sizes.
- **Testing:** UI tests, accessibility audit, appearance and error-state manual review.
- **Risks:** UI implying unsupported behavior, rapid engine/UI state churn.

## Phase 7 — Preferences, reconnection, and launch at login

Saved volume/mute/routes and reset are implemented early by explicit user request. Audible relaunch validation is pending; this does not complete Phase 7.

- **Objectives:** Persist intent and recover predictably across sessions and device changes.
- **Tasks:** Versioned preferences, app/device identity reconciliation, reconnection policy, ServiceManagement login item, migration/reset UI.
- **Dependencies:** Stable identity and routing semantics.
- **Acceptance:** Routes restore only when safe; unavailable devices are clear; login setting accurately reflects system state.
- **Testing:** Relaunch, upgrades, corrupt preferences, device replacement, login/logout, denied login-item state.
- **Risks:** Identity changes, stale routes, surprising fallback, OS-managed login approval.

## Phase 8 — Testing, optimization, and release packaging

- **Objectives:** Prove reliability, performance, privacy, and distributable packaging.
- **Tasks:** Stress/soak tests, profiling, compatibility matrix, signing/notarization plan, release assets, support diagnostics and privacy review.
- **Dependencies:** Feature-complete prior phases and distribution credentials when approved.
- **Acceptance:** Defined latency/CPU/memory/quality budgets pass; no known data-loss or system-audio restoration defects; notarized release candidate when credentials exist.
- **Testing:** Full automated/manual matrix, sleep/wake cycles, fault injection, long-duration audio quality and resource measurement.
- **Risks:** Hardware-specific defects, signing/notarization issues, regressions under load.


Saved-settings release update: v0.5.1/build 8 finalizes this increment after user-confirmed saving/restoration. Phase 7 as a whole is incomplete and Phase 5 remains on hold. Reset-dialog, broader hardware/format, accessibility, and soak checks remain separate pending validation.

## Current scope override

The user approved all non-optional backlog items on December 21. See BACKLOG.md for implemented work, gaps, and acceptance blockers. Earlier Phase 5 hold statements are superseded by that authorization. No phase-completion claim is made for the development increment.

UI build 10 implements the supplied screen family; UI/manual and audio acceptance remain pending, so neither Phase 5 nor Phase 6 is tagged complete.

## Submix identity increment

Submix 0.6.0/build 11 restores the independent project lineage with original code and artwork. The existing repository URL is retained. New app identity and menu-bar/audio permission behavior require manual validation; previous UI/audio acceptance limitations still apply. No release tag is claimed.

## Compact mixer build 12

Implemented the provided compact design in native views. Added explicit Core Audio default-device selection and input hardware-volume access on the UI/control plane; no input PCM capture or microphone-recording permission. Existing capture/routing/DSP remains independent. Tests cover stable input identities and rejection of missing default devices without changing the system selection. Manual checks remain: fader drag/keyboard/VoiceOver, output/input switching, edit/restore, paused/muted controls, routing Apply/Cancel, unsupported input levels, multi-display placement, and audio continuity.
