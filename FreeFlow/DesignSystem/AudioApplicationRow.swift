import AppKit
import SwiftUI

struct AudioApplicationRow: View {
    let application: AudioProcess
    let isCaptured: Bool
    let captureState: AudioCaptureState
    let gain: Double
    let isMuted: Bool
    let outputDevices: [AudioOutputDevice]
    let selectedOutputDeviceUID: String?
    let setGain: (Double) -> Void
    let toggleMute: () -> Void
    let setOutputDevice: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: FreeFlowSpacing.row) {
            HStack(spacing: FreeFlowSpacing.row) {
                Group {
                if let applicationURL = application.applicationURL {
                    Image(nsImage: NSWorkspace.shared.icon(forFile: applicationURL.path))
                        .resizable()
                        .scaledToFit()
                        .padding(3)
                } else if let icon = NSRunningApplication(processIdentifier: application.processID)?.icon {
                    Image(nsImage: icon)
                        .resizable()
                        .scaledToFit()
                        .padding(3)
                } else {
                    Image(systemName: "app.fill")
                        .font(.system(size: FreeFlowIconSize.glyph))
                        .foregroundStyle(FreeFlowColor.secondaryText)
                }
            }
                .frame(width: FreeFlowIconSize.container, height: FreeFlowIconSize.container)
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(application.name)
                        .font(FreeFlowTypography.primaryRow)
                        .foregroundStyle(FreeFlowColor.primaryText)
                        .lineLimit(2)
                        .truncationMode(.middle)
                    Text(activityDescription)
                        .font(FreeFlowTypography.secondary)
                        .foregroundStyle(activityColor)
                }

                Spacer(minLength: FreeFlowSpacing.compact)

                Button(action: toggleMute) {
                    Image(systemName: isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                        .frame(width: 18, height: 18)
                }
                .buttonStyle(.borderless)
                .disabled(!isCaptured)
                .help(isMuted ? "Unmute \(application.name)" : "Mute \(application.name)")
                .accessibilityLabel(isMuted ? "Unmute \(application.name)" : "Mute \(application.name)")
            }

            HStack(spacing: FreeFlowSpacing.row) {
                Slider(value: Binding(get: { gain }, set: { newValue in setGain(newValue) }), in: 0...1)
                    .disabled(!isCaptured)
                    .accessibilityLabel("Volume for \(application.name)")
                    .accessibilityValue("\(Int(gain * 100)) percent")
                Text("\(Int(gain * 100))%")
                    .font(FreeFlowTypography.primaryRow.monospacedDigit())
                    .foregroundStyle(FreeFlowColor.primaryText)
                    .frame(width: 38, alignment: .trailing)
            }
            .disabled(!isCaptured)

            HStack(spacing: FreeFlowSpacing.row) {
                Image(systemName: "speaker.wave.2")
                    .foregroundStyle(FreeFlowColor.secondaryText)
                    .accessibilityHidden(true)
                Picker("Output device for \(application.name)", selection: outputDeviceSelection) {
                    ForEach(outputDevices) { device in
                        Text(device.name).tag(Optional(device.id))
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .frame(maxWidth: .infinity, alignment: .leading)
                .disabled(outputDevices.isEmpty)
            }
        }
    }

    private var outputDeviceSelection: Binding<String?> {
        Binding(
            get: { selectedOutputDeviceUID },
            set: { newValue in
                if let newValue { setOutputDevice(newValue) }
            }
        )
    }

    private var activityDescription: String {
        switch captureState {
        case .idle, .preparing:
            return "Preparing audio controls…"
        case let .running(statistics):
            return statistics.callbackCount == 0 ? "Starting audio controls…" : "Volume and mute active"
        case .stopping:
            return "Stopping audio controls…"
        case let .failed(failure):
            return failure.description
        }
    }

    private var activityColor: Color {
        if case .failed = captureState { return FreeFlowColor.error }
        return FreeFlowColor.secondaryText
    }
}
