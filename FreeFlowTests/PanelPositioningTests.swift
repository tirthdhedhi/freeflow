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
}
