import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        let model = MoteApp.sharedModel
        model.start()
        if !UserDefaults.standard.bool(forKey: "hasShownSettings") {
            model.showSettings()
            UserDefaults.standard.set(true, forKey: "hasShownSettings")
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        MoteApp.sharedModel.showSettings()
        return false
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationWillTerminate(_ notification: Notification) {
        MoteApp.sharedModel.shutdown()
    }
}

@MainActor
@main
struct MoteApp: App {
    static let sharedModel = AppModel()
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var model = MoteApp.sharedModel

    var body: some Scene {
        MenuBarExtra {
            MenuContentView()
                .environmentObject(model)
                .onAppear { model.start() }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: model.isKeyboardLocked ? "keyboard.badge.ellipsis" : "memorychip")
                if let memory = model.memory {
                    Text("\(Int(memory.usedPercentage.rounded()))%")
                        .monospacedDigit()
                }
            }
        }
        .menuBarExtraStyle(.window)
    }
}
