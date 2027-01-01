import AppKit
import ApplicationServices
import Foundation

enum PermissionCenter {
    static var requiresSystemProtectionOverride: Bool {
        let version = ProcessInfo.processInfo.operatingSystemVersion
        return version.majorVersion > 27
            || (version.majorVersion == 27 && version.minorVersion >= 3)
    }

    static var permissionName: String {
        requiresSystemProtectionOverride ? "系统与 App 保护覆盖" : "辅助功能"
    }

    static var accessibilityGranted: Bool {
        CGPreflightPostEventAccess() || AXIsProcessTrusted()
    }

    static var inputMonitoringGranted: Bool {
        CGPreflightListenEventAccess()
    }

    static func requestAccessibility() {
        if CGRequestPostEventAccess() { return }
        guard !requiresSystemProtectionOverride else {
            openAccessibilitySettings()
            return
        }
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    static func requestInputMonitoring() {
        if CGRequestListenEventAccess() { return }
        openInputMonitoringSettings()
    }

    static func openAccessibilitySettings() {
        let anchor = requiresSystemProtectionOverride
            ? "Privacy_AutonomousControl"
            : "Privacy_Accessibility"
        openSettings("x-apple.systempreferences:com.apple.preference.security?\(anchor)")
    }

    static func openInputMonitoringSettings() {
        openSettings("x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent")
    }

    private static func openSettings(_ value: String) {
        guard let url = URL(string: value) else { return }
        NSWorkspace.shared.open(url)
    }
}
