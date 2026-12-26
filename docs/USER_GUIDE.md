# User guide

## Mixer

Click the three-fader menu-bar icon. The speaker/microphone switcher chooses the device view. The header summarizes the default devices. The pencil opens Edit; the gear activates Settings. Escape or an outside click dismisses the popup.

Output device sliders control hardware volume where supported, or managed software gain for software-only outputs. External volume changes refresh while rows are visible. Input controls affect hardware microphone selection/level, without capturing microphone audio. An unavailable level means the device does not expose a supported control.

Application rows show signal level, name, output route, mute, volume and routing icon. Pinned inactive apps remain visible as ready. Device and application sliders use aligned widths. More rows appear on bounded pages without scrolling.

## App volume, boost and EQ

The volume slider is 0–100%. The separate 1x–4x menu multiplies it: 50% at 2x produces unity gain before EQ and device attenuation. Changing the slider keeps the boost multiplier. Muting preserves the app's volume; volume-up unmutes it.

The EQ icon expands ten vertical bands under the app. Bands range from −12 to +12 dB. Presets include Flat, Bass, Voice and Warm. The EQ switch bypasses processing without losing the curve. Profiles and enable state persist per app.

Import accepts local text containing `GraphicEQ: frequency gain; frequency gain; ...`. Values are approximated at ten frequencies and clamped to ±12 dB. ParametricEQ files are not supported, and correction does not automatically follow a headphone device. Boost/EQ use a hard peak ceiling, which can distort strongly boosted material. Begin with low hardware volume.

## Routing

Click the active device icon. Single immediately chooses one device or System Default. Multi shows device checkboxes and applies only when you click Apply. Cancel preserves the route. Selection persists and reconnect behavior restores saved intent where available. Separate outputs can have different acoustic latency; this is not latency-calibrated playback.

## Edit and device discovery

Eye controls hide/show apps or devices without erasing settings. Hidden items appear in Edit for restoration. Pinning keeps an app available when inactive. Drag device handles to reorder speaker or microphone priority. Enable Automatic Device Selection in Audio settings to use the highest available saved priority.

At the bottom of Edit, Device Discovery → Paired Devices contains Bluetooth connection controls. Use Refresh to enumerate devices already paired in macOS. It does not scan for unpaired nearby devices. Connections may require Bluetooth permission.

## Shortcuts and media keys

In Settings → Shortcuts, click Record Shortcut, then press a combination including Command, Control, or Option. Escape cancels; × clears immediately. Duplicate combinations are rejected. macOS-reserved or conflicting combinations may fail to register.

Volume Up, Volume Down and Mute App target the audible foreground app, otherwise another audible app, then the frontmost available app. Toggle Panel opens/closes the popup. Media Keys Control is opt-in and needs Accessibility access. Media keys target apps rather than hardware system volume. The HUD shows the target app/level briefly without taking focus.

With the popup focused: Up/Down changes selected row; Left/Right adjusts it; M toggles mute; Tab switches input/output; Escape closes. Unsupported hardware controls remain subject to the device's capabilities.

## Settings

General contains login, meters, theme, density, menu-bar icon and reset. Audio contains automatic device selection and system-audio permission access. Shortcuts contains step size, media keys and recordings. Updates checks GitHub on demand and offers manual installation. About contains version, privacy and support links.

Reset clears saved audio controls and organization. Read its confirmation before applying it. See SUPPORT.md for troubleshooting and INSTALLATION.md for permissions and updates.
