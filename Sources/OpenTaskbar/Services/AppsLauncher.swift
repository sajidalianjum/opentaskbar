import AppKit

// macOS 26's Apps view lives in the Spotlight process and is toggled by the Dock. OpenTaskbar
// restarts the Dock at launch to hide it, which interrupts Spotlight's XPC connection to the
// Dock's com.apple.dock.spotlight service; if Spotlight does not reconnect, Dock drops every
// Apps toggle ("No session to send message with"). Opening the view normally takes ~50 ms,
// while closing takes ~0.8 s and Dock ignores toggles sent during that transition.
// This controller talks to Dock directly, tracks real visibility via Spotlight's windows, and
// queues the latest intent across transitions so rapid clicks never get lost.
final class AppsLauncher {
    static let shared = AppsLauncher()

    private init() {}

    private typealias CoreDockSendNotificationFn = @convention(c) (CFString, UnsafeMutableRawPointer?) -> Int32

    private static let toggleNotification = "com.apple.launchpad.toggle" as CFString
    private static let spotlightBundleID = "com.apple.Spotlight"
    private static let pollInterval: TimeInterval = 0.05
    private static let openTimeout: TimeInterval = 0.4
    private static let closeTimeout: TimeInterval = 1.6
    private static let spotlightReconnectDelay: TimeInterval = 1.2
    private static let maxOpenRecoveries = 3
    private static let maxCloseRetries = 2

    private static let sendNotification: CoreDockSendNotificationFn? = {
        let rtldDefault = UnsafeMutableRawPointer(bitPattern: -2)
        guard let symbol = dlsym(rtldDefault, "CoreDockSendNotification") else { return nil }
        return unsafeBitCast(symbol, to: CoreDockSendNotificationFn.self)
    }()

    private var targetOpen = false
    private var inFlight = false
    private var inFlightTargetOpen = false
    private var inFlightStart = Date()
    private var pendingWork: DispatchWorkItem?
    private var scheduleGeneration = 0
    private var openRecoveryAttempts = 0
    private var closeRetryAttempts = 0

    static var isAvailable: Bool {
        sendNotification != nil
    }

    func toggle() {
        if !inFlight && pendingWork == nil {
            targetOpen = isAppsViewVisible()
            openRecoveryAttempts = 0
            closeRetryAttempts = 0
        }
        targetOpen.toggle()
        reconcile()
    }

    private func reconcile() {
        guard !inFlight, pendingWork == nil else { return }
        let observed = isAppsViewVisible()
        guard targetOpen != observed else {
            openRecoveryAttempts = 0
            closeRetryAttempts = 0
            return
        }
        if targetOpen {
            let delay = DockManager.delayUntilReady()
            if delay > 0 {
                schedule(after: delay) { [weak self] in self?.reconcile() }
                return
            }
        }
        sendToggle()
        inFlight = true
        inFlightTargetOpen = targetOpen
        inFlightStart = Date()
        schedule(after: Self.pollInterval) { [weak self] in self?.poll() }
    }

    private func poll() {
        guard inFlight else { return }
        let observed = isAppsViewVisible()
        if observed == inFlightTargetOpen {
            inFlight = false
            if inFlightTargetOpen {
                openRecoveryAttempts = 0
            } else {
                closeRetryAttempts = 0
            }
            reconcile()
            return
        }
        let timeout = inFlightTargetOpen ? Self.openTimeout : Self.closeTimeout
        if Date().timeIntervalSince(inFlightStart) >= timeout {
            inFlight = false
            if inFlightTargetOpen {
                handleOpenTimeout()
            } else {
                handleCloseTimeout()
            }
            return
        }
        schedule(after: Self.pollInterval) { [weak self] in self?.poll() }
    }

    private func handleOpenTimeout() {
        let observed = isAppsViewVisible()
        if targetOpen == observed {
            reconcile()
            return
        }
        guard targetOpen else {
            reconcile()
            return
        }
        if openRecoveryAttempts == 0 {
            openRecoveryAttempts = 1
            Logger.shared.log("Apps view did not open; restarting Spotlight to restore its Dock connection")
            restartSpotlight { [weak self] in
                self?.reconcile()
            }
        } else if openRecoveryAttempts < Self.maxOpenRecoveries {
            openRecoveryAttempts += 1
            Logger.shared.log("Apps view still did not open; retrying toggle (attempt \(openRecoveryAttempts))")
            schedule(after: 0.35) { [weak self] in self?.reconcile() }
        } else {
            Logger.shared.log("Apps view still did not open after \(openRecoveryAttempts) attempts")
            openRecoveryAttempts = 0
        }
    }

    private func handleCloseTimeout() {
        let observed = isAppsViewVisible()
        if targetOpen == observed || targetOpen {
            reconcile()
            return
        }
        guard closeRetryAttempts < Self.maxCloseRetries else {
            Logger.shared.log("Apps view still did not close after \(closeRetryAttempts + 1) attempts")
            closeRetryAttempts = 0
            return
        }
        closeRetryAttempts += 1
        reconcile()
    }

    private func sendToggle() {
        let status = Self.sendNotification?(Self.toggleNotification, nil) ?? -1
        if status != 0 {
            Logger.shared.log("Apps toggle notification failed with status \(status)")
        }
    }

    private func restartSpotlight(completion: @escaping () -> Void) {
        let previousPID = spotlightPID()
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/killall")
        process.arguments = ["Spotlight"]
        try? process.run()
        process.waitUntilExit()
        waitForSpotlight(previousPID: previousPID, deadline: Date().addingTimeInterval(2), completion: completion)
    }

    private func waitForSpotlight(previousPID: pid_t?, deadline: Date, completion: @escaping () -> Void) {
        if let pid = spotlightPID(), pid != previousPID {
            schedule(after: Self.spotlightReconnectDelay) { completion() }
        } else if Date() < deadline {
            schedule(after: Self.pollInterval) { [weak self] in
                self?.waitForSpotlight(previousPID: previousPID, deadline: deadline, completion: completion)
            }
        } else {
            schedule(after: 0) { completion() }
        }
    }

    private func schedule(after delay: TimeInterval, _ action: @escaping () -> Void) {
        pendingWork?.cancel()
        scheduleGeneration += 1
        let generation = scheduleGeneration
        let item = DispatchWorkItem { [weak self] in
            guard let self, self.scheduleGeneration == generation else { return }
            self.pendingWork = nil
            action()
        }
        pendingWork = item
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: item)
    }

    private func spotlightPID() -> pid_t? {
        NSRunningApplication.runningApplications(withBundleIdentifier: Self.spotlightBundleID).first?.processIdentifier
    }

    private func isAppsViewVisible() -> Bool {
        guard let pid = spotlightPID() else { return false }
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.25)
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(app, kAXWindowsAttribute as CFString, &value) == .success,
              let windows = value as? [AXUIElement]
        else { return false }
        return !windows.isEmpty
    }
}
