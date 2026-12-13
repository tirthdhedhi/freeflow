import AppKit
import SwiftUI

enum FreeFlowSpacing {
    static let outer: CGFloat = 16
    static let section: CGFloat = 16
    static let row: CGFloat = 8
    static let card: CGFloat = 12
    static let compact: CGFloat = 4
}

enum FreeFlowRadius {
    static let card: CGFloat = 10
}

enum FreeFlowIconSize {
    static let container: CGFloat = 32
    static let glyph: CGFloat = 15
}

enum FreeFlowPanelMetrics {
    static let width: CGFloat = 380
    static let screenMargin: CGFloat = 8
    static let topInset: CGFloat = 8
    static let footerControlHeight: CGFloat = 30
}

enum FreeFlowTypography {
    static let applicationTitle = Font.system(size: 20, weight: .semibold)
    static let sectionHeading = Font.system(size: 11, weight: .medium)
    static let primaryRow = Font.system(size: 13, weight: .medium)
    static let secondary = Font.system(size: 11, weight: .regular)
}

enum FreeFlowColor {
    static let primaryText = Color(nsColor: .labelColor)
    static let secondaryText = Color(nsColor: .secondaryLabelColor)
    static let tertiaryText = Color(nsColor: .tertiaryLabelColor)
    static let separator = Color(nsColor: .separatorColor)
    static let iconBackground = Color(nsColor: .unemphasizedSelectedContentBackgroundColor)
    static let panelBackground = Color(nsColor: .windowBackgroundColor)
    static let success = Color(nsColor: .systemGreen)
    static let error = Color(nsColor: .systemRed)
    static let loading = Color(nsColor: .systemOrange)
}

struct FreeFlowIconContainer<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        content
            .font(.system(size: FreeFlowIconSize.glyph, weight: .medium))
            .frame(width: FreeFlowIconSize.container, height: FreeFlowIconSize.container)
            .background(FreeFlowColor.iconBackground, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}
