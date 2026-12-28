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

    func testDropletBackgroundSpansWidthWithSideMargins() {
        let barHeight = ScreenGeometry.taskbarHeight(forIconSize: 32)
        let panelHeight = ScreenGeometry.panelHeight(barHeight: barHeight)
        let background = backgroundFrame(style: .droplet, panelHeight: panelHeight)
        let margin = ScreenGeometry.dockStyleBottomOffset

        XCTAssertEqual(background.minX, margin)
        XCTAssertEqual(background.width, 800 - 2 * margin)
        XCTAssertEqual(background.minY, ScreenGeometry.edgeHotZoneSlop)
        XCTAssertEqual(background.height, barHeight)
    }

    func testDropletUsesItsOwnSurfaceInsteadOfVibrancy() throws {
        let barHeight = ScreenGeometry.taskbarHeight(forIconSize: 32)
        let panelHeight = ScreenGeometry.panelHeight(barHeight: barHeight)
        let (surface, background) = try XCTUnwrap(surface(style: .droplet, panelHeight: panelHeight))
        let layer = try XCTUnwrap(surface.layer)

        XCTAssertTrue(background.isHidden, "the blurring vibrancy background must not show")
        XCTAssertTrue(surface is DropletSurfaceView)
        XCTAssertEqual(surface.frame, background.frame)
        XCTAssertEqual(layer.cornerRadius, DropletSurfaceView.cornerRadius)
        XCTAssertEqual(layer.borderWidth, 0, "no outline frame")
    }

    // Live system glass shows the windows behind the bar: the public clear glass, dark,
    // with a 20% black tint. No private variant.
    func testDropletUsesPublicClearGlassOnMacOS26() throws {
        guard #available(macOS 26.0, *) else { throw XCTSkip("system glass needs macOS 26") }
        let glass = try dropletGlass(theme: .dark)

        XCTAssertEqual(glass.style, .clear)
        XCTAssertEqual(glass.cornerRadius, DropletSurfaceView.cornerRadius)
    }

    // The glass follows the Background Theme like the other styles: dark or light, 20% tint.
    func testDropletGlassFollowsTheTheme() throws {
        guard #available(macOS 26.0, *) else { throw XCTSkip("system glass needs macOS 26") }
        let dark = try dropletGlass(theme: .dark)
        XCTAssertEqual(dark.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]), .darkAqua)
        XCTAssertEqual(dark.tintColor, NSColor.black.withAlphaComponent(0.20))

        let light = try dropletGlass(theme: .light)
        XCTAssertEqual(light.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]), .aqua)
        XCTAssertEqual(light.tintColor, NSColor.white.withAlphaComponent(0.20))
    }

    @available(macOS 26.0, *)
    private func dropletGlass(theme: TaskbarSettings.BackgroundTheme) throws -> NSGlassEffectView {
        let settings = TaskbarSettings.shared
        let originalTheme = settings.backgroundTheme
        settings.backgroundTheme = theme
        defer { settings.backgroundTheme = originalTheme }
        let barHeight = ScreenGeometry.taskbarHeight(forIconSize: 32)
        let (surface, _) = try XCTUnwrap(surface(style: .droplet, panelHeight: ScreenGeometry.panelHeight(barHeight: barHeight)))
        let glass = try XCTUnwrap(surface.subviews.first { $0 is NSGlassEffectView } as? NSGlassEffectView)
        XCTAssertEqual(glass.frame, surface.bounds)
        return glass
    }

    private func surface(style: TaskbarSettings.TaskbarStyle, panelHeight: CGFloat) -> (NSView, NSView)? {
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
        guard let surface = contentView.subviews.first(where: { $0.identifier?.rawValue == "dropletSurface" }),
              let background = contentView.subviews.first(where: { $0 is NSVisualEffectView })
        else { return nil }
        return (surface, background)
    }
}
