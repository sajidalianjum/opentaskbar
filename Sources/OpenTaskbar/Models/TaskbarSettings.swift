import AppKit

final class TaskbarSettings {
    static let shared = TaskbarSettings()

    enum BarAlignment: String {
        case left
        case center
        case right
    }

    enum BackgroundTheme: String {
        case system
        case dark
        case light
        case custom
    }

    enum TaskbarStyle: String {
        case taskbar
        case dock
    }

    static let settingsDidChange = Notification.Name("TaskbarSettingsDidChange")

    @Published var showThumbnails: Bool {
        didSet { UserDefaults.standard.set(showThumbnails, forKey: "showThumbnails"); postChange() }
    }

    @Published var minimizeOnActiveAppClick: Bool {
        didSet { UserDefaults.standard.set(minimizeOnActiveAppClick, forKey: "minimizeOnActiveAppClick"); postChange() }
    }

    @Published var showAppNames: Bool {
        didSet { UserDefaults.standard.set(showAppNames, forKey: "showAppNames"); postChange() }
    }

    @Published var showIndividualWindowButtons: Bool {
        didSet { UserDefaults.standard.set(showIndividualWindowButtons, forKey: "showIndividualWindowButtons"); postChange() }
    }

    @Published var showOnAllScreens: Bool {
        didSet { UserDefaults.standard.set(showOnAllScreens, forKey: "showOnAllScreens"); postChange() }
    }

    @Published var barAlignment: BarAlignment {
        didSet { UserDefaults.standard.set(barAlignment.rawValue, forKey: "barAlignment"); postChange() }
    }

    @Published var style: TaskbarStyle {
        didSet { UserDefaults.standard.set(style.rawValue, forKey: "style"); postChange() }
    }

    @Published var barSpacing: Double {
        didSet { UserDefaults.standard.set(barSpacing, forKey: "barSpacing"); postChange() }
    }

    @Published var iconSize: Double {
        didSet { UserDefaults.standard.set(iconSize, forKey: "iconSize"); postChange() }
    }

    @Published var showStartButton: Bool {
        didSet { UserDefaults.standard.set(showStartButton, forKey: "showStartButton"); postChange() }
    }

    @Published var showAppsButton: Bool {
        didSet { UserDefaults.standard.set(showAppsButton, forKey: "showAppsButton"); postChange() }
    }

    @Published var showWindowsFromAllSpaces: Bool {
        didSet { UserDefaults.standard.set(showWindowsFromAllSpaces, forKey: "showWindowsFromAllSpaces"); postChange() }
    }

        @Published var backgroundTheme: BackgroundTheme {
            didSet {
                UserDefaults.standard.set(backgroundTheme.rawValue, forKey: "backgroundTheme")
                postChange()
            }
        }

    @Published var quitOnLastWindowClose: Bool {
        didSet { UserDefaults.standard.set(quitOnLastWindowClose, forKey: "quitOnLastWindowClose"); postChange() }
    }

    @Published var constrainZoomedWindows: Bool {
        didSet { UserDefaults.standard.set(constrainZoomedWindows, forKey: "constrainZoomedWindows"); postChange() }
    }

    @Published var constrainAllWindows: Bool {
        didSet { UserDefaults.standard.set(constrainAllWindows, forKey: "constrainAllWindows"); postChange() }
    }

    @Published var hideOnFullscreen: Bool {
        didSet { UserDefaults.standard.set(hideOnFullscreen, forKey: "hideOnFullscreen"); postChange() }
    }

    @Published var revealTaskbarOnFullscreenEdge: Bool {
        didSet { UserDefaults.standard.set(revealTaskbarOnFullscreenEdge, forKey: "revealTaskbarOnFullscreenEdge"); postChange() }
    }

    @Published var shrinkDockInMissionControl: Bool {
        didSet { UserDefaults.standard.set(shrinkDockInMissionControl, forKey: "shrinkDockInMissionControl"); postChange() }
    }

    @Published var showRunningAppsWithoutWindows: Bool {
        didSet { UserDefaults.standard.set(showRunningAppsWithoutWindows, forKey: "showRunningAppsWithoutWindows"); postChange() }
    }

    @Published var language: String {
        didSet {
            UserDefaults.standard.set(language, forKey: "language")
            L10n.applyLanguage(language)
            postChange()
        }
    }

    var translucentBar: Bool {
        !NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency
    }

    @Published var customBackgroundColorData: Data {
        didSet { UserDefaults.standard.set(customBackgroundColorData, forKey: "customBackgroundColor"); postChange() }
    }

    @Published var launchAtLogin: Bool {
        didSet { UserDefaults.standard.set(launchAtLogin, forKey: "launchAtLogin"); postChange() }
    }

    @Published var animationsEnabled: Bool {
        didSet { UserDefaults.standard.set(animationsEnabled, forKey: "animationsEnabled"); postChange() }
    }

    @Published var hoverDelay: Double {
        didSet { UserDefaults.standard.set(hoverDelay, forKey: "hoverDelay"); postChange() }
    }

    @Published var autoCheckForUpdates: Bool {
        didSet { UserDefaults.standard.set(autoCheckForUpdates, forKey: "autoCheckForUpdates"); postChange() }
    }

    @Published var installUpdatesAutomatically: Bool {
        didSet { UserDefaults.standard.set(installUpdatesAutomatically, forKey: "installUpdatesAutomatically"); postChange() }
    }

    @Published var includePrereleaseUpdates: Bool {
        didSet { UserDefaults.standard.set(includePrereleaseUpdates, forKey: "includePrereleaseUpdates"); postChange() }
    }

    @Published var pinnedBundleIdentifiers: [String] {
        didSet { UserDefaults.standard.set(pinnedBundleIdentifiers, forKey: "pinnedBundleIdentifiers"); postChange() }
    }

    @Published var neverQuitBundleIdentifiers: [String] {
        didSet { UserDefaults.standard.set(neverQuitBundleIdentifiers, forKey: "neverQuitBundleIdentifiers"); postChange() }
    }

    func isPinned(_ bundleID: String) -> Bool {
        pinnedBundleIdentifiers.contains(bundleID)
    }

    func togglePin(_ bundleID: String) {
        if isPinned(bundleID) {
            pinnedBundleIdentifiers.removeAll { $0 == bundleID }
        } else {
            pinnedBundleIdentifiers.append(bundleID)
        }
    }

    func isNeverQuit(_ bundleID: String) -> Bool {
        neverQuitBundleIdentifiers.contains(bundleID)
    }

    func toggleNeverQuit(_ bundleID: String) {
        if isNeverQuit(bundleID) {
            neverQuitBundleIdentifiers.removeAll { $0 == bundleID }
        } else {
            neverQuitBundleIdentifiers.append(bundleID)
        }
    }

    func movePin(from sourceIndex: Int, to destinationIndex: Int) {
        guard sourceIndex >= 0, sourceIndex < pinnedBundleIdentifiers.count,
              destinationIndex >= 0, destinationIndex < pinnedBundleIdentifiers.count else { return }
        let id = pinnedBundleIdentifiers.remove(at: sourceIndex)
        pinnedBundleIdentifiers.insert(id, at: destinationIndex)
    }

    var customBackgroundColor: NSColor {
        get {
            if let color = try? NSKeyedUnarchiver.unarchivedObject(ofClass: NSColor.self, from: customBackgroundColorData) {
                return color
            }
            return NSColor(calibratedRed: 0.15, green: 0.15, blue: 0.2, alpha: 1.0)
        }
        set {
            if let data = try? NSKeyedArchiver.archivedData(withRootObject: newValue, requiringSecureCoding: false) {
                customBackgroundColorData = data
            }
        }
    }

    private var lastChangeKey: String?
    private var suppressPostChange = false
    private var batchDepth = 0
    private var accessibilityObserver: NSObjectProtocol?

    func beginBatchUpdates() { batchDepth += 1 }

    func endBatchUpdates() {
        batchDepth = max(batchDepth - 1, 0)
        if batchDepth == 0 { postChange() }
    }

    private func postChange() {
        guard !suppressPostChange else { return }
        guard batchDepth == 0 else { return }
        NotificationCenter.default.post(name: TaskbarSettings.settingsDidChange, object: self)
    }

    func reorderPinned(bundleID: String, to newIndex: Int) {
        suppressPostChange = true
        var updated = pinnedBundleIdentifiers
        updated.removeAll { $0 == bundleID }
        let clampedIndex = min(newIndex, updated.count)
        updated.insert(bundleID, at: clampedIndex)
        pinnedBundleIdentifiers = updated
        suppressPostChange = false
    }

    private init() {
        let defaults = UserDefaults.standard
        self.showThumbnails = defaults.object(forKey: "showThumbnails") as? Bool ?? false
        self.minimizeOnActiveAppClick = defaults.object(forKey: "minimizeOnActiveAppClick") as? Bool ?? true
        self.showStartButton = defaults.object(forKey: "showStartButton") as? Bool ?? true
        self.showAppsButton = defaults.object(forKey: "showAppsButton") as? Bool ?? true
        self.showWindowsFromAllSpaces = defaults.object(forKey: "showWindowsFromAllSpaces") as? Bool ?? false
        self.showAppNames = defaults.object(forKey: "showAppNames") as? Bool ?? false
        self.showIndividualWindowButtons = defaults.object(forKey: "showIndividualWindowButtons") as? Bool ?? false
        self.showOnAllScreens = defaults.object(forKey: "showOnAllScreens") as? Bool ?? true
        self.barAlignment = BarAlignment(rawValue: defaults.string(forKey: "barAlignment") ?? "") ?? .center
        self.style = TaskbarStyle(rawValue: defaults.string(forKey: "style") ?? "") ?? .taskbar
        self.barSpacing = defaults.object(forKey: "barSpacing") as? Double ?? 4.0
        self.iconSize = defaults.object(forKey: "iconSize") as? Double ?? 32.0
        self.quitOnLastWindowClose = defaults.object(forKey: "quitOnLastWindowClose") as? Bool ?? false
        self.launchAtLogin = defaults.object(forKey: "launchAtLogin") as? Bool ?? true
        self.animationsEnabled = defaults.object(forKey: "animationsEnabled") as? Bool ?? true
        self.hoverDelay = defaults.object(forKey: "hoverDelay") as? Double ?? 0.4
        self.autoCheckForUpdates = defaults.object(forKey: "autoCheckForUpdates") as? Bool ?? true
        self.installUpdatesAutomatically = defaults.object(forKey: "installUpdatesAutomatically") as? Bool ?? false
        self.includePrereleaseUpdates = defaults.object(forKey: "includePrereleaseUpdates") as? Bool ?? false
        self.constrainZoomedWindows = defaults.object(forKey: "constrainZoomedWindows") as? Bool ?? false
        self.constrainAllWindows = defaults.object(forKey: "constrainAllWindows") as? Bool ?? false
        self.hideOnFullscreen = defaults.object(forKey: "hideOnFullscreen") as? Bool ?? true
        self.revealTaskbarOnFullscreenEdge = defaults.object(forKey: "revealTaskbarOnFullscreenEdge") as? Bool ?? true
        self.shrinkDockInMissionControl = defaults.object(forKey: "shrinkDockInMissionControl") as? Bool ?? true
        self.showRunningAppsWithoutWindows = defaults.object(forKey: "showRunningAppsWithoutWindows") as? Bool ?? false
        self.language = defaults.string(forKey: "language") ?? ""
        self.backgroundTheme = BackgroundTheme(rawValue: defaults.string(forKey: "backgroundTheme") ?? "") ?? .system
        defaults.removeObject(forKey: "translucentBar")
        self.pinnedBundleIdentifiers = defaults.stringArray(forKey: "pinnedBundleIdentifiers") ?? []
        self.neverQuitBundleIdentifiers = defaults.stringArray(forKey: "neverQuitBundleIdentifiers") ?? []
        if let saved = defaults.data(forKey: "customBackgroundColor") {
            self.customBackgroundColorData = saved
        } else {
            let defaultColor = NSColor(calibratedRed: 0.15, green: 0.15, blue: 0.2, alpha: 1.0)
            self.customBackgroundColorData = (try? NSKeyedArchiver.archivedData(withRootObject: defaultColor, requiringSecureCoding: false)) ?? Data()
        }

        L10n.applyLanguage(self.language)

        accessibilityObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.postChange()
        }
    }
}