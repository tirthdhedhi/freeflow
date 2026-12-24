import SwiftUI

struct SubmixSection<Content: View>: View {
    let title: String
    let count: Int
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: SubmixSpacing.row) {
            HStack(spacing: SubmixSpacing.compact) {
                Text(title)
                Text("\(count)")
                    .foregroundStyle(SubmixColor.tertiaryText)
            }
            .font(.headline)
            .foregroundStyle(SubmixColor.secondaryText)
            .accessibilityElement(children: .combine)

            content
        }
        .padding(SubmixSpacing.card)
        .background(SubmixColor.cardBackground.opacity(0.72), in: RoundedRectangle(cornerRadius: SubmixRadius.card, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: SubmixRadius.card, style: .continuous)
                .stroke(SubmixColor.separator.opacity(0.55), lineWidth: 0.5)
        }
    }
}
