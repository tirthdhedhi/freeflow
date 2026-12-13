# Progress

- **Current phase:** Phase 1 — Audio device and process discovery implemented (v0.2.0 milestone)
- **Completed:** Phase 0 foundation; persistent-UID output-device models; transport/channel/sample-rate/default-device capability mapping; active output-process mapping; listener-backed device/process refresh; deterministic listener teardown; observable read-only UI; lifecycle, failure, and live Core Audio enumeration tests.
- **Pending:** Manual multi-display/appearance review and Phase 1 device arrival/removal matrix across built-in, Bluetooth, USB, and HDMI hardware. Phase 2 requires separate approval.
- **Build status:** Passed (`xcodebuild ... build`). ARM64 bundle and ad-hoc signing completed.
- **Test status:** 7/7 passed with direct Apple `xctest` (two XCTest and five Swift Testing tests), including real Core Audio service startup/enumeration/teardown. The shared scheme's test build passes; this managed session still blocks `xcodebuild test` from connecting to `com.apple.testmanagerd.control`.
- **Known issues:** Hardware hot-plug and the full built-in/Bluetooth/USB/HDMI matrix remain manual verification items. No capture, processing, or routing exists.
- **Technical decisions:** Main-actor store and listener lifecycle; public HAL device/process properties; stable device UID and PID-qualified bundle identity; immutable snapshots; transient enumeration races skipped until the next notification; no third-party dependencies.
- **Blockers:** The Xcode test-manager sandbox prevents standard test launch; direct Apple `xctest` is the verified runner. Hardware matrix access is pending.
- **Next recommended task:** Complete the documented manual hardware matrix, then seek explicit approval before Phase 2 capture work.

