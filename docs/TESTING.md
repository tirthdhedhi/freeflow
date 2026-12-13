# Testing Strategy

## Current automated testing

Phase 0 unit tests validate bundle metadata mapping, the honest initial audio-engine status, and panel placement for primary and offset display coordinate spaces. Builds and tests use the shared scheme and project-local `DerivedData/` directory. Future state reducers and format/routing calculations should remain testable without hardware.

## Integration testing

Phase 1 adds listener lifecycle tests using real Core Audio enumeration. Later phases require controlled start/stop tests for taps, output units, converters, route replacement, permission outcomes, and teardown. Integration tests must never record buffers to disk.

## Manual Phase 0 procedure

1. Build and open `DerivedData/Build/Products/Debug/FreeFlow.app` in a logged-in macOS session.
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

