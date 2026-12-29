import AppKit

// Takes the .canJoinAllSpaces taskbar panel off fullscreen-app Spaces, so it never flashes over a
// fullscreen app while still sliding with every desktop Space. macOS has no public per-Space API;
// the private CGS calls are loaded via dlsym and callers fall back to alpha hiding when missing.
// (Adding a window to other desktop Spaces or moving it there has no visible effect on macOS 27,
// so the panel stays sticky and is only removed from fullscreen Spaces.)
enum SpaceMembership {
    struct DisplaySpaces: Equatable {
        var desktop: [UInt64]
        var fullscreen: [UInt64]
        var current: UInt64?

        var isFullscreenActive: Bool { current.map(fullscreen.contains) ?? false }
    }

    private static let desktopType = 0
    private static let fullscreenType = 4

    static func displaySpaces(from managed: [[String: Any]], displayUUID: String) -> DisplaySpaces? {
        guard let entry = managed.first(where: { $0["Display Identifier"] as? String == displayUUID })
            ?? managed.first(where: { $0["Display Identifier"] as? String == "Main" })
        else { return nil }

        var result = DisplaySpaces(desktop: [], fullscreen: [], current: nil)
        for case let space as [String: Any] in entry["Spaces"] as? [Any] ?? [] {
            guard let id = (space["ManagedSpaceID"] as? NSNumber)?.uint64Value,
                  let type = space["type"] as? Int
            else { continue }
            if type == desktopType { result.desktop.append(id) }
            if type == fullscreenType { result.fullscreen.append(id) }
        }
        result.current = ((entry["Current Space"] as? [String: Any])?["ManagedSpaceID"] as? NSNumber)?.uint64Value
        return result
    }

    // MARK: private API

    private typealias MainConnectionID = @convention(c) () -> Int32
    private typealias CopyManagedDisplaySpaces = @convention(c) (Int32) -> Unmanaged<CFArray>?
    private typealias WindowsToSpaces = @convention(c) (Int32, CFArray, CFArray) -> Void
    private typealias SpacesForWindows = @convention(c) (Int32, Int32, CFArray) -> Unmanaged<CFArray>?

    private struct API {
        let connection: Int32
        let copySpaces: CopyManagedDisplaySpaces
        let add: WindowsToSpaces
        let remove: WindowsToSpaces
        let spacesForWindows: SpacesForWindows?
    }

    private static let api: API? = {
        let rtldDefault = UnsafeMutableRawPointer(bitPattern: -2)
        guard let main = dlsym(rtldDefault, "CGSMainConnectionID"),
              let copy = dlsym(rtldDefault, "CGSCopyManagedDisplaySpaces"),
              let add = dlsym(rtldDefault, "CGSAddWindowsToSpaces"),
              let remove = dlsym(rtldDefault, "CGSRemoveWindowsFromSpaces")
        else { return nil }
        return API(
            connection: unsafeBitCast(main, to: MainConnectionID.self)(),
            copySpaces: unsafeBitCast(copy, to: CopyManagedDisplaySpaces.self),
            add: unsafeBitCast(add, to: WindowsToSpaces.self),
            remove: unsafeBitCast(remove, to: WindowsToSpaces.self),
            spacesForWindows: dlsym(rtldDefault, "CGSCopySpacesForWindows").map { unsafeBitCast($0, to: SpacesForWindows.self) }
        )
    }()

    static var isAvailable: Bool { api != nil }

    static var supportsOtherSpaceWindows: Bool { api?.spacesForWindows != nil }

    static func spaces(for screen: NSScreen) -> DisplaySpaces? {
        guard let api,
              let uuidRef = CGDisplayCreateUUIDFromDisplayID(screen.displayID)?.takeRetainedValue(),
              let managed = api.copySpaces(api.connection)?.takeRetainedValue() as? [[String: Any]]
        else { return nil }
        return displaySpaces(from: managed, displayUUID: CFUUIDCreateString(nil, uuidRef) as String)
    }

    // Whether a window is placed on any Space (all-Spaces mask). Without the private call, no
    // window counts, which keeps the taskbar to the current Space as before.
    static func isOnASpace(_ windowID: CGWindowID) -> Bool {
        guard let api, let query = api.spacesForWindows,
              let spaces = query(api.connection, 0x7, [NSNumber(value: windowID)] as CFArray)?.takeRetainedValue()
        else { return false }
        return CFArrayGetCount(spaces) > 0
    }

    static func setPresence(_ present: Bool, windowNumber: Int, spaces: [UInt64]) {
        guard let api, !spaces.isEmpty else { return }
        let windows = [NSNumber(value: windowNumber)] as CFArray
        let ids = spaces.map { NSNumber(value: $0) } as CFArray
        (present ? api.add : api.remove)(api.connection, windows, ids)
    }
}
