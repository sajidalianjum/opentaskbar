import XCTest
@testable import OpenTaskbar

final class SpaceMembershipTests: XCTestCase {
    // Shape returned by CGSCopyManagedDisplaySpaces on macOS 27 (one display, separate Spaces).
    private let managed: [[String: Any]] = [
        [
            "Display Identifier": "37D8832A-2D66-02CA-B9F7-8F30A301B230",
            "Current Space": ["ManagedSpaceID": 133, "type": 4],
            "Spaces": [
                ["ManagedSpaceID": 3, "type": 0],
                ["ManagedSpaceID": 4, "type": 0],
                ["ManagedSpaceID": 133, "type": 4],
            ],
        ],
        [
            "Display Identifier": "OTHER-DISPLAY",
            "Current Space": ["ManagedSpaceID": 9, "type": 0],
            "Spaces": [["ManagedSpaceID": 9, "type": 0]],
        ],
    ]

    func testParsesDesktopAndFullscreenSpacesForDisplay() {
        let spaces = SpaceMembership.displaySpaces(from: managed, displayUUID: "37D8832A-2D66-02CA-B9F7-8F30A301B230")
        XCTAssertEqual(spaces, .init(desktop: [3, 4], fullscreen: [133], current: 133))
        XCTAssertEqual(spaces?.isFullscreenActive, true)
    }

    func testPicksTheMatchingDisplay() {
        let spaces = SpaceMembership.displaySpaces(from: managed, displayUUID: "OTHER-DISPLAY")
        XCTAssertEqual(spaces, .init(desktop: [9], fullscreen: [], current: 9))
        XCTAssertEqual(spaces?.isFullscreenActive, false)
    }

    // With "Displays have separate Spaces" off there is one shared entry named "Main".
    func testFallsBackToSharedMainEntry() {
        let shared: [[String: Any]] = [[
            "Display Identifier": "Main",
            "Current Space": ["ManagedSpaceID": 1, "type": 0],
            "Spaces": [["ManagedSpaceID": 1, "type": 0]],
        ]]
        XCTAssertEqual(
            SpaceMembership.displaySpaces(from: shared, displayUUID: "ANY"),
            .init(desktop: [1], fullscreen: [], current: 1)
        )
    }

    func testUnknownDisplayYieldsNil() {
        XCTAssertNil(SpaceMembership.displaySpaces(from: managed, displayUUID: "MISSING"))
    }

    func testIgnoresMalformedEntriesAndNonDesktopOrFullscreenTypes() {
        let mixed: [[String: Any]] = [[
            "Display Identifier": "D",
            "Current Space": ["ManagedSpaceID": 7],
            "Spaces": [
                ["ManagedSpaceID": 1, "type": 0],
                ["ManagedSpaceID": 2, "type": 4],
                ["ManagedSpaceID": 3, "type": 2],
                ["ManagedSpaceID": 4],
                ["type": 0],
                "not-a-dictionary",
            ],
        ]]
        XCTAssertEqual(
            SpaceMembership.displaySpaces(from: mixed, displayUUID: "D"),
            .init(desktop: [1], fullscreen: [2], current: 7)
        )
    }

    func testMissingCurrentSpaceIsNeverFullscreenActive() {
        let noCurrent: [[String: Any]] = [[
            "Display Identifier": "D",
            "Spaces": [["ManagedSpaceID": 2, "type": 4]],
        ]]
        let spaces = SpaceMembership.displaySpaces(from: noCurrent, displayUUID: "D")
        XCTAssertEqual(spaces, .init(desktop: [], fullscreen: [2], current: nil))
        XCTAssertEqual(spaces?.isFullscreenActive, false)
    }

    func testOtherSpaceSupportImpliesTheSpaceAPIIsAvailable() {
        if SpaceMembership.supportsOtherSpaceWindows {
            XCTAssertTrue(SpaceMembership.isAvailable)
        }
    }

    func testEmptySpaceListIsANoOp() {
        // Guards the callers that pass an empty display-space array.
        SpaceMembership.setPresence(true, windowNumber: -1, spaces: [])
        SpaceMembership.setPresence(false, windowNumber: -1, spaces: [])
        XCTAssertFalse(SpaceMembership.isOnASpace(0))
        XCTAssertFalse(SpaceMembership.isOnASpace(CGWindowID.max))
    }
}
