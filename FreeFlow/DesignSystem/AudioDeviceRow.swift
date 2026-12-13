import SwiftUI

struct AudioDeviceRow: View {
    let device: AudioOutputDevice

    var body: some View {
        HStack(spacing: FreeFlowSpacing.row) {
            FreeFlowIconContainer {
                Image(systemName: device.transport.symbolName)
                    .foregroundStyle(device.isDefault ? Color.accentColor : FreeFlowColor.secondaryText)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(device.name)
                    .font(FreeFlowTypography.primaryRow)
                    .foregroundStyle(FreeFlowColor.primaryText)
                    .lineLimit(2)
                    .truncationMode(.middle)

                Text("\(device.transport.rawValue) · \(device.channelCount) ch · \(device.nominalSampleRate, format: .number.precision(.fractionLength(0))) Hz")
                    .font(FreeFlowTypography.secondary)
                    .foregroundStyle(FreeFlowColor.secondaryText)
                    .lineLimit(1)
            }

            Spacer(minLength: FreeFlowSpacing.compact)

            if device.isDefault {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(Color.accentColor)
                    .help("Default output")
                    .accessibilityLabel("Default output")
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(device.name), \(device.transport.rawValue), \(device.channelCount) channels, \(Int(device.nominalSampleRate)) hertz\(device.isDefault ? ", default output" : "")")
    }
}

private extension AudioDeviceTransport {
    var symbolName: String {
        switch self {
        case .builtIn: "laptopcomputer.and.arrow.down"
        case .bluetooth: "wave.3.right"
        case .usb: "cable.connector"
        case .hdmi, .displayPort: "display"
        case .airPlay: "airplayaudio"
        case .virtual: "waveform.path"
        case .aggregate: "square.stack.3d.up"
        case .thunderbolt: "bolt.horizontal"
        case .other: "speaker.wave.2"
        }
    }
}
