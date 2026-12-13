import SwiftUI

struct SettingsView: View {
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

            Text("FreeFlow discovers audio output devices and applications currently producing audio. Discovery is read-only; capture, processing, and routing are not implemented yet.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(32)
        .frame(width: 460)
    }
}

