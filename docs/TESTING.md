# Testing Strategy

## Current status — 2026-12-26

The owner reports repeated testing of the current app and confirms it is working well. This supersedes earlier session notes that deferred general manual acceptance. AirPods plus MacBook speaker Multi playback was explicitly confirmed. Debug builds and the final automated test run passed, including boost/volume independence, EQ bypass/restore, legacy gain migration, and saved-state serialization. This is owner-reported acceptance on the development setup, not a separately recorded device matrix, VoiceOver audit, or clean-machine installer test.

Version metadata remains 0.6.0/build 14. Release version selection, final Release build, signing, notarization, packaging, clean installation, release notes, and publication are release-preparation work. No new version tag or public release is claimed. See [release plan](RELEASE_PLAN.md).

Earlier entries below are historical and retain their original validation limits.


## Current automated testing

Automated tests validate bundle metadata, initial engine status, panel placement, adaptive height growth, usable-screen constraints, discovery-store lifecycle/refresh, snapshot publication, startup failure handling, live Core Audio service startup/enumeration/teardown, byte-exact PCM pass-through, lock-free callback/frame accounting, actionable capture failures, and deterministic Float32/Float64 gain and mute ramps. Builds and tests use the shared scheme. The managed environment blocks the standard test manager, so the compiled bundle is also run directly with `xcrun xctest`.

## Manual Phase 2 capture procedure

1. Start audio in one application and open Submix; confirm its row appears.
2. Submix should automatically initialize audio management. On first use, grant access in System Settings > Privacy & Security > Screen & System Audio Recording, then relaunch Submix if macOS requests it.
3. Confirm the row changes to “Volume and mute active” without an extra engine-start control.
4. Select each available device from the application's output menu and confirm playback moves to that device after the stream restarts.
5. Listen for uninterrupted, single-copy playback: no echo, doubling, distortion, or unexpected level change.
6. If the row receives no audio callbacks, confirm it reports an error after about three seconds and ordinary playback resumes.
7. Stop and restart capture repeatedly; confirm normal playback resumes immediately and no stale aggregate device remains in Audio MIDI Setup.
8. Quit Submix while capture is active, relaunch it, and confirm normal application playback and clean discovery.
9. Repeat denial, process termination, default-output changes, silence, and 44.1/48/96 kHz cases where hardware permits. Record outcomes without recording audio content.
10. Play audio simultaneously in at least two applications. Confirm both rows reach “Volume and mute active,” each slider and mute control affects only its application, both can mix to one destination, and selecting separate destinations does not interrupt the other application.
11. Include a browser with a nested audio helper, such as Dia, and confirm Submix presents the owning application name and icon rather than “helper.”

## Manual Phase 4 routing procedure

1. Route two simultaneously playing applications to different available devices; confirm each moves independently and its volume/mute controls remain isolated.
2. Leave one application on System Default, change the macOS default output, and confirm only default-following routes migrate.
3. Pin an application to AirPods or USB audio, disconnect that device, and confirm Submix falls back to the current default without silencing unrelated applications.
4. Reconnect the preferred device and confirm the pinned application returns to it automatically.
5. Repeat rapid route changes and disconnect/reconnect cycles; confirm no stuck private aggregate devices remain and ordinary playback is restored when Submix quits.
6. Start audio in a previously unseen application and confirm it appears without pressing Refresh.
7. Pause playback for at least ten seconds and confirm its row remains with a paused status and unchanged volume, mute, and route controls.
8. Resume playback and confirm capture and controls continue without pressing Refresh.
9. Quit the application and confirm its row is removed automatically.

## Manual Phase 1.1 interface matrix

1. Verify zero, one, and multiple active-application rows and many-device rows; confirm only the center region scrolls and the header/footer remain fixed.
2. Verify very long device and application names wrap or truncate without moving status/default indicators outside the row.
3. Exercise loading, ready, and error status presentation and the refresh button (`Command-R`).
4. Verify actual application icons, transport symbols, default-output indication, empty states, Settings, and Quit.
5. Use keyboard-only navigation and VoiceOver; confirm logical focus order, visible native focus states, descriptive labels, Escape dismissal, and shortcuts.
6. Repeat in light/dark appearance and with Reduce Motion enabled.
7. Repeat on different resolutions and multiple displays; confirm the 380-point panel remains centered near the usable top and fully visible.

## Integration testing

Phase 1 includes a real Core Audio enumeration smoke test and fake-backed listener/store lifecycle coverage. Later phases require controlled start/stop tests for taps, output units, converters, route replacement, permission outcomes, and teardown. Integration tests must never record buffers to disk.

## Manual Phase 1 procedure

1. Open the panel and confirm the built-in output appears with its transport, channel count, sample rate, and default indicator.
2. Start and stop audio in multiple applications; confirm each row appears only while output I/O is active.
3. Connect and disconnect Bluetooth, USB, and HDMI outputs one at a time; confirm rows update without relaunching.
4. Change the default output and confirm the default indicator updates after a device-list notification or relaunch.
5. Confirm discovery causes no system-audio or microphone permission prompt.
6. Quit and relaunch repeatedly while devices and audio applications are active; confirm clean listener teardown and fresh enumeration.

## Manual Phase 0 procedure

1. Build and open `DerivedData/Build/Products/Debug/Submix.app` in a logged-in macOS session.
2. Confirm no permanent Dock icon appears and a waveform icon appears in the menu bar.
3. Click it; confirm the panel opens horizontally centered 8 points below the usable top edge of the status item's display, independently of the icon's horizontal position.
4. Confirm name, tagline, bundle version, uninitialized status, and empty state in light and dark appearances.
5. Confirm a second icon click toggles the panel closed, and that outside clicks and Escape dismiss it.
6. Repeat positioning checks on each connected display, including displays with different resolutions/scaling and menu bar/notch configurations.
7. Open Settings and verify its native window content.
8. Reopen the panel and choose Quit; confirm the process exits.
9. Confirm launch did not display system-audio or microphone permission prompts.

## Hardware and compatibility matrix

Future discovery/routing testing covers built-in speakers, wired/USB interfaces, HDMI/display audio, Bluetooth profiles, virtual devices where supported, devices with unusual channel layouts, and devices at 44.1/48/96 kHz. Record model, transport, UID stability behavior, format, channels, and OS build—never audio content.

## Performance and audio quality

Future baselines will measure end-to-end and per-stage latency, callback execution percentiles, underruns, drift correction, CPU, resident memory, allocations, and long-run stability. Audio-quality tests include unity-gain transparency, silence, impulses, tones, sweeps, clipping/headroom, gain-ramp artifacts, channel mapping, conversion error, and critical listening.

## Resilience testing

For every managed topology, test device unplug/replug, Bluetooth loss, process termination/relaunch, default-device change, permission denial/revocation, engine start failure, rapid route changes, sleep/wake, user logout, and application crash/forced termination. Acceptance requires bounded recovery, accurate UI state, cleanup of taps/aggregate devices, and restoration of normal system audio. Multi-device tests run long enough to reveal clock drift and remove one destination without disrupting others.


## System Default regression validation

The live property regression compares an explicitly typed direct read with the coalesced read used by discovery. Before the fix the standalone probe returned 0 versus AirPods ID 109; after the fix both returned 109. The resolver test requires an unresolved System Default to return no destination instead of guessing speakers.

Pending hardware acceptance for this build: select speakers then AirPods in Control Center while Dia follows System Default and Spotify is pinned; confirm only Dia migrates. Repeat with both default-following, then verify pinned AirPods fallback/restoration, automatic discovery, paused controls, independent gain/mute, and quit cleanup. Do not infer audible success from property reads or callback counters.

## Phase 4 acceptance report

The user confirmed all nine final checks passed: both-default switching; pinned-route isolation; disconnect/reconnect fallback/restoration; independent volume/mute; paused controls; automatic discovery; rapid switching; ordinary playback and aggregate cleanup on quit; relaunch. These are user-reported hardware results on the speakers/AirPods setup, not an independently run full device/format matrix.

## Saved settings validation

Automated coverage uses isolated UserDefaults suites and paused synthetic processes, without creating taps: restore across new stores/PIDs; owning-bundle identity; app isolation and helper synchronization; preferred UID versus temporary fallback; paused route selection; System Default intent; corrupt/unsupported documents; reset and PID reuse. PCM tests verify initial gain/mute is honored from the first sample.

Manual acceptance pending:
1. Give Dia and Spotify distinct volumes/mute/routes. Quit and reopen Submix; verify restored controls and audible destinations.
2. Quit and relaunch a source app to change its PID; verify its choices return.
3. Relaunch Submix with a pinned output disconnected; verify fallback, then preferred-route restoration on reconnect.
4. Save System Default, change the macOS output while Submix is closed, then relaunch; verify it follows the new default.
5. Confirm restored mute has no initial audible burst from Submix's managed renderer. Ordinary playback before capture is established is outside Submix's control.
6. In Settings cancel reset and verify no change, then confirm reset; verify full volume, unmuted, System Default, and defaults after another relaunch.

The persistence feature is not tagged as a completed milestone before this manual acceptance.

Saved-settings release update: v0.5.1/build 8 finalizes this increment after user-confirmed saving/restoration. Phase 7 as a whole is incomplete and Phase 5 remains on hold. Reset-dialog, broader hardware/format, accessibility, and soak checks remain separate pending validation.

## Expanded backlog acceptance (pending)

1. Pin a saved inactive app; configure gain, mute, and output before playback. Confirm saved controls apply on launch.
2. Ignore a playing app; confirm ordinary audio returns and its private aggregate is removed. Re-enable it and confirm management resumes.
3. Save/apply/delete profiles, reset one app, and verify migration from a version-1 preferences document.
4. Configure non-conflicting global shortcuts; verify correct audible app targeting, step size, panel toggle, disabled bindings, and duplicate-registration errors.
5. Test launch at login from an installed location, including approval-required and failed registration states.
6. Inspect devices; favorite, hide/unhide, copy UID, change supported hardware volume, and test software fallback on managed streams only.
7. Route one app to speakers and AirPods simultaneously. Verify independent software gains, mute, switching, removal/reconnection, and no accidental duplication on single-output routes. Repeat 44.1/48/96 kHz and mixed channel layouts.
8. Run multi-device playback for at least two hours; measure acoustic latency/drift and observe dropouts. Core Audio compensation configuration is not proof of synchronization.
9. Test sleep/wake, permission revoke/restore, service restart (only in a controlled test environment), source termination, rapid routes, and quit cleanup.
10. Verify automation URLs from AUTOMATION.md and manual update checking; check invalid and duplicate parameters.
11. Audit keyboard-only operation, focus visibility, VoiceOver, Reduce Motion, light/dark, many apps/devices, multiple displays, long names, and Settings scrolling.

Use `scripts/benchmark-dsp.sh` for a synthetic stereo DSP baseline and `scripts/sample-performance.sh PID 600` for CPU/RSS metadata. Neither records audio. The DSP benchmark excludes capture, Core Audio conversion/buffering, scheduling latency, and acoustic output. Live underrun/drift/allocation budgets still need hardware instrumentation.

Clock-rate estimates reject short/long intervals, sample discontinuities, invalid rates, and implausible offsets. Reported device latency and clock estimates exclude acoustic path and codec delays. Overload-notification counts are not exact underrun counts. No hardware synchronization bounds are claimed.

## UI build 10 checks

Automated coverage adds routing draft normalization/no mutation of original preference, unverified/verified/denied permission states, and profile invalidation on editing. All 41 tests passed via direct Apple xctest; signed Debug/Release builds passed.

`./scripts/render-ui.sh` compiles an isolated executable without SubmixApp and renders actual SwiftUI views to `/tmp/submix-ui-renders`. Synthetic fixture states never start capture. Native preview navigation across all seven Settings pages passed. General/Devices/Permissions screenshots were inspected; light/dark and application-error layouts were rendered. Rendering is not proof of foreground interaction or hardware behavior.

Manual checks still required: sidebar keyboard traversal/VoiceOver; profile text entry/save/apply/delete/replace; cancel and confirm each reset; single routing selection; multi-output Cancel leaves audio unchanged and Apply changes only the selected app; inspector hide/favorite/software override; Escape/outside-click with sheets/popovers; panel scrolling with many pinned/apps/devices; light/dark and multiple displays. Do not enable login items, change system permissions, or alter hardware volume merely to produce a screenshot.

## Submix identity increment

Submix 0.6.0/build 11 restores the independent project lineage with original code and artwork. The existing repository URL is retained. New app identity and menu-bar/audio permission behavior require manual validation; previous UI/audio acceptance limitations still apply. No release tag is claimed.

## Compact mixer build 12

Implemented the provided compact design in native views. Added explicit Core Audio default-device selection and input hardware-volume access on the UI/control plane; no input PCM capture or microphone-recording permission. Existing capture/routing/DSP remains independent. Tests cover stable input identities and rejection of missing default devices without changing the system selection. Manual checks remain: fader drag/keyboard/VoiceOver, output/input switching, edit/restore, paused/muted controls, routing Apply/Cancel, unsupported input levels, multi-display placement, and audio continuity.

Build 13: the mixer has no ScrollView. SwiftUI natural-height measurements drive panel sizing; bounded row pages handle display overflow, including edit-mode rows, instead of scrolling. Debug build and all 43 tests passed. Manual resize, many-row, input/edit-toggle, and multi-display checks remain pending.

Build 14: Edit mode lists hidden and visible outputs together and saved apps with eye/pin controls. App hiding persists separately from ignoring and does not stop management or alter saved gain/mute/routes. Hidden outputs remain available in Edit for restoration. Custom slider outlines and mixer focus effects are removed; keyboard/accessibility actions remain. Debug/Release builds and 44 tests pass, including hide/unhide persistence, unchanged audio intent, and reset. Manual eye-toggle, dimming, inspector, click/drag border, and keyboard checks remain pending. No new release tag is created.


Multi-output correction: preserve separate aggregate output channel ranges because Submix performs channel fan-out itself; set the aggregate clock device explicitly. Automated xcodebuild tests passed. Pending hardware validation: AirPods + built-in speakers at different sample rates, both selection orders, mute/gain, disconnect/reconnect, and Bluetooth microphone profile changes. Audible synchronization is not yet verified.


Keyboard update: shortcut recorder accepts Command/Control/Option combinations, rejects duplicates, supports Escape cancellation and clearing. Popup arrow navigation changes pages without scrolling; left/right and M control selected rows, Tab changes input/output. Opt-in media keys use a main-run-loop event tap gated on Accessibility authorization and target the active audio app. Automated suite passed before the final volume-up auto-unmute adjustment. Manual checks pending: shortcut conflicts/reserved combinations, recording cancellation, keyboard focus and software-only devices, Accessibility grant/revoke, physical volume key repeats, and tap timeout recovery. AirPods plus built-in speaker Multi playback was confirmed by the user.


## Combined sound and appearance update

- Click an active app name to open sound controls. Compare 1x, 2x, 3x, and 4x on quiet audio at low hardware volume. Boost/EQ peak protection uses a hard ceiling, so heavy boost can distort. Return to 1x before testing other controls.
- Compare Flat, Bass, Voice, and Warm EQ presets. Adjust each band, mute/unmute, route between devices, and restart to verify saved per-app values. Confirm separate apps do not inherit each other's EQ.
- Import a user-provided Equalizer APO `GraphicEQ:` text profile. Correction uses nearest logarithmic-frequency points at ten bands, clamped to ±12 dB; this is approximate per-app correction, not a per-device AutoEQ catalog or ParametricEQ parser. Invalid files should show instructions without changing EQ.
- Test multi-output with EQ on AirPods and speakers, including disconnect/reconnect and Bluetooth microphone profile changes. Compare both channels for unwanted crosstalk.
- Use the header Bluetooth menu or Audio settings to connect/disconnect paired audio devices. Check macOS Bluetooth authorization, failed connection messages, and responsiveness during connection. Refresh after pairing new devices.
- Trigger volume shortcuts/media keys. The noninteractive HUD should show app name and level, disappear after 1.3 seconds, and never steal focus. No audible app means no HUD.
- General settings: switch System/Light/Dark, density, and menu-bar icon. Reopen popup, restart, check persistence and contrast. Density changes padding and row heights; pagination must remain scroll-free.
- Automated coverage includes boost amplification/peak ceiling, silent EQ stability, and 1 kHz attenuation. Actual hardware playback, Bluetooth connection, appearance, and HUD remain manual acceptance checks.


Device-volume refresh fix: visible speaker/microphone rows refresh every 250 ms, with task cancellation when removed. Scalar reads fall back to per-channel controls when no master scalar exists; read-only scalars are readable, and master hardware mute is reflected. Automated suite passed. Manual checks: change built-in and AirPods volume via macOS while popup remains open, compare within 250 ms, mute/unmute, reopen popup, and change hardware input gain externally.


Boost/EQ refinements: volume is now 0–100% independently of the saved 1x–4x boost multiplier. Legacy gain values migrate while preserving effective gain. EQ bypass sends a flat curve to the engine and keeps the saved curve intact. Tests pass for independence, bypass/restore, legacy migration and Codable persistence. Manual checks: choose 3x at 50%, move slider to 25% (boost stays 3x), restart, bypass/re-enable EQ, and verify routing/mute preserve both settings.
