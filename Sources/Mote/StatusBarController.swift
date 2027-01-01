import AppKit
import SwiftUI

/// AppKit owns the permanent status item. SwiftUI is loaded only while the
/// popover is visible, avoiding a persistent MenuBarExtra rendering service.
@MainActor
final class StatusBarController: NSObject, NSPopoverDelegate {
    private let model: AppModel
    private let statusItem: NSStatusItem
    private var popover: NSPopover?
    private var iconName = ""

    init(model: AppModel) {
        self.model = model
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()

        guard let button = statusItem.button else { return }
        button.target = self
        button.action = #selector(togglePopover)
        button.font = NSFont.monospacedDigitSystemFont(
            ofSize: NSFont.systemFontSize,
            weight: .regular
        )
        button.imagePosition = .imageLeading
        button.toolTip = "Mote"
        model.onStatusItemUpdate = { [weak self] in self?.updateButton() }
        updateButton()
    }

    func updateButton() {
        guard let button = statusItem.button else { return }
        let title = model.memory.map { "\(Int($0.usedPercentage.rounded()))%" } ?? "--%"
        if button.title != title { button.title = title }

        let newIconName = model.isKeyboardLocked ? "keyboard.badge.ellipsis" : "memorychip"
        if newIconName != iconName {
            button.image = NSImage(
                systemSymbolName: newIconName,
                accessibilityDescription: "Mote"
            )
            iconName = newIconName
        }
    }

    @objc private func togglePopover() {
        if popover?.isShown == true {
            popover?.close()
        } else {
            showPopover()
        }
    }

    private func showPopover() {
        guard let button = statusItem.button else { return }
        let popover = NSPopover()
        popover.behavior = .transient
        popover.delegate = self

        let controller = NSHostingController(
            rootView: MenuContentView().environmentObject(model)
        )
        let fittingSize = controller.sizeThatFits(in: CGSize(width: 350, height: 2_000))
        popover.contentSize = NSSize(width: 350, height: fittingSize.height)
        popover.contentViewController = controller
        self.popover = popover
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    }

    func popoverDidClose(_ notification: Notification) {
        // Release after AppKit finishes its close callback to avoid reentrancy.
        let closingPopover = popover
        popover = nil
        DispatchQueue.main.async {
            closingPopover?.contentViewController = nil
        }
    }
}
