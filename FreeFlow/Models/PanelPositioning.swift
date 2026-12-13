import CoreGraphics

enum PanelPositioning {
    static func origin(panelSize: CGSize, visibleScreenFrame: CGRect, topInset: CGFloat) -> CGPoint {
        CGPoint(
            x: panelSize.width >= visibleScreenFrame.width
                ? visibleScreenFrame.minX
                : min(
                    max(visibleScreenFrame.midX - panelSize.width / 2, visibleScreenFrame.minX),
                    visibleScreenFrame.maxX - panelSize.width
                ),
            y: max(
                visibleScreenFrame.maxY - topInset - panelSize.height,
                visibleScreenFrame.minY
            )
        )
    }
}
