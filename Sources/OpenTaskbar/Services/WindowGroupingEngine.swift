import Foundation
import CoreGraphics

enum WindowGroupingEngine {
    struct TaskbarItem {
        struct ID: Hashable {
            let bundleIdentifier: String
            let windowID: CGWindowID?
        }

        let groupIndex: Int
        let group: AppGroup
        let windowID: CGWindowID?

        var id: ID {
            ID(bundleIdentifier: group.bundleIdentifier, windowID: windowID)
        }
    }

    static func taskbarItems(groups: [AppGroup], focusedWindowID: CGWindowID?, individualWindows: Bool) -> [TaskbarItem] {
        groups.enumerated().flatMap { index, group -> [TaskbarItem] in
            guard individualWindows && !group.windows.isEmpty else {
                return [TaskbarItem(groupIndex: index, group: group, windowID: nil)]
            }
            return group.windows.sorted { $0.windowID < $1.windowID }.map { window in
                var windowGroup = group
                windowGroup.windows = [window]
                windowGroup.isActive = group.isActive && window.windowID == focusedWindowID && !window.isMinimized
                return TaskbarItem(groupIndex: index, group: windowGroup, windowID: window.windowID)
            }
        }
    }

    static func groupIndex(for bundleIdentifier: String, windowID: CGWindowID?, in groups: [AppGroup]) -> Int? {
        groups.firstIndex { group in
            guard group.bundleIdentifier == bundleIdentifier else { return false }
            guard let windowID else { return true }
            return group.windows.contains { $0.windowID == windowID }
        }
    }

    static func frameAboveTaskbar(_ frame: CGRect, screen: CGRect, taskbar: CGRect, minimumHeight: CGFloat = 100) -> CGRect? {
        guard frame.intersects(taskbar), frame.intersects(screen),
              frame.maxY > taskbar.minY + 1 else { return nil }
        let bottom = taskbar.minY
        guard bottom - screen.minY >= minimumHeight else { return nil }
        let height = max(min(minimumHeight, frame.height), min(frame.height, bottom - frame.minY))
        var result = frame
        result.size.height = height
        result.origin.y = min(frame.minY, bottom - height)
        return result
    }

    static func adjustedWindowFrame(
        _ frame: CGRect,
        screen: CGRect,
        visibleFrame: CGRect,
        taskbar: CGRect,
        primaryScreen: CGRect
    ) -> CGRect? {
        let cgScreen = cgBounds(screenFrame: screen, primaryScreenFrame: primaryScreen)
        let cgBar = cgBounds(screenFrame: taskbar, primaryScreenFrame: primaryScreen)
        guard let overlappingFrame = frameAboveTaskbar(frame, screen: cgScreen, taskbar: cgBar) else {
            return nil
        }
        if isZoomedFrame(frame, visibleFrame: visibleFrame),
           let tiledFrame = constrainedFrame(
            axFrame: frame,
            visibleFrame: visibleFrame,
            primaryScreenHeight: primaryScreen.height,
            taskbarTop: taskbar.maxY
           ) {
            return tiledFrame
        }
        return overlappingFrame
    }

    static func mergeWindows(axWindows: [WindowInfo], cgWindows: [WindowInfo]) -> [WindowInfo] {
        var result: [WindowInfo] = []
        var seenIDs = Set<CGWindowID>()

        for axWindow in axWindows {
            if axWindow.isValid && !seenIDs.contains(axWindow.windowID) {
                seenIDs.insert(axWindow.windowID)
                result.append(axWindow)
            }
        }

        for cgWindow in cgWindows {
            if !seenIDs.contains(cgWindow.windowID) {
                seenIDs.insert(cgWindow.windowID)
                result.append(cgWindow)
            }
        }

        return result
    }

    static func sortGroups(_ groups: [AppGroup], pinnedIDs: [String]) -> [AppGroup] {
        groups.sorted { lhs, rhs in
            let lhsIsPinned = pinnedIDs.contains(lhs.bundleIdentifier)
            let rhsIsPinned = pinnedIDs.contains(rhs.bundleIdentifier)
            if lhsIsPinned && rhsIsPinned {
                let li = pinnedIDs.firstIndex(of: lhs.bundleIdentifier) ?? Int.max
                let ri = pinnedIDs.firstIndex(of: rhs.bundleIdentifier) ?? Int.max
                return li < ri
            }
            if lhsIsPinned { return true }
            if rhsIsPinned { return false }
            return lhs.insertionOrder < rhs.insertionOrder
        }
    }

    static func closedAppCandidates(
        from groups: [AppGroup],
        previousBundlesWithWindows: Set<String>,
        ownBundleID: String?,
        neverQuitBundleIDs: Set<String>,
        isAlive: (AppGroup) -> Bool = { _ in true }
    ) -> [AppGroup] {
        groups.filter { group in
            guard isAlive(group), group.windows.isEmpty, !group.isLaunching else { return false }
            guard group.bundleIdentifier != ownBundleID else { return false }
            guard group.bundleIdentifier != "com.apple.finder" else { return false }
            guard !previousBundlesWithWindows.contains(group.bundleIdentifier) else { return false }
            guard !neverQuitBundleIDs.contains(group.bundleIdentifier) else { return false }
            return true
        }
    }

    static func keepGroupAfterRebuild(
        _ group: AppGroup,
        previousBundlesWithWindows: Set<String>,
        currentBundleIDs: Set<String>,
        pinnedBundleIDs: Set<String>,
        keepRunningEmptyGroups: Bool = false
    ) -> Bool {
        if !group.windows.isEmpty || pinnedBundleIDs.contains(group.bundleIdentifier) || group.isLaunching {
            return true
        }
        if keepRunningEmptyGroups && group.runningApplication?.isTerminated == false {
            return true
        }
        guard previousBundlesWithWindows.contains(group.bundleIdentifier) else { return false }
        return currentBundleIDs.contains(group.bundleIdentifier)
    }

    static func shouldKeepLaunching(
        hasWindows: Bool,
        startedAt: Date,
        now: Date,
        grace: TimeInterval
    ) -> Bool {
        !hasWindows && now.timeIntervalSince(startedAt) < grace
    }

    static func isZoomedFrame(_ frame: CGRect, visibleFrame: CGRect) -> Bool {
        let widthRatio = frame.width / visibleFrame.width
        let heightRatio = frame.height / visibleFrame.height
        return widthRatio >= 0.98 && heightRatio >= 0.98
    }

    // AX frames use a top-left origin on the primary screen; AppKit uses bottom-left.
    static func cocoaFrame(fromAX frame: CGRect, primaryScreenHeight: CGFloat) -> CGRect {
        CGRect(x: frame.minX, y: primaryScreenHeight - frame.maxY, width: frame.width, height: frame.height)
    }

    // Shortens a window whose bottom edge dips behind the taskbar. The gap between the
    // window top and the visible area (macOS tiling margin, 0 when zoomed) is mirrored
    // above the taskbar so tiled windows keep an even margin.
    static func constrainedFrame(
        axFrame: CGRect,
        visibleFrame: CGRect,
        primaryScreenHeight: CGFloat,
        taskbarTop: CGFloat,
        minimumHeight: CGFloat = 100
    ) -> CGRect? {
        let bottom = primaryScreenHeight - axFrame.maxY
        guard bottom < taskbarTop else { return nil }
        let visibleTop = primaryScreenHeight - visibleFrame.maxY
        let gap = max(0, axFrame.minY - visibleTop)
        let targetHeight = primaryScreenHeight - taskbarTop - gap - axFrame.minY
        guard targetHeight >= minimumHeight, abs(axFrame.height - targetHeight) > 1 else { return nil }
        var frame = axFrame
        frame.size.height = targetHeight
        return frame
    }

    static func coverageRatio(_ frame: CGRect, in screen: CGRect) -> CGFloat {
        let intersection = frame.intersection(screen)
        let area = screen.width * screen.height
        guard area > 0 else { return 0 }
        return (intersection.width * intersection.height) / area
    }

    static func cgBounds(screenFrame: CGRect, primaryScreenFrame: CGRect) -> CGRect {
        CGRect(
            x: screenFrame.minX,
            y: primaryScreenFrame.height - screenFrame.maxY,
            width: screenFrame.width,
            height: screenFrame.height
        )
    }

    struct InsertionOrderResolver {
        private(set) var nextOrder: Int
        private(set) var savedOrders: [String: (order: Int, savedAt: Date)]

        init(nextOrder: Int, savedOrders: [String: (order: Int, savedAt: Date)]) {
            self.nextOrder = nextOrder
            self.savedOrders = savedOrders
        }

        mutating func order(for bundleID: String, existing: Int?, now: Date, ttl: TimeInterval) -> Int {
            if let existing {
                return existing
            }
            if let saved = savedOrders[bundleID], now.timeIntervalSince(saved.savedAt) <= ttl {
                savedOrders.removeValue(forKey: bundleID)
                return saved.order
            }
            let order = nextOrder
            nextOrder += 1
            return order
        }
    }

    struct ReorderResult {
        let groups: [AppGroup]
        let nextOrder: Int?
        let pinnedBundleIDs: [String]?

        var didReorder: Bool { nextOrder != nil }
    }

    static func reorderGroups(
        _ groups: [AppGroup],
        from sourceIndex: Int,
        to destinationIndex: Int,
        pinnedIDs: [String]
    ) -> ReorderResult {
        guard sourceIndex < groups.count, destinationIndex <= groups.count, sourceIndex != destinationIndex else {
            return ReorderResult(groups: groups, nextOrder: nil, pinnedBundleIDs: nil)
        }

        var result = groups
        let group = result.remove(at: sourceIndex)
        let adjustedDest = sourceIndex < destinationIndex ? destinationIndex - 1 : destinationIndex
        result.insert(group, at: adjustedDest)

        var updatedPinnedIDs: [String]? = nil
        if pinnedIDs.contains(group.bundleIdentifier) {
            let pinnedCount = pinnedIDs.count
            if destinationIndex <= pinnedCount {
                var updated = pinnedIDs
                updated.removeAll { $0 == group.bundleIdentifier }
                let clampedIndex = min(destinationIndex, updated.count)
                updated.insert(group.bundleIdentifier, at: clampedIndex)
                updatedPinnedIDs = updated
            }
        }

        for i in result.indices {
            result[i].insertionOrder = i
        }

        return ReorderResult(groups: result, nextOrder: result.count, pinnedBundleIDs: updatedPinnedIDs)
    }

    static func closingEmptyGroups(
        _ groups: [AppGroup],
        pinnedBundleIDs: [String],
        keepRunningEmptyGroups: Bool = false
    ) -> (groups: [AppGroup], closed: [AppGroup]) {
        var result = groups
        var closed: [AppGroup] = []
        result.removeAll { group in
            if group.windows.isEmpty && !pinnedBundleIDs.contains(group.bundleIdentifier) {
                closed.append(group)
                if keepRunningEmptyGroups && group.runningApplication?.isTerminated == false {
                    return false
                }
                return true
            }
            return false
        }
        return (result, closed)
    }

    static func removingWindow(
        _ windowID: CGWindowID,
        from groups: [AppGroup],
        pinnedBundleIDs: [String],
        keepRunningEmptyGroups: Bool = false
    ) -> (groups: [AppGroup], closed: [AppGroup]) {
        var result = groups
        for i in result.indices {
            result[i].windows.removeAll { $0.windowID == windowID }
        }
        return closingEmptyGroups(result, pinnedBundleIDs: pinnedBundleIDs, keepRunningEmptyGroups: keepRunningEmptyGroups)
    }

    struct WindowMissTracker {
        private(set) var missCounts: [CGWindowID: Int] = [:]
        let maxMissesBeforeRemove: Int

        init(maxMissesBeforeRemove: Int) {
            self.maxMissesBeforeRemove = maxMissesBeforeRemove
        }

        mutating func hit(windowID: CGWindowID) {
            missCounts.removeValue(forKey: windowID)
        }

        mutating func miss(windowID: CGWindowID) -> Bool {
            let misses = (missCounts[windowID] ?? 0) + 1
            missCounts[windowID] = misses
            return misses >= maxMissesBeforeRemove
        }

        mutating func prune(keeping liveWindowIDs: Set<CGWindowID>) {
            missCounts = missCounts.filter { liveWindowIDs.contains($0.key) }
        }
    }
}
