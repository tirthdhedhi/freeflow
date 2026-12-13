# FreeFlow Agent Instructions

## Identity and scope

FreeFlow (`dev.tirthdhedhi.freeflow`) is a native macOS 15+ menu bar app, version 0.1.0, built with Swift 6 for Apple Silicon. Its purpose is local, granular per-application audio control and routing. The product must be independently designed; never copy code, assets, text, or proprietary behavior from competing applications.

Phase 1 is the current approved scope. Do not implement Phase 2 or later without explicit user approval. Never claim a feature, test result, visual check, hardware result, or API behavior that was not verified.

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
xcodebuild -project FreeFlow.xcodeproj -scheme FreeFlow -configuration Debug -derivedDataPath DerivedData build
xcodebuild -project FreeFlow.xcodeproj -scheme FreeFlow -configuration Debug -derivedDataPath DerivedData test
```

Add meaningful unit coverage for nontrivial model and state logic. Hardware/audio-path work also requires integration and manual device-matrix testing documented in `docs/TESTING.md`.

## Workflow

Inspect before editing; preserve unrelated work; build frequently; resolve relevant warnings; update README, architecture, roadmap, progress, and testing documents when behavior or decisions change. Keep `.gitignore` current. Do not commit, create remotes, or push without explicit approval. Recommend a commit message instead. Stop at phase boundaries for approval.

