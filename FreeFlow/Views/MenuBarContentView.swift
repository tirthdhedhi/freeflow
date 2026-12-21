import AppKit
import SwiftUI

struct MenuBarContentView: View {
    @ObservedObject private var preferences = ApplicationAudioPreferences.shared
    private let applicationInfo = ApplicationInfo.from()
    @ObservedObject var discoveryStore: AudioDiscoveryStore
    @ObservedObject var captureStore: AudioCaptureStore

    var body: some View {
        VStack(spacing: 0) {
            header.padding(.horizontal, FreeFlowSpacing.outer).padding(.top, 14).padding(.bottom, 10)
            discoveryStatus.padding(.horizontal, FreeFlowSpacing.outer).padding(.bottom, 10)
            Divider()
            ScrollView(.vertical) {
                VStack(spacing: FreeFlowSpacing.section) {
                    activeApplicationsSection
                    if !inactivePinnedIdentities.isEmpty {
                        FreeFlowSection(title: "Pinned", count: inactivePinnedIdentities.count) {
                            ForEach(inactivePinnedIdentities, id: \.self) { identity in
                                if let entry = preferences.entries[identity] {
                                    HStack(spacing: FreeFlowSpacing.row) {
                                        FreeFlowIconContainer { Image(systemName: "pin.fill").foregroundStyle(.secondary) }
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(entry.name ?? identity).font(FreeFlowTypography.primaryRow).lineLimit(1)
                                            Text("Saved controls · opens automatically")
                                                .font(FreeFlowTypography.secondary).foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                        SettingsLink { Image(systemName: "slider.horizontal.3") }
                                            .buttonStyle(.borderless).help("Manage saved app")
                                    }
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
        .frame(width: FreeFlowPanelMetrics.width)
        .frame(maxHeight: .infinity)
        .background(FreeFlowColor.panelBackground)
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
                Image(systemName: "arrow.clockwise").frame(width: 18, height: 18)
            }
            .buttonStyle(.borderless)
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
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(FreeFlowColor.success).accessibilityHidden(true)
        case .failed:
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(FreeFlowColor.error).accessibilityHidden(true)
        }
    }

    private var statusTitle: String {
        switch discoveryStore.state {
        case .loading: "Discovering audio…"
        case .ready: "Audio discovery active"
        case let .failed(message): message
        }
    }

    private var statusColor: Color {
        switch discoveryStore.state {
        case .loading: FreeFlowColor.secondaryText
        case .ready: FreeFlowColor.success
        case .failed: FreeFlowColor.error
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
                }) { AudioDeviceRow(device: $0) }
            }
        }
    }

    private var activeApplicationsSection: some View {
        FreeFlowSection(title: "Applications", count: discoveryStore.snapshot.activeProcesses.count) {
            if discoveryStore.snapshot.activeProcesses.isEmpty {
                emptyState(icon: "waveform.slash", title: "No active audio", detail: "Applications appear here while producing sound.")
            } else {
                ForEach(discoveryStore.snapshot.activeProcesses) { application in
                    if case .failed = captureStore.state(for: application.processID) {
                        Button("Retry \(application.name) Controls") { captureStore.retry(process: application) }
                    }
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
                        setRoutePreference: { captureStore.setRoutePreference($0, for: application) }
                    )
                    .contextMenu {
                        if let key = ApplicationAudioPreferences.identity(for: application) {
                            Button(preferences.entries[key]?.isPinned == true ? "Unpin App" : "Pin App") {
                                preferences.setPinned(preferences.entries[key]?.isPinned != true, for: key)
                            }
                            Button(preferences.entries[key]?.isIgnored == true ? "Manage App" : "Ignore App") {
                                preferences.setIgnored(preferences.entries[key]?.isIgnored != true, for: key)
                            }
                        }
                    }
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
