import SwiftUI

struct SettingsView: View {
    @ObservedObject private var preferences = ApplicationAudioPreferences.shared
    @State private var showingResetConfirmation = false
    private let applicationInfo = ApplicationInfo.from()

    var body: some View {
        VStack(spacing: 18) {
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
            Button("Reset Saved App Settings…") { showingResetConfirmation = true }
                .confirmationDialog("Reset all app settings?", isPresented: $showingResetConfirmation) {
                    Button("Reset Settings", role: .destructive) { preferences.reset() }
                } message: {
                    Text("All apps will return to full volume, unmuted, following System Default. This also applies to current controls.")
                }
        }
        .padding(32)
        .frame(width: 460)
    }
}

