import AppKit
import SwiftUI

struct AudioApplicationRow: View {
    let application: AudioProcess
    let isCaptured: Bool
    let captureStatistics: AudioCaptureStatistics?
    let action: () -> Void

    var body: some View {
        HStack(spacing: FreeFlowSpacing.row) {
            Group {
                if let icon = NSRunningApplication(processIdentifier: application.processID)?.icon {
                    Image(nsImage: icon)
                        .resizable()
                        .scaledToFit()
                        .padding(3)
                } else {
                    Image(systemName: "app.fill")
                        .font(.system(size: FreeFlowIconSize.glyph))
                        .foregroundStyle(FreeFlowColor.secondaryText)
                }
            }
            .frame(width: FreeFlowIconSize.container, height: FreeFlowIconSize.container)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(application.name)
                    .font(FreeFlowTypography.primaryRow)
                    .foregroundStyle(FreeFlowColor.primaryText)
                    .lineLimit(2)
                    .truncationMode(.middle)
                Text(activityDescription)
                    .font(FreeFlowTypography.secondary)
                    .foregroundStyle(FreeFlowColor.secondaryText)
            }

            Spacer(minLength: FreeFlowSpacing.compact)

            Button(action: action) {
                Image(systemName: isCaptured ? "stop.fill" : "play.fill")
                    .frame(width: 18, height: 18)
            }
            .buttonStyle(.borderless)
            .help(isCaptured ? "Stop audio pass-through" : "Start audio pass-through")
            .accessibilityLabel(isCaptured ? "Stop audio pass-through for \(application.name)" : "Start audio pass-through for \(application.name)")
        }
    }

    private var activityDescription: String {
        guard let captureStatistics else { return "Audio active" }
        if captureStatistics.callbackCount == 0 {
            return "Pass-through starting…"
        }
        return "Pass-through active · \(captureStatistics.frameCount) frames"
    }
}
