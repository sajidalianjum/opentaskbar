import AppKit

// "Hide Taskbar on Fullscreen" keeps the panel off fullscreen Spaces; like the Dock, pushing the
// pointer against the bottom edge brings it up there, and it goes away once the pointer leaves.
enum FullscreenReveal {
    // Slack around the bar and its popovers so a slightly overshooting pointer keeps it up.
    static let keepSlack: CGFloat = 8

    static func shouldReveal(mouse: NSPoint, screenFrame: NSRect) -> Bool {
        mouse.y <= screenFrame.minY + 1 && mouse.x >= screenFrame.minX && mouse.x < screenFrame.maxX
    }

    static func shouldConceal(mouse: NSPoint, keepAreas: [NSRect]) -> Bool {
        !keepAreas.contains { $0.insetBy(dx: -keepSlack, dy: -keepSlack).contains(mouse) }
    }
}
