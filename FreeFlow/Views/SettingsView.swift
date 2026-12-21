import ServiceManagement
import SwiftUI

struct SettingsView: View {
    @StateObject private var discovery = AudioDiscoveryStore()

    var body: some View {
        TabView {
            GeneralSettingsPane()
                .tabItem { Label("General", systemImage: "gearshape") }
            ShortcutSettingsPane()
                .tabItem { Label("Shortcuts", systemImage: "command") }
            ApplicationSettingsPane(outputDevices: discovery.snapshot.outputDevices)
                .tabItem { Label("Apps", systemImage: "square.grid.2x2") }
        }
        .frame(width: 560, height: 540)
        .onAppear { discovery.start() }
        .onDisappear { discovery.stop() }
    }
}

private struct GeneralSettingsPane: View {
    @ObservedObject private var captureStatus = CaptureStatus.shared
    @StateObject private var updates = ReleaseUpdateChecker()
    @ObservedObject private var preferences = ApplicationAudioPreferences.shared
    @State private var profileName = ""
    @State private var loginStatus = SMAppService.mainApp.status
    @State private var loginError: String?
    private let applicationInfo = ApplicationInfo.from()

    var body: some View {
        Form {
            Section {
                HStack(spacing: 14) {
                    Image(systemName: "waveform.circle.fill")
                        .font(.system(size: 42)).symbolRenderingMode(.hierarchical).foregroundStyle(.tint)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(applicationInfo.name).font(.title2.weight(.semibold))
                        Text("Version \(applicationInfo.version) · Your audio. Your freedom.")
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button(updates.isChecking ? "Checking…" : "Check for Updates") { updates.check() }
                        .disabled(updates.isChecking)
                }
                if let message = updates.message { Text(message).font(.caption).foregroundStyle(.secondary) }
                if let url = updates.releaseURL { Link("View available release", destination: url) }
            }

            Section("Startup") {
                Toggle("Launch FreeFlow at login", isOn: Binding(
                    get: { loginStatus == .enabled },
                    set: updateLoginItem
                ))
                if loginStatus == .requiresApproval {
                    Button("Approve in Login Items…") { SMAppService.openSystemSettingsLoginItems() }
                }
                if let loginError { Text(loginError).foregroundStyle(.red) }
            }

            Section("System Audio Access") {
                LabeledContent("Status") {
                    FreeFlowStatusPill(
                        title: captureStatus.message,
                        color: captureStatus.message.localizedCaseInsensitiveContains("verified") ? .green : .orange
                    )
                }
                Button("Open System Audio Permissions…") {
                    guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") else { return }
                    NSWorkspace.shared.open(url)
                }
            }

            Section("Profiles") {
                HStack {
                    TextField("New profile name", text: $profileName)
                    Button("Save Current") {
                        preferences.saveProfile(named: profileName)
                        profileName = ""
                    }
                    .disabled(profileName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                if preferences.profiles.isEmpty {
                    Text("Save a profile to switch all app volumes and outputs together.")
                        .font(.caption).foregroundStyle(.secondary)
                } else {
                    ForEach(preferences.profiles.keys.sorted(), id: \.self) { name in
                        HStack {
                            Text(name)
                            Spacer()
                            Button("Apply") { preferences.applyProfile(named: name) }
                            Button("Delete", role: .destructive) { preferences.deleteProfile(named: name) }
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
        .padding(.top, 8)
        .onAppear { loginStatus = SMAppService.mainApp.status }
    }

    private func updateLoginItem(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() }
            else { try SMAppService.mainApp.unregister() }
            loginError = nil
        } catch { loginError = error.localizedDescription }
        loginStatus = SMAppService.mainApp.status
    }
}

private struct ShortcutSettingsPane: View {
    @ObservedObject private var shortcuts = GlobalAudioShortcuts.shared
    @AppStorage("shortcutVolumeStep") private var shortcutStep = 0.05

    var body: some View {
        Form {
            Section {
                Label("Control the audible foreground app from anywhere.", systemImage: "command.square")
                    .font(.headline)
                Text("Shortcuts use Control + Option with the key selected below. Disabled shortcuts do not register a global key monitor.")
                    .foregroundStyle(.secondary)
            }
            Section("Commands") {
                ForEach(0..<4, id: \.self) { index in
                    Picker(GlobalAudioShortcuts.actions[index], selection: Binding(
                        get: { shortcuts.codes[index] },
                        set: { shortcuts.setKey($0, action: index) }
                    )) {
                        ForEach(GlobalAudioShortcuts.keys, id: \.1) { name, code in Text(name).tag(code) }
                    }
                }
                Picker("Volume step", selection: $shortcutStep) {
                    Text("1%").tag(0.01)
                    Text("5%").tag(0.05)
                    Text("10%").tag(0.1)
                }
            }
            if let status = shortcuts.status {
                Section { Label(status, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.red) }
            }
        }
        .formStyle(.grouped)
        .padding(.top, 8)
    }
}

private struct ApplicationSettingsPane: View {
    @ObservedObject private var preferences = ApplicationAudioPreferences.shared
    let outputDevices: [AudioOutputDevice]
    @State private var showingResetConfirmation = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Saved Applications").font(.title3.weight(.semibold))
                    Text("Preferences are restored whenever an app returns.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if !preferences.hiddenDevices.isEmpty {
                    Button("Show Hidden Devices") {
                        for uid in preferences.hiddenDevices { preferences.setDeviceHidden(false, uid: uid) }
                    }
                }
            }
            .padding(20)
            Divider()
            if preferences.entries.isEmpty {
                ContentUnavailableView(
                    "No Saved Applications",
                    systemImage: "slider.horizontal.3",
                    description: Text("Apps appear here after FreeFlow detects audio from them.")
                )
                .frame(maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(preferences.entries.keys.sorted(), id: \.self) { key in
                            SavedApplicationSettingsRow(identity: key, outputDevices: outputDevices)
                        }
                    }
                    .padding(16)
                }
            }
            Divider()
            HStack {
                Text("\(preferences.entries.count) saved").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("Reset All…", role: .destructive) { showingResetConfirmation = true }
            }
            .padding(.horizontal, 16).padding(.vertical, 10)
        }
        .confirmationDialog("Reset all app settings?", isPresented: $showingResetConfirmation) {
            Button("Reset Settings", role: .destructive) { preferences.reset() }
        } message: {
            Text("Apps return to full volume, unmuted, and System Default. Profiles and device organization are also cleared.")
        }
    }
}

struct SavedApplicationSettingsRow: View {
    let identity: String
    var outputDevices: [AudioOutputDevice] = []
    @ObservedObject private var preferences = ApplicationAudioPreferences.shared

    var body: some View {
        if let entry = preferences.entries[identity] {
            VStack(spacing: 12) {
                HStack(spacing: 10) {
                    Image(systemName: entry.isIgnored == true ? "speaker.slash.fill" : "app.fill")
                        .foregroundStyle(entry.isIgnored == true ? FreeFlowColor.secondaryText : Color.accentColor)
                        .frame(width: 28, height: 28)
                        .background(FreeFlowColor.subtleBackground, in: RoundedRectangle(cornerRadius: 7))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(entry.name ?? identity).font(.headline).lineLimit(1)
                        Text(routeDescription(entry.controls.routePreference))
                            .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer()
                    Toggle("Pinned", isOn: Binding(
                        get: { entry.isPinned == true },
                        set: { preferences.setPinned($0, for: identity) }
                    )).toggleStyle(.checkbox)
                    Menu {
                        Toggle("Ignore App", isOn: Binding(
                            get: { entry.isIgnored == true },
                            set: { preferences.setIgnored($0, for: identity) }
                        ))
                        Divider()
                        Button("Reset App", role: .destructive) { preferences.remove(identity) }
                    } label: { Image(systemName: "ellipsis.circle") }
                    .menuStyle(.borderlessButton).fixedSize()
                }

                HStack(spacing: 10) {
                    Button {
                        var controls = entry.controls
                        controls.isMuted.toggle()
                        preferences.edit(controls, for: identity)
                    } label: {
                        Image(systemName: entry.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                    }
                    .buttonStyle(.borderless)
                    Slider(value: Binding(get: { entry.controls.gain }, set: {
                        var controls = entry.controls
                        controls.gain = $0
                        preferences.edit(controls, for: identity)
                    }), in: 0...1)
                    Text("\(Int(entry.controls.gain * 100))%")
                        .font(.body.monospacedDigit()).frame(width: 42, alignment: .trailing)
                    Picker("Output", selection: Binding(
                        get: { entry.controls.routePreference },
                        set: { preference in
                            var controls = entry.controls
                            controls.routePreference = preference
                            preferences.edit(controls, for: identity)
                        }
                    )) {
                        Text("System Default").tag(AudioRoutePreference.systemDefault)
                        ForEach(outputDevices) { device in
                            Text(device.name).tag(AudioRoutePreference.device(uid: device.id))
                        }
                    }
                    .labelsHidden().frame(width: 170)
                }
            }
            .padding(14)
            .background(FreeFlowColor.cardBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: 10).stroke(FreeFlowColor.separator.opacity(0.45), lineWidth: 0.5) }
        }
    }

    private func routeDescription(_ preference: AudioRoutePreference) -> String {
        switch preference {
        case .systemDefault: return "Follows System Default"
        case let .device(uid): return outputDevices.first(where: { $0.id == uid })?.name ?? "Saved output unavailable"
        case let .devices(uids): return "\(uids.count) simultaneous outputs"
        }
    }
}
