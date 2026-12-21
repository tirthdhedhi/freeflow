import AppKit
import SwiftUI

struct MenuBarContentView: View {
    @ObservedObject private var preferences = ApplicationAudioPreferences.shared
    @State private var showDevices = false
    @State private var configureIdentity: String?
    private let applicationInfo = ApplicationInfo.from()
    @ObservedObject var discoveryStore: AudioDiscoveryStore
    @ObservedObject var captureStore: AudioCaptureStore

    var body: some View {
        VStack(spacing: 0) {
            header.padding(.horizontal, FreeFlowSpacing.outer).padding(.top, 14).padding(.bottom, 10)
            discoveryStatus.padding(.horizontal, FreeFlowSpacing.outer).padding(.bottom, 10)
            Divider()
            profileSelector.padding(.horizontal, FreeFlowSpacing.outer).padding(.vertical, 10)
            ScrollView(.vertical) {
                VStack(spacing: FreeFlowSpacing.section) {
                    activeApplicationsSection
                    if !inactivePinnedIdentities.isEmpty {
                        FreeFlowSection(title: "Pinned", count: inactivePinnedIdentities.count) {
                            ForEach(inactivePinnedIdentities, id: \.self) { identity in
                                if let entry = preferences.entries[identity] {
                                    HStack(spacing: 10) {
                                        FreeFlowAppIcon(path: entry.applicationPath, size: 30)
                                        VStack(alignment: .leading, spacing: 3) {
                                            Label(entry.name ?? identity, systemImage: "pin.fill").font(.headline)
                                            Text("Ready when app opens").font(.caption).foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                        Button("Configure…") { configureIdentity = identity }
                                    }.padding(12).freeFlowCard()
                                }
                            }
                        }
                    }
                    outputDevicesSection
                }
                .padding(FreeFlowSpacing.outer)
            }
            .scrollBounceBehavior(.basedOnSize)
            Divider()
            footer.padding(.horizontal, FreeFlowSpacing.outer).padding(.vertical, 10)
        }
        .tint(.blue)
        .frame(width: FreeFlowPanelMetrics.width)
        .frame(maxHeight: .infinity)
        .background(FreeFlowColor.panelBackground)
        .sheet(isPresented: $showDevices) {
            VStack(alignment: .leading) {
                HStack { Text("Output Devices").font(.title2.weight(.semibold)); Spacer(); Button("Done") { showDevices = false }.keyboardShortcut(.cancelAction) }.padding(20)
                DeviceSettingsPane(devices: discoveryStore.snapshot.outputDevices)
            }.frame(width: 580, height: 620)
        }
        .sheet(isPresented: Binding(get: { configureIdentity != nil }, set: { if !$0 { configureIdentity = nil } })) {
            VStack {
                if let identity = configureIdentity { SavedApplicationSettingsRow(identity: identity, outputDevices: discoveryStore.snapshot.outputDevices) }
                HStack { Spacer(); Button("Done") { configureIdentity = nil }.keyboardShortcut(.defaultAction) }
            }.padding(24).frame(width: 470)
        }
        .task {
            captureStore.reconcile(snapshot: discoveryStore.snapshot)
        }
        .onChange(of: discoveryStore.snapshot) { _, snapshot in
            captureStore.reconcile(snapshot: snapshot)
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Image(systemName: "waveform.circle.fill")
                .font(.system(size: 28))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(Color.accentColor)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(applicationInfo.name)
                    .font(FreeFlowTypography.applicationTitle)
                    .foregroundStyle(FreeFlowColor.primaryText)
                Text("Your audio. Your freedom.")
                    .font(FreeFlowTypography.secondary)
                    .foregroundStyle(FreeFlowColor.secondaryText)
            }
            Spacer()
            Text("v\(applicationInfo.version)")
                .font(FreeFlowTypography.secondary.monospacedDigit())
                .foregroundStyle(FreeFlowColor.tertiaryText)
                .accessibilityLabel("Version \(applicationInfo.version)")
        }
    }

    private var inactivePinnedIdentities: [String] {
        let active = Set(discoveryStore.snapshot.activeProcesses.compactMap(ApplicationAudioPreferences.identity(for:)))
        return preferences.entries.keys.filter {
            preferences.entries[$0]?.isPinned == true && !active.contains($0)
        }.sorted()
    }

    private var discoveryStatus: some View {
        HStack(spacing: FreeFlowSpacing.row) {
            statusIndicator
            Text(statusTitle)
                .font(FreeFlowTypography.primaryRow)
                .foregroundStyle(statusColor)
                .lineLimit(2)
            Spacer()
            Button { discoveryStore.refresh() } label: {
                Label("Refresh", systemImage: "arrow.clockwise")
            }
            .buttonStyle(.bordered).controlSize(.small)
            .help("Refresh audio discovery")
            .accessibilityLabel("Refresh audio discovery")
            .keyboardShortcut("r", modifiers: .command)
        }
    }

    @ViewBuilder private var statusIndicator: some View {
        switch discoveryStore.state {
        case .loading:
            ProgressView().controlSize(.small)
                .accessibilityLabel("Discovering audio devices and applications")
        case .ready:
            Circle().fill(hasCaptureIssues || discoveryStore.snapshot.outputDevices.isEmpty ? Color.orange : FreeFlowColor.success).frame(width: 8, height: 8).accessibilityHidden(true)
        case .failed:
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(FreeFlowColor.error).accessibilityHidden(true)
        }
    }

    private var statusTitle: String {
        switch discoveryStore.state {
        case .loading: "Discovering audio…"
        case .ready:
            if hasCaptureIssues { "Discovery: issues detected" }
            else if discoveryStore.snapshot.outputDevices.isEmpty { "No output devices found" }
            else if discoveryStore.snapshot.activeProcesses.isEmpty { "No active applications" }
            else { "Discovery: \(discoveryStore.snapshot.activeProcesses.count) applications" }
        case let .failed(message): message
        }
    }

    private var hasCaptureIssues: Bool {
        captureStore.states.values.contains { if case .failed = $0 { return true }; return false }
    }

    private var statusColor: Color {
        switch discoveryStore.state {
        case .loading: FreeFlowColor.secondaryText
        case .ready: hasCaptureIssues || discoveryStore.snapshot.outputDevices.isEmpty ? .orange : FreeFlowColor.success
        case .failed: FreeFlowColor.error
        }
    }

    private var profileSelector: some View {
        HStack {
            Text("Profile:").font(.callout)
            Picker("Profile", selection: Binding(get: { preferences.activeProfileName ?? "" }, set: { name in
                if !name.isEmpty { preferences.applyProfile(named: name) }
            })) {
                Text("Custom").tag("")
                ForEach(preferences.profiles.keys.sorted(), id: \.self) { Text($0).tag($0) }
            }.labelsHidden().frame(maxWidth: 200)
            Spacer()
        }
    }

    private var outputDevicesSection: some View {
        FreeFlowSection(title: "Output Devices", count: discoveryStore.snapshot.outputDevices.count) {
            if discoveryStore.snapshot.outputDevices.isEmpty {
                emptyState(icon: "speaker.slash", title: "No output devices found", detail: "Connect an audio output, then refresh.")
            } else {
                ForEach(discoveryStore.snapshot.outputDevices.filter { !preferences.hiddenDevices.contains($0.id) }.sorted {
                    let first = preferences.favoriteDevices.contains($0.id)
                    let second = preferences.favoriteDevices.contains($1.id)
                    return first != second ? first : $0.name.localizedStandardCompare($1.name) == .orderedAscending
                }) { device in
                    AudioDeviceRow(device: device)
                    Divider()
                }
                Button("Manage Output Devices…") { showDevices = true }.buttonStyle(.borderless).font(.caption)
            }
        }
    }

    private var activeApplicationsSection: some View {
        FreeFlowSection(title: "Applications", count: discoveryStore.snapshot.activeProcesses.count) {
            if discoveryStore.snapshot.activeProcesses.isEmpty {
                emptyState(icon: "waveform.slash", title: "No active audio", detail: "Applications appear here while producing sound.")
            } else {
                ForEach(discoveryStore.snapshot.activeProcesses) { application in
                    let controls = captureStore.controls(for: application.processID)
                    AudioApplicationRow(
                        application: application,
                        isProducingAudio: application.isProducingAudio,
                        isIgnored: ApplicationAudioPreferences.identity(for: application).flatMap { preferences.entries[$0]?.isIgnored } == true,
                        isCaptured: captureStore.isManaging(application.processID),
                        captureState: captureStore.state(for: application.processID),
                        gain: controls.gain,
                        isMuted: controls.isMuted,
                        outputDevices: discoveryStore.snapshot.outputDevices,
                        routePreference: controls.routePreference,
                        activeOutputDeviceUID: controls.activeOutputDeviceUID,
                        setGain: { captureStore.setGain($0, for: application.processID) },
                        toggleMute: { captureStore.toggleMute(for: application.processID) },
                        setRoutePreference: { captureStore.setRoutePreference($0, for: application) },
                        retry: { captureStore.retry(process: application) }
                    )

                }
            }
        }
    }

    private func emptyState(icon: String, title: String, detail: String) -> some View {
        HStack(spacing: FreeFlowSpacing.row) {
            FreeFlowIconContainer {
                Image(systemName: icon).foregroundStyle(FreeFlowColor.secondaryText)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(FreeFlowTypography.primaryRow).foregroundStyle(FreeFlowColor.primaryText)
                Text(detail).font(FreeFlowTypography.secondary).foregroundStyle(FreeFlowColor.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var footer: some View {
        HStack(spacing: FreeFlowSpacing.row) {
            SettingsLink {
                Label("Settings", systemImage: "gearshape").frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered).controlSize(.small)
            .accessibilityLabel("Open FreeFlow settings")
            Button { NSApplication.shared.terminate(nil) } label: {
                Label("Quit FreeFlow", systemImage: "power").frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered).controlSize(.small)
            .keyboardShortcut("q").accessibilityLabel("Quit FreeFlow")
        }
        .frame(height: FreeFlowPanelMetrics.footerControlHeight)
    }
}
