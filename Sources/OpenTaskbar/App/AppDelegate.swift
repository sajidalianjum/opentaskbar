import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var taskbarPanels: [CGDirectDisplayID: TaskbarPanel] = [:]
    private var spaceSyncTimer: Timer?
    private var revealMonitor: Any?
    private var spaceChangeObserver: NSObjectProtocol?
    private var concealTimer: Timer?
    private let windowManager = WindowManager()
    private let dockManager = DockManager()
    private let crashGuard: CrashGuard
    private let settings = TaskbarSettings.shared
    private var statusItem: NSStatusItem?
    private var permissionsCheckTimer: Timer?
    private var holdsInstanceLock = false

    override init() {
        crashGuard = CrashGuard(dockManager: dockManager)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        Logger.shared.log("Launching OpenTaskbar (pid \(ProcessInfo.processInfo.processIdentifier), bundle \(Bundle.main.bundleIdentifier ?? "unknown"), path \(Bundle.main.bundleURL.path), version \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "unknown"))")

        guard SingleInstanceLock.acquire() else {
            Logger.shared.log("Another OpenTaskbar instance already holds the lock; terminating this launch")
            NSApp.terminate(nil)
            return
        }
        holdsInstanceLock = true
        ProcessInfo.processInfo.disableSuddenTermination()

        crashGuard.install()

        let permissions = PermissionsManager.shared
        if !permissions.isAccessibilityGranted {
            Logger.shared.log("Accessibility permission not granted; prompting and polling every 2s. If you already granted it, the grant may be stale after an update — run: tccutil reset Accessibility com.opentaskbar.app")
            permissions.requestAccessibility()
            setupPermissionPendingStatusItem()
            startPermissionsPolling()
        } else {
            setupApp()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        Logger.shared.log("OpenTaskbar terminating")
        guard holdsInstanceLock else { return }
        if dockManager.hasSavedState() {
            dockManager.restoreDock()
        }
        CrashGuard.markCleanExit()
        SingleInstanceLock.release()
        holdsInstanceLock = false
        ProcessInfo.processInfo.enableSuddenTermination()
    }

    private func setupApp() {
        Logger.shared.log("Accessibility granted; setting up taskbar panels and status item")
        let crashed = !CrashGuard.isCleanExit() && dockManager.hasSavedState()

        if crashed {
            dockManager.restoreDock()
            CrashGuard.clearCleanExit()

            let alert = NSAlert()
            alert.messageText = L10n.unexpectedExitTitle
            alert.informativeText = L10n.dockRestoredMessage
            alert.addButton(withTitle: L10n.launchOpenTaskbar)
            alert.addButton(withTitle: L10n.quit)
            alert.alertStyle = .informational

            let response = alert.runModal()
            if response == .alertSecondButtonReturn {
                NSApp.terminate(nil)
                return
            }
        }

        // The previous run is now accounted for. Clear the marker so a later hard
        // crash is detected even after a run that started cleanly.
        CrashGuard.clearCleanExit()

        if settings.launchAtLogin {
            LoginItemManager.setLaunchAtLogin(true)
        }
        dockManager.hideDock(shrinkDockInMissionControl: settings.shrinkDockInMissionControl)
        createTaskbarPanels()
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? ""
        let askedKey = "screenRecordingRequestedForBuild"
        if PermissionsManager.shouldAskForScreenRecording(
            showThumbnails: settings.showThumbnails,
            granted: PermissionsManager.shared.isScreenRecordingGranted,
            askedForBuild: UserDefaults.standard.string(forKey: askedKey),
            currentBuild: build
        ) {
            UserDefaults.standard.set(build, forKey: askedKey)
            PermissionsManager.shared.requestScreenRecording()
        }
        windowManager.start()
        setupStatusItem()
        setupAutoUpdate()

        NotificationCenter.default.addObserver(
            forName: TaskbarSettings.settingsDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self else { return }
            self.rebuildStatusMenu()
            self.dockManager.applyDockShrink(enabled: self.settings.shrinkDockInMissionControl)
            self.updateFullscreenReveal()
        }
    }

    private var lastAutoCheckSetting: Bool?

    private func setupAutoUpdate() {
        lastAutoCheckSetting = settings.autoCheckForUpdates

        UpdateManager.shared.onStatusChange = { [weak self] _ in
            self?.rebuildStatusMenu()
        }
        // Enabling or disabling automatic checks has to reschedule the launch
        // check, which lives in the updater.
        NotificationCenter.default.addObserver(
            forName: TaskbarSettings.settingsDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self, self.lastAutoCheckSetting != self.settings.autoCheckForUpdates else { return }
            self.lastAutoCheckSetting = self.settings.autoCheckForUpdates
            UpdateManager.shared.start()
            self.rebuildStatusMenu()
        }
        // Restoring the Dock before exiting keeps the new instance's hide/show
        // cycle intact: it re-saves state and hides the Dock again on launch.
        UpdateManager.shared.onReadyToRelaunch = { [weak self] in
            guard let self else { return }
            Logger.shared.log("Update staged; restoring the Dock and terminating for relaunch")
            self.dockManager.restoreDock()
            NSApp.terminate(nil)
        }
        UpdatePresenter.shared.start()
        UpdateManager.shared.start()
    }

    private func createTaskbarPanels() {
        windowManager.onAppGroupsChanged = { [weak self] in
            guard let self else { return }
            for panel in self.taskbarPanels.values {
                panel.reloadContent()
            }
        }
        windowManager.onFullscreenScreensChanged = { [weak self] screens in
            self?.updatePanelVisibility(fullscreenScreens: screens)
        }

        if SpaceMembership.isAvailable {
            spaceSyncTimer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
                self?.taskbarPanels.values.forEach { $0.syncSpaces() }
            }
            spaceSyncTimer?.tolerance = 0.05
        }

        for screen in NSScreen.screens {
            let panel = TaskbarPanel(screen: screen, windowManager: windowManager)
            taskbarPanels[screen.displayID] = panel
            panel.orderFront(nil)
            panel.syncSpaces()
        }
        updateFullscreenReveal()

        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.updatePanelsForScreenChanges()
        }
    }

    private func screen(for displayID: CGDirectDisplayID) -> NSScreen? {
        NSScreen.screens.first { $0.displayID == displayID }
    }

    private var isFullscreenRevealActive: Bool {
        SpaceMembership.isAvailable && settings.hideOnFullscreen && settings.revealTaskbarOnFullscreenEdge
    }

    private func updateFullscreenReveal() {
        if isFullscreenRevealActive {
            if revealMonitor == nil {
                // Global monitors see the pointer while a fullscreen app (another process) is in front.
                revealMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved, .leftMouseDragged]) { [weak self] _ in
                    self?.revealIfPointerAtBottomEdge()
                }
            }
            if spaceChangeObserver == nil {
                spaceChangeObserver = NSWorkspace.shared.notificationCenter.addObserver(
                    forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main
                ) { [weak self] _ in
                    self?.concealRevealedPanels(force: true)
                }
            }
        } else {
            if let revealMonitor {
                NSEvent.removeMonitor(revealMonitor)
                self.revealMonitor = nil
            }
            if let spaceChangeObserver {
                NSWorkspace.shared.notificationCenter.removeObserver(spaceChangeObserver)
                self.spaceChangeObserver = nil
            }
            concealRevealedPanels(force: true)
        }
    }

    private func revealIfPointerAtBottomEdge() {
        guard isFullscreenRevealActive else { return }
        let mouse = NSEvent.mouseLocation
        let screenFrames = NSScreen.screens.map(\.frame)
        for (displayID, panel) in taskbarPanels where panel.revealedSpace == nil {
            guard let screen = screen(for: displayID),
                  FullscreenReveal.shouldReveal(mouse: mouse, screenFrame: screen.frame, otherScreenFrames: screenFrames),
                  let space = FullscreenReveal.activeFullscreenSpace(from: SpaceMembership.spaces(for: screen))
            else { continue }
            panel.reveal(in: space, on: screen)
            if concealTimer == nil {
                let timer = Timer(timeInterval: 0.15, repeats: true) { [weak self] _ in
                    self?.concealRevealedPanels(force: false)
                }
                RunLoop.main.add(timer, forMode: .common)
                concealTimer = timer
            }
        }
    }

    private func concealRevealedPanels(force: Bool) {
        let mouse = NSEvent.mouseLocation
        // The revealed bar plus visible popovers/tooltips it opened; hidden alpha-0 panels don't count.
        let revealedFrames = taskbarPanels.values.filter { $0.revealedSpace != nil }.map(\.frame)
        let popoverFrames = NSApp.windows.filter { window in
            !(window is TaskbarPanel) && window.isVisible && window.alphaValue > 0.01
        }.map(\.frame)
        let keepAreas = revealedFrames + popoverFrames
        for (displayID, panel) in taskbarPanels where panel.revealedSpace != nil {
            guard force || FullscreenReveal.shouldConceal(mouse: mouse, keepAreas: keepAreas),
                  let screen = screen(for: displayID) else { continue }
            panel.conceal(on: screen)
        }
        if !taskbarPanels.values.contains(where: { $0.revealedSpace != nil }) {
            concealTimer?.invalidate()
            concealTimer = nil
        }
    }

    private func updatePanelVisibility(fullscreenScreens: [NSScreen]) {
        let fullscreenIDs = Set(fullscreenScreens.map { $0.displayID })
        for (displayID, panel) in taskbarPanels {
            panel.setHiddenForFullscreen(fullscreenIDs.contains(displayID))
        }
    }

    private func updatePanelsForScreenChanges() {
        let currentScreens = NSScreen.screens
        let currentIDs = Set(currentScreens.map(\.displayID))
        let existingIDs = Set(taskbarPanels.keys)

        for screen in currentScreens where !existingIDs.contains(screen.displayID) {
            let panel = TaskbarPanel(screen: screen, windowManager: windowManager)
            taskbarPanels[screen.displayID] = panel
            panel.orderFront(nil)
            panel.syncSpaces()
        }

        for id in existingIDs.subtracting(currentIDs) {
            taskbarPanels[id]?.close()
            taskbarPanels.removeValue(forKey: id)
        }

        for screen in currentScreens {
            taskbarPanels[screen.displayID]?.updateFrame(for: screen)
        }
    }

    private func loadStatusBarIcon() -> NSImage? {
        guard let resources = Bundle.main.resourceURL else { return nil }

        let scale = Int(NSScreen.main?.backingScaleFactor ?? 2)
        let suffix: String
        switch scale {
        case 1: suffix = ""
        case 2: suffix = "@2x"
        default: suffix = "@3x"
        }

        let url = resources.appendingPathComponent("status-icon\(suffix).png")
        guard let image = NSImage(contentsOf: url) else { return nil }
        image.size = NSSize(width: 18, height: 18)
        image.isTemplate = true
        return image
    }

    private func setupPermissionPendingStatusItem() {
        createStatusItemIfNeeded()
        rebuildPermissionPendingMenu()
    }

    private func createStatusItemIfNeeded() {
        guard statusItem == nil else { return }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            button.image = loadStatusBarIcon()
            button.toolTip = L10n.accessibilityPermissionRequired
        }
        statusItem = item
    }

    private func rebuildPermissionPendingMenu() {
        let menu = NSMenu()
        let pendingItem = NSMenuItem(title: L10n.accessibilityPermissionRequired, action: nil, keyEquivalent: "")
        pendingItem.isEnabled = false
        menu.addItem(pendingItem)
        menu.addItem(NSMenuItem(title: L10n.openSystemSettings, action: #selector(openAccessibilitySettings), keyEquivalent: ""))
        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: L10n.restoreDockAndQuit, action: #selector(restoreAndQuit), keyEquivalent: "q"))
        statusItem?.menu = menu
    }

    private func setupStatusItem() {
        createStatusItemIfNeeded()
        rebuildStatusMenu()
    }

    private func rebuildStatusMenu() {
        let menu = NSMenu()

        let updater = UpdateManager.shared
        if let release = updater.pendingRelease {
            let item = NSMenuItem(
                title: L10n.updateMenuInstall(release.tagName),
                action: #selector(installUpdateFromMenu),
                keyEquivalent: ""
            )
            menu.addItem(item)
        }

        let checkItem = NSMenuItem(
            title: updater.status.isBusy ? L10n.updateMenuCheckWhileChecking : L10n.updateMenuCheck,
            action: #selector(checkForUpdatesFromMenu),
            keyEquivalent: ""
        )
        checkItem.isEnabled = !updater.status.isBusy
        menu.addItem(checkItem)

        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: L10n.aboutOpenTaskbar, action: #selector(showAbout), keyEquivalent: ""))
        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: L10n.preferences, action: #selector(showPreferences), keyEquivalent: ","))
        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: L10n.restoreDockAndQuit, action: #selector(restoreAndQuit), keyEquivalent: "q"))

        let hasUpdate = updater.pendingRelease != nil
        if let button = statusItem?.button {
            button.toolTip = hasUpdate
                ? L10n.updateAvailableTitle(updater.pendingRelease?.tagName ?? "")
                : L10n.aboutOpenTaskbar
        }
        statusItem?.menu = menu
    }

    @objc private func checkForUpdatesFromMenu() {
        UpdatePresenter.shared.checkForUpdates()
        rebuildStatusMenu()
    }

    @objc private func installUpdateFromMenu() {
        UpdatePresenter.shared.installPendingUpdate()
        rebuildStatusMenu()
    }

    @objc private func showAbout() {
        NSApp.activate(ignoringOtherApps: true)
        NSApp.orderFrontStandardAboutPanel(nil)
    }

    @objc private func showPreferences() {
        SettingsWindowController.shared.showWindow()
    }

    @objc private func restoreAndQuit() {
        Logger.shared.log("Restore Dock & Quit requested")
        dockManager.restoreDock()
        NSApp.terminate(nil)
    }

    @objc private func openAccessibilitySettings() {
        PermissionsManager.shared.requestAccessibility()
    }

    private func startPermissionsPolling() {
        permissionsCheckTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            guard let self else { return }
            if PermissionsManager.shared.isAccessibilityGranted {
                Logger.shared.log("Accessibility permission detected; continuing startup")
                self.permissionsCheckTimer?.invalidate()
                self.permissionsCheckTimer = nil
                self.setupApp()
            }
        }
    }
}