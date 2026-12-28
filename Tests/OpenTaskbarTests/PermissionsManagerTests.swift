import XCTest
@testable import OpenTaskbar

final class PermissionsManagerTests: XCTestCase {
    // An update re-signs the app and resets Screen Recording while the setting stays on,
    // so ask again once for each new build, and never when it is off or already granted.
    func testAsksForScreenRecordingOncePerBuild() {
        typealias P = PermissionsManager
        XCTAssertTrue(P.shouldAskForScreenRecording(showThumbnails: true, granted: false, askedForBuild: nil, currentBuild: "0.2.4"))
        XCTAssertTrue(P.shouldAskForScreenRecording(showThumbnails: true, granted: false, askedForBuild: "0.2.3", currentBuild: "0.2.4"))
        XCTAssertFalse(P.shouldAskForScreenRecording(showThumbnails: true, granted: false, askedForBuild: "0.2.4", currentBuild: "0.2.4"))
        XCTAssertFalse(P.shouldAskForScreenRecording(showThumbnails: true, granted: true, askedForBuild: nil, currentBuild: "0.2.4"))
        XCTAssertFalse(P.shouldAskForScreenRecording(showThumbnails: false, granted: false, askedForBuild: nil, currentBuild: "0.2.4"))
    }
}
