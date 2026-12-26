# Submix 0.6.0 UI specification

## Current UI override — 2026-12-26

The accepted UI uses a 520-point popup, aligned equal-width volume bars, speaker/mic header tabs, centered device summary, and Edit/Settings on the right. Edit contains device/app organization and bottom Device Discovery; Bluetooth is not a header control. App output icons open compact Single/Multi routing. Boost is a borderless multiplier beside the route label; EQ expands inline with ten vertical bands, presets, bypass, and local profile import. Controls use hover fills rather than clicked borders. Lists use pages, not scroll regions. Settings uses five centered icon tabs: General, Audio, Shortcuts, Updates, About. Shortcut recorders align in one fixed trailing column and clear immediately.

Earlier specifications below are historical where they conflict with this override.

These boards define the final interface direction for build 9. They cover the complete feature inventory and use native macOS patterns, semantic colors, SF Symbols, compact controls, and accessible contrast.

## 1. Menu panel and application states

![Menu panel and application states](images/submix-ui-spec-1-panel-states.png)

Includes playing, paused, inactive pinned, ignored, unavailable-device fallback, multiple-output, permission, unsupported-format, stalled-capture, loading, empty, failure, and recovery states.

## 2. Routing and output devices

![Routing and output-device management](images/submix-ui-spec-2-routing-devices.png)

Includes single-device routing, simultaneous-output selection and latency warnings, device favorites and volume, hidden-device recovery, and the device inspector with secondary diagnostics.

## 3. Settings and confirmations

![Settings screen family](images/submix-ui-spec-3-settings.png)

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

## Build 10 implementation

The detailed seven-page sidebar family is authoritative where it differs from the earlier three-tab board. Screens bind to real preferences, capture/discovery states, hardware volume, and update/login services; names and values shown in the boards are examples, not production constants. No fake Play action is added for paused apps.

Application cards expand/collapse and provide pin/ignore/reset/retry, signal meters, saved controls while paused, routing, and contextual failures. Pinned inactive apps open an editable sheet. Routing popovers explain System Default; multi-output drafts commit only on Apply. Device cards expose favorites, volume, and a modal inspector, with hidden-device restoration in the Devices page. Native alerts confirm resets, deletion, and profile replacement. Shortcut keys retain the implemented Control-Option modifier contract; the boards do not introduce unrestricted key recording.

Validation: actual SwiftUI fixture renders covered dark/light Settings, playing/paused/ignored/permission/unsupported/stalled cards, routing drafts, and device layouts. An isolated native background preview navigated all seven pages; General, Devices, and Permissions & Updates screenshots were inspected. The background tool could not establish text-editing focus reliably, so profile text entry and confirmation interactions remain manually unverified. No system settings, permissions, login registration, hardware volume, or production saved settings were changed during preview checks.

Live panel interactions (outside click/Escape around child popovers and sheets), foreground keyboard/VoiceOver, and real audio route selection still require acceptance. No v0.6.0 completion tag is claimed.

## Compact mixer — build 12

The user-provided `/Users/tirthdhedhi/Desktop/Submix-preview.zip` and screenshot supersede the earlier main-panel layout. The preview's React fixture is a design reference only: the shipping app remains native SwiftUI/AppKit and adds no React/Lucide dependencies or mock devices. Layout uses width 468, padding 12, 47-point rows, a dark blue-gray surface, muted secondary labels, and accent #8aa6ff. Output devices precede applications, separated by a thin rule; header contains mode, current devices, edit, and Settings; footer retains Quit.

Device identities select the real system output/input. Writable hardware levels are exposed, with software gain for managed output streams when hardware is unsupported. No microphone PCM is captured and no microphone recording permission is requested. Unavailable input scalars are explicitly labeled. App identity uses real icons with a letter fallback; meters use observed render peaks. Edit mode clearly states that unchecking releases app management, and provides hidden-device restoration. Multi-output selection retains staged Apply/Cancel and latency notices in the existing route popover.

The fader is a SwiftUI track/thumb with drag, focus, arrow keys, and accessibility adjustment. The Settings meter toggle persists through AppStorage. The ZIP's single settings checkbox does not remove the existing advanced Settings pages. The reusable NSPanel keeps its established top-center placement rather than drawing a fake browser menu bar or moving to the preview's HTML anchoring.

Build 13: the mixer has no ScrollView. SwiftUI natural-height measurements drive panel sizing; bounded row pages handle display overflow, including edit-mode rows, instead of scrolling. Debug build and all 43 tests passed. Manual resize, many-row, input/edit-toggle, and multi-display checks remain pending.

Build 14: Edit mode lists hidden and visible outputs together and saved apps with eye/pin controls. App hiding persists separately from ignoring and does not stop management or alter saved gain/mute/routes. Hidden outputs remain available in Edit for restoration. Custom slider outlines and mixer focus effects are removed; keyboard/accessibility actions remain. Debug/Release builds and 44 tests pass, including hide/unhide persistence, unchanged audio intent, and reset. Manual eye-toggle, dimming, inspector, click/drag border, and keyboard checks remain pending. No new release tag is created.
