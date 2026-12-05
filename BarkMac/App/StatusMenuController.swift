import AppKit

/// There is no background archive in this version, so the menu has nothing to summarize.
enum LocalHistory {
    static func latest() -> (title: String, body: String)? {
        nil
    }
}

final class StatusMenuController: NSObject, NSMenuDelegate {
    private let model: AppModel
    private let openMain: () -> Void
    private var statusItem: NSStatusItem?

    var isInstalled: Bool {
        statusItem?.button != nil
    }

    init(model: AppModel, openMain: @escaping () -> Void) {
        self.model = model
        self.openMain = openMain
    }

    func install() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            // Native ~2.84:1 template at 28×10 pt. Not square and not stretched.
            let image = NSImage(named: "MenuBarIcon")
            image?.isTemplate = true
            image?.size = NSSize(width: 28, height: 10)
            button.imageScaling = .scaleProportionallyDown
            button.image = image
            button.imagePosition = .imageOnly
            button.toolTip = "Bark Mac"
            button.setAccessibilityLabel("Bark 菜单")
        }
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        statusItem = item
        rebuild()
    }

    func rebuild() {
        guard let menu = statusItem?.menu else {
            return
        }
        menu.removeAllItems()
        let url = PushLink.copyableURL(
            baseAddress: model.serverAddress,
            independentKey: model.independentKey
        )
        addDisabled(EverydayCopy.menuStatus(
            permissionName: model.permissionText,
            serverAddress: model.serverAddress,
            hasPushLink: url != nil
        ))
        menu.addItem(.separator())
        addAction(EverydayCopy.openWindow, action: #selector(openMainWindow), key: "o", enabled: true)
        addAction(EverydayCopy.copyLink, action: #selector(copyPushURL), key: "", enabled: url != nil)
        menu.addItem(.separator())
        addAction(EverydayCopy.quit, action: #selector(quit), key: "q", enabled: true)
    }

    func menuWillOpen(_ menu: NSMenu) {
        _ = menu
        rebuild()
    }

    private func addDisabled(_ title: String) {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.isEnabled = false
        statusItem?.menu?.addItem(item)
    }

    private func addAction(_ title: String, action: Selector, key: String, enabled: Bool) {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        item.isEnabled = enabled
        statusItem?.menu?.addItem(item)
    }

    @objc private func openMainWindow() {
        openMain()
    }

    @objc private func copyPushURL() {
        guard let url = PushLink.copyableURL(
            baseAddress: model.serverAddress,
            independentKey: model.independentKey
        ) else {
            return
        }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(url, forType: .string)
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
