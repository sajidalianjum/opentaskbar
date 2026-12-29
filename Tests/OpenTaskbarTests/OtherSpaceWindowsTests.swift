import XCTest
@testable import OpenTaskbar

final class OtherSpaceWindowsTests: XCTestCase {
    private func info(id: CGWindowID, pid: pid_t = 4242, title: String = "Doc", onScreen: Bool = false,
                      layer: Int = 0, width: Double = 800, height: Double = 600) -> [String: Any] {
        [
            kCGWindowNumber as String: id,
            kCGWindowOwnerPID as String: pid,
            kCGWindowName as String: title,
            kCGWindowLayer as String: layer,
            kCGWindowAlpha as String: 1.0,
            kCGWindowIsOnscreen as String: onScreen,
            kCGWindowBounds as String: ["X": CGFloat(0), "Y": CGFloat(0), "Width": CGFloat(width), "Height": CGFloat(height)],
        ]
    }

    private func ids(_ list: [[String: Any]], hidden: Set<pid_t> = [], onASpace: Set<CGWindowID>) -> [CGWindowID] {
        CGWindowExtensions.otherSpaceWindows(from: list, hiddenPIDs: hidden, isOnASpace: { onASpace.contains($0) })
            .map(\.windowID)
    }

    func testIncludesAnOffScreenWindowThatSitsOnAnotherSpace() {
        XCTAssertEqual(ids([info(id: 1)], onASpace: [1]), [1])
    }

    func testSkipsWindowsOnTheCurrentSpaceAlreadyListed() {
        XCTAssertEqual(ids([info(id: 1, onScreen: true)], onASpace: [1]), [])
    }

    // Minimized windows are off screen too, but not placed on any Space.
    func testSkipsMinimizedWindows() {
        XCTAssertEqual(ids([info(id: 1)], onASpace: []), [])
    }

    func testSkipsWindowsOfHiddenApps() {
        XCTAssertEqual(ids([info(id: 1, pid: 7)], hidden: [7], onASpace: [1]), [])
    }

    func testSkipsUntitledSmallAndNonNormalWindows() {
        let list = [info(id: 1, title: ""), info(id: 2, width: 40), info(id: 3, layer: 3)]
        XCTAssertEqual(ids(list, onASpace: [1, 2, 3]), [])
    }
}
