# Progress

- **Current phase:** Phase 4 — Per-application output routing and device recovery
- **Completed:** Phase 0 foundation; Phase 1 discovery; Phase 1.1 design system; Phase 2 capture; Phase 3 independent gain/mute; concurrent process sessions; automatic discovery reconciliation; paused-application retention; stable system-default or UID route intent; automatic default-change migration; missing-device fallback and preferred-device restoration; outermost application identity resolution for nested audio helpers.
- **Pending:** Manual light/dark, keyboard/focus, Reduce Motion, multiple-resolution and multi-display review; device arrival/removal and route-recovery matrix across built-in, Bluetooth, USB, and HDMI hardware.
- **Build status:** Passed (`xcodebuild ... build`). ARM64 bundle and ad-hoc signing completed.
- **Test status:** 19/19 passed with direct Apple `xctest` (four XCTest and fifteen Swift Testing tests), including resilient system-default resolution, route fallback/restoration, duplex-aggregate tap selection, interleaved-to-planar channel transport, deterministic PCM pass-through, Float32/Float64 gain/mute ramps, counters, and real Core Audio discovery startup/enumeration/teardown.
- **Known issues:** Concurrent capture, independent volume/mute, application identity, same-device operation, multiple output discovery, and AirPods routing are confirmed on real hardware with Dia and Spotify. Hardware hot-plug and the full built-in/Bluetooth/USB/HDMI route-recovery matrix remain pending.
- **Technical decisions:** One public macOS Core Audio process tap and private aggregate per managed process; `.muted` plus explicit output pass-through; reverse-order idempotent teardown; allocation-free callback copying; Swift atomic diagnostics sampled by the main actor; independent in-memory controls keyed by PID; no recording or persistence of PCM.
- **Blockers:** The Xcode test-manager sandbox prevents standard test launch; direct Apple `xctest` is the verified runner. Hardware matrix access is pending.
- **Next recommended task:** Implement device removal/default-change recovery and stable UID-based route intent, then validate distinct simultaneous destinations before finalizing v0.5.0.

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

