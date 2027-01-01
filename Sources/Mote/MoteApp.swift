import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusBarController: StatusBarController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        ProcessInfo.processInfo.disableAutomaticTermination("Mote menu-bar monitoring remains active")
        NSApp.setActivationPolicy(.accessory)
        installMainMenu()
        let model = MoteMain.sharedModel
        model.start()
        statusBarController = StatusBarController(model: model)

        if !UserDefaults.standard.bool(forKey: "hasShownSettings") {
            model.showSettings()
            UserDefaults.standard.set(true, forKey: "hasShownSettings")
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        MoteMain.sharedModel.showSettings()
        return false
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationWillTerminate(_ notification: Notification) {
        MoteMain.sharedModel.shutdown()
    }

    private func installMainMenu() {
        let mainMenu = NSMenu()

        let appItem = NSMenuItem()
        let appMenu = NSMenu(title: "Mote")
        appMenu.addItem(
            withTitle: "退出 Mote",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )
        appItem.submenu = appMenu
        mainMenu.addItem(appItem)

        let fileItem = NSMenuItem()
        let fileMenu = NSMenu(title: "文件")
        fileMenu.addItem(
            withTitle: "关闭窗口",
            action: #selector(NSWindow.performClose(_:)),
            keyEquivalent: "w"
        )
        fileItem.submenu = fileMenu
        mainMenu.addItem(fileItem)
        NSApp.mainMenu = mainMenu
    }
}

@main
enum MoteMain {
    @MainActor static let sharedModel = AppModel()

    @MainActor
    static func main() {
        let application = NSApplication.shared
        let delegate = AppDelegate()
        application.delegate = delegate
        // NSApplication retains its delegate only weakly on some systems.
        withExtendedLifetime(delegate) {
            application.run()
        }
    }
}
