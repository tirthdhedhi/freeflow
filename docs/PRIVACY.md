# Privacy

Submix processes application audio locally in transient buffers. It does not record, persist, or transmit PCM. App settings contain application identity, display metadata, gain/mute, route UIDs, and pin/ignore policy; profiles contain copies of those settings. Device organization, output gains, login preference, and shortcut choices remain local.

System-audio capture is used for managed applications. Ignored apps have no Submix capture session. Microphone permission is not requested. Input selection and hardware level controls are included, without microphone PCM capture.

The optional user-triggered Check for Updates action contacts GitHub's releases API. It sends a standard HTTP request identifying Submix, not audio or saved application/device settings. There is no background update polling or telemetry upload.

The performance scripts sample synthetic DSP timing or process CPU/RSS metadata. They never capture audio. Review diagnostics before sharing system/device identifiers with support.


Boost, EQ curves, EQ bypass, imported GraphicEQ values, appearance, shortcut combinations, and device-priority choices are stored locally. Profile import reads only the file the user selects; there is no online headphone-profile catalog request. Bluetooth discovery lists paired audio devices and connection controls use macOS Bluetooth services. The app includes a Bluetooth usage description and discovery is initiated through the controls rather than at launch. Accessibility access is optional for intercepting hardware volume keys; the shortcut recorder captures a combination while recording and does not log typing. The HUD displays the controlled app name and volume locally.
