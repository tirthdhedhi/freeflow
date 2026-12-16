# Progress

- **Current phase:** Phase 2 — Core Audio capture engine (implementation started)
- **Completed:** Phase 0 foundation; Phase 1 discovery; adaptive fixed-header/scrolling-content/fixed-footer panel; reusable native design tokens and row/section components; discovery refresh and loading/error/success states; application icons; accessibility labeling; panel sizing and screen-boundary tests.
- **Pending:** Manual light/dark, keyboard/focus, Reduce Motion, multiple-resolution and multi-display review; Phase 1 device arrival/removal matrix across built-in, Bluetooth, USB, and HDMI hardware.
- **Build status:** Passed (`xcodebuild ... build`). ARM64 bundle and ad-hoc signing completed.
- **Test status:** 9/9 passed with direct Apple `xctest` (four XCTest and five Swift Testing tests), including panel sizing/bounds and real Core Audio service startup/enumeration/teardown. The shared scheme's test build passes; this managed session still blocks `xcodebuild test` from connecting to `com.apple.testmanagerd.control`.
- **Known issues:** The managed GUI automation surface could not attach to the menu-bar-only agent application, so visual and interaction matrices remain manual verification items. Hardware hot-plug and the full built-in/Bluetooth/USB/HDMI matrix also remain pending. No capture, processing, or routing exists.
- **Technical decisions:** Main-actor store and listener lifecycle; public HAL device/process properties; stable device UID and PID-qualified bundle identity; immutable snapshots; three-layer native design tokens; fixed outer regions with size-based scrolling; pure panel sizing/positioning calculations; no third-party dependencies.
- **Blockers:** The Xcode test-manager sandbox prevents standard test launch; direct Apple `xctest` is the verified runner. Hardware matrix access is pending.
- **Next recommended task:** Implement and validate the Phase 2 process-tap capture lifecycle using installed public Core Audio APIs.

## Autonomous implementation checklist

### Phase 2 — v0.3.0

- [ ] Verify installed SDK tap, muting, aggregate-device, and I/O semantics.
- [ ] Implement permission reporting and process-specific capture lifecycle.
- [ ] Implement private aggregate-device ownership and idempotent teardown.
- [ ] Implement real-time-safe transient PCM transport and capture counters.
- [ ] Render captured audio to an output without duplicate playback.
- [ ] Cover lifecycle, buffer, format, failure, and cleanup behavior.
- [ ] Complete manual permission/audio-path validation or document the external blocker.

### Phase 3 — v0.4.0

- [ ] Implement click-free gain and mute processing with synthetic PCM tests.
- [ ] Integrate independent per-application control state and UI.
- [ ] Validate isolation and unmanaged-application behavior.

### Phase 4 — v0.5.0

- [ ] Implement UID-based per-application routes and device renderers.
- [ ] Implement device mixers, conversion/channel mapping, fallback, and recovery.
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

