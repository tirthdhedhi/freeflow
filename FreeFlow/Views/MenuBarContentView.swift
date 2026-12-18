import AppKit
import SwiftUI

struct MenuBarContentView: View {
    private let applicationInfo = ApplicationInfo.from()
    @ObservedObject var discoveryStore: AudioDiscoveryStore
    @ObservedObject var captureStore: AudioCaptureStore

    var body: some View {
        VStack(spacing: 0) {
            header.padding(.horizontal, FreeFlowSpacing.outer).padding(.vertical, 12)
            discoveryStatus.padding(.horizontal, FreeFlowSpacing.outer).padding(.bottom, 12)
            Divider()
            ScrollView(.vertical) {
                VStack(spacing: FreeFlowSpacing.section) {
                    activeApplicationsSection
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
                ForEach(discoveryStore.snapshot.outputDevices) { AudioDeviceRow(device: $0) }
            }
        }
    }

    private var activeApplicationsSection: some View {
        FreeFlowSection(title: "Active Applications", count: discoveryStore.snapshot.activeProcesses.count) {
            if case let .failed(failure) = captureStore.state {
                Label(failure.description, systemImage: "exclamationmark.triangle.fill")
                    .font(FreeFlowTypography.secondary)
                    .foregroundStyle(FreeFlowColor.error)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel("Audio capture error: \(failure.description)")
            }
            if discoveryStore.snapshot.activeProcesses.isEmpty {
                emptyState(icon: "waveform.slash", title: "No active audio", detail: "Applications appear here while producing sound.")
            } else {
                ForEach(discoveryStore.snapshot.activeProcesses) { application in
                    let controls = captureStore.controls(for: application.processID)
                    AudioApplicationRow(
                        application: application,
                        isCaptured: captureStore.selectedProcessID == application.processID,
                        captureStatistics: captureStatistics(for: application),
                        gain: controls.gain,
                        isMuted: controls.isMuted,
                        outputDevices: discoveryStore.snapshot.outputDevices,
                        selectedOutputDeviceUID: controls.outputDeviceUID
                            ?? discoveryStore.snapshot.outputDevices.first(where: \.isDefault)?.id
                            ?? discoveryStore.snapshot.outputDevices.first?.id,
                        setGain: { captureStore.setGain($0, for: application.processID) },
                        toggleMute: { captureStore.toggleMute(for: application.processID) },
                        setOutputDevice: { captureStore.setOutputDevice($0, for: application) }
                    )
                }
            }
        }
    }

    private func captureStatistics(for application: AudioProcess) -> AudioCaptureStatistics? {
        guard captureStore.selectedProcessID == application.processID,
              case let .running(statistics) = captureStore.state
        else { return nil }
        return statistics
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
