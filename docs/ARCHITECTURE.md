# Architecture

## Current implementation — 2026-12-26

The historical phase descriptions below are retained for context. Current behavior supersedes their read-only UI, scrolling, or future-processing descriptions.

- The 520-point SwiftUI mixer uses native panel hosting, bounded pagination, shared fader widths, and borderless hover feedback. Five Settings tabs are General, Audio, Shortcuts, Updates, About. A retained settings window activates and comes to the front on gear clicks.
- Per-app controls persist independent 0–1 gain and 1–4 boost. The engine receives their product. Legacy gain-only entries migrate without changing the effective gain. EQ enable state is independent of ten saved band values; bypass supplies a flat curve without replacing saved values.
- The render path copies the tap into separate output-device channel ranges, applies ten peaking filters and ramped gain, then per-device gains. EQ state is preallocated; coefficient scalars and gain targets use atomic storage. Boost/EQ processing uses a hard peak ceiling. Coefficients are calculated on the control plane, not in audio callbacks.
- Multi-output uses a non-stacked private aggregate because Submix performs channel fan-out itself, with an explicit clock device and drift compensation on secondary devices. Acoustic/Bluetooth latency alignment is not guaranteed.
- Visible input/output rows refresh hardware levels every 250 ms using cancellation-aware view tasks. The reader supports master or fallback channel scalars and master mute state. Software-only outputs retain their software gain controls.
- Carbon registrations provide global shortcuts. An opt-in main-run-loop event tap intercepts hardware media keys when Accessibility is authorized. The temporary nonactivating HUD does not take focus.
- Bluetooth discovery lives under Edit, with connection work off the main actor. Headphone text import reads local GraphicEQ points and approximates them at ten bands per application.


This document separates the implemented foundation, discovery, and Phase 2 capture path from proposed processing and routing work. Proposed sections describe direction, not working functionality.

## Implemented architecture

`SubmixApp` owns the native SwiftUI Settings scene and installs `SubmixApplicationDelegate`. A main-actor `MenuBarController` owns one AppKit `NSStatusItem` and one reusable `NSPanel`; the existing `MenuBarContentView` is embedded with `NSHostingView`. Every open resolves the screen from the clicked status item's window and positions the panel horizontally at the center of that screen's `visibleFrame`, 8 points below its top edge. Using `visibleFrame` respects the menu bar, notch, Dock, display origin, and resolution. Global and local event monitors dismiss the panel for outside clicks and Escape and are removed whenever the panel hides or its controller is released. The panel uses native window colors and appearance inheritance.

`AudioDiscoveryStore` owns the UI-facing snapshot on the main actor. `CoreAudioDiscoveryService` reads output devices and Core Audio process objects using public HAL properties, identifies devices by persistent UID, filters devices without output channels, and reports name, transport, channel count, sample rate, and default status. It filters process objects to applications with active output I/O and resolves nested helper bundles to their outermost owning application for the user-facing name and icon. System device/process-list listeners and per-process running-output listeners refresh immutable snapshots; shutdown removes every listener. Discovery never creates a tap or triggers capture permission.

`AudioCaptureStore` automatically manages every active audio application on the main actor; no media-looking engine toggle is exposed. Each process owns an independent `ProcessTapCaptureSession`, state, controls, statistics, watchdog, and selected output UID. Changing one route restarts only that process. Each session creates a private process-wide stereo `CATapDescription`, then creates a private aggregate whose initial composition contains both the tap and selected physical output. Capture is intentionally not restricted to the destination UID: the application is the source and the aggregate subdevice is the independently selected destination. The aggregate starts I/O explicitly instead of waiting for tap auto-start. The physical output is the clock master; the tap uses maximum-quality drift compensation and remains fully muted while Submix renders its processed PCM. Startup waits for the aggregate to report alive before starting its I/O procedure. A three-second per-process no-callback watchdog performs a clean teardown and exposes a typed failure rather than leaving the interface indefinitely preparing. Process exit also stops only its session, and teardown reverses I/O procedure, aggregate device, and tap ownership. No PCM is recorded, persisted, or transmitted.

The render callback performs bounded buffer copies and lock-free counter increments only. It does not allocate, log, block, invoke actors, or touch UI state. The main actor samples atomic callback/frame counters every half second for diagnostics.

`MenuBarContentView` presents identity and the live read-only discovery snapshot, Settings, and Quit. `ApplicationInfo` reads display name and version from bundle metadata so UI and tests do not duplicate release values. `LSUIElement` keeps the application out of the Dock.

The Phase 1.1 interface uses a fixed compact header, fixed action footer, and a flexible `ScrollView` content region. `PanelSizing` derives an ideal height from row counts and clamps it to the clicked display's usable height; `PanelPositioning` then keeps the result inside that display's visible frame. Snapshot and status changes trigger resizing while the panel is visible. `DesignSystem/` provides shared primitive and semantic tokens plus reusable section, device-row, application-row, and icon-container components. Colors come from native macOS semantic values and materials so appearance follows the system.

## Proposed architecture

### Lifecycle and state

An app-level model on the main actor will coordinate UI-facing snapshots and commands. Long-lived audio services will have explicit start, stop, interruption, and recovery state machines. Startup will discover state but will not capture until a user action requires it. Shutdown must dismantle taps, output units, and aggregates in dependency order and return applications to normal system output.

### Menu bar interface

SwiftUI remains the presentation layer. Views observe immutable snapshots rather than Core Audio objects. AppKit bridges are reserved for behavior SwiftUI does not expose. UI controls enqueue commands; they never manipulate a real-time graph directly.

### Device discovery (implemented foundation)

Phase 1 listens for device-list and default-output changes and refreshes stable identity and basic output capabilities. Later routing work will add alive-state, nominal sample-rate, and data-source listeners plus unavailable saved-device reconciliation.

### Audio process discovery (implemented)

The discovery service uses public Core Audio process-object APIs to identify clients with running output I/O. It maps process PID and bundle metadata defensively because processes can terminate during enumeration. Device, process-list, and process-running listeners provide immediate updates, while a lightweight 1.5-second main-run-loop reconciliation covers missed transition notifications. Once a process produces audio, its row is retained while its Core Audio process object exists, with active and paused state tracked separately.

### Process taps and capture (Phase 2 implemented)

The initial implementation supports one selected process and the default output as an end-to-end proof. Later routing phases generalize this ownership model to concurrent applications and device-specific renderers. Permission is requested only when capture starts. Captured buffers remain transient.

### Capture and processing pipeline

The control plane configures immutable graph state outside callbacks. The data plane receives noninterleaved or interleaved PCM, applies precomputed gain ramps and mute, and writes to bounded output paths. Buffers, converters, and routing tables are allocated before rendering.

### Volume and mute (Phase 3 processing implemented)

`RealtimeGainProcessor` consumes an atomic normalized target and applies a bounded linear ramp to Float32 or Float64 PCM. Mute is represented as a zero target gain, avoiding separate discontinuous behavior. Each discovered process has independent in-memory UI control state and its own pass-through session consumes only that process's state. Concurrent per-application isolation has been validated with Dia and Spotify.

### Routing and device-specific mixing

The current implementation creates an independent aggregate and selected physical-device route for every managed process; Core Audio mixes concurrent aggregates that target the same device. Route intent is separate from the active device: an application either follows the system default or retains a persistent preferred UID. Discovery changes resolve that intent again, restart only affected sessions, fall back to the current default when a preferred device disappears, and automatically restore the preferred route when it returns. Later work may consolidate same-device streams into explicit per-device mixers for controlled headroom, clipping policy, and more efficient route replacement.

### Multi-device output, sample rates, and clocks

Multiple physical devices have independent clocks. Each output path will negotiate its device format and use preallocated sample-rate conversion where necessary. Drift estimation will compare producer/consumer positions; small asynchronous ratio corrections or bounded buffering will prevent gradual overrun/underrun. Apple aggregate devices may be evaluated, but behavior and cleanup must be validated before adoption.

### Persistence

`ApplicationAudioPreferences` owns a version-1 JSON document in local UserDefaults. It stores app identity, gain/mute, and preferred device UID (nil means System Default), excluding live destinations, PIDs, object IDs, and audio. Identity prefers the owning application's bundle identifier, then its standardized application path, then the process bundle identifier. Unknown identities remain session-only. Controls are loaded before session startup and saved on user changes, on the main actor. Multiple helpers of one app share intent. Missing pinned devices retain intent through the existing fallback/restoration resolver. A reset publisher updates live controls and reconciles routes. Unsupported versions are preserved read-only until reset; corrupt documents fall back to defaults and may be replaced by an explicit control change. Version 1 is the initial schema; no older persisted schema exists to migrate. Gain/mute initializes the gain processor before I/O starts; later changes retain smoothing.

### Recovery and errors

Errors will be typed and classified as transient, permission, unsupported-format, or fatal-to-route. Device removal, process exit, sleep/wake, default-device changes, and engine failure trigger bounded recovery with observable state. Partial failure of one route must not corrupt unrelated routes.

### Real-time constraints

Callbacks must not allocate, block, log, access persistence, perform actor calls, or mutate UI state. They use preallocated memory and bounded real-time-safe communication. Diagnostics are counters sampled by the control plane. Performance tests will enforce callback timing, underrun counts, memory stability, and teardown safety.


Core Audio scalar/structure reads require an explicit value type at every call site. This prevents optional inference through `try?` and nil coalescing from using the wrong memory representation. System Default requires a discovered default marker; it does not guess speakers.

Saved-settings release update: v0.5.1/build 8 finalizes this increment after user-confirmed saving/restoration. Phase 7 as a whole is incomplete and Phase 5 remains on hold. Reset-dialog, broader hardware/format, accessibility, and soak checks remain separate pending validation.

## Expanded development architecture

The application delegate subscribes to discovery independently of panel visibility. Workspace sleep stops discovery/capture; wake clears session attempts and restarts discovery. Core Audio service restarts increment snapshot generation; capture tears down stale sessions. The callback watchdog detects stalled counts while the source is producing audio.

Preferences v3 consolidate profiles/device settings and add optional app metadata, pin/ignore policy, and multiple preferred UIDs while reading v1 entries. Ignoring releases the app session. Profiles snapshot app entries. Global shortcuts use Carbon's registered hotkeys, disabled by default; no event tap or Accessibility input interception is needed. Automation uses validated URL query commands.

Multiple destinations use a stacked private aggregate with the first available selected device as clock master, and Core Audio drift compensation on other devices. Tap stereo is mapped independently into each destination's channels. Render layouts are checked before starting I/O. Membership changes restart only the affected process. Submix exposes a control-plane clock-rate estimate from device sample/host timestamps but does not align acoustic latency itself. Overload notifications update atomic counters on a main-queue listener; they are not a complete underrun metric.

App gain/metering is followed by per-output gain. Output gain storage is capped at 128 channels and allocated before I/O; atomic targets belong to the control plane, smoothed current values to the render callback. Callback captures own the processors until I/O teardown. HAL volume writes and all preference I/O occur outside the callback.

See BACKLOG.md for unresolved acceptance and architectural limits; no completed multi-device acceptance is claimed.

## UI build 10

Settings uses seven semantic sidebar destinations and native controls. Shared AudioRouteControl opens single-output or staged multi-output popovers; AudioRoutingDraft normalizes user selection without mutating route intent until Apply. Permission and update rendering use typed observable states. User control/policy changes invalidate the active profile label. DeviceVolumeControl owns inspector/row hardware values on the main actor. The reusable panel recognizes child windows and attached sheets during dismissal and sizes for inactive pinned applications. Audio processing is unchanged by this interface increment.

## Submix identity increment

Submix 0.6.0/build 11 restores the independent project lineage with original code and artwork. The existing repository URL is retained. New app identity and menu-bar/audio permission behavior require manual validation; previous UI/audio acceptance limitations still apply. No release tag is claimed.

## Compact mixer build 12

Implemented the provided compact design in native views. Added explicit Core Audio default-device selection and input hardware-volume access on the UI/control plane; no input PCM capture or microphone-recording permission. Existing capture/routing/DSP remains independent. Tests cover stable input identities and rejection of missing default devices without changing the system selection. Manual checks remain: fader drag/keyboard/VoiceOver, output/input switching, edit/restore, paused/muted controls, routing Apply/Cancel, unsupported input levels, multi-display placement, and audio continuity.

Build 13: the mixer has no ScrollView. SwiftUI natural-height measurements drive panel sizing; bounded row pages handle display overflow, including edit-mode rows, instead of scrolling. Debug build and all 43 tests passed. Manual resize, many-row, input/edit-toggle, and multi-display checks remain pending.

Build 14: Edit mode lists hidden and visible outputs together and saved apps with eye/pin controls. App hiding persists separately from ignoring and does not stop management or alter saved gain/mute/routes. Hidden outputs remain available in Edit for restoration. Custom slider outlines and mixer focus effects are removed; keyboard/accessibility actions remain. Debug/Release builds and 44 tests pass, including hide/unhide persistence, unchanged audio intent, and reset. Manual eye-toggle, dimming, inspector, click/drag border, and keyboard checks remain pending. No new release tag is created.
