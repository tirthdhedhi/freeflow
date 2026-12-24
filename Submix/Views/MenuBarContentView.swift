import AppKit
import CoreAudio
import SwiftUI

private enum MixerStyle {
    static let background = Color(red: 0.15, green: 0.16, blue: 0.20)
    static let muted = Color(red: 0.65, green: 0.67, blue: 0.73)
    static let accent = Color(red: 0.54, green: 0.65, blue: 1)
    static let line = Color.white.opacity(0.09)
}

struct MenuBarContentView: View {
    @ObservedObject private var preferences = ApplicationAudioPreferences.shared
    @ObservedObject var discoveryStore: AudioDiscoveryStore
    @ObservedObject var captureStore: AudioCaptureStore
    var availableHeight: CGFloat = 900
    var onContentHeightChange: (CGFloat) -> Void = { _ in }
    @State private var page = 0
    @State private var overflowPenalty = 0
    @State private var input = false
    @State private var editing = false
    @State private var inputs: [MixerInputDevice] = []
    @State private var error: String?
    @AppStorage("showApplicationMeters") private var showMeters = true

    var body: some View {
        VStack(spacing: 0) {
            header.padding(.bottom, 12)
            Rectangle().fill(MixerStyle.line).frame(height: 1)
            Group {
                VStack(alignment: .leading, spacing: 0) {
                    sectionHeading(input ? "Input devices" : "Output devices")
                    if input {
                        ForEach(inputs.enumerated().filter { onPage($0.offset) }.map(\.element)) { device in MixerInputRow(device: device) { selectInput(device) } }
                        if inputs.isEmpty { empty("No input devices found") }
                        Text("Hardware input controls only. Submix does not capture microphone audio.").font(.system(size: 10)).foregroundStyle(MixerStyle.muted).padding(5)
                    } else {
                        ForEach(visibleOutputs.enumerated().filter { onPage($0.offset) }.map(\.element)) { device in
                            MixerOutputRow(device: device, editing: editing) {
                                do { try CoreAudioPropertyReader.selectDefaultDevice(uid: device.id, input: false) }
                                catch { self.error = "Could not select output: \(error)" }
                            }
                        }
                        if visibleOutputs.isEmpty { empty("No visible output devices") }
                    }
                    Rectangle().fill(MixerStyle.line).frame(height: 1).padding(.top, 8)
                    sectionHeading("Applications")
                    ForEach(displayedApps.enumerated().filter { onPage(deviceCount + $0.offset) }.map(\.element)) { app in
                        let key = ApplicationAudioPreferences.identity(for: app)
                        let ignored = key.flatMap { preferences.entries[$0]?.isIgnored } == true
                        if editing {
                            if let key { editAppRow(identity: key, name: app.name, path: app.applicationURL?.path) }
                            else { Text(app.name).font(.callout).padding(8) }
                        } else if !ignored {
                            MixerApplicationRow(application: app, store: captureStore, devices: discoveryStore.snapshot.outputDevices, showMeters: showMeters)
                        }
                    }
                    if editing {
                        ForEach(inactiveSaved.enumerated().filter { onPage(deviceCount + displayedApps.count + $0.offset) }.map(\.element), id: \.self) { key in
                            if let entry = preferences.entries[key] { editAppRow(identity: key, name: entry.name ?? "Saved app", path: entry.applicationPath) }
                        }
                    } else {
                        ForEach(inactivePins.enumerated().filter { onPage(deviceCount + displayedApps.count + $0.offset) }.map(\.element), id: \.self) { key in
                            if let entry = preferences.entries[key] {
                                HStack {
                                    SubmixAppIcon(path: entry.applicationPath, size: 30)
                                    VStack(alignment: .leading, spacing: 3) { Text(entry.name ?? "Saved app").font(.system(size: 12, weight: .semibold)); Text("Ready when app opens").font(.system(size: 10)).foregroundStyle(MixerStyle.muted) }
                                    Spacer(); SettingsLink { Image(systemName: "slider.horizontal.3") }.buttonStyle(.plain)
                                }.padding(.vertical, 8).padding(.horizontal, 5)
                            }
                        }
                    }
                    if displayedApps.isEmpty && (editing ? inactiveSaved.isEmpty : inactivePins.isEmpty) { empty("No visible applications. Use Edit to restore hidden apps.") }
                    if editing { Text("Hidden items stay managed and keep their audio settings.").font(.system(size: 10)).foregroundStyle(MixerStyle.muted).padding(5) }
                    if let error { Text(error).font(.caption).foregroundStyle(.orange).padding(5) }
                    if case let .failed(message) = discoveryStore.state {
                        HStack { Text(message).font(.caption); Button("Retry") { discoveryStore.refresh() } }.foregroundStyle(.orange).padding(5)
                    }
                }
            }
            if pageCount > 1 {
                HStack {
                    Button("Previous") { page = max(0, page - 1) }.disabled(page == 0)
                    Spacer(); Text("\(page + 1) of \(pageCount)").font(.caption).foregroundStyle(MixerStyle.muted); Spacer()
                    Button("Next") { page = min(pageCount - 1, page + 1) }.disabled(page >= pageCount - 1)
                }.controlSize(.small).padding(.top, 10)
            }
            Rectangle().fill(MixerStyle.line).frame(height: 1).padding(.top, 8)
            HStack { Spacer(); Button("Quit") { NSApp.terminate(nil) }.buttonStyle(.plain).font(.system(size: 11)).foregroundStyle(MixerStyle.muted) }.padding(.top, 10).padding(.trailing, 10)
        }
        .padding(12).frame(width: SubmixPanelMetrics.width).fixedSize(horizontal: false, vertical: true)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
            if height > availableHeight && pageCapacity > 1 { overflowPenalty += 1 }
            else { onContentHeightChange(height) }
        }
        .onChange(of: availableHeight) { _, _ in overflowPenalty = 0 }
        .onChange(of: pageCount) { _, count in page = min(page, max(0, count - 1)) }
        .background(LinearGradient(colors: [Color(red: 0.18, green: 0.19, blue: 0.24), MixerStyle.background], startPoint: .topLeading, endPoint: .bottomTrailing))
        .foregroundStyle(Color(red: 0.95, green: 0.95, blue: 0.98)).tint(MixerStyle.accent)
        .focusEffectDisabled()
        .preferredColorScheme(.dark)
        .task {
            while !Task.isCancelled {
                inputs = (try? CoreAudioPropertyReader.mixerInputs()) ?? []
                do { try await Task.sleep(for: .seconds(2)) } catch { break }
            }
        }
    }
    private var displayedApps: [AudioProcess] {
        discoveryStore.snapshot.activeProcesses.filter { app in
            let key = ApplicationAudioPreferences.identity(for: app)
            return editing || (key.flatMap { preferences.entries[$0]?.isIgnored } != true && key.map { !preferences.hiddenApplications.contains($0) } != false)
        }
    }
    private var deviceCount: Int { input ? inputs.count : visibleOutputs.count }
    private var inactiveSaved: [String] { preferences.entries.keys.filter { !activeIdentities.contains($0) }.sorted() }
    private var pageCapacity: Int { max(1, Int((availableHeight - 200) / 47) - overflowPenalty) }
    private var pageCount: Int { max(1, (deviceCount + displayedApps.count + (editing ? inactiveSaved.count : inactivePins.count) + pageCapacity - 1) / pageCapacity) }
    private func onPage(_ index: Int) -> Bool { index / pageCapacity == page }

    private func editAppRow(identity: String, name: String, path: String?) -> some View {
        let hidden = preferences.hiddenApplications.contains(identity)
        let pinned = preferences.entries[identity]?.isPinned == true
        return HStack(spacing: 10) {
            SubmixAppIcon(path: path, size: 22).opacity(hidden ? 0.45 : 1)
            Text(name).font(.system(size: 12, weight: .medium)).foregroundStyle(hidden ? MixerStyle.muted : .white)
            Spacer()
            if preferences.entries[identity]?.isIgnored == true { Button("Manage") { preferences.setIgnored(false, for: identity) }.controlSize(.small) }
            Button { preferences.setPinned(!pinned, for: identity) } label: { Image(systemName: pinned ? "pin.fill" : "pin") }.accessibilityLabel(pinned ? "Unpin \(name)" : "Pin \(name)")
            Button { preferences.setApplicationHidden(!hidden, identity: identity) } label: { Image(systemName: hidden ? "eye.slash" : "eye") }
                .foregroundStyle(hidden ? Color.red.opacity(0.8) : MixerStyle.muted).accessibilityLabel(hidden ? "Show \(name)" : "Hide \(name)")
        }.buttonStyle(.plain).padding(.horizontal, 5).frame(minHeight: 40)
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 8) {
            HStack(spacing: 2) {
                segment("speaker.wave.2", selected: !input) { input = false; page = 0 }
                segment("mic", selected: input) { input = true; page = 0 }
            }.padding(2).background(Color.black.opacity(0.20), in: RoundedRectangle(cornerRadius: 8))
            VStack(spacing: 5) {
                Text("Submix").font(.system(size: 13, weight: .bold))
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) { defaultOutput; defaultInput }
                    VStack(spacing: 3) { defaultOutput; defaultInput }
                }.font(.system(size: 10)).foregroundStyle(MixerStyle.muted)
            }.frame(maxWidth: .infinity)
            Button { editing.toggle() } label: { Image(systemName: editing ? "checkmark" : "pencil").frame(width: 25, height: 25) }.buttonStyle(.plain).foregroundStyle(editing ? MixerStyle.accent : MixerStyle.muted).accessibilityLabel(editing ? "Done editing" : "Edit visible applications")
            SettingsLink { Image(systemName: "gearshape").frame(width: 25, height: 25) }.buttonStyle(.plain).foregroundStyle(MixerStyle.muted).accessibilityLabel("Open Submix settings")
        }.padding(.horizontal, 3)
    }
    private var defaultOutput: some View { Label(discoveryStore.snapshot.outputDevices.first { $0.isDefault }?.name ?? "No default output", systemImage: "speaker.wave.2").lineLimit(1) }
    private var defaultInput: some View { Label(inputs.first { $0.isDefault }?.name ?? "No default input", systemImage: "mic").lineLimit(1) }
    private func segment(_ symbol: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: symbol).frame(width: 29, height: 25).background(selected ? Color.white.opacity(0.15) : .clear, in: RoundedRectangle(cornerRadius: 6)) }.buttonStyle(.plain).accessibilityLabel(symbol == "mic" ? "Inputs" : "Outputs").accessibilityValue(selected ? "Selected" : "")
    }
    private func sectionHeading(_ text: String) -> some View { Text(text).font(.system(size: 11, weight: .semibold)).foregroundStyle(MixerStyle.muted).padding(.top, 14).padding(.bottom, 6).padding(.horizontal, 5) }
    private func empty(_ text: String) -> some View { Text(text).font(.caption).foregroundStyle(MixerStyle.muted).padding(8) }
    private var visibleOutputs: [AudioOutputDevice] { discoveryStore.snapshot.outputDevices.filter { editing || !preferences.hiddenDevices.contains($0.id) } }
    private var activeIdentities: Set<String> { Set(discoveryStore.snapshot.activeProcesses.compactMap(ApplicationAudioPreferences.identity(for:))) }
    private var inactivePins: [String] {
        let active = Set(discoveryStore.snapshot.activeProcesses.compactMap(ApplicationAudioPreferences.identity(for:)))
        return preferences.entries.keys.filter { preferences.entries[$0]?.isPinned == true && preferences.entries[$0]?.isIgnored != true && !preferences.hiddenApplications.contains($0) && !active.contains($0) }.sorted()
    }
    private func selectInput(_ device: MixerInputDevice) {
        do { try CoreAudioPropertyReader.selectDefaultDevice(uid: device.id, input: true) }
        catch { self.error = "Could not select input: \(error)" }
    }
}

private struct MixerApplicationRow: View {
    let application: AudioProcess
    @ObservedObject var store: AudioCaptureStore
    let devices: [AudioOutputDevice]
    let showMeters: Bool
    private var controls: ApplicationAudioControls { store.controls(for: application.processID) }
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                if showMeters {
                    VStack(spacing: 2) { ForEach(0..<6) { index in Rectangle().fill(peak > Double(5 - index) / 6 ? Color(red: 0.46, green: 0.76, blue: 0.63) : Color.white.opacity(0.16)).frame(width: 4, height: 2) } }.accessibilityLabel("Signal level")
                }
                if let path = application.applicationURL?.path { SubmixAppIcon(path: path, size: 30) }
                else {
                    Text(String(application.name.prefix(1))).font(.system(size: 14, weight: .semibold))
                        .frame(width: 30, height: 30)
                        .background(Color(hue: Double(application.name.utf8.reduce(0) { $0 + Int($1) } % 360) / 360, saturation: 0.4, brightness: 0.55), in: RoundedRectangle(cornerRadius: 8))
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(application.name).font(.system(size: 12, weight: .semibold)).lineLimit(1)
                    Text(routeName).font(.system(size: 10)).foregroundStyle(MixerStyle.muted).lineLimit(1)
                }.frame(maxWidth: .infinity, alignment: .leading)
                MixerFader(name: application.name, gain: controls.gain, muted: controls.isMuted, setGain: { if controls.isMuted { store.toggleMute(for: application.processID) }; store.setGain($0, for: application.processID) }, toggleMute: { store.toggleMute(for: application.processID) }).frame(width: 168)
                AudioRouteControl(name: application.name, preference: controls.routePreference, devices: devices, compactMultipleButton: true) { store.setRoutePreference($0, for: application) }.buttonStyle(.plain).frame(width: 28)
            }.frame(minHeight: 47)
            if case let .failed(failure) = store.state(for: application.processID) {
                HStack { Text(failure.description).font(.system(size: 10)).lineLimit(3).help(failure.description); Spacer(); Button("Retry") { store.retry(process: application) } }.foregroundStyle(.orange)
            }
        }.padding(.horizontal, 5)
    }
    private var peak: Double { if application.isProducingAudio, case let .running(stats) = store.state(for: application.processID) { return stats.peak }; return 0 }
    private var routeName: String {
        switch controls.routePreference {
        case .systemDefault: return devices.first { $0.isDefault }?.name ?? "System Default"
        case let .device(uid): return devices.first { $0.id == controls.activeOutputDeviceUID }?.name ?? devices.first { $0.id == uid }?.name ?? "Output unavailable"
        case let .devices(uids): return "\(uids.count) outputs"
        }
    }
}

private struct MixerOutputRow: View {
    let device: AudioOutputDevice
    let editing: Bool
    let select: () -> Void
    @StateObject private var volume: DeviceVolumeControl
    @ObservedObject private var preferences = ApplicationAudioPreferences.shared
    @State private var inspector = false
    @State private var previous: Double = 1
    init(device: AudioOutputDevice, editing: Bool, select: @escaping () -> Void) { self.device = device; self.editing = editing; self.select = select; _volume = StateObject(wrappedValue: DeviceVolumeControl(uid: device.id)) }
    private var software: Bool { volume.hardwareVolume == nil || preferences.forcedSoftwareUIDs.contains(device.id) }
    private var gain: Double { software ? preferences.softwareVolumes[device.id] ?? 1 : Double(volume.hardwareVolume ?? 1) }
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 8) {
                Button { if !editing { select() } } label: {
                    HStack(spacing: 8) {
                        Image(systemName: device.transport.symbolName).font(.system(size: 15)).frame(width: 30, height: 30).background(device.isDefault ? Color(red: 0.22, green: 0.33, blue: 0.61) : Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
                        VStack(alignment: .leading, spacing: 3) {
                            Text(device.name).font(.system(size: 12, weight: .semibold)).lineLimit(1)
                            Text(device.isDefault ? "Default output" : device.transport.rawValue).font(.system(size: 10)).foregroundStyle(MixerStyle.muted)
                        }.frame(maxWidth: .infinity, alignment: .leading)
                    }
                }.buttonStyle(.plain).accessibilityLabel("Use \(device.name) as macOS default output")
                if editing {
                    Button { preferences.setDeviceHidden(!preferences.hiddenDevices.contains(device.id), uid: device.id) } label: {
                        Image(systemName: preferences.hiddenDevices.contains(device.id) ? "eye.slash" : "eye")
                    }.buttonStyle(.plain).foregroundStyle(preferences.hiddenDevices.contains(device.id) ? Color.red.opacity(0.8) : MixerStyle.muted)
                        .accessibilityLabel(preferences.hiddenDevices.contains(device.id) ? "Show \(device.name)" : "Hide \(device.name)")
                    Button { inspector = true } label: { Image(systemName: "info.circle") }.buttonStyle(.plain).foregroundStyle(MixerStyle.muted).accessibilityLabel("Inspect \(device.name)")
                }
                else {
                    MixerFader(name: device.name, gain: gain, muted: gain == 0, setGain: { set($0) }, toggleMute: {
                        if gain > 0 { previous = gain; set(0) } else { set(previous) }
                    }).frame(width: 186)
                }
            }.frame(minHeight: editing ? 40 : 47)
                .opacity(editing && preferences.hiddenDevices.contains(device.id) ? 0.5 : 1)
            if let error = volume.error { Text(error).font(.caption).foregroundStyle(.orange) }
        }.padding(.horizontal, 5).onAppear { volume.refresh() }
        .sheet(isPresented: $inspector) { DeviceInspectorView(device: device, control: volume) { inspector = false } }
    }
    private func set(_ value: Double) { if software { preferences.setSoftwareVolume(value, uid: device.id) } else { volume.setHardwareVolume(value) } }
}

private struct MixerFader: View {
    let name: String
    let gain: Double
    let muted: Bool
    let setGain: (Double) -> Void
    let toggleMute: () -> Void
    var body: some View {
        HStack(spacing: 5) {
            Button(action: toggleMute) { Image(systemName: muted ? "speaker.slash" : "speaker.wave.2").font(.system(size: 12)).frame(width: 20) }.buttonStyle(.plain).foregroundStyle(MixerStyle.muted).accessibilityLabel("\(muted ? "Unmute" : "Mute") \(name)")
            MixerSlider(value: Binding(get: { muted ? 0 : gain }, set: { setGain($0) }), name: name)
            Text("\(Int((muted ? 0 : gain) * 100))%").font(.system(size: 11).monospacedDigit()).foregroundStyle(Color(red: 0.78, green: 0.79, blue: 0.84)).frame(width: 32, alignment: .trailing)
        }
    }
}

private struct MixerInputRow: View {
    let device: MixerInputDevice
    let select: () -> Void
    @State private var volume: Float32?
    @State private var error: String?
    var body: some View {
        VStack(alignment: .leading) {
            HStack {
                Button(action: select) {
                    HStack { Image(systemName: "mic").frame(width: 30, height: 30).background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 8)); VStack(alignment: .leading) { Text(device.name).font(.system(size: 12, weight: .semibold)); Text(device.isDefault ? "Default input" : "Input device").font(.system(size: 10)).foregroundStyle(MixerStyle.muted) } }
                }.buttonStyle(.plain)
                Spacer()
                if let volume {
                    MixerFader(name: device.name, gain: Double(volume), muted: volume == 0, setGain: { set($0) }, toggleMute: { set(volume > 0 ? 0 : 1) }).frame(width: 186)
                } else { Text("Level unavailable").font(.caption).foregroundStyle(MixerStyle.muted) }
            }.frame(minHeight: 47)
            if let error { Text(error).font(.caption).foregroundStyle(.orange) }
        }.padding(5).onAppear { volume = try? CoreAudioPropertyReader.deviceVolume(uid: device.id, scope: kAudioDevicePropertyScopeInput) }
    }
    private func set(_ value: Double) {
        do { volume = try CoreAudioPropertyReader.deviceVolume(uid: device.id, scope: kAudioDevicePropertyScopeInput, newValue: Float32(value)) }
        catch { self.error = "Input level change failed: \(error)" }
    }
}

private struct MixerSlider: View {
    @Binding var value: Double
    let name: String
    @FocusState private var focused: Bool
    var body: some View {
        GeometryReader { geometry in
            let width = max(1, geometry.size.width - 11)
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.20)).frame(height: 4)
                Capsule().fill(MixerStyle.accent).frame(width: max(0, min(1, value)) * width + 5.5, height: 4)
                Circle().fill(Color(red: 0.95, green: 0.96, blue: 1)).frame(width: 11, height: 11)
                    .shadow(color: .black.opacity(0.35), radius: 2, y: 1).offset(x: max(0, min(1, value)) * width)
            }.frame(height: 20).contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { event in
                    focused = true
                    value = min(max((event.location.x - 5.5) / width, 0), 1)
                })
        }.frame(height: 20)
        .focusable().focused($focused)
        .focusEffectDisabled()
        .onKeyPress(.leftArrow) { value = max(0, value - 0.01); return .handled }
        .onKeyPress(.rightArrow) { value = min(1, value + 0.01); return .handled }
        .accessibilityElement(children: .ignore).accessibilityLabel("Volume for \(name)")
        .accessibilityValue("\(Int(value * 100)) percent")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: value = min(1, value + 0.01)
            case .decrement: value = max(0, value - 0.01)
            @unknown default: break
            }
        }
    }
}
