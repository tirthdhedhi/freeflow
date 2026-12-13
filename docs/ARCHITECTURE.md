# Architecture

This document separates the small **implemented Phase 0 foundation** from the **proposed audio architecture**. Proposed sections describe direction, not working functionality.

## Implemented architecture

`FreeFlowApp` owns the native SwiftUI Settings scene and installs `FreeFlowApplicationDelegate`. A main-actor `MenuBarController` owns one AppKit `NSStatusItem` and one reusable `NSPanel`; the existing `MenuBarContentView` is embedded with `NSHostingView`. Every open resolves the screen from the clicked status item's window and positions the panel horizontally at the center of that screen's `visibleFrame`, 8 points below its top edge. Using `visibleFrame` respects the menu bar, notch, Dock, display origin, and resolution. Global and local event monitors dismiss the panel for outside clicks and Escape and are removed whenever the panel hides or its controller is released. The panel uses native window colors and appearance inheritance.

`MenuBarContentView` presents identity, the honest uninitialized engine state, an empty state, Settings, and Quit. `ApplicationInfo` reads display name and version from bundle metadata so UI and tests do not duplicate release values. No audio APIs, permission requests, services, persistence, or background agents run in Phase 0. `LSUIElement` keeps the application out of the Dock.

## Proposed architecture

### Lifecycle and state

An app-level model on the main actor will coordinate UI-facing snapshots and commands. Long-lived audio services will have explicit start, stop, interruption, and recovery state machines. Startup will discover state but will not capture until a user action requires it. Shutdown must dismantle taps, output units, and aggregates in dependency order and return applications to normal system output.

### Menu bar interface

SwiftUI remains the presentation layer. Views observe immutable snapshots rather than Core Audio objects. AppKit bridges are reserved for behavior SwiftUI does not expose. UI controls enqueue commands; they never manipulate a real-time graph directly.

### Device discovery

A Core Audio device service will listen for device-list, default-device, alive-state, nominal sample-rate, and data-source changes. Models will include transport type, capabilities, channel layout, and stable device UID. UI will distinguish temporarily unavailable saved devices from unsupported devices.

### Audio process discovery

The process service will use public Core Audio process-object APIs available on the deployment target to identify active audio clients. It will map process identity to audit/PID and bundle metadata defensively because processes can terminate during enumeration.

### Process taps and capture

One or more Core Audio process taps will select approved processes. Tap and aggregate-device ownership will be explicit, with idempotent teardown. Permission will be requested only when capture starts. Captured buffers are transient and are never recorded, persisted, or transmitted.

### Capture and processing pipeline

The control plane configures immutable graph state outside callbacks. The data plane receives noninterleaved or interleaved PCM, applies precomputed gain ramps and mute, and writes to bounded output paths. Buffers, converters, and routing tables are allocated before rendering.

### Volume and mute

Per-application gain will use click-free ramps. Mute is represented as a target gain, avoiding separate discontinuous behavior. UI values are normalized; the processing layer owns conversion and smoothing.

### Routing and device-specific mixing

Each captured application feeds only its selected device buses. Per-device mixers combine application streams with headroom and clipping policy. Route mutation builds a replacement configuration off-thread, then swaps it at a safe boundary.

### Multi-device output, sample rates, and clocks

Multiple physical devices have independent clocks. Each output path will negotiate its device format and use preallocated sample-rate conversion where necessary. Drift estimation will compare producer/consumer positions; small asynchronous ratio corrections or bounded buffering will prevent gradual overrun/underrun. Apple aggregate devices may be evaluated, but behavior and cleanup must be validated before adoption.

### Persistence

Preferences will store application identity, gain/mute, route intent, and device UIDs—not transient object IDs. A versioned local format (likely `UserDefaults` for small settings) will support migrations. Missing devices retain intent without silently routing to an unsafe destination.

### Recovery and errors

Errors will be typed and classified as transient, permission, unsupported-format, or fatal-to-route. Device removal, process exit, sleep/wake, default-device changes, and engine failure trigger bounded recovery with observable state. Partial failure of one route must not corrupt unrelated routes.

### Real-time constraints

Callbacks must not allocate, block, log, access persistence, perform actor calls, or mutate UI state. They use preallocated memory and bounded real-time-safe communication. Diagnostics are counters sampled by the control plane. Performance tests will enforce callback timing, underrun counts, memory stability, and teardown safety.

