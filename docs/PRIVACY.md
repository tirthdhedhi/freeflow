# Privacy

FreeFlow processes application audio locally in transient buffers. It does not record, persist, or transmit PCM. App settings contain application identity, display metadata, gain/mute, route UIDs, and pin/ignore policy; profiles contain copies of those settings. Device organization, output gains, login preference, and shortcut choices remain local.

System-audio capture is used for managed applications. Ignored apps have no FreeFlow capture session. Microphone permission is not requested. No microphone feature is included.

The optional user-triggered Check for Updates action contacts GitHub's releases API. It sends a standard HTTP request identifying FreeFlow, not audio or saved application/device settings. There is no background update polling or telemetry upload.

The performance scripts sample synthetic DSP timing or process CPU/RSS metadata. They never capture audio. Review diagnostics before sharing system/device identifiers with support.
