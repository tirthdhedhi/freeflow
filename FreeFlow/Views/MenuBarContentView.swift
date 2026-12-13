import AppKit
import SwiftUI

struct MenuBarContentView: View {
    private let applicationInfo = ApplicationInfo.from()
    private let engineStatus = AudioEngineStatus.notInitialized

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

            Label(engineStatus.title, systemImage: "waveform.badge.exclamationmark")
                .font(.callout)
                .foregroundStyle(.secondary)

            ContentUnavailableView {
                Label("No Audio Applications", systemImage: "speaker.slash")
            } description: {
                Text("Application audio discovery is planned for the next development phase.")
            }
            .frame(maxWidth: .infinity, minHeight: 130)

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
}

