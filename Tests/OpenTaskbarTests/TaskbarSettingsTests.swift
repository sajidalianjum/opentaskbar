import XCTest
@testable import OpenTaskbar

final class TaskbarSettingsTests: XCTestCase {
    private var originalPinned: [String] = []
    private var originalNeverQuit: [String] = []
    private var originalBackgroundColorData: Data = Data()
    private var originalBackgroundTheme: TaskbarSettings.BackgroundTheme = .system
    private var originalIconSize: Double = 32
    private var originalLanguage: String = ""

    override func setUp() {
        super.setUp()
        originalPinned = TaskbarSettings.shared.pinnedBundleIdentifiers
        originalNeverQuit = TaskbarSettings.shared.neverQuitBundleIdentifiers
        originalBackgroundColorData = TaskbarSettings.shared.customBackgroundColorData
        originalBackgroundTheme = TaskbarSettings.shared.backgroundTheme
        originalIconSize = TaskbarSettings.shared.iconSize
        originalLanguage = TaskbarSettings.shared.language
    }

    override func tearDown() {
        TaskbarSettings.shared.pinnedBundleIdentifiers = originalPinned
        TaskbarSettings.shared.neverQuitBundleIdentifiers = originalNeverQuit
        TaskbarSettings.shared.customBackgroundColorData = originalBackgroundColorData
        TaskbarSettings.shared.backgroundTheme = originalBackgroundTheme
        TaskbarSettings.shared.iconSize = originalIconSize
        TaskbarSettings.shared.language = originalLanguage
        super.tearDown()
    }

    func testTogglePinAddsAndRemoves() {
        let settings = TaskbarSettings.shared
        settings.pinnedBundleIdentifiers = []
        XCTAssertFalse(settings.isPinned("com.a"))
        settings.togglePin("com.a")
        XCTAssertTrue(settings.isPinned("com.a"))
        settings.togglePin("com.a")
        XCTAssertFalse(settings.isPinned("com.a"))
    }

    func testToggleNeverQuitAddsAndRemoves() {
        let settings = TaskbarSettings.shared
        settings.neverQuitBundleIdentifiers = []
        XCTAssertFalse(settings.isNeverQuit("com.a"))
        settings.toggleNeverQuit("com.a")
        XCTAssertTrue(settings.isNeverQuit("com.a"))
        settings.toggleNeverQuit("com.a")
        XCTAssertFalse(settings.isNeverQuit("com.a"))
    }

    func testMovePinRearrangesPinOrder() {
        let settings = TaskbarSettings.shared
        settings.pinnedBundleIdentifiers = ["com.a", "com.b", "com.c"]
        settings.movePin(from: 0, to: 2)
        XCTAssertEqual(settings.pinnedBundleIdentifiers, ["com.b", "com.c", "com.a"])
    }

    func testMovePinIgnoresOutOfBoundsIndices() {
        let settings = TaskbarSettings.shared
        settings.pinnedBundleIdentifiers = ["com.a", "com.b"]
        settings.movePin(from: 0, to: 5)
        XCTAssertEqual(settings.pinnedBundleIdentifiers, ["com.a", "com.b"])
        settings.movePin(from: -1, to: 1)
        XCTAssertEqual(settings.pinnedBundleIdentifiers, ["com.a", "com.b"])
    }

    func testReorderPinnedMovesBundleToIndex() {
        let settings = TaskbarSettings.shared
        settings.pinnedBundleIdentifiers = ["com.a", "com.b", "com.c"]
        settings.reorderPinned(bundleID: "com.c", to: 0)
        XCTAssertEqual(settings.pinnedBundleIdentifiers, ["com.c", "com.a", "com.b"])
    }

    func testReorderPinnedClampsIndexToBounds() {
        let settings = TaskbarSettings.shared
        settings.pinnedBundleIdentifiers = ["com.a", "com.b", "com.c"]
        settings.reorderPinned(bundleID: "com.a", to: 99)
        XCTAssertEqual(settings.pinnedBundleIdentifiers, ["com.b", "com.c", "com.a"])
    }

    func testBatchUpdatesCoalesceChangeNotifications() {
        let settings = TaskbarSettings.shared
        var count = 0
        let token = NotificationCenter.default.addObserver(
            forName: TaskbarSettings.settingsDidChange,
            object: nil,
            queue: nil
        ) { _ in count += 1 }

        settings.beginBatchUpdates()
        settings.pinnedBundleIdentifiers = ["com.a"]
        settings.iconSize = 40
        settings.endBatchUpdates()

        XCTAssertEqual(count, 1)
        NotificationCenter.default.removeObserver(token)
    }

    func testCorruptCustomBackgroundColorDataFallsBackToDefault() {
        let settings = TaskbarSettings.shared
        settings.customBackgroundColorData = Data([0x00, 0x01, 0x02])
        let fallback = NSColor(calibratedRed: 0.15, green: 0.15, blue: 0.2, alpha: 1.0)
        let color = settings.customBackgroundColor
        XCTAssertEqual(color.redComponent, fallback.redComponent, accuracy: 0.0001)
        XCTAssertEqual(color.greenComponent, fallback.greenComponent, accuracy: 0.0001)
        XCTAssertEqual(color.blueComponent, fallback.blueComponent, accuracy: 0.0001)
    }

    func testCustomBackgroundColorSetterRoundTrips() {
        let settings = TaskbarSettings.shared
        let color = NSColor(calibratedRed: 0.3, green: 0.6, blue: 0.9, alpha: 1.0)
        settings.customBackgroundColor = color
        let restored = settings.customBackgroundColor
        XCTAssertEqual(restored.redComponent, color.redComponent, accuracy: 0.0001)
        XCTAssertEqual(restored.greenComponent, color.greenComponent, accuracy: 0.0001)
        XCTAssertEqual(restored.blueComponent, color.blueComponent, accuracy: 0.0001)
    }

    func testTranslucentBarFollowsSystemReduceTransparency() {
        let expected = !NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency
        XCTAssertEqual(TaskbarSettings.shared.translucentBar, expected)
    }

    func testGlassmorphismNoLongerValidTheme() {
        XCTAssertNil(TaskbarSettings.BackgroundTheme(rawValue: "glassmorphism"))
    }

    func testReorderPinnedSuppressesChangeNotifications() {
        let settings = TaskbarSettings.shared
        var count = 0
        let token = NotificationCenter.default.addObserver(
            forName: TaskbarSettings.settingsDidChange,
            object: nil,
            queue: nil
        ) { _ in count += 1 }

        settings.pinnedBundleIdentifiers = ["com.a", "com.b", "com.c"]
        count = 0
        settings.reorderPinned(bundleID: "com.c", to: 0)
        XCTAssertEqual(count, 0, "reorderPinned must not post change notifications")
        XCTAssertEqual(settings.pinnedBundleIdentifiers, ["com.c", "com.a", "com.b"])

        settings.iconSize = 40
        XCTAssertEqual(count, 1, "a direct property set should post exactly one notification")
        NotificationCenter.default.removeObserver(token)
    }

    func testSettingsPersistToUserDefaults() {
        let settings = TaskbarSettings.shared
        settings.iconSize = 42
        XCTAssertEqual(UserDefaults.standard.double(forKey: "iconSize"), 42)
    }

    func testMinimizeOnActiveAppClickPersistsToUserDefaults() {
        let settings = TaskbarSettings.shared
        let original = settings.minimizeOnActiveAppClick

        settings.minimizeOnActiveAppClick = false
        XCTAssertFalse(settings.minimizeOnActiveAppClick)
        XCTAssertEqual(UserDefaults.standard.object(forKey: "minimizeOnActiveAppClick") as? Bool, false)

        settings.minimizeOnActiveAppClick = true
        XCTAssertTrue(settings.minimizeOnActiveAppClick)
        XCTAssertEqual(UserDefaults.standard.object(forKey: "minimizeOnActiveAppClick") as? Bool, true)

        settings.minimizeOnActiveAppClick = original
    }

    func testShowAppsButtonPersistsIndependentlyOfSpotlightButton() {
        let settings = TaskbarSettings.shared
        let original = (settings.showAppsButton, settings.showStartButton)
        defer { (settings.showAppsButton, settings.showStartButton) = original }

        settings.showStartButton = true
        settings.showAppsButton = false
        XCTAssertEqual(UserDefaults.standard.object(forKey: "showAppsButton") as? Bool, false)
        XCTAssertTrue(settings.showStartButton)

        settings.showAppsButton = true
        XCTAssertEqual(UserDefaults.standard.object(forKey: "showAppsButton") as? Bool, true)
    }

    func testShrinkDockInMissionControlPersistsToUserDefaults() {
        let settings = TaskbarSettings.shared
        let original = settings.shrinkDockInMissionControl
        defer { settings.shrinkDockInMissionControl = original }

        settings.shrinkDockInMissionControl = true
        XCTAssertTrue(settings.shrinkDockInMissionControl)
        XCTAssertEqual(UserDefaults.standard.object(forKey: "shrinkDockInMissionControl") as? Bool, true)

        settings.shrinkDockInMissionControl = false
        XCTAssertFalse(settings.shrinkDockInMissionControl)
        XCTAssertEqual(UserDefaults.standard.object(forKey: "shrinkDockInMissionControl") as? Bool, false)
    }

    func testShowWindowsFromAllSpacesPersistsToUserDefaults() {
        let settings = TaskbarSettings.shared
        let original = settings.showWindowsFromAllSpaces
        defer { settings.showWindowsFromAllSpaces = original }

        settings.showWindowsFromAllSpaces = true
        XCTAssertTrue(settings.showWindowsFromAllSpaces)
        XCTAssertEqual(UserDefaults.standard.object(forKey: "showWindowsFromAllSpaces") as? Bool, true)

        settings.showWindowsFromAllSpaces = false
        XCTAssertFalse(settings.showWindowsFromAllSpaces)
        XCTAssertEqual(UserDefaults.standard.object(forKey: "showWindowsFromAllSpaces") as? Bool, false)
    }

    func testRevealTaskbarOnFullscreenEdgePersistsToUserDefaults() {
        let settings = TaskbarSettings.shared
        let original = settings.revealTaskbarOnFullscreenEdge
        defer { settings.revealTaskbarOnFullscreenEdge = original }

        settings.revealTaskbarOnFullscreenEdge = false
        XCTAssertFalse(settings.revealTaskbarOnFullscreenEdge)
        XCTAssertEqual(UserDefaults.standard.object(forKey: "revealTaskbarOnFullscreenEdge") as? Bool, false)

        settings.revealTaskbarOnFullscreenEdge = true
        XCTAssertTrue(settings.revealTaskbarOnFullscreenEdge)
        XCTAssertEqual(UserDefaults.standard.object(forKey: "revealTaskbarOnFullscreenEdge") as? Bool, true)
    }

    func testLanguageChangePersistsToUserDefaults() {
        let settings = TaskbarSettings.shared
        let original = settings.language

        settings.language = "fr"
        XCTAssertEqual(settings.language, "fr")
        XCTAssertEqual(UserDefaults.standard.string(forKey: "language"), "fr")

        settings.language = original
        XCTAssertEqual(settings.language, original)
        XCTAssertEqual(UserDefaults.standard.string(forKey: "language"), original)
    }

    func testSupportedLanguageOptionsIncludeSystemDefaultAndLocales() {
        let options = L10n.languageOptions
        XCTAssertEqual(options.first?.code, "", "first option should be the system-default choice")
        XCTAssertEqual(options.first?.displayName, L10n.systemDefaultLanguage)
        for code in L10n.supportedLanguageCodes {
            XCTAssertTrue(options.contains { $0.code == code }, "missing language option \(code)")
        }
        for option in options {
            XCTAssertFalse(option.displayName.isEmpty)
        }
    }

    func testApplyLanguageResolvesLocaleBundles() {
        L10n.applyLanguage("")
        // Main-bundle lookup should not crash and should return the table entry when present.
        _ = L10n.settingsLanguage
        XCTAssertEqual(L10n.languageOptions.first { $0.code == "de" }?.displayName, "Deutsch")
    }
}
