import XCTest
@testable import OpenTaskbar

final class FullscreenRevealTests: XCTestCase {
    private let screen = NSRect(x: 0, y: 0, width: 1728, height: 1117)
    private let secondScreen = NSRect(x: 1728, y: 0, width: 1920, height: 1080)

    func testRevealsWhenThePointerReachesTheBottomEdge() {
        XCTAssertTrue(FullscreenReveal.shouldReveal(mouse: NSPoint(x: 800, y: 0), screenFrame: screen))
        XCTAssertTrue(FullscreenReveal.shouldReveal(mouse: NSPoint(x: 800, y: 0.5), screenFrame: screen))
    }

    func testDoesNotRevealAboveTheEdgeOrOnAnotherScreen() {
        XCTAssertFalse(FullscreenReveal.shouldReveal(mouse: NSPoint(x: 800, y: 40), screenFrame: screen))
        XCTAssertFalse(FullscreenReveal.shouldReveal(mouse: NSPoint(x: 2000, y: 0), screenFrame: screen))
        XCTAssertTrue(FullscreenReveal.shouldReveal(mouse: NSPoint(x: 2000, y: 0), screenFrame: secondScreen))
    }

    func testStaysWhileThePointerIsOnTheBarOrOneOfItsPopovers() {
        let bar = NSRect(x: 6, y: 6, width: 1716, height: 44)
        let popover = NSRect(x: 600, y: 60, width: 300, height: 200)
        XCTAssertFalse(FullscreenReveal.shouldConceal(mouse: NSPoint(x: 800, y: 30), keepAreas: [bar, popover]))
        XCTAssertFalse(FullscreenReveal.shouldConceal(mouse: NSPoint(x: 700, y: 150), keepAreas: [bar, popover]))
        XCTAssertFalse(FullscreenReveal.shouldConceal(mouse: NSPoint(x: 800, y: 55), keepAreas: [bar]), "small slack above the bar")
    }

    func testConcealsOnceThePointerLeaves() {
        let bar = NSRect(x: 6, y: 6, width: 1716, height: 44)
        XCTAssertTrue(FullscreenReveal.shouldConceal(mouse: NSPoint(x: 800, y: 300), keepAreas: [bar]))
    }
}
