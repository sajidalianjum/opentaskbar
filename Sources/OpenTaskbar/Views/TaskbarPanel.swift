import AppKit

protocol ForgivingHitTarget: NSView {
    func forgivingHitTarget(at point: NSPoint) -> NSView?
}

final class ClickThroughView: NSView {
    weak var forgivingHitTarget: (any ForgivingHitTarget)?

    override func hitTest(_ point: NSPoint) -> NSView? {
        // Buttons win first: the strip between the icon and the bottom edge of
        // the screen, the 2pt padding and the gaps between buttons are all
        // clickable in Windows, but they are not subviews here.
        if let target = forgivingHitTarget {
            let hit = target.forgivingHitTarget(at: target.convert(point, from: self))
            if let hit {
                return hit
            }
        }

        let view = super.hitTest(point)
        return view !== self ? view : nil
    }

    override func resetCursorRects() {
        super.resetCursorRects()
        addCursorRect(bounds, cursor: .arrow)
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        return true
    }
}

final class TaskbarPanel: NSPanel {
    private let windowManager: WindowManager
    private let settings = TaskbarSettings.shared
    private var contentView_: TaskbarContentView?
    private var hiddenForFullscreen: Bool = false
    private var syncedFullscreenSpaces: [UInt64]?
    private var syncedHideOnFullscreen: Bool?
    // The fullscreen Space this panel is temporarily shown on (bottom-edge reveal), if any.
    private(set) var revealedSpace: UInt64?

    init(screen: NSScreen, windowManager: WindowManager) {
        self.windowManager = windowManager
        let height = ScreenGeometry.taskbarHeight(forIconSize: CGFloat(TaskbarSettings.shared.iconSize))
        let rect = ScreenGeometry.taskbarRect(for: screen, height: height, isDockStyle: TaskbarSettings.shared.style == .dock, hotZoneSlop: Self.hotZoneSlop(for: screen))

        super.init(
            contentRect: rect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        isFloatingPanel = true
        level = .statusBar
        hidesOnDeactivate = false
        backgroundColor = .clear
        isMovableByWindowBackground = false
        isMovable = false
        isOpaque = false
        hasShadow = false
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        isReleasedWhenClosed = false

        let clickThroughView = ClickThroughView()
        clickThroughView.translatesAutoresizingMaskIntoConstraints = false
        contentView?.addSubview(clickThroughView)
        NSLayoutConstraint.activate([
            clickThroughView.leadingAnchor.constraint(equalTo: contentView!.leadingAnchor),
            clickThroughView.trailingAnchor.constraint(equalTo: contentView!.trailingAnchor),
            clickThroughView.topAnchor.constraint(equalTo: contentView!.topAnchor),
            clickThroughView.bottomAnchor.constraint(equalTo: contentView!.bottomAnchor)
        ])

        let taskbarView = TaskbarContentView(windowManager: windowManager)
        self.contentView_ = taskbarView
        clickThroughView.addSubview(taskbarView)
        clickThroughView.forgivingHitTarget = taskbarView

        taskbarView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            taskbarView.leadingAnchor.constraint(equalTo: clickThroughView.leadingAnchor),
            taskbarView.trailingAnchor.constraint(equalTo: clickThroughView.trailingAnchor),
            taskbarView.topAnchor.constraint(equalTo: clickThroughView.topAnchor),
            taskbarView.bottomAnchor.constraint(equalTo: clickThroughView.bottomAnchor)
        ])

        contentView_?.reloadData()

        NotificationCenter.default.addObserver(
            self, selector: #selector(settingsChanged),
            name: TaskbarSettings.settingsDidChange, object: nil
        )
    }

    @objc private func settingsChanged() {
        guard let screen = NSScreen.screens.first(where: { NSIntersectsRect($0.frame, frame) }) else { return }
        updateFrame(for: screen)
        syncSpaces()
    }

    func updateFrame(for screen: NSScreen) {
        setFrame(normalFrame(for: screen), display: true, animate: true)
    }

    private func normalFrame(for screen: NSScreen) -> NSRect {
        let height = ScreenGeometry.taskbarHeight(forIconSize: CGFloat(settings.iconSize))
        return ScreenGeometry.taskbarRect(for: screen, height: height, isDockStyle: settings.style == .dock, hotZoneSlop: Self.hotZoneSlop(for: screen))
    }

    // Slide up on the current fullscreen Space. Adding a window to the *active* Space takes effect
    // immediately (unlike other Spaces), so the panel can join it on demand.
    func reveal(in space: UInt64, on screen: NSScreen) {
        guard revealedSpace == nil else { return }
        revealedSpace = space
        let target = normalFrame(for: screen)
        setFrame(target.offsetBy(dx: 0, dy: -target.height), display: false)
        SpaceMembership.setPresence(true, windowNumber: windowNumber, spaces: [space])
        setFrame(target, display: true, animate: settings.animationsEnabled)
    }

    // Slide back down, then leave the fullscreen Space and return to the normal frame.
    func conceal(on screen: NSScreen) {
        guard let space = revealedSpace else { return }
        let target = normalFrame(for: screen)
        setFrame(target.offsetBy(dx: 0, dy: -target.height), display: true, animate: settings.animationsEnabled)
        SpaceMembership.setPresence(false, windowNumber: windowNumber, spaces: [space])
        revealedSpace = nil
        setFrame(target, display: false)
        syncedFullscreenSpaces = nil
        syncedHideOnFullscreen = nil
        syncSpaces()
    }

    // Polled: a fullscreen Space must lose the panel before the user swipes back into it.
    func syncSpaces() {
        guard SpaceMembership.isAvailable,
              let screen = NSScreen.screens.first(where: { NSIntersectsRect($0.frame, frame) }),
              let fullscreen = SpaceMembership.spaces(for: screen)?.fullscreen
        else { return }
        let hide = settings.hideOnFullscreen
        // Removal repeats every tick, as in the spike that proved this approach; re-adding runs once.
        guard hide || fullscreen != syncedFullscreenSpaces || hide != syncedHideOnFullscreen else { return }
        syncedFullscreenSpaces = fullscreen
        syncedHideOnFullscreen = hide
        SpaceMembership.setPresence(!hide, windowNumber: windowNumber, spaces: fullscreen.filter { $0 != revealedSpace })
    }

    func reloadContent() {
        contentView_?.reloadData()
    }

    // Ordering a .canJoinAllSpaces panel out and back in during a Space transition pins it
    // to that one Space, so hide by making it transparent and click-through instead.
    func setHiddenForFullscreen(_ hidden: Bool) {
        hiddenForFullscreen = hidden
        alphaValue = hidden ? 0 : 1
        ignoresMouseEvents = hidden
    }

    private var expectedPanelHeight: CGFloat {
        let barHeight = ScreenGeometry.taskbarHeight(forIconSize: CGFloat(settings.iconSize))
        return ScreenGeometry.panelHeight(barHeight: barHeight, hotZoneSlop: currentHotZoneSlop())
    }

    private static func hotZoneSlop(for screen: NSScreen) -> CGFloat {
        let probe = NSRect(
            x: screen.frame.minX,
            y: screen.frame.minY - ScreenGeometry.edgeHotZoneSlop,
            width: screen.frame.width,
            height: ScreenGeometry.edgeHotZoneSlop
        )
        let overlapsAnotherScreen = NSScreen.screens.contains { $0 != screen && $0.frame.intersects(probe) }
        return overlapsAnotherScreen ? 0 : ScreenGeometry.edgeHotZoneSlop
    }

    private func currentHotZoneSlop() -> CGFloat {
        guard let screen = NSScreen.screens.first(where: { NSIntersectsRect($0.frame, frame) }) else {
            return ScreenGeometry.edgeHotZoneSlop
        }
        return Self.hotZoneSlop(for: screen)
    }

    override func setFrame(_ frameRect: NSRect, display flag: Bool) {
        var rect = frameRect
        rect.size.height = expectedPanelHeight
        super.setFrame(rect, display: flag && !hiddenForFullscreen)
    }

    override func setFrame(_ frameRect: NSRect, display displayFlag: Bool, animate animateFlag: Bool) {
        var rect = frameRect
        rect.size.height = expectedPanelHeight
        super.setFrame(rect, display: displayFlag && !hiddenForFullscreen, animate: animateFlag)
    }

    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        let height = ScreenGeometry.taskbarHeight(forIconSize: CGFloat(settings.iconSize))
        guard let targetScreen = screen ?? NSScreen.main else {
            return frameRect
        }
        return ScreenGeometry.taskbarRect(for: targetScreen, height: height, isDockStyle: settings.style == .dock, hotZoneSlop: Self.hotZoneSlop(for: targetScreen))
    }

    override var canBecomeKey: Bool { false }

    override var canBecomeMain: Bool { false }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }
}