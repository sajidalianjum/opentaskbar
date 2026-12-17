import ApplicationServices
import AppKit

final class PermissionsManager {
    static let shared = PermissionsManager()

    var isAccessibilityGranted: Bool {
        AXIsProcessTrustedWithOptions(
            [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: false] as CFDictionary
        )
    }

    func requestAccessibility() {
        AXIsProcessTrustedWithOptions(
            [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        )
        let url = URL(string: "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_Accessibility")!
        NSWorkspace.shared.open(url)
    }

    var isScreenRecordingGranted: Bool {
        CGPreflightScreenCaptureAccess()
    }

    func requestScreenRecording() {
        CGRequestScreenCaptureAccess()
    }

    /// The setting only asks when it is switched on. After an update the installer resets the grant
    /// while the setting stays on, so hover would silently fall back to the list: ask once per build.
    static func shouldAskForScreenRecording(showThumbnails: Bool, granted: Bool, askedForBuild: String?, currentBuild: String) -> Bool {
        showThumbnails && !granted && askedForBuild != currentBuild
    }
}