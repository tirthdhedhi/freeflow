# Progress

- **Current phase:** Phase 1 — Audio device and process discovery (approved; installed-SDK API verification begun)
- **Completed:** Phase 0 foundation; AppKit status item and reusable SwiftUI-hosting panel; top-center visible-frame positioning; multi-display coordinate handling; toggle/outside-click/Escape dismissal; Settings; Quit; agent-app metadata; placement tests; documentation; Debug build.
- **Pending:** Manual multi-display and appearance review of the panel. Phase 1 device/process models, services, listeners, integration tests, and hardware matrix remain to be implemented.
- **Build status:** Passed (`xcodebuild ... build`). ARM64 bundle and ad-hoc signing completed.
- **Test status:** 4/4 passed with direct Apple `xctest`, including two panel-coordinate tests. The test target builds through the shared scheme; this managed session still blocks `xcodebuild test` from connecting to `com.apple.testmanagerd.control`.
- **Known issues:** The managed execution surface could not launch or visually inspect the menu-bar-only app; manual panel and multi-monitor verification is required. No audio functionality exists yet.
- **Technical decisions:** Main-actor AppKit `NSStatusItem`/`NSPanel` lifecycle with SwiftUI `NSHostingView`; placement from the clicked item's screen `visibleFrame`; native Settings scene; explicit Info.plist; no third-party dependencies; deterministic monitor/status-item teardown; testable pure placement model.
- **Blockers:** Workspace policy prevents `.git` creation; sandbox denies Xcode test-manager and GUI launch services.
- **Next recommended task:** Implement Phase 1 read-only device and process discovery using the verified public Core Audio properties, while completing the panel's manual display matrix.

