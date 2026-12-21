import AppKit
import SwiftUI

struct AudioApplicationRow: View {
    let application: AudioProcess
    let isProducingAudio: Bool
    let isIgnored: Bool
    let isCaptured: Bool
    let captureState: AudioCaptureState
    let gain: Double
    let isMuted: Bool
    let outputDevices: [AudioOutputDevice]
    let routePreference: AudioRoutePreference
    let activeOutputDeviceUID: String?
    let setGain: (Double) -> Void
    let toggleMute: () -> Void
    let setRoutePreference: (AudioRoutePreference) -> Void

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
                    HStack(spacing: 5) {
                        Text(application.name)
                            .font(FreeFlowTypography.primaryRow)
                            .foregroundStyle(FreeFlowColor.primaryText)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        if isProducingAudio && !isIgnored {
                            Circle().fill(FreeFlowColor.success).frame(width: 6, height: 6)
                                .accessibilityLabel("Producing audio")
                        }
                    }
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

            if case let .running(statistics) = captureState {
                if statistics.renderOverloads > 0 {
                    Text("Render overloads: \(statistics.renderOverloads)").font(.caption).foregroundStyle(.orange)
                }
                if statistics.clippedSamples > 0 {
                    Text("Clipping detected").font(.caption).foregroundStyle(.orange)
                }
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
                Image(systemName: "hifispeaker")
                    .foregroundStyle(FreeFlowColor.secondaryText)
                    .accessibilityHidden(true)
                Picker("Output device for \(application.name)", selection: routeSelection) {
                    Text("System Default").tag(AudioRoutePreference.systemDefault)
                    ForEach(outputDevices) { device in
                        Text(device.name).tag(AudioRoutePreference.device(uid: device.id))
                    }
                    if case .devices = routePreference { Text("Multiple outputs").tag(routePreference) }
                    if case let .device(uid) = routePreference,
                       !outputDevices.contains(where: { $0.id == uid }) {
                        Text("Unavailable device").tag(routePreference)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .frame(maxWidth: .infinity, alignment: .leading)
                .disabled(outputDevices.isEmpty)
                Menu {
                    ForEach(outputDevices) { device in
                        let selected = selectedOutputUIDs.contains(device.id)
                        Button {
                            var uids = selectedOutputUIDs
                            if selected { uids.removeAll { $0 == device.id } }
                            else { uids.append(device.id) }
                            setRoutePreference(uids.isEmpty ? .systemDefault : .devices(uids: uids.sorted()))
                        } label: {
                            Label(device.name, systemImage: selected ? "checkmark.circle.fill" : "circle")
                        }
                    }
                } label: {
                    Image(systemName: "point.3.connected.trianglepath.dotted")
                        .frame(width: 18, height: 18)
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .help("Select multiple outputs")
                .accessibilityLabel("Select simultaneous outputs for \(application.name)")
            }
            if case .devices = routePreference {
                Label("Multiple outputs active · latency may differ", systemImage: "point.3.connected.trianglepath.dotted")
                    .font(FreeFlowTypography.secondary).foregroundStyle(FreeFlowColor.secondaryText)
            }
            if isUsingFallback, let activeDeviceName {
                Text("Using \(activeDeviceName) until the selected device reconnects")
                    .font(FreeFlowTypography.secondary)
                    .foregroundStyle(FreeFlowColor.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel("Using fallback output \(activeDeviceName)")
            }
        }
    }

    private var selectedOutputUIDs: [String] {
        switch routePreference {
        case .systemDefault: return []
        case let .device(uid): return [uid]
        case let .devices(uids): return uids
        }
    }

    private var routeSelection: Binding<AudioRoutePreference> {
        Binding(get: { routePreference }, set: { preference in setRoutePreference(preference) })
    }

    private var isUsingFallback: Bool {
        guard case let .device(uid) = routePreference else { return false }
        return uid != activeOutputDeviceUID
    }

    private var activeDeviceName: String? {
        outputDevices.first(where: { $0.id == activeOutputDeviceUID })?.name
    }

    private var activityDescription: String {
        if isIgnored { return "Ignored — using normal macOS audio" }
        if !isProducingAudio { return "Paused — controls ready" }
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
