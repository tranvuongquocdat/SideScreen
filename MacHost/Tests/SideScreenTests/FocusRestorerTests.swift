import XCTest
@testable import SideScreen

final class FocusRestorerTests: XCTestCase {
    private let tablet = CGRect(x: 1512, y: 0, width: 1920, height: 1200)

    func testFirstTouchRemembersFocus() {
        XCTAssertTrue(FocusRestorer.shouldReplaceHome(hasHome: false, currentOnTablet: false))
        XCTAssertTrue(FocusRestorer.shouldReplaceHome(hasHome: false, currentOnTablet: nil))
    }

    func testSecondTapKeepsOriginalWindow() {
        // The first tap already moved focus to the tablet.
        XCTAssertFalse(FocusRestorer.shouldReplaceHome(hasHome: true, currentOnTablet: true))
        XCTAssertFalse(FocusRestorer.shouldReplaceHome(hasHome: true, currentOnTablet: nil))
    }

    func testNewWindowOnMacReplacesRememberedOne() {
        XCTAssertTrue(FocusRestorer.shouldReplaceHome(hasHome: true, currentOnTablet: false))
    }

    func testRestoresOnlyWhenTouchTookFocus() {
        XCTAssertTrue(FocusRestorer.shouldRestore(currentOnTablet: true, sameApp: false))
        // Same app with one window on each display.
        XCTAssertTrue(FocusRestorer.shouldRestore(currentOnTablet: true, sameApp: true))
        XCTAssertFalse(FocusRestorer.shouldRestore(currentOnTablet: false, sameApp: false))
    }

    func testUnknownWindowFallsBackToApp() {
        XCTAssertTrue(FocusRestorer.shouldRestore(currentOnTablet: nil, sameApp: false))
        XCTAssertFalse(FocusRestorer.shouldRestore(currentOnTablet: nil, sameApp: true))
    }

    func testWindowBelongsToDisplayHoldingItsCentre() {
        XCTAssertTrue(FocusRestorer.isOnTablet(
            windowFrame: CGRect(x: 1400, y: 100, width: 800, height: 600), tabletBounds: tablet))
        XCTAssertFalse(FocusRestorer.isOnTablet(
            windowFrame: CGRect(x: 900, y: 100, width: 800, height: 600), tabletBounds: tablet))
    }

    func testDelayCoversDoubleTapWindow() {
        XCTAssertGreaterThanOrEqual(FocusRestorer.restoreDelay, 0.4)
    }
}
