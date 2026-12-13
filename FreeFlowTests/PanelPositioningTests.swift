import CoreGraphics
import XCTest
@testable import FreeFlow

final class PanelPositioningTests: XCTestCase {
    func testCentersPanelBelowVisibleFrameTop() {
        let origin = PanelPositioning.origin(
            panelSize: CGSize(width: 380, height: 300),
            visibleScreenFrame: CGRect(x: 0, y: 40, width: 1_512, height: 918),
            topInset: 8
        )
        XCTAssertEqual(origin.x, 566)
        XCTAssertEqual(origin.y, 650)
    }

    func testSupportsScreenWithNonzeroOrigin() {
        let origin = PanelPositioning.origin(
            panelSize: CGSize(width: 400, height: 240),
            visibleScreenFrame: CGRect(x: -1_920, y: 23, width: 1_920, height: 1_057),
            topInset: 8
        )
        XCTAssertEqual(origin.x, -1_160)
        XCTAssertEqual(origin.y, 832)
    }

    func testKeepsOversizedPanelInsideUsableScreenOrigin() {
        let origin = PanelPositioning.origin(
            panelSize: CGSize(width: 500, height: 700),
            visibleScreenFrame: CGRect(x: 100, y: 50, width: 400, height: 600),
            topInset: 8
        )
        XCTAssertEqual(origin.x, 100)
        XCTAssertEqual(origin.y, 50)
    }

    func testSizingGrowsWithContentAndStopsAtScreenLimit() {
        let emptyHeight = PanelSizing.idealHeight(deviceCount: 0, applicationCount: 0)
        let populatedHeight = PanelSizing.idealHeight(deviceCount: 3, applicationCount: 4)
        XCTAssertGreaterThan(populatedHeight, emptyHeight)

        let constrained = PanelSizing.constrainedHeight(
            deviceCount: 10,
            applicationCount: 10,
            availableScreenHeight: 600,
            screenMargin: 8
        )
        XCTAssertEqual(constrained, 584)
    }
}
