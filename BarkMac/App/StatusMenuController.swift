import AppKit

final class StatusMenuController: NSObject, NSMenuDelegate {
    private let model: AppModel
    private let openMessages: () -> Void
    private let openSettings: () -> Void
    private var statusItem: NSStatusItem?
    private let menu = NSMenu()
    private var presentingMenu = false

    var isInstalled: Bool {
        statusItem?.button != nil
    }

    init(model: AppModel, openMessages: @escaping () -> Void, openSettings: @escaping () -> Void) {
        self.model = model
        self.openMessages = openMessages
        self.openSettings = openSettings
        super.init()
        menu.delegate = self
    }

    func install() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            // Native ~2.84:1 template at 26×9 pt. Not square and not stretched.
            let image = NSImage(named: "MenuBarIcon")
            image?.isTemplate = true
            image?.size = NSSize(width: 26, height: 9)
            button.imageScaling = .scaleProportionallyDown
            button.image = image
            button.imagePosition = .imageOnly
            button.toolTip = "Bark Mac"
            button.setAccessibilityLabel("Bark")
            button.target = self
            button.action = #selector(handleClick(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
        statusItem = item
        rebuild()
    }

    func rebuild() {
        menu.removeAllItems()
        addAction(EverydayCopy.openMessages, action: #selector(openMessageWindow), key: "o")
        let settings = addAction(EverydayCopy.settingsMenu, action: #selector(openSettingsWindow), key: ",")
        settings.keyEquivalentModifierMask = [.command]
        menu.addItem(.separator())
        addAction(EverydayCopy.quitApp, action: #selector(quit), key: "q")
    }

    func menuWillOpen(_ menu: NSMenu) {
        _ = menu
        rebuild()
    }

    @objc private func handleClick(_ sender: NSStatusBarButton) {
        if presentingMenu {
            presentingMenu = false
            return
        }
        let event = NSApp.currentEvent
        let control = event?.modifierFlags.contains(.control) == true
        let right = event?.type == .rightMouseUp
        if control || right {
            showMenu(from: sender)
        } else {
            openMessages()
        }
    }

    /// A status-item menu follows the system appearance. `popUp(in:)` borrows the
    /// menu-bar button's vibrant appearance and draws a dark menu in light mode.
    private func showMenu(from button: NSStatusBarButton) {
        guard let item = statusItem else { return }
        rebuild()
        presentingMenu = true
        item.menu = menu
        button.performClick(nil)
        item.menu = nil
        presentingMenu = false
    }

    @discardableResult
    private func addAction(_ title: String, action: Selector, key: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        menu.addItem(item)
        return item
    }

    @objc private func openMessageWindow() {
        openMessages()
    }

    @objc private func openSettingsWindow() {
        openSettings()
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
