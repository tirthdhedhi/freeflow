import CoreGraphics

enum PanelPositioning {
    static func origin(panelSize: CGSize, visibleScreenFrame: CGRect, topInset: CGFloat) -> CGPoint {
        CGPoint(
            x: visibleScreenFrame.midX - panelSize.width / 2,
            y: visibleScreenFrame.maxY - topInset - panelSize.height
        )
    }
}
