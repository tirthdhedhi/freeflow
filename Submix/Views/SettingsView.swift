import AppKit
import ServiceManagement
import SwiftUI

enum SettingsPage: String, CaseIterable, Identifiable {
    case general = "General", applications = "Applications", profiles = "Profiles", shortcuts = "Shortcuts"
    case devices = "Devices", permissions = "Permissions & Updates", about = "About"
    var id: String { rawValue }
    var symbol: String {
        switch self {
        case .general: "gearshape"
        case .applications: "square.grid.2x2"
        case .profiles: "square.3.layers.3d"
        case .shortcuts: "keyboard"
        case .devices: "headphones"
        case .permissions: "checkmark.shield"
        case .about: "info.circle"
        }
    }
}

struct SettingsView: View {
    @StateObject private var discovery = AudioDiscoveryStore()
    @State private var page: SettingsPage? = .general

    init(initialPage: SettingsPage = .general) { _page = State(initialValue: initialPage) }

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 5) {
                ForEach(SettingsPage.allCases) { item in
                    Button { page = item } label: {
                        Label(item.rawValue, systemImage: item.symbol)
                            .font(.callout).frame(maxWidth: .infinity, minHeight: 30, alignment: .leading)
                            .padding(.horizontal, 10).padding(.vertical, 3)
                            .foregroundStyle(page == item ? Color.white : SubmixColor.primaryText)
                            .background(page == item ? Color.blue : Color.clear, in: RoundedRectangle(cornerRadius: 6))
                    }.buttonStyle(.plain).accessibilityValue(page == item ? "Selected" : "")
                }
                Spacer()
            }.padding(12).frame(width: 185).frame(maxHeight: .infinity)
                .background(SubmixColor.cardBackground.opacity(0.55))
            Divider()

            VStack(alignment: .leading, spacing: 0) {
                Label((page ?? .general).rawValue, systemImage: (page ?? .general).symbol)
                    .font(.title2.weight(.semibold)).padding(24)
                Group {
                    switch page ?? .general {
                    case .general: GeneralSettingsPane()
                    case .applications: ApplicationSettingsPane(outputDevices: discovery.snapshot.outputDevices)
                    case .profiles: ProfileSettingsPane()
                    case .shortcuts: ShortcutSettingsPane()
                    case .devices: DeviceSettingsPane(devices: discovery.snapshot.outputDevices)
                    case .permissions: PermissionSettingsPane()
                    case .about: AboutSettingsPane()
                    }
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .background(SubmixColor.panelBackground)
        }
        .tint(.blue)
        .navigationTitle("Submix Settings")
        .frame(minWidth: 760, idealWidth: 840, minHeight: 560, idealHeight: 650)
        .onAppear { discovery.start() }
        .onDisappear { discovery.stop() }
    }
}

private struct GeneralSettingsPane: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var loginStatus = SMAppService.mainApp.status
    @State private var loginError: String?
    @AppStorage("showApplicationMeters") private var showMeters = true
    @State private var reset = false
    @ObservedObject private var preferences = ApplicationAudioPreferences.shared

    var body: some View {
        Form {
            Section("Launch") {
                VStack(alignment: .leading, spacing: 12) {
                Toggle("Launch Submix at login", isOn: Binding(get: { loginStatus == .enabled }, set: { updateLoginItem($0) }))
                Text("Open Submix automatically when you log in to your Mac.").font(.caption).foregroundStyle(.secondary)
                Divider()
                Label(loginDescription, systemImage: loginStatus == .enabled ? "checkmark.circle.fill" : "info.circle")
                    .foregroundStyle(loginStatus == .enabled ? Color.green : Color.secondary)
                Text("If macOS requires approval, allow Submix in Login Items.").font(.caption).foregroundStyle(.secondary)
                Button("Open Login Items Settings…") { SMAppService.openSystemSettingsLoginItems() }
                if let loginError { Label(loginError, systemImage: "exclamationmark.triangle").foregroundStyle(.red) }
                }
            }
            Section("Mixer") { Toggle("Show application meters", isOn: $showMeters) }
            Section("Menu Bar") {
                Text("If Submix is missing from the menu bar, enable it under Allow in the Menu Bar in macOS Settings.").font(.caption).foregroundStyle(.secondary)
                Button("Open Menu Bar Settings…") {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.ControlCenter-Settings.extension") { NSWorkspace.shared.open(url) }
                }
            }
            Section {
                VStack(alignment: .leading, spacing: 10) {
                Button("Reset Saved Audio Settings…", role: .destructive) { reset = true }
                Text("Clear saved app controls, profiles, device organization, and software gains. Login and shortcuts stay unchanged.")
                    .font(.caption).foregroundStyle(.secondary)
                if let message = preferences.statusMessage { Text(message).foregroundStyle(.orange) }
                }
            }
        }.formStyle(.grouped)
        .onAppear { loginStatus = SMAppService.mainApp.status }
        .onChange(of: scenePhase) { _, phase in if phase == .active { loginStatus = SMAppService.mainApp.status } }
        .alert("Reset Saved Audio Settings?", isPresented: $reset) {
            Button("Cancel", role: .cancel) {}
            Button("Reset", role: .destructive) { preferences.reset() }
        } message: { Text("All apps return to full volume, unmuted, following System Default. Profiles, favorites, hidden devices, and software gains are cleared. Login and shortcuts remain unchanged.") }
    }

    private var loginDescription: String {
        switch loginStatus {
        case .enabled: "Login item: Enabled"
        case .requiresApproval: "Login item: Approval required"
        case .notRegistered: "Login item: Disabled"
        case .notFound: "Login item: App could not be found"
        @unknown default: "Login item: Status unavailable"
        }
    }
    private func updateLoginItem(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            loginError = nil
        } catch { loginError = error.localizedDescription }
        loginStatus = SMAppService.mainApp.status
    }
}

private struct ProfileSettingsPane: View {
    @ObservedObject private var preferences = ApplicationAudioPreferences.shared
    @State private var name = ""
    @State private var deleting: String?
    @State private var overwriting: String?
    var body: some View {
        Form {
            Section {
                Text("Save and apply audio setups for different contexts.").foregroundStyle(.secondary)
                HStack {
                    TextField("e.g. Work, Home, Focus", text: $name).textFieldStyle(.roundedBorder)
                    Button("Save Current") {
                        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                        if preferences.profiles[trimmed] != nil { overwriting = trimmed }
                        else { preferences.saveProfile(named: trimmed); name = "" }
                    }.disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                Text("Profiles include per-app volume, mute, routing, and pin/ignore settings. They do not change the system output or device gains.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Saved Profiles") {
                if preferences.profiles.isEmpty { Text("No profiles saved yet.").foregroundStyle(.secondary) }
                ForEach(preferences.profiles.keys.sorted(), id: \.self) { profile in
                    HStack {
                        Label(profile, systemImage: "briefcase")
                        if preferences.activeProfileName == profile { Image(systemName: "checkmark.circle.fill").foregroundStyle(.green).accessibilityLabel("Active profile") }
                        Spacer()
                        Button("Apply") { preferences.applyProfile(named: profile) }
                        Button { deleting = profile } label: { Image(systemName: "trash") }
                            .foregroundStyle(.red).accessibilityLabel("Delete profile \(profile)")
                    }
                }
            }
        }.formStyle(.grouped)
        .alert("Delete Profile?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } })) {
            Button("Cancel", role: .cancel) { deleting = nil }
            Button("Delete", role: .destructive) { if let deleting { preferences.deleteProfile(named: deleting) }; deleting = nil }
        } message: { Text("Delete “\(deleting ?? "")”? This cannot be undone.") }
        .alert("Replace Profile?", isPresented: Binding(get: { overwriting != nil }, set: { if !$0 { overwriting = nil } })) {
            Button("Cancel", role: .cancel) { overwriting = nil }
            Button("Replace") { if let overwriting { preferences.saveProfile(named: overwriting) }; overwriting = nil; name = "" }
        } message: { Text("Replace the saved settings in “\(overwriting ?? "")” with your current setup?") }
    }
}

private struct ShortcutSettingsPane: View {
    @ObservedObject private var shortcuts = GlobalAudioShortcuts.shared
    @AppStorage("shortcutVolumeStep") private var step = 0.05
    var body: some View {
        Form {
            Section {
                Text("Configure global keyboard shortcuts. Hold Control + Option with your chosen key.")
                    .foregroundStyle(.secondary)
                ForEach(0..<4, id: \.self) { index in
                    Picker(GlobalAudioShortcuts.actions[index], selection: Binding(get: { shortcuts.codes[index] }, set: { shortcuts.setKey($0, action: index) })) {
                        ForEach(GlobalAudioShortcuts.keys, id: \.1) { name, key in Text(name).tag(key) }
                    }
                }
                if let status = shortcuts.status { Label(status, systemImage: "exclamationmark.circle.fill").foregroundStyle(.red) }
            }
            Section {
                Picker("Volume Step", selection: $step) { Text("1%").tag(0.01); Text("5%").tag(0.05); Text("10%").tag(0.1) }
                    .pickerStyle(.segmented)
                Text("Choose Disabled to release a shortcut. App controls target the audible foreground app, then another producing app.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }.formStyle(.grouped)
    }
}

private struct ApplicationSettingsPane: View {
    @ObservedObject private var preferences = ApplicationAudioPreferences.shared
    let outputDevices: [AudioOutputDevice]
    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                Text("Manage per-application audio settings.").foregroundStyle(.secondary)
                if preferences.entries.isEmpty {
                    ContentUnavailableView("No Saved Applications", systemImage: "square.grid.2x2", description: Text("Apps appear after Submix discovers their audio."))
                }
                ForEach(preferences.entries.keys.sorted(), id: \.self) { SavedApplicationSettingsRow(identity: $0, outputDevices: outputDevices) }
                Text("\(preferences.entries.count) saved applications").font(.caption).foregroundStyle(.secondary)
            }.padding(.horizontal, 24).padding(.bottom, 24)
        }
    }
}

struct SavedApplicationSettingsRow: View {
    let identity: String
    var outputDevices: [AudioOutputDevice] = []
    @ObservedObject private var preferences = ApplicationAudioPreferences.shared
    @State private var resetting = false
    var body: some View {
        if let entry = preferences.entries[identity] {
            VStack(spacing: 14) {
                HStack(spacing: 10) {
                    SubmixAppIcon(path: entry.applicationPath, size: 36)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(entry.name ?? identity).font(.headline).lineLimit(1)
                        Text(entry.isIgnored == true ? "Ignored — normal macOS audio" : "Saved controls").font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button { preferences.setPinned(entry.isPinned != true, for: identity) } label: {
                        Image(systemName: entry.isPinned == true ? "pin.fill" : "pin")
                    }.buttonStyle(.borderless).foregroundStyle(entry.isPinned == true ? Color.accentColor : .secondary)
                        .accessibilityLabel(entry.isPinned == true ? "Unpin app" : "Pin app")
                    Menu {
                        Button(entry.isIgnored == true ? "Manage App" : "Ignore App") { preferences.setIgnored(entry.isIgnored != true, for: identity) }
                        Divider()
                        Button("Reset App…", role: .destructive) { resetting = true }
                    } label: { Text(entry.isIgnored == true ? "Ignored" : "Manage") }
                }
                HStack {
                    Button {
                        var value = entry.controls; value.isMuted.toggle(); preferences.edit(value, for: identity)
                    } label: { Image(systemName: entry.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill") }
                        .accessibilityLabel(entry.isMuted ? "Unmute app" : "Mute app")
                    Slider(value: Binding(get: { entry.controls.gain }, set: { value in
                        var controls = entry.controls; controls.gain = value; preferences.edit(controls, for: identity)
                    }), in: 0...1).accessibilityLabel("Saved volume for \(entry.name ?? identity)")
                    Text("\(Int(entry.controls.gain * 100))%").monospacedDigit().frame(width: 40, alignment: .trailing)
                }.disabled(entry.isIgnored == true)
                HStack {
                    Text("Route:").foregroundStyle(.secondary)
                    AudioRouteControl(name: entry.name ?? "App", preference: entry.controls.routePreference, devices: outputDevices) { preference in
                        var controls = entry.controls; controls.routePreference = preference; preferences.edit(controls, for: identity)
                    }.disabled(entry.isIgnored == true)
                }
            }.padding(16).freeFlowCard()
            .alert("Reset App Settings?", isPresented: $resetting) {
                Button("Cancel", role: .cancel) {}
                Button("Reset", role: .destructive) { preferences.remove(identity) }
            } message: { Text("Return this app to full volume, unmuted, following System Default. Pin and ignore settings are also cleared.") }
        }
    }
}

struct DeviceSettingsPane: View {
    @ObservedObject private var preferences = ApplicationAudioPreferences.shared
    let devices: [AudioOutputDevice]
    @State private var showingHidden = false
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Organize your devices and control output volume.").foregroundStyle(.secondary)
                ForEach(visibleDevices) { AudioDeviceRow(device: $0, detailed: true).padding(14).freeFlowCard() }
                if visibleDevices.isEmpty { Text("No visible output devices.").foregroundStyle(.secondary) }
                Button { showingHidden = true } label: { Label("Hidden Devices…", systemImage: "eye.slash") }
                Label("Favorites organize this list. They do not change the macOS default or routing priority.", systemImage: "info.circle")
                    .font(.caption).foregroundStyle(.secondary)
            }.padding(.horizontal, 24).padding(.bottom, 24)
        }
        .sheet(isPresented: $showingHidden) {
            VStack(alignment: .leading, spacing: 16) {
                Text("Hidden Devices").font(.title2.weight(.semibold))
                if preferences.hiddenDevices.isEmpty { Text("No hidden devices.").foregroundStyle(.secondary) }
                ForEach(preferences.hiddenDevices.sorted(), id: \.self) { uid in
                    HStack {
                        Text(devices.first { $0.id == uid }?.name ?? "Disconnected saved device").lineLimit(2)
                        Spacer()
                        Button("Restore") { preferences.setDeviceHidden(false, uid: uid) }
                    }
                }
                HStack { Spacer(); Button("Done") { showingHidden = false }.keyboardShortcut(.defaultAction) }
            }.padding(24).frame(width: 420)
        }
    }
    private var visibleDevices: [AudioOutputDevice] {
        devices.filter { !preferences.hiddenDevices.contains($0.id) }.sorted {
            let a = preferences.favoriteDevices.contains($0.id), b = preferences.favoriteDevices.contains($1.id)
            return a != b ? a : $0.name.localizedStandardCompare($1.name) == .orderedAscending
        }
    }
}

private struct PermissionSettingsPane: View {
    @ObservedObject private var capture = CaptureStatus.shared
    @StateObject private var updates = ReleaseUpdateChecker()
    var body: some View {
        Form {
            Section("System Permission") {
                Label(permissionTitle, systemImage: capture.state == .verified ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                    .foregroundStyle(permissionColor).font(.headline)
                Text(capture.message).font(.caption).foregroundStyle(.secondary)
                Button("Open System Settings…") { SubmixSystemSettings.openAudioPermission() }
            }
            Section("Updates") {
                Text("Check for a newer published release of Submix.").foregroundStyle(.secondary)
                Button(updates.isChecking ? "Checking…" : "Check for Updates") { updates.check() }.disabled(updates.isChecking)
                if updates.isChecking { ProgressView().controlSize(.small) }
                if let message = updates.message {
                    Label(message, systemImage: updateSymbol).foregroundStyle(updates.state == .failed ? Color.red : .secondary)
                }
                if let url = updates.releaseURL { Link("View Update…", destination: url) }
                Text("Checks GitHub only when requested. Installation is manual.").font(.caption).foregroundStyle(.secondary)
            }
        }.formStyle(.grouped)
    }
    private var permissionTitle: String { switch capture.state { case .verified: "Verified"; case .denied: "Access denied"; case .unverified: "Not yet verified" } }
    private var permissionColor: Color { switch capture.state { case .verified: .green; case .denied: .red; case .unverified: .orange } }
    private var updateSymbol: String { switch updates.state { case .idle, .checking: "arrow.clockwise"; case .current: "checkmark.circle.fill"; case .available: "arrow.down.circle.fill"; case .failed: "exclamationmark.circle.fill"; case .unpublished: "info.circle" } }
}

private struct AboutSettingsPane: View {
    @State private var automation = false
    private let info = ApplicationInfo.from()
    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 76, height: 76)
                Text(info.name).font(.title.weight(.semibold))
                Text("v\(info.version) (build \(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "—"))").foregroundStyle(.secondary)
                VStack(alignment: .leading, spacing: 12) {
                    Label("Privacy", systemImage: "checkmark.shield").font(.headline)
                    Text("Audio is processed locally in transient buffers. Audio content is never recorded or sent to a server. Saved settings remain on this Mac.")
                    Text("Checking for updates contacts GitHub only when you request it.").font(.caption).foregroundStyle(.secondary)
                }.padding(16).freeFlowCard()
                VStack(alignment: .leading, spacing: 14) {
                    Link(destination: URL(string: "https://github.com/tirthdhedhi/freeflow/blob/main/docs/PRIVACY.md")!) { Label("Privacy", systemImage: "doc.text") }
                    Link(destination: URL(string: "https://github.com/tirthdhedhi/freeflow/blob/main/docs/SUPPORT.md")!) { Label("Support", systemImage: "lifepreserver") }
                    Button { automation = true } label: { Label("Automation Help…", systemImage: "bolt") }
                }.frame(maxWidth: .infinity, alignment: .leading).padding(16).freeFlowCard()
            }.padding(.horizontal, 24).padding(.bottom, 24)
        }.sheet(isPresented: $automation) {
            VStack(alignment: .leading, spacing: 16) {
                Label("Automation Help", systemImage: "bolt").font(.title2.weight(.semibold))
                Text("Use Submix URLs from Shortcuts or scripts. Replace the app bundle identifier and URL-encode names and device UIDs.")
                ForEach(["submix://volume?app=com.spotify.client&value=0.5", "submix://mute?app=com.spotify.client&value=true", "submix://route?app=com.spotify.client&value=default", "submix://profile?value=Work"], id: \.self) { Text($0).font(.system(.caption, design: .monospaced)).textSelection(.enabled) }
                Text("Commands change local saved controls, including for inactive apps. Profiles must already exist.").font(.caption).foregroundStyle(.secondary)
                HStack { Spacer(); Button("Done") { automation = false }.keyboardShortcut(.defaultAction) }
            }.padding(24).frame(width: 540)
        }
    }
}
