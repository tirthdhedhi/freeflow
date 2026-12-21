import SwiftUI
import ServiceManagement

struct SettingsView: View {
    @ObservedObject private var captureStatus = CaptureStatus.shared
    @StateObject private var updates = ReleaseUpdateChecker()
    @StateObject private var discovery = AudioDiscoveryStore()
    @ObservedObject private var shortcuts = GlobalAudioShortcuts.shared
    @AppStorage("shortcutVolumeStep") private var shortcutStep = 0.05
    @ObservedObject private var preferences = ApplicationAudioPreferences.shared
    @State private var profileName = ""
    @State private var loginStatus = SMAppService.mainApp.status
    @State private var loginError: String?
    @State private var showingResetConfirmation = false
    private let applicationInfo = ApplicationInfo.from()

    var body: some View {
        ScrollView { VStack(spacing: 18) {
            Image(systemName: "waveform.circle.fill")
                .font(.system(size: 48))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(.tint)

            VStack(spacing: 4) {
                Text(applicationInfo.name)
                    .font(.title2.weight(.semibold))
                Text("Version \(applicationInfo.version)")
                    .foregroundStyle(.secondary)
            }

            Text("Volume, mute, and output choices are saved automatically for each app and restored when it returns. Settings stay on this Mac.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if let message = preferences.statusMessage {
                Text(message).foregroundStyle(.secondary)
            }
            Toggle("Launch at login", isOn: Binding(
                get: { loginStatus == .enabled },
                set: { enabled in
                    do {
                        if enabled { try SMAppService.mainApp.register() }
                        else { try SMAppService.mainApp.unregister() }
                        loginError = nil
                    } catch { loginError = error.localizedDescription }
                    loginStatus = SMAppService.mainApp.status
                }
            ))
            if loginStatus == .requiresApproval {
                Button("Approve in Login Items…") { SMAppService.openSystemSettingsLoginItems() }
            }
            if let loginError { Text(loginError).foregroundStyle(.red) }
            Text(captureStatus.message).font(.caption)
            Button("System Audio Permission Settings…") {
                if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
                    NSWorkspace.shared.open(url)
                }
            }
            Button(updates.isChecking ? "Checking…" : "Check for Updates") { updates.check() }
                .disabled(updates.isChecking)
            Text("Checks GitHub only when requested. Installation is manual.").font(.caption)
            if let message = updates.message { Text(message) }
            if let url = updates.releaseURL { Link("View Release", destination: url) }
            Divider()
            Text("Global Shortcuts").font(.headline)
            Text("Hold Control + Option with your chosen key. Shortcuts target the audible foreground app, then the first audible app.")
                .font(.caption)
            ForEach(0..<4, id: \.self) { index in
                Picker(GlobalAudioShortcuts.actions[index], selection: Binding(get: { shortcuts.codes[index] }, set: { shortcuts.setKey($0, action: index) })) {
                    ForEach(GlobalAudioShortcuts.keys, id: \.1) { name, code in Text(name).tag(code) }
                }
            }
            Picker("Volume step", selection: $shortcutStep) {
                Text("1%").tag(0.01); Text("5%").tag(0.05); Text("10%").tag(0.1)
            }
            if let status = shortcuts.status { Text(status).foregroundStyle(.red) }
            Text("Profiles").font(.headline)
            HStack {
                TextField("Profile name", text: $profileName)
                Button("Save Current") { preferences.saveProfile(named: profileName); profileName = "" }
                    .disabled(profileName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            ForEach(preferences.profiles.keys.sorted(), id: \.self) { name in
                HStack {
                    Text(name)
                    Spacer()
                    Button("Apply") { preferences.applyProfile(named: name) }
                    Button("Delete", role: .destructive) { preferences.deleteProfile(named: name) }
                }
            }
            if !preferences.hiddenDevices.isEmpty {
                Button("Show All Hidden Devices") {
                    for uid in preferences.hiddenDevices { preferences.setDeviceHidden(false, uid: uid) }
                }
            }
            Text("Saved Applications").font(.headline)
            ForEach(preferences.entries.keys.sorted(), id: \.self) { key in
                SavedApplicationSettingsRow(identity: key, outputDevices: discovery.snapshot.outputDevices)
            }
            Button("Reset Saved Audio Settings…") { showingResetConfirmation = true }
                .confirmationDialog("Reset all app settings?", isPresented: $showingResetConfirmation) {
                    Button("Reset Settings", role: .destructive) { preferences.reset() }
                } message: {
                    Text("All apps will return to full volume, unmuted, following System Default. Profiles, device organization, and software output gains will be cleared. Current controls also change; login and shortcut choices stay unchanged.")
                }
        }
        }
        .padding(32)
        .frame(width: 520, height: 620)
        .onAppear { loginStatus = SMAppService.mainApp.status; discovery.start() }
        .onDisappear { discovery.stop() }
    }
}


struct SavedApplicationSettingsRow: View {
    let identity: String
    var outputDevices: [AudioOutputDevice] = []
    @ObservedObject private var preferences = ApplicationAudioPreferences.shared

    var body: some View {
        if let entry = preferences.entries[identity] {
            VStack(alignment: .leading) {
                Text(entry.name ?? identity).font(.headline)
                HStack {
                    Toggle("Pinned", isOn: Binding(get: { entry.isPinned == true }, set: { preferences.setPinned($0, for: identity) }))
                    Toggle("Ignored", isOn: Binding(get: { entry.isIgnored == true }, set: { preferences.setIgnored($0, for: identity) }))
                    Button("Reset App") { preferences.remove(identity) }
                }
                Slider(value: Binding(get: { entry.controls.gain }, set: {
                    var controls = entry.controls
                    controls.gain = $0
                    preferences.edit(controls, for: identity)
                }), in: 0...1).accessibilityLabel("Volume for \(entry.name ?? identity)")
                Toggle("Muted", isOn: Binding(get: { entry.isMuted }, set: {
                    var controls = entry.controls
                    controls.isMuted = $0
                    preferences.edit(controls, for: identity)
                }))
                Text(entry.preferredDeviceUID.map { "Preferred output: \($0)" } ?? "Follows System Default")
                    .font(.caption).textSelection(.enabled)
                Menu("Choose Output") {
                    Button("System Default") {
                        var controls = entry.controls
                        controls.routePreference = .systemDefault
                        preferences.edit(controls, for: identity)
                    }
                    ForEach(outputDevices) { device in
                        Button(device.name) {
                            var controls = entry.controls
                            controls.routePreference = .device(uid: device.id)
                            preferences.edit(controls, for: identity)
                        }
                    }
                }
                Button("Follow System Default") {
                    var controls = entry.controls
                    controls.routePreference = .systemDefault
                    preferences.edit(controls, for: identity)
                }
            }.padding().background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
        }
    }
}
