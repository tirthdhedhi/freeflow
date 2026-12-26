# Support and diagnostics

For audio problems, note the app name, whether it is ignored, selected route, active destination, device transport/sample rate, and visible error. Use Retry Controls for a failed app; use Refresh for discovery failure. Check system-audio permission in Settings. Never grant microphone access for this build.

If a hardware volume write has no audible effect, use the device inspector's software-volume override. Software volume affects managed streams only and multiplies any existing hardware attenuation.

For multi-output issues, first test each destination alone. Different hardware and Bluetooth can have different acoustic latency. An estimated clock offset or an overload count is diagnostic evidence, not a synchronization guarantee. Switching membership restarts the affected application's route.

Before reporting a problem, reproduce after quitting/reopening Submix and confirm ordinary playback returns on quit. Do not delete saved settings without noting that reset returns volume to full, unmutes apps, clears profiles/device preferences, and follows System Default.

Useful reports include macOS version, Submix version/build, steps, routing topology, whether it reproduces with single-output routing, and whether reconnect or sleep/wake is involved. UID and application metadata can identify your setup; review before sharing. Do not record or send captured audio.


## First launch and permissions

See [installation](INSTALLATION.md) for the non-notarized beta's per-app Open Anyway flow, permission setup, and updates. A Homebrew tap has not been published yet. Do not disable macOS security globally to install Submix.

## Volume, EQ and shortcuts

If the volume differs from macOS, leave the popup open briefly; hardware levels refresh every 250 ms. Verify whether software-volume override is active and distinguish app volume from device volume. Boost multiplies app gain independently. EQ bypass preserves the curve, so switching it back on restores the same settings. Imported correction is per app, not per headphone.

If a shortcut fails, clear it and record a combination not reserved by macOS or another app. For media keys, verify Accessibility access and return to Settings after changing permission. Media-key actions target the audible application rather than system device volume.

## Bug reports

Use the repository's Issues → Bug report template. Include reproduction steps and expected/actual behavior, version/build, macOS and device types. Screenshots should exclude private content. Security problems should follow [SECURITY.md](../SECURITY.md) rather than a public bug report.
