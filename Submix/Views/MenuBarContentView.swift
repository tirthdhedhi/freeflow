import AppKit
import CoreAudio
import SwiftUI

private enum MixerStyle {
    static let background = Color(red: 0.15, green: 0.16, blue: 0.20)
    static let muted = Color.secondary
    static let accent = Color(red: 0.54, green: 0.65, blue: 1)
    static var rowHeight: CGFloat {
        switch UserDefaults.standard.string(forKey: "popupDensity") {
        case "compact": 40
        case "spacious": 56
        default: 47
        }
    }
    static let faderWidth: CGFloat = 186
    static let accessoryWidth: CGFloat = 28
    static let rowSpacing: CGFloat = 8
    static let line = Color.white.opacity(0.09)
}

struct MenuBarContentView: View {
    @ObservedObject private var preferences = ApplicationAudioPreferences.shared
    @ObservedObject var discoveryStore: AudioDiscoveryStore
    @ObservedObject var captureStore: AudioCaptureStore
    var availableHeight: CGFloat = 900
    var onContentHeightChange: (CGFloat) -> Void = { _ in }
    @AppStorage("appearanceTheme") private var appearanceTheme = "dark"
    @AppStorage("popupDensity") private var popupDensity = "comfortable"
    @State private var keyboardRow = 0
    @State private var page = 0
    @State private var overflowPenalty = 0
    @State private var input = false
    @State private var editing = false
    @AppStorage("inputPriority") private var inputPriority = ""
    @AppStorage("outputPriority") private var outputPriority = ""
    @AppStorage("automaticDevicePriority") private var automaticPriority = false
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
                    if editing { priorityEditor }
                    if input {
                        ForEach(visibleInputs.enumerated().filter { onPage($0.offset) }.map(\.element)) { device in
                            priorityRow(uid: device.id) { MixerInputRow(device: device, editing: editing) { selectInput(device) } }
                                .background(keyboardRow == visibleInputs.firstIndex(where: { $0.id == device.id }) ? Color.white.opacity(0.05) : .clear, in: RoundedRectangle(cornerRadius: 8))
                        }
                        if inputs.isEmpty { empty("No input devices found") }
                        Text("Hardware input controls only. Submix does not capture microphone audio.").font(.system(size: 10)).foregroundStyle(MixerStyle.muted).padding(5)
                    } else {
                        ForEach(visibleOutputs.enumerated().filter { onPage($0.offset) }.map(\.element)) { device in
                            priorityRow(uid: device.id) { MixerOutputRow(device: device, editing: editing) {
                                do { try CoreAudioPropertyReader.selectDefaultDevice(uid: device.id, input: false) }
                                catch { self.error = "Could not select output: \(error)" }
                            } }
                            .background(keyboardRow == visibleOutputs.firstIndex(where: { $0.id == device.id }) ? Color.white.opacity(0.05) : .clear, in: RoundedRectangle(cornerRadius: 8))
                        }
                        if visibleOutputs.isEmpty { empty("No visible output devices") }
                    }
                    Rectangle().fill(MixerStyle.line).frame(height: 1).padding(.top, 8)
                    if !input {
                    sectionHeading("Applications")
                    ForEach(displayedApps.enumerated().filter { onPage(deviceCount + $0.offset) }.map(\.element)) { app in
                        let key = ApplicationAudioPreferences.identity(for: app)
                        let ignored = key.flatMap { preferences.entries[$0]?.isIgnored } == true
                        if editing {
                            if let key { editAppRow(identity: key, name: app.name, path: app.applicationURL?.path) }
                            else { Text(app.name).font(.callout).padding(8) }
                        } else if !ignored {
                            MixerApplicationRow(application: app, store: captureStore, devices: discoveryStore.snapshot.outputDevices, showMeters: showMeters)
                                .background(keyboardRow == deviceCount + (displayedApps.firstIndex(where: { $0.processID == app.processID }) ?? 0) ? Color.white.opacity(0.05) : .clear, in: RoundedRectangle(cornerRadius: 8))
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
                                    Spacer(); SettingsLink { Image(systemName: "slider.horizontal.3") }.buttonStyle(MixerButtonStyle())
                                }.padding(.vertical, 8).padding(.horizontal, 5)
                            }
                        }
                    }
                    if displayedApps.isEmpty && (editing ? inactiveSaved.isEmpty : inactivePins.isEmpty) { empty("No visible applications. Use Edit to restore hidden apps.") }
                    if editing { Text("Hidden items stay managed and keep their audio settings.").font(.system(size: 10)).foregroundStyle(MixerStyle.muted).padding(5) }
                    }
                    if editing {
                        Rectangle().fill(MixerStyle.line).frame(height: 1).padding(.vertical, 8)
                        HStack {
                            Text("Device Discovery").font(.system(size: 11, weight: .semibold)).foregroundStyle(MixerStyle.muted)
                            Spacer()
                            BluetoothQuickControl { error = $0 }
                        }.padding(.horizontal, 5)
                    }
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
            HStack { Spacer(); Button("Quit") { NSApp.terminate(nil) }.buttonStyle(MixerButtonStyle()).font(.system(size: 11)).foregroundStyle(MixerStyle.muted) }.padding(.top, 10).padding(.trailing, 10)
        }
        .padding(popupDensity == "spacious" ? 18 : popupDensity == "compact" ? 8 : 12).frame(width: SubmixPanelMetrics.width).fixedSize(horizontal: false, vertical: true)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
            if height > availableHeight && pageCapacity > 1 { overflowPenalty += 1 }
            else { onContentHeightChange(height) }
        }
        .onChange(of: availableHeight) { _, _ in overflowPenalty = 0 }
        .onChange(of: pageCount) { _, count in page = min(page, max(0, count - 1)) }
        .background(LinearGradient(colors: (appearanceTheme == "light" || (appearanceTheme == "system" && NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .aqua)) ? [Color.white, Color(white: 0.94)] : [Color(red: 0.18, green: 0.19, blue: 0.24), MixerStyle.background], startPoint: .topLeading, endPoint: .bottomTrailing))
        .foregroundStyle(.primary).tint(MixerStyle.accent)
        .focusable()
        .onKeyPress(.upArrow) { moveKeyboardRow(-1); return .handled }
        .onKeyPress(.downArrow) { moveKeyboardRow(1); return .handled }
        .onKeyPress(.tab) { input.toggle(); page = 0; keyboardRow = 0; return .handled }
        .onKeyPress(.leftArrow) { adjustKeyboardRow(-1); return .handled }
        .onKeyPress(.rightArrow) { adjustKeyboardRow(1); return .handled }
        .onKeyPress(characters: CharacterSet(charactersIn: "mM")) { _ in adjustKeyboardRow(0); return .handled }
        .focusEffectDisabled()
        .preferredColorScheme(appearanceTheme == "system" ? nil : appearanceTheme == "light" ? .light : .dark)
        .task {
            while !Task.isCancelled {
                inputs = (try? CoreAudioPropertyReader.mixerInputs()) ?? []
                applyPriority()
                do { try await Task.sleep(for: .seconds(2)) } catch { break }
            }
        }
    }
    private func moveKeyboardRow(_ delta: Int) {
        let count = deviceCount + (input ? 0 : displayedApps.count)
        keyboardRow = min(max(0, keyboardRow + delta), max(0, count - 1))
        page = keyboardRow / pageCapacity
    }
    private func adjustKeyboardRow(_ direction: Double) {
        guard !editing else { return }
        let step = UserDefaults.standard.double(forKey: "shortcutVolumeStep")
        let amount = direction * (step > 0 ? step : 0.05)
        if keyboardRow >= deviceCount, !input {
            let index = keyboardRow - deviceCount
            guard displayedApps.indices.contains(index) else { return }
            let app = displayedApps[index]
            if direction == 0 { captureStore.toggleMute(for: app.processID) }
            else {
                let controls = captureStore.controls(for: app.processID)
                if controls.isMuted && direction > 0 { captureStore.toggleMute(for: app.processID) }
                captureStore.setGain(controls.gain + amount, for: app.processID)
            }
        } else {
            let ids = input ? visibleInputs.map(\.id) : visibleOutputs.map(\.id)
            guard ids.indices.contains(keyboardRow) else { return }
            let uid = ids[keyboardRow]
            let scope = input ? kAudioDevicePropertyScopeInput : kAudioDevicePropertyScopeOutput
            do {
                if let current = try CoreAudioPropertyReader.deviceVolume(uid: uid, scope: scope) {
                    _ = try CoreAudioPropertyReader.deviceVolume(uid: uid, scope: scope, newValue: Float32(direction == 0 ? (current > 0 ? 0 : 1) : min(1, max(0, Double(current) + amount))))
                }
            } catch { self.error = "Volume change failed: \(error)" }
        }
    }
    private var priorityIDs: [String] {
        (input ? inputPriority : outputPriority).components(separatedBy: "\n").filter { !$0.isEmpty }
    }
    private var priorityDevices: [(id: String, name: String)] {
        let devices = input ? inputs.map { (id: $0.id, name: $0.name) } : discoveryStore.snapshot.outputDevices.map { (id: $0.id, name: $0.name) }
        return devices.sorted { (priorityIDs.firstIndex(of: $0.id) ?? Int.max) < (priorityIDs.firstIndex(of: $1.id) ?? Int.max) }
    }
    private var priorityEditor: some View {
        Toggle("Automatically use highest available priority", isOn: $automaticPriority)
            .font(.caption).padding(.vertical, 8)
            .onChange(of: automaticPriority) { _, _ in applyPriority() }
    }
    @ViewBuilder private func priorityRow<Content: View>(uid: String, @ViewBuilder content: () -> Content) -> some View {
        if editing {
            HStack(spacing: 4) {
                Image(systemName: "line.3.horizontal")
                    .foregroundStyle(MixerStyle.muted)
                    .frame(width: 28, height: 36)
                    .contentShape(Rectangle())
                    .draggable(uid)
                    .help("Drag to change device priority")
                    .accessibilityLabel("Drag to reorder device")
                Text("\((priorityDevices.firstIndex { $0.id == uid } ?? 0) + 1)")
                    .font(.caption.monospacedDigit()).foregroundStyle(MixerStyle.muted)
                content()
            }.contentShape(Rectangle()).draggable(uid)
                .dropDestination(for: String.self) { items, _ in
                    guard let source = items.first, source != uid else { return false }
                    var ids = priorityDevices.map(\.id)
                    guard ids.contains(source) else { return false }
                    ids.removeAll { $0 == source }
                    ids.insert(source, at: ids.firstIndex(of: uid) ?? 0)
                    if input { inputPriority = ids.joined(separator: "\n") }
                    else { outputPriority = ids.joined(separator: "\n") }
                    applyPriority()
                    return true
                }
        } else { content() }
    }
    private var visibleInputs: [MixerInputDevice] {
        inputs.filter { editing || !preferences.hiddenDevices.contains($0.id) }
            .sorted { (priorityIDs.firstIndex(of: $0.id) ?? Int.max) < (priorityIDs.firstIndex(of: $1.id) ?? Int.max) }
    }
    private func applyPriority() {
        guard automaticPriority else { return }
        for isInput in [true, false] {
            let ids = (isInput ? inputPriority : outputPriority).components(separatedBy: "\n")
            let available = isInput ? inputs.map(\.id) : discoveryStore.snapshot.outputDevices.map(\.id)
            guard let uid = ids.first(where: { available.contains($0) }) else { continue }
            let current = isInput ? inputs.first(where: { $0.isDefault })?.id : discoveryStore.snapshot.outputDevices.first(where: { $0.isDefault })?.id
            if current != uid {
                do { try CoreAudioPropertyReader.selectDefaultDevice(uid: uid, input: isInput) }
                catch { self.error = "Automatic device selection failed: \(error)" }
            }
        }
    }
    private var displayedApps: [AudioProcess] {
        discoveryStore.snapshot.activeProcesses.filter { app in
            let key = ApplicationAudioPreferences.identity(for: app)
            return editing || (key.flatMap { preferences.entries[$0]?.isIgnored } != true && key.map { !preferences.hiddenApplications.contains($0) } != false)
        }
    }
    private var deviceCount: Int { input ? visibleInputs.count : visibleOutputs.count }
    private var inactiveSaved: [String] { preferences.entries.keys.filter { !activeIdentities.contains($0) }.sorted() }
    private var pageCapacity: Int { max(1, Int((availableHeight - 200) / 47) - overflowPenalty) }
    private var pageCount: Int { max(1, (deviceCount + (input ? 0 : displayedApps.count + (editing ? inactiveSaved.count : inactivePins.count)) + pageCapacity - 1) / pageCapacity) }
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
        }.buttonStyle(MixerButtonStyle()).padding(.horizontal, 5).frame(minHeight: 40)
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 8) {
            HStack(spacing: 2) {
                segment("speaker.wave.2", selected: !input) { input = false; page = 0 }
                segment("mic", selected: input) { input = true; page = 0 }
            }.padding(2).background(Color.black.opacity(0.20), in: RoundedRectangle(cornerRadius: 8))
            VStack(spacing: 5) {
                HStack(spacing: 5) { Image("SubmixLogo").resizable().frame(width: 18, height: 18).accessibilityHidden(true); Text("Submix").font(.system(size: 13, weight: .bold)) }
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) { defaultOutput; defaultInput }
                    VStack(spacing: 3) { defaultOutput; defaultInput }
                }.font(.system(size: 10)).foregroundStyle(MixerStyle.muted)
            }.frame(maxWidth: .infinity)
            Button { editing.toggle() } label: { Image(systemName: editing ? "checkmark" : "pencil").frame(width: 25, height: 25) }.buttonStyle(MixerButtonStyle()).foregroundStyle(editing ? MixerStyle.accent : MixerStyle.muted).accessibilityLabel(editing ? "Done editing" : input ? "Edit input priority" : "Edit outputs and applications")
            Button { SubmixSettingsWindow.shared.show() } label: { Image(systemName: "gearshape").frame(width: 25, height: 25) }.buttonStyle(MixerButtonStyle()).foregroundStyle(MixerStyle.muted).accessibilityLabel("Open Submix settings")
        }.padding(.horizontal, 3)
    }
    private var defaultOutput: some View { Label(discoveryStore.snapshot.outputDevices.first { $0.isDefault }?.name ?? "No default output", systemImage: "speaker.wave.2").lineLimit(1) }
    private var defaultInput: some View { Label(inputs.first { $0.isDefault }?.name ?? "No default input", systemImage: "mic").lineLimit(1) }
    private func segment(_ symbol: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: symbol).frame(width: 29, height: 25).background(selected ? Color.white.opacity(0.15) : .clear, in: RoundedRectangle(cornerRadius: 6)) }.buttonStyle(MixerButtonStyle()).accessibilityLabel(symbol == "mic" ? "Inputs" : "Outputs").accessibilityValue(selected ? "Selected" : "")
    }
    private func sectionHeading(_ text: String) -> some View { Text(text).font(.system(size: 11, weight: .semibold)).foregroundStyle(MixerStyle.muted).padding(.top, 14).padding(.bottom, 6).padding(.horizontal, 5) }
    private func empty(_ text: String) -> some View { Text(text).font(.caption).foregroundStyle(MixerStyle.muted).padding(8) }
    private var visibleOutputs: [AudioOutputDevice] { discoveryStore.snapshot.outputDevices.filter { editing || !preferences.hiddenDevices.contains($0.id) }.sorted { (priorityIDs.firstIndex(of: $0.id) ?? Int.max) < (priorityIDs.firstIndex(of: $1.id) ?? Int.max) } }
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
    @State private var soundOptions = false
    @State private var boostHovered = false
    private var controls: ApplicationAudioControls { store.controls(for: application.processID) }
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: MixerStyle.rowSpacing) {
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
                    HStack(spacing: 6) {
                        Text(routeName).font(.system(size: 10)).foregroundStyle(MixerStyle.muted).lineLimit(1)
                        Menu {
                            ForEach([1, 2, 3, 4], id: \.self) { level in
                                Button("\(level)×") { store.setBoost(level, for: application.processID) }
                            }
                        } label: {
                            Text("\(controls.boost)×").font(.system(size: 10, weight: .semibold)).foregroundStyle(controls.boost > 1 ? MixerStyle.accent : MixerStyle.muted)
                                .padding(4).contentShape(Rectangle())
                                .background(Color.white.opacity(boostHovered ? 0.09 : 0), in: RoundedRectangle(cornerRadius: 6))
                        }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().help("Volume boost")
                            .onHover { boostHovered = $0 }
                            .animation(.easeOut(duration: 0.15), value: boostHovered)
                        Button { withAnimation(.easeInOut(duration: 0.18)) { soundOptions.toggle() } } label: {
                            Image(systemName: "slider.vertical.3").font(.system(size: 11)).foregroundStyle(soundOptions ? MixerStyle.accent : MixerStyle.muted)
                        }.buttonStyle(MixerButtonStyle()).accessibilityLabel("Equalizer for \(application.name)")
                    }
                }.frame(maxWidth: .infinity, alignment: .leading)
                MixerFader(name: application.name, gain: controls.gain, muted: controls.isMuted, setGain: { if controls.isMuted { store.toggleMute(for: application.processID) }; store.setGain($0, for: application.processID) }, toggleMute: { store.toggleMute(for: application.processID) }).frame(width: MixerStyle.faderWidth)
                AudioRouteControl(name: application.name, preference: controls.routePreference, devices: devices, compactMultipleButton: true) { store.setRoutePreference($0, for: application) }.buttonStyle(MixerButtonStyle()).frame(width: 28)
            }.frame(minHeight: MixerStyle.rowHeight)
            if soundOptions { AppSoundOptions(application: application, store: store).transition(.opacity) }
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
                }.buttonStyle(MixerButtonStyle()).accessibilityLabel("Use \(device.name) as macOS default output")
                if editing {
                    Button { preferences.setDeviceHidden(!preferences.hiddenDevices.contains(device.id), uid: device.id) } label: {
                        Image(systemName: preferences.hiddenDevices.contains(device.id) ? "eye.slash" : "eye")
                    }.buttonStyle(MixerButtonStyle()).foregroundStyle(preferences.hiddenDevices.contains(device.id) ? Color.red.opacity(0.8) : MixerStyle.muted)
                        .accessibilityLabel(preferences.hiddenDevices.contains(device.id) ? "Show \(device.name)" : "Hide \(device.name)")
                    Button { inspector = true } label: { Image(systemName: "info.circle") }.buttonStyle(MixerButtonStyle()).foregroundStyle(MixerStyle.muted).accessibilityLabel("Inspect \(device.name)")
                }
                else {
                    MixerFader(name: device.name, gain: gain, muted: gain == 0, setGain: { set($0) }, toggleMute: {
                        if gain > 0 { previous = gain; set(0) } else { set(previous) }
                    }).frame(width: MixerStyle.faderWidth)
                    Color.clear.frame(width: MixerStyle.accessoryWidth, height: 1)
                }
            }.frame(minHeight: editing ? 40 : MixerStyle.rowHeight)
                .opacity(editing && preferences.hiddenDevices.contains(device.id) ? 0.5 : 1)
            if let error = volume.error { Text(error).font(.caption).foregroundStyle(.orange) }
        }.padding(.horizontal, 5).task(id: device.id) {
            while !Task.isCancelled {
                volume.refresh()
                do { try await Task.sleep(for: .milliseconds(250)) } catch { break }
            }
        }
        .sheet(isPresented: $inspector) { DeviceInspectorView(device: device, control: volume) { inspector = false } }
    }
    private func set(_ value: Double) { if software { preferences.setSoftwareVolume(value, uid: device.id) } else { volume.setHardwareVolume(value) } }
}

private struct MixerFader: View {
    let name: String
    var isInput: Bool = false
    let gain: Double
    let muted: Bool
    let setGain: (Double) -> Void
    let toggleMute: () -> Void
    var body: some View {
        HStack(spacing: 5) {
            Button(action: toggleMute) { Image(systemName: isInput ? (muted ? "mic.slash" : "mic") : (muted ? "speaker.slash" : "speaker.wave.2")).font(.system(size: 12)).frame(width: 20) }.buttonStyle(MixerButtonStyle()).foregroundStyle(MixerStyle.muted).accessibilityLabel("\(muted ? "Unmute" : "Mute") \(name)")
            MixerSlider(value: Binding(get: { muted ? 0 : gain }, set: { setGain($0) }), name: name)
            Text("\(Int((muted ? 0 : gain) * 100))%").font(.system(size: 11).monospacedDigit()).foregroundStyle(Color(red: 0.78, green: 0.79, blue: 0.84)).frame(width: 32, alignment: .trailing)
        }
    }
}

private struct MixerInputRow: View {
    @ObservedObject private var preferences = ApplicationAudioPreferences.shared
    let device: MixerInputDevice
    let editing: Bool
    let select: () -> Void
    @State private var volume: Float32?
    @State private var error: String?
    var body: some View {
        VStack(alignment: .leading) {
            HStack(spacing: MixerStyle.rowSpacing) {
                Button { if !editing { select() } } label: {
                    HStack { Image(systemName: "mic").frame(width: 30, height: 30).background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 8)); VStack(alignment: .leading) { Text(device.name).font(.system(size: 12, weight: .semibold)); Text(device.isDefault ? "Default input" : "Input device").font(.system(size: 10)).foregroundStyle(MixerStyle.muted) } }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                }.buttonStyle(MixerButtonStyle())
                Spacer()
                if editing {
                    Button { preferences.setDeviceHidden(!preferences.hiddenDevices.contains(device.id), uid: device.id) } label: {
                        Image(systemName: preferences.hiddenDevices.contains(device.id) ? "eye.slash" : "eye")
                    }.buttonStyle(MixerButtonStyle())
                        .foregroundStyle(preferences.hiddenDevices.contains(device.id) ? Color.red.opacity(0.8) : MixerStyle.muted)
                        .accessibilityLabel(preferences.hiddenDevices.contains(device.id) ? "Show \(device.name)" : "Hide \(device.name)")
                } else if let volume {
                    MixerFader(name: device.name, isInput: true, gain: Double(volume), muted: volume == 0, setGain: { set($0) }, toggleMute: { set(volume > 0 ? 0 : 1) }).frame(width: MixerStyle.faderWidth)
                } else { Text("Level unavailable").font(.caption).foregroundStyle(MixerStyle.muted).frame(width: MixerStyle.faderWidth) }
                if !editing { Color.clear.frame(width: MixerStyle.accessoryWidth, height: 1) }
            }.frame(minHeight: MixerStyle.rowHeight)
            if let error { Text(error).font(.caption).foregroundStyle(.orange) }
        }.padding(.horizontal, 5).task(id: device.id) {
            while !Task.isCancelled {
                volume = try? CoreAudioPropertyReader.deviceVolume(uid: device.id, scope: kAudioDevicePropertyScopeInput)
                do { try await Task.sleep(for: .milliseconds(250)) } catch { break }
            }
        }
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

private struct MixerButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        HoverTarget(configuration: configuration)
    }
    private struct HoverTarget: View {
        let configuration: ButtonStyleConfiguration
        @State private var hovered = false
        var body: some View {
            configuration.label.padding(4).contentShape(Rectangle())
                .background(Color.white.opacity(hovered ? 0.09 : 0), in: RoundedRectangle(cornerRadius: 6))
                .opacity(configuration.isPressed ? 0.65 : 1)
                .onHover { hovered = $0 }
                .animation(.easeOut(duration: 0.15), value: hovered)
        }
    }
}

private struct AppSoundOptions: View {
    let application: AudioProcess
    @ObservedObject var store: AudioCaptureStore
    @State private var message: String?
    private var controls: ApplicationAudioControls { store.controls(for: application.processID) }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Toggle("EQ", isOn: Binding(get: { controls.equalizerEnabled }, set: { store.setEqualizerEnabled($0, for: application.processID) }))
                    .toggleStyle(.switch).controlSize(.mini).fixedSize()
                Spacer()
                Menu("Presets") {
                    Button("Flat") { preset(Array(repeating: 0, count: 10)) }
                    Button("Bass") { preset([4, 4, 3, 1, 0, 0, 0, 0, 0, 0]) }
                    Button("Voice") { preset([-3, -2, -1, 0, 2, 3, 3, 1, 0, -2]) }
                    Button("Warm") { preset([2, 2, 1, 0, 0, -1, -1, -2, -2, -2]) }
                }.menuStyle(.borderlessButton).frame(width: 90)
            }
            HStack(alignment: .center, spacing: 4) {
                ForEach(0..<10, id: \.self) { band in
                    VStack(spacing: 5) {
                        Text(String(format: "%+.0f", controls.equalizer[band])).font(.system(size: 9).monospacedDigit()).foregroundStyle(.secondary)
                        VerticalEQBand(value: Binding(get: { controls.equalizer[band] }, set: { value in var bands = controls.equalizer; bands[band] = value; preset(bands) }))
                            .frame(height: 86)
                            .accessibilityLabel("\(["31", "62", "125", "250", "500", "1k", "2k", "4k", "8k", "16k"][band]) Hz")
                        Text(["31", "62", "125", "250", "500", "1k", "2k", "4k", "8k", "16k"][band]).font(.system(size: 9)).foregroundStyle(.secondary)
                    }.frame(maxWidth: .infinity)
                }
            }
            .opacity(controls.equalizerEnabled ? 1 : 0.4)
            .disabled(!controls.equalizerEnabled)
            Button("Import headphone GraphicEQ profile…", action: importProfile).buttonStyle(.plain)
            if let message { Text(message).font(.caption).foregroundStyle(.secondary) }
        }.padding(12).frame(maxWidth: .infinity).background(Color.black.opacity(0.12), in: RoundedRectangle(cornerRadius: 10)).focusEffectDisabled()
    }
    private func preset(_ bands: [Double]) { store.setEqualizer(bands, for: application.processID) }
    private func importProfile() {
        let panel = NSOpenPanel(); panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let text = try String(contentsOf: url, encoding: .utf8)
            guard let line = text.components(separatedBy: .newlines).first(where: { $0.hasPrefix("GraphicEQ:") }) else { throw CocoaError(.fileReadCorruptFile) }
            let points = line.replacingOccurrences(of: "GraphicEQ:", with: "").split(separator: ";").compactMap { pair -> (Double, Double)? in
                let values = pair.split(whereSeparator: { $0.isWhitespace }).compactMap { Double($0) }
                guard values.count == 2, values[0] > 0, values.allSatisfy({ $0.isFinite }) else { return nil }
                return (values[0], values[1])
            }
            guard !points.isEmpty else { throw CocoaError(.fileReadCorruptFile) }
            let frequencies: [Double] = [31,62,125,250,500,1000,2000,4000,8000,16000]
            preset(frequencies.map { frequency in min(12, max(-12, points.min(by: { abs(log($0.0 / frequency)) < abs(log($1.0 / frequency)) })!.1)) })
            message = "Imported \(url.lastPathComponent). Approximate 10-band correction applies to this app."
        } catch { message = "Choose a text profile containing GraphicEQ: frequency gain; …" }
    }
}

private struct VerticalEQBand: View {
    @Binding var value: Double
    @State private var hovered = false
    var body: some View {
        GeometryReader { geometry in
            let travel = max(1, geometry.size.height - 12)
            ZStack {
                Capsule().fill(Color.secondary.opacity(0.22)).frame(width: 3)
                Rectangle().fill(Color.secondary.opacity(0.3)).frame(width: 14, height: 1)
                Circle().fill(MixerStyle.accent).frame(width: hovered ? 13 : 11, height: hovered ? 13 : 11)
                    .offset(y: -CGFloat(value / 12) * travel / 2)
            }.frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { event in
                    value = min(12, max(-12, (0.5 - (event.location.y - 6) / travel) * 24))
                })
                .onHover { hovered = $0 }
                .animation(.easeOut(duration: 0.15), value: hovered)
        }
        .accessibilityValue("\(Int(value)) decibels")
        .accessibilityAdjustableAction { direction in
            if direction == .increment { value = min(12, value + 1) } else if direction == .decrement { value = max(-12, value - 1) }
        }
    }
}
