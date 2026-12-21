import SwiftUI

struct FreeFlowSection<Content: View>: View {
    let title: String
    let count: Int
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: FreeFlowSpacing.row) {
            HStack(spacing: FreeFlowSpacing.compact) {
                Text(title.uppercased())
                Text("\(count)")
                    .foregroundStyle(FreeFlowColor.tertiaryText)
            }
            .font(FreeFlowTypography.sectionHeading)
            .foregroundStyle(FreeFlowColor.secondaryText)
            .accessibilityElement(children: .combine)

            content
        }
        .padding(FreeFlowSpacing.card)
        .background(FreeFlowColor.cardBackground.opacity(0.72), in: RoundedRectangle(cornerRadius: FreeFlowRadius.card, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: FreeFlowRadius.card, style: .continuous)
                .stroke(FreeFlowColor.separator.opacity(0.55), lineWidth: 0.5)
        }
    }
}
