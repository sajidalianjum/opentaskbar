import AppKit

// "Hide Taskbar on Fullscreen" keeps the panel off fullscreen Spaces; like the Dock, pushing the
// pointer against the bottom edge brings it up there, and it goes away once the pointer leaves.
enum FullscreenReveal {
    // Slack around the bar and its popovers so a slightly overshooting pointer keeps it up.
    static let keepSlack: CGFloat = 8

    static func shouldReveal(mouse: NSPoint, screenFrame: NSRect, otherScreenFrames: [NSRect] = []) -> Bool {
        guard mouse.x >= screenFrame.minX, mouse.x < screenFrame.maxX else { return false }
        guard mouse.y <= screenFrame.minY + 1 else { return false }
        // A vertically stacked display owns the pixels below this screen's bottom edge.
        if mouse.y < screenFrame.minY,
           otherScreenFrames.contains(where: { $0 != screenFrame && $0.contains(mouse) }) {
            return false
        }
        return true
    }

    static func activeFullscreenSpace(from spaces: SpaceMembership.DisplaySpaces?) -> UInt64? {
        guard let spaces, spaces.isFullscreenActive, let current = spaces.current else { return nil }
        return current
    }

    static func shouldConceal(mouse: NSPoint, keepAreas: [NSRect]) -> Bool {
        !keepAreas.contains { $0.insetBy(dx: -keepSlack, dy: -keepSlack).contains(mouse) }
    }
}
