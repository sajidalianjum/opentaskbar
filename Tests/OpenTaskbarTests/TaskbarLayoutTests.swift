import XCTest
@testable import OpenTaskbar

final class TaskbarLayoutTests: XCTestCase {
    func testTaskbarBackgroundExtendsThroughBottomHotZone() {
        let barHeight = ScreenGeometry.taskbarHeight(forIconSize: 32)
        let panelHeight = ScreenGeometry.panelHeight(barHeight: barHeight)
        let background = backgroundFrame(style: .taskbar, panelHeight: panelHeight)

        XCTAssertEqual(background.minY, 0)
        XCTAssertEqual(background.maxY, panelHeight)
    }

    func testDockBackgroundKeepsVisiblePillHeight() {
        let barHeight = ScreenGeometry.taskbarHeight(forIconSize: 32)
        let panelHeight = ScreenGeometry.panelHeight(barHeight: barHeight)
        let background = backgroundFrame(style: .dock, panelHeight: panelHeight)

        XCTAssertEqual(background.minY, ScreenGeometry.edgeHotZoneSlop)
        XCTAssertEqual(background.height, barHeight)
    }

    // Ordering a .canJoinAllSpaces panel out and back in during a Space transition
    // pins it to that one Space, so fullscreen hiding must keep the panel ordered in.
    func testFullscreenHideKeepsPanelOrderedIn() throws {
        let screen = try XCTUnwrap(NSScreen.screens.first)
        let windowManager = WindowManager()
        defer { windowManager.stop() }
        let panel = TaskbarPanel(screen: screen, windowManager: windowManager)
        panel.orderFront(nil)
        defer { panel.orderOut(nil) }

        panel.setHiddenForFullscreen(true)
        XCTAssertTrue(panel.isVisible)
        XCTAssertEqual(panel.alphaValue, 0)
        XCTAssertTrue(panel.ignoresMouseEvents)

        panel.setHiddenForFullscreen(false)
        XCTAssertTrue(panel.isVisible)
        XCTAssertEqual(panel.alphaValue, 1)
        XCTAssertFalse(panel.ignoresMouseEvents)
    }

    private func backgroundFrame(style: TaskbarSettings.TaskbarStyle, panelHeight: CGFloat) -> NSRect {
        let settings = TaskbarSettings.shared
        let originalStyle = settings.style
        let originalIconSize = settings.iconSize
        settings.iconSize = 32
        settings.style = style

        let windowManager = WindowManager()
        defer {
            windowManager.stop()
            settings.style = originalStyle
            settings.iconSize = originalIconSize
        }

        let contentView = TaskbarContentView(windowManager: windowManager)
        contentView.frame = NSRect(x: 0, y: 0, width: 800, height: panelHeight)
        contentView.layoutSubtreeIfNeeded()

        guard let background = contentView.subviews.first(where: { $0 is NSVisualEffectView }) else {
            XCTFail("Taskbar background view is missing")
            return .zero
        }
        return background.frame
    }
}
