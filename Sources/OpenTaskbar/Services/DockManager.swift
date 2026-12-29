import Foundation

final class DockManager {
    static let shrunkTileSize: Double = 1

    struct DockState: Equatable {
        var autohide: Bool
        var autohideDelay: Double?
        // nil: not recorded (leave the Dock's size alone); 0: the key was unset (delete it).
        var tileSize: Double?

        init(autohide: Bool, autohideDelay: Double?, tileSize: Double? = nil) {
            self.autohide = autohide
            self.autohideDelay = autohideDelay
            self.tileSize = tileSize
        }

        init(dict: [String: Any]) {
            autohide = (dict["autohide"] as? Bool) ?? false
            if let delay = dict["autohide-delay"] as? Double {
                autohideDelay = delay
            } else if let delay = dict["autohide-delay"] as? NSNumber {
                autohideDelay = delay.doubleValue
            } else {
                autohideDelay = nil
            }
            tileSize = DockManager.tileSizeValue(from: dict)
        }

        var asDictionary: [String: Any] {
            var dict: [String: Any] = ["autohide": autohide]
            if let autohideDelay {
                dict["autohide-delay"] = autohideDelay
            }
            if let tileSize {
                dict["tilesize"] = tileSize
            }
            return dict
        }

        func restoreCommandArgs(for domain: String) -> [[String]] {
            var commands: [[String]] = [
                ["write", domain, "autohide", "-bool", autohide ? "true" : "false"]
            ]
            if let autohideDelay {
                commands.append(["write", domain, "autohide-delay", "-float", "\(autohideDelay)"])
            } else {
                commands.append(["delete", domain, "autohide-delay"])
            }
            if let tileSize {
                commands.append(tileSize > 0
                    ? ["write", domain, "tilesize", "-float", "\(tileSize)"]
                    : ["delete", domain, "tilesize"])
            }
            return commands
        }
    }

    private(set) var savedState: [String: Any] = [:]
    private let defaultsPath: String

    init(defaultsPath: String? = nil) {
        if let defaultsPath {
            self.defaultsPath = defaultsPath
        } else {
            self.defaultsPath = FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent(".config/opentaskbar/dock-state.plist").path
        }
    }

    func hideDock(shrinkDockInMissionControl: Bool = false) {
        if !hasSavedState() {
            saveCurrentDockState()
        } else {
            loadStateFromFile()
        }
        runDefaults(["write", "com.apple.dock", "autohide", "-bool", "true"])
        runDefaults(["write", "com.apple.dock", "autohide-delay", "-float", "1000"])
        if shrinkDockInMissionControl {
            _ = shrinkDockForMissionControl()
        }
        restartDock()
    }

    func applyDockShrink(enabled: Bool) {
        guard hasSavedState() else { return }
        loadStateFromFile()
        let changed = enabled ? shrinkDockForMissionControl() : restoreTileSizeFromShrink()
        if changed {
            restartDock()
        }
    }

    @discardableResult
    private func shrinkDockForMissionControl() -> Bool {
        if savedState["tilesize"] == nil {
            savedState["tilesize"] = currentTileSize()
            writeSavedState()
        }
        guard abs(currentTileSize() - Self.shrunkTileSize) > 0.001 else { return false }
        runDefaults(["write", "com.apple.dock", "tilesize", "-float", "\(Self.shrunkTileSize)"])
        return true
    }

    @discardableResult
    private func restoreTileSizeFromShrink() -> Bool {
        guard let savedTile = Self.tileSizeValue(from: savedState) else { return false }
        var changed = false
        if abs(currentTileSize() - Self.shrunkTileSize) <= 0.001 {
            runDefaults(savedTile > 0
                ? ["write", "com.apple.dock", "tilesize", "-float", "\(savedTile)"]
                : ["delete", "com.apple.dock", "tilesize"])
            changed = true
        }
        savedState.removeValue(forKey: "tilesize")
        writeSavedState()
        return changed
    }

    private func currentTileSize() -> Double {
        Double(shellReadDefaults("read", "com.apple.dock", "tilesize") ?? "") ?? 0
    }

    func autoHideDock() {
        if !hasSavedState() {
            saveCurrentDockState()
        }
        runDefaults(["write", "com.apple.dock", "autohide", "-bool", "true"])
        restartDock()
    }

    func hasSavedState() -> Bool {
        FileManager.default.fileExists(atPath: defaultsPath)
    }

    func restoreDock() {
        if savedState.isEmpty {
            loadStateFromFile()
        }

        let state = Self.restoreState(from: savedState, currentTileSize: currentTileSize())
        for args in state.restoreCommandArgs(for: "com.apple.dock") {
            runDefaults(args)
        }

        deleteSavedState()
        restartDock()
    }

    static func restoreState(from saved: [String: Any], currentTileSize: Double) -> DockState {
        var dict = saved
        if tileSizeValue(from: dict) != nil,
           abs(currentTileSize - shrunkTileSize) > 0.001 {
            dict.removeValue(forKey: "tilesize")
        }
        return DockState(dict: dict)
    }

    static func tileSizeValue(from dict: [String: Any]) -> Double? {
        if let number = dict["tilesize"] as? NSNumber {
            return number.doubleValue
        }
        return dict["tilesize"] as? Double
    }

    private func deleteSavedState() {
        try? FileManager.default.removeItem(atPath: defaultsPath)
        savedState = [:]
    }

    func loadStateFromFile() {
        guard FileManager.default.fileExists(atPath: defaultsPath) else { return }
        guard let saved = NSDictionary(contentsOfFile: defaultsPath) as? [String: Any] else { return }
        savedState = saved
    }

    func saveCurrentDockState() {
        savedState = [
            "autohide": shellReadDefaults("read", "com.apple.dock", "autohide") == "1",
            "autohide-delay": Double(shellReadDefaults("read", "com.apple.dock", "autohide-delay") ?? "0.5") ?? 0.5
        ]
        writeSavedState()
    }

    private func writeSavedState() {
        let dir = (defaultsPath as NSString).deletingLastPathComponent
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        (savedState as NSDictionary).write(toFile: defaultsPath, atomically: true)
    }

    private func runDefaults(_ args: [String]) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/defaults")
        process.arguments = args
        try? process.run()
        process.waitUntilExit()
    }

    // shortcut: a fixed settle time measured on macOS 27 (the Dock ignored the Apps toggle for
    // ~2-3 s after `killall Dock`); upgrade to a real readiness signal if one becomes available.
    static let restartSettleTime: TimeInterval = 3
    private(set) static var lastRestart: Date?

    static func delayUntilReady(now: Date = Date(), lastRestart: Date? = DockManager.lastRestart) -> TimeInterval {
        guard let lastRestart else { return 0 }
        return max(0, restartSettleTime - now.timeIntervalSince(lastRestart))
    }

    private func restartDock() {
        runKillall(["Dock"])
        Self.lastRestart = Date()
        // On macOS 26 the Apps view is rendered by Spotlight through an XPC connection to
        // Dock's com.apple.dock.spotlight service. Restarting Dock interrupts that connection
        // and Spotlight does not always reconnect, which silently breaks Apps.app toggles
        // ("No session to send message with"). Bounce Spotlight so it reconnects to the new Dock.
        runKillall(["Spotlight"])
    }

    private func runKillall(_ names: [String]) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/killall")
        process.arguments = names
        try? process.run()
        process.waitUntilExit()
    }

    private func shellReadDefaults(_ args: String...) -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/defaults")
        process.arguments = args

        let pipe = Pipe()
        process.standardOutput = pipe

        do {
            try process.run()
            process.waitUntilExit()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            return String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
        } catch {
            return nil
        }
    }
}
