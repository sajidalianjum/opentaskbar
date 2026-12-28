import Foundation

final class DockManager {
    struct DockState: Equatable {
        var autohide: Bool
        var autohideDelay: Double?
        // nil: not recorded (leave the Dock's size alone); 0: the key was unset (delete it).
        var tileSize: Double?
        // nil: not recorded; "": the key was unset (delete it).
        var orientation: String?

        init(autohide: Bool, autohideDelay: Double?, tileSize: Double? = nil, orientation: String? = nil) {
            self.autohide = autohide
            self.autohideDelay = autohideDelay
            self.tileSize = tileSize
            self.orientation = orientation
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
            tileSize = (dict["tilesize"] as? NSNumber)?.doubleValue
            orientation = dict["orientation"] as? String
        }

        var asDictionary: [String: Any] {
            var dict: [String: Any] = ["autohide": autohide]
            if let autohideDelay {
                dict["autohide-delay"] = autohideDelay
            }
            if let tileSize {
                dict["tilesize"] = tileSize
            }
            if let orientation {
                dict["orientation"] = orientation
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
            if let orientation {
                commands.append(orientation.isEmpty
                    ? ["delete", domain, "orientation"]
                    : ["write", domain, "orientation", "-string", orientation])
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

    func hideDock() {
        if !hasSavedState() {
            saveCurrentDockState()
        } else {
            recordMissingDockState()
        }
        runDefaults(["write", "com.apple.dock", "autohide", "-bool", "true"])
        runDefaults(["write", "com.apple.dock", "autohide-delay", "-float", "1000"])
        // Mission Control always shows the Dock; at size 1 it is only a sliver (smaller is ignored),
        // and at the bottom that sliver sits behind the taskbar.
        runDefaults(["write", "com.apple.dock", "tilesize", "-float", "1"])
        runDefaults(["write", "com.apple.dock", "orientation", "-string", "bottom"])
        restartDock()
    }

    /// A state file from an older build lacks the size and position; record the current ones before changing them.
    func recordMissingDockState() {
        loadStateFromFile()
        guard savedState["tilesize"] == nil || savedState["orientation"] == nil else { return }
        if savedState["tilesize"] == nil { savedState["tilesize"] = currentTileSize() }
        if savedState["orientation"] == nil { savedState["orientation"] = currentOrientation() }
        writeSavedState()
    }

    private func currentOrientation() -> String {
        shellReadDefaults("read", "com.apple.dock", "orientation") ?? ""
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

        let state = DockState(dict: savedState)
        for args in state.restoreCommandArgs(for: "com.apple.dock") {
            runDefaults(args)
        }

        deleteSavedState()
        restartDock()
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
            "autohide-delay": Double(shellReadDefaults("read", "com.apple.dock", "autohide-delay") ?? "0.5") ?? 0.5,
            "tilesize": currentTileSize(),
            "orientation": currentOrientation()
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
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/killall")
        process.arguments = ["Dock"]
        try? process.run()
        process.waitUntilExit()
        Self.lastRestart = Date()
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
