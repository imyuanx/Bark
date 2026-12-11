import AppKit
import Combine
import UserNotifications

final class AppDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
    private let model = AppModel()
    private let history = ReceivedHistoryModel(
        store: ReceivedHistoryStore(fileURL: ReceivedHistoryStore.defaultFileURL())
    )
    private var statusMenu: StatusMenuController?
    private var windows: WindowPresenter?
    private var cancellable: AnyCancellable?

    func applicationDidFinishLaunching(_ notification: Notification) {
        UNUserNotificationCenter.current().delegate = self
        let menu = StatusMenuController(
            model: model,
            openMessages: { [weak self] in self?.windows?.showMessages() },
            openSettings: { [weak self] in self?.windows?.showSettings() }
        )
        statusMenu = menu
        windows = WindowPresenter(model: model, history: history, requestPermission: { [weak self] in
            self?.requestPermission()
        })
        menu.install()
        model.onPreferencesChanged = { [weak self] in
            self?.applyDockPolicy()
            self?.statusMenu?.rebuild()
        }
        cancellable = model.objectWillChange.sink { [weak self] _ in
            DispatchQueue.main.async {
                self?.statusMenu?.rebuild()
            }
        }
        installMainMenu()
        applyDockPolicy()
        refreshPermission()
        windows?.showMessages()
        history.importDelivered()
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        history.importDelivered()
    }

    func application(_ application: NSApplication, didReceiveRemoteNotification userInfo: [String: Any]) {
        history.recordRemote(userInfo)
        SoundPlayback.play(userInfo: userInfo, directory: model.soundsDirectory())
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        guard urls.contains(where: { $0.scheme?.lowercased() == "barkmac" }) else {
            return
        }
        windows?.showMessages()
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        history.record(notification: notification)
        let playedCustomSound = SoundPlayback.play(
            userInfo: notification.request.content.userInfo,
            directory: model.soundsDirectory()
        )
        let playedPreset = !playedCustomSound && SoundPlayback.playSavedPreset(
            userInfo: notification.request.content.userInfo,
            saved: model.notificationSound
        )
        var options: UNNotificationPresentationOptions = [.banner, .list, .badge]
        if !playedCustomSound && !playedPreset {
            options.insert(.sound)
        }
        completionHandler(options)
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        history.record(notification: response.notification)
        let content = response.notification.request.content
        let notice = ReceivedNoticeDraft.make(
            userInfo: ReceivedUserInfo.normalize(content.userInfo),
            requestIdentifier: response.notification.request.identifier,
            contentTitle: content.title,
            contentSubtitle: content.subtitle,
            contentBody: content.body,
            receivedAt: response.notification.date
        )
        if let url = NoticeLink.openableURL(from: notice?.url) {
            NSWorkspace.shared.open(url)
        } else {
            windows?.showMessages()
        }
        completionHandler()
    }

    /// There is no storyboard menu, so Command-W is not wired unless we add it.
    /// `performClose` closes the window and does not quit while the app stays resident.
    private func installMainMenu() {
        let main = NSMenu()
        let appItem = NSMenuItem()
        main.addItem(appItem)
        let appMenu = NSMenu(title: "Bark Mac")
        let settingsItem = NSMenuItem(
            title: EverydayCopy.settingsMenu,
            action: #selector(showSettings(_:)),
            keyEquivalent: ","
        )
        settingsItem.target = self
        appMenu.addItem(settingsItem)
        appMenu.addItem(.separator())
        let quitItem = NSMenuItem(
            title: EverydayCopy.quitApp,
            action: #selector(quit(_:)),
            keyEquivalent: "q"
        )
        quitItem.target = self
        appMenu.addItem(quitItem)
        appItem.submenu = appMenu

        let fileItem = NSMenuItem()
        main.addItem(fileItem)
        let fileMenu = NSMenu(title: "文件")
        let closeItem = NSMenuItem(
            title: "关闭窗口",
            action: #selector(NSWindow.performClose(_:)),
            keyEquivalent: "w"
        )
        closeItem.keyEquivalentModifierMask = [.command]
        fileMenu.addItem(closeItem)
        fileItem.submenu = fileMenu
        NSApp.mainMenu = main
    }

    func application(
        _ application: NSApplication,
        didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
    ) {
        let hex = deviceToken.map { String(format: "%02x", $0) }.joined()
        model.noteAPNsToken(hex)
    }

    func application(_ application: NSApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        _ = error
        model.noteAPNsFailure()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        WindowPolicy.terminateAfterLastWindowClosed(stayResident: model.stayResident)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        _ = flag
        windows?.showMessages()
        return true
    }

    @objc private func showSettings(_ sender: Any?) {
        windows?.showSettings()
    }

    @objc private func quit(_ sender: Any?) {
        NSApp.terminate(sender)
    }

    private func applyDockPolicy() {
        let installed = statusMenu?.isInstalled ?? false
        let wantsHidden = !model.showDockIcon
        let hide = DockPolicy.hidesDock(preferenceHidden: wantsHidden, statusItemInstalled: installed)
        if wantsHidden && !hide {
            model.revertDockIconVisible(note: "菜单栏图标没能显示，已恢复 Dock 图标。")
        }
        NSApp.setActivationPolicy(hide ? .accessory : .regular)
    }

    private func refreshPermission() {
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            let name = Self.permissionName(settings.authorizationStatus)
            DispatchQueue.main.async {
                self.model.permissionText = name
                self.model.continueCompatibleRegistrationIfReady()
            }
        }
    }

    /// Local permission prompt. A granted result can continue registration only for bark.yuanx.me.
    private func requestPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in
            self.refreshPermission()
        }
    }

    private static func permissionName(_ status: UNAuthorizationStatus) -> String {
        switch status {
        case .notDetermined:
            return "未询问"
        case .denied:
            return "已拒绝"
        case .authorized:
            return "已允许"
        case .provisional:
            return "临时授权"
        case .ephemeral:
            return "临时会话"
        @unknown default:
            return "未知"
        }
    }
}
