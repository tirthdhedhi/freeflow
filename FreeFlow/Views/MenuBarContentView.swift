import AppKit
import SwiftUI

struct MenuBarContentView: View {
    private let applicationInfo = ApplicationInfo.from()
    @ObservedObject var discoveryStore: AudioDiscoveryStore

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 3) {
                Text(applicationInfo.name)
                    .font(.title2.weight(.semibold))
                Text("Your audio. Your freedom.")
                    .foregroundStyle(.secondary)
                Text("Version \(applicationInfo.version)")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }

            Divider()

            Label("Read-only audio discovery", systemImage: "waveform.badge.magnifyingglass")
                .font(.callout)
                .foregroundStyle(.secondary)

            if let errorMessage = discoveryStore.errorMessage {
                ContentUnavailableView("Discovery Unavailable", systemImage: "exclamationmark.triangle", description: Text(errorMessage))
            } else {
                discoveryContent
            }

            Divider()

            HStack {
                SettingsLink {
                    Label("Settings", systemImage: "gearshape")
                }
                Spacer()
                Button("Quit FreeFlow") {
                    NSApplication.shared.terminate(nil)
                }
                .keyboardShortcut("q")
            }
        }
        .padding(18)
        .frame(width: 380)
    }

    private var discoveryContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            discoverySection(
                title: "Output Devices",
                count: discoveryStore.snapshot.outputDevices.count,
                emptyMessage: "No output devices found"
            ) {
                ForEach(discoveryStore.snapshot.outputDevices) { device in
                    HStack {
                        Image(systemName: device.isDefault ? "speaker.wave.2.fill" : "speaker.wave.2")
                        VStack(alignment: .leading, spacing: 1) {
                            Text(device.name).lineLimit(1)
                            Text("\(device.transport.rawValue) · \(device.channelCount) ch · \(device.nominalSampleRate, format: .number.precision(.fractionLength(0))) Hz")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }

            discoverySection(
                title: "Active Audio Applications",
                count: discoveryStore.snapshot.activeProcesses.count,
                emptyMessage: "No applications are currently producing audio"
            ) {
                ForEach(discoveryStore.snapshot.activeProcesses) { process in
                    Label(process.name, systemImage: "app")
                }
            }
        }
        .frame(maxWidth: .infinity, minHeight: 130, maxHeight: 340, alignment: .topLeading)
    }

    private func discoverySection<Content: View>(
        title: String,
        count: Int,
        emptyMessage: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("\(title) (\(count))")
                .font(.headline)
            if count == 0 {
                Text(emptyMessage)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } else {
                content()
            }
        }
    }
}

