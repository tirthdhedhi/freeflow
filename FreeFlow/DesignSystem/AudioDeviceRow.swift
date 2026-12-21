import AppKit
import SwiftUI

@MainActor
final class DeviceVolumeControl: ObservableObject {
    let uid: String
    @Published private(set) var hardwareVolume: Float32?
    @Published private(set) var error: String?
    init(uid: String) { self.uid = uid }
    func refresh() {
        do { hardwareVolume = try CoreAudioPropertyReader.outputVolume(uid: uid); error = nil }
        catch { self.error = "Could not read device volume: \(error)" }
    }
    func setHardwareVolume(_ value: Double) {
        do { hardwareVolume = try CoreAudioPropertyReader.outputVolume(uid: uid, newValue: Float32(value)); error = nil }
        catch { self.error = "Could not change device volume: \(error)" }
    }
}

struct AudioDeviceRow: View {
    let device: AudioOutputDevice
    var detailed = false
    @ObservedObject private var preferences = ApplicationAudioPreferences.shared
    @StateObject private var volume: DeviceVolumeControl
    @State private var inspector = false

    init(device: AudioOutputDevice, detailed: Bool = false) {
        self.device = device; self.detailed = detailed
        _volume = StateObject(wrappedValue: DeviceVolumeControl(uid: device.id))
    }
    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 10) {
                if detailed {
                    Button { preferences.setDeviceFavorite(!favorite, uid: device.id) } label: { Image(systemName: favorite ? "star.fill" : "star") }
                        .buttonStyle(.plain).foregroundStyle(favorite ? Color.yellow : .secondary)
                        .accessibilityLabel(favorite ? "Remove \(device.name) from favorites" : "Favorite \(device.name)")
                }
                Image(systemName: device.transport.symbolName).font(.system(size: detailed ? 24 : 18))
                    .foregroundStyle(.secondary).frame(width: detailed ? 32 : 24).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(device.name).font(detailed ? .headline : .callout).lineLimit(2)
                    if detailed { Text("\(device.transport.rawValue) · \(device.channelCount) ch").font(.caption).foregroundStyle(.secondary) }
                }
                Spacer(minLength: 0)
                if device.isDefault { Image(systemName: "checkmark.circle.fill").foregroundStyle(.blue).accessibilityLabel("macOS default output") }
                Button { inspector = true } label: { Image(systemName: detailed ? "info.circle" : "chevron.right") }
                    .buttonStyle(.plain).foregroundStyle(.secondary).accessibilityLabel("Inspect \(device.name)")
            }
            if detailed { DeviceVolumeSlider(device: device, control: volume) }
        }
        .onAppear { volume.refresh() }
        .sheet(isPresented: $inspector) {
            DeviceInspectorView(device: device, control: volume) { inspector = false }
        }
    }
    private var favorite: Bool { preferences.favoriteDevices.contains(device.id) }
}

private struct DeviceVolumeSlider: View {
    let device: AudioOutputDevice
    @ObservedObject var control: DeviceVolumeControl
    @ObservedObject private var preferences = ApplicationAudioPreferences.shared
    private var software: Bool { control.hardwareVolume == nil || preferences.forcedSoftwareUIDs.contains(device.id) }
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: "speaker.wave.2.fill").foregroundStyle(.secondary)
                Slider(value: Binding(get: { level }, set: { value in
                    if software { preferences.setSoftwareVolume(value, uid: device.id) }
                    else { control.setHardwareVolume(value) }
                }), in: 0...1).accessibilityLabel("\(software ? "Software" : "Hardware") volume for \(device.name)")
                Text("\(Int(level * 100))%").font(.caption.monospacedDigit()).frame(width: 34, alignment: .trailing)
            }
            if let error = control.error { Text(error).font(.caption).foregroundStyle(.red) }
        }
    }
    private var level: Double { software ? preferences.softwareVolumes[device.id] ?? 1 : Double(control.hardwareVolume ?? 1) }
}

struct DeviceInspectorView: View {
    let device: AudioOutputDevice
    @ObservedObject var control: DeviceVolumeControl
    let dismiss: () -> Void
    @ObservedObject private var preferences = ApplicationAudioPreferences.shared
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Device Inspector").font(.headline)
                Spacer(); Button("Done", action: dismiss).keyboardShortcut(.cancelAction)
            }.padding(20)
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    HStack(spacing: 18) {
                        Image(systemName: device.transport.symbolName).font(.system(size: 42))
                            .frame(width: 76, height: 76).background(.quaternary, in: RoundedRectangle(cornerRadius: 16))
                        VStack(alignment: .leading, spacing: 6) {
                            Text(device.name).font(.title2.weight(.semibold))
                            Label("Connected", systemImage: "circle.fill").font(.callout).foregroundStyle(.green)
                        }
                    }
                    VStack(spacing: 12) {
                        InspectorValueRow(title: "Transport", value: device.transport.rawValue); Divider()
                        InspectorValueRow(title: "Channels", value: "\(device.channelCount)"); Divider()
                        InspectorValueRow(title: "Sample Rate", value: "\(Int(device.nominalSampleRate)) Hz (display only)")
                    }.padding(16).freeFlowCard()
                    Text("Diagnostics").font(.headline).foregroundStyle(.secondary)
                    VStack(spacing: 12) {
                        InspectorValueRow(title: "Reported Latency", value: latency); Divider()
                        InspectorValueRow(title: "Estimated Clock Offset", value: device.clockDriftPPM.map { String(format: "≈ %.1f ppm", $0) } ?? "Unavailable")
                        Text("Device estimates exclude acoustic and Bluetooth codec latency; clock offset does not establish synchronization.").font(.caption).foregroundStyle(.secondary)
                        Divider()
                        HStack { Text("UID").foregroundStyle(.secondary); Spacer(); Button("Copy UID") { NSPasteboard.general.clearContents(); NSPasteboard.general.setString(device.id, forType: .string) } }
                        Text(device.id).font(.system(.caption, design: .monospaced)).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
                    }.padding(16).freeFlowCard()
                    VStack(spacing: 14) {
                        InspectorValueRow(title: "Hardware Volume", value: control.hardwareVolume == nil ? "Unavailable" : "Available")
                        Toggle("Use Software Volume", isOn: Binding(
                            get: { control.hardwareVolume == nil || preferences.forcedSoftwareUIDs.contains(device.id) },
                            set: { preferences.useSoftwareVolume($0, uid: device.id) }
                        )).toggleStyle(.switch).disabled(control.hardwareVolume == nil)
                        DeviceVolumeSlider(device: device, control: control)
                        Label("Software volume affects FreeFlow-managed audio only and multiplies existing hardware attenuation.", systemImage: "info.circle")
                            .font(.caption).foregroundStyle(.secondary)
                        Button("Refresh Device Volume") { control.refresh() }
                    }.padding(16).freeFlowCard()
                    HStack {
                        Button { preferences.setDeviceHidden(true, uid: device.id); dismiss() } label: { Label("Hide Device", systemImage: "eye.slash") }
                        Spacer()
                        Button { preferences.setDeviceFavorite(!favorite, uid: device.id) } label: { Label(favorite ? "Favorited" : "Favorite", systemImage: favorite ? "star.fill" : "star") }
                            .foregroundStyle(favorite ? Color.yellow : .primary)
                    }
                }.padding(24)
            }
        }.frame(width: 530, height: 660).background(FreeFlowColor.panelBackground).tint(.blue).onAppear { control.refresh() }
    }
    private var favorite: Bool { preferences.favoriteDevices.contains(device.id) }
    private var latency: String {
        guard let frames = device.reportedLatencyFrames, device.nominalSampleRate > 0 else { return "Unavailable" }
        return String(format: "≈ %.1f ms", Double(frames) * 1000 / device.nominalSampleRate)
    }
}

extension AudioDeviceTransport {
    var symbolName: String {
        switch self {
        case .builtIn: "laptopcomputer"
        case .bluetooth: "airpodspro"
        case .usb: "hifispeaker"
        case .hdmi, .displayPort: "display"
        case .airPlay: "airplayaudio"
        case .virtual: "waveform.path"
        case .aggregate: "square.stack.3d.up"
        case .thunderbolt: "bolt.horizontal"
        case .other: "speaker.wave.2"
        }
    }
}

private struct InspectorValueRow: View {
    let title: String
    let value: String
    var body: some View { HStack { Text(title); Spacer(); Text(value).foregroundStyle(.secondary).multilineTextAlignment(.trailing) } }
}
