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
    var retry: () -> Void = {}
    @ObservedObject private var preferences = ApplicationAudioPreferences.shared
    @State private var expanded = true
    @State private var resetting = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Button { if reduceMotion { expanded.toggle() } else { withAnimation(.easeInOut(duration: 0.15)) { expanded.toggle() } } } label: {
                    Image(systemName: expanded ? "chevron.down" : "chevron.right").frame(width: 12)
                }.buttonStyle(.plain).accessibilityLabel(expanded ? "Collapse \(application.name)" : "Expand \(application.name)")
                SubmixAppIcon(path: application.applicationURL?.path, size: 30)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 5) {
                        Text(application.name).font(.headline).lineLimit(1)
                        if isPinned { Image(systemName: "pin.fill").font(.caption).foregroundStyle(.secondary) }
                        if isProducingAudio && !isIgnored && failure == nil { Circle().fill(.green).frame(width: 6, height: 6).accessibilityHidden(true) }
                    }
                    Text(activityDescription).font(.caption).foregroundStyle(failure != nil ? Color.orange : .secondary).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                if isIgnored { Button("Manage") { setIgnored(false) }.controlSize(.small) }
                else {
                    AudioRouteControl(name: application.name, preference: routePreference, devices: outputDevices,
                                      compactMultipleButton: true, apply: setRoutePreference).disabled(isIgnored)
                }
                Menu {
                    Button(isPinned ? "Unpin App" : "Pin App") { if let identity { preferences.setPinned(!isPinned, for: identity) } }.disabled(identity == nil)
                    Button(isIgnored ? "Manage App" : "Ignore App") { setIgnored(!isIgnored) }
                    Divider()
                    Button("Reset App…", role: .destructive) { resetting = true }.disabled(identity == nil)
                    Button("Retry Controls", action: retry).disabled(isIgnored)
                } label: { Image(systemName: "ellipsis").frame(width: 18, height: 16) }
                    .menuStyle(.borderlessButton).fixedSize().accessibilityLabel("Actions for \(application.name)")
            }
            if let failure {
                VStack(alignment: .leading, spacing: 8) {
                    Label(failure.description, systemImage: "exclamationmark.triangle.fill").font(.caption)
                    HStack {
                        if failure == .permissionDenied { Button("Open Settings…") { SubmixSystemSettings.openAudioPermission() } }
                        Spacer(); Button("Retry", action: retry)
                    }.controlSize(.small)
                }.padding(10).background(Color.red.opacity(0.1), in: RoundedRectangle(cornerRadius: 8))
            }
            if expanded {
                HStack(spacing: 8) {
                    AudioSignalMeter(peak: peak, active: !isIgnored && isProducingAudio)
                    Image(systemName: "speaker.wave.1.fill").foregroundStyle(.secondary).font(.caption)
                    Slider(value: Binding(get: { gain }, set: { setGain($0) }), in: 0...1)
                        .accessibilityLabel("Volume for \(application.name)")
                        .accessibilityValue("\(Int(gain * 100)) percent")
                    Text("\(Int(gain * 100))%").font(.caption.monospacedDigit()).frame(width: 34, alignment: .trailing)
                    Button(action: toggleMute) { Image(systemName: isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill") }
                        .accessibilityLabel(isMuted ? "Unmute \(application.name)" : "Mute \(application.name)")
                }.disabled(isIgnored)
                HStack {
                    Text("Output:").font(.caption).foregroundStyle(.secondary)
                    AudioRouteControl(name: application.name, preference: routePreference, devices: outputDevices, apply: setRoutePreference)
                }.disabled(isIgnored)
                if case let .running(statistics) = captureState {
                    if statistics.clippedSamples > 0 { Label("Clipping detected", systemImage: "exclamationmark.triangle").font(.caption).foregroundStyle(.orange) }
                    if statistics.renderOverloads > 0 { Text("Render overloads: \(statistics.renderOverloads)").font(.caption).foregroundStyle(.orange) }
                }
            }
            if !isIgnored, isUsingFallback {
                Label("Using \(activeDeviceName ?? "an available output") until the preferred output reconnects.", systemImage: "exclamationmark.triangle")
                    .font(.caption).foregroundStyle(.orange)
            }
            if case .devices = routePreference {
                Label("Multiple outputs may have different audible latency.", systemImage: "info.circle")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }.padding(12).freeFlowCard()
        .alert("Reset App Settings?", isPresented: $resetting) {
            Button("Cancel", role: .cancel) {}
            Button("Reset", role: .destructive) { if let identity { preferences.remove(identity) } }
        } message: { Text("Return \(application.name) to full volume, unmuted, following System Default, with pin and ignore settings cleared.") }
    }
    private var identity: String? { ApplicationAudioPreferences.identity(for: application) }
    private var isPinned: Bool { identity.flatMap { preferences.entries[$0]?.isPinned } == true }
    private func setIgnored(_ ignored: Bool) { if let identity { preferences.setIgnored(ignored, for: identity) } }
    private var failure: AudioCaptureFailure? { if case let .failed(failure) = captureState { return isIgnored ? nil : failure }; return nil }
    private var peak: Double { if case let .running(statistics) = captureState { return statistics.peak }; return 0 }
    private var activeDeviceName: String? { outputDevices.first { $0.id == activeOutputDeviceUID }?.name }
    private var isUsingFallback: Bool {
        switch routePreference {
        case .systemDefault: false
        case let .device(uid): activeOutputDeviceUID != nil && activeOutputDeviceUID != uid
        case let .devices(uids): activeOutputDeviceUID != nil && uids.contains { uid in !outputDevices.contains { $0.id == uid } }
        }
    }
    private var activityDescription: String {
        if isIgnored { return "Ignored — using normal macOS audio" }
        if failure != nil { return "Controls need attention" }
        if !isProducingAudio { return "Paused — controls ready" }
        switch captureState {
        case let .running(statistics): return statistics.callbackCount > 0 ? "Playing" : "Starting controls…"
        case .idle, .preparing: return "Preparing audio controls…"
        case .stopping: return "Stopping audio controls…"
        case .failed: return "Controls unavailable"
        }
    }
}

private struct AudioSignalMeter: View {
    let peak: Double
    let active: Bool
    var body: some View {
        HStack(alignment: .center, spacing: 2) {
            ForEach(0..<8) { index in
                Capsule().fill(active && peak > Double(index) / 8 ? Color.green : Color.secondary.opacity(0.2))
                    .frame(width: 2, height: CGFloat(6 + index % 3 * 3))
            }
        }.frame(width: 30).accessibilityElement(children: .ignore)
            .accessibilityLabel("Signal level").accessibilityValue("\(Int(min(max(peak, 0), 1) * 100)) percent")
    }
}

struct AudioRouteControl: View {
    let name: String
    let preference: AudioRoutePreference
    let devices: [AudioOutputDevice]
    var compactMultipleButton = false
    let apply: (AudioRoutePreference) -> Void
    @State private var showing = false
    var body: some View {
        Button { showing = true } label: {
            if compactMultipleButton {
                Image(systemName: routeSymbol).font(.system(size: 12)).frame(width: 28, height: 28).contentShape(Rectangle())
            }
            else { HStack { Text(title).lineLimit(1); Spacer(minLength: 5); Image(systemName: "chevron.up.chevron.down").font(.caption2) } }
        }.controlSize(.small)
        .accessibilityLabel("Output for \(name), \(title)")
        .popover(isPresented: $showing) {
            AudioRoutingPopover(name: name, preference: preference, devices: devices, multiple: false) {
                apply($0); showing = false
            } cancel: { showing = false }
        }
    }
    private var routeSymbol: String {
        let destination = AudioRouteResolver.outputDevice(for: preference, in: devices)
        return destination?.transport.symbolName ?? "speaker.wave.2"
    }
    private var title: String {
        switch preference {
        case .systemDefault: "System Default"
        case let .device(uid): devices.first { $0.id == uid }?.name ?? "Saved output unavailable"
        case let .devices(uids): "\(uids.count) outputs"
        }
    }
}

struct AudioRoutingPopover: View {
    let name: String
    let preference: AudioRoutePreference
    let devices: [AudioOutputDevice]
    @State var multiple: Bool
    let apply: (AudioRoutePreference) -> Void
    let cancel: () -> Void
    @State private var devicePage = 0
    @State private var draft: AudioRoutingDraft

    init(name: String, preference: AudioRoutePreference, devices: [AudioOutputDevice], multiple: Bool,
         apply: @escaping (AudioRoutePreference) -> Void, cancel: @escaping () -> Void) {
        self.name = name; self.preference = preference; self.devices = devices
        self._multiple = State(initialValue: { if case .devices = preference { return true }; return multiple }()); self.apply = apply; self.cancel = cancel
        self._draft = State(initialValue: AudioRoutingDraft(preference: preference))
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack { Text("Output Routing").font(.system(size: 12, weight: .semibold)); Spacer(); Text(name).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1) }
            HStack(spacing: 4) {
                modeButton("Single", selected: !multiple) { multiple = false }
                modeButton("Multi", selected: multiple) { multiple = true }
            }.padding(3).background(Color.black.opacity(0.16), in: RoundedRectangle(cornerRadius: 9))
            Divider()
            VStack(alignment: .leading, spacing: 8) {
                    if !multiple {
                        Button { apply(.systemDefault) } label: { Label("System Default", systemImage: preference == .systemDefault ? "largecircle.fill.circle" : "circle") }
                            .buttonStyle(.plain)
                    }
                    ForEach(Array(devices.dropFirst(devicePage * 5).prefix(5))) { device in
                        if multiple {
                            Toggle(device.name, isOn: Binding(get: { draft.selectedUIDs.contains(device.id) }, set: { selected in
                                if selected { draft.selectedUIDs.insert(device.id) } else { draft.selectedUIDs.remove(device.id) }
                            })).toggleStyle(.checkbox)
                        } else {
                            Button { apply(.device(uid: device.id)) } label: { Label(device.name, systemImage: preference == .device(uid: device.id) ? "largecircle.fill.circle" : "circle") }.buttonStyle(.plain)
                        }
                    }
                    ForEach(Array(unavailableUIDs.dropFirst(max(0, devicePage * 5 - devices.count)).prefix(max(0, min(5, (devicePage + 1) * 5 - devices.count)))), id: \.self) { uid in
                        if multiple {
                            Toggle("Saved output — unavailable", isOn: Binding(get: { draft.selectedUIDs.contains(uid) }, set: { selected in
                                if !selected { draft.selectedUIDs.remove(uid) }
                            })).toggleStyle(.checkbox).foregroundStyle(.orange)
                        } else { Label("Saved output — unavailable", systemImage: "exclamationmark.triangle").foregroundStyle(.orange) }
                    }
                    if devices.isEmpty { Text("No connected output devices.").foregroundStyle(.secondary) }
            }.frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 2)
            if routingPageCount > 1 {
                HStack {
                    Button("Previous") { devicePage = max(0, devicePage - 1) }.disabled(devicePage == 0)
                    Spacer()
                    Text("\(devicePage + 1) of \(routingPageCount)").font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Button("Next") { devicePage = min(routingPageCount - 1, devicePage + 1) }.disabled(devicePage == routingPageCount - 1)
                }.buttonStyle(.plain)
            }
            Divider()
            if multiple {
                Label("Outputs may differ in latency.", systemImage: "info.circle").font(.system(size: 10)).foregroundStyle(.secondary)
                    .help("Changing outputs may briefly interrupt playback.")
                HStack {
                    Spacer(); Button("Cancel", action: cancel).keyboardShortcut(.cancelAction)
                    Button("Apply") { if let preference = draft.preference { apply(preference) } }
                        .keyboardShortcut(.defaultAction).buttonStyle(.plain).disabled(draft.preference == nil)
                }
            } else {
                Label("System Default follows the output currently selected in macOS Sound.", systemImage: "info.circle").foregroundStyle(.secondary)
            }
        }.font(.system(size: 11)).padding(12).frame(width: 270).background(SubmixColor.panelBackground).tint(Color(red: 0.54, green: 0.65, blue: 1)).focusEffectDisabled()
    }
    private func modeButton(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.system(size: 12, weight: .semibold))
                .frame(maxWidth: .infinity).padding(.vertical, 6)
                .background(selected ? Color.white.opacity(0.1) : .clear, in: RoundedRectangle(cornerRadius: 7))
                .contentShape(Rectangle())
        }.buttonStyle(RoutingModeStyle()).accessibilityValue(selected ? "Selected" : "")
    }
    private var routingPageCount: Int { max(1, (devices.count + unavailableUIDs.count + 4) / 5) }
    private var unavailableUIDs: [String] {
        let connected = Set(devices.map(\.id))
        return AudioRoutingDraft(preference: preference).selectedUIDs.subtracting(connected).sorted()
    }
}

private struct RoutingModeStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { LabelView(configuration: configuration) }
    private struct LabelView: View {
        let configuration: ButtonStyleConfiguration
        @State private var hovered = false
        var body: some View {
            configuration.label
                .background(Color.white.opacity(hovered ? 0.06 : 0), in: RoundedRectangle(cornerRadius: 7))
                .opacity(configuration.isPressed ? 0.7 : 1)
                .onHover { hovered = $0 }
                .animation(.easeOut(duration: 0.15), value: hovered)
        }
    }
}
