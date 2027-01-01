import AppKit
import SwiftUI

private final class KeyableBlackWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

@MainActor
final class BlackScreenController: NSObject {
    private var windows: [NSWindow] = []
    private var escapeMonitor: Any?
    private(set) var isVisible = false
    private var onExit: ((Bool) -> Void)?
    private let brightness = DisplayBrightnessController()

    @discardableResult
    func show(onExit: @escaping (Bool) -> Void) -> Bool {
        guard !isVisible else { return false }
        let didDim = brightness.dimForCleaning()
        self.onExit = onExit
        isVisible = true
        NSApp.activate(ignoringOtherApps: true)

        for screen in NSScreen.screens {
            let window = KeyableBlackWindow(
                contentRect: screen.frame,
                styleMask: [.borderless],
                backing: .buffered,
                defer: false,
                screen: screen
            )
            window.level = .screenSaver
            window.backgroundColor = .black
            window.isOpaque = true
            window.isReleasedWhenClosed = false
            window.hasShadow = false
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
            window.contentView = NSHostingView(rootView: BlackScreenView { [weak self] in
                self?.hide()
            })
            window.makeKeyAndOrderFront(nil)
            windows.append(window)
        }

        escapeMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53 {
                self?.hide()
                return nil
            }
            return event
        }
        return didDim
    }

    func hide() {
        if let escapeMonitor {
            NSEvent.removeMonitor(escapeMonitor)
        }
        escapeMonitor = nil
        windows.forEach { $0.close() }
        windows.removeAll()
        isVisible = false
        let brightnessRestored = brightness.restore()
        let callback = onExit
        onExit = nil
        callback?(brightnessRestored)
    }

    func restoreBrightnessAfterRelaunch() {
        _ = brightness.restore()
    }

    func shutdown() {
        _ = brightness.restore()
    }

}
