import AppKit
import SwiftUI

@MainActor
final class SettingsWindowController: NSObject, NSWindowDelegate {
    private var window: NSWindow?
    private var restoreAfterOverlay = false

    func show(model: AppModel) {
        if let window {
            NSApp.setActivationPolicy(.regular)
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
            return
        }

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 560, height: 640),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Mote 设置"
        window.contentMinSize = NSSize(width: 500, height: 480)
        window.contentView = NSHostingView(
            rootView: SettingsView().environmentObject(model)
        )
        window.delegate = self
        window.center()
        window.isReleasedWhenClosed = false
        self.window = window

        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    func prepareForOverlay() {
        restoreAfterOverlay = window?.isVisible == true
    }

    func restoreFrontAfterOverlay() {
        let shouldRestore = restoreAfterOverlay
        restoreAfterOverlay = false
        guard shouldRestore, let window else {
            NSApp.setActivationPolicy(.accessory)
            return
        }
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        guard let closingWindow = notification.object as? NSWindow,
              closingWindow === window else { return }
        // Do not retain the Form, hosting view, or their rendering resources for
        // the whole menu-bar session. The next opening creates a fresh window.
        window = nil
        restoreAfterOverlay = false
        NSApp.setActivationPolicy(.accessory)
        DispatchQueue.main.async {
            closingWindow.delegate = nil
            closingWindow.contentView = nil
        }
    }
}
