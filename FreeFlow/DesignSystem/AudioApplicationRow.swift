import AppKit
import SwiftUI

struct AudioApplicationRow: View {
    let application: AudioProcess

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
                Text("Audio active")
                    .font(FreeFlowTypography.secondary)
                    .foregroundStyle(FreeFlowColor.secondaryText)
            }

            Spacer(minLength: FreeFlowSpacing.compact)

            Image(systemName: "waveform")
                .foregroundStyle(FreeFlowColor.success)
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(application.name), audio active")
    }
}
