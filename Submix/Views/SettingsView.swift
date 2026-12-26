import AppKit
@preconcurrency import IOBluetooth
import ServiceManagement
import SwiftUI

enum SettingsPage: String, CaseIterable, Identifiable {
    case general = "General", audio = "Audio", shortcuts = "Shortcuts", updates = "Updates", about = "About"
    var id: String { rawValue }
    var tabTitle: String { rawValue }
    var symbol: String {
        switch self {
        case .general: "gearshape"
        case .audio: "speaker.wave.2"
        case .shortcuts: "command"
        case .updates: "arrow.triangle.2.circlepath"
        case .about: "info.circle"
        }
    }
}

struct SettingsView: View {
    @AppStorage("appearanceTheme") private var theme = "dark"
    @StateObject private var discovery = AudioDiscoveryStore()
    @State private var page: SettingsPage
    private let showsTabs: Bool

    init(initialPage: SettingsPage = .general, showsTabs: Bool = true) {
        _page = State(initialValue: initialPage)
        self.showsTabs = showsTabs
    }

    @ViewBuilder private var pane: some View {
        switch page {
        case .general: GeneralSettingsPane()
        case .shortcuts: ShortcutSettingsPane()
        case .audio: AudioSettingsPane()
        case .updates: PermissionSettingsPane()
        case .about: AboutSettingsPane()
        }
    }

    var body: some View {
        Group {
            if showsTabs { tabs } else { pane.background(SubmixColor.panelBackground) }
        }
        .buttonStyle(SubmixHoverButtonStyle())
        .focusEffectDisabled()
        .navigationTitle("Submix Settings")
        .frame(width: 640, height: 700)
        .preferredColorScheme(theme == "system" ? nil : theme == "light" ? .light : .dark)
        .onAppear { discovery.start() }
        .onDisappear { discovery.stop() }
    }

    private var tabs: some View {
        VStack(spacing: 0) {
            HStack(spacing: 4) {
                ForEach(SettingsPage.allCases) { item in
                    Button { page = item } label: {
                        VStack(spacing: 5) {
                            Image(systemName: item.symbol).font(.system(size: 21))
                            Text(item.tabTitle).font(.system(size: 11))
                        }
                        .frame(width: 68, height: 56)
                        .foregroundStyle(page == item ? Color(red: 0.71, green: 0.77, blue: 1) : SubmixColor.secondaryText)
                        .background(page == item ? Color(red: 0.54, green: 0.65, blue: 1).opacity(0.09) : .clear, in: RoundedRectangle(cornerRadius: 8))
                        .contentShape(Rectangle())
                    }.buttonStyle(SubmixHoverButtonStyle())
                }
            }.padding(.vertical, 12)
            Rectangle().fill(SubmixColor.separator).frame(height: 1)
            pane.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .background(LinearGradient(colors: (theme == "light" || (theme == "system" && NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .aqua)) ? [Color.white, Color(white: 0.94)] : [Color(red: 0.173, green: 0.18, blue: 0.227), Color(red: 0.141, green: 0.149, blue: 0.192)], startPoint: .topLeading, endPoint: .bottomTrailing))
        .tint(Color(red: 0.54, green: 0.65, blue: 1))
    }

}

// MARK: - Shared settings components

struct SettingsSection<Content: View>: View {
    private let title: String?
    @ViewBuilder private let content: () -> Content

    init(_ title: String? = nil, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            if let title {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(SubmixColor.primaryText)
                    .padding(.horizontal, 4)
            }
            VStack(spacing: 0) { content() }
                .background(Color(red: 0.082, green: 0.09, blue: 0.133).opacity(0.21))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(SubmixColor.separator.opacity(0.7), lineWidth: 0.5)
                }
        }
    }
}

struct SettingsRow<Trailing: View>: View {
    private let title: String
    private let description: String?
    @ViewBuilder private let trailing: () -> Trailing

    init(_ title: String, description: String? = nil, @ViewBuilder trailing: @escaping () -> Trailing) {
        self.title = title
        self.description = description
        self.trailing = trailing
    }

    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(SubmixColor.primaryText)
                if let description, !description.isEmpty {
                    Text(description)
                        .font(.system(size: 11))
                        .foregroundStyle(SubmixColor.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 16)
            trailing()
        }
        .padding(12)
        .frame(minHeight: 52)
    }
}

extension SettingsRow where Trailing == EmptyView {
    init(_ title: String, description: String? = nil) {
        self.init(title, description: description) { EmptyView() }
    }
}

struct SettingsRowDivider: View {
    var body: some View { Divider().padding(.leading, 16) }
}

private struct SettingsPageScroll<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 16) { content }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.never)
    }
}

// MARK: - General

private struct GeneralSettingsPane: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var loginStatus = SMAppService.mainApp.status
    @State private var loginError: String?
    @AppStorage("showApplicationMeters") private var showMeters = true
    @AppStorage("appearanceTheme") private var theme = "dark"
    @AppStorage("popupDensity") private var density = "comfortable"
    @AppStorage("menuBarSymbol") private var menuSymbol = "submix"
    @State private var reset = false
    @ObservedObject private var preferences = ApplicationAudioPreferences.shared

    var body: some View {
        SettingsPageScroll {
            SettingsSection("General") {
                SettingsRow("Launch at Login", description: "Open Submix automatically when you log in to your Mac") {
                    Toggle("Launch Submix at login", isOn: Binding(get: { loginStatus == .enabled }, set: { updateLoginItem($0) }))
                        .toggleStyle(.switch)
                        .controlSize(.small)
                        .labelsHidden()
                }
                if let loginError {
                    SettingsRowDivider()
                    SettingsRow("Login Error", description: loginError) {
                        Image(systemName: "exclamationmark.triangle").foregroundStyle(.red)
                    }
                }
            }
            SettingsSection("Mixer") {
                SettingsRow("Show Application Meters", description: "Show a volume meter for each application in the mixer") {
                    Toggle("Show application meters", isOn: $showMeters)
                        .toggleStyle(.switch)
                        .controlSize(.small)
                        .labelsHidden()
                }
            }
            SettingsSection("Appearance") {
                SettingsRow("Theme") {
                    Picker("Theme", selection: $theme) {
                        Text("System").tag("system"); Text("Light").tag("light"); Text("Dark").tag("dark")
                    }.labelsHidden().frame(width: 160)
                }
                SettingsRowDivider()
                SettingsRow("Popup Size") {
                    Picker("Popup Size", selection: $density) {
                        Text("Compact").tag("compact"); Text("Comfortable").tag("comfortable"); Text("Spacious").tag("spacious")
                    }.labelsHidden().frame(width: 160)
                }
                SettingsRowDivider()
                SettingsRow("Menu Bar Icon") {
                    Picker("Menu Bar Icon", selection: $menuSymbol) {
                        Text("Submix").tag("submix"); Text("Waveform").tag("waveform"); Text("Speaker").tag("speaker.wave.2"); Text("Headphones").tag("headphones"); Text("Sliders").tag("slider.horizontal.3")
                    }.labelsHidden().frame(width: 160)
                }
            }
            SettingsSection("Data") {
                SettingsRow("Reset Saved Audio Settings", description: "Clear saved app controls, profiles, device organization, and software gains. Login and shortcuts stay unchanged.") {
                    Button("Reset", role: .destructive) { reset = true }
                        .buttonStyle(SubmixHoverButtonStyle())
                        .controlSize(.small)
                        .tint(.red)
                }
                if let message = preferences.statusMessage {
                    SettingsRowDivider()
                    SettingsRow("Status", description: message)
                }
            }
        }
        .onAppear { loginStatus = SMAppService.mainApp.status }
        .onChange(of: scenePhase) { _, phase in if phase == .active { loginStatus = SMAppService.mainApp.status } }
        .alert("Reset Saved Audio Settings?", isPresented: $reset) {
            Button("Cancel", role: .cancel) {}
            Button("Reset", role: .destructive) { preferences.reset() }
        } message: { Text("All apps return to full volume, unmuted, following System Default. Profiles, favorites, hidden devices, and software gains are cleared. Login and shortcuts remain unchanged.") }
    }

    private func updateLoginItem(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            loginError = nil
        } catch { loginError = error.localizedDescription }
        loginStatus = SMAppService.mainApp.status
    }
}

// MARK: - Profiles

private struct ShortcutSettingsPane: View {
    @ObservedObject private var shortcuts = GlobalAudioShortcuts.shared
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("mediaKeysEnabled") private var mediaKeys = false
    @ObservedObject private var media = SubmixMediaKeys.shared
    @AppStorage("shortcutVolumeStep") private var step = 0.05
    var body: some View {
        SettingsPageScroll {
            SettingsSection("Volume") {
                SettingsRow("Volume Step", description: "How much each keypress changes the volume") {
                    Picker("Volume Step", selection: $step) {
                        Text("1%").tag(0.01)
                        Text("2%").tag(0.02)
                        Text("5%").tag(0.05)
                        Text("10%").tag(0.1)
                        Text("15%").tag(0.15)
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .frame(width: 170)
                }
            }
            SettingsSection("Media Keys") {
                SettingsRow("Media Keys Control", description: "Use volume keys to control the active audio app.") {
                    Toggle("Media keys", isOn: $mediaKeys).labelsHidden().toggleStyle(.switch)
                        .onChange(of: mediaKeys) { _, _ in media.configure() }
                }
                if mediaKeys && !media.active {
                    SettingsRowDivider()
                    SettingsRow("Accessibility Access", description: "Allow Submix in Accessibility, then return here.") {
                        Button("Open Settings…") {
                            if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") { NSWorkspace.shared.open(url) }
                        }
                    }
                }
            }
            SettingsSection("Hotkeys") {
                ForEach(0..<4, id: \.self) { index in
                    if index > 0 { SettingsRowDivider() }
                    SettingsRow(GlobalAudioShortcuts.actions[index], description: index == 0 ? "Click Record, then press a key combination. Escape cancels." : nil) {
                        HStack {
                            ShortcutRecorder(action: index, label: shortcuts.label(for: index)).frame(width: 150, height: 28)
                            if shortcuts.codes[index] != UInt32.max {
                                Button { shortcuts.setKey(UInt32.max, action: index) } label: { Image(systemName: "xmark.circle.fill") }.frame(width: 20).accessibilityLabel("Clear shortcut")
                            } else {
                                Color.clear.frame(width: 20, height: 20)
                            }
                        }.frame(width: 178, alignment: .trailing)

                    }
                }
                if let status = shortcuts.status {
                    SettingsRowDivider()
                    SettingsRow("Shortcut Error", description: status) {
                        Image(systemName: "exclamationmark.circle.fill").foregroundStyle(.red)
                    }
                }
            }
            Text("App controls target the audible foreground app, then another app that produces audio.")
                .font(.system(size: 11))
                .foregroundStyle(SubmixColor.secondaryText)
                .padding(.horizontal, 4)
        }
        .onChange(of: scenePhase) { _, phase in if phase == .active { media.configure() } }
    }
}

// MARK: - Applications

private struct AudioSettingsPane: View {
    @AppStorage("automaticDevicePriority") private var automaticPriority = false
    @ObservedObject private var capture = CaptureStatus.shared
    var body: some View {
        SettingsPageScroll {
            SettingsSection("Devices") {
                SettingsRow("Automatic Device Selection", description: "Use the highest available speaker and microphone in your priority order. Reorder devices using Edit in the popup.") {
                    Toggle("Automatic device selection", isOn: $automaticPriority).toggleStyle(.switch).controlSize(.small).labelsHidden()
                }
            }
            SettingsSection("Permissions") {
                SettingsRow("System Audio", description: capture.message) {
                    Button("Open System Settings…") { SubmixSystemSettings.openAudioPermission() }.controlSize(.small)
                }
            }
        }
    }
}

// MARK: - Permissions & Updates

private struct PermissionSettingsPane: View {
    @ObservedObject private var capture = CaptureStatus.shared
    @StateObject private var updates = ReleaseUpdateChecker()
    var body: some View {
        SettingsPageScroll {
            SettingsSection("Software Updates") {
                SettingsRow("Check for Updates", description: "Checks GitHub only when requested. Installation is manual.") {
                    HStack(spacing: 8) {
                        if updates.isChecking { ProgressView().controlSize(.small) }
                        Button(updates.isChecking ? "Checking…" : "Check Now") { updates.check() }
                            .disabled(updates.isChecking)
                            .controlSize(.small)
                    }
                }
                if let message = updates.message {
                    SettingsRowDivider()
                    SettingsRow("Status", description: message) {
                        Label(message, systemImage: updateSymbol)
                            .labelStyle(.iconOnly)
                            .foregroundStyle(updates.state == .failed ? Color.red : .secondary)
                            .accessibilityLabel(message)
                    }
                }
                if let url = updates.releaseURL {
                    SettingsRowDivider()
                    SettingsRow("Release Notes", description: "Open the published release page") {
                        Link("View Update…", destination: url)
                            .controlSize(.small)
                    }
                }
            }
        }
    }
    private var permissionTitle: String { switch capture.state { case .verified: "Verified"; case .denied: "Access denied"; case .unverified: "Not yet verified" } }
    private var updateSymbol: String { switch updates.state { case .idle, .checking: "arrow.clockwise"; case .current: "checkmark.circle.fill"; case .available: "arrow.down.circle.fill"; case .failed: "exclamationmark.circle.fill"; case .unpublished: "info.circle" } }
}

// MARK: - About

private struct AboutSettingsPane: View {
    @State private var automation = false
    private let info = ApplicationInfo.from()
    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 20) {
                VStack(spacing: 6) {
                    Image("SubmixLogo").resizable().frame(width: 76, height: 76)
                    Text(info.name).font(.title.weight(.semibold))
                    Text("v\(info.version) (build \(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "—"))").foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .center)
                SettingsSection("Privacy") {
                    SettingsRow("Local Processing", description: "Audio is processed locally in transient buffers. Audio content is never recorded or sent to a server. Saved settings remain on this Mac.") {
                        Image(systemName: "checkmark.shield").foregroundStyle(.secondary)
                    }
                    SettingsRowDivider()
                    SettingsRow("Updates", description: "Checking for updates contacts GitHub only when you request it") {
                        Image(systemName: "info.circle").foregroundStyle(.secondary)
                    }
                }
                SettingsSection("Links") {
                    SettingsRow("Privacy Policy", description: "Read how Submix handles your data") {
                        Link(destination: URL(string: "https://github.com/tirthdhedhi/freeflow/blob/main/docs/PRIVACY.md")!) { Label("Open", systemImage: "doc.text") }.controlSize(.small)
                    }
                    SettingsRowDivider()
                    SettingsRow("Support", description: "Get help with Submix") {
                        Link(destination: URL(string: "https://github.com/tirthdhedhi/freeflow/blob/main/docs/SUPPORT.md")!) { Label("Open", systemImage: "lifepreserver") }.controlSize(.small)
                    }
                    SettingsRowDivider()
                    SettingsRow("Automation", description: "Use Submix URLs from Shortcuts or scripts") {
                        Button("Automation Help…") { automation = true }.controlSize(.small)
                    }
                }
            }.padding(20).frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.never)
        .sheet(isPresented: $automation) {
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

@MainActor
final class SubmixSettingsWindow {
    static let shared = SubmixSettingsWindow()
    private var window: NSWindow?
    func show() {
        if window == nil {
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 640, height: 700), styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
            window.title = "Submix Settings"
            window.contentView = NSHostingView(rootView: SettingsView())
            window.isReleasedWhenClosed = false
            window.center()
            self.window = window
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
}

/// Borderless pointer feedback shared by settings actions and tabs.
private struct SubmixHoverButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        HoverLabel(configuration: configuration)
    }
    private struct HoverLabel: View {
        let configuration: ButtonStyleConfiguration
        @State private var hovered = false
        var body: some View {
            configuration.label
                .padding(5)
                .contentShape(Rectangle())
                .background(Color.white.opacity(hovered ? 0.07 : 0), in: RoundedRectangle(cornerRadius: 8))
                .opacity(configuration.isPressed ? 0.7 : 1)
                .onHover { hovered = $0 }
                .animation(.easeOut(duration: 0.16), value: hovered)
                .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
        }
    }
}

private struct ShortcutRecorder: NSViewRepresentable {
    let action: Int
    let label: String
    func makeNSView(context: Context) -> RecorderButton { let view = RecorderButton(); view.actionIndex = action; return view }
    func updateNSView(_ view: RecorderButton, context: Context) {
        if !view.recording { view.title = label }
    }
    final class RecorderButton: NSButton {
        var actionIndex = 0
        var recording = false
        override var acceptsFirstResponder: Bool { true }
        init() { super.init(frame: .zero); isBordered = false; focusRingType = .none; target = self; action = #selector(beginRecording) }
        required init?(coder: NSCoder) { fatalError() }
        @objc func beginRecording() { recording = true; title = "Press shortcut…"; window?.makeFirstResponder(self) }
        override func keyDown(with event: NSEvent) {
            guard recording else { super.keyDown(with: event); return }
            if event.keyCode != 53 { GlobalAudioShortcuts.shared.record(event, action: actionIndex) }
            recording = false
            title = GlobalAudioShortcuts.shared.label(for: actionIndex)
        }
        override func performKeyEquivalent(with event: NSEvent) -> Bool {
            guard recording else { return super.performKeyEquivalent(with: event) }
            keyDown(with: event); return true
        }
        override func resignFirstResponder() -> Bool { recording = false; title = GlobalAudioShortcuts.shared.label(for: actionIndex); return super.resignFirstResponder() }
    }
}

private struct BluetoothSettingsSection: View {
    @State private var connecting = false
    @State private var devices: [IOBluetoothDevice] = []
    @State private var message: String?
    @State private var page = 0
    var body: some View {
        SettingsSection("Paired Bluetooth Devices") {
            ForEach(Array(devices.dropFirst(page * 3).prefix(3)), id: \.addressString) { device in
                SettingsRow(device.name ?? "Bluetooth device", description: device.isConnected() ? "Connected" : "Disconnected") {
                    Button(device.isConnected() ? "Disconnect" : "Connect") {
                        connecting = true
                        let request = BluetoothConnectionRequest(device: device, disconnect: device.isConnected())
                        Task {
                            let status = await Task.detached { request.run() }.value
                            message = status == kIOReturnSuccess ? "Connection updated" : "Connection failed (\(status)). Check Bluetooth settings."
                            connecting = false
                            refresh()
                        }
                    }.disabled(connecting)
                }
            }
            if devices.isEmpty { SettingsRow("No paired devices", description: "Pair audio devices in macOS Bluetooth settings first.") }
            SettingsRow("Bluetooth", description: message) {
                HStack {
                    if devices.count > 3 {
                        Button("Previous") { page = max(0, page - 1) }.disabled(page == 0)
                        Button("Next") { page += 1 }.disabled((page + 1) * 3 >= devices.count)
                    }
                    Button("Refresh", action: refresh)
                }
            }
        }.onAppear(perform: refresh)
    }
    private func refresh() {
        devices = (IOBluetoothDevice.pairedDevices() as? [IOBluetoothDevice] ?? []).filter { ($0.classOfDevice & 0x1f00) == 0x0400 }
    }
}

final class BluetoothConnectionRequest: @unchecked Sendable {
    let device: IOBluetoothDevice
    let disconnect: Bool
    init(device: IOBluetoothDevice, disconnect: Bool) { self.device = device; self.disconnect = disconnect }
    func run() -> IOReturn { disconnect ? device.closeConnection() : device.openConnection() }
}

struct BluetoothQuickControl: View {
    @State private var devices: [IOBluetoothDevice] = []
    @State private var busy = false
    @State private var hovered = false
    let report: (String) -> Void
    var body: some View {
        Menu {
            if devices.isEmpty { Text("No paired audio devices") }
            ForEach(Array(devices.prefix(8)), id: \.addressString) { device in
                Button("\(device.isConnected() ? "Disconnect" : "Connect") \(device.name ?? "Device")") {
                    busy = true
                    let request = BluetoothConnectionRequest(device: device, disconnect: device.isConnected())
                    Task {
                        let status = await Task.detached { request.run() }.value
                        busy = false
                        report(status == kIOReturnSuccess ? "Bluetooth connection updated" : "Bluetooth connection failed (\(status))")
                        refresh()
                    }
                }.disabled(busy)
            }
            Button("Refresh", action: refresh)
        } label: {
            HStack(spacing: 6) {
                Image(nsImage: bluetoothMenuImage()).resizable().scaledToFit().frame(width: 10, height: 17)
                Text("Paired Devices…").font(.system(size: 11))
            }.padding(6).contentShape(Rectangle())
                .background(Color.white.opacity(hovered ? 0.09 : 0), in: RoundedRectangle(cornerRadius: 6))
        }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
            .accessibilityLabel("Paired Bluetooth audio devices")
            .help("Connect paired Bluetooth audio devices")
            .onHover { hovered = $0 }
            .animation(.easeOut(duration: 0.15), value: hovered)
    }
    private func refresh() {
        devices = (IOBluetoothDevice.pairedDevices() as? [IOBluetoothDevice] ?? []).filter { ($0.classOfDevice & 0x1f00) == 0x0400 }
    }
}

@MainActor
private func bluetoothMenuImage() -> NSImage {
    let image = NSImage(size: NSSize(width: 12, height: 18), flipped: false) { rect in
        let path = NSBezierPath()
        path.lineWidth = 1.5
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        path.move(to: NSPoint(x: 6, y: 17))
        path.line(to: NSPoint(x: 6, y: 1))
        path.line(to: NSPoint(x: 11, y: 5))
        path.line(to: NSPoint(x: 1, y: 13))
        path.move(to: NSPoint(x: 1, y: 5))
        path.line(to: NSPoint(x: 11, y: 13))
        path.line(to: NSPoint(x: 6, y: 17))
        NSColor.labelColor.setStroke()
        path.stroke()
        return true
    }
    image.isTemplate = true
    return image
}
