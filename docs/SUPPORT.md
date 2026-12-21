# Support and diagnostics

For audio problems, note the app name, whether it is ignored, selected route, active destination, device transport/sample rate, and visible error. Use Retry Controls for a failed app; use Refresh for discovery failure. Check system-audio permission in Settings. Never grant microphone access for this build.

If a hardware volume write has no audible effect, use the device inspector's software-volume override. Software volume affects managed streams only and multiplies any existing hardware attenuation.

For multi-output issues, first test each destination alone. Different hardware and Bluetooth can have different acoustic latency. An estimated clock offset or an overload count is diagnostic evidence, not a synchronization guarantee. Switching membership restarts the affected application's route.

Before reporting a problem, reproduce after quitting/reopening FreeFlow and confirm ordinary playback returns on quit. Do not delete saved settings without noting that reset returns volume to full, unmutes apps, clears profiles/device preferences, and follows System Default.

Useful reports include macOS version, FreeFlow version/build, steps, routing topology, whether it reproduces with single-output routing, and whether reconnect or sleep/wake is involved. UID and application metadata can identify your setup; review before sharing. Do not record or send captured audio.
