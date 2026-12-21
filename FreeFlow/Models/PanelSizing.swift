import CoreGraphics

enum PanelSizing {
    static let minimumHeight: CGFloat = 292

    static func idealHeight(deviceCount: Int, applicationCount: Int) -> CGFloat {
        let fixedRegions: CGFloat = 226
        let deviceSection = sectionHeight(rowCount: deviceCount, emptyHeight: 46)
        let applicationSection = sectionHeight(rowCount: applicationCount, emptyHeight: 64, rowHeight: 180)
        return max(minimumHeight, fixedRegions + deviceSection + applicationSection)
    }

    static func constrainedHeight(
        deviceCount: Int,
        applicationCount: Int,
        availableScreenHeight: CGFloat,
        screenMargin: CGFloat
    ) -> CGFloat {
        min(
            idealHeight(deviceCount: deviceCount, applicationCount: applicationCount),
            max(minimumHeight, availableScreenHeight - screenMargin * 2)
        )
    }

    private static func sectionHeight(rowCount: Int, emptyHeight: CGFloat, rowHeight: CGFloat = 48) -> CGFloat {
        let headingAndPadding: CGFloat = 43
        guard rowCount > 0 else { return headingAndPadding + emptyHeight }
        let visibleRows = CGFloat(rowCount)
        return headingAndPadding + visibleRows * rowHeight + max(visibleRows - 1, 0) * 8
    }
}
