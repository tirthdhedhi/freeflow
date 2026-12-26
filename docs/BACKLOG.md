# Approved non-optional backlog

## Current status — 2026-12-26

The owner reports repeated testing of the current app and confirms it is working well. This supersedes earlier session notes that deferred general manual acceptance. AirPods plus MacBook speaker Multi playback was explicitly confirmed. Debug builds and the final automated test run passed, including boost/volume independence, EQ bypass/restore, legacy gain migration, and saved-state serialization. This is owner-reported acceptance on the development setup, not a separately recorded device matrix, VoiceOver audit, or clean-machine installer test.

Version metadata remains 0.6.0/build 14. Release version selection, final Release build, signing, notarization, packaging, clean installation, release notes, and publication are release-preparation work. No new version tag or public release is claimed. See [release plan](RELEASE_PLAN.md).

Earlier entries below are historical and retain their original validation limits.


This scope supersedes the earlier Phase 5 hold. Optional DSP/EQ/boost, microphone controls, media-key interception/HUD, DDC, Bluetooth connection management, and appearance customization remain excluded.

## Implemented in the 0.6.0/build 10 development increment

- Pinned saved-app cards, including inactive apps, with advance volume/mute/output configuration.
- Ignore/manage policy with capture teardown and ordinary macOS audio restoration.
- Saved-app controls, individual reset, profiles (save/apply/delete), and version-1/2 to unified version-3 preference loading.
- Launch-at-login through SMAppService, approval link, actual status refresh, and errors.
- Configurable global Control-Option shortcuts for volume up/down, mute, panel toggle; configurable step size and registration errors. Disabled by default.
- Session-observed capture permission status, Settings link, per-app retry.
- Sleep/wake teardown/restart, Core Audio service-generation recovery, and stalled callback watchdog.
- Device inspector, UID copying, favorites, hiding/unhiding, hardware volume where writable, software output gain for managed streams otherwise, with a saved override for falsely advertised hardware controls.
- Simultaneous output selection with deterministic fan-out, per-device gains, bounded gain storage, aggregate clock master, and secondary-device drift compensation managed by Core Audio.
- Per-app signal meters, clipping counts, Core Audio overload-notification counts, and host-time-based device clock-rate estimates.
- Automation URLs for volume/mute/route/profile.
- Original application/menu-bar artwork, manual update checking, Release ZIP/checksum and optional signing/notarization scripts, CI workflow, synthetic DSP benchmark, and CPU/RSS sampling script.

## Remaining acceptance and limitations

- All new native UI workflows, global shortcuts, login approval/login cycle, automation delivery, and accessibility need manual validation. Existing native controls have accessibility labels; a complete keyboard/VoiceOver audit is not claimed.
- Multi-output hardware acceptance is pending. Core Audio owns conversion, buffering, and drift correction. Submix estimates device clock-rate offset from sample/host timestamps, but does not implement its own corrective clock controller or adjustable acoustic latency alignment. Outputs can have different acoustic latency, especially Bluetooth. No synchronization/latency bound is claimed.
- Changing multi-output membership currently restarts that application's aggregate, so surviving outputs may briefly interrupt. Unrelated applications retain their sessions.
- Format validation rejects incompatible floating-point render layouts instead of interpreting incompatible PCM. Full 44.1/48/96 kHz and multichannel negotiation/conversion coverage remains pending.
- Stereo repeats per destination; mono destinations receive the first tap channel, not a stereo downmix. Hardware channel-layout acceptance is pending.
- Meter shows the most recent render buffer before output-device gain; it is not a calibrated true-peak meter. Clipping counts are cumulative for the current session.
- Hardware-volume controls require a writable main output scalar. Software fallback affects only managed streams, not unrelated system audio. A saved software override is available if hardware writes have no audible effect. Hardware slider correctness and external-volume synchronization need device testing.
- Profiles currently snapshot per-app controls and pin/ignore policies. They do not change the macOS system output, hardware volume, device favorites, or software output gains.
- Device priority auto-switching beyond following System Default is not implemented; favorites organize the inventory only.
- Version-3 preferences consolidate profiles and device settings and load version-1/2 app settings plus legacy separate dictionaries. Migration needs upgrade/downgrade UI acceptance before distribution.
- Recovery paths need fault injection and repeated hardware/sleep/wake tests; an unavailable service that fails to restart requires Refresh. No automatic permission prompt loop is used.
- The synthetic benchmark covers DSP only. End-to-end latency, underruns, drift, allocations, CPU/RSS under live load, and soak/stress baselines remain pending.
- Build 10 native preview navigation and selected screenshots were inspected. Foreground text entry, dialogs, keyboard/VoiceOver, live panel/sheet handling, and audio acceptance remain manual.
- No valid signing identities were available. Developer ID signing, notarization, release installation, and update delivery cannot be finalized here. Update checking is manual; automatic binary replacement is not implemented.

No milestone tag is created until essential audio acceptance passes. This is an implementation increment, not a claim that the entire approved backlog is finished.
