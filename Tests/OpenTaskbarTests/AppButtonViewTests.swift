import AppKit
import XCTest
@testable import OpenTaskbar

final class AppButtonViewTests: XCTestCase {
    func testIconRefreshesWhenTheAppProcessChanges() {
        let button = AppButtonView(appGroup: makeGroup(bundleID: "com.example.app", icon: NSImage(size: NSSize(width: 8, height: 8))),
                                   index: 0, showName: false, animateEntry: false)
        let pinnedIcon = button.iconView.image

        button.updateAppGroupState(makeGroup(bundleID: "com.example.app", runningApplication: .current,
                                             icon: NSImage(size: NSSize(width: 8, height: 8))))

        XCTAssertFalse(button.iconView.image === pinnedIcon)
    }

    func testIconIsKeptWhileTheSameProcessRuns() {
        let button = AppButtonView(appGroup: makeGroup(bundleID: "com.example.app", runningApplication: .current),
                                   index: 0, showName: false, animateEntry: false)
        let icon = button.iconView.image

        button.updateAppGroupState(makeGroup(bundleID: "com.example.app", runningApplication: .current))

        XCTAssertTrue(button.iconView.image === icon)
    }
}
