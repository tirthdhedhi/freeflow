# Submix Agent Instructions

## Identity and scope

Submix (`dev.tirthdhedhi.submix`) is a native macOS 15+ menu bar app, currently development version 0.6.0 (build 14), built with Swift 6 for Apple Silicon. Its purpose is local, granular per-application audio control and routing. The product must be independently designed; never copy code, assets, text, or proprietary behavior from competing applications.

All roadmap phases through production readiness are approved for autonomous implementation. Continue across phase boundaries after successful implementation and validation; pause only for genuine permission, hardware, authentication, destructive-operation, signing/notarization, or irresolvable architectural blockers. Never claim a feature, test result, visual check, hardware result, or API behavior that was not verified.

## Architecture and engineering

- Use SwiftUI for declarative UI and AppKit where native lifecycle or window behavior requires it.
- Present the primary interface in a reusable `NSPanel` hosted by `NSHostingView`, horizontally centered on the clicked status item's display and approximately 8 points below that display's usable top edge. Recalculate placement on every open, support multi-display/menu-bar/notch layouts, toggle from the status item, and dismiss on outside click or Escape.
- Separate views, observable application state, services, audio engine/capture, routing, processing, and output concerns as those modules become necessary. Do not create speculative abstractions or empty placeholders.
- Prefer public Apple APIs and the installed SDK. Avoid third-party dependencies unless the user approves a demonstrated need.
- Identify audio devices by persistent Core Audio UID and applications by a stable identity, with graceful fallback when either disappears.
- End management cleanly and restore normal system audio on failure, termination, or user request.
- Keep source names explicit, types small, access control intentional, and mutable state owned by one clear concurrency domain.
- Compile in Swift 6 language mode. Address concurrency diagnostics instead of suppressing them.

## Real-time audio safety

Future render/capture callbacks must perform no allocation, blocking locks, file/network I/O, logging, Objective-C messaging with unpredictable cost, actor hops, or other unbounded work. Preallocate buffers and communicate through bounded, real-time-safe structures. Treat sample-rate conversion, device clocks, underruns, and teardown as explicit design concerns.

## Privacy

All processing stays local. Never record, persist, analyze for unrelated purposes, or transmit captured audio. Request only system-audio capture access when the feature is actually invoked. Do not request microphone permission unless a separately approved feature genuinely uses microphone input.

## Build and test

```sh
xcodebuild -project Submix.xcodeproj -scheme Submix -configuration Debug -derivedDataPath DerivedData build
xcodebuild -project Submix.xcodeproj -scheme Submix -configuration Debug -derivedDataPath DerivedData test
```

Add meaningful unit coverage for nontrivial model and state logic. Hardware/audio-path work also requires integration and manual device-matrix testing documented in `docs/TESTING.md`.

## Development workflow

Inspect before editing; preserve unrelated work; build frequently; resolve relevant warnings; update README, architecture, roadmap, progress, testing, and changelog documents when behavior or decisions change. Continue automatically across phase boundaries under the standing all-phases approval.

### Git workflow

Before every development phase:

- Verify repository status, the current branch, and the configured remote.
- Fetch remote changes and check for divergence and uncommitted changes.
- Preserve existing user changes.
- Review the latest commit and version tag.

During development:

- Create meaningful, atomic commits for successfully validated features using Conventional Commits.
- Keep the repository organized and buildable.
- Never commit credentials, secrets, generated build files, or personal Xcode configuration.
- Maintain an appropriate `.gitignore`.

After every successfully completed phase:

1. Build the application.
2. Run automated tests.
3. Resolve compilation errors and relevant warnings.
4. Update the application version and increment the build number.
5. Update `README.md` and all relevant project documentation.
6. Maintain `CHANGELOG.md`.
7. Create the final milestone commit.
8. Create an annotated Git version tag.
9. Push commits and the milestone tag to the existing GitHub repository.
10. Verify that local and remote commits match.
11. Verify that the working tree is clean.

Do not tag a phase as complete when essential acceptance criteria remain unverified. Document pending hardware and manual tests separately.

### Version roadmap

- Phase 0: v0.1.0
- Phase 1: v0.2.0
- Phase 1.1: v0.2.1
- Phase 2: v0.3.0
- Phase 3: v0.4.0
- Phase 4: v0.5.0
- Phase 5: v0.6.0
- Phase 6: v0.7.0
- Phase 7: v0.8.0
- Release candidates: v1.0.0-rc.1 and subsequent verified candidates
- Phase 8: v1.0.0

Use patch versions for bug fixes between milestones. Keep the Xcode marketing version, bundle metadata, Git tags, and changelog consistent.

### Commit conventions

- `feat`: new functionality
- `fix`: bug fixes
- `refactor`: architectural improvements
- `perf`: performance improvements
- `test`: automated tests
- `docs`: documentation updates
- `chore`: maintenance and configuration
- `build`: build-system changes
- `ci`: continuous-integration changes

### Git safety

- Never force-push or rewrite published history.
- Never delete an existing branch or tag without approval.
- Never silently overwrite user changes or change repository visibility.
- Never push credentials or sensitive information.
- Never create empty commits merely to increase activity.
- Stop and report unresolved merge conflicts.
- Request execution approval when sandbox restrictions prevent Git or network operations.
- Never claim a push succeeded until the remote state has been verified.

### Phase completion report

At the end of every phase, report the application version, build number, build and test results, commits created, latest commit hash, version tag, GitHub push status, local/remote synchronization status, working-tree status, and remaining blockers.


The user authorized the one-time restoration of the independent project lineage and force-with-lease update of main for the Submix rename. The normal no-history-rewrite policy remains in force for future work.

## UI interaction preferences

- Controls must remain borderless when clicked, selected, or recording shortcuts. Do not introduce native focus rings; use a subtle fill or text change for focus and hover feedback.
- Align shortcut recorders in a fixed-width trailing column, reserving space for the clear action even when unassigned.
- Do not introduce scrolling in the popup or routing panels; use bounded pages when necessary.
