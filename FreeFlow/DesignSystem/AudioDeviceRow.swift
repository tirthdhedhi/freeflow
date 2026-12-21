import SwiftUI

struct AudioDeviceRow: View {
    @ObservedObject private var preferences = ApplicationAudioPreferences.shared
    @State private var volume: Float32?
    @State private var volumeError: String?
    @State private var showingInspector = false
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

            Button { showingInspector.toggle() } label: { Image(systemName: "info.circle") }
                .buttonStyle(.borderless)
                .accessibilityLabel("Inspect \(device.name)")
                .popover(isPresented: $showingInspector) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(device.name).font(.headline)
                        Toggle("Favorite", isOn: Binding(get: { preferences.favoriteDevices.contains(device.id) }, set: { preferences.setDeviceFavorite($0, uid: device.id) }))
                        Button("Hide Device") { preferences.setDeviceHidden(true, uid: device.id); showingInspector = false }
                        Toggle("Use Software Volume", isOn: Binding(
                            get: { volume == nil || preferences.forcedSoftwareUIDs.contains(device.id) },
                            set: { preferences.useSoftwareVolume($0, uid: device.id) }
                        )).disabled(volume == nil)
                        if let current = volume, !preferences.forcedSoftwareUIDs.contains(device.id) {
                            Slider(value: Binding(get: { Double(volume ?? current) }, set: { level in
                                do { volume = try CoreAudioPropertyReader.outputVolume(uid: device.id, newValue: Float32(level)); volumeError = nil }
                                catch { volumeError = "Volume change failed: \(error)" }
                            }), in: 0...1).accessibilityLabel("Hardware volume for \(device.name)")
                        } else {
                            Text("Software volume affects managed apps and multiplies any existing hardware attenuation.").font(.caption)
                            Slider(value: Binding(get: { preferences.softwareVolumes[device.id] ?? 1 }, set: { preferences.setSoftwareVolume($0, uid: device.id) }), in: 0...1)
                                .accessibilityLabel("Software output volume for \(device.name)")
                        }
                        if let volumeError { Text(volumeError).foregroundStyle(.red) }
                        Button("Refresh Device Volume") {
                            do { volume = try CoreAudioPropertyReader.outputVolume(uid: device.id); volumeError = nil }
                            catch { volumeError = "Volume read failed: \(error)" }
                        }
                        Text("Transport: \(device.transport.rawValue)")
                        Text("Channels: \(device.channelCount)")
                        Text("Sample rate: \(Int(device.nominalSampleRate)) Hz")
                        if let latency = device.reportedLatencyFrames {
                            Text("Reported device latency: \(latency) frames").font(.caption)
                        }
                        if let ppm = device.clockDriftPPM {
                            Text("Estimated clock offset: \(ppm, format: .number.precision(.fractionLength(1))) ppm").font(.caption)
                        }
                        Text("Timing estimates exclude acoustic and Bluetooth codec latency.").font(.caption)
                        Text("UID: \(device.id)").textSelection(.enabled)
                        Button("Copy UID") {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(device.id, forType: .string)
                        }
                    }.padding().frame(maxWidth: 400)
                    .onAppear { volume = try? CoreAudioPropertyReader.outputVolume(uid: device.id) }
                }
            Spacer(minLength: FreeFlowSpacing.compact)

            if device.isDefault {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(Color.accentColor)
                    .help("Default output")
                    .accessibilityLabel("Default output")
            }
        }
        .accessibilityElement(children: .contain)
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
