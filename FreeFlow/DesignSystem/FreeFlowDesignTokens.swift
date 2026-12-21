import AppKit
import SwiftUI

enum FreeFlowSpacing {
    static let outer: CGFloat = 16
    static let section: CGFloat = 16
    static let row: CGFloat = 8
    static let card: CGFloat = 12
    static let compact: CGFloat = 4
    static let micro: CGFloat = 2
}

enum FreeFlowRadius {
    static let card: CGFloat = 10
    static let control: CGFloat = 7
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
    static let controlHeight: CGFloat = 28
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
    static let cardBackground = Color(nsColor: .controlBackgroundColor)
    static let subtleBackground = Color(nsColor: .unemphasizedSelectedContentBackgroundColor).opacity(0.45)
}

struct FreeFlowStatusPill: View {
    let title: String
    let color: Color
    var body: some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(title).font(FreeFlowTypography.secondary.weight(.medium))
        }
        .foregroundStyle(FreeFlowColor.secondaryText)
        .padding(.horizontal, 8).padding(.vertical, 4)
        .background(FreeFlowColor.subtleBackground, in: Capsule())
    }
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

extension View {
    func freeFlowCard() -> some View {
        background(FreeFlowColor.cardBackground.opacity(0.8), in: RoundedRectangle(cornerRadius: 12))
            .overlay { RoundedRectangle(cornerRadius: 12).stroke(FreeFlowColor.separator.opacity(0.55), lineWidth: 0.5) }
    }
}

struct FreeFlowAppIcon: View {
    let path: String?
    var size: CGFloat = 32
    var body: some View {
        Group {
            if let path { Image(nsImage: NSWorkspace.shared.icon(forFile: path)).resizable().scaledToFit() }
            else { Image(systemName: "app.fill").resizable().scaledToFit().padding(5).foregroundStyle(.secondary) }
        }.frame(width: size, height: size).accessibilityHidden(true)
    }
}

enum FreeFlowSystemSettings {
    static func openAudioPermission() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") else { return }
        NSWorkspace.shared.open(url)
    }
}
