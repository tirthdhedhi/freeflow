# FreeFlow 0.6.0 UI specification

These boards define the final interface direction for build 9. They cover the complete feature inventory and use native macOS patterns, semantic colors, SF Symbols, compact controls, and accessible contrast.

## 1. Menu panel and application states

![Menu panel and application states](images/freeflow-ui-spec-1-panel-states.png)

Includes playing, paused, inactive pinned, ignored, unavailable-device fallback, multiple-output, permission, unsupported-format, stalled-capture, loading, empty, failure, and recovery states.

## 2. Routing and output devices

![Routing and output-device management](images/freeflow-ui-spec-2-routing-devices.png)

Includes single-device routing, simultaneous-output selection and latency warnings, device favorites and volume, hidden-device recovery, and the device inspector with secondary diagnostics.

## 3. Settings and confirmations

![Settings screen family](images/freeflow-ui-spec-3-settings.png)

Includes General, Applications, Profiles, Shortcuts, Devices, Permissions & Updates, About, automation help, reset confirmation, and profile-deletion confirmation.

## Interaction principles

- The signal meter is visually distinct from the volume slider and is not presented as a calibrated true-peak meter.
- Inactive pinned applications remain configurable without duplicating active application cards.
- System Default is explained as following the current macOS output; explicit routes retain their device intent.
- Multiple-output controls disclose possible audible latency and brief interruptions during membership changes.
- Raw device UIDs and clock/latency readings remain inside the inspector or diagnostics surfaces.
- Permission UI uses observed states such as **Not yet verified** instead of claiming access without evidence.
- Favorites organize devices only; they never imply or change the macOS default output.
- Global reset clearly distinguishes cleared audio preferences from retained login and shortcut choices.
