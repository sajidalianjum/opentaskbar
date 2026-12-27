import AppKit

struct AppGroup: Hashable {
    let bundleIdentifier: String
    let localizedName: String
    let icon: NSImage
    let runningApplication: NSRunningApplication?
    var windows: [WindowInfo]
    var isActive: Bool
    var insertionOrder: Int

    var windowCount: Int {
        windows.count
    }

    var hasMultipleWindows: Bool {
        windows.count > 1
    }

    var isRunning: Bool {
        runningApplication != nil
    }

    var isPinned: Bool {
        TaskbarSettings.shared.isPinned(bundleIdentifier)
    }

    var isLaunching: Bool = false

    var taskbarTitle: String {
        guard windows.count == 1 else { return localizedName }
        let title = windows[0].title.trimmingCharacters(in: .whitespacesAndNewlines)
        return title.isEmpty ? localizedName : title
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(bundleIdentifier)
    }

    static func == (lhs: AppGroup, rhs: AppGroup) -> Bool {
        lhs.bundleIdentifier == rhs.bundleIdentifier
    }
}